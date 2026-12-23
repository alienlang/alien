// bench/web/loadgen.go -- Shared raw-TCP persistent keep-alive load generator for W1, W3, W4, W8a
// Mirrors bench/acr/conc_bench/http_loadgen.go (TCP_NODELAY, raw keep-alive framing, zero http.Client tax)
// so measurements reflect TRUE server throughput and latency across AlienWeb, Go, Node.js, and C -O3.
package main

import (
	"bufio"
	"bytes"
	"encoding/binary"
	"encoding/hex"
	"fmt"
	"hash/fnv"
	"io"
	"net"
	"os"
	"os/exec"
	"runtime"
	"sort"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"
	"unsafe"
)

// serverPgid is the process group of a server started by bench mode (0 when none); fatal kills it so no
// server process outlives a failed run.
var serverPgid int

// fatal prints a message, stops any bench-mode server group and exits with status 1.
func fatal(format string, args ...interface{}) {
	fmt.Fprintf(os.Stderr, format, args...)
	if serverPgid > 0 {
		_ = syscall.Kill(-serverPgid, syscall.SIGKILL)
	}
	os.Exit(1)
}

func mustAtoi(s string) int {
	v, err := strconv.Atoi(s)
	if err != nil {
		fmt.Fprintf(os.Stderr, "bad int %q: %v\n", s, err)
		os.Exit(2)
	}
	return v
}

func readHTTPResp(rd *bufio.Reader, bodyBuf *[]byte) ([]byte, error) {
	statusLine, err := rd.ReadString('\n')
	if err != nil {
		return nil, err
	}
	if !strings.HasPrefix(statusLine, "HTTP/1.1 200 ") {
		return nil, fmt.Errorf("bad status: %q", statusLine)
	}
	cl := -1
	chunked := false
	for {
		line, err := rd.ReadString('\n')
		if err != nil {
			return nil, err
		}
		if line == "\r\n" || line == "\n" {
			break
		}
		colon := strings.IndexByte(line, ':')
		if colon > 0 {
			k := strings.ToLower(strings.TrimSpace(line[:colon]))
			v := strings.TrimSpace(line[colon+1:])
			if k == "content-length" {
				cl, _ = strconv.Atoi(v)
			} else if k == "transfer-encoding" && strings.Contains(strings.ToLower(v), "chunked") {
				chunked = true
			}
		}
	}
	if chunked {
		var out bytes.Buffer
		for {
			szLine, err := rd.ReadString('\n')
			if err != nil {
				return nil, err
			}
			sz, err := strconv.ParseInt(strings.TrimSpace(szLine), 16, 64)
			if err != nil {
				return nil, err
			}
			if sz == 0 {
				_, _ = rd.ReadString('\n')
				break
			}
			if sz < 0 || sz > 4*1024*1024 {
				return nil, fmt.Errorf("chunk size %d out of bounds", sz)
			}
			if int(sz) > len(*bodyBuf) {
				*bodyBuf = make([]byte, sz)
			}
			if _, err := io.ReadFull(rd, (*bodyBuf)[:sz]); err != nil {
				return nil, err
			}
			out.Write((*bodyBuf)[:sz])
			_, _ = rd.ReadString('\n')
		}
		return out.Bytes(), nil
	}
	if cl < 0 || cl > 4*1024*1024 {
		return nil, fmt.Errorf("invalid content-length %d", cl)
	}
	if cl > len(*bodyBuf) {
		*bodyBuf = make([]byte, cl)
	}
	if _, err := io.ReadFull(rd, (*bodyBuf)[:cl]); err != nil {
		return nil, err
	}
	return (*bodyBuf)[:cl], nil
}

func makeReqPath(mode string, idx int) string {
	switch mode {
	case "w1":
		return fmt.Sprintf("/users/%d/posts/item%d?fmt=short", idx%1000, idx%31)
	case "w4":
		return fmt.Sprintf("/table/%d", idx%100)
	case "w8":
		return fmt.Sprintf("/kv/%d", idx%10000)
	default:
		return "/"
	}
}

// benchHost is the server address: 127.0.0.1 unless LOADGEN_HOST names another IPv4 host (for example a
// TAP-attached unikernel guest or a veth peer).
func benchHost() string {
	if h := os.Getenv("LOADGEN_HOST"); h != "" {
		return h
	}
	return "127.0.0.1"
}

