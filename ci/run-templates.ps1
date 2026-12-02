# The pwsh side of ci/run-templates.sh: generates each template that has
# build.ps1 and run.ps1 and checks that ./run prints Hello, World!. Calling
# ./run, not ./run.ps1, also checks that pwsh picks run.ps1 over the sh script
# next to it, which on Windows it must.
$ErrorActionPreference = 'Stop'

# RUNNER_TEMP has no symlinks, the macOS temp folder does (/var -> /private/var)
$temp = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() }
$work = Join-Path $temp "quick-run-$(New-Guid)"

# An empty config and no editor, so a developer's own config cannot open one
$env:XDG_CONFIG_HOME = Join-Path $work 'config'
$env:AppData = Join-Path $work 'config'
$env:VISUAL = ''
$env:EDITOR = ''

# Check <language> <command> <arguments...>: generates <language> as "hello"
# and runs the command inside it. Only the last line counts.
function Check {
    $lang, $command, $arguments = $args
    $dir = Join-Path $work ($lang -replace ':', '-') 'hello'
    quick $lang $dir | Out-Null
    if ($LASTEXITCODE) {
        throw "quick $lang failed"
    }
    Push-Location $dir
    try {
        $out = & $command @arguments | Select-Object -Last 1
        if ($LASTEXITCODE) {
            throw "${lang}: $command exited with $LASTEXITCODE"
        }
    } finally {
        Pop-Location
    }
    if ("$out".Trim() -ne 'Hello, World!') {
        throw "${lang}: expected Hello, World!, got: $out"
    }
    "${lang}: ok"
}

# ./run builds the debug binary first, as it is missing
Check c ./run
Check cpp ./run
Check go ./run
Check cs ./run
Check cs:file ./run
Check js ./run
Check ts ./run
# LuaJIT is only installed on the Linux and macOS runners
if ((Get-Command luajit -ErrorAction Ignore) -or (Get-Command lua -ErrorAction Ignore)) {
    Check lua ./run
}
foreach ($lang in 'c', 'cpp', 'go', 'cs', 'cs-file') {
    Push-Location (Join-Path $work $lang 'hello')
    try {
        ./run release | Out-Null
        if ($LASTEXITCODE) {
            throw "${lang}: ./run release exited with $LASTEXITCODE"
        }
        ./build clean
        if ($LASTEXITCODE) {
            throw "${lang}: ./build clean exited with $LASTEXITCODE"
        }
        if ((Test-Path bin) -or (Test-Path src/Hello/bin)) {
            throw "${lang}: ./build clean left bin behind"
        }
    } finally {
        Pop-Location
    }
}

# A failed build must fail ./run, the first build is piped to stderr
Push-Location (Join-Path $work 'c' 'hello')
try {
    Add-Content src/hello.c 'not C'
    ./run 2>$null
    if (-not $LASTEXITCODE) {
        throw 'c: ./run succeeded with a broken source file'
    }
} finally {
    Pop-Location
}

Push-Location (Join-Path $work 'go' 'hello')
try {
    # Flags check that ./run passes them on to go test
    ./run test -count=1 -run .
    if ($LASTEXITCODE) {
        throw "go: ./run test exited with $LASTEXITCODE"
    }
} finally {
    Pop-Location
}

# TODO(sergio): temporary, find out why ./run test prints nothing on Windows
Push-Location (Join-Path $work 'js' 'hello')
try {
    Set-Content a.test.js "import test from `"node:test`";`ntest(`"ok`", () => {});"
    "file: $((Get-Content a.test.js) -join '|')"
    "direct: $((node --test) -join '|') exit $LASTEXITCODE"
    "direct tap: $((node --test --test-reporter=tap) -join '|') exit $LASTEXITCODE"
    "direct with file: $((node --test a.test.js) -join '|') exit $LASTEXITCODE"
    "run.ps1: $((./run.ps1 test) -join '|') exit $LASTEXITCODE"
    "args: $((node -e 'console.log(JSON.stringify(process.argv.slice(1)))' -- --test) -join '|')"
} finally {
    Pop-Location
}

# A test file each: ./run test must find it, and ./build must type-check the
# TypeScript one
foreach ($lang in 'js', 'ts') {
    Push-Location (Join-Path $work $lang 'hello')
    try {
        Set-Content "a.test.$lang" "import test from `"node:test`";`ntest(`"ok`", () => {});"
        if ($lang -eq 'ts') {
            ./build
            if ($LASTEXITCODE) {
                throw "ts: ./build exited with $LASTEXITCODE"
            }
        }
        $out = ./run test
        if ($LASTEXITCODE -or -not ($out -match 'pass 1')) {
            throw "${lang}: ./run test exited with $LASTEXITCODE and printed:`n$($out -join "`n")"
        }
    } finally {
        Pop-Location
    }
}
