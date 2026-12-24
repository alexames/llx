-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local class_module = require 'llx.class'
local compat = require 'llx.compat'
local environment = require 'llx.environment'
local hash = require 'llx.hash'

local _ENV, _M = environment.create_module_environment()

local class = class_module.class
local core = require 'llx.core'
local Table = require 'llx.types.table' . Table

-- The raw key the buckets are stored under. A table no caller can name, so
-- every other key goes through the metamethods below.
local BUCKETS = {}

--- Value-based key equality for hash table lookups.
-- Uses == for types with __eq or primitives, and compares
-- the contents of plain tables (which lack __eq but are
-- hashed by content).
local function _keys_equal(a, b)
  if a == b then return true end
  if type(a) == 'table' and type(b) == 'table'
      and not core.getmetafield(a, '__eq')
      and not core.getmetafield(b, '__eq') then
    return Table.deep_equal(a, b)
  end
  return false
end

--- A hash table implementation that hashes keys for
--- value-based lookup.
--
-- By hashing the keys, any type that has a __hash metamethod
-- can be used as a key, which is useful for things like
-- Tuples where you may have different Lua objects that
-- contain the same values, and thus hash the same.
-- Collisions are resolved by chaining: each bucket holds a
-- list of {key, value} entries that are searched by equality.
HashTable = class 'HashTable' {
  __new = function()
    return {[BUCKETS] = {}}
  end,

  __clone = function(self, copy)
    rawset(copy, BUCKETS, {})
    for k, v in compat.pairs(self) do copy[k] = v end
  end,

  __newindex = function(self, k, v)
    local hashed_key = hash.hash(k)
    local buckets = rawget(self, BUCKETS)
    local bucket = buckets[hashed_key]
    if v ~= nil then
      if bucket then
        for i = 1, #bucket do
          if _keys_equal(bucket[i].key, k) then
            bucket[i].value = v
            return
          end
        end
        bucket[#bucket + 1] = {key = k, value = v}
      else
        buckets[hashed_key] = {{key = k, value = v}}
      end
    else
      if bucket then
        for i = 1, #bucket do
          if _keys_equal(bucket[i].key, k) then
            -- Marks it for a traversal that has yet to reach it.
            table.remove(bucket, i).value = nil
            if #bucket == 0 then
              buckets[hashed_key] = nil
            end
            return
          end
        end
      end
    end
  end,

  __index = function(self, k)
    local hashed_key = hash.hash(k)
    local buckets = rawget(self, BUCKETS)
    local bucket = buckets[hashed_key]
    if bucket then
      for i = 1, #bucket do
        if _keys_equal(bucket[i].key, k) then
          return bucket[i].value
        end
      end
    end
    return nil
  end,

  __pairs = function(self)
    local buckets = rawget(self, BUCKETS)
    local hashed_key = nil
    -- The current bucket's entries, copied so that removing one while
    -- iterating does not shift the ones after it.
    local entries = {}
    local entry_index = 0
    return function()
      while true do
        entry_index = entry_index + 1
        local entry = entries[entry_index]
        if entry == nil then
          local bucket
          hashed_key, bucket = next(buckets, hashed_key)
          if hashed_key == nil then return nil end
          entries = {}
          for i = 1, #bucket do entries[i] = bucket[i] end
          entry_index = 0
        elseif entry.value ~= nil then
          return entry.key, entry.value
        end
      end
    end
  end,
}

return _M
