// Packed CSR reference for the graph analytics comparison.
package main

import (
	"encoding/binary"
	"fmt"
	"math"
	"os"
	"sync"
	"time"
)

type graph struct {
	off, adj []int32
	w        []float64
}

func (g graph) n() int           { return len(g.off) - 1 }
func (g graph) degree(u int) int { return int(g.off[u+1] - g.off[u]) }
func (g graph) to(p int32) int   { return int(g.adj[p]) }
func (g graph) weight(p int32) float64 {
	if g.w == nil {
		return 1
	}
	return g.w[p]
}
func (g graph) strength(u int) float64 {
	if g.w == nil {
		return float64(g.degree(u))
	}
	s := 0.
	for p := g.off[u]; p < g.off[u+1]; p++ {
		s += g.w[p]
	}
	return s
}
func load(path string, both bool) graph {
	x, err := os.ReadFile(path)
	if err != nil {
		panic(err)
	}
	n, m := int(binary.LittleEndian.Uint32(x)), int(binary.LittleEndian.Uint32(x[4:]))
	if len(x) != 8+8*m {
		panic("fixture size mismatch")
	}
	off := make([]int32, n+1)
	for p := 8; p < len(x); p += 8 {
		u, v := int(binary.LittleEndian.Uint32(x[p:])), int(binary.LittleEndian.Uint32(x[p+4:]))
		off[u+1]++
		if both {
			off[v+1]++
		}
	}
	for u := 0; u < n; u++ {
		off[u+1] += off[u]
	}
	adj, pos := make([]int32, off[n]), append([]int32(nil), off...)
	for p := 8; p < len(x); p += 8 {
		u, v := int(binary.LittleEndian.Uint32(x[p:])), int(binary.LittleEndian.Uint32(x[p+4:]))
		adj[pos[u]] = int32(v)
		pos[u]++
		if both {
			adj[pos[v]] = int32(u)
			pos[v]++
		}
	}
	return graph{off, adj, nil}
}

const initHash uint32 = 2166136261

func mix(h uint32, x int64) uint32 { return (h ^ uint32(x)) * 16777619 }
func qmix(h uint32, x, scale float64) uint32 {
	y := 0.5
	if x < 0 {
		y = -0.5
	}
	return mix(h, int64(float64(x*scale)+y))
}
func kahan(x, s, e float64) (float64, float64) { y := x - e; t := s + y; return t, (t - s) - y }
func mass(a []float64) float64 {
	s, e := 0., 0.
	for _, x := range a {
		s, e = kahan(x, s, e)
	}
	return s
}
func l1(a, b []float64) float64 {
	s, e := 0., 0.
	for i, x := range a {
		s, e = kahan(math.Abs(x-b[i]), s, e)
	}
	return s
}
func rankStep(g graph, a, b []float64, norm bool) {
	s, e := 0., 0.
	for u, x := range a {
		if g.degree(u) == 0 {
			s, e = kahan(x, s, e)
		}
	}
	base := (1. / float64(g.n())) * ((1. - 0.85) + float64(0.85*s))
	for u := range b {
		b[u] = base
	}
	for u, x := range a {
		d := g.degree(u)
		if d == 0 {
			continue
		}
		y := 0.85 * x / float64(d)
		for p := g.off[u]; p < g.off[u+1]; p++ {
			b[g.to(p)] += y
		}
	}
	if norm {
		t := mass(b)
		for i := range b {
			b[i] /= t
		}
	}
}
func rank(g graph) uint32 {
	n := g.n()
	a, b, z := make([]float64, n), make([]float64, n), make([]float64, n)
	for i := range a {
		a[i] = 1. / float64(n)
	}
	for i := 0; i < 1000; i++ {
		rankStep(g, a, b, true)
		if l1(a, b) < 1e-10 {
			rankStep(g, a, z, false)
			if l1(a, z) < 1e-10 && math.Abs(mass(a)-1.) < 1e-13 {
				h := initHash
				for _, x := range a {
					h = qmix(h, x, 1e11)
				}
				return h
			}
		}
		a, b = b, a
	}
	panic("PageRank did not converge")
}
func source(g graph, s int) []float64 {
	n := g.n()
	d, sig, dep := make([]float64, n), make([]float64, n), make([]float64, n)
	for i := range d {
		d[i] = 1e200
	}
	q := make([]int, 1, n)
	q[0] = s
	d[s] = 0
	sig[s] = 1
	for i := 0; i < len(q); i++ {
		u := q[i]
		vDist := d[u] + 1
		for p := g.off[u]; p < g.off[u+1]; p++ {
			v := g.to(p)
			if vDist < d[v] {
				d[v] = vDist
				sig[v] = sig[u]
				q = append(q, v)
			} else if vDist == d[v] {
				sig[v] += sig[u]
			}
		}
	}
	for i := len(q) - 1; i > 0; i-- {
		u := q[i]
		x, vDist := 0., d[u]+1
		for p := g.off[u]; p < g.off[u+1]; p++ {
			v := g.to(p)
			if vDist == d[v] {
				x += float64((sig[u] / sig[v]) * (1 + dep[v]))
			}
		}
		dep[u] = x
	}
	return dep
}
func fold(out, row []float64) {
	for i, x := range row {
		out[i] += x
	}
}

