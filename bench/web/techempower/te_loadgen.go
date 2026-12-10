// bench/web/techempower/te_loadgen.go -- Raw-TCP keep-alive load generator and conformance verifier for the
// five TechEmpower-style endpoints (/json, /db, /queries, /fortunes, /updates).
//
// The HTTP framing, TCP_NODELAY persistent connections, latency recording and output line format follow
// bench/web/loadgen.go, which only knows the fixed W1/W4/W8a paths. This file adds the five TechEmpower paths,
// per-response validation during measurement (every response is checked, not only a checksum) and a strict
// "verify" mode that is run against every arm before it is measured.
//
// Usage:
//
//	te_loadgen verify <port>
//	te_loadgen <json|db|queries|fortunes|updates> <port> <clients> <reqs_per_client> [warmup_per_client]
package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"runtime"
	"sort"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"
)

const queriesN = 20

type resp struct {
	status string
	ctype  string
	body   []byte
}

func mustAtoi(s string) int {
	v, err := strconv.Atoi(s)
	if err != nil {
		fmt.Fprintf(os.Stderr, "bad int %q: %v\n", s, err)
		os.Exit(2)
	}
	return v
}

// readResp reads one HTTP/1.1 response (Content-Length or chunked) and returns status line, content type and body.
func readResp(rd *bufio.Reader, bodyBuf *[]byte) (resp, error) {
	var r resp
	statusLine, err := rd.ReadString('\n')
	if err != nil {
		return r, err
	}
	r.status = strings.TrimRight(statusLine, "\r\n")
	cl := -1
	chunked := false
	for {
		line, err := rd.ReadString('\n')
		if err != nil {
			return r, err
		}
		if line == "\r\n" || line == "\n" {
			break
		}
		colon := strings.IndexByte(line, ':')
		if colon > 0 {
			k := strings.ToLower(strings.TrimSpace(line[:colon]))
			v := strings.TrimSpace(line[colon+1:])
			switch k {
			case "content-length":
				cl, _ = strconv.Atoi(v)
			case "transfer-encoding":
				chunked = strings.Contains(strings.ToLower(v), "chunked")
			case "content-type":
				r.ctype = v
			}
		}
	}
	if chunked {
		var out bytes.Buffer
		for {
			szLine, err := rd.ReadString('\n')
			if err != nil {
				return r, err
			}
			sz, err := strconv.ParseInt(strings.TrimSpace(szLine), 16, 64)
			if err != nil {
				return r, err
			}
			if sz == 0 {
				_, _ = rd.ReadString('\n')
				break
			}
			if sz < 0 || sz > 4*1024*1024 {
				return r, fmt.Errorf("chunk size %d out of bounds", sz)
			}
			if int(sz) > len(*bodyBuf) {
				*bodyBuf = make([]byte, sz)
			}
			if _, err := io.ReadFull(rd, (*bodyBuf)[:sz]); err != nil {
				return r, err
			}
			out.Write((*bodyBuf)[:sz])
			_, _ = rd.ReadString('\n')
		}
		r.body = out.Bytes()
		return r, nil
	}
	if cl < 0 || cl > 4*1024*1024 {
		return r, fmt.Errorf("invalid content-length %d", cl)
	}
	if cl > len(*bodyBuf) {
		*bodyBuf = make([]byte, cl)
	}
	if _, err := io.ReadFull(rd, (*bodyBuf)[:cl]); err != nil {
		return r, err
	}
	r.body = (*bodyBuf)[:cl]
	return r, nil
}

func reqPath(mode string) string {
	switch mode {
	case "json":
		return "/json"
	case "db":
		return "/db"
	case "queries":
		return "/queries?queries=" + strconv.Itoa(queriesN)
	case "fortunes":
		return "/fortunes"
	case "updates":
		return "/updates?queries=" + strconv.Itoa(queriesN)
	}
	return "/"
}

var (
	jsonBody    = []byte(`{"message":"Hello, World!"}`)
	escScript   = []byte("&lt;script&gt;")
	rawScript   = []byte("<script>")
	trOpen      = []byte("<tr>")
	idKey       = []byte(`"id":`)
	randKey     = []byte(`"randomNumber":`)
	fortuneBody = expectedFortunes()
)

