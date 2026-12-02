# ./run                 main.lua with luajit, or lua when there is no luajit
#                       (./run debug is the same)
# ./run a b             pass a b to the program
# ./run '--' test       pass test to the program instead. pwsh drops a bare
#                       -- before the script sees it, so quote it.
# ./run release         not available, Lua runs main.lua as it is
# ./run test            not available, Lua has no built-in test runner
$ErrorActionPreference = 'Stop'

# Prints a command, then runs it. Commands print to stderr, which keeps the
# program's own output clean.
function Run {
    [Console]::Error.WriteLine("$args")
    # Always an array: one argument such as --test, splatted as a single value,
    # reached the command as nothing at all
    $command = $args[0]
    $arguments = @($args | Select-Object -Skip 1)
    & $command @arguments
    exit $LASTEXITCODE
}

$programArgs = $args
# Case-sensitive like the sh script
if ($args[0] -ceq 'debug' -or $args[0] -eq '--') {
    $programArgs = @($args | Select-Object -Skip 1)
} elseif ($args[0] -ceq 'release') {
    [Console]::Error.WriteLine('./run release is not available: Lua runs main.lua as it is')
    exit 1
} elseif ($args[0] -ceq 'test') {
    [Console]::Error.WriteLine('./run test is not available: Lua has no built-in test runner')
    exit 1
}

$lua = if (Get-Command luajit -ErrorAction Ignore) {
    'luajit'
} elseif (Get-Command lua -ErrorAction Ignore) {
    'lua'
} else {
    [Console]::Error.WriteLine('./run: neither luajit nor lua is installed')
    exit 1
}
Run $lua main.lua @programArgs
