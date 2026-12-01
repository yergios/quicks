package main

import (
	"bytes"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// useConfigDir points configPath at an empty temporary folder on every OS
// and clears $VISUAL and $EDITOR, so no editor is configured
func useConfigDir(t *testing.T) string {
	t.Helper()
	dir := t.TempDir()
	t.Setenv("XDG_CONFIG_HOME", dir)
	t.Setenv("AppData", dir)
	t.Setenv("VISUAL", "")
	t.Setenv("EDITOR", "")
	return dir
}

func runQuick(args ...string) (code int, stdout, stderr string) {
	var out, errOut bytes.Buffer
	code = run(args, &out, &errOut)
	return code, out.String(), errOut.String()
}

func TestRunHelp(t *testing.T) {
	for _, args := range [][]string{{"help"}, {"-h"}, {"--help"}} {
		code, out, _ := runQuick(args...)
		if code != 0 || !strings.Contains(out, "Usage:") || !strings.Contains(out, "cs:file") {
			t.Errorf("%v: code %d, output %q", args, code, out)
		}
	}
	code, out, _ := runQuick("c++", "--help")
	if code != 0 || !strings.Contains(out, "cpp:app") || strings.Contains(out, "cs:app") {
		t.Errorf("c++ --help: code %d, output %q", code, out)
	}
	if code, _, errOut := runQuick(); code != 2 || !strings.Contains(errOut, "Usage:") {
		t.Errorf("no arguments: code %d", code)
	}
}

func TestRunErrors(t *testing.T) {
	useConfigDir(t)
	tests := [][]string{
		{"rust", "x"},
		{"cs:nope", "x"},
		{"c"},
		{"c", "a", "b"},
		{"c", "a/help"},
		{"init", "fish"},
		{"--shell", "cmd", "c", "x"},
	}
	for _, args := range tests {
		if code, out, _ := runQuick(args...); code == 0 || out != "" {
			t.Errorf("%v: code %d, stdout %q", args, code, out)
		}
	}
}

// In shell mode the shell runs stdout, so it must hold only the script
func TestRunShellMode(t *testing.T) {
	useConfigDir(t)
	dir := filepath.Join(t.TempDir(), "proj")
	code, out, errOut := runQuick("--shell", "posix", "go", dir)
	if code != 0 || out != "cd -- "+posixQuote(dir)+"\n" || !strings.Contains(errOut, "Created") {
		t.Errorf("code %d, stdout %q, stderr %q", code, out, errOut)
	}
	if code, out, _ := runQuick("--shell", "pwsh", "help"); code != 0 || out != "" {
		t.Errorf("help in shell mode: code %d, stdout %q", code, out)
	}
}

// A project named -R must not reach the editor as an option
func TestRunDashName(t *testing.T) {
	dir := useConfigDir(t)
	if err := os.MkdirAll(filepath.Join(dir, "quick"), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, "quick", "config"), []byte("editor = ed\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	t.Chdir(dir)
	_, out, _ := runQuick("--shell", "posix", "cs:file", "./-R")
	want := " 'ed' " + posixQuote("."+string(filepath.Separator)+"-R.cs") + "\n"
	if !strings.HasSuffix(out, want) {
		t.Errorf("script = %q, want it to end in %q", out, want)
	}
}

func TestRunConfig(t *testing.T) {
	dir := useConfigDir(t)
	code, out, _ := runQuick("config")
	path := strings.TrimSpace(out)
	if code != 0 || !strings.HasPrefix(path, dir) {
		t.Fatalf("code %d, path %q", code, path)
	}
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := parseConf(string(data), configKeys...); err != nil {
		t.Errorf("the default config does not parse: %v", err)
	}
	// A second run keeps the file
	os.WriteFile(path, []byte("author = me\n"), 0o644)
	runQuick("config")
	if data, _ := os.ReadFile(path); string(data) != "author = me\n" {
		t.Error("quick config overwrote an existing file")
	}
}
