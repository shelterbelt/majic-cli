package main

import "testing"

func TestCanarySharedFails(t *testing.T) {
	t.Fatal("planted by a canary")
}
