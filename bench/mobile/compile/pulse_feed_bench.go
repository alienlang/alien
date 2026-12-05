// bench/mobile/compile/pulse_feed_bench.go -- Matched Go pulse_feed
// implementation used by docs/EXP-MOBILE.md §7.2 compile & iteration suite.
//
// Semantically equivalent to the Alien/C11/C++/ObjC/Java matched baselines.
//
// Build:
//   go build -o pulse_feed_bench_go bench/mobile/compile/pulse_feed_bench.go
package main

import (
	"fmt"
	"os"
	"strconv"
)

type state struct {
	bumped   int64
	filterOn int
	query    string
}

func (s *state) bump()                  { s.bumped++ }
func (s *state) toggle(v bool) {
	if v {
		s.filterOn = 1
	} else {
		s.filterOn = 0
	}
}
func (s *state) setQuery(q string) {
	if len(q) > 63 {
		q = q[:63]
	}
	s.query = q
}

func (s *state) rowText(idx int64) string {
	if idx == 0 {
		return fmt.Sprintf("Likes: %d", s.bumped)
	}
	return fmt.Sprintf("Pulse %d", idx)
}

func (s *state) visibleHash() uint64 {
	var h uint64 = 0xcbf29ce484222325
	mix := func(str string) {
		for i := 0; i < len(str); i++ {
			h = (h ^ uint64(str[i])) * 0x100000001b3
		}
	}
	mix(fmt.Sprintf("Pulse Feed (%d likes)", s.bumped))
	h = (h ^ uint64(s.filterOn)) * 0x100000001b3
	mix(s.query)
	for row := int64(0); row < 16; row++ {
		mix(s.rowText(row))
	}
	return h
}

func main() {
	frames := 200
	if len(os.Args) >= 2 {
		if n, err := strconv.Atoi(os.Args[1]); err == nil {
			frames = n
		}
	}
	s := &state{filterOn: 1}
	for t := 0; t < frames; t++ {
		switch {
		case t%3 == 0:
			s.bump()
		case t%5 == 0:
			s.toggle(t&1 == 1)
		default:
			s.setQuery(fmt.Sprintf("q%03d", t))
		}
	}
	h := s.visibleHash()
	fmt.Printf("{\"impl\":\"go\",\"frames\":%d,\"bumped\":%d,"+
		"\"filter_on\":%d,\"visible_hash\":\"%016x\"}\n",
		frames, s.bumped, s.filterOn, h)
}
