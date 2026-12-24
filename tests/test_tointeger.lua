local unit = require 'llx.unit'
local llx = require 'llx'
local compat = require 'llx.compat'

local tointeger_module = require 'llx.tointeger'
local tointeger = tointeger_module.tointeger

local _ENV = unit.create_test_env(_ENV)

describe('tointeger', function()
  describe('integer values', function()
    it('should pass through positive integers', function()
      expect(tointeger(5)).to.be_equal_to(5)
    end)

    it('should pass through zero', function()
      expect(tointeger(0)).to.be_equal_to(0)
    end)

    it('should pass through negative integers', function()
      expect(tointeger(-3)).to.be_equal_to(-3)
    end)

    it('should pass through large integers', function()
      expect(tointeger(1000000)).to.be_equal_to(1000000)
    end)
  end)

  describe('float values', function()
    it('should floor positive floats', function()
      expect(tointeger(3.7)).to.be_equal_to(3)
    end)

    it('should floor values just below an integer', function()
      expect(tointeger(4.999)).to.be_equal_to(4)
    end)

    it('should floor positive floats with small fractional parts', function()
      expect(tointeger(2.1)).to.be_equal_to(2)
    end)

    it('should floor negative floats toward negative infinity', function()
      expect(tointeger(-2.5)).to.be_equal_to(-3)
    end)

    it('should floor 0.5 to 0', function()
      expect(tointeger(0.5)).to.be_equal_to(0)
    end)

    it('should handle float-represented integers', function()
      expect(tointeger(5.0)).to.be_equal_to(5)
    end)
  end)

  describe('custom __tointeger metamethod', function()
    it('should delegate to __tointeger when present', function()
      local obj = setmetatable({value = 42}, {
        __tointeger = function(self)
          return self.value
        end
      })
      expect(tointeger(obj)).to.be_equal_to(42)
    end)

    it('should use __tointeger result over default behavior', function()
      local obj = setmetatable({}, {
        __tointeger = function(self)
          return 99
        end
      })
      expect(tointeger(obj)).to.be_equal_to(99)
    end)

    it('should allow __tointeger to return negative values', function()
      local obj = setmetatable({}, {
        __tointeger = function(self)
          return -10
        end
      })
      expect(tointeger(obj)).to.be_equal_to(-10)
    end)

    it('should allow __tointeger to return zero', function()
      local obj = setmetatable({}, {
        __tointeger = function(self)
          return 0
        end
      })
      expect(tointeger(obj)).to.be_equal_to(0)
    end)
  end)
end)


describe('tointeger out of range', function()
  it('should raise rather than return a float', function()
    for _, value in ipairs{1e300, -1e300, 1 / 0, -1 / 0, 0 / 0, 2 ^ 63} do
      local ok, err = pcall(tointeger, value)
      expect(ok).to.be_false()
      expect(llx.isinstance(err, llx.exceptions.ValueException))
        .to.be_true()
    end
  end)

  it('should accept the smallest integer', function()
    expect(tointeger(-2 ^ 63)).to.be_equal_to(-2 ^ 63)
  end)
end)

describe('tointeger of a string', function()
  it('reads an integer exactly', function()
    local tointeger = require 'llx.tointeger' . tointeger
    expect(compat.format('%d', tointeger('9223372036854775807')))
      .to.be_equal_to('9223372036854775807')
    expect(compat.format('%d', tointeger('9007199254740993')))
      .to.be_equal_to('9007199254740993')
  end, not compat.has_integer_subtype)
end)

if llx.main_file() then
  os.exit(unit.run_unit_tests() == 0 and 0 or 1)
end
