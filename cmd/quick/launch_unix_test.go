//go:build unix

package main

import (
	"slices"
	"testing"
)

func TestMergeEnv(t *testing.T) {
	got := mergeEnv([]string{"A=1", "B=2", "AB=3"}, []string{"A=x"})
	if !slices.Equal(got, []string{"B=2", "AB=3", "A=x"}) {
		t.Errorf("mergeEnv = %q", got)
	}
}
