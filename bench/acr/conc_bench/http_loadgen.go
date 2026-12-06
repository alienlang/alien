// bench/acr/conc_bench/http_loadgen.go -- Shared HTTP/1.1 Keep-Alive Load Generator
// Identical raw TCP HTTP/1.1 keep-alive driver used against all 6 servers (Alien ACR, Go, Erlang, Node.js, C, Rust).
// By default every request on a connection is byte-identical (workload http_ka). With vary=1 each request carries a
// unique X-Request-Id header (workload http_ka_varied), so no server can reuse a previous request's parse; the
// responses, and therefore the checksum, are the same in both modes.
package main

import (
	"bufio"
	"bytes"
	"fmt"
	"io"
	"net"
	"os"
	"runtime"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

var expectedBody = []byte(`{"ok":true,"service":"conc_bench"}`)

func parseIntArg(args []string, idx int, fallback int) int {
	if len(args) <= idx {
		return fallback
	}
	v, err := strconv.Atoi(args[idx])
	if err != nil || v <= 0 {
		return fallback
	}
	return v
}

func bodyByteSum(b []byte) uint64 {
	var s uint64
	for _, c := range b {
		s += uint64(c)
	}
	return s
}

func main() {
	if os.Getenv("GOMAXPROCS") == "" && runtime.NumCPU() > 8 {
		runtime.GOMAXPROCS(8)
	}
	if len(os.Args) < 2 {
		fmt.Fprintln(os.Stderr, "Usage: http_loadgen <port> [clients=64] [reqs_per_client=200] [vary=0]")
		os.Exit(2)
	}
	port := parseIntArg(os.Args, 1, 0)
	if port <= 0 {
		fmt.Fprintln(os.Stderr, "http_loadgen: invalid port")
		os.Exit(2)
	}
	clients := parseIntArg(os.Args, 2, 64)
	reqsPerClient := parseIntArg(os.Args, 3, 200)
	vary := parseIntArg(os.Args, 4, 0) == 1
	workload := "http_ka"
	if vary {
		workload = "http_ka_varied"
	}
	totalReqs := clients * reqsPerClient
	addr := fmt.Sprintf("127.0.0.1:%d", port)
	reqWire := []byte(fmt.Sprintf("GET /bench HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nConnection: keep-alive\r\n\r\n", port))

	conns := make([]net.Conn, clients)
	for i := 0; i < clients; i++ {
		var conn net.Conn
		var err error
		for attempt := 0; attempt < 20; attempt++ {
			conn, err = net.DialTimeout("tcp", addr, 5*time.Second)
			if err == nil {
				break
			}
			time.Sleep(10 * time.Millisecond)
		}
		if err != nil {
			fmt.Fprintf(os.Stderr, "http_loadgen FAIL: dial client %d: %v\n", i, err)
			os.Exit(1)
		}
		if tc, ok := conn.(*net.TCPConn); ok {
			_ = tc.SetNoDelay(true)
		}
		conns[i] = conn
	}

	type workerResult struct {
		latsNs   []int64
		checksum uint64
		err      error
	}

	results := make([]workerResult, clients)
	startCh := make(chan struct{})
	var readyWg sync.WaitGroup
	var doneWg sync.WaitGroup
	readyWg.Add(clients)
	doneWg.Add(clients)

	for i := 0; i < clients; i++ {
		idx := i
		conn := conns[i]
		go func() {
			defer doneWg.Done()
			defer conn.Close()
			br := bufio.NewReaderSize(conn, 4096)
			lats := make([]int64, reqsPerClient)
			bodyBuf := make([]byte, len(expectedBody))
			var chk uint64
			// Requests are framed before the timed loop, so both modes do the same client work per request.
			wires := make([][]byte, reqsPerClient)
			for r := 0; r < reqsPerClient; r++ {
				wires[r] = reqWire
				if vary {
					wires[r] = []byte(fmt.Sprintf("GET /bench HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nX-Request-Id: %08d\r\nConnection: keep-alive\r\n\r\n",
						port, idx*100000+r))
				}
			}

			readyWg.Done()
			<-startCh

			for r := 0; r < reqsPerClient; r++ {
				rt0 := time.Now()
				if _, err := conn.Write(wires[r]); err != nil {
					results[idx].err = fmt.Errorf("client %d req %d write: %w", idx, r, err)
					return
				}
				statusLine, err := br.ReadString('\n')
				if err != nil {
					results[idx].err = fmt.Errorf("client %d req %d status read: %w", idx, r, err)
					return
				}
				if !strings.HasPrefix(statusLine, "HTTP/1.1 200 ") {
					results[idx].err = fmt.Errorf("client %d req %d bad status: %q", idx, r, strings.TrimSpace(statusLine))
					return
				}
				contentLen := -1
				for {
					hline, err := br.ReadString('\n')
					if err != nil {
						results[idx].err = fmt.Errorf("client %d req %d header read: %w", idx, r, err)
						return
					}
					if hline == "\r\n" || hline == "\n" {
						break
					}
					colon := strings.IndexByte(hline, ':')
					if colon > 0 {
						k := strings.ToLower(strings.TrimSpace(hline[:colon]))
						if k == "content-length" {
							v := strings.TrimSpace(hline[colon+1:])
							cl, perr := strconv.Atoi(v)
							if perr != nil {
								results[idx].err = fmt.Errorf("client %d req %d bad content-length: %q", idx, r, v)
								return
							}
							contentLen = cl
						}
					}
				}
				if contentLen != len(expectedBody) {
					results[idx].err = fmt.Errorf("client %d req %d content-length %d != %d", idx, r, contentLen, len(expectedBody))
					return
				}
				if _, err := io.ReadFull(br, bodyBuf); err != nil {
					results[idx].err = fmt.Errorf("client %d req %d body read: %w", idx, r, err)
					return
				}
				if !bytes.Equal(bodyBuf, expectedBody) {
					results[idx].err = fmt.Errorf("client %d req %d body mismatch: %q", idx, r, string(bodyBuf))
					return
				}
				chk += bodyByteSum(bodyBuf)
				lats[r] = time.Since(rt0).Nanoseconds()
			}
			results[idx].latsNs = lats
			results[idx].checksum = chk
		}()
	}

	readyWg.Wait()
	t0 := time.Now()
	close(startCh)
	doneWg.Wait()
	dtNs := time.Since(t0).Nanoseconds()
	if dtNs <= 0 {
		dtNs = 1
	}

	allLats := make([]int64, 0, totalReqs)
	var totalChk uint64
	for i := 0; i < clients; i++ {
		if results[i].err != nil {
			fmt.Fprintf(os.Stderr, "http_loadgen FAIL: %v\n", results[i].err)
			os.Exit(1)
		}
		allLats = append(allLats, results[i].latsNs...)
		totalChk += results[i].checksum
	}
	expectedChk := uint64(totalReqs) * bodyByteSum(expectedBody)
	if len(allLats) != totalReqs || totalChk != expectedChk {
		fmt.Fprintf(os.Stderr, "http_loadgen FAIL: count=%d (want %d) checksum=%d (want %d)\n",
			len(allLats), totalReqs, totalChk, expectedChk)
		os.Exit(1)
	}

	sort.Slice(allLats, func(i, j int) bool { return allLats[i] < allLats[j] })
	p50Us := float64(allLats[(totalReqs*50)/100]) / 1000.0
	p99Us := float64(allLats[(totalReqs*99)/100]) / 1000.0
	maxUs := float64(allLats[totalReqs-1]) / 1000.0
	rps := float64(totalReqs) * 1e9 / float64(dtNs)

	fmt.Printf("RESULT workload=%s clients=%d reqs_per_client=%d total_reqs=%d elapsed_ns=%d elapsed_ms=%.2f req_per_sec=%.1f p50_us=%.1f p99_us=%.1f max_us=%.1f checksum=%d\n",
		workload, clients, reqsPerClient, totalReqs, dtNs, float64(dtNs)/1e6, rps, p50Us, p99Us, maxUs, totalChk)
}
