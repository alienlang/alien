// Independent Go baseline for deterministic classical ML workloads.
package main

import (
	"bufio"
	"fmt"
	"math"
	"os"
	"sort"
	"time"
)

func rng(s int64) int64 { return s * 48271 % 2147483647 }
func matrix(n, d int, s int64, planted bool) []float64 {
	x := make([]float64, n*d)
	for i := 0; i < n; i++ {
		for j := 0; j < d; j++ {
			s = rng(s)
			if planted {
				k := i % 16
				c := ((37*(k+1)*(j+3))^(11*(k+3)*(k+7)))%19 - 9
				x[i*d+j] = 2*float64(c) + float64((s&1023)-512)/512
			} else {
				x[i*d+j] = float64((s&65535)-32768) / 32768
			}
		}
	}
	return x
}
func ds(a, b []float64) float64 {
	var sum float64
	for i, x := range a {
		z := x - b[i]
		sum += z * z
	}
	return sum
}
func emit(w *bufio.Writer, x float64) { fmt.Fprintf(w, " %.17g", x) }
func timing(w *bufio.Writer, a, b time.Duration) {
	fmt.Fprintf(w, " %d %d", a.Nanoseconds(), b.Nanoseconds())
}

// Outputs from both timed and verification modes escape to keep all measured work live.
var sink any

func kmeans(w *bufio.Writer, verify bool) {
	const n, d, k = 50000, 32, 16
	x := matrix(n, d, 57621, true)
	start := time.Now()
	c := [k][d]float64{}
	near := make([]float64, n)
	ids := make([]int, n)
	s := rng(43)
	row := int(s % n)
	for i := 0; i < k; i++ {
		copy(c[i][:], x[row*d:(row+1)*d])
		if i+1 == k {
			break
		}
		var total float64
		for j := 0; j < n; j++ {
			z := ds(x[j*d:(j+1)*d], c[i][:])
			if i == 0 || z < near[j] {
				near[j] = z
			}
			total += near[j]
		}
		s = rng(s)
		u := total * (float64(s) / 2147483647)
		row = (i + 1) % n
		if total > 0 {
			for j, z := range near {
				if z > 0 {
					row = j
					if u < z {
						break
					}
					u -= z
				}
			}
		}
	}
	var loss float64
	for it := 0; it <= 20; it++ {
		sep := [k][k]float64{}
		sums := [k][d]float64{}
		counts := [k]int{}
		for i := range sep {
			for j := range sep[i] {
				sep[i][j] = ds(c[i][:], c[j][:])
			}
		}
		loss = 0
		for i := 0; i < n; i++ {
			p := x[i*d : (i+1)*d]
			id := ids[i]
			best := ds(p, c[id][:])
			for j := 0; j < k; j++ {
				if id != j && 4.00000000001*best >= sep[id][j] {
					z := ds(p, c[j][:])
					if z < best || (z == best && j < id) {
						id = j
						best = z
					}
				}
			}
			ids[i] = id
			loss += best
			if it < 20 {
				counts[id]++
				for j, z := range p {
					sums[id][j] += z
				}
			}
		}
		if it < 20 {
			for i, n := range counts {
				if n > 0 {
					for j, z := range sums[i] {
						c[i][j] = z / float64(n)
					}
				}
			}
		}
	}
	sink = ids
	delta := time.Since(start)
	if verify {
		for _, i := range ids {
			emit(w, float64(i))
		}
		for _, row := range c {
			for _, z := range row {
				emit(w, z)
			}
		}
		emit(w, loss)
	} else {
		timing(w, delta, 0)
	}
}

const kdD, kdK = 8, 10

type hit struct {
	id   int
	dist float64
}

