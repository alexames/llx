-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local compat = require 'llx.compat'
local core = require 'llx.core'
local environment = require 'llx.environment'

local _ENV, _M = environment.create_module_environment()

local identifier_pattern = '^[%a_][%w_]*$'

local reserved_words = {
  ['and'] = true, ['break'] = true, ['do'] = true, ['else'] = true,
  ['elseif'] = true, ['end'] = true, ['false'] = true, ['for'] = true,
  ['function'] = true, ['goto'] = true, ['if'] = true, ['in'] = true,
  ['local'] = true, ['nil'] = true, ['not'] = true, ['or'] = true,
  ['repeat'] = true, ['return'] = true, ['then'] = true, ['true'] = true,
  ['until'] = true, ['while'] = true,
}

--- Checks if a string can be a bare key in a table constructor.
-- @param s The string to check
-- @return true if the string is a valid identifier, false otherwise
local function is_identifier(s)
  return type(s) == 'string'
         and string.find(s, identifier_pattern) ~= nil
         and not reserved_words[s]
end

-- The tables being represented further up the stack.
local in_progress = {}

--- Converts a table to its string representation.
-- @param value The table to represent
-- @return A string representation of the table
local function repr_table(value)
  local parts = {}
  local lower_range = 1
  local upper_range = compat.len(value)
  for i=lower_range, upper_range do
    parts[#parts + 1] = repr(value[i])
  end
  for k, v in compat.pairs(value) do
    if type(k) == 'number'
       and math.floor(k) == k
       and k >= lower_range
       and k <= upper_range then
      -- Do nothing, covered above.
    else
      if is_identifier(k) then
        parts[#parts + 1] = k .. '=' .. repr(v)
      else
        parts[#parts + 1] = '[' .. repr(k) .. ']=' .. repr(v)
      end
    end
  end
  return '{' .. table.concat(parts, ',') .. '}'
end

--- Converts a value to its string representation.
-- @param value The value to represent
-- @return A string representation of the value
function repr(value)
  local type_of_value = type(value)
  if type_of_value == 'nil' then
    return 'nil'
  elseif type_of_value == 'number' then
    return value
  elseif type_of_value == 'boolean' then
    if value then return 'true' else return 'false' end
  elseif type_of_value == 'string' then
    return compat.format('%q', value)
  elseif type_of_value == 'table' then
    local __repr = core.getmetafield(value, '__repr')
    -- A table inside itself has no constructor that builds it.
    if in_progress[value] then return '{...}' end
    in_progress[value] = true
    local ok, result = pcall(__repr or repr_table, value)
    in_progress[value] = nil
    if not ok then error(result, 0) end
    return result
  else
    return type_of_value
  end
end

return _M
