// bench/ann/baseline.go -- Pure Go ANN benchmark baseline (HNSW, PQ-16 ADC, Exact 1c/8c).
package main

import (
	"encoding/binary"
	"fmt"
	"math"
	"os"
	"path/filepath"
	"sort"
	"sync"
	"time"
)

func rdU32(b []byte, o int) uint32 { return binary.LittleEndian.Uint32(b[o : o+4]) }

func rdF32s(b []byte, o, n int) []float32 {
	out := make([]float32, n)
	for i := 0; i < n; i++ {
		out[i] = math.Float32frombits(binary.LittleEndian.Uint32(b[o+i*4 : o+i*4+4]))
	}
	return out
}

func rdF64s(b []byte, o, n int) []float64 {
	out := make([]float64, n)
	for i := 0; i < n; i++ {
		out[i] = math.Float64frombits(binary.LittleEndian.Uint64(b[o+i*8 : o+i*8+8]))
	}
	return out
}

func mix32(h, x uint32) uint32 { return (h ^ x) * 16777619 }

func dotF32(a, b []float32) float32 {
	var s0, s1, s2, s3 float32
	n := len(a)
	if len(b) < n {
		n = len(b)
	}
	i := 0
	for ; i+3 < n; i += 4 {
		s0 += a[i] * b[i]
		s1 += a[i+1] * b[i+1]
		s2 += a[i+2] * b[i+2]
		s3 += a[i+3] * b[i+3]
	}
	s := (s0 + s1) + (s2 + s3)
	for ; i < n; i++ {
		s += a[i] * b[i]
	}
	return s
}

func l2ExactF64(a, b []float32) float64 {
	var s float64
	for i := 0; i < len(a); i++ {
		d := float64(a[i]) - float64(b[i])
		s += d * d
	}
	return s
}

type pair struct {
	key float64
	id  int
}

func better(a, b pair) bool { return a.key < b.key || (a.key == b.key && a.id < b.id) }

func maxPush(h []pair, n *int, capN int, v pair) {
	if *n < capN {
		i := *n
		*n++
		for i > 0 {
			p := (i - 1) >> 1
			if better(h[p], v) {
				h[i] = h[p]
				i = p
			} else {
				break
			}
		}
		h[i] = v
	} else if better(v, h[0]) {
		i := 0
		for {
			l := (i << 1) + 1
			if l >= capN {
				break
			}
			c := l
			if l+1 < capN && better(h[l], h[l+1]) {
				c = l + 1
			}
			if better(v, h[c]) {
				h[i] = h[c]
				i = c
			} else {
				break
			}
		}
		h[i] = v
	}
}

func minPush(h []pair, n *int, capN int, v pair) {
	if *n >= capN {
		return
	}
	i := *n
	*n++
	for i > 0 {
		p := (i - 1) >> 1
		if better(v, h[p]) {
			h[i] = h[p]
			i = p
		} else {
			break
		}
	}
	h[i] = v
}

func minPop(h []pair, n *int) pair {
	top := h[0]
	*n--
	sz := *n
	if sz > 0 {
		v := h[sz]
		i := 0
		for {
			l := (i << 1) + 1
			if l >= sz {
				break
			}
			c := l
			if l+1 < sz && better(h[l+1], h[l]) {
				c = l + 1
			}
			if better(h[c], v) {
				h[i] = h[c]
				i = c
			} else {
				break
			}
		}
		h[i] = v
	}
	return top
}

func sortPairs(s []pair) {
	sort.Slice(s, func(i, j int) bool { return better(s[i], s[j]) })
}

func rngNext(st *uint64) uint64 {
	*st = (*st + 704602925438635313) & 1152921504606846975
	z1 := ((*st ^ (*st >> 30)) * 692096980949156205) & 1152921504606846975
	z2 := ((z1 ^ (z1 >> 27)) * 965449036638838211) & 1152921504606846975
	return (z2 ^ (z2 >> 31)) & 1152921504606846975
}

type hnsw struct {
	n, dim, b0, bu, ep, maxl int
	vecs, norms              []float32
	levels, upOff, graph     []int32
}

func (h *hnsw) blkOff(u, layer int) int {
	if layer == 0 {
		return u * h.b0
	}
	return h.n*h.b0 + (int(h.upOff[u])+layer-1)*h.bu
}

