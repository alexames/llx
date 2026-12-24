-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local class_module = require 'llx.class'
local environment = require 'llx.environment'
local isinstance = require 'llx.isinstance' . isinstance

local _ENV, _M = environment.create_module_environment()

local class = class_module.class

local EXCLUDED_METHODS = {
  format = true,
  dump = true,
  pack = true,
  packsize = true,
  unpack = true,
  char = true,
}

--- StringView: A lightweight view into a substring. Creating, comparing,
-- hashing and indexing one do not copy; calling a string method on it does.
StringView = class 'StringView' {
  -- Constructor
  -- @param self the instance
  -- @param str the full source string
  -- @param start starting index in str (1-based); a negative one counts
  --   from the end, as in string.sub
  -- @param len length of the view; cut to what str has past start
  __init = function(self, str, start, len)
    assert(type(str) == "string", "StringView must wrap a string")
    self._str = str
    start = start or 1
    if start < 0 then start = #str + start + 1 end
    if start < 1 then start = 1 end
    local rest = math.max(#str - start + 1, 0)
    self._start = start
    self._len = math.max(math.min(len or rest, rest), 0)
  end,

  --- Convert to string (slice view from original)
  __tostring = function(self)
    return self._str:sub(self._start, self._start + self._len - 1)
  end,

  --- Get view length
  length = function(self)
    return self._len
  end,

  __len = function(self)
    return self._len
  end,

  __eq = function(a, b)
    local a_is_sv = isinstance(a, StringView)
    local b_is_sv = isinstance(b, StringView)
    -- Of other values, only a string can have the text of a view.
    if not a_is_sv and type(a) ~= 'string'
        or not b_is_sv and type(b) ~= 'string' then
      return false
    end
    local a_len = a_is_sv and a._len or #tostring(a)
    local b_len = b_is_sv and b._len or #tostring(b)
    if a_len ~= b_len then return false end
    if a_is_sv and b_is_sv then
      if a._str == b._str
          and a._start == b._start then
        return true
      end
      for i = 0, a_len - 1 do
        if a._str:byte(a._start + i)
            ~= b._str:byte(b._start + i) then
          return false
        end
      end
      return true
    end
    return tostring(a) == tostring(b)
  end,

  __hash = function(self, result)
    -- Hash the byte sequence the view exposes. Consistent with
    -- __eq, which compares byte-by-byte: two views over the same
    -- content (regardless of underlying string identity) hash equal.
    local hash = require 'llx.hash'
    for i = 0, self._len - 1 do
      result = hash.hash_integer(
        self._str:byte(self._start + i), result)
    end
    return result
  end,

  --- Access byte by index (relative to the view, 1-based)
  __index = function(self, key)
    -- Methods
    if StringView[key] then return StringView[key] end

    -- Allow byte access via view[1], view[2], ...
    if type(key) == "number" then
      local i = self._start + key - 1
      if i >= self._start and i < self._start + self._len then
        return self._str:byte(i)
      end
      return nil
    end

    -- Special handling for len() - return view length
    if key == "len" then
      return function(_)
        return self._len
      end
    end

    -- Methods that should not be exposed
    if EXCLUDED_METHODS[key] then
      return nil
    end

    -- String methods run on the text of the view, so patterns and
    -- positions cannot reach the rest of the underlying string.
    local str_method = string[key]
    if type(str_method) == "function" then
      return function(view, ...)
        return str_method(tostring(view), ...)
      end
    end
  end,
}

return _M
