-- Copyright 2026 Alexander Ames <Alexander.Ames@gmail.com>

--- Path manipulation and minimal filesystem helpers.
--
-- A small Path class plus free functions, modeled after Python's
-- pathlib but pared down to what doesn't require external
-- dependencies. Path manipulation is pure string work; the
-- filesystem helpers (exists, read_text, write_text, etc.) use
-- only Lua's stdlib io library.
--
-- Directory listing, mode checks (is_dir vs is_file), file size,
-- and modification time aren't covered here because they require
-- a filesystem library like LuaFileSystem. Install that and use
-- its `lfs` directly when you need them.
--
-- Paths are written with forward slashes, which Windows accepts too. A
-- path that starts with a drive letter ('C:/dir', 'C:\\dir') or with two
-- backslashes (a UNC share) is understood on every platform, and its
-- backslashes are separators. In any other path a backslash is a
-- separator only when running on Windows, as elsewhere it can be part
-- of a name. Functions that build a path answer it with forward slashes.
-- @module llx.path

local compat = require 'llx.compat'
local class_module = require 'llx.class'
local environment = require 'llx.environment'
local isinstance = require 'llx.isinstance' . isinstance

local _ENV, _M = environment.create_module_environment()

local class = class_module.class

-- -------------------------------------------------------------------
-- Free functions: operate on plain strings.
-- -------------------------------------------------------------------

local on_windows = package.config:sub(1, 1) == '\\'

--- Writes a path's separators as forward slashes.
local function to_forward_slashes(p)
  if on_windows or p:find('^%a:') or p:find('^\\\\') then
    return (p:gsub('\\', '/'))
  end
  return p
end

