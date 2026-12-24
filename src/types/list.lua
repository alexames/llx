-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local class = require 'llx.class' . class
local compat = require 'llx.compat'
local environment = require 'llx.environment'
local ExceptionGroup = require 'llx.exceptions.exception_group' . ExceptionGroup
local is_callable = require 'llx.core' . is_callable
local String = require 'llx.types.string' . String
local Table = require 'llx.types.table' . Table

local _ENV, _M = environment.create_module_environment()

-- Stand-ins for the two values that cannot be table keys.
local NIL_KEY, NAN_KEY = {}, {}

List = class 'List' : extends(Table) {
  __new = function(iterable)
    if is_callable(iterable) then
      local list = {}
      local i = 0
      for k, v in iterable do
        i = i + 1
        list[i] = v
      end
      return list
    end
    local list = {}
    if iterable then
      for i, v in compat.ipairs(iterable) do
        list[i] = v
      end
    end
    return list
  end,

  extend = function(self, other)
    -- Iterating the list being appended to would never reach its end.
    if rawequal(self, other) then other = self:sub() end
    for i, v in compat.ipairs(other) do
      self:insert(v)
    end
  end,

  contains = function(self, value)
    for i=1, #self do
      if compat.equals(value, self[i]) then
        return true
      end
    end
    return false
  end,

  sub = function(self, start, finish, step)
    local length = #self
    start = start or 1
    finish = finish or length
    step = step or 1
    if step == 0 then error('sub: step must not be zero', 2) end

    if start < 0 then start = length + start + 1 end
    if start < 1 then start = 1 end
    if step < 0 and start > length then start = length end

    if finish < 0 then finish = length + finish + 1 end
    if finish < 0 then finish = 0
    elseif finish > length then finish = length end
    local result = List{}
    local dest = 1
    for src=start, finish, step do
      result[dest] = self[src]
      dest = dest + 1
    end
    return result
  end,

  reverse = function(self)
    return self:sub(#self, 1, -1)
  end,

  __eq = function(self, other)
    if #self ~= compat.len(other) then
      return false
    end
    for i, v in ipairs(self) do
      if not compat.equals(v, other[i]) then
        return false
      end
    end
    return true
  end,

  __hash = function(self, result)
    local hash = require 'llx.hash'
    for i = 1, #self do
      result = hash.hash_value(i, result)
      result = hash.hash_value(self[i], result)
    end
    return result
  end,

  __lt = function(self, other)
    local len = math.min(#self, compat.len(other))
    for i = 1, len do
      if self[i] < other[i] then return true end
      if other[i] < self[i] then return false end
    end
    return #self < compat.len(other)
  end,

  __le = function(self, other)
    return not (other < self)
  end,

  __tostring = function(self)
    return 'List{' .. (', '):join(self) .. '}'
  end,

  __index = function(self, index)
    -- Fast paths via primitive type(): the previous implementation
    -- called isinstance() on every read, which walked the class
    -- hierarchy and turned O(1) indexing into O(class-depth).
    -- Lua numbers and plain tables are the only cases that ever
    -- reach this branch in practice.
    local index_type = type(index)
    if index_type == 'number' then
      if index < 0 then
        index = #self + index + 1
      end
      return rawget(self, index)
    elseif index_type == 'table' then
      local results = List{}
      for i, v in compat.ipairs(index) do
        results[i] = self[v]
      end
      return results
    else
      return List.__defaultindex(self, index)
    end
  end,

  __concat = function(self, other)
    local result = List{}
    -- Either operand may be the List: `tuple .. list` arrives here too.
    for i=1, compat.len(self) do
      result:insert(self[i])
    end
    for i=1, compat.len(other) do
      result:insert(other[i])
    end
    return result
  end,

  __mul = function(self, num_copies)
    if type(self) == 'number' then
      self, num_copies = num_copies, self
    end
    local result = List{}
    for i=1, num_copies do
      result:extend(self)
    end
    return result
  end,

  __call = function(self, state, control)
    control = (control or 0) + 1
    if control > #self then
      return nil
    end
    return control, self[control]
  end,

  --- Moves the first n elements to the end; a negative n rotates right.
  -- The named form of `list << n`, for a Lua without the operator.
  rotate_left = function(self, n)
    if #self == 0 then return List{} end
    n = n % #self
    return self:sub(n + 1) .. self:sub(1, n)
  end,

  --- Moves the last n elements to the front; a negative n rotates left.
  -- The named form of `list >> n`.
  rotate_right = function(self, n)
    return self:rotate_left(-n)
  end,

  __shl = function(self, n)
    return self:rotate_left(n)
  end,

  __shr = function(self, n)
    return self:rotate_left(-n)
  end,

  __validate = function(self, schema, path, level, check_field)
    local items = schema.items
    local prefix_items = schema.prefix_items or {}
    if not items and not schema.prefix_items then return true end

    local exception_list = {}
    for i=1, #self do
      local value = self[i]
      local item_schema = prefix_items[i] or items
      if not item_schema then
        -- Past the prefix, with no schema for the rest.
        break
      end
      Table.insert(path, i)
      local successful, exception =
          check_field(item_schema, value, path, level + 1)
      if not successful then
        Table.insert(exception_list, exception)
      end
      Table.remove(path)
    end
    if #exception_list > 0 then
      return false, ExceptionGroup(exception_list, level + 1)
    end
    return true
  end,

  -- Map: Apply a function to each element and return a new list
  map = function(self, func)
    local result = List{}
    for i, v in ipairs(self) do
      result:insert((func(v, i)))
    end
    return result
  end,

  -- Filter: Keep only elements that match the predicate
  filter = function(self, predicate)
    local result = List{}
    for i, v in ipairs(self) do
      if predicate(v, i) then
        result:insert(v)
      end
    end
    return result
  end,

  -- Reduce: Reduce the list to a single value
  reduce = function(self, func, initial)
    local accumulator = initial
    local start_index = 1

    if initial == nil then
      if #self == 0 then
        error('Reduce of empty list with no initial value', 2)
      end
      accumulator = self[1]
      start_index = 2
    end

    for i = start_index, #self do
      accumulator = func(accumulator, self[i], i)
    end

    return accumulator
  end,

  -- Find: Return the first element matching the predicate
  find = function(self, predicate)
    for i, v in ipairs(self) do
      if predicate(v, i) then
        return v
      end
    end
    return nil
  end,

  -- Find index: Return the index of the first matching element
  find_index = function(self, predicate)
    for i, v in ipairs(self) do
      if predicate(v, i) then
        return i
      end
    end
    return nil
  end,

  -- Sort: Sort the list in place (or return new sorted list)
  sort = function(self, comparator, in_place)
    local target = in_place and self or List{}
    if not in_place then
      for _, v in ipairs(self) do
        target:insert(v)
      end
    end

    if comparator then
      table.sort(target, comparator)
    else
      table.sort(target)
    end

    return target
  end,

  -- Group by: Group elements by a key function
  group_by = function(self, key_func)
    local groups = {}
    local group_order = List{}

    for i, v in ipairs(self) do
      local key = key_func(v, i)
      if not groups[key] then
        groups[key] = List{}
        group_order:insert(key)
      end
      groups[key]:insert(v)
    end

    -- Return both the groups table and the order of keys
    return groups, group_order
  end,

  -- Zip: Combine this list with another list into pairs
  zip = function(self, other)
    local result = List{}
    local min_len = math.min(#self, compat.len(other))

    for i = 1, min_len do
      result:insert({self[i], other[i]})
    end

    return result
  end,

  -- Flatten: Flatten a list of lists by one level
  flatten = function(self)
    local result = List{}
    for _, v in ipairs(self) do
      if type(v) == 'table' then
        for _, inner_v in compat.ipairs(v) do
          result:insert(inner_v)
        end
      else
        result:insert(v)
      end
    end
    return result
  end,

  -- Distinct: Remove duplicate elements
  distinct = function(self, key_func)
    local seen = {}
    local result = List{}

    for i, v in ipairs(self) do
      local key = v
      if key_func then key = key_func(v, i) end
      if key == nil then
        key = NIL_KEY
      elseif key ~= key then
        key = NAN_KEY
      end
      if not seen[key] then
        seen[key] = true
        result:insert(v)
      end
    end

    return result
  end,

  -- Unique: Alias for distinct
  unique = function(self, key_func)
    return self:distinct(key_func)
  end,

  -- Any: Test if any element matches the predicate
  any = function(self, predicate)
    for i, v in ipairs(self) do
      if predicate(v, i) then
        return true
      end
    end
    return false
  end,

  -- All: Test if all elements match the predicate
  all = function(self, predicate)
    for i, v in ipairs(self) do
      if not predicate(v, i) then
        return false
      end
    end
    return true
  end,

  -- None: Test if no elements match the predicate
  none = function(self, predicate)
    for i, v in ipairs(self) do
      if predicate(v, i) then
        return false
      end
    end
    return true
  end,

  -- Take: Return the first n elements
  take = function(self, n)
    if n <= 0 then return List{} end
    return self:sub(1, math.min(n, #self))
  end,

  -- Drop: Return all elements after the first n
  drop = function(self, n)
    return self:sub(math.max(n, 0) + 1)
  end,

  -- Partition: Split list into two based on predicate
  partition = function(self, predicate)
    local matches = List{}
    local non_matches = List{}

    for i, v in ipairs(self) do
      if predicate(v, i) then
        matches:insert(v)
      else
        non_matches:insert(v)
      end
    end

    return matches, non_matches
  end,

  -- Chunk: Split list into chunks of size n
  chunk = function(self, n)
    if n < 1 then
      error('Chunk size must be at least 1', 2)
    end

    local result = List{}
    for i = 1, #self, n do
      local chunk = List{}
      for j = i, math.min(i + n - 1, #self) do
        chunk:insert(self[j])
      end
      result:insert(chunk)
    end

    return result
  end,

  -- Sum: Sum all numeric elements
  sum = function(self)
    return self:reduce(function(acc, v) return acc + v end, 0)
  end,

  -- Product: Multiply all numeric elements
  product = function(self)
    return self:reduce(function(acc, v) return acc * v end, 1)
  end,

  -- Min: Find minimum element
  -- Stable: returns the first minimum element among equivalent values.
  min = function(self, comparator)
    if #self == 0 then return nil end

    local min_val = self[1]
    for i = 2, #self do
      if comparator then
        if comparator(self[i], min_val) then
          min_val = self[i]
        end
      else
        if self[i] < min_val then
          min_val = self[i]
        end
      end
    end

    return min_val
  end,

  -- Max: Find maximum element
  -- Stable: returns the last maximum element among equivalent values.
  max = function(self, comparator)
    if #self == 0 then return nil end

    local max_val = self[1]
    for i = 2, #self do
      if comparator then
        if not comparator(max_val, self[i]) then
          max_val = self[i]
        end
      else
        if not (max_val > self[i]) then
          max_val = self[i]
        end
      end
    end

    return max_val
  end,

  -- First: Get the first element
  first = function(self)
    return self[1]
  end,

  -- Last: Get the last element
  last = function(self)
    return self[#self]
  end,

  -- Is empty: Check if list is empty
  is_empty = function(self)
    return #self == 0
  end,
}

return _M
