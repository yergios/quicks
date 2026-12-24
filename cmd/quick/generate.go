package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"html"
	"io/fs"
	"os"
	"path"
	"path/filepath"
	"regexp"
	"runtime"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"
)

// Only lowercase names match, so other double braces such as C's {{0}} are
// left alone.
var placeholderPattern = regexp.MustCompile(`\{\{([a-z_]+)\}\}`)

func templateVars(name string, cfg config, now time.Time) map[string]string {
	kebab := kebabCase(name)
	module := kebab
	if cfg.goModulePrefix != "" {
		module = cfg.goModulePrefix + "/" + kebab
	}
	return map[string]string{
		"name":        name,
		"name_pascal": pascalCase(name),
		"name_kebab":  kebab,
		"author":      cfg.author,
		"date":        now.Format(time.DateOnly),
		"go_module":   module,
	}
}

// render fails on an unknown placeholder, so a typo in a template is caught by
// the tests instead of ending up in a project.
func render(text string, vars map[string]string) (string, error) {
	unknown := ""
	out := placeholderPattern.ReplaceAllStringFunc(text, func(match string) string {
		value, ok := vars[match[2:len(match)-2]]
		if !ok {
			unknown = match
			return match
		}
		return value
	})
	if unknown != "" {
		return "", fmt.Errorf("unknown placeholder %s", unknown)
	}
	return out, nil
}

// jsonEscaped escapes the values for use inside JSON strings, which is where
// every placeholder in the .json templates sits. An author such as
// Jane "JJ" Doe would otherwise break package.json.
func jsonEscaped(vars map[string]string) map[string]string {
	escaped := make(map[string]string, len(vars))
	for key, value := range vars {
		quoted, _ := json.Marshal(value)
		escaped[key] = string(quoted[1 : len(quoted)-1])
	}
	return escaped
}

// htmlEscaped escapes the values for use in HTML, where a project named R&D
// would otherwise put a bare & into the page title.
func htmlEscaped(vars map[string]string) map[string]string {
	escaped := make(map[string]string, len(vars))
	for key, value := range vars {
		escaped[key] = html.EscapeString(value)
	}
	return escaped
}

// renderPath also removes a .tmpl suffix from each name. Go modules cannot
// carry a nested go.mod or files under a nested vendor/ folder, so templates
// store them as go.mod.tmpl and vendor.tmpl/.
func renderPath(p string, vars map[string]string) (string, error) {
	p, err := render(p, vars)
	if err != nil {
		return "", err
	}
	parts := strings.Split(p, "/")
	for i, part := range parts {
		parts[i] = strings.TrimSuffix(part, ".tmpl")
	}
	return path.Join(parts...), nil
}

// pascalCase turns "expr-trees" into "ExprTrees" for C# project and namespace
// names. Letters after the first of each word keep their case.
func pascalCase(s string) string {
	var b strings.Builder
	words := strings.FieldsFunc(s, func(r rune) bool {
		return !unicode.IsLetter(r) && !unicode.IsDigit(r)
	})
	for _, word := range words {
		r, size := utf8.DecodeRuneInString(word)
		b.WriteRune(unicode.ToUpper(r))
		b.WriteString(word[size:])
	}
	out := b.String()
	if out == "" {
		return "App"
	}
	// An identifier cannot start with a digit
	if r, _ := utf8.DecodeRuneInString(out); unicode.IsDigit(r) {
		out = "_" + out
	}
	return out
}

// kebabCase turns "My Tool" into "my-tool" for npm package names and Go module
// paths, which only allow lowercase ASCII.
func kebabCase(s string) string {
	var b strings.Builder
	dash := false
	for _, r := range strings.ToLower(s) {
		if r >= 'a' && r <= 'z' || r >= '0' && r <= '9' {
			if dash && b.Len() > 0 {
				b.WriteByte('-')
			}
			dash = false
			b.WriteRune(r)
		} else {
			dash = true
		}
	}
	if b.Len() == 0 {
		return "app"
	}
	return b.String()
}

// resolveTarget turns the name or path argument into the project folder:
// absolute paths and ~ as given, ./ and ../ from the current folder, anything
// else under root (or the current folder when root is empty).
func resolveTarget(arg, root string) (string, error) {
	if arg == "" {
		return "", errors.New("the project name is empty")
	}
	p, err := expandHome(arg)
	if err != nil {
		return "", err
	}
	switch {
	case filepath.IsAbs(p):
	case runtime.GOOS == "windows" && (filepath.VolumeName(p) != "" || os.IsPathSeparator(p[0])):
		// C:dir and \dir depend on the current folder of a drive
		return "", fmt.Errorf("%s is relative to a drive, use a full path such as C:\\dir", arg)
	case isDotRelative(p):
	case root != "":
		p = filepath.Join(root, p)
	}
	return filepath.Abs(p)
}

func isDotRelative(p string) bool {
	rest, ok := strings.CutPrefix(p, ".")
	if !ok {
		return false
	}
	rest = strings.TrimPrefix(rest, ".")
	return rest == "" || os.IsPathSeparator(rest[0])
}

// generate creates dir from the template and returns the entry file relative
// to dir. An existing dir is an error, so a project is never overwritten.
func generate(fsys fs.FS, t *template, dir string, vars map[string]string) (string, error) {
	entry, err := renderPath(t.entry, vars)
	if err != nil {
		return "", err
	}
	if err := os.MkdirAll(filepath.Dir(dir), 0o755); err != nil {
		return "", err
	}
	if err := os.Mkdir(dir, 0o755); err != nil {
		if errors.Is(err, fs.ErrExist) {
			return "", fmt.Errorf("%s already exists", dir)
		}
		return "", err
	}

	err = fs.WalkDir(fsys, t.dir, func(p string, d fs.DirEntry, err error) error {
		if err != nil || p == t.dir {
			return err
		}
		rel := strings.TrimPrefix(p, t.dir+"/")
		if rel == "template.conf" {
			return nil
		}
		out, err := renderPath(rel, vars)
		if err != nil {
			return fmt.Errorf("%s: %w", p, err)
		}
		target := filepath.Join(dir, filepath.FromSlash(out))
		if d.IsDir() {
			return os.Mkdir(target, 0o755)
		}
		data, err := fs.ReadFile(fsys, p)
		if err != nil {
			return err
		}
		fileVars := vars
		switch path.Ext(out) {
		case ".json":
			fileVars = jsonEscaped(vars)
		case ".html":
			fileVars = htmlEscaped(vars)
		}
		text, err := render(string(data), fileVars)
		if err != nil {
			return fmt.Errorf("%s: %w", p, err)
		}
		// embed keeps no file modes, a shebang is what marks a script.
		// Windows ignores the execute bits.
		mode := fs.FileMode(0o644)
		if strings.HasPrefix(text, "#!") {
			mode = 0o755
		}
		return os.WriteFile(target, []byte(text), mode)
	})
	if err != nil {
		// Do not leave a half-made project behind
		os.RemoveAll(dir)
		return "", err
	}
	return filepath.FromSlash(entry), nil
}
