# quicks

Kickstart a project in one command. `q go hello` creates a Go module, moves
your shell into it and opens the editor on `main.go`, ready to type.

Works on Linux, macOS and Windows, in bash, zsh and PowerShell 7.

## Cheatsheet

```
q <language>[:<template>] <name|path>
```

| Command           | Creates                               |
| ----------------- | ------------------------------------- |
| `q c hello`       | C program with `syl.h`                |
| `q cpp hello`     | C++ program with `syl.h`              |
| `q cs hello`      | .NET 10 solution with `src/Hello/`    |
| `q cs:file hello` | Single runnable `hello.cs`            |
| `q go hello`      | Go module                             |
| `q js hello`      | Node.js ES module project, pnpm       |
| `q ts hello`      | TypeScript run directly by Node, pnpm |
| `q lua hello`     | LuaJIT script with StyLua config      |
| `q web hello`     | Plain HTML, CSS and JavaScript page   |

Language aliases: `c++`, `cxx`, `csharp`, `golang`, `javascript`, `typescript`,
`html`.
Without `:<template>` the language's default template is used.

```
q help                 list all languages and templates (also -h, --help)
q cs help              list the templates of one language
quick config           create the config file if missing, print its path
quick --version
```

### Build and run

Every project has the same two commands, as sh scripts for bash and zsh and as
`.ps1` scripts for PowerShell. They print each command they run, so the tools
underneath stay visible.

```
./build                debug build
./build release        optimized build
./build clean          remove the build output
./run                  run the debug build
./run release          run the release build
./run a b              pass a b to the program
./run test             the language's own test runner
./run bench            time the release build, see below
./run profile          profile the release build, see below
```

When the program's first argument is `debug`, `release`, `test`, `bench` or
`profile`, put `--` before it: `./run -- test`. In PowerShell, quote it:
`./run '--' test`. A command that means nothing for a language says so and
exits 1.

PowerShell also splits some arguments before a script sees them: quote flags
with a colon or a decimal point, such as `'-run:TestName'` or `'-x=1.5'`, and
numbers with leading zeros, such as `'007'`.

| Language   | `./build`                                        | `./run`                              | `./run test`    |
| ---------- | ------------------------------------------------ | ------------------------------------ | --------------- |
| `c`, `cpp` | clang, unity build of `src/hello.c`, into `bin/` | builds first if missing              | not available   |
| `cs`       | `dotnet build`, into `src/Hello/bin/`            | builds first if missing              | not available   |
| `cs:file`  | `dotnet build`, output outside the folder        | `dotnet run`, builds when needed     | not available   |
| `go`       | `go build`, into `bin/`                          | builds first if missing              | `go test ./...` |
| `js`       | not available                                    | `node index.js`                      | `node --test`   |
| `ts`       | `pnpm install`, then tsc                         | `node index.ts`, after one `./build` | `node --test`   |
| `lua`      | not available                                    | `luajit main.lua`, else `lua`        | not available   |
| `web`      | not available                                    | `node server.mjs`, serves `src/`     | not available   |

Where `./run` builds only a missing binary, run `./build` after editing. C and
C++ debug builds use AddressSanitizer, except on Windows, where its runtime DLL
is not on PATH.

Node runs TypeScript by removing the types, so syntax that has to be compiled,
such as `enum` and `namespace`, is rejected by the type checker. `pnpm dev` runs
`index.js` or `index.ts` and restarts it when a file changes.

For `web`, `./run` serves `src/` at `http://127.0.0.1:8000`, only to your own
machine, and reloads the page when a file changes. `./run 3000` uses another
port, Ctrl+C stops it. `src/` is all there is to deploy: `server.mjs` has no
dependencies and is for development only.

### Bench and profile

