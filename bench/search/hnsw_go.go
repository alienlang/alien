// bench/search/hnsw_go.go -- Go HNSW (Cosine, M=16, efC=128, efS=64, Algorithm 4 heuristic).
package main

import (
	"encoding/binary"
	"fmt"
	"math"
	"os"
	"sort"
	"time"
)

func splitmix64(st *uint64) uint64 {
	*st += 0x9e3779b97f4a7c15
	z := *st
	z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9
	z = (z ^ (z >> 27)) * 0x94d049bb133111eb
	return z ^ (z >> 31)
}

// Fair 4-accumulator f64 dot product (matches Alien's 4-lane AVX2 f32-vec-dot).
func dotF32(a, b []float32) float64 {
	var s0, s1, s2, s3 float64
	n := len(a)
	i := 0
	for ; i+3 < n; i += 4 {
		s0 += float64(a[i]) * float64(b[i])
		s1 += float64(a[i+1]) * float64(b[i+1])
		s2 += float64(a[i+2]) * float64(b[i+2])
		s3 += float64(a[i+3]) * float64(b[i+3])
	}
	s := (s0 + s1) + (s2 + s3)
	for ; i < n; i++ {
		s += float64(a[i]) * float64(b[i])
	}
	return s
}

type cand struct {
	id   int
	dist float64
}

func betterC(da float64, ia int, db float64, ib int) bool {
	return da < db || (da == db && ia < ib)
}
func worseC(da float64, ia int, db float64, ib int) bool {
	return da > db || (da == db && ia > ib)
}

func pushMin(h *[]cand, id int, d float64) {
	*h = append(*h, cand{id, d})
	p := len(*h) - 1
	for p > 0 {
		par := (p - 1) >> 1
		if betterC((*h)[p].dist, (*h)[p].id, (*h)[par].dist, (*h)[par].id) {
			(*h)[p], (*h)[par] = (*h)[par], (*h)[p]
			p = par
		} else {
			break
		}
	}
}
func popMin(h *[]cand) cand {
	top := (*h)[0]
	last := (*h)[len(*h)-1]
	*h = (*h)[:len(*h)-1]
	if len(*h) > 0 {
		(*h)[0] = last
		p := 0
		for {
			l := (p << 1) + 1
			if l >= len(*h) {
				break
			}
			r := l + 1
			ch := l
			if r < len(*h) && betterC((*h)[r].dist, (*h)[r].id, (*h)[l].dist, (*h)[l].id) {
				ch = r
			}
			if betterC((*h)[ch].dist, (*h)[ch].id, (*h)[p].dist, (*h)[p].id) {
				(*h)[p], (*h)[ch] = (*h)[ch], (*h)[p]
				p = ch
			} else {
				break
			}
		}
	}
	return top
}
func pushMax(h *[]cand, id int, d float64, ef int) {
	if len(*h) < ef {
		*h = append(*h, cand{id, d})
		p := len(*h) - 1
		for p > 0 {
			par := (p - 1) >> 1
			if worseC((*h)[p].dist, (*h)[p].id, (*h)[par].dist, (*h)[par].id) {
				(*h)[p], (*h)[par] = (*h)[par], (*h)[p]
				p = par
			} else {
				break
			}
		}
	} else if betterC(d, id, (*h)[0].dist, (*h)[0].id) {
		(*h)[0] = cand{id, d}
		p := 0
		for {
			l := (p << 1) + 1
			if l >= len(*h) {
				break
			}
			r := l + 1
			ch := l
			if r < len(*h) && worseC((*h)[r].dist, (*h)[r].id, (*h)[l].dist, (*h)[l].id) {
				ch = r
			}
			if worseC((*h)[ch].dist, (*h)[ch].id, (*h)[p].dist, (*h)[p].id) {
				(*h)[p], (*h)[ch] = (*h)[ch], (*h)[p]
				p = ch
			} else {
				break
			}
		}
	}
}
func popMax(h *[]cand) cand {
	top := (*h)[0]
	last := (*h)[len(*h)-1]
	*h = (*h)[:len(*h)-1]
	if len(*h) > 0 {
		(*h)[0] = last
		p := 0
		for {
			l := (p << 1) + 1
			if l >= len(*h) {
				break
			}
			r := l + 1
			ch := l
			if r < len(*h) && worseC((*h)[r].dist, (*h)[r].id, (*h)[l].dist, (*h)[l].id) {
				ch = r
			}
			if worseC((*h)[ch].dist, (*h)[ch].id, (*h)[p].dist, (*h)[p].id) {
				(*h)[p], (*h)[ch] = (*h)[ch], (*h)[p]
				p = ch
			} else {
				break
			}
		}
	}
	return top
}