func (h *hnsw) dist(q []float32, qn2 float32, id int) float64 {
	v := h.vecs[id*h.dim : (id+1)*h.dim]
	d := float64(qn2) + float64(h.norms[id]) - 2.0*float64(dotF32(q, v))
	if d < 0 {
		return 0
	}
	return d
}

func (h *hnsw) searchLayer(q []float32, qn2 float32, ep, ef, layer int, vis []int32, gen int32, cand, res []pair) int {
	clen, rlen := 0, 0
	ccap := len(cand)
	vis[ep] = gen
	st := pair{h.dist(q, qn2, ep), ep}
	minPush(cand, &clen, ccap, st)
	maxPush(res, &rlen, ef, st)
	for clen > 0 {
		cur := minPop(cand, &clen)
		if rlen >= ef && cur.key > res[0].key {
			break
		}
		bo := h.blkOff(cur.id, layer)
		cnt := int(h.graph[bo])
		for i := 0; i < cnt; i++ {
			nb := int(h.graph[bo+1+i])
			if vis[nb] == gen {
				continue
			}
			vis[nb] = gen
			d := h.dist(q, qn2, nb)
			if rlen < ef || d < res[0].key {
				np := pair{d, nb}
				minPush(cand, &clen, ccap, np)
				maxPush(res, &rlen, ef, np)
			}
		}
	}
	sortPairs(res[:rlen])
	return rlen
}

func (h *hnsw) selectHeur(cands []pair, maxM int, out []int32) int {
	nsel := 0
	for _, c := range cands {
		if nsel >= maxM {
			break
		}
		ve := h.vecs[c.id*h.dim : (c.id+1)*h.dim]
		ne := h.norms[c.id]
		ok := true
		for j := 0; j < nsel; j++ {
			if h.dist(ve, ne, int(out[j])) < c.key {
				ok = false
				break
			}
		}
		if ok {
			out[nsel] = int32(c.id)
			nsel++
		}
	}
	return nsel
}