// hostHeader is the Host header authority: LOADGEN_HOST_HEADER when set (so requests carry identical bytes
// whatever address is dialed), else "<benchHost>:<port>".
func hostHeader(port int) string {
	if h := os.Getenv("LOADGEN_HOST_HEADER"); h != "" {
		return h
	}
	return net.JoinHostPort(benchHost(), strconv.Itoa(port))
}

// runHTTP drives one closed-loop keep-alive workload. When srvPid > 0, the server's CPU time is sampled at
// the same barriers as the throughput clock and reported as srv_cpu_ms.
func runHTTP(mode string, port, clients, reqsPerClient, srvPid int) string {
	addr := net.JoinHostPort(benchHost(), strconv.Itoa(port))
	conns := make([]net.Conn, clients)
	for i := 0; i < clients; i++ {
		c, err := net.DialTimeout("tcp", addr, 5*time.Second)
		if err != nil {
			fatal("dial err: %v\n", err)
		}
		if tc, ok := c.(*net.TCPConn); ok {
			_ = tc.SetNoDelay(true)
		}
		conns[i] = c
	}
	defer func() {
		for _, c := range conns {
			c.Close()
		}
	}()

	// Warmup across first connection
	{
		_ = conns[0].SetDeadline(time.Now().Add(30 * time.Second))
		rd := bufio.NewReaderSize(conns[0], 32768)
		bb := make([]byte, 32768)
		for i := 0; i < 64; i++ {
			wire := fmt.Sprintf("GET %s HTTP/1.1\r\nHost: %s\r\nConnection: keep-alive\r\n\r\n", makeReqPath(mode, i), hostHeader(port))
			if _, err := conns[0].Write([]byte(wire)); err != nil {
				fatal("warmup write err: %v\n", err)
			}
			if _, err := readHTTPResp(rd, &bb); err != nil {
				fatal("warmup read err: %v\n", err)
			}
		}
	}

	total := clients * reqsPerClient
	lats := make([]int64, total)
	sums := make([]uint64, clients)
	osums := make([]uint64, clients)
	var wg sync.WaitGroup
	cpuStart := selfCPUms()
	srvStart := 0.0
	if srvPid > 0 {
		srvStart = procCPUms(srvPid)
	}
	start := time.Now()

	for c := 0; c < clients; c++ {
		wg.Add(1)
		go func(cid int) {
			defer wg.Done()
			conn := conns[cid]
			_ = conn.SetDeadline(time.Now().Add(30 * time.Second))
			rd := bufio.NewReaderSize(conn, 32768)
			bb := make([]byte, 32768)
			base := cid * reqsPerClient
			var localSum, localOrd uint64
			for r := 0; r < reqsPerClient; r++ {
				idx := base + r
				wire := fmt.Sprintf("GET %s HTTP/1.1\r\nHost: %s\r\nConnection: keep-alive\r\n\r\n", makeReqPath(mode, idx), hostHeader(port))
				t0 := time.Now()
				if _, err := conn.Write([]byte(wire)); err != nil {
					fatal("write err: %v\n", err)
				}
				body, err := readHTTPResp(rd, &bb)
				if err != nil {
					fatal("read err: %v\n", err)
				}
				lats[idx] = time.Since(t0).Nanoseconds()
				h := fnv.New64a()
				h.Write(body)
				localSum += h.Sum64()
				// Order-binding digest: each body hash is tied to its global request index.
				localOrd += h.Sum64() * (2*uint64(idx) + 1)
			}
			sums[cid] = localSum
			osums[cid] = localOrd
		}(c)
	}
	wg.Wait()
	elapsed := time.Since(start)
	lgCPU := selfCPUms() - cpuStart
	srvCPU := 0.0
	if srvPid > 0 {
		srvCPU = procCPUms(srvPid) - srvStart
	}
	var checksum, ordsum uint64
	for i, s := range sums {
		checksum += s
		ordsum += osums[i]
	}
	sort.Slice(lats, func(i, j int) bool { return lats[i] < lats[j] })
	p50 := float64(lats[total/2]) / 1000.0
	p99 := float64(lats[(total*99)/100]) / 1000.0
	rps := float64(total) / elapsed.Seconds()
	line := fmt.Sprintf("mode=%s total=%d rps=%.1f p50_us=%.1f p99_us=%.1f elapsed_ms=%.2f checksum=%016x p95_us=%.1f p999_us=%.1f lg_cpu_ms=%.1f ordered_checksum=%016x",
		mode, total, rps, p50, p99, float64(elapsed.Nanoseconds())/1e6, checksum,
		float64(lats[(total*95)/100])/1000.0, float64(lats[(total*999)/1000])/1000.0, lgCPU, ordsum)
	if srvPid > 0 {
		line += fmt.Sprintf(" srv_cpu_ms=%.1f", srvCPU)
	}
	return line
}

