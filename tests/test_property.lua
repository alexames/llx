local class_module = require 'llx.class'
local decorated = require 'llx.decorator'.decorated
local decorator = require 'llx.decorator'
local property_module = require 'llx.property'
local unit = require 'llx.unit'
local llx = require 'llx'

local class = class_module.class
local Decorator = decorator.Decorator
local Property = property_module.Property
local property = property_module.property

local _ENV = unit.create_test_env(_ENV)

describe('Property', function()
  describe('Property class', function()
    it('should exist as a class', function()
      expect(Property).to_not.be_nil()
    end)

    it('should be a subclass of Decorator', function()
      local p = Property()
      expect(p).to_not.be_nil()
    end)

    it('should have a decorate method', function()
      local p = Property()
      expect(p.decorate).to.be_a('function')
    end)
  end)

  describe('property instance', function()
    it('should exist as an instance of Property', function()
      expect(property).to_not.be_nil()
    end)

  end)

  describe('getter-only property', function()
    it('should return value from getter', function()
      local Foo = class 'Foo' {
        __init = function(self, val)
          self._value = val
        end,
        [decorated('value', property)] = {
          get = function(self)
            return self._value
          end,
        },
      }
      local f = Foo(42)
      expect(f.value).to.be_equal_to(42)
    end)

    it('should throw error when trying to set a '
      .. 'getter-only property', function()
      local Foo = class 'Foo' {
        [decorated('value', property)] = {
          get = function(self)
            return self._value
          end,
        },
      }
      local f = Foo()
      expect(function() f.value = 100 end).to.throw()
    end)

    it('should return nil when backing field is not set', function()
      local Foo = class 'Foo' {
        [decorated('value', property)] = {
          get = function(self)
            return self._value
          end,
        },
      }
      local f = Foo()
      expect(f.value).to.be_nil()
    end)
  end)

  describe('setter-only property', function()
    it('should set value via setter', function()
      local Foo = class 'Foo' {
        [decorated('value', property)] = {
          set = function(self, v)
            self._value = v
          end,
        },
      }
      local f = Foo()
      f.value = 99
      expect(f._value).to.be_equal_to(99)
    end)

    it('should throw error when trying to get a '
      .. 'setter-only property', function()
      local Foo = class 'Foo' {
        [decorated('value', property)] = {
          set = function(self, v)
            self._value = v
          end,
        },
      }
      local f = Foo()
      f.value = 99
      expect(function() local x = f.value end).to.throw()
    end)
  end)

  describe('getter and setter property', function()
    it('should set and get value', function()
      local Foo = class 'Foo' {
        [decorated('value', property)] = {
          get = function(self)
            return self._value
          end,
          set = function(self, v)
            self._value = v
          end,
        },
      }
      local f = Foo()
      f.value = 123
      expect(f.value).to.be_equal_to(123)
    end)

    it('should allow updating value multiple times', function()
      local Foo = class 'Foo' {
        [decorated('value', property)] = {
          get = function(self)
            return self._value
          end,
          set = function(self, v)
            self._value = v
          end,
        },
      }
      local f = Foo()
      f.value = 10
      expect(f.value).to.be_equal_to(10)
      f.value = 20
      expect(f.value).to.be_equal_to(20)
      f.value = 30
      expect(f.value).to.be_equal_to(30)
    end)

    it('should have custom logic in getter', function()
      local Foo = class 'Foo' {
        [decorated('doubled', property)] = {
          get = function(self)
            return self._raw * 2
          end,
          set = function(self, v)
            self._raw = v
          end,
        },
      }
      local f = Foo()
      f.doubled = 5
      expect(f.doubled).to.be_equal_to(10)
    end)

    it('should have custom logic in setter', function()
      local Foo = class 'Foo' {
        [decorated('clamped', property)] = {
          get = function(self)
            return self._clamped
          end,
          set = function(self, v)
            if v < 0 then v = 0 end
            if v > 100 then v = 100 end
            self._clamped = v
          end,
        },
      }
      local f = Foo()
      f.clamped = 150
      expect(f.clamped).to.be_equal_to(100)
      f.clamped = -50
      expect(f.clamped).to.be_equal_to(0)
      f.clamped = 42
      expect(f.clamped).to.be_equal_to(42)
    end)
  end)

  describe('multiple properties on one class', function()
    it('should support multiple properties', function()
      local Foo = class 'Foo' {
        [decorated('x', property)] = {
          get = function(self) return self._x end,
          set = function(self, v) self._x = v end,
        },
        [decorated('y', property)] = {
          get = function(self) return self._y end,
          set = function(self, v) self._y = v end,
        },
      }
      local f = Foo()
      f.x = 10
      f.y = 20
      expect(f.x).to.be_equal_to(10)
      expect(f.y).to.be_equal_to(20)
    end)

    it('should keep properties independent', function()
      local Foo = class 'Foo' {
        [decorated('a', property)] = {
          get = function(self) return self._a end,
          set = function(self, v) self._a = v end,
        },
        [decorated('b', property)] = {
          get = function(self) return self._b end,
          set = function(self, v) self._b = v end,
        },
      }
      local f = Foo()
      f.a = 100
      f.b = 200
      expect(f.a).to_not.be_equal_to(f.b)
    end)
  end)

  describe('properties with inheritance', function()
    it('should inherit property from base class', function()
      local Base = class 'Base' {
        [decorated('value', property)] = {
          get = function(self) return self._value end,
          set = function(self, v) self._value = v end,
        },
      }
      local Derived = class 'Derived' : extends(Base) {}
      local d = Derived()
      d.value = 42
      expect(d.value).to.be_equal_to(42)
    end)

    it('should allow derived class to have its own properties', function()
      local Base = class 'Base' {
        [decorated('base_prop', property)] = {
          get = function(self) return self._base end,
          set = function(self, v) self._base = v end,
        },
      }
      local Derived = class 'Derived' : extends(Base) {
        [decorated('derived_prop', property)] = {
          get = function(self) return self._derived end,
          set = function(self, v) self._derived = v end,
        },
      }
      local d = Derived()
      d.base_prop = 10
      d.derived_prop = 20
      expect(d.base_prop).to.be_equal_to(10)
      expect(d.derived_prop).to.be_equal_to(20)
    end)
  end)

  describe('non-property fields', function()
    it('should still allow regular field access on '
      .. 'instances with properties', function()
      local Foo = class 'Foo' {
        [decorated('prop', property)] = {
          get = function(self) return self._prop end,
          set = function(self, v) self._prop = v end,
        },
        regular_field = 42,
      }
      local f = Foo()
      expect(f.regular_field).to.be_equal_to(42)
    end)

    it('should still allow regular field assignment on '
      .. 'instances with properties', function()
      local Foo = class 'Foo' {
        [decorated('prop', property)] = {
          get = function(self) return self._prop end,
          set = function(self, v) self._prop = v end,
        },
      }
      local f = Foo()
      f.normal = 'hello'
      expect(f.normal).to.be_equal_to('hello')
    end)
  end)

  describe('property instances are independent', function()
    it('should have independent state per instance', function()
      local Foo = class 'Foo' {
        [decorated('value', property)] = {
          get = function(self) return self._value end,
          set = function(self, v) self._value = v end,
        },
      }
      local f1 = Foo()
      local f2 = Foo()
      f1.value = 100
      f2.value = 200
      expect(f1.value).to.be_equal_to(100)
      expect(f2.value).to.be_equal_to(200)
    end)
  end)
end)

