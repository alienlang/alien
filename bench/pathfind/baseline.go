// bench/pathfind/baseline.go -- Go reference baseline for bench/pathfind/run.aln.
package main

import (
	"encoding/binary"
	"fmt"
	"math"
	"os"
	"path/filepath"
	"time"
)

const (
	cardCost int64 = 93222358
	diagCost int64 = 131836323
	diagDiff int64 = 38613965
	inf64    int64 = 576460752303423488
	hashMod  int64 = 2147483647
)

type heap4 struct {
	k []int64
	v []int32
}

func (h *heap4) reset() { h.k = h.k[:0]; h.v = h.v[:0] }

func (h *heap4) push(key int64, val int32) {
	idx := len(h.k)
	h.k = append(h.k, key)
	h.v = append(h.v, val)
	for idx > 0 {
		par := (idx - 1) >> 2
		if key < h.k[par] {
			h.k[idx] = h.k[par]
			h.v[idx] = h.v[par]
			idx = par
		} else {
			break
		}
	}
	h.k[idx] = key
	h.v[idx] = val
}

func (h *heap4) pop() (int64, int32) {
	rk, rv := h.k[0], h.v[0]
	nsz := len(h.k) - 1
	lk, lv := h.k[nsz], h.v[nsz]
	h.k = h.k[:nsz]
	h.v = h.v[:nsz]
	if nsz == 0 {
		return rk, rv
	}
	idx := 0
	for {
		c0 := (idx << 2) + 1
		if c0 >= nsz {
			break
		}
		bi := c0
		bk := h.k[c0]
		end := c0 + 4
		if end > nsz {
			end = nsz
		}
		for c := c0 + 1; c < end; c++ {
			if h.k[c] < bk {
				bk = h.k[c]
				bi = c
			}
		}
		if bk < lk {
			h.k[idx] = bk
			h.v[idx] = h.v[bi]
			idx = bi
		} else {
			break
		}
	}
	h.k[idx] = lk
	h.v[idx] = lv
	return rk, rv
}

func octile(x, y, gx, gy int) int64 {
	dx := x - gx
	if dx < 0 {
		dx = -dx
	}
	dy := y - gy
	if dy < 0 {
		dy = -dy
	}
	if dx < dy {
		return int64(dy)*cardCost + int64(dx)*diagDiff
	}
	return int64(dx)*cardCost + int64(dy)*diagDiff
}

func reconGrid(par []int32, goal, s int, expand bool, px, py []int32) float64 {
	plen := 1
	for cur := goal; par[cur] >= 0; cur = int(par[cur]) {
		p := int(par[cur])
		if !expand {
			plen++
		} else {
			cy, cx := cur/s, cur%s
			py0, px0 := p/s, p%s
			dx := cx - px0
			if dx < 0 {
				dx = -dx
			}
			dy := cy - py0
			if dy < 0 {
				dy = -dy
			}
			if dx > dy {
				plen += dx
			} else {
				plen += dy
			}
		}
	}
	idx := plen - 1
	cur := goal
	for par[cur] >= 0 {
		cy, cx := cur/s, cur%s
		p := int(par[cur])
		if !expand {
			px[idx] = int32(cx - 1)
			py[idx] = int32(cy - 1)
			idx--
		} else {
			py0, px0 := p/s, p%s
			dx, dy := 0, 0
			if px0 > cx {
				dx = 1
			} else if px0 < cx {
				dx = -1
			}
			if py0 > cy {
				dy = 1
			} else if py0 < cy {
				dy = -1
			}
			adx := cx - px0
			if adx < 0 {
				adx = -adx
			}
			ady := cy - py0
			if ady < 0 {
				ady = -ady
			}
			d := adx
			if ady > d {
				d = ady
			}
			vx, vy := cx-1, cy-1
			for k := 0; k < d; k++ {
				px[idx] = int32(vx)
				py[idx] = int32(vy)
				vx += dx
				vy += dy
				idx--
			}
		}
		cur = p
	}
	px[0] = int32(cur%s - 1)
	py[0] = int32(cur/s - 1)
	var ncard, ndiag int64
	for i := 1; i < plen; i++ {
		if px[i] != px[i-1] && py[i] != py[i-1] {
			ndiag++
		} else {
			ncard++
		}
	}
	return float64(ncard) + float64(ndiag)*math.Sqrt2
}

