//go:build !darwin

package main

import "net/netip"

// resolveSocketProcessAncestry is only populated on macOS where TUN-based
// AppFlow walks the PPID ancestry chain for child CLI/helper processes.
func resolveSocketProcessAncestry(network string, srcIP netip.Addr, srcPort int) []string {
	return nil
}
