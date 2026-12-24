-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>
local class = require 'llx.class' . class
local Exception = require 'llx.exceptions.exception' . Exception
-- require 'llx.flow_control.catch'

local environment = require 'llx.environment'

local _ENV, _M = environment.create_module_environment()

ExceptionGroup = class 'ExceptionGroup' : extends(Exception) {
  __init = function(self, exception_list, level)
    local what = ''
    local first = true
    for i, exception in ipairs(exception_list) do
      if not first then what = what .. '\n  ' end
      first = false
      -- Any value can be raised, so a member may not be an Exception.
      local member_what = exception
      if type(exception) == 'table' and exception.what ~= nil then
        member_what = exception.what
      end
      what = what .. tostring(member_what)
    end
    Exception.__init(self, what, (level or 1) + 1)
    self.exception_list = exception_list
  end,

  -- multicatch = function(self, try_block)
  --   Table(try_block)
  --   if #try_block > 0 then
  --     local exception_list = self.exception_list
  --     for _, thrown_exception in ipairs(exception_list) do
  --       find_and_handle_exception(try_block, thrown_exception)
  --     end
  --   end
  -- end,
}

return _M