func loadGrid(dir string) (int, int, int, []byte, []int32, []int32, []int32, []int32) {
	raw, err := os.ReadFile(filepath.Join(dir, "grid.bin"))
	if err != nil {
		panic(err)
	}
	w := int(binary.LittleEndian.Uint32(raw[0:4]))
	h := int(binary.LittleEndian.Uint32(raw[4:8]))
	q := int(binary.LittleEndian.Uint32(raw[8:12]))
	s := w + 2
	pad := make([]byte, s*(h+2))
	for i := range pad {
		pad[i] = 1
	}
	cells := raw[12 : 12+w*h]
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			if cells[y*w+x] == 0 {
				pad[(y+1)*s+(x+1)] = 0
			}
		}
	}
	qp := raw[12+w*h:]
	sxs := make([]int32, q)
	sys := make([]int32, q)
	gxs := make([]int32, q)
	gys := make([]int32, q)
	for i := 0; i < q; i++ {
		sxs[i] = int32(binary.LittleEndian.Uint32(qp[i*4:]))
		sys[i] = int32(binary.LittleEndian.Uint32(qp[(q+i)*4:]))
		gxs[i] = int32(binary.LittleEndian.Uint32(qp[(2*q+i)*4:]))
		gys[i] = int32(binary.LittleEndian.Uint32(qp[(3*q+i)*4:]))
	}
	return w, h, q, pad, sxs, sys, gxs, gys
}

func runGridAstar(dir string) {
	w, h, q, pad, sxs, sys, gxs, gys := loadGrid(dir)
	s := w + 2
	pn := s * (h + 2)
	gdist := make([]int64, pn)
	state := make([]int32, pn)
	par := make([]int32, pn)
	px := make([]int32, pn)
	py := make([]int32, pn)
	costs := make([]float64, q)
	found := make([]bool, q)
	h4 := heap4{k: make([]int64, 0, 4096), v: make([]int32, 0, 4096)}
	dxs := [8]int{0, 0, -1, 1, -1, 1, -1, 1}
	dys := [8]int{-1, 1, 0, 0, -1, -1, 1, 1}
	doff := [8]int{-s, s, -1, 1, -s - 1, -s + 1, s - 1, s + 1}
	creq := [8]int{0, 0, 0, 0, 5, 9, 6, 10}

	t0 := time.Now()
	var stamp int32 = 2
	for qi := 0; qi < q; qi, stamp = qi+1, stamp+2 {
		sx, sy, gx, gy := int(sxs[qi])+1, int(sys[qi])+1, int(gxs[qi])+1, int(gys[qi])+1
		sp, gp := sy*s+sx, gy*s+gx
		if pad[sp] != 0 || pad[gp] != 0 {
			continue
		}
		if sp == gp {
			found[qi] = true
			continue
		}
		h4.reset()
		gdist[sp] = 0
		state[sp] = stamp
		par[sp] = -1
		h4.push(octile(sx, sy, gx, gy), int32(sp))
		ok := false
		for len(h4.k) > 0 {
			_, u32 := h4.pop()
			u := int(u32)
			if state[u] == stamp+1 {
				continue
			}
			if u == gp {
				ok = true
				break
			}
			state[u] = stamp + 1
			gu := gdist[u]
			uy, ux := u/s, u%s
			cm := 0
			for d := 0; d < 8; d++ {
				nv := u + doff[d]
				walk := pad[nv] == 0
				if d < 4 {
					if !walk {
						continue
					}
					cm |= 1 << d
				} else {
					if !walk || (cm&creq[d]) != creq[d] {
						continue
					}
				}
				st := state[nv]
				ng := gu + diagCost
				if d < 4 {
					ng = gu + cardCost
				}
				if st == stamp+1 || (st == stamp && ng >= gdist[nv]) {
					continue
				}
				gdist[nv] = ng
				state[nv] = stamp
				par[nv] = int32(u)
				h4.push(ng+octile(ux+dxs[d], uy+dys[d], gx, gy), int32(nv))
			}
		}
		found[qi] = ok
		if ok {
			costs[qi] = reconGrid(par, gp, s, false, px, py)
		}
	}
	dt := time.Since(t0).Nanoseconds()
	var hval int64
	for i := 0; i < q; i++ {
		var v int64
		if found[i] {
			v = 1 + int64(costs[i]*1000000.0+0.5)
		}
		hval = (hval*131 + (v % hashMod)) % hashMod
	}
	fmt.Printf("%d %d\n", hval, dt)
}

