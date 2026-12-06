// Clean Go benchmark baseline (stdlib only) for FFT, RFFT, 2D-FFT, GEMM (1c & 8c), LU, Cholesky, QR.
package main

import (
	"fmt"
	"math"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"
)

func genVec(n int, seed uint32) []float64 {
	out := make([]float64, n)
	s := seed
	for i := 0; i < n; i++ {
		s = (s*1103515245 + 12345) & 0x7fffffff
		out[i] = float64(s%20000)/10000.0 - 1.0
	}
	return out
}

type fftPlan struct {
	n      int
	twRe   []float64
	twIm   []float64
	bitrev []int
}

func makePlan(n int) *fftPlan {
	p := &fftPlan{
		n:      n,
		twRe:   make([]float64, n),
		twIm:   make([]float64, n),
		bitrev: make([]int, n),
	}
	bits := 0
	for t := n; t > 1; t >>= 1 {
		bits++
	}
	step := 2.0 * math.Pi / float64(n)
	for i := 0; i < n; i++ {
		r, x := 0, i
		for b := 0; b < bits; b++ {
			r = (r << 1) | (x & 1)
			x >>= 1
		}
		p.bitrev[i] = r
		ang := step * float64(i)
		p.twRe[i] = math.Cos(ang)
		p.twIm[i] = -math.Sin(ang)
	}
	return p
}

func fftExec(inRe, inIm, re, im []float64, p *fftPlan) {
	n := p.n
	br := p.bitrev
	wre, wim := p.twRe, p.twIm
	for i := 0; i < n; i++ {
		bi := br[i]
		re[i] = inRe[bi]
		im[i] = inIm[bi]
	}
	for l := 2; l <= n; l <<= 1 {
		half := l >> 1
		step := n / l
		for i := 0; i < n; i += l {
			for j := 0; j < half; j++ {
				ti := j * step
				wr, wi := wre[ti], wim[ti]
				u := i + j
				v := u + half
				vr, vi := re[v], im[v]
				tr := vr*wr - vi*wi
				ti2 := vr*wi + vi*wr
				ur, ui := re[u], im[u]
				re[u], im[u] = ur+tr, ui+ti2
				re[v], im[v] = ur-tr, ui-ti2
			}
		}
	}
}

func rfftExec(x, ore, oim []float64, halfPlan *fftPlan, rwRe, rwIm, zre, zim, fre, fim []float64) {
	n := len(x)
	m := n >> 1
	for k := 0; k < m; k++ {
		zre[k] = x[2*k]
		zim[k] = x[2*k+1]
	}
	fftExec(zre, zim, fre, fim, halfPlan)
	ore[0], oim[0] = fre[0]+fim[0], 0.0
	ore[m], oim[m] = fre[0]-fim[0], 0.0
	for k := 1; k <= (m >> 1); k++ {
		mk := m - k
		zr1, zi1, zr2, zi2 := fre[k], fim[k], fre[mk], fim[mk]
		er, ei := 0.5*(zr1+zr2), 0.5*(zi1-zi2)
		or0, oi0 := 0.5*(zi1+zi2), 0.5*(zr2-zr1)
		wr, wi := rwRe[k], rwIm[k]
		tr := wr*or0 - wi*oi0
		ti := wr*oi0 + wi*or0
		ore[k], oim[k] = er+tr, ei+ti
		ore[mk], oim[mk] = er-tr, ti-ei
	}
}

func fft2Exec(inRe, inIm, re, im []float64, n int, p *fftPlan, tre, tim, cr, ci, dr, di []float64) {
	for r := 0; r < n; r++ {
		off := r * n
		fftExec(inRe[off:off+n], inIm[off:off+n], tre[off:off+n], tim[off:off+n], p)
	}
	for c := 0; c < n; c++ {
		for r := 0; r < n; r++ {
			cr[r] = tre[r*n+c]
			ci[r] = tim[r*n+c]
		}
		fftExec(cr, ci, dr, di, p)
		for r := 0; r < n; r++ {
			re[r*n+c] = dr[r]
			im[r*n+c] = di[r]
		}
	}
}

