# Runs with bash or zsh: q must create the project, start the editor inside it
# with editor_env set, and leave the shell in the project.
set -eu

work="$(mktemp -d)"
export XDG_CONFIG_HOME="$work/config" STUB_OUT="$work/stub.out" APP=outer
mkdir -p "$XDG_CONFIG_HOME/quick"
printf '%s\n' 'echo "$(pwd -P)|$1|$APP" > "$STUB_OUT"' > "$work/stub.sh"
printf 'editor = sh %s\neditor_env = APP=inner\n' "$work/stub.sh" > "$XDG_CONFIG_HOME/quick/config"

eval "$(quick init bash)"
cd "$work"
q go "./it's here"

want="$(cd "$work/it's here" && pwd -P)"
if [ "$(pwd -P)" != "$want" ]; then
  echo "the shell is in $(pwd -P), want $want"
  exit 1
fi
if [ "$(cat "$STUB_OUT")" != "$want|main.go|inner" ]; then
  echo "the editor saw: $(cat "$STUB_OUT")"
  exit 1
fi
if [ "$APP" != outer ]; then
  echo "editor_env leaked into the shell: APP=$APP"
  exit 1
fi
echo "q works"