type Hnsw struct {
	n, dim, m, m0, maxLayer, ep int
	vecs                        []float32
	invs                        []float64
	nodeLevel, upOff, l0, up    []int32
}

func (h *Hnsw) vecAt(id int) []float32 {
	s := id * h.dim
	return h.vecs[s : s+h.dim]
}
func (h *Hnsw) distQ(q []float32, qinv float64, id int) float64 {
	vinv := h.invs[id]
	if qinv == 0.0 || vinv == 0.0 {
		return 1.0
	}
	return 1.0 - dotF32(q, h.vecAt(id))*(qinv*vinv)
}
func (h *Hnsw) distNodes(a, b int) float64 {
	return h.distQ(h.vecAt(a), h.invs[a], b)
}
func (h *Hnsw) adjSlice(u, lvl int) []int32 {
	if lvl == 0 {
		b := u * (h.m0 + 1)
		deg := int(h.l0[b])
		return h.l0[b+1 : b+1+deg]
	}
	b := (int(h.upOff[u]) + lvl - 1) * (h.m + 1)
	deg := int(h.up[b])
	return h.up[b+1 : b+1+deg]
}
func (h *Hnsw) selectHeur(cands []cand, maxM int, out *[]int) {
	*out = (*out)[:0]
	var disc [64]int
	dn := 0
	for _, c := range cands {
		if len(*out) >= maxM {
			break
		}
		good := true
		for _, r := range *out {
			if !(h.distNodes(c.id, r) > c.dist) {
				good = false
				break
			}
		}
		if good {
			*out = append(*out, c.id)
		} else if dn < maxM {
			disc[dn] = c.id
			dn++
		}
	}
	for i := 0; i < dn && len(*out) < maxM; i++ {
		*out = append(*out, disc[i])
	}
}
func (h *Hnsw) searchLayer(q []float32, qinv float64, ep int, epd float64, lvl, ef int,
	vis []int32, gen *int32, ch, rh *[]cand) {
	*gen++
	g := *gen
	vis[ep] = g
	*ch = (*ch)[:0]
	*rh = (*rh)[:0]
	pushMin(ch, ep, epd)
	pushMax(rh, ep, epd, ef)
	for len(*ch) > 0 {
		c := popMin(ch)
		if len(*rh) >= ef && c.dist > (*rh)[0].dist {
			break
		}
		for _, nb32 := range h.adjSlice(c.id, lvl) {
			nb := int(nb32)
			if vis[nb] == g {
				continue
			}
			vis[nb] = g
			nd := h.distQ(q, qinv, nb)
			if len(*rh) < ef || betterC(nd, nb, (*rh)[0].dist, (*rh)[0].id) {
				pushMin(ch, nb, nd)
				pushMax(rh, nb, nd, ef)
			}
		}
	}
}

