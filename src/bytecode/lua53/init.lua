--- Lua 5.3 bytecode parsing module.
-- Aggregates the Lua 5.3 bytecode submodules into a single entry point.
-- @module llx.bytecode.lua53

return require 'llx.flatten_submodules' {
  require 'llx.bytecode.lua53.bcode',
  require 'llx.bytecode.lua53.instructions',
  require 'llx.bytecode.lua53.opcodes',
  require 'llx.bytecode.lua53.typetags',
}