func statusOK(r resp) bool {
	return r.status == "HTTP/1.1 200" || strings.HasPrefix(r.status, "HTTP/1.1 200 ")
}

func contentTypeOK(r resp, want string) bool {
	return strings.EqualFold(strings.ReplaceAll(r.ctype, " ", ""), want)
}

// Check status, MIME type and response shape on every measured request.
func quickCheck(mode string, r resp) error {
	mime := "application/json"
	if mode == "fortunes" {
		mime = "text/html;charset=utf-8"
	}
	if !statusOK(r) || !contentTypeOK(r, mime) {
		return fmt.Errorf("bad HTTP response: %q (%q)", r.status, r.ctype)
	}
	b := r.body
	switch mode {
	case "json":
		if !bytes.Equal(b, jsonBody) {
			return fmt.Errorf("bad /json body %q", b)
		}
	case "db":
		if len(b) < 2 || b[0] != '{' || bytes.Count(b, idKey) != 1 || bytes.Count(b, randKey) != 1 {
			return fmt.Errorf("bad /db body %q", b)
		}
	case "queries", "updates":
		if len(b) < 2 || b[0] != '[' || bytes.Count(b, idKey) != queriesN || bytes.Count(b, randKey) != queriesN {
			return fmt.Errorf("bad /%s body %q", mode, b)
		}
	case "fortunes":
		if bytes.Count(b, trOpen) != 14 || !bytes.Contains(b, escScript) || bytes.Contains(b, rawScript) {
			return fmt.Errorf("bad /fortunes body %q", b)
		}
	}
	return nil
}

func dial(port int) net.Conn {
	c, err := net.DialTimeout("tcp", fmt.Sprintf("127.0.0.1:%d", port), 5*time.Second)
	if err != nil {
		fmt.Fprintf(os.Stderr, "dial err: %v\n", err)
		os.Exit(1)
	}
	if tc, ok := c.(*net.TCPConn); ok {
		_ = tc.SetNoDelay(true)
	}
	return c
}

func wire(path string, port int) []byte {
	return []byte(fmt.Sprintf("GET %s HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nConnection: keep-alive\r\n\r\n", path, port))
}

func runLoad(mode string, port, clients, reqsPerClient, warmup int) {
	conns := make([]net.Conn, clients)
	for i := range conns {
		conns[i] = dial(port)
	}
	defer func() {
		for _, c := range conns {
			c.Close()
		}
	}()
	w := wire(reqPath(mode), port)
	total := clients * reqsPerClient
	lats := make([]int64, total)
	var bytesIn int64
	var mu sync.Mutex
	var ready, wg sync.WaitGroup
	start := make(chan struct{})
	fail := func(f string, a ...any) {
		fmt.Fprintf(os.Stderr, "FAIL [%s]: "+f+"\n", append([]any{mode}, a...)...)
		os.Exit(1)
	}
	var t0all time.Time
	for c := 0; c < clients; c++ {
		ready.Add(1)
		wg.Add(1)
		go func(cid int) {
			defer wg.Done()
			conn := conns[cid]
			_ = conn.SetDeadline(time.Now().Add(120 * time.Second))
			rd := bufio.NewReaderSize(conn, 65536)
			bb := make([]byte, 65536)
			for i := 0; i < warmup; i++ {
				if _, err := conn.Write(w); err != nil {
					fail("warmup write: %v", err)
				}
				r, err := readResp(rd, &bb)
				if err != nil {
					fail("warmup read: %v", err)
				}
				if err := quickCheck(mode, r); err != nil {
					fail("warmup: %v", err)
				}
			}
			ready.Done()
			<-start
			base := cid * reqsPerClient
			var nb int64
			for i := 0; i < reqsPerClient; i++ {
				t0 := time.Now()
				if _, err := conn.Write(w); err != nil {
					fail("write: %v", err)
				}
				r, err := readResp(rd, &bb)
				if err != nil {
					fail("read: %v", err)
				}
				lats[base+i] = time.Since(t0).Nanoseconds()
				if err := quickCheck(mode, r); err != nil {
					fail("%v", err)
				}
				nb += int64(len(r.body))
			}
			mu.Lock()
			bytesIn += nb
			mu.Unlock()
		}(c)
	}
	ready.Wait()
	t0all = time.Now()
	close(start)
	wg.Wait()
	elapsed := time.Since(t0all)
	sort.Slice(lats, func(i, j int) bool { return lats[i] < lats[j] })
	p50 := float64(lats[total/2]) / 1000.0
	p99 := float64(lats[(total*99)/100]) / 1000.0
	s := sample{float64(total) / elapsed.Seconds(), p50, p99, float64(elapsed.Nanoseconds()) / 1e6, bytesIn, total}
	if err := json.NewEncoder(os.Stdout).Encode(s); err != nil {
		fail("encode sample: %v", err)
	}
}