func less(x []float64, j, a, b int) bool {
	v, w := x[a*kdD+j], x[b*kdD+j]
	return v < w || v == w && a < b
}
func selectIndex(x []float64, ids []int, j, k int) {
	l, r := 0, len(ids)
	for r-l > 1 {
		m := l + (r-l)/2
		p := ids[m]
		w := l
		ids[m], ids[r-1] = ids[r-1], ids[m]
		for i := l; i < r-1; i++ {
			if less(x, j, ids[i], p) {
				ids[i], ids[w] = ids[w], ids[i]
				w++
			}
		}
		ids[w], ids[r-1] = ids[r-1], ids[w]
		if w == k {
			return
		}
		if w > k {
			r = w
		} else {
			l = w + 1
		}
	}
}
func kdBuild(x []float64, ids []int, j int) {
	if len(ids) <= 1 {
		return
	}
	m := len(ids) / 2
	selectIndex(x, ids, j, m)
	k := (j + 1) % kdD
	kdBuild(x, ids[:m], k)
	kdBuild(x, ids[m+1:], k)
}
func query(x []float64, ids []int, q []float64, j int, h *[kdK]hit) {
	if len(ids) == 0 {
		return
	}
	m := len(ids) / 2
	id := ids[m]
	p := x[id*kdD : (id+1)*kdD]
	z, gap := ds(p, q), q[j]-p[j]
	k := (j + 1) % kdD
	i := kdK
	for i > 0 && (z < h[i-1].dist || z == h[i-1].dist && id < h[i-1].id) {
		if i < kdK {
			h[i] = h[i-1]
		}
		i--
	}
	if i < kdK {
		h[i] = hit{id, z}
	}
	a, b := ids[:m], ids[m+1:]
	if gap >= 0 {
		a, b = b, a
	}
	query(x, a, q, k, h)
	if gap*gap <= h[kdK-1].dist {
		query(x, b, q, k, h)
	}
}
func kd(w *bufio.Writer, verify bool) {
	const n, q = 50000, 2000
	x, y := matrix(n, kdD, 57621, false), matrix(q, kdD, 8675309, false)
	t := time.Now()
	ids := make([]int, n)
	for i := range ids {
		ids[i] = i
	}
	kdBuild(x, ids, 0)
	m := time.Now()
	h := make([][kdK]hit, q)
	for i := range h {
		for j := range h[i] {
			h[i][j] = hit{-1, math.Inf(1)}
		}
		query(x, ids, y[i*kdD:(i+1)*kdD], 0, &h[i])
	}
	sink = h
	e := time.Now()
	if verify {
		for _, row := range h {
			for _, z := range row {
				emit(w, float64(z.id))
			}
			for _, z := range row {
				emit(w, z.dist)
			}
		}
	} else {
		timing(w, m.Sub(t), e.Sub(m))
	}
}

const bN, bD, bT = 20000, 16, 50

type node struct {
	f, l, r int
	v       float64
}
type tree struct {
	nodes []node
	rate  float64
}
type bucket struct {
	g float64
	n int
}

