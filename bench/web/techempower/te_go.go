// bench/web/techempower/te_go.go -- Go net/http TechEmpower-style arm (GOMAXPROCS=4).
//
// Endpoints: /json, /db, /queries, /fortunes, /updates with the standard TechEmpower semantics, served from an
// in-process store: a 10,000-row World table and the 12-row Fortune table behind one sync.RWMutex (shared read
// locks for row reads, one exclusive lock per /updates batch so the whole batch commits atomically).
// Serialization uses encoding/json and html/template on every request.
//
// Usage: te_go [port]   (prints "READY <port>" once listening)
package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"html/template"
	"math/rand/v2"
	"net"
	"net/http"
	"os"
	"sort"
	"strconv"
	"sync"
)

const worldRows = 10000

type World struct {
	ID           int32 `json:"id"`
	RandomNumber int32 `json:"randomNumber"`
}

type Fortune struct {
	ID      int32
	Message string
}

type Message struct {
	Message string `json:"message"`
}

// store is the in-process database: row reads take the shared lock, an update batch takes the exclusive lock.
type store struct {
	mu       sync.RWMutex
	world    []World
	fortunes []Fortune
}

func newStore() *store {
	s := &store{world: make([]World, worldRows+1)}
	for i := 1; i <= worldRows; i++ {
		s.world[i] = World{ID: int32(i), RandomNumber: int32(i*73%worldRows + 1)}
	}
	s.fortunes = []Fortune{
		{1, "fortune: No such file or directory"},
		{2, "A computer scientist is someone who fixes things that aren't broken."},
		{3, "After enough decimal points, nobody gives a damn."},
		{4, "A bad random number generator: 1, 1, 1, 1, 1, 4.33e+67, 1, 1, 1"},
		{5, "A computer program does what you tell it to do, not what you want it to do."},
		{6, "Emacs is a nice operating system, but I prefer UNIX. \u2014 Tom Christaensen"},
		{7, "Any program that runs right is obsolete."},
		{8, "A list is only as strong as its weakest link. \u2014 Donald Knuth"},
		{9, "Feature: A bug with seniority."},
		{10, "Computers make very fast, very accurate mistakes."},
		{11, `<script>alert("This should not be displayed in a browser alert box.");</script>`},
		{12, "\u30d5\u30ec\u30fc\u30e0\u30ef\u30fc\u30af\u306e\u30d9\u30f3\u30c1\u30de\u30fc\u30af"},
	}
	return s
}

func (s *store) get(id int32) World {
	s.mu.RLock()
	w := s.world[id]
	s.mu.RUnlock()
	return w
}

func (s *store) allFortunes() []Fortune {
	s.mu.RLock()
	out := make([]Fortune, len(s.fortunes), len(s.fortunes)+1)
	copy(out, s.fortunes)
	s.mu.RUnlock()
	return out
}

// batch reads one consistent snapshot, or reads and writes under one exclusive transaction.
func (s *store) batch(n int, update bool) []World {
	rows := make([]World, n)
	if update {
		s.mu.Lock()
		defer s.mu.Unlock()
	} else {
		s.mu.RLock()
		defer s.mu.RUnlock()
	}
	for i := range rows {
		row := s.world[randomID()]
		if update {
			row.RandomNumber = randomID()
			s.world[row.ID] = row
		}
		rows[i] = row
	}
	return rows
}

var fortuneTmpl = template.Must(template.New("f").Parse(
	"<!DOCTYPE html><html><head><title>Fortunes</title></head><body><table><tr><th>id</th><th>message</th></tr>" +
		"{{range .}}<tr><td>{{.ID}}</td><td>{{.Message}}</td></tr>{{end}}</table></body></html>"))

func randomID() int32 { return int32(rand.IntN(worldRows) + 1) }

// queriesParam clamps the queries parameter to 1..500, treating missing or invalid values as 1.
func queriesParam(r *http.Request) int {
	n := 0
	for _, d := range r.URL.Query().Get("queries") {
		if d < '0' || d > '9' {
			return 1
		}
		n = min(500, n*10+int(d-'0'))
	}
	return max(1, n)
}

func writeJSON(w http.ResponseWriter, v any) {
	b, err := json.Marshal(v)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	w.Header().Set("Content-Length", strconv.Itoa(len(b)))
	_, _ = w.Write(b)
}

func main() {
	port := 0
	if len(os.Args) > 1 {
		port, _ = strconv.Atoi(os.Args[1])
	}
	db := newStore()
	mux := http.NewServeMux()
	mux.HandleFunc("GET /json", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, Message{Message: "Hello, World!"})
	})
	mux.HandleFunc("GET /db", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, db.get(randomID()))
	})
	mux.HandleFunc("GET /queries", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, db.batch(queriesParam(r), false))
	})
	mux.HandleFunc("GET /updates", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, db.batch(queriesParam(r), true))
	})
	mux.HandleFunc("GET /fortunes", func(w http.ResponseWriter, r *http.Request) {
		fs := append(db.allFortunes(), Fortune{0, "Additional fortune added at request time."})
		sort.Slice(fs, func(i, j int) bool { return fs[i].Message < fs[j].Message })
		var body bytes.Buffer
		if err := fortuneTmpl.Execute(&body, fs); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		_, _ = w.Write(body.Bytes())
	})
	ln, err := net.Listen("tcp", fmt.Sprintf("127.0.0.1:%d", port))
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	fmt.Printf("READY %d\n", ln.Addr().(*net.TCPAddr).Port)
	if err := http.Serve(ln, mux); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
