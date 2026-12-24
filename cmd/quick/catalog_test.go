package main

import (
	"testing"
	"testing/fstest"

	"github.com/yergios/quicks"
)

func TestEmbeddedTemplates(t *testing.T) {
	langs, err := loadLanguages(quicks.Templates)
	if err != nil {
		t.Fatal(err)
	}
	want := []string{"c", "cpp", "cs", "go", "js", "lua", "ts", "web"}
	if len(langs) != len(want) {
		t.Fatalf("got %d languages, want %d", len(langs), len(want))
	}
	for i, lang := range langs {
		if lang.id != want[i] {
			t.Errorf("language %d = %s, want %s", i, lang.id, want[i])
		}
		if !lang.templates[0].isDefault {
			t.Errorf("%s: the default template is not listed first", lang.id)
		}
	}

	for _, name := range []string{"C++", "csharp", "GOLANG", "js"} {
		if findLanguage(langs, name) == nil {
			t.Errorf("findLanguage(%q) = nil", name)
		}
	}
	cs := findLanguage(langs, "cs")
	if findTemplate(cs, "") != cs.templates[0] || findTemplate(cs, "file") == nil || findTemplate(cs, "nope") != nil {
		t.Error("findTemplate does not pick the default, a named or no template")
	}
}

func TestLoadLanguagesErrors(t *testing.T) {
	conf := func(s string) *fstest.MapFile { return &fstest.MapFile{Data: []byte(s)} }
	tests := map[string]fstest.MapFS{
		"no default": {
			"templates/a/language.conf":   conf("name = A"),
			"templates/a/x/template.conf": conf("entry = x"),
		},
		"two defaults": {
			"templates/a/language.conf":   conf("name = A"),
			"templates/a/x/template.conf": conf("entry = x\ndefault = true"),
			"templates/a/y/template.conf": conf("entry = y\ndefault = true"),
		},
		"alias taken": {
			"templates/a/language.conf":   conf("aliases = b"),
			"templates/a/x/template.conf": conf("entry = x\ndefault = true"),
			"templates/b/language.conf":   conf(""),
			"templates/b/x/template.conf": conf("entry = x\ndefault = true"),
		},
		"no entry": {
			"templates/a/language.conf":   conf(""),
			"templates/a/x/template.conf": conf("default = true"),
		},
		"bad default": {
			"templates/a/language.conf":   conf(""),
			"templates/a/x/template.conf": conf("entry = x\ndefault = yes"),
		},
	}
	for name, fsys := range tests {
		if _, err := loadLanguages(fsys); err == nil {
			t.Errorf("%s: loadLanguages succeeded, want an error", name)
		}
	}
}