func makeAlnrReqFrame(sid uint32, svcID uint32, schemaHash uint64, val int64) []byte {
	buf := make([]byte, 58)
	copy(buf[0:4], "ALNR")
	buf[4] = 1
	buf[5] = 1
	binary.LittleEndian.PutUint16(buf[6:8], 1)
	binary.LittleEndian.PutUint32(buf[8:12], sid)
	binary.LittleEndian.PutUint32(buf[12:16], 42)
	binary.LittleEndian.PutUint32(buf[16:20], svcID)
	binary.LittleEndian.PutUint32(buf[20:24], 1)
	binary.LittleEndian.PutUint64(buf[24:32], schemaHash)
	binary.LittleEndian.PutUint32(buf[32:36], 0)
	binary.LittleEndian.PutUint32(buf[36:40], 1)
	binary.LittleEndian.PutUint32(buf[40:44], 65536)
	binary.LittleEndian.PutUint16(buf[44:46], 0)
	binary.LittleEndian.PutUint32(buf[46:50], 8)
	binary.LittleEndian.PutUint64(buf[50:58], uint64(val))
	return buf
}

func runAlnr(port, clients, reqsPerClient int, svcID uint32, schemaHash uint64) {
	addr := net.JoinHostPort(benchHost(), strconv.Itoa(port))
	conns := make([]net.Conn, clients)
	for i := 0; i < clients; i++ {
		c, err := net.DialTimeout("tcp", addr, 5*time.Second)
		if err != nil {
			fatal("alnr dial err: %v\n", err)
		}
		if tc, ok := c.(*net.TCPConn); ok {
			_ = tc.SetNoDelay(true)
		}
		conns[i] = c
	}
	defer func() {
		for _, c := range conns {
			c.Close()
		}
	}()

	total := clients * reqsPerClient
	lats := make([]int64, total)
	sums := make([]uint64, clients)
	var wg sync.WaitGroup
	start := time.Now()

	for c := 0; c < clients; c++ {
		wg.Add(1)
		go func(cid int) {
			defer wg.Done()
			conn := conns[cid]
			_ = conn.SetDeadline(time.Now().Add(30 * time.Second))
			rd := bufio.NewReaderSize(conn, 8192)
			hdr := make([]byte, 16)
			plBuf := make([]byte, 256)
			base := cid * reqsPerClient
			var localSum uint64
			for r := 0; r < reqsPerClient; r++ {
				idx := base + r
				sid := uint32(r*2 + 1)
				fr := makeAlnrReqFrame(sid, svcID, schemaHash, int64(idx))
				t0 := time.Now()
				if _, err := conn.Write(fr); err != nil {
					fatal("alnr write err: %v\n", err)
				}
				if _, err := io.ReadFull(rd, hdr); err != nil {
					fatal("alnr hdr err: %v\n", err)
				}
				plen := int(binary.LittleEndian.Uint32(hdr[12:16]))
				if plen < 22 || plen > 4*1024*1024 {
					fatal("alnr invalid resp plen=%d\n", plen)
				}
				if plen > len(plBuf) {
					plBuf = make([]byte, plen)
				}
				if _, err := io.ReadFull(rd, plBuf[:plen]); err != nil {
					fatal("alnr pl err: %v\n", err)
				}
				lats[idx] = time.Since(t0).Nanoseconds()
				if hdr[5] != 2 || plen < 22 {
					fatal("alnr bad resp kind=%d plen=%d\n", hdr[5], plen)
				}
				val := int64(binary.LittleEndian.Uint64(plBuf[14:22]))
				if val != int64(idx)*3+7 {
					fatal("alnr wrong result idx=%d got=%d\n", idx, val)
				}
				localSum += uint64(val)
			}
			sums[cid] = localSum
		}(c)
	}
	wg.Wait()
	elapsed := time.Since(start)
	var checksum uint64
	for _, s := range sums {
		checksum += s
	}
	sort.Slice(lats, func(i, j int) bool { return lats[i] < lats[j] })
	p50 := float64(lats[total/2]) / 1000.0
	p99 := float64(lats[(total*99)/100]) / 1000.0
	rps := float64(total) / elapsed.Seconds()
	fmt.Printf("mode=w3 total=%d rps=%.1f p50_us=%.1f p99_us=%.1f elapsed_ms=%.2f checksum=%x\n",
		total, rps, p50, p99, float64(elapsed.Nanoseconds())/1e6, checksum)
}

