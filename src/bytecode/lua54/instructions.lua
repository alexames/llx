--- Lua 5.4 bytecode instruction decoder.
-- Decodes 32-bit bytecode instructions into their component fields
-- (opcode, A, B, C, Bx, sBx, Ax, sJ, etc.) and provides string
-- representations for debugging and inspection.
-- @module llx.bytecode.lua54.instructions

local environment = require 'llx.environment'
local opcodes_module = require 'llx.bytecode.lua54.opcodes'

local _ENV, _M = environment.create_module_environment()

local opcodes = opcodes_module.opcodes

--- Create a register argument descriptor.
-- @param arg the instruction field name (e.g. 'A', 'B', 'C')
-- @return an argument descriptor that formats as R[n]
local function R(arg)
  return {
    repr = function(self, instruction)
      return instruction[arg](instruction)
    end,
    str = function(self, instruction)
      return string.format('R[%i]', instruction[arg](instruction))
    end,
    arg = arg,
  }
end

--- Create a constant pool argument descriptor.
-- @param arg the instruction field name
-- @return an argument descriptor that resolves to a constant value
local function K(arg)
  return {
    repr = function(self, instruction)
      return instruction[arg](instruction)
    end,
    str = function(self, instruction)
      return instruction._proto.k[instruction[arg](instruction) + 1]
    end,
    arg = arg,
  }
end

--- Create a register-or-constant argument descriptor.
-- Uses the k flag to determine whether to display as a register or constant.
-- @param arg the instruction field name
-- @return an argument descriptor that resolves to either R[n] or a constant
local function RK(arg)
  return {
    repr = function(self, instruction)
      return instruction[arg](instruction)
    end,
    str = function(self, instruction)
      if instruction:k() == 1 then
        return instruction._proto.k[instruction[arg](instruction) + 1]
      else
        return string.format('R[%i]', instruction[arg](instruction))
      end
    end,
    arg = arg,
  }
end

--- Create an upvalue argument descriptor.
-- @param arg the instruction field name
-- @return an argument descriptor that resolves to an upvalue name
local function UpValue(arg)
  return {
    repr = function(self, instruction)
      return instruction[arg](instruction)
    end,
    str = function(self, instruction)
      return instruction._proto.upvalues[instruction[arg](instruction) + 1].name
    end,
    arg = arg,
  }
end

--- Create a raw value argument descriptor.
-- @param arg the instruction field name
-- @return an argument descriptor that displays the raw numeric value
local function Value(arg)
  return {
    repr = function(self, instruction)
      return instruction[arg](instruction)
    end,
    str = function(self, instruction)
      return instruction[arg](instruction)
    end,
    arg = arg,
  }
end

--- Create a prototype index argument descriptor.
-- @param arg the instruction field name
-- @return an argument descriptor for closure prototype references
local function KPROTO(arg)
  return {
    repr = function(self, instruction)
      return instruction[arg](instruction)
    end,
    str = function(self, instruction)
      return instruction[arg](instruction)
    end,
    arg = arg,
  }
end

--- Create a composite opcode argument descriptor from a
-- list of field descriptors.
-- Combines multiple field descriptors into a single representation.
-- @param args array of field descriptors (R, K, RK, UpValue, Value, KPROTO)
-- @return a composite descriptor with repr and str methods
local function OpCodeArg(args)
  return {
    repr = function(self, instruction)
      local result = ''
      for i, v in ipairs(args) do
        result = result
                 .. ', '
                 .. string.format('%s=%i', v.arg, v:repr(instruction))
      end
      return result
    end,

    str = function(self, instruction)
      local result = ''
      for i, v in ipairs(args) do
        result = result
                  .. ', '
                  .. string.format('%s=%s', v.arg, v:str(instruction))
      end
      return result
    end,
  }
end