describe('property inheritance', function()
  local class = llx.class
  local property = llx.property.property

  it('works on a class whose base has no properties', function()
    local Base = class 'Base' { method = function() return 'method' end }
    local Sub = class 'Sub' : extends(Base) {
      [decorated('x', property)] = {get = function() return 1 end},
    }
    expect(Sub().x).to.be_equal_to(1)
    expect(Sub():method()).to.be_equal_to('method')
    expect(Sub().missing).to.be_nil()
  end)

  it('keeps a subclass property out of the base', function()
    local Base = class 'Base' {
      [decorated('x', property)] = {get = function() return 'x' end},
    }
    local Sub = class 'Sub' : extends(Base) {
      [decorated('y', property)] = {get = function() return 'y' end},
      method = function() return 'method' end,
    }
    local Leaf = class 'Leaf' : extends(Sub) {}
    expect(Base().y).to.be_nil()
    expect(Sub().x .. Sub().y).to.be_equal_to('xy')
    expect(Leaf().x .. Leaf().y).to.be_equal_to('xy')
    expect(Leaf():method()).to.be_equal_to('method')
  end)

  it('returns false from a getter', function()
    local X = class 'X' {
      [decorated('off', property)] = {get = function() return false end},
    }
    expect(X().off).to.be_false()
  end)

  it('names a property that cannot be set', function()
    local X = class 'X' {
      [decorated('x', property)] = {get = function() return 1 end},
    }
    local ok, err = pcall(function() X().x = 2 end)
    expect(ok).to.be_false()
    expect(err).to.contain('property "x" is read-only')
  end)
end)


