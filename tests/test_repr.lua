local unit = require 'llx.unit'
local llx = require 'llx'

local repr_module = require 'llx.repr'
local repr = repr_module.repr

local _ENV = unit.create_test_env(_ENV)

describe('repr', function()
  describe('nil values', function()
    it('should represent nil as the string nil', function()
      expect(repr(nil)).to.be_equal_to('nil')
    end)
  end)

  describe('number values', function()
    it('should represent positive integers', function()
      expect(repr(42)).to.be_equal_to('42')
    end)

    it('should represent zero', function()
      expect(repr(0)).to.be_equal_to('0')
    end)

    it('should represent negative numbers', function()
      expect(repr(-7)).to.be_equal_to('-7')
    end)

    it('should represent floating point numbers', function()
      expect(repr(3.14)).to.be_equal_to('3.14')
    end)
  end)

  describe('boolean values', function()
    it('should represent true as the string true', function()
      expect(repr(true)).to.be_equal_to('true')
    end)

    it('should represent false as the string false', function()
      expect(repr(false)).to.be_equal_to('false')
    end)
  end)

  describe('string values', function()
    it('should represent a simple string with quotes', function()
      expect(repr('hello')).to.be_equal_to('"hello"')
    end)

    it('should represent an empty string with quotes', function()
      expect(repr('')).to.be_equal_to('""')
    end)

    it('should escape special characters using string.format %%q', function()
      -- Lua 5.4 string.format %q uses backslash-newline for newlines
      local result = repr('line1\nline2')
      expect(result).to.be_equal_to(string.format('%q', 'line1\nline2'))
    end)

    it('should escape backslashes', function()
      local result = repr('a\\b')
      expect(result).to.be_equal_to('"a\\\\b"')
    end)

    it('should handle strings with double quotes', function()
      local result = repr('say "hi"')
      expect(result).to.be_equal_to(string.format('%q', 'say "hi"'))
    end)
  end)

  describe('table values', function()
    it('should represent an empty table', function()
      expect(repr({})).to.be_equal_to('{}')
    end)

    it('should represent non-empty arrays', function()
      expect(repr({1, 2, 3})).to.be_equal_to('{1,2,3}')
    end)

    it('should represent tables with string keys', function()
      expect(repr({a = 1})).to.be_equal_to('{a=1}')
    end)

    it('should represent nested tables', function()
      expect(repr({{1, 2}, {3, 4}})).to.be_equal_to('{{1,2},{3,4}}')
    end)

    it('should bracket-quote non-identifier keys', function()
      expect(repr({['a b'] = 1})).to.be_equal_to('{["a b"]=1}')
    end)
  end)

  describe('custom __repr metamethod', function()
    it('should use __repr when present', function()
      local obj = setmetatable({value = 42}, {
        __repr = function(self)
          return 'CustomObj(' .. tostring(self.value) .. ')'
        end
      })
      expect(repr(obj)).to.be_equal_to('CustomObj(42)')
    end)
  end)

  describe('other types', function()
    it('should return the type name for functions', function()
      expect(repr(function() end)).to.be_equal_to('function')
    end)

    it('should return the type name for coroutines', function()
      local co = coroutine.create(function() end)
      expect(repr(co)).to.be_equal_to('thread')
    end)
  end)
end)

describe('repr of awkward tables', function()
  it('brackets a key that is a reserved word', function()
    expect(repr({['end'] = 1})).to.be_equal_to('{["end"]=1}')
  end)

  it('marks a cycle', function()
    local t = {1}
    t[2] = t
    expect(repr(t)).to.be_equal_to('{1,{...}}')
    expect(repr(t)).to.be_equal_to('{1,{...}}')
  end)

  it('repeats a table that is shared but not cyclic', function()
    local shared = {1}
    expect(repr({shared, shared})).to.be_equal_to('{{1},{1}}')
  end)
end)

describe('repr of numbers', function()
  local compat = require 'llx.compat'

  local function read_back(value)
    return compat.load('return ' .. repr(value), 'repr', 't', {})()
  end

  it('should leave ordinary numbers as they are', function()
    expect(repr(0.1)).to.be_equal_to('0.1')
    expect(repr({0.1, 2.5, 1e100}))
        .to.be_equal_to('{0.1,2.5,1e+100}')
  end)

  it('should read back as the same number', function()
    for _, value in ipairs{0.1 + 0.2, 1 / 3, 2^53 - 1, 2^53, -2^60 - 2^10,
                           math.huge, -math.huge} do
      expect(read_back(value)).to.be_equal_to(value)
      expect(compat.math_type(read_back(value)))
          .to.be_equal_to(compat.math_type(value))
    end
    local nan = read_back(0 / 0)
    expect(nan ~= nan).to.be_true()
  end)
end)

describe('repr of deep tables', function()
  local function nest(depth, innermost)
    local t = innermost
    for _ = 1, depth do t = {t} end
    return t
  end

  it('should represent a table nested 250 deep', function()
    expect(repr(nest(250, {})))
        .to.be_equal_to(('{'):rep(251) .. ('}'):rep(251))
  end)

  it('should forget its tables when a __repr raises', function()
    local failing = true
    local t = nest(3, setmetatable({}, {__repr = function()
      if failing then error('no repr') end
      return 'ok'
    end}))
    expect(pcall(repr, t)).to.be_false()
    failing = false
    expect(repr(t)).to.be_equal_to('{{{ok}}}')
  end)
end)

describe('repr in coroutines', function()
  local can_yield = require 'llx.compat'.lua_version ~= '5.1'
      or require 'llx.compat'.luajit

  local shared = {1}
  local function value()
    local yielding = setmetatable({}, {__repr = function()
      coroutine.yield()
      return 'Y'
    end})
    return {yielding, shared}
  end

  it('keeps the walks of two coroutines apart', function()
    local results = {}
    local threads = {}
    for i = 1, 2 do
      threads[i] = coroutine.create(function()
        results[i] = repr(value())
      end)
    end
    for _ = 1, 2 do
      for i = 1, 2 do
        local ok, err = coroutine.resume(threads[i])
        expect(ok or err).to.be_true()
      end
    end
    expect(results[1] ~= nil and results[1] == results[2]).to.be_true()
  end, not can_yield)

  it('is unharmed by an abandoned one', function()
    local abandoned = value()
    coroutine.resume(coroutine.create(function() repr(abandoned) end))
    setmetatable(abandoned[1], nil)
    expect(repr(abandoned)).to.be_equal_to('{{},{1}}')
  end)
end)

if llx.main_file() then
  os.exit(unit.run_unit_tests() == 0 and 0 or 1)
end
