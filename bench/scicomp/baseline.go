// bench/scicomp/baseline.go -- Go baseline for the exp.sparse / exp.ode / exp.interp benchmark.
// Build: go build -o baseline_go baseline.go
// Usage: ./baseline_go <workload> <reps>
// Mirrors bench/scicomp/baseline.c and bench_scicomp.aln (same inputs, algorithms and checksums).
package main

import (
	"fmt"
	"math"
	"os"
	"strconv"
	"sync"
	"time"
)

type csr struct {
	n   int
	p   []int
	ind []int
	dat []float64
}

func poisson(nx, ny int) csr {
	n := nx * ny
	a := csr{n: n, p: make([]int, n+1)}
	for k := 0; k < n; k++ {
		i, j := k/ny, k%ny
		a.p[k] = len(a.ind)
		if i > 0 {
			a.ind = append(a.ind, k-ny)
			a.dat = append(a.dat, -1.0)
		}
		if j > 0 {
			a.ind = append(a.ind, k-1)
			a.dat = append(a.dat, -1.0)
		}
		a.ind = append(a.ind, k)
		a.dat = append(a.dat, 4.0)
		if j < ny-1 {
			a.ind = append(a.ind, k+1)
			a.dat = append(a.dat, -1.0)
		}
		if i < nx-1 {
			a.ind = append(a.ind, k+ny)
			a.dat = append(a.dat, -1.0)
		}
	}
	a.p[n] = len(a.ind)
	return a
}

func spmvRows(a *csr, x, y []float64, r0, r1 int) {
	for i := r0; i < r1; i++ {
		s := 0.0
		for k := a.p[i]; k < a.p[i+1]; k++ {
			s += a.dat[k] * x[a.ind[k]]
		}
		y[i] = s
	}
}

func spmv(a *csr, x, y []float64) { spmvRows(a, x, y, 0, a.n) }

func spmvPar(a *csr, x, y []float64) {
	var wg sync.WaitGroup
	chunk := (a.n + 7) / 8
	for c := 0; c < 8; c++ {
		r0, r1 := c*chunk, (c+1)*chunk
		if r1 > a.n {
			r1 = a.n
		}
		wg.Add(1)
		go func(r0, r1 int) { defer wg.Done(); spmvRows(a, x, y, r0, r1) }(r0, r1)
	}
	wg.Wait()
}

func dot(a, b []float64) float64 {
	s := 0.0
	for i := range a {
		s += a[i] * b[i]
	}
	return s
}

func pcg(a *csr, b, x []float64, rtol float64, maxit int) int {
	n := a.n
	dinv := make([]float64, n)
	for i := 0; i < n; i++ {
		for k := a.p[i]; k < a.p[i+1]; k++ {
			if a.ind[k] == i {
				dinv[i] = 1.0 / a.dat[k]
			}
		}
	}
	r := append([]float64(nil), b...)
	z, p, q := make([]float64, n), make([]float64, n), make([]float64, n)
	thresh := rtol * math.Sqrt(dot(b, b))
	it := 0
	if math.Sqrt(dot(r, r)) > thresh {
		for i := 0; i < n; i++ {
			z[i] = dinv[i] * r[i]
		}
		rz := dot(r, z)
		copy(p, z)
		for it < maxit {
			spmv(a, p, q)
			alpha := rz / dot(p, q)
			for i := 0; i < n; i++ {
				x[i] += alpha * p[i]
			}
			for i := 0; i < n; i++ {
				r[i] -= alpha * q[i]
			}
			rn := math.Sqrt(dot(r, r))
			it++
			if !(rn > thresh) {
				break
			}
			for i := 0; i < n; i++ {
				z[i] = dinv[i] * r[i]
			}
			rz1 := dot(r, z)
			beta := rz1 / rz
			for i := 0; i < n; i++ {
				p[i] = z[i] + beta*p[i]
			}
			rz = rz1
		}
	}
	return it
}

