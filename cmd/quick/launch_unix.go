//go:build unix

package main

import (
	"os"
	"os/exec"
	"slices"
	"strings"
	"syscall"
)

// openEditor replaces this process with the editor, so nothing of quick stays
// running while you edit.
func openEditor(dir, entry string, editor, env []string) error {
	// Looked up before the Chdir, so a bare name resolves through PATH as
	// usual. newConfig already made relative paths absolute.
	path, err := exec.LookPath(editor[0])
	if err != nil {
		return err
	}
	if err := os.Chdir(dir); err != nil {
		return err
	}
	argv := slices.Concat(editor, []string{entry})
	return syscall.Exec(path, argv, mergeEnv(os.Environ(), env))
}

// mergeEnv removes the names in extra from base before appending extra. In a
// raw environment the first of two equal names usually wins, not the last.
func mergeEnv(base, extra []string) []string {
	replaced := make(map[string]bool, len(extra))
	for _, pair := range extra {
		name, _, _ := strings.Cut(pair, "=")
		replaced[name] = true
	}
	out := make([]string, 0, len(base)+len(extra))
	for _, pair := range base {
		if name, _, _ := strings.Cut(pair, "="); !replaced[name] {
			out = append(out, pair)
		}
	}
	return append(out, extra...)
}
