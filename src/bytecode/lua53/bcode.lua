--- Lua 5.3 bytecode file reader.
-- Parses compiled Lua 5.3 binary chunks into prototype tables shaped as
-- those of llx.bytecode.lua54, so `proto.flag` is 1 for a vararg function.
-- Counts are plain ints here, and lineinfo holds one line per instruction.
-- @module llx.bytecode.lua53.bcode

local environment = require 'llx.environment'
local bytestream_module = require 'llx.bytecode.lua54.bytestream'
local instructions_module = require 'llx.bytecode.lua53.instructions'
local typetags_module = require 'llx.bytecode.lua53.typetags'

local _ENV, _M = environment.create_module_environment()

local ByteStream = bytestream_module.ByteStream
local Instruction = instructions_module.Instruction
local typetags = typetags_module.typetags

local LUA_SIGNATURE = '\x1bLua'
local LUAC_VERSION = 0x53
local LUAC_DATA = '\x19\x93\r\n\x1a\n'
local LUAC_INT = 0x5678
local LUAC_NUM = 370.5

--- Load a string: a length byte, or 0xFF and a size_t for a long one,
-- counting one more than the string holds. 0 is an absent string.
local function load_string(meta, stream)
  local size = stream:read_int8()
  if size == 0xFF then
    size = 0
    for i = 0, meta.size_t_size - 1 do
      size = size | stream:read_int8() << (8 * i)
    end
  end
  if size == 0 then return nil end
  return stream:read_string_vector(size - 1)
end

local function load_constant(meta, stream)
  local typetag = stream:read_int8()
  if typetag == typetags.tnumflt.value then
    return stream:read_number()
  elseif typetag == typetags.tnumint.value then
    return stream:read_integer()
  elseif typetag == typetags.tshrstr.value
      or typetag == typetags.tlngstr.value then
    return load_string(meta, stream)
  elseif typetag == typetags.tboolean.value then
    return stream:read_int8() ~= 0
  end
  assert(typetag == typetags.tnil.value,
         string.format('unknown constant type tag 0x%X', typetag))
  return nil
end

local function read_debug(proto, meta, stream)
  proto.sizelineinfo = stream:read_int32()
  proto.lineinfo = {}
  for i = 1, proto.sizelineinfo do
    proto.lineinfo[i] = stream:read_int32()
  end
  proto.locvars = {}
  for i = 1, stream:read_int32() do
    proto.locvars[i] = {
      varname = load_string(meta, stream),
      startpc = stream:read_int32(),
      endpc = stream:read_int32(),
    }
  end
  for i = 1, stream:read_int32() do
    proto.upvalues[i].name = load_string(meta, stream)
  end
end

--- Load and validate the bytecode file header.
local function load_header(proto, meta, stream)
  local signature = stream:read_literal(#LUA_SIGNATURE)
  assert(signature == LUA_SIGNATURE, 'not a binary chunk')
  local version = stream:read_int8()
  assert(version == LUAC_VERSION, 'not a Lua 5.3 chunk')
  meta.version = {major = version >> 4, minor = version & 0x0F}
  proto.format = stream:read_int8()
  assert(stream:read_literal(#LUAC_DATA) == LUAC_DATA, 'corrupted chunk')
  meta.int_size = stream:read_int8()
  assert(meta.int_size == 4, 'int size mismatch')
  meta.size_t_size = stream:read_int8()
  meta.instruction_size = stream:read_int8()
  meta.integer_size = stream:read_int8()
  meta.number_size = stream:read_int8()
  assert(stream:read_integer() == LUAC_INT, 'integer format mismatch')
  assert(stream:read_number() == LUAC_NUM, 'float format mismatch')
end

--- Load a complete function prototype from the bytecode stream.
-- @param proto the prototype table to populate
-- @param meta metadata table
-- @param stream the ByteStream to read from
-- @param[opt] parent_source the enclosing function's source, which a
--   nested one leaves out when it has the same
function load_function(proto, meta, stream, parent_source)
  proto.source = load_string(meta, stream) or parent_source
  proto.linedefined = stream:read_int32()
  proto.lastlinedefined = stream:read_int32()
  proto.numparams = stream:read_int8()
  proto.flag = stream:read_int8()
  proto.maxstacksize = stream:read_int8()
  proto.code = {}
  for i = 1, stream:read_int32() do
    proto.code[i] = Instruction(stream:read_int32(), proto)
  end
  proto.k = {}
  for i = 1, stream:read_int32() do
    proto.k[i] = load_constant(meta, stream)
  end
  proto.upvalues = {}
  for i = 1, stream:read_int32() do
    proto.upvalues[i] = {
      instack = stream:read_int8(),
      idx = stream:read_int8(),
    }
  end
  proto.p = {}
  for i = 1, stream:read_int32() do
    proto.p[i] = {}
    load_function(proto.p[i], meta, stream, proto.source)
  end
  read_debug(proto, meta, stream)
end

--- Parse a raw bytecode byte string into a prototype and metadata.
-- @param bytes a binary string containing a complete Lua 5.3 compiled chunk
-- @return proto the root function prototype table
-- @return meta metadata table with version, sizes, and string pool
function read_bytes(bytes)
  local proto = {}
  local meta = {}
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

  -- Starting with the Lua signature escape code indicates this is a Lua
  -- bytecode file, so read the whole file into memory so it can be processed.
  if file:read(#LUA_SIGNATURE) == LUA_SIGNATURE then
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
  local meta = {}
  local stream = to_bytestream(filename)
  load_header(proto, meta, stream)
  proto.sizeupvalues = stream:read_int8()
  load_function(proto, meta, stream)
  return proto, meta
end

return _M