func emit(name string, ns float64, reps int, ck, res float64) {
	fmt.Printf("WORKLOAD %s MS %.6f CHECKSUM %.17g RESIDUAL %.17g\n", name, ns/(float64(reps)*1e6), ck, res)
}

func runPcg(reps int) {
	a := poisson(200, 200)
	n := a.n
	b := make([]float64, n)
	for i := range b {
		b[i] = 1.0
	}
	x := make([]float64, n)
	it := pcg(&a, b, x, 1e-10, 10000)
	t0 := time.Now()
	for k := 0; k < reps; k++ {
		for i := range x {
			x[i] = 0
		}
		it = pcg(&a, b, x, 1e-10, 10000)
	}
	ns := float64(time.Since(t0).Nanoseconds())
	res := make([]float64, n)
	spmv(&a, x, res)
	rr, sx := 0.0, 0.0
	for i := 0; i < n; i++ {
		rr += (b[i] - res[i]) * (b[i] - res[i])
		sx += x[i]
	}
	emit("pcg_poisson200", ns, reps, sx+float64(it), math.Sqrt(rr)/200.0)
}

func runSpmv(name string, par bool, reps int) {
	a := poisson(200, 200)
	n := a.n
	x, y := make([]float64, n), make([]float64, n)
	for k := 0; k < n; k++ {
		x[k] = 1.0 + 0.1*float64(k%7)
	}
	do := func() {
		if par {
			spmvPar(&a, x, y)
		} else {
			spmv(&a, x, y)
		}
	}
	for k := 0; k < 10; k++ {
		do()
	}
	acc := 0.0
	t0 := time.Now()
	for k := 100 * reps; k > 0; k-- {
		do()
		acc += y[(k*7919)%40000]
	}
	ns := float64(time.Since(t0).Nanoseconds())
	spmv(&a, x, y)
	s := 0.0
	for _, v := range y {
		s += v
	}
	emit(name, ns, reps, acc+s, 0.0)
}

type rhs func(t float64, y, f []float64)

func rmsScaled(v, s []float64) float64 {
	acc := 0.0
	for i := range v {
		q := v[i] / s[i]
		acc += q * q
	}
	return math.Sqrt(acc) / math.Sqrt(float64(len(v)))
}

func selectInitialStep(f rhs, t0 float64, y0 []float64, t1 float64, f0 []float64, order, rtol, atol float64) float64 {
	n := len(y0)
	span := math.Abs(t1 - t0)
	scale := make([]float64, n)
	for i := range y0 {
		scale[i] = atol + math.Max(math.Abs(y0[i]), math.Abs(y0[i]))*rtol
	}
	d0, d1 := rmsScaled(y0, scale), rmsScaled(f0, scale)
	h0 := 1e-6
	if !(d0 < 1e-5 || d1 < 1e-5) {
		h0 = 0.01 * (d0 / d1)
	}
	h0 = math.Min(h0, span)
	y1, f1, df := make([]float64, n), make([]float64, n), make([]float64, n)
	for i := range y0 {
		y1[i] = h0*f0[i] + y0[i]
	}
	f(t0+h0, y1, f1)
	for i := range y0 {
		df[i] = f1[i] - f0[i]
	}
	d2 := rmsScaled(df, scale) / h0
	var h1 float64
	if !(d1 > 1e-15) && !(d2 > 1e-15) {
		h1 = math.Max(1e-6, h0*0.001)
	} else {
		h1 = math.Pow(0.01/math.Max(d1, d2), 1.0/(order+1.0))
	}
	return math.Min(math.Min(100.0*h0, h1), span)
}

func errNorm(e, y, y1 []float64, rtol, atol float64) float64 {
	s := make([]float64, len(y))
	for i := range y {
		s[i] = atol + math.Max(math.Abs(y[i]), math.Abs(y1[i]))*rtol
	}
	return rmsScaled(e, s)
}

