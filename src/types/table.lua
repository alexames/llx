-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local compat = require 'llx.compat'
local environment = require 'llx.environment'
local ExceptionGroup = require 'llx.exceptions.exception_group' . ExceptionGroup
local getmetafield = require 'llx.core' . getmetafield
local SchemaMissingFieldException =
  require 'llx.exceptions.schema_exception'
    .SchemaMissingFieldException

local _ENV, _M = environment.create_module_environment()

Table = table

-- Save a reference to the original table.concat before it is overridden below.
local builtin_concat = table.concat

Table.__name = 'Table';

function Table:__isinstance(v)
  return type(v) == 'table'
end

local function contains(list, value)
  for i=1, compat.len(list) do
    local element = list[i]
    if value == element then
      return true
    end
  end
  return false
end

function Table:__validate(schema, path, level, check_field)
  local properties = schema.properties
  local required = schema.required
  local exception_list = {}
  if properties then
    for key, property in compat.pairs(properties) do
      local value = self[key]
      if value == nil then
        if required and contains(required, key) then
          Table.insert(exception_list,
                       SchemaMissingFieldException(path, key, level + 1))
        end
      else
        Table.insert(path, key)
        local successful, exception =
            check_field(property, value, path, level + 1)
        if not successful then
          Table.insert(exception_list, exception)
        end
        Table.remove(path)
      end
    end
    if #exception_list > 0 then
      return false, ExceptionGroup(exception_list, level + 1)
    end
  end
  return true
end

local table_instance_metatable = {
  __index = Table,

  __call = function(self, state, control)
    control = next(self, control)
    if control == nil then return nil end
    return control, self[control]
  end,
}

local metatable = {}

function metatable:__call(tbl)
  return setmetatable(tbl or {}, table_instance_metatable)
end

function metatable.__tostring()
  return 'Table'
end

function Table:remove_if(predicate)
  local j = 1
  local size = #self
  for i=1, size do
    if not predicate(self[i]) then
      if (i ~= j) then
        self[j] = self[i]
        self[i] = nil
      end
      j = j + 1
    else
      self[i] = nil
    end
  end
  return self
end

function Table:get_or_insert_lazy(k, default_func)
  local v = self[k]
  if v == nil then
    v = default_func()
    self[k] = v
  end
  return v
end

function Table:get_or_insert(k, default)
  local v = self[k]
  if v == nil then
    v = default
    self[k] = v
  end
  return v
end

function Table:copy(destination)
  local destination = destination or {}
  for k, v in compat.pairs(self) do
    destination[k] = v
  end
  return destination
end

function Table:deepcopy(destination)
  destination = destination or {}
  local visited = {}

  local function deepcopy_helper(src, dst)
    -- A class is a type, not data: its proxy is its own metatable.
    if type(src) ~= 'table' or rawequal(getmetatable(src), src) then
      return src
    end

    -- Handle circular references
    if visited[src] then
      return visited[src]
    end

    visited[src] = dst

    -- Copy the raw fields, not what __pairs presents, and past any
    -- __newindex.
    for k, v in next, src do
      rawset(dst, k, deepcopy_helper(v, {}))
    end

    -- Preserve metatable so typed objects retain their type after deep copy.
    local mt = compat.raw_getmetatable(src)
    if mt then
      setmetatable(dst, mt)
    end

    return dst
  end

  return deepcopy_helper(self, destination)
end

function Table:apply(xform)
  for k, v in compat.pairs(self) do
    self[k] = xform(v)
  end
end

function Table:find(value)
  for k, v in compat.pairs(self) do
    if v == value then
      return k, v
    end
  end
end

function Table:find_if(predicate)
  for k, v in compat.pairs(self) do
    if predicate(k, v) then
      return k, v
    end
  end
end

function Table:ifind(value, init)
  for i=init or 1, compat.len(self) do
    if self[i] == value then
      return i, value
    end
  end
end

function Table:ifind_if(predicate, init)
  for i=init or 1, compat.len(self) do
    if predicate(i, self[i]) then
      return i, self[i]
    end
  end
end

function Table:insert_unique(value)
  if not self:ifind(value) then
    self:insert(value)
  end
end

