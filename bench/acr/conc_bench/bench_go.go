// bench/acr/conc_bench/bench_go.go -- Multi-language concurrency & HTTP benchmark (Go stdlib)
package main

import (
	"fmt"
	"net"
	"net/http"
	"os"
	"strconv"
	"sync"
	"time"
)

var benchPayload = []byte(`{"ok":true,"service":"conc_bench"}`)

func parsePosOr(args []string, idx int, fallback int64) int64 {
	if len(args) <= idx {
		return fallback
	}
	v, err := strconv.ParseInt(args[idx], 10, 64)
	if err != nil || v <= 0 {
		return fallback
	}
	return v
}

func parseNonNegOr(args []string, idx int, fallback int64) int64 {
	if len(args) <= idx {
		return fallback
	}
	v, err := strconv.ParseInt(args[idx], 10, 64)
	if err != nil || v < 0 {
		return fallback
	}
	return v
}

func cmdPingPong(args []string) {
	rounds := parsePosOr(args, 2, 100000)
	hops := rounds * 2

	toPong := make(chan int64)
	toPing := make(chan int64)
	ready := make(chan struct{})

	go func() {
		ready <- struct{}{}
		for i := int64(0); i < rounds; i++ {
			tok := <-toPong
			toPing <- tok + 1
		}
	}()

	<-ready
	t0 := time.Now()
	var tok int64
	for i := int64(0); i < rounds; i++ {
		toPong <- tok
		rep := <-toPing
		if rep != tok+1 {
			fmt.Fprintf(os.Stderr, "bench_go pingpong FAIL: expected %d got %d\n", tok+1, rep)
			os.Exit(1)
		}
		tok = rep
	}
	dtNs := time.Since(t0).Nanoseconds()
	if dtNs <= 0 {
		dtNs = 1
	}
	if tok != rounds {
		fmt.Fprintf(os.Stderr, "bench_go pingpong FAIL: checksum %d != %d\n", tok, rounds)
		os.Exit(1)
	}
	fmt.Printf("RESULT workload=pingpong rounds=%d hops=%d elapsed_ns=%d elapsed_ms=%.2f ns_per_hop=%.2f checksum=%d\n",
		rounds, hops, dtNs, float64(dtNs)/1e6, float64(dtNs)/float64(hops), tok)
}

func cmdRing(args []string) {
	n := int(parsePosOr(args, 2, 1000))
	m := parsePosOr(args, 3, 100)
	hops := int64(n) * m

	tStart := time.Now()
	chs := make([]chan int64, n)
	for i := 0; i < n; i++ {
		chs[i] = make(chan int64)
	}

	for i := 1; i < n; i++ {
		inCh := chs[i]
		outCh := chs[(i+1)%n]
		go func() {
			// Readiness sync pass
			initTok := <-inCh
			outCh <- initTok
			for r := int64(0); r < m; r++ {
				v := <-inCh
				outCh <- v + 1
			}
		}()
	}

	// Readiness sync pass around the ring
	chs[1] <- 0
	if syncGot := <-chs[0]; syncGot != 0 {
		fmt.Fprintf(os.Stderr, "bench_go ring FAIL: sync expected 0 got %d\n", syncGot)
		os.Exit(1)
	}

	t0 := time.Now()
	var tok int64
	for r := int64(0); r < m; r++ {
		chs[1] <- tok + 1
		tok = <-chs[0]
	}
	t1 := time.Now()
	dtNs := t1.Sub(t0).Nanoseconds()
	if dtNs <= 0 {
		dtNs = 1
	}
	totNs := t1.Sub(tStart).Nanoseconds()
	if totNs <= 0 {
		totNs = 1
	}
	if tok != hops {
		fmt.Fprintf(os.Stderr, "bench_go ring FAIL: checksum %d != %d\n", tok, hops)
		os.Exit(1)
	}
	fmt.Printf("RESULT workload=ring n=%d m=%d hops=%d elapsed_ns=%d elapsed_ms=%.2f total_ms=%.2f ns_per_hop=%.2f checksum=%d\n",
		n, m, hops, dtNs, float64(dtNs)/1e6, float64(totNs)/1e6, float64(dtNs)/float64(hops), tok)
}

