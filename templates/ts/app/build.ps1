# ./build           install the dependencies, then type-check. Node runs
#                   index.ts itself by stripping types.
# ./build release   not available, there is no output to optimize
# ./build clean     not available, type-checking writes no output
$ErrorActionPreference = 'Stop'

function Usage {
    [Console]::Error.WriteLine('usage: ./build [debug]')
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
        # pnpm refuses to make a lockfile when CI=true unless told it may
        Run pnpm install --no-frozen-lockfile
        Run pnpm typecheck
    }
    { $_ -ceq 'release' -or $_ -ceq 'clean' } {
        [Console]::Error.WriteLine("./build $config is not available: " +
            "type-checking writes no output")
        exit 1
    }
    default {
        Usage
    }
}
