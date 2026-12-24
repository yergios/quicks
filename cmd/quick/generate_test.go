package main

import (
	"io/fs"
	"os"
	"os/exec"
	"path"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
	"testing/fstest"
	"time"
	"unicode"

	"github.com/yergios/quicks"
)

func TestNameForms(t *testing.T) {
	tests := []struct{ in, pascal, kebab string }{
		{"hello", "Hello", "hello"},
		{"expr-trees", "ExprTrees", "expr-trees"},
		{"My Tool_v2", "MyToolV2", "my-tool-v2"},
		{"camelCase", "CamelCase", "camelcase"},
		{"3d-engine", "_3dEngine", "3d-engine"},
		{"--x--", "X", "x"},
		{"%%", "App", "app"},
		{"café", "Café", "caf"},
	}
	for _, tt := range tests {
		if got := pascalCase(tt.in); got != tt.pascal {
			t.Errorf("pascalCase(%q) = %q, want %q", tt.in, got, tt.pascal)
		}
		if got := kebabCase(tt.in); got != tt.kebab {
			t.Errorf("kebabCase(%q) = %q, want %q", tt.in, got, tt.kebab)
		}
	}
}

func TestRender(t *testing.T) {
	vars := map[string]string{"name": "a%b$1"}
	got, err := render("{{name}} {{0}} {{Name}} {{name}}", vars)
	if err != nil || got != "a%b$1 {{0}} {{Name}} a%b$1" {
		t.Errorf("render = %q, %v", got, err)
	}
	if _, err := render("{{nmae}}", vars); err == nil {
		t.Error("render accepted an unknown placeholder")
	}
	got, err = renderPath("vendor.tmpl/x/{{name}}.tmpl.c/go.mod.tmpl", vars)
	if err != nil || got != "vendor/x/a%b$1.tmpl.c/go.mod" {
		t.Errorf("renderPath = %q, %v", got, err)
	}
}

func TestResolveTarget(t *testing.T) {
	cwd, _ := os.Getwd()
	home, _ := os.UserHomeDir()
	root := filepath.Join(t.TempDir(), "root")
	abs := filepath.Join(t.TempDir(), "abs")

	tests := []struct{ arg, root, want string }{
		{"hello", root, filepath.Join(root, "hello")},
		{"a/b/hello", root, filepath.Join(root, "a", "b", "hello")},
		{"hello", "", filepath.Join(cwd, "hello")},
		{"./hello", root, filepath.Join(cwd, "hello")},
		{"../hello", root, filepath.Join(filepath.Dir(cwd), "hello")},
		{".hidden", root, filepath.Join(root, ".hidden")},
		{"~/hello", root, filepath.Join(home, "hello")},
		{"~hello", root, filepath.Join(root, "~hello")},
		{abs, root, abs},
	}
	if runtime.GOOS == "windows" {
		tests = append(tests,
			struct{ arg, root, want string }{`.\hello`, root, filepath.Join(cwd, "hello")},
			struct{ arg, root, want string }{`~\hello`, root, filepath.Join(home, "hello")},
		)
	}
	for _, tt := range tests {
		got, err := resolveTarget(tt.arg, tt.root)
		if err != nil || got != tt.want {
			t.Errorf("resolveTarget(%q, %q) = %q, %v, want %q", tt.arg, tt.root, got, err, tt.want)
		}
	}

	if runtime.GOOS == "windows" {
		for _, arg := range []string{`C:hello`, `\hello`, `/hello`} {
			if _, err := resolveTarget(arg, root); err == nil {
				t.Errorf("resolveTarget(%q) succeeded, want a drive-relative error", arg)
			}
		}
	}
}

// Every template must generate a complete project: all files renamed, all
// placeholders filled, dotfiles included and the entry file present.
func TestGenerateAllTemplates(t *testing.T) {
	langs, err := loadLanguages(quicks.Templates)
	if err != nil {
		t.Fatal(err)
	}
	cfg := config{author: "Test Author", goModulePrefix: "example.com/me"}
	for _, lang := range langs {
		for _, tmpl := range lang.templates {
			t.Run(lang.id+":"+tmpl.name, func(t *testing.T) {
				dir := filepath.Join(t.TempDir(), "My Project")
				vars := templateVars("My Project", cfg, time.Now())
				entry, err := generate(quicks.Templates, tmpl, dir, vars)
				if err != nil {
					t.Fatal(err)
				}
				if _, err := os.Stat(filepath.Join(dir, entry)); err != nil {
					t.Errorf("entry file: %v", err)
				}

				want := 0
				err = fs.WalkDir(quicks.Templates, tmpl.dir, func(p string, d fs.DirEntry, err error) error {
					if err == nil && !d.IsDir() && path.Base(p) != "template.conf" {
						want++
					}
					return err
				})
				if err != nil {
					t.Fatal(err)
				}
				got := 0
				err = filepath.WalkDir(dir, func(p string, d fs.DirEntry, err error) error {
					if err != nil || d.IsDir() {
						return err
					}
					got++
					data, err := os.ReadFile(p)
					if err != nil {
						return err
					}
					for _, text := range []string{p, string(data)} {
						if placeholderPattern.MatchString(text) {
							t.Errorf("%s: unfilled placeholder", p)
						}
					}
					if strings.Contains(p, ".tmpl") || filepath.Base(p) == "template.conf" {
						t.Errorf("%s: should not be in the project", p)
					}
					return nil
				})
				if err != nil {
					t.Fatal(err)
				}
				if got != want {
					t.Errorf("generated %d files, the template has %d", got, want)
				}

				if _, err := generate(quicks.Templates, tmpl, dir, vars); err == nil {
					t.Error("generating into an existing folder succeeded")
				}
			})
		}
	}
}

