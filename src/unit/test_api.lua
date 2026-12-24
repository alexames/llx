-- test_api.lua
-- describe/it/expect API for unit testing
--
-- @module llx.unit.test_api

local compat = require 'llx.compat'
local llx = require 'llx'
local matchers = require 'llx.unit.matchers'
local mock_module = require 'llx.unit.mock'
local truthy, falsey = require 'llx.truthy' {'truthy', 'falsey'}

local class = llx.class
local Mock = mock_module.Mock

-- Sentinel type for assertion failures (distinct from unexpected errors)
local ASSERTION_FAILURE = {}

-- Helper function to evaluate a matcher and throw an error if it doesn't pass
local function evaluate_matcher(actual, matcher, level)
  level = level or 3
  local result = matcher(actual)
  if type(result) ~= 'table' or result.pass == nil then
    error('Matcher must return a table with pass, '
      .. 'actual, positive_message, '
      .. 'negative_message, and expected fields',
      level)
  end
  if not result.pass then
    for _, field in ipairs{
        'actual', 'positive_message', 'negative_message', 'expected'} do
      if result[field] == nil then
        error('Matcher result missing required field: ' .. field, level)
      end
    end
    local msg = 'expected ' .. result.actual
      .. '\nto ' .. result.positive_message
      .. '\n  ' .. result.expected
    error(setmetatable({message = msg, type = ASSERTION_FAILURE}, {
      __tostring = function(self) return self.message end
    }), level)
  end
end

--- Checks if an error is an assertion failure
-- (as opposed to an unexpected error).
local function is_assertion_failure(err)
  return type(err) == 'table' and err.type == ASSERTION_FAILURE
end

--- Strips a leading "file:line: " position prefix from a string
-- error message. Anchors on the line number (":%d+: ") instead of
-- counting colons, so Windows drive letters ("C:\...") do not
-- confuse the strip. Lazy matching removes only the shortest such
-- prefix, preserving any ":N:" sequences in the message itself.
-- Returns the value unchanged when it is not a string or when no
-- prefix matches.
local function strip_error_position(exception)
  if type(exception) == 'string' then
    local stripped = exception:match('^.-:%d+: (.*)')
    if stripped then
      return stripped
    end
  end
  return exception
end

-- Context stack for nested describe blocks
local describe_context_stack = {}

-- Global test suites registered via describe
local test_suites = llx.Table{}

-- Global lifecycle hooks
local global_before_all_hooks = {}
local global_after_all_hooks = {}

--- Public table for registering custom matchers.
-- Users can add their own matchers by assigning to this table.
-- Matchers should be functions that take arguments and
-- return a matcher function.
-- For example: matchers.be_equal_to = matchers.equals
local custom_matchers = {}

--- Registers a custom matcher.
-- The matcher function should accept arguments and return
-- a function that accepts the actual value and returns a
-- result table with pass, actual, positive_message,
-- negative_message, and expected fields.
-- @param name The name of the matcher (string)
-- @param matcher_fn The matcher creator function
local function expect_extend(name, matcher_fn)
  if type(name) ~= 'string' then
    error('expect.extend: name must be a string, got ' .. type(name), 2)
  end
  if type(matcher_fn) ~= 'function' then
    error('expect.extend: matcher must be a function, '
      .. 'got ' .. type(matcher_fn), 2)
  end
  custom_matchers[name] = matcher_fn
end

