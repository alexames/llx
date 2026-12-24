local unit = require 'llx.unit'
local llx = require 'llx'

local matches_schema = llx.matches_schema
local Schema = llx.Schema
local Number = llx.Number
local String = llx.String
local Integer = llx.Integer
local Boolean = llx.Boolean
local Table = llx.Table
local List = llx.List

local _ENV = unit.create_test_env(_ENV)

describe('Schema', function()
  describe('construction', function()
    it('should create a schema with a type field', function()
      local schema = Schema { type = Number }
      expect(schema.type).to.be_equal_to(Number)
    end)

    it('should set __name from title if provided', function()
      local schema = Schema { type = Number, title = 'MyNumber' }
      expect(schema.__name).to.be_equal_to('MyNumber')
    end)

    it('should default __name to Schema when no title is given', function()
      local schema = Schema { type = Number }
      expect(schema.__name).to.be_equal_to('Schema')
    end)

    it('should use __name field if provided directly', function()
      local schema = Schema { type = Number, __name = 'DirectName' }
      expect(schema.__name).to.be_equal_to('DirectName')
    end)

    it('should have a tostring that returns __name', function()
      local schema = Schema { type = Number, title = 'Age' }
      expect(tostring(schema)).to.be_equal_to('Age')
    end)

    it('should add __isinstance method to the schema', function()
      local schema = Schema { type = Number }
      expect(type(schema.__isinstance)).to.be_equal_to('function')
    end)

    it('should not mutate the input definition table', function()
      local definition = { type = Number, title = 'Age' }
      Schema(definition)
      expect(definition.__isinstance).to.be_nil()
      expect(definition.__name).to.be_nil()
      expect(getmetatable(definition)).to.be_nil()
    end)

    it('should produce independent wrappers from the same input', function()
      local definition = { type = Number }
      local a = Schema(definition)
      local b = Schema(definition)
      a.extra = 'a-only'
      expect(b.extra).to.be_nil()
    end)
  end)
end)

describe('matches_schema', function()
  describe('simple type validation', function()
    it('should accept a number for a Number schema', function()
      local schema = Schema { type = Number }
      expect(matches_schema(schema, 42)).to.be_true()
    end)

    it('should reject a string for a Number schema', function()
      expect(function()
        matches_schema(Schema { type = Number }, 'hello')
      end).to.throw()
    end)

    it('should accept a string for a String schema', function()
      local schema = Schema { type = String }
      expect(matches_schema(schema, 'hello')).to.be_true()
    end)

    it('should reject a number for a String schema', function()
      expect(function()
        matches_schema(Schema { type = String }, 42)
      end).to.throw()
    end)

    it('should accept a boolean for a Boolean schema', function()
      local schema = Schema { type = Boolean }
      expect(matches_schema(schema, true)).to.be_true()
    end)

    it('should accept false for a Boolean schema', function()
      local schema = Schema { type = Boolean }
      expect(matches_schema(schema, false)).to.be_true()
    end)

    it('should reject a number for a Boolean schema', function()
      expect(function()
        matches_schema(Schema { type = Boolean }, 42)
      end).to.throw()
    end)

    it('should accept a table for a Table schema', function()
      local schema = Schema { type = Table }
      expect(matches_schema(schema, {})).to.be_true()
    end)

    it('should reject a string for a Table schema', function()
      expect(function()
        matches_schema(Schema { type = Table }, 'hello')
      end).to.throw()
    end)
  end)

  describe('nothrow mode', function()
    it('should return true for matching values', function()
      local schema = Schema { type = Number }
      local result = matches_schema(schema, 42, true)
      expect(result).to.be_true()
    end)

    it('should return false for non-matching values', function()
      local schema = Schema { type = Number }
      local result = matches_schema(schema, 'hello', true)
      expect(result).to.be_false()
    end)

    it('should return an exception as second value on failure', function()
      local schema = Schema { type = Number }
      local result, exception = matches_schema(schema, 'hello', true)
      expect(result).to.be_false()
      expect(exception).to_not.be_nil()
    end)
  end)

  describe('Schema __isinstance', function()
    it('should return true for matching values via isinstance', function()
      local schema = Schema { type = Number }
      expect(llx.isinstance(42, schema)).to.be_true()
    end)

    it('should return false for non-matching values via isinstance', function()
      local schema = Schema { type = Number }
      expect(llx.isinstance('hello', schema)).to.be_false()
    end)
  end)
end)

