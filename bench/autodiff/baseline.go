// Specialized Go reference: reverse chain, mixed dual numbers, and analytic-Jacobian LM.
package main

import (
	"fmt"
	"math"
	"os"
	"time"
)

func point(i, k int) float64       { return float64((17*i+3*k)%31-15) / 32 }
func quant(x float64, i int) int64 { return int64(math.Round(1e5*x)) * int64(1+i%17) }
func gradient() int64 {
	var sum int64
	for k := 0; k < 500; k++ {
		var x, g [1000]float64
		var r, c [999]float64
		for i := range x {
			x[i] = point(i, k)
		}
		for i := range r {
			r[i] = x[i+1] - x[i]*x[i]
			c[i] = math.Cos(x[i])
		}
		for i := 998; i >= 0; i-- {
			d := 200 * r[i]
			g[i+1] += d
			g[i] += (-2*x[i])*d - 2*(1-x[i]) + c[i]
		}
		for i, v := range g {
			sum += quant(v, i)
		}
	}
	return sum
}

type dual struct{ v, a, b, m float64 }

func seed(v float64, a, b bool) dual {
	x := dual{v: v}
	if a {
		x.a = 1
	}
	if b {
		x.b = 1
	}
	return x
}
func add(x, y dual) dual { return dual{x.v + y.v, x.a + y.a, x.b + y.b, x.m + y.m} }
func sub(x, y dual) dual { return add(x, dual{-y.v, -y.a, -y.b, -y.m}) }
func mul(x, y dual) dual {
	return dual{x.v * y.v, x.a*y.v + x.v*y.a, x.b*y.v + x.v*y.b, x.m*y.v + x.v*y.m + x.a*y.b + x.b*y.a}
}
func sine(x dual) dual { s, c := math.Sincos(x.v); return dual{s, c * x.a, c * x.b, c*x.m - s*x.a*x.b} }
func hessian() int64 {
	var sum int64
	one, hundred := dual{v: 1}, dual{v: 100}
	for a := 0; a < 50; a++ {
		for b := a; b < 50; b++ {
			var acc dual
			for i := 0; i < 49; i++ {
				x, y := seed(point(i, 7), i == a, i == b), seed(point(i+1, 7), i+1 == a, i+1 == b)
				r, q := sub(y, mul(x, x)), sub(one, x)
				acc = add(acc, add(add(mul(hundred, mul(r, r)), mul(q, q)), sine(x)))
			}
			sum += quant(acc.m, 50*a+b)
			if a != b {
				sum += quant(acc.m, 50*b+a)
			}
		}
	}
	return sum
}

type vector [4]float64
type matrix [4]vector

func sample(p vector, t float64, g bool) (float64, vector) {
	u := t - p[1]
	z, d := -p[1]*t, -t
	if g {
		z, d = -1.3*(u*u), 2.6*u
	}
	e := math.Exp(z)
	return p[0]*e + (p[2] + p[3]*t), vector{e, p[0] * e * d, 1, t}
}
func model(p vector, g bool, y *[200]float64, linear bool) (float64, vector, matrix) {
	var cost float64
	var grad vector
	var a matrix
	for i, yi := range y {
		v, j := sample(p, float64(i)/199, g)
		r := v - yi
		cost += (.5 * r) * r
		if linear {
			for k := range j {
				grad[k] += j[k] * r
				for b := range j {
					a[k][b] += j[k] * j[b]
				}
			}
		}
	}
	return cost, grad, a
}
func solve(a matrix, g vector, mu float64) (vector, bool) {
	var l matrix
	var d vector
	for i := 0; i < 4; i++ {
		for j := 0; j <= i; j++ {
			v := a[i][j]
			if i == j {
				v += mu * a[i][i]
			}
			for k := 0; k < j; k++ {
				v -= l[i][k] * l[j][k]
			}
			if i == j {
				if !(v > 0) {
					return d, false
				}
				l[i][j] = math.Sqrt(v)
			} else {
				l[i][j] = v / l[j][j]
			}
		}
	}
	for i := 0; i < 4; i++ {
		v := -g[i]
		for j := 0; j < i; j++ {
			v -= l[i][j] * d[j]
		}
		d[i] = v / l[i][i]
	}
	for i := 3; i >= 0; i-- {
		v := d[i]
		for j := i + 1; j < 4; j++ {
			v -= l[j][i] * d[j]
		}
		d[i] = v / l[i][i]
	}
	return d, true
}
func fit() int64 {
	var sum int64
	for k := 0; k < 100; k++ {
		f, g := float64(k), k%2 != 0
		truth := vector{2 + .002*f, .7 + .001*f, .2 + .001*f, -.1 + .0005*f}
		var y [200]float64
		for i := range y {
			y[i], _ = sample(truth, float64(i)/199, g)
		}
		x, mu, nu, cost := vector{1.8, .6, .35, -.06}, 1e-3, 2., 0.
		for it := 0; it < 200; it++ {
			c, grad, a := model(x, g, &y, true)
			cost = c
			norm := 0.
			for _, v := range grad {
				norm = math.Max(norm, math.Abs(v))
			}
			if norm <= 1e-12 {
				break
			}
			for retry := 0; retry < 30; retry++ {
				if d, ok := solve(a, grad, mu); ok {
					var trial vector
					for i := range d {
						trial[i] = x[i] + d[i]
						d[i] = trial[i] - x[i]
					}
					pred := 0.
					for i := range d {
						pred -= grad[i] * d[i]
						for b := range d {
							pred -= .5 * d[i] * a[i][b] * d[b]
						}
					}
					value, _, _ := model(trial, g, &y, false)
					actual := cost - value
					if pred > 0 && actual > 0 {
						v := 2*math.Min(1, actual/pred) - 1
						mu = math.Max(1e-30, mu*math.Max(1./3, 1-v*v*v))
						nu = 2
						x = trial
						break
					}
				}
				mu *= nu
				nu *= 2
				if mu > 1e30 {
					break
				}
			}
			if mu > 1e30 {
				break
			}
		}
		if !(cost < 1e-15) {
			panic("fit failed")
		}
		for i, v := range x {
			sum += quant(v, i)
		}
	}
	return sum
}
func main() {
	if len(os.Args) != 2 {
		os.Exit(2)
	}
	name := os.Args[1]
	start := time.Now()
	var sum int64
	switch name {
	case "gradient":
		sum = gradient()
	case "hessian":
		sum = hessian()
	case "fit":
		sum = fit()
	default:
		os.Exit(2)
	}
	fmt.Printf("%s %d %d\n", name, time.Since(start).Nanoseconds(), sum)
}