func minStep(t float64) float64 { return 10.0 * math.Max(math.Abs(t)*2.220446049250313e-16, 4.9406564584124654e-324) }

func cbrtNewton(x float64) float64 {
	g := 1.0
	for {
		if x > 8.0*(g*(g*g)) {
			g *= 2.0
		} else if x < 0.125*(g*(g*g)) {
			g *= 0.5
		} else {
			break
		}
	}
	for i := 0; i < 8; i++ {
		g = (2.0*g + x/(g*g)) / 3.0
	}
	return g
}

func vdp(t float64, y, f []float64) { f[0] = y[1]; f[1] = 1000.0*((1.0-y[0]*y[0])*y[1]) - y[0] }

func rodas3Vdp() (float64, int) {
	t, t1, rtol, atol := 0.0, 3000.0, 1e-6, 1e-9
	y := []float64{2.0, 0.0}
	f0 := make([]float64, 2)
	vdp(t, y, f0)
	h := selectInitialStep(vdp, t, y, t1, f0, 2.0, rtol, atol)
	rejLast, rejMore, hasJ := false, false, false
	jm, dfdt, ft := make([]float64, 4), make([]float64, 2), make([]float64, 2)
	nacc := 0
	for t < t1 {
		mins := minStep(t)
		habs0 := h
		if !(habs0 > mins) {
			break
		}
		if !hasJ {
			jm[0], jm[1], jm[2], jm[3] = 0.0, 1.0, -2000.0*(y[0]*y[1])-1.0, 1000.0*(1.0-y[0]*y[0])
			dt := 1.4901161193847656e-08 * math.Max(1e-5, math.Abs(t))
			dte := (t + dt) - t
			vdp(t+dte, y, ft)
			for i := 0; i < 2; i++ {
				dfdt[i] = (ft[i] - f0[i]) * (1.0 / dte)
			}
			hasJ = true
		}
		tn := t + habs0
		if tn > t1 {
			tn = t1
		}
		hh := tn - t
		h = math.Abs(hh)
		a00, a01, a10, a11 := jm[0]*-1.0+1.0/(hh*0.5), jm[1]*-1.0, jm[2]*-1.0, jm[3]*-1.0+1.0/(hh*0.5)
		piv := [2]int{0, 1}
		if math.Abs(a10) > math.Abs(a00) {
			a00, a10 = a10, a00
			a01, a11 = a11, a01
			piv = [2]int{1, 0}
		}
		if a00 == 0.0 || a11-(a10/a00)*a01 == 0.0 {
			if rejMore {
				h *= 0.1
			} else {
				h *= 0.5
			}
			rejMore, rejLast = rejLast, true
			continue
		}
		l := a10 / a00
		u11 := a11 - l*a01
		solve := func(b [2]float64) [2]float64 {
			z0 := b[piv[0]]
			z1 := b[piv[1]] - l*z0
			x1 := z1 / u11
			return [2]float64{(z0 - a01*x1) / a00, x1}
		}
		hi := 1.0 / hh
		var rh [2]float64
		for i := 0; i < 2; i++ {
			rh[i] = (hh*0.5)*dfdt[i] + f0[i]
		}
		k1 := solve(rh)
		for i := 0; i < 2; i++ {
			rh[i] = (hh*1.5)*dfdt[i] + ((4.0*hi)*k1[i] + f0[i])
		}
		k2 := solve(rh)
		y3 := []float64{2.0*k1[0] + y[0], 2.0*k1[1] + y[1]}
		f3 := make([]float64, 2)
		vdp(t+hh, y3, f3)
		for i := 0; i < 2; i++ {
			rh[i] = (-hi)*k2[i] + (hi*k1[i] + f3[i])
		}
		k3 := solve(rh)
		y4 := []float64{1.0*k3[0] + (2.0*k1[0] + y[0]), 1.0*k3[1] + (2.0*k1[1] + y[1])}
		f4 := make([]float64, 2)
		vdp(t+hh, y4, f4)
		for i := 0; i < 2; i++ {
			rh[i] = ((-8.0/3.0)*hi)*k3[i] + ((-hi)*k2[i] + (hi*k1[i] + f4[i]))
		}
		k4 := solve(rh)
		yn := []float64{1.0*k4[0] + y4[0], 1.0*k4[1] + y4[1]}
		err := math.Max(1e-10, errNorm(k4[:], y, yn, rtol, atol))
		if !math.IsInf(err, 0) && !math.IsNaN(err) && !(err > 1.0) {
			fnew := make([]float64, 2)
			vdp(tn, yn, fnew)
			fac := math.Min(6.0, math.Max(0.2, 0.9/cbrtNewton(err)))
			hn := h * fac
			if rejLast {
				hn = math.Min(hn, h)
			}
			t, y, f0, h = tn, yn, fnew, hn
			rejLast, rejMore, hasJ = false, false, false
			nacc++
		} else {
			fac := 0.2
			if !math.IsInf(err, 0) && !math.IsNaN(err) {
				fac = math.Max(0.2, 0.9/cbrtNewton(err))
			}
			if rejMore {
				h *= 0.1
			} else {
				h *= fac
			}
			rejMore, rejLast = rejLast, true
		}
	}
	return y[0], nacc
}

