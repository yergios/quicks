package main

import (
	"fmt"
	"slices"
	"strings"
)

// parseConf reads "key = value" lines, the format of the config file and of
// the template .conf files. Blank lines and lines starting with # are skipped.
// Only the given keys are accepted, so a typo is an error instead of a setting
// that is silently ignored.
func parseConf(text string, keys ...string) (map[string]string, error) {
	// Some Windows editors start UTF-8 files with a byte order mark
	text = strings.TrimPrefix(text, "\uFEFF")
	values := make(map[string]string)
	for i, line := range strings.Split(text, "\n") {
		line = strings.TrimSpace(line)
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		key, value, ok := strings.Cut(line, "=")
		if !ok {
			return nil, fmt.Errorf("line %d: expected key = value", i+1)
		}
		key = strings.TrimSpace(key)
		if !slices.Contains(keys, key) {
			return nil, fmt.Errorf("line %d: unknown key %q", i+1, key)
		}
		if _, set := values[key]; set {
			return nil, fmt.Errorf("line %d: %q is set twice", i+1, key)
		}
		values[key] = strings.TrimSpace(value)
	}
	return values, nil
}