--- Splits a path with forward slashes into its root and the rest. The
-- root is '/', 'C:/', 'C:' (relative to that drive's current directory),
-- '//' (a UNC share, where `p` was written with backslashes or this is
-- Windows), or ''.
local function split_root(p)
  local slashed = to_forward_slashes(p)
  local root = slashed:match('^%a:/*')
  if root then
    return #root > 2 and root:sub(1, 3) or root, slashed:sub(#root + 1)
  end
  root = slashed:match('^/*')
  if root == '//' and (on_windows or p:sub(1, 1) == '\\') then
    return '//', slashed:sub(3)
  end
  return root:sub(1, 1), slashed:sub(#root + 1)
end

--- Returns true if a path is absolute: it starts with '/', a drive
-- letter and a separator, or a UNC share.
-- @param p Path string
-- @return boolean
function is_absolute(p)
  return split_root(p):sub(-1) == '/'
end

--- Joins path components with '/'. An absolute component resets
-- the accumulated path to that component (matching Python's
-- os.path.join semantics), and so does one with a drive letter. An
-- absolute component without a drive keeps the accumulated drive.
-- @param ... Path components
-- @return Joined path string
-- @usage join('/foo', 'bar', 'baz')  -- '/foo/bar/baz'
function join(...)
  local parts = compat.pack(...)
  local result = ''
  for i = 1, parts.n do
    local part = parts[i]
    if type(part) ~= 'string' then
      error('path.join: expected string, got ' .. type(part), 2)
    end
    part = to_forward_slashes(part)
    if part:find('^%a:') then
      result = part
    elseif is_absolute(part) then
      local drive = part:sub(1, 2) ~= '//' and result:match('^%a:') or ''
      result = drive .. part
    elseif result == '' or result:sub(-1) == '/'
        or result:find('^%a:$') then
      result = result .. part
    else
      result = result .. '/' .. part
    end
  end
  return result
end

--- Splits a path into (dirname, basename). The basename is the
-- final component; the dirname is everything before it, without
-- trailing slashes (except for root which keeps '/').
-- @param p Path string
-- @return dirname, basename
-- @usage split('C:/a/b.txt')  -- 'C:/a', 'b.txt'
function split(p)
  local root, rest = split_root(p)
  local i = rest:find('/[^/]*$')
  if i == nil then return root, rest end
  local head = rest:sub(1, i - 1):gsub('/+$', '')
  return root .. head, rest:sub(i + 1)
end

--- Drops the slashes a path ends in, except those of its root, so that
-- the methods of Path('a/b/') answer as those of Path('a/b') do.
local function without_trailing_slashes(p)
  local root, rest = split_root(p)
  if rest:sub(-1) ~= '/' then return p end
  return root .. rest:gsub('/+$', '')
end

--- Finds the last dot of a file name, where its suffix starts. Dots that
-- the name begins with ('.bashrc', '..') do not start one.
-- @return The position, or nil when the name has no suffix
local function find_suffix(name)
  local dot = name:find('%.[^.]*$')
  local first = name:find('[^.]')
  if dot and first and first < dot then return dot end
  return nil
end

--- Returns the parent directory of a path.
-- @param p Path string
-- @return parent
function dirname(p)
  local d, _ = split(p)
  return d == '' and '.' or d
end

--- Returns the final component of a path.
-- @param p Path string
-- @return basename
function basename(p)
  local _, n = split(p)
  return n
end

--- Splits a path into (stem-with-dirs, suffix). Suffix is the
-- text from the last dot in the basename onwards (including the
-- dot). A leading dot (hidden file like '.bashrc') is not treated
-- as a suffix.
-- @param p Path string
-- @return stem_with_dirs, suffix
-- @usage splitext('/a/b.txt')  -- '/a/b', '.txt'
function splitext(p)
  local _, name = split(p)
  local dot_in_name = find_suffix(name)
  if dot_in_name == nil then
    return p, ''
  end
  p = to_forward_slashes(p)
  local cut = #p - #name + dot_in_name
  return p:sub(1, cut - 1), p:sub(cut)
end

--- Collapses '.' and '..' and removes redundant slashes.
-- @param p Path string
-- @return Normalized path
-- @usage normalize('/a/./b/../c')  -- '/a/c'
function normalize(p)
  if p == '' then return '.' end
  local root, rest = split_root(p)
  local abs = root:sub(-1) == '/'
  local parts = {}
  for part in rest:gmatch('[^/]+') do
    if part == '..' then
      if #parts > 0 and parts[#parts] ~= '..' then
        table.remove(parts)
      elseif not abs then
        table.insert(parts, '..')
      end
      -- '..' from absolute root stays at root
    elseif part ~= '.' then
      table.insert(parts, part)
    end
  end
  local result = root .. table.concat(parts, '/')
  return result == '' and '.' or result
end

-- Reads a whole file for the Path method `method`, raising to its caller.
local function read_file(p, mode, method)
  local f, err = io.open(p, mode)
  if not f then error(method .. ': ' .. (err or 'unknown'), 3) end
  local content
  content, err = f:read('*a')
  f:close()
  if not content then error(method .. ': ' .. (err or 'unknown'), 3) end
  return content
end

-- Writes a whole file for the Path method `method`, raising to its caller.
-- What the write left in the buffer can fail as late as the close.
local function write_file(p, mode, content, method)
  local f, err = io.open(p, mode)
  if not f then error(method .. ': ' .. (err or 'unknown'), 3) end
  local written, write_err = f:write(content)
  local closed, close_err = f:close()
  if not (written and closed) then
    error(method .. ': ' .. (write_err or close_err or 'unknown'), 3)
  end
end

-- -------------------------------------------------------------------
-- Path class: structural wrapper around a path string.
-- -------------------------------------------------------------------

Path = class 'Path' {
  __init = function(self, str)
    if type(str) == 'table' and str._str then
      -- Allow Path(other_path) as identity constructor.
      str = str._str
    end
    if type(str) ~= 'string' then
      error('Path: expected string, got ' .. type(str), 2)
    end
    rawset(self, '_str', str)
  end,

  --- The parent directory as a new Path.
  parent = function(self)
    return Path(dirname(without_trailing_slashes(self._str)))
  end,

  --- The final path component.
  name = function(self)
    return basename(without_trailing_slashes(self._str))
  end,

  --- The final component without its suffix.
  stem = function(self)
    local n = self:name()
    local dot = find_suffix(n)
    if dot == nil then return n end
    return n:sub(1, dot - 1)
  end,

  --- The suffix including the leading dot, or '' if none.
  suffix = function(self)
    local _, s = splitext(self:name())
    return s
  end,

  --- All suffixes, in order. `Path('archive.tar.gz'):suffixes()`
  -- returns {'.tar', '.gz'}.
  suffixes = function(self)
    -- Leading dots, as of a hidden file, are part of the name.
    local n = self:name():match('^%.*(.*)$')
    local list = {}
    for s in n:gmatch('(%.[^.]+)') do
      list[#list + 1] = s
    end
    return list
  end,

  --- Path components as a list. The root ('/', 'C:/'), if any, is
  -- the first element.
  parts = function(self)
    local result = {}
    local root, rest = split_root(self._str)
    if root ~= '' then result[1] = root end
    for part in rest:gmatch('[^/]+') do
      result[#result + 1] = part
    end
    return result
  end,

  --- True if absolute.
  is_absolute = function(self) return is_absolute(self._str) end,

  --- Appends one or more components, returning a new Path.
  join = function(self, ...)
    return Path(join(self._str, ...))
  end,

  --- Returns a new Path with the final component replaced.
  with_name = function(self, new_name)
    local d = dirname(without_trailing_slashes(self._str))
    if d == '.' or d == '' then return Path(new_name) end
    return Path(join(d, new_name))
  end,

  --- Returns a new Path with the suffix replaced. new_suffix
  -- should include the leading dot (e.g. '.lua'). Pass '' to
  -- strip the suffix.
  with_suffix = function(self, new_suffix)
    local stem_with_dirs, _ = splitext(without_trailing_slashes(self._str))
    return Path(stem_with_dirs .. new_suffix)
  end,

  --- Returns a normalized copy of this Path.
  normalize = function(self)
    return Path(normalize(self._str))
  end,

  -- ---------------------------------------------------------------
  -- Filesystem helpers (stdlib-only)
  -- ---------------------------------------------------------------

  --- Returns true if the path can be opened for reading.
  -- This is the only filesystem-touching check available without
  -- a library like LuaFileSystem; it can't distinguish files from
  -- directories on all platforms.
  exists = function(self)
    local f = io.open(self._str, 'rb')
    if f then f:close(); return true end
    return false
  end,

  --- Reads the entire file as a string. Raises if the file
  -- doesn't exist or can't be read.
  read_text = function(self)
    local content = read_file(self._str, 'r', 'Path.read_text')
    return content
  end,

  --- Reads the entire file in binary mode.
  read_bytes = function(self)
    local content = read_file(self._str, 'rb', 'Path.read_bytes')
    return content
  end,

  --- Writes content as text. Truncates the file if it exists.
  -- @return self for chaining
  write_text = function(self, content)
    write_file(self._str, 'w', content, 'Path.write_text')
    return self
  end,

  --- Writes content in binary mode. Truncates the file if it exists.
  -- @return self for chaining
  write_bytes = function(self, content)
    write_file(self._str, 'wb', content, 'Path.write_bytes')
    return self
  end,

  __tostring = function(self) return self._str end,

  __eq = function(a, b)
    if not (isinstance(a, Path) and isinstance(b, Path)) then return false end
    -- Compare normalized forms so equivalent paths compare equal.
    return normalize(a._str) == normalize(b._str)
  end,

  __hash = function(self, result)
    local hash = require 'llx.hash'
    return hash.hash_string(normalize(self._str), result)
  end,

  --- The `/` operator returns a new Path with the right side
  -- appended, matching Python's pathlib syntax:
  --     Path('/foo') / 'bar' / 'baz.txt'
  __div = function(a, b)
    -- Either operand may be a Path or a string.
    local left = type(a) == 'table' and a._str or a
    local right = type(b) == 'table' and b._str or b
    return Path(join(left, right))
  end,
}

return _M
