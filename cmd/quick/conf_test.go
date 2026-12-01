package main

import (
	"maps"
	"path/filepath"
	"strings"
	"testing"
)

func TestParseConf(t *testing.T) {
	text := "\uFEFF# comment\r\n\r\n  name = C++ \r\naliases= c++, cxx\nempty =\n"
	got, err := parseConf(text, "name", "aliases", "empty")
	if err != nil {
		t.Fatal(err)
	}
	want := map[string]string{"name": "C++", "aliases": "c++, cxx", "empty": ""}
	if !maps.Equal(got, want) {
		t.Fatalf("got %q, want %q", got, want)
	}
}

func TestParseConfErrors(t *testing.T) {
	tests := map[string]string{
		"a = 1\nb = 2\n":      `line 2: unknown key "b"`,
		"a = 1\na = 2\n":      `line 2: "a" is set twice`,
		"# fine\njust text\n": "line 2: expected key = value",
	}
	for text, want := range tests {
		_, err := parseConf(text, "a")
		if err == nil || !strings.Contains(err.Error(), want) {
			t.Errorf("parseConf(%q) error = %v, want %q", text, err, want)
		}
	}
}

func TestNewConfig(t *testing.T) {
	t.Setenv("VISUAL", "")
	t.Setenv("EDITOR", "vim -p")
	cfg, err := newConfig(map[string]string{
		"editor_env":       "NVIM_APPNAME=lazy A_1=x=y",
		"go_module_prefix": "github.com/me/",
	})
	if err != nil {
		t.Fatal(err)
	}
	if strings.Join(cfg.editor, " ") != "vim -p" {
		t.Errorf("editor = %q, want $EDITOR", cfg.editor)
	}
	if strings.Join(cfg.editorEnv, " ") != "NVIM_APPNAME=lazy A_1=x=y" {
		t.Errorf("editorEnv = %q", cfg.editorEnv)
	}
	if cfg.goModulePrefix != "github.com/me" {
		t.Errorf("goModulePrefix = %q", cfg.goModulePrefix)
	}

	t.Setenv("VISUAL", "code --wait")
	editors := []struct{ value, want string }{
		{"", "code --wait"}, // $VISUAL before $EDITOR
		{"nvim", "nvim"},    // the config value first
	}
	for _, tt := range editors {
		cfg, err := newConfig(map[string]string{"editor": tt.value})
		if err != nil || strings.Join(cfg.editor, " ") != tt.want {
			t.Errorf("editor %q: got %q, %v, want %q", tt.value, cfg.editor, err, tt.want)
		}
	}

	cfg, err = newConfig(map[string]string{"editor": "./bin/ed -x"})
	if err != nil || len(cfg.editor) != 2 || !filepath.IsAbs(cfg.editor[0]) || cfg.editor[1] != "-x" {
		t.Errorf("editor = %q, %v, want the relative path made absolute", cfg.editor, err)
	}

	for _, values := range []map[string]string{
		{"editor_env": "NOEQUALS"},
		{"editor_env": "1A=x"},
		{"editor_env": "A-B=x"},
		{"editor_env": "A=1 A=2"},
		{"root": "relative/dir"},
	} {
		if _, err := newConfig(values); err == nil {
			t.Errorf("newConfig(%q) succeeded, want an error", values)
		}
	}
}
