-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local class = require 'llx.class' . class
local compat = require 'llx.compat'
local Decorator = require 'llx.decorator' . Decorator
local environment = require 'llx.environment'
local HashTable = require 'llx.hash_table' . HashTable
local Tuple = require 'llx.tuple'. Tuple

local _ENV, _M = environment.create_module_environment()

-- Stands in for a nil argument, which a Tuple cannot hold. Equal only to
-- itself.
local NIL = setmetatable({}, {
  __hash = function(_, result) return result end,
})

local Cache = class 'Cache' : extends(Decorator) {
  decorate = function(self, class_table, name, underlying_function)
    local cache = HashTable{}
    local function wrapped_function(...)
      local arguments = compat.pack(...)
      for i = 1, arguments.n do
        if arguments[i] == nil then arguments[i] = NIL end
      end
      local key = Tuple(arguments)
      local result = cache[key]
      if result == nil then
        result = compat.pack(underlying_function(...))
        cache[key] = result
      end
      return compat.unpack(result, 1, result.n)
    end
    return class_table, name, wrapped_function
  end,
}

cache = Cache()

return _M
