# ./run                 node index.js (./run debug is the same)
# ./run a b             pass a b to the program
# ./run '--' test       pass test to the program instead. pwsh drops a bare
#                       -- before the script sees it, so quote it.
# ./run test [flags]    node --test, which finds files such as *.test.js
# ./run release         not available, Node runs JavaScript as it is
# ./run bench           time node index.js with hyperfine
# ./run profile [a b]   node --cpu-prof, writes a .cpuprofile to open in
#                       Chrome DevTools. Only when the program exits on its
#                       own, Node writes nothing when stopped with Ctrl+C.
#
# bench and profile write into results/, named by date, machine and verb.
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
    [Console]::Error.WriteLine('./run release is not available: ' +
        'Node runs JavaScript as it is')
    exit 1
} elseif ($first -ceq 'test') {
    Run node --test @rest
} elseif ($first -ceq 'bench' -or $first -ceq 'profile') {
    if ($first -ceq 'bench' -and $rest.Count) {
        [Console]::Error.WriteLine('./run bench takes no program arguments, ' +
            'run hyperfine yourself for those')
        exit 1
    }
    if ($first -ceq 'bench' -and
        -not (Get-Command hyperfine -ErrorAction Ignore)) {
        [Console]::Error.WriteLine('./run bench needs hyperfine, ' +
            'see https://github.com/sharkdp/hyperfine')
        exit 1
    }
    $machine = ([Environment]::MachineName -split '\.')[0]
    $name = "$(Get-Date -Format "yyyy-MM-dd'T'HHmmss")-$machine-$first"
    New-Item -ItemType Directory -Force results | Out-Null
    if ($first -ceq 'bench') {
        # -N runs node without a shell, which would add its own startup
        Run hyperfine -N --warmup 3 --export-json "results/$name.json" `
            --export-markdown "results/$name.md" 'node index.js'
    }
    Run node --cpu-prof '--cpu-prof-dir=results' `
        "--cpu-prof-name=$name.cpuprofile" `
        index.js @rest
}
Run node index.js @args