// The goroutines and channels span warmup and all timed samples.
type pool struct {
	jobs    []chan int
	rows    []chan []float64
	stopped sync.WaitGroup
}

func startPool(g graph, k int) *pool {
	p := &pool{jobs: make([]chan int, k), rows: make([]chan []float64, k)}
	for i := 0; i < k; i++ {
		p.jobs[i], p.rows[i] = make(chan int, 1), make(chan []float64, 1)
		p.stopped.Add(1)
		go func(j int) {
			defer p.stopped.Done()
			for s := range p.jobs[j] {
				p.rows[j] <- source(g, s)
			}
		}(i)
	}
	return p
}
func (p *pool) stop() {
	for _, j := range p.jobs {
		close(j)
	}
	p.stopped.Wait()
}
func brandes(g graph, p *pool) uint32 {
	n := g.n()
	out := make([]float64, n)
	if p == nil {
		for u := 0; u < n; u++ {
			fold(out, source(g, u))
		}
	} else {
		k := len(p.jobs)
		for s := 0; s < n; s += k {
			for j := 0; j < k && s+j < n; j++ {
				p.jobs[j] <- s + j
			}
			for j := 0; j < k && s+j < n; j++ {
				fold(out, <-p.rows[j])
			}
		}
	}
	h := initHash
	for _, x := range out {
		h = qmix(h, 0.5*x, 1e5)
	}
	return h
}
func triangles(g graph) uint32 {
	n := g.n()
	d, a := make([]int, n+1), make([]int, 0, len(g.adj)/2)
	for u := 0; u < n; u++ {
		du := g.degree(u)
		for p := g.off[u]; p < g.off[u+1]; p++ {
			v := g.to(p)
			dv := g.degree(v)
			if du < dv || (du == dv && u < v) {
				a = append(a, v)
			}
		}
		d[u+1] = len(a)
	}
	seen, cnt := make([]int, n), make([]int64, n)
	for i := range seen {
		seen[i] = -1
	}
	for u := 0; u < n; u++ {
		for _, v := range a[d[u]:d[u+1]] {
			seen[v] = u
		}
		for _, v := range a[d[u]:d[u+1]] {
			for _, w := range a[d[v]:d[v+1]] {
				if seen[w] == u {
					cnt[u]++
					cnt[v]++
					cnt[w]++
				}
			}
		}
	}
	total := int64(0)
	for _, x := range cnt {
		total += x
	}
	h := mix(initHash, total/3)
	for _, x := range cnt {
		h = mix(h, x)
	}
	return h
}
func cores(g graph, h uint32) uint32 {
	n := g.n()
	bin, d, pos, vert := make([]int, n+1), make([]int, n), make([]int, n), make([]int, n)
	for u := 0; u < n; u++ {
		d[u] = g.degree(u)
		bin[d[u]]++
	}
	x := 0
	for i := 0; i < n; i++ {
		bin[i], x = x, x+bin[i]
	}
	for u, du := range d {
		i := bin[du]
		bin[du]++
		pos[u], vert[i] = i, u
	}
	copy(bin[1:], bin[:n])
	bin[0] = 0
	for i := 0; i < n; i++ {
		u := vert[i]
		du := d[u]
		for p := g.off[u]; p < g.off[u+1]; p++ {
			v := g.to(p)
			dv := d[v]
			if dv <= du {
				continue
			}
			j, iv := bin[dv], pos[v]
			w := vert[j]
			if j != iv {
				vert[j], vert[iv] = v, w
				pos[v], pos[w] = j, iv
			}
			bin[dv]++
			d[v]--
		}
	}
	for _, v := range d {
		h = mix(h, int64(v))
	}
	return h
}
func modularity(g graph, p []int) float64 {
	n := g.n()
	vol := make([]float64, n)
	total, inner, model := 0., 0., 0.
	for u := 0; u < n; u++ {
		total += g.strength(u)
	}
	if total == 0 {
		return 0
	}
	for u, c := range p {
		vol[c] += g.strength(u) / total
		for e := g.off[u]; e < g.off[u+1]; e++ {
			if c == p[g.to(e)] {
				inner += g.weight(e)
			}
		}
	}
	for _, v := range vol {
		model += float64(v * v)
	}
	return inner/total - model
}
func moves(g graph, p []int) {
	n := g.n()
	d, vol, tmp := make([]float64, n), make([]float64, n), make([]float64, n)
	total := 0.
	for u := range d {
		d[u] = g.strength(u)
		total += d[u]
	}
	for u := range d {
		vol[u] = d[u] / total
	}
	for t := 0; t < 100; t++ {
		changed := false
		for u := 0; u < n; u++ {
			own := p[u]
			du := d[u] / total
			removed := vol[own] - du
			for e := g.off[u]; e < g.off[u+1]; e++ {
				v := g.to(e)
				if v != u {
					tmp[p[v]] += g.weight(e)
				}
			}
			best, score := own, tmp[own]/total-float64(du*removed)
			tmp[own] = 0
			for e := g.off[u]; e < g.off[u+1]; e++ {
				v := g.to(e)
				c := p[v]
				if v == u || c == own || tmp[c] == 0 {
					continue
				}
				x := tmp[c]/total - float64(du*vol[c])
				tmp[c] = 0
				if x > score+1e-15 {
					best, score = c, x
				}
			}
			if best != own {
				vol[own] = removed
				vol[best] += du
				p[u] = best
				changed = true
			}
		}
		if !changed {
			break
		}
	}
}
func quotient(g graph, p []int, k int) graph {
	q := graph{make([]int32, k+1), make([]int32, 0, len(g.adj)), make([]float64, 0, len(g.adj))}
	groups := make([][]int, k)
	idx := make([]int, k)
	for i := range idx {
		idx[i] = -1
	}
	for u, c := range p {
		groups[c] = append(groups[c], u)
	}
	for c, part := range groups {
		start := len(q.adj)
		for _, u := range part {
			for e := g.off[u]; e < g.off[u+1]; e++ {
				v := p[g.to(e)]
				i, w := idx[v], g.weight(e)
				if i >= start {
					q.w[i] += w
				} else {
					idx[v] = len(q.adj)
					q.adj = append(q.adj, int32(v))
					q.w = append(q.w, w)
				}
			}
		}
		q.off[c+1] = int32(len(q.adj))
	}
	return q
}
func communities(root graph) uint32 {
	h := cores(root, triangles(root))
	g := root
	n := root.n()
	labels := make([]int, n)
	for i := range labels {
		labels[i] = i
	}
	k, score := n, modularity(root, labels)
	for level := 0; level < 32 && len(g.adj) > 0; level++ {
		p, seen, cnt := make([]int, g.n()), make([]int, g.n()), 0
		for i := range p {
			p[i] = i
			seen[i] = -1
		}
		moves(g, p)
		for u, c := range p {
			if seen[c] < 0 {
				seen[c] = cnt
				cnt++
			}
			p[u] = seen[c]
		}
		next := make([]int, n)
		for u, c := range labels {
			next[u] = p[c]
		}
		q := modularity(root, next)
		if q < score {
			break
		}
		labels, k, score = next, cnt, q
		if k >= g.n() || k <= 1 || level == 31 {
			break
		}
		g = quotient(g, p, k)
	}
	for _, x := range labels {
		h = mix(h, int64(x))
	}
	return qmix(mix(h, int64(k)), score, 1e11)
}
func main() {
	if len(os.Args) != 3 {
		panic("usage: baseline workload fixture")
	}
	w := os.Args[1]
	g := load(os.Args[2], w != "rank")
	var workers *pool
	if w == "brandes8" {
		workers = startPool(g, 8)
		defer workers.stop()
	}
	run := func() uint32 {
		switch w {
		case "rank":
			return rank(g)
		case "brandes1":
			return brandes(g, nil)
		case "brandes8":
			return brandes(g, workers)
		case "communities":
			return communities(g)
		default:
			panic("unknown workload")
		}
	}
	h := run()
	var t [3]float64
	for i := range t {
		beg := time.Now()
		x := run()
		t[i] = float64(time.Since(beg).Nanoseconds()) * 1e-6
		if x != h {
			panic("unstable checksum")
		}
	}
	fmt.Printf("CHECK %d %.6f %.6f %.6f\n", h, t[0], t[1], t[2])
}
