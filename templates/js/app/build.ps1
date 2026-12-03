# Node runs index.js as it is, there is nothing to build. This script is here
# so every quick project answers ./build.
[Console]::Error.WriteLine('./build is not available: ' +
    'Node runs JavaScript without a build')
exit 1