func gemmStrip(a, b, c []float64, n, r0, r1 int) {
	for i := r0 * n; i < r1*n; i++ {
		c[i] = 0
	}
	const bs = 32
	for ii := r0; ii < r1; ii += bs {
		i1 := ii + bs
		if i1 > r1 {
			i1 = r1
		}
		for kk := 0; kk < n; kk += bs {
			k1 := kk + bs
			if k1 > n {
				k1 = n
			}
			for jj := 0; jj < n; jj += bs {
				j1 := jj + bs
				if j1 > n {
					j1 = n
				}
				for i := ii; i < i1; i++ {
					ci := c[i*n : i*n+n]
					ai := a[i*n : i*n+n]
					for k := kk; k < k1; k++ {
						aik := ai[k]
						bk := b[k*n : k*n+n]
						for j := jj; j < j1; j++ {
							ci[j] += aik * bk[j]
						}
					}
				}
			}
		}
	}
}

func gemmPar(a, b, c []float64, n int) {
	var wg sync.WaitGroup
	wg.Add(8)
	for t := 0; t < 8; t++ {
		r0 := (t * n) / 8
		r1 := ((t + 1) * n) / 8
		go func(s, e int) {
			defer wg.Done()
			gemmStrip(a, b, c, n, s, e)
		}(r0, r1)
	}
	wg.Wait()
}

func luSolve(aIn, bIn, x []float64, n int, lu []float64, piv []int) {
	copy(lu, aIn)
	for i := 0; i < n; i++ {
		piv[i] = i
	}
	for k := 0; k < n; k++ {
		p := k
		mx := math.Abs(lu[k*n+k])
		for i := k + 1; i < n; i++ {
			v := math.Abs(lu[i*n+k])
			if v > mx {
				mx = v
				p = i
			}
		}
		if p != k {
			piv[k], piv[p] = piv[p], piv[k]
			for j := 0; j < n; j++ {
				lu[k*n+j], lu[p*n+j] = lu[p*n+j], lu[k*n+j]
			}
		}
		invPv := 1.0 / lu[k*n+k]
		for i := k + 1; i < n; i++ {
			mult := lu[i*n+k] * invPv
			lu[i*n+k] = mult
			li := lu[i*n:]
			lk := lu[k*n:]
			for j := k + 1; j < n; j++ {
				li[j] -= mult * lk[j]
			}
		}
	}
	for i := 0; i < n; i++ {
		x[i] = bIn[piv[i]]
	}
	for i := 0; i < n; i++ {
		s := x[i]
		li := lu[i*n:]
		for j := 0; j < i; j++ {
			s -= li[j] * x[j]
		}
		x[i] = s
	}
	for i := n - 1; i >= 0; i-- {
		s := x[i]
		li := lu[i*n:]
		for j := i + 1; j < n; j++ {
			s -= li[j] * x[j]
		}
		x[i] = s / li[i]
	}
}

func cholExec(a, l []float64, n int) {
	for i := range l {
		l[i] = 0
	}
	for i := 0; i < n; i++ {
		li := l[i*n:]
		for j := 0; j < i; j++ {
			lj := l[j*n:]
			s := 0.0
			for k := 0; k < j; k++ {
				s += li[k] * lj[k]
			}
			li[j] = (a[i*n+j] - s) / lj[j]
		}
		s := 0.0
		for k := 0; k < i; k++ {
			s += li[k] * li[k]
		}
		li[i] = math.Sqrt(a[i*n+i] - s)
	}
}

func qrExec(aIn, q, r []float64, n int, v []float64) {
	copy(r, aIn)
	for i := range q {
		q[i] = 0
	}
	for i := 0; i < n; i++ {
		q[i*n+i] = 1.0
	}
	w := make([]float64, n)
	for k := 0; k < n; k++ {
		ss := 0.0
		for i := k; i < n; i++ {
			val := r[i*n+k]
			v[i] = val
			ss += val * val
		}
		norm := math.Sqrt(ss)
		x0 := v[k]
		rkk := -norm
		if x0 < 0.0 {
			rkk = norm
		}
		v[k] = x0 - rkk
		vss := 0.0
		for i := k; i < n; i++ {
			vss += v[i] * v[i]
		}
		beta := 0.0
		if vss > 0.0 {
			beta = 2.0 / vss
		}
		for j := k; j < n; j++ {
			w[j] = 0.0
		}
		for i := k; i < n; i++ {
			vi := v[i]
			ri := r[i*n:]
			for j := k; j < n; j++ {
				w[j] += vi * ri[j]
			}
		}
		for i := k; i < n; i++ {
			sc := beta * v[i]
			ri := r[i*n:]
			for j := k; j < n; j++ {
				ri[j] -= sc * w[j]
			}
		}
		for j := 0; j < n; j++ {
			qj := q[j*n:]
			dot := 0.0
			for i := k; i < n; i++ {
				dot += qj[i] * v[i]
			}
			sc := beta * dot
			for i := k; i < n; i++ {
				qj[i] -= sc * v[i]
			}
		}
	}
}