// ---------------------------------------------------------------------------
// Strict verification
// ---------------------------------------------------------------------------

type world struct {
	ID           int `json:"id"`
	RandomNumber int `json:"randomNumber"`
}

var fortunes = []struct {
	id  int
	msg string
}{
	{11, `<script>alert("This should not be displayed in a browser alert box.");</script>`},
	{4, "A bad random number generator: 1, 1, 1, 1, 1, 4.33e+67, 1, 1, 1"},
	{5, "A computer program does what you tell it to do, not what you want it to do."},
	{2, "A computer scientist is someone who fixes things that aren't broken."},
	{8, "A list is only as strong as its weakest link. \u2014 Donald Knuth"},
	{0, "Additional fortune added at request time."},
	{3, "After enough decimal points, nobody gives a damn."},
	{7, "Any program that runs right is obsolete."},
	{10, "Computers make very fast, very accurate mistakes."},
	{6, "Emacs is a nice operating system, but I prefer UNIX. \u2014 Tom Christaensen"},
	{9, "Feature: A bug with seniority."},
	{1, "fortune: No such file or directory"},
	{12, "\u30d5\u30ec\u30fc\u30e0\u30ef\u30fc\u30af\u306e\u30d9\u30f3\u30c1\u30de\u30fc\u30af"},
}

func canonEscape(s string) string {
	r := strings.NewReplacer("&", "&amp;", "<", "&lt;", ">", "&gt;")
	return r.Replace(s)
}

// expectedFortunes is the canonical TechEmpower document after normalizeHTML (quotes compared as raw characters).
func expectedFortunes() string {
	var b strings.Builder
	b.WriteString("<!DOCTYPE html><html><head><title>Fortunes</title></head><body><table><tr><th>id</th><th>message</th></tr>")
	for _, f := range fortunes {
		fmt.Fprintf(&b, "<tr><td>%d</td><td>%s</td></tr>", f.id, canonEscape(f.msg))
	}
	b.WriteString("</table></body></html>")
	return b.String()
}

// normalizeHTML decodes the quote entity spellings that template engines are free to choose (&quot; &#34; &#39;
// &#x27;, Go's &#43; ...) and drops inter-tag newlines and indentation, as the TechEmpower fortunes verifier does. &, < and >
// stay escaped, so an unescaped <script> payload still fails the exact comparison.
func normalizeHTML(s string) string {
	r := strings.NewReplacer("&quot;", `"`, "&#34;", `"`, "&#x22;", `"`, "&#39;", "'", "&#x27;", "'", "&apos;", "'", "&#039;", "'", "&#43;", "+", "&#x2b;", "+")
	s = r.Replace(s)
	lines := strings.Split(s, "\n")
	for i := range lines {
		lines[i] = strings.TrimSpace(lines[i])
	}
	s = strings.Join(lines, "")
	if strings.HasPrefix(strings.ToLower(s), "<!doctype html>") {
		s = "<!DOCTYPE html>" + s[len("<!doctype html>"):]
	}
	return s
}

type verifier struct {
	port int
	conn net.Conn
	rd   *bufio.Reader
	bb   []byte
	errs []string
}

