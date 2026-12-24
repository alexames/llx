-- runner.lua
-- Test registration and execution logic
--
-- @module llx.unit.runner

local test_logger = require 'llx.unit.test_logger'

-- Import test API suites
local test_api = require 'llx.unit.test_api'

--- Executes all registered test suites (describe/it style).
-- @param[opt] filter A string to match against test suite names
-- @param[opt] logger An optional logger object to capture output
-- @return total_failure_count The number of failed tests
-- @return total_test_count The total number of tests run
local function run_unit_tests(filter, logger)
  return test_api.run_suites(
    test_api.test_suites, filter, logger or test_logger.HierarchicalLogger())
end

return {
  run_unit_tests = run_unit_tests,
}