func jpsJumpH(pad []byte, p, dx, goal, s int) int {
	for pad[p] == 0 {
		if p == goal {
			return p
		}
		if (pad[p-dx-s] != 0 && pad[p-s] == 0) || (pad[p-dx+s] != 0 && pad[p+s] == 0) {
			return p
		}
		p += dx
	}
	return -1
}

func jpsJumpV(pad []byte, p, ds, goal int) int {
	for pad[p] == 0 {
		if p == goal {
			return p
		}
		if (pad[p-ds-1] != 0 && pad[p-1] == 0) || (pad[p-ds+1] != 0 && pad[p+1] == 0) {
			return p
		}
		p += ds
	}
	return -1
}

func jpsJumpD(pad []byte, p, dx, ds, goal, s int) int {
	for {
		if p == goal {
			return p
		}
		if pad[p+dx] == 0 && jpsJumpH(pad, p+dx, dx, goal, s) >= 0 {
			return p
		}
		if pad[p+ds] == 0 && jpsJumpV(pad, p+ds, ds, goal) >= 0 {
			return p
		}
		np := p + dx + ds
		if pad[np] == 0 && pad[p+dx] == 0 && pad[p+ds] == 0 {
			p = np
		} else {
			return -1
		}
	}
}

func jpsBit(dx, dy int) int {
	if dx == 0 {
		if dy < 0 {
			return 1
		}
		return 2
	}
	if dy == 0 {
		if dx < 0 {
			return 4
		}
		return 8
	}
	if dy < 0 {
		if dx < 0 {
			return 16
		}
		return 32
	}
	if dx < 0 {
		return 64
	}
	return 128
}

