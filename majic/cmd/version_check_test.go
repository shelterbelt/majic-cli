package cmd

import "testing"

func TestCanaryVersionFails(t *testing.T) {
	t.Fatal("a canary test that fails")
}
