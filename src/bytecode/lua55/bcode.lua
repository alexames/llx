--- Lua 5.5 bytecode file reader.
-- Parses compiled Lua 5.5 binary chunks into structured prototype tables
-- containing code, constants, upvalues, nested prototypes, and debug info.
-- Can read both pre-compiled bytecode files and Lua source files (by
-- compiling them first via loadfile/string.dump).
--
-- Key differences from the Lua 5.4 reader:
--   - Varint encoding: high bit 1 = more bytes (opposite of 5.4)
--   - loadFunction: source string read after protos (not before)
--   - loadCode: alignment to instruction size after reading count
--   - loadString: string deduplication (size==0 reads index)
--   - header: every number is preceded by its size, and an int and an
--     instruction are checked too
--   - integer constants are varints with the sign in the low bit
--   - abslineinfo is an aligned array of raw ints
--
-- Chunks written by the Lua 5.5 pre-releases carry the same version byte
-- but use Lua 5.4's header, integer constants, line info and opcodes.
-- load_header tells the two apart and sets meta.prerelease.
-- @module llx.bytecode.lua55.bcode

local environment = require 'llx.environment'
local bytestream_module = require 'llx.bytecode.lua55.bytestream'
local instructions_module = require 'llx.bytecode.lua55.instructions'
local typetags_module = require 'llx.bytecode.lua55.typetags'

local _ENV, _M = environment.create_module_environment()

local ByteStream = bytestream_module.ByteStream
local Instruction = instructions_module.Instruction
local PrereleaseInstruction =
    require 'llx.bytecode.lua54.instructions' . Instruction
local typetags = typetags_module.typetags

local LUA_SIGNATURE = '\x1bLua'
local LUAC_DATA = '\x19\x93\r\n\x1a\n'
local LUAC_INT = -0x5678
local LUAC_INST = 0x12345678
local LUAC_NUM = -370.5
local PRERELEASE_LUAC_INT = 0x5678
local PRERELEASE_LUAC_NUM = 370.5

local PF_FIXED = 4

--- Load the code (instruction) section of a function prototype.
-- Reads the instruction count, aligns to instruction size, and then
-- reads each 32-bit instruction word.
-- @param proto the prototype table to populate
-- @param meta metadata table containing instruction_size
-- @param stream the ByteStream to read from
local function load_code(proto, meta, stream)
  local sizecode = stream:read_varint()
  stream:read_align(meta.instruction_size)
  proto.code = {}
  local Instruction = meta.prerelease and PrereleaseInstruction or Instruction
  for i=1, sizecode do
    proto.code[i] = Instruction(stream:read_int32(), proto)
  end
end

--- Load a string from the bytecode stream.
-- In Lua 5.5, strings support deduplication: when size==0, a varint
-- index is read to reference a previously encountered string. New
-- strings are added to a string table for future deduplication.
-- @param proto the prototype table
-- @param meta metadata table (contains the string dedup table)
-- @param stream the ByteStream to read from
-- @return the decoded string, or nil if absent
local function load_string(proto, meta, stream)
  local size = stream:read_size()
  if size == 0 then
    local idx = stream:read_varint()
    if idx == 0 then
      return nil
    end
    return meta.strings[idx]
  end
  -- The stored size is the length plus one; the pre-releases counted the
  -- null terminator as well.
  local s = stream:read_string_vector(size - (meta.prerelease and 2 or 1))
  stream:read_int8()  -- skip null terminator
  table.insert(meta.strings, s)
  return s
end

