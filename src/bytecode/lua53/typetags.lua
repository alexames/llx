--- Lua 5.3 type tags for bytecode constants.
-- @module llx.bytecode.lua53.typetags

local environment = require 'llx.environment'
local enum = require 'llx.bytecode.lua54.enum' . enum

local _ENV, _M = environment.create_module_environment()

--- Bidirectional enum of the tags a constant can carry. A variant of a
-- type adds 16 to its tag.
typetags = enum{
  [0] = 'tnil',
  [1] = 'tboolean',
  [3] = 'tnumflt',
  [3 + 16] = 'tnumint',
  [4] = 'tshrstr',
  [4 + 16] = 'tlngstr',
}

return _M
