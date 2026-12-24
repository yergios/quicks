# The pwsh side of ci/run-templates.sh: generates each template and checks it
# through its build.ps1 and run.ps1. They are called by their full name, as on
# Linux and macOS a plain ./run is the sh script next to them.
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

# ./run.ps1 builds the debug binary first, as it is missing
Check c ./run.ps1
Check cpp ./run.ps1
Check go ./run.ps1
Check cs ./run.ps1
Check cs:file ./run.ps1
Check js ./run.ps1
Check ts ./run.ps1
# LuaJIT is only installed on the Linux and macOS runners
if ((Get-Command luajit -ErrorAction Ignore) -or (Get-Command lua -ErrorAction Ignore)) {
    Check lua ./run.ps1
}
foreach ($lang in 'c', 'cpp', 'go', 'cs', 'cs-file') {
    Push-Location (Join-Path $work $lang 'hello')
    try {
        ./run.ps1 release | Out-Null
        if ($LASTEXITCODE) {
            throw "${lang}: ./run.ps1 release exited with $LASTEXITCODE"
        }
        ./build.ps1 clean
        if ($LASTEXITCODE) {
            throw "${lang}: ./build.ps1 clean exited with $LASTEXITCODE"
        }
        if ((Test-Path bin) -or (Test-Path src/Hello/bin)) {
            throw "${lang}: ./build.ps1 clean left bin behind"
        }
    } finally {
        Pop-Location
    }
}

# A failed build must fail ./run.ps1, the first build is piped to stderr. Its
# own project, the shared one is benchmarked later.
$dir = Join-Path $work 'c-broken' 'hello'
quick c $dir | Out-Null
if ($LASTEXITCODE) {
    throw 'quick c failed'
}
Push-Location $dir
try {
    Add-Content src/hello.c 'not C'
    ./run.ps1 2>$null
    if (-not $LASTEXITCODE) {
        throw 'c: ./run.ps1 succeeded with a broken source file'
    }
} finally {
    Pop-Location
}

Push-Location (Join-Path $work 'go' 'hello')
try {
    ./run.ps1 test -count=1 -run .
    if ($LASTEXITCODE) {
        throw "go: ./run.ps1 test exited with $LASTEXITCODE"
    }
    # go test only rejects a bad -count if ./run.ps1 passed it on
    $out = ./run.ps1 test -count=x 2>&1
    if (-not ($out -match 'invalid value "x" for flag -count')) {
        throw "go: ./run.ps1 test lost its flags, it printed:`n$($out -join "`n")"
    }
} finally {
    Pop-Location
}

# On Windows a plain ./run must be run.ps1, the sh script cannot run there
if ($IsWindows) {
    $dir = Join-Path $work 'c-plain' 'hello'
    quick c $dir | Out-Null
    if ($LASTEXITCODE) {
        throw 'quick c failed'
    }
    Push-Location $dir
    try {
        $out = ./run | Select-Object -Last 1
        if ($LASTEXITCODE -or "$out".Trim() -ne 'Hello, World!') {
            throw "c: plain ./run exited with $LASTEXITCODE and printed $out"
        }
    } finally {
        Pop-Location
    }
}

# A test file each: ./run.ps1 test must find it, and ./build.ps1 must
# type-check the TypeScript one
foreach ($lang in 'js', 'ts') {
    Push-Location (Join-Path $work $lang 'hello')
    try {
        Set-Content "a.test.$lang" "import test from `"node:test`";`ntest(`"ok`", () => {});"
        if ($lang -eq 'ts') {
            ./build.ps1
            if ($LASTEXITCODE) {
                throw "ts: ./build.ps1 exited with $LASTEXITCODE"
            }
        }
        $out = ./run.ps1 test
        if ($LASTEXITCODE -or -not ($out -match 'pass 1')) {
            throw "${lang}: ./run.ps1 test exited with $LASTEXITCODE and printed:`n$($out -join "`n")"
        }
    } finally {
        Pop-Location
    }
}

# bench writes its results. profile is only run where it needs no samply,
# which opens a browser and needs extra permissions on Linux and Windows.
$langs = @('c', 'cpp', 'go', 'cs', 'js', 'ts')
if (Get-Command luajit -ErrorAction Ignore) {
    $langs += 'lua'
}
foreach ($lang in $langs) {
    Push-Location (Join-Path $work $lang 'hello')
    try {
        Remove-Item -Recurse -Force results -ErrorAction Ignore
        ./run.ps1 bench | Out-Null
        if ($LASTEXITCODE) {
            throw "${lang}: ./run.ps1 bench exited with $LASTEXITCODE"
        }
        if (-not (Test-Path results/*-bench.json) -or -not (Test-Path results/*-bench.md)) {
            throw "${lang}: ./run.ps1 bench wrote no results"
        }
        $report = switch ($lang) {
            'js' { 'results/*-profile.cpuprofile' }
            'ts' { 'results/*-profile.cpuprofile' }
            'lua' { 'results/*-profile.txt' }
        }
        if ($report) {
            ./run.ps1 profile | Out-Null
            if ($LASTEXITCODE) {
                throw "${lang}: ./run.ps1 profile exited with $LASTEXITCODE"
            }
            if (-not (Test-Path $report)) {
                throw "${lang}: ./run.ps1 profile wrote no report"
            }
        }
    } finally {
        Pop-Location
    }
}

# Refuse <language> <arguments...>: ./run.ps1 must fail with these arguments
function Refuse {
    $lang = $args[0]
    # Always an array, a single splatted value can be dropped
    $arguments = @($args | Select-Object -Skip 1)
    Push-Location (Join-Path $work ($lang -replace ':', '-') 'hello')
    try {
        ./run.ps1 @arguments 2>$null
        if (-not $LASTEXITCODE) {
            throw "${lang}: ./run.ps1 $arguments should have failed"
        }
    } finally {
        Pop-Location
    }
}
Refuse c debug bench
Refuse c bench x
Refuse js bench x
Refuse cs:file bench
Refuse cs:file profile
# ./run.ps1 serves the page until it is stopped, so it needs its own process
$dir = Join-Path $work 'web' 'hello'
quick web $dir | Out-Null
if ($LASTEXITCODE) {
    throw 'quick web failed'
}
$server = Start-Process pwsh '-NoProfile', '-File', 'run.ps1', '8124' -WorkingDirectory $dir -PassThru
try {
    # Its own retries only cover HTTP errors, not a server that is still
    # starting, which throws
    $page = $null
    for ($i = 0; -not $page -and $i -lt 15; $i++) {
        Start-Sleep 1
        try { $page = Invoke-WebRequest http://127.0.0.1:8124/ } catch { }
    }
    if ($page.Content -notmatch 'Hello, World!') {
        throw "web: ./run.ps1 served the wrong page: $($page.Content)"
    }
} finally {
    # With its children, node is one
    $server.Kill($true)
}
'web: ok'
Refuse web release
Refuse web test
Refuse web bench
'bench and profile: ok'
# The runner exits the step with $LASTEXITCODE, still 1 from the last refusal
exit 0
