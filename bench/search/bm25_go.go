// bench/search/bm25_go.go -- Go BM25 inverted index + Block-Max WAND benchmark arm.
package main

import (
	"fmt"
	"math"
	"os"
	"sort"
	"strings"
	"time"
)

const (
	k1Val = 1.2
	bVal  = 0.75
	blkSz = 64
	sent  = uint32(0xffffffff)
)

type Bm25Index struct {
	nd      int
	dnorms  []float64
	vocab   map[string]int
	ik1     []float64
	tmax    []float64
	postOff []int
	pdocs   []uint32
	ptfs    []uint32
	blkOff  []int
	bdoc    []uint32
	bsc     []float64
}

func buildIndex(docs []string) *Bm25Index {
	nd := len(docs)
	vocab := make(map[string]int, 8192)
	type post struct{ d, tf uint32 }
	lists := make([][]post, 0, 8192)
	dl := make([]uint32, nd)
	seenGen := make([]uint32, 0, 8192)
	seenPos := make([]int, 0, 8192)
	type locEnt struct {
		tid int
		tf  uint32
	}
	local := make([]locEnt, 0, 128)
	var totTok uint64

	for d, doc := range docs {
		gen := uint32(d + 1)
		local = local[:0]
		var cnt uint32
		n := len(doc)
		i := 0
		for i < n {
			for i < n && doc[i] == ' ' {
				i++
			}
			if i >= n {
				break
			}
			j := i
			for j < n && doc[j] != ' ' {
				j++
			}
			tok := doc[i:j]
			i = j
			cnt++
			tid, ok := vocab[tok]
			if !ok {
				tid = len(lists)
				vocab[tok] = tid
				lists = append(lists, nil)
				seenGen = append(seenGen, 0)
				seenPos = append(seenPos, 0)
			}
			if seenGen[tid] == gen {
				local[seenPos[tid]].tf++
			} else {
				seenGen[tid] = gen
				seenPos[tid] = len(local)
				local = append(local, locEnt{tid, 1})
			}
		}
		dl[d] = cnt
		totTok += uint64(cnt)
		for _, e := range local {
			lists[e.tid] = append(lists[e.tid], post{uint32(d), e.tf})
		}
	}

	nt := len(lists)
	avgDl := 0.0
	if nd > 0 {
		avgDl = float64(totTok) / float64(nd)
	}
	base := k1Val * (1.0 - bVal)
	scale := 0.0
	if avgDl > 0 {
		scale = k1Val * bVal / avgDl
	}
	dnorms := make([]float64, nd)
	for i, l := range dl {
		dnorms[i] = base + scale*float64(l)
	}

	postOff := make([]int, nt+1)
	totP := 0
	for i, pl := range lists {
		postOff[i] = totP
		totP += len(pl)
	}
	postOff[nt] = totP

	pdocs := make([]uint32, 0, totP)
	ptfs := make([]uint32, 0, totP)
	ik1 := make([]float64, nt)
	tmax := make([]float64, nt)
	blkOff := make([]int, nt+1)
	bdoc := make([]uint32, 0, totP/blkSz+nt)
	bsc := make([]float64, 0, totP/blkSz+nt)

	for i, pl := range lists {
		df := float64(len(pl))
		idf := math.Log(1.0 + (float64(nd)-df+0.5)/(df+0.5))
		tik1 := idf * (k1Val + 1.0)
		ik1[i] = tik1
		blkOff[i] = len(bdoc)
		tm := 0.0
		for p := 0; p < len(pl); p += blkSz {
			pe := p + blkSz
			if pe > len(pl) {
				pe = len(pl)
			}
			bm := 0.0
			for j := p; j < pe; j++ {
				e := pl[j]
				pdocs = append(pdocs, e.d)
				ptfs = append(ptfs, e.tf)
				sc := tik1 * float64(e.tf) / (float64(e.tf) + dnorms[e.d])
				if sc > bm {
					bm = sc
				}
			}
			bdoc = append(bdoc, pl[pe-1].d)
			bsc = append(bsc, bm)
			if bm > tm {
				tm = bm
			}
		}
		tmax[i] = tm
	}
	blkOff[nt] = len(bdoc)

	return &Bm25Index{nd, dnorms, vocab, ik1, tmax, postOff, pdocs, ptfs, blkOff, bdoc, bsc}
}

type hit struct {
	id uint32
	sc float64
}

func worse(sa float64, ia uint32, sb float64, ib uint32) bool {
	return sa < sb || (sa == sb && ia > ib)
}