func (v *verifier) get(path string) resp {
	if _, err := v.conn.Write(wire(path, v.port)); err != nil {
		fmt.Fprintf(os.Stderr, "FAIL verify write %s: %v\n", path, err)
		os.Exit(1)
	}
	r, err := readResp(v.rd, &v.bb)
	if err != nil {
		fmt.Fprintf(os.Stderr, "FAIL verify read %s: %v\n", path, err)
		os.Exit(1)
	}
	r.body = append([]byte(nil), r.body...)
	return r
}

func (v *verifier) failf(f string, a ...any) { v.errs = append(v.errs, fmt.Sprintf(f, a...)) }

func (v *verifier) expect200(path string, r resp, ctype string) bool {
	if !statusOK(r) {
		v.failf("%s: status %q", path, r.status)
		return false
	}
	if !contentTypeOK(r, ctype) {
		v.failf("%s: content-type %q, want %s", path, r.ctype, ctype)
		return false
	}
	return true
}

func (v *verifier) worldOK(path string, w world) bool {
	if w.ID < 1 || w.ID > 10000 || w.RandomNumber < 1 || w.RandomNumber > 10000 {
		v.failf("%s: row out of range %+v", path, w)
		return false
	}
	return true
}

func (v *verifier) checkRows(path string, want int) []world {
	r := v.get(path)
	if !v.expect200(path, r, "application/json") {
		return nil
	}
	var rows []world
	if err := json.Unmarshal(r.body, &rows); err != nil {
		v.failf("%s: invalid JSON array %q: %v", path, r.body, err)
		return nil
	}
	if len(rows) != want {
		v.failf("%s: %d rows, want %d", path, len(rows), want)
	}
	for _, w := range rows {
		v.worldOK(path, w)
	}
	return rows
}

func runVerify(port int) {
	v := &verifier{port: port, conn: dial(port), bb: make([]byte, 65536)}
	defer v.conn.Close()
	_ = v.conn.SetDeadline(time.Now().Add(20 * time.Second))
	v.rd = bufio.NewReaderSize(v.conn, 65536)

	r := v.get("/json")
	if v.expect200("/json", r, "application/json") {
		var m map[string]any
		if err := json.Unmarshal(r.body, &m); err != nil || len(m) != 1 || m["message"] != "Hello, World!" {
			v.failf("/json: body %q", r.body)
		}
	}
	// Sampling is with replacement. Allow bounded retries for natural collisions.
	const distinctDBIDs, maxDBProbes = 64, 96
	seen := map[int]bool{}
	for i := 0; i < maxDBProbes && len(seen) < distinctDBIDs; i++ {
		r = v.get("/db")
		if !v.expect200("/db", r, "application/json") {
			break
		}
		var w world
		if err := json.Unmarshal(r.body, &w); err != nil || bytes.HasPrefix(bytes.TrimSpace(r.body), []byte("[")) {
			v.failf("/db: body %q is not a single object", r.body)
			break
		}
		v.worldOK("/db", w)
		seen[w.ID] = true
		if w.RandomNumber != w.ID*73%10000+1 {
			v.failf("/db: unexpected seed for id %d", w.ID)
		}
	}
	if len(seen) != distinctDBIDs {
		v.failf("/db: only %d distinct ids after at most %d requests (want %d)", len(seen), maxDBProbes, distinctDBIDs)
	}
	for _, c := range []struct {
		q    string
		want int
	}{{"20", 20}, {"1", 1}, {"500", 500}, {"0", 1}, {"", 1}, {"foo", 1}, {"501", 500}, {"-5", 1}, {"20bad", 1}, {"%32%30", 20}, {"9999999999999999999999", 500}} {
		v.checkRows("/queries?queries="+c.q, c.want)
	}
	v.checkRows("/queries", 1)
	for _, c := range []struct {
		q    string
		want int
	}{{"20", 20}, {"1", 1}, {"501", 500}, {"0", 1}, {"foo", 1}} {
		v.checkRows("/updates?queries="+c.q, c.want)
	}
	// After the last update, verify rows genuinely mutated away from initial seed values and reread committed values.
	written := make(map[int]int)
	mutated := 0
	for _, row := range v.checkRows("/updates?queries=500", 500) {
		written[row.ID] = row.RandomNumber
	}
	for id, val := range written {
		if val != id*73%10000+1 {
			mutated++
		}
	}
	if mutated < 200 {
		v.failf("/updates: only %d/%d distinct rows mutated away from initial seed", mutated, len(written))
	}
	matched := 0
	matchedMutated := 0
	for i := 0; i < 8; i++ {
		for _, row := range v.checkRows("/queries?queries=500", 500) {
			if want, ok := written[row.ID]; ok {
				matched++
				if want != row.ID*73%10000+1 {
					matchedMutated++
				}
				if row.RandomNumber != want {
					v.failf("id %d: read %d after committing %d", row.ID, row.RandomNumber, want)
				}
			}
		}
	}
	if matched < 20 || matchedMutated < 20 {
		v.failf("insufficient update/read overlap: matched=%d mutated=%d", matched, matchedMutated)
	}
	r = v.get("/fortunes")
	if v.expect200("/fortunes", r, "text/html;charset=utf-8") {
		got := normalizeHTML(string(r.body))
		if got != fortuneBody {
			v.failf("/fortunes: body mismatch\n got: %s\nwant: %s", got, fortuneBody)
		}
		if bytes.Contains(r.body, rawScript) || !bytes.Contains(r.body, escScript) {
			v.failf("/fortunes: <script> payload not escaped")
		}
	}
	if len(v.errs) > 0 {
		for _, e := range v.errs {
			fmt.Fprintf(os.Stderr, "FAIL %s\n", e)
		}
		os.Exit(1)
	}
	fmt.Println("verify=ok endpoints=5 db_distinct_ids=" + strconv.Itoa(len(seen)))
}

