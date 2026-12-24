-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local compat = require 'llx.compat'
local class  = require 'llx.class' . class
local Decorator = require 'llx.decorator' . Decorator
local environment = require 'llx.environment'

local _ENV, _M = environment.create_module_environment()

--- Wrap the member function using `coroutine.wrap`.
WrapDecorator = class 'WrapDecorator' : extends(Decorator) {
  decorate = function(self, class_table, name, value)
    local function wrapped_function(...)
      local args = compat.pack(...)
      return coroutine.wrap(function()
        return value(compat.unpack(args, 1, args.n))
      end)
    end
    return class_table, name, wrapped_function
  end,
}

wrap = WrapDecorator()

return _M
