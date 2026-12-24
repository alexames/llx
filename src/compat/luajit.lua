-- Copyright 2026 Alexander Ames <Alexander.Ames@gmail.com>

--- The llx.compat layer for LuaJIT: Lua 5.1's, with the bitwise
-- operations taken from LuaJIT's `bit` library and doubles encoded
-- through the FFI.
--
-- Loaded only on LuaJIT.
--
-- @module llx.compat.luajit

local bit = require 'bit'

local lua51 = require 'llx.compat.lua51'

local M = {}
for name, value in pairs(lua51) do
  M[name] = value
end

local getinfo = lua51.optional_global(function() return debug.getinfo end)

local TWO_32 = 4294967296

-- The bit library returns signed 32-bit results; llx.compat promises
-- unsigned ones on every 32-bit layer.
local function unsigned(value)
  return value % TWO_32
end

-- The operands are reduced first because the bit library leaves its
-- result undefined for a number beyond +/-2^51.
function M.band(a, b) return unsigned(bit.band(a % TWO_32, b % TWO_32)) end
function M.bor(a, b) return unsigned(bit.bor(a % TWO_32, b % TWO_32)) end
function M.bxor(a, b) return unsigned(bit.bxor(a % TWO_32, b % TWO_32)) end
function M.bnot(a) return unsigned(bit.bnot(a % TWO_32)) end

-- bit.lshift and bit.rshift reduce the count modulo 32; the portable
-- versions treat 32 or more as shifting every bit out, and so do these.
function M.lshift(a, n)
  if n < 0 then return M.rshift(a, -n) end
  if n >= 32 then return 0 end
  return unsigned(bit.lshift(a % TWO_32, n))
end

function M.rshift(a, n)
  if n < 0 then return M.lshift(a, -n) end
  if n >= 32 then return 0 end
  return unsigned(bit.rshift(a % TWO_32, n))
end

--- Compares two values as Lua 5.3+ does; `==` itself compares cdata,
-- such as the 64-bit integers `1LL` and `1ULL`.
function M.equals(a, b)
  if type(a) == 'cdata' or type(b) == 'cdata' then return a == b end
  return lua51.equals(a, b)
end

--- The number of fixed parameters a function declares and whether it
-- is variadic, which LuaJIT's debug.getinfo(f, 'u') reports as Lua
-- 5.2's does. Raises where the host left debug.getinfo out.
-- @param func The function to inspect.
-- @return The fixed parameter count and whether the function is
--   variadic.
function M.function_parameters(func)
  if not getinfo then
    error('llx.compat.function_parameters needs debug.getinfo', 2)
  end
  local info = getinfo(func, 'u')
  return info.nparams, info.isvararg
end

local ffi_loaded, ffi = pcall(require, 'ffi')
if ffi_loaded and ffi.abi('le') then
  local box = ffi.new('double[1]')
  function M.pack_double(value)
    box[0] = value
    return ffi.string(box, 8)
  end
end

return M