--- Load the constants (constant pool) section of a function prototype.
-- Reads typed constant values: numbers, integers, strings, booleans, and nil.
-- @param proto the prototype table to populate
-- @param meta metadata table
-- @param stream the ByteStream to read from
local function load_constants(proto, meta, stream)
  local k = {}
  proto.k = k
  for i=1, stream:read_varint() do
    local typetag = stream:read_int8()
    if typetag == typetags.vnumflt.value then
      k[i] = stream:read_number()
    elseif typetag == typetags.vnumint.value then
      if meta.prerelease then
        k[i] = stream:read_integer()
      else
        local encoded = stream:read_varint()
        k[i] = encoded & 1 == 0 and encoded >> 1 or ~(encoded >> 1)
      end
    elseif typetag == typetags.vsrtstr.value
           or typetag == typetags.vlngstr.value then
      k[i] = load_string(proto, meta, stream)
    elseif typetag == typetags.vtrue.value then
      k[i] = true
    elseif typetag == typetags.vfalse.value then
      k[i] = false
    else
      assert(typetags[typetag] == typetags.tnil
             or typetags[typetag] == typetags.vtrue
             or typetags[typetag] == typetags.vfalse,
             string.format('typetag was %s (0x%X)', typetags[typetag], typetag))
    end
  end
end

--- Load the upvalue descriptors of a function prototype.
-- Each upvalue has instack, idx, and kind fields.
-- @param proto the prototype table to populate
-- @param meta metadata table
-- @param stream the ByteStream to read from
local function load_upvalues(proto, meta, stream)
  local upvalues = {}
  proto.upvalues = upvalues
  for i=1, stream:read_varint() do
    upvalues[i] = {
      instack = stream:read_int8(),
      idx = stream:read_int8(),
      kind = stream:read_int8(),
    }
  end
end

--- Load nested function prototypes.
-- @param proto the prototype table to populate
-- @param meta metadata table
-- @param stream the ByteStream to read from
local function load_protos(proto, meta, stream)
  proto.p = {}
  for i=1, stream:read_varint() do
    local p = {}
    proto.p[i] = p
    load_function(p, meta, stream)
  end
end

--- Load the debug information section of a function prototype.
-- Includes line info, absolute line info, local variable names, and
-- upvalue names.
-- @param proto the prototype table to populate
-- @param meta metadata table
-- @param stream the ByteStream to read from
local function read_debug(proto, meta, stream)
  proto.sizelineinfo = stream:read_varint()
  proto.lineinfo = stream:read_byte_vector(proto.sizelineinfo)
  proto.sizeabslineinfo = stream:read_varint()
  proto.abslineinfo = {}
  if proto.sizeabslineinfo > 0 then
    stream:read_align(meta.int_size)
  end
  for i = 1, proto.sizeabslineinfo do
    proto.abslineinfo[i] = {
      pc = stream:read_int32(),
      line = stream:read_int32(),
    }
  end
  proto.locvars = {}
  for i=1, stream:read_varint() do
    proto.locvars[i] = {
      varname = load_string(proto, meta, stream),
      startpc = stream:read_varint(),
      endpc = stream:read_varint(),
    }
  end
  for i=1, stream:read_varint() do
    proto.upvalues[i] = proto.upvalues[i] or {}
    proto.upvalues[i].name = load_string(proto, meta, stream)
  end
end

