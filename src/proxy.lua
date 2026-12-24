-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local compat = require 'llx.compat'
local environment = require 'llx.environment'

local _ENV, _M = environment.create_module_environment()

local proxy_metatable

-- The raw key the wrapped value is stored under, which no caller can name.
local VALUE = {}

local function tovalue(v)
  if getmetatable(v) == proxy_metatable then return rawget(v, VALUE) end
  return v
end

-- One metatable shared by every proxy: Lua 5.1 compares two tables
-- through __eq, __lt or __le only when both metatables hold the same
-- function, so a metatable per proxy would make proxy < proxy raise.
proxy_metatable = compat.add_integer_operator_metamethods({
  __add      = function(a, b)    return tovalue(a) +  tovalue(b) end;
  __sub      = function(a, b)    return tovalue(a) -  tovalue(b) end;
  __mul      = function(a, b)    return tovalue(a) *  tovalue(b) end;
  __div      = function(a, b)    return tovalue(a) /  tovalue(b) end;
  __mod      = function(a, b)    return tovalue(a) %  tovalue(b) end;
  __pow      = function(a, b)    return tovalue(a) ^  tovalue(b) end;
  __unm      = function(a)       return -tovalue(a)              end;
  __concat   = function(a, b)    return tovalue(a) .. tovalue(b) end;
  __len      = function(t)       return compat.len(tovalue(t))            end;
  __pairs    = function(t)
    local value = tovalue(t)
    if type(value) == 'table' then return compat.pairs(value) end
    -- Only a table has entries; hash and truthy read the proxy itself.
    return next, t, nil
  end;
  __eq       = function(a, b)    return tovalue(a) == tovalue(b) end;
  __lt       = function(a, b)    return tovalue(a) <  tovalue(b) end;
  __le       = function(a, b)    return tovalue(a) <= tovalue(b) end;
  __index    = function(t, k)    return tovalue(t)[k]            end;
  __newindex = function(t, k, v)        tovalue(t)[k] = v        end;
  __call     = function(t, ...)  return tovalue(t)(...)          end;
  __tostring = function(t)       return tostring(tovalue(t))     end;
}, tovalue)

--- Creates a proxy object that wraps a value and forwards operations.
-- @param value The value to wrap in a proxy
-- @return A proxy object that forwards all operations to the wrapped value
function Proxy(value)
  return setmetatable({[VALUE] = value}, proxy_metatable)
end

--- Sets the value wrapped by a proxy object.
-- @param proxy The proxy object
-- @param value The new value to store in the proxy
function set_proxy_value(proxy, value)
  rawset(proxy, VALUE, value)
end

--- Extracts the value wrapped by a proxy object.
-- @param proxy The proxy object
-- @return The value stored in the proxy
function extract_proxy_value(proxy)
  return rawget(proxy, VALUE)
end

return _M
