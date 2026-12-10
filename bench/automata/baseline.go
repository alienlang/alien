// Independent Go reference arm for the fixed-width automata fixtures.
package main

import (
	"fmt"
	"math/bits"
	"os"
	"path/filepath"
	"time"
)

const half = 1 << 20
const width = 8
const alphabet = 16

func mix(h uint32, v int) uint32 { return h*65599 + uint32(v) }

func cursors(freq []int, end bool) []int {
	out := make([]int, len(freq))
	sum := 0
	for i, c := range freq {
		out[i] = sum
		sum += c
		if end {
			out[i] = sum
		}
	}
	return out
}

func induce(s []int, ty []byte, lms, freq []int) []int {
	sa := make([]int, len(s))
	for i := range sa {
		sa[i] = -1
	}
	tail := cursors(freq, true)
	for i := len(lms) - 1; i >= 0; i-- {
		p := lms[i]
		c := s[p]
		tail[c]--
		sa[tail[c]] = p
	}
	head := cursors(freq, false)
	for i := range sa {
		p := sa[i] - 1
		if p >= 0 && ty[p] == 0 {
			c := s[p]
			sa[head[c]] = p
			head[c]++
		}
	}
	tail = cursors(freq, true)
	for i := len(sa) - 1; i >= 0; i-- {
		p := sa[i] - 1
		if p >= 0 && ty[p] != 0 {
			c := s[p]
			tail[c]--
			sa[tail[c]] = p
		}
	}
	return sa
}

func sameLMS(s []int, ty []byte, a, b int) bool {
	for i := 0; ; i++ {
		if s[a+i] != s[b+i] || ty[a+i] != ty[b+i] {
			return false
		}
		if i != 0 && ty[a+i] == 2 {
			return true
		}
	}
}

func sais(s []int, alphabet int) []int {
	n := len(s)
	if n == 1 {
		return []int{0}
	}
	ty := make([]byte, n)
	ty[n-1] = 1
	for i := n - 2; i >= 0; i-- {
		if s[i] < s[i+1] || s[i] == s[i+1] && ty[i+1] != 0 {
			ty[i] = 1
		} else if ty[i+1] != 0 {
			ty[i+1] = 2
		}
	}
	freq, lms := make([]int, alphabet), make([]int, 0, n/2)
	for i, c := range s {
		freq[c]++
		if ty[i] == 2 {
			lms = append(lms, i)
		}
	}
	order := induce(s, ty, lms, freq)
	names := make([]int, (n+1)/2)
	prev, classes := -1, 0
	for _, p := range order {
		if ty[p] == 2 {
			if prev < 0 || !sameLMS(s, ty, prev, p) {
				classes++
			}
			names[p/2] = classes - 1
			prev = p
		}
	}
	r := make([]int, len(lms))
	for i, p := range lms {
		r[i] = names[p/2]
	}
	seed := make([]int, len(lms))
	if len(lms) == classes {
		for i, c := range r {
			seed[c] = lms[i]
		}
	} else {
		for i, p := range sais(r, classes) {
			seed[i] = lms[p]
		}
	}
	return induce(s, ty, seed, freq)
}

func suffixes(s []byte) []int {
	seq := make([]int, len(s)+1)
	for i, b := range s {
		seq[i] = int(b) + 1
	}
	return sais(seq, 257)
}

func runSA(s []byte) (uint32, time.Duration) {
	t := time.Now()
	sa := suffixes(s)
	n := len(s)
	inv, lcp := make([]int, n+1), make([]int, n+1)
	for i, p := range sa {
		inv[p] = i
	}
	h := 0
	for i := range s {
		j := sa[inv[i]-1]
		for i+h < n && j+h < n && s[i+h] == s[j+h] {
			h++
		}
		lcp[inv[i]] = h
		if h > 0 {
			h--
		}
	}
	dt := time.Since(t)
	var sum uint32
	for i, p := range sa {
		sum = mix(mix(sum, p), lcp[i])
	}
	return sum, dt
}

type rank struct{ before, mask uint32 }

func buildFM(s []byte) ([]rank, []int) {
	counts := make([]int, alphabet)
	r := make([]rank, (len(s)/32+1)*alphabet)
	for p, a := range suffixes(s) {
		block, bit := p/32*alphabet, uint(p%32)
		if bit == 0 {
			for c, n := range counts {
				r[block+c].before = uint32(n)
			}
		}
		if a != 0 {
			c := int(s[a-1] - 'a')
			r[block+c].mask |= 1 << bit
			counts[c]++
		}
	}
	return r, cursors(counts, false)
}

func occ(r []rank, p, c int) int {
	x := r[p/32*alphabet+c]
	return int(x.before) + bits.OnesCount32(x.mask&((1<<uint(p%32))-1))
}

