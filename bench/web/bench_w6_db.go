// W6: equivalent HTTP/1.1 workload on a sorted, immutable two-level table.
package main

import (
	"context"
	"fmt"
	"hash/fnv"
	"io"
	"net"
	"net/http"
	"os"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

const rows = 10000
const pageSize = 100

type row struct{ id, value int }
type page [pageSize]row

type snapshot struct {
	tx    uint64
	pages [rows / pageSize]*page // Sorted leaves covering dense primary keys.
}

type store struct {
	lane sync.Mutex // Match the Alien single-owner operation lane.
	mu   sync.RWMutex
	head *snapshot
}

func seed() *store {
	s := &snapshot{tx: 1}
	for i := range s.pages {
		p := new(page)
		for j := range p {
			id := i*pageSize + j
			p[j] = row{id, id * 3}
		}
		s.pages[i] = p
	}
	return &store{head: s}
}

// Hold the read fence while using the selected immutable snapshot root.
func (s *store) read(id int, ranged bool) string {
	s.lane.Lock()
	defer s.lane.Unlock()
	s.mu.RLock()
	defer s.mu.RUnlock()
	if ranged {
		return s.head.scan(id)
	}
	return s.head.point(id).json()
}

func (s *store) update(id, value int) string {
	s.lane.Lock()
	defer s.lane.Unlock()
	s.mu.Lock()
	defer s.mu.Unlock()
	next := *s.head
	i, j := id/pageSize, id%pageSize
	leaf := *next.pages[i]
	leaf[j] = row{id, value}
	next.pages[i] = &leaf
	next.tx++
	s.head = &next
	return leaf[j].json()
}

func (s *snapshot) point(id int) row { return s.pages[id/pageSize][id%pageSize] }

func (r row) json() string { return fmt.Sprintf(`{"id":%d,"value":%d}`, r.id, r.value) }

func (s *snapshot) scan(id int) string {
	var out strings.Builder
	out.WriteByte('[')
	for i := range 8 {
		if i != 0 {
			out.WriteByte(',')
		}
		out.WriteString(s.point(id + i).json())
	}
	out.WriteByte(']')
	return out.String()
}

func decimal(s string, min, max int) (int, bool) {
	if s == "" || len(s) > 18 || strings.IndexFunc(s, func(c rune) bool { return c < '0' || c > '9' }) != -1 {
		return 0, false
	}
	n, err := strconv.Atoi(s)
	return n, err == nil && n >= min && n <= max
}

func die(err error) {
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}

func serve() {
	s := seed()
	mux := http.NewServeMux()
	handler := func(ranged bool) http.HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) {
			max := rows - 1
			if ranged {
				max = rows - 8
			}
			id, ok := decimal(r.PathValue("id"), 0, max)
			if !ok {
				http.NotFound(w, r)
				return
			}
			var output string
			if r.Method == "PUT" {
				b, err := io.ReadAll(io.LimitReader(r.Body, 19))
				value, ok := decimal(string(b), 0, 576460752303423489)
				if err != nil || !ok {
					http.Error(w, "Invalid value", 400)
					return
				}
				output = s.update(id, value)
			} else {
				output = s.read(id, ranged)
			}
			w.Header().Set("Content-Type", "application/json; charset=utf-8")
			w.Header().Set("X-Content-Type-Options", "nosniff")
			io.WriteString(w, output)
		}
	}
	mux.HandleFunc("GET /api/items/{id}", handler(false))
	mux.HandleFunc("PUT /api/items/{id}", handler(false))
	mux.HandleFunc("GET /api/range/{id}", handler(true))
	ln, err := net.Listen("tcp4", "127.0.0.1:0")
	die(err)
	fmt.Println("READY", ln.Addr().(*net.TCPAddr).Port)
	srv := &http.Server{Handler: mux, ReadHeaderTimeout: 5 * time.Second}
	die(srv.Serve(ln))
}

