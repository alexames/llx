local unit = require 'llx.unit'
local llx = require 'llx'

local bcode = require 'llx.bytecode.lua53.bcode'

local _ENV = unit.create_test_env(_ENV)

-- These tests string.dump functions from the running VM, so they only
-- apply when that VM is Lua 5.3 (tests/init.lua gates them the same
-- way for the aggregate runner).
if _VERSION ~= 'Lua 5.3' then
  print('Skipping lua53 bytecode reader tests under ' .. _VERSION)
  return
end

describe('bytecode reader', function()
  it('can parse an empty function', function()
    local bytes = string.dump(function() end)
    local proto, meta = bcode.read_bytes(bytes)
    expect(proto.code).to.be_a('table')
    expect(proto.k).to.be_a('table')
    expect(proto.p).to.be_a('table')
    expect(proto.upvalues).to.be_a('table')
    expect(proto.maxstacksize).to.be_a('number')
  end)

  it('can parse a function with constants', function()
    -- Use a float constant since small integers are inlined via LOADI
    local bytes = string.dump(function() local x = 3.14; return x end)
    local proto, meta = bcode.read_bytes(bytes)
    local found = false
    for _, v in ipairs(proto.k) do
      if v == 3.14 then
        found = true
        break
      end
    end
    expect(found).to.be_true()
  end)

  it('can parse a function with string constants', function()
    local bytes = string.dump(function() return "hello" end)
    local proto, meta = bcode.read_bytes(bytes)
    local found = false
    for _, v in ipairs(proto.k) do
      if v == "hello" then
        found = true
        break
      end
    end
    expect(found).to.be_true()
  end)

  it('can parse a function with nested functions', function()
    local bytes = string.dump(function() local f = function() end; return f end)
    local proto, meta = bcode.read_bytes(bytes)
    expect(#proto.p).to.be_greater_than(0)
  end)

  it('populates meta with version info', function()
    local bytes = string.dump(function() end)
    local proto, meta = bcode.read_bytes(bytes)
    expect(meta.version).to.be_a('table')
    -- These tests run under Lua 5.3, so a 5.4-format chunk must report 5.4.
    expect(meta.version.major).to.be_equal_to(5)
    expect(meta.version.minor).to.be_equal_to(3)
  end)

  it('proto.code is a non-empty table of instructions', function()
    local bytes = string.dump(function() end)
    local proto, meta = bcode.read_bytes(bytes)
    expect(proto.code).to.be_a('table')
    expect(#proto.code).to.be_greater_than(0)
  end)

  it('works with vararg functions', function()
    local bytes = string.dump(function(...) end)
    local proto, meta = bcode.read_bytes(bytes)
    expect(proto.flag).to.be_equal_to(1)
  end)

  it('reads boolean and integer constants', function()
    local bytes = string.dump(function()
      return {yes = true, no = false, small = -12345678901, big = 1 << 62}
    end)
    local proto = bcode.read_bytes(bytes)
    local seen = {}
    for i = 1, 8 do
      if proto.k[i] ~= nil then seen[proto.k[i]] = true end
    end
    expect(seen[true]).to.be_true()
    expect(seen[false]).to.be_true()
    expect(seen[-12345678901]).to.be_true()
    expect(seen[1 << 62]).to.be_true()
  end)

  it('reads the line of each instruction, and what follows', function()
    local source = 'local first = 1\nfirst = 2\nreturn first'
    local proto = bcode.read_bytes(string.dump(assert(load(source))))
    expect(#proto.lineinfo).to.be_equal_to(#proto.code)
    expect(proto.lineinfo[2]).to.be_equal_to(2)
    expect(proto.locvars[1].varname).to.be_equal_to('first')
    expect(proto.upvalues[1].name).to.be_equal_to('_ENV')
  end)

  it('reads strings too long for a one-byte length', function()
    local long = ('x'):rep(300)
    local proto = bcode.read_bytes(
      string.dump(assert(load('return "' .. long .. '"'))))
    expect(proto.k[1]).to.be_equal_to(long)
  end)

  it('decodes instructions with this version\'s opcode names', function()
    local proto, meta = bcode.read_bytes(string.dump(function(a)
      return a >> 3
    end))
    local text = {}
    for i, instruction in ipairs(proto.code) do
      text[i] = tostring(instruction)
    end
    expect(table.concat(text, '\n')).to.contain('OP_SHR')
  end)
end)

describe('reading sources and foreign chunks', function()
  it('compiles a source shorter than the signature', function()
    local filename = os.tmpname()
    for _, source in ipairs({'', 'x=1'}) do
      local file = assert(io.open(filename, 'wb'))
      file:write(source)
      file:close()
      local ok, proto = pcall(bcode.read_file, filename)
      expect(ok).to.be_true()
      expect(#proto.code).to.be_greater_than(0)
    end
    os.remove(filename)
  end)

  it('names the version of a chunk it cannot read', function()
    local bytes = string.dump(function() end)
    local ok, err = pcall(bcode.read_bytes,
      bytes:sub(1, 4) .. '\x55' .. bytes:sub(6))
    expect(ok).to.be_false()
    expect(err).to.contain('not a Lua 5.3 chunk')
  end)

  it('gives a nested function its source', function()
    local chunk = assert(load(
      'return function() return function() end end', '=name'))
    local proto = bcode.read_bytes(string.dump(chunk))
    expect(proto.source).to.be_equal_to('=name')
    expect(proto.p[1].source).to.be_equal_to('=name')
    expect(proto.p[1].p[1].source).to.be_equal_to('=name')
    proto = bcode.read_bytes(string.dump(chunk, true))
    expect(proto.p[1].source).to.be_nil()
  end)
end)

if llx.main_file() then
  os.exit(unit.run_unit_tests() == 0 and 0 or 1)
end
