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

func servePing(id int, ep endpoint, ready chan<- int, handoff bool, wg *sync.WaitGroup) {
	defer wg.Done()
	if !handoff {
		ready <- id
		for token := range ep.requests {
			ep.replies <- pingReply{id, token}
		}
		return
	}
	if gen := <-ep.requests; gen != 1 {
		fail("density worker %d: wrong grant generation %d", id, gen)
	}
	grant := 1025 + id
	ready <- grant
	expected := grant + 4096
	for token := range ep.requests {
		if token != expected {
			fail("density worker %d: wrong request token %d", id, token)
		}
		ep.replies <- pingReply{id, token}
		expected += 4096
	}
}

func checkedReply(ep endpoint, id, expected int) int {
	got := <-ep.replies
	if got != (pingReply{id, expected}) {
		fail("density worker %d: wrong response %+v", id, got)
	}
	return got.token
}

func pingSweep(endpoints []endpoint, first, phase int, handoff bool) (sum int) {
	base := (phase << 12) + 1025 + first
	if handoff {
		for i, ep := range endpoints {
			ep.requests <- base + i
			sum += checkedReply(ep, first+i, base+i)
		}
		return sum
	}
	for _, ep := range endpoints {
		ep.requests <- phase
	}
	for i, ep := range endpoints {
		checkedReply(ep, first+i, phase)
	}
	return 0
}

func launchEndpoints(first, n int, handoff, paced bool, wg *sync.WaitGroup) []endpoint {
	endpoints := make([]endpoint, n)
	readyCapacity := 0
	if handoff {
		// Let an endpoint park on its mailbox, not on the readiness channel.
		readyCapacity = n
	}
	ready := make(chan int, readyCapacity)
	for i := range endpoints {
		ep := endpoint{make(chan int), make(chan pingReply)}
		endpoints[i] = ep
		go servePing(first+i, ep, ready, handoff, wg)
		if handoff {
			ep.requests <- 1
		}
		if paced {
			if got := <-ready; got != 1025+first+i {
				fail("wrong shard readiness token %d", got)
			}
		}
	}
	if !paced {
		seen := make([]bool, n)
		for range endpoints {
			id := <-ready - first
			if handoff {
				id -= 1025
			}
			if id < 0 || id >= n || seen[id] {
				fail("invalid or duplicate ready ID: %d", id)
			}
			seen[id] = true
		}
	}
	return endpoints
}

func stopEndpoints(endpoints []endpoint) {
	for _, ep := range endpoints {
		close(ep.requests)
	}
}

func densityOne(handoff bool) {
	start := time.Now()
	var wg sync.WaitGroup
	wg.Add(workers)
	endpoints := launchEndpoints(0, workers, handoff, false, &wg)
	launch := time.Since(start).Nanoseconds()
	pss, rss := selfFootprint()
	pingSweep(endpoints, 0, 1, handoff)
	start = time.Now()
	sum := pingSweep(endpoints, 0, 2, handoff)
	ping := time.Since(start).Nanoseconds()
	stopEndpoints(endpoints)
	wg.Wait()
	if handoff {
		fmt.Printf("%d %d %d %d %d %d 0 %d\n", launch, ping, pss, rss, pss, rss, sum)
	} else {
		fmt.Printf("%d %d %d %d %d %d 0\n", launch, ping, pss, rss, pss, rss)
	}
}

// Keep each shard's dispatcher alive across both waves, like the ACR control.
func densityFour() {
	const shards = 4
	const width = workers / shards
	start := time.Now()
	type result struct{ shard, sum int }
	done := make(chan result, shards)
	var commands [shards]chan int
	var wg sync.WaitGroup
	wg.Add(workers)
	for shard := range commands {
		commands[shard] = make(chan int, 1)
		go func(shard int, command <-chan int) {
			first := shard * width
			endpoints := launchEndpoints(first, width, true, true, &wg)
			done <- result{shard, (1025+first)*width + width*(width-1)/2}
			for phase := range command {
				done <- result{shard, pingSweep(endpoints, first, phase, true)}
			}
			stopEndpoints(endpoints)
		}(shard, commands[shard])
	}
	barrier := func(phase int) (sum int) {
		seen := [shards]bool{}
		for range commands {
			r := <-done
			if r.shard < 0 || r.shard >= shards || seen[r.shard] ||
				r.sum != ((phase<<12)+1025+r.shard*width)*width+width*(width-1)/2 {
				fail("invalid shard barrier phase %d: %+v", phase, r)
			}
			seen[r.shard] = true
			sum += r.sum
		}
		return sum
	}
	barrier(0)
	launch := time.Since(start).Nanoseconds()
	pss, rss := selfFootprint()
	for _, command := range commands {
		command <- 1
	}
	barrier(1)
	start = time.Now()
	for _, command := range commands {
		command <- 2
	}
	sum := barrier(2)
	ping := time.Since(start).Nanoseconds()
	for _, command := range commands {
		close(command)
	}
	wg.Wait()
	fmt.Printf("%d %d %d %d %d %d 0 %d\n", launch, ping, pss, rss, pss, rss, sum)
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
	// Honor the benchmark's explicit scheduler width, even on Go versions
	// whose default does not account for the process affinity mask.
	if os.Getenv("GOMAXPROCS") == "" {
		runtime.GOMAXPROCS(4)
	}
	if len(os.Args) == 2 {
		switch os.Args[1] {
		case "density_1000":
			densityOne(false)
			return
		case "density_matched_1":
			densityOne(true)
			return
		case "density_matched_4":
			densityFour()
			return
		case "rpc_pipeline":
			rpcPipeline()
			return
		}
	}
	fmt.Fprintf(os.Stderr, "usage: %s density_1000|density_matched_1|density_matched_4|rpc_pipeline\n", os.Args[0])
	os.Exit(2)
}