`./run bench` times the program, without arguments, with
[hyperfine](https://github.com/sharkdp/hyperfine). `./run profile a b` profiles
one run of it with `a b`. Both use the release build and build it first, every
time, so they never measure old code. `./run debug bench` is refused.

They write into `results/`, named by date, machine and verb, such as
`2026-12-02T153012-laptop-bench.json`. Git ignores the folder. For other
hyperfine options, or to compare two builds, run hyperfine yourself.

| Language           | `./run bench`                  | `./run profile`                               |
| ------------------ | ------------------------------ | --------------------------------------------- |
| `c`, `cpp`, `go`   | the binary in `bin/release/`   | [samply](https://github.com/mstange/samply)   |
| `cs`               | the executable dotnet builds   | samply, JIT-compiled methods named on Linux   |
| `cs:file`          | not available                  | not available                                 |
| `js`, `ts`         | `node index.js` or `index.ts`  | `node --cpu-prof`, a `.cpuprofile`            |
| `lua`              | `luajit main.lua`, else `lua`  | `luajit -jp`, a text report; needs LuaJIT     |
| `web`              | not available                  | not available                                 |

samply opens the profile in the Firefox Profiler when the program ends. On
Linux it needs `sudo sysctl kernel.perf_event_paranoid=1` first. Open a
`.cpuprofile` in Chrome DevTools, Performance tab. Node writes it only when the
program exits on its own, not when stopped with Ctrl+C.

C and C++ release builds keep debug info and frame pointers, and Go release
builds keep their symbols, so profiles show function names. That makes the
files bigger, not slower.

### Formatting

Every project has an `.editorconfig`: two-space indent, four in C# and
PowerShell scripts and tabs in Go, 80 columns and LF line endings. Editors read
it, Neovim included, and so do the formatters that can. None of them is needed
to build or run.

| Files           | Formatter                      | Its config                           |
| --------------- | ------------------------------ | ------------------------------------ |
| `c`, `cpp`      | clang-format 23, or clangd     | `.clang-format`, Ryan Fleury's style |
| `cs`, `cs:file` | CSharpier                      | `.editorconfig`                      |
| `go`            | gofumpt and goimports          | no config file                       |
| `js`, `ts`      | Biome, a pinned dev dependency | `biome.json`, formatting only        |
| `lua`           | StyLua                         | `stylua.toml`                        |
| `web`           | Biome, installed by you        | `biome.json`, formatting only        |
| `build`, `run`  | shfmt                          | `.editorconfig`                      |

The C and C++ style puts braces on their own lines, the return type of a
top-level definition above its name and no space in `if(`. `vendor/` keeps the
style it came with. CI checks the templates with clang-format 23; versions from
15 read the config too, but may lay code out a little differently. Biome comes
with `pnpm install`, which `./build` runs for `ts`; run it yourself once in a
`js` project.

### Where projects go

```
q go hello             <root>/hello, root from the config, else the current folder
q go tools/hello       <root>/tools/hello
q go ./hello           ./hello, relative to the current folder
q go ~/src/hello       absolute paths and ~ are used as given
```

An existing folder is never overwritten. `help`, `-h` and `--help` cannot be
project names.

### q and quick

`quick` creates the project and opens the editor. `q` is a shell function
around it that also moves your shell into the project, so you are there after
closing the editor. Nothing of `quick` keeps running while you edit.

## Install

```sh
go install github.com/yergios/quicks/cmd/quick@latest
```

This puts `quick` in `$GOBIN`, or `$(go env GOPATH)/bin` when that is unset,
which must be on your `PATH`.

Or download `quick-<os>-<arch>` from the
[releases](https://github.com/yergios/quicks/releases), rename it to `quick`
(`quick.exe` on Windows) and put it on your `PATH`. The binaries are not
signed: on macOS run `xattr -d com.apple.quarantine quick` after downloading
with a browser, on Windows SmartScreen warns once.

Then add `q` to your shell:

| Shell      | Add to      | Line                                                  |
| ---------- | ----------- | ----------------------------------------------------- |
| bash       | `~/.bashrc` | `eval "$(quick init bash)"`                           |
| zsh        | `~/.zshrc`  | `eval "$(quick init zsh)"`                            |
| PowerShell | `$PROFILE`  | `Invoke-Expression (& quick init pwsh \| Out-String)` |

Each language needs its own toolchain:

| Language   | Needs                                                       |
| ---------- | ----------------------------------------------------------- |
| `c`, `cpp` | clang, with its AddressSanitizer runtime on Linux and macOS |
| `cs`       | .NET 10 SDK                                                 |
| `go`       | Go 1.26+                                                    |
| `js`, `ts` | Node.js 22.18+ and pnpm                                     |
| `lua`      | LuaJIT or Lua, StyLua                                       |
| `web`      | Node.js 22.18+                                              |

`./run bench` needs hyperfine and `./run profile` needs samply, except for
`js`, `ts` and `lua`. Without them the rest still works.

## Configuration

`quick config` creates the file with defaults and prints where it is:
`~/.config/quick/config` on Linux and macOS, `%AppData%\quick\config` on
Windows. Without a file every key uses its default.

```
root = ~/quicks
editor = nvim
editor_env = NVIM_APPNAME=nvim-lazy
author = Your Name
go_module_prefix = github.com/you
```

| Key                | Effect                                       | Default                   |
| ------------------ | -------------------------------------------- | ------------------------- |
| `root`             | Where bare project names are created         | the current folder        |
| `editor`           | Editor command, split on spaces              | `$VISUAL`, then `$EDITOR` |
| `editor_env`       | `NAME=value` pairs set for the editor only   | none                      |
| `author`           | Used in file headers and `package.json`      | `git config user.name`    |
| `go_module_prefix` | Go module path prefix, e.g. `github.com/you` | none, the bare name       |

With no editor at all, the project is created and nothing is opened.

## Adding a template

Templates are embedded in the binary from `templates/<language>/<template>/`.

- `templates/<language>/language.conf` holds `name` and `aliases`
- Each template folder holds the project files and a `template.conf` with
  `description`, `entry` (the file to open) and `default = true` on exactly
  one template per language
- File names and contents can use `{{name}}` (as typed), `{{name_pascal}}`,
  `{{name_kebab}}`, `{{author}}`, `{{date}}` and `{{go_module}}`
- Go modules cannot carry a nested `go.mod` or `vendor/`, so name them
  `go.mod.tmpl` and `vendor.tmpl/`. The `.tmpl` suffix is removed.

`go test ./...` generates every template and fails on unknown placeholders,
missing files or names Go modules cannot carry. CI also runs each template's
hello world on Linux, macOS and Windows.

## License

[MIT](LICENSE)
