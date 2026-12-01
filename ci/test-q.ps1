# q must create the project, start the editor inside it with editor_env set,
# and leave PowerShell in the project with the environment restored.
$ErrorActionPreference = 'Stop'

# RUNNER_TEMP has no symlinks, the macOS temp folder does (/var -> /private/var)
$temp = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() }
$work = Join-Path $temp "quick-q-$(New-Guid)"
New-Item -ItemType Directory -Path (Join-Path $work 'config/quick') | Out-Null
$env:XDG_CONFIG_HOME = Join-Path $work 'config'
$env:AppData = Join-Path $work 'config'
$env:STUB_OUT = Join-Path $work 'stub.out'
$env:APP = 'outer'

$stub = Join-Path $work 'stub.ps1'
Set-Content $stub 'param($file) "$((Get-Location).Path)|$file|$env:APP" | Set-Content $env:STUB_OUT'
Set-Content (Join-Path $work 'config/quick/config') "editor = pwsh -NoProfile -File $stub`neditor_env = APP=inner"

Invoke-Expression (& quick init pwsh | Out-String)
Set-Location $work
q go "./it's here"

$want = Join-Path $work "it's here"
if ((Get-Location).Path -ne $want) { throw "PowerShell is in $((Get-Location).Path), want $want" }
$seen = (Get-Content $env:STUB_OUT).Trim()
if ($seen -ne "$want|main.go|inner") { throw "the editor saw: $seen" }
if ($env:APP -ne 'outer') { throw "editor_env leaked into the session: APP=$env:APP" }
'q works'
