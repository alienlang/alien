// bench/os_net/baselines/go_http_bench.go -- Suite 2 & Suite 4 Go net/http baseline.
//
// Compiled with: go build -ldflags="-s -w"
// Suite 2: 12-header HTTP/1.1 browser API request/response encode + parse (in-memory-codec).
// Suite 4: Whole-process /proc/self/smaps Rss & Pss (os-kernel-socket, process-only).
package main

import (
	"bufio"
	"bytes"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"sort"
	"strconv"
	"strings"
	"time"
)

const (
	warmupIters = 200
	measIters   = 2000
)

var reqHeaders = [][2]string{
	{"Accept", "application/json"},
	{"Accept-Language", "en-US,en;q=0.9"},
	{"Cache-Control", "no-store"},
	{"User-Agent", "AlienBench/3.0"},
	{"X-Request-Id", "req-0001-abcdef-987654"},
	{"X-Client-Version", "3.0.0"},
	{"X-Trace-Span", "4bf92f3577b34da6a3ce929d0e0e4736"},
	{"X-Feature-Flags", "h2,h3,tls13,pqc"},
	{"X-Tenant-Zone", "lan-01"},
	{"X-Correlation", "corr-12345678"},
	{"X-Content-Digest", "sha256-0123456789abcdef"},
	{"X-Bench-Suite", "os-net-v3-suite2"},
}

var rawResp = []byte("HTTP/1.1 200 OK\r\n" +
	"Content-Type: application/json\r\n" +
	"Content-Length: 42\r\n" +
	"Cache-Control: no-store\r\n" +
	"Date: Thu, 10 Dec 2026 12:00:00 GMT\r\n" +
	"Server: AlienBench/3.0\r\n" +
	"X-Request-Id: req-0001-abcdef-987654\r\n" +
	"X-RateLimit-Limit: 1000\r\n" +
	"X-RateLimit-Remaining: 999\r\n" +
	"X-Content-Type-Options: nosniff\r\n" +
	"Vary: Accept-Encoding\r\n" +
	"ETag: \"v3-0123456789\"\r\n" +
	"Connection: keep-alive\r\n" +
	"\r\n" +
	"{\"status\":\"ok\",\"suite\":\"os_net_v3\",\"v\":3}\n")

func runOne(parsedURL *url.URL) int {
	hdr := make(http.Header, len(reqHeaders))
	for _, kv := range reqHeaders {
		hdr.Set(kv[0], kv[1])
	}
	req := &http.Request{
		Method:     "GET",
		URL:        parsedURL,
		Proto:      "HTTP/1.1",
		ProtoMajor: 1,
		ProtoMinor: 1,
		Header:     hdr,
		Host:       "api.lan",
	}
	var buf bytes.Buffer
	if err := req.Write(&buf); err != nil {
		panic(err)
	}
	resp, err := http.ReadResponse(bufio.NewReader(bytes.NewReader(rawResp)), req)
	if err != nil {
		panic(err)
	}
	body, err := io.ReadAll(resp.Body)
	resp.Body.Close()
	if err != nil {
		panic(err)
	}
	if buf.Len() <= 0 || len(body) != 42 {
		panic("unexpected http1 bench output")
	}
	return buf.Len() + len(body) + len(resp.Header)
}

func readSelfSmaps() (int64, int64) {
	data, err := os.ReadFile("/proc/self/smaps")
	if err != nil {
		return 0, 0
	}
	var rss, pss int64
	for _, line := range strings.Split(string(data), "\n") {
		if strings.HasPrefix(line, "Rss:") {
			fields := strings.Fields(line)
			if len(fields) >= 2 {
				if v, err := strconv.ParseInt(fields[1], 10, 64); err == nil {
					rss += v
				}
			}
		} else if strings.HasPrefix(line, "Pss:") {
			fields := strings.Fields(line)
			if len(fields) >= 2 {
				if v, err := strconv.ParseInt(fields[1], 10, 64); err == nil {
					pss += v
				}
			}
		}
	}
	return rss, pss
}

func main() {
	parsedURL, err := url.Parse("https://api.lan/v1/items?limit=20&offset=0")
	if err != nil {
		panic(err)
	}
	sink := 0
	for i := 0; i < warmupIters; i++ {
		sink += runOne(parsedURL)
	}
	samples := make([]int64, measIters)
	tAll0 := time.Now()
	for i := 0; i < measIters; i++ {
		t0 := time.Now()
		sink += runOne(parsedURL)
		samples[i] = time.Since(t0).Nanoseconds()
	}
	totalS := time.Since(tAll0).Seconds()
	sort.Slice(samples, func(i, j int) bool { return samples[i] < samples[j] })
	p50 := float64(samples[int(float64(measIters)*0.50)]) / 1000.0
	p95 := float64(samples[int(float64(measIters)*0.95)]) / 1000.0
	p99 := float64(samples[int(float64(measIters)*0.99)]) / 1000.0
	ops := float64(measIters) / totalS
	rss, pss := readSelfSmaps()
	if sink == 0 {
		os.Exit(2)
	}
	fmt.Printf("{\"name\":\"go_net_http\",\"io_boundary\":\"in-memory-codec\",\"role\":\"process-only\","+
		"\"warmup\":%d,\"iters\":%d,"+
		"\"http1_12hdr\":{\"p50_us\":%.3f,\"p95_us\":%.3f,\"p99_us\":%.3f,\"ops_per_sec\":%.1f},"+
		"\"rss_kb\":%d,\"pss_kb\":%d}\n",
		warmupIters, measIters, p50, p95, p99, ops, rss, pss)
}