--- Argument format table mapping each opcode name to its field
-- descriptors.
local lua54_opcode_args = {
  OP_MOVE       = OpCodeArg{R'A', R'B'},
  OP_LOADI      = OpCodeArg{R'A', Value'sBx'},
  OP_LOADF      = OpCodeArg{R'A', Value'sBx'},
  OP_LOADK      = OpCodeArg{R'A', K'Bx'},
  OP_LOADKX     = OpCodeArg{R'A'},
  OP_LOADFALSE  = OpCodeArg{R'A'},
  OP_LFALSESKIP = OpCodeArg{R'A'},
  OP_LOADTRUE   = OpCodeArg{R'A'},
  OP_LOADNIL    = OpCodeArg{R'A', Value'B'},
  OP_GETUPVAL   = OpCodeArg{R'A', UpValue'B'},
  OP_SETUPVAL   = OpCodeArg{R'A', UpValue'B'},

  OP_GETTABUP   = OpCodeArg{R'A', UpValue'B', K'C'},
  OP_GETTABLE   = OpCodeArg{R'A', R'B',       R'C'},
  OP_GETI       = OpCodeArg{R'A', R'B',       Value'C'},
  OP_GETFIELD   = OpCodeArg{R'A', R'B',       K'C'},

  OP_SETTABUP   = OpCodeArg{UpValue'A', K'B',     RK'C', Value'k'},
  OP_SETTABLE   = OpCodeArg{R'A',       R'B',     RK'C', Value'k'},
  OP_SETI       = OpCodeArg{R'A',       Value'B', RK'C', Value'k'},
  OP_SETFIELD   = OpCodeArg{R'A',       K'B',     RK'C', Value'k'},

  OP_NEWTABLE   = OpCodeArg{R'A', Value'B', Value'C', Value'k'},

  OP_SELF       = OpCodeArg{R'A', R'B', RK'C'},

  OP_ADDI       = OpCodeArg{R'A', R'B', Value'sC'},

  OP_ADDK       = OpCodeArg{R'A', R'B', K'C'},
  OP_SUBK       = OpCodeArg{R'A', R'B', K'C'},
  OP_MULK       = OpCodeArg{R'A', R'B', K'C'},
  OP_MODK       = OpCodeArg{R'A', R'B', K'C'},
  OP_POWK       = OpCodeArg{R'A', R'B', K'C'},
  OP_DIVK       = OpCodeArg{R'A', R'B', K'C'},
  OP_IDIVK      = OpCodeArg{R'A', R'B', K'C'},

  OP_BANDK      = OpCodeArg{R'A', R'B', K'C'},
  OP_BORK       = OpCodeArg{R'A', R'B', K'C'},
  OP_BXORK      = OpCodeArg{R'A', R'B', K'C'},

  OP_SHRI       = OpCodeArg{R'A', R'B', Value'sC'},
  OP_SHLI       = OpCodeArg{R'A', R'B', Value'sC'},

  OP_ADD        = OpCodeArg{R'A', R'B', R'C'},
  OP_SUB        = OpCodeArg{R'A', R'B', R'C'},
  OP_MUL        = OpCodeArg{R'A', R'B', R'C'},
  OP_MOD        = OpCodeArg{R'A', R'B', R'C'},
  OP_POW        = OpCodeArg{R'A', R'B', R'C'},
  OP_DIV        = OpCodeArg{R'A', R'B', R'C'},
  OP_IDIV       = OpCodeArg{R'A', R'B', R'C'},

  OP_BAND       = OpCodeArg{R'A', R'B', R'C'},
  OP_BOR        = OpCodeArg{R'A', R'B', R'C'},
  OP_BXOR       = OpCodeArg{R'A', R'B', R'C'},
  OP_SHL        = OpCodeArg{R'A', R'B', R'C'},
  OP_SHR        = OpCodeArg{R'A', R'B', R'C'},

  OP_MMBIN      = OpCodeArg{R'A', R'B',      Value'C'},
  OP_MMBINI     = OpCodeArg{R'A', Value'sB', Value'C'},
  OP_MMBINK     = OpCodeArg{R'A', K'B',      Value'C'},

  OP_UNM        = OpCodeArg{R'A', R'B'},
  OP_BNOT       = OpCodeArg{R'A', R'B'},
  OP_NOT        = OpCodeArg{R'A', R'B'},
  OP_LEN        = OpCodeArg{R'A', R'B'},

  OP_CONCAT     = OpCodeArg{R'A', Value'B'},

  OP_CLOSE      = OpCodeArg{R'A'},
  OP_TBC        = OpCodeArg{R'A'},
  OP_JMP        = OpCodeArg{Value'sJ'},
  OP_EQ         = OpCodeArg{R'A', R'B', Value'k'},
  OP_LT         = OpCodeArg{R'A', R'B', Value'k'},
  OP_LE         = OpCodeArg{R'A', R'B', Value'k'},

  OP_EQK        = OpCodeArg{R'A', K'B', Value'k'},
  OP_EQI        = OpCodeArg{R'A', Value'sB', Value'k'},
  OP_LTI        = OpCodeArg{R'A', Value'sB', Value'k'},
  OP_LEI        = OpCodeArg{R'A', Value'sB', Value'k'},
  OP_GTI        = OpCodeArg{R'A', Value'sB', Value'k'},
  OP_GEI        = OpCodeArg{R'A', Value'sB', Value'k'},

  OP_TEST       = OpCodeArg{R'A', Value'k'},
  OP_TESTSET    = OpCodeArg{R'A', R'B', Value'k'},

  OP_CALL       = OpCodeArg{R'A', Value'B', Value'C'},
  OP_TAILCALL   = OpCodeArg{R'A', Value'B'},

  OP_RETURN     = OpCodeArg{R'A', Value'B'},
  OP_RETURN0    = OpCodeArg{R'A'},
  OP_RETURN1    = OpCodeArg{R'A'},

  OP_FORLOOP    = OpCodeArg{R'A', Value'Bx'},
  OP_FORPREP    = OpCodeArg{R'A', Value'Bx'},

  OP_TFORPREP   = OpCodeArg{R'A', Value'Bx'},
  OP_TFORCALL   = OpCodeArg{R'A', Value'C'},
  OP_TFORLOOP   = OpCodeArg{R'A', Value'Bx'},

  OP_SETLIST    = OpCodeArg{R'A', Value'B', Value'C', Value'k'},

  OP_CLOSURE    = OpCodeArg{R'A', KPROTO'Bx'},

  OP_VARARG     = OpCodeArg{R'A', Value'C'},

  OP_VARARGPREP = OpCodeArg{R'A'},

  OP_EXTRAARG   = OpCodeArg{Value'Ax'},
}

