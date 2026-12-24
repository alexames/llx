-- Copyright 2026 Alexander Ames <Alexander.Ames@gmail.com>

local llx = require 'llx'
local compat = require 'llx.compat'
local unit = require 'llx.unit'

local _ENV = unit.create_test_env(_ENV)

-- A global table that raises on a name it does not hold, as a host
-- that locks its global table makes it, reading through to _G for the
-- names it does hold.
local function refusing_environment(fields)
  local environment = fields or {}
  return setmetatable(environment, {
    __index = function(_, name)
      local value = _G[name]
      if value == nil then
        error("undefined global '" .. tostring(name) .. "'", 2)
      end
      return value
    end,
  })
end

-- Compiles `source` with `environment` as its globals.
local function chunk_in(source, environment)
  return assert(compat.load(source, '=' .. environment.label, 't',
                            environment))
end

describe('compat.environment_of', function()
  -- Each chunk keeps the answer in a local before returning it, so the
  -- call into environment_of and the call into the chunk are never in
  -- tail position, which would drop a frame and shift the levels.
  local probe_source = [[
    local compat, level = ...
    local environment = compat.environment_of(level)
    return environment
  ]]
  local caller_source = [[
    local probe, compat, level = ...
    local environment = probe(compat, level)
    return environment
  ]]

  it('should answer the calling function at level 1', function()
    local probe_env = {label = 'probe'}
    local caller_env = {label = 'caller'}
    local probe = chunk_in(probe_source, probe_env)
    local caller = chunk_in(caller_source, caller_env)
    expect(caller(probe, compat, 1)).to.be_equal_to(probe_env)
  end)

  it("should answer the calling function's caller at level 2", function()
    local probe_env = {label = 'probe'}
    local caller_env = {label = 'caller'}
    local probe = chunk_in(probe_source, probe_env)
    local caller = chunk_in(caller_source, caller_env)
    expect(caller(probe, compat, 2)).to.be_equal_to(caller_env)
  end)

  it('should answer through a global table that refuses missing names',
      function()
    local probe_env = refusing_environment({label = 'probe'})
    local caller_env = refusing_environment({label = 'caller'})
    local probe = chunk_in(probe_source, probe_env)
    local caller = chunk_in(caller_source, caller_env)
    expect(caller(probe, compat, 1)).to.be_equal_to(probe_env)
    expect(caller(probe, compat, 2)).to.be_equal_to(caller_env)
  end)
end)

describe('compat.defining_environment', function()
  local source = [[
    local compat = ...
    local environment = compat.defining_environment(function()
      return _ENV
    end)
    return environment
  ]]

  it('should answer the environment of the defining chunk', function()
    local chunk_env = {label = 'chunk'}
    expect(chunk_in(source, chunk_env)(compat)).to.be_equal_to(chunk_env)
  end)

  it('should answer through a global table that refuses missing names',
      function()
    local chunk_env = refusing_environment({label = 'chunk'})
    expect(chunk_in(source, chunk_env)(compat)).to.be_equal_to(chunk_env)
  end)
end)

-- tests/support/host_globals.lua, found from this file's own path.
local function host_globals_path()
  local source = debug.getinfo(1, 'S').source
  local path = source:match('^@(.*)$') or source
  return (path:match('^(.*[/\\])') or '') .. '../support/host_globals.lua'
end

local host_globals = dofile(host_globals_path())

-- The interpreter as this suite's own plain global table reports it.
local RUNNING_LUAJIT = type(rawget(_G, 'jit')) == 'table'

-- Requires `name` in a new world built with `options`, raising what the
-- require raised.
local function require_in_world(options, name)
  local world = host_globals.new(options)
  local ok, result = host_globals.require(world, name)
  if not ok then error(tostring(result), 0) end
  return result, world
end

local WORLDS = {
  {label = 'with the debug library', options = {}},
  {label = 'in a sandbox without the debug library',
   options = {sandbox = true}},
  {label = 'in a sandbox without the global jit',
   options = {sandbox = true, hide_jit = true}},
  {label = 'in a sandbox without any trace of jit',
   options = {sandbox = true, hide_jit = true, hide_jit_module = true}},
  {label = 'in a sandbox with only debug.traceback',
   options = {sandbox = true, debug_functions = {'traceback'}}},
  {label = 'in a sandbox with only debug.getinfo',
   options = {sandbox = true, debug_functions = {'getinfo'}}},
  {label = 'where a missing global is an empty table',
   options = {autovivify = true}},
}

