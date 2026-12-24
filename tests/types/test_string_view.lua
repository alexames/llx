local unit = require 'llx.unit'
local compat = require 'llx.compat'
local llx = require 'llx'
local string_view = require 'llx.string_view'
local hash_module = require 'llx.hash'
local hash_table_module = require 'llx.hash_table'
local StringView = string_view.StringView
local hash = hash_module.hash
local HashTable = hash_table_module.HashTable

local _ENV = unit.create_test_env(_ENV)

-- test_string_view_methods.lua
-- Unit tests for Lua string methods via StringView

describe('StringViewStringMethodTests', function()
  it('should return byte value for first character', function()
    local view = StringView("abcdef", 2, 3) -- "bcd"
    expect(view:byte(1)).to.be_equal_to(string.byte("b"))
  end)

  it('should return byte value for second character', function()
    local view = StringView("abcdef", 2, 3) -- "bcd"
    expect(view:byte(2)).to.be_equal_to(string.byte("c"))
  end)

  it('should return byte value for third character', function()
    local view = StringView("abcdef", 2, 3) -- "bcd"
    expect(view:byte(3)).to.be_equal_to(string.byte("d"))
  end)

  it('should find pattern and return start position', function()
    local view = StringView("abcdefghi", 3, 5) -- "cdefg"
    local s, e = view:find("ef")
    expect(s).to.be_equal_to(3)
  end)

  it('should find pattern and return end position', function()
    local view = StringView("abcdefghi", 3, 5) -- "cdefg"
    local s, e = view:find("ef")
    expect(e).to.be_equal_to(4)
  end)

  it('should return correct length for view', function()
    local view = StringView("hello world", 4, 5) -- "lo wo"
    expect(view:len()).to.be_equal_to(5)
  end)

  it('should convert view to lowercase', function()
    local view = StringView("HeLLo", 1, 5)
    expect(view:lower()).to.be_equal_to("hello")
  end)

  it('should convert view to uppercase', function()
    local view = StringView("HeLLo", 1, 5)
    expect(view:upper()).to.be_equal_to("HELLO")
  end)

  it('should match pattern in view', function()
    local view = StringView("abcdefghi", 3, 4) -- "cdef"
    local result = view:match("cd")
    expect(result).to.be_equal_to("cd")
  end)

  it('should return substring from view', function()
    local view = StringView("abcdefghi", 3, 5) -- "cdefg"
    expect(view:sub(2, 4)).to.be_equal_to("def")
  end)

  it('should reverse view string', function()
    local view = StringView("abcdef", 2, 3) -- "bcd"
    expect(view:reverse()).to.be_equal_to("dcb")
  end)

  it('should repeat view string', function()
    local view = StringView("abc", 1, 3)
    expect(view:rep(2)).to.be_equal_to("abcabc")
  end)

  it('should iterate over matches using gmatch', function()
    local view = StringView("a1 b2 c3", 1, 8)
    local iter = view:gmatch("%a%d")
    local out = {}
    for v in iter do table.insert(out, v) end
    expect(table.concat(out, ",")).to.be_equal_to("a1,b2,c3")
  end)

  it('should substitute pattern using gsub', function()
    local view = StringView("a1b2c3", 1, 6)
    local s = view:gsub("%d", "x")
    expect(s).to.be_equal_to("axbxcx")
  end)

  it('should not have format method', function()
    local view = StringView("abc", 1, 3)
    expect(view.format).to.be_nil()
  end)

  it('should not have dump method', function()
    local view = StringView("abc", 1, 3)
    expect(view.dump).to.be_nil()
  end)

  it('should not have pack method', function()
    local view = StringView("abc", 1, 3)
    expect(view.pack).to.be_nil()
  end)

  it('should not have packsize method', function()
    local view = StringView("abc", 1, 3)
    expect(view.packsize).to.be_nil()
  end)

  it('should not have unpack method', function()
    local view = StringView("abc", 1, 3)
    expect(view.unpack).to.be_nil()
  end)

  it('should not have char method', function()
    local view = StringView("abc", 1, 3)
    expect(view.char).to.be_nil()
  end)

  it('should support # operator via __len', function()
    local view = StringView("hello world", 4, 5) -- "lo wo"
    expect(compat.len(view)).to.be_equal_to(5)
  end)

  it('should support equality for views with same content', function()
    local v1 = StringView("abcdef", 2, 3) -- "bcd"
    local v2 = StringView("xbcdy", 2, 3)  -- "bcd"
    expect(v1 == v2).to.be_true()
  end)

  it('should not be equal for views with different content', function()
    local v1 = StringView("abcdef", 1, 3) -- "abc"
    local v2 = StringView("abcdef", 2, 3) -- "bcd"
    expect(v1 == v2).to.be_false()
  end)

  it('should hash equal for views with the same content '
    .. 'from different sources', function()
    local v1 = StringView("abcdef", 2, 3) -- "bcd"
    local v2 = StringView("xbcdy", 2, 3)  -- "bcd"
    expect(hash(v1)).to.be_equal_to(hash(v2))
  end)

  it('should hash differently for views with different content', function()
    local v1 = StringView("abcdef", 1, 3) -- "abc"
    local v2 = StringView("abcdef", 2, 3) -- "bcd"
    expect(hash(v1)).to_not.be_equal_to(hash(v2))
  end)

  it('should be usable as a HashTable key', function()
    local ht = HashTable()
    local v1 = StringView("abcdef", 2, 3) -- "bcd"
    ht[v1] = 'first'
    -- Lookup with a different StringView of the same content
    -- must hit the same bucket and resolve via __eq.
    local v2 = StringView("xbcdy", 2, 3)  -- "bcd"
    expect(ht[v2]).to.be_equal_to('first')
  end)
end)

