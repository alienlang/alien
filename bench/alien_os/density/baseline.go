// K4 Go comparison: CGO_ENABLED=0 go build -o baseline-go baseline.go
package main

import (
	"bytes"
	"fmt"
	"os"
	"runtime"
	"sort"
	"strconv"
	"sync"
	"time"
)

const (
	workers = 1000
	rpcs    = 50000
	mask    = (1 << 20) - 1
)

func fail(format string, args ...any) {
	fmt.Fprintf(os.Stderr, "baseline-go: "+format+"\n", args...)
	os.Exit(1)
}

func selfFootprint() (pss, rss uint64) {
	data, err := os.ReadFile("/proc/self/smaps_rollup")
	if err != nil {
		fail("%v", err)
	}
	seenPSS, seenRSS := false, false
	for _, line := range bytes.Split(data, []byte{'\n'}) {
		fields := bytes.Fields(line)
		if len(fields) == 0 {
			continue
		}
		key := string(fields[0])
		if key != "Pss:" && key != "Rss:" {
			continue
		}
		if len(fields) != 3 || string(fields[2]) != "kB" {
			fail("invalid smaps_rollup field %q", line)
		}
		value, err := strconv.ParseUint(string(fields[1]), 10, 64)
		if err != nil {
			fail("invalid smaps_rollup field %q: %v", line, err)
		}
		if key == "Pss:" {
			pss, seenPSS = value, true
		} else {
			rss, seenRSS = value, true
		}
	}
	if !seenPSS || !seenRSS {
		fail("missing exact Rss/Pss in smaps_rollup")
	}
	return pss, rss
}

type pingReply struct {
	id, token int
}

type endpoint struct {
	requests chan int
	replies  chan pingReply
}

func servePing(id int, ep endpoint, ready chan<- int, wg *sync.WaitGroup) {
	defer wg.Done()
	ready <- id
	for token := range ep.requests {
		ep.replies <- pingReply{id, token}
	}
}

func pingSweep(endpoints []endpoint, token int) {
	for _, ep := range endpoints {
		ep.requests <- token
	}
	for id, ep := range endpoints {
		if got := <-ep.replies; got != (pingReply{id, token}) {
			fail("density worker %d: wrong response %+v", id, got)
		}
	}
}

func density() {
	start := time.Now()
	endpoints := make([]endpoint, workers)
	ready := make(chan int)
	var wg sync.WaitGroup
	wg.Add(workers)
	for id := range endpoints {
		ep := endpoint{make(chan int), make(chan pingReply)}
		endpoints[id] = ep
		go servePing(id, ep, ready, &wg)
	}
	seen := [workers]bool{}
	for range endpoints {
		id := <-ready
		if id < 0 || id >= workers || seen[id] {
			fail("invalid or duplicate ready ID: %d", id)
		}
		seen[id] = true
	}
	launch := time.Since(start).Nanoseconds()
	pss, rss := selfFootprint()
	pingSweep(endpoints, 1)
	start = time.Now()
	pingSweep(endpoints, 2)
	ping := time.Since(start).Nanoseconds()
	for _, ep := range endpoints {
		close(ep.requests)
	}
	wg.Wait()
	fmt.Printf("%d %d %d %d %d %d 0\n", launch, ping, pss, rss, pss, rss)
}

type request struct {
	i, cap uint32
}

type computed struct {
	i, x uint32
}

func route(in <-chan request, out chan<- uint32, replies chan<- int64) {
	defer close(out)
	for req := range in {
		if req.cap == 17 {
			out <- req.i
		} else {
			replies <- -1
		}
	}
}

func compute(in <-chan uint32, out chan<- computed) {
	defer close(out)
	for i := range in {
		x := i
		for round := 0; round < 8; round++ {
			x = (33*x + 17) & mask
		}
		out <- computed{i, x}
	}
}

func kvStore(in <-chan computed, replies chan<- int64) {
	defer close(replies)
	var kv [256]uint32
	for req := range in {
		key := (req.i - 1) & 255
		previous := kv[key]
		kv[key] = req.x
		replies <- int64(req.x) + (int64(previous) << 20)
	}
}

func referenceX(i uint32) uint64 {
	// Closed form of the recurrence, independent of the eight-round worker.
	const power uint64 = 33 * 33 * 33 * 33 * 33 * 33 * 33 * 33
	return (power*uint64(i) + 17*((power-1)/32)) & mask
}

func rpcPipeline() {
	requests := make(chan request)
	routed := make(chan uint32)
	calculated := make(chan computed)
	replies := make(chan int64)
	go route(requests, routed, replies)
	go compute(routed, calculated)
	go kvStore(calculated, replies)
	latencies := make([]int64, rpcs)
	responses := make([]int64, rpcs)

	// Reject at key zero so an erroneous write also fails the first timed read.
	requests <- request{1, 18}
	if got := <-replies; got != -1 {
		fail("RPC cap 18 was not rejected: %d", got)
	}
	var end time.Time
	start := time.Now()
	for i := uint32(1); i <= rpcs; i++ {
		req := request{i, 17}
		sent := time.Now()
		requests <- req
		got, ok := <-replies
		end = time.Now()
		if !ok {
			fail("RPC reply channel closed at request %d", i)
		}
		latencies[i-1] = end.Sub(sent).Nanoseconds()
		responses[i-1] = got
	}
	elapsed := end.Sub(start).Nanoseconds()
	var sum uint64
	for idx, got := range responses {
		i := uint32(idx + 1)
		var previous uint64
		if i > 256 {
			previous = referenceX(i - 256)
		}
		want := referenceX(i) + (previous << 20)
		if got < 0 || uint64(got) != want {
			fail("RPC response %d: got %d, want %d", i, got, want)
		}
		sum += uint64(got)
	}
	close(requests)
	if _, ok := <-replies; ok {
		fail("unexpected reply while stopping pipeline")
	}
	sort.Slice(latencies, func(i, j int) bool { return latencies[i] < latencies[j] })
	fmt.Printf("%d %d %d %d\n", elapsed, latencies[(50*rpcs+99)/100-1], latencies[(99*rpcs+99)/100-1], sum)
}

func main() {
	// Keep the scheduler width fixed even when invoked outside the benchmark runner.
	runtime.GOMAXPROCS(4)
	if len(os.Args) == 2 {
		switch os.Args[1] {
		case "density_1000":
			density()
			return
		case "rpc_pipeline":
			rpcPipeline()
			return
		}
	}
	fmt.Fprintf(os.Stderr, "usage: %s density_1000|rpc_pipeline\n", os.Args[0])
	os.Exit(2)
}