func bins(x []float64) ([bD][255]float64, []uint8) {
	var cut [bD][255]float64
	b := make([]uint8, bN*bD)
	col := make([]float64, bN)
	for j := 0; j < bD; j++ {
		for i := range col {
			col[i] = x[i*bD+j]
		}
		sort.Float64s(col)
		for k := 1; k < 256; k++ {
			cut[j][k-1] = col[(k*bN-1)/256]
		}
		for i := range col {
			v := x[i*bD+j]
			lo, hi := 0, 255
			for lo < hi {
				m := (lo + hi) / 2
				if v > cut[j][m] {
					lo = m + 1
				} else {
					hi = m
				}
			}
			b[i*bD+j] = uint8(lo)
		}
	}
	return cut, b
}
func score(g float64, h int) float64 { return g * (g / (float64(h) + 1)) }
func grow(t *tree, cut *[bD][255]float64, b []uint8, g []float64, ids []int, depth int) int {
	i, n := len(t.nodes), len(ids)
	var total float64
	for _, r := range ids {
		total += g[r]
	}
	t.nodes = append(t.nodes, node{-1, 0, 0, -total / (float64(n) + 1)})
	if depth == 0 || n < 16 {
		return i
	}
	base, best := score(total, n)+1e-7, 0.0
	f, bin, left := -1, 0, 0
	var h [bD][256]bucket
	for _, r := range ids {
		for j, k := range b[r*bD : (r+1)*bD] {
			a := &h[j][k]
			a.g += g[r]
			a.n++
		}
	}
	for j := range h {
		var sum float64
		c := 0
		for k, a := range h[j][:255] {
			sum += a.g
			c += a.n
			if c >= 8 && n-c >= 8 {
				z := (score(sum, c) + score(total-sum, n-c)) - base
				if z > best {
					best, f, bin, left = z, j, k, c
				}
			}
		}
	}
	if f >= 0 {
		part := make([]int, n)
		l, r := 0, left
		for _, id := range ids {
			if int(b[id*bD+f]) <= bin {
				part[l] = id
				l++
			} else {
				part[r] = id
				r++
			}
		}
		l = grow(t, cut, b, g, part[:left], depth-1)
		r = grow(t, cut, b, g, part[left:], depth-1)
		t.nodes[i] = node{f, l, r, cut[f][bin]}
	}
	return i
}
func infer(t *tree, x []float64) float64 {
	p := t.nodes[0]
	for p.f >= 0 {
		if x[p.f] > p.v {
			p = t.nodes[p.r]
		} else {
			p = t.nodes[p.l]
		}
	}
	return p.v
}
func gbdt(w *bufio.Writer, verify bool) {
	x := matrix(bN, bD, 57621, false)
	y := make([]float64, bN)
	for i := range y {
		off := i * bD
		a, b := x[off], x[off+1]
		y[i] = (a*a + a*b) + b*b
		if x[off+2] > 0 {
			y[i] += 0.5
		}
	}
	start := time.Now()
	mu := y[0]
	for i, z := range y[1:] {
		mu += (z - mu) / float64(i+2)
	}
	cut, b := bins(x)
	p := make([]float64, bN)
	g := make([]float64, bN)
	d := make([]float64, bN)
	ids := make([]int, bN)
	trees := make([]tree, bT)
	var loss [bT + 1]float64
	for i := range p {
		ids[i] = i
		p[i] = mu
		z := mu - y[i]
		loss[0] += z * z
	}
	loss[0] /= bN
	for k := range trees {
		t := &trees[k]
		t.nodes = make([]node, 0, 127)
		for i := range g {
			g[i] = p[i] - y[i]
		}
		grow(t, &cut, b, g, ids, 6)
		for i := range d {
			d[i] = infer(t, x[i*bD:(i+1)*bD])
		}
		rate := 0.2
		for j := 0; j < 24; j++ {
			var sum float64
			for i, v := range p {
				u := (v + rate*d[i]) - y[i]
				sum += u * u
			}
			if sum/bN < loss[k] {
				loss[k+1] = sum / bN
				t.rate = rate
				break
			}
			rate *= 0.5
		}
		if t.rate == 0 {
			panic("tree did not reduce loss")
		}
		for i := range p {
			p[i] += t.rate * d[i]
		}
	}
	mid := time.Now()
	for i := range p {
		z := mu
		for k := range trees {
			t := &trees[k]
			z += t.rate * infer(t, x[i*bD:(i+1)*bD])
		}
		p[i] = z
	}
	sink = p
	end := time.Now()
	if verify {
		for _, v := range loss {
			emit(w, v)
		}
		for _, v := range p {
			emit(w, v)
		}
	} else {
		timing(w, mid.Sub(start), end.Sub(mid))
	}
}

const lD, lM, lN = 100, 12, 500

type step struct {
	x, g    [lD]float64
	f, a, d float64
}
type pair struct {
	s, y [lD]float64
	sy   float64
}

