# ./build           debug build into src/{{name_pascal}}/bin/Debug
# ./build release   optimized build into src/{{name_pascal}}/bin/Release
# ./build clean     remove the bin and obj folders of every project
$ErrorActionPreference = 'Stop'

function Usage {
    [Console]::Error.WriteLine('usage: ./build [debug | release | clean]')
    exit 2
}

# Prints a command, then runs it. pwsh does not stop on a failing native
# command, so the exit code is checked here. Commands print to stderr, which
# keeps the program's own output clean.
function Run {
    [Console]::Error.WriteLine("$args")
    # Always an array: one argument such as --test, splatted as a single value,
    # reached the command as nothing at all
    $command = $args[0]
    $arguments = @($args | Select-Object -Skip 1)
    & $command @arguments
    if ($LASTEXITCODE) {
        exit $LASTEXITCODE
    }
}

if ($args.Count -gt 1) {
    Usage
}
$config = if ($args.Count) { $args[0] } else { 'debug' }
# Case-sensitive like the sh script
switch -CaseSensitive ($config) {
    'debug' {
        Run dotnet build -c Debug
    }
    'release' {
        Run dotnet build -c Release
    }
    'clean' {
        $outputs = @(Get-ChildItem -Directory src | ForEach-Object {
                Join-Path $_.FullName bin
                Join-Path $_.FullName obj
            } | Where-Object { Test-Path $_ })
        if ($outputs) {
            [Console]::Error.WriteLine(
                'Remove-Item -Recurse src/*/bin, src/*/obj')
            Remove-Item -Recurse -Force $outputs
        }
    }
    default {
        Usage
    }
}
