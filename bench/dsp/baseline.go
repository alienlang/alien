// bench/dsp/baseline.go -- Go baseline arm for bench/dsp: SOS IIR, direct FIR, FFT overlap-add convolution, and
// polyphase resampling + mel spectrogram (1 goroutine, or 8 goroutines for resmel8).
// Usage: baseline_go <iir|fir|fftconv|resmel|resmel8> <data-dir> <reps>
// Same algorithms and inputs as bench/dsp/baseline.c; prints "RESULT <workload> <median-ms> <checksum>" and writes
// out_go_<workload>.bin.
package main

import (
	"encoding/binary"
	"fmt"
	"math"
	"os"
	"sort"
	"strconv"
	"sync"
	"time"
)

func readF64(dir, name string) []float64 {
	b, err := os.ReadFile(dir + "/" + name)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(2)
	}
	v := make([]float64, len(b)/8)
	for i := range v {
		v[i] = math.Float64frombits(binary.LittleEndian.Uint64(b[8*i:]))
	}
	return v
}

func writeF64(dir, name string, v []float64) {
	b := make([]byte, 8*len(v))
	for i, x := range v {
		binary.LittleEndian.PutUint64(b[8*i:], math.Float64bits(x))
	}
	if err := os.WriteFile(dir+"/"+name, b, 0o644); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(2)
	}
}

func sosfilt(sos, x []float64) []float64 {
	y := append([]float64(nil), x...)
	for s := 0; s+5 < len(sos); s += 6 {
		b0, b1, b2, a1, a2 := sos[s], sos[s+1], sos[s+2], sos[s+4], sos[s+5]
		z1, z2 := 0.0, 0.0
		for i, xi := range y {
			yi := b0*xi + z1
			z1 = b1*xi - a1*yi + z2
			z2 = b2*xi - a2*yi
			y[i] = yi
		}
	}
	return y
}

// dot4 sums h[k] * x[j-k] for k in [k0, k1) with four accumulators (exp.dsp's summation order).
func dot4(h, x []float64, j, k0, k1 int) float64 {
	cnt := k1 - k0
	if cnt <= 0 {
		return 0
	}
	k4 := k0 + (cnt - (cnt & 3))
	s0, s1, s2, s3 := 0.0, 0.0, 0.0, 0.0
	k := k0
	for ; k < k4; k += 4 {
		jk := j - k
		s0 += h[k] * x[jk]
		s1 += h[k+1] * x[jk-1]
		s2 += h[k+2] * x[jk-2]
		s3 += h[k+3] * x[jk-3]
	}
	for ; k < k1; k++ {
		s0 += h[k] * x[j-k]
	}
	return (s0 + s1) + (s2 + s3)
}

func firFilter(h, x []float64) []float64 {
	nt := len(h)
	y := make([]float64, len(x))
	for j := range x {
		kk := nt
		if j+1 < nt {
			kk = j + 1
		}
		y[j] = dot4(h, x, j, 0, kk)
	}
	return y
}

type fftPlan struct {
	n      int
	wr, wi []float64
	rev    []int
}

func newFFT(n int) *fftPlan {
	p := &fftPlan{n: n, wr: make([]float64, n/2), wi: make([]float64, n/2), rev: make([]int, n)}
	for k := 0; k < n/2; k++ {
		p.wr[k] = math.Cos(-2 * math.Pi * float64(k) / float64(n))
		p.wi[k] = math.Sin(-2 * math.Pi * float64(k) / float64(n))
	}
	bits := 0
	for (1 << bits) < n {
		bits++
	}
	for i := 0; i < n; i++ {
		r := 0
		for b := 0; b < bits; b++ {
			r |= ((i >> b) & 1) << (bits - 1 - b)
		}
		p.rev[i] = r
	}
	return p
}

func (p *fftPlan) exec(re, im []float64) {
	n := p.n
	for i := 0; i < n; i++ {
		if r := p.rev[i]; r > i {
			re[i], re[r] = re[r], re[i]
			im[i], im[r] = im[r], im[i]
		}
	}
	for l := 2; l <= n; l <<= 1 {
		half, step := l>>1, n/l
		for i := 0; i < n; i += l {
			for k := 0; k < half; k++ {
				wr, wi := p.wr[k*step], p.wi[k*step]
				a, b := i+k, i+k+half
				tr := re[b]*wr - im[b]*wi
				ti := re[b]*wi + im[b]*wr
				re[b], im[b] = re[a]-tr, im[a]-ti
				re[a] += tr
				im[a] += ti
			}
		}
	}
}

