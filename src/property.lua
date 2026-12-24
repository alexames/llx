-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local class_module = require 'llx.class'
local compat = require 'llx.compat'
local decorator = require 'llx.decorator'
local environment = require 'llx.environment'

local _ENV, _M = environment.create_module_environment()

local class = class_module.class
local Decorator = decorator.Decorator

--- Finds a property on a class or the nearest ancestor that has it. A
-- class that defines the name as a plain field hides the properties
-- behind it.
-- @param class_table The class to search
-- @param k The property's name
-- @return The property's table of `get` and `set`, or nil
-- @return Whether a plain field ended the search
function find_property(class_table, k)
  -- `__metafields` holds only what the class itself defines, where
  -- reading `__properties` directly would answer an ancestor's.
  local metafields = class_table.__metafields
  if metafields == nil then return nil, class_table[k] ~= nil end
  local properties = metafields.__properties
  if properties and properties[k] ~= nil then return properties[k], false end
  if class_table.__own_field(k) ~= nil then return nil, true end
  for _, base in ipairs(class_table.__superclasses) do
    local property, hidden = find_property(base, k)
    if property ~= nil or hidden then return property, hidden end
  end
  return nil, false
end

-- The class whose properties apply to an object that a class's handler
-- was called for: a subclass can hide a property of that class.
local function class_of(t, class_table)
  local object_class = getmetatable(t)
  if type(object_class) == 'table' and object_class.__is_llx_class then
    return object_class
  end
  return class_table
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
        local property = find_property(class_table, k)
        if property == nil then return old_index(t, k) end
        if property.get == nil then
          error(compat.format('property %q is write-only', tostring(k)), 2)
        end
        return property.get(t)
      end
      class_table.__newindex = function(t, k, v)
        local property = find_property(class_of(t, class_table), k)
        if property == nil then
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