// selfCPUms is this process's user + system CPU time in milliseconds (client-side cost of the run).
func selfCPUms() float64 {
	var ru syscall.Rusage
	if syscall.Getrusage(syscall.RUSAGE_SELF, &ru) != nil {
		return -1
	}
	return float64(ru.Utime.Nano()+ru.Stime.Nano()) / 1e6
}

// procCPUms is the user + system CPU time (ms) of process pid (all its threads, including in-process kernel
// worker threads such as vhost tasks) plus every direct child process (Node.js cluster workers).
func procCPUms(pid int) float64 {
	tick := 100.0
	total := 0.0
	add := func(statPath string) {
		b, err := os.ReadFile(statPath)
		i := bytes.LastIndexByte(b, ')')
		if err != nil || i < 0 {
			return
		}
		f := strings.Fields(string(b[i+1:]))
		if len(f) > 12 {
			u, _ := strconv.ParseFloat(f[11], 64)
			st, _ := strconv.ParseFloat(f[12], 64)
			total += (u + st) * 1000.0 / tick
		}
	}
	add(fmt.Sprintf("/proc/%d/stat", pid))
	for _, c := range childPids(pid) {
		add(fmt.Sprintf("/proc/%d/stat", c))
	}
	return total
}

// childPids lists the direct children of pid.
func childPids(pid int) []int {
	var out []int
	ents, _ := os.ReadDir("/proc")
	for _, e := range ents {
		c, err := strconv.Atoi(e.Name())
		if err != nil {
			continue
		}
		b, err := os.ReadFile(fmt.Sprintf("/proc/%d/stat", c))
		i := bytes.LastIndexByte(b, ')')
		if err != nil || i < 0 {
			continue
		}
		f := strings.Fields(string(b[i+1:]))
		if len(f) > 1 && f[1] == strconv.Itoa(pid) {
			out = append(out, c)
		}
	}
	return out
}

// procHWMkb sums VmHWM (KiB) over pid and its direct children.
func procHWMkb(pid int) int {
	total := 0
	for _, p := range append([]int{pid}, childPids(pid)...) {
		b, err := os.ReadFile(fmt.Sprintf("/proc/%d/status", p))
		if err != nil {
			continue
		}
		for _, ln := range strings.Split(string(b), "\n") {
			if f := strings.Fields(ln); len(f) >= 2 && f[0] == "VmHWM:" {
				kb, _ := strconv.Atoi(f[1])
				total += kb
			}
		}
	}
	return total
}

// waitFirst200 polls GET path until HTTP 200 (1 ms connect timeout, precise 50 us between attempts, 10 s budget) and
// returns the elapsed time since t0 in microseconds.
func waitFirst200(port int, path string, t0 time.Time) float64 {
	addr := net.JoinHostPort(benchHost(), strconv.Itoa(port))
	wire := fmt.Sprintf("GET %s HTTP/1.1\r\nHost: %s\r\nConnection: close\r\n\r\n", path, hostHeader(port))
	bb := make([]byte, 32768)
	for time.Since(t0) < 10*time.Second {
		c, err := net.DialTimeout("tcp", addr, time.Millisecond)
		if err == nil {
			_ = c.SetDeadline(time.Now().Add(time.Second))
			if _, err = c.Write([]byte(wire)); err == nil {
				if _, err = readHTTPResp(bufio.NewReader(c), &bb); err == nil {
					c.Close()
					return float64(time.Since(t0).Nanoseconds()) / 1e3
				}
			}
			c.Close()
		}
		// Precise 50 us back-off: time.Sleep rounds sub-millisecond sleeps up to the timer slack (~1 ms on a busy
		// host), which would quantize every arm's first200 to the polling cadence instead of the server's readiness.
		for tb := time.Now(); time.Since(tb) < 50*time.Microsecond; {
			runtime.Gosched()
		}
	}
	fatal("bench: no HTTP 200 within 10 s\n")
	return 0
}

