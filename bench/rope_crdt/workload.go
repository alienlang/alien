// bench/rope_crdt/workload.go -- Go arm of the exp.rope / exp.crdt_rga benchmark (same algorithms as Alien).
// Usage: workload rope | rga   (prints "ms=<kernel ms> sha256=<digest> ..." like the Alien arm)
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"os"
	"time"
)

func xs(x uint32) uint32 { x ^= x << 13; x ^= x >> 17; x ^= x << 5; return x }

var words = []string{"the ", "quick ", "brown ", "fox ", "jumps\n", "é", "€", "😀", "over ", "lazy ", "dog\n", "\r\n", "λ ",
	"data ", "rope ", "ok\n"}
var snips = []string{"a", "hello ", "\n", "é", "€x", "😀\n", "line\r\n", "zz"}
var rsnips = []string{"a", "bc", "é", "😀z", "\n", "xyz"}

// ---------------------------------------------------------------- persistent AVL rope
const maxl, minl, tgt = 1024, 256, 768

type rope struct {
	a, b       *rope
	s          []byte // leaf text (a == nil)
	h, n, c, l int
}

func charsIn(s []byte) int {
	c := 0
	for _, b := range s {
		if b&0xc0 != 0x80 {
			c++
		}
	}
	return c
}
func leaf(s []byte) *rope {
	return &rope{s: s, h: 1, n: len(s), c: charsIn(s), l: bytes.Count(s, []byte{'\n'})}
}

var empty = leaf(nil)

