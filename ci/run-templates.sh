#!/usr/bin/env bash
# Generates every template whose toolchain CI has and checks that it prints
# Hello, World!. ci/run-templates.ps1 does the same through the pwsh scripts.
set -euo pipefail

work="$(mktemp -d)"

# An empty config and no editor, so a developer's own config cannot open one
config="$work/config"
if command -v cygpath >/dev/null; then
  config="$(cygpath -w "$config")"
fi
export XDG_CONFIG_HOME="$config" AppData="$config" VISUAL="" EDITOR=""

# check <language> <command...>: generates <language> as "hello" and runs the
# command inside it. Only the last line counts, dotnet may print more.
check() {
  local lang=$1
  shift
  local dir="$work/${lang/:/-}/hello"
  quick "$lang" "$dir" >/dev/null
  local out
  out="$(cd "$dir" && "$@" | tail -n 1 | tr -d '\r')"
  if [ "$out" != "Hello, World!" ]; then
    echo "$lang: expected Hello, World!, got: $out"
    exit 1
  fi
  echo "$lang: ok"
}

# ./run builds the debug binary first, as it is missing
check c ./run
check cpp ./run
check go ./run
check cs ./run
check cs:file ./run
for lang in c cpp go; do
  (cd "$work/$lang/hello" && ./run release && ./build clean && [ ! -e bin ])
done
(cd "$work/cs/hello" && ./run release && ./build clean && [ ! -e src/Hello/bin ])
(cd "$work/cs-file/hello" && ./run release && ./build clean)
(cd "$work/go/hello" && ./run test -count=1 -run .)
# go test only rejects a bad -count if ./run passed it on
out="$(cd "$work/go/hello" && ./run test -count=x 2>&1 || true)"
case $out in
  *'invalid value "x" for flag -count'*) ;;
  *)
    echo "go: ./run test lost its flags, it printed:"
    echo "$out"
    exit 1
    ;;
esac
# A failed build must fail ./run, the first build is piped to stderr. Its own
# project, the shared one is benchmarked later.
(
  quick c "$work/c-broken/hello" >/dev/null
  cd "$work/c-broken/hello"
  echo 'not C' >>src/hello.c
  if ./run 2>/dev/null; then
    echo "c: ./run succeeded with a broken source file"
    exit 1
  fi
)
check js ./run
check ts ./run
# A test file each: ./run test must find it, and ./build must type-check the
# TypeScript one
for lang in js ts; do
  (
    cd "$work/$lang/hello"
    printf 'import test from "node:test";\ntest("ok", () => {});\n' >"a.test.$lang"
    if [ $lang = ts ]; then
      ./build
    fi
    # Captured first: grep -q would close the pipe early and kill node
    out="$(./run test)"
    case $out in
      *"pass 1"*) ;;
      *)
        echo "$lang: ./run test did not run a.test.$lang, it printed:"
        echo "$out"
        exit 1
        ;;
    esac
  )
done
if command -v luajit >/dev/null || command -v lua >/dev/null; then
  check lua ./run
fi

# bench writes its results. profile is only run where it needs no samply,
# which opens a browser and needs extra permissions on Linux and Windows.
langs="c cpp go cs js ts"
if command -v luajit >/dev/null; then
  langs="$langs lua"
fi
for lang in $langs; do
  (
    cd "$work/$lang/hello"
    ./run bench >/dev/null
    set -- results/*-bench.json results/*-bench.md
    if [ ! -f "$1" ] || [ ! -f "$2" ]; then
      echo "$lang: ./run bench wrote no results"
      exit 1
    fi
  )
done
for lang in $langs; do
  case $lang in
    js | ts) report='results/*-profile.cpuprofile' ;;
    lua) report='results/*-profile.txt' ;;
    *) continue ;;
  esac
  (
    cd "$work/$lang/hello"
    ./run profile >/dev/null
    # $report is unquoted on purpose, the glob must match the report
    set -- $report
    if [ ! -f "$1" ]; then
      echo "$lang: ./run profile wrote no report"
      exit 1
    fi
  )
done
# refuse <language> <arguments...>: ./run must fail with these arguments
refuse() {
  local lang=$1
  shift
  # The cd outside the test, a missing folder must not count as a refusal
  cd "$work/${lang/:/-}/hello"
  if ./run "$@" 2>/dev/null; then
    echo "$lang: ./run $* should have failed"
    exit 1
  fi
  cd - >/dev/null
}
refuse c debug bench
refuse c bench x
refuse js bench x
refuse cs:file bench
refuse cs:file profile
# A stub in place of the browser, first on PATH, shows which file ./run opens
quick web "$work/web/hello" >/dev/null
mkdir "$work/stub"
for opener in xdg-open open start; do
  printf '#!/bin/sh\necho "$1" >"%s"\n' "$work/opened" >"$work/stub/$opener"
  chmod +x "$work/stub/$opener"
done
(cd "$work/web/hello" && PATH="$work/stub:$PATH" ./run)
# ./run does not wait for xdg-open
for _ in 1 2 3 4 5; do
  [ -s "$work/opened" ] && break
  sleep 1
done
if [ "$(cat "$work/opened")" != index.html ]; then
  echo "web: ./run did not open index.html"
  exit 1
fi
echo "web: ok"
refuse web release
refuse web test
refuse web bench
echo "bench and profile: ok"