func main() {
	wl := "fft_64k"
	if len(os.Args) > 1 {
		wl = os.Args[1]
	}
	reps := 3
	if len(os.Args) > 2 {
		if v, err := strconv.Atoi(os.Args[2]); err == nil && v > 0 {
			reps = v
		}
	}

	switch {
	case wl == "fft_64k" || wl == "fft_1m":
		n := 65536
		var s1, s2 uint32 = 101, 102
		if wl == "fft_1m" {
			n, s1, s2 = 1048576, 103, 104
		}
		ire, iim := genVec(n, s1), genVec(n, s2)
		ore, oim := make([]float64, n), make([]float64, n)
		p := makePlan(n)
		fftExec(ire, iim, ore, oim, p)
		t0 := time.Now()
		for r := 0; r < reps; r++ {
			fftExec(ire, iim, ore, oim, p)
		}
		ms := float64(time.Since(t0).Nanoseconds()) / float64(reps) / 1e6
		ck := ore[0] + oim[0] + (ore[17] - oim[17]) + ore[n/2] + ore[n-1]
		et, ef := 0.0, 0.0
		for i := 0; i < n; i++ {
			et += ire[i]*ire[i] + iim[i]*iim[i]
			ef += ore[i]*ore[i] + oim[i]*oim[i]
		}
		fmt.Printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL %.6e\n", wl, ms, ck, math.Abs(et-ef/float64(n))/et)
	case wl == "rfft_1m":
		n := 1048576
		m := n >> 1
		x := genVec(n, 105)
		ore, oim := make([]float64, m+1), make([]float64, m+1)
		zre, zim, fre, fim := make([]float64, m), make([]float64, m), make([]float64, m), make([]float64, m)
		rwRe, rwIm := make([]float64, m+1), make([]float64, m+1)
		for k := 0; k <= m; k++ {
			a := 2.0 * math.Pi * float64(k) / float64(n)
			rwRe[k], rwIm[k] = math.Cos(a), -math.Sin(a)
		}
		p := makePlan(m)
		rfftExec(x, ore, oim, p, rwRe, rwIm, zre, zim, fre, fim)
		t0 := time.Now()
		for r := 0; r < reps; r++ {
			rfftExec(x, ore, oim, p, rwRe, rwIm, zre, zim, fre, fim)
		}
		ms := float64(time.Since(t0).Nanoseconds()) / float64(reps) / 1e6
		ck := ore[0] + (ore[17] - oim[17]) + ore[m]
		et, ef := 0.0, 0.0
		for i := 0; i < n; i++ {
			et += x[i] * x[i]
		}
		for i := 0; i <= m; i++ {
			ef += ore[i]*ore[i] + oim[i]*oim[i]
		}
		ef = (2.0*ef - ore[0]*ore[0] - ore[m]*ore[m]) / float64(n)
		fmt.Printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL %.6e\n", wl, ms, ck, math.Abs(et-ef)/et)
	case wl == "fft2_512":
		m := 512
		tot := m * m
		ire, iim := genVec(tot, 106), genVec(tot, 107)
		ore, oim, tre, tim := make([]float64, tot), make([]float64, tot), make([]float64, tot), make([]float64, tot)
		cr, ci, dr, di := make([]float64, m), make([]float64, m), make([]float64, m), make([]float64, m)
		p := makePlan(m)
		fft2Exec(ire, iim, ore, oim, m, p, tre, tim, cr, ci, dr, di)
		t0 := time.Now()
		for r := 0; r < reps; r++ {
			fft2Exec(ire, iim, ore, oim, m, p, tre, tim, cr, ci, dr, di)
		}
		ms := float64(time.Since(t0).Nanoseconds()) / float64(reps) / 1e6
		ck := ore[0] + oim[0] + (ore[513] - oim[513]) + ore[tot-1]
		et, ef := 0.0, 0.0
		for i := 0; i < tot; i++ {
			et += ire[i]*ire[i] + iim[i]*iim[i]
			ef += ore[i]*ore[i] + oim[i]*oim[i]
		}
		fmt.Printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL %.6e\n", wl, ms, ck, math.Abs(et-ef/float64(tot))/et)
	case strings.HasPrefix(wl, "gemm_"):
		n := 512
		var s1, s2 uint32 = 203, 204
		if strings.Contains(wl, "256") {
			n, s1, s2 = 256, 201, 202
		}
		par := strings.Contains(wl, "8c")
		a, b, c := genVec(n*n, s1), genVec(n*n, s2), make([]float64, n*n)
		if par {
			gemmPar(a, b, c, n)
		} else {
			gemmStrip(a, b, c, n, 0, n)
		}
		t0 := time.Now()
		for r := 0; r < reps; r++ {
			if par {
				gemmPar(a, b, c, n)
			} else {
				gemmStrip(a, b, c, n, 0, n)
			}
		}
		ms := float64(time.Since(t0).Nanoseconds()) / float64(reps) / 1e6
		sum := 0.0
		for _, v := range c {
			sum += v
		}
		fmt.Printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL 0.0\n", wl, ms, sum+(c[0]-c[n*n-1]))
	case wl == "lu_solve_256":
		n := 256
		a, b := genVec(n*n, 301), genVec(n, 302)
		x, lu, piv := make([]float64, n), make([]float64, n*n), make([]int, n)
		luSolve(a, b, x, n, lu, piv)
		t0 := time.Now()
		for r := 0; r < reps; r++ {
			luSolve(a, b, x, n, lu, piv)
		}
		ms := float64(time.Since(t0).Nanoseconds()) / float64(reps) / 1e6
		sum, rn, bn := 0.0, 0.0, 0.0
		for i := 0; i < n; i++ {
			sum += x[i]
			bn += b[i] * b[i]
			ax := 0.0
			for j := 0; j < n; j++ {
				ax += a[i*n+j] * x[j]
			}
			d := ax - b[i]
			rn += d * d
		}
		fmt.Printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL %.6e\n", wl, ms, sum+x[0]-x[n-1], math.Sqrt(rn/bn))
	case wl == "chol_256":
		n := 256
		m := genVec(n*n, 401)
		mt := make([]float64, n*n)
		for i := 0; i < n; i++ {
			for j := 0; j < n; j++ {
				mt[j*n+i] = m[i*n+j]
			}
		}
		spd, l := make([]float64, n*n), make([]float64, n*n)
		gemmStrip(mt, m, spd, n, 0, n)
		for i := 0; i < n; i++ {
			spd[i*n+i] += float64(n)
		}
		cholExec(spd, l, n)
		t0 := time.Now()
		for r := 0; r < reps; r++ {
			cholExec(spd, l, n)
		}
		ms := float64(time.Since(t0).Nanoseconds()) / float64(reps) / 1e6
		sum, rn, an := 0.0, 0.0, 0.0
		for i := 0; i < n*n; i++ {
			sum += l[i]
			an += spd[i] * spd[i]
		}
		for i := 0; i < n; i++ {
			for j := 0; j < n; j++ {
				lim := i
				if j < lim {
					lim = j
				}
				s := 0.0
				for k := 0; k <= lim; k++ {
					s += l[i*n+k] * l[j*n+k]
				}
				d := spd[i*n+j] - s
				rn += d * d
			}
		}
		fmt.Printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL %.6e\n", wl, ms, sum+l[0]+l[n*n-1], math.Sqrt(rn/an))
	case wl == "qr_256":
		n := 256
		a := genVec(n*n, 501)
		q, rm, v := make([]float64, n*n), make([]float64, n*n), make([]float64, n)
		qrExec(a, q, rm, n, v)
		t0 := time.Now()
		for r := 0; r < reps; r++ {
			qrExec(a, q, rm, n, v)
		}
		ms := float64(time.Since(t0).Nanoseconds()) / float64(reps) / 1e6
		ck, an, rn := 0.0, 0.0, 0.0
		for i := 0; i < n; i++ {
			ck += math.Abs(rm[i*n+i])
		}
		qrp := make([]float64, n*n)
		gemmStrip(q, rm, qrp, n, 0, n)
		for i := 0; i < n*n; i++ {
			an += a[i] * a[i]
			d := a[i] - qrp[i]
			rn += d * d
		}
		fmt.Printf("WORKLOAD %s MS %.6f CHECKSUM %.15g RESIDUAL %.6e\n", wl, ms, ck, math.Sqrt(rn/an))
	default:
		panic("unknown workload: " + wl)
	}
}