// runBench spawns the server command, measures spawn-to-first-complete-HTTP-200 response, runs one HTTP workload
// (server CPU sampled at the throughput clock's barriers), and reports the server process tree's summed VmHWM; the
// server's UK_* stdout lines are relayed after it stops, and a server that exits early fails the run.
func runBench(mode string, port, clients, reqs int, path string, argv []string) {
	// Leading --env=K=V arguments set the server's environment directly (no env(1) exec hop), and a leading
	// --cpu-mask=HEX pins the server to that affinity mask (no taskset(1) exec hop): the spawning thread's
	// affinity, which the child inherits across clone and exec, is set for cmd.Start only.
	env := os.Environ()
	var cpus []byte
	for ; len(argv) > 0; argv = argv[1:] {
		if v, ok := strings.CutPrefix(argv[0], "--env="); ok {
			env = append(env, v)
		} else if v, ok := strings.CutPrefix(argv[0], "--cpu-mask="); ok {
			cpus = cpuMask(v)
		} else {
			break
		}
	}
	if len(argv) == 0 {
		fmt.Fprintf(os.Stderr, "bench: missing server command\n")
		os.Exit(2)
	}
	cmd := exec.Command(argv[0], argv[1:]...)
	cmd.Env = env
	cmd.Stderr = os.Stderr
	// Own process group (so stop signals reach every server process) and parent-death kill.
	cmd.SysProcAttr = &syscall.SysProcAttr{Pdeathsig: syscall.SIGKILL, Setpgid: true}
	// os/exec copies the server's stdout into srvOut; WaitDelay bounds how long Wait drains it after exit.
	var srvOut bytes.Buffer
	cmd.Stdout = &srvOut
	cmd.WaitDelay = 2 * time.Second
	// Every server starts with transparent huge pages allowed, whatever this process inherited: the prctl
	// PR_SET_THP_DISABLE flag (41) is inherited across fork and exec, and some hosts set it for login sessions.
	if _, _, e := syscall.RawSyscall(syscall.SYS_PRCTL, 41, 0, 0); e != 0 {
		fatal("bench: prctl(PR_SET_THP_DISABLE, 0): %v\n", e)
	}
	var saved []byte
	if cpus != nil {
		runtime.LockOSThread()
		saved = make([]byte, len(cpus))
		setAffinity(syscall.SYS_SCHED_GETAFFINITY, saved)
		setAffinity(syscall.SYS_SCHED_SETAFFINITY, cpus)
	}
	t0 := time.Now()
	if err := cmd.Start(); err != nil {
		fatal("bench: start: %v\n", err)
	}
	if cpus != nil {
		setAffinity(syscall.SYS_SCHED_SETAFFINITY, saved)
		runtime.UnlockOSThread()
	}
	serverPgid = cmd.Process.Pid
	exited := make(chan error, 1)
	f200 := waitFirst200(port, path, t0)
	line := runHTTP(mode, port, clients, reqs, cmd.Process.Pid)
	hwm := procHWMkb(cmd.Process.Pid)
	thp := procTHPEnabled(cmd.Process.Pid)
	// The leader is not reaped yet, so a server that died during the run is still visible as a zombie.
	if st, err := os.ReadFile(fmt.Sprintf("/proc/%d/stat", cmd.Process.Pid)); err != nil ||
		strings.HasPrefix(strings.TrimSpace(string(st[bytes.LastIndexByte(st, ')')+1:])), "Z") {
		fatal("bench: server exited during the run\n")
	}
	go func() { exited <- cmd.Wait() }()
	pgid := cmd.Process.Pid
	_ = syscall.Kill(-pgid, syscall.SIGTERM)
	var werr error
	select {
	case werr = <-exited:
	case <-time.After(10 * time.Second):
		_ = syscall.Kill(-pgid, syscall.SIGKILL)
		select {
		case <-exited:
		case <-time.After(5 * time.Second):
		}
		fatal("bench: server ignored SIGTERM for 10 s\n")
	}
	_ = syscall.Kill(-pgid, syscall.SIGKILL) // reap any straggler that kept the group alive
	// A clean stop is exit 0 or death by our SIGTERM; anything else is a server failure.
	if ee, ok := werr.(*exec.ExitError); ok {
		if ws, ok := ee.Sys().(syscall.WaitStatus); !ok || !(ws.Signaled() && ws.Signal() == syscall.SIGTERM) {
			fatal("bench: server stopped abnormally: %v\n", werr)
		}
	} else if werr != nil {
		fatal("bench: server wait: %v\n", werr)
	}
	for _, ln := range strings.Split(srvOut.String(), "\n") {
		if strings.HasPrefix(ln, "UK_") {
			fmt.Println(ln)
		}
	}
	fmt.Printf("%s first200_us=%.1f srv_hwm_kb=%d srv_thp=%d\n", line, f200, hwm, thp)
}

