-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

-- The class module provides class-like behavior in Lua. It offers a
-- syntactically familiar way to define classes, create instances, and express
-- single and multiple inheritance.
--
-- A class can be created as follows:
--
--     local Line = class 'Line' {
--       __init = function(self, length)
--         self._length = length
--       end,
--
--       get_length = function(self)
--         return self._length
--       end,
--     }
--
-- The result is that `Line` is a callable class table containing all the
-- functions and members in the definition. Instances are created by calling the
-- class directly:
--
--     local f = Line(100)
--     print(f:get_length()) --> 100
--
-- Fields can also be added to the class after creation, and will be visible to
-- both existing and future instances:
--
--     Line.default_color = 'black'
--     print(f.default_color) --> black
--
-- # Initializer
--
-- `__init(self, ...)` is called automatically when an instance is created. It
-- receives the new instance as `self` followed by whatever arguments were
-- passed to the class call. Use it to set up instance state:
--
--     local Point = class 'Point' {
--       __init = function(self, x, y)
--         self.x = x
--         self.y = y
--       end,
--     }
--
-- `__init` is optional. If omitted, instances are created with an empty table.
--
-- # Custom Instantiation
--
-- `__new(...)` customizes the underlying table used for the instance. Unlike
-- `__init`, it does not receive `self` (since the instance does not yet exist).
-- It must return the table that will become the instance:
--
--     local Buffer = class 'Buffer' {
--       __new = function(size)
--         return { data = {}, capacity = size }
--       end,
--       __init = function(self, size)
--         self.size = 0
--       end,
--     }
--
-- When both `__new` and `__init` are defined, `__new` runs first to produce
-- the instance table, then `__init` is called on that table.
--
-- # Inheritance
--
-- Classes support single and multiple inheritance via `:extends(...)`:
--
--     local Rectangle = class 'Rectangle' : extends(Line) {
--       __init = function(self, length, width)
--         self.Line.__init(self, length)
--         self._width = width
--       end,
--
--       get_width = function(self)
--         return self._width
--       end,
--
--       get_area = function(self)
--         return self._width * self:get_length()
--       end,
--     }
--
-- When extending a named class, a reference to the superclass is added to the
-- derived class under the superclass's name (e.g. `self.Line`). This lets
-- derived classes call superclass methods explicitly, which is especially
-- useful for chaining `__init`.
--
-- Methods and fields are resolved by first checking the class itself, then
-- walking the superclass chain in declaration order. The first match wins.
--
-- Metamethods (keys starting with `__`) are inherited from superclasses and
-- propagated to subclasses. If a derived class defines its own metamethod, it
-- takes precedence over the inherited one.
--
-- # Properties
--
-- Properties are fields backed by getter and setter functions, declared as
-- fields decorated with the `property` decorator:
--
--     local Rectangle = class 'Rectangle' : extends(Line) {
--       __init = function(self, length, width)
--         self.Line.__init(self, length)
--         self._width = width
--       end,
--
--       [decorated('width', property)] = {
--         set = function(self, value)
--           self._width = value
--         end,
--         get = function(self)
--           return self._width
--         end,
--       },
--
--       [decorated('area', property)] = {
--         get = function(self)
--            return self._width * self._length
--         end,
--       },
--     }
--
-- Properties look like plain fields to callers:
--
--     local r = Rectangle(10, 5)
--     print(r.width)  --> 5
--     r.width = 7
--     print(r.area)   --> 70
--
-- A property may define `get`, `set`, or both. Reading a property that has no
-- `get` or writing one that has no `set` raises an error.
--
-- Properties are inherited: a derived class has access to properties defined
-- on any of its superclasses.
--
-- # Anonymous classes
--
-- A class can be created without a name by passing a table directly:
--
--     local MyClass = class {
--       __init = function(self, value)
--         self.value = value
--       end,
--     }
--
-- Anonymous classes can also inherit from other classes:
--
--     local Derived = class : extends(Base) {
--       __init = function(self)
--         self.Base.__init(self)
--       end,
--     }
--
-- Anonymous classes have the internal name `<anonymous class>`.
--
-- # Conversion operators
--
-- Every class automatically receives a `to_class(value)` conversion function
-- that attempts to convert an arbitrary value into an instance of that class.
-- Named classes also get an alias `to_<ClassName>(value)`.
--
-- Conversion works by looking up a metamethod on the source value. For a named
-- class `Foo`, the lookup checks for `__to_Foo` first, then falls back to
-- checking for a metamethod keyed by the `Foo` class table itself. For
-- anonymous classes, only the class-table-keyed metamethod is checked.
--
--     local Celsius = class 'Celsius' {
--       __init = function(self, value) self.value = value end,
--     }
--
--     local Fahrenheit = class 'Fahrenheit' {
--       __init = function(self, value) self.value = value end,
--       __to_Celsius = function(self)
--         return Celsius((self.value - 32) * 5 / 9)
--       end,
--     }
--
--     local c = Celsius.to_class(Fahrenheit(212))
--     print(c.value) --> 100
--
-- If no matching conversion metamethod is found, `to_class` returns nil.
--
-- # Implementation details
--
-- ## Proxy class tables
--
-- Each class is represented by two tables:
--
-- 1. The *internal class table* (`class_table`) serves as the metatable for
--    instances. It holds all methods, metamethods, property definitions,
--    superclass references, and internal bookkeeping fields.
--
-- 2. The *class table proxy* (`class_table_proxy`) is the table returned to
--    user code — i.e. the value of `Line` in `local Line = class 'Line' {...}`.
--    It wraps the internal table with metamethods that:
--    - `__call`: create new instances (delegates to `__new` / `__init`)
--    - `__index`: reads resolve against the internal class table
--    - `__newindex`: writes go to the internal table and propagate metamethods
--    - `__pairs`: iterating the proxy iterates the internal table's members
--    - `__tostring`: returns the class name
--
-- `getmetatable(instance)` returns the proxy (because `class_table.__metatable`
-- is set to the proxy), keeping the internal class table hidden from external
-- code.
--
-- ## Superclass bookkeeping
--
-- Each class table maintains:
--
-- - `__superclasses`: an ordered array of direct base classes (internal tables)
-- - `__subclasses`: a map of subclass name to subclass proxy, for all classes
--   that directly extend this one
-- - `__subclass_tables`: an array of those classes' internal tables, which
--   unlike the map keeps classes that share a name apart
-- - `ClassName`: a direct reference to each named superclass, added to the
--   class table so that `self.Base` resolves during method calls
--
-- These fields support method resolution (walking `__superclasses` in order)
-- and metamethod propagation (pushing new metamethods down to
-- `__subclass_tables`).
--
-- ## Metamethod inheritance
--
-- When a class defines a key starting with `__`, it is recorded in the
-- `__metafields` table. A class inherits every metamethod it does not define
-- from its nearest ancestor, searching its bases in the order they were listed,
-- as for methods. A metamethod set on a class later is passed on to its
-- descendants the same way.
--
-- An inherited `__index` is consulted after the subclass's own fields.
--
-- ## Index resolution
--
-- The `__index` metamethod on the internal class table resolves field lookups
-- for instances. The lookup order is:
--
-- 1. `rawget(class_table, key)` — fields and methods on the class itself
-- 2. Walk `__superclasses` in order, returning the first match
--
-- `__defaultindex` stores a reference to this original `__index` function,
-- allowing classes to override `__index` in their definition while preserving
-- the default as a fallback.

