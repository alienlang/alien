// W5: transactional CDC fanout through per-shard mutex/channel brokers.
package main

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"os"
	"runtime"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

const shardCap = 1024

type patchOp struct {
	Op string `json:"op"`
	ID string `json:"id"`
	V  string `json:"v"`
}

type patch struct {
	Exp int       `json:"exp"`
	Rev int       `json:"rev"`
	Ops []patchOp `json:"ops"`
}

type commit struct {
	shard, tx, prev int
	value           string
	started         time.Time
}

type result struct {
	sid    int
	digest string
	us     []int64
}

type subscription struct {
	in            chan commit
	last, credits int
}

type broker struct {
	mu   sync.Mutex
	pub  chan commit
	subs []subscription
}

func (b *broker) subscribe() <-chan commit {
	b.mu.Lock()
	defer b.mu.Unlock()
	if len(b.subs) >= shardCap {
		fail("shard subscriber limit exceeded")
	}
	ch := make(chan commit, 1)
	b.subs = append(b.subs, subscription{in: ch, credits: 1024})
	return ch
}

func (b *broker) run() {
	for c := range b.pub {
		b.mu.Lock()
		for i := range b.subs {
			s := &b.subs[i]
			if s.credits == 0 || c.prev != s.last || c.tx != c.prev+1 {
				fail("subscriber gap")
			}
			select {
			case s.in <- c:
				s.last, s.credits = c.tx, s.credits-1
			default:
				fail("subscriber mailbox full")
			}
		}
		b.mu.Unlock()
	}
}

func fail(msg string) {
	fmt.Fprintln(os.Stderr, "w5:", msg)
	os.Exit(1)
}

func expectedPatch(tx int) string {
	rev := strconv.Itoa(tx)
	return `{"exp":` + strconv.Itoa(tx-1) + `,"rev":` + rev +
		`,"ops":[{"op":"text","id":"cell-0","v":"v-` + rev + `"}]}`
}

// Verify the batch and encode a one-cell diff between the old and new state.
func subscriber(sid, shardID, count int, input <-chan commit, acks chan<- int, done chan<- result, ready *sync.WaitGroup) {
	us := make([]int64, 0, count)
	var patches strings.Builder
	before := "v-0"
	ready.Done()
	for tx := 1; tx <= count; tx++ {
		c := <-input
		if c.shard != shardID || c.prev != tx-1 || c.tx != tx || c.value != "v-"+strconv.Itoa(tx) {
			fail(fmt.Sprintf("subscriber %d: bad batch sequence or row", sid))
		}
		ops := []patchOp{}
		if before != c.value {
			ops = append(ops, patchOp{Op: "text", ID: "cell-0", V: c.value})
		}
		enc, err := json.Marshal(patch{Exp: c.prev, Rev: c.tx, Ops: ops})
		if err != nil || string(enc) != expectedPatch(tx) {
			fail(fmt.Sprintf("subscriber %d: patch encoding mismatch", sid))
		}
		us = append(us, time.Since(c.started).Microseconds())
		patches.Write(enc)
		before = c.value
		acks <- tx
	}
	h := sha256.Sum256([]byte(patches.String()))
	done <- result{sid: sid, digest: hex.EncodeToString(h[:]), us: us}
}

func aggregate(size, commits int, acks <-chan int, done chan<- int) {
	for tx := 1; tx <= commits; tx++ {
		for range size {
			if got := <-acks; got != tx {
				fail("out-of-order acknowledgement")
			}
		}
		done <- tx
	}
}

func readVmHWMKiB() int64 {
	b, err := os.ReadFile("/proc/self/status")
	if err != nil {
		fail(err.Error())
	}
	for _, line := range strings.Split(string(b), "\n") {
		f := strings.Fields(line)
		if len(f) == 3 && f[0] == "VmHWM:" && f[2] == "kB" {
			v, err := strconv.ParseInt(f[1], 10, 64)
			if err == nil && v > 0 {
				return v
			}
		}
	}
	fail("VmHWM not found")
	return 0
}

func main() {
	usage := "usage: bench_w5_live <subscribers:1..5000> <commits:1..256>"
	if len(os.Args) != 3 {
		fail(usage)
	}
	n, err1 := strconv.Atoi(os.Args[1])
	commits, err2 := strconv.Atoi(os.Args[2])
	if err1 != nil || err2 != nil || n < 1 || n > 5000 || commits < 1 || commits > 256 {
		fail(usage)
	}

	// Same even split as bench_w5_live.aln: at least one broker per scheduler worker
	// (GOMAXPROCS clamped to 1..16), never more brokers than subscribers, at most shardCap each.
	k0 := max((n+shardCap-1)/shardCap, min(n, max(1, min(runtime.GOMAXPROCS(0), 16))))
	per := (n + k0 - 1) / k0
	nshards := (n + per - 1) / per
	done := make(chan result, n)
	complete := make(chan int, nshards)
	brokers := make([]*broker, nshards)
	var ready sync.WaitGroup
	ready.Add(n)
	for s := range brokers {
		size := min(per, n-s*per)
		b := &broker{pub: make(chan commit, 1)}
		brokers[s] = b
		acks := make(chan int, size)
		go aggregate(size, commits, acks, complete)
		for local := range size {
			go subscriber(s*per+local+1, s, commits, b.subscribe(), acks, done, &ready)
		}
		go b.run()
	}
	ready.Wait()

	start := time.Now()
	for tx := 1; tx <= commits; tx++ {
		t0 := time.Now()
		val := "v-" + strconv.Itoa(tx)
		for s, b := range brokers {
			b.pub <- commit{s, tx, tx - 1, val, t0}
		}
		timer := time.NewTimer(30 * time.Second)
		for range nshards {
			select {
			case got := <-complete:
				if got != tx {
					fail("out-of-order commit completion")
				}
			case <-timer.C:
				fail("commit timeout")
			}
		}
		timer.Stop()
	}
	elapsed := time.Since(start)
	for _, b := range brokers {
		close(b.pub)
	}

	total := n * commits
	lats := make([]int64, 0, total)
	digests := make([]string, n+1)
	timer := time.NewTimer(30 * time.Second)
	defer timer.Stop()
	for range n {
		select {
		case d := <-done:
			if d.sid < 1 || d.sid > n || digests[d.sid] != "" || len(d.us) != commits {
				fail("duplicate or incomplete subscriber result")
			}
			digests[d.sid] = d.digest
			lats = append(lats, d.us...)
		case <-timer.C:
			fail("digest timeout")
		}
	}
	sum := sha256.Sum256([]byte(strings.Join(digests[1:], "")))
	sort.Slice(lats, func(i, j int) bool { return lats[i] < lats[j] })
	fmt.Printf("total=%d rps=%.3f p50_us=%d p99_us=%d rss_kib=%d checksum=%x\n", total,
		float64(total)/elapsed.Seconds(), lats[(total*50+99)/100-1], lats[(total*99+99)/100-1], readVmHWMKiB(), sum)
}