func runFM(s, keys []byte) (uint32, time.Duration) {
	r, base := buildFM(s)
	var h uint32
	t := time.Now()
	for i := 0; i < len(keys); i += width {
		lo, hi := 0, len(s)+1
		for j := width - 1; j >= 0 && lo < hi; j-- {
			c := int(keys[i+j] - 'a')
			lo, hi = base[c]+1+occ(r, lo, c), base[c]+1+occ(r, hi, c)
		}
		h = mix(h, hi-lo)
	}
	return h, time.Since(t)
}

type state struct {
	dfa  [alphabet]int
	ids  []int
	fail int
}

type match struct{ start, end, id int }

func acBuild(patterns []byte) []state {
	states := make([]state, 1, len(patterns)+1)
	for i := 0; i < len(patterns); i += width {
		u := 0
		for _, label := range patterns[i : i+width] {
			b := label - 'a'
			if states[u].dfa[b] == 0 {
				states[u].dfa[b] = len(states)
				states = append(states, state{})
			}
			u = states[u].dfa[b]
		}
		states[u].ids = append(states[u].ids, i/width)
	}
	queue := make([]int, 1, len(states))
	for i := 0; i < len(queue); i++ {
		u := queue[i]
		f := states[u].fail
		for c, v := range states[u].dfa {
			fallback := states[f].dfa[c]
			if v == 0 {
				states[u].dfa[c] = fallback
			} else {
				if u != 0 {
					states[v].fail = fallback
				}
				queue = append(queue, v)
			}
		}
	}
	return states
}

func runAC(s, patterns []byte) (uint32, time.Duration) {
	machine := acBuild(patterns)
	out := make([]match, 0, 4096)
	u := 0
	t := time.Now()
	for i, label := range s {
		u = machine[u].dfa[label-'a']
		for _, id := range machine[u].ids {
			out = append(out, match{i + 1 - width, i + 1, id})
		}
	}
	dt := time.Since(t)
	var h uint32
	for _, hit := range out {
		h = mix(mix(mix(h, hit.start), hit.end), hit.id)
	}
	return h, dt
}

type node struct {
	after, id int32
	d, label  byte
}

func trie(keys []byte) []node {
	nodes := make([]node, 0, len(keys)+1)
	var build func(int, int, int)
	build = func(lo, hi, d int) {
		u := len(nodes)
		var label byte
		if d > 0 {
			label = keys[lo*width+d-1]
		}
		nodes = append(nodes, node{0, int32(lo), byte(d), label})
		if d < width {
			for i := lo; i < hi; {
				j := i + 1
				for j < hi && keys[i*width+d] == keys[j*width+d] {
					j++
				}
				build(i, j, d+1)
				i = j
			}
		}
		nodes[u].after = int32(len(nodes))
	}
	build(0, len(keys)/width, 0)
	return nodes
}

func fuzzy(tree []node, q []byte, h uint32) uint32 {
	var eq [256]uint32
	for i, b := range q {
		eq[b] |= 1 << uint(i)
	}
	pos, neg, score := [width + 1]uint32{255}, [width + 1]uint32{}, [width + 1]int{width}
	for u := 1; u < len(tree); {
		n := tree[u]
		d := int(n.d)
		p, m, e := pos[d-1], neg[d-1], eq[n.label]
		xv, xh := e|m, (((e&p)+p)^p)|e
		ph, mh := m|^(xh|p), p&xh
		dist := score[d-1] + int((ph>>7)&1) - int((mh>>7)&1)
		if dist > 2+width-d {
			u = int(n.after)
			continue
		}
		if d == width {
			h = mix(mix(h, int(n.id)), dist)
		} else {
			ph = ph<<1 | 1
			pos[d], neg[d], score[d] = (mh<<1|^(xv|ph))&255, ph&xv&255, dist
		}
		u++
	}
	return mix(h, -1)
}

func runFST(keys, queries []byte) (uint32, time.Duration) {
	tree := trie(keys)
	var h uint32
	t := time.Now()
	for i := 0; i < len(queries); i += width {
		h = fuzzy(tree, queries[i:i+width], h)
	}
	return h, time.Since(t)
}

func main() {
	if len(os.Args) != 3 {
		panic("usage: baseline sa|fm|ac|fst FIXTURE-DIRECTORY")
	}
	read := func(name string) []byte {
		data, err := os.ReadFile(filepath.Join(os.Args[2], name))
		if err != nil {
			panic(err)
		}
		return data
	}
	var h uint32
	var dt time.Duration
	switch os.Args[1] {
	case "sa":
		h, dt = runSA(read("text.bin")[:half])
	case "fm":
		h, dt = runFM(read("text.bin")[:half], read("exact.bin"))
	case "ac":
		h, dt = runAC(read("text.bin"), read("patterns.bin"))
	case "fst":
		h, dt = runFST(read("words.bin"), read("fuzzy.bin"))
	default:
		panic("unknown workload")
	}
	fmt.Printf("%d %d\n", h, dt.Nanoseconds())
}