--------------------------------------------------------------------------------
-- Utilities

local compat = require 'llx.compat'
local core = require 'llx.core'
local environment = require 'llx.environment'

local _ENV, _M = environment.create_module_environment()

local getmetafield = core.getmetafield

-- Fields that describe one class and are never inherited as metafields.
local BOOKKEEPING_FIELDS = {
  __defaultindex = true,
  __is_llx_class = true,
  __metafields = true,
  __find_property = true,
  __name = true,
  __properties = true,
  __subclass_tables = true,
  __subclasses = true,
  __superclasses = true,
  __type_params = true,
}

--- Finds the metafield a class passes on to its subclasses: its own, or
-- the one it inherits. Bases are searched depth first, in the order they
-- were listed, which is the order methods resolve in.
-- @param base A base class; one that is not an llx class has none.
-- @param key The metafield's name
-- @return The value, or nil
local function find_metafield(base, key)
  local metafields = base.__metafields
  if metafields == nil then return nil end
  if metafields[key] ~= nil then return metafields[key] end
  for _, superclass in ipairs(base.__superclasses) do
    local value = find_metafield(superclass, key)
    if value ~= nil then return value end
  end
  return nil
end

-- Reads a key through a metafield that is either a function or a table.
local function index_through(index, t, k)
  if type(index) == 'function' then return index(t, k) end
  return index[k]
