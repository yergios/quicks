// Command quick creates a project from a template and opens it in an editor.
package main

import (
	"errors"
	"fmt"
	"io"
	"io/fs"
	"os"
	"path/filepath"
	"runtime/debug"
	"strings"
	"time"

	"github.com/yergios/quicks"
)

// Set by the release build with -ldflags "-X main.version=..."
var version = "dev"

const usage = `Usage:
  quick <language>[:<template>] <name|path>   create a project and open it
  quick <language> help                       list the templates of a language
  quick help                                  list all languages and templates
  quick config                                create the config file, print its path
  quick --version                             print the version

A bare name is created under the configured root, ./name under the current
folder. Absolute paths and ~ are used as given.
`

func main() {
	os.Exit(run(os.Args[1:], os.Stdout, os.Stderr))
}

func run(args []string, stdout, stderr io.Writer) int {
	langs, err := loadLanguages(quicks.Templates)
	if err != nil {
		fmt.Fprintln(stderr, "quick: broken templates:", err)
		return 1
	}

	if len(args) == 0 {
		printHelp(stderr, langs)
		return 2
	}
	switch {
	case isHelp(args[0]):
		printHelp(stdout, langs)
		return 0
	case args[0] == "--version":
		fmt.Fprintln(stdout, "quick", versionString())
		return 0
	case args[0] == "config":
		return runConfig(stdout, stderr)
	}
	return runCreate(args, langs, stdout, stderr)
}

func runCreate(args []string, langs []*language, stdout, stderr io.Writer) int {
	langName, templateName, _ := strings.Cut(args[0], ":")
	lang := findLanguage(langs, langName)
	if lang == nil {
		fmt.Fprintf(stderr, "quick: unknown language %q, see quick help\n", langName)
		return 2
	}
	if len(args) == 2 && isHelp(args[1]) {
		printLanguage(stdout, lang)
		return 0
	}
	if len(args) != 2 {
		fmt.Fprint(stderr, usage)
		return 2
	}
	t := findTemplate(lang, templateName)
	if t == nil {
		fmt.Fprintf(stderr, "quick: unknown template %q for %s\n", templateName, lang.name)
		printLanguage(stderr, lang)
		return 2
	}

	cfg, err := loadConfig()
	if err != nil {
		fmt.Fprintln(stderr, "quick:", err)
		return 1
	}
	dir, err := resolveTarget(args[1], cfg.root)
	if err != nil {
		fmt.Fprintln(stderr, "quick:", err)
		return 1
	}
	name := filepath.Base(dir)
	if isHelp(name) {
		fmt.Fprintf(stderr, "quick: %q is reserved and cannot be a project name\n", name)
		return 2
	}
	if _, err := generate(quicks.Templates, t, dir, templateVars(name, cfg, time.Now())); err != nil {
		fmt.Fprintln(stderr, "quick:", err)
		return 1
	}
	fmt.Fprintln(stdout, "Created", dir)
	return 0
}

func runConfig(stdout, stderr io.Writer) int {
	path, err := configPath()
	if err == nil {
		if _, err = os.Stat(path); errors.Is(err, fs.ErrNotExist) {
			err = writeDefaultConfig(path)
		}
	}
	if err != nil {
		fmt.Fprintln(stderr, "quick:", err)
		return 1
	}
	fmt.Fprintln(stdout, path)
	return 0
}

func isHelp(arg string) bool {
	return arg == "help" || arg == "-h" || arg == "--help"
}

func printHelp(w io.Writer, langs []*language) {
	fmt.Fprint(w, usage)
	for _, lang := range langs {
		printLanguage(w, lang)
	}
}

func printLanguage(w io.Writer, lang *language) {
	names := append([]string{lang.id}, lang.aliases...)
	fmt.Fprintf(w, "\n%s (%s)\n", lang.name, strings.Join(names, ", "))
	for _, t := range lang.templates {
		note := ""
		if t.isDefault {
			note = " (default)"
		}
		fmt.Fprintf(w, "  %-10s %s%s\n", lang.id+":"+t.name, t.description, note)
	}
}

// versionString falls back to the module version, which go install sets
func versionString() string {
	if version != "dev" {
		return version
	}
	if info, ok := debug.ReadBuildInfo(); ok && info.Main.Version != "" && info.Main.Version != "(devel)" {
		return info.Main.Version
	}
	return version
}
