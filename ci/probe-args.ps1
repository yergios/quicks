# TODO(sergio): temporary, shows how pwsh hands arguments to a native command
$ErrorActionPreference = 'Stop'
$dir = Join-Path ([IO.Path]::GetTempPath()) "probe-$(New-Guid)"
New-Item -ItemType Directory $dir | Out-Null
Set-Location $dir
Set-Content echo.js 'console.log(JSON.stringify(process.argv.slice(2)))'

function Old { $c, $a = $args; & $c @a }
function Str { $all = foreach ($x in $args) { foreach ($p in $x) { "$p" } }; $c, $a = $all; & $c @a }
function Arr { $c = $args[0]; $a = @($args | Select-Object -Skip 1); & $c @a }
function Two { $c = $args[0]; $a = @(foreach ($x in ($args | Select-Object -Skip 1)) { foreach ($p in $x) { "$p" } }); & $c @a }

foreach ($f in 'Old', 'Str', 'Arr', 'Two') {
    "fn $f A: $(& $f node echo.js --test)"
    "fn $f B: $(& $f node echo.js --test -run:TestX -count=1 a,b 007 -x=1.5 --watch plain)"
}

Set-Content s-old.ps1 'node echo.js @args'
Set-Content s-str.ps1 '$a = @($args | ForEach-Object { "$_" }); node echo.js @a'
Set-Content s-raw.ps1 '$a = @($args); node echo.js @a'
Set-Content s-skip.ps1 '$a = @($args | Select-Object -Skip 1); node echo.js @a'
foreach ($s in 's-old', 's-str', 's-raw', 's-skip') {
    "script ${s}: $(& "./$s.ps1" --test -run:TestX -count=1 a,b 007 -x=1.5 --watch plain)"
}
"pwsh $($PSVersionTable.PSVersion)"