end

--- Builds the __index of a class with several bases, at least one of
-- which customizes it: each base in turn resolves the key its own way.
local function multiple_index(class_table)
  local default_index = class_table.__defaultindex
  local indexes = {}
  for i, base in ipairs(class_table.__superclasses) do
    -- A base that is not an llx class is read as a table.
    indexes[i] = base.__metafields and base.__index or base
  end
  return function(t, k)
    local value = rawget(class_table, k)
    if value ~= nil then return value end
    for i = 1, #indexes do
      value = index_through(indexes[i], t, k)
      if value ~= nil then return value end
    end
    return default_index(t, k)
  end
end

--- Builds the __index of a class that inherits a customized one.
--
-- The class's own fields come first: the inherited function resolves
-- names against the class it was written for, and knows nothing of what
-- a subclass adds.
-- @return The function, or the default __index if no base customizes it
local function inherited_index(class_table)
  local default_index = class_table.__defaultindex
  for _, base in ipairs(class_table.__superclasses) do
    local index = base.__metafields and base.__index
    if index ~= nil and index ~= base.__defaultindex then
      if #class_table.__superclasses > 1 then
        return multiple_index(class_table)
      end
      return function(t, k)
        local value = rawget(class_table, k)
        if value ~= nil then return value end
        value = index_through(index, t, k)
        if value ~= nil then return value end
        return default_index(t, k)
      end
    end
  end
  return default_index
end