func eval(s *step) {
	var last, sum float64
	for i := 0; i < lD-1; i++ {
		a := s.x[i]
		u := a - 1
		r := s.x[i+1] - a*a
		sum += u*u + 100*(r*r)
		s.g[i] = last + (2*u - (400*a)*r)
		last = 200 * r
	}
	s.g[lD-1], s.f = last, sum
}
func dot(a, b *[lD]float64) float64 {
	var u, v, w, z float64
	for i := 0; i < lD; i += 4 {
		u += a[i] * b[i]
		v += a[i+1] * b[i+1]
		w += a[i+2] * b[i+2]
		z += a[i+3] * b[i+3]
	}
	return (u + v) + (w + z)
}
func trial(base *step, d *[lD]float64, a float64) step {
	s := step{a: a}
	for i, x := range base.x {
		s.x[i] = x + a*d[i]
	}
	eval(&s)
	s.d = dot(&s.g, d)
	return s
}
func finite(v float64) bool  { return !math.IsNaN(v) && !math.IsInf(v, 0) }
func armijo(s, z *step) bool { return finite(s.f) && finite(s.d) && s.f <= z.f+0.0001*(s.a*z.d) }
func zoom(z *step, d *[lD]float64, lo, hi step) (step, bool) {
	for i := 0; i < 64; i++ {
		a := lo.a + 0.5*(hi.a-lo.a)
		if a == lo.a || a == hi.a {
			break
		}
		s := trial(z, d, a)
		if !armijo(&s, z) || s.f >= lo.f {
			hi = s
		} else {
			if math.Abs(s.d) <= -0.9*z.d {
				return s, true
			}
			if (s.d < 0) == (hi.a < lo.a) {
				hi = lo
			}
			lo = s
		}
	}
	return step{}, false
}
func search(z step, d *[lD]float64) (step, bool) {
	z.a, z.d = 0, dot(&z.g, d)
	if z.d >= 0 || !finite(z.d) {
		return step{}, false
	}
	p, a := z, 1.0
	for i := 0; i < 48; i++ {
		s := trial(&z, d, a)
		if !armijo(&s, &z) || i > 0 && s.f >= p.f {
			return zoom(&z, d, p, s)
		}
		if math.Abs(s.d) <= -0.9*z.d {
			return s, true
		}
		if s.d >= 0 {
			return zoom(&z, d, s, p)
		}
		p = s
		a *= 2
	}
	return step{}, false
}
func solve(s step) step {
	var ps [lM]pair
	h, m, it := 0, 0, 0
	eval(&s)
	for it < 5000 {
		var q [lD]float64
		var al [lM]float64
		mx := 0.0
		for i, v := range s.g {
			q[i] = -v
			a := math.Abs(v)
			if a > mx {
				mx = a
			}
		}
		if mx <= 1e-7 {
			return s
		}
		for k := 0; k < m; k++ {
			p := &ps[(h+lM-1-k)%lM]
			al[k] = dot(&p.s, &q) / p.sy
			for i, y := range p.y {
				q[i] -= al[k] * y
			}
		}
		if m > 0 {
			p := &ps[(h+lM-1)%lM]
			scale := p.sy / dot(&p.y, &p.y)
			for i := range q {
				q[i] *= scale
			}
		}
		for k := m - 1; k >= 0; k-- {
			p := &ps[(h+lM-1-k)%lM]
			b := al[k] - dot(&p.y, &q)/p.sy
			for i, x := range p.s {
				q[i] += b * x
			}
		}
		next, ok := search(s, &q)
		if !ok {
			if m == 0 {
				panic("strong-Wolfe search failed")
			}
			m = 0
			continue
		}
		var p pair
		for i := range p.s {
			p.s[i] = next.x[i] - s.x[i]
			p.y[i] = next.g[i] - s.g[i]
		}
		p.sy = dot(&p.s, &p.y)
		if p.sy > 0 && dot(&p.y, &p.y) > 0 {
			ps[h] = p
			h = (h + 1) % lM
			if m < lM {
				m++
			}
		}
		s = next
		it++
	}
	panic("L-BFGS did not converge")
}
func lbfgs(w *bufio.Writer, verify bool) {
	xs := make([]step, lN)
	for i := range xs {
		x := matrix(1, lD, int64(5001+977*i), false)
		for j, v := range x {
			xs[i].x[j] = 0.75 + 0.0625*v
		}
	}
	start := time.Now()
	for i := range xs {
		xs[i] = solve(xs[i])
	}
	sink = xs
	d := time.Since(start)
	if verify {
		for _, s := range xs {
			emit(w, s.f)
			for _, x := range s.x {
				emit(w, x)
			}
		}
	} else {
		timing(w, d, 0)
	}
}
func main() {
	if len(os.Args) != 3 {
		os.Exit(2)
	}
	w := bufio.NewWriter(os.Stdout)
	verify := os.Args[2] == "verify"
	fmt.Fprint(w, "(")
	switch os.Args[1] {
	case "kmeans":
		kmeans(w, verify)
	case "kd":
		kd(w, verify)
	case "gbdt":
		gbdt(w, verify)
	case "lbfgs":
		lbfgs(w, verify)
	default:
		os.Exit(2)
	}
	fmt.Fprintln(w, ")")
	if err := w.Flush(); err != nil {
		panic(err)
	}
}
