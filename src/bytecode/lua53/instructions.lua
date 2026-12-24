--- Lua 5.3 bytecode instruction decoder.
-- An instruction is a 6-bit opcode, an 8-bit A, and 9-bit C and B. A B or
-- C that may name a constant does so when its top bit is set.
-- @module llx.bytecode.lua53.instructions

local environment = require 'llx.environment'
local lua54_instructions = require 'llx.bytecode.lua54.instructions'
local opcodes_module = require 'llx.bytecode.lua53.opcodes'

local _ENV, _M = environment.create_module_environment()

local descriptors = lua54_instructions.descriptors
local extract_field = lua54_instructions.extract_field
local OpCodeArg = descriptors.OpCodeArg
local R, K = descriptors.R, descriptors.K
local Value, UpValue = descriptors.Value, descriptors.UpValue
local KPROTO = descriptors.KPROTO

-- The bit of a B or C field that marks a constant index.
local BITRK = 0x100

--- Create a register-or-constant argument descriptor.
-- @param arg the instruction field name
-- @return an argument descriptor that resolves to either R[n] or a constant
local function RK(arg)
  local register = R(arg)
  return {
    repr = register.repr,
    str = function(self, instruction)
      local value = instruction[arg](instruction)
      if value & BITRK ~= 0 then
        return instruction._proto.k[(value & ~BITRK) + 1]
      end
      return register:str(instruction)
    end,
    arg = arg,
  }
end

local opcode_args = {
  OP_MOVE       = OpCodeArg{R'A', R'B'},
  OP_LOADK      = OpCodeArg{R'A', K'Bx'},
  OP_LOADKX     = OpCodeArg{R'A'},
  OP_LOADBOOL   = OpCodeArg{R'A', Value'B', Value'C'},
  OP_LOADNIL    = OpCodeArg{R'A', Value'B'},
  OP_GETUPVAL   = OpCodeArg{R'A', UpValue'B'},
  OP_GETTABUP   = OpCodeArg{R'A', UpValue'B', RK'C'},
  OP_GETTABLE   = OpCodeArg{R'A', R'B', RK'C'},
  OP_SETTABUP   = OpCodeArg{UpValue'A', RK'B', RK'C'},
  OP_SETUPVAL   = OpCodeArg{R'A', UpValue'B'},
  OP_SETTABLE   = OpCodeArg{R'A', RK'B', RK'C'},
  OP_NEWTABLE   = OpCodeArg{R'A', Value'B', Value'C'},
  OP_SELF       = OpCodeArg{R'A', R'B', RK'C'},
  OP_ADD        = OpCodeArg{R'A', RK'B', RK'C'},
  OP_SUB        = OpCodeArg{R'A', RK'B', RK'C'},
  OP_MUL        = OpCodeArg{R'A', RK'B', RK'C'},
  OP_MOD        = OpCodeArg{R'A', RK'B', RK'C'},
  OP_POW        = OpCodeArg{R'A', RK'B', RK'C'},
  OP_DIV        = OpCodeArg{R'A', RK'B', RK'C'},
  OP_IDIV       = OpCodeArg{R'A', RK'B', RK'C'},
  OP_BAND       = OpCodeArg{R'A', RK'B', RK'C'},
  OP_BOR        = OpCodeArg{R'A', RK'B', RK'C'},
  OP_BXOR       = OpCodeArg{R'A', RK'B', RK'C'},
  OP_SHL        = OpCodeArg{R'A', RK'B', RK'C'},
  OP_SHR        = OpCodeArg{R'A', RK'B', RK'C'},
  OP_UNM        = OpCodeArg{R'A', R'B'},
  OP_BNOT       = OpCodeArg{R'A', R'B'},
  OP_NOT        = OpCodeArg{R'A', R'B'},
  OP_LEN        = OpCodeArg{R'A', R'B'},
  OP_CONCAT     = OpCodeArg{R'A', R'B', R'C'},
  OP_JMP        = OpCodeArg{Value'A', Value'sBx'},
  OP_EQ         = OpCodeArg{Value'A', RK'B', RK'C'},
  OP_LT         = OpCodeArg{Value'A', RK'B', RK'C'},
  OP_LE         = OpCodeArg{Value'A', RK'B', RK'C'},
  OP_TEST       = OpCodeArg{R'A', Value'C'},
  OP_TESTSET    = OpCodeArg{R'A', R'B', Value'C'},
  OP_CALL       = OpCodeArg{R'A', Value'B', Value'C'},
  OP_TAILCALL   = OpCodeArg{R'A', Value'B', Value'C'},
  OP_RETURN     = OpCodeArg{R'A', Value'B'},
  OP_FORLOOP    = OpCodeArg{R'A', Value'sBx'},
  OP_FORPREP    = OpCodeArg{R'A', Value'sBx'},
  OP_TFORCALL   = OpCodeArg{R'A', Value'C'},
  OP_TFORLOOP   = OpCodeArg{R'A', Value'sBx'},
  OP_SETLIST    = OpCodeArg{R'A', Value'B', Value'C'},
  OP_CLOSURE    = OpCodeArg{R'A', KPROTO'Bx'},
  OP_VARARG     = OpCodeArg{R'A', Value'B'},
  OP_EXTRAARG   = OpCodeArg{Value'Ax'},
}

local instruction_fields = {
  i   = extract_field(0, 6),
  A   = extract_field(6, 8),
  C   = extract_field(14, 9),
  B   = extract_field(23, 9),
  Bx  = extract_field(14, 18),
  sBx = extract_field(14, 18, true),
  Ax  = extract_field(6, 26),
}

--- Create a new Instruction from a 32-bit bytecode word.
-- @param bytecode the raw 32-bit instruction value
-- @param proto the function prototype containing constants and upvalue names
-- @return a new Instruction object with field accessor methods
Instruction = lua54_instructions.make_instruction_type(
  opcodes_module.opcodes, opcode_args, instruction_fields)

return _M