func searchBMW(idx *Bm25Index, q string, k int) []hit {
	type qt struct {
		tid int
		cnt uint32
	}
	raw := make([]qt, 0, 8)
	for _, tok := range strings.Fields(q) {
		tid, ok := idx.vocab[tok]
		if !ok {
			continue
		}
		found := false
		for i := range raw {
			if raw[i].tid == tid {
				raw[i].cnt++
				found = true
				break
			}
		}
		if !found {
			raw = append(raw, qt{tid, 1})
		}
	}
	sort.Slice(raw, func(i, j int) bool { return raw[i].tid < raw[j].tid })
	qn := len(raw)
	keff := k
	if idx.nd < keff {
		keff = idx.nd
	}
	if qn == 0 || keff == 0 {
		return nil
	}

	curDoc := make([]uint32, qn)
	pos := make([]int, qn)
	pstart := make([]int, qn)
	pend := make([]int, qn)
	blk := make([]int, qn)
	bstart := make([]int, qn)
	bend := make([]int, qn)
	qtf := make([]float64, qn)
	effIk1 := make([]float64, qn)
	effTmax := make([]float64, qn)
	ord := make([]int, qn)

	for i, t := range raw {
		pstart[i] = idx.postOff[t.tid]
		pend[i] = idx.postOff[t.tid+1]
		pos[i] = pstart[i]
		bstart[i] = idx.blkOff[t.tid]
		bend[i] = idx.blkOff[t.tid+1]
		blk[i] = bstart[i]
		if pos[i] < pend[i] {
			curDoc[i] = idx.pdocs[pos[i]]
		} else {
			curDoc[i] = sent
		}
		qtf[i] = float64(t.cnt)
		effIk1[i] = qtf[i] * idx.ik1[t.tid]
		effTmax[i] = qtf[i] * idx.tmax[t.tid]
		ord[i] = i
	}

	heap := make([]hit, 0, keff)
	pushHeap := func(id uint32, sc float64) {
		if len(heap) < keff {
			heap = append(heap, hit{id, sc})
			p := len(heap) - 1
			for p > 0 {
				par := (p - 1) >> 1
				if worse(heap[p].sc, heap[p].id, heap[par].sc, heap[par].id) {
					heap[p], heap[par] = heap[par], heap[p]
					p = par
				} else {
					break
				}
			}
		} else if worse(heap[0].sc, heap[0].id, sc, id) {
			heap[0] = hit{id, sc}
			p := 0
			for {
				l := (p << 1) + 1
				if l >= len(heap) {
					break
				}
				r := l + 1
				ch := l
				if r < len(heap) && worse(heap[r].sc, heap[r].id, heap[l].sc, heap[l].id) {
					ch = r
				}
				if worse(heap[ch].sc, heap[ch].id, heap[p].sc, heap[p].id) {
					heap[p], heap[ch] = heap[ch], heap[p]
					p = ch
				} else {
					break
				}
			}
		}
	}

	seekBlk := func(b0, be int, target uint32) int {
		if b0 >= be || idx.bdoc[b0] >= target {
			return b0
		}
		lo, hi := b0, be
		for lo < hi {
			mid := (lo + hi) >> 1
			if idx.bdoc[mid] < target {
				lo = mid + 1
			} else {
				hi = mid
			}
		}
		return lo
	}

	seekDoc := func(ti int, target uint32) {
		nb := seekBlk(blk[ti], bend[ti], target)
		if nb >= bend[ti] {
			pos[ti], blk[ti], curDoc[ti] = pend[ti], bend[ti], sent
			return
		}
		blo := pstart[ti] + ((nb - bstart[ti]) << 6)
		lo := blo
		if pos[ti]+1 > lo {
			lo = pos[ti] + 1
		}
		hi := blo + blkSz
		if pend[ti] < hi {
			hi = pend[ti]
		}
		for lo < hi {
			mid := (lo + hi) >> 1
			if idx.pdocs[mid] < target {
				lo = mid + 1
			} else {
				hi = mid
			}
		}
		pos[ti], blk[ti] = lo, nb
		if lo < pend[ti] {
			curDoc[ti] = idx.pdocs[lo]
		} else {
			curDoc[ti] = sent
		}
	}

	for {
		for i := 1; i < qn; i++ {
			key := ord[i]
			kd := curDoc[key]
			j := i
			for j > 0 && (curDoc[ord[j-1]] > kd || (curDoc[ord[j-1]] == kd && ord[j-1] > key)) {
				ord[j] = ord[j-1]
				j--
			}
			ord[j] = key
		}
		full := len(heap) == keff
		thr := -1.0
		guard := -1.0
		if full {
			thr = heap[0].sc
			guard = thr - 1e-11*(1.0+thr)
		}
		acc := 0.0
		piv := qn
		for r := 0; r < qn; r++ {
			ti := ord[r]
			if curDoc[ti] == sent {
				break
			}
			acc += effTmax[ti]
			if acc >= guard {
				piv = r
				break
			}
		}
		if piv == qn {
			break
		}
		pdoc := curDoc[ord[piv]]
		for piv+1 < qn && curDoc[ord[piv+1]] == pdoc {
			piv++
		}

		bmsum := 0.0
		safeEnd := sent - 1
		if piv+1 < qn {
			safeEnd = curDoc[ord[piv+1]] - 1
		}
		pickTi := ord[0]
		pickRem := 1 << 30
		for r := 0; r <= piv; r++ {
			ti := ord[r]
			rem := pend[ti] - pos[ti]
			if rem < pickRem {
				pickRem = rem
				pickTi = ti
			}
			nb := seekBlk(blk[ti], bend[ti], pdoc)
			if nb < bend[ti] {
				bmsum += qtf[ti] * idx.bsc[nb]
				if idx.bdoc[nb] < safeEnd {
					safeEnd = idx.bdoc[nb]
				}
			}
		}

		if full && bmsum < guard {
			target := sent
			if safeEnd < sent {
				target = safeEnd + 1
			}
			seekDoc(pickTi, target)
		} else if curDoc[ord[0]] == pdoc {
			dnorm := idx.dnorms[pdoc]
			sc := 0.0
			for ti := 0; ti < qn; ti++ {
				if curDoc[ti] == pdoc {
					tf := float64(idx.ptfs[pos[ti]])
					sc += effIk1[ti] * tf / (tf + dnorm)
				}
			}
			pushHeap(pdoc, sc)
			for r := 0; r <= piv; r++ {
				ti := ord[r]
				pos[ti]++
				if pos[ti] >= pend[ti] {
					curDoc[ti], blk[ti] = sent, bend[ti]
				} else {
					curDoc[ti] = idx.pdocs[pos[ti]]
					blk[ti] = bstart[ti] + ((pos[ti] - pstart[ti]) >> 6)
				}
			}
		} else {
			bestTi := ord[0]
			bestRem := 1 << 30
			for r := 0; r < piv; r++ {
				ti := ord[r]
				if curDoc[ti] < pdoc {
					rem := pend[ti] - pos[ti]
					if rem < bestRem {
						bestRem = rem
						bestTi = ti
					}
				}
			}
			seekDoc(bestTi, pdoc)
		}
	}

	sort.Slice(heap, func(i, j int) bool {
		if heap[i].sc != heap[j].sc {
			return heap[i].sc > heap[j].sc
		}
		return heap[i].id < heap[j].id
	})
	return heap
}

