-- Root module tests
require 'llx.tests.test_bisect'
require 'llx.tests.test_cache'
require 'llx.tests.test_cast'
require 'llx.tests.test_check_arguments'
require 'llx.tests.test_class'
require 'llx.tests.test_contextlib'
require 'llx.tests.test_core'
require 'llx.tests.test_cross_version'
require 'llx.tests.test_coroutine'
require 'llx.tests.test_dataclass'
require 'llx.tests.test_decorator'
require 'llx.tests.test_enum'
require 'llx.tests.test_environment'
require 'llx.tests.test_export'
require 'llx.tests.test_flatten_submodules'
require 'llx.tests.test_functional'
require 'llx.tests.test_generic_class'
require 'llx.tests.test_functional_combinators'
require 'llx.tests.test_functional_iterators'
require 'llx.tests.test_set_utils'
require 'llx.tests.test_string_utils'
require 'llx.tests.test_table_utils'
require 'llx.tests.test_getclass'
require 'llx.tests.test_hash'
require 'llx.tests.test_hygiene'
require 'llx.tests.test_mathx'
require 'llx.tests.test_hash_table'
require 'llx.tests.test_is_subtype'
require 'llx.tests.test_isinstance'
require 'llx.tests.test_method'
require 'llx.tests.test_namedtuple'
require 'llx.tests.test_operators'
require 'llx.tests.test_overload'
require 'llx.tests.test_path'
require 'llx.tests.test_portability'
require 'llx.tests.test_pretty'
require 'llx.tests.test_property'
require 'llx.tests.test_proxy'
require 'llx.tests.test_repr'
require 'llx.tests.test_result'
require 'llx.tests.test_schema'
require 'llx.tests.test_seq'
require 'llx.tests.test_signature'
require 'llx.tests.test_tointeger'
require 'llx.tests.test_tostringf'
require 'llx.tests.test_tracing'
require 'llx.tests.test_truthy'
require 'llx.tests.test_tuple'
require 'llx.tests.test_type_check_decorator'
require 'llx.tests.test_typed_iterators'

-- compat/ tests
require 'llx.tests.compat.test_compat'

-- debug/ tests
require 'llx.tests.debug.test_debug'

-- exceptions/ tests
require 'llx.tests.exceptions.test_exceptions'

-- flow_control/ tests
require 'llx.tests.flow_control.test_catch'
require 'llx.tests.flow_control.test_switchcase'
require 'llx.tests.flow_control.test_trycatch'

-- strict/ tests
require 'llx.tests.strict.test_locked_module_loads'
require 'llx.tests.strict.test_strict'

-- collections/ tests
require 'llx.tests.collections.test_counter'
require 'llx.tests.collections.test_default_dict'
require 'llx.tests.collections.test_deque'
require 'llx.tests.collections.test_heap'
require 'llx.tests.collections.test_ordered_dict'

-- types/ tests
require 'llx.tests.types.test_list'
require 'llx.tests.types.test_list_methods'
require 'llx.tests.types.test_matchers'
require 'llx.tests.types.test_set'
require 'llx.tests.types.test_string_view'
require 'llx.tests.types.test_table'
require 'llx.tests.types.test_type_checkers'

local compat = require 'llx.compat'

-- Lua 5.3+ tests: the integer operators, which no earlier Lua parses,
-- and the bytecode readers, which need 64-bit integers.
if compat.integer_bits == 64 then
  require 'llx.tests.lua53.test_proxy'
  require 'llx.tests.lua53.test_set_utils'
  require 'llx.tests.lua53.types.test_list'
  require 'llx.tests.lua53.types.test_set'
  require 'llx.tests.lua53.types.test_type_checkers'

  -- bytecode/ tests (version-specific)
  -- Tests that use string.dump or reference version-specific opcodes are
  -- loaded only for the matching Lua version. Tests for shared modules
  -- (enum, constants, typetags, instructions) always load from lua54 since
  -- those modules are version-independent.
  require 'llx.tests.bytecode.lua54.test_constants'
  require 'llx.tests.bytecode.lua54.test_enum'
  require 'llx.tests.bytecode.lua54.test_typetags'
  require 'llx.tests.bytecode.lua54.test_instructions'

  if _VERSION == 'Lua 5.3' then
    require 'llx.tests.bytecode.lua53.test_bcode'
  end

  if _VERSION == 'Lua 5.4' then
    require 'llx.tests.bytecode.lua54.test_bytestream'
    require 'llx.tests.bytecode.lua54.test_opcodes'
    require 'llx.tests.bytecode.lua54.test_bcode'
    require 'llx.tests.bytecode.lua54.test_util'
  elseif _VERSION == 'Lua 5.5' then
    require 'llx.tests.bytecode.lua55.test_bytestream'
    require 'llx.tests.bytecode.lua55.test_opcodes'
    require 'llx.tests.bytecode.lua55.test_bcode'
  end
end

-- unit/ tests
require 'llx.tests.unit.test_mock'
require 'llx.tests.unit.test_unit'
require 'llx.tests.unit.test_unit_features'
