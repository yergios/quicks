# ./run             open index.html in the default browser (./run debug is the
#                   same). Reload the page there after editing.
# ./run release     not available, there is no build
# ./run test        not available, a page has no built-in test runner
# ./run bench       not available, use the browser's developer tools
# ./run profile     not available, use the browser's developer tools
#
# The page is opened as a file, without a server. Browsers refuse import and
# fetch of local files there. Once the page needs them, serve the folder, for
# example with python3 -m http.server.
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
if ($args.Count -and $first -cne 'debug') {
    [Console]::Error.WriteLine('usage: ./run [debug]')
    exit 2
}
[Console]::Error.WriteLine('Invoke-Item index.html')
Invoke-Item index.html
