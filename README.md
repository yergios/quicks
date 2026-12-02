# quicks

Kickstart a project in one command. `q go hello` creates a Go module, moves
your shell into it and opens the editor on `main.go`, ready to type.

Works on Linux, macOS and Windows, in bash, zsh and PowerShell 7.

## Cheatsheet

```
q <language>[:<template>] <name|path>
```

| Command           | Creates                               | Run it with                      |
| ----------------- | ------------------------------------- | -------------------------------- |
| `q c hello`       | C program with `syl.h`                | `./run`                          |
| `q cpp hello`     | C++ program with `syl.h`              | `./run`                          |
| `q cs hello`      | .NET 10 solution with `src/Hello/`    | `./run`                          |
| `q cs:file hello` | Single runnable `hello.cs`            | `./run`                          |
| `q go hello`      | Go module                             | `./run`                          |
| `q js hello`      | Node.js ES module project, pnpm       | `./run`                          |
| `q ts hello`      | TypeScript run directly by Node, pnpm | `./run`                          |
| `q lua hello`     | LuaJIT script with StyLua config      | `luajit main.lua`                |

Language aliases: `c++`, `cxx`, `csharp`, `golang`, `javascript`, `typescript`.
Without `:<template>` the language's default template is used.

```
q help                 list all languages and templates (also -h, --help)
q cs help              list the templates of one language
quick config           create the config file if missing, print its path
quick --version
```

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

### TypeScript

Node runs `.ts` files directly, so `./build` only installs the dependencies
and checks types with tsc. Syntax that needs compiling, such as `enum` and
`namespace`, is rejected by the type checker.

```sh
./run                  # run
./build                # install the dependencies, check types
./run test             # node --test, finds *.test.ts files
pnpm dev               # run and restart on file changes
```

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
| `lua`      | LuaJIT, StyLua                                              |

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
