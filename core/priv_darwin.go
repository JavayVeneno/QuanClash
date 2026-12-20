//go:build darwin

package main

import (
	"os"
	"syscall"
)

// elevatePrivilegesIfNeeded promotes a SUID-root QuanClashCore process
// (ruid=<user>, euid=0) to full root (uid=0, gid=0) on macOS so sing-tun's
// utun interface setup, BSD routing sockets, and PROC_PIDPATHINFO lookups
// never fail due to real-UID mismatches.
func elevatePrivilegesIfNeeded() {
	if os.Geteuid() == 0 && os.Getuid() != 0 {
		_ = syscall.Setgid(0)
		_ = syscall.Setuid(0)
	}
}