func runHnsw(dir string) {
	braw, _ := os.ReadFile(filepath.Join(dir, "base10k.bin"))
	qraw, _ := os.ReadFile(filepath.Join(dir, "q1k.bin"))
	traw, _ := os.ReadFile(filepath.Join(dir, "truth1k.bin"))
	n, dim := int(rdU32(braw, 0)), int(rdU32(braw, 4))
	nq, k := int(rdU32(qraw, 0)), int(rdU32(traw, 4))
	vecs := rdF32s(braw, 8, n*dim)
	qs := rdF32s(qraw, 8, nq*dim)
	truth := make([]int, nq*k)
	for i := 0; i < nq*k; i++ {
		truth[i] = int(rdU32(traw, 8+i*4))
	}

	const M, M0, efC, efS = 16, 32, 128, 64
	t0 := time.Now()
	norms := make([]float32, n)
	for i := 0; i < n; i++ {
		v := vecs[i*dim : (i+1)*dim]
		norms[i] = dotF32(v, v)
	}
	var rng uint64 = 42
	ml := 1.0 / math.Log(float64(M))
	levels := make([]int32, n)
	upOff := make([]int32, n)
	upTot := 0
	for i := 0; i < n; i++ {
		u := (float64(rngNext(&rng)&4503599627370495) + 1.0) / 4503599627370496.0
		lv := int(-math.Log(u) * ml)
		if lv > 64 {
			lv = 64
		}
		levels[i] = int32(lv)
		if lv > 0 {
			upOff[i] = int32(upTot)
			upTot += lv
		} else {
			upOff[i] = -1
		}
	}
	h := hnsw{
		n: n, dim: dim, b0: M0 + 1, bu: M + 1,
		vecs: vecs, norms: norms, levels: levels, upOff: upOff,
		graph: make([]int32, n*(M0+1)+upTot*(M+1)),
		ep: 0, maxl: int(levels[0]),
	}
	vis := make([]int32, n)
	var gen int32
	cand := make([]pair, efC*4)
	res := make([]pair, efC)
	pbuf := make([]pair, M0+2)
	sel := make([]int32, M0+1)

	for u := 1; u < n; u++ {
		vu := vecs[u*dim : (u+1)*dim]
		nu := norms[u]
		cur := h.ep
		cd := h.dist(vu, nu, cur)
		ul := int(levels[u])
		for l := h.maxl; l > ul; l-- {
			for {
				moved := false
				bo := h.blkOff(cur, l)
				cnt := int(h.graph[bo])
				for i := 0; i < cnt; i++ {
					nb := int(h.graph[bo+1+i])
					d := h.dist(vu, nu, nb)
					if d < cd {
						cd = d
						cur = nb
						moved = true
					}
				}
				if !moved {
					break
				}
			}
		}
		top := ul
		if h.maxl < top {
			top = h.maxl
		}
		for l := top; l >= 0; l-- {
			gen++
			nr := h.searchLayer(vu, nu, cur, efC, l, vis, gen, cand, res)
			if nr > 0 {
				cur = res[0].id
			}
			nsel := h.selectHeur(res[:nr], M, sel)
			ubo := h.blkOff(u, l)
			h.graph[ubo] = int32(nsel)
			copy(h.graph[ubo+1:ubo+1+nsel], sel[:nsel])
			mm := M
			if l == 0 {
				mm = M0
			}
			for j := 0; j < nsel; j++ {
				e := int(h.graph[ubo+1+j])
				ebo := h.blkOff(e, l)
				ce := int(h.graph[ebo])
				if ce < mm {
					h.graph[ebo+1+ce] = int32(u)
					h.graph[ebo] = int32(ce + 1)
				} else {
					ve := vecs[e*dim : (e+1)*dim]
					ne := norms[e]
					pbuf[0] = pair{h.dist(ve, ne, u), u}
					for t := 0; t < ce; t++ {
						nb := int(h.graph[ebo+1+t])
						pbuf[1+t] = pair{h.dist(ve, ne, nb), nb}
					}
					sortPairs(pbuf[:ce+1])
					ke := h.selectHeur(pbuf[:ce+1], mm, sel)
					h.graph[ebo] = int32(ke)
					copy(h.graph[ebo+1:ebo+1+ke], sel[:ke])
				}
			}
		}
		if ul > h.maxl {
			h.maxl = ul
			h.ep = u
		}
	}
	buildNs := time.Since(t0).Nanoseconds()

	t1 := time.Now()
	qcand := make([]pair, efS*4)
	qres := make([]pair, efS)
	hitsOk := 0
	var chk uint32 = 2166136261
	for qi := 0; qi < nq; qi++ {
		q := qs[qi*dim : (qi+1)*dim]
		qn2 := dotF32(q, q)
		cur := h.ep
		cd := h.dist(q, qn2, cur)
		for l := h.maxl; l >= 1; l-- {
			for {
				moved := false
				bo := h.blkOff(cur, l)
				cnt := int(h.graph[bo])
				for i := 0; i < cnt; i++ {
					nb := int(h.graph[bo+1+i])
					d := h.dist(q, qn2, nb)
					if d < cd {
						cd = d
						cur = nb
						moved = true
					}
				}
				if !moved {
					break
				}
			}
		}
		gen++
		nr := h.searchLayer(q, qn2, cur, efS, 0, vis, gen, qcand, qres)
		topk := nr
		if k < topk {
			topk = k
		}
		tr := truth[qi*k : (qi+1)*k]
		for j := 0; j < topk; j++ {
			id := qres[j].id
			chk = mix32(chk, uint32(id))
			for _, tid := range tr {
				if tid == id {
					hitsOk++
					break
				}
			}
		}
	}
	queryNs := time.Since(t1).Nanoseconds()
	rec := float64(hitsOk) / float64(nq*k)
	if rec < 0.96 {
		fmt.Fprintf(os.Stderr, "Go HNSW recall below 0.96: %.4f\n", rec)
		os.Exit(1)
	}
	fmt.Printf("hnsw %d %d %.4f %d\n", buildNs, queryNs, rec, chk)
}

