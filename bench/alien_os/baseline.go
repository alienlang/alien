// Go comparison baseline: go build -o baseline-go baseline.go
package main

import (
	"fmt"
	"os"
	"strconv"
	"strings"
	"time"
)

const workers = 4
const window = 64

type worker struct {
	requests chan int
	done     chan struct{}
}

// The warm round trip ensures each worker can answer before timing starts.
func startWorker(capacity, increment int, replies chan int) worker {
	w := worker{make(chan int, capacity), make(chan struct{})}
	go func() {
		defer close(w.done)
		for token := range w.requests {
			replies <- token + increment
		}
	}()
	w.requests <- 0
	if <-replies != increment {
		fail("worker readiness mismatch")
	}
	return w
}

func (w worker) stop() {
	close(w.requests)
	<-w.done
}

func ping(n int) (time.Duration, int64) {
	replies := make(chan int)
	w := startWorker(0, 1, replies)
	token := 0
	start := time.Now()
	for i := 0; i < n; i++ {
		w.requests <- token
		token = <-replies
	}
	elapsed := time.Since(start)
	w.stop()
	return elapsed, int64(token)
}

// Dispatch one bounded wave, then drain the shared collector in arrival order.
func fanoutWave(pool *[workers]worker, replies <-chan int, first, count int) int64 {
	for i := 0; i < count; i++ {
		pool[i%workers].requests <- first + i
	}
	var sum int64
	for i := 0; i < count; i++ {
		sum += int64(<-replies)
	}
	return sum
}

func fanout(n int) (time.Duration, int64) {
	const waveSize = workers * window
	replies := make(chan int, waveSize)
	var pool [workers]worker
	for i := range pool {
		pool[i] = startWorker(window, 0, replies)
	}
	if fanoutWave(&pool, replies, 1, waveSize) != waveSize*(waveSize+1)/2 {
		fail("fanout warm-up mismatch")
	}
	var sum int64
	start := time.Now()
	for sent := 0; sent < n; {
		count := n - sent
		if count > waveSize {
			count = waveSize
		}
		sum += fanoutWave(&pool, replies, sent+1, count)
		sent += count
	}
	elapsed := time.Since(start)
	for _, w := range pool {
		w.stop()
	}
	return elapsed, sum
}

func fail(message string) {
	fmt.Fprintln(os.Stderr, message)
	os.Exit(1)
}

func main() {
	if len(os.Args) != 3 || strings.IndexFunc(os.Args[2], func(r rune) bool { return r < '0' || r > '9' }) >= 0 {
		fail("usage: baseline-go MODE N (0 <= N <= 2147483647)")
	}
	count, err := strconv.ParseUint(os.Args[2], 10, 31)
	if err != nil {
		fail("N out of range or not a decimal integer")
	}
	n := int(count)
	var elapsed time.Duration
	var sum int64
	expected := int64(n)
	switch os.Args[1] {
	case "ping":
		elapsed, sum = ping(n)
	case "fanout":
		elapsed, sum = fanout(n)
		expected *= (int64(n) + 1)
		expected /= 2
	default:
		fail("unknown mode: expected ping or fanout")
	}
	if sum != expected {
		fail("checksum mismatch")
	}
	fmt.Printf("%d %d\n", elapsed.Nanoseconds(), sum)
}
