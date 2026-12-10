package main

import (
	"math"
	"syscall/js"
)

func rngNext(s uint32) uint32 {
	x := s
	if x == 0 {
		x = 2463534242
	}
	x ^= x << 13
	x ^= x >> 17
	x ^= x << 5
	if x == 0 {
		x = 2463534242
	}
	return x
}

func rngF64(s uint32) float64 {
	return float64(s&16777215) / 16777216.0
}

func seedXY(n int, seed uint32, w, h float64, buf []float64) {
	r := seed
	for i := 0; i < n; i++ {
		r1 := rngNext(r)
		r2 := rngNext(r1)
		buf[i] = rngF64(r1) * w
		buf[n+i] = rngF64(r2) * h
		r = r2
	}
}

func agSinCore(x float64) float64 {
	const invTwoPi = 0.15915494309189535
	const twoPi = 6.283185307179586
	const pi = 3.141592653589793
	const halfPi = 1.5707963267948966
	k := float64(int64(x * invTwoPi))
	r0 := x - k*twoPi
	r1 := r0
	if r0 > pi {
		r1 = r0 - twoPi
	} else if r0 < -pi {
		r1 = r0 + twoPi
	}
	r := r1
	if r1 > halfPi {
		r = pi - r1
	} else if r1 < -halfPi {
		r = -pi - r1
	}
	r2 := r * r
	p5 := 1.0/362880.0 - r2/39916800.0
	p4 := -1.0/5040.0 + r2*p5
	p3 := 1.0/120.0 + r2*p4
	p2 := -1.0/6.0 + r2*p3
	return r + r*r2*p2
}

func swarmChase(n int, px, py, spd, dt, hitR float64, buf []float64) {
	step := spd * dt
	hr2 := hitR * hitR
	hits := 0
	for i := 0; i < n; i++ {
		x0 := buf[i]
		y0 := buf[n+i]
		dx := px - x0
		dy := py - y0
		inv := step / math.Sqrt(dx*dx+dy*dy+1e-6)
		buf[i] = x0 + dx*inv
		buf[n+i] = y0 + dy*inv
	}
	for i := 0; i < n; i++ {
		dx := px - buf[i]
		dy := py - buf[n+i]
		if dx*dx+dy*dy < hr2 {
			hits++
			if buf[i] < px {
				buf[i] = 20.0
			} else {
				buf[i] = 1260.0
			}
		}
	}
	buf[2*n] += float64(hits)
}

func runG1(ticks int) float64 {
	dt := 1.0 / 60.0
	ebuf := make([]float64, 10001)
	gbuf := make([]float64, 2001)
	seedXY(5000, 1337, 1280.0, 800.0, ebuf)
	seedXY(1000, 7331, 1280.0, 800.0, gbuf)
	px := make([]float64, 512)
	py := make([]float64, 512)
	for i := 0; i < 512; i++ {
		px[i] = 640.0
		py[i] = 400.0
	}
	for t := 0; t < ticks; t++ {
		ang := float64(t) * 0.04
		plx := 640.0 + 200.0*agSinCore(ang+1.5707963267948966)
		ply := 400.0 + 140.0*agSinCore(ang)
		for i := 0; i < 512; i++ {
			px[i] += dt * 180.0
			py[i] += dt * (-90.0)
		}
		swarmChase(5000, plx, ply, 95.0, dt, 24.0, ebuf)
		swarmChase(1000, plx, ply, 160.0, dt, 28.0, gbuf)
	}
	sum := ebuf[10000] + gbuf[2000]
	for i := 0; i < 10000; i++ {
		sum += ebuf[i]
	}
	for i := 0; i < 2000; i++ {
		sum += gbuf[i]
	}
	for i := 0; i < 512; i++ {
		sum += px[i] + py[i]
	}
	return sum
}

func runG2(ticks int) float64 {
	const n = 200
	const dt = 1.0 / 60.0
	const grav = 620.0
	const rad = 14.0
	const dmin = 2.0 * rad
	const r2 = dmin * dmin
	const maxx = 640.0 - rad
	buf := make([]float64, 801)
	seedXY(n, 4242, 600.0, 520.0, buf)
	for t := 0; t < ticks; t++ {
		for i := 0; i < n; i++ {
			vx0 := buf[2*n+i] * 0.994
			vy0 := (buf[3*n+i] + grav*dt) * 0.994
			x1 := buf[i] + vx0*dt
			y1 := buf[n+i] + vy0*dt
			fx, fvx := x1, vx0
			if x1 < rad {
				fx, fvx = rad, -0.45*vx0
			} else if x1 > maxx {
				fx, fvx = maxx, -0.45*vx0
			}
			fy, fvy := y1, vy0
			if y1 > maxx {
				fy, fvy = maxx, -0.45*vy0
			}
			buf[i], buf[n+i], buf[2*n+i], buf[3*n+i] = fx, fy, fvx, fvy
		}
		for i := 0; i < n-1; i++ {
			xi, yi := buf[i], buf[n+i]
			ct := 0
			for j := i + 1; j < n; j++ {
				xj, yj := buf[j], buf[n+j]
				dx, dy := xj-xi, yj-yi
				d2 := dx*dx + dy*dy
				if d2 < r2 && d2 > 1e-8 {
					dist := math.Sqrt(d2)
					ov := 0.45 * (dmin - dist)
					inv := ov / dist
					ox, oy := dx*inv, dy*inv
					buf[j] = xj + ox
					buf[n+j] = yj + oy
					xi -= ox
					yi -= oy
					ct++
				}
			}
			buf[i], buf[n+i] = xi, yi
			buf[4*n] += float64(ct)
		}
	}
	sum := buf[800]
	for i := 0; i < 400; i++ {
		sum += buf[i]
	}
	return sum
}

func main() {
	js.Global().Set("goBenchG1", js.FuncOf(func(_ js.Value, args []js.Value) any {
		return runG1(args[0].Int())
	}))
	js.Global().Set("goBenchG2", js.FuncOf(func(_ js.Value, args []js.Value) any {
		return runG2(args[0].Int())
	}))
	select {}
}
