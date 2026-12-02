#!/usr/bin/env bash
# Generates every template and checks that its own files pass the formatters
# its config sets up. ci.yml pins each formatter to the version the editor
# uses, as their output changes between versions.
set -euo pipefail

work="$(mktemp -d)"

# An empty config and no editor, so a developer's own config cannot open one
export XDG_CONFIG_HOME="$work/config" VISUAL="" EDITOR=""

for lang in c cpp cs cs:file go js ts lua; do
  dir="$work/${lang/:/-}/hello"
  quick "$lang" "$dir" >/dev/null
  cd "$dir"
  # shfmt reads its style from .editorconfig
  shfmt -d build run
  case $lang in
    # src/ only, vendor/ keeps the style it came with
    c) clang-format --dry-run --Werror src/*.c ;;
    cpp) clang-format --dry-run --Werror src/*.cpp ;;
    # The C# files only: csharpier also formats the MSBuild XML, which the
    # editor does not run it on
    cs) csharpier check src/*/*.cs ;;
    cs:file) csharpier check ./*.cs ;;
    go)
      for tool in gofumpt goimports; do
        out="$($tool -l .)"
        if [ -n "$out" ]; then
          echo "go: $tool would change: $out"
          exit 1
        fi
      done
      ;;
    js | ts)
      # pnpm refuses to make a lockfile when CI=true unless told it may
      pnpm install --no-frozen-lockfile >/dev/null
      pnpm exec biome format .
      ;;
    lua) stylua --check . ;;
  esac
  echo "$lang: formatted"
done
