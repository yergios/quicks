# ./run                 node index.js (./run debug is the same)
# ./run a b             pass a b to the program
# ./run '--' test       pass test to the program instead. pwsh drops a bare
#                       -- before the script sees it, so quote it.
# ./run test [flags]    node --test, which finds files such as *.test.js
# ./run release         not available, Node runs JavaScript as it is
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

$first = $args[0]
$rest = @($args | Select-Object -Skip 1)
# Case-sensitive like the sh script
if ($first -ceq 'debug' -or $first -eq '--') {
    Run node index.js @rest
} elseif ($first -ceq 'release') {
    [Console]::Error.WriteLine('./run release is not available: Node runs JavaScript as it is')
    exit 1
} elseif ($first -ceq 'test') {
    Run node --test @rest
}
Run node index.js @args