describe('StringView methods stay within the view', function()
  local view = StringView('xxhello worldyy', 3, 11)

  it('for every string method', function()
    expect(view:upper()).to.be_equal_to('HELLO WORLD')
    expect(view:sub(2)).to.be_equal_to('ello world')
    expect(view:sub(-2)).to.be_equal_to('ld')
    expect(view:rep(2)).to.be_equal_to('hello worldhello world')
    expect(view:match('%a+$')).to.be_equal_to('world')
    expect((view:gsub('l', 'L'))).to.be_equal_to('heLLo worLd')
    expect(select(2, view:gsub('l', 'L'))).to.be_equal_to(3)
  end)

  it('for find', function()
    expect(view:find('worldy')).to.be_nil()
    expect(view:find('world', 1, true)).to.be_equal_to(7)
    expect(view:find('^hello')).to.be_equal_to(1)
    expect(select(3, view:find('(w%a+)'))).to.be_equal_to('world')
  end)
end)

describe('StringView bounds', function()
  it('stop at the end of the string', function()
    local view = StringView('abc', 2, 10)
    expect(view:length()).to.be_equal_to(2)
    expect(view == StringView('bc')).to.be_true()
    expect(hash(view)).to.be_equal_to(hash(StringView('bc')))
    expect(StringView('abc', 10):length()).to.be_equal_to(0)
    expect(StringView('abc', 1, -1):length()).to.be_equal_to(0)
  end)

  it('count a negative start from the end', function()
    expect(StringView('hello', -3):length()).to.be_equal_to(3)
    expect(tostring(StringView('hello', -3, 2))).to.be_equal_to('ll')
    expect(tostring(StringView('hello', -9))).to.be_equal_to('hello')
  end)
end)

describe('StringView equality with other types', function()
  it('is false', function()
    local equals = compat.equals
    expect(equals(StringView('/a'), llx.path.Path('/a'))).to.be_false()
    expect(equals(llx.path.Path('/a'), StringView('/a'))).to.be_false()
    expect(equals(StringView('List{1}'), llx.List{1})).to.be_false()
  end)
end)

if llx.main_file() then
  os.exit(unit.run_unit_tests() == 0 and 0 or 1)
end
