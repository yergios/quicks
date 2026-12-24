# The browser loads the files as they are, there is nothing to build. This
# script is here so every quick project answers ./build.
[Console]::Error.WriteLine('./build is not available: ' +
    'the browser loads the files as they are')
exit 1
