package main

import (
	"errors"
	"fmt"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
)

type config struct {
	root           string   // where bare project names go, empty for the current folder
	editor         []string // command and arguments, empty to not open an editor
	editorEnv      []string // NAME=value pairs set for the editor only
	author         string
	goModulePrefix string
}

var configKeys = []string{"root", "editor", "editor_env", "author", "go_module_prefix"}

const defaultConfig = `# quick configuration: key = value, lines starting with # are comments

# Where bare project names are created. Empty: the current folder.
root =

# Editor command, split on spaces. Empty: $VISUAL, then $EDITOR.
editor =

# Environment variables for the editor only, space separated NAME=value pairs.
editor_env =

author = %s

# Go module path prefix, such as github.com/you. Empty: the bare project name.
go_module_prefix =
`

// configPath is ~/.config/quick/config on Linux and macOS and
// %AppData%\quick\config on Windows.
func configPath() (string, error) {
	// Go's default on macOS is ~/Library/Application Support, but terminal
	// tools there conventionally use ~/.config like on Linux
	if runtime.GOOS == "darwin" {
		if dir := os.Getenv("XDG_CONFIG_HOME"); filepath.IsAbs(dir) {
			return filepath.Join(dir, "quick", "config"), nil
		}
		home, err := os.UserHomeDir()
		if err != nil {
			return "", err
		}
		return filepath.Join(home, ".config", "quick", "config"), nil
	}
	dir, err := os.UserConfigDir()
	if err != nil {
		return "", err
	}
	return filepath.Join(dir, "quick", "config"), nil
}

// loadConfig reads the config file. A missing file is not an error, every key
// has a working default.
func loadConfig() (config, error) {
	path, err := configPath()
	if err != nil {
		return config{}, err
	}
	values := map[string]string{}
	data, err := os.ReadFile(path)
	if err == nil {
		values, err = parseConf(string(data), configKeys...)
	} else if errors.Is(err, fs.ErrNotExist) {
		err = nil
	}
	if err != nil {
		return config{}, fmt.Errorf("%s: %w", path, err)
	}
	cfg, err := newConfig(values)
	if err != nil {
		return config{}, fmt.Errorf("%s: %w", path, err)
	}
	return cfg, nil
}

func newConfig(values map[string]string) (config, error) {
	cfg := config{
		author:         values["author"],
		goModulePrefix: strings.TrimSuffix(values["go_module_prefix"], "/"),
	}

	if root := values["root"]; root != "" {
		root, err := expandHome(root)
		if err != nil {
			return config{}, err
		}
		if !filepath.IsAbs(root) {
			return config{}, fmt.Errorf("root must be an absolute path: %s", values["root"])
		}
		cfg.root = filepath.Clean(root)
	}

	editor := values["editor"]
	if editor == "" {
		editor = os.Getenv("VISUAL")
	}
	if editor == "" {
		editor = os.Getenv("EDITOR")
	}
	cfg.editor = strings.Fields(editor)
	// The editor starts inside the new project, where a relative path such as
	// ./bin/ed no longer resolves
	if len(cfg.editor) > 0 && strings.ContainsAny(cfg.editor[0], `/\`) {
		abs, err := filepath.Abs(cfg.editor[0])
		if err != nil {
			return config{}, err
		}
		cfg.editor[0] = abs
	}

	seen := make(map[string]bool)
	for _, pair := range strings.Fields(values["editor_env"]) {
		name, _, ok := strings.Cut(pair, "=")
		if !ok || !isEnvName(name) {
			return config{}, fmt.Errorf("editor_env: %q is not a NAME=value pair", pair)
		}
		// Shells keep the last of two equal names, a raw exec the first
		if seen[name] {
			return config{}, fmt.Errorf("editor_env: %s is set twice", name)
		}
		seen[name] = true
		cfg.editorEnv = append(cfg.editorEnv, pair)
	}
	return cfg, nil
}

// isEnvName also keeps names safe to write unquoted into shell scripts
func isEnvName(name string) bool {
	if name == "" || name[0] >= '0' && name[0] <= '9' {
		return false
	}
	for _, c := range []byte(name) {
		if !(c == '_' || c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c >= '0' && c <= '9') {
			return false
		}
	}
	return true
}

// writeDefaultConfig is the only place git runs, so creating a project never
// waits on another process.
func writeDefaultConfig(path string) error {
	author := ""
	if out, err := exec.Command("git", "config", "user.name").Output(); err == nil {
		author = strings.TrimSpace(string(out))
	}
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return err
	}
	return os.WriteFile(path, []byte(fmt.Sprintf(defaultConfig, author)), 0o644)
}

// expandHome replaces a leading ~ with the home folder. Shells do this for
// arguments, but cmd does not and PowerShell not always, and config values
// never pass through a shell.
func expandHome(p string) (string, error) {
	if p != "~" && !strings.HasPrefix(p, "~/") && !(runtime.GOOS == "windows" && strings.HasPrefix(p, `~\`)) {
		return p, nil
	}
	home, err := os.UserHomeDir()
	if err != nil {
		return "", err
	}
	return filepath.Join(home, p[1:]), nil
}
