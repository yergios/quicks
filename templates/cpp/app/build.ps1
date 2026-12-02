# ./build           debug build into bin/debug
# ./build release   optimized build into bin/release
# ./build clean     remove bin
#
# Unity build: only src/{{name_kebab}}.cpp is compiled. Other source files are
# #included from it, so there is no file list to keep up to date.
$ErrorActionPreference = 'Stop'

function Usage {
    [Console]::Error.WriteLine('usage: ./build [debug | release | clean]')
    exit 2
}

# Prints a command, then runs it. pwsh does not stop on a failing native
# command, so the exit code is checked here. Commands print to stderr, which
# keeps the program's own output clean. The pipeline flattens array
# arguments such as $flags, so they print as words and not System.Object[].
function Run {
    $all = $args | ForEach-Object { $_ }
    [Console]::Error.WriteLine("$all")
    # Always an array: one argument such as --test, splatted as a single value,
    # reached the command as nothing at all
    $command = $all[0]
    $arguments = @($all | Select-Object -Skip 1)
    & $command @arguments
    if ($LASTEXITCODE) {
        exit $LASTEXITCODE
    }
}

if ($args.Count -gt 1) {
    Usage
}
$config = if ($args.Count) { $args[0] } else { 'debug' }
# Case-sensitive like the sh script, bin/Release is not bin/release on Linux
switch -CaseSensitive ($config) {
    'debug' {
        $flags = '-g', '-DDEBUG'
        # On Windows the ASan runtime is a DLL outside PATH, the program would
        # not start
        if (-not $IsWindows) {
            $flags += '-fsanitize=address'
        }
    }
    'release' {
        # Debug info and frame pointers let profilers name functions and walk
        # the call stack. They grow the file, the code runs the same.
        $flags = '-O2', '-g', '-fno-omit-frame-pointer', '-DNDEBUG'
    }
    'clean' {
        if (Test-Path bin) {
            [Console]::Error.WriteLine('Remove-Item -Recurse bin')
            Remove-Item -Recurse -Force bin
        }
        exit
    }
    default {
        Usage
    }
}

$exe = "bin/$config/{{name_kebab}}"
if ($IsWindows) {
    $exe += '.exe'
}
New-Item -ItemType Directory -Force "bin/$config" | Out-Null
Run clang++ -std=c++20 -Wall -Wextra -Wshadow -pedantic $flags -I vendor/syl `
    src/{{name_kebab}}.cpp -o $exe