--- Builds the __newindex of a class that inherits one.
--
-- The first base's applies, except that a property of a later base is
-- written through that base's own __newindex.
-- @return The handler, or nil if no base has one
local function inherited_newindex(class_table)
  local bases, handlers = {}, {}
  for _, base in ipairs(class_table.__superclasses) do
    local handler = base.__metafields and base.__newindex
    if handler then
      bases[#bases + 1] = base
      handlers[#handlers + 1] = handler
    end
  end
  if #handlers <= 1 then return handlers[1] end
  return function(t, k, v)
    local handler = handlers[1]
    -- nil too where a base ahead of the property's hides it.
    local property = class_table.__find_property(k)
    if property ~= nil then
      for i, base in ipairs(bases) do
        if base.__find_property(k) == property then
          handler = handlers[i]
          break
        end
      end
    end
    if type(handler) == 'function' then
      handler(t, k, v)
    else
      handler[k] = v
    end
  end
end

--- Sets a metafield the class does not define itself to the value it
-- inherits, which is nil when no base has one.
local function inherit_metafield(class_table, key)
  if key == '__index' then
    rawset(class_table, key, inherited_index(class_table))
    return
  end
  if key == '__newindex' then
    rawset(class_table, key, inherited_newindex(class_table))
    return
  end
  local value = nil
  for _, base in ipairs(class_table.__superclasses) do
    value = find_metafield(base, key)
    if value ~= nil then break end
  end
  rawset(class_table, key, value)
  if key == '__tostring' then
    compat.add_name_tostring(class_table)
  end
end

--- Updates a metafield on every descendant that inherits it.
local function propagate_metafield(class_table, key)
  for _, subclass_table in ipairs(class_table.__subclass_tables) do
    if subclass_table.__metafields[key] == nil then
      inherit_metafield(subclass_table, key)
      propagate_metafield(subclass_table, key)
    end
  end
end

--- Sets on a class every metafield its ancestors define.
local function inherit_metafields(class_table)
  local keys = {}
  local function collect(base)
    if base.__metafields == nil then return end
    for key in compat.pairs(base.__metafields) do keys[key] = true end
    for _, superclass in ipairs(base.__superclasses) do
      collect(superclass)
    end
  end
  for _, base in ipairs(class_table.__superclasses) do collect(base) end
  for key in compat.pairs(keys) do
    if not BOOKKEEPING_FIELDS[key] then
      inherit_metafield(class_table, key)
    end
  end
end

--- Sets a field of a class. One whose name starts with '__' is recorded
-- in `__metafields` as defined by this class, and passed on to the
-- subclasses that do not define their own.
-- @param class_table The internal class table
-- @param key The field's name
-- @param value The value; nil removes the field, uncovering any
--   inherited metafield
local function set_class_field(class_table, key, value)
  rawset(class_table, key, value)
  if type(key) == 'string' and key:sub(1, 2) == '__' then
    class_table.__metafields[key] = value
    if not BOOKKEEPING_FIELDS[key] then
      if value == nil then inherit_metafield(class_table, key) end
      propagate_metafield(class_table, key)
    end
  end
end

--- Checks if a class table is an instance of a given metatable or one of its
--- superclasses.
--
-- This function recursively checks if a class table is an instance of a given
-- metatable or one of its superclasses. It traverses through the inheritance
-- hierarchy and returns true if the class table matches the metatable or any
-- of its superclasses, otherwise returns false.
--
-- @param metatable The metatable to check against
-- @param class_table The class table to check
-- @return True if the class table is an instance of the metatable or one of its
--         superclasses, otherwise false
local function isinstance_impl(metatable, class_table)
  -- A `__metatable` field can put any value here.
  if type(metatable) ~= 'table' then return false end
  if compat.equals(metatable, class_table) then
    return true
  end
  local superclasses = metatable.__superclasses
  if superclasses then
    for i, superclass in compat.pairs(superclasses) do
      if isinstance_impl(superclass, class_table) then
        return true
      end
    end
  end
  return false
end

--------------------------------------------------------------------------------

local anonymous_class_name = '<anonymous class>'

--- Creates a class definer for defining Lua classes with inheritance.
--
-- This function creates a class definer object that facilitates the definition
-- of Lua classes, including inheritance. The returned class definer object
-- supports syntax such as:
--    class 'ClassName' { ... }
-- or
--    class 'DerivedClass' : extends(BaseClass) { ... }
--
-- The class definer object returned by this function allows for specifying
-- inheritance from one or more base classes using the 'extends' method.
-- Additionally, it enables the definition of properties and methods for
-- the class.
--
-- @param class_table The table representing the class
-- @param class_table_proxy Proxy table for the class
-- @return A class definer object for defining Lua classes
-- True while a superclass walk (try_get_superclass_value below) is
-- resolving an inherited field. Field resolution indexes base class
-- PROXIES, and a generic-declared base's proxy would otherwise
-- interpret a type-shaped key as a subscription -- minting an alias as
-- the "inherited value" of an instance or subclass field lookup.
-- Subscription is something CALLERS do to a class; inherited-field
-- resolution never is. Single-threaded, so a module-level flag is a
-- sound reentrancy guard.
local resolving_inherited_field = false

-- Whether `v` can stand as a type argument in a subscription: a
-- matcher (carries __isinstance directly), an llx class proxy, or a
-- named type string. The pcall guards values whose metatables raise on
-- indexing (llx module environments do).
local function is_type_shaped(v)
  if type(v) == 'string' then return v ~= '' end
  if type(v) ~= 'table' then return false end
  if rawget(v, '__isinstance') ~= nil then return true end
  local ok, marked = pcall(function() return v.__is_llx_class end)
  return ok and marked ~= nil and marked ~= false
end

-- Whether `k` spells a subscription's arguments, and the normalized
-- argument list when it does: a type-shaped value is a single
-- argument; a plain list whose every entry is type-shaped spells
-- several (Lua has no tuple subscription). Everything else -- numeric
-- keys (ipairs probes classes through __index), booleans, functions,
-- arbitrary tables -- is NOT a subscription and keeps the plain
-- field-lookup behavior.
local function subscription_args(k)
  if is_type_shaped(k) then return {k} end
  if type(k) ~= 'table' or rawget(k, '__isinstance') ~= nil then
    return nil
  end
  if k[1] == nil then return nil end
  local args = {}
  for i, entry in ipairs(k) do
    if not is_type_shaped(entry) then return nil end
    args[i] = entry
  end
  return args
end

local function create_class_definer(class_table, class_table_proxy)
  local class_definer = nil
  class_definer = {
    --- Declares the class's type parameters (its generics), the llx
    -- port of Python's `class Pool(Generic[T])` / PEP 695
    -- `class Pool[T]`. Each argument is a parameter name string, or a
    -- spec table {name, variance, bound}:
    --
    --   class 'Pool' : generic('T') { ... }
    --   class 'Cache'
    --     : generic({name = 'K'},
    --               {name = 'V', variance = 'covariant'}) { ... }
    --   class 'NumBox' : generic({name = 'T', bound = Number}) { ... }
    --
    -- variance is 'invariant' (default, Python's TypeVar default --
    -- sound for mutable containers), 'covariant', or 'contravariant';
    -- it drives how is_subtype relates two parameterizations of the
    -- class. bound restricts what a parameter may be instantiated to
    -- (checked at subscription time with is_subtype).
    --
    -- The declaration lands on the class as `__type_params` (an
    -- ordered list of {name, variance, bound}), readable through
    -- normal class indexing -- the reflection surface UIs and
    -- validators consume, mirroring Python's `__type_params__`. It
    -- also arms SUBSCRIPTION on the class proxy: `Pool[Integer]`
    -- (single parameter) or `Cache[{String, Integer}]` (several --
    -- Lua has no tuple subscription, so several arguments ride in a
    -- list) builds a parameterized alias via
    -- llx.types.matchers.GenericAlias, validating arity and bounds.
    -- Chainable with extends in either order.
    generic = function(self, ...)
      local params = {...}
      assert(#params > 0, compat.format(
             '%s must declare at least one type parameter'
             .. ' when calling generic',
             class_table.__name))
      assert(class_table.__type_params == nil, compat.format(
             '%s already declared its type parameters',
             class_table.__name))
      local normalized = {}
      local seen = {}
      for i, param in ipairs(params) do
        local spec
        if type(param) == 'string' then
          spec = {name = param, variance = 'invariant'}
        elseif type(param) == 'table' then
          assert(type(param.name) == 'string' and param.name ~= '',
                 compat.format(
                 '%s type parameter %d must carry a non-empty name',
                 class_table.__name, i))
          local variance = param.variance or 'invariant'
          assert(variance == 'invariant' or variance == 'covariant'
                 or variance == 'contravariant', compat.format(
                 "%s type parameter '%s' has unknown variance %q",
                 class_table.__name, param.name, tostring(variance)))
          spec = {name = param.name, variance = variance,
                  bound = param.bound}
        else
          error(compat.format(
                '%s type parameter %d must be a name string or a'
                .. ' {name, variance, bound} table, not %s',
                class_table.__name, i, type(param)))
        end
        assert(not seen[spec.name], compat.format(
               "%s declares type parameter '%s' twice",
               class_table.__name, spec.name))
        seen[spec.name] = true
        normalized[i] = spec
      end
      rawset(class_table, '__type_params', normalized)
      return class_definer
    end,

    extends = function(self, ...)
      local arg = {...}
      assert(#arg > 0,
             compat.format(
               '%s must list at least one base class'
               .. ' when extending',
               class_table.__name))
      for i, base in ipairs(arg) do
        assert(type(base) == 'table',
               compat.format('%s must inherit from table, not %s',
                             class_table.__name, type(base)))
        local base_name = base.__name
        if base_name then
          class_table[base_name] = base
        end

        -- Bi-directional extends/extendedby bookkeeping.
        table.insert(class_table.__superclasses, base)
        local extendedby = base.__subclasses
        if extendedby then
          extendedby[class_table.__name] = class_table_proxy
          table.insert(base.__subclass_tables, class_table)
        end
      end

      return class_definer
    end
  }

  local class_definer_metatable = {
    __call = function(self, class_definition)
      -- Inherited metafields go first and decorated fields last, so that a
      -- decorator which wraps a metafield (llx.property wraps __index)
      -- finds the one the class ends up with.
      inherit_metafields(class_table)
      local decorated = {}
      for k, v in compat.pairs(class_definition) do
        if type(k) == 'table' and k.__isdecorator then
          decorated[k] = v
        else
          set_class_field(class_table, k, v)
        end
      end
      for k, v in compat.pairs(decorated) do
        local target_table, name, value = class_table_proxy, k.name, v
        for i, decorator in ipairs(k.decorator_table) do
          target_table, name, value =
            decorator:decorate(target_table, name, value)
        end
        target_table[name] = value
      end
      return class_table_proxy
    end
  }

  setmetatable(class_definer, class_definer_metatable)
  return class_definer
end

--- Creates a proxy for the class table to manage instantiation and access.
--
-- This function creates a proxy for the class table to handle instance
-- creation, property access, and iteration. It sets up various metamethods to
-- initialize instances, handle property access and modification, and enable
-- iteration over class members. Additionally, it ensures that instances of the
-- proxy are distinct from the original class table.
--
-- @param class_table The class table to create a proxy for
-- @return The created class table proxy
local function create_class_table_proxy(class_table)
  local function class_table_next(unused, index)
    return next(class_table, index)
  end

  local default_index = class_table.__index

  local class_table_proxy = {}
  local class_table_proxy_metatable = {
    __metatable = class_table_proxy;

    -- Used to initialize an instance of the class.
    __call = function(self, ...)
      local object = setmetatable(
        class_table.__new and class_table.__new(...) or {},
        class_table)
      if class_table.__init then
        class_table.__init(object, ...)
      end
      return object
    end;

    -- Field lookups resolve through the class table's DEFAULT __index
    -- captured at proxy-creation time (a class definition may later
    -- override __index for its instances; the proxy must keep the
    -- original resolution, exactly as it did when this metafield held
    -- the function value directly), with one carve-out: SUBSCRIPTION
    -- on a generic class. A TYPE-SHAPED key (a matcher, a class, or a
    -- plain list of them / of type-name strings -- see
    -- subscription_args) on a class whose __type_params resolve --
    -- declared directly, or INHERITED from a generic base, exactly as
    -- Python subclasses inherit __class_getitem__ -- builds a
    -- parameterized alias via llx.types.matchers.GenericAlias
    -- (required lazily; matchers is not a load-time dependency of the
    -- class system), with THIS class as the alias origin: SubPool[T]
    -- reflects origin SubPool, agreeing with the canonical
    -- constructor and with __type_params reflection.
    --
    -- Everything else is a plain field lookup: string keys, numeric
    -- keys (ipairs probes t[1] through __index and must keep
    -- terminating cleanly), booleans, non-type tables, classes with
    -- no type parameters, INSTANCE indexing (whose metatable is the
    -- internal class table, not this proxy), and any lookup made by
    -- the inherited-field walk (see resolving_inherited_field).
    -- Residual shadowing: a value STORED on a generic class under a
    -- type-shaped key is unreachable through subscription; keying
    -- class fields by matcher objects is not a supported pattern.
    __index = function(t, k)
      if type(k) ~= 'string' and not resolving_inherited_field then
        local args = subscription_args(k)
        if args ~= nil
            and default_index(t, '__type_params') ~= nil then
          local matchers = require 'llx.types.matchers'
          return matchers.GenericAlias(class_table_proxy, args)
        end
      end
      return default_index(t, k)
    end;

    __newindex = function(self, k, v)
      set_class_field(class_table, k, v)
    end;

    __pairs = function()
      return class_table_next, nil, nil
    end;

    __len = function()
      return #class_table
    end;

    __eq = function(lhs, rhs)
      local other = (rawequal(class_table_proxy, lhs) and rhs or lhs)
      return rawequal(class_table, other)
    end;

    __tostring = function(self)
      return self.__name
    end,

    -- A class used as a type serializes to its name (llx.repr), so a type
    -- expression referencing it round-trips through an env that binds the
    -- name (see llx.types.matchers repr / parse).
    __repr = function(self)
      return self.__name
    end,

    __name = class_table.__name,
  }
  compat.record_class_metatables(
    class_table_proxy, class_table, class_table_proxy_metatable)
  return setmetatable(class_table_proxy, class_table_proxy_metatable)
end

--- Creates an internal table for managing class properties and inheritance.
--
-- This function creates an internal class table used for managing class
-- properties, inheritance relationships, and instance checking. It sets up
-- various metamethods for property access (`__index` and `__newindex`),
-- inheritance resolution (`__isinstance`), and default behavior
-- (`__internalindex`, `__defaultindex`). Additionally, it initializes internal
-- fields for storing properties, superclasses, subclasses, and metafields.
--
-- @param name The name of the class
-- @return The created internal class table
local function create_internal_class_table(name)
  local class_table = nil

  --- Tries to retrieve the value of a field from the superclasses.
  --
  -- This function attempts to retrieve the value of a field from the
  -- superclasses of the class table. It checks each superclass in order and
  -- returns the value of the field if found, otherwise returns nil.
  --
  -- @param k The key of the field to retrieve
  -- @return The value of the field if found, otherwise nil
  local function try_get_superclass_value(k)
    -- Do any of the base classes have the field? The walk indexes base
    -- PROXIES, so the reentrancy flag (see its declaration) keeps a
    -- generic base's subscription hook out of inherited-field
    -- resolution; the previous value is restored (not cleared) so
    -- nested walks compose.
    if class_table.__superclasses then
      local previous = resolving_inherited_field
      resolving_inherited_field = true
      for _, base in ipairs(class_table.__superclasses) do
        -- pcall exists to restore the flag on an erroring base lookup
        -- (Lua has no finally); the error itself re-raises unchanged.
        local ok, value = pcall(function() return base[k] end)
        if not ok then
          resolving_inherited_field = previous
          error(value, 0)
        end
        if value ~= nil then
          resolving_inherited_field = previous
          return value
        end
      end
      resolving_inherited_field = previous
    end
    return nil
  end

  --- Metamethod for indexing class instances.
  --
  -- This metamethod is invoked when attempting to access a field or property
  -- of a class instance. It first tries to retrieve the value from properties,
  -- then from the class table itself, and finally from the superclasses.
  --
  -- @param t The instance table
  -- @param k The key of the field or property to retrieve
  -- @return The value of the field or property if found, otherwise nil
  local function __index(t, k)
    local v = rawget(class_table, k)
    if v ~= nil then return v end
    return try_get_superclass_value(k)
  end

  --- Checks if an object is an instance of the class.
  --
  -- This function checks if an object is an instance of the class represented
  -- by the internal class table. It traverses through the inheritance
  -- hierarchy to determine if the object is an instance of any of the
  -- superclasses.
  --
  -- @param self The internal class table
  -- @param o The object to check
  -- @return True if the object is an instance of the class, otherwise false
  local function __isinstance(self, o)
    return isinstance_impl(getmetatable(o), class_table)
  end

  -- Initialize the class table with internal fields and metamethods
  class_table = {
    __name = name;

    __superclasses = {};
    __subclasses = {};
    __subclass_tables = {};
    __metafields = {};

    __index = __index;
    __defaultindex = __index;

    __isinstance = __isinstance;

    __is_llx_class = true;

    -- Finds the property of a name on the class or the nearest ancestor
    -- that has it. A class that defines the name as a plain field hides
    -- the properties behind it. Returns the property's table of `get` and
    -- `set`, or nil, and whether a plain field ended the search.
    __find_property = function(k)
      -- `__metafields` holds only what the class itself defines, where
      -- reading `__properties` directly would answer an ancestor's.
      local properties = class_table.__metafields.__properties
      if properties and properties[k] ~= nil then
        return properties[k], false
      end
      -- Every class has a `class` field, which hides nothing.
      if k ~= 'class' and rawget(class_table, k) ~= nil then
        return nil, true
      end
      for _, base in ipairs(class_table.__superclasses) do
        local find = base.__find_property
        if find then
          local property, hidden = find(k)
          if property ~= nil or hidden then return property, hidden end
        elseif base[k] ~= nil then
          -- A base that is not an llx class is read as a table.
          return nil, true
        end
      end
      return nil, false
    end;
  }
  -- Not recorded in __metafields, so a __tostring the class or a base
  -- class defines replaces it rather than being shadowed by it.
  compat.add_name_tostring(class_table)

  return class_table
end

--- Resolves the name and definition from a class creation argument.
--
-- This function determines whether the argument is a class name (string) or
-- an anonymous class definition (table). It returns the resolved name and
-- definition for use in class creation.
--
-- @param name_or_definition The name of the class (string) or a table
--   containing the class definition for anonymous classes
-- @return name The resolved class name (or anonymous
--   class name if a table was provided)
-- @return class_definition The class definition table
--   (or nil if a name was provided)
local function class_argument_resolver(name_or_definition)
  local name = nil
  local class_definition = nil
  if type(name_or_definition) == 'string' then
    name = name_or_definition
    class_definition = nil
  else
    name = anonymous_class_name
    class_definition = name_or_definition
  end
  return name, class_definition
end

--- Creates a conversion function for instances of a class.
--
-- This function creates a conversion function for instances of a class to
-- convert them to instances of another class. It sets up a function `to_class`
-- that attempts to retrieve a metamethod named `__to_class` or
-- `__to_<classname>` from the object's metatable. If found, it invokes the
-- metamethod to perform the conversion.
--
-- @param name The name of the class
-- @param class_table The class table of the original class
-- @param class_table_proxy The proxy table for the original class
local function create_conversion_function(name, class_table, class_table_proxy)
  local to_class
  if name == anonymous_class_name then
    function to_class(value)
      local __to_class = getmetafield(value, class_table_proxy)
      return __to_class and __to_class(value)
    end
    class_table.to_class = to_class
  else
    local __to_class_key = '__to_' .. name
    function to_class(value)
      local __to_class = getmetafield(value, __to_class_key)
                         or getmetafield(value, class_table_proxy)
      return __to_class and __to_class(value)
    end
    class_table.to_class = to_class
    class_table['to_' .. name] = to_class
  end
end

--- Creates a new Lua class.
--
-- This function creates a new Lua class with the given name. It internally
-- generates the class table and its proxy, sets up conversion functions, and
-- locks down the class table to prevent direct modification. The class table
-- and its proxy are returned for further manipulation and instantiation.
--
-- @param name The name of the class
-- @return The created class table and its proxy
local function create_class(name)
  -- This is the metatable for instance of the class.
  local class_table = create_internal_class_table(name)
  local class_table_proxy = create_class_table_proxy(class_table)

  create_conversion_function(name, class_table, class_table_proxy)

  -- Lock down the class table.
  class_table.__metatable = class_table_proxy
  class_table.class = class_table_proxy

  return class_table, class_table_proxy
end

-- Callable object for defining classes with inheritance.
--
-- This object provides a method, `extends`, for defining classes with
-- inheritance. When called with the `extends` method, it creates a new class
-- table, sets up inheritance relationships, and returns a class definer object
-- for further class definition.
local class_callable = {
  extends = function(self, ...)
    local class_table, class_table_proxy = create_class(anonymous_class_name)
    local definer = create_class_definer(class_table, class_table_proxy)
    definer:extends(...)
    return definer
  end;
}

-- Metatable for defining and instantiating classes.
--
-- This metatable is used for defining and instantiating classes. It defines a
-- `__call` metamethod, which is invoked when the metatable is called like a
-- function. Depending on the argument provided, it either defines a new class
-- or instantiates an existing class.
local class_metatable = {
  __call = function(self, name_or_definition)
    local name, class_definition = class_argument_resolver(name_or_definition)
    local class_table, class_table_proxy = create_class(name)
    local definer = create_class_definer(class_table, class_table_proxy)
    if class_definition then
      return definer(class_definition)
    else
      return definer
    end
  end;
}

--- Metatable for defining and instantiating classes.
--
-- This metatable is used for defining and instantiating classes. It defines a
-- `__call` metamethod, which is invoked when the metatable is called like a
-- function. Depending on the argument provided, it either defines a new class
-- or instantiates an existing class.
class = setmetatable(class_callable, class_metatable)

return _M
