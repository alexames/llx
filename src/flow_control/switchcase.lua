-- Copyright 2024 Alexander Ames <Alexander.Ames@gmail.com>

local compat = require 'llx.compat'
local Table = require 'llx.types.table' . Table
local isinstance = require 'llx.isinstance' . isinstance

-- switch {
--   value;
--   case(FileNotFoundException, function(e)
--     -- Handle file not found
--   end);
--   case(Any, function(e)
--     -- Handle any other error
--   end);
-- }
default = {}
function switch(value)
  return function(cases)
    local fn = cases[value] or cases[default]
    if fn then return fn(value) end
  end
end

local index = 0
function case(value)
  index = index + 1
  return {index=index, value=value}
end

function type_switch(value)
  return function(cases)
    local sorted_cases = {}
    for k, v in compat.pairs(cases) do
      if k ~= default then table.insert(sorted_cases, k) end
    end
    Table.sort(sorted_cases, function(a, b) return a.index < b.index end)
    local _, key =
      Table.ifind_if(
        sorted_cases,
        function(i, case)
          return isinstance(value, case.value)
        end)
    local handler = cases[key or default]
    if handler then return handler(value) end
  end
end

--------------------------------------------------------------------------------

-- switch(10) {
--   [1] = function()
--     print('>> 1')
--   end,
--   [2] = function()
--     print('>>> 2')
--   end,
--   [default] = function(v)
--     print('>default', v)
--   end,
-- }

-- type_switch('fasdfj') {
--   [case(Table)] = function(v) print('String', v) end,
--   [case(Number)] = function(v) print('Number', v) end,
--   [case(Boolean)] = function(v) print('Boolean', v) end,
--   [case(Nil)] = function(v) print('Nil', v) end,
--   [case(Any)] = function(v) print(default) end,
-- }
