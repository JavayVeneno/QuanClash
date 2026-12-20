//go:build darwin

package main

import (
	"encoding/binary"
	"net/netip"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"
	"unsafe"

	"golang.org/x/sys/unix"
)

const (
	darwinProcCallNumPIDInfo  = 0x2
	darwinProcPIDPathInfo     = 0xb // PROC_PIDPATHINFO
	darwinProcPIDPathInfoSize = 1024
	darwinProcPIDShortBSDInfo = 13 // PROC_PIDT_SHORTBSDINFO
	darwinProcShortBSDSize    = 64 // sizeof(struct proc_bsdshortinfo)
	darwinMaxAncestryDepth    = 8
	darwinAncestryCacheTTL    = 1500 * time.Millisecond
	darwinAncestryCacheLimit  = 1024
)

var darwinPCBStructSize = func() int {
	value, _ := syscall.Sysctl("kern.osrelease")
	major, _, _ := strings.Cut(value, ".")
	n, _ := strconv.ParseInt(major, 10, 64)
	if n >= 22 {
		return 408
	}
	return 384
}()

type cachedDarwinAncestry struct {
	paths     []string
	expiresAt time.Time
}

type darwinProcessResolver struct {
	mu    sync.RWMutex
	cache map[uint32]cachedDarwinAncestry
}

var defaultDarwinProcessResolver = &darwinProcessResolver{
	cache: make(map[uint32]cachedDarwinAncestry, 128),
}

// resolveSocketProcessAncestry returns the executable path chain for the socket
// owner and its parent processes (child first, up to darwinMaxAncestryDepth).
func resolveSocketProcessAncestry(network string, srcIP netip.Addr, srcPort int) []string {
	pid := findDarwinSocketPID(network, srcIP, srcPort)
	if pid == 0 {
		return nil
	}
	return defaultDarwinProcessResolver.ancestryForPID(pid)
}

func (r *darwinProcessResolver) ancestryForPID(pid uint32) []string {
	now := time.Now()
	r.mu.RLock()
	if entry, ok := r.cache[pid]; ok && now.Before(entry.expiresAt) {
		r.mu.RUnlock()
		return entry.paths
	}
	r.mu.RUnlock()

	paths := walkDarwinPIDAncestry(pid)

	r.mu.Lock()
	if len(r.cache) >= darwinAncestryCacheLimit {
		for k, v := range r.cache {
			if !now.Before(v.expiresAt) {
				delete(r.cache, k)
			}
		}
		if len(r.cache) >= darwinAncestryCacheLimit {
			r.cache = make(map[uint32]cachedDarwinAncestry, 128)
		}
	}
	r.cache[pid] = cachedDarwinAncestry{
		paths:     paths,
		expiresAt: now.Add(darwinAncestryCacheTTL),
	}
	r.mu.Unlock()

	return paths
}

func walkDarwinPIDAncestry(startPID uint32) []string {
	if startPID == 0 {
		return nil
	}
	paths := make([]string, 0, darwinMaxAncestryDepth)
	seenPIDs := make(map[uint32]struct{}, darwinMaxAncestryDepth)
	curr := startPID
	for depth := 0; depth < darwinMaxAncestryDepth && curr > 1; depth++ {
		if _, dup := seenPIDs[curr]; dup {
			break
		}
		seenPIDs[curr] = struct{}{}

		if execPath := darwinPIDExecPath(curr); execPath != "" {
			paths = append(paths, execPath)
		}
		ppid := darwinPIDParent(curr)
		if ppid <= 1 || ppid == curr {
			break
		}
		curr = ppid
	}
	return paths
}

func darwinPIDExecPath(pid uint32) string {
	buf := make([]byte, darwinProcPIDPathInfoSize)
	_, _, errno := syscall.Syscall6(
		syscall.SYS_PROC_INFO,
		darwinProcCallNumPIDInfo,
		uintptr(pid),
		darwinProcPIDPathInfo,
		0,
		uintptr(unsafe.Pointer(&buf[0])),
		darwinProcPIDPathInfoSize,
	)
	if errno != 0 {
		return ""
	}
	return unix.ByteSliceToString(buf)
}

func darwinPIDParent(pid uint32) uint32 {
	var buf [darwinProcShortBSDSize]byte
	r1, _, errno := syscall.Syscall6(
		syscall.SYS_PROC_INFO,
		darwinProcCallNumPIDInfo,
		uintptr(pid),
		darwinProcPIDShortBSDInfo,
		0,
		uintptr(unsafe.Pointer(&buf[0])),
		darwinProcShortBSDSize,
	)
	if errno != 0 || r1 < 8 {
		return 0
	}
	// struct proc_bsdshortinfo: offset 0 = pbsi_pid (uint32), offset 4 = pbsi_ppid (uint32).
	return *(*uint32)(unsafe.Pointer(&buf[4]))
}

func findDarwinSocketPID(network string, ip netip.Addr, port int) uint32 {
	if !ip.IsValid() || port <= 0 || port > 65535 {
		return 0
	}
	var spath string
	switch strings.ToLower(network) {
	case "tcp":
		spath = "net.inet.tcp.pcblist_n"
	case "udp":
		spath = "net.inet.udp.pcblist_n"
	default:
		return 0
	}

	buf, err := unix.SysctlRaw(spath)
	if err != nil {
		return 0
	}

	isIPv4 := ip.Is4()
	itemSize := darwinPCBStructSize
	if spath == "net.inet.tcp.pcblist_n" {
		itemSize += 208 // rup8(sizeof(xtcpcb_n))
	}

	var fallbackUDPPID uint32
	for i := 24; i+itemSize <= len(buf); i += itemSize {
		inp, so := i, i+104
		srcPort := binary.BigEndian.Uint16(buf[inp+18 : inp+20])
		if uint16(port) != srcPort {
			continue
		}

		flag := buf[inp+44]
		var (
			srcIP     netip.Addr
			srcIsIPv4 bool
		)
		switch {
		case flag&0x1 > 0 && isIPv4:
			srcIP, _ = netip.AddrFromSlice(buf[inp+76 : inp+80])
			srcIsIPv4 = true
		case flag&0x2 > 0 && !isIPv4:
			srcIP, _ = netip.AddrFromSlice(buf[inp+64 : inp+80])
		default:
			continue
		}
		srcIP = srcIP.Unmap()

		pid := *(*uint32)(unsafe.Pointer(&buf[so+68]))
		if pid == 0 {
			continue
		}
		if ip == srcIP {
			return pid
		}
		if spath == "net.inet.udp.pcblist_n" && srcIP.IsUnspecified() && isIPv4 == srcIsIPv4 {
			fallbackUDPPID = pid
		}
	}

	return fallbackUDPPID
}
