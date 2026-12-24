#!/usr/bin/env bash
# Generates every template and checks that its own files pass the formatters
# its config sets up. ci.yml pins each formatter to the version the editor
# uses, as their output changes between versions.
set -euo pipefail

work="$(mktemp -d)"

# An empty config and no editor, so a developer's own config cannot open one
export XDG_CONFIG_HOME="$work/config" VISUAL="" EDITOR=""

# The templates' own files stay within the 80 columns their .editorconfig
# sets. No formatter wraps scripts, comments or XML, so this checks them all,
# vendor/ aside. A tab counts as 4, the Go template's tab_width.
long="$(
  git ls-files -z templates ':!templates/*/*/vendor.tmpl/*' |
    xargs -0 awk '{ line = $0; gsub(/\t/, "    ", line) }
      length(line) > 80 { print FILENAME ":" FNR }'
)"
if [ -n "$long" ]; then
  echo "lines over 80 columns:"
  echo "$long"
  exit 1
fi

for lang in c cpp cs cs:file go js ts lua web; do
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
    # No package.json to pin biome in, so the version is the one its biome.json
    # names
    web) pnpm dlx @biomejs/biome@2.6.9 format . ;;
  esac
  echo "$lang: formatted"
done