--- Extract a bitfield from a 32-bit instruction.
-- @param start the starting bit position (0-indexed from LSB)
-- @param size the number of bits to extract
-- @param signed if truthy, interpret the field as signed
--   using excess-K encoding
-- @return a function that extracts the field from an instruction object
local function extract_bits(start, size, signed)
  local bitmask = ~(~0 << size)
  return function(self)
    local signed_offset = signed and bitmask >> 1 or 0
    return ((self._bytecode >> start) & bitmask) - signed_offset
  end
end

-- Instruction format reference:
--       |3 3 2 2 2 2 2 2 2 2 2 2 1 1 1 1 1 1 1 1 1 1 0 0 0 0 0 0 0 0 0 0|
--       |1 0 9 8 7 6 5 4 3 2 1 0 9 8 7 6 5 4 3 2 1 0 9 8 7 6 5 4 3 2 1 0|
-- iABC  |      C(8)     |      B(8)     |k|     A(8)      |   Op(7)     |
-- ivABC |      vC(10)     |     vB(6)   |k|     A(8)      |   Op(7)     |
-- iABx  |            Bx(17)               |     A(8)      |   Op(7)     |
-- iAsBx |           sBx (signed)(17)      |     A(8)      |   Op(7)     |
-- iAx   |                      Ax(25)                     |   Op(7)     |
-- isJ   |                      sJ (signed)(25)            |   Op(7)     |

local instruction_fields = {
  i   = extract_bits(0,              7),
  A   = extract_bits(7,              8),
  k   = extract_bits(7 + 8,          1),
  B   = extract_bits(7 + 8 + 1,      8),
  sB  = extract_bits(7 + 8 + 1,      8, true),
  C   = extract_bits(7 + 8 + 1 + 8,  8),
  sC  = extract_bits(7 + 8 + 1 + 8,  8, true),

  vB  = extract_bits(7 + 8 + 1,      6),
  vC  = extract_bits(7 + 8 + 1 + 6, 10),

  Bx  = extract_bits(7 + 8,         17),
  sBx = extract_bits(7 + 8,         17, true),
  Ax  = extract_bits(7,             25),
  sJ  = extract_bits(7,             25, true),
}

--- Builds an Instruction constructor for one opcode numbering.
-- @param opcodes the version's opcode enum
-- @param overrides opcode name to field descriptors, for the opcodes the
--   version adds to Lua 5.4's or encodes differently
-- @param fields the version's field accessors, where they are not 5.4's
-- @return a function (bytecode, proto) -> Instruction object
function make_instruction_type(opcodes, overrides, fields)
  local opcode_args = {}
  for name, args in pairs(lua54_opcode_args) do opcode_args[name] = args end
  for name, args in pairs(overrides) do opcode_args[name] = args end

  local instruction_metatable = {
    --- Convert the instruction to a human-readable string.
    -- Shows the opcode name, argument values, and a hex dump with
    -- resolved argument names.
    -- @return formatted instruction string
    __tostring = function(self)
      local op = opcodes[self:i()]
      local args = opcode_args[op.name]
      local instruction_string = string.format(
        'Instruction{i=%s%s},', op.name, args:repr(self))
      return string.format(
        '%-50s\t--[[0x%08X%s]]',
        instruction_string, self._bytecode,
        args:str(self))
    end,
  }
  for name, field in pairs(fields or instruction_fields) do
    instruction_metatable[name] = field
  end
  instruction_metatable.__index = instruction_metatable

  return function(bytecode, proto)
    return setmetatable(
      {_bytecode = bytecode, _proto = proto},
      instruction_metatable)
  end
end

--- The field descriptor constructors, for a version's overrides.
extract_field = extract_bits

descriptors = {
  R = R, K = K, RK = RK, UpValue = UpValue, Value = Value,
  KPROTO = KPROTO, OpCodeArg = OpCodeArg,
}

--- Create a new Instruction from a 32-bit bytecode word.
-- @param bytecode the raw 32-bit instruction value
-- @param proto the function prototype containing constants and upvalue names
-- @return a new Instruction object with field accessor methods
Instruction = make_instruction_type(opcodes, {})

return _M