func jpsMask(pad []byte, u, ux, uy, par, s int) int {
	if par < 0 {
		n, so, w, e := pad[u-s] == 0, pad[u+s] == 0, pad[u-1] == 0, pad[u+1] == 0
		m := 0
		if n {
			m |= 1
		}
		if so {
			m |= 2
		}
		if w {
			m |= 4
		}
		if e {
			m |= 8
		}
		if pad[u-s-1] == 0 && n && w {
			m |= 16
		}
		if pad[u-s+1] == 0 && n && e {
			m |= 32
		}
		if pad[u+s-1] == 0 && so && w {
			m |= 64
		}
		if pad[u+s+1] == 0 && so && e {
			m |= 128
		}
		return m
	}
	py, px := par/s, par%s
	dx, dy := 0, 0
	if ux > px {
		dx = 1
	} else if ux < px {
		dx = -1
	}
	if uy > py {
		dy = 1
	} else if uy < py {
		dy = -1
	}
	if dy == 0 {
		fwd := pad[u+dx] == 0
		m := 0
		if fwd {
			m |= jpsBit(dx, 0)
		}
		if pad[u-dx-s] != 0 && pad[u-s] == 0 {
			m |= jpsBit(0, -1)
			if fwd && pad[u+dx-s] == 0 {
				m |= jpsBit(dx, -1)
			}
		}
		if pad[u-dx+s] != 0 && pad[u+s] == 0 {
			m |= jpsBit(0, 1)
			if fwd && pad[u+dx+s] == 0 {
				m |= jpsBit(dx, 1)
			}
		}
		return m
	}
	if dx == 0 {
		ds := dy * s
		fwd := pad[u+ds] == 0
		m := 0
		if fwd {
			m |= jpsBit(0, dy)
		}
		if pad[u-ds-1] != 0 && pad[u-1] == 0 {
			m |= jpsBit(-1, 0)
			if fwd && pad[u+ds-1] == 0 {
				m |= jpsBit(-1, dy)
			}
		}
		if pad[u-ds+1] != 0 && pad[u+1] == 0 {
			m |= jpsBit(1, 0)
			if fwd && pad[u+ds+1] == 0 {
				m |= jpsBit(1, dy)
			}
		}
		return m
	}
	ds := dy * s
	hok, vok := pad[u+dx] == 0, pad[u+ds] == 0
	m := 0
	if hok {
		m |= jpsBit(dx, 0)
	}
	if vok {
		m |= jpsBit(0, dy)
	}
	if hok && vok && pad[u+dx+ds] == 0 {
		m |= jpsBit(dx, dy)
	}
	return m
}

func runGridJps(dir string) {
	w, h, q, pad, sxs, sys, gxs, gys := loadGrid(dir)
	s := w + 2
	pn := s * (h + 2)
	gdist := make([]int64, pn)
	state := make([]int32, pn)
	par := make([]int32, pn)
	px := make([]int32, pn)
	py := make([]int32, pn)
	costs := make([]float64, q)
	found := make([]bool, q)
	h4 := heap4{k: make([]int64, 0, 1024), v: make([]int32, 0, 1024)}
	dxs := [8]int{0, 0, -1, 1, -1, 1, -1, 1}
	dys := [8]int{-1, 1, 0, 0, -1, -1, 1, 1}

	t0 := time.Now()
	var stamp int32 = 2
	for qi := 0; qi < q; qi, stamp = qi+1, stamp+2 {
		sx, sy, gx, gy := int(sxs[qi])+1, int(sys[qi])+1, int(gxs[qi])+1, int(gys[qi])+1
		sp, gp := sy*s+sx, gy*s+gx
		if pad[sp] != 0 || pad[gp] != 0 {
			continue
		}
		if sp == gp {
			found[qi] = true
			continue
		}
		h4.reset()
		gdist[sp] = 0
		state[sp] = stamp
		par[sp] = -1
		h4.push(octile(sx, sy, gx, gy), int32(sp))
		ok := false
		for len(h4.k) > 0 {
			_, u32 := h4.pop()
			u := int(u32)
			if state[u] == stamp+1 {
				continue
			}
			if u == gp {
				ok = true
				break
			}
			state[u] = stamp + 1
			gu := gdist[u]
			uy, ux := u/s, u%s
			dm := jpsMask(pad, u, ux, uy, int(par[u]), s)
			for d := 0; d < 8; d++ {
				if (dm & (1 << d)) == 0 {
					continue
				}
				dx, dy := dxs[d], dys[d]
				var jp int
				if dy == 0 {
					jp = jpsJumpH(pad, u+dx, dx, gp, s)
				} else if dx == 0 {
					jp = jpsJumpV(pad, u+dy*s, dy*s, gp)
				} else {
					jp = jpsJumpD(pad, u+dx+dy*s, dx, dy*s, gp, s)
				}
				if jp < 0 {
					continue
				}
				jy, jx := jp/s, jp%s
				adx, ady := jx-ux, jy-uy
				if adx < 0 {
					adx = -adx
				}
				if ady < 0 {
					ady = -ady
				}
				var ng int64
				if adx == 0 || ady == 0 {
					ng = gu + int64(adx+ady)*cardCost
				} else {
					ng = gu + int64(adx)*diagCost
				}
				st := state[jp]
				if st == stamp+1 || (st == stamp && ng >= gdist[jp]) {
					continue
				}
				gdist[jp] = ng
				state[jp] = stamp
				par[jp] = int32(u)
				h4.push(ng+octile(jx, jy, gx, gy), int32(jp))
			}
		}
		found[qi] = ok
		if ok {
			costs[qi] = reconGrid(par, gp, s, true, px, py)
		}
	}
	dt := time.Since(t0).Nanoseconds()
	var hval int64
	for i := 0; i < q; i++ {
		var v int64
		if found[i] {
			v = 1 + int64(costs[i]*1000000.0+0.5)
		}
		hval = (hval*131 + (v % hashMod)) % hashMod
	}
	fmt.Printf("%d %d\n", hval, dt)
}