type rfftPlan struct {
	n              int
	half           *fftPlan
	cr, ci, zr, zi []float64
}

func newRFFT(n int) *rfftPlan {
	p := &rfftPlan{n: n, half: newFFT(n / 2), cr: make([]float64, n/2+1), ci: make([]float64, n/2+1),
		zr: make([]float64, n/2), zi: make([]float64, n/2)}
	for k := 0; k <= n/2; k++ {
		p.cr[k] = math.Cos(-2 * math.Pi * float64(k) / float64(n))
		p.ci[k] = math.Sin(-2 * math.Pi * float64(k) / float64(n))
	}
	return p
}

func (p *rfftPlan) forward(x, or, oi []float64) {
	m := p.n / 2
	for k := 0; k < m; k++ {
		p.zr[k], p.zi[k] = x[2*k], x[2*k+1]
	}
	p.half.exec(p.zr, p.zi)
	or[0], oi[0] = p.zr[0]+p.zi[0], 0
	or[m], oi[m] = p.zr[0]-p.zi[0], 0
	for k := 1; k < m; k++ {
		ar, ai, br, bi := p.zr[k], p.zi[k], p.zr[m-k], -p.zi[m-k]
		er, ei := 0.5*(ar+br), 0.5*(ai+bi)
		odr, odi := 0.5*(ai-bi), -0.5*(ar-br)
		wr, wi := p.cr[k], p.ci[k]
		or[k] = er + wr*odr - wi*odi
		oi[k] = ei + wr*odi + wi*odr
	}
}

func (p *rfftPlan) inverse(sr, si, x []float64) {
	m := p.n / 2
	for k := 0; k < m; k++ {
		ar, ai, br, bi := sr[k], si[k], sr[m-k], -si[m-k]
		er, ei := 0.5*(ar+br), 0.5*(ai+bi)
		dr, di := 0.5*(ar-br), 0.5*(ai-bi)
		wr, wi := p.cr[k], -p.ci[k]
		odr, odi := dr*wr-di*wi, dr*wi+di*wr
		p.zr[k] = er - odi
		p.zi[k] = -(ei + odr)
	}
	p.half.exec(p.zr, p.zi)
	s := 1.0 / float64(m)
	for k := 0; k < m; k++ {
		x[2*k], x[2*k+1] = p.zr[k]*s, -p.zi[k]*s
	}
}

func fftConvolve(x, h []float64) []float64 {
	n, k := len(x), len(h)
	m := 1
	for m < 4*k {
		m <<= 1
	}
	l, total := m-k+1, n+k-1
	p := newRFFT(m)
	buf := make([]float64, m)
	hr, hi := make([]float64, m/2+1), make([]float64, m/2+1)
	xr, xi := make([]float64, m/2+1), make([]float64, m/2+1)
	yb := make([]float64, m)
	copy(buf, h)
	p.forward(buf, hr, hi)
	y := make([]float64, total)
	for start := 0; start < n; start += l {
		cnt := l
		if start+l >= n {
			cnt = n - start
		}
		for i := range buf {
			buf[i] = 0
		}
		copy(buf, x[start:start+cnt])
		p.forward(buf, xr, xi)
		for b := 0; b <= m/2; b++ {
			r := xr[b]*hr[b] - xi[b]*hi[b]
			i := xr[b]*hi[b] + xi[b]*hr[b]
			xr[b], xi[b] = r, i
		}
		p.inverse(xr, xi, yb)
		keep := m
		if start+m >= total {
			keep = total - start
		}
		for i := 0; i < keep; i++ {
			y[start+i] += yb[i]
		}
	}
	return y
}

type resMel struct{ up, down, pre, nOut, nm int }

func resample(x []float64, ph [][]float64, r resMel, k0 int, out []float64) {
	nIn := len(x)
	for o := range out {
		q := (k0 + o + r.pre) * r.down
		ip := q / r.up
		p := ph[q%r.up]
		t0 := 0
		if ip >= nIn {
			t0 = ip - nIn + 1
		}
		tn := ip + 1
		if len(p) < tn {
			tn = len(p)
		}
		out[o] = dot4(p, x, ip, t0, tn)
	}
}

