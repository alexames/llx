-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local unit = require 'llx.unit'
local compat = require 'llx.compat'
local llx = require 'llx'

require 'llx.core'
require 'llx.debug.trace'
require 'llx.operators'
require 'llx.types.list'
require 'llx.types.table'
require 'llx.types.string'

local _ENV = unit.create_test_env(_ENV)

describe('functional', function()
  describe('range', function()
    it('should generate range with single argument (end)', function()
      local results = llx.List{}
      for _, v in llx.functional.range(5) do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{1, 2, 3, 4})
    end)

    it('should generate range with start and end', function()
      local results = llx.List{}
      for _, v in llx.functional.range(2, 6) do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{2, 3, 4, 5})
    end)

    it('should generate range with start, end, and step', function()
      local results = llx.List{}
      for _, v in llx.functional.range(1, 10, 2) do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{1, 3, 5, 7, 9})
    end)

    it('should generate descending range with negative step', function()
      local results = llx.List{}
      for _, v in llx.functional.range(5, 0, -1) do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{5, 4, 3, 2, 1})
    end)
  end)

  describe('generator', function()
    it('should wrap an iterator into a stateless generator', function()
      local function my_iterator(_, control)
        control = (control or 0) + 1
        if control <= 3 then
          return control, control * 10
        end
        return nil
      end

      local gen = llx.functional.generator(my_iterator, nil, nil)
      local results = llx.List{}
      for _ = 1, 3 do
        local _, val = gen()
        results:insert(val)
      end
      expect(results).to.be_equal_to(llx.List{10, 20, 30})
    end)
  end)

  describe('map', function()
    it('should apply function to each element', function()
      local result = llx.functional.map(
        function(x) return x * 2 end,
        llx.functional.range(5))
      expect(result).to.be_equal_to(llx.List{2, 4, 6, 8})
    end)

    it('should work with multiple sequences', function()
      local seq1 = llx.functional.range(4)
      local seq2 = llx.functional.range(4)
      local result = llx.functional.map(
        function(a, b) return a + b end, seq1, seq2)
      expect(result).to.be_equal_to(llx.List{2, 4, 6})
    end)
  end)

  describe('filter', function()
    it('should filter elements based on predicate', function()
      local results = llx.List{}
      for _, v in llx.functional.filter(
        function(x) return x > 3 end,
        llx.functional.range(10)) do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{4, 5, 6, 7, 8, 9})
    end)

    it('should use nonnil as default predicate', function()
      -- Note: Can't use nil values in sequences as they stop iteration
      -- Test filter with truthy/falsy values using a custom iterator
      local seq = llx.functional.range(6)  -- 1, 2, 3, 4, 5
      local results = llx.List{}
      for _, v in llx.functional.filter(nil, seq) do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{1, 2, 3, 4, 5})
    end)
  end)

  describe('count', function()
    it('should count from start with default step of 1', function()
      local counter = llx.functional.count(10)
      expect(counter()).to.be_equal_to(10)
      expect(counter()).to.be_equal_to(11)
      expect(counter()).to.be_equal_to(12)
    end)

    it('should count with custom step', function()
      local counter = llx.functional.count(0, 5)
      expect(counter()).to.be_equal_to(0)
      expect(counter()).to.be_equal_to(5)
      expect(counter()).to.be_equal_to(10)
    end)

    it('should use default start of 1', function()
      local counter = llx.functional.count()
      expect(counter()).to.be_equal_to(1)
      expect(counter()).to.be_equal_to(2)
    end)
  end)

  describe('cycle', function()
    it('should cycle through a sequence infinitely', function()
      local seq = llx.List{1, 2, 3}
      local cycled = llx.functional.cycle(seq)
      local results = llx.List{}
      for _ = 1, 10 do
        local _, v = cycled()
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{1, 2, 3, 1, 2, 3, 1, 2, 3, 1})
    end)

    it('should handle empty sequence', function()
      local seq = llx.List{}
      local cycled = llx.functional.cycle(seq)
      expect(cycled()).to.be_nil()
    end)
  end)

  describe('repeat_elem', function()
    it('should repeat element specified number of times', function()
      local repeated = llx.functional.repeat_elem('a', 3)
      local results = llx.List{}
      for _ = 1, 5 do
        local _, v = repeated()
        if v then
          results:insert(v)
        end
      end
      expect(results).to.be_equal_to(llx.List{'a', 'a', 'a'})
    end)

    it('should repeat element infinitely when times is nil', function()
      local repeated = llx.functional.repeat_elem('x')
      local results = llx.List{}
      for _ = 1, 5 do
        local _, v = repeated()
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{'x', 'x', 'x', 'x', 'x'})
    end)
  end)

  describe('accumulate', function()
    it('should create running sum', function()
      local result = llx.functional.accumulate(
        llx.functional.range(5),
        function(a, b) return a + b end)
      expect(result).to.be_equal_to(llx.List{1, 3, 6, 10})
    end)

    it('should work with initial value', function()
      local result = llx.functional.accumulate(
        llx.functional.range(4),
        function(a, b) return a + b end, 10)
      expect(result).to.be_equal_to(llx.List{10, 11, 13, 16})
    end)

    it('should work with multiplication', function()
      local result = llx.functional.accumulate(
        llx.functional.range(2, 6),
        function(a, b) return a * b end)
      expect(result).to.be_equal_to(llx.List{2, 6, 24, 120})
    end)
  end)

  describe('batched', function()
    it('should batch elements into groups', function()
      local results = {}
      for i, batch in llx.functional.batched(llx.functional.range(11), 3) do
        results[i] = llx.List(batch)
      end
      expect(results[1]).to.be_equal_to(llx.List{1, 2, 3})
      expect(results[2]).to.be_equal_to(llx.List{4, 5, 6})
      expect(results[3]).to.be_equal_to(llx.List{7, 8, 9})
      expect(results[4]).to.be_equal_to(llx.List{10})
    end)

    it('should error when n is less than 1', function()
      expect(function()
        llx.functional.batched(llx.functional.range(5), 0)
      end).to.throw()
    end)
  end)

  describe('chain', function()
    it('should chain multiple sequences together', function()
      local seq1 = llx.List{1, 2, 3}
      local seq2 = llx.List{4, 5, 6}
      local chained = llx.functional.chain(seq1, seq2)
      local results = llx.List{}
      for _, v in chained do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{1, 2, 3, 4, 5, 6})
    end)
  end)

  describe('compress', function()
    it('should filter sequence based on selectors', function()
      local seq = llx.List{1, 2, 3, 4, 5}
      local selectors = llx.List{true, false, true, false, true}
      local compressed = llx.functional.compress(seq, selectors)
      local results = llx.List{}
      for _, v in compressed do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{1, 3, 5})
    end)
  end)

  describe('drop_while', function()
    it('should drop elements while predicate is true', function()
      local seq = llx.List{1, 2, 3, 4, 5, 6}
      local dropped = llx.functional.drop_while(
        function(x) return x < 4 end, seq)
      local results = llx.List{}
      for _, v in dropped do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{4, 5, 6})
    end)
  end)

  describe('filterfalse', function()
    it('should filter out elements where predicate is true', function()
      local seq = llx.List{1, 2, 3, 4, 5, 6}
      local filtered = llx.functional.filterfalse(
        function(x) return x % 2 == 0 end, seq)
      local results = llx.List{}
      for _, v in filtered do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{1, 3, 5})
    end)
  end)

  describe('group_by', function()
    it('should group elements by key function', function()
      local seq = llx.List{1, 2, 3, 4, 5, 6}
      local grouped = llx.functional.group_by(seq, function(x) return x % 2 end)
      local groups = {}
      for key, values in grouped do
        groups[key] = values
      end
      expect(groups[0]).to.contain_element(2)
      expect(groups[0]).to.contain_element(4)
      expect(groups[0]).to.contain_element(6)
      expect(groups[1]).to.contain_element(1)
      expect(groups[1]).to.contain_element(3)
      expect(groups[1]).to.contain_element(5)
    end)
  end)

  describe('slice', function()
    it('should slice sequence with start and stop', function()
      local seq = llx.List{1, 2, 3, 4, 5, 6, 7, 8}
      local sliced = llx.functional.slice(seq, 2, 5)
      local results = llx.List{}
      for _, v in sliced do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{2, 3, 4})
    end)

    it('should slice with step', function()
      local seq = llx.List{1, 2, 3, 4, 5, 6, 7, 8}
      local sliced = llx.functional.slice(seq, 1, 8, 2)
      local results = llx.List{}
      for _, v in sliced do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{1, 3, 5, 7})
    end)
  end)

  describe('pairwise', function()
    it('should return pairs of consecutive elements', function()
      local seq = llx.List{1, 2, 3, 4, 5}
      local paired = llx.functional.pairwise(seq)
      local results = llx.List{}
      for _, a, b in paired do
        results:insert(llx.List{a, b})
      end
      expect(results[1]).to.be_equal_to(llx.List{1, 2})
      expect(results[2]).to.be_equal_to(llx.List{2, 3})
      expect(results[3]).to.be_equal_to(llx.List{3, 4})
      expect(results[4]).to.be_equal_to(llx.List{4, 5})
    end)
  end)

  describe('star_map', function()
    it('should apply function to unpacked arguments', function()
      local seq1 = llx.List{1, 2, 3}
      local seq2 = llx.List{4, 5, 6}
      local mapped = llx.functional.star_map(
        function(a, b) return a + b end, seq1, seq2)
      local results = llx.List{}
      for _ = 1, 3 do
        results:insert(mapped())
      end
      expect(results).to.be_equal_to(llx.List{5, 7, 9})
    end)
  end)

  describe('take_while', function()
    it('should take elements while predicate is true', function()
      local seq = llx.List{1, 2, 3, 4, 5, 6}
      local taken = llx.functional.take_while(function(x) return x < 4 end, seq)
      local results = llx.List{}
      for _, v in taken do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{1, 2, 3})
    end)
  end)

  describe('tee', function()
    it('should create multiple independent iterators', function()
      local seq = llx.List{1, 2, 3, 4, 5}
      local it1, it2 = llx.functional.tee(seq, 2)
      local results1 = llx.List{}
      local results2 = llx.List{}
      for _ = 1, 3 do
        local _, v1 = it1()
        local _, v2 = it2()
        results1:insert(v1)
        results2:insert(v2)
      end
      expect(results1).to.be_equal_to(llx.List{1, 2, 3})
      expect(results2).to.be_equal_to(llx.List{1, 2, 3})
    end)
  end)

  describe('zip_longest', function()
    it('should zip sequences with fillvalue for missing elements', function()
      local seq1 = llx.List{1, 2, 3}
      local seq2 = llx.List{4, 5}
      local zipped = llx.functional.zip_longest(seq1, seq2, 0)
      local results = llx.List{}
      local i = 0
      for a, b in zipped do
        i = i + 1
        results:insert(llx.List{a, b})
      end
      expect(results[1]).to.be_equal_to(llx.List{1, 4})
      expect(results[2]).to.be_equal_to(llx.List{2, 5})
      expect(results[3]).to.be_equal_to(llx.List{3, 0})
    end)
  end)

  describe('permutations', function()
    it('should generate all permutations of length r', function()
      local seq = llx.List{1, 2, 3}
      local perms = llx.functional.permutations(seq, 2)
      local results = llx.List{}
      for i, a, b in perms do
        results[i] = llx.List{a, b}
      end
      expect(compat.len(results)).to.be_equal_to(6)
      expect(results[1]).to.be_equal_to(llx.List{1, 2})
      expect(results[2]).to.be_equal_to(llx.List{1, 3})
    end)
  end)

  describe('combinations', function()
    it('should generate all combinations of length r', function()
      local seq = llx.List{1, 2, 3}
      local combos = llx.functional.combinations(seq, 2)
      local results = llx.List{}
      for i, a, b in combos do
        results[i] = llx.List{a, b}
      end
      expect(compat.len(results)).to.be_equal_to(3)
      expect(results[1]).to.be_equal_to(llx.List{1, 2})
      expect(results[2]).to.be_equal_to(llx.List{1, 3})
      expect(results[3]).to.be_equal_to(llx.List{2, 3})
    end)
  end)

  describe('reduce', function()
    it('should reduce sequence to single value', function()
      local result = llx.functional.reduce(
        llx.functional.range(5),
        function(a, b) return a + b end)
      expect(result).to.be_equal_to(10)
    end)

    it('should work with initial value', function()
      local result = llx.functional.reduce(
        llx.functional.range(5),
        function(a, b) return a + b end, 100)
      expect(result).to.be_equal_to(110)
    end)

    it('should work with string concatenation', function()
      local seq = llx.List{'a', 'b', 'c'}
      local result = llx.functional.reduce(
        seq, function(a, b) return a .. b end, '')
      expect(result).to.be_equal_to('abc')
    end)

    it('should error on empty sequence without initial value', function()
      expect(function()
        llx.functional.reduce(
          llx.functional.range(1),
          function(a, b) return a + b end)
      end).to.throw()
    end)

    it('should return initial value for empty sequence', function()
      local result = llx.functional.reduce(
        llx.functional.range(1),
        function(a, b) return a + b end, 42)
      expect(result).to.be_equal_to(42)
    end)
  end)

  describe('min', function()
    it('should return minimum element', function()
      local result = llx.functional.min(llx.functional.range(2, 10))
      expect(result).to.be_equal_to(2)
    end)

    it('should work with unordered sequence', function()
      local result = llx.functional.min(llx.List{5, 2, 8, 1, 9})
      expect(result).to.be_equal_to(1)
    end)
  end)

  describe('max', function()
    it('should return maximum element', function()
      local result = llx.functional.max(llx.functional.range(10))
      expect(result).to.be_equal_to(9)
    end)

    it('should work with unordered sequence', function()
      local result = llx.functional.max(llx.List{5, 2, 8, 1, 9})
      expect(result).to.be_equal_to(9)
    end)
  end)

  describe('sum', function()
    it('should return sum of elements', function()
      local result = llx.functional.sum(llx.functional.range(6))
      expect(result).to.be_equal_to(15)
    end)

    it('should work with custom sequence', function()
      local result = llx.functional.sum(llx.List{10, 20, 30})
      expect(result).to.be_equal_to(60)
    end)
  end)

  describe('product', function()
    it('should return product of elements', function()
      local result = llx.functional.product(llx.functional.range(5))
      expect(result).to.be_equal_to(24)
    end)

    it('should work with custom sequence', function()
      local result = llx.functional.product(llx.List{2, 3, 4})
      expect(result).to.be_equal_to(24)
    end)
  end)

  describe('zip_impl', function()
    it('should zip iterators with custom result handler', function()
      local seq1 = llx.List{1, 2, 3}
      local seq2 = llx.List{4, 5, 6}
      local zipped = llx.functional.zip_impl(
        {seq1, seq2},
        function(t) return t[1] + t[2] end)
      local results = llx.List{}
      for _, v in zipped do
        results:insert(v)
      end
      expect(results).to.be_equal_to(llx.List{5, 7, 9})
    end)
  end)

  describe('zip_packed', function()
    it('should zip sequences returning packed tables', function()
      local seq1 = llx.List{1, 2, 3}
      local seq2 = llx.List{'a', 'b', 'c'}
      local results = llx.List{}
      for _, packed in llx.functional.zip_packed(seq1, seq2) do
        results:insert(llx.List(packed))
      end
      expect(results[1]).to.be_equal_to(llx.List{1, 'a'})
      expect(results[2]).to.be_equal_to(llx.List{2, 'b'})
      expect(results[3]).to.be_equal_to(llx.List{3, 'c'})
    end)
  end)

  describe('zip', function()
    it('should zip sequences returning unpacked values', function()
      local seq1 = llx.List{1, 2, 3}
      local seq2 = llx.List{4, 5, 6}
      local results = llx.List{}
      for _, a, b in llx.functional.zip(seq1, seq2) do
        results:insert(llx.List{a, b})
      end
      expect(results[1]).to.be_equal_to(llx.List{1, 4})
      expect(results[2]).to.be_equal_to(llx.List{2, 5})
      expect(results[3]).to.be_equal_to(llx.List{3, 6})
    end)

    it('should stop when shortest sequence ends', function()
      local seq1 = llx.List{1, 2, 3, 4, 5}
      local seq2 = llx.List{'a', 'b'}
      local results = llx.List{}
      for _, a, b in llx.functional.zip(seq1, seq2) do
        results:insert(llx.List{a, b})
      end
      expect(compat.len(results)).to.be_equal_to(2)
    end)
  end)

  describe('cartesian_product', function()
    it('should generate cartesian product of sequences', function()
      local seq1 = llx.List{1, 2}
      local seq2 = llx.List{'a', 'b'}
      local results = llx.List{}
      for _, a, b in llx.functional.cartesian_product(seq1, seq2) do
        results:insert(llx.List{a, b})
      end
      expect(compat.len(results)).to.be_equal_to(4)
      expect(results[1]).to.be_equal_to(llx.List{1, 'a'})
      expect(results[2]).to.be_equal_to(llx.List{1, 'b'})
      expect(results[3]).to.be_equal_to(llx.List{2, 'a'})
      expect(results[4]).to.be_equal_to(llx.List{2, 'b'})
    end)

    it('should work with three sequences', function()
      local seq1 = llx.List{1, 2}
      local seq2 = llx.List{'a'}
      local seq3 = llx.List{true, false}
      local count = 0
      for _ in llx.functional.cartesian_product(seq1, seq2, seq3) do
        count = count + 1
      end
      expect(count).to.be_equal_to(4)
    end)
  end)

  -- New functional operators tests
  describe('flatmap', function()
    it('should flatten mapped results', function()
      local function duplicate(x)
        local i = 0
        return function()
          i = i + 1
          if i <= 2 then return i, x end
          return nil
        end
      end

      local result = llx.List(
        llx.functional.flatmap(duplicate, llx.functional.range(4)))
      expect(result).to.be_equal_to(llx.List{1, 1, 2, 2, 3, 3})
    end)
  end)

  describe('partition', function()
    it('should split sequence by predicate', function()
      local function is_even(x) return x % 2 == 0 end
      local evens, odds = llx.functional.partition(
        is_even, llx.functional.range(7))

      expect(evens).to.be_equal_to(llx.List{2, 4, 6})
      expect(odds).to.be_equal_to(llx.List{1, 3, 5})
    end)

    it('should use nonnil as default predicate', function()
      local data = llx.functional.range(6)
      local truthy, falsy = llx.functional.partition(nil, data)

      expect(compat.len(truthy)).to.be_equal_to(5)
      expect(compat.len(falsy)).to.be_equal_to(0)
    end)
  end)

  describe('find', function()
    it('should return first matching element', function()
      local function is_even(x) return x % 2 == 0 end
      local result = llx.functional.find(is_even, llx.functional.range(10))

      expect(result).to.be_equal_to(2)
    end)

    it('should return nil if not found', function()
      local function is_negative(x) return x < 0 end
      local result = llx.functional.find(is_negative, llx.functional.range(10))

      expect(result).to.be_nil()
    end)
  end)

  describe('find_index', function()
    it('should return index of first matching element', function()
      local function is_even(x) return x % 2 == 0 end
      local result = llx.functional.find_index(
        is_even, llx.functional.range(10))

      expect(result).to.be_equal_to(2)
    end)

    it('should return nil if not found', function()
      local function is_negative(x) return x < 0 end
      local result = llx.functional.find_index(
        is_negative, llx.functional.range(10))

      expect(result).to.be_nil()
    end)
  end)

  describe('distinct', function()
    it('should remove duplicates', function()
      local list = llx.List{1, 2, 2, 3, 1, 4, 3, 5}

      local result = llx.functional.distinct(list)
      expect(result).to.be_equal_to(llx.List{1, 2, 3, 4, 5})
    end)

    it('should use key_func for uniqueness', function()
      local list = llx.List{
        {id=1, name='Alice'},
        {id=2, name='Bob'},
        {id=1, name='Alice2'}
      }

      local function get_id(item) return item.id end
      local result = llx.functional.distinct(list, get_id)

      expect(compat.len(result)).to.be_equal_to(2)
      expect(result[1].name).to.be_equal_to('Alice')
      expect(result[2].name).to.be_equal_to('Bob')
    end)
  end)

  describe('unique', function()
    it('should be an alias for distinct', function()
      expect(llx.functional.unique).to.be_equal_to(llx.functional.distinct)
    end)
  end)

  describe('flatten', function()
    it('should flatten nested sequences', function()
      local nested = llx.List{
        llx.List{1, 2},
        llx.List{3, 4},
        llx.List{5}
      }

      local result = llx.List(llx.functional.flatten(nested))
      expect(result).to.be_equal_to(llx.List{1, 2, 3, 4, 5})
    end)
  end)

  describe('enumerate', function()
    it('should return index and value pairs', function()
      local list = llx.List{'a', 'b', 'c'}

      local indices = llx.List{}
      local values = llx.List{}

      for _, idx, val in llx.functional.enumerate(list) do
        indices:insert(idx)
        values:insert(val)
      end

      expect(indices).to.be_equal_to(llx.List{1, 2, 3})
      expect(values).to.be_equal_to(llx.List{'a', 'b', 'c'})
    end)

    it('should support custom start index', function()
      local list = llx.List{'a', 'b', 'c'}

      local indices = llx.List{}

      for _, idx in llx.functional.enumerate(list, 10) do
        indices:insert(idx)
      end

      expect(indices).to.be_equal_to(llx.List{10, 11, 12})
    end)
  end)

  describe('memoize', function()
    it('should cache function results', function()
      local call_count = 0
      local function expensive(x)
        call_count = call_count + 1
        return x * 2
      end

      local memoized = llx.functional.memoize(expensive)

      expect(memoized(5)).to.be_equal_to(10)
      expect(call_count).to.be_equal_to(1)

      expect(memoized(5)).to.be_equal_to(10)
      expect(call_count).to.be_equal_to(1)

      expect(memoized(10)).to.be_equal_to(20)
      expect(call_count).to.be_equal_to(2)
    end)

    it('should support custom key function', function()
      local call_count = 0
      local function expensive(x, y)
        call_count = call_count + 1
        return x + y
      end

      local function key_func(x, y)
        return x .. ',' .. y
      end

      local memoized = llx.functional.memoize(expensive, key_func)

      expect(memoized(1, 2)).to.be_equal_to(3)
      expect(call_count).to.be_equal_to(1)

      expect(memoized(1, 2)).to.be_equal_to(3)
      expect(call_count).to.be_equal_to(1)
    end)
  end)

  describe('any', function()
    it('should return true if any element matches', function()
      local function is_even(x) return x % 2 == 0 end
      local result = llx.functional.any(is_even, llx.functional.range(5))

      expect(result).to.be_true()
    end)

    it('should return false if no elements match', function()
      local function is_negative(x) return x < 0 end
      local result = llx.functional.any(is_negative, llx.functional.range(5))

      expect(result).to.be_false()
    end)
  end)

  describe('all', function()
    it('should return true if all elements match', function()
      local function is_positive(x) return x > 0 end
      local result = llx.functional.all(is_positive, llx.functional.range(5))

      expect(result).to.be_true()
    end)

    it('should return false if any element does not match', function()
      local function is_even(x) return x % 2 == 0 end
      local result = llx.functional.all(is_even, llx.functional.range(5))

      expect(result).to.be_false()
    end)
  end)

  describe('none', function()
    it('should return true if no elements match', function()
      local function is_negative(x) return x < 0 end
      local result = llx.functional.none(is_negative, llx.functional.range(5))

      expect(result).to.be_true()
    end)

    it('should return false if any element matches', function()
      local function is_even(x) return x % 2 == 0 end
      local result = llx.functional.none(is_even, llx.functional.range(5))

      expect(result).to.be_false()
    end)
  end)

  describe('tap', function()
    it('should call function and pass through values', function()
      local side_effects = llx.List{}

      local function record(x)
        side_effects:insert(x)
      end

      local result = llx.List(
        llx.functional.tap(record, llx.functional.range(4)))

      expect(result).to.be_equal_to(llx.List{1, 2, 3})
      expect(side_effects).to.be_equal_to(llx.List{1, 2, 3})
    end)
  end)

  describe('interpose', function()
    it('should insert a separator between elements', function()
      local out = llx.List(
        llx.functional.interpose(',', llx.functional.range(1, 4)))
      expect(out).to.be_equal_to(llx.List{1, ',', 2, ',', 3})
    end)

    it('should pass through a single element unchanged', function()
      local out = llx.List(
        llx.functional.interpose('-', llx.functional.range(1, 2)))
      expect(out).to.be_equal_to(llx.List{1})
    end)

    it('should emit nothing for an empty sequence', function()
      local function empty() return nil end
      local out = llx.List(llx.functional.interpose('x', empty))
      expect(out).to.be_equal_to(llx.List{})
    end)
  end)

  describe('index_by', function()
    it('should build a key->value map', function()
      local users = {
        {id = 1, name = 'Alice'},
        {id = 2, name = 'Bob'},
        {id = 3, name = 'Cat'},
      }
      local List = llx.List
      local seq = List(users)
      local indexed = llx.functional.index_by(seq, function(u) return u.id end)
      expect(indexed[1].name).to.be_equal_to('Alice')
      expect(indexed[2].name).to.be_equal_to('Bob')
      expect(indexed[3].name).to.be_equal_to('Cat')
    end)

    it('should last-wins on key collision', function()
      local items = {{k = 'x', v = 1}, {k = 'x', v = 2}}
      local seq = llx.List(items)
      local out = llx.functional.index_by(seq, function(i) return i.k end)
      expect(out.x.v).to.be_equal_to(2)
    end)
  end)

  describe('chunk_by', function()
    it('should split into groups when key changes', function()
      local data = llx.List{1, 1, 2, 2, 2, 3, 1}
      local groups = llx.functional.chunk_by(data, function(v) return v end)
      expect(compat.len(groups)).to.be_equal_to(4)
      expect(groups[1]).to.be_equal_to(llx.List{1, 1})
      expect(groups[2]).to.be_equal_to(llx.List{2, 2, 2})
      expect(groups[3]).to.be_equal_to(llx.List{3})
      expect(groups[4]).to.be_equal_to(llx.List{1})
    end)

    it('should treat consecutive different keys as singleton groups', function()
      local data = llx.List{'a', 'b', 'c'}
      local groups = llx.functional.chunk_by(data, function(v) return v end)
      expect(compat.len(groups)).to.be_equal_to(3)
    end)

    it('should return empty for empty input', function()
      local function empty() return nil end
      local groups = llx.functional.chunk_by(empty, function(v) return v end)
      expect(compat.len(groups)).to.be_equal_to(0)
    end)
  end)

  describe('take_last', function()
    it('should return the last n elements in order', function()
      local out = llx.functional.take_last(llx.functional.range(1, 11), 3)
      expect(out).to.be_equal_to(llx.List{8, 9, 10})
    end)

    it('should return all elements when n exceeds length', function()
      local out = llx.functional.take_last(llx.functional.range(1, 4), 100)
      expect(out).to.be_equal_to(llx.List{1, 2, 3})
    end)

    it('should return empty for n <= 0', function()
      local out = llx.functional.take_last(llx.functional.range(1, 5), 0)
      expect(out).to.be_equal_to(llx.List{})
    end)

    it('should return empty for empty input', function()
      local function empty() return nil end
      local out = llx.functional.take_last(empty, 3)
      expect(out).to.be_equal_to(llx.List{})
    end)
  end)

  describe('running_min', function()
    it('should yield the cumulative minimum', function()
      local out = llx.List(
        llx.functional.running_min(llx.List{3, 1, 4, 1, 5}))
      expect(out).to.be_equal_to(llx.List{3, 1, 1, 1, 1})
    end)

    it('should be lazy (work with infinite-ish input)', function()
      local i = 0
      local function source() i = i + 1; return i, 100 - i end
      local rm = llx.functional.running_min(source)
      local _, v1 = rm(nil, nil)
      local _, v2 = rm(nil, nil)
      local _, v3 = rm(nil, nil)
      expect(v1).to.be_equal_to(99)
      expect(v2).to.be_equal_to(98)
      expect(v3).to.be_equal_to(97)
    end)
  end)

  describe('running_max', function()
    it('should yield the cumulative maximum', function()
      local out = llx.List(
        llx.functional.running_max(llx.List{3, 1, 4, 1, 5}))
      expect(out).to.be_equal_to(llx.List{3, 3, 4, 4, 5})
    end)
  end)

  describe('running_sum', function()
    it('should yield the cumulative sum', function()
      local out = llx.List(
        llx.functional.running_sum(llx.List{1, 2, 3, 4}))
      expect(out).to.be_equal_to(llx.List{1, 3, 6, 10})
    end)

    it('should handle negative values', function()
      local out = llx.List(
        llx.functional.running_sum(llx.List{5, -3, 2, -1}))
      expect(out).to.be_equal_to(llx.List{5, 2, 4, 3})
    end)
  end)

  describe('running_average', function()
    it('should yield the cumulative mean', function()
      local out = llx.List(
        llx.functional.running_average(llx.List{2, 4, 6}))
      expect(out).to.be_equal_to(llx.List{2, 3, 4})
    end)

    it('should produce fractional means', function()
      local out = llx.List(
        llx.functional.running_average(llx.List{1, 2}))
      expect(out[1]).to.be_equal_to(1)
      expect(out[2]).to.be_equal_to(1.5)
    end)
  end)

  describe('drop_last', function()
    it('should return all but the last n elements', function()
      local out = llx.functional.drop_last(llx.functional.range(1, 6), 2)
      expect(out).to.be_equal_to(llx.List{1, 2, 3})
    end)

    it('should return empty when n equals length', function()
      local out = llx.functional.drop_last(llx.functional.range(1, 4), 3)
      expect(out).to.be_equal_to(llx.List{})
    end)

    it('should return empty when n exceeds length', function()
      local out = llx.functional.drop_last(llx.functional.range(1, 3), 100)
      expect(out).to.be_equal_to(llx.List{})
    end)

    it('should return all elements for n <= 0', function()
      local out = llx.functional.drop_last(llx.functional.range(1, 4), 0)
      expect(out).to.be_equal_to(llx.List{1, 2, 3})
    end)
  end)
