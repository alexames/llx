local unit = require 'llx.unit'
local compat = require 'llx.compat'
local llx = require 'llx'
local dataclass = require 'llx.dataclass'.dataclass

local hash = require 'llx.hash'.hash
local HashTable = require 'llx.hash_table'.HashTable

local _ENV = unit.create_test_env(_ENV)

describe('dataclass', function()
  describe('factory validation', function()
    it('should require a string name', function()
      expect(function() dataclass(42, {{name='x'}}) end).to.throw()
    end)

    it('should require a fields table', function()
      expect(function() dataclass('P', nil) end).to.throw()
    end)

    it('should require each field to have a name', function()
      expect(function()
        dataclass('P', {{type=llx.Integer}})
      end).to.throw()
    end)

    it('should reject duplicate field names', function()
      expect(function()
        dataclass('P', {{name='x'}, {name='x'}})
      end).to.throw()
    end)
  end)

  describe('positional construction', function()
    it('should populate fields from positional args', function()
      local Point = dataclass('Point', {
        {name='x', type=llx.Integer},
        {name='y', type=llx.Integer},
      })
      local p = Point(3, 4)
      expect(p.x).to.be_equal_to(3)
      expect(p.y).to.be_equal_to(4)
    end)

    it('should accept defaults for missing trailing args', function()
      local Point = dataclass('Point', {
        {name='x', type=llx.Integer},
        {name='y', type=llx.Integer, default=99},
      })
      local p = Point(3)
      expect(p.x).to.be_equal_to(3)
      expect(p.y).to.be_equal_to(99)
    end)

    it('should error on missing required field', function()
      local Point = dataclass('Point', {
        {name='x', type=llx.Integer},
        {name='y', type=llx.Integer},  -- no default
      })
      expect(function() Point(3) end).to.throw()
    end)
  end)

  describe('keyword construction', function()
    it('should populate fields from a keyword table', function()
      local Point = dataclass('Point', {
        {name='x', type=llx.Integer},
        {name='y', type=llx.Integer},
      })
      local p = Point{x=3, y=4}
      expect(p.x).to.be_equal_to(3)
      expect(p.y).to.be_equal_to(4)
    end)

    it('should fill defaults for missing fields', function()
      local Point = dataclass('Point', {
        {name='x', type=llx.Integer, default=0},
        {name='y', type=llx.Integer, default=0},
      })
      local p = Point{x=5}
      expect(p.x).to.be_equal_to(5)
      expect(p.y).to.be_equal_to(0)
    end)

    it('should error on missing required field via kwargs', function()
      local Point = dataclass('Point', {
        {name='x', type=llx.Integer},
        {name='y', type=llx.Integer},
      })
      expect(function() Point{x=3} end).to.throw()
    end)
  end)

  describe('mutability (default)', function()
    it('should allow direct field assignment', function()
      local Point = dataclass('Point', {{name='x'}, {name='y'}})
      local p = Point(1, 2)
      p.x = 99
      expect(p.x).to.be_equal_to(99)
    end)
  end)

  describe('immutable option', function()
    it('should reject assignment to fields', function()
      local Point = dataclass('Point',
        {{name='x'}, {name='y'}},
        {immutable=true})
      local p = Point(1, 2)
      -- Python's frozen dataclass raises AttributeError on field assignment.
      local ok, err = pcall(function() p.x = 99 end)
      expect(ok).to.be_false()
      expect(tostring(err)).to.contain('AttributeError')
    end)

    it('should still read fields correctly', function()
      local Point = dataclass('Point',
        {{name='x'}, {name='y'}},
        {immutable=true})
      local p = Point(1, 2)
      expect(p.x).to.be_equal_to(1)
      expect(p.y).to.be_equal_to(2)
    end)

    it('should reject assignment of new keys too', function()
      local Point = dataclass('Point',
        {{name='x'}, {name='y'}},
        {immutable=true})
      local p = Point(1, 2)
      expect(function() p.z = 99 end).to.throw()
    end)
  end)

  describe('__eq, __hash, __tostring', function()
    it('should compare equal for same field values', function()
      local Point = dataclass('Point', {{name='x'}, {name='y'}})
      expect(Point(1, 2) == Point(1, 2)).to.be_true()
    end)

    it('should compare unequal for different field values', function()
      local Point = dataclass('Point', {{name='x'}, {name='y'}})
      expect(Point(1, 2) == Point(1, 3)).to.be_false()
    end)

    it('should hash equal instances to the same value', function()
      local Point = dataclass('Point', {{name='x'}, {name='y'}})
      expect(hash(Point(1, 2))).to.be_equal_to(hash(Point(1, 2)))
    end)

    it('should be usable as a HashTable key', function()
      local Point = dataclass('Point', {{name='x'}, {name='y'}})
      local ht = HashTable()
      ht[Point(1, 2)] = 'origin-ish'
      expect(ht[Point(1, 2)]).to.be_equal_to('origin-ish')
    end)

    it('should tostring as Name(field=value, ...)', function()
      local Point = dataclass('Point', {{name='x'}, {name='y'}})
      expect(tostring(Point(3, 4))).to.be_equal_to('Point(x=3, y=4)')
    end)
  end)

  describe('introspection', function()
    it(':fields returns the declared field names in order', function()
      local Point = dataclass('Point', {{name='x'}, {name='y'}, {name='z'}})
      local p = Point(1, 2, 3)
      local f = p:fields()
      expect(f[1]).to.be_equal_to('x')
      expect(f[3]).to.be_equal_to('z')
    end)

    it(':as_table returns a plain map', function()
      local Point = dataclass('Point', {{name='x'}, {name='y'}})
      local p = Point(7, 8)
      local t = p:as_table()
      expect(t.x).to.be_equal_to(7)
      expect(t.y).to.be_equal_to(8)
    end)
  end)

  describe('replace', function()
    it('should produce a new instance with one field overridden', function()
      local Point = dataclass('Point', {{name='x'}, {name='y'}})
      local p = Point(1, 2)
      local q = p:replace{x = 99}
      expect(q.x).to.be_equal_to(99)
      expect(q.y).to.be_equal_to(2)
      expect(p.x).to.be_equal_to(1)  -- original unchanged
    end)

    it('should support immutable dataclasses', function()
      local Point = dataclass('Point',
        {{name='x'}, {name='y'}},
        {immutable=true})
      local p = Point(1, 2)
      local q = p:replace{x=99}
      expect(q.x).to.be_equal_to(99)
    end)

    it('should reject unknown field overrides', function()
      local Point = dataclass('Point', {{name='x'}, {name='y'}})
      expect(function()
        Point(1, 2):replace{nonexistent=1}
      end).to.throw()
    end)
  end)
end)

