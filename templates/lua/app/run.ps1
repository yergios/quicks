# ./run                 main.lua with luajit, or lua when there is no luajit
#                       (./run debug is the same)
# ./run a b             pass a b to the program
# ./run '--' test       pass test to the program instead. pwsh drops a bare
#                       -- before the script sees it, so quote it.
# ./run release         not available, Lua runs main.lua as it is
# ./run test            not available, Lua has no built-in test runner
# ./run bench           time main.lua with hyperfine
# ./run profile [a b]   luajit -jp, writes a text report. Needs luajit.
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

$programArgs = $args
$verb = ''
# Case-sensitive like the sh script
if ($args[0] -ceq 'debug' -or $args[0] -eq '--') {
    $programArgs = @($args | Select-Object -Skip 1)
} elseif ($args[0] -ceq 'release') {
    [Console]::Error.WriteLine('./run release is not available: ' +
        'Lua runs main.lua as it is')
    exit 1
} elseif ($args[0] -ceq 'test') {
    [Console]::Error.WriteLine('./run test is not available: ' +
        'Lua has no built-in test runner')
    exit 1
} elseif ($args[0] -ceq 'bench' -or $args[0] -ceq 'profile') {
    $verb = $args[0]
    $programArgs = @($args | Select-Object -Skip 1)
}

$lua = if (Get-Command luajit -ErrorAction Ignore) {
    'luajit'
} elseif (Get-Command lua -ErrorAction Ignore) {
    'lua'
} else {
    [Console]::Error.WriteLine('./run: neither luajit nor lua is installed')
    exit 1
}

if ($verb) {
    if ($verb -ceq 'bench' -and $programArgs.Count) {
        [Console]::Error.WriteLine('./run bench takes no program arguments, ' +
            'run hyperfine yourself for those')
        exit 1
    }
    if ($verb -ceq 'bench' -and
        -not (Get-Command hyperfine -ErrorAction Ignore)) {
        [Console]::Error.WriteLine('./run bench needs hyperfine, ' +
            'see https://github.com/sharkdp/hyperfine')
        exit 1
    }
    if ($verb -ceq 'profile' -and $lua -cne 'luajit') {
        [Console]::Error.WriteLine('./run profile needs luajit, ' +
            'plain lua has no profiler')
        exit 1
    }
    $machine = ([Environment]::MachineName -split '\.')[0]
    $out = "results/$(Get-Date -Format "yyyy-MM-dd'T'HHmmss")-$machine-$verb"
    New-Item -ItemType Directory -Force results | Out-Null
    if ($verb -ceq 'bench') {
        # -N runs lua without a shell, which would add its own startup
        Run hyperfine -N --warmup 3 --export-json "$out.json" `
            --export-markdown "$out.md" "$lua main.lua"
    }
    # F reports functions by module:name
    Run luajit "-jp=F,$out.txt" main.lua @programArgs
}
Run $lua main.lua @programArgs
