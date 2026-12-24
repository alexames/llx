-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local class_module = require 'llx.class'
local compat = require 'llx.compat'
local decorator = require 'llx.decorator'
local environment = require 'llx.environment'

local _ENV, _M = environment.create_module_environment()

local class = class_module.class
local Decorator = decorator.Decorator

-- Whether the class of an object hides, behind a plain field, a property
-- that a base's handler is about to write.
local function is_hidden(t, k)
  local object_class = getmetatable(t)
  local find = type(object_class) == 'table' and object_class.__find_property
  if not find then return false end
  local _, hidden = find(k)
  return hidden
end

--- Treat a getter/setter pair on a table as a field.
Property = class 'Property' : extends(Decorator) {
  decorate = function(self, class_table, name, value)
    local properties = class_table.__metafields.__properties
    if properties == nil then
      properties = {}
      class_table.__properties = properties
      local old_index = class_table.__index
      local old_newindex = class_table.__newindex or rawset
      class_table.__index = function(t, k)
        local property = class_table.__find_property(k)
        if property == nil then return old_index(t, k) end
        if property.get == nil then
          error(compat.format('property %q is write-only', tostring(k)), 2)
        end
        return property.get(t)
      end
      class_table.__newindex = function(t, k, v)
        local property = class_table.__find_property(k)
        if property == nil or is_hidden(t, k) then
          old_newindex(t, k, v)
          return
        end
        if property.set == nil then
          error(compat.format('property %q is read-only', tostring(k)), 2)
        end
        property.set(t, v)
      end
    end
    return properties, name, value
  end,
}
property = Property()

return _M
