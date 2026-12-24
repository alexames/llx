-- Behaviour that must not depend on the Lua version running it. Each case
-- here once gave different answers on different interpreters.

local unit = require 'llx.unit'
local llx = require 'llx'
local compat = require 'llx.compat'
local hash = require 'llx.hash' . hash

local _ENV = unit.create_test_env(_ENV)

local List, Set, Tuple, Table = llx.List, llx.Set, llx.Tuple, llx.Table

describe('behaviour shared by every Lua version', function()
  it('hashes whole numbers beyond the 64-bit range', function()
    expect(hash(1e300)).to.be_equal_to(hash(1e300))
    expect(hash(2 ^ 63)).to_not.be_equal_to(hash(1e300))
    -- The low 32 bits decide, on every version.
    expect(hash(2 ^ 60 + 2 ^ 20)).to.be_equal_to(hash(2 ^ 20))
  end)

end)

if llx.main_file() then
  os.exit(unit.run_unit_tests() == 0 and 0 or 1)
end