func main() {
	if len(os.Args) >= 2 && os.Args[1] == "suite" {
		ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
		defer stop()
		if err := runSuite(ctx, os.Args[2:]); err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		return
	}
	if os.Getenv("GOMAXPROCS") == "" && runtime.NumCPU() > 8 {
		runtime.GOMAXPROCS(8)
	}
	if len(os.Args) >= 3 && os.Args[1] == "verify" {
		runVerify(mustAtoi(os.Args[2]))
		return
	}
	if len(os.Args) < 5 {
		fmt.Fprintf(os.Stderr, "Usage: te_loadgen verify <port> | te_loadgen <json|db|queries|fortunes|updates> <port> <clients> <reqs_per_client> [warmup]\n")
		os.Exit(2)
	}
	warm := 50
	if len(os.Args) >= 6 {
		warm = mustAtoi(os.Args[5])
	}
	switch os.Args[1] {
	case "json", "db", "queries", "fortunes", "updates":
	default:
		fmt.Fprintf(os.Stderr, "unknown mode %q\n", os.Args[1])
		os.Exit(2)
	}
	runLoad(os.Args[1], mustAtoi(os.Args[2]), mustAtoi(os.Args[3]), mustAtoi(os.Args[4]), warm)
}

type sample struct {
	Rate      float64 `json:"req_per_sec"`
	P50       float64 `json:"p50_us"`
	P99       float64 `json:"p99_us"`
	Elapsed   float64 `json:"elapsed_ms"`
	BodyBytes int64   `json:"body_bytes"`
	Validated int     `json:"validated"`
}

type series struct {
	Samples []sample `json:"samples"`
	Rate    float64  `json:"median_req_per_sec"`
	MinRate float64  `json:"min_req_per_sec"`
	MaxRate float64  `json:"max_req_per_sec"`
	P50     float64  `json:"median_p50_us"`
	P99     float64  `json:"median_p99_us"`
}

func median(samples []sample, metric func(sample) float64) float64 {
	v := make([]float64, len(samples))
	for i, s := range samples {
		v[i] = metric(s)
	}
	sort.Float64s(v)
	return (v[(len(v)-1)/2] + v[len(v)/2]) / 2
}

const suiteClients, suiteRequests, suiteWarmup = 64, 500, 100
const alienNurseryKiB = 256

type arm struct {
	name string
	argv []string
}