func runVdp(reps int) {
	y0, n := rodas3Vdp()
	t0 := time.Now()
	for k := 0; k < reps; k++ {
		y0, n = rodas3Vdp()
	}
	emit("vdp_rodas3", float64(time.Since(t0).Nanoseconds()), reps, y0+1e-6*float64(n), 0.0)
}

func lorenz(t float64, y, f []float64) {
	f[0] = 10.0 * (y[1] - y[0])
	f[1] = y[0]*(28.0-y[2]) - y[1]
	f[2] = y[0]*y[1] - (8.0/3.0)*y[2]
}

var ra = [5][5]float64{
	{1.0 / 5.0},
	{3.0 / 40.0, 9.0 / 40.0},
	{44.0 / 45.0, -56.0 / 15.0, 32.0 / 9.0},
	{19372.0 / 6561.0, -25360.0 / 2187.0, 64448.0 / 6561.0, -212.0 / 729.0},
	{9017.0 / 3168.0, -355.0 / 33.0, 46732.0 / 5247.0, 49.0 / 176.0, -5103.0 / 18656.0}}
var rb = [6]float64{35.0 / 384.0, 0.0, 500.0 / 1113.0, 125.0 / 192.0, -2187.0 / 6784.0, 11.0 / 84.0}
var rc = [6]float64{0.0, 1.0 / 5.0, 3.0 / 10.0, 4.0 / 5.0, 8.0 / 9.0, 1.0}
var re = [7]float64{-71.0 / 57600.0, 0.0, 71.0 / 16695.0, -71.0 / 1920.0, 17253.0 / 339200.0, -22.0 / 525.0, 1.0 / 40.0}