// Only .json and .html files escape the values, each in its own way
func TestGenerateEscapesValues(t *testing.T) {
	fsys := fstest.MapFS{
		"t/a.html": {Data: []byte("<title>{{name}}</title>")},
		"t/a.json": {Data: []byte(`{"name": "{{name}}"}`)},
		"t/a.txt":  {Data: []byte("{{name}}")},
	}
	dir := filepath.Join(t.TempDir(), "p")
	vars := map[string]string{"name": `R&D "x"`}
	if _, err := generate(fsys, &template{entry: "a.txt", dir: "t"}, dir, vars); err != nil {
		t.Fatal(err)
	}
	for name, want := range map[string]string{
		"a.html": "<title>R&amp;D &#34;x&#34;</title>",
		"a.json": `{"name": "R\u0026D \"x\""}`,
		"a.txt":  `R&D "x"`,
	} {
		got, err := os.ReadFile(filepath.Join(dir, name))
		if err != nil {
			t.Fatal(err)
		}
		if string(got) != want {
			t.Errorf("%s = %s, want %s", name, got, want)
		}
	}
}

func TestGenerateMakesScriptsExecutable(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("Windows has no execute bits")
	}
	fsys := fstest.MapFS{
		"t/run":           {Data: []byte("#!/bin/sh\necho hi\n")},
		"t/main.c":        {Data: []byte("int main(void) { return 0; }\n// #!\n")},
		"t/template.conf": {Data: []byte("entry = main.c\n")},
	}
	dir := filepath.Join(t.TempDir(), "p")
	if _, err := generate(fsys, &template{entry: "main.c", dir: "t"}, dir, nil); err != nil {
		t.Fatal(err)
	}
	for name, want := range map[string]bool{"run": true, "main.c": false} {
		info, err := os.Stat(filepath.Join(dir, name))
		if err != nil {
			t.Fatal(err)
		}
		if got := info.Mode()&0o111 != 0; got != want {
			t.Errorf("%s: executable is %v, want %v", name, got, want)
		}
	}
}

// go install downloads the module as a zip, which leaves out nested go.mod
// files, nested vendor/ folders and some file name characters. A template file
// that breaks these rules would silently go missing for installed binaries.
func TestTemplatesFitInModuleZip(t *testing.T) {
	const allowed = "!#$%&()+,-.=@[]^_{}~ "
	fs.WalkDir(quicks.Templates, "templates", func(p string, d fs.DirEntry, err error) error {
		if err != nil {
			t.Fatal(err)
		}
		name := d.Name()
		if name == "go.mod" || d.IsDir() && name == "vendor" {
			t.Errorf("%s: add a .tmpl suffix, Go modules cannot carry this name", p)
		}
		for _, r := range name {
			ascii := r >= 'a' && r <= 'z' || r >= 'A' && r <= 'Z' || r >= '0' && r <= '9' || strings.ContainsRune(allowed, r)
			if r < 0x80 && !ascii || r >= 0x80 && !unicode.IsLetter(r) {
				t.Errorf("%s: %q is not allowed in Go module file names", p, r)
			}
		}
		return nil
	})
}

// go:embed takes every file under templates/, tracked or not, so a leftover
// node_modules or lockfile from trying a template would end up in every
// project made by a locally built quick.
func TestEmbeddedFilesAreTracked(t *testing.T) {
	out, err := exec.Command("git", "-C", "../..", "ls-files", "-z", "templates").Output()
	if err != nil {
		t.Skip("not a git checkout")
	}
	tracked := make(map[string]bool)
	for _, file := range strings.Split(string(out), "\x00") {
		tracked[file] = true
	}
	fs.WalkDir(quicks.Templates, "templates", func(p string, d fs.DirEntry, err error) error {
		if err == nil && !d.IsDir() && !tracked[p] {
			t.Errorf("%s is embedded but not tracked by git", p)
		}
		return err
	})
}

// syl.h is the author's own header, copied from its upstream repo into both
// templates. Editing one copy and not the other would make C and C++ projects
// quietly differ.
func TestSylCopiesMatch(t *testing.T) {
	c, err := fs.ReadFile(quicks.Templates, "templates/c/app/vendor.tmpl/syl/syl.h")
	if err != nil {
		t.Fatal(err)
	}
	cpp, err := fs.ReadFile(quicks.Templates, "templates/cpp/app/vendor.tmpl/syl/syl.h")
	if err != nil {
		t.Fatal(err)
	}
	if string(c) != string(cpp) {
		t.Error("the c and cpp templates have different copies of syl.h")
	}
}
