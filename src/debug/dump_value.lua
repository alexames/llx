-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local compat = require 'llx.compat'
local environment = require 'llx.environment'

local _ENV, _M = environment.create_module_environment()

local function table_is_list(t)
  local count = 0
  local length = compat.len(t)
  for k, _ in compat.pairs(t) do
    if type(k) ~= 'number' or k < 1 or k > length or k % 1 ~= 0 then
      return false
    end
    count = count + 1
  end
  return count == length
end

function dump_value(t, visited)
  local result = ""
  visited = visited or {}
  if type(t) == 'table' then
    if visited[t] then
      result = result .. tostring(t)
    else
      visited[t] = true
      result = result .. '{'
      local first = true
      local is_list = table_is_list(t)
      for k, v in compat.pairs(t) do
        if first then
          first = false
        else
          result = result .. ','
        end
        if type(k) == 'string' then
          result = result .. k .. '='
        elseif not is_list then
          result = result .. '[' .. dump_value(k, visited) .. ']='
        end
        result = result .. dump_value(v, visited)
      end
      result = result .. '}'
    end
  elseif type(t) == "string" then
    result = result .. "'" .. t .. "'"
  else
    result = result .. tostring(t)
  end
  return result
end

return _M