func runRoadBidir(dir string) {
	raw, err := os.ReadFile(filepath.Join(dir, "road.bin"))
	if err != nil {
		panic(err)
	}
	n := int(binary.LittleEndian.Uint32(raw[0:4]))
	m := int(binary.LittleEndian.Uint32(raw[4:8]))
	qb := int(binary.LittleEndian.Uint32(raw[8:12]))
	qc := int(binary.LittleEndian.Uint32(raw[12:16]))
	pu, pv, pw := raw[16:], raw[16+m*4:], raw[16+m*8:]
	ps, pt := raw[16+m*12:], raw[16+m*12+qc*4:]
	foff := make([]int32, n+1)
	roff := make([]int32, n+1)
	for i := 0; i < m; i++ {
		foff[binary.LittleEndian.Uint32(pu[i*4:])+1]++
		roff[binary.LittleEndian.Uint32(pv[i*4:])+1]++
	}
	for i := 0; i < n; i++ {
		foff[i+1] += foff[i]
		roff[i+1] += roff[i]
	}
	fto, fw := make([]int32, m), make([]int64, m)
	rto, rw := make([]int32, m), make([]int64, m)
	cur := append([]int32(nil), foff...)
	for i := 0; i < m; i++ {
		u := int(binary.LittleEndian.Uint32(pu[i*4:]))
		v := int32(binary.LittleEndian.Uint32(pv[i*4:]))
		pos := cur[u]
		cur[u]++
		fto[pos] = v
		fw[pos] = int64(binary.LittleEndian.Uint32(pw[i*4:]))
	}
	copy(cur, roff)
	for i := 0; i < m; i++ {
		u := int32(binary.LittleEndian.Uint32(pu[i*4:]))
		v := int(binary.LittleEndian.Uint32(pv[i*4:]))
		pos := cur[v]
		cur[v]++
		rto[pos] = u
		rw[pos] = int64(binary.LittleEndian.Uint32(pw[i*4:]))
	}
	srcs, dsts := make([]int32, qb), make([]int32, qb)
	for i := 0; i < qb; i++ {
		srcs[i] = int32(binary.LittleEndian.Uint32(ps[i*4:]))
		dsts[i] = int32(binary.LittleEndian.Uint32(pt[i*4:]))
	}
	df, db := make([]int64, n), make([]int64, n)
	stf, stb := make([]int32, n), make([]int32, n)
	parf, parb := make([]int32, n), make([]int32, n)
	pbuf := make([]int32, n)
	ans := make([]int64, qb)
	hf := heap4{k: make([]int64, 0, 4096), v: make([]int32, 0, 4096)}
	hb := heap4{k: make([]int64, 0, 4096), v: make([]int32, 0, 4096)}

	t0 := time.Now()
	var stamp int32 = 2
	var sink int64
	for qi := 0; qi < qb; qi, stamp = qi+1, stamp+2 {
		s, t := int(srcs[qi]), int(dsts[qi])
		if s == t {
			ans[qi] = 0
			continue
		}
		hf.reset()
		hb.reset()
		df[s], stf[s], parf[s] = 0, stamp, -1
		db[t], stb[t], parb[t] = 0, stamp, -1
		hf.push(0, int32(s))
		hb.push(0, int32(t))
		mu := inf64
		muU, muV := -1, -1
		for {
			for len(hf.k) > 0 && stf[hf.v[0]] == stamp+1 {
				hf.pop()
			}
			for len(hb.k) > 0 && stb[hb.v[0]] == stamp+1 {
				hb.pop()
			}
			if len(hf.k) == 0 || len(hb.k) == 0 || hf.k[0]+hb.k[0] >= mu {
				break
			}
			if hf.k[0] <= hb.k[0] {
				du, u32 := hf.pop()
				u := int(u32)
				stf[u] = stamp + 1
				if stb[u] == stamp+1 && du+db[u] < mu {
					mu, muU, muV = du+db[u], u, u
				}
				for ei, hi := int(foff[u]), int(foff[u+1]); ei < hi; ei++ {
					v := int(fto[ei])
					nd := du + fw[ei]
					if stb[v] == stamp+1 && nd+db[v] < mu {
						mu, muU, muV = nd+db[v], u, v
					}
					if stf[v] == stamp+1 || (stf[v] == stamp && nd >= df[v]) {
						continue
					}
					df[v], stf[v], parf[v] = nd, stamp, int32(u)
					hf.push(nd, int32(v))
				}
			} else {
				dv, v32 := hb.pop()
				v := int(v32)
				stb[v] = stamp + 1
				if stf[v] == stamp+1 && df[v]+dv < mu {
					mu, muU, muV = df[v]+dv, v, v
				}
				for ei, hi := int(roff[v]), int(roff[v+1]); ei < hi; ei++ {
					u := int(rto[ei])
					nd := dv + rw[ei]
					if stf[u] == stamp+1 && df[u]+nd < mu {
						mu, muU, muV = df[u]+nd, u, v
					}
					if stb[u] == stamp+1 || (stb[u] == stamp && nd >= db[u]) {
						continue
					}
					db[u], stb[u], parb[u] = nd, stamp, int32(v)
					hb.push(nd, int32(u))
				}
			}
		}
		if muU >= 0 {
			flen := 0
			for x := muU; x >= 0; x = int(parf[x]) {
				pbuf[flen] = int32(x)
				flen++
			}
			for l, r := 0, flen-1; l < r; l, r = l+1, r-1 {
				pbuf[l], pbuf[r] = pbuf[r], pbuf[l]
			}
			startB := muV
			if muU == muV {
				startB = int(parb[muV])
			}
			for x := startB; x >= 0; x = int(parb[x]) {
				pbuf[flen] = int32(x)
				flen++
			}
			sink += int64(flen)
			ans[qi] = mu
		} else {
			ans[qi] = -1
		}
	}
	dt := time.Since(t0).Nanoseconds()
	if sink < 0 {
		fmt.Fprintln(os.Stderr, sink)
	}
	var hval int64
	for i := 0; i < qb; i++ {
		var v int64
		if ans[i] >= 0 {
			v = ans[i] + 1
		}
		hval = (hval*131 + (v % hashMod)) % hashMod
	}
	fmt.Printf("%d %d\n", hval, dt)
}