describe('llx.compat under a locked global table', function()
  it('should answer the luajit flag the plain global table answers',
      function()
    expect(compat.luajit).to.be_equal_to(RUNNING_LUAJIT)
  end)

  for _, world in ipairs(WORLDS) do
    describe(world.label, function()
      it("should load the running interpreter's layer", function()
        local world_compat = require_in_world(world.options, 'llx.compat')
        expect(world_compat.layer).to.be_equal_to(compat.layer)
        expect(world_compat.luajit).to.be_equal_to(RUNNING_LUAJIT)
      end)

      it('should load all of llx', function()
        local loaded = require_in_world(world.options, 'llx')
        expect(loaded.class).to_not.be_nil()
      end)

      it('should raise exceptions with whatever traceback there is',
          function()
        local loaded = require_in_world(world.options, 'llx')
        local err = loaded.exceptions.ValueException('reason')
        expect(type(err.traceback)).to.be_equal_to('string')
        expect(err:message()).to.be_equal_to('ValueException: reason')
      end)

      it('should honour __pairs', function()
        local world_compat = require_in_world(world.options, 'llx.compat')
        local object = setmetatable({}, {
          __pairs = function()
            return next, {answer = 42}, nil
          end,
        })
        local seen = {}
        for key, value in world_compat.pairs(object) do
          seen[key] = value
        end
        expect(seen.answer).to.be_equal_to(42)
      end)
    end)
  end

  it('should count parameters with the debug library', function()
    local world_compat = require_in_world({}, 'llx.compat')
    local count, variadic =
        world_compat.function_parameters(function(a, b, ...) end)
    expect(count).to.be_equal_to(2)
    expect(variadic).to.be_true()
  end)

  it('should not hand out the debug library', function()
    local world_compat = require_in_world({}, 'llx.compat')
    local withheld = {
      [debug] = true, [debug.sethook] = true, [debug.setupvalue] = true,
      [debug.getregistry] = true, [debug.setmetatable] = true,
    }
    for _, value in pairs(world_compat) do
      expect(withheld[value]).to.be_nil()
    end
  end)

  it('should leave the loaders out where the world has none', function()
    local world_compat = require_in_world({sandbox = true}, 'llx.compat')
    expect(world_compat.load).to.be_nil()
    expect(world_compat.loadfile).to.be_nil()
  end)

  it('should name the missing loader', function()
    local loaded, world = require_in_world({sandbox = true}, 'llx')
    local ok, err = pcall(loaded.tovalue, '1')
    expect(ok).to.be_false()
    expect(err).to.contain('tovalue: needs load')
    ok, err = pcall(world.require('llx.types.matchers').parse, 'Integer')
    expect(ok).to.be_false()
    expect(err).to.contain('matchers.parse: needs load')
  end)

  it('should load strings where only load is left', function()
    local world_compat =
        require_in_world({sandbox = true, keep = {'load'}}, 'llx.compat')
    expect(world_compat.load('return x', '=x', 't', {x = 7})())
      .to.be_equal_to(7)
    local chunk, err = world_compat.load('return +')
    expect(chunk).to.be_nil()
    expect(type(err)).to.be_equal_to('string')
  end)
end)

describe('llx without the debug library', function()
  local loaded, world = require_in_world({sandbox = true}, 'llx')

  it('should accept a value with a protected metatable', function()
    local locked = setmetatable({}, {__metatable = 'locked'})
    expect(loaded.is_callable(world.globals)).to.be_false()
    expect(loaded.repr(world.globals)).to.be_equal_to('{}')
    expect(loaded.is_callable(locked)).to.be_false()
    -- Refused as any table is, not for its metatable.
    expect(select(2, pcall(loaded.tointeger, locked)))
      .to.be_equal_to(select(2, pcall(loaded.tointeger, {})))
    for _, name in ipairs{'repr', 'tostringf', 'clone'} do
      expect((pcall(loaded[name], locked))).to.be_true()
    end
    expect((pcall(loaded.hash.hash, locked))).to.be_true()
    expect((pcall(loaded.Table.deepcopy, {locked}))).to.be_true()
    expect(world.require('llx.contextlib').with(locked, function()
      return 'result'
    end)).to.be_equal_to('result')
  end)

  it('should read the metamethods of llx classes', function()
    local Point = loaded.class 'Point' {
      __init = function(self, x) self.x = x end,
      __repr = function(self) return 'Point!' .. self.x end,
      __hash = function(self, result) return result + self.x end,
      get = function(self) return self.x end,
    }
    local Point3 = loaded.class 'Point3' : extends(Point) {}
    expect(loaded.is_callable(Point)).to.be_true()
    expect(loaded.repr(Point(3))).to.be_equal_to('Point!3')
    -- __hash leaves `label` out, which hashing the fields would not.
    local labelled = Point(3)
    labelled.label = 'label'
    expect(loaded.hash.hash(labelled))
      .to.be_equal_to(loaded.hash.hash(Point(3)))
    expect(loaded.isinstance(Point3(3), Point)).to.be_true()
    expect(loaded.isinstance(Point(3), Point3)).to.be_false()
    expect(loaded.clone(Point3(3)):get()).to.be_equal_to(3)
    expect(loaded.Table.deepcopy(Point(3)):get()).to.be_equal_to(3)
  end)

  it('should clone collections with their methods', function()
    local list = loaded.List{1, 2}
    local copy = loaded.clone(list)
    copy:insert(3)
    expect(#copy).to.be_equal_to(3)
    expect(#list).to.be_equal_to(2)
  end)

  it('should not keep a class alive', function()
    local weak = setmetatable({}, {__mode = 'k'})
    do
      weak[loaded.class 'Temporary' {}] = true
    end
    collectgarbage()
    collectgarbage()
    expect(next(weak)).to.be_nil()
  end)
end)


describe('compat.format', function()
  it('should keep what follows a zero byte', function()
    expect(compat.format('%s|%d|%%|%5.1f|%s', 'a\0b', 3, 1.25, nil))
      .to.be_equal_to('a\0b|3|%|  1.2|nil')
    expect((pcall(compat.format, '%s%s', 'a\0b'))).to.be_false()
  end)
end)

describe('compat.equals on cdata', function()
  it('should compare 64-bit integers by value', function()
    local box = compat.load('return ... + 0LL')
    expect(compat.equals(box(1), box(1))).to.be_true()
    expect(compat.equals(box(1), 1)).to.be_true()
    expect(compat.equals(box(1), box(2))).to.be_false()
    expect(llx.Tuple{box(1)} == llx.Tuple{box(1)}).to.be_true()
  end, not compat.luajit)
end)

if llx.main_file() then
  os.exit(unit.run_unit_tests() == 0 and 0 or 1)
end
