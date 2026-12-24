-- Copyright 2026 Alexander Ames <Alexander.Ames@gmail.com>

--- Binary heap (priority queue).
-- Min-heap by default. Constructor accepts an optional `less`
-- comparator to invert or customize ordering, and an optional
-- list of initial items to heapify in place. push and pop are
-- O(log n); peek is O(1).
-- @module llx.collections.heap

local compat = require 'llx.compat'
local class = require 'llx.class' . class
local core = require 'llx.core'
local environment = require 'llx.environment'
local isinstance = require 'llx.isinstance' . isinstance

local _ENV, _M = environment.create_module_environment()

local function default_less(a, b)
  return a < b
end

-- The items of a heap in the order they would be popped.
local function drain(heap)
  return heap:top_n(#heap._data)
end

-- Whether a[first..last] and b[first..last] hold equal items, in any order.
local function same_items(a, b, first, last)
  local used = {}
  local first_unused = first
  for i = first, last do
    local found = false
    while used[first_unused] do first_unused = first_unused + 1 end
    for j = first_unused, last do
      if not used[j] and compat.equals(a[i], b[j]) then
        used[j] = true
        found = true
        break
      end
    end
    if not found then return false end
  end
  return true
end

Heap = class 'Heap' {
  -- Heap()              -- empty min-heap
  -- Heap{less=fn}       -- empty with custom comparator
  -- Heap{1, 5, 3}       -- min-heap heapified from items
  -- Heap{1, 5, 3, less=fn} -- heapified with custom comparator
  -- Heap(iterator)      -- min-heap of the values an iterator yields
  -- Heap(heap)          -- copy, with the same comparator
  __init = function(self, opts)
    opts = opts or {}
    rawset(self, '_data', {})
    rawset(self, '_less', default_less)
    local data = self._data
    if core.is_callable(opts) then
      for _, v in opts do
        data[#data + 1] = v
      end
      if isinstance(opts, Heap) then self._less = opts._less end
    else
      if opts.less then self._less = opts.less end
      for i = 1, compat.len(opts) do
        data[i] = opts[i]
      end
    end
    -- Heapify: sift down from the last non-leaf to the root.
    for i = compat.floordiv(#data, 2), 1, -1 do
      self:_sift_down(i)
    end
  end,

  _sift_up = function(self, index)
    local data = self._data
    local less = self._less
    while index > 1 do
      local parent = compat.floordiv(index, 2)
      if less(data[index], data[parent]) then
        data[index], data[parent] = data[parent], data[index]
        index = parent
      else
        break
      end
    end
  end,

  _sift_down = function(self, index)
    local data = self._data
    local less = self._less
    local n = #data
    while true do
      local left = 2 * index
      local right = left + 1
      local smallest = index
      if left <= n and less(data[left], data[smallest]) then
        smallest = left
      end
      if right <= n and less(data[right], data[smallest]) then
        smallest = right
      end
      if smallest == index then break end
      data[index], data[smallest] = data[smallest], data[index]
      index = smallest
    end
  end,

  push = function(self, value)
    local data = self._data
    data[#data + 1] = value
    self:_sift_up(#data)
    return self
  end,

  pop = function(self)
    local data = self._data
    local n = #data
    if n == 0 then
      error('pop from empty Heap', 2)
    end
    local top = data[1]
    if n == 1 then
      data[1] = nil
      return top
    end
    data[1] = data[n]
    data[n] = nil
    self:_sift_down(1)
    return top
  end,

  peek = function(self)
    return self._data[1]
  end,

  is_empty = function(self)
    return #self._data == 0
  end,

  clear = function(self)
    self._data = {}
    return self
  end,

  -- Returns up to n top items in priority order without mutating
  -- the heap. O(n + k log n) via repeated pop on a copy.
  top_n = function(self, n)
    local copy = Heap{less = self._less}
    for i = 1, #self._data do
      copy._data[i] = self._data[i]
    end
    local result = {}
    for _ = 1, math.min(n, #copy._data) do
      result[#result + 1] = copy:pop()
    end
    return result
  end,

  __clone = function(self, copy)
    local contents = {}
    for k, v in compat.pairs(rawget(self, '_data')) do
      contents[k] = v
    end
    rawset(copy, '_data', contents)
  end,

  __len = function(self)
    return #self._data
  end,

  __tostring = function(self)
    local parts = {}
    for i = 1, #self._data do
      parts[i] = tostring(self._data[i])
    end
    return 'Heap{' .. table.concat(parts, ', ') .. '}'
  end,

  -- Iterates the items in no particular order, without removing them.
  __call = function(self, state, control)
    control = (control or 0) + 1
    if control > #self._data then return nil end
    return control, self._data[control]
  end,

  -- Equality compares the heap as a multiset under the same
  -- ordering. Two heaps with the same elements but different
  -- internal arrays still compare equal, as do heaps whose items of
  -- equal priority would be popped in different orders.
  __eq = function(self, other)
    if self._data == nil or other._data == nil then return false end
    if #self._data ~= #other._data then return false end
    if self._less ~= other._less then return false end
    local less = self._less
    local a, b = drain(self), drain(other)
    local first = 1
    while first <= #a do
      -- a[first..last] are the items of one priority.
      local last = first
      while last < #a and not less(a[first], a[last + 1]) do
        last = last + 1
      end
      if not same_items(a, b, first, last) then return false end
      first = last + 1
    end
    return true
  end,

  __hash = function(self, result)
    local hash = require 'llx.hash'
    -- Equal heaps can hold their items in different orders, so combine
    -- the item hashes with a sum.
    local sum = 0
    for i = 1, #self._data do
      sum = (sum + hash.hash(self._data[i])) % 0x100000000
    end
    return hash.hash_integer(sum, result)
  end,
}

-- Something with a length and elements, from that or from an iterator.
local function as_sequence(source)
  if not core.is_callable(source) then return source end
  local result = {}
  for _, v in source do
    result[#result + 1] = v
  end
  return result
end

--- Returns the n largest items from a sequence using a heap.
-- @param sequence A sequence-shaped table or an iterator.
-- @param n Number of items to return.
-- @return A list of up to n items in descending order.
function nlargest(sequence, n)
  if n <= 0 then return {} end
  sequence = as_sequence(sequence)
  -- Maintain a min-heap of size n; the root is the smallest of
  -- the largest n seen so far.
  local heap = Heap{}
  for i = 1, compat.len(sequence) do
    local v = sequence[i]
    if compat.len(heap) < n then
      heap:push(v)
    elseif v > heap:peek() then
      heap:pop()
      heap:push(v)
    end
  end
  -- Drain into a list in descending order.
  local result = {}
  while compat.len(heap) > 0 do
    result[compat.len(heap)] = heap:pop()
  end
  return result
end

--- Returns the n smallest items from a sequence using a heap.
-- @param sequence A sequence-shaped table or an iterator.
-- @param n Number of items to return.
-- @return A list of up to n items in ascending order.
function nsmallest(sequence, n)
  if n <= 0 then return {} end
  sequence = as_sequence(sequence)
  local heap = Heap{less = function(a, b) return a > b end}
  for i = 1, compat.len(sequence) do
    local v = sequence[i]
    if compat.len(heap) < n then
      heap:push(v)
    elseif v < heap:peek() then
      heap:pop()
      heap:push(v)
    end
  end
  local result = {}
  while compat.len(heap) > 0 do
    result[compat.len(heap)] = heap:pop()
  end
  return result
end

return _M
