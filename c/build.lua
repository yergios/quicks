#!/usr/bin/env lua

-- lua build.lua                  debug build
-- lua build.lua release          optimized build
-- lua build.lua run a b          debug build, then run it with arguments a b
-- lua build.lua release run a b  optimized build, then run it

-- Unity build: only src/<PROJECT_NAME>.c or .cpp is compiled. Other source
-- files are #included from it, so there is no file list to keep up to date.
local PROJECT_NAME = "quick"

local WINDOWS = package.config:sub(1, 1) == "\\"
-- ">nul" on Linux would create a file named "nul" instead of discarding
local NULL = WINDOWS and "nul" or "/dev/null"

local function file_exists(path)
  local file = io.open(path, "r")
  if file then
    file:close()
    return true
  end
  return false
end

local function quote(value)
  if WINDOWS then
    -- cmd strips the outer quotes of a command that starts with one, so
    -- only quote when needed
    if value:find('[ "]') then
      return '"' .. (value:gsub('"', '""')) .. '"'
    end
    return value
  end
  return "'" .. (value:gsub("'", "'\\''")) .. "'"
end

local function command_works(command)
  return os.execute(command .. " >" .. NULL .. " 2>&1")
end

-- gcc cannot link the C++ standard library, so C++ needs g++
local function get_compiler(is_cpp)
  local gnu = is_cpp and "g++" or "gcc"
  if WINDOWS and command_works("cl") then
    return "cl"
  elseif command_works(gnu .. " --version") then
    return gnu
  end
  print("No suitable compiler found (tried " .. (WINDOWS and "cl and " or "") .. gnu .. ")")
  os.exit(1)
end

local function get_compile_command(compiler, is_cpp, config, source, outdir)
  if compiler == "cl" then
    -- cl picks the language from the extension, /EHsc enables C++ exceptions
    local flags = is_cpp and "/std:c++20 /EHsc " or ""
    if config == "release" then
      flags = flags .. "/O2 /nologo"
    else
      flags = flags .. "/Zi /FS /Od /nologo"
    end
    return string.format(
      'cl %s /I"vendor\\syl" /Fe%s\\%s.exe /Fo%s\\ /Fd%s\\ %s',
      flags,
      outdir,
      PROJECT_NAME,
      outdir,
      outdir,
      source
    )
  end

  local standard = is_cpp and "-std=c++20" or "-std=c99"
  local flags = "-Wall -Wextra -Wshadow -pedantic " .. standard
  if config == "release" then
    flags = flags .. " -O2 -DNDEBUG"
  else
    flags = flags .. " -g -fsanitize=address -DDEBUG"
  end
  return string.format(
    '%s %s -I"vendor/syl" %s -o %s/%s',
    compiler,
    flags,
    source,
    outdir,
    PROJECT_NAME
  )
end

-- Returns the path of the executable, or nil when the build failed
local function build(config)
  local is_cpp = true
  local source = "src/" .. PROJECT_NAME .. ".cpp"
  if not file_exists(source) then
    is_cpp = false
    source = "src/" .. PROJECT_NAME .. ".c"
  end
  if not file_exists(source) then
    print("Source file not found: src/" .. PROJECT_NAME .. ".c or .cpp")
    return nil
  end

  local outdir
  local mkdir
  if WINDOWS then
    outdir = "build\\" .. config
    -- cmd's mkdir fails when the directory exists
    mkdir = 'if not exist "' .. outdir .. '" mkdir "' .. outdir .. '"'
  else
    outdir = "build/" .. config
    mkdir = "mkdir -p " .. outdir
  end
  if not os.execute(mkdir) then
    print("Failed to create output directory: " .. outdir)
    return nil
  end

  local compiler = get_compiler(is_cpp)
  if not os.execute(get_compile_command(compiler, is_cpp, config, source, outdir)) then
    return nil
  end

  if WINDOWS then
    return outdir .. "\\" .. PROJECT_NAME .. ".exe"
  end
  return outdir .. "/" .. PROJECT_NAME
end

local config = "debug"
local run = false
local i = 1
if arg[i] == "release" then
  config = "release"
  i = i + 1
end
if arg[i] == "run" then
  run = true
  i = i + 1
end

local executable = build(config)
if not executable then
  os.exit(1)
end

if run then
  local command = quote(executable)
  for j = i, #arg do
    command = command .. " " .. quote(arg[j])
  end
  local ok, _, code = os.execute(command)
  if not ok then
    os.exit(code or 1)
  end
end