func buildHnsw(vecs []float32, n, dim, m, efc int, seed uint64) *Hnsw {
	m0 := 2 * m
	invs := make([]float64, n)
	nl := make([]int32, n)
	uoff := make([]int32, n)
	ml := 1.0 / math.Log(float64(m))
	rng := seed
	us := 0
	for i := 0; i < n; i++ {
		v := vecs[i*dim : (i+1)*dim]
		n2 := dotF32(v, v)
		if n2 > 0 {
			invs[i] = 1.0 / math.Sqrt(n2)
		}
		r := splitmix64(&rng)
		u := float64((r>>11)+1) / 9007199254740992.0
		lv := int(-math.Log(u) * ml)
		if lv < 0 {
			lv = 0
		}
		if lv > 32 {
			lv = 32
		}
		nl[i] = int32(lv)
		if lv > 0 {
			uoff[i] = int32(us)
			us += lv
		} else {
			uoff[i] = -1
		}
	}
	if us == 0 {
		us = 1
	}
	h := &Hnsw{n, dim, m, m0, int(nl[0]), 0, vecs, invs, nl, uoff,
		make([]int32, n*(m0+1)), make([]int32, us*(m+1))}
	vis := make([]int32, n)
	var gen int32
	ch := make([]cand, 0, efc*8)
	rh := make([]cand, 0, efc)
	sorted := make([]cand, efc)
	sel := make([]int, 0, m0)
	rsel := make([]int, 0, m0)
	rc := make([]cand, 0, m0+2)

	for cur := 1; cur < n; cur++ {
		qv := h.vecAt(cur)
		qinv := h.invs[cur]
		curLv := int(h.nodeLevel[cur])
		ep := h.ep
		epd := h.distQ(qv, qinv, ep)
		for lvl := h.maxLayer; lvl > curLv; lvl-- {
			for {
				changed := false
				for _, nb32 := range h.adjSlice(ep, lvl) {
					nb := int(nb32)
					nd := h.distQ(qv, qinv, nb)
					if betterC(nd, nb, epd, ep) {
						ep, epd, changed = nb, nd, true
					}
				}
				if !changed {
					break
				}
			}
		}
		topL := curLv
		if h.maxLayer < topL {
			topL = h.maxLayer
		}
		for lvl := topL; lvl >= 0; lvl-- {
			h.searchLayer(qv, qinv, ep, epd, lvl, efc, vis, &gen, &ch, &rh)
			nc := len(rh)
			for i := nc - 1; i >= 0; i-- {
				sorted[i] = popMax(&rh)
			}
			ep, epd = sorted[0].id, sorted[0].dist
			maxM := h.m
			if lvl == 0 {
				maxM = h.m0
			}
			h.selectHeur(sorted[:nc], h.m, &sel)
			if lvl == 0 {
				cb := cur * (h.m0 + 1)
				h.l0[cb] = int32(len(sel))
				for i, nb := range sel {
					h.l0[cb+1+i] = int32(nb)
				}
			} else {
				cb := (int(h.upOff[cur]) + lvl - 1) * (h.m + 1)
				h.up[cb] = int32(len(sel))
				for i, nb := range sel {
					h.up[cb+1+i] = int32(nb)
				}
			}
			for _, nb := range sel {
				var adj []int32
				var base int
				if lvl == 0 {
					adj = h.l0
					base = nb * (h.m0 + 1)
				} else {
					adj = h.up
					base = (int(h.upOff[nb]) + lvl - 1) * (h.m + 1)
				}
				deg := int(adj[base])
				if deg < maxM {
					adj[base+deg+1] = int32(cur)
					adj[base] = int32(deg + 1)
				} else {
					rc = rc[:0]
					for j := 0; j < deg; j++ {
						x := int(adj[base+1+j])
						rc = append(rc, cand{x, h.distNodes(nb, x)})
					}
					rc = append(rc, cand{cur, h.distNodes(nb, cur)})
					sort.Slice(rc, func(i, j int) bool { return betterC(rc[i].dist, rc[i].id, rc[j].dist, rc[j].id) })
					h.selectHeur(rc, maxM, &rsel)
					adj[base] = int32(len(rsel))
					for j, x := range rsel {
						adj[base+1+j] = int32(x)
					}
				}
			}
		}
		if curLv > h.maxLayer {
			h.ep, h.maxLayer = cur, curLv
		}
	}
	return h
}