func rk45(f rhs, y0 []float64, t1, rtol, atol float64) ([]float64, int) {
	t := 0.0
	y := append([]float64(nil), y0...)
	fy := make([]float64, 3)
	f(t, y, fy)
	habs := selectInitialStep(f, t, y, t1, fy, 4.0, rtol, atol)
	var k [7][]float64
	for i := range k {
		k[i] = make([]float64, 3)
	}
	ys, yn, e := make([]float64, 3), make([]float64, 3), make([]float64, 3)
	rejected := false
	nacc := 0
	for t < t1 {
		mins := minStep(t)
		if !rejected && habs < mins {
			habs = mins
		}
		if habs < mins {
			break
		}
		tn := t + habs
		if tn > t1 {
			tn = t1
		}
		h := tn - t
		copy(k[0], fy)
		for s := 1; s <= 5; s++ {
			for i := 0; i < 3; i++ {
				acc := 0.0
				for j := 0; j < s; j++ {
					acc += ra[s-1][j] * k[j][i]
				}
				ys[i] = y[i] + acc*h
			}
			f(t+rc[s]*h, ys, k[s])
		}
		for i := 0; i < 3; i++ {
			acc := 0.0
			for j := 0; j < 6; j++ {
				if rb[j] != 0.0 {
					acc += rb[j] * k[j][i]
				}
			}
			yn[i] = y[i] + h*acc
		}
		f(t+h, yn, k[6])
		for i := 0; i < 3; i++ {
			acc := 0.0
			for j := 0; j < 7; j++ {
				if re[j] != 0.0 {
					acc += re[j] * k[j][i]
				}
			}
			e[i] = acc * h
		}
		err := errNorm(e, y, yn, rtol, atol)
		ah := math.Abs(h)
		if err < 1.0 {
			fac := 10.0
			if err != 0.0 {
				fac = math.Min(10.0, 0.9*math.Pow(err, -0.2))
			}
			if rejected {
				fac = math.Min(1.0, fac)
			}
			t = tn
			copy(y, yn)
			copy(fy, k[6])
			habs = ah * fac
			rejected = false
			nacc++
		} else {
			fac := 0.2
			if !math.IsInf(err, 0) && !math.IsNaN(err) {
				fac = math.Max(0.2, 0.9*math.Pow(err, -0.2))
			}
			habs = ah * fac
			rejected = true
		}
	}
	return y, nacc
}

func lorenzBatch() (float64, int) {
	acc, steps := 0.0, 0
	for k := 0; k < 20; k++ {
		y, n := rk45(lorenz, []float64{1.0 + 0.01*float64(k), 1.0, 1.0}, 20.0, 1e-9, 1e-12)
		acc += (y[0] + y[1]) + y[2]
		steps += n
	}
	return acc, steps
}

func runLorenz(reps int) {
	ck, st := lorenzBatch()
	t0 := time.Now()
	for k := 0; k < reps; k++ {
		ck, st = lorenzBatch()
	}
	emit("lorenz_rk45", float64(time.Since(t0).Nanoseconds()), reps, ck+1e-6*float64(st), 0.0)
}

func splineBuild(x, y, c []float64) {
	n := len(x)
	m := n - 1
	dx, sl := make([]float64, m), make([]float64, m)
	sub, dg, sup, rh, d := make([]float64, n), make([]float64, n), make([]float64, n), make([]float64, n), make([]float64, n)
	for i := 0; i < m; i++ {
		dx[i] = x[i+1] - x[i]
		sl[i] = (y[i+1] - y[i]) / dx[i]
	}
	for i := 1; i < n-1; i++ {
		h0, h1 := dx[i-1], dx[i]
		sub[i], dg[i], sup[i] = h1, 2.0*(h0+h1), h0
		rh[i] = 3.0 * (h1*sl[i-1] + h0*sl[i])
	}
	h0, h1, dd := dx[0], dx[1], x[2]-x[0]
	dg[0], sup[0] = h1, dd
	rh[0] = (((h0+2.0*dd)*h1)*sl[0] + (h0*h0)*sl[1]) / dd
	hl, hp, de := dx[n-2], dx[n-3], x[n-1]-x[n-3]
	dg[n-1], sub[n-1] = hp, de
	rh[n-1] = ((hl*hl)*sl[n-3] + ((2.0*de+hl)*hp)*sl[n-2]) / de
	for i := 1; i < n; i++ {
		w := sub[i] / dg[i-1]
		dg[i] = dg[i] - w*sup[i-1]
		rh[i] = rh[i] - w*rh[i-1]
	}
	d[n-1] = rh[n-1] / dg[n-1]
	for i := n - 2; i >= 0; i-- {
		d[i] = (rh[i] - sup[i]*d[i+1]) / dg[i]
	}
	for i := 0; i < m; i++ {
		h, s, di := dx[i], sl[i], d[i]
		tt := ((di + d[i+1]) - 2.0*s) / h
		c[4*i], c[4*i+1], c[4*i+2], c[4*i+3] = tt/h, (s-di)/h-tt, di, y[i]
	}
}

