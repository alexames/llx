--- Bytecode parsing module.
-- Provides access to version-specific bytecode parsers.
-- Supports Lua 5.3, 5.4 and 5.5. Top-level exports (read_bytes,
-- read_file, etc.) are dispatched to the parser matching the running Lua
-- version. Version-specific parsers are also available as
-- bytecode.lua53, bytecode.lua54 and bytecode.lua55.
--
-- On a Lua version with no matching parser (5.1, 5.2 and LuaJIT), the
-- module still loads, and the top-level readers raise a clear error only
-- if called. The parsers themselves need Lua 5.3+ (64-bit integers and
-- string.unpack), so the version-specific ones are absent there.
-- @module llx.bytecode

local compat = require 'llx.compat'

local version_modules = {
  ['Lua 5.3'] = 'llx.bytecode.lua53',
  ['Lua 5.4'] = 'llx.bytecode.lua54',
  ['Lua 5.5'] = 'llx.bytecode.lua55',
}

local parsers = {}
if compat.integer_bits == 64 then
  parsers.lua53 = require 'llx.bytecode.lua53'
  parsers.lua54 = require 'llx.bytecode.lua54'
  parsers.lua55 = require 'llx.bytecode.lua55'
end

local current_module = version_modules[_VERSION]

if current_module then
  return require 'llx.flatten_submodules' {
    require(current_module),
    lua53 = parsers.lua53,
    lua54 = parsers.lua54,
    lua55 = parsers.lua55,
  }
end

-- No parser matches the running Lua version. Keep the top-level API surface
-- present but deferred-erroring, so `require 'llx'` succeeds and the failure
-- (if any) points the caller at the explicit parsers.
local function unsupported()
  error(string.format(
    '%s has no matching bytecode parser; llx.bytecode needs Lua 5.3+',
    _VERSION), 2)
end

return require 'llx.flatten_submodules' {
  {
    read_bytes = unsupported,
    read_file = unsupported,
    to_bytestream = unsupported,
  },
  lua53 = parsers.lua53,
  lua54 = parsers.lua54,
  lua55 = parsers.lua55,
}