func cmdFanout(args []string) {
	n := parsePosOr(args, 2, 50000)
	expected := n * (n + 1) / 2

	t0 := time.Now()
	readyCh := make(chan struct{}, n)
	goCh := make(chan struct{})
	resCh := make(chan int64, n)

	for i := int64(1); i <= n; i++ {
		id := i
		go func() {
			readyCh <- struct{}{}
			<-goCh
			resCh <- id
		}()
	}

	for i := int64(0); i < n; i++ {
		<-readyCh
	}
	close(goCh)

	var sum int64
	for i := int64(0); i < n; i++ {
		sum += <-resCh
	}
	dtNs := time.Since(t0).Nanoseconds()
	if dtNs <= 0 {
		dtNs = 1
	}
	if sum != expected {
		fmt.Fprintf(os.Stderr, "bench_go fanout FAIL: checksum %d != %d\n", sum, expected)
		os.Exit(1)
	}
	fmt.Printf("RESULT workload=fanout n=%d elapsed_ns=%d elapsed_ms=%.2f checksum=%d\n",
		n, dtNs, float64(dtNs)/1e6, sum)
}

func cmdChurn(args []string) {
	n := parsePosOr(args, 2, 10000)
	batch := parsePosOr(args, 3, 64)
	expected := 3*n*(n-1)/2 + 7*n

	t0 := time.Now()
	var acc int64
	resCh := make(chan int64, batch)
	for done := int64(0); done < n; {
		k := n - done
		if k > batch {
			k = batch
		}
		var wg sync.WaitGroup
		wg.Add(int(k))
		for j := int64(0); j < k; j++ {
			id := done + j
			go func() {
				resCh <- 3*id + 7
				wg.Done()
			}()
		}
		for j := int64(0); j < k; j++ {
			acc += <-resCh
		}
		wg.Wait()
		done += k
	}
	dtNs := time.Since(t0).Nanoseconds()
	if dtNs <= 0 {
		dtNs = 1
	}
	if acc != expected {
		fmt.Fprintf(os.Stderr, "bench_go churn FAIL: checksum %d != %d\n", acc, expected)
		os.Exit(1)
	}
	fmt.Printf("RESULT workload=churn n=%d batch=%d elapsed_ns=%d elapsed_ms=%.2f us_per_actor=%.2f checksum=%d\n",
		n, batch, dtNs, float64(dtNs)/1e6, float64(dtNs)/(float64(n)*1000.0), acc)
}

func cmdHTTPServer(args []string) {
	port := parseNonNegOr(args, 2, 0)
	ln, err := net.Listen("tcp", fmt.Sprintf("127.0.0.1:%d", port))
	if err != nil {
		fmt.Fprintf(os.Stderr, "bench_go http_server listen failed: %v\n", err)
		os.Exit(1)
	}
	boundPort := ln.Addr().(*net.TCPAddr).Port

	mux := http.NewServeMux()
	mux.HandleFunc("/bench", func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet {
			w.WriteHeader(http.StatusMethodNotAllowed)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Content-Length", strconv.Itoa(len(benchPayload)))
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write(benchPayload)
	})

	srv := &http.Server{
		Handler:      mux,
		ReadTimeout:  15 * time.Second,
		WriteTimeout: 15 * time.Second,
	}

	fmt.Printf("READY %d\n", boundPort)
	_ = os.Stdout.Sync()
	if err := srv.Serve(ln); err != nil && err != http.ErrServerClosed {
		fmt.Fprintf(os.Stderr, "bench_go http_server error: %v\n", err)
		os.Exit(1)
	}
}

func main() {
	if len(os.Args) < 2 {
		fmt.Fprintln(os.Stderr, "Usage: bench_go <pingpong|ring|fanout|churn|http_server> [args...]")
		os.Exit(2)
	}
	switch os.Args[1] {
	case "pingpong":
		cmdPingPong(os.Args)
	case "ring":
		cmdRing(os.Args)
	case "fanout":
		cmdFanout(os.Args)
	case "churn":
		cmdChurn(os.Args)
	case "http_server":
		cmdHTTPServer(os.Args)
	default:
		fmt.Fprintln(os.Stderr, "Usage: bench_go <pingpong|ring|fanout|churn|http_server> [args...]")
		os.Exit(2)
	}
}
