-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local class = require 'llx.class' . class
local compat = require 'llx.compat'
local environment = require 'llx.environment'

local _ENV, _M = environment.create_module_environment()

-- The message as text; an exception may carry none, or any value.
local function what_text(exception)
  local what = exception.what
  return what == nil and '' or tostring(what)
end

Exception = class 'Exception' {
  __init = function(self, what, level)
    self.what = what
    self.traceback = compat.traceback((level or 1) + 1) or ''
  end,

  --- Returns the short form: "ClassName: what" with no traceback.
  -- Useful for log lines or user-facing error reporting where the
  -- traceback would just be noise. The full tostring() form (with
  -- traceback) remains the default for raw printing.
  message = function(self)
    return self.__name .. ': ' .. what_text(self)
  end,

  __tostring = function(self)
    return self.__name .. ':' .. what_text(self) .. self.traceback
  end,
}

return _M
