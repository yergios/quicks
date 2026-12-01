package main

import (
	"os"
	"os/exec"
	"os/signal"
	"slices"
)

// openEditor waits for the editor, because Windows cannot replace a running
// process. The q function avoids the wait by starting the editor from
// PowerShell.
func openEditor(dir, entry string, editor, env []string) error {
	cmd := exec.Command(editor[0], slices.Concat(editor[1:], []string{entry})...)
	cmd.Dir = dir
	// exec.Cmd keeps the last of two equal names, so env overrides
	cmd.Env = append(os.Environ(), env...)
	cmd.Stdin, cmd.Stdout, cmd.Stderr = os.Stdin, os.Stdout, os.Stderr
	// Ctrl+C reaches every process on the console. The editor handles it,
	// quick must not exit and hand the console back while the editor runs.
	signal.Ignore(os.Interrupt)
	return cmd.Run()
}