func runPq(dir string) {
	craw, _ := os.ReadFile(filepath.Join(dir, "pq50k_cents.bin"))
	kraw, _ := os.ReadFile(filepath.Join(dir, "pq50k_codes.bin"))
	qraw, _ := os.ReadFile(filepath.Join(dir, "pq50k_q200.bin"))
	m, ksub, dsub := int(rdU32(craw, 0)), int(rdU32(craw, 4)), int(rdU32(craw, 8))
	n := int(rdU32(kraw, 0))
	nq, dim := int(rdU32(qraw, 0)), int(rdU32(qraw, 4))
	cents := rdF64s(craw, 12, m*ksub*dsub)
	codes := kraw[8 : 8+n*m]
	qs := rdF32s(qraw, 8, nq*dim)

	lut := make([]float64, m*256)
	top := make([]pair, 10)
	var chk uint32 = 2166136261
	t0 := time.Now()
	for qi := 0; qi < nq; qi++ {
		q := qs[qi*dim : (qi+1)*dim]
		for s := 0; s < m; s++ {
			qss := q[s*dsub : (s+1)*dsub]
			for c := 0; c < ksub; c++ {
				cc := cents[(s*ksub+c)*dsub : (s*ksub+c+1)*dsub]
				var acc float64
				for t := 0; t < dsub; t++ {
					df := float64(qss[t]) - cc[t]
					acc += df * df
				}
				lut[s*256+c] = acc
			}
		}
		rlen := 0
		for i := 0; i < n; i++ {
			row := codes[i*m : i*m+16]
			s0 := lut[row[0]] + lut[4*256+int(row[4])] + lut[8*256+int(row[8])] + lut[12*256+int(row[12])]
			s1 := lut[256+int(row[1])] + lut[5*256+int(row[5])] + lut[9*256+int(row[9])] + lut[13*256+int(row[13])]
			s2 := lut[2*256+int(row[2])] + lut[6*256+int(row[6])] + lut[10*256+int(row[10])] + lut[14*256+int(row[14])]
			s3 := lut[3*256+int(row[3])] + lut[7*256+int(row[7])] + lut[11*256+int(row[11])] + lut[15*256+int(row[15])]
			d := (s0 + s1) + (s2 + s3)
			if rlen < 10 || d < top[0].key {
				maxPush(top, &rlen, 10, pair{d, i})
			}
		}
		sortPairs(top[:rlen])
		for j := 0; j < rlen; j++ {
			chk = mix32(chk, uint32(top[j].id))
		}
	}
	fmt.Printf("pq %d %d\n", time.Since(t0).Nanoseconds(), chk)
}

func runExact(dir string, threads int, label string) {
	braw, _ := os.ReadFile(filepath.Join(dir, "base10k.bin"))
	qraw, _ := os.ReadFile(filepath.Join(dir, "pq50k_q200.bin"))
	n, dim := int(rdU32(braw, 0)), int(rdU32(braw, 4))
	nq := int(rdU32(qraw, 0))
	base := rdF32s(braw, 8, n*dim)
	qs := rdF32s(qraw, 8, nq*dim)
	const K = 10
	out := make([]int, nq*K)

	t0 := time.Now()
	norms := make([]float32, n)
	for i := 0; i < n; i++ {
		v := base[i*dim : (i+1)*dim]
		norms[i] = dotF32(v, v)
	}
	work := func(qlo, qhi int) {
		top := make([]pair, K)
		for qi := qlo; qi < qhi; qi++ {
			q := qs[qi*dim : (qi+1)*dim]
			rlen := 0
			for i := 0; i < n; i++ {
				key := float64(norms[i]) - 2.0*float64(dotF32(q, base[i*dim:(i+1)*dim]))
				if rlen < K || key < top[0].key {
					maxPush(top, &rlen, K, pair{key, i})
				}
			}
			for j := 0; j < rlen; j++ {
				top[j].key = l2ExactF64(q, base[top[j].id*dim:(top[j].id+1)*dim])
			}
			sortPairs(top[:rlen])
			for j := 0; j < rlen; j++ {
				out[qi*K+j] = top[j].id
			}
		}
	}
	if threads <= 1 {
		work(0, nq)
	} else {
		var wg sync.WaitGroup
		nt := threads
		if nt > 8 {
			nt = 8
		}
		for t := 0; t < nt; t++ {
			wg.Add(1)
			lo, hi := (t*nq)/nt, ((t+1)*nq)/nt
			go func(a, b int) {
				defer wg.Done()
				work(a, b)
			}(lo, hi)
		}
		wg.Wait()
	}
	ns := time.Since(t0).Nanoseconds()
	var chk uint32 = 2166136261
	for _, id := range out {
		chk = mix32(chk, uint32(id))
	}
	fmt.Printf("%s %d %d\n", label, ns, chk)
}

func main() {
	if len(os.Args) < 3 {
		os.Exit(2)
	}
	switch os.Args[1] {
	case "hnsw":
		runHnsw(os.Args[2])
	case "pq":
		runPq(os.Args[2])
	case "exact1c":
		runExact(os.Args[2], 1, "exact1c")
	case "exact8c":
		runExact(os.Args[2], 8, "exact8c")
	default:
		os.Exit(2)
	}
}
