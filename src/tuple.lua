
local compat = require 'llx.compat'
local class_module  = require 'llx.class'
local environment = require 'llx.environment'
local exceptions = require 'llx.exceptions'
local hash = require 'llx.hash'

local _ENV, _M = environment.create_module_environment()

local class  = class_module.class

Tuple = class 'Tuple' {
  __init = function(self, t)
    local values = {}
    rawset(self, '__values', values)
    for i=1, compat.len(t) do
      values[i] = t[i]
    end
  end,

  unpack = function(self)
    return compat.unpack(self)
  end,

  __index = function(self, key)
    return Tuple.__defaultindex(self, key) or self.__values[key]
  end,

  __len = function(self, key)
    return #self.__values
  end,

  __eq = function(self, other)
    if compat.len(self) ~= compat.len(other) then
      return false
    end
    for i=1, compat.len(self) do
      if not compat.equals(self[i], other[i]) then
        return false
      end
    end
    return true
  end,

  __lt = function(self, other)
    local len = math.min(compat.len(self), compat.len(other))
    for i = 1, len do
      if self[i] < other[i] then return true end
      if other[i] < self[i] then return false end
    end
    return compat.len(self) < compat.len(other)
  end,

  __le = function(self, other)
    return not (other < self)
  end,

  __hash = function(self, result)
    for i=1, compat.len(self) do
      result = hash.hash_value(i, result)
      result = hash.hash_value(self[i], result)
    end
    return result
  end,

  __newindex = function(self, k, v)
    -- Mirror Python: subscript assignment on an immutable sequence is a
    -- TypeError; setting an attribute that doesn't exist is an AttributeError.
    if type(k) == 'number' then
      error(exceptions.TypeError(
        "'Tuple' object does not support item assignment"))
    end
    error(exceptions.AttributeError(
      "'Tuple' object has no attribute '" .. tostring(k) .. "'"))
  end,

  __tostring = function(self)
    local parts = {}
    for i = 1, compat.len(self) do
      parts[i] = tostring(self[i])
    end
    return 'Tuple{' .. table.concat(parts, ',') .. '}'
  end,
}

return _M