func mix60(h, x uint64) uint64 {
	return ((h ^ (x & 0xffffffff)) * 1099511628211) & 0x0fffffffffffffff
}

func main() {
	dir := "/tmp/alien_search_bench"
	if len(os.Args) > 1 {
		dir = os.Args[1]
	}
	dbytes, _ := os.ReadFile(dir + "/bm25_docs.txt")
	qbytes, _ := os.ReadFile(dir + "/bm25_queries.txt")
	docs := strings.Split(strings.TrimRight(string(dbytes), "\n"), "\n")
	qs := strings.Split(strings.TrimRight(string(qbytes), "\n"), "\n")

	t0 := time.Now()
	idx := buildIndex(docs)
	t1 := time.Now()
	var hits uint64
	chk := uint64(146959810393466560)
	for _, q := range qs {
		res := searchBMW(idx, q, 10)
		for _, h := range res {
			chk = mix60(chk, uint64(h.id))
			hits++
		}
	}
	t2 := time.Now()
	bms := float64(t1.Sub(t0).Nanoseconds()) / 1e6
	qms := float64(t2.Sub(t1).Nanoseconds()) / 1e6
	qps := 0.0
	if qms > 0 {
		qps = float64(len(qs)) * 1000.0 / qms
	}
	fmt.Printf("RESULT arm=go_bm25 build_ms=%.2f query_ms=%.2f qps=%.1f hits=%d checksum=%d\n",
		bms, qms, qps, hits, chk)
}
