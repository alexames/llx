# Contributing to llx

Thanks for your interest in improving llx! This guide covers the development
setup, how to run the tests, and how to submit a change.

## Requirements

- Lua 5.1, 5.2, 5.3, 5.4 or 5.5, or LuaJIT 2.x (all supported and tested)
- [LuaRocks](https://luarocks.org/)

There are no external runtime dependencies.

## Development setup

The rockspec maps `llx.*` to files under `src/`. Installing the library into
your local rocktree is only needed for standalone per-file test runs and for
using llx from other projects; the aggregate test runner works without it.
Install from the local source with:

```sh
luarocks make --local llx-scm-1.rockspec
```

Re-run this after adding or renaming a module (and add the module to the
`build.modules` table in both `llx-scm-1.rockspec` and
`llx-luajit-scm-1.rockspec`).

## Running the tests

The aggregate runner resolves `llx.*` from `src/` and `llx.tests.*` from
`tests/` relative to itself, so it runs the full suite straight from a
checkout with no installation or path setup, always against the checkout
sources:

```sh
lua test.lua
```

On systems where `lua` points at an older interpreter, call `lua5.4`
explicitly. Running a single test file standalone (as CI does per file)
still resolves `llx.*` through the normal package path, so it needs the
rock installed and visible:

```sh
luarocks make --local llx-scm-1.rockspec
eval "$(luarocks path)" && lua tests/test_core.lua
```

The suite should report **all tests passed** with zero failures. Please run it
on as many of the supported versions as you have; CI runs it on all of them.
Library source and tests are written in the Lua 5.1 syntax subset (no `goto`,
integer operators, `<close>` or `<const>`), and whatever differs between
versions goes through `llx.compat`. Tests that need Lua 5.3+ syntax live in
`tests/lua53/`.

## Test conventions

- Test files live in `tests/`, mirroring the `src/` directory structure.
- Tests use the built-in `llx.unit` BDD framework: `describe`, `it`, `expect`.
- New test files must be registered in `tests/init.lua` via `require`.
- Assert on the specific error, not just that *something* throws — prefer
  `pcall` + a message/type assertion over a bare `.to.throw()` so a wrong-but-
  still-throwing code path can't pass silently.
- Test files are independently runnable:

  ```lua
  if llx.main_file() then
    os.exit(unit.run_unit_tests() == 0 and 0 or 1)
  end
  ```

## Code conventions

- Modules use `llx.environment.create_module_environment()` to create an
  isolated `_ENV`, exporting public symbols via the returned `_M` table.
- Define classes with `class 'Name' { ... }`; use `: extends(Base)` for
  inheritance.
- Types that define `__eq` should also define `__hash` (and ideally
  `__tostring` and `__len` where applicable) for regularity.
- Define comparison operators (`__lt`, `__le`) in terms of `<` only.
- Document every public symbol with an LDoc comment (purpose, `@param`,
  `@return`, and any errors raised).

## Submitting a pull request

1. Fork the repository and create a topic branch.
2. Make your change, adding or updating tests to cover it. A bug fix should
   come with a regression test that would have failed before the fix.
3. Ensure `lua test.lua` passes.
4. Update `CHANGELOG.md` under the `[Unreleased]` section.
5. Open a pull request describing the motivation and the change.

By contributing, you agree that your contributions are licensed under the
project's [MIT License](LICENSE).
