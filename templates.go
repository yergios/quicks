// Package quicks holds the project templates. It sits at the repository root
// because go:embed cannot reach outside its package directory.
package quicks

import "embed"

// Templates holds templates/<language>/<template>/. The all: prefix keeps
// dotfiles such as .gitignore, which go:embed skips by default.
//
//go:embed all:templates
var Templates embed.FS
