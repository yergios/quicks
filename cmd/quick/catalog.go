package main

import (
	"fmt"
	"io/fs"
	"path"
	"slices"
	"strings"
)

// A language is a folder templates/<id>/ with a language.conf, holding one
// folder per template.
type language struct {
	id        string
	name      string
	aliases   []string
	templates []*template // the default first, then by name
}

// A template is a folder of files copied into the new project, plus a
// template.conf that is not copied.
type template struct {
	name        string
	description string
	entry       string // file opened in the editor, may contain placeholders
	isDefault   bool
	dir         string // path inside the embedded file system
}

func loadLanguages(fsys fs.FS) ([]*language, error) {
	entries, err := fs.ReadDir(fsys, "templates")
	if err != nil {
		return nil, err
	}
	var langs []*language
	owner := make(map[string]string) // language id or alias -> language id
	for _, entry := range entries {
		if !entry.IsDir() {
			continue
		}
		lang, err := loadLanguage(fsys, entry.Name())
		if err != nil {
			return nil, err
		}
		for _, name := range append([]string{lang.id}, lang.aliases...) {
			if other, taken := owner[name]; taken {
				return nil, fmt.Errorf("%q names both %s and %s", name, other, lang.id)
			}
			owner[name] = lang.id
		}
		langs = append(langs, lang)
	}
	return langs, nil
}

func loadLanguage(fsys fs.FS, id string) (*language, error) {
	dir := path.Join("templates", id)
	values, err := readConf(fsys, path.Join(dir, "language.conf"), "name", "aliases")
	if err != nil {
		return nil, err
	}
	lang := &language{id: id, name: values["name"]}
	if lang.name == "" {
		lang.name = id
	}
	for _, alias := range strings.Split(values["aliases"], ",") {
		if alias = strings.ToLower(strings.TrimSpace(alias)); alias != "" {
			lang.aliases = append(lang.aliases, alias)
		}
	}

	entries, err := fs.ReadDir(fsys, dir)
	if err != nil {
		return nil, err
	}
	defaults := 0
	for _, entry := range entries {
		if !entry.IsDir() {
			continue
		}
		t, err := loadTemplate(fsys, path.Join(dir, entry.Name()))
		if err != nil {
			return nil, err
		}
		if t.isDefault {
			defaults++
		}
		lang.templates = append(lang.templates, t)
	}
	if defaults != 1 {
		return nil, fmt.Errorf("%s: needs exactly one default template, has %d", dir, defaults)
	}
	// ReadDir sorts by name, the stable sort keeps that order after the default
	slices.SortStableFunc(lang.templates, func(a, b *template) int {
		if a.isDefault == b.isDefault {
			return 0
		}
		if a.isDefault {
			return -1
		}
		return 1
	})
	return lang, nil
}

func loadTemplate(fsys fs.FS, dir string) (*template, error) {
	file := path.Join(dir, "template.conf")
	values, err := readConf(fsys, file, "description", "default", "entry")
	if err != nil {
		return nil, err
	}
	t := &template{
		name:        path.Base(dir),
		description: values["description"],
		entry:       values["entry"],
		dir:         dir,
	}
	if t.entry == "" {
		return nil, fmt.Errorf("%s: entry is missing", file)
	}
	switch values["default"] {
	case "", "false":
	case "true":
		t.isDefault = true
	default:
		return nil, fmt.Errorf("%s: default must be true or false", file)
	}
	return t, nil
}

func readConf(fsys fs.FS, file string, keys ...string) (map[string]string, error) {
	data, err := fs.ReadFile(fsys, file)
	if err != nil {
		return nil, err
	}
	values, err := parseConf(string(data), keys...)
	if err != nil {
		return nil, fmt.Errorf("%s: %w", file, err)
	}
	return values, nil
}

// findLanguage matches the id or an alias, ignoring case
func findLanguage(langs []*language, name string) *language {
	name = strings.ToLower(name)
	for _, lang := range langs {
		if lang.id == name || slices.Contains(lang.aliases, name) {
			return lang
		}
	}
	return nil
}

// findTemplate returns the default template for an empty name
func findTemplate(lang *language, name string) *template {
	if name == "" {
		return lang.templates[0]
	}
	name = strings.ToLower(name)
	for _, t := range lang.templates {
		if t.name == name {
			return t
		}
	}
	return nil
}
