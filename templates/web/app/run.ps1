# ./run             serve src/ at http://127.0.0.1:8000 and reload the page when
#                   a file changes, until Ctrl+C (./run debug is the same)
# ./run 3000        same on port 3000
# ./run release     not available, there is no build
# ./run test        not available, a page has no built-in test runner
# ./run bench       not available, use the browser's developer tools
# ./run profile     not available, use the browser's developer tools
$ErrorActionPreference = 'Stop'

$first = $args[0]
$reason = switch -CaseSensitive ($first) {
    'release' { 'a page has no build' }
    'test' { 'a page has no built-in test runner' }
    'bench' { "use the browser's developer tools" }
    'profile' { "use the browser's developer tools" }
}
if ($reason) {
    [Console]::Error.WriteLine("./run $first is not available: $reason")
    exit 1
}
$skip = if ($first -ceq 'debug') { 1 } else { 0 }
# Always an array, a single splatted value can be dropped
$serverArgs = @($args | Select-Object -Skip $skip)
[Console]::Error.WriteLine("node server.mjs $serverArgs")
node server.mjs @serverArgs
exit $LASTEXITCODE
