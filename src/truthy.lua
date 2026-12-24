-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local compat = require 'llx.compat'
local core = require 'llx.core'
local environment = require 'llx.environment'

local _ENV, _M = environment.create_module_environment()

-- Whether a table presents any entries: a collection keeps its own in
-- an inner table, and answers for them through __pairs or __len.
local function has_entries(value)
  if core.getmetafield(value, '__len')
      and not core.getmetafield(value, '__pairs') then
    return compat.len(value) > 0
  end
  local iterator, state, control = compat.pairs(value)
  return iterator(state, control) ~= nil
end

local truthy_table = {
  ['nil']      = function(value) return false              end,
  ['boolean']  = function(value) return value              end,
  ['number']   = function(value) return value ~= 0         end,
  ['string']   = function(value) return #value > 0         end,
  ['function'] = function(value) return true               end,
  ['table']    = has_entries,
  ['thread']   = function(value) return true               end,
  ['userdata'] = function(value) return true               end,
  -- A LuaJIT number such as 0LL; any other cdata differs from 0.
  ['cdata']    = function(value) return value ~= 0         end,
}

--- Checks if a value is truthy (not nil, false, 0, or empty).
-- @param o The value to check
-- @return true if the value is truthy, false otherwise
function truthy(o)
  return truthy_table[type(o)](o)
end

--- Checks if a value is falsey (nil, false, 0, or empty).
-- @param o The value to check
-- @return true if the value is falsey, false otherwise
function falsey(o)
  return not truthy(o)
end

return _M
