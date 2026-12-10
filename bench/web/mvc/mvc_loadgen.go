// bench/web/mvc/mvc_loadgen.go -- Conformance verifier, HTTP/1.1 load generator, and suite orchestrator
// for the matched Multi-User Board MVC Benchmark (M1 SSR Index, M2 Bearer JSON API,
// M3 Form POST Create with CSRF+Changeset+DB commit, M4 422 Validation Error SSR re-render).
package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/url"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"regexp"
	"runtime"
	"sort"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"
)

type httpResp struct {
	status   int
	statusLn string
	headers  map[string]string
	cookies  []string
	body     []byte
}

func mustAtoi(s string) int {
	v, err := strconv.Atoi(s)
	if err != nil {
		fmt.Fprintf(os.Stderr, "bad int %q: %v\n", s, err)
		os.Exit(2)
	}
	return v
}

type clientConn struct {
	port       int
	conn       net.Conn
	rd         *bufio.Reader
	bb         []byte
	reconnects int64
}

func newClientConn(port int) (*clientConn, error) {
	cc := &clientConn{port: port, bb: make([]byte, 65536)}
	if err := cc.dial(); err != nil {
		return nil, err
	}
	return cc, nil
}

func (cc *clientConn) dial() error {
	if cc.conn != nil {
		_ = cc.conn.Close()
		cc.conn = nil
	}
	c, err := net.DialTimeout("tcp", fmt.Sprintf("127.0.0.1:%d", cc.port), 5*time.Second)
	if err != nil {
		return err
	}
	if tc, ok := c.(*net.TCPConn); ok {
		_ = tc.SetNoDelay(true)
	}
	cc.conn = c
	cc.rd = bufio.NewReaderSize(c, 65536)
	return nil
}

func (cc *clientConn) close() {
	if cc.conn != nil {
		_ = cc.conn.Close()
		cc.conn = nil
	}
}