func pinned(cpus string, argv []string) []string {
	if cpus != "" {
		return append([]string{"/usr/bin/taskset", "-c", cpus}, argv...)
	}
	return argv
}

// Isolate each fresh server in a process group and reap it on success or failure.
func serverRun(ctx context.Context, work string, a arm, use func(string) error) error {
	log, err := os.CreateTemp(work, a.name+"-*.log")
	if err != nil {
		return err
	}
	defer log.Close()
	argv := pinned(os.Getenv("SERVER_CPUS"), a.argv)
	cmd := exec.Command(argv[0], argv[1:]...)
	cmd.SysProcAttr = &syscall.SysProcAttr{Setpgid: true}
	cmd.Env = append(os.Environ(), "GOMAXPROCS=4", "ALIEN_ACR_WORKERS=4", "ALIEN_ACR_NURSERY_KB="+strconv.Itoa(alienNurseryKiB), "TMPDIR="+work)
	cmd.Stdout, cmd.Stderr = log, log
	if err := cmd.Start(); err != nil {
		return err
	}
	done := make(chan error, 1)
	go func() { done <- cmd.Wait() }()
	defer func() { _ = syscall.Kill(-cmd.Process.Pid, syscall.SIGKILL) }()
	start, cancel := context.WithTimeout(ctx, 20*time.Second)
	defer cancel()
	for {
		select {
		case err := <-done:
			b, _ := os.ReadFile(log.Name())
			return fmt.Errorf("server exited before readiness: %v\n%s", err, b)
		case <-start.Done():
			b, _ := os.ReadFile(log.Name())
			return fmt.Errorf("server not ready: %w\n%s", start.Err(), b)
		case <-time.After(25 * time.Millisecond):
			b, err := os.ReadFile(log.Name())
			if err != nil {
				return err
			}
			for _, line := range strings.Split(string(b), "\n") {
				if port, ok := strings.CutPrefix(line, "READY "); ok {
					if n, err := strconv.Atoi(port); err == nil && n > 0 && n <= 65535 {
						if err := use(port); err != nil {
							b, _ = os.ReadFile(log.Name())
							return fmt.Errorf("%w\n%s", err, b)
						}
						return nil
					}
				}
			}
		}
	}
}

func runClient(ctx context.Context, args ...string) ([]byte, error) {
	self, err := os.Executable()
	if err != nil {
		return nil, err
	}
	argv := pinned(os.Getenv("CLIENT_CPUS"), append([]string{self}, args...))
	cmd := exec.CommandContext(ctx, argv[0], argv[1:]...)
	cmd.Env = append(os.Environ(), "GOMAXPROCS=8")
	b, err := cmd.CombinedOutput()
	if err != nil {
		return nil, fmt.Errorf("%s: %w: %s", args[0], err, b)
	}
	return b, nil
}

func loadAverage() string {
	b, _ := os.ReadFile("/proc/loadavg")
	fields := strings.Fields(string(b))
	if len(fields) < 3 {
		return "unavailable"
	}
	return strings.Join(fields[:3], " ")
}

