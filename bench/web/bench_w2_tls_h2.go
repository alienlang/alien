// W2: TLS 1.3/HTTP/2 baseline and shared, certificate-pinned multiplexed driver.
package main

import (
	"bytes"
	"context"
	"crypto/ed25519"
	"crypto/tls"
	"fmt"
	"hash/fnv"
	"io"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

func check(err error) {
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}

func number(s string, min, max int) int {
	n, err := strconv.Atoi(s)
	if err != nil || n < min || n > max {
		check(fmt.Errorf("invalid integer %q (want %d..%d)", s, min, max))
	}
	return n
}

func read(path string) []byte {
	b, err := os.ReadFile(path)
	check(err)
	return b
}

func h2Only() *http.Protocols {
	p := new(http.Protocols)
	p.SetHTTP2(true)
	return p
}

func serve(cert, seed []byte) {
	if len(seed) != ed25519.SeedSize {
		check(fmt.Errorf("invalid Ed25519 seed length: %d", len(seed)))
	}
	mux := http.NewServeMux()
	mux.HandleFunc("GET /api/items/{id}", func(w http.ResponseWriter, r *http.Request) {
		raw := r.PathValue("id")
		id, err := strconv.ParseUint(raw, 10, 64)
		if err != nil || len(raw) > 18 || id > 576460752303423489 {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", "application/json; charset=utf-8")
		w.Header().Set("X-Content-Type-Options", "nosniff")
		fmt.Fprintf(w, `{"id":%d,"ok":true}`, id)
	})
	s := &http.Server{Handler: mux, Protocols: h2Only(), ReadHeaderTimeout: 5 * time.Second,
		TLSConfig: &tls.Config{MinVersion: tls.VersionTLS13, MaxVersion: tls.VersionTLS13,
			Certificates: []tls.Certificate{{Certificate: [][]byte{cert}, PrivateKey: ed25519.NewKeyFromSeed(seed)}}}}
	ln, err := net.Listen("tcp4", "127.0.0.1:0")
	check(err)
	fmt.Println("READY", ln.Addr().(*net.TCPAddr).Port)
	check(s.ServeTLS(ln, "", ""))
}

// One TLS connection is created outside the timed region. Every goroutine uses it.
func client(cert []byte, port, pid, lanes, calls int) {
	addr := fmt.Sprintf("127.0.0.1:%d", port)
	tr := &http.Transport{Protocols: h2Only(), TLSClientConfig: &tls.Config{
		MinVersion: tls.VersionTLS13, MaxVersion: tls.VersionTLS13,
		// The private, ephemeral fixture has no DNS SAN or CA. Require exact DER instead.
		InsecureSkipVerify: true,
		VerifyConnection: func(c tls.ConnectionState) error {
			if len(c.PeerCertificates) != 1 || !bytes.Equal(c.PeerCertificates[0].Raw, cert) || c.NegotiatedProtocol != "h2" {
				return fmt.Errorf("unexpected TLS fixture peer or ALPN: %q", c.NegotiatedProtocol)
			}
			return nil
		},
	}}
	ctx, cancel := context.WithTimeout(context.Background(), 90*time.Second)
	defer cancel()
	conn, err := tr.NewClientConn(ctx, "https", addr)
	check(err)
	defer conn.Close()
	h := &http.Client{Transport: conn, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	call := func(id int) (time.Duration, uint64) {
		url := fmt.Sprintf("https://%s/api/items/%d", addr, id)
		want := `{"id":` + strconv.Itoa(id) + `,"ok":true}`
		req, err := http.NewRequestWithContext(ctx, "GET", url, nil)
		check(err)
		started := time.Now()
		r, err := h.Do(req)
		check(err)
		body, err := io.ReadAll(io.LimitReader(r.Body, int64(len(want)+1)))
		lat := time.Since(started)
		r.Body.Close()
		check(err)
		if r.StatusCode != 200 || r.ProtoMajor != 2 || r.TLS == nil || r.TLS.Version != tls.VersionTLS13 ||
			r.Header.Get("Content-Type") != "application/json; charset=utf-8" ||
			r.Header.Get("X-Content-Type-Options") != "nosniff" || string(body) != want {
			check(fmt.Errorf("id=%d: got %s %s %q, expected TLS 1.3/H2 200 %q", id, r.Proto, r.Status, body, want))
		}
		sum := fnv.New64a()
		sum.Write(body)
		return lat, sum.Sum64()
	}
	for i := 0; i < 32; i++ {
		call(i)
	}
	lats := make([]time.Duration, lanes*calls)
	sums := make([]uint64, lanes)
	var wg sync.WaitGroup
	start := time.Now()
	for lane := range lanes {
		wg.Go(func() {
			for i := range calls {
				idx := lane*calls + i
				lat, sum := call(32 + idx)
				lats[idx] = lat
				sums[lane] += sum
			}
		})
	}
	wg.Wait()
	elapsed := time.Since(start)
	var sum uint64
	for _, x := range sums {
		sum += x
	}
	sort.Slice(lats, func(i, j int) bool { return lats[i] < lats[j] })
	status := strings.Fields(string(read(fmt.Sprintf("/proc/%d/status", pid))))
	for i, field := range status {
		if field == "VmHWM:" && i+2 < len(status) && status[i+2] == "kB" {
			n := len(lats)
			fmt.Printf("total=%d rps=%.3f p50_us=%.3f p99_us=%.3f rss_kib=%d checksum=%016x\n", n,
				float64(n)/elapsed.Seconds(), float64(lats[(n*50+99)/100-1])/1e3,
				float64(lats[(n*99+99)/100-1])/1e3, number(status[i+1], 1, 1<<40), sum)
			return
		}
	}
	check(fmt.Errorf("server VmHWM not found"))
}

func main() {
	a := os.Args[1:]
	switch {
	case len(a) == 2 && a[0] == "--server":
		serve(read(filepath.Join(a[1], "cert.der")), read(filepath.Join(a[1], "key.seed")))
	case len(a) == 6 && a[0] == "--client":
		client(read(filepath.Join(a[1], "cert.der")), number(a[2], 1, 65535), number(a[3], 1, 1<<30), number(a[4], 1, 64), number(a[5], 1, 100000))
	default:
		check(fmt.Errorf("usage: --server DIR | --client DIR PORT PID LANES CALLS_PER_LANE"))
	}
}