describe('one_of constraint', function()
  it('should accept a value that is in the list', function()
    local schema = Schema { type = String, one_of = {'red', 'green', 'blue'} }
    expect(matches_schema(schema, 'red')).to.be_true()
  end)

  it('should reject a value that is not in the list', function()
    expect(function()
      matches_schema(
        Schema { type = String, one_of = {'red', 'green', 'blue'} },
        'yellow')
    end).to.throw()
  end)

  it('should work with numeric values', function()
    local schema = Schema { type = Integer, one_of = {1, 2, 3} }
    expect(matches_schema(schema, 2)).to.be_true()
    expect(function() matches_schema(schema, 4) end).to.throw()
  end)

  it('should include the allowed list in the error message', function()
    local schema = Schema { type = String, one_of = {'a', 'b'} }
    local ok, err = matches_schema(schema, 'c', true)
    expect(ok).to.be_false()
    expect(err.what).to.contain('a')
    expect(err.what).to.contain('b')
  end)
end)

describe('predicate constraint', function()
  it('should accept when predicate returns truthy', function()
    local schema = Schema {
      type = Integer,
      predicate = function(v) return v % 2 == 0 end,
    }
    expect(matches_schema(schema, 4)).to.be_true()
  end)

  it('should reject when predicate returns false', function()
    expect(function()
      matches_schema(
        Schema {
          type = Integer,
          predicate = function(v) return v % 2 == 0 end,
        },
        5)
    end).to.throw()
  end)

  it('should use the predicate-supplied error message', function()
    local schema = Schema {
      type = Integer,
      predicate = function(v)
        if v < 0 then return false, 'must be non-negative' end
        return true
      end,
    }
    local ok, err = matches_schema(schema, -1, true)
    expect(ok).to.be_false()
    expect(err.what).to.contain('must be non-negative')
  end)

  it('should fall back to a default message when predicate '
    .. 'returns only false', function()
    local schema = Schema {
      type = Integer,
      predicate = function() return false end,
    }
    local ok, err = matches_schema(schema, 42, true)
    expect(ok).to.be_false()
    expect(err.what).to.contain('failed predicate')
  end)
end)

describe('Number __validate', function()
  describe('multiple_of', function()
    it('should accept a value that is a multiple', function()
      local schema = Schema { type = Number, multiple_of = 3 }
      expect(matches_schema(schema, 9)).to.be_true()
    end)

    it('should reject a value that is not a multiple', function()
      expect(function()
        matches_schema(Schema { type = Number, multiple_of = 3 }, 7)
      end).to.throw()
    end)

    it('should accept zero as a multiple of any number', function()
      local schema = Schema { type = Number, multiple_of = 5 }
      expect(matches_schema(schema, 0)).to.be_true()
    end)
  end)

  describe('minimum', function()
    it('should accept a value greater than minimum', function()
      local schema = Schema { type = Number, minimum = 5 }
      expect(matches_schema(schema, 10)).to.be_true()
    end)

    it('should accept a value equal to minimum (inclusive)', function()
      local schema = Schema { type = Number, minimum = 5 }
      expect(matches_schema(schema, 5)).to.be_true()
    end)

    it('should reject a value less than minimum', function()
      expect(function()
        matches_schema(Schema { type = Number, minimum = 5 }, 3)
      end).to.throw()
    end)

    it('should produce a SchemaConstraintFailureException', function()
      -- Regression: the exception class was previously referenced
      -- as a bare global in number.lua and string.lua, which
      -- worked by accident (any thrown error satisfied .throw())
      -- but produced a "module does not contain field" Lua error
      -- in nothrow mode instead of the real exception.
      local SchemaConstraintFailureException =
        llx.exceptions.SchemaConstraintFailureException
      local ok, err = matches_schema(
        Schema { type = Number, minimum = 5 }, 3, true)
      expect(ok).to.be_false()
      expect(llx.isinstance(err, SchemaConstraintFailureException))
        .to.be_true()
    end)
  end)

  describe('maximum', function()
    it('should accept a value less than maximum', function()
      local schema = Schema { type = Number, maximum = 10 }
      expect(matches_schema(schema, 5)).to.be_true()
    end)

    it('should accept a value equal to maximum (inclusive)', function()
      local schema = Schema { type = Number, maximum = 10 }
      expect(matches_schema(schema, 10)).to.be_true()
    end)

    it('should reject a value greater than maximum', function()
      expect(function()
        matches_schema(Schema { type = Number, maximum = 10 }, 15)
      end).to.throw()
    end)
  end)
end)

