-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local compat = require 'llx.compat'
local environment = require 'llx.environment'
local getmetafield = require 'llx.core' . getmetafield
local SchemaConstraintFailureException =
    require 'llx.exceptions.schema_exception'
      .SchemaConstraintFailureException

local _ENV, _M = environment.create_module_environment()

String = string

local metatable = {}

function metatable:__call(v)
  return v and tostring(v) or ''
end;

function metatable:__tostring()
  return 'String'
end

String.__name = 'String'

function String:__isinstance(v)
  return type(v) == 'string'
end

function String:__validate(schema, path, level, check_field)
  if schema.min_length then
    if #self < schema.min_length then
      local failure_reason = compat.format(
          'expected string with minimum length of %s, got string of length %s',
           schema.min_length, #self)
      return false, SchemaConstraintFailureException(
          path, failure_reason, level + 1)
    end
  end
  if schema.max_length then
    if #self > schema.max_length then
      local failure_reason = compat.format(
          'expected string with maximum length of %s, got string of length %s',
           schema.max_length, #self)
      return false, SchemaConstraintFailureException(
          path, failure_reason, level + 1)
    end
  end
  if schema.pattern then
    if not self:find(schema.pattern) then
      local failure_reason = compat.format(
          'expected string that matched pattern `%s`, got %s',
           schema.pattern, self)
      return false, SchemaConstraintFailureException(
          path, failure_reason, level + 1)
    end
  end
  return true
end

function String:join(t)
  local parts = {}
  for i = 1, compat.len(t) do
    parts[i] = tostring(t[i])
  end
  return table.concat(parts, self)
end

function String:empty()
  return #self == 0
end

function String:startswith(start)
   return self:sub(1, #start) == start
end

function String:endswith(ending)
   return ending == "" or self:sub(-#ending) == ending
end

--- Escapes Lua pattern special characters in a string.
-- @param s The string to escape
-- @return A string safe for use in pattern matching functions
local function escape_pattern(s)
  local escaped = s:gsub('[%(%)%.%%%+%-%*%?%[%]%^%$]', '%%%0')
  -- Lua 5.1 ends a pattern at an embedded zero, which it writes as %z.
  return (escaped:gsub('%z', '%%z'))
end

--- Splits a string by a plain-text delimiter.
-- Returns a list of substrings. When no delimiter is given, splits on
-- whitespace and discards empty parts. An empty delimiter raises.
-- @param delim Delimiter string (default: whitespace)
-- @return A List of substrings
-- @usage
-- ('a,b,c'):split(',')  -- returns {'a', 'b', 'c'}
-- ('hello world'):split()  -- returns {'hello', 'world'}
function String:split(delim)
  local List = require('llx.types.list').List
  if delim == nil then
    local result = List{}
    for word in self:gmatch('%S+') do
      result[#result + 1] = word
    end
    return result
  end
  if delim == '' then error('split: empty delimiter', 2) end
  local result = List{}
  local pos = 1
  while true do
    local s, e = self:find(delim, pos, true)
    if s == nil then
      result[#result + 1] = self:sub(pos)
      break
    end
    result[#result + 1] = self:sub(pos, s - 1)
    pos = e + 1
  end
  return result
end

--- Removes leading and trailing whitespace from a string.
-- @return The trimmed string
-- @usage ('  hello  '):trim()  -- returns 'hello'
function String:trim()
  return String.rtrim(String.ltrim(self))
end

--- Removes leading whitespace from a string.
-- @return The left-trimmed string
function String:ltrim()
  return self:match('^%s*(.*)')
end

--- Removes trailing whitespace from a string.
-- @return The right-trimmed string
function String:rtrim()
  return self:match('^.*%S') or ''
end

--- Checks whether a string contains a plain-text substring.
-- @param sub The substring to search for (plain text, not a pattern)
-- @return true if the substring is found, false otherwise
-- @usage ('hello world'):contains('world')  -- returns true
function String:contains(sub)
  return self:find(sub, 1, true) ~= nil
end

--- Replaces occurrences of a plain-text substring.
-- Unlike gsub, this performs literal string replacement (no patterns).
-- @param old The substring to find (plain text)
-- @param new The replacement string
-- @param count Maximum number of replacements (default: all)
-- @return The string with replacements applied
-- @usage ('a.b.c'):replace('.', '-')  -- returns 'a-b-c'
function String:replace(old, new, count)
  local escaped = escape_pattern(old)
  -- '%' is special in a replacement string, and Lua versions disagree on
  -- a stray one; doubling it makes the replacement literal.
  local replacement = tostring(new):gsub('%%', '%%%%')
  local result = self:gsub(escaped, replacement, count)
  return result
end

--- Pads a string on the left to reach a given width.
-- @param width Target width
-- @param fill Fill character (default: space)
-- @return The padded string
function String:pad_left(width, fill)
  fill = fill or ' '
  if #self >= width then return self end
  return fill:rep(width - #self) .. self
end

--- Pads a string on the right to reach a given width.
-- @param width Target width
-- @param fill Fill character (default: space)
-- @return The padded string
function String:pad_right(width, fill)
  fill = fill or ' '
  if #self >= width then return self end
  return self .. fill:rep(width - #self)
end

--- Centers a string within a given width.
-- @param width Target width
-- @param fill Fill character (default: space)
-- @return The centered string
function String:center(width, fill)
  fill = fill or ' '
  if #self >= width then return self end
  local total_pad = width - #self
  local left_pad = math.floor(total_pad / 2)
  local right_pad = total_pad - left_pad
  return fill:rep(left_pad) .. self .. fill:rep(right_pad)
end

--- Capitalizes the first character of a string.
-- @return The string with first character uppercased
function String:capitalize()
  if #self == 0 then return self end
  return self:sub(1, 1):upper() .. self:sub(2)
end

--- Splits a string into a list of words (whitespace-separated).
-- @return A List of words
function String:words()
  local List = require('llx.types.list').List
  local result = List{}
  for word in self:gmatch('%S+') do
    result[#result + 1] = word
  end
  return result
end

--- Splits a string into a list of lines.
-- @return A List of lines
function String:lines()
  local List = require('llx.types.list').List
  local result = List{}
  local pos = 1
  while true do
    local s = self:find('\n', pos, true)
    if s == nil then
      result[#result + 1] = self:sub(pos)
      break
    end
    result[#result + 1] = self:sub(pos, s - 1)
    pos = s + 1
  end
  return result
end

--- Counts non-overlapping occurrences of a plain-text substring.
-- The empty string occurs before, between and after the characters.
-- @param sub The substring to count
-- @return The number of occurrences
function String:count(sub)
  if sub == '' then return #self + 1 end
  local n = 0
  local pos = 1
  while true do
    local s, e = self:find(sub, pos, true)
    if s == nil then break end
    n = n + 1
    pos = e + 1
  end
  return n
end

--- Truncates a string to a maximum length, appending a suffix.
-- @param max_len Maximum length of the result (including suffix)
-- @param suffix Suffix to append when truncated (default: '...')
-- @return The truncated string
function String:truncate(max_len, suffix)
  if #self <= max_len then return self end
  suffix = suffix or '...'
  -- No room for the suffix: cut the text alone.
  if max_len < #suffix then return self:sub(1, math.max(max_len, 0)) end
  return self:sub(1, max_len - #suffix) .. suffix
end

--- Splits a string into words by separating on camelCase boundaries,
-- underscores, hyphens, and spaces. Returns lowercased words.
-- @return A table of lowercased word strings
local function split_words(s)
  -- Insert a separator before uppercase letters that follow lowercase or
  -- before the last letter of a consecutive uppercase run
  -- (e.g. HTMLParser -> HTML_Parser)
  local spaced = s:gsub('(%u+)(%u%l)', '%1 %2')
  spaced = spaced:gsub('(%l)(%u)', '%1 %2')
  local words = {}
  for word in spaced:gmatch('[%w]+') do
    words[#words + 1] = word:lower()
  end
  return words
end

--- Converts a string to snake_case.
-- @return The snake_cased string
function String:snake_case()
  return table.concat(split_words(self), '_')
end

--- Converts a string to camelCase.
-- @return The camelCased string
function String:camel_case()
  local words = split_words(self)
  for i = 2, #words do
    words[i] = words[i]:sub(1, 1):upper() .. words[i]:sub(2)
  end
  return table.concat(words)
end

--- Converts a string to kebab-case.
-- @return The kebab-cased string
function String:kebab_case()
  return table.concat(split_words(self), '-')
end

--- Escapes Lua pattern special characters in a string.
-- @return A string safe for use in pattern matching functions
function String:escape_pattern()
  return escape_pattern(self)
end

--- Returns true if the string is non-empty and contains only letters.
-- @return boolean
function String:is_alpha()
  return #self > 0 and self:find('^%a+$') ~= nil
end

--- Returns true if the string is non-empty and contains only digits.
-- @return boolean
function String:is_digit()
  return #self > 0 and self:find('^%d+$') ~= nil
end

--- Returns true if the string is non-empty and contains
-- only letters and digits.
-- @return boolean
function String:is_alnum()
  return #self > 0 and self:find('^%w+$') ~= nil
end

--- Returns true if the string is non-empty and contains only whitespace.
-- @return boolean
function String:is_space()
  return #self > 0 and self:find('^%s+$') ~= nil
end

--- Substitutes ${name} placeholders with values from a table.
-- Unmatched placeholders are left unchanged.
-- @param vars Table mapping names to values
-- @return The interpolated string
function String:template(vars)
  return (self:gsub('%$%{([%w_]+)%}', function(key)
    local v = vars[key]
    if v ~= nil then return tostring(v) end
  end))
end

--- Moves the first n characters to the end; a negative n rotates right.
-- The named form of `str << n`, for a Lua without the operator.
-- @param n Number of characters
-- @return The rotated string
function String:rotate_left(n)
  if #self == 0 then return self end
  n = n % #self
  return self:sub(n + 1) .. self:sub(1, n)
end

--- Moves the last n characters to the front; a negative n rotates left.
-- The named form of `str >> n`.
-- @param n Number of characters
-- @return The rotated string
function String:rotate_right(n)
  return String.rotate_left(self, -n)
end

function String:__index(i, v)
  return self:sub(i, i)
end

local string_metatable = getmetatable('')

-- This runs for every `s:method()` call in the whole program, so what it
-- uses is captured here: a name left global would be looked up through
-- the module environment, several function calls away, each time.
local type, string, sub = type, string, string.sub

function string_metatable.__index(s, k)
  if type(k) == 'number' then
    return sub(s, k, k)
  end
  return string[k]
end

-- Before Lua 5.4, arithmetic on numeric strings is built into the VM, so
-- these are reached only for a string that is not a numeral. Since 5.4 the
-- string metatable implements that arithmetic, and without the numeral
-- check these would change what `'10' * 2` means for the whole program.
function string_metatable.__unm(str)
  local number = tonumber(str)
  if number then return -number end
  return string.reverse(str)
end

function string_metatable.__mul(a, b)
  local x, y = tonumber(a), tonumber(b)
  if x and y then return x * y end
  -- The left operand's metamethod runs first, so an object on the right
  -- gets its own multiplication from here.
  if type(b) ~= 'string' and type(b) ~= 'number' then
    local __mul = getmetafield(b, '__mul')
    if __mul then return __mul(a, b) end
  end
  if type(a) == 'number' then a, b = b, a end
  return string.rep(a, b)
end

function string_metatable:__shl(n)
  return String.rotate_left(self, n)
end

function string_metatable:__shr(n)
  return String.rotate_right(self, n)
end

function string_metatable:__call(state, control)
  control = (control or 0) + 1
  if control <= #self then return control, self:sub(control, control) end
end

function metatable:__repr() return 'String' end

setmetatable(String, metatable)

return _M
