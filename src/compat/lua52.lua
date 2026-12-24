-- Copyright 2026 Alexander Ames <Alexander.Ames@gmail.com>

--- The llx.compat layer for Lua 5.2, which the 5.3+ layer extends.
--
-- Loaded only on Lua 5.2 and later. It must stay in the Lua 5.2 syntax
-- subset, so the 5.3 integer operators belong in llx.compat.lua53.
--
-- @module llx.compat.lua52

local portable = require 'llx.compat.portable'

local M = {}
for name, value in pairs(portable) do
  M[name] = value
end

local getinfo =
    portable.optional_global(function() return debug.getinfo end)
local getupvalue =
    portable.optional_global(function() return debug.getupvalue end)

-- Raises, naming the function, when the host left a debug function out.
local function require_debug(func, debug_name, function_name)
  if not func then
    error('llx.compat.' .. function_name .. ' needs debug.' .. debug_name, 3)
  end
end

M.pack = table.pack
-- nil where the host left them out, as a sandbox does.
M.load = portable.optional_global(function() return load end)
M.loadfile = portable.optional_global(function() return loadfile end)
M.pairs = pairs
M.package_searchers = package.searchers
M.order_metamethods_mix_types = true

--- Formats a string as string.format does, except that a `%s` keeps
-- what follows a '\0', which 5.2's drops from a short string.
-- @param format A string.format format string.
-- @param ... The values to format.
-- @return The formatted string.
function M.format(format, ...)
  return portable.format_zeros(format, table.pack(...))
      or string.format(format, ...)
end

--- A no-op: `local _ENV = env` installs an environment lexically.
-- @param env Unused.
-- @param level Unused.
function M.install_environment(env, level)
end

--- The environment of a running function: the value of its _ENV
-- upvalue, or nil when it has none.
--
-- Needs the debug library, and raises without it. A chunk asking for
-- its own environment can use defining_environment, which does not.
-- @param level Counted as for error(): 1 is the function that calls
--   environment_of.
-- @return The environment table, or nil.
function M.environment_of(level)
  require_debug(getinfo, 'getinfo', 'environment_of')
  require_debug(getupvalue, 'getupvalue', 'environment_of')
  local info = getinfo(level + 1, 'f')
  local index = 1
  while true do
    local name, value = getupvalue(info.func, index)
    if name == nil then return nil end
    if name == '_ENV' then return value end
    index = index + 1
  end
end

--- The environment of the chunk that defines `read_env`: the table
-- `_ENV` names there, which `read_env` returns. Unlike
-- environment_of, it needs no debug library.
-- @param read_env A function written `function() return _ENV end` in
--   the chunk whose environment is wanted.
-- @return The chunk's environment table.
function M.defining_environment(read_env)
  return read_env()
end

--- The number of fixed parameters a function declares and whether it
-- is variadic, as debug.getinfo(f, 'u') reports them. Raises where the
-- host left debug.getinfo out.
-- @param func The function to inspect.
-- @return The fixed parameter count and whether the function is
--   variadic.
function M.function_parameters(func)
  require_debug(getinfo, 'getinfo', 'function_parameters')
  local info = getinfo(func, 'u')
  return info.nparams, info.isvararg
end

--- The length of a value, as # computes it.
-- @param value A string, table, or object with __len.
-- @return The length.
function M.len(value)
  return #value
end

-- 5.2's table.unpack reads elements raw; 5.3's reads them through
-- __index, which the 5.3 layer gets by using table.unpack directly.
M.unpack = portable.make_unpack(table.unpack, M.len)

-- bit32 is standard in 5.2 and present in 5.3 only when it is built
-- with LUA_COMPAT_BITLIB; the 5.3 layer replaces these anyway.
local bit32_library =
    portable.optional_global(function() return bit32 end)
if bit32_library then
  -- The operands are reduced first because how bit32 converts a number
  -- too large for 32 bits depends on how the interpreter was built.
  local TWO_32 = 4294967296
  M.band = function(a, b)
    return bit32_library.band(a % TWO_32, b % TWO_32)
  end
  M.bor = function(a, b)
    return bit32_library.bor(a % TWO_32, b % TWO_32)
  end
  M.bxor = function(a, b)
    return bit32_library.bxor(a % TWO_32, b % TWO_32)
  end
  M.bnot = function(a)
    return bit32_library.bnot(a % TWO_32)
  end
  M.lshift = function(a, n)
    if n >= 32 or n <= -32 then return 0 end
    return bit32_library.lshift(a % TWO_32, n)
  end
  M.rshift = function(a, n)
    if n >= 32 or n <= -32 then return 0 end
    return bit32_library.rshift(a % TWO_32, n)
  end
end

return M