--- Creates an expect object with matcher methods
-- @param actual The actual value to test
-- @return An object with to and to_not properties
local function expect(actual)
  local expect_obj = {
    _actual = actual,
  }

  -- Helper to create a matcher method from a matcher entry
  local function create_matcher_method(matcher_creator, negated)
    if type(matcher_creator) ~= 'function' then
      return nil
    end

      return function(...)
      local matcher = matcher_creator(...)
      if negated then
        matcher = matchers.negate(matcher)
      end
      evaluate_matcher(expect_obj._actual, matcher, 3)
    end
  end

  -- Create proxies that dynamically look up matchers from custom_matchers
  local to_proxy = {}
  setmetatable(to_proxy, {
    __index = function(_, key)
      -- Handle special matchers
      if key == 'throw' then
        return function(expected)
          local level = 3
          if type(expect_obj._actual) ~= 'function' then
            error(
              'throw() expects a function, got '
              .. type(expect_obj._actual), level)
          end

          local successful, exception =
            pcall(expect_obj._actual)

          if successful then
            error(
              'expected function to raise error',
              level)
          end
          -- Now we know it threw, match the message
          -- if expected
          if expected then
            local exception_msg = exception
            if type(expected) == 'string' then
              exception_msg =
                strip_error_position(exception)
            end
            evaluate_matcher(
              exception_msg,
              matchers.equals(expected),
              level + 1)
          end
        end
      elseif key == 'match' then
        return function(matcher_func)
          evaluate_matcher(expect_obj._actual, matcher_func, 3)
        end
      elseif key == 'satisfy' then
        return function(...)
          evaluate_matcher(expect_obj._actual, matchers.all_of(...), 3)
        end
      elseif key == 'satisfy_any' then
        return function(...)
          evaluate_matcher(expect_obj._actual, matchers.any_of(...), 3)
        end
      else
        -- Look up in custom_matchers
        local matcher_creator = custom_matchers[key]
        if matcher_creator then
          return create_matcher_method(matcher_creator, false)
        end
      end
      return nil
    end
  })

  local to_not_proxy = {}
  setmetatable(to_not_proxy, {
    __index = function(_, key)
      -- Handle special matchers
      if key == 'throw' then
        return function(expected)
          local level = 3
          if type(expect_obj._actual) ~= 'function' then
            error(
              'throw() expects a function, got '
              .. type(expect_obj._actual), level)
          end
          local successful, exception =
            pcall(expect_obj._actual)
          if successful then
            -- Not throwing at all satisfies
            -- to_not.throw, with or without an
            -- expected message.
            return
          end
          if expected then
            -- Fail only when the thrown message
            -- (position-stripped, when both sides
            -- are strings) equals the expected one;
            -- a different error passes.
            local exception_msg = exception
            if type(expected) == 'string' then
              exception_msg =
                strip_error_position(exception)
            end
            evaluate_matcher(
              exception_msg,
              matchers.negate(
                matchers.equals(expected)),
              level + 1)
          else
            error(
              'expected function not to raise '
              .. 'error, but got: '
              .. tostring(exception), level)
          end
        end
      elseif key == 'match' then
        return function(matcher_func)
          evaluate_matcher(expect_obj._actual, matchers.negate(matcher_func), 3)
        end
      elseif key == 'satisfy' then
        return function(...)
          evaluate_matcher(
            expect_obj._actual,
            matchers.negate(matchers.all_of(...)),
            3)
        end
      elseif key == 'satisfy_any' then
        return function(...)
          evaluate_matcher(
            expect_obj._actual,
            matchers.negate(matchers.any_of(...)),
            3)
        end
      else
        -- Look up in custom_matchers
        local matcher_creator = custom_matchers[key]
        if matcher_creator then
          return create_matcher_method(matcher_creator, true)
        end
      end
      return nil
    end
  })

  expect_obj.to = to_proxy
  expect_obj.to_not = to_not_proxy

  return expect_obj
end

-- Register all built-in matchers (all in snake_case)
custom_matchers.be_equal_to = matchers.equals
custom_matchers.be_greater_than = matchers.greater_than
custom_matchers.be_greater_than_or_equal = matchers.greater_than_or_equal
custom_matchers.be_less_than = matchers.less_than
custom_matchers.be_less_than_or_equal = matchers.less_than_or_equal
custom_matchers.contain = matchers.contains
custom_matchers.match_pattern = matchers.matches
custom_matchers.start_with = matchers.starts_with
custom_matchers.end_with = matchers.ends_with
custom_matchers.have_length = matchers.has_length
custom_matchers.be_empty = function() return matchers.is_empty() end
custom_matchers.have_size = matchers.has_size
custom_matchers.contain_element = matchers.contains_element
custom_matchers.be_nil = function() return matchers.equals(nil) end
custom_matchers.be_truthy = function()
  return function(actual)
    return {
      pass = truthy(actual),
      actual = tostring(actual),
      positive_message = 'be truthy',
      negative_message = 'be not truthy',
      expected = 'truthy value'
    }
  end
end
custom_matchers.be_falsy = function()
  return function(actual)
    return {
      pass = falsey(actual),
      actual = tostring(actual),
      positive_message = 'be falsy',
      negative_message = 'be not falsy',
      expected = 'falsy value'
    }
  end
end
custom_matchers.be_true = function()
  return function(actual)
    return {
      pass = actual == true,
      actual = tostring(actual),
      positive_message = 'be true',
      negative_message = 'be not true',
      expected = 'true'
    }
  end
end
custom_matchers.be_false = function()
  return function(actual)
    return {
      pass = actual == false,
      actual = tostring(actual),
      positive_message = 'be false',
      negative_message = 'be not false',
      expected = 'false'
    }
  end
