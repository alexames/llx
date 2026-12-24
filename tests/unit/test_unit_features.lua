local llx = require 'llx'
local unit = require 'llx.unit'
local matchers_mod = require 'llx.unit.matchers'
local test_api = require 'llx.unit.test_api'

local _ENV = unit.create_test_env(_ENV)

-- Test throw matcher
describe('throw matcher', function()
  it('should pass when function throws', function()
    expect(function() error('boom') end).to.throw()
  end)

  it('should match specific error message', function()
    expect(function() error('specific error') end).to.throw('specific error')
  end)

  it('should fail when function does not throw', function()
    local ok = pcall(function()
      expect(function() return 1 end).to.throw()
    end)
    expect(ok).to.be_false()
  end)

  it('should pass to_not.throw when function succeeds', function()
    expect(function() return 1 end).to_not.throw()
  end)

  it('should fail to_not.throw when function throws', function()
    local ok = pcall(function()
      expect(function() error('oops') end).to_not.throw()
    end)
    expect(ok).to.be_false()
  end)

  it('should reject non-function argument', function()
    local ok = pcall(function()
      expect(42).to.throw()
    end)
    expect(ok).to.be_false()
  end)
end)

-- Test throw() "file:line:" prefix stripping (issue #66).
-- Errors are raised with level 0 so Lua does not prepend its
-- own position prefix, letting each fabricated shape be tested
-- exactly as written.
describe('throw message prefix stripping', function()
  it('strips a genuine Lua-generated prefix', function()
    expect(function()
      error('real boom')
    end).to.throw('real boom')
  end)

  it('strips a relative "file:line:" prefix', function()
    expect(function()
      error('src/foo.lua:12: boom', 0)
    end).to.throw('boom')
  end)

  it('strips a Windows absolute path prefix', function()
    expect(function()
      error('C:\\Users\\dev\\proj\\file.lua:123: boom', 0)
    end).to.throw('boom')
  end)

  it('preserves colons in the message body', function()
    expect(function()
      error('src/foo.lua:12: bad value: expected number', 0)
    end).to.throw('bad value: expected number')
  end)

  it('preserves colons after a Windows prefix', function()
    expect(function()
      error('C:\\proj\\file.lua:7: bad value: got nil', 0)
    end).to.throw('bad value: got nil')
  end)

  it('strips only the first prefix (lazy anchoring)', function()
    expect(function()
      error('src/foo.lua:12: inner.lua:34: nested', 0)
    end).to.throw('inner.lua:34: nested')
  end)

  it('keeps the raw message when there is no prefix', function()
    expect(function()
      error('no prefix here', 0)
    end).to.throw('no prefix here')
  end)

  it('keeps a message whose colon is not a position', function()
    expect(function()
      error('C: drive not ready', 0)
    end).to.throw('C: drive not ready')
  end)
end)

-- Test to_not.throw with an expected message (issue #90):
-- not throwing passes, throwing a different message passes,
-- throwing that exact (position-stripped) message fails.
describe('to_not.throw with expected message', function()
  it('passes when the function does not throw', function()
    expect(function() return 1 end).to_not.throw('boom')
  end)

  it('passes when a different message is thrown', function()
    expect(function() error('other') end).to_not.throw('boom')
  end)

  it('fails when the expected message is thrown', function()
    local ok = pcall(function()
      expect(function() error('boom') end).to_not.throw('boom')
    end)
    expect(ok).to.be_false()
  end)

  it('strips the position prefix before comparing', function()
    local ok = pcall(function()
      expect(function()
        error('src/foo.lua:12: boom', 0)
      end).to_not.throw('boom')
    end)
    expect(ok).to.be_false()
  end)

  it('passes for a non-string error and a string message', function()
    expect(function()
      error({code = 42})
    end).to_not.throw('boom')
  end)

  it('passes when a different exception object is thrown', function()
    expect(function()
      error({code = 42})
    end).to_not.throw({code = 42})
  end)

  it('fails when the expected exception object is thrown', function()
    local exception = {code = 42}
    local ok = pcall(function()
      expect(function() error(exception) end).to_not.throw(exception)
    end)
    expect(ok).to.be_false()
  end)
end)

-- Test expect.extend (custom matchers)
describe('expect.extend', function()
  test_api.expect_extend('be_divisible_by', function(divisor)
    return function(actual)
      if type(actual) ~= 'number' or type(divisor) ~= 'number' then
        return {
          pass = false,
          actual = tostring(actual),
          positive_message = 'be divisible by',
          negative_message = 'not be divisible by',
          expected = tostring(divisor)
        }
      end
      return {
        pass = actual % divisor == 0,
        actual = tostring(actual),
        positive_message = 'be divisible by',
        negative_message = 'not be divisible by',
        expected = tostring(divisor)
      }
    end
  end)

  it('should support custom matchers', function()
    expect(10).to.be_divisible_by(5)
    expect(10).to.be_divisible_by(2)
  end)

  it('should support negated custom matchers', function()
    expect(10).to_not.be_divisible_by(3)
  end)

  it('should reject invalid matcher name type', function()
    local ok = pcall(function()
      test_api.expect_extend(123, function()
        return function()
          return {
            pass = true, actual = '',
            positive_message = '',
            negative_message = '', expected = ''
          }
        end
      end)
    end)
    expect(ok).to.be_false()
  end)

  it('should reject non-function matcher', function()
    local ok = pcall(function()
      test_api.expect_extend('bad', 'not a function')
    end)
    expect(ok).to.be_false()
  end)
end)

-- Test it.todo and it.skip
describe('todo and skip', function()
  it.todo('should support this feature later')

  it.skip('this test is skipped', function()
    error('should not run')
  end)

  it('regular test should still run', function()
    expect(true).to.be_true()
  end)
end)

-- Test it.each (parameterized tests)
describe('parameterized tests with it.each', function()
  it.each({
    {2, true},
    {3, false},
    {4, true},
    {5, false},
  })('should check if %d is even: %s', function(n, expected)
    expect(n % 2 == 0).to.be_equal_to(expected)
  end)

  it.each({1, 2, 3})('value %d should be positive', function(n)
    expect(n > 0).to.be_true()
  end)
end)

-- Test has_length for tables
describe('has_length matcher', function()
  it('should check string length', function()
    expect('hello').to.have_length(5)
  end)

  it('should check table length', function()
    expect({1, 2, 3}).to.have_length(3)
  end)

  it('should check empty table length', function()
    expect({}).to.have_length(0)
  end)

  it('should fail for wrong length', function()
    local ok = pcall(function()
      expect({1, 2}).to.have_length(5)
    end)
    expect(ok).to.be_false()
  end)
end)

-- Test match_table (deep equality)
describe('match_table matcher', function()
  it('should match identical tables', function()
    expect({a = 1, b = 2}).to.match_table({a = 1, b = 2})
  end)

  it('should match nested tables', function()
    expect({a = {b = {c = 3}}}).to.match_table({a = {b = {c = 3}}})
  end)

  it('should match arrays', function()
    expect({1, 2, 3}).to.match_table({1, 2, 3})
  end)

  it('should fail for different values', function()
    local ok = pcall(function()
      expect({a = 1}).to.match_table({a = 2})
    end)
    expect(ok).to.be_false()
  end)

  it('should fail for missing keys', function()
    local ok = pcall(function()
      expect({a = 1}).to.match_table({a = 1, b = 2})
    end)
    expect(ok).to.be_false()
  end)

  it('should fail for extra keys', function()
    local ok = pcall(function()
      expect({a = 1, b = 2}).to.match_table({a = 1})
    end)
    expect(ok).to.be_false()
  end)
end)

-- Test yields_values (coroutine matcher)
describe('yields_values matcher', function()
  it('should match coroutine yield sequence', function()
    expect(function()
      coroutine.yield(1)
      coroutine.yield(2)
      coroutine.yield(3)
    end).to.yield_values({1, 2, 3})
  end)

  it('should match empty yields', function()
    expect(function() end).to.yield_values({})
  end)

  it('should fail for wrong yield sequence', function()
    local ok = pcall(function()
      expect(function()
        coroutine.yield(1)
        coroutine.yield(2)
      end).to.yield_values({1, 2, 3})
    end)
    expect(ok).to.be_false()
  end)

  it('should fail for non-function', function()
    local ok = pcall(function()
      expect(42).to.yield_values({1})
    end)
    expect(ok).to.be_false()
  end)
end)

-- Test is_assertion_failure distinction
describe('assertion failure vs error distinction', function()
  it('should identify assertion failures', function()
    local ok, err = pcall(function()
      expect(1).to.be_equal_to(2)
    end)
    expect(ok).to.be_false()
    expect(test_api.is_assertion_failure(err)).to.be_true()
  end)

  it('should not identify regular errors as assertion failures', function()
    local ok, err = pcall(function()
      error('regular error')
    end)
    expect(ok).to.be_false()
    expect(test_api.is_assertion_failure(err)).to.be_false()
  end)
end)

-- Test before_all / after_all lifecycle
describe('before_all / after_all lifecycle', function()
  local counter = 0

  before_all(function()
    counter = counter + 100
  end)

  it('should run before_all once before first test', function()
    expect(counter).to.be_equal_to(100)
  end)

  it('should not run before_all again for second test', function()
    expect(counter).to.be_equal_to(100)
  end)
end)

-- Test before_each / after_each
describe('before_each / after_each', function()
  local value = 0

  before_each(function()
    value = value + 1
  end)

  after_each(function()
    value = 0
  end)

  it('first test should see value = 1', function()
    expect(value).to.be_equal_to(1)
  end)

  it('second test should also see value = 1 (reset by after_each)', function()
    expect(value).to.be_equal_to(1)
  end)
end)

-- Test additional matchers
describe('additional matchers', function()
  it('should support be_truthy', function()
    expect(true).to.be_truthy()
    expect(1).to.be_truthy()
    expect('hello').to.be_truthy()
  end)

  it('should support be_falsy', function()
    expect(false).to.be_falsy()
    expect(nil).to.be_falsy()
  end)

  it('should support be_nil', function()
    expect(nil).to.be_nil()
    expect(1).to_not.be_nil()
  end)

  it('should support be_a for type checking', function()
    expect('hello').to.be_a('string')
    expect(42).to.be_a('number')
    expect(true).to.be_a('boolean')
    expect({}).to.be_a('table')
  end)

  it('should support be_near for floats', function()
    expect(3.14159).to.be_near(3.14, 0.01)
  end)

  it('should support be_positive and be_negative', function()
    expect(5).to.be_positive()
    expect(-3).to.be_negative()
  end)

  it('should support be_between', function()
    expect(5).to.be_between(1, 10)
    expect(1).to.be_between(1, 10)
    expect(10).to.be_between(1, 10)
  end)

  it('should support contain for strings', function()
    expect('hello world').to.contain('world')
    expect('hello world').to_not.contain('xyz')
  end)

  it('should support match_pattern', function()
    expect('hello123').to.match_pattern('%a+%d+')
    expect('hello').to_not.match_pattern('^%d+$')
  end)

  it('should support be_empty', function()
    expect('').to.be_empty()
    expect({}).to.be_empty()
    expect('x').to_not.be_empty()
  end)

  it('should support have_size', function()
    expect({a = 1, b = 2}).to.have_size(2)
  end)

  it('should support contain_element for tables', function()
    expect({1, 2, 3}).to.contain_element(2)
    expect({1, 2, 3}).to_not.contain_element(5)
  end)

  it('should support have_property', function()
    expect({name = 'test', value = 42}).to.have_property('name', 'test')
    expect({name = 'test'}).to.have_property('name')
  end)

  it('should support respond_to', function()
    local obj = {greet = function() return 'hi' end}
    expect(obj).to.respond_to('greet')
    expect(obj).to_not.respond_to('missing')
  end)

  it('should support have_keys', function()
    expect({a = 1, b = 2, c = 3}).to.have_keys('a', 'b')
  end)

  it('should support be_even and be_odd', function()
    expect(4).to.be_even()
    expect(3).to.be_odd()
    expect(4).to_not.be_odd()
    expect(3).to_not.be_even()
  end)

  it('should support satisfy (all_of)', function()
    expect(5).to.satisfy(
      matchers_mod.greater_than(0),
      matchers_mod.less_than(10)
    )
  end)

  it('should support satisfy_any (any_of)', function()
    expect(5).to.satisfy_any(
      matchers_mod.equals(5),
      matchers_mod.equals(10)
    )
  end)

  it('should support none_of', function()
    expect(5).to.none_of(
      matchers_mod.equals(3),
      matchers_mod.equals(7)
    )
  end)

  it('should support be_nan', function()
    expect(0/0).to.be_nan()
    expect(42).to_not.be_nan()
  end)
end)

-- Test describe.each (parameterized suites)
describe.each({
  {1, 1, 2},
  {2, 3, 5},
  {10, 20, 30},
})('addition: %d + %d = %d', function(a, b, expected)
  it('should compute correct sum', function()
    expect(a + b).to.be_equal_to(expected)
  end)
end)

-- Runs suites registered by `define` on their own, apart from the suites
-- under test, and answers what happened to each test.
local function run_apart(define, before_hooks, after_hooks)
  local before = #test_api.test_suites
  define()
  local suites = {}
  for i = #test_api.test_suites, before + 1, -1 do
    table.insert(suites, 1, table.remove(test_api.test_suites, i))
  end
  local outcomes = {}
  local function record(outcome)
    return function(_, name, successful)
      if outcome == 'ran' and not successful then outcome = 'failed' end
      table.insert(outcomes, name[#name] .. ' ' .. outcome)
      if outcome == 'failed' then outcome = 'ran' end
    end
  end
  local failures, count = test_api.run_suites(suites, nil, {
    prelude = llx.noop, finale = llx.noop, class_preamble = llx.noop,
    class_conclusion = llx.noop, test_begin = llx.noop,
    test_end = record('ran'), test_skip = record('skipped'),
    test_todo = record('todo'),
  }, before_hooks, after_hooks)
  return table.concat(outcomes, ', '), failures, count
end

describe('selecting tests', function()
  it('describe.skip skips the tests and the hooks', function()
    local hooks = 0
    expect((run_apart(function()
      describe.skip('skipped', function()
        before_all(function() hooks = hooks + 1 end)
        after_all(function() hooks = hooks + 1 end)
        it('a', llx.noop)
        describe('nested', function() it('b', llx.noop) end)
      end)
      describe('other', function() it('c', llx.noop) end)
    end))).to.be_equal_to('a skipped, b skipped, c ran')
    expect(hooks).to.be_equal_to(0)
  end)

  it('describe.only skips everything else', function()
    expect((run_apart(function()
      describe('other', function() it('a', llx.noop) end)
      describe('outer', function()
        it('b', llx.noop)
        describe.only('selected', function() it('c', llx.noop) end)
      end)
    end))).to.be_equal_to('a skipped, b skipped, c ran')
  end)

  it('it.only skips everything else, however deep it is', function()
    expect((run_apart(function()
      describe('other', function() it('a', llx.noop) end)
      describe.only('outer', function()
        it('b', llx.noop)
        describe('nested', function() it.only('c', llx.noop) end)
      end)
    end))).to.be_equal_to('a skipped, b skipped, c ran')
  end)
end)

describe('suite hooks', function()
  it('report an error in after_all', function()
    local outcomes, failures, count = run_apart(function()
      describe('suite', function()
        after_all(function() error('boom') end)
        it('a', llx.noop)
      end)
    end)
    expect(outcomes).to.be_equal_to('a ran, after_all failed')
    expect(failures).to.be_equal_to(1)
    expect(count).to.be_equal_to(2)
  end)

  it('fail every test when before_all raises', function()
    local outcomes, failures = run_apart(function()
      describe('suite', function()
        before_all(function() error('boom') end)
        it('a', llx.noop)
        describe('nested', function() it('b', llx.noop) end)
      end)
    end)
    expect(outcomes).to.be_equal_to('a failed, b failed')
    expect(failures).to.be_equal_to(2)
  end)

  it('run once each, in order', function()
    local log = {}
    local function note(name)
      return function() table.insert(log, name) end
    end
    run_apart(function()
      describe('outer', function()
        before_all(note('+outer'))
        after_all(note('-outer'))
        describe('inner', function()
          before_all(note('+inner'))
          after_all(note('-inner'))
          it('a', note('a'))
          it('b', note('b'))
        end)
      end)
    end)
    expect(table.concat(log, ' '))
      .to.be_equal_to('+outer +inner a b -inner -outer')
  end)
end)

describe('small unit fixes', function()
  it('listwise accepts empty lists', function()
    expect(matchers_mod.listwise(matchers_mod.equals, {})({}).pass)
      .to.be_true()
  end)

  it('it.each names a false case', function()
    expect((run_apart(function()
      describe('each', function() it.each({{false}})('is %s', llx.noop) end)
    end))).to.be_equal_to('is false ran')
  end)
end)

describe('hooks around nested blocks', function()
  it('run for a block that holds only blocks', function()
    local log = {}
    local function note(name)
      return function() table.insert(log, name) end
    end
    run_apart(function()
      describe('outer', function()
        before_all(note('+outer'))
        after_all(note('-outer'))
        describe('middle', function()
          before_all(note('+middle'))
          after_all(note('-middle'))
          describe('inner', function()
            before_all(note('+inner'))
            after_all(note('-inner'))
            it('a', note('a'))
          end)
          describe('sibling', function() it('b', note('b')) end)
        end)
      end)
    end)
    expect(table.concat(log, ' ')).to.be_equal_to(
      '+outer +middle +inner a b -inner -middle -outer')
  end)

  it('fail the tests under a block whose before_all raises', function()
    local inner_ran = false
    local outcomes, failures = run_apart(function()
      describe('outer', function()
        describe('middle', function()
          before_all(function() error('boom') end)
          it('a', llx.noop)
          describe('inner', function()
            before_all(function() inner_ran = true end)
            it('b', llx.noop)
          end)
        end)
        describe('other', function() it('c', llx.noop) end)
      end)
    end)
    expect(outcomes).to.be_equal_to('a failed, b failed, c ran')
    expect(failures).to.be_equal_to(2)
    expect(inner_ran).to.be_false()
  end)

  it('all run when a block has several of a kind', function()
    local log = {}
    local function note(name)
      return function() table.insert(log, name) end
    end
    run_apart(function()
      describe('suite', function()
        before_all(note('ba1'))
        before_all(note('ba2'))
        before_each(note('be1'))
        before_each(note('be2'))
        after_each(note('ae1'))
        after_each(note('ae2'))
        after_all(note('aa1'))
        after_all(note('aa2'))
        it('a', note('a'))
      end)
    end)
    expect(table.concat(log, ' '))
      .to.be_equal_to('ba1 ba2 be1 be2 a ae1 ae2 aa1 aa2')
  end)

  it('restore spies when before_each raises', function()
    local obj = {method = function() return 'original' end}
    run_apart(function()
      describe('suite', function()
        before_each(function()
          unit.spy_on(obj, 'method'):mock_return_value('fake')
          error('boom')
        end)
        it('a', llx.noop)
      end)
    end)
    expect(obj.method()).to.be_equal_to('original')
  end)
end)

describe('global hooks', function()
  it('fail every test when one before the suites raises', function()
    local after = 0
    local outcomes, failures = run_apart(function()
      describe('suite', function()
        it('a', llx.noop)
        it.skip('b', llx.noop)
      end)
    end, {function() error('boom') end}, {function() after = after + 1 end})
    expect(outcomes).to.be_equal_to('a failed, b skipped')
    expect(failures).to.be_equal_to(1)
    expect(after).to.be_equal_to(1)
  end)

  it('report an error in one after the suites', function()
    local outcomes, failures, count = run_apart(function()
      describe('suite', function() it('a', llx.noop) end)
    end, {}, {function() error('boom') end})
    expect(outcomes).to.be_equal_to('a ran, global_after_all failed')
    expect(failures).to.be_equal_to(1)
    expect(count).to.be_equal_to(2)
  end)

  -- The hooks are registered for good, so a fresh copy of the framework's
  -- registry takes them.
  for _, entry_point in ipairs({'run_tests', 'run_unit_tests'}) do
    it('run once each from ' .. entry_point, function()
      local names = {'llx.unit', 'llx.unit.test_api', 'llx.unit.runner'}
      local loaded = {}
      for _, name in ipairs(names) do
        loaded[name], package.loaded[name] = package.loaded[name], nil
      end
      local ok, fresh = pcall(require, 'llx.unit')
      for _, name in ipairs(names) do package.loaded[name] = loaded[name] end
      if not ok then error(fresh, 0) end
      local log = {}
      local function note(name)
        return function() table.insert(log, name) end
      end
      fresh.global_before_all(note('+global'))
      fresh.global_after_all(note('-global'))
      fresh.describe('one', function() fresh.it('a', note('a')) end)
      fresh.describe('two', function() fresh.it('b', note('b')) end)
      fresh[entry_point](nil, {
        prelude = llx.noop, finale = llx.noop, class_preamble = llx.noop,
        class_conclusion = llx.noop, test_begin = llx.noop,
        test_end = llx.noop,
      })
      expect(table.concat(log, ' ')).to.be_equal_to('+global a b -global')
    end)
  end
end)

describe('matcher edge cases', function()
  local function fails(assertion)
    local ok, err = pcall(assertion)
    return not ok and test_api.is_assertion_failure(err)
  end

  it('match_table accepts a table that appears twice', function()
    local shared = {1}
    expect({x = shared, y = shared}).to.match_table({x = {1}, y = {1}})
    expect({x = {1}, y = {1}}).to.match_table({x = shared, y = shared})
    expect({x = shared, y = shared}).to_not.match_table({x = {1}, y = {2}})
  end)

  it('match_table accepts tables that contain themselves', function()
    local a, b = {}, {}
    a.self, b.self = a, b
    expect(a).to.match_table(b)
  end)

  it('match_table fails against a value that is not a table', function()
    expect(fails(function() expect({1}).to.match_table(nil) end))
      .to.be_true()
    expect({1}).to_not.match_table('x')
  end)

  it('be_empty looks at what a collection holds', function()
    for _, name in ipairs({
        'List', 'Set', 'Tuple', 'Deque', 'Counter', 'OrderedDict', 'Heap',
        'HashTable'}) do
      expect(llx[name]({})).to.be_empty()
    end
    expect(llx.DefaultDict(llx.noop)).to.be_empty()
    expect(llx.StringView('')).to.be_empty()
    expect(llx.Set{1}).to_not.be_empty()
    expect(llx.Heap{1}).to_not.be_empty()
    expect(llx.Tuple{1}).to_not.be_empty()
    expect(llx.StringView('a')).to_not.be_empty()
    expect(llx.List{false}).to_not.be_empty()
    expect({a = 1}).to_not.be_empty()
    local hash_table = llx.HashTable()
    hash_table[llx.Tuple{1}] = 'one'
    expect(hash_table).to_not.be_empty()
  end)

  it('respond_to rejects a table that cannot be called', function()
    expect({field = {}}).to_not.respond_to('field')
    expect({field = llx.StringView('a')}).to_not.respond_to('field')
    expect({field = unit.Mock()}).to.respond_to('field')
  end)

  it('have_keys takes keys of any type', function()
    expect({[true] = 1}).to.have_keys(true)
    expect(fails(function() expect({}).to.have_keys(true) end)).to.be_true()
  end)

  it('yield_values counts a nil', function()
    local function yields_nil_first()
      coroutine.yield(nil)
      coroutine.yield(2)
    end
    expect(yields_nil_first).to.yield_values({nil, 2})
    expect(yields_nil_first).to_not.yield_values({2})
  end)

  it('expect_extend takes a matcher that needs its arguments', function()
    unit.expect_extend('be_a_multiple_of', function(n)
      return function(actual)
        return {
          pass = actual % n == 0,
          actual = tostring(actual),
          positive_message = 'be a multiple of',
          negative_message = 'not be a multiple of',
          expected = tostring(n),
        }
      end
    end)
    expect(10).to.be_a_multiple_of(5)
    expect(10).to_not.be_a_multiple_of(3)
  end)

  it('names the field a failing matcher left out', function()
    local ok, err = pcall(function()
      expect(1).to.match(function() return {pass = false, actual = '1'} end)
    end)
    expect(ok).to.be_false()
    expect(err).to.contain('missing required field: positive_message')
  end)
end)

describe('hooks of nested blocks', function()
  it('run around their tests, whatever the order of declaration', function()
    local log = {}
    local function note(name)
      return function() table.insert(log, name) end
    end
    run_apart(function()
      describe('outer', function()
        before_each(note('+outer'))
        describe('inner', function()
          before_each(note('+inner'))
          after_each(note('-inner'))
          it('a', note('a'))
        end)
        it('b', note('b'))
        after_each(note('-outer'))
        before_each(note('+late'))
      end)
    end)
    expect(table.concat(log, ' ')).to.be_equal_to(
      '+outer +late b -outer +outer +late +inner a -inner -outer')
  end)

  it('fail the test when they raise', function()
    for _, hook in ipairs({before_each, after_each}) do
      local outcomes, failures = run_apart(function()
        describe('outer', function()
          it('a', llx.noop)
          describe('inner', function()
            hook(function() error('boom') end)
            it('b', llx.noop)
          end)
        end)
      end)
      expect(outcomes).to.be_equal_to('a ran, b failed')
      expect(failures).to.be_equal_to(1)
    end
  end)

  it('all clean up, even when one of them raises', function()
    local log = {}
    local function note(name)
      return function()
        table.insert(log, name)
        if name == 'inner1' then error('boom') end
      end
    end
    local outcomes = run_apart(function()
      describe('outer', function()
        after_each(note('outer'))
        describe('inner', function()
          after_each(note('inner1'))
          after_each(note('inner2'))
          it('t', llx.noop)
        end)
      end)
    end)
    expect(outcomes).to.be_equal_to('t failed')
    expect(table.concat(log, ' ')).to.be_equal_to('inner1 inner2 outer')
  end)

  it('share self with the test', function()
    local seen
    run_apart(function()
      describe('outer', function()
        before_each(function(self) self.a = 1 end)
        describe('inner', function()
          before_each(function(self) self.b = 2 end)
          it('t', function(self) seen = self.a + self.b end)
        end)
      end)
    end)
    expect(seen).to.be_equal_to(3)
  end)

  it('report a raising global hook when no test runs', function()
    local outcomes, failures = run_apart(function()
      describe('suite', function() it.skip('a', llx.noop) end)
    end, {function() error('boom') end})
    expect(outcomes).to.be_equal_to('a skipped, global_before_all failed')
    expect(failures).to.be_equal_to(1)
  end)
end)

if llx.main_file() then
  os.exit(unit.run_unit_tests() == 0 and 0 or 1)
end