func findInterval(x []float64, v float64, hint int) int {
	n := len(x)
	if !(v < x[n-1]) {
		return n - 2
	}
	if v < x[0] {
		return 0
	}
	if hint >= 0 && hint < n-1 && !(v < x[hint]) {
		if v < x[hint+1] {
			return hint
		}
		if hint+1 < n-1 && v < x[hint+2] {
			return hint + 1
		}
	}
	lo, hi := 0, n-2
	for lo < hi {
		mid := lo + (hi-lo+1)/2
		if x[mid] > v {
			hi = mid - 1
		} else {
			lo = mid
		}
	}
	return lo
}

func runSpline(reps int) {
	n, mq := 100000, 500000
	x, y, q := make([]float64, n), make([]float64, n), make([]float64, mq)
	for i := 0; i < n; i++ {
		x[i] = float64(i) + (0.25*float64((7919*i)%13))/13.0
		y[i] = 0.01*float64(i%97) + 0.003*float64((31*i)%89)
	}
	for j := 0; j < mq; j++ {
		q[j] = x[0] + ((x[n-1]-x[0])*float64(j))/float64(mq)
	}
	c, out := make([]float64, 4*(n-1)), make([]float64, mq)
	ck := 0.0
	var t0 time.Time
	for r := -1; r < reps; r++ {
		if r == 0 {
			t0 = time.Now()
		}
		splineBuild(x, y, c)
		hint := 0
		for j := 0; j < mq; j++ {
			i := findInterval(x, q[j], hint)
			hint = i
			s := q[j] - x[i]
			out[j] = ((c[4*i]*s+c[4*i+1])*s+c[4*i+2])*s + c[4*i+3]
		}
		sum := 0.0
		for _, v := range out {
			sum += v
		}
		ck = sum
	}
	emit("spline_100k", float64(time.Since(t0).Nanoseconds()), reps, ck, 0.0)
}

var xgk = [8]float64{0.991455371120812639206854697526329, 0.949107912342758524526189684047851, 0.864864423359769072789712788640926,
	0.741531185599394439863864773280788, 0.586087235467691130294144845693013, 0.405845151377397166906606412076961,
	0.207784955007898467600689403773245, 0.0}
var wgk = [8]float64{0.022935322010529224963732008058970, 0.063092092629978553290700663189204, 0.104790010322250183839876322541518,
	0.140653259715525918745189590510238, 0.169004726639267902826583426598550, 0.190350578064785409913256402421014,
	0.204432940075298892414161999234649, 0.209482141084727828012999174891714}
var wg = [4]float64{0.129484966168869693270611432679082, 0.279705391489276667901467771423780, 0.381830050505118944950369775488975,
	0.417959183673469387755102040816327}

type seg struct{ a, b, v, e float64 }

