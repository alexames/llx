# llx — Lua Extension Library

[![CI](https://github.com/alexames/llx/actions/workflows/ci.yml/badge.svg)](https://github.com/alexames/llx/actions/workflows/ci.yml)
[![Docs](https://github.com/alexames/llx/actions/workflows/docs.yml/badge.svg)](https://github.com/alexames/llx/actions/workflows/docs.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Lua](https://img.shields.io/badge/Lua-5.1%20%7C%205.2%20%7C%205.3%20%7C%205.4%20%7C%205.5%20%7C%20LuaJIT-blue.svg)](https://www.lua.org/)

A comprehensive utility library for Lua 5.1 through 5.5 and LuaJIT.
Brings object-oriented
programming, functional programming, runtime type checking, schema
validation, structured exceptions, sum types, ergonomic collections,
path manipulation, pretty-printing, context managers, unit testing,
and a bytecode reader to Lua development.

Zero external runtime dependencies. Just Lua.

## Installation

Via LuaRocks using the custom server:

```sh
luarocks install llx --server=https://alexames.github.io/luarocks-repository
```

Or install from a clone of the repository:

```sh
git clone https://github.com/alexames/llx.git
cd llx
luarocks make --local llx-scm-1.rockspec
```

On LuaJIT, use `llx-luajit-scm-1.rockspec` instead.

## Quick start

```lua
local llx = require 'llx'

-- Classes with inheritance, properties, and conversions
local Animal = llx.class 'Animal' {
  __init = function(self, name) self.name = name end,
  speak = function(self) return self.name .. ' makes a sound' end,
}

local Dog = llx.class 'Dog' : extends(Animal) {
  speak = function(self) return self.name .. ' says woof' end,
}

-- Collections that hash and compare by value
local seen = llx.Set{}
seen:insert(Dog('Rex'))

-- Sum types instead of nil-or-throw
local function parse_age(s)
  local n = tonumber(s)
  if n == nil then return llx.Err('not a number') end
  return llx.Ok(n)
end

-- Schema validation
local PersonSchema = llx.Schema {
  type = llx.Table,
  properties = {
    name = llx.Schema{type = llx.String, min_length = 1},
    age = llx.Schema{type = llx.Integer, minimum = 0},
  },
  required = {'name', 'age'},
}
llx.matches_schema(PersonSchema, {name = 'Alice', age = 30})
```

## Capabilities

### Classes

`class 'Name' { ... }` defines a class with optional inheritance,
properties, metamethods, and auto-generated conversion functions.

```lua
local decorated = llx.decorator.decorated
local property = llx.property.property

local Rectangle = llx.class 'Rectangle' {
  __init = function(self, w, h)
    self._w, self._h = w, h
  end,
  [decorated('width', property)] = {
    get = function(self) return self._w end,
    set = function(self, v) self._w = v end,
  },
  [decorated('area', property)] = {
    get = function(self) return self._w * self._h end,  -- read-only
  },
}

local r = Rectangle(10, 5)
print(r.area)     --> 50
r.width = 7
print(r.area)     --> 35
```

Metamethods, multiple inheritance, named-superclass references
(`self.Base.__init(self, ...)`), and per-class `to_Name(value)`
conversion functions are all supported.

### Collections

Value-comparing, value-hashing collections in a unified style.

| Type           | Use case                                             |
|----------------|------------------------------------------------------|
| `List`         | Sequence with map/filter/reduce/slice methods        |
| `Set`          | Unordered unique values; `|`, `&`, `-`, `~` operators|
| `Tuple`        | Immutable, lexicographically-ordered, hashable       |
| `Counter`      | Frequency map with `+` / `-` arithmetic              |
| `Deque`        | O(1) push/pop on both ends                           |
| `OrderedDict`  | Map that preserves insertion order through deletes   |
| `DefaultDict`  | Factory-backed lookups (`groups:get('x'):insert(v)`) |
| `Heap`         | Binary heap / priority queue with custom comparator  |
| `HashTable`    | Map keyed by value-equality, hashes any `__hash`-able|
| `namedtuple`   | Positional immutable record (Python-like)            |
| `dataclass`    | Named-field record with defaults, mutable or frozen  |

```lua
local Point = llx.namedtuple('Point', {'x', 'y'})
local Config = llx.dataclass('Config', {
  {name = 'host', type = llx.String},
  {name = 'port', type = llx.Integer, default = 80},
}, {immutable = true})

local counter = llx.Counter{'a', 'b', 'a', 'c', 'a'}
print(counter:most_common(2)[1][1])  --> 'a'

local heap = llx.Heap{5, 1, 4, 2, 3}
heap:pop()  --> 1 (min-heap)
```

### Sum types: Result and Option

Non-exceptional error handling without `pcall`-and-branch.

```lua
local function divide(a, b)
  if b == 0 then return llx.Err('division by zero') end
  return llx.Ok(a / b)
end

local result = divide(10, 2)
  :map(function(x) return x + 1 end)
  :and_then(function(x) return divide(x, 3) end)
  :unwrap_or(-1)

-- Option for absence rather than failure
local user = llx.Option.from_nilable(find_user(id))
local name = user:map(function(u) return u.name end):unwrap_or('(unknown)')

-- Convert pcall results to Result
local parsed = llx.Result.try(json_decode, raw_string)
```

### Functional programming + chainable Seq

Iterator-based utilities inspired by Python's `itertools` and
`functools`. Plus a `Seq` class for top-to-bottom method chaining.

```lua
local f = llx.functional

-- itertools-style: lazy by default
for _, n in f.range(1, 100) do ... end
for _, batch in f.batched(f.range(1, 100), 10) do ... end

-- Reductions
local total = f.sum(f.range(1, 101))
local groups = f.group_by(llx.List{1,2,3,4,5}, function(v) return v % 2 end)

-- Combinators
local add5 = f.partial(function(a, b) return a + b end, 5)
local pipeline = f.pipe(double, add5, tostring)

-- Seq for chainable pipelines
local result = llx.Seq({1, 2, 3, 4, 5})
  :map(function(x) return x * x end)
  :filter(function(x) return x > 4 end)
  :collect()
-- List{9, 16, 25}
```

### Runtime type checking and schema validation

Type checkers, isinstance, and schemas with constraints, default
values, nested validation, and structural types.

```lua
-- Built-in type singletons
llx.isinstance(42, llx.Integer)      --> true
llx.isinstance(3.14, llx.Float)      --> true
llx.isinstance({}, llx.Table)        --> true

-- Composite matchers
local matchers = require 'llx.types.matchers'
local NumberOrString = matchers.Union{llx.Number, llx.String}
local OptionalName = matchers.Optional(llx.String)
local NameAges = matchers.Dict(llx.String, llx.Integer)
local UserShape = matchers.Protocol{
  name = llx.String,
  age = llx.Integer,
}

-- Exact values, homogeneous containers, fixed-shape tuples.
local Direction = matchers.Literal{'north', 'south', 'east', 'west'}
llx.isinstance('north', Direction)         --> true
llx.isinstance('up', Direction)            --> false

local Ints = matchers.ListOf(llx.Integer)  -- List or list-shaped table
local Tags = matchers.SetOf(llx.String)    -- llx.Set instances only
llx.isinstance({1, 2, 3}, Ints)            --> true
llx.isinstance(llx.Set{'a', 'b'}, Tags)    --> true

-- The Tuple *matcher* types fixed positional shapes (plain array
-- tables and llx.Tuple values alike). It shares its name with the
-- llx.Tuple value class, which owns the top-level name, so the
-- matcher is only reachable via llx.types.matchers.
local Pair = matchers.Tuple{llx.String, llx.Integer}
llx.isinstance({'age', 30}, Pair)          --> true

-- Variadic tails: Rest(T) is a checked homogeneous tail (the analog
-- of tuple[T, ...]); a bare trailing '...' is an unchecked tail.
local Row = matchers.Tuple{llx.String, matchers.Rest(llx.Number)}
llx.isinstance({'temps', 20.5, 21.0}, Row) --> true

-- Never is the bottom type: it matches nothing (Any matches all).
llx.isinstance(42, matchers.Never)         --> false

-- Optional fields: absent and nil are indistinguishable in Lua, so
-- Optional(T) is the optional-field mechanism (Python's NotRequired[T]
-- collapses to Optional here). The shape below accepts values with or
-- without an email field.
local Contact = matchers.Protocol{
  name = llx.String,
  email = matchers.Optional(llx.String),
}

-- Closed shapes: __exact = true rejects keys not named in the shape
-- (TypedDict-style; catches typo'd or extra fields). Only raw keys
-- count; metatable-provided fields are ignored. The default Protocol
-- stays open/structural.
local Point = matchers.Protocol{
  x = llx.Number,
  y = llx.Number,
  __exact = true,
}

-- Branded types: NewType makes semantically distinct types over the
-- same representation (the runtime analog of Python's NewType). The
-- constructor validates against the base type and brands the value;
-- the result matches its own brand but not a sibling's, while
-- is_subtype(UserId, llx.Integer) still holds. Wrappers forward
-- operators (arithmetic, comparison, concat, len, call, tostring)
-- to the underlying value; unwrap explicitly with :get().
local UserId = matchers.NewType('UserId', llx.Integer)
local OrderId = matchers.NewType('OrderId', llx.Integer)
local id = UserId(42)
llx.isinstance(id, UserId)   --> true
llx.isinstance(id, OrderId)  --> false
llx.isinstance(42, UserId)   --> false (raw values are unbranded)
print(id + 1)                --> 43
id:get()                     --> 42

-- Class objects: ClassOf(C) matches a class itself (the runtime
-- analog of mypy's type[C]) -- C or any transitive subclass -- and
-- never an instance. ClassOf() with no argument matches any class,
-- mirroring Python's bare type. Useful for typing factory/registry
-- APIs that take a class parameter. String names are rejected; pass
-- the class object itself.
local Animal = llx.class 'Animal' {}
local Dog = llx.class 'Dog' : extends(Animal) {}
local OfAnimal = matchers.ClassOf(Animal)
llx.isinstance(Dog, OfAnimal)      --> true
llx.isinstance(Dog(), OfAnimal)    --> false (instance, not class)
llx.isinstance(Dog, matchers.ClassOf())  --> true (any class)

-- Recursive and forward references: Lazy(thunk) defers a type
-- reference until the first check (the runtime analog of mypy's
-- recursive type aliases). The thunk runs once, on first use, and
-- the resolved matcher is cached. Declare the local first, then
-- assign, so the thunk captures the right variable.
local Json
Json = matchers.Union{
  llx.String, llx.Number, llx.Boolean, llx.Nil,
  matchers.ListOf(matchers.Lazy(function() return Json end)),
  matchers.Dict(llx.String, matchers.Lazy(function() return Json end)),
}
llx.isinstance({name = 'llx', tags = {'lua', 'types'}}, Json) --> true
-- A Lazy that resolves (directly or through a chain of Lazy
-- matchers) back to itself raises a clear error instead of
-- overflowing the stack. is_subtype sees through Lazy by forcing
-- it, and raises a clear "cyclic type comparison" error when a
-- comparison depends on itself (a type containing itself as a
-- direct member, e.g. a Lazy union containing only itself);
-- isinstance raises the matching "cyclic type check" error when a
-- degenerate union re-checks the same value against itself.
-- resolve_lazy(matcher) forces one explicitly.

-- Checked casts: cast returns the value unchanged or raises
-- TypeError; try_cast returns Ok(value) / Err(TypeError) instead.
local count = llx.cast(42, llx.Integer)    --> 42
local res = llx.try_cast('x', llx.Integer)
res:is_err()                               --> true

-- Type-level relations: is_subtype(A, B) asks whether a value of
-- type A can be used where B is expected. Any is the top type and
-- Never the bottom type; parameterized matchers compare
-- structurally -- Tuple, ListOf, and SetOf element-wise covariantly
-- (Tuple with fixed/variadic arity rules), Dict with covariant
-- values but invariant keys (a key is both read back by iteration
-- and taken by lookups, so neither widening direction is sound),
-- unions member-wise, and two Callables by the signature variance
-- rules (parameters contravariant, returns covariant). Two Schemas
-- compare as containment of the value sets they accept -- their types
-- relate recursively, then every constraint the supertype imposes must
-- be met at least as strictly (bounds nest, `properties` recurse with
-- width subtyping), and against a bare type a schema erases. Distinct
-- classes sharing a name stay distinct, through containers too
-- (classes compare by identity plus hierarchy); matchers without a
-- structural rule (Iterator, Protocol, NewType, ...) still compare
-- equal by name when constructed separately.
llx.is_subtype(llx.Integer, llx.Number)    --> true
llx.is_subtype(llx.Integer, NumberOrString) --> true
llx.is_subtype(llx.Number, llx.Integer)    --> false
llx.is_subtype(matchers.Never, llx.String) --> true
llx.is_subtype(matchers.Tuple{llx.Integer, llx.Integer},
               matchers.Tuple{llx.Integer, matchers.Rest(llx.Integer)})
                                           --> true
llx.is_subtype(matchers.ListOf(llx.Integer),
               matchers.ListOf(llx.Number))--> true
llx.is_subtype(matchers.Dict(llx.Integer, llx.String),
               matchers.Dict(llx.Number, llx.String))
                                           --> false (keys invariant)

-- Schema with constraints
local Schema = llx.Schema
local AgeSchema = Schema{
  type = llx.Integer,
  minimum = 0,
  maximum = 150,
}
local NameSchema = Schema{
  type = llx.String,
  min_length = 1,
  max_length = 100,
  pattern = '^%a',  -- starts with a letter
}
local StatusSchema = Schema{
  type = llx.String,
  one_of = {'active', 'pending', 'closed'},
}

-- Per-type constraints (already implemented for Number / String / Table)
-- plus generic one_of and predicate.
local EvenInt = Schema{
  type = llx.Integer,
  predicate = function(n) return n % 2 == 0 end,
}
```

### Typed functions, overloads, and typed iterators

Opt-in runtime enforcement of function signatures, with a
variance-aware `Callable` matcher, generics via `TypeVar`, overload
dispatch, and typed iterators/generators. `llx.signature` and
`llx.typed_iterators` are named submodules on the root.
[examples/09_typed_functions.lua](examples/09_typed_functions.lua) is
a runnable tour of signatures, `Callable`, and the variance rules.

```lua
local matchers = require 'llx.types.matchers'
local Signature = llx.signature.Signature
local Overload = llx.signature.Overload
local decorated = llx.decorator.decorated

-- Signature declares argument and return types on a method via the
-- `decorated('name', Signature{...})` key. Types *and* arity are
-- enforced: wrong types, extra arguments, and extra return values
-- all raise. Methods receive self, so the receiving class is
-- declared first (by name, as a string).
local Greeter = llx.class 'Greeter' {
  [decorated('greet', Signature{params={'Greeter', llx.String, llx.Integer},
                       returns={llx.String}})] =
  function(self, name, times)
    return string.rep('hi ' .. name .. '! ', times)
  end,
}
Greeter():greet('ada', 2)         --> hi ada! hi ada!
-- Greeter():greet('ada', 'two') --> raises: Integer expected
-- A trailing '...' in params or returns makes the signature
-- variadic: the fixed prefix is checked, the tail is unchecked.

-- Outside a class, bind a signature with the .. operator.
local halve = Signature{params={llx.Number}, returns={llx.Number}}
    .. function(n) return n / 2 end
halve(9)                          --> 4.5

-- Callable is the *type* of functions, the runtime analog of
-- Callable[[A, B], R]. Signature-wrapped functions match by their
-- declared types under the variance rules (parameters
-- contravariant, returns covariant); raw functions fall back to a
-- lenient arity check ({strict = true} for exact arity).
local NumToNum = matchers.Callable({llx.Number}, {llx.Number})
llx.isinstance(halve, NumToNum)   --> true

-- Callable(AnyParams, {R}) is the analog of Callable[..., R]: the
-- parameters are not checked at all (every raw function and every
-- declared parameter list is accepted); only returns are compared.
-- This is distinct from Callable({'...'}, {R}), which requires the
-- function to itself be variadic.
local ReturnsNum = matchers.Callable(matchers.AnyParams, {llx.Number})
llx.isinstance(halve, ReturnsNum) --> true

-- signature_compatible is the underlying variance relation: a
-- handler accepting more and returning something more specific is
-- usable where a narrower one is expected.
llx.signature_compatible(
  {params = {llx.Number}, returns = {llx.Integer}},
  {params = {llx.Integer}, returns = {llx.Number}})  --> true

-- TypeVar: generic type variables with per-call binding. Every
-- position naming T within one checked call must be consistent.
-- Positional occurrences bind to the first witness's type; inside
-- unordered containers (Dict, SetOf, including anything nested in
-- them) the variable binds the join of the witnesses' types
-- (Integer and Float join at Number, subclass mixes at their common
-- base), independent of iteration order, and Union members that
-- reject a value roll their bindings back.
local T = matchers.TypeVar('T')
local first = Signature{params={matchers.ListOf(T)}, returns={T}}
    .. function(xs) return xs[1] end
first({1, 2, 3})                  --> 1 (T bound to Integer)

-- Generic signatures also participate in the type-level relation:
-- signature_compatible (and therefore Callable) unifies the
-- candidate side's TypeVars against their concrete counterparts --
-- the first occurrence instantiates the variable, later occurrences
-- are checked against the instantiation with their position's own
-- variance, and a declared bound is respected. Only the candidate
-- side unifies: a concrete signature is never compatible with a
-- generic super (its variable promises *every* binding).
llx.isinstance(first,
    matchers.Callable({matchers.ListOf(llx.Integer)},
                      {llx.Integer}))                    --> true
llx.signature_compatible(
  {params = {T, T}, returns = {}},
  {params = {llx.Number, llx.Integer}, returns = {}})    --> true
llx.signature_compatible(
  {params = {llx.Integer}, returns = {llx.Integer}},
  {params = {T}, returns = {T}})                         --> false

-- ParamSpec: a parameter-list variable (the analog of Python's
-- typing.ParamSpec), standing *in place of* a whole parameter list
-- like AnyParams but capturing it instead of erasing it. It types
-- forwarding wrappers (decorators, tracing/memoization combinators)
-- that preserve a wrapped function's parameters. The canonical
-- decorator shape unifies P (and T) against a concrete callable:
-- signature_compatible captures P from the first (contravariant)
-- occurrence and substitutes it at the second (covariant) one. Only
-- the candidate side's P unifies; a super-side P stays universal.
-- ParamSpec is type-level-only in this release: it carries
-- information for is_subtype/Callable but has no call-time meaning,
-- so a Signature rejects it. (Concatenate-style leading fixed
-- parameters and P.args/P.kwargs projection are not yet supported.)
local P = matchers.ParamSpec('P')
local decorator =
  matchers.Callable({matchers.Callable(P, {T})},
                    {matchers.Callable(P, {T})})
llx.is_subtype(decorator,
    matchers.Callable(
      {matchers.Callable({llx.Integer}, {llx.String})},
      {matchers.Callable({llx.Integer}, {llx.String})})) --> true

-- TypeVarTuple / Unpack: a variadic type variable (the analog of
-- Python's typing.TypeVarTuple). Where a TypeVar binds one type, a
-- TypeVarTuple binds a *sequence*, spliced into a list through
-- Unpack(Ts), so a Tuple or signature generic over arity can be
-- declared. At the value level a spliced Tuple checks its fixed prefix
-- and suffix and leaves the middle run free.
local Ts = matchers.TypeVarTuple('Ts')
llx.isinstance({'a', 1, 2}, matchers.Tuple{llx.String, matchers.Unpack(Ts)})
                                                             --> true
-- At the type level a candidate-side Unpack captures its counterpart's
-- spanned sub-sequence and substitutes it at later occurrences, so a
-- params/returns pair correlates through Ts. Only the candidate side
-- unifies; a super-side Unpack stays universal (an empty span binds Ts
-- to the empty sequence). TypeVarTuple is type-level-only in this
-- release: like ParamSpec it carries information for
-- is_subtype/Callable but has no call-time meaning, so a Signature
-- rejects an Unpack. (At most one Unpack per list; it cannot combine
-- with a trailing VARARG/Rest tail, and capturing from a variadic
-- counterpart is refused. Length arithmetic, multiple Unpacks, and
-- Unpack inside Dict/SetOf are not yet supported.)
llx.signature_compatible(
  {params = {matchers.Unpack(Ts)},
   returns = {matchers.Tuple{matchers.Unpack(Ts)}}},
  {params = {llx.Integer, llx.String},
   returns = {matchers.Tuple{llx.Integer, llx.String}}})    --> true

-- Overload: several signatures on one callable value, dispatched
-- first-match-wins (declare the most specific first). When no
-- candidate accepts a call, OverloadResolutionException lists every
-- candidate with its rejection reason.
local describe = Overload{
  Signature{params={llx.Integer}, returns={llx.String}}
      .. function(n) return 'int ' .. n end,
  Signature{params={llx.String}, returns={llx.String}}
      .. function(s) return 'str ' .. s end,
}
describe(42)                      --> int 42
describe('x')                     --> str x

-- Typed iterators: Iterator/Generator are the matchers; the
-- Yields/Generates wrappers in llx.typed_iterators opt in to
-- per-step checking of yields, sends, and returns.
local i = 0
local count3 = llx.typed_iterators.Yields{llx.Integer} .. function()
  i = i + 1
  if i <= 3 then return i end
end
for v in count3 do print(v) end   --> 1  2  3
llx.isinstance(count3, matchers.Iterator(llx.Integer))  --> true

-- Raw functions match Iterator structurally (they carry no per-step
-- type information). A trailing {strict = true} disables that weak
-- fallback: only wrapped iterators and typed generators with
-- declared yields match.
local StrictInts = matchers.Iterator(llx.Integer, {strict = true})
llx.isinstance(count3, StrictInts)                --> true
llx.isinstance(function() end, StrictInts)        --> false

-- Generates{yields=, accepts=, returns=} is the typed sibling of
-- coroutine.wrap: yields out, explicit sends in, and final returns
-- are all checked at the boundary.
local gen = llx.typed_iterators.Generates{yields = {llx.Integer}}
    .. function(n)
  for j = 1, n do coroutine.yield(j) end
end
for v in gen(2) do print(v) end   --> 1  2

-- Generator{...} matches bare coroutine threads structurally (a raw
-- thread carries no contract). strict = true inside the contract
-- disables that weak fallback: only Generates-wrapped generators
-- with a declared contract match, per the usual variance rules.
local StrictGen = matchers.Generator{yields = {llx.Integer},
                                     strict = true}
llx.isinstance(gen(2), StrictGen)                    --> true
llx.isinstance(coroutine.create(print), StrictGen)   --> false
```

### Structured exceptions

A real exception hierarchy with inheritance and a `try / catch`
flow-control DSL. Exceptions carry a captured traceback at construction
time; `:message()` returns the short form, `tostring()` the full one.

```lua
local exceptions = llx.exceptions

local try, catch = llx.flow_control.try, llx.flow_control.catch
local finally = llx.flow_control.finally

try {
  function()
    if input == nil then
      error(exceptions.ValueException('input required'))
    end
  end;
  catch(exceptions.ValueException, function(e)
    log(e:message())  -- short form: "ValueException: input required"
  end);
  catch(exceptions.Exception, function(e)
    log(tostring(e))  -- full form: includes traceback
  end);
  finally(function()
    input_file:close()  -- runs last, however the block ends
  end);
}
```

`try` returns what the body returns or, when an error is caught, what the
matching handler returns.

A catch clause takes an exception class, a type matcher (e.g.
`Union{A, B}`), or a class-name string -- `catch('ValueException',
handler)` matches the named class or any subclass (string type names
elsewhere in the library, such as `Signature` params, match the exact
class name only). Anything else is rejected at the `catch()` call
site.

Built-in classes: `Exception`, `AttributeError`, `ExceptionGroup`,
`IndexError`, `InvalidArgumentException`, `InvalidArgumentTypeException`,
`NotImplementedException`, `RuntimeError`, `SchemaException` (+
field-mismatch, constraint-failure, missing-field variants),
`TypeError`, `ValueException`. Define your own by extending `Exception`.

### Path manipulation

POSIX-style path manipulation plus minimal filesystem helpers using
only Lua's stdlib (no `lfs` dependency).

```lua
local Path = llx.path.Path

local p = Path('/etc/config.json')
p:parent():name()              --> 'etc'
p:stem()                       --> 'config'
p:suffix()                     --> '.json'
p:with_suffix('.yaml')         --> Path('/etc/config.yaml')

-- /-operator for joining
local config_path = Path('/etc') / 'app' / 'settings.json'

-- Filesystem helpers (stdlib only)
if p:exists() then
  local content = p:read_text()
  Path('/tmp/copy.json'):write_text(content)
end
```

Free functions for one-liners: `path.join`, `path.split`,
`path.dirname`, `path.basename`, `path.splitext`, `path.normalize`,
`path.is_absolute`. Directory listing and stat (file vs dir, mtime,
permissions) need a filesystem library — see *Companion libraries*.

### Pretty-printing

```lua
print(llx.pretty.format({
  name = 'Alice',
  hobbies = {'reading', 'hiking'},
  addresses = {
    {city = 'NYC', zip = '10001'},
    {city = 'LA', zip = '90001'},
  },
}))
--> {
-->   addresses = {
-->     {city = "NYC", zip = "10001"},
-->     {city = "LA", zip = "90001"}
-->   },
-->   hobbies = {"reading", "hiking"},
-->   name = "Alice"
--> }
```

Cycle detection, deterministic key ordering, width-aware breaking
that accounts for key prefixes, and `__tostring` honor for classes.

### Context managers

```lua
local with = llx.contextlib.with

with(io.open('config.json', 'r'), function(file)
  return file:read('*a')
end)  -- file is closed whether the body returns or raises

-- Adapt :close-style values for use as Lua 5.4 <close>
local closing = llx.contextlib.closing
do
  local stream <close> = closing(some_stream)
  -- automatically cleaned up on scope exit
end
```

### Enums and Flag enums

```lua
local Color = llx.enum 'Color' {
  [1] = 'Red', [2] = 'Green', [3] = 'Blue',
}
print(Color.Red)         --> Color.Red
print(Color[1])          --> Color.Red

local Permission = require 'llx.enum'.Flag 'Permission' {
  Read = 1, Write = 2, Execute = 4,
}
local rw = Permission.Read | Permission.Write
rw:has(Permission.Read)        --> true
rw:has(Permission.Execute)     --> false
tostring(rw)                   --> 'Permission.Read|Write'
```

### Math, statistics, operators, bisect

```lua
local mathx = llx.mathx
mathx.clamp(15, 0, 10)                  --> 10
mathx.lerp(0, 100, 0.5)                 --> 50
mathx.mean({1, 2, 3, 4, 5})             --> 3
mathx.median({3, 1, 4, 1, 5, 9, 2, 6})  --> 3.5
mathx.variance({2, 4, 4, 4, 5, 5, 7, 9})
mathx.quantile({1, 2, 3, 4, 5}, 0.9)
mathx.gcd(12, 8)                        --> 4

-- Operators as first-class functions
local ops = llx.operators
local getter = ops.itemgetter('name')
local depth = ops.attrgetter('config.debug.level')

-- Binary search
local bisect = llx.bisect
local i = bisect.bisect_left({1, 3, 5, 7}, 4)   --> 3
bisect.insort_right(sorted_list, value)
```

### Unit testing

BDD-style framework with `describe`/`it`/`expect`, mocks and spies.

```lua
local unit = require 'llx.unit'
_ENV = unit.create_test_env(_ENV)

describe('parser', function()
  local p
  before_each(function() p = Parser() end)

  it('parses an integer', function()
    expect(p:parse('42')).to.be_equal_to(42)
  end)

  it('raises on garbage', function()
    expect(function() p:parse('xyz') end).to.throw()
  end)

  it('uses a mock for the logger', function()
    local log = Mock()
    p:set_logger(log)
    p:parse('1')
    expect(log:mock_get_call_count()).to.be_equal_to(1)
  end)
end)

if llx.main_file() then
  os.exit(unit.run_unit_tests() == 0 and 0 or 1)
end
```

### Strict mode

Catches accidental global variable creation at test time. Used
throughout llx itself.

```lua
local strict = require 'llx.strict'
local lock <close> = strict.lock_global_table()
-- typos in global names now error at use time
```

A host that already governs global writes -- `_G`'s metatable has a
`__newindex`, or is protected with `__metatable` -- keeps its own rule:
`lock_global_table` leaves it in place and its lock does nothing.

### Bytecode reader

Low-level inspection of compiled Lua bytecode for Lua 5.3, 5.4 and
5.5. Useful for tooling, decompilation, instrumentation.

```lua
local bc = require 'llx.bytecode'
local chunk = string.dump(my_function)
local proto, meta = bc.read_bytes(chunk)  -- the running version's format
-- inspect proto.code, proto.k (constants), proto.p (nested prototypes), ...
-- bc.lua53, bc.lua54 and bc.lua55 each read one specific format.
```

### Module environment isolation

Every llx module uses `environment.create_module_environment()` to
isolate its top-level definitions from the global namespace. Available
to consumers too if you want strict module hygiene.

```lua
local _ENV, _M = require 'llx.environment'.create_module_environment()

-- Anything assigned without `local` ends up in _M, not in _G.
my_function = function() end
my_value = 42

return _M
```

### Operational utilities

| Module                 | Description                                          |
|------------------------|------------------------------------------------------|
| `llx.repr`             | Single-line, Lua-valid string representations        |
| `llx.pretty`           | Multi-line pretty-printer with cycle detection       |
| `llx.tostringf`        | Composable string formatting via `__tostringf`       |
| `llx.tointeger`        | Safe integer coercion with overflow checks           |
| `llx.truthy`           | Type-based truthiness (0 and '' are falsey)          |
| `llx.hash` / `hash_table` | FNV-1a hashing, value-keyed lookup table          |
| `llx.string_view`      | Non-copying substring views                          |
| `llx.proxy`            | Transparent value-wrapping proxy                     |
| `llx.cache`            | Memoization decorator                                |
| `llx.decorator`        | Base class for method decorators                     |
| `llx.coroutine`        | Coroutine-wrapping decorator                         |
| `llx.method`/`signature` | Type-annotated method decorators                  |
| `llx.debug`            | Value dumping, terminal colors, stack traces         |

## API conventions

### Module access

llx uses two patterns for sub-module exposure:

- **Flattened classes** like `llx.List`, `llx.Set`, `llx.Counter`,
  `llx.Deque`, `llx.OrderedDict`, `llx.DefaultDict`, `llx.Heap`,
  `llx.HashTable`, `llx.Tuple`, `llx.Result`, `llx.Option`, `llx.Seq`,
  `llx.StringView`. These are the most-used named types.
- **Named sub-modules** like `llx.functional`, `llx.mathx`,
  `llx.bisect`, `llx.path`, `llx.pretty`, `llx.contextlib`,
  `llx.exceptions`, `llx.flow_control`, `llx.signature`,
  `llx.typed_iterators`. These hold related functions rather than a
  single class. (`llx.signature` stays a namespace rather than being
  flattened because `llx.signature.Function` would collide with the
  root-level `Function` type from `llx.types`.)

### Callback shapes

`List` methods and `llx.functional` functions both accept callbacks
but call them differently:

| Source                          | Callback receives              |
|---------------------------------|--------------------------------|
| `list:map(f)`, `list:filter(f)` | `f(value, index)`              |
| `list:reduce(f, init)`          | `f(accumulator, value, index)` |
| `functional.map(f, seq)`        | `f(value)` per single sequence |
| `functional.filter(f, seq)`     | `f(value)`                     |
| `functional.reduce(seq, f, i)`  | `f(accumulator, value)`        |
| `Seq:map(f)`, `Seq:filter(f)`   | `f(value)`                     |

Callbacks targeting `functional`/`Seq` also work with `list:map`
(Lua drops the extra index argument). The reverse is usually fine
because Lua ignores the missing index.

### Argument order in `llx.functional`

Two patterns coexist by intent:

- **Operations** (transformations) put the *function first*, sequence
  second: `map(f, seq)`, `filter(pred, seq)`, `take_while(pred, seq)`,
  `find(pred, seq)`, `flatmap(f, seq)`, `interpose(sep, seq)`.

- **Reductions and aggregations** (consumers) put the *sequence first*,
  function second: `reduce(seq, f, init)`, `accumulate(seq, f, init)`,
  `min_by(seq, key)`, `group_by(seq, key)`, `distinct(seq, key)`,
  `scan(seq, f, init)`, `index_by(seq, key)`, `chunk_by(seq, key)`,
  `take_last(seq, n)`, `drop_last(seq, n)`.

In operations, the function is the most variant argument and sequences
thread through unchanged; in reductions, the sequence is the subject
and the function describes *how* to fold over it.

### Eager vs lazy in `llx.functional`

Most `llx.functional` functions are lazy: they return an iterator
that pulls from input on demand. Some materialize the input into a
`List` before producing any output.

**Inherently eager** (semantics require the full input):
`group_by`, `distinct`, `shuffle`, `sample`, `sorted`, `combinations`,
`permutations`, `cycle`, `unzip`, `partition`, `reduce_right`,
`index_by`, `chunk_by`, `take_last`, `drop_last`.

**Eager today, may become lazy later**:
`accumulate`, `sliding_window`, `interleave`, `peekable`, `split_when`,
`unique_justseen`, `take_nth`, `scan`, `zip_with`.

Eager functions are unsafe to feed with infinite iterators (`count`,
`cycle`, `iterate`, `repeat_elem` without `times`) unless bounded by
`slice` or `take_while` first. Each eager function is marked with
`@note Eager` in its inline docstring.

### Custom types should follow regularity rules

For types you define yourself, when you implement `__eq` also
implement `__hash` so the type works as a `HashTable` key; when you
implement `__lt` derive `__le` from it (`a <= b` iff `not (b < a)`)
to keep ordering consistent. Most llx-defined types follow this
convention.

## Companion libraries

llx is intentionally focused. The areas below are covered well by
existing LuaRocks packages and llx does not duplicate them.

| Need                       | Recommended                                        |
|----------------------------|----------------------------------------------------|
| JSON encode/decode         | [`lua-cjson`](https://luarocks.org/modules/openresty/lua-cjson) (C, fast) or [`dkjson`](https://dkolf.de/dkjson-lua/) (pure Lua) |
| Filesystem ops (lfs)       | [`LuaFileSystem`](https://lunarmodules.github.io/luafilesystem/) — actively maintained, ships dir listing, stat, attributes |
| Regex / parsing            | [`LPeg`](http://www.inf.puc-rio.br/~roberto/lpeg/) + its `re` module by Roberto Ierusalimschy |
| CLI argument parsing       | [`argparse`](https://github.com/mpeterv/argparse) by mpeterv (Python-style, full-featured) |
| Logging                    | [`LuaLogging`](https://github.com/lunarmodules/lualogging) by lunarmodules (log4j-style appenders) |
| Date/time with timezones   | [`luatz`](https://github.com/daurnimator/luatz) by daurnimator |
| Simple dates               | [`LuaDate`](https://tieske.github.io/date/) by tieske |
| HTTP                       | [`lua-http`](https://github.com/daurnimator/lua-http) (modern) or `luasocket.http` (older) |
| Testing (when llx.unit isn't enough) | [`busted`](https://lunarmodules.github.io/busted/) by lunarmodules |

Install whichever ones you need alongside llx; nothing here is
required, and llx itself depends only on Lua.

## Not included (and why)

Areas deliberately out of scope. Use external libraries or write your
own:

- **Crypto hashes (SHA-256, bcrypt, Argon2).** `llx.hash` is FNV-1a
  for value-equality lookups, not cryptography. Use a dedicated
  crypto library when you need password hashing or content addressing.
- **Asynchronous I/O / Promise / async-await.** Lua's `coroutine` is
  the substrate; building a full event loop and Promise API is its
  own library. Use `cqueues` or the OpenResty ecosystem if needed.
- **OS-level threading and multiprocessing.** Lua is single-threaded.
  Coroutines cover cooperative concurrency; for parallelism use
  `lua-llthreads2` or your host language's threading.
- **Network protocols (HTTP, WebSocket, gRPC).** Use the companion
  libraries above.
- **Databases / SQL.** Use `luasql`, `lsqlite3`, or a driver for your
  database.
- **Date / time arithmetic.** Use `luatz` or `LuaDate`.
- **JSON / YAML / TOML / CSV / pickle.** Serialization is its own
  domain; use a dedicated library.
- **Regex (PCRE-style).** Lua patterns are weaker than PCRE; for
  serious parsing, use LPeg.
- **Filesystem directory listing, stat, attributes, glob.** `llx.path`
  covers manipulation and basic read/write. For directory iteration,
  file metadata, or path globbing, pair with `LuaFileSystem`.
- **CLI argument parsing.** Use `argparse` (mpeterv).
- **Logging frameworks with levels and appenders.** Use `LuaLogging`.
- **Pretty stack traces with source context, color, locals.**
  `llx.debug` covers value dumping and simple traces; for richer
  output use something dedicated.
- **C-side bindings to system libraries.** llx is pure Lua.

The general principle: llx provides primitives that don't exist or
are weak elsewhere in the Lua ecosystem (class system, value-equality
collections, sum types, schema validation, structured exceptions),
and stays out of areas already covered by mature, well-maintained
packages.

## Conventions for project structure

Test files live in `tests/` mirroring `src/`. Tests use the built-in
`llx.unit` BDD framework. New test files must be registered in
`tests/init.lua`.

Examples live in `examples/` — each is a self-contained, runnable
demonstration of one area of the library.

Benchmarks live in `benchmarks/` — run with
`lua5.4 benchmarks/run.lua` to time hot paths.

Type stubs for the sumneko / Lua Language Server live in `stubs/`.
Add to your `.luarc.json` `workspace.library` for editor completion.

## Running tests

The aggregate runner resolves `llx.*` from `src/` and `llx.tests.*`
from `tests/` relative to itself, so it runs the full suite straight
from a checkout with no installation or path setup:

```sh
lua test.lua
```

Run it with each interpreter you want to check (`lua5.1 test.lua`,
`luajit test.lua`, ...). The tests that need Lua 5.3+ syntax live in
`tests/lua53/` and load only there. Running a single test file standalone (as CI does per
file) still requires the rock to be installed and on the package
path:

```sh
luarocks make --local llx-scm-1.rockspec
eval "$(luarocks path)" && lua tests/test_core.lua
```

## Requirements

- Lua 5.1, 5.2, 5.3, 5.4 or 5.5, or LuaJIT 2.x
- No external runtime dependencies

Tested on Lua 5.1, 5.2, 5.3, 5.4 and 5.5, and on LuaJIT 2.1 built both
with and without `LUAJIT_ENABLE_LUA52COMPAT`. The `llx` rock covers every
version; `llx-luajit` is the same sources declared against LuaJIT.

### What differs between versions

llx is written once, in the Lua 5.1 syntax subset. The few operations
whose spelling differs between versions go through `llx.compat`, which
loads one layer chosen for the running interpreter (`llx.compat.lua51`,
`.luajit`, `.lua52` or `.lua53`). Code that needs to run everywhere can
use it too: `compat.unpack`, `compat.pack`, `compat.load`,
`compat.pairs`, `compat.len`, `compat.band` and the other bitwise
operations, `compat.math_type`, and so on.

What a Lua before 5.3 cannot do, llx cannot do there either:

- **The integer operators** (`//`, `&`, `|`, `~`, `<<`, `>>`) do not exist,
  so the APIs spelled with them need their named forms:

  | Lua 5.3+                  | Every version                          |
  |---------------------------|----------------------------------------|
  | `flags.A \| flags.B`      | `flags.A:union(flags.B)`               |
  | `a & b`, `a ~ b` on flags | `a:intersection(b)`, `a:symmetric_difference(b)` |
  | `set_a \| set_b`          | `set_a:union(set_b)`                   |
  | `list << n`, `str << n`   | `list:rotate_left(n)`, `str:rotate_left(n)`   |
  | `list >> n`, `str >> n`   | `list:rotate_right(n)`, `str:rotate_right(n)` |

- **No integer subtype** before 5.3: `1` and `1.0` are the same value, so
  `Integer` accepts `1.0` and `Float` rejects it.
- **Bitwise operations** (`compat.band` and friends, `llx.operators`,
  flag enums) work on unsigned 32-bit integers before 5.3 and on signed
  64-bit integers from 5.3 on.
- **Lua 5.1 and LuaJIT** compare a table with a number (`proxy < 5`)
  without consulting `__lt`/`__le`, and raise instead.
- **`__len` and `__pairs`** on tables are ignored by Lua 5.1 and by a
  LuaJIT built without `LUAJIT_ENABLE_LUA52COMPAT`: `#deque` and
  `pairs(set)` see the raw table there. `compat.len` and `compat.pairs`
  honour the metamethods on every version, and so does every llx function
  that takes a sequence (`mathx.mean(tuple)`, `List(tuple)`, ...).
- **`==` between different types**: Lua 5.1, 5.2 and LuaJIT consult `__eq`
  only when both operands share it, so `Tuple{1} == {1}` is false there and
  true from 5.3 on. `compat.equals` gives the 5.3 answer everywhere.
- **Module environments** on Lua 5.1 and LuaJIT are installed with
  `setfenv`, so `local _ENV, _M = environment.create_module_environment()`
  must be at the top level of the module's chunk, where it always is.

What a host leaves out matters too. llx loads in a sandbox without the
debug library, or with only part of it, and there:

- exceptions carry no traceback without `debug.traceback`;
- a metatable that something other than llx protected with `__metatable`
  cannot be read, so `clone`, `repr`, `hash`, `is_callable` and the like
  treat its value as having no metamethods;
- `matchers.parse` and `tovalue` raise without `load`.

Further version notes:

- The `<close>`-based helpers in `llx.contextlib` (and to-be-closed usage
  generally) require Lua 5.4+; elsewhere use `with(...)` for scoped
  cleanup.
- `llx.bytecode`'s parsers need Lua 5.3+; before 5.3 the
  version-specific readers are absent and the top-level ones raise.
- `llx.bytecode` readers are *format*-specific, not interpreter-specific:
  `llx.bytecode.lua53`, `.lua54` and `.lua55` each parse any chunk of that
  version, on whichever of the three is running, and
  `llx.bytecode.read_bytes` is the running version's.
- `llx.bytecode.lua55` reads the chunk format of the Lua 5.5.0 release. It
  recognises chunks from the 5.5 pre-releases too, but does not read all of
  the larger ones.

Every non-bytecode module works across all supported versions, within
the limits above.

## License

MIT License — see [LICENSE](LICENSE) for details.