// Model the initial table independently of the server. Each lane updates one
// private eight-row block; cross-lane scheduling cannot affect expected values.
func expectedRow(id, v int) string {
	return `{"id":` + strconv.Itoa(id) + `,"value":` + strconv.Itoa(v) + `}`
}

func client(port, lanes, rounds int) {
	ctx, cancel := context.WithTimeout(context.Background(), 120*time.Second)
	defer cancel()
	tr := &http.Transport{MaxIdleConns: lanes, MaxIdleConnsPerHost: lanes, MaxConnsPerHost: lanes}
	defer tr.CloseIdleConnections()
	h := &http.Client{Transport: tr, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	base := fmt.Sprintf("http://127.0.0.1:%d/api/", port)
	call := func(method, path, input, want string) (time.Duration, uint64) {
		req, err := http.NewRequestWithContext(ctx, method, base+path, strings.NewReader(input))
		die(err)
		start := time.Now()
		resp, err := h.Do(req)
		die(err)
		got, err := io.ReadAll(io.LimitReader(resp.Body, int64(len(want)+1)))
		lat := time.Since(start)
		resp.Body.Close()
		die(err)
		if resp.StatusCode != 200 || resp.Proto != "HTTP/1.1" ||
			resp.Header.Get("Content-Type") != "application/json; charset=utf-8" ||
			resp.Header.Get("X-Content-Type-Options") != "nosniff" || string(got) != want {
			die(fmt.Errorf("%s %s: got %s %s %q, expected HTTP/1.1 200 %q", method, path, resp.Proto, resp.Status, got, want))
		}
		hash := fnv.New64a()
		hash.Write(got)
		return lat, hash.Sum64()
	}
	for i := 0; i < 32; i++ {
		call("GET", fmt.Sprintf("items/%d", i), "", expectedRow(i, i*3))
	}
	lats := make([]time.Duration, lanes*rounds*4)
	sums := make([]uint64, lanes)
	var wg sync.WaitGroup
	start := time.Now()
	for lane := range lanes {
		wg.Go(func() {
			id := lane * 8
			point := fmt.Sprintf("items/%d", id)
			idx := lane * rounds * 4
			sample := func(method, path, input, want string) {
				lat, sum := call(method, path, input, want)
				lats[idx] = lat
				idx++
				sums[lane] += sum
			}
			for i := range rounds {
				v := 30000 + i
				changed := expectedRow(id, v)
				sample("PUT", point, strconv.Itoa(v), changed)
				sample("GET", point, "", changed)
				lo, first := id, changed
				if i%2 != 0 {
					lo = lanes*8 + (i*601+lane*379)%(rows-lanes*8-7)
					first = expectedRow(lo, lo*3)
				}
				want := first
				for j := 1; j < 8; j++ {
					want += "," + expectedRow(lo+j, (lo+j)*3)
				}
				sample("GET", fmt.Sprintf("range/%d", lo), "", "["+want+"]")
				fixed := lanes*8 + (i*997+lane*1337)%(rows-lanes*8)
				sample("GET", fmt.Sprintf("items/%d", fixed), "", expectedRow(fixed, fixed*3))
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
	n := len(lats)
	fmt.Printf("total=%d rps=%.3f p50_us=%.3f p99_us=%.3f checksum=%016x\n", n,
		float64(n)/elapsed.Seconds(), float64(lats[(n*50+99)/100-1])/1e3, float64(lats[(n*99+99)/100-1])/1e3, sum)
}

func main() {
	a := os.Args[1:]
	if len(a) == 1 && a[0] == "--server" {
		serve()
		return
	}
	if len(a) == 4 && a[0] == "--client" {
		port, p := decimal(a[1], 1, 65535)
		lanes, l := decimal(a[2], 1, 64)
		rounds, r := decimal(a[3], 1, 10000)
		if p && l && r {
			client(port, lanes, rounds)
			return
		}
	}
	die(fmt.Errorf("usage: --server | --client PORT LANES ROUNDS_PER_LANE"))
}
