-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local environment = require 'llx.environment'
local core = require 'llx.core'
local ValueException =
    require 'llx.exceptions.value_exception' . ValueException

local _ENV, _M = environment.create_module_environment()

local getmetafield =core.getmetafield

local TWO_63 = 2 ^ 63

--- Converts a value to an integer: what its `__tointeger` metafield
-- returns, or the number rounded down.
-- @param value A number, a string holding one, or an object with
--   `__tointeger`
-- @return The integer. A number outside the range of a 64-bit integer,
--   infinities and NaN included, raises ValueException.
function tointeger(value)
  local __tointeger = getmetafield(value, '__tointeger')
  local converted = __tointeger and __tointeger(value)
  if converted then return converted end
  -- tonumber reads an integer exactly, where math.floor would go through
  -- a float.
  if type(value) == 'string' then value = tonumber(value) or value end
  local result = math.floor(value)
  if not (result >= -TWO_63 and result < TWO_63) then
    error(ValueException(
      'number has no integer representation: ' .. tostring(value), 2))
  end
  return result
end

return _M
