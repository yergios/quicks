# ./run                 run the debug build, building it first if it is missing
# ./run release         same with the release build (./run debug is the default)
# ./run [release] a b   pass a b to the program
# ./run '--' release    pass release to the program instead. pwsh drops a
#                       bare -- before the script sees it, so quote it.
# ./run test            not available, the solution has no test project yet
$ErrorActionPreference = 'Stop'

$config = 'debug'
$skip = 0
foreach ($arg in $args) {
    # Case-sensitive like the sh script
    if ($arg -ceq 'debug' -or $arg -ceq 'release') {
        $config = $arg
    } elseif ($arg -ceq 'test') {
        [Console]::Error.WriteLine('./run test is not available: the solution has no test project yet')
        exit 1
    } elseif ($arg -eq '--') {
        $skip++
        break
    } else {
        break
    }
    $skip++
}
$programArgs = @($args | Select-Object -Skip $skip)

# dotnet's configurations are capitalized
$configuration = if ($config -ceq 'release') { 'Release' } else { 'Debug' }
# MSBuild makes the output folder before compiling, so only the assembly shows
# that a build succeeded. * is the target framework folder.
if (-not (Test-Path "src/{{name_pascal}}/bin/$configuration/*/{{name_pascal}}.dll")) {
    # stderr, so a first run's build log does not mix with the program's output
    ./build.ps1 $config | ForEach-Object { [Console]::Error.WriteLine($_) }
    if ($LASTEXITCODE) {
        exit $LASTEXITCODE
    }
}
[Console]::Error.WriteLine("dotnet run --no-build -c $configuration --project src/{{name_pascal}} -- $programArgs")
# Quoted, some pwsh versions drop a bare -- even before a native command
dotnet run --no-build -c $configuration --project src/{{name_pascal}} '--' @programArgs
exit $LASTEXITCODE