func max(a, b int) int {
	if a > b {
		return a
	}
	return b
}
func node(a, b *rope) *rope {
	return &rope{a: a, b: b, h: 1 + max(a.h, b.h), n: a.n + b.n, c: a.c + b.c, l: a.l + b.l}
}
func isLeaf(r *rope) bool { return r.a == nil }
func bal(a, b *rope) *rope {
	if a.h > b.h+1 {
		x, y := a.a, a.b
		if x.h >= y.h {
			return node(x, node(y, b))
		}
		return node(node(x, y.a), node(y.b, b))
	}
	if b.h > a.h+1 {
		x, y := b.a, b.b
		if y.h >= x.h {
			return node(node(a, x), y)
		}
		return node(node(a, x.a), node(x.b, y))
	}
	return node(a, b)
}
func join(a, b *rope) *rope {
	if a.n == 0 {
		return b
	}
	if b.n == 0 {
		return a
	}
	if a.h > b.h+1 {
		return bal(a.a, join(a.b, b))
	}
	if b.h > a.h+1 {
		return bal(join(a, b.a), b.b)
	}
	return node(a, b)
}
func lastText(r *rope) []byte {
	for !isLeaf(r) {
		r = r.b
	}
	return r.s
}
func firstText(r *rope) []byte {
	for !isLeaf(r) {
		r = r.a
	}
	return r.s
}
func dropLast(r *rope) *rope {
	if isLeaf(r) {
		return empty
	}
	return join(r.a, dropLast(r.b))
}
func dropFirst(r *rope) *rope {
	if isLeaf(r) {
		return empty
	}
	return join(dropFirst(r.a), r.b)
}
func backToBoundary(s []byte, i int) int {
	for i > 0 && i < len(s) && s[i]&0xc0 == 0x80 {
		i--
	}
	return i
}
func build(v []*rope) *rope {
	if len(v) == 1 {
		return v[0]
	}
	m := len(v) / 2
	return node(build(v[:m]), build(v[m:]))
}
func ofStr(s []byte) *rope {
	if len(s) == 0 {
		return empty
	}
	var out []*rope
	for i, n := 0, len(s); i < n; {
		want := i + tgt
		e := n
		if want+minl < n {
			e = backToBoundary(s, want)
		}
		out = append(out, leaf(s[i:e:e]))
		i = e
	}
	return build(out)
}
func leavesOf(s []byte) *rope {
	if len(s) <= maxl {
		return leaf(s)
	}
	return ofStr(s)
}
func cat(parts ...[]byte) []byte {
	n := 0
	for _, p := range parts {
		n += len(p)
	}
	out := make([]byte, 0, n)
	for _, p := range parts {
		out = append(out, p...)
	}
	return out
}
func concat(a, b *rope) *rope {
	if a.n == 0 {
		return b
	}
	if b.n == 0 {
		return a
	}
	x, y := lastText(a), firstText(b)
	if len(x) >= minl && len(y) >= minl {
		return join(a, b)
	}
	return seam(dropLast(a), cat(x, y), dropFirst(b))
}
func seam(a *rope, c []byte, b *rope) *rope {
	if len(c) >= minl || a.n == 0 || b.n == 0 {
		return join(join(a, leavesOf(c)), b)
	}
	return join(join(dropLast(a), leavesOf(cat(lastText(a), c))), b)
}
func splitAt(r *rope, i int) (*rope, *rope) {
	if isLeaf(r) {
		if i <= 0 {
			return empty, r
		}
		if i >= len(r.s) {
			return r, empty
		}
		return leaf(r.s[:i:i]), leaf(r.s[i:])
	}
	na := r.a.n
	if i == na {
		return r.a, r.b
	}
	if i < na {
		p, q := splitAt(r.a, i)
		return p, join(q, r.b)
	}
	p, q := splitAt(r.b, i-na)
	return join(r.a, p), q
}
func insLeaf(r *rope, i int, s []byte, cs, ls int) *rope {
	if isLeaf(r) {
		t := cat(r.s[:i], s, r.s[i:])
		if len(t) <= maxl {
			return &rope{s: t, h: 1, n: len(t), c: r.c + cs, l: r.l + ls}
		}
		return ofStr(t)
	}
	if i < r.a.n {
		x := insLeaf(r.a, i, s, cs, ls)
		if x.h == r.a.h {
			return node(x, r.b)
		}
		return join(x, r.b)
	}
	x := insLeaf(r.b, i-r.a.n, s, cs, ls)
	if x.h == r.b.h {
		return node(r.a, x)
	}
	return join(r.a, x)
}
func insert(r *rope, i int, s []byte) *rope {
	if len(s) == 0 {
		return r
	}
	if r.n == 0 {
		return ofStr(s)
	}
	if len(s) <= maxl {
		return insLeaf(r, i, s, charsIn(s), bytes.Count(s, []byte{'\n'}))
	}
	p, q := splitAt(r, i)
	return concat(concat(p, ofStr(s)), q)
}
func delLeaf(r *rope, i, j int, fst, lst bool) *rope {
	if isLeaf(r) {
		m := len(r.s) - (j - i)
		if m > 0 && (fst || lst || m >= minl) {
			cut := r.s[i:j]
			t := cat(r.s[:i], r.s[j:])
			return &rope{s: t, h: 1, n: len(t), c: r.c - charsIn(cut), l: r.l - bytes.Count(cut, []byte{'\n'})}
		}
		return nil
	}
	na := r.a.n
	if j <= na {
		if x := delLeaf(r.a, i, j, fst, false); x != nil {
			return node(x, r.b)
		}
		return nil
	}
	if i >= na {
		if x := delLeaf(r.b, i-na, j-na, false, lst); x != nil {
			return node(r.a, x)
		}
		return nil
	}
	return nil
}
func del(r *rope, i, j int) *rope {
	if i == j {
		return r
	}
	if f := delLeaf(r, i, j, true, true); f != nil {
		return f
	}
	p, q := splitAt(r, i)
	_, q2 := splitAt(q, j-i)
	return concat(p, q2)
}
func c2b(r *rope, ci int) int {
	acc := 0
	for !isLeaf(r) {
		if ci < r.a.c {
			r = r.a
		} else {
			ci -= r.a.c
			acc += r.a.n
			r = r.b
		}
	}
	// ASCII words are skipped 8 bytes at a time (the counterpart of Alien's SIMD scanner).
	for i, s := 0, r.s; ; {
		if ci >= 8 && i+8 <= len(s) && binary.LittleEndian.Uint64(s[i:])&0x8080808080808080 == 0 {
			i += 8
			ci -= 8
			continue
		}
		if i >= len(s) {
			return acc + len(s)
		}
		if s[i]&0xc0 == 0x80 {
			i++
			continue
		}
		if ci == 0 {
			return acc + i
		}
		ci--
		i++
	}
}
func l2b(r *rope, k int) int {
	acc := 0
	for !isLeaf(r) {
		if k <= r.a.l {
			r = r.a
		} else {
			k -= r.a.l
			acc += r.a.n
			r = r.b
		}
	}
	p := -1
	for t := 0; t < k; t++ {
		p += 1 + bytes.IndexByte(r.s[p+1:], '\n')
	}
	return acc + p + 1
}
func substr(r *rope, i, j int, out *[]byte) {
	if i >= j || i >= r.n || j <= 0 {
		return
	}
	if isLeaf(r) {
		lo, hi := i, j
		if lo < 0 {
			lo = 0
		}
		if hi > len(r.s) {
			hi = len(r.s)
		}
		*out = append(*out, r.s[lo:hi]...)
		return
	}
	substr(r.a, i, j, out)
	substr(r.b, i-r.a.n, j-r.a.n, out)
}
func line(r *rope, k int) []byte {
	st, en := 0, r.n
	if k > 0 {
		st = l2b(r, k)
	}
	if k < r.l {
		en = l2b(r, k+1)
	}
	out := make([]byte, 0, en-st)
	substr(r, st, en, &out)
	return out
}
func ropeMain() {
	x := uint32(2463534242)
	var doc []byte
	for {
		x = xs(x)
		w := words[x%16]
		if len(doc)+len(w) > 1048576 {
			break
		}
		doc = append(doc, w...)
	}
	t0 := time.Now()
	r := ofStr(doc)
	x = 88172645
	csum := uint32(0)
	var snaps []*rope
	for i := 0; i < 100000; i++ {
		if i%10000 == 0 {
			snaps = append(snaps, r)
		}
		x1 := xs(x)
		x2 := xs(x1)
		x3 := xs(x2)
		x = x3
		op, nc := x1%100, r.c
		if op < 45 {
			r = insert(r, c2b(r, int(x2%uint32(nc+1))), []byte(snips[x3%8]))
		} else if op < 90 {
			if nc > 0 {
				ci := int(x2 % uint32(nc))
				cj := ci + 1 + int(x3%8)
				if cj > nc {
					cj = nc
				}
				r = del(r, c2b(r, ci), c2b(r, cj))
			}
		} else {
			ln := line(r, int(x2%uint32(r.l+1)))
			v := uint32(len(ln))
			if len(ln) > 0 {
				v += uint32(ln[0])
			}
			csum = csum*31 + v
		}
	}
	ms := float64(time.Since(t0).Nanoseconds()) / 1e6
	out := make([]byte, 0, r.n)
	substr(r, 0, r.n, &out)
	snapsum := 0
	for _, s := range snaps {
		snapsum += s.n
	}
	fmt.Printf("ms=%.3f sha256=%x checksum=%d snapsum=%d len=%d\n", ms, sha256.Sum256(out), csum, snapsum, len(out))
}