describe('String __validate', function()
  describe('min_length', function()
    it('should accept a string at minimum length', function()
      local schema = Schema { type = String, min_length = 3 }
      expect(matches_schema(schema, 'abc')).to.be_true()
    end)

    it('should accept a string longer than minimum length', function()
      local schema = Schema { type = String, min_length = 3 }
      expect(matches_schema(schema, 'abcdef')).to.be_true()
    end)

    it('should reject a string shorter than minimum length', function()
      expect(function()
        matches_schema(Schema { type = String, min_length = 3 }, 'ab')
      end).to.throw()
    end)

    it('should produce a SchemaConstraintFailureException', function()
      local SchemaConstraintFailureException =
        llx.exceptions.SchemaConstraintFailureException
      local ok, err = matches_schema(
        Schema { type = String, min_length = 3 }, 'ab', true)
      expect(ok).to.be_false()
      expect(llx.isinstance(err, SchemaConstraintFailureException))
        .to.be_true()
    end)
  end)

  describe('max_length', function()
    it('should accept a string at maximum length', function()
      local schema = Schema { type = String, max_length = 5 }
      expect(matches_schema(schema, 'abcde')).to.be_true()
    end)

    it('should accept a string shorter than maximum length', function()
      local schema = Schema { type = String, max_length = 5 }
      expect(matches_schema(schema, 'abc')).to.be_true()
    end)

    it('should reject a string longer than maximum length', function()
      expect(function()
        matches_schema(Schema { type = String, max_length = 5 }, 'abcdef')
      end).to.throw()
    end)
  end)

  describe('pattern', function()
    it('should accept a string matching the pattern', function()
      local schema = Schema { type = String, pattern = '^%d+$' }
      expect(matches_schema(schema, '12345')).to.be_true()
    end)

    it('should reject a string not matching the pattern', function()
      expect(function()
        matches_schema(Schema { type = String, pattern = '^%d+$' }, 'abc')
      end).to.throw()
    end)

    it('should accept partial matches within the string', function()
      local schema = Schema { type = String, pattern = '%d+' }
      expect(matches_schema(schema, 'abc123def')).to.be_true()
    end)
  end)

  describe('combined constraints', function()
    it('should accept a string satisfying both min and max length', function()
      local schema = Schema { type = String, min_length = 2, max_length = 5 }
      expect(matches_schema(schema, 'abc')).to.be_true()
    end)

    it('should reject a string violating min_length '
      .. 'even if pattern matches', function()
      expect(function()
        matches_schema(
          Schema { type = String, min_length = 5, pattern = '^%a+$' }, 'abc')
      end).to.throw()
    end)
  end)
end)

describe('Table __validate', function()
  describe('properties', function()
    it('should validate nested properties', function()
      local schema = Schema {
        type = Table,
        properties = {
          name = { type = String },
          age = { type = Number },
        },
      }
      expect(matches_schema(schema, { name = 'Alice', age = 30 })).to.be_true()
    end)

    it('should reject a table with a property of wrong type', function()
      local schema = Schema {
        type = Table,
        properties = {
          name = { type = String },
        },
      }
      expect(function()
        matches_schema(schema, { name = 42 })
      end).to.throw()
    end)

    it('should allow extra properties not in schema', function()
      local schema = Schema {
        type = Table,
        properties = {
          name = { type = String },
        },
      }
      expect(matches_schema(
        schema, { name = 'Alice', extra = true }
      )).to.be_true()
    end)

    it('should accept a table with missing optional properties', function()
      local schema = Schema {
        type = Table,
        properties = {
          name = { type = String },
          age = { type = Number },
        },
      }
      expect(matches_schema(schema, { name = 'Alice' })).to.be_true()
    end)
  end)

  describe('required fields', function()
    it('should accept a table with all required fields present', function()
      local schema = Schema {
        type = Table,
        properties = {
          name = { type = String },
          age = { type = Number },
        },
        required = { 'name', 'age' },
      }
      expect(matches_schema(schema, { name = 'Alice', age = 30 })).to.be_true()
    end)

    it('should reject a table missing a required field', function()
      local schema = Schema {
        type = Table,
        properties = {
          name = { type = String },
          age = { type = Number },
        },
        required = { 'name', 'age' },
      }
      expect(function()
        matches_schema(schema, { name = 'Alice' })
      end).to.throw()
    end)

    it('should reject a table missing all required fields', function()
      local schema = Schema {
        type = Table,
        properties = {
          name = { type = String },
        },
        required = { 'name' },
      }
      expect(function()
        matches_schema(schema, {})
      end).to.throw()
    end)

    it('should return false in nothrow mode for missing '
      .. 'required field', function()
      local schema = Schema {
        type = Table,
        properties = {
          name = { type = String },
        },
        required = { 'name' },
      }
      local result = matches_schema(schema, {}, true)
      expect(result).to.be_false()
    end)
  end)

  describe('nested schemas', function()
    it('should validate deeply nested properties', function()
      local schema = Schema {
        type = Table,
        properties = {
          address = {
            type = Table,
            properties = {
              city = { type = String },
              zip = { type = Number },
            },
          },
        },
      }
      expect(matches_schema(schema, {
        address = { city = 'Springfield', zip = 62701 }
      })).to.be_true()
    end)

    it('should reject deeply nested property of wrong type', function()
      local schema = Schema {
        type = Table,
        properties = {
          address = {
            type = Table,
            properties = {
              city = { type = String },
            },
          },
        },
      }
      expect(function()
        matches_schema(schema, { address = { city = 123 } })
      end).to.throw()
    end)

    it('should validate nested properties with constraints', function()
      local schema = Schema {
        type = Table,
        properties = {
          name = { type = String, min_length = 1 },
        },
        required = { 'name' },
      }
      expect(matches_schema(schema, { name = 'Alice' })).to.be_true()
    end)

    it('should reject nested properties failing constraints', function()
      local schema = Schema {
        type = Table,
        properties = {
          name = { type = String, min_length = 5 },
        },
        required = { 'name' },
      }
      expect(function()
        matches_schema(schema, { name = 'Al' })
      end).to.throw()
    end)
  end)
end)

