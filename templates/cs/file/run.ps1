# ./run                 run the debug build. dotnet keeps the output of a
#                       single-file program elsewhere and builds it when needed.
# ./run release         same with the release build (./run debug is the default)
# ./run [release] a b   pass a b to the program
# ./run '--' release    pass release to the program instead. pwsh drops a
#                       bare -- before the script sees it, so quote it.
# ./run test            not available, a single-file program has no tests
# ./run bench, profile  not available, dotnet keeps the build output elsewhere
$ErrorActionPreference = 'Stop'

$config = 'debug'
$skip = 0
foreach ($arg in $args) {
    # Case-sensitive like the sh script
    if ($arg -ceq 'debug' -or $arg -ceq 'release') {
        $config = $arg
    } elseif ($arg -ceq 'test') {
        [Console]::Error.WriteLine('./run test is not available: ' +
            'a single-file program has no tests')
        exit 1
    } elseif ($arg -ceq 'bench' -or $arg -ceq 'profile') {
        [Console]::Error.WriteLine("./run $arg is not available: " +
            "dotnet keeps the build output of a single-file program elsewhere")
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
[Console]::Error.WriteLine("dotnet run -c $configuration {{name_kebab}}.cs " +
    "-- $programArgs")
# Quoted, some pwsh versions drop a bare -- even before a native command
dotnet run -c $configuration {{name_kebab}}.cs '--' @programArgs
exit $LASTEXITCODE