func runSuite(ctx context.Context, args []string) error {
	if len(args) != 7 {
		return fmt.Errorf("suite: expected OUTPUT WORK GO NODE BUN PYTHON RUNS")
	}
	out, work, goBin, node, bun, pyBin := args[0], args[1], args[2], args[3], args[4], args[5]
	runs, err := strconv.Atoi(args[6])
	if err != nil || runs < 3 || runs > 21 {
		return fmt.Errorf("RUNS must be in 3..21")
	}
	const dir = "bench/web/techempower/"
	arms := []arm{
		{"alien", []string{filepath.Join(work, "te_alien")}},
		{"go", []string{filepath.Join(work, "te_go")}},
		{"bun", []string{bun, dir + "te_bun.mjs"}},
		{"node", []string{node, dir + "te_node.mjs"}},
		{"python", []string{pyBin, dir + "te_python.py"}},
	}
	started := time.Now().UTC()
	loadStart := loadAverage()
	verified := map[string]string{}
	for _, a := range arms {
		err := serverRun(ctx, work, a, func(port string) error {
			b, err := runClient(ctx, "verify", port)
			if err == nil {
				verified[a.name] = strings.TrimSpace(string(b))
				fmt.Fprintln(os.Stderr, a.name, verified[a.name])
			}
			return err
		})
		if err != nil {
			return fmt.Errorf("verify %s: %w", a.name, err)
		}
	}
	modes := []string{"json", "db", "queries", "fortunes", "updates"}
	results := make(map[string]map[string]*series)
	for _, mode := range modes {
		results[mode] = make(map[string]*series)
		for _, a := range arms {
			results[mode][a.name] = &series{}
		}
	}
	for round := 0; round < runs; round++ {
		for m := range modes {
			mode := modes[(m+round)%len(modes)]
			for i := range arms {
				a := arms[(i+round+m)%len(arms)]
				var s sample
				err := serverRun(ctx, work, a, func(port string) error {
					b, err := runClient(ctx, mode, port, strconv.Itoa(suiteClients),
						strconv.Itoa(suiteRequests), strconv.Itoa(suiteWarmup))
					if err != nil {
						return err
					}
					return json.Unmarshal(b, &s)
				})
				if err != nil || s.Validated != suiteClients*suiteRequests {
					return fmt.Errorf("sample %d %s %s: validated=%d, error=%v", round+1, mode, a.name, s.Validated, err)
				}
				results[mode][a.name].Samples = append(results[mode][a.name].Samples, s)
				fmt.Fprintf(os.Stderr, "%d /%-8s %-6s %9.1f req/s\n", round+1, mode, a.name, s.Rate)
			}
		}
	}
	for _, byArm := range results {
		for _, s := range byArm {
			s.Rate = median(s.Samples, func(v sample) float64 { return v.Rate })
			s.MinRate, s.MaxRate = s.Samples[0].Rate, s.Samples[0].Rate
			for _, v := range s.Samples[1:] {
				s.MinRate = min(s.MinRate, v.Rate)
				s.MaxRate = max(s.MaxRate, v.Rate)
			}
			s.P50 = median(s.Samples, func(v sample) float64 { return v.P50 })
			s.P99 = median(s.Samples, func(v sample) float64 { return v.P99 })
		}
	}
	versions := map[string]string{}
	for name, argv := range map[string][]string{
		"go": {goBin, "version"}, "node": {node, "--version"},
		"bun": {bun, "--version"}, "python": {pyBin, "--version"},
	} {
		b, err := exec.CommandContext(ctx, argv[0], argv[1:]...).Output()
		if err != nil {
			return fmt.Errorf("version %s: %w", name, err)
		}
		versions[name] = strings.TrimSpace(string(b))
		if name == "go" { // Keep the upstream version, omit distribution packaging text.
			versions[name] = strings.Fields(versions[name])[2]
		}
	}
	return writeResults(out, map[string]any{
		"schema_version": 1,
		"meta": map[string]any{
			"started_utc": started, "platform": runtime.GOOS + "/" + runtime.GOARCH,
			"logical_cpus": runtime.NumCPU(), "loadavg_start": loadStart, "loadavg_end": loadAverage(),
			"server_cpus": os.Getenv("SERVER_CPUS"), "client_cpus": os.Getenv("CLIENT_CPUS"),
			"workers": 4, "clients": suiteClients, "runs": runs, "world_rows": 10000, "fortune_rows": 12,
			"alien_nursery_kib": alienNurseryKiB, "temp_filesystem_dir": filepath.Dir(work),
			"requests_per_client": suiteRequests, "warmup_per_client": suiteWarmup, "query_batch": queriesN,
			"versions": versions, "conformance": verified,
		}, "workloads": results,
	})
}

func writeResults(path string, result any) error {
	f, err := os.CreateTemp(filepath.Dir(path), ".te-results-*.json")
	if err != nil {
		return err
	}
	defer os.Remove(f.Name())
	enc := json.NewEncoder(f)
	enc.SetIndent("", "  ")
	err = enc.Encode(result)
	closeErr := f.Close()
	if err != nil {
		return err
	}
	if closeErr != nil {
		return closeErr
	}
	return os.Rename(f.Name(), path)
}
