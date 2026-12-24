-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local compat = require 'llx.compat'
local environment = require 'llx.environment'
local Number = require 'llx.types.number' . Number

local _ENV, _M = environment.create_module_environment()

Float = {}

Float.__name = 'Float'

function Float:__isinstance(v)
  return compat.math_type(v) == 'float'
end

Float.__validate = Number.__validate

local metatable = {}

--- Converts a value to a float; one that is not numeric gives nil, as
-- Number does.
function metatable:__call(v)
  if v == nil or v == false then
    return 0.0
  elseif v == true then
    return 1.0
  else
    local number = tonumber(v)
    return number and number + 0.0
  end
end

function metatable:__tostring()
  return 'Float'
end

function metatable:__repr() return 'Float' end

setmetatable(Float, metatable)

return _M