describe('properties of several bases', function()
  local function make_property(name)
    return {
      get = function(self) return rawget(self, '_' .. name) or name end,
      set = function(self, v) rawset(self, '_' .. name, v) end,
    }
  end

  local A = class 'A' {
    [decorated('p', property)] = make_property('p'),
    shared = 'A',
  }
  local B = class 'B' {
    [decorated('q', property)] = make_property('q'),
    [decorated('shared', property)] = make_property('shared'),
  }

  it('are all readable and writable', function()
    local C = class 'C' : extends(A, B) {}
    for _, D in ipairs{C, class 'Leaf' : extends(C) {}} do
      local d = D()
      expect(d.p .. d.q).to.be_equal_to('pq')
      d.p, d.q = 1, 2
      expect(rawget(d, 'q')).to.be_nil()
      expect(rawget(d, '_p')).to.be_equal_to(1)
      expect(rawget(d, '_q')).to.be_equal_to(2)
      expect(d.q).to.be_equal_to(2)
    end
  end)

  it('are found in base order', function()
    local C = class 'C' : extends(A, B) {}
    local WithOwn = class 'WithOwn' : extends(A, B) {
      [decorated('own', property)] = make_property('own'),
    }
    expect(C().shared).to.be_equal_to('A')
    expect(WithOwn().shared).to.be_equal_to('A')
  end)

  it('are written past a custom __newindex of an earlier base', function()
    local written = {}
    local Custom = class 'Custom' {
      __newindex = function(self, k, v) written[k] = v end,
    }
    local d = (class 'D' : extends(Custom, B) {})()
    d.q, d.other = 1, 2
    expect(d._q).to.be_equal_to(1)
    expect(written.q).to.be_nil()
    expect(written.other).to.be_equal_to(2)
  end)
end)

describe('a plain field over an inherited property', function()
  it('wins whether or not the class declares properties', function()
    local Base = class 'Base' {
      [decorated('w', property)] = {get = function() return 'base' end},
    }
    local Plain = class 'Plain' : extends(Base) { w = 'derived' }
    local Mixed = class 'Mixed' : extends(Base) {
      w = 'derived',
      [decorated('h', property)] = {get = function() return 'h' end},
    }
    local Leaf = class 'Leaf' : extends(Mixed) {
      [decorated('i', property)] = {get = function() return 'i' end},
    }
    expect(Plain().w).to.be_equal_to('derived')
    expect(Mixed().w).to.be_equal_to('derived')
    expect(Mixed().h).to.be_equal_to('h')
    expect(Leaf().w).to.be_equal_to('derived')
  end)
end)

describe('a property hidden by a subclass field', function()
  local class = require 'llx.class' . class
  local decorated = require 'llx.decorator' . decorated
  local property = require 'llx.property' . property

  local function base()
    return class 'A' {
      [decorated('y', property)] = {get = function() return 'A' end},
    }
  end

  it('is written as a field', function()
    local Own = class 'Own' : extends(base()) {
      y = 5,
      [decorated('z', property)] = {get = function() return 'z' end},
    }
    local Plain = class 'Plain' : extends(base()) {y = 5}
    local First = class 'First' {y = 5}
    local Second = class 'Second' : extends(First, base()) {}
    for _, Class in ipairs{Own, Plain, Second} do
      local object = Class()
      expect(object.y).to.be_equal_to(5)
      object.y = 7
      expect(object.y).to.be_equal_to(7)
    end
  end)

  it('still writes through a custom __newindex', function()
    local written = {}
    local Base = class 'Base' {
      __newindex = function(t, k, v) written[k] = v end,
    }
    local Derived = class 'Derived' : extends(Base) {
      count = 0,
      [decorated('z', property)] = {get = function() return 'z' end},
    }
    Derived().count = 3
    expect(written.count).to.be_equal_to(3)
  end)

  it('leaves a base its own setter', function()
    local function with_y(prefix)
      return class(prefix) {
        [decorated('y', property)] = {
          get = function(self) return prefix .. self._y end,
          set = function(self, v) self._y = v end,
        },
      }
    end
    local A, B = with_y('A'), with_y('B')
    local S = class 'S' : extends(A) {
      [decorated('y', property)] = {
        get = function(self) return 'S' .. self._y end,
        set = function(self, v) A.__newindex(self, 'y', v * 2) end,
      },
    }
    local s = S()
    s.y = 4
    expect(s.y).to.be_equal_to('S8')

    local D = class 'D' : extends(A, B) {}
    local d = D()
    local seen
    rawset(d, '_y', 0)
    local C = class 'C' {
      [decorated('y', property)] = {set = function(_, v) seen = v end},
    }
    local E = class 'E' : extends(A, C) {}
    C.__newindex(E(), 'y', 3)
    expect(seen).to.be_equal_to(3)
    d.y = 1
    expect(d.y).to.be_equal_to('A1')
  end)

  it('is not hidden by the class field every class has', function()
    local K = class 'K' {
      [decorated('class', property)] = {get = function() return 'K3' end},
    }
    local L = class 'L' : extends(K) {
      [decorated('z', property)] = {get = function() return 'z' end},
    }
    expect(L().class).to.be_equal_to('K3')
  end)
end)

if llx.main_file() then
  os.exit(unit.run_unit_tests() == 0 and 0 or 1)
end
