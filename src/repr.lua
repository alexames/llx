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
function is_identifier(s)
  return type(s) == 'string'
         and string.find(s, identifier_pattern) ~= nil
         and not reserved_words[s]
end

-- Represents a number so that reading it back gives the same one.
local function repr_number(value)
  if value ~= value then return '0/0' end
  if value == math.huge then return '1/0' end
  if value == -math.huge then return '-1/0' end
  local text = tostring(value)
  if tonumber(text) == value then return text end
  text = compat.format('%.17g', value)
  if compat.has_integer_subtype and not string.find(text, '[.e]') then
    -- Keep a whole float from reading back as an integer.
    text = text .. '.0'
  end
  return text
end

-- The tables being represented further up the stack; nil while no
-- table is. A __repr may yield, so each coroutine has its own.
local get_in_progress, set_in_progress = compat.coroutine_variable()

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

-- Represents a table, through its __repr if it has one.
local function repr_object(value, in_progress)
  local __repr = core.getmetafield(value, '__repr')
  -- A table inside itself has no constructor that builds it.
  if in_progress[value] then return '{...}' end
  in_progress[value] = true
  local result = (__repr or repr_table)(value)
  in_progress[value] = nil
  return result
end

--- Converts a value to its string representation.
-- @param value The value to represent
-- @return A string representation of the value
function repr(value)
  local type_of_value = type(value)
  if type_of_value == 'nil' then
    return 'nil'
  elseif type_of_value == 'number' then
    return repr_number(value)
  elseif type_of_value == 'boolean' then
    if value then return 'true' else return 'false' end
  elseif type_of_value == 'string' then
    return compat.format('%q', value)
  elseif type_of_value == 'table' then
    local in_progress = get_in_progress()
    if in_progress then return repr_object(value, in_progress) end
    -- Only the outermost table is protected, so that an error drops
    -- every mark: Lua limits how deeply pcalls nest.
    in_progress = {}
    set_in_progress(in_progress)
    local ok, result = pcall(repr_object, value, in_progress)
    set_in_progress(nil)
    if not ok then error(result, 0) end
    return result
  else
    return type_of_value
  end
end

return _M
