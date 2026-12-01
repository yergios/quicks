package main

import (
	"fmt"
	"strings"
)

// The q function runs whatever quick --shell prints, so the shell itself
// changes into the project and starts the editor. Nothing of quick keeps
// running while you edit, and the shell stays in the project afterwards.
const posixInit = `q() {
  local script
  script="$(command quick --shell posix "$@")" || return
  eval "$script"
}
`

const pwshInit = `function q {
  # Windows consoles decode program output with a legacy code page by default
  $encoding = [Console]::OutputEncoding
  [Console]::OutputEncoding = [Text.Encoding]::UTF8
  # Get-Command skips any PowerShell function or alias named quick
  $quick = Get-Command quick -CommandType Application | Select-Object -First 1
  try { $script = & $quick --shell pwsh @args } finally { [Console]::OutputEncoding = $encoding }
  if ($LASTEXITCODE) { return }
  if ($script) { Invoke-Expression ($script -join "` + "`" + `n") }
}
`

// posixScript is for bash and zsh: cd -- 'dir' && NAME='value' 'editor' 'entry'
func posixScript(dir, entry string, editor, env []string) string {
	var b strings.Builder
	b.WriteString("cd -- " + posixQuote(dir))
	if len(editor) > 0 {
		b.WriteString(" &&")
		for _, pair := range env {
			name, value, _ := strings.Cut(pair, "=")
			b.WriteString(" " + name + "=" + posixQuote(value))
		}
		for _, arg := range append(editor, entry) {
			b.WriteString(" " + posixQuote(arg))
		}
	}
	b.WriteString("\n")
	return b.String()
}

// pwshScript sets the editor's environment variables only while it runs and
// restores the previous values afterwards.
func pwshScript(dir, entry string, editor, env []string) string {
	var b strings.Builder
	fmt.Fprintf(&b, "Set-Location -LiteralPath %s -ErrorAction Stop\n", pwshQuote(dir))
	if len(editor) == 0 {
		return b.String()
	}
	command := "&"
	for _, arg := range append(editor, entry) {
		command += " " + pwshQuote(arg)
	}
	if len(env) == 0 {
		b.WriteString(command + "\n")
		return b.String()
	}
	for i, pair := range env {
		name, _, _ := strings.Cut(pair, "=")
		fmt.Fprintf(&b, "$quickSaved%d = $env:%s\n", i, name)
	}
	b.WriteString("try {\n")
	for _, pair := range env {
		name, value, _ := strings.Cut(pair, "=")
		fmt.Fprintf(&b, "  $env:%s = %s\n", name, pwshQuote(value))
	}
	b.WriteString("  " + command + "\n} finally {\n")
	for i, pair := range env {
		name, _, _ := strings.Cut(pair, "=")
		fmt.Fprintf(&b, "  $env:%s = $quickSaved%d\n", name, i)
	}
	b.WriteString("}\n")
	return b.String()
}

// posixQuote wraps s in single quotes, inside which nothing is special except
// the single quote itself
func posixQuote(s string) string {
	return "'" + strings.ReplaceAll(s, "'", `'\''`) + "'"
}

// pwshQuote doubles single quotes inside a single-quoted string. PowerShell
// also treats the typographic quotes ‘ ’ ‚ ‛ as single quotes.
func pwshQuote(s string) string {
	var b strings.Builder
	b.WriteByte('\'')
	for _, r := range s {
		switch r {
		case '\'', '‘', '’', '‚', '‛':
			b.WriteRune(r)
		}
		b.WriteRune(r)
	}
	b.WriteByte('\'')
	return b.String()
}