func csrFind(to []int32, lo, hi, target int) int {
	for lo < hi {
		mid := (lo + hi) >> 1
		tv := int(to[mid])
		if tv == target {
			return mid
		}
		if tv < target {
			lo = mid + 1
		} else {
			hi = mid
		}
	}
	return -1
}

func runRoadCh(dir string) {
	rraw, err := os.ReadFile(filepath.Join(dir, "road.bin"))
	if err != nil {
		panic(err)
	}
	craw, err := os.ReadFile(filepath.Join(dir, "ch.bin"))
	if err != nil {
		panic(err)
	}
	mOrig := int(binary.LittleEndian.Uint32(rraw[4:8]))
	qc := int(binary.LittleEndian.Uint32(rraw[12:16]))
	ps, pt := rraw[16+mOrig*12:], rraw[16+mOrig*12+qc*4:]
	srcs, dsts := make([]int32, qc), make([]int32, qc)
	for i := 0; i < qc; i++ {
		srcs[i] = int32(binary.LittleEndian.Uint32(ps[i*4:]))
		dsts[i] = int32(binary.LittleEndian.Uint32(pt[i*4:]))
	}
	n := int(binary.LittleEndian.Uint32(craw[0:4]))
	fm := int(binary.LittleEndian.Uint32(craw[4:8]))
	rm := int(binary.LittleEndian.Uint32(craw[8:12]))
	off := 12
	readI32s := func(cnt int) []int32 {
		out := make([]int32, cnt)
		for i := 0; i < cnt; i++ {
			out[i] = int32(binary.LittleEndian.Uint32(craw[off : off+4]))
			off += 4
		}
		return out
	}
	readI64s := func(cnt int) []int64 {
		out := make([]int64, cnt)
		for i := 0; i < cnt; i++ {
			out[i] = int64(binary.LittleEndian.Uint32(craw[off : off+4]))
			off += 4
		}
		return out
	}
	foff, fto, fw, fmid := readI32s(n+1), readI32s(fm), readI64s(fm), readI32s(fm)
	roff, rto, rw, rmid := readI32s(n+1), readI32s(rm), readI64s(rm), readI32s(rm)

	df, db := make([]int64, n), make([]int64, n)
	stf, stb := make([]int32, n), make([]int32, n)
	parf, parb := make([]int32, n), make([]int32, n)
	edf, edb := make([]int32, n), make([]int32, n)
	sa, sb, se := make([]int32, n+16), make([]int32, n+16), make([]int32, n+16)
	ta, tb, te := make([]int32, n+16), make([]int32, n+16), make([]int32, n+16)
	pbuf := make([]int32, n+16)
	ans := make([]int64, qc)
	hf := heap4{k: make([]int64, 0, 1024), v: make([]int32, 0, 1024)}
	hb := heap4{k: make([]int64, 0, 1024), v: make([]int32, 0, 1024)}

	t0 := time.Now()
	var stamp int32 = 2
	var sink int64
	for qi := 0; qi < qc; qi, stamp = qi+1, stamp+2 {
		s, t := int(srcs[qi]), int(dsts[qi])
		if s == t {
			ans[qi] = 0
			continue
		}
		hf.reset()
		hb.reset()
		df[s], stf[s], parf[s], edf[s] = 0, stamp, -1, -1
		db[t], stb[t], parb[t], edb[t] = 0, stamp, -1, -1
		hf.push(0, int32(s))
		hb.push(0, int32(t))
		mu := inf64
		meet := -1
		turn := true
		for {
			fok := len(hf.k) > 0 && hf.k[0] < mu
			bok := len(hb.k) > 0 && hb.k[0] < mu
			if !fok && !bok {
				break
			}
			if fok && (!bok || turn) {
				_, u32 := hf.pop()
				u := int(u32)
				turn = false
				if stf[u] == stamp+1 {
					continue
				}
				stf[u] = stamp + 1
				du := df[u]
				if stb[u] >= stamp && du+db[u] < mu {
					mu, meet = du+db[u], u
				}
				stalled := false
				for ei, hi := int(roff[u]), int(roff[u+1]); ei < hi; ei++ {
					x := int(rto[ei])
					if stf[x] >= stamp && df[x]+rw[ei] < du {
						stalled = true
						break
					}
				}
				if stalled {
					continue
				}
				for ei, hi := int(foff[u]), int(foff[u+1]); ei < hi; ei++ {
					v := int(fto[ei])
					nd := du + fw[ei]
					if nd >= mu || stf[v] == stamp+1 || (stf[v] == stamp && nd >= df[v]) {
						continue
					}
					df[v], stf[v], parf[v], edf[v] = nd, stamp, int32(u), int32(ei)
					hf.push(nd, int32(v))
				}
			} else {
				_, v32 := hb.pop()
				v := int(v32)
				turn = true
				if stb[v] == stamp+1 {
					continue
				}
				stb[v] = stamp + 1
				dv := db[v]
				if stf[v] >= stamp && df[v]+dv < mu {
					mu, meet = df[v]+dv, v
				}
				stalled := false
				for ei, hi := int(foff[v]), int(foff[v+1]); ei < hi; ei++ {
					y := int(fto[ei])
					if stb[y] >= stamp && db[y]+fw[ei] < dv {
						stalled = true
						break
					}
				}
				if stalled {
					continue
				}
				for ei, hi := int(roff[v]), int(roff[v+1]); ei < hi; ei++ {
					u := int(rto[ei])
					nd := dv + rw[ei]
					if nd >= mu || stb[u] == stamp+1 || (stb[u] == stamp && nd >= db[u]) {
						continue
					}
					db[u], stb[u], parb[u], edb[u] = nd, stamp, int32(v), int32(ei)
					hb.push(nd, int32(u))
				}
			}
		}
		if meet >= 0 {
			tc := 0
			for c := meet; parb[c] >= 0; c = int(parb[c]) {
				ta[tc], tb[tc], te[tc] = int32(c), parb[c], (edb[c]<<1)|1
				tc++
			}
			sp := 0
			for i := tc - 1; i >= 0; i-- {
				sa[sp], sb[sp], se[sp] = ta[i], tb[i], te[i]
				sp++
			}
			for c := meet; parf[c] >= 0; c = int(parf[c]) {
				sa[sp], sb[sp], se[sp] = parf[c], int32(c), edf[c]<<1
				sp++
			}
			olen := 0
			pbuf[olen] = int32(s)
			olen++
			for sp > 0 && olen <= n {
				sp--
				a, b, er := int(sa[sp]), int(sb[sp]), int(se[sp])
				eid, isRev := er>>1, er&1
				var mid int
				if isRev != 0 {
					mid = int(rmid[eid])
				} else {
					mid = int(fmid[eid])
				}
				if mid < 0 {
					pbuf[olen] = int32(b)
					olen++
				} else {
					e1 := csrFind(rto, int(roff[mid]), int(roff[mid+1]), a)
					e2 := csrFind(fto, int(foff[mid]), int(foff[mid+1]), b)
					if e1 < 0 || e2 < 0 {
						break
					}
					sa[sp], sb[sp], se[sp] = int32(mid), int32(b), int32(e2<<1)
					sp++
					sa[sp], sb[sp], se[sp] = int32(a), int32(mid), int32((e1<<1)|1)
					sp++
				}
			}
			sink += int64(olen)
			ans[qi] = mu
		} else {
			ans[qi] = -1
		}
	}
	dt := time.Since(t0).Nanoseconds()
	if sink < 0 {
		fmt.Fprintln(os.Stderr, sink)
	}
	var hval int64
	for i := 0; i < qc; i++ {
		var v int64
		if ans[i] >= 0 {
			v = ans[i] + 1
		}
		hval = (hval*131 + (v % hashMod)) % hashMod
	}
	fmt.Printf("%d %d\n", hval, dt)
}

func main() {
	if len(os.Args) < 3 {
		os.Exit(2)
	}
	switch os.Args[1] {
	case "grid_astar":
		runGridAstar(os.Args[2])
	case "grid_jps":
		runGridJps(os.Args[2])
	case "road_bidir":
		runRoadBidir(os.Args[2])
	case "road_ch":
		runRoadCh(os.Args[2])
	default:
		os.Exit(2)
	}
}