func readVecs(path string) ([]float32, int, int) {
	raw, _ := os.ReadFile(path)
	n := int(binary.LittleEndian.Uint32(raw[0:4]))
	dim := int(binary.LittleEndian.Uint32(raw[4:8]))
	v := make([]float32, n*dim)
	for i := 0; i < n*dim; i++ {
		v[i] = math.Float32frombits(binary.LittleEndian.Uint32(raw[8+i*4 : 12+i*4]))
	}
	return v, n, dim
}
func readTruth(path string) ([]uint32, int, int) {
	raw, _ := os.ReadFile(path)
	nq := int(binary.LittleEndian.Uint32(raw[0:4]))
	k := int(binary.LittleEndian.Uint32(raw[4:8]))
	t := make([]uint32, nq*k)
	for i := 0; i < nq*k; i++ {
		t[i] = binary.LittleEndian.Uint32(raw[8+i*4 : 12+i*4])
	}
	return t, nq, k
}
func mix60(h, x uint64) uint64 {
	return ((h ^ (x & 0xffffffff)) * 1099511628211) & 0x0fffffffffffffff
}

func main() {
	dir := "/tmp/alien_search_bench"
	if len(os.Args) > 1 {
		dir = os.Args[1]
	}
	base, n, dim := readVecs(dir + "/hnsw_base.bin")
	qs, nq, _ := readVecs(dir + "/hnsw_queries.bin")
	truth, _, k := readTruth(dir + "/hnsw_truth.bin")

	t0 := time.Now()
	h := buildHnsw(base, n, dim, 16, 128, 42)
	t1 := time.Now()

	ef := 64
	vis := make([]int32, n)
	var gen int32
	ch := make([]cand, 0, ef*8)
	rh := make([]cand, 0, ef)
	tmp := make([]cand, ef)
	allOut := make([]int, nq*k)

	for qi := 0; qi < nq; qi++ {
		qv := qs[qi*dim : (qi+1)*dim]
		n2 := dotF32(qv, qv)
		qinv := 0.0
		if n2 > 0 {
			qinv = 1.0 / math.Sqrt(n2)
		}
		ep := h.ep
		epd := h.distQ(qv, qinv, ep)
		for lvl := h.maxLayer; lvl >= 1; lvl-- {
			for {
				changed := false
				for _, nb32 := range h.adjSlice(ep, lvl) {
					nb := int(nb32)
					nd := h.distQ(qv, qinv, nb)
					if betterC(nd, nb, epd, ep) {
						ep, epd, changed = nb, nd, true
					}
				}
				if !changed {
					break
				}
			}
		}
		h.searchLayer(qv, qinv, ep, epd, 0, ef, vis, &gen, &ch, &rh)
		rlen := len(rh)
		for i := rlen - 1; i >= 0; i-- {
			tmp[i] = popMax(&rh)
		}
		for j := 0; j < k; j++ {
			allOut[qi*k+j] = tmp[j].id
		}
	}
	t2 := time.Now()

	recSum := 0.0
	chk := uint64(146959810393466560)
	for qi := 0; qi < nq; qi++ {
		hit := 0
		tr := truth[qi*k : (qi+1)*k]
		for j := 0; j < k; j++ {
			id := allOut[qi*k+j]
			chk = mix60(chk, uint64(id))
			for _, u := range tr {
				if uint32(id) == u {
					hit++
					break
				}
			}
		}
		recSum += float64(hit) / float64(k)
	}
	bms := float64(t1.Sub(t0).Nanoseconds()) / 1e6
	qms := float64(t2.Sub(t1).Nanoseconds()) / 1e6
	qps := 0.0
	if qms > 0 {
		qps = float64(nq) * 1000.0 / qms
	}
	fmt.Printf("RESULT arm=go_hnsw build_ms=%.2f query_ms=%.2f qps=%.1f recall10=%.4f checksum=%d\n",
		bms, qms, qps, recSum/float64(nq), chk)
}