--- Returns a List of all keys in the table.
-- @return List of keys
-- @usage Table.keys({a=1, b=2})  -- returns List{'a', 'b'}
function Table:keys()
  local List = require('llx.types.list').List
  local result = List{}
  for k in compat.pairs(self) do
    result[#result + 1] = k
  end
  return result
end

--- Returns a List of {key, value} pairs.
-- @return List of Lists, each containing {key, value}
-- @usage Table.entries({a=1})  -- returns List{List{'a', 1}}
function Table:entries()
  local List = require('llx.types.list').List
  local result = List{}
  for k, v in compat.pairs(self) do
    result[#result + 1] = List{k, v}
  end
  return result
end

--- Constructs a table from a list of {key, value} pairs.
-- Inverse of entries.
-- @param pairs_list A list of {key, value} tables
-- @return A new table
-- @usage Table.from_entries({{'a', 1}, {'b', 2}})  -- returns {a=1, b=2}
function Table.from_entries(pairs_list)
  local result = {}
  for i = 1, compat.len(pairs_list) do
    local pair = pairs_list[i]
    result[pair[1]] = pair[2]
  end
  return result
end

--- Shallow-merges multiple tables into a new table.
-- Later tables overwrite earlier ones for duplicate keys.
-- Does not modify any input table.
-- @param ... Tables to merge
-- @return A new merged table
-- @usage Table.merge({a=1}, {b=2}, {a=3})  -- returns {a=3, b=2}
function Table.merge(...)
  local result = {}
  for i = 1, select('#', ...) do
    local t = select(i, ...)
    for k, v in compat.pairs(t) do
      result[k] = v
    end
  end
  return result
end

--- Returns a new table containing only the specified keys.
-- @param keys_list A list of keys to include
-- @return A new table with only those keys
-- @usage Table.pick({a=1, b=2, c=3}, {'a', 'c'})  -- returns {a=1, c=3}
function Table:pick(keys_list)
  local result = {}
  for i = 1, compat.len(keys_list) do
    local k = keys_list[i]
    if self[k] ~= nil then
      result[k] = self[k]
    end
  end
  return result
end

--- Returns a new table excluding the specified keys.
-- @param keys_list A list of keys to exclude
-- @return A new table without those keys
-- @usage Table.omit({a=1, b=2, c=3}, {'b'})  -- returns {a=1, c=3}
function Table:omit(keys_list)
  local exclude = {}
  for i = 1, compat.len(keys_list) do
    exclude[keys_list[i]] = true
  end
  local result = {}
  for k, v in compat.pairs(self) do
    if not exclude[k] then
      result[k] = v
    end
  end
  return result
end

--- Swaps keys and values in a table.
-- @return A new table with keys and values swapped
-- @usage Table.invert({a='x', b='y'})  -- returns {x='a', y='b'}
function Table:invert()
  local result = {}
  for k, v in compat.pairs(self) do
    result[v] = k
  end
  return result
end

--- Counts the total number of key-value pairs in a table.
-- Unlike #, this counts all keys (not just the array portion).
-- @return The number of key-value pairs
-- @usage Table.size({a=1, b=2})  -- returns 2
function Table:size()
  local n = 0
  for _ in compat.pairs(self) do
    n = n + 1
  end
  return n
end

--- Checks whether a table has no keys.
-- @return true if the table is empty, false otherwise
-- @usage Table.is_empty({})  -- returns true
function Table:is_empty()
  return next(self) == nil
end

--- Returns a new table with all keys transformed by a function.
-- @param f A function applied to each key
-- @return A new table with transformed keys
function Table:map_keys(f)
  local result = {}
  for k, v in compat.pairs(self) do
    result[f(k)] = v
  end
  return result
end

--- Returns a new table with all values transformed by a function.
-- @param f A function applied to each value
-- @return A new table with transformed values
function Table:map_values(f)
  local result = {}
  for k, v in compat.pairs(self) do
    result[k] = f(v)
  end
  return result
end

--- Merges default values into a table, only filling missing keys.
-- Returns a new table; does not modify inputs.
-- @param t The primary table
-- @param ... Default tables (earlier takes precedence)
-- @return A new table with defaults filled in
function Table.defaults(t, ...)
  local result = {}
  for k, v in compat.pairs(t) do result[k] = v end
  for i = 1, select('#', ...) do
    local defaults = select(i, ...)
    for k, v in compat.pairs(defaults) do
      if result[k] == nil then
        result[k] = v
      end
    end
  end
  return result
end

--- Deep structural equality comparison for two tables.
-- @param a First table
-- @param b Second table
-- @return true if both tables have the same structure and values
function Table.deep_equal(a, b)
  -- The pairs being compared further up: meeting one again means the
  -- structures have cycled together without differing.
  local comparing = {}

  local function equal(a, b)
    if a == b then return true end
    if type(a) ~= 'table' or type(b) ~= 'table' then return false end

    local others = comparing[a]
    if others == nil then
      others = {}
      comparing[a] = others
    end
    if others[b] then return true end
    others[b] = true

    for k, v in compat.pairs(a) do
      if not equal(v, b[k]) then return false end
    end
    for k in compat.pairs(b) do
      if a[k] == nil then return false end
    end
    return true
  end

  return equal(a, b)
end

--- Safely accesses a nested value via a list of keys.
-- Returns nil if any intermediate key is missing or not a table.
-- @param t The table to access
-- @param path A list of keys forming the path
-- @return The value at the path, or nil
function Table.get_in(t, path)
  local current = t
  for i = 1, compat.len(path) do
    if type(current) ~= 'table' then return nil end
    current = current[path[i]]
  end
  return current
end

--- Sets a value at a nested path, creating intermediate tables
-- as needed. Mutates t.
-- @param t The root table
-- @param path A non-empty list of keys forming the path
-- @param value The value to set at the path
-- @return t (for chaining)
function Table.set_in(t, path, value)
  assert(compat.len(path) > 0, 'set_in: path must be non-empty')
  local current = t
  for i = 1, compat.len(path) - 1 do
    local key = path[i]
    if type(current[key]) ~= 'table' then
      current[key] = {}
    end
    current = current[key]
  end
  current[path[compat.len(path)]] = value
  return t
end

--- Applies a function to the value at a nested path, replacing
-- it with the result. Intermediate tables are created if missing.
-- Mutates t.
-- @param t The root table
-- @param path A non-empty list of keys forming the path
-- @param fn function(current_value) -> new_value
-- @return t (for chaining)
function Table.update_in(t, path, fn)
  assert(compat.len(path) > 0, 'update_in: path must be non-empty')
  local current = t
  for i = 1, compat.len(path) - 1 do
    local key = path[i]
    if type(current[key]) ~= 'table' then
      current[key] = {}
    end
    current = current[key]
  end
  local last_key = path[compat.len(path)]
  current[last_key] = fn(current[last_key])
  return t
end

--- Mutating shallow merge: copies all keys from source tables
-- into target, in order. Later sources overwrite earlier ones
-- for duplicate keys. Mutates target.
-- @param target The table to update
-- @param ... Source tables
-- @return target (for chaining)
function Table.update(target, ...)
  for i = 1, select('#', ...) do
    local source = select(i, ...)
    for k, v in compat.pairs(source) do
      target[k] = v
    end
  end
  return target
end

--- Deep-merges multiple tables into a new table. Nested tables
-- are merged recursively; later sources overwrite earlier ones
-- for non-table values. Returns a new table; does not modify
-- inputs.
-- @param ... Tables to merge
-- @return A new merged table
function Table.deep_merge(...)
  local result = {}
  for i = 1, select('#', ...) do
    local source = select(i, ...)
    if type(source) == 'table' then
      for k, v in compat.pairs(source) do
        if type(v) == 'table' and type(result[k]) == 'table' then
          result[k] = Table.deep_merge(result[k], v)
        else
          result[k] = v
        end
      end
    end
  end
  return result
end

function Table:concat(sep, i, j)
  sep = sep or ''
  i = i or 1
  j = j or compat.len(self)

  local parts = {}

  for k=i, j do
    local value = self[k]

    if type(value) == 'table' or type(value) == 'userdata' then
      local __tostring = getmetafield(value, '__tostring')
      if compat.is_name_tostring(__tostring) then __tostring = nil end
      if type(__tostring) ~= 'function' then
        error('Attempt to concatenate a table '
          .. 'or userdata without a '
          .. '__tostring metamethod')
      end
      value = __tostring(value)
    end

    if value == nil then
      error(compat.format(
        "invalid value (nil) at index %d in table for 'concat'", k), 2)
    end
    parts[#parts + 1] = value
  end

  return builtin_concat(parts, sep)
end

setmetatable(Table, metatable)

return _M