end)

describe('slice with a step', function()
  local slice, range = llx.functional.slice, llx.functional.range

  local function values(iterator)
    local result = {}
    for _, v in iterator do result[#result + 1] = v end
    return table.concat(result, ',')
  end

  it('counts stop in elements', function()
    expect(values(slice(range(20), 5, 15, 2))).to.be_equal_to('5,7,9,11,13')
  end)

  it('keeps the last element', function()
    expect(values(slice(llx.List{1, 2, 3, 4, 5}, 1, nil, 2)))
      .to.be_equal_to('1,3,5')
    expect(values(slice(llx.List{1, 2, 3, 4}, 1, nil, 3)))
      .to.be_equal_to('1,4')
  end)

  it('reads no further than it yields', function()
    local source = range(10)
    values(slice(source, 1, 4))
    expect(select(2, source())).to.be_equal_to(4)
  end)
end)

describe('functional edge cases', function()
  local f, List = llx.functional, llx.List

  local function add(a, b) return a + b end

  it('cartesian_product of an empty sequence is empty', function()
    expect(f.cartesian_product(List{}, List{1, 2})()).to.be_nil()
    expect(f.cartesian_product(List{1, 2}, List{})()).to.be_nil()
  end)

  it('zip_longest accepts a trailing List', function()
    local rows = {}
    for a, b in f.zip_longest(List{1, 2, 3}, List{4}, 0) do
      rows[#rows + 1] = a .. b
    end
    expect(table.concat(rows, ' ')).to.be_equal_to('14 20 30')
    local zipped = f.zip_longest(List{1, 2}, List{4})
    expect(select(2, zipped())).to.be_equal_to(4)
    expect(select('#', zipped())).to.be_equal_to(2)
  end)

  it('reduce_right starts from the last element', function()
    local function subtract(a, b) return a - b end
    expect(f.reduce_right(List{1, 2, 10}, subtract)).to.be_equal_to(7)
    expect(f.reduce_right(List{1, 2}, subtract, 10)).to.be_equal_to(7)
  end)

  it('accumulate with an initial value reads every element', function()
    expect(f.accumulate(List{1, 2}, add, 10))
      .to.be_equal_to(List{10, 11, 13})
    expect(f.accumulate(List{1, 2}, add)).to.be_equal_to(List{1, 3})
    expect(f.accumulate(f.range(1, 3), add, 10))
      .to.be_equal_to(List{10, 11, 13})
  end)

  it('flatten_deep accepts plain tables', function()
    expect(f.flatten_deep{1, {2, {3, List{4}}}})
      .to.be_equal_to(List{1, 2, 3, 4})
  end)

  it('count gives a for loop its value', function()
    for _, v in f.count(5) do
      expect(v).to.be_equal_to(5)
      break
    end
  end)

  it('juxt and zip_with keep one value per call', function()
    local function two(v) return v, 'extra' end
    expect(f.juxt(two, two)(1)).to.be_equal_to(List{1, 1})
    expect(f.zip_with(two, List{1, 2})).to.be_equal_to(List{1, 2})
  end)
end)

describe('functional composition', function()
  local f = llx.functional
  local List = llx.List

  local function even(v) return v % 2 == 0 end

  -- Every value an iterator yields after its control, up to a limit that
  -- turns an endless iterator into a failure rather than a hang.
  local function rows(iterator)
    local result = {}
    local control
    for _ = 1, 20 do
      local row = compat.pack(iterator(nil, control))
      control = row[1]
      if control == nil then break end
      result[#result + 1] = table.concat(row, ' ', 2, row.n)
    end
    return table.concat(result, ',')
  end

  it('zips an iterator that relies on its own control', function()
    expect(rows(f.zip(f.filter(even, List{1, 2, 3, 4, 5, 6}),
                      List{'a', 'b', 'c'}))).to.be_equal_to('2 a,4 b,6 c')
  end)

  it('continues past a false control', function()
    local function groups() return f.group_by(List{1, 2, 3}, even) end
    local seen = 0
    for _ in f.enumerate(groups()) do seen = seen + 1 end
    expect(seen).to.be_equal_to(2)
    seen = 0
    for _ in f.tap(function() seen = seen + 1 end, groups()) do end
    expect(seen).to.be_equal_to(2)
    expect(#f.map(function(v) return v end, f.zip(groups())))
      .to.be_equal_to(2)
    expect(rows(f.flatten(groups()))).to.be_equal_to('1,3,2')
  end)

  it('keeps the values after a nil one', function()
    local _, a, b = f.zip(f.repeat_elem(nil, 2), f.range(4))()
    expect(a).to.be_nil()
    expect(b).to.be_equal_to(1)
    local function second(_, v) return v end
    expect(f.map(second, f.repeat_elem(nil, 2), f.range(4)))
      .to.be_equal_to(List{1, 2})
    expect(f.star_map(second, f.repeat_elem(nil, 2), f.range(4))())
      .to.be_equal_to(1)
  end)

  it('passes cartesian_product to the other functions', function()
    local function product()
      return f.cartesian_product(List{1, 2}, List{3, 4})
    end
    expect(rows(product())).to.be_equal_to('1 3,1 4,2 3,2 4')
    expect(f.map(function(v) return v end, product()))
      .to.be_equal_to(List{1, 1, 2, 2})
    expect(llx.Seq(product()):count()).to.be_equal_to(4)
    expect(f.cartesian_product()()).to.be_nil()
  end)

  it('yields nothing when given no sequences', function()
    expect(f.zip()()).to.be_nil()
    expect(f.zip_packed()()).to.be_nil()
    expect(f.star_map(even)()).to.be_nil()
    expect(f.interleave()()).to.be_nil()
    expect(f.zip_with(even)).to.be_equal_to(List{})
  end)

  it('takes a false or nil key as a key', function()
    local function over_two(v) return v > 2 end
    expect(f.distinct(List{1, 2, 3, 4}, over_two))
      .to.be_equal_to(List{1, 3})
    expect(f.unique_justseen(List{1, 2, 3, 4}, over_two))
      .to.be_equal_to(List{1, 3})
    expect(List{1, 2, 3, 4}:distinct(over_two))
      .to.be_equal_to(List{1, 3})
    expect(f.distinct(List{1, 2}, function() end))
      .to.be_equal_to(List{1})
  end)

  it('splits where the truth of the predicate changes', function()
    local function letter(s) return s:match('%a') end
    expect(#f.split_when(List{'a1', 'b1', '2'}, letter)).to.be_equal_to(2)
  end)

  it('ends a range at the largest number', function()
    local top = compat.has_integer_subtype
        and tonumber('9223372036854775807') or 2 ^ 53
    local count = 0
    for _ in f.range_inclusive(top - 1, top) do
      count = count + 1
      if count > 5 then break end
    end
    expect(count).to.be_equal_to(2)
  end)

  it('stays ended once a range is over', function()
    local iterator = f.range(1, 2)
    iterator()
    expect(iterator()).to.be_nil()
    expect(iterator()).to.be_nil()
  end)

  it('composes no functions into the identity', function()
    expect(f.compose()(3)).to.be_equal_to(3)
    expect(f.pipe()(3)).to.be_equal_to(3)
  end)

  it('rejects a step of take_nth that never advances', function()
    expect(function() f.take_nth(List{1}, 0) end)
      .to.throw('take_nth: n must be at least 1')
  end)
end)

if llx.main_file() then
  os.exit(unit.run_unit_tests() == 0 and 0 or 1)
end
