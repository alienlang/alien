// Matched pure Go array kernels for the single-thread textidx benchmark.
package main

import (
	"bytes"
	"fmt"
	"math/bits"
	"os"
	"time"
)

const (
	nText      = 500000
	nQuery     = 20000
	mQuery     = 20
	rankStride = 128
	saStride   = 16
)

func cursors(cnt []int32, ends bool) []int32 {
	out := make([]int32, len(cnt))
	var sum int32
	for i, c := range cnt {
		if ends {
			out[i] = sum + c
		} else {
			out[i] = sum
		}
		sum += c
	}
	return out
}
func lms(s []byte, i int) bool { return i > 0 && s[i] != 0 && s[i-1] == 0 }
func induce(x []int32, s []byte, cnt, at, order []int32) []int32 {
	sa := make([]int32, len(x))
	for i := range sa {
		sa[i] = -1
	}
	tails := cursors(cnt, true)
	for i := len(order) - 1; i >= 0; i-- {
		p := at[order[i]]
		c := x[p]
		tails[c]--
		sa[tails[c]] = p
	}
	heads := cursors(cnt, false)
	for i := 0; i < len(sa); i++ {
		p := sa[i] - 1
		if p >= 0 && s[p] == 0 {
			c := x[p]
			sa[heads[c]] = p
			heads[c]++
		}
	}
	tails = cursors(cnt, true)
	for i := len(sa) - 1; i >= 0; i-- {
		p := sa[i] - 1
		if p >= 0 && s[p] != 0 {
			c := x[p]
			tails[c]--
			sa[tails[c]] = p
		}
	}
	return sa
}
func sameLms(x []int32, s []byte, a, b int) bool {
	for j := 0; a+j < len(x) && b+j < len(x) && x[a+j] == x[b+j] && s[a+j] == s[b+j]; j++ {
		if j != 0 && (lms(s, a+j) || lms(s, b+j)) {
			return lms(s, a+j) && lms(s, b+j)
		}
	}
	return false
}
func sais(x []int32, k int) []int32 {
	n := len(x)
	if n == 1 {
		return make([]int32, 1)
	}
	s := make([]byte, n)
	s[n-1] = 1
	for i := n - 2; i >= 0; i-- {
		if x[i] < x[i+1] || (x[i] == x[i+1] && s[i+1] != 0) {
			s[i] = 1
		}
	}
	m := 0
	for i := 1; i < n; i++ {
		if lms(s, i) {
			m++
		}
	}
	at, order := make([]int32, m), make([]int32, m)
	for i, j := 1, 0; i < n; i++ {
		if lms(s, i) {
			at[j] = int32(i)
			order[j] = int32(j)
			j++
		}
	}
	cnt := make([]int32, k)
	for _, c := range x {
		cnt[c]++
	}
	sa := induce(x, s, cnt, at, order)
	names := make([]int32, n)
	name, prev := -1, -1
	for _, o := range sa {
		p := int(o)
		if lms(s, p) {
			if prev < 0 || !sameLms(x, s, prev, p) {
				name++
			}
			names[p] = int32(name)
			prev = p
		}
	}
	reduced := make([]int32, m)
	for i, p := range at {
		reduced[i] = names[p]
	}
	if name+1 == m {
		for i, c := range reduced {
			order[c] = int32(i)
		}
	} else {
		order = sais(reduced, name+1)
	}
	return induce(x, s, cnt, at, order)
}
func suffix(x []byte) []int32 {
	y := make([]int32, len(x)+1)
	for i, b := range x {
		y[i] = int32(b) + 1
	}
	return sais(y, 257)
}
func kasai(x []byte, sa []int32) []int32 {
	n := len(x)
	rank, lcp := make([]int32, n), make([]int32, n)
	for i := range rank {
		rank[i] = -1
	}
	for i, p := range sa {
		if p < 0 || int(p) >= n || rank[p] != -1 {
			panic("SA permutation")
		}
		rank[p] = int32(i)
	}
	for i := 1; i < n; i++ {
		a, b := int(sa[i-1]), int(sa[i])
		if !(x[a] < x[b] || (x[a] == x[b] && (a+1 == n || (b+1 < n && rank[a+1] < rank[b+1])))) {
			panic("SA ordering")
		}
	}
	for i, k := 0, 0; i < n; i++ {
		r := rank[i]
		if r == 0 {
			k = 0
			continue
		}
		j := int(sa[r-1])
		for i+k < n && j+k < n && x[i+k] == x[j+k] {
			k++
		}
		lcp[r] = int32(k)
		if k > 0 {
			k--
		}
	}
	return lcp
}
func mix(h uint32, v int32) uint32 { return h*65599 + uint32(v) }
func digest(h uint32, v []int32) uint32 {
	for _, x := range v {
		h = mix(h, x)
	}
	return mix(h, int32(len(v)))
}
func workSais(x []byte) uint32 {
	sa := suffix(x)[1:]
	return digest(digest(0, sa), kasai(x, sa))
}

type index struct {
	bwt             []byte
	primary, width  int
	start           [257]int
	lane            [256]int
	cp, before, pos []int32
	bits            []uint32
}