func gk15(f func(float64) float64, a, b float64) seg {
	c, h := 0.5*(a+b), 0.5*(b-a)
	dh := math.Abs(h)
	fc := f(c)
	resk, resg, resabs := fc*wgk[7], fc*wg[3], math.Abs(fc*wgk[7])
	var fm, fp [7]float64
	for k := 0; k < 7; k++ {
		absc := h * xgk[k]
		f1, f2 := f(c-absc), f(c+absc)
		fs := f1 + f2
		resk += wgk[k] * fs
		if k%2 == 1 {
			resg += wg[k/2] * fs
		}
		resabs += wgk[k] * (math.Abs(f1) + math.Abs(f2))
		fm[k], fp[k] = f1, f2
	}
	mean := resk * 0.5
	asc := wgk[7] * math.Abs(fc-mean)
	for k := 0; k < 7; k++ {
		asc += wgk[k] * (math.Abs(fm[k]-mean) + math.Abs(fp[k]-mean))
	}
	resasc, resabs2 := dh*asc, dh*resabs
	e0 := math.Abs((resk - resg) * h)
	e1 := e0
	if resasc != 0.0 && e0 != 0.0 {
		q := (200.0 * e0) / resasc
		if q < 1.0 {
			e1 = resasc * (q * math.Sqrt(q))
		} else {
			e1 = resasc
		}
	}
	if resabs2 > 2.2250738585072014e-308/(50.0*2.220446049250313e-16) {
		e1 = math.Max(e1, (50.0*2.220446049250313e-16)*resabs2)
	}
	return seg{a, b, resk * h, e1}
}

func quad(f func(float64) float64, a, b, eps float64, limit int) float64 {
	h := make([]seg, 1, limit+1)
	h[0] = gk15(f, a, b)
	val, err := h[0].v, h[0].e
	for {
		tol := eps
		if eps*math.Abs(val) > eps {
			tol = eps * math.Abs(val)
		}
		if !(err > tol) || len(h) >= limit {
			break
		}
		w := h[0]
		mid := 0.5 * (w.a + w.b)
		if !(mid > w.a) || !(mid < w.b) || w.e == 0.0 {
			break
		}
		l, r := gk15(f, w.a, mid), gk15(f, mid, w.b)
		h[0] = l
		n := len(h)
		for i := 0; ; {
			c1 := 2*i + 1
			c := c1
			if c1+1 < n && h[c1+1].e > h[c1].e {
				c = c1 + 1
			}
			if c < n && h[c].e > h[i].e {
				h[i], h[c] = h[c], h[i]
				i = c
			} else {
				break
			}
		}
		h = append(h, r)
		for i := n; i > 0; {
			p := (i - 1) / 2
			if h[p].e < h[i].e {
				h[i], h[p] = h[p], h[i]
				i = p
			} else {
				break
			}
		}
		val = (val - w.v) + (l.v + r.v)
		err = (err - w.e) + (l.e + r.e)
	}
	sum := 0.0
	for _, s := range h {
		sum += s.v
	}
	return sum
}

func quadBatch() float64 {
	acc := 0.0
	for k := 0; k < 1000; k++ {
		c := 1.0 + 0.01*float64(k)
		acc += quad(func(x float64) float64 { return 1.0/(1.0+c*(x*x)) + math.Sqrt(x) }, 0.0, 1.0+float64(k)/100.0, 1e-10, 200)
	}
	return acc
}

func runQuad(reps int) {
	ck := quadBatch()
	t0 := time.Now()
	for k := 0; k < reps; k++ {
		ck = quadBatch()
	}
	emit("quad_1000", float64(time.Since(t0).Nanoseconds()), reps, ck, 0.0)
}

func main() {
	wl := "pcg_poisson200"
	if len(os.Args) > 1 {
		wl = os.Args[1]
	}
	reps := 3
	if len(os.Args) > 2 {
		if v, err := strconv.Atoi(os.Args[2]); err == nil && v > 0 {
			reps = v
		}
	}
	switch wl {
	case "pcg_poisson200":
		runPcg(reps)
	case "spmv_1c":
		runSpmv("spmv_1c", false, reps)
	case "spmv_8c":
		runSpmv("spmv_8c", true, reps)
	case "vdp_rodas3":
		runVdp(reps)
	case "lorenz_rk45":
		runLorenz(reps)
	case "spline_100k":
		runSpline(reps)
	case "quad_1000":
		runQuad(reps)
	default:
		fmt.Fprintln(os.Stderr, "unknown workload", wl)
		os.Exit(2)
	}
}