--- Load and validate the bytecode file header.
-- Checks the Lua signature, version, data integrity bytes, and the size
-- and format of ints, instructions, integers and floats. Sets
-- meta.prerelease for a chunk with a pre-release header.
-- @param proto the prototype table to populate
-- @param meta metadata table to populate with size information
-- @param stream the ByteStream to read from
local function load_header(proto, meta, stream)
  local signature = stream:read_literal(#LUA_SIGNATURE)
  assert(signature == LUA_SIGNATURE, 'not a binary chunk')
  local version = stream:read_int8()
  meta.version = {
    major = (version & 0xF0) >> 4,
    minor = version & 0x0F,
  }
  proto.format = stream:read_int8()
  assert(stream:read_literal(#LUAC_DATA) == LUAC_DATA, 'corrupted chunk')
  -- Both headers start with a 4: the size of an int in the release, the
  -- size of an instruction in the pre-releases. The release follows it
  -- with a check value whose low byte is 0x88, the pre-releases with the
  -- size of an integer.
  local first_size = stream:read_int8()
  local low_byte = stream:read_int8()
  meta.prerelease = low_byte ~= LUAC_INT & 0xFF
  if meta.prerelease then
    meta.int_size = 4
    meta.instruction_size = first_size
    meta.integer_size = low_byte
    meta.number_size = stream:read_int8()
    assert(stream:read_integer() == PRERELEASE_LUAC_INT,
           'integer format mismatch')
    assert(stream:read_number() == PRERELEASE_LUAC_NUM,
           'float format mismatch')
    return
  end
  meta.int_size = first_size
  assert(meta.int_size == 4, 'int size mismatch')
  stream:read_skip(-1)
  assert(stream:read_int32() == LUAC_INT & 0xFFFFFFFF, 'int format mismatch')
  meta.instruction_size = stream:read_int8()
  assert(meta.instruction_size == 4, 'instruction size mismatch')
  assert(stream:read_int32() == LUAC_INST, 'instruction format mismatch')
  meta.integer_size = stream:read_int8()
  assert(meta.integer_size == 8, 'integer size mismatch')
  assert(stream:read_integer() == LUAC_INT, 'integer format mismatch')
  meta.number_size = stream:read_int8()
  assert(meta.number_size == 8, 'float size mismatch')
  assert(stream:read_number() == LUAC_NUM, 'float format mismatch')
end

--- Load a complete function prototype from the bytecode stream.
-- In Lua 5.5, the source string is read after nested prototypes
-- (unlike 5.4 where it was the first field).
-- @param proto the prototype table to populate
-- @param meta metadata table
-- @param stream the ByteStream to read from
function load_function(proto, meta, stream)
  proto.linedefined = stream:read_varint()
  proto.lastlinedefined = stream:read_varint()
  proto.numparams = stream:read_int8()
  proto.flag = stream:read_int8() & ~PF_FIXED
  proto.maxstacksize = stream:read_int8()
  load_code(proto, meta, stream)
  load_constants(proto, meta, stream)
  load_upvalues(proto, meta, stream)
  load_protos(proto, meta, stream)
  proto.source = load_string(proto, meta, stream)
  read_debug(proto, meta, stream)
end

--- Parse a raw bytecode byte string into a prototype and metadata.
-- @param bytes a binary string containing a complete Lua 5.5 compiled chunk
-- @return proto the root function prototype table
-- @return meta metadata table with version, sizes, and string pool
function read_bytes(bytes)
  local proto = {}
  local meta = { strings = {} }
  local stream = ByteStream(bytes)
  load_header(proto, meta, stream)
  proto.sizeupvalues = stream:read_int8()
  load_function(proto, meta, stream)
  return proto, meta
end

--- Open a file and return its contents as a ByteStream.
-- If the file starts with the Lua signature, it is treated as pre-compiled
-- bytecode. Otherwise it is loaded as Lua source and compiled via
-- loadfile/string.dump.
-- @param filename path to the file to read
-- @return a ByteStream containing the bytecode
function to_bytestream(filename)
  local file = assert(io.open(filename, 'rb'))
  local stream = ByteStream(assert(file:read(4)))

  -- Starting with the Lua signature escape code indicates this is a Lua
  -- bytecode file, so read the whole file into memory so it can be processed.
  local signature = stream:read_literal(#LUA_SIGNATURE)
  if signature == LUA_SIGNATURE then
    file:seek('set', 0)
    local contents = assert(file:read('a'))
    file:close()
    return ByteStream(contents)
  end
  file:close()
  -- This is a Lua source code file, so load and compile the file and dump the
  -- raw bytes so that it can be processed.
  local chunk = assert(loadfile(filename))
  return ByteStream(string.dump(chunk))
end

--- Read and parse a Lua file (source or bytecode) into a prototype.
-- @param filename path to the file to read
-- @return proto the root function prototype table
-- @return meta metadata table
function read_file(filename)
  local proto = {}
  local meta = { strings = {} }
  local stream = to_bytestream(filename)
  load_header(proto, meta, stream)
  proto.sizeupvalues = stream:read_int8()
  load_function(proto, meta, stream)
  return proto, meta
end

return _M