func build(x []byte, sa []int32) index {
	n := len(sa)
	blocks := (n + 31) / 32
	f := index{bwt: make([]byte, n), before: make([]int32, blocks), bits: make([]uint32, blocks), pos: make([]int32, 0, 1+len(x)/saStride)}
	var hist [257]int
	hist[0] = 1
	for i, p := range sa {
		if p == 0 {
			f.primary = i
		} else {
			b := x[p-1]
			f.bwt[i] = b
			hist[int(b)+1]++
		}
	}
	for c := 1; c <= 256; c++ {
		f.start[c] = f.start[c-1] + hist[c-1]
		f.lane[c-1] = -1
		if hist[c] > 0 {
			f.lane[c-1] = f.width
			f.width++
		}
	}
	f.cp = make([]int32, (n/rankStride+1)*f.width)
	var counts [256]int32
	for i, p := range sa {
		if i != f.primary {
			counts[f.lane[f.bwt[i]]]++
		}
		if (i+1)%rankStride == 0 {
			copy(f.cp[(i+1)/rankStride*f.width:], counts[:f.width])
		}
		if i%32 == 0 {
			f.before[i/32] = int32(len(f.pos))
		}
		if p%saStride == 0 {
			f.bits[i/32] |= 1 << uint(i%32)
			f.pos = append(f.pos, p)
		}
	}
	return f
}

// Cache one-byte needles so the bounded native byte count allocates nothing per rank.
var needles = func() (out [256][1]byte) {
	for i := range out {
		out[i][0] = byte(i)
	}
	return out
}()

func (f *index) occ(c byte, end int) int {
	block := end / rankStride
	base := block * rankStride
	n := int(f.cp[block*f.width+f.lane[c]]) + bytes.Count(f.bwt[base:end], needles[c][:])
	if c == 0 && f.primary >= base && f.primary < end {
		n--
	}
	return n
}
func (f *index) interval(q []byte) (int, int) {
	lo, hi := 0, len(f.bwt)
	for i := len(q) - 1; i >= 0 && lo < hi; i-- {
		c := q[i]
		if f.lane[c] < 0 {
			return 0, 0
		}
		first := f.start[int(c)+1]
		lo, hi = first+f.occ(c, lo), first+f.occ(c, hi)
	}
	return lo, hi
}
func (f *index) restore(row int) int32 {
	for steps := int32(0); ; steps++ {
		block, bit := row/32, uint32(1)<<uint(row%32)
		word := f.bits[block]
		if word&bit != 0 {
			return f.pos[int(f.before[block])+bits.OnesCount32(word&(bit-1))] + steps
		}
		c := f.bwt[row]
		row = f.start[int(c)+1] + f.occ(c, row)
	}
}
func sift(v []int32, root int) {
	for j := 2*root + 1; j < len(v); j = 2*root + 1 {
		if j+1 < len(v) && v[j+1] > v[j] {
			j++
		}
		if v[root] >= v[j] {
			break
		}
		v[root], v[j] = v[j], v[root]
		root = j
	}
}
func sortPositions(v []int32) {
	for i := len(v)/2 - 1; i >= 0; i-- {
		sift(v, i)
	}
	for i := len(v) - 1; i > 0; i-- {
		v[0], v[i] = v[i], v[0]
		sift(v[:i], 0)
	}
}
func workFM(blob []byte) uint32 {
	x := blob[:nText]
	f := build(x, suffix(x))
	var h uint32
	for i := 0; i < nQuery; i++ {
		q := blob[nText+i*mQuery : nText+(i+1)*mQuery]
		lo, hi := f.interval(q)
		h = mix(h, int32(hi-lo))
		lo, hi = f.interval(q)
		out := make([]int32, hi-lo)
		for j := lo; j < hi; j++ {
			out[j-lo] = f.restore(j)
		}
		sortPositions(out)
		h = digest(h, out)
	}
	return h
}

func workMyers(x, p []byte) uint32 {
	m := len(p)
	words := (m + 63) / 64
	top := uint64(1) << uint((m-1)%64)
	peq := make([]uint64, 256*words)
	for i, b := range p {
		peq[int(b)*words+i/64] |= 1 << uint(i%64)
	}
	vp, vn := [2]uint64{^uint64(0), ^uint64(0)}, [2]uint64{}
	score := int32(m)
	scores := make([]int32, len(x)+1)
	scores[0] = score
	for i, b := range x {
		var carry uint64
		for w := 0; w < words; w++ {
			e := peq[int(b)*words+w]
			v := e | vn[w]
			sum, addOut := bits.Add64(e&vp[w], vp[w], carry&1)
			d0 := (sum ^ vp[w]) | e
			hp := vn[w] | ^(d0 | vp[w])
			hn := d0 & vp[w]
			ph := (hp << 1) | ((carry >> 1) & 1)
			mh := (hn << 1) | (carry >> 2)
			carry = addOut | ((hp >> 62) & 2) | ((hn >> 61) & 4)
			vp[w], vn[w] = mh|^(v|ph), ph&v
			if w+1 == words {
				if hp&top != 0 {
					score++
				}
				if hn&top != 0 {
					score--
				}
			}
		}
		scores[i+1] = score
	}
	best, count := int32(m), 0
	for _, s := range scores {
		if s < best {
			best = s
		}
		if s <= 4 {
			count++
		}
	}
	ends, dist := make([]int32, 0, count), make([]int32, 0, count)
	for i, s := range scores {
		if s <= 4 {
			ends = append(ends, int32(i))
			dist = append(dist, s)
		}
	}
	return digest(digest(mix(0, best), ends), dist)
}

func main() {
	if len(os.Args) != 3 {
		panic("workload and fixture required")
	}
	x, err := os.ReadFile(os.Args[2])
	off := nText + nQuery*mQuery
	if err != nil || len(x) != off+48+128 {
		panic("bad fixture")
	}
	t := time.Now()
	var h uint32
	switch os.Args[1] {
	case "sais":
		h = workSais(x[:nText])
	case "fm":
		h = workFM(x)
	case "myers48":
		h = workMyers(x[:nText], x[off:off+48])
	case "myers128":
		h = workMyers(x[:nText], x[off+48:])
	default:
		panic("unknown workload")
	}
	fmt.Printf("CHECK %d %d\n", h, time.Since(t).Nanoseconds())
}