end
custom_matchers.be_near = matchers.near
custom_matchers.be_positive = function() return matchers.is_positive() end
custom_matchers.be_negative = function() return matchers.is_negative() end
custom_matchers.be_between = matchers.is_between
custom_matchers.be_nan = function() return matchers.is_nan() end
custom_matchers.be_of_type = matchers.is_of_type

-- New matchers
custom_matchers.be_instance_of = matchers.is_instance_of
custom_matchers.match_table = matchers.match_table
custom_matchers.have_property = matchers.have_property
custom_matchers.respond_to = matchers.respond_to
custom_matchers.be_a = matchers.be_a
custom_matchers.have_keys = matchers.have_keys
custom_matchers.be_even = matchers.be_even
custom_matchers.be_odd = matchers.be_odd
custom_matchers.none_of = matchers.none_of
custom_matchers.yield_values = matchers.yields_values

-- Helper to check if value is a Mock instance
local function is_mock(value)
  return type(value) == 'table' and getmetatable(value) == Mock
end

-- Helper to pack arguments preserving nil values and count
local function pack_args(...)
  return {n = select('#', ...), ...}
end

-- Helper to format arguments for error messages
-- Handles matchers, nil values, and non-string types
local function format_args(args)
  local formatted = {}
  for i = 1, (args.n or #args) do
    local arg = args[i]
    if type(arg) == 'function' then
      -- This is likely a matcher function
      table.insert(formatted, '<matcher>')
    elseif arg == nil then
      table.insert(formatted, 'nil')
    else
      table.insert(formatted, tostring(arg))
    end
  end
  return table.concat(formatted, ', ')
end

-- Helper to match arguments using matchers
-- Handles nil values explicitly and supports matcher functions
local function match_args(actual_args, expected_args)
  -- Check length first (use .n if available from pack_args)
  local actual_len = actual_args.n or #actual_args
  local expected_len = expected_args.n or #expected_args
  if actual_len ~= expected_len then
    return false
  end

  -- Use numeric for loop to handle nil values correctly
  for i = 1, expected_len do
    local expected = expected_args[i]
    local actual = actual_args[i]

    -- Handle nil values explicitly
    if expected == nil and actual ~= nil then
      return false
    elseif expected ~= nil and actual == nil then
      return false
    elseif expected == nil and actual == nil then
      -- Both nil, continue to next argument
    -- If expected is a matcher function, use it, unless it is itself
    -- the argument the mock was given
    elseif type(expected) == 'function' and actual ~= expected then
      local result = expected(actual)
      if type(result) ~= 'table' or result.pass == nil then
        error('Matcher must return a table with '
          .. 'pass, actual, positive_message, '
          .. 'negative_message, and expected '
          .. 'fields', 2)
      end
      if not result.pass then
        return false
      end
    -- Otherwise do direct equality check
    elseif actual ~= expected then
      return false
    end
  end

  return true
end

-- Mock matchers (removed 'to' prefix, using snake_case)
custom_matchers.have_been_called = function()
  return function(actual)
    if not is_mock(actual) then
      error('have_been_called() expects a Mock, got ' .. type(actual), 3)
    end
    local count = actual:mock_get_call_count()
    return {
      pass = count > 0,
      actual = tostring(count) .. ' call(s)',
      positive_message = 'have been called',
      negative_message = 'not have been called',
      expected = 'at least 1 call'
    }
  end
end

custom_matchers.have_been_called_times = function(expected)
  return function(actual)
    if not is_mock(actual) then
      error('have_been_called_times() expects a Mock, got ' .. type(actual), 3)
    end
    local count = actual:mock_get_call_count()
    return {
      pass = count == expected,
      actual = tostring(count) .. ' call(s)',
      positive_message = 'have been called',
      negative_message = 'not have been called',
      expected = tostring(expected) .. ' call(s)'
    }
  end
end

custom_matchers.have_been_called_with = function(...)
  local expected_args = pack_args(...)
  return function(actual)
    if not is_mock(actual) then
      error('have_been_called_with() expects a Mock, got ' .. type(actual), 3)
    end
    local calls = actual:mock_get_calls()
    for _, call in ipairs(calls) do
      if match_args(call.args, expected_args) then
        return {
          pass = true,
          actual = 'mock was called',
          positive_message = 'have been called with',
          negative_message = 'not have been called with',
          expected = 'arguments matching the call'
        }
      end
    end
    return {
      pass = false,
      actual = 'mock was not called with matching arguments',
      positive_message = 'have been called with',
      negative_message = 'not have been called with',
      expected = 'arguments matching: ' .. format_args(expected_args)
    }
  end
end

custom_matchers.have_been_last_called_with = function(...)
  local expected_args = pack_args(...)
  return function(actual)
    if not is_mock(actual) then
      error(
        'have_been_last_called_with() expects '
        .. 'a Mock, got ' .. type(actual), 3)
    end
    local last_call = actual:mock_get_last_call()
    if not last_call then
      return {
        pass = false,
        actual = 'mock was never called',
        positive_message = 'have been last called with',
        negative_message = 'not have been last called with',
        expected = 'arguments matching: ' .. format_args(expected_args)
      }
    end
    local matched = match_args(last_call.args, expected_args)
    return {
      pass = matched,
      actual = 'last call was with: ' .. format_args(last_call.args),
      positive_message = 'have been last called with',
      negative_message = 'not have been last called with',
      expected = 'arguments matching: ' .. format_args(expected_args)
    }
  end
end

custom_matchers.have_been_nth_called_with = function(n, ...)
  -- Validate n is a positive integer
  if type(n) ~= 'number' or n < 1 or math.floor(n) ~= n then
    error(
      'have_been_nth_called_with() expects a '
      .. 'positive integer as first argument, '
      .. 'got ' .. tostring(n), 3)
  end
  local expected_args = pack_args(...)
  return function(actual)
    if not is_mock(actual) then
      error(
        'have_been_nth_called_with() expects '
        .. 'a Mock, got ' .. type(actual), 3)
    end
    local call = actual:mock_get_call(n)
    if not call then
      return {
        pass = false,
        actual = 'mock was called '
          .. tostring(actual:mock_get_call_count())
          .. ' time(s)',
        positive_message =
          'have been nth called with',
        negative_message =
          'not have been nth called with',
        expected = 'call #' .. tostring(n)
          .. ' with arguments matching: '
          .. format_args(expected_args)
      }
    end
    local matched =
      match_args(call.args, expected_args)
    return {
      pass = matched,
      actual = 'call #' .. tostring(n)
        .. ' was with: '
        .. format_args(call.args),
      positive_message =
        'have been nth called with',
      negative_message =
        'not have been nth called with',
      expected = 'call #' .. tostring(n)
        .. ' with arguments matching: '
        .. format_args(expected_args)
    }
  end
end

custom_matchers.have_returned = function()
  return function(actual)
    if not is_mock(actual) then
      error('have_returned() expects a Mock, got ' .. type(actual), 3)
    end
    local calls = actual:mock_get_calls()
    local has_returned = false
    for _, call in ipairs(calls) do
      if call.return_value ~= nil then
        has_returned = true
        break
      end
    end
    return {
      pass = has_returned,
      actual = tostring(actual:mock_get_call_count()) .. ' call(s)',
      positive_message = 'have returned',
      negative_message = 'not have returned',
      expected = 'at least one call with a return value'
    }
  end
end

custom_matchers.have_returned_with = function(expected_value)
  return function(actual)
    if not is_mock(actual) then
      error('have_returned_with() expects a Mock, got ' .. type(actual), 3)
    end
    local calls = actual:mock_get_calls()
    for _, call in ipairs(calls) do
      if call.return_value == expected_value then
        return {
          pass = true,
          actual = 'mock returned matching value',
          positive_message = 'have returned with',
          negative_message = 'not have returned with',
          expected = tostring(expected_value)
        }
      end
    end
    return {
      pass = false,
      actual = 'mock never returned matching value',
      positive_message = 'have returned with',
      negative_message = 'not have returned with',
      expected = tostring(expected_value)
    }
  end
end

custom_matchers.have_last_returned_with = function(expected_value)
  return function(actual)
    if not is_mock(actual) then
      error('have_last_returned_with() expects a Mock, got ' .. type(actual), 3)
    end
    local last_call = actual:mock_get_last_call()
    if not last_call then
      return {
        pass = false,
        actual = 'mock was never called',
        positive_message = 'have last returned with',
        negative_message = 'not have last returned with',
        expected = tostring(expected_value)
      }
    end
    return {
      pass = last_call.return_value == expected_value,
      actual = 'last return value: ' .. tostring(last_call.return_value),
      positive_message = 'have last returned with',
      negative_message = 'not have last returned with',
      expected = tostring(expected_value)
    }
  end
end

custom_matchers.have_nth_returned_with = function(n, expected_value)
  if type(n) ~= 'number' or n < 1 or math.floor(n) ~= n then
    error(
      'have_nth_returned_with() expects a '
      .. 'positive integer as first argument, '
      .. 'got ' .. tostring(n), 3)
  end
  return function(actual)
    if not is_mock(actual) then
      error('have_nth_returned_with() expects a Mock, got ' .. type(actual), 3)
    end
    local call = actual:mock_get_call(n)
    if not call then
      return {
        pass = false,
        actual = 'mock was called '
          .. tostring(actual:mock_get_call_count())
          .. ' time(s)',
        positive_message =
          'have nth returned with',
        negative_message =
          'not have nth returned with',
        expected = 'call #' .. tostring(n)
          .. ' returning '
          .. tostring(expected_value)
      }
    end
    return {
      pass = call.return_value == expected_value,
      actual = 'call #' .. tostring(n)
        .. ' returned: '
        .. tostring(call.return_value),
      positive_message =
        'have nth returned with',
      negative_message =
        'not have nth returned with',
      expected = 'call #' .. tostring(n)
        .. ' returning '
        .. tostring(expected_value)
    }
  end
end

-- Special matchers that need custom handling
-- (not registered in custom_matchers)
-- These are handled directly in the proxy __index functions

--- Test class for describe/it style tests
local TestSuite = class 'TestSuite' {
  setup = llx.noop,
  teardown = llx.noop,

  __init = function(self, suite_name, tests, nested_suite_classes, name_path)
    self._name = suite_name
    self._name_path = name_path or {suite_name}
    self._tests_data = tests or {}
    self._nested_suite_classes = nested_suite_classes or {}
    self._before_all_run = false
    -- Initialize nested suites before gather_tests()
    self._nested_suites = {}
    for _, nested_class in ipairs(self._nested_suite_classes) do
      local nested_instance = nested_class(
        nested_class.__name,
        nested_class.__tests_data,
        nested_class.__nested_suites or {},
        nested_class.__name_path or {nested_class.__name}
      )
      nested_instance._parent = self
      table.insert(self._nested_suites, nested_instance)
    end
    self._tests = self:gather_tests()
  end,

  --- Returns gathered test metadata
  tests = function(self) return self._tests end,

  gather_tests = function(self)
    local result = llx.Table()

    local function add(test, name, suite)
      result:insert({
        index = #result + 1,
        name = name,
        func = test.func,
        suite = suite,
        skip = test.skip,
        only = test.only,
        todo = test.todo,
      })
    end

    for _, test_case in ipairs(self._tests_data) do
      add(test_case, test_case.name_path or {test_case.name}, self)
    end
    for _, nested_suite in ipairs(self._nested_suites) do
      for _, nested_test in ipairs(nested_suite:gather_tests()) do
        add(nested_test, nested_test.name, nested_test.suite)
      end
    end

    -- A skipped block skips all it holds. An `only` block selects all it
    -- holds, unless something inside it is itself marked `only`.
    local suite_class = getmetatable(self)
    if suite_class.__skip then
      for _, test in ipairs(result) do test.skip = true end
    elseif suite_class.__only and not self.has_only(result) then
      for _, test in ipairs(result) do test.only = true end
    end

    return result
  end,

  --- Whether any of a list of gathered tests is marked `only`.
  has_only = function(tests)
    for _, test in ipairs(tests) do
      if test.only then return true end
    end
    return false
  end,

  name = function(self)
    return table.concat(self._name_path, ' > ')
  end,

  --- Runs a single test with logging and setup/teardown
  run_test = function(self, printer, test, ...)
    printer.test_begin(self, test.name)
    local start_time = os.clock()
    -- The hooks of the block that holds the test, which include those of
    -- the blocks around it. They share `self` with the test.
    local setup, teardown = test.suite.setup, test.suite.teardown
    local setup_ok, setup_err = pcall(setup, self)
    if not setup_ok then
      pcall(teardown, self)
      pcall(mock_module.restore_all_spies)
      local elapsed = os.clock() - start_time
      printer.test_end(
        self, test.name, false,
        "setUp failed: " .. tostring(setup_err),
        elapsed)
      return false, setup_err
    end
    local successful, err = pcall(test.func, self, ...)
    local teardown_ok, teardown_err = pcall(teardown, self)
    pcall(mock_module.restore_all_spies)
    if not teardown_ok then
      err = (err and tostring(err) or "")
        .. "\ntearDown failed: "
        .. tostring(teardown_err)
      successful = false
    end
    local elapsed = os.clock() - start_time
    printer.test_end(self, test.name, successful, err, elapsed)
    return successful, err
  end,

  --- Runs the suite's tests, nested ones included.
  -- @param printer The logger
  -- @param only_selected Whether to skip the tests not marked `only`;
  --   by default, whether this suite has any that are
  -- @param global_error A message to fail every test with, when a hook
  --   that covers all suites raised
  -- @return The number of failures, and of tests
  run_tests = function(self, printer, only_selected, global_error)
    if only_selected == nil then only_selected = self.has_only(self._tests) end
    printer.class_preamble(self)
    local failure_count = 0
    local test_count = #self._tests
    -- The suites whose before_all has run, in order, each with its error.
    local started = {}
    local before_all_error = {}

    -- Runs the before_all hooks of a suite and of those around it, the
    -- outermost first, that have not run yet. Stops at one that raised,
    -- now or earlier, and returns its error.
    local function start(suite)
      local err = suite._parent and start(suite._parent)
      if err then return err end
      if not started[suite] then
        started[suite] = true
        table.insert(started, suite)
        local ok, err = pcall(getmetatable(suite).__before_all or llx.noop)
        if not ok then before_all_error[suite] = {err} end
      end
      return before_all_error[suite]
    end

    local function fail(name, message)
      printer.test_begin(self, name)
      printer.test_end(self, name, false, message)
      failure_count = failure_count + 1
    end

    for _, test in ipairs(self._tests) do
      if test.todo then
        printer.test_todo(self, test.name)
      elseif test.skip or (only_selected and not test.only) then
        printer.test_skip(self, test.name)
      elseif global_error then
        fail(test.name, global_error)
      else
        local err = start(test.suite)
        if err then
          fail(test.name, 'before_all failed: ' .. tostring(err[1]))
        elseif not self:run_test(printer, test) then
          failure_count = failure_count + 1
        end
      end
    end

    -- Innermost first, as after_each hooks are.
    for i = #started, 1, -1 do
      local suite = started[i]
      local ok, err = pcall(getmetatable(suite).__after_all or llx.noop)
      if not ok then
        test_count = test_count + 1
        local name = {}
        for j, part in ipairs(suite._name_path) do name[j] = part end
        table.insert(name, 'after_all')
        fail(name, 'after_all failed: ' .. tostring(err))
      end
    end

    printer.class_conclusion(self, failure_count)

    return failure_count, test_count
  end,
}

--- Registers a test case within the current describe context
-- @param name Test name
-- @param func Test function
-- @param skip Optional flag to skip this test
-- @param only Optional flag to run only this test
local function it_impl(name, func, skip, only, todo)
  local context = describe_context_stack[#describe_context_stack]
  if not context then
    error('it() must be called within a describe() block', 2)
  end

  -- Build the full name path from the context hierarchy
  local name_path = {}
  for _, ctx in ipairs(describe_context_stack) do
    table.insert(name_path, ctx.name)
  end
  table.insert(name_path, name)

  table.insert(context.tests, {
    name = name,
    name_path = name_path,
    func = func,
    skip = skip,
    only = only,
    todo = todo,
  })
end

-- Create it as a callable table with skip/only methods
local it = setmetatable({
  skip = function(name, func)
    return it_impl(name, func, true, false)
  end,
  only = function(name, func)
    return it_impl(name, func, false, true)
  end,
  todo = function(name)
    return it_impl(name, nil, false, false, true)
  end,
  each = function(cases)
    return function(name_template, func)
      for _, case in ipairs(cases) do
        local args = type(case) == 'table' and case or {case}
        local arg_idx = 0
        local name = name_template:gsub('%%[sd]', function()
          arg_idx = arg_idx + 1
          local value = args[arg_idx]
          return value == nil and '' or tostring(value)
        end)
        it_impl(name, function()
          func(compat.unpack(args))
        end)
      end
    end
  end
}, {
  __call = function(_, name, func, skip, only)
    return it_impl(name, func, skip, only)
  end
})

-- Alias for it
local test = setmetatable({
  skip = it.skip,
  only = it.only
}, {
  __call = function(_, name, func, skip, only)
    return it_impl(name, func, skip, only)
  end
})

-- Calls each of a list of functions, even after one raises, then raises
-- the first error.
local function run_all(functions, ...)
  local failure = nil
  for _, func in ipairs(functions) do
    local ok, err = pcall(func, ...)
    if not ok and not failure then failure = {err} end
  end
  if failure then error(failure[1], 0) end
end

--- Creates a test suite (describe block)
-- @param name Suite name
-- @param func Function that contains it() calls
-- @param skip Optional flag to skip this suite
-- @param only Optional flag to run only this suite
local function describe_impl(name, func, skip, only)
  local parent_context = describe_context_stack[#describe_context_stack]

  -- Build the name path from the context hierarchy
  local name_path = {}
  for _, ctx in ipairs(describe_context_stack) do
    table.insert(name_path, ctx.name)
  end
  table.insert(name_path, name)

  local context = {
    name = name,
    name_path = name_path,
    tests = {},
    nested_suites = {},
    setup = llx.noop,
    teardown = llx.noop,
    before_all = llx.noop,
    after_all = llx.noop,
    skip = skip,
    only = only,
    parent_context = parent_context,
  }

  table.insert(describe_context_stack, context)

  -- Execute the describe block to collect tests and nested describes
  local success, err = pcall(func)

  table.remove(describe_context_stack)

  if not success then
    error('Error in describe block "' .. name .. '": ' .. tostring(err), 2)
  end

  -- Create a test class for this suite
  local suite_class = class(table.concat(name_path, '_')):extends(TestSuite) {
    __init = function(self, suite_name, tests, nested_suites, name_path)
      TestSuite.__init(self, suite_name, tests, nested_suites, name_path)
    end,
  }

  -- Store the test data for later instantiation
  suite_class.__tests_data = context.tests
  suite_class.__nested_suites = context.nested_suites
  suite_class.__name_path = context.name_path
  suite_class.__setup = context.setup
  suite_class.__teardown = context.teardown
  suite_class.__before_all = context.before_all
  suite_class.__after_all = context.after_all
  suite_class.__skip = context.skip
  suite_class.__only = context.only

  -- Compose setup/teardown with parent hooks for inheritance
  -- before_each: run ancestor hooks first (outermost to innermost)
  -- after_each: run descendant hooks first (innermost to outermost)
  local function collect_setups(ctx)
    local setups = {}
    while ctx do
      if ctx.setup ~= llx.noop then
        table.insert(setups, 1, ctx.setup) -- prepend (outermost first)
      end
      ctx = ctx.parent_context
    end
    return setups
  end

  local function collect_teardowns(ctx)
    local teardowns = {}
    while ctx do
      if ctx.teardown ~= llx.noop then
        table.insert(teardowns, ctx.teardown) -- append (innermost first)
      end
      ctx = ctx.parent_context
    end
    return teardowns
  end

  -- Collected when a test runs: an enclosing block may declare a hook
  -- after this one.
  suite_class.setup = function(self)
    for _, setup_fn in ipairs(collect_setups(context)) do
      setup_fn(self)
    end
  end
  suite_class.teardown = function(self)
    run_all(collect_teardowns(context), self)
  end

  -- If there's a parent context, add this as a nested suite
  -- Otherwise, add it as a top-level suite
  if parent_context then
    table.insert(parent_context.nested_suites, suite_class)
  else
    test_suites:insert(suite_class)
  end
end

-- Create describe as a callable table with skip/only methods
local describe = setmetatable({
  skip = function(name, func)
    return describe_impl(name, func, true, false)
  end,
  only = function(name, func)
    return describe_impl(name, func, false, true)
  end,
  each = function(cases)
    return function(name_template, func)
      for _, case in ipairs(cases) do
        local args = type(case) == 'table' and case or {case}
        local arg_idx = 0
        local name = name_template:gsub('%%[sd]', function()
          arg_idx = arg_idx + 1
          local value = args[arg_idx]
          return value == nil and '' or tostring(value)
        end)
        describe_impl(name, function()
          func(compat.unpack(args))
        end)
      end
    end
  end
}, {
  __call = function(_, name, func, skip, only)
    return describe_impl(name, func, skip, only)
  end
})

-- Adds a hook to a describe context, after any of its kind it has.
local function add_hook(context, kind, func)
  local previous = context[kind]
  if previous == llx.noop then
    context[kind] = func
  elseif kind == 'teardown' then
    -- A cleanup that raises does not keep the others from running.
    context[kind] = function(...) run_all({previous, func}, ...) end
  else
    context[kind] = function(...)
      previous(...)
      func(...)
    end
  end
end

--- Setup function for the current describe block
-- @param func Setup function
local function before_each(func)
  local context = describe_context_stack[#describe_context_stack]
  if not context then
    error('before_each() must be called within a describe() block', 2)
  end
  add_hook(context, 'setup', func)
end

--- Teardown function for the current describe block
-- @param func Teardown function
local function after_each(func)
  local context = describe_context_stack[#describe_context_stack]
  if not context then
    error('after_each() must be called within a describe() block', 2)
  end
  add_hook(context, 'teardown', func)
end

--- Setup function that runs once before all tests in the current describe block
-- @param func Setup function
local function before_all(func)
  local context = describe_context_stack[#describe_context_stack]
  if not context then
    error('before_all() must be called within a describe() block', 2)
  end
  add_hook(context, 'before_all', func)
end

--- Teardown function that runs once after all tests
-- in the current describe block
-- @param func Teardown function
local function after_all(func)
  local context = describe_context_stack[#describe_context_stack]
  if not context then
    error('after_all() must be called within a describe() block', 2)
  end
  add_hook(context, 'after_all', func)
end

--- Global setup function that runs once before all test suites
-- @param func Setup function
local function global_before_all(func)
  if type(func) ~= 'function' then
    error('global_before_all() expects a function, got ' .. type(func), 2)
  end
  table.insert(global_before_all_hooks, func)
end

--- Global teardown function that runs once after all test suites
-- @param func Teardown function
local function global_after_all(func)
  if type(func) ~= 'function' then
    error('global_after_all() expects a function, got ' .. type(func), 2)
  end
  table.insert(global_after_all_hooks, func)
end

--- Runs a list of test suites.
-- When any test or block among them is marked `only`, every test that is
-- not is skipped.
-- @param suites The suite classes to run
-- @param[opt] filter A string to match against test suite names
-- @param logger The logger that receives the results
-- @param[opt] before_hooks Functions to run before the suites. When one
--   raises, the rest do not run and every test fails.
-- @param[opt] after_hooks Functions to run after the suites. One that
--   raises counts as a failed test.
-- @return The number of failed tests, and of tests
local function run_suites(suites, filter, logger, before_hooks, after_hooks)
  local total_failure_count = 0
  local total_test_count = 0

  local selected = {}
  local only_selected = false
  for _, cls in ipairs(suites) do
    if not filter or cls.__name:match(filter) then
      local suite = cls(
        cls.__name,
        cls.__tests_data,
        cls.__nested_suites or {},
        cls.__name_path or {cls.__name}
      )
      table.insert(selected, suite)
      only_selected = only_selected or suite.has_only(suite:tests())
    end
  end

  -- Reports a hook that raised as a suite of one failed test.
  local function fail_hook(name, message)
    local suite = TestSuite('global hooks', {{
      name = name,
      func = function() error(message, 0) end,
    }})
    total_failure_count = total_failure_count + suite:run_tests(logger)
    total_test_count = total_test_count + 1
  end

  local global_error
  for _, hook in ipairs(before_hooks or {}) do
    local ok, err = pcall(hook)
    if not ok then
      global_error = 'global_before_all failed: ' .. tostring(err)
      break
    end
  end

  logger.prelude()
  for _, suite in ipairs(selected) do
    local failed_tests, tests_ran =
      suite:run_tests(logger, only_selected, global_error)
    total_failure_count = total_failure_count + failed_tests
    total_test_count = total_test_count + tests_ran
  end

  if global_error and total_failure_count == 0 then
    -- No test ran that could fail with it.
    fail_hook('global_before_all', global_error)
  end

  for _, hook in ipairs(after_hooks or {}) do
    local ok, err = pcall(hook)
    if not ok then
      fail_hook('global_after_all',
        'global_after_all failed: ' .. tostring(err))
    end
  end
  logger.finale(total_failure_count, total_test_count)

  return total_failure_count, total_test_count
end

--- Runs all tests registered via describe/it
-- @param[opt] filter A string to match against test suite names
-- @param[opt] logger An optional logger object to capture output
local function run_tests(filter, logger)
  local test_logger = require 'llx.unit.test_logger'
  logger = logger or test_logger.HierarchicalLogger()

  return run_suites(test_suites, filter, logger,
    global_before_all_hooks, global_after_all_hooks)
end

return {
  describe = describe,
  it = it,
  test = test,
  is_assertion_failure = is_assertion_failure,
  expect = expect,
  expect_extend = expect_extend,
  before_each = before_each,
  after_each = after_each,
  before_all = before_all,
  after_all = after_all,
  global_before_all = global_before_all,
  global_after_all = global_after_all,
  run_suites = run_suites,
  run_tests = run_tests,
  test_suites = test_suites,
  matchers = custom_matchers,
}

