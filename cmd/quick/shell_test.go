package main

import (
	"os/exec"
	"runtime"
	"strings"
	"testing"
)

var awkward = []string{"plain", "it's", "a b", `$HOME`, "`ls`", `back\slash`, "‘curly’", "new\nline", ""}

// The quoting is only right if a real shell gives back the original string
func TestPosixQuote(t *testing.T) {
	// Git's sh on Windows re-parses the command line, so this would test that
	// parsing instead of posixQuote. Windows is covered by the pwsh test.
	if runtime.GOOS == "windows" {
		t.Skip("POSIX quoting is not used on Windows")
	}
	sh, err := exec.LookPath("sh")
	if err != nil {
		t.Skip("no sh")
	}
	for _, s := range awkward {
		out, err := exec.Command(sh, "-c", "printf %s "+posixQuote(s)).Output()
		if err != nil || string(out) != s {
			t.Errorf("sh gave %q, %v for %q", out, err, s)
		}
	}
}

func TestPwshQuote(t *testing.T) {
	pwsh, err := exec.LookPath("pwsh")
	if err != nil {
		t.Skip("no pwsh")
	}
	for _, s := range awkward {
		out, err := exec.Command(pwsh, "-NoProfile", "-Command",
			// Windows consoles write a legacy code page unless told otherwise
			"[Console]::OutputEncoding = [Text.Encoding]::UTF8; [Console]::Out.Write("+pwshQuote(s)+")").Output()
		if err != nil || string(out) != s {
			t.Errorf("pwsh gave %q, %v for %q", out, err, s)
		}
	}
}

func TestScripts(t *testing.T) {
	got := posixScript("/p", "main.go", nil, nil)
	if got != "cd -- '/p'\n" {
		t.Errorf("posixScript without editor = %q", got)
	}
	got = posixScript("/p", "main.go", []string{"nvim", "-p"}, []string{"A=b c"})
	if got != "cd -- '/p' && A='b c' 'nvim' '-p' 'main.go'\n" {
		t.Errorf("posixScript = %q", got)
	}
	got = pwshScript("/p", "main.go", []string{"nvim"}, nil)
	if got != "Set-Location -LiteralPath '/p' -ErrorAction Stop\n& 'nvim' 'main.go'\n" {
		t.Errorf("pwshScript = %q", got)
	}
	got = pwshScript("/p", "main.go", []string{"nvim"}, []string{"A=b"})
	for _, want := range []string{"$quickSaved0 = $env:A", "try {", "$env:A = 'b'", "finally", "$env:A = $quickSaved0"} {
		if !strings.Contains(got, want) {
			t.Errorf("pwshScript is missing %q:\n%s", want, got)
		}
	}
}
