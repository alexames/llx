-- Behaviour that must not depend on the Lua version running it. Each case
-- here once gave different answers on different interpreters.

local unit = require 'llx.unit'
local llx = require 'llx'
local compat = require 'llx.compat'
local hash = require 'llx.hash' . hash

local _ENV = unit.create_test_env(_ENV)

local List, Set, Tuple, Table = llx.List, llx.Set, llx.Tuple, llx.Table

describe('behaviour shared by every Lua version', function()
  describe('a Tuple passed as a sequence', function()
    local numbers = Tuple{1, 2, 3}

    it('constructs collections', function()
      expect(tostring(Tuple(numbers))).to.be_equal_to('Tuple{1,2,3}')
      expect(tostring(List(numbers))).to.be_equal_to('List{1, 2, 3}')
      expect(tostring(Set(numbers))).to.be_equal_to('Set{1, 2, 3}')
      expect(tostring(llx.Deque(numbers))).to.be_equal_to('Deque{1, 2, 3}')
      expect(llx.Heap(numbers):pop()).to.be_equal_to(1)
      expect(llx.Counter(Tuple{'a', 'a'}):get('a')).to.be_equal_to(2)
      expect(llx.OrderedDict(Tuple{Tuple{'a', 1}}):get('a'))
        .to.be_equal_to(1)
    end)

    it('combines with a List', function()
      local list = List{0}
      list:extend(numbers)
      expect(tostring(list)).to.be_equal_to('List{0, 1, 2, 3}')
      expect(tostring(List{0} .. numbers)).to.be_equal_to('List{0, 1, 2, 3}')
      expect(tostring(numbers .. List{0})).to.be_equal_to('List{1, 2, 3, 0}')
      expect(tostring(List{numbers, 4}:flatten()))
        .to.be_equal_to('List{1, 2, 3, 4}')
    end)

    it('works with the function modules', function()
      expect(llx.mathx.mean(numbers)).to.be_equal_to(2)
      expect(llx.mathx.quantile(numbers, 1)).to.be_equal_to(3)
      expect(llx.bisect.bisect_left(numbers, 2)).to.be_equal_to(2)
      expect(llx.operators.len(numbers)).to.be_equal_to(3)
      expect((','):join(numbers)).to.be_equal_to('1,2,3')
      expect(#llx.nlargest(numbers, 2)).to.be_equal_to(2)
      expect(Table.get_in({a = 5}, Tuple{'a'})).to.be_equal_to(5)
      expect(Table.pick({a = 5}, Tuple{'a'}).a).to.be_equal_to(5)
      expect(compat.len(llx.proxy.Proxy(numbers))).to.be_equal_to(3)
      expect(numbers).to.have_length(3)
    end)
  end)

  it('compares elements of different types by either __eq', function()
    expect(List{Tuple{1}} == List{List{1}}).to.be_true()
    expect(llx.operators.eq(Tuple{1}, List{1})).to.be_true()
    expect(llx.operators.ne(Tuple{1}, List{1})).to.be_false()
  end)

  it('compares a namedtuple with a plain table without raising', function()
    local Point = llx.namedtuple('Point', {'x', 'y'})
    expect(Point(1, 2) == {1, 2}).to.be_false()
  end)

  it('hashes whole numbers beyond the 64-bit range', function()
    expect(hash(1e300)).to.be_equal_to(hash(1e300))
    expect(hash(2 ^ 63)).to_not.be_equal_to(hash(1e300))
    -- The low 32 bits decide, on every version.
    expect(hash(2 ^ 60 + 2 ^ 20)).to.be_equal_to(hash(2 ^ 20))
  end)

  it('keeps arithmetic on numeric strings', function()
    expect('10' * 2).to.be_equal_to(20)
    expect(2 * '10').to.be_equal_to(20)
    expect('3' * '4').to.be_equal_to(12)
    expect(-'10').to.be_equal_to(-10)
  end)

  it('repeats and reverses other strings', function()
    expect('ab' * 3).to.be_equal_to('ababab')
    expect(3 * 'ab').to.be_equal_to('ababab')
    expect(-'abc').to.be_equal_to('cba')
  end)

  it('replaces with a literal percent sign', function()
    expect(('a.b'):replace('.', '%')).to.be_equal_to('a%b')
    expect(('a.b'):replace('.', '%0')).to.be_equal_to('a%0b')
  end)

  it('does not wrap large factorials around', function()
    expect(llx.mathx.factorial(20)).to.be_equal_to(2432902008176640000)
    expect(llx.mathx.factorial(21)).to.be_greater_than(5.1e19)
  end)

  it('treats a class without __tostring as having none', function()
    local Point = llx.class 'Point' {}
    local point = Point()
    point.x = 1
    expect(llx.pretty.format(point)).to.be_equal_to('{x = 1}')
    expect(pcall(Table.concat, {point}, ',')).to.be_false()
  end)

  it('returns every value of a mock, nils included', function()
    local mock = Mock()
    mock:mock_return_value(nil, nil, 3, nil)
    expect(select('#', mock())).to.be_equal_to(4)
    mock:mock_implementation(function() return nil, 'err', nil end)
    expect(select('#', mock())).to.be_equal_to(3)
  end)
end)

describe('a collection and a plain table', function()
  it('are unequal, not an error', function()
    local collections = {
      llx.Counter{1}, llx.DefaultDict(function() end), llx.Deque{1},
      llx.Heap{1}, llx.OrderedDict{{1, 1}}, Set{1}, llx.path.Path('a'),
    }
    for _, collection in ipairs(collections) do
      expect(collection == {1}).to.be_false()
      expect({1} == collection).to.be_false()
    end
  end)
end)

if llx.main_file() then
  os.exit(unit.run_unit_tests() == 0 and 0 or 1)
end