describe('dataclass called with an empty table', function()
  it('takes every default', function()
    local Config = llx.dataclass('Config', {
      {name = 'a', default = 1}, {name = 'b', default = 2},
    })
    expect(Config{}).to.be_equal_to(Config(1, 2))
  end)

  it('takes it as a value when a field is required', function()
    local Box = llx.dataclass('Box', {{name = 'items'}})
    local items = {}
    expect(rawequal(Box(items).items, items)).to.be_true()
  end)
end)


describe('dataclass arguments', function()
  it('takes an instance as a value, not as keywords', function()
    local Point = dataclass('Point', {{name = 'x'}, {name = 'y'}})
    local Box = dataclass('Box', {{name = 'x'}})
    local point = Point(1, 2)
    expect(rawequal(Box(point).x, point)).to.be_true()
    expect(rawequal(Box{x = point}.x, point)).to.be_true()
  end)

  it('rejects unknown keywords', function()
    local Config = dataclass('Config', {{name = 'host'}})
    local ok, err = pcall(function() Config{host = 'a', prot = 9} end)
    expect(ok).to.be_false()
    expect(err).to.contain('unknown field "prot"')
    expect(err).to.contain('test_dataclass')
  end)

  it('rejects extra positional arguments', function()
    local Config = dataclass('Config', {{name = 'host'}})
    local ok, err = pcall(function() Config('a', 1) end)
    expect(ok).to.be_false()
    expect(err).to.contain('expects at most 1 argument, got 2')
    expect(err).to.contain('test_dataclass')
  end)

  it('leaves the arguments of a subclass __init to it', function()
    local Point = dataclass('Point', {{name = 'x'}, {name = 'y'}})
    local Named = llx.class 'Named' : extends(Point) {
      __init = function(self, x, y, label) self.label = label end,
    }
    expect(Named(1, 2, 'here').label).to.be_equal_to('here')
  end)

  it('takes its fields from any sequence', function()
    local Point = dataclass('Point', llx.Tuple{{name = 'x'}, {name = 'y'}})
    expect(Point(1, 2).y).to.be_equal_to(2)
  end)
end)

describe('dataclass and other types', function()
  it('replace keeps the class of a subclass instance', function()
    local Point = dataclass('Point', {{name = 'x'}, {name = 'y'}})
    local Sub = llx.class 'Sub' : extends(Point) {}
    local replaced = Sub(1, 2):replace{x = 3}
    expect(llx.isinstance(replaced, Sub)).to.be_true()
    expect(replaced.x).to.be_equal_to(3)
    expect(replaced.y).to.be_equal_to(2)
  end)

  it('equals only instances of the same dataclass', function()
    local fields = {{name = 'x'}}
    local A, B = dataclass('A', fields), dataclass('B', fields)
    local Sub = llx.class 'Sub' : extends(A) {}
    local equals = compat.equals
    expect(equals(A(1), B(1))).to.be_false()
    expect(equals(A(1), {x = 1})).to.be_false()
    expect(equals({x = 1}, A(1))).to.be_false()
    expect(equals(A(1), Sub(1))).to.be_true()
    expect(hash(A(1))).to.be_equal_to(hash(Sub(1)))
  end)

  it('compares its fields as compat.equals does', function()
    local Box = dataclass('Box', {{name = 'x'}})
    expect(Box(llx.Tuple{1}) == Box({1})).to.be_true()
  end)

  it('presents the fields of a frozen instance to pairs', function()
    local Point = dataclass('Point', {{name = 'x'}, {name = 'y'}},
                            {immutable = true})
    local seen = {}
    local _, state = compat.pairs(Point(1, 2))
    expect(state).to.be_nil()
    for k, v in compat.pairs(Point(1, 2)) do seen[k] = v end
    expect(llx.Table.deep_equal(seen, {x = 1, y = 2})).to.be_true()
  end)
end)

if llx.main_file() then
  os.exit(unit.run_unit_tests() == 0 and 0 or 1)
end