describe('schema validation of containers', function()
  local matches_schema = llx.matches_schema
  local Schema, List, Number = llx.Schema, llx.List, llx.Number

  it('reports an invalid list item', function()
    local schema = Schema{type = List, items = {type = Number}}
    local ok, err = matches_schema(schema, List{1, 'x'}, true)
    expect(ok).to.be_false()
    expect(#err.exception_list).to.be_equal_to(1)
    expect(matches_schema(schema, List{1, 2}, true)).to.be_true()
  end)

  it('checks prefix_items without items', function()
    local schema = Schema{type = List, prefix_items = {{type = Number}}}
    expect((matches_schema(schema, List{'x'}, true))).to.be_false()
    expect(matches_schema(schema, List{1, 'x'}, true)).to.be_true()
  end)

  it('requires fields that properties does not describe', function()
    for _, properties in ipairs{false, {b = {type = Number}}} do
      local schema = Schema{
        type = llx.Table, required = {'a'}, properties = properties or nil,
      }
      expect((matches_schema(schema, {}, true))).to.be_false()
      expect(matches_schema(schema, {a = 1}, true)).to.be_true()
    end
  end)
end)

describe('schema failure reports', function()
  it('keeps the path of a nested failure', function()
    local schema = Schema{type = Table, properties = {
      a = {type = Table, properties = {b = {type = Integer}},
           required = {'c'}}}}
    local ok, err = matches_schema(schema, {a = {b = 'x'}}, true)
    expect(ok).to.be_false()
    local missing, mismatch =
        require('llx.compat').unpack(err.exception_list[1].exception_list)
    expect(table.concat(missing.path, '.')).to.be_equal_to('a')
    expect(table.concat(mismatch.path, '.')).to.be_equal_to('a.b')
  end)

  it('gives the reason of a schema used as a type', function()
    local positive = Schema{type = Integer, minimum = 1}
    local schema = Schema{type = Table, properties = {a = {type = positive}}}
    expect(matches_schema(schema, {a = 1}, true)).to.be_true()
    local _, err = matches_schema(schema, {a = 0}, true)
    expect(err.what:find('`a`: expected minimum', 1, true)).to_not.be_nil()
    expect((matches_schema({type = positive, one_of = {1}}, 2, true)))
        .to.be_false()
  end)

  it('reports a value with a protected metatable', function()
    local locked = setmetatable({}, {__metatable = true})
    local ok, err = matches_schema({type = Integer}, locked, true)
    expect(ok).to.be_false()
    expect(err.what:find('Integer expected, got Table', 1, true))
        .to_not.be_nil()
  end)
end)

describe('type_schemas', function()
  local Union = llx.Union

  it('applies an entry named for a number subtype', function()
    local schema = Schema{type = Union{Integer, String}, type_schemas = {
      Integer = {type = Integer, minimum = 0}}}
    expect((matches_schema(schema, -5, true))).to.be_false()
    expect(matches_schema(schema, 5, true)).to.be_true()
    expect(matches_schema(schema, 'x', true)).to.be_true()
  end)

  it('applies every entry that names the value', function()
    local schema = Schema{type = Union{Number, String}, type_schemas = {
      Integer = {type = Integer, minimum = 0},
      Number = {type = Number, maximum = 10}}}
    expect((matches_schema(schema, -5, true))).to.be_false()
    expect((matches_schema(schema, 11, true))).to.be_false()
    expect(matches_schema(schema, -5.5, true)).to.be_true()
  end)

  it('applies the entry of a base class to a subclass', function()
    local Base = llx.class 'Base' {}
    local Derived = llx.class 'Derived' : extends(Base) {}
    local schema = Schema{type = Union{Base, String}, type_schemas = {
      Base = {type = Base, predicate = function(v) return v.ok end}}}
    local good, bad = Derived(), Derived()
    good.ok = true
    expect(matches_schema(schema, good, true)).to.be_true()
    expect((matches_schema(schema, bad, true))).to.be_false()
  end)
end)

if llx.main_file() then
  os.exit(unit.run_unit_tests() == 0 and 0 or 1)
end