// ---------------------------------------------------------------- RGA (blocks of <= 64 elements, chunks of <= 64 blocks)
const bmax, bhalf, cmax = 64, 32, 64

type elem struct {
	id, key, origin int64
	dead            bool
	ch              string
}
type blk struct {
	ser int
	els []elem
	vis int
}
type chunk struct {
	blks []blk
	vis  int
}
type pos struct{ ci, bi, off int }
type rgaOp struct {
	t       int
	r, s, l int64
	dep     int64 // origin (insert) or target (delete)
	text    []string
}
type rga struct {
	r, clock int64
	vc       map[int64]int64
	chunks   []chunk
	bpos     [][2]int
	where    map[int64]int
	pending  map[int64]rgaOp
	prep     map[int64]int
	nvis     int
}

func newRga(r int64) *rga {
	return &rga{r: r, vc: map[int64]int64{}, where: map[int64]int{}, pending: map[int64]rgaOp{}, prep: map[int64]int{}}
}
func pid(r, s int64) int64 { return r<<36 | s }
func (d *rga) find(id int64) (pos, bool) {
	ser, ok := d.where[id]
	if !ok {
		return pos{}, false
	}
	cb := d.bpos[ser]
	for o, e := range d.chunks[cb[0]].blks[cb[1]].els {
		if e.id == id {
			return pos{cb[0], cb[1], o}, true
		}
	}
	return pos{}, false
}
func (d *rga) nextBlk(ci, bi int) (int, int, bool) {
	if bi+1 < len(d.chunks[ci].blks) {
		return ci, bi + 1, true
	}
	if ci+1 < len(d.chunks) {
		return ci + 1, 0, true
	}
	return 0, 0, false
}
func (d *rga) skip(p pos, key int64) pos {
	for {
		els := d.chunks[p.ci].blks[p.bi].els
		if p.off < len(els) {
			if els[p.off].key > key {
				p.off++
				continue
			}
			return p
		}
		if ci, bi, ok := d.nextBlk(p.ci, p.bi); ok && d.chunks[ci].blks[bi].els[0].key > key {
			p = pos{ci, bi, 1}
			continue
		}
		return p
	}
}
func cutBlocks(els []elem, ser, nxt int) ([]blk, int) {
	n := len(els)
	k := (n + bhalf - 1) / bhalf
	sz := (n + k - 1) / k
	var pieces []blk
	for i := 0; i < n; i += sz {
		e := i + sz
		if e > n {
			e = n
		}
		piece := append([]elem(nil), els[i:e]...)
		vis := 0
		for _, x := range piece {
			if !x.dead {
				vis++
			}
		}
		pieces = append(pieces, blk{ser, piece, vis})
		ser, nxt = nxt, nxt+1
	}
	return pieces, ser
}
func regroup(blks []blk) []chunk {
	var out []chunk
	for i := 0; i < len(blks); i += cmax / 2 {
		e := i + cmax/2
		if e > len(blks) {
			e = len(blks)
		}
		c := chunk{blks: append([]blk(nil), blks[i:e]...)}
		for _, b := range c.blks {
			c.vis += b.vis
		}
		out = append(out, c)
	}
	return out
}
func (d *rga) relayout(pieces []blk, nser int) {
	for _, b := range pieces {
		for _, e := range b.els {
			d.where[e.id] = b.ser
		}
	}
	d.bpos = make([][2]int, nser)
	for ci, c := range d.chunks {
		for bi, b := range c.blks {
			d.bpos[b.ser] = [2]int{ci, bi}
		}
	}
}
func (d *rga) insertAt(p pos, nw []elem) {
	d.nvis += len(nw)
	if len(d.chunks) == 0 {
		pieces, nser := cutBlocks(nw, 0, 1)
		d.chunks = regroup(pieces)
		d.relayout(pieces, nser)
		return
	}
	c := &d.chunks[p.ci]
	b := c.blks[p.bi]
	els := make([]elem, 0, len(b.els)+len(nw))
	els = append(append(append(els, b.els[:p.off]...), nw...), b.els[p.off:]...)
	if len(els) <= bmax {
		c.blks[p.bi] = blk{b.ser, els, b.vis + len(nw)}
		c.vis += len(nw)
		for _, e := range nw {
			d.where[e.id] = b.ser
		}
		return
	}
	pieces, nser := cutBlocks(els, b.ser, len(d.bpos))
	blks := make([]blk, 0, len(c.blks)+len(pieces))
	blks = append(append(append(blks, c.blks[:p.bi]...), pieces...), c.blks[p.bi+1:]...)
	var mid []chunk
	if len(blks) <= cmax {
		mid = []chunk{{blks, c.vis + len(nw)}}
	} else {
		mid = regroup(blks)
	}
	ncs := make([]chunk, 0, len(d.chunks)+len(mid))
	ncs = append(append(append(ncs, d.chunks[:p.ci]...), mid...), d.chunks[p.ci+1:]...)
	d.chunks = ncs
	d.relayout(pieces, nser)
}
func (d *rga) integrate(op rgaOp, q pos, hasQ bool) {
	var last, top int64
	if op.t == 1 {
		nw := make([]elem, len(op.text))
		prev := op.dep
		for j, ch := range op.text {
			id := pid(op.r, op.s+int64(j))
			nw[j] = elem{id, (op.l+int64(j))<<24 | op.r, prev, false, ch}
			prev = id
		}
		p := pos{}
		if len(d.chunks) > 0 {
			if hasQ {
				p = d.skip(pos{q.ci, q.bi, q.off + 1}, nw[0].key)
			} else {
				p = d.skip(pos{}, nw[0].key)
			}
		}
		d.insertAt(p, nw)
		last, top = op.s+int64(len(op.text))-1, op.l+int64(len(op.text))-1
	} else {
		c := &d.chunks[q.ci]
		b := c.blks[q.bi]
		if !b.els[q.off].dead {
			els := append([]elem(nil), b.els...)
			els[q.off].dead = true
			c.blks[q.bi] = blk{b.ser, els, b.vis - 1}
			c.vis--
			d.nvis--
		}
		last, top = op.s, op.l
	}
	d.vc[op.r] = last
	if top > d.clock {
		d.clock = top
	}
}