func readResp(rd *bufio.Reader, bodyBuf *[]byte) (httpResp, error) {
	r := httpResp{headers: make(map[string]string, 12)}
	statusLine, err := rd.ReadString('\n')
	if err != nil {
		return r, err
	}
	r.statusLn = strings.TrimRight(statusLine, "\r\n")
	parts := strings.SplitN(r.statusLn, " ", 3)
	if len(parts) < 2 {
		return r, fmt.Errorf("malformed status line %q", r.statusLn)
	}
	st, err := strconv.Atoi(parts[1])
	if err != nil {
		return r, fmt.Errorf("bad status code %q", parts[1])
	}
	r.status = st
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
			if k == "set-cookie" {
				r.cookies = append(r.cookies, v)
			} else {
				r.headers[k] = v
			}
			switch k {
			case "content-length":
				cl, _ = strconv.Atoi(v)
			case "transfer-encoding":
				chunked = strings.Contains(strings.ToLower(v), "chunked")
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
			if sz < 0 || sz > 8*1024*1024 {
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
	if cl == -1 {
		// Read until EOF for Connection: close without Content-Length.
		b, err := io.ReadAll(rd)
		if err != nil {
			return r, err
		}
		r.body = b
		return r, nil
	}
	if cl < 0 || cl > 8*1024*1024 {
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

// doWire sends a pre-built HTTP/1.1 request, transparently reconnecting if the server closed the prior socket.
func (cc *clientConn) doWire(req []byte) (httpResp, error) {
	for attempt := 0; attempt < 2; attempt++ {
		if cc.conn == nil {
			if err := cc.dial(); err != nil {
				return httpResp{}, err
			}
			cc.reconnects++
		}
		_ = cc.conn.SetDeadline(time.Now().Add(30 * time.Second))
		if _, err := cc.conn.Write(req); err != nil {
			_ = cc.conn.Close()
			cc.conn = nil
			if attempt == 0 {
				continue
			}
			return httpResp{}, err
		}
		r, err := readResp(cc.rd, &cc.bb)
		if err != nil {
			_ = cc.conn.Close()
			cc.conn = nil
			if attempt == 0 {
				continue
			}
			return httpResp{}, err
		}
		if strings.EqualFold(r.headers["connection"], "close") {
			_ = cc.conn.Close()
			cc.conn = nil
		}
		return r, nil
	}
	return httpResp{}, fmt.Errorf("exhausted retries")
}

func buildReq(method, path string, port int, hdrs map[string]string, body string) []byte {
	var b strings.Builder
	fmt.Fprintf(&b, "%s %s HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nConnection: keep-alive\r\n", method, path, port)
	for k, v := range hdrs {
		fmt.Fprintf(&b, "%s: %s\r\n", k, v)
	}
	if len(body) > 0 || method == "POST" {
		fmt.Fprintf(&b, "Content-Length: %d\r\n", len(body))
	}
	b.WriteString("\r\n")
	b.WriteString(body)
	return []byte(b.String())
}

var csrfInputRe = regexp.MustCompile(`name="(?:u-)?_csrf"\s+value="([^"]+)"|value="([^"]+)"\s+name="(?:u-)?_csrf"`)

func extractCSRF(body []byte) string {
	m := csrfInputRe.FindSubmatch(body)
	if len(m) >= 3 {
		if len(m[1]) > 0 {
			return string(m[1])
		}
		return string(m[2])
	}
	return ""
}

func extractSessionCookie(cookies []string) string {
	for _, c := range cookies {
		semi := strings.IndexByte(c, ';')
		pair := c
		if semi >= 0 {
			pair = c[:semi]
		}
		if strings.HasPrefix(pair, "sid=") {
			return pair
		}
	}
	return ""
}

func isHTML(r httpResp) bool {
	ct := strings.ToLower(strings.ReplaceAll(r.headers["content-type"], " ", ""))
	return strings.HasPrefix(ct, "text/html")
}

func isJSON(r httpResp) bool {
	ct := strings.ToLower(strings.ReplaceAll(r.headers["content-type"], " ", ""))
	return strings.HasPrefix(ct, "application/json")
}

var (
	bPostCard  = []byte(`class="post-card"`)
	bEscScript = []byte(`&lt;script&gt;alert(1)&lt;/script&gt;`)
	bRawScript = []byte(`<script>alert(1)`)
	bSecret    = []byte(`secret-internal-`)
	bFieldErr  = []byte(`field-error`)
	bEsc422    = []byte(`&lt;script&gt;xss422&lt;/script&gt;`)
	bRaw422    = []byte(`<script>xss422`)
)

// ---------------------------------------------------------------------------
// Strict Conformance Verifier (runs on EVERY arm BEFORE any timing)
// ---------------------------------------------------------------------------

func runVerify(port int, token string) {
	cc, err := newClientConn(port)
	if err != nil {
		fmt.Fprintf(os.Stderr, "FAIL verify dial: %v\n", err)
		os.Exit(1)
	}
	defer cc.close()

	var errs []string
	var reqs, checks int
	fail := func(f string, a ...any) { errs = append(errs, fmt.Sprintf(f, a...)) }
	check := func(ok bool, f string, a ...any) {
		checks++
		if !ok {
			fail(f, a...)
		}
	}
	doReq := func(req []byte) (httpResp, error) {
		reqs++
		return cc.doWire(req)
	}
	origin := fmt.Sprintf("http://127.0.0.1:%d", port)

	// 1. M1 GET / without cookie -> 200, cookie, CSRF, 50 posts, 100 comments, escaped <script>, no secret leak.
	r1, err := doReq(buildReq("GET", "/", port, nil, ""))
	if err != nil {
		fmt.Fprintf(os.Stderr, "FAIL verify GET /: %v\n", err)
		os.Exit(1)
	}
	check(r1.status == 200 && isHTML(r1), "GET /: status=%d ctype=%q", r1.status, r1.headers["content-type"])
	check(strings.EqualFold(r1.headers["x-content-type-options"], "nosniff"),
		"GET /: missing nosniff header (%q)", r1.headers["x-content-type-options"])
	check(strings.EqualFold(r1.headers["x-frame-options"], "DENY"),
		"GET /: missing X-Frame-Options: DENY (%q)", r1.headers["x-frame-options"])
	cookie := extractSessionCookie(r1.cookies)
	check(cookie != "", "GET /: missing Set-Cookie sid")
	csrf := extractCSRF(r1.body)
	check(csrf != "", "GET /: missing hidden CSRF input")
	check(bytes.Count(r1.body, bPostCard) == 50,
		"GET /: expected 50 post cards, got %d", bytes.Count(r1.body, bPostCard))
	check(bytes.Count(r1.body, []byte("<li><strong>")) == 100,
		"GET /: expected 100 comments, got %d", bytes.Count(r1.body, []byte("<li><strong>")))
	check(bytes.Contains(r1.body, bEscScript) && !bytes.Contains(r1.body, bRawScript),
		"GET /: <script> payload not properly escaped")
	check(!bytes.Contains(r1.body, bSecret), "GET /: leaked private internal-note field")

	// 2. M1 GET / with session cookie -> 200, valid CSRF.
	r2, err := doReq(buildReq("GET", "/", port, map[string]string{"Cookie": cookie}, ""))
	check(err == nil && r2.status == 200 && isHTML(r2), "GET / (with cookie): err=%v status=%d", err, r2.status)
	if c2 := extractCSRF(r2.body); c2 != "" {
		csrf = c2
	}

	// 3. M2 Bearer JSON API: 401 without token, 401 with bad token, 200 with valid Bearer JWT.
	rUnauth, err := doReq(buildReq("GET", "/api/v1/posts", port, nil, ""))
	check(err == nil && rUnauth.status == 401,
		"GET /api/v1/posts (no auth): want 401, got %d (err=%v)", rUnauth.status, err)
	rBadTok, err := doReq(buildReq("GET", "/api/v1/posts", port, map[string]string{
		"Authorization": "Bearer invalid.token.sig",
	}, ""))
	check(err == nil && rBadTok.status == 401,
		"GET /api/v1/posts (bad token): want 401, got %d (err=%v)", rBadTok.status, err)
	rAPI, err := doReq(buildReq("GET", "/api/v1/posts", port, map[string]string{
		"Authorization": "Bearer " + token,
	}, ""))
	apiOK := err == nil && rAPI.status == 200 && isJSON(rAPI)
	check(apiOK, "GET /api/v1/posts (valid): status=%d ctype=%q err=%v", rAPI.status, rAPI.headers["content-type"], err)
	if apiOK {
		var rows []map[string]any
		jErr := json.Unmarshal(rAPI.body, &rows)
		check(jErr == nil && len(rows) == 50, "GET /api/v1/posts: invalid JSON or count=%d (err=%v)", len(rows), jErr)
		if jErr == nil && len(rows) == 50 {
			first := rows[0]
			hasAll := true
			for _, k := range []string{"id", "title", "body", "author-id", "created-at"} {
				if _, ok := first[k]; !ok {
					hasAll = false
				}
			}
			check(hasAll, "GET /api/v1/posts: missing required public keys in %v", first)
			_, leak := first["internal-note"]
			check(!leak && !bytes.Contains(rAPI.body, bSecret), "GET /api/v1/posts: leaked private internal-note")
		}
	}

	// 4. CSRF & Origin rejection (403).
	formHdrs := map[string]string{
		"Cookie":         cookie,
		"Origin":         origin,
		"Sec-Fetch-Site": "same-origin",
		"Content-Type":   "application/x-www-form-urlencoded",
	}
	rNoCSRF, err := doReq(buildReq("POST", "/posts", port, formHdrs, "title=NoCsrf&body=Blocked"))
	check(err == nil && rNoCSRF.status == 403,
		"POST /posts (no CSRF): want 403, got %d (err=%v)", rNoCSRF.status, err)
	rBadCSRF, err := doReq(buildReq("POST", "/posts", port, formHdrs, "title=BadCsrf&body=Blocked&_csrf=bogus"))
	check(err == nil && rBadCSRF.status == 403,
		"POST /posts (bad CSRF): want 403, got %d (err=%v)", rBadCSRF.status, err)
	evilHdrs := map[string]string{
		"Cookie":         cookie,
		"Origin":         "https://evil.example",
		"Sec-Fetch-Site": "cross-site",
		"Content-Type":   "application/x-www-form-urlencoded",
	}
	rEvilOrig, err := doReq(buildReq("POST", "/posts", port, evilHdrs,
		"title=Evil&body=Blocked&_csrf="+url.QueryEscape(csrf)))
	check(err == nil && rEvilOrig.status == 403,
		"POST /posts (bad Origin): want 403, got %d (err=%v)", rEvilOrig.status, err)

	// 5. M4 Validation Error (422 SSR re-render + escaping + no DB write).
	badForm := "title=&body=" + url.QueryEscape("Check <script>xss422</script>") + "&_csrf=" + url.QueryEscape(csrf)
	r422, err := doReq(buildReq("POST", "/posts", port, formHdrs, badForm))
	ok422 := err == nil && r422.status == 422 && isHTML(r422)
	check(ok422, "POST /posts (invalid): want 422 HTML, got status=%d ctype=%q err=%v", r422.status, r422.headers["content-type"], err)
	if ok422 {
		check(bytes.Contains(r422.body, bFieldErr), "POST /posts (422): missing field-error class")
		check(bytes.Contains(r422.body, bEsc422) && !bytes.Contains(r422.body, bRaw422),
			"POST /posts (422): submitted XSS payload not escaped in re-rendered form")
	}
	r404, err := doReq(buildReq("GET", "/posts/51", port, map[string]string{"Cookie": cookie}, ""))
	check(err == nil && r404.status == 404,
		"GET /posts/51 after 422: want 404, got %d (err=%v)", r404.status, err)

	// 6. M3 Valid Form POST Create -> 303 + read-after-write + mass-assignment ignored.
	goodForm := "title=" + url.QueryEscape("Created <script>ok</script>") +
		"&body=" + url.QueryEscape("Saved body") +
		"&internal-note=hacked&_csrf=" + url.QueryEscape(csrf)
	r303, err := doReq(buildReq("POST", "/posts", port, formHdrs, goodForm))
	ok303 := err == nil && r303.status == 303
	check(ok303, "POST /posts (valid): want 303, got %d (err=%v)", r303.status, err)
	if ok303 {
		loc := r303.headers["location"]
		check(loc == "/posts/51", "POST /posts (valid): want Location /posts/51, got %q", loc)
		rShow, err := doReq(buildReq("GET", loc, port, map[string]string{"Cookie": cookie}, ""))
		okShow := err == nil && rShow.status == 200 && isHTML(rShow)
		check(okShow, "GET %s after create: status=%d err=%v", loc, rShow.status, err)
		if okShow {
			check(bytes.Contains(rShow.body, []byte("&lt;script&gt;ok&lt;/script&gt;")) &&
				!bytes.Contains(rShow.body, []byte("<script>ok")),
				"GET %s: created title not escaped", loc)
			check(!bytes.Contains(rShow.body, []byte("hacked")),
				"GET %s: mass-assignment internal-note leaked", loc)
		}
	}

	if len(errs) > 0 {
		for _, e := range errs {
			fmt.Fprintf(os.Stderr, "FAIL %s\n", e)
		}
		os.Exit(1)
	}
	fmt.Printf("verify=ok requests=%d checks=%d m1_posts=50 m1_comments=100 csrf_403=ok m4_422=ok m3_303=ok api_401_200=ok\n",
		reqs, checks)
}

// ---------------------------------------------------------------------------
// Load Runner
// ---------------------------------------------------------------------------

type sample struct {
	Rate       float64 `json:"req_per_sec"`
	P50        float64 `json:"p50_us"`
	P99        float64 `json:"p99_us"`
	Elapsed    float64 `json:"elapsed_ms"`
	BodyBytes  int64   `json:"body_bytes"`
	Validated  int     `json:"validated"`
	Reconnects int64   `json:"reconnects"`
	PeakRSSMB  float64 `json:"peak_rss_mb"`
}

func checkLoadResp(mode string, r httpResp) error {
	switch mode {
	case "m1":
		if r.status != 200 || !isHTML(r) || !bytes.Contains(r.body, bEscScript) || bytes.Contains(r.body, bRawScript) {
			return fmt.Errorf("bad m1 resp status=%d len=%d", r.status, len(r.body))
		}
	case "m2":
		if r.status != 200 || !isJSON(r) || len(r.body) < 100 || r.body[0] != '[' || bytes.Contains(r.body, bSecret) {
			return fmt.Errorf("bad m2 resp status=%d len=%d", r.status, len(r.body))
		}
	case "m3":
		if r.status != 303 || !strings.HasPrefix(r.headers["location"], "/posts/") {
			return fmt.Errorf("bad m3 resp status=%d loc=%q", r.status, r.headers["location"])
		}
	case "m4":
		if r.status != 422 || !isHTML(r) || !bytes.Contains(r.body, bFieldErr) || !bytes.Contains(r.body, bEsc422) || bytes.Contains(r.body, bRaw422) {
			return fmt.Errorf("bad m4 resp status=%d len=%d", r.status, len(r.body))
		}
	}
	return nil
}

func runLoad(mode string, port int, token string, clients, minReqsPerClient, warmup, minSampleMS int) {
	perClientLats := make([][]int64, clients)
	var bytesIn, totalReconn int64
	var mu sync.Mutex
	var ready, wg sync.WaitGroup
	start := make(chan struct{})
	fail := func(f string, a ...any) {
		fmt.Fprintf(os.Stderr, "FAIL [%s]: "+f+"\n", append([]any{mode}, a...)...)
		os.Exit(1)
	}
	origin := fmt.Sprintf("http://127.0.0.1:%d", port)
	minDur := time.Duration(minSampleMS) * time.Millisecond
	var t0all time.Time

	for c := 0; c < clients; c++ {
		ready.Add(1)
		wg.Add(1)
		go func(cid int) {
			defer wg.Done()
			cc, err := newClientConn(port)
			if err != nil {
				fail("dial: %v", err)
			}
			defer cc.close()

			var reqWire []byte
			if mode == "m2" {
				reqWire = buildReq("GET", "/api/v1/posts", port, map[string]string{
					"Authorization": "Bearer " + token,
				}, "")
			} else {
				// Bootstrap session cookie + CSRF token for this client.
				r0, err := cc.doWire(buildReq("GET", "/", port, nil, ""))
				if err != nil || r0.status != 200 {
					fail("bootstrap GET /: status=%d err=%v", r0.status, err)
				}
				cookie := extractSessionCookie(r0.cookies)
				csrf := extractCSRF(r0.body)
				if cookie == "" || csrf == "" {
					fail("bootstrap missing cookie or csrf")
				}
				switch mode {
				case "m1":
					reqWire = buildReq("GET", "/", port, map[string]string{"Cookie": cookie}, "")
				case "m3":
					body := fmt.Sprintf("title=Bench+Post+%d&body=Hello+world+safe+post&_csrf=%s",
						cid, url.QueryEscape(csrf))
					reqWire = buildReq("POST", "/posts", port, map[string]string{
						"Cookie":         cookie,
						"Origin":         origin,
						"Sec-Fetch-Site": "same-origin",
						"Content-Type":   "application/x-www-form-urlencoded",
					}, body)
				case "m4":
					body := "title=&body=" + url.QueryEscape("Check <script>xss422</script>") +
						"&_csrf=" + url.QueryEscape(csrf)
					reqWire = buildReq("POST", "/posts", port, map[string]string{
						"Cookie":         cookie,
						"Origin":         origin,
						"Sec-Fetch-Site": "same-origin",
						"Content-Type":   "application/x-www-form-urlencoded",
					}, body)
				}
			}

			for i := 0; i < warmup; i++ {
				r, err := cc.doWire(reqWire)
				if err != nil {
					fail("warmup: %v", err)
				}
				if err := checkLoadResp(mode, r); err != nil {
					fail("warmup: %v", err)
				}
			}
			cc.reconnects = 0
			ready.Done()
			<-start

			localLats := make([]int64, 0, minReqsPerClient*2)
			var nb int64
			for i := 0; i < minReqsPerClient || (minDur > 0 && time.Since(t0all) < minDur); i++ {
				t0 := time.Now()
				r, err := cc.doWire(reqWire)
				if err != nil {
					fail("req %d: %v", i, err)
				}
				localLats = append(localLats, time.Since(t0).Nanoseconds())
				if err := checkLoadResp(mode, r); err != nil {
					fail("req %d: %v", i, err)
				}
				nb += int64(len(r.body))
			}
			perClientLats[cid] = localLats
			mu.Lock()
			bytesIn += nb
			totalReconn += cc.reconnects
			mu.Unlock()
		}(c)
	}

	ready.Wait()
	t0all = time.Now()
	close(start)
	wg.Wait()
	elapsed := time.Since(t0all)
	total := 0
	for _, sl := range perClientLats {
		total += len(sl)
	}
	lats := make([]int64, 0, total)
	for _, sl := range perClientLats {
		lats = append(lats, sl...)
	}
	sort.Slice(lats, func(i, j int) bool { return lats[i] < lats[j] })
	p50 := float64(lats[total/2]) / 1000.0
	p99 := float64(lats[(total*99)/100]) / 1000.0
	s := sample{
		Rate:       float64(total) / elapsed.Seconds(),
		P50:        p50,
		P99:        p99,
		Elapsed:    float64(elapsed.Nanoseconds()) / 1e6,
		BodyBytes:  bytesIn,
		Validated:  total,
		Reconnects: totalReconn,
	}
	if err := json.NewEncoder(os.Stdout).Encode(s); err != nil {
		fail("encode: %v", err)
	}
}

// ---------------------------------------------------------------------------
// Suite Orchestrator
// ---------------------------------------------------------------------------

type series struct {
	Samples         []sample `json:"samples"`
	Rate            float64  `json:"median_req_per_sec"`
	MinRate         float64  `json:"min_req_per_sec"`
	MaxRate         float64  `json:"max_req_per_sec"`
	IQRRate         float64  `json:"iqr_req_per_sec"`
	P50             float64  `json:"median_p50_us"`
	MinP50          float64  `json:"min_p50_us"`
	MaxP50          float64  `json:"max_p50_us"`
	P99             float64  `json:"median_p99_us"`
	MinP99          float64  `json:"min_p99_us"`
	MaxP99          float64  `json:"max_p99_us"`
	RSS             float64  `json:"median_rss_mb"`
	MinRSS          float64  `json:"min_rss_mb"`
	MaxRSS          float64  `json:"max_rss_mb"`
	BodyBytesPerReq float64  `json:"median_body_bytes_per_req"`
	TotalReconnects int64    `json:"total_reconnects"`
}

func sortedVals(samples []sample, metric func(sample) float64) []float64 {
	v := make([]float64, len(samples))
	for i, s := range samples {
		v[i] = metric(s)
	}
	sort.Float64s(v)
	return v
}

func quantile(v []float64, q float64) float64 {
	if len(v) == 0 {
		return 0
	}
	if len(v) == 1 {
		return v[0]
	}
	pos := q * float64(len(v)-1)
	lo := int(pos)
	hi := lo + 1
	if hi >= len(v) {
		return v[len(v)-1]
	}
	frac := pos - float64(lo)
	return v[lo]*(1.0-frac) + v[hi]*frac
}

func summarize(s *series) {
	rates := sortedVals(s.Samples, func(v sample) float64 { return v.Rate })
	p50s := sortedVals(s.Samples, func(v sample) float64 { return v.P50 })
	p99s := sortedVals(s.Samples, func(v sample) float64 { return v.P99 })
	rsss := sortedVals(s.Samples, func(v sample) float64 { return v.PeakRSSMB })
	bprs := sortedVals(s.Samples, func(v sample) float64 {
		if v.Validated <= 0 {
			return 0
		}
		return float64(v.BodyBytes) / float64(v.Validated)
	})
	s.Rate, s.MinRate, s.MaxRate = quantile(rates, 0.5), rates[0], rates[len(rates)-1]
	s.IQRRate = quantile(rates, 0.75) - quantile(rates, 0.25)
	s.P50, s.MinP50, s.MaxP50 = quantile(p50s, 0.5), p50s[0], p50s[len(p50s)-1]
	s.P99, s.MinP99, s.MaxP99 = quantile(p99s, 0.5), p99s[0], p99s[len(p99s)-1]
	s.RSS, s.MinRSS, s.MaxRSS = quantile(rsss, 0.5), rsss[0], rsss[len(rsss)-1]
	s.BodyBytesPerReq = quantile(bprs, 0.5)
	var reconn int64
	for _, v := range s.Samples {
		reconn += v.Reconnects
	}
	s.TotalReconnects = reconn
}

// measurePgrpVmHWMKB sums /proc/<pid>/status VmHWM across all processes in pgid.
func measurePgrpVmHWMKB(pgid int) int64 {
	entries, err := os.ReadDir("/proc")
	if err != nil {
		return 0
	}
	var totalKB int64
	for _, e := range entries {
		pid, err := strconv.Atoi(e.Name())
		if err != nil {
			continue
		}
		gotPgid, err := syscall.Getpgid(pid)
		if err != nil || gotPgid != pgid {
			continue
		}
		b, err := os.ReadFile(fmt.Sprintf("/proc/%d/status", pid))
		if err != nil {
			continue
		}
		for _, ln := range strings.Split(string(b), "\n") {
			if strings.HasPrefix(ln, "VmHWM:") {
				fs := strings.Fields(ln)
				if len(fs) >= 2 {
					if kb, err := strconv.ParseInt(fs[1], 10, 64); err == nil {
						totalKB += kb
					}
				}
				break
			}
		}
	}
	return totalKB
}

type arm struct {
	name string
	argv []string
}

func pinned(cpus string, argv []string) []string {
	if cpus != "" {
		ts := os.Getenv("TASKSET_BIN")
		if ts == "" {
			if p, err := exec.LookPath("taskset"); err == nil {
				ts = p
			} else {
				ts = "/usr/bin/taskset"
			}
		}
		return append([]string{ts, "-c", cpus}, argv...)
	}
	return argv
}

func serverRun(ctx context.Context, work string, a arm, use func(port, token string) error) (float64, error) {
	logf, err := os.CreateTemp(work, a.name+"-*.log")
	if err != nil {
		return 0, err
	}
	defer logf.Close()
	argv := pinned(os.Getenv("SERVER_CPUS"), a.argv)
	cmd := exec.Command(argv[0], argv[1:]...)
	cmd.SysProcAttr = &syscall.SysProcAttr{Setpgid: true}
	cmd.Env = append(os.Environ(), "GOMAXPROCS=4", "ALIEN_ACR_WORKERS=4", "ALIEN_ACR_NURSERY_KB=64", "TMPDIR="+work)
	cmd.Stdout, cmd.Stderr = logf, logf
	if err := cmd.Start(); err != nil {
		return 0, err
	}
	done := make(chan error, 1)
	go func() { done <- cmd.Wait() }()
	defer func() { _ = syscall.Kill(-cmd.Process.Pid, syscall.SIGKILL) }()

	start, cancel := context.WithTimeout(ctx, 45*time.Second)
	defer cancel()
	for {
		select {
		case err := <-done:
			b, _ := os.ReadFile(logf.Name())
			return 0, fmt.Errorf("server exited early: %v\n%s", err, b)
		case <-start.Done():
			b, _ := os.ReadFile(logf.Name())
			return 0, fmt.Errorf("server not ready: %w\n%s", start.Err(), b)
		case <-time.After(25 * time.Millisecond):
			b, err := os.ReadFile(logf.Name())
			if err != nil {
				return 0, err
			}
			var port, token string
			for _, ln := range strings.Split(string(b), "\n") {
				if v, ok := strings.CutPrefix(ln, "TOKEN "); ok {
					token = strings.TrimSpace(v)
				}
				if v, ok := strings.CutPrefix(ln, "READY "); ok {
					port = strings.TrimSpace(v)
				}
			}
			if port != "" && token != "" {
				if n, err := strconv.Atoi(port); err == nil && n > 0 && n <= 65535 {
					err := use(port, token)
					rssMB := float64(measurePgrpVmHWMKB(cmd.Process.Pid)) / 1024.0
					if err != nil {
						b, _ = os.ReadFile(logf.Name())
						return rssMB, fmt.Errorf("%w\n%s", err, b)
					}
					return rssMB, nil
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

func countLOC(path string) int {
	b, err := os.ReadFile(path)
	if err != nil {
		return 0
	}
	return bytes.Count(b, []byte("\n"))
}

func loadAverage() string {
	b, _ := os.ReadFile("/proc/loadavg")
	fs := strings.Fields(string(b))
	if len(fs) < 3 {
		return "unavailable"
	}
	return strings.Join(fs[:3], " ")
}

func cpuModel() string {
	b, err := os.ReadFile("/proc/cpuinfo")
	if err != nil {
		return "unknown"
	}
	for _, ln := range strings.Split(string(b), "\n") {
		if strings.HasPrefix(ln, "model name") {
			if idx := strings.IndexByte(ln, ':'); idx >= 0 {
				return strings.TrimSpace(ln[idx+1:])
			}
		}
	}
	return "unknown"
}

func envIntOr(key string, def int) int {
	if s := strings.TrimSpace(os.Getenv(key)); s != "" {
		if v, err := strconv.Atoi(s); err == nil && v >= 0 {
			return v
		}
	}
	return def
}

func sanitizeVersion(name, v string) string {
	v = strings.TrimSpace(v)
	if name == "go" && len(strings.Fields(v)) >= 3 {
		v = strings.Fields(v)[2]
	}
	if name == "python" {
		if idx := strings.IndexByte(v, '+'); idx >= 0 {
			v = v[:idx]
		}
	}
	return v
}

func runSuite(ctx context.Context, args []string) error {
	if len(args) != 11 {
		return fmt.Errorf("suite: expected OUTPUT WORK GO NODE BUN PYTHON RUNS ALIEN_MS RAW_MS GO_MS EXAMPLE_MS")
	}
	out, work, goBin, node, bun, pyBin := args[0], args[1], args[2], args[3], args[4], args[5]
	runs, err := strconv.Atoi(args[6])
	if err != nil || runs < 3 || runs > 21 {
		return fmt.Errorf("RUNS must be in 3..21")
	}
	alienCompileMS, _ := strconv.ParseFloat(args[7], 64)
	rawCompileMS, _ := strconv.ParseFloat(args[8], 64)
	goCompileMS, _ := strconv.ParseFloat(args[9], 64)
	exampleCompileMS, _ := strconv.ParseFloat(args[10], 64)

	const dir = "bench/web/mvc/"
	suiteClients := envIntOr("CLIENTS", 32)
	suiteRequests := envIntOr("REQS_PER_CLIENT", 250)
	suiteWarmup := envIntOr("WARMUP_PER_CLIENT", 64)
	suiteMinMS := envIntOr("MIN_SAMPLE_MS", 2000)

	arms := []arm{
		{"alienmvc", []string{filepath.Join(work, "mvc_alien")}},
		{"raw_alienweb", []string{filepath.Join(work, "mvc_raw_alienweb")}},
		{"go", []string{filepath.Join(work, "mvc_go")}},
		{"bun", []string{bun, dir + "mvc_bun.mjs"}},
		{"node", []string{node, dir + "mvc_node.mjs"}},
		{"python", []string{pyBin, dir + "mvc_python.py"}},
	}

	started := time.Now().UTC()
	loadStart := loadAverage()

	// Step 1: Conformance verification on EVERY arm BEFORE any timing.
	verified := map[string]string{}
	for _, a := range arms {
		_, err := serverRun(ctx, work, a, func(port, token string) error {
			b, err := runClient(ctx, "verify", port, token)
			if err == nil {
				verified[a.name] = strings.TrimSpace(string(b))
				fmt.Fprintln(os.Stderr, "[VERIFY]", a.name, verified[a.name])
			}
			return err
		})
		if err != nil {
			return fmt.Errorf("verify %s: %w", a.name, err)
		}
	}

	// Step 2: SafeHtmlBuilder microbenchmark (pinned to SERVER_CPUS if set).
	var htmlMicro []any
	microArgv := pinned(os.Getenv("SERVER_CPUS"), []string{filepath.Join(work, "mvc_html_micro")})
	microOut, err := exec.CommandContext(ctx, microArgv[0], microArgv[1:]...).CombinedOutput()
	if err != nil {
		return fmt.Errorf("html microbench: %w: %s", err, microOut)
	}
	if err := json.Unmarshal(bytes.TrimSpace(microOut), &htmlMicro); err != nil {
		return fmt.Errorf("html microbench json: %w (%s)", err, microOut)
	}
	fmt.Fprintf(os.Stderr, "[MICRO] %s\n", strings.TrimSpace(string(microOut)))

	// Step 3: M1-M4 timed sweep (rotating workloads and stacks across rounds).
	modes := []string{"m1", "m2", "m3", "m4"}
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
				rssMB, err := serverRun(ctx, work, a, func(port, token string) error {
					b, err := runClient(ctx, mode, port, token,
						strconv.Itoa(suiteClients), strconv.Itoa(suiteRequests),
						strconv.Itoa(suiteWarmup), strconv.Itoa(suiteMinMS))
					if err != nil {
						return err
					}
					return json.Unmarshal(b, &s)
				})
				if err != nil || s.Validated < suiteClients*suiteRequests {
					return fmt.Errorf("sample %d %s %s: validated=%d err=%v", round+1, mode, a.name, s.Validated, err)
				}
				s.PeakRSSMB = rssMB
				results[mode][a.name].Samples = append(results[mode][a.name].Samples, s)
				fmt.Fprintf(os.Stderr, "round=%d %-2s %-13s %9.1f req/s  p50=%7.1fus  p99=%8.1fus  rss=%5.1fMB  n=%6d  t=%6.0fms  reconn=%d\n",
					round+1, mode, a.name, s.Rate, s.P50, s.P99, s.PeakRSSMB, s.Validated, s.Elapsed, s.Reconnects)
			}
		}
	}
	for _, byArm := range results {
		for _, s := range byArm {
			summarize(s)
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
		versions[name] = sanitizeVersion(name, string(b))
	}

	appLOC := map[string]int{
		"alienmvc":              countLOC(dir + "mvc_alien.aln"),
		"raw_alienweb":          countLOC(dir + "mvc_raw_alienweb.aln"),
		"go":                    countLOC(dir + "mvc_go.go"),
		"node_entry":            countLOC(dir + "mvc_node.mjs"),
		"bun_entry":             countLOC(dir + "mvc_bun.mjs"),
		"js_shared_core":        countLOC(dir + "mvc_js_core.mjs"),
		"node_total":            countLOC(dir+"mvc_node.mjs") + countLOC(dir+"mvc_js_core.mjs"),
		"bun_total":             countLOC(dir+"mvc_bun.mjs") + countLOC(dir+"mvc_js_core.mjs"),
		"python":                countLOC(dir + "mvc_python.py"),
		"example_alienmvc":      countLOC("examples/mvc/alienmvc_board.aln"),
		"example_raw_fullstack": countLOC("examples/web/alienweb_fullstack.aln"),
	}

	coldCompileMS := map[string]any{
		"alienmvc":         alienCompileMS,
		"raw_alienweb":     rawCompileMS,
		"example_alienmvc": exampleCompileMS,
		"go":               goCompileMS,
		"bun":              nil,
		"node":             nil,
		"python":           nil,
	}

	return writeResults(out, map[string]any{
		"schema_version": 2,
		"meta": map[string]any{
			"started_utc":             started,
			"platform":                runtime.GOOS + "/" + runtime.GOARCH,
			"cpu_model":               cpuModel(),
			"logical_cpus":            runtime.NumCPU(),
			"loadavg_start":           loadStart,
			"loadavg_end":             loadAverage(),
			"server_cpus":             os.Getenv("SERVER_CPUS"),
			"client_cpus":             os.Getenv("CLIENT_CPUS"),
			"workers":                 4,
			"clients":                 suiteClients,
			"runs":                    runs,
			"requests_per_client_min": suiteRequests,
			"warmup_per_client":       suiteWarmup,
			"min_sample_ms":           suiteMinMS,
			"median_aggregation":      "per-metric median across runs",
			"seeded_posts":            50,
			"seeded_comments":         100,
			"alien_nursery_kib":       64,
			"versions":                versions,
			"conformance":             verified,
			"app_loc":                 appLOC,
			"cold_compile_ms":         coldCompileMS,
		},
		"workloads":       results,
		"html_microbench": htmlMicro,
	})
}

func writeResults(path string, result any) error {
	f, err := os.CreateTemp(filepath.Dir(path), ".mvc-results-*.json")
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
	if len(os.Args) >= 4 && os.Args[1] == "verify" {
		runVerify(mustAtoi(os.Args[2]), os.Args[3])
		return
	}
	if len(os.Args) < 6 {
		fmt.Fprintf(os.Stderr, "Usage: mvc_loadgen verify <port> <token> | mvc_loadgen <m1|m2|m3|m4> <port> <token> <clients> <min_reqs_per_client> [warmup] [min_sample_ms]\n")
		os.Exit(2)
	}
	warm := 64
	if len(os.Args) >= 7 {
		warm = mustAtoi(os.Args[6])
	}
	minMS := 2000
	if len(os.Args) >= 8 {
		minMS = mustAtoi(os.Args[7])
	}
	switch os.Args[1] {
	case "m1", "m2", "m3", "m4":
	default:
		fmt.Fprintf(os.Stderr, "unknown mode %q\n", os.Args[1])
		os.Exit(2)
	}
	runLoad(os.Args[1], mustAtoi(os.Args[2]), os.Args[3], mustAtoi(os.Args[4]), mustAtoi(os.Args[5]), warm, minMS)
}