func melFrames(sig, win, fb []float64, lo, hi []int, nm, f0 int, out []float64) {
	nfft := len(win)
	nb := nfft/2 + 1
	p := newRFFT(nfft)
	seg, sr, si, pw := make([]float64, nfft), make([]float64, nb), make([]float64, nb), make([]float64, nb)
	for fi := 0; fi*nm < len(out); fi++ {
		s := sig[(f0+fi)*512:]
		for i := 0; i < nfft; i++ {
			seg[i] = s[i] * win[i]
		}
		p.forward(seg, sr, si)
		for b := 0; b < nb; b++ {
			pw[b] = sr[b]*sr[b] + si[b]*si[b]
		}
		for m := 0; m < nm; m++ {
			w := fb[m*nb:]
			acc := 0.0
			for b := lo[m]; b < hi[m]; b++ {
				acc += w[b] * pw[b]
			}
			out[fi*nm+m] = acc
		}
	}
}

func resmel(x, hp, win, fb []float64, r resMel, threads int) []float64 {
	ph := make([][]float64, r.up)
	for p := 0; p < r.up; p++ {
		for i := p; i < len(hp); i += r.up {
			ph[p] = append(ph[p], hp[i])
		}
	}
	y := make([]float64, r.nOut)
	var wg sync.WaitGroup
	for t := 0; t < threads; t++ {
		k0, k1 := r.nOut*t/threads, r.nOut*(t+1)/threads
		wg.Add(1)
		go func() { defer wg.Done(); resample(x, ph, r, k0, y[k0:k1]) }()
	}
	wg.Wait()
	nfft := len(win)
	pad, nb := nfft/2, nfft/2+1
	sig := make([]float64, r.nOut+2*pad)
	copy(sig[pad:], y)
	frames := 1 + (len(sig)-nfft)/512
	lo, hi := make([]int, r.nm), make([]int, r.nm)
	for m := 0; m < r.nm; m++ {
		row := fb[m*nb : (m+1)*nb]
		a, z := 0, nb-1
		for a < nb && row[a] == 0 {
			a++
		}
		for z >= a && row[z] == 0 {
			z--
		}
		lo[m] = a
		hi[m] = z + 1
		if hi[m] < a {
			hi[m] = a
		}
	}
	out := make([]float64, frames*r.nm)
	for t := 0; t < threads; t++ {
		f0, f1 := frames*t/threads, frames*(t+1)/threads
		wg.Add(1)
		go func() { defer wg.Done(); melFrames(sig, win, fb, lo, hi, r.nm, f0, out[f0*r.nm:f1*r.nm]) }()
	}
	wg.Wait()
	return out
}

func main() {
	if len(os.Args) < 4 {
		fmt.Fprintln(os.Stderr, "usage: baseline_go <workload> <dir> <reps>")
		os.Exit(2)
	}
	wl, dir := os.Args[1], os.Args[2]
	reps, _ := strconv.Atoi(os.Args[3])
	if reps < 1 {
		reps = 1
	}
	x, sos, fir, ir := readF64(dir, "x.bin"), readF64(dir, "sos.bin"), readF64(dir, "fir.bin"), readF64(dir, "ir.bin")
	hp, win, fb, par := readF64(dir, "hq.bin"), readF64(dir, "win.bin"), readF64(dir, "melfb.bin"), readF64(dir, "params.bin")
	r := resMel{int(par[0]), int(par[1]), int(par[2]), int(par[3]), int(par[4])}
	var out []float64
	times := []float64{}
	for rep := 0; rep <= reps; rep++ {
		t0 := time.Now()
		switch wl {
		case "iir":
			out = sosfilt(sos, x)
		case "fir":
			out = firFilter(fir, x)
		case "fftconv":
			out = fftConvolve(x, ir)
		case "resmel":
			out = resmel(x, hp, win, fb, r, 1)
		case "resmel8":
			out = resmel(x, hp, win, fb, r, 8)
		default:
			fmt.Fprintln(os.Stderr, "unknown workload", wl)
			os.Exit(2)
		}
		if rep > 0 {
			times = append(times, float64(time.Since(t0).Nanoseconds())/1e6)
		}
	}
	sort.Float64s(times)
	sum := 0.0
	for _, v := range out {
		sum += v
	}
	writeF64(dir, "out_go_"+wl+".bin", out)
	fmt.Printf("RESULT %s %.3f %.17g\n", wl, times[len(times)/2], sum)
}