// cpuMask zero-pads a --cpu-mask hex mask (CPU i is byte i>>3 bit i&7) to 1024 CPUs; a bad or all-zero mask fails.
func cpuMask(h string) []byte {
	b, err := hex.DecodeString(h)
	if err != nil || len(b) > 128 || bytes.Count(b, []byte{0}) == len(b) {
		fatal("bench: invalid --cpu-mask %q\n", h)
	}
	return append(b, make([]byte, 128-len(b))...)
}

// setAffinity gets or sets the calling thread's CPU affinity mask (sched_getaffinity / sched_setaffinity on tid 0).
func setAffinity(nr uintptr, mask []byte) {
	if _, _, e := syscall.RawSyscall(nr, 0, uintptr(len(mask)), uintptr(unsafe.Pointer(&mask[0]))); e != 0 {
		fatal("bench: sched affinity syscall %d: %v\n", nr, e)
	}
}

// procTHPEnabled reports the server's THP_enabled status line (1 = huge pages allowed, 0 = disabled, -1 unknown).
func procTHPEnabled(pid int) int {
	st, err := os.ReadFile(fmt.Sprintf("/proc/%d/status", pid))
	if err != nil {
		return -1
	}
	for _, ln := range strings.Split(string(st), "\n") {
		if f := strings.Fields(ln); len(f) == 2 && f[0] == "THP_enabled:" {
			if v, err := strconv.Atoi(f[1]); err == nil {
				return v
			}
		}
	}
	return -1
}

func main() {
	if os.Getenv("GOMAXPROCS") == "" && runtime.NumCPU() > 8 {
		runtime.GOMAXPROCS(8)
	}
	if len(os.Args) < 5 {
		fmt.Fprintf(os.Stderr, "Usage: loadgen <w1|w3|w4|w8> <port> <clients> <reqs_per_client> [svc_id schema_hash]\n"+
			"       loadgen bench <w1|w4|w8> <port> <clients> <reqs> <ready-path> [--env=K=V...] [--cpu-mask=HEX] <server-cmd> [args...]\n")
		os.Exit(2)
	}
	mode := os.Args[1]
	if mode == "bench" {
		if len(os.Args) >= 6 && (mustAtoi(os.Args[4]) <= 0 || mustAtoi(os.Args[5]) <= 0) {
			fmt.Fprintf(os.Stderr, "bench: clients and reqs must be positive\n")
			os.Exit(2)
		}
		if len(os.Args) < 8 {
			fmt.Fprintf(os.Stderr, "Usage: loadgen bench <w1|w4|w8> <port> <clients> <reqs> <ready-path> [--env=K=V...] [--cpu-mask=HEX] <server-cmd> [args...]\n")
			os.Exit(2)
		}
		runBench(os.Args[2], mustAtoi(os.Args[3]), mustAtoi(os.Args[4]), mustAtoi(os.Args[5]), os.Args[6], os.Args[7:])
		return
	}
	port := mustAtoi(os.Args[2])
	if mustAtoi(os.Args[3]) <= 0 || mustAtoi(os.Args[4]) <= 0 {
		fmt.Fprintf(os.Stderr, "clients and reqs_per_client must be positive\n")
		os.Exit(2)
	}
	clients := mustAtoi(os.Args[3])
	reqs := mustAtoi(os.Args[4])
	if mode == "w3" {
		svcID, _ := strconv.ParseUint(os.Args[5], 10, 32)
		sh, _ := strconv.ParseUint(os.Args[6], 10, 64)
		runAlnr(port, clients, reqs, uint32(svcID), sh)
	} else {
		fmt.Println(runHTTP(mode, port, clients, reqs, 0))
	}
}
