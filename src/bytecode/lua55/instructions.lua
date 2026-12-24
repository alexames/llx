--- Lua 5.5 bytecode instruction decoder.
-- The instruction fields are laid out as in Lua 5.4, but the opcodes are
-- numbered differently, OP_NEWTABLE and OP_SETLIST use the ivABC format
-- (a 6-bit vB and a 10-bit vC), and the C of OP_SELF is always a constant.
-- @module llx.bytecode.lua55.instructions

local environment = require 'llx.environment'
local lua54_instructions = require 'llx.bytecode.lua54.instructions'
local opcodes_module = require 'llx.bytecode.lua55.opcodes'

local _ENV, _M = environment.create_module_environment()

local descriptors = lua54_instructions.descriptors
local OpCodeArg = descriptors.OpCodeArg
local R, K, Value = descriptors.R, descriptors.K, descriptors.Value

--- Create a new Instruction from a 32-bit bytecode word.
-- @param bytecode the raw 32-bit instruction value
-- @param proto the function prototype containing constants and upvalue names
-- @return a new Instruction object with field accessor methods
Instruction = lua54_instructions.make_instruction_type(
  opcodes_module.opcodes, {
    OP_SELF     = OpCodeArg{R'A', R'B', K'C'},
    OP_NEWTABLE = OpCodeArg{R'A', Value'vB', Value'vC', Value'k'},
    OP_SETLIST  = OpCodeArg{R'A', Value'vB', Value'vC', Value'k'},
    OP_GETVARG  = OpCodeArg{R'A', R'B', R'C'},
    OP_ERRNNIL  = OpCodeArg{R'A', Value'Bx'},
  })

return _M