// readiness: 0 dup, 1 bad, 2 wait, 3 ready (with the dependency position when hasQ).
func (d *rga) readiness(op rgaOp) (int, pos, bool) {
	k := int64(1)
	if op.t == 1 {
		k = int64(len(op.text))
	}
	have := d.vc[op.r]
	if op.s+k-1 <= have {
		return 0, pos{}, false
	}
	if op.s <= have {
		return 1, pos{}, false
	}
	if op.s > have+1 {
		return 2, pos{}, false
	}
	if op.dep == 0 {
		return 3, pos{}, false
	}
	q, ok := d.find(op.dep)
	if !ok {
		return 2, pos{}, false
	}
	if op.l > d.chunks[q.ci].blks[q.bi].els[q.off].key>>24 {
		return 3, q, true
	}
	return 1, pos{}, false
}
func (d *rga) trim(op rgaOp) rgaOp {
	if op.t != 1 {
		return op
	}
	have := d.vc[op.r]
	if op.s <= have && have < op.s+int64(len(op.text))-1 {
		n := have - op.s + 1
		return rgaOp{1, op.r, op.s + n, op.l + n, pid(op.r, op.s+n-1), op.text[n:]}
	}
	return op
}
func (d *rga) enqueue(op rgaOp) {
	var units []rgaOp
	if op.t == 2 {
		units = []rgaOp{op}
	} else {
		for j, ch := range op.text {
			o := op.dep
			if j > 0 {
				o = pid(op.r, op.s+int64(j)-1)
			}
			units = append(units, rgaOp{1, op.r, op.s + int64(j), op.l + int64(j), o, []string{ch}})
		}
	}
	for _, u := range units {
		key := pid(u.r, u.s)
		if _, ok := d.pending[key]; !ok {
			d.pending[key] = u
			d.prep[u.r]++
		}
	}
}
func (d *rga) drain() {
	for moved := true; moved; {
		moved = false
		reps := make([]int64, 0, len(d.prep))
		for r := range d.prep {
			reps = append(reps, r)
		}
		for _, r := range reps {
			for {
				key := pid(r, d.vc[r]+1)
				op, ok := d.pending[key]
				if !ok {
					break
				}
				rd, q, hasQ := d.readiness(op)
				if rd == 2 {
					break
				}
				delete(d.pending, key)
				if d.prep[r]--; d.prep[r] == 0 {
					delete(d.prep, r)
				}
				if rd == 3 {
					d.integrate(op, q, hasQ)
					moved = true
				}
				if _, ok := d.prep[r]; !ok {
					break
				}
			}
		}
	}
}
func (d *rga) apply(op0 rgaOp) {
	op := d.trim(op0)
	switch rd, q, hasQ := d.readiness(op); rd {
	case 3:
		d.integrate(op, q, hasQ)
		d.drain()
	case 2:
		d.enqueue(op)
	}
}
func (d *rga) visPos(i int) pos {
	for ci, c := range d.chunks {
		if i >= c.vis {
			i -= c.vis
			continue
		}
		for bi, b := range c.blks {
			if i >= b.vis {
				i -= b.vis
				continue
			}
			for o, e := range b.els {
				if !e.dead {
					if i == 0 {
						return pos{ci, bi, o}
					}
					i--
				}
			}
		}
	}
	panic("visPos")
}
func (d *rga) localInsert(p int, text []string) rgaOp {
	o := int64(0)
	if p > 0 {
		q := d.visPos(p - 1)
		o = d.chunks[q.ci].blks[q.bi].els[q.off].id
	}
	op := rgaOp{1, d.r, d.vc[d.r] + 1, d.clock + 1, o, text}
	d.apply(op)
	return op
}
func (d *rga) localDelete(p, n int) []rgaOp {
	var ids []int64
	q := d.visPos(p)
	for len(ids) < n {
		els := d.chunks[q.ci].blks[q.bi].els
		if q.off >= len(els) {
			ci, bi, _ := d.nextBlk(q.ci, q.bi)
			q = pos{ci, bi, 0}
			continue
		}
		if !els[q.off].dead {
			ids = append(ids, els[q.off].id)
		}
		q.off++
	}
	var ops []rgaOp
	for _, x := range ids {
		op := rgaOp{2, d.r, d.vc[d.r] + 1, d.clock + 1, x, nil}
		d.apply(op)
		ops = append(ops, op)
	}
	return ops
}
func (d *rga) text() string {
	var sb bytes.Buffer
	for _, c := range d.chunks {
		for _, b := range c.blks {
			for _, e := range b.els {
				if !e.dead {
					sb.WriteString(e.ch)
				}
			}
		}
	}
	return sb.String()
}
func (d *rga) elems() int {
	n := 0
	for _, c := range d.chunks {
		for _, b := range c.blks {
			n += len(b.els)
		}
	}
	return n
}
func splitCps(s string) []string {
	var out []string
	for _, r := range s {
		out = append(out, string(r))
	}
	return out
}
func rgaMain() {
	t0 := time.Now()
	reps := []*rga{newRga(1), newRga(2), newRga(3)}
	x := uint32(2463534242)
	cur, prev := make([][]rgaOp, 3), make([][]rgaOp, 3)
	edits := 0
	deliver := func(i int) {
		v := append(append([]rgaOp(nil), prev[(i+1)%3]...), prev[(i+2)%3]...)
		for k := len(v) - 1; k > 0; k-- {
			x = xs(x)
			j := int(x % uint32(k+1))
			v[k], v[j] = v[j], v[k]
		}
		for _, op := range v {
			reps[i].apply(op)
		}
	}
	rs := make([][]string, len(rsnips))
	for i, s := range rsnips {
		rs[i] = splitCps(s)
	}
	for edits < 50000 {
		for i := 0; i < 3; i++ {
			for e := 0; e < 25; e++ {
				d := reps[i]
				x1 := xs(x)
				x2 := xs(x1)
				x3 := xs(x2)
				x = x3
				n := d.nvis
				if n == 0 || x1%100 < 60 {
					cur[i] = append(cur[i], d.localInsert(int(x2%uint32(n+1)), rs[x3%6]))
				} else {
					p := int(x2 % uint32(n))
					k := 1 + int(x3%2)
					if p+2 > n {
						k = 1
					}
					cur[i] = append(cur[i], d.localDelete(p, k)...)
				}
				edits++
			}
		}
		for i := 0; i < 3; i++ {
			deliver(i)
		}
		prev, cur = cur, make([][]rgaOp, 3)
	}
	for i := 0; i < 3; i++ {
		deliver(i)
	}
	ms := float64(time.Since(t0).Nanoseconds()) / 1e6
	ta := reps[0].text()
	conv := 0
	if ta == reps[1].text() && ta == reps[2].text() {
		conv = 1
	}
	elems := reps[0].elems()
	fmt.Printf("ms=%.3f sha256=%x converged=%d chars=%d elems=%d edits=%d\n", ms, sha256.Sum256([]byte(ta)), conv, reps[0].nvis, elems, edits)
}

func main() {
	if len(os.Args) > 1 && os.Args[1] == "rga" {
		rgaMain()
	} else {
		ropeMain()
	}
}
