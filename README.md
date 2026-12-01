# quicks

Start a small project from a template with one command. It copies the template,
names the files after your project and opens the result in your editor.

## Cheatsheet

```
quick <language> <name>
```

| Create                | You get                                  | Then, inside the project                 |
| --------------------- | ---------------------------------------- | ---------------------------------------- |
| `quick c hello`       | C99 project with Lua build scripts       | `lua build.lua && lua run.lua`           |
| `quick cpp hello`     | C++20 project with the same scripts      | `lua build.lua && lua run.lua`           |
| `quick cs hello`      | .NET 10 solution with `src/Hello/`       | `dotnet run --project src/Hello`         |
| `quick cs-file hello` | Single runnable `hello.cs`               | `dotnet run hello.cs`                    |
| `quick ts hello`      | TypeScript project                       | `pnpm install && pnpm dev`               |
| `quick astro "Hello"` | Astro site with Tailwind, Biome, sitemap | `pnpm install`, then see [below](#astro) |

### Names and paths

```sh
quick c hello                 # ./hello
quick cs katas/expr-trees     # ./katas/expr-trees, project ExprTrees
quick astro "My Site"         # ./my-site, domain mysite.com
```

- Only the last part of a path is the project name, the rest are parent directories
- Absolute paths and `..` are rejected
- An existing directory is never overwritten

### C and C++

```sh
lua build.lua                 # debug build with AddressSanitizer (gcc/g++)
lua build.lua release         # optimized build
lua run.lua [args...]         # run the debug build
lua run.lua release [args...] # run the release build
```

On Windows, `cl` is used when it is on the `PATH`.

### Astro

pnpm blocks dependency install scripts by default. Approve `esbuild` and `sharp`
once in each new site:

```sh
pnpm install
pnpm approve-builds
pnpm dev
```

## Install

You need Lua 5.2 or newer. Clone the repo anywhere, templates are read from next
to `quick.lua`.

```sh
git clone https://github.com/yergios/quicks.git ~/quicks
```

Linux and macOS, in `~/.zshrc` or `~/.bashrc`:

```sh
alias quick='lua ~/quicks/quick.lua'
```

Windows, in your PowerShell `$PROFILE`:

```powershell
function quick { lua "$HOME\quicks\quick.lua" @args }
```

With the Windows command above, clone into `$HOME\quicks`.

Each language also needs its own toolchain:

| Language        | Needs                   |
| --------------- | ----------------------- |
| `c`, `cpp`      | gcc and g++, or MSVC    |
| `cs`, `cs-file` | .NET 10 SDK             |
| `ts`            | Node.js and pnpm        |
| `astro`         | Node.js 22.12+ and pnpm |

## Configuration

Both are optional environment variables.

| Variable        | Effect                               | Default                                                        |
| --------------- | ------------------------------------ | -------------------------------------------------------------- |
| `QUICKS_DIR`    | Where new projects are created       | Current directory                                              |
| `QUICKS_EDITOR` | Command used to open the new project | `NVIM_APPNAME=nvim-lazy nvim` (Linux, macOS), `nvim` (Windows) |

`QUICKS_DIR` must already exist. Set `QUICKS_EDITOR=nvim` to use your regular
Neovim config.

## License

[MIT](LICENSE)
