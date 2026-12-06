// bench/raster/scene.go -- Go head-to-head analytic anti-aliased scanline rasterizer
// Matches bench/raster/scene.aln and bench/raster/scene.c bit-for-bit (SHA-256 verified).
package main

import (
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"math"
	"time"
)

const (
	W      = 1024
	H      = 1024
	stripH = 64
	pi     = 3.141592653589793
)

type Edge struct{ x0, y0, x1, y1 float64 }
type Pt struct{ x, y float64 }

func lcgNext(s uint32) uint32 { return (s*1103515245 + 12345) & 0x7fffffff }
func lcgF64(s uint32) float64 { return float64(s) / 2147483648.0 }
func clampI(v, lo, hi int) int {
	if v < lo {
		return lo
	}
	if v > hi {
		return hi
	}
	return v
}
func div255(v int) int {
	t := v + 128
	return (t + (t >> 8)) >> 8
}
func safeRound(x float64, lo, hi int) int {
	var v int
	if x < 0.0 {
		v = int(x - 0.5)
	} else {
		v = int(x + 0.5)
	}
	return clampI(v, lo, hi)
}

func blendPixel(buf []byte, off, sr, sg, sb, ea int) {
	if ea <= 0 {
		return
	}
	if ea >= 255 {
		buf[off], buf[off+1], buf[off+2], buf[off+3] = byte(sr), byte(sg), byte(sb), 255
		return
	}
	da := int(buf[off+3])
	if da == 0 {
		buf[off], buf[off+1], buf[off+2], buf[off+3] = byte(sr), byte(sg), byte(sb), byte(ea)
		return
	}
	if da == 255 {
		inv := 255 - ea
		buf[off] = byte(div255(sr*ea + int(buf[off])*inv))
		buf[off+1] = byte(div255(sg*ea + int(buf[off+1])*inv))
		buf[off+2] = byte(div255(sb*ea + int(buf[off+2])*inv))
		return
	}
	inv := 255 - ea
	daRem := div255(da * inv)
	oa := ea + daRem
	half := oa >> 1
	buf[off] = byte(clampI((sr*ea+int(buf[off])*daRem+half)/oa, 0, 255))
	buf[off+1] = byte(clampI((sg*ea+int(buf[off+1])*daRem+half)/oa, 0, 255))
	buf[off+2] = byte(clampI((sb*ea+int(buf[off+2])*daRem+half)/oa, 0, 255))
	buf[off+3] = byte(clampI(oa, 0, 255))
}

func accumRowSeg(delta []float64, rowOff, bx0, bx1 int, fbx0, fbx1, sx0, sx1, sh float64) {
	lx, rx := sx0, sx1
	if sx1 < sx0 {
		lx, rx = sx1, sx0
	}
	if rx <= fbx0 {
		delta[rowOff] += sh
		return
	}
	if lx >= fbx1 {
		return
	}
	span := rx - lx
	if span < 1e-9 {
		mid := 0.5 * (lx + rx)
		if mid < fbx0 {
			delta[rowOff] += sh
			return
		}
		if mid >= fbx1 {
			return
		}
		ix := clampI(int(math.Floor(mid)), bx0, bx1-1)
		fx := mid - float64(ix)
		if fx < 0.0 {
			fx = 0.0
		} else if fx > 1.0 {
			fx = 1.0
		}
		aIn := sh * (1.0 - fx)
		idx := rowOff + (ix - bx0)
		delta[idx] += aIn
		delta[idx+1] += sh - aIn
		return
	}
	shPerX := sh / span
	ix0 := clampI(int(math.Floor(lx)), bx0-1, bx1)
	ix1 := clampI(int(math.Floor(rx)), bx0-1, bx1)
	if ix0 == ix1 && ix0 >= bx0 && ix0 < bx1 {
		mid := 0.5 * (lx + rx)
		fx := mid - float64(ix0)
		if fx < 0.0 {
			fx = 0.0
		} else if fx > 1.0 {
			fx = 1.0
		}
		aIn := sh * (1.0 - fx)
		idx := rowOff + (ix0 - bx0)
		delta[idx] += aIn
		delta[idx+1] += sh - aIn
		return
	}
	cx := lx
	if lx < fbx0 {
		delta[rowOff] += (fbx0 - lx) * shPerX
		cx = fbx0
	}
	ex := rx
	if rx > fbx1 {
		ex = fbx1
	}
	ix := clampI(int(math.Floor(cx)), bx0, bx1-1)
	for cx < ex && ix < bx1 {
		nx := float64(ix + 1)
		if ex < nx {
			nx = ex
		}
		subH := (nx - cx) * shPerX
		fx := 0.5*(cx+nx) - float64(ix)
		aIn := subH * (1.0 - fx)
		idx := rowOff + (ix - bx0)
		delta[idx] += aIn
		delta[idx+1] += subH - aIn
		cx = nx
		ix++
	}
}

func buildLut2Stop(lut []byte, r0, g0, b0, a0, r1, g1, b1, a1 int) {
	for i := 0; i < 256; i++ {
		f := float64(i) / 255.0
		u := 1.0 - f
		pa := u*float64(a0) + f*float64(a1)
		oa := safeRound(pa, 0, 255)
		if oa == 0 {
			lut[i*4], lut[i*4+1], lut[i*4+2], lut[i*4+3] = 0, 0, 0, 0
		} else {
			inv := 1.0 / pa
			lut[i*4] = byte(safeRound((u*float64(r0*a0)+f*float64(r1*a1))*inv, 0, 255))
			lut[i*4+1] = byte(safeRound((u*float64(g0*a0)+f*float64(g1*a1))*inv, 0, 255))
			lut[i*4+2] = byte(safeRound((u*float64(b0*a0)+f*float64(b1*a1))*inv, 0, 255))
			lut[i*4+3] = byte(oa)
		}
	}
}

var gDelta [stripH * (W + 1)]float64

func rasterEdges(buf []byte, edges []Edge, mnx, mny, mxx, mxy float64,
	kind, sr, sg, sb, sa int, gx0, gy0, dtdx, dtdy, rcx, rcy, rr float64, lut []byte) {
	if len(edges) == 0 {
		return
	}
	bx0 := clampI(int(math.Floor(mnx)), 0, W)
	by0 := clampI(int(math.Floor(mny)), 0, H)
	bx1 := clampI(int(math.Ceil(mxx)), 0, W)
	by1 := clampI(int(math.Ceil(mxy)), 0, H)
	bw := bx1 - bx0
	if bw <= 0 || by1 <= by0 {
		return
	}
	stride := bw + 1
	fbx0, fbx1 := float64(bx0), float64(bx1)
	for sy0 := by0; sy0 < by1; sy0 += stripH {
		sy1 := sy0 + stripH
		if sy1 > by1 {
			sy1 = by1
		}
		rh := sy1 - sy0
		fsy0, fsy1 := float64(sy0), float64(sy1)
		clear(gDelta[:rh*stride])
		for _, e := range edges {
			if e.y0 == e.y1 {
				continue
			}
			var ax0, ay0, bx0p, by0p, dir float64
			if e.y1 > e.y0 {
				ax0, ay0, bx0p, by0p, dir = e.x0, e.y0, e.x1, e.y1, 1.0
			} else {
				ax0, ay0, bx0p, by0p, dir = e.x1, e.y1, e.x0, e.y0, -1.0
			}
			if by0p <= fsy0 || ay0 >= fsy1 {
				continue
			}
			dxDy := (bx0p - ax0) / (by0p - ay0)
			ay, ax := ay0, ax0
			if ay0 < fsy0 {
				ay = fsy0
				ax = ax0 + (fsy0-ay0)*dxDy
			}
			by, bx := by0p, bx0p
			if by0p > fsy1 {
				by = fsy1
				bx = ax0 + (fsy1-ay0)*dxDy
			}
			ys := clampI(int(math.Floor(ay)), sy0, sy1-1)
			ye := clampI(int(math.Ceil(by)), sy0, sy1)
			for y := ys; y < ye; y++ {
				fy, fy1 := float64(y), float64(y+1)
				ry0, ry1 := ay, by
				if fy > ry0 {
					ry0 = fy
				}
				if fy1 < ry1 {
					ry1 = fy1
				}
				h := ry1 - ry0
				if h <= 0.0 {
					continue
				}
				sx0 := ax + (ry0-ay)*dxDy
				sx1 := bx
				if ry1 != by {
					sx1 = ax + (ry1-ay)*dxDy
				}
				accumRowSeg(gDelta[:], (y-sy0)*stride, bx0, bx1, fbx0, fbx1, sx0, sx1, dir*h)
			}
		}
		for ry := 0; ry < rh; ry++ {
			y := sy0 + ry
			pi := (y*W + bx0) * 4
			di := ry * stride
			acc := 0.0
			if kind == 0 {
				fsa := float64(sa)
				for x := 0; x < bw; x++ {
					acc += gDelta[di+x]
					cov := math.Abs(acc)
					if cov > 1.0 {
						cov = 1.0
					}
					if cov > 0.00195 {
						ea := sa
						if cov < 0.99805 {
							ea = safeRound(fsa*cov, 0, 255)
						}
						blendPixel(buf, pi, sr, sg, sb, ea)
					}
					pi += 4
				}
			} else if kind == 1 {
				tc := (float64(bx0)+0.5-gx0)*dtdx + (float64(y)+0.5-gy0)*dtdy
				for x := 0; x < bw; x++ {
					acc += gDelta[di+x]
					cov := math.Abs(acc)
					if cov > 1.0 {
						cov = 1.0
					}
					if cov > 0.00195 {
						u := tc
						if u < 0.0 {
							u = 0.0
						} else if u > 1.0 {
							u = 1.0
						}
						loff := safeRound(u*255.0, 0, 255) * 4
						lsa := int(lut[loff+3])
						ea := lsa
						if cov < 0.99805 {
							ea = safeRound(float64(lsa)*cov, 0, 255)
						}
						blendPixel(buf, pi, int(lut[loff]), int(lut[loff+1]), int(lut[loff+2]), ea)
					}
					pi += 4
					tc += dtdx
				}
			} else {
				py := float64(y) + 0.5
				for x := 0; x < bw; x++ {
					acc += gDelta[di+x]
					cov := math.Abs(acc)
					if cov > 1.0 {
						cov = 1.0
					}
					if cov > 0.00195 {
						tv := math.Hypot(float64(bx0+x)+0.5-rcx, py-rcy) / rr
						u := tv
						if u < 0.0 {
							u = 0.0
						} else if u > 1.0 {
							u = 1.0
						}
						loff := safeRound(u*255.0, 0, 255) * 4
						lsa := int(lut[loff+3])
						ea := lsa
						if cov < 0.99805 {
							ea = safeRound(float64(lsa)*cov, 0, 255)
						}
						blendPixel(buf, pi, int(lut[loff]), int(lut[loff+1]), int(lut[loff+2]), ea)
					}
					pi += 4
				}
			}
		}
	}
}

func cubicSteps(x0, y0, c1x, c1y, c2x, c2y, x1, y1 float64) int {
	d1 := math.Hypot(x0+c2x-2.0*c1x, y0+c2y-2.0*c1y)
	d2 := math.Hypot(c1x+x1-2.0*c2x, c1y+y1-2.0*c2y)
	d := d1
	if d2 > d {
		d = d2
	}
	return clampI(int(math.Ceil(math.Sqrt(0.75*d/0.15))), 1, 256)
}

func addEdge(es []Edge, mnx, mny, mxx, mxy *float64, ax, ay, bx, by float64) []Edge {
	if ay == by {
		return es
	}
	lox, hix := ax, bx
	if bx < ax {
		lox, hix = bx, ax
	}
	loy, hiy := ay, by
	if by < ay {
		loy, hiy = by, ay
	}
	if len(es) == 0 {
		*mnx, *mny, *mxx, *mxy = lox, loy, hix, hiy
	} else {
		if lox < *mnx {
			*mnx = lox
		}
		if loy < *mny {
			*mny = loy
		}
		if hix > *mxx {
			*mxx = hix
		}
		if hiy > *mxy {
			*mxy = hiy
		}
	}
	return append(es, Edge{ax, ay, bx, by})
}

func addPolyEdges(es []Edge, mnx, mny, mxx, mxy *float64, pts []Pt) []Edge {
	n := len(pts)
	for i := 0; i < n; i++ {
		j := i + 1
		if j == n {
			j = 0
		}
		es = addEdge(es, mnx, mny, mxx, mxy, pts[i].x, pts[i].y, pts[j].x, pts[j].y)
	}
	return es
}

func strokeClosedSub(raw []Pt, hw float64, es []Edge, mnx, mny, mxx, mxy *float64) []Edge {
	pts := make([]Pt, 0, len(raw))
	for _, p := range raw {
		if len(pts) == 0 || math.Hypot(p.x-pts[len(pts)-1].x, p.y-pts[len(pts)-1].y) >= 1e-7 {
			pts = append(pts, p)
		}
	}
	if len(pts) > 1 && math.Hypot(pts[len(pts)-1].x-pts[0].x, pts[len(pts)-1].y-pts[0].y) < 1e-7 {
		pts = pts[:len(pts)-1]
	}
	n := len(pts)
	var fan [32]Pt
	for i := 0; i < n; i++ {
		j := i + 1
		if j == n {
			j = 0
		}
		x0, y0, x1, y1 := pts[i].x, pts[i].y, pts[j].x, pts[j].y
		dx, dy := x1-x0, y1-y0
		sl := math.Hypot(dx, dy)
		if sl < 1e-9 {
			continue
		}
		tx, ty := dx/sl, dy/sl
		nx, ny := -ty*hw, tx*hw
		q := [4]Pt{{x0 - nx, y0 - ny}, {x1 - nx, y1 - ny}, {x1 + nx, y1 + ny}, {x0 + nx, y0 + ny}}
		es = addPolyEdges(es, mnx, mny, mxx, mxy, q[:])
		k := j + 1
		if k == n {
			k = 0
		}
		dx2, dy2 := pts[k].x-x1, pts[k].y-y1
		sl2 := math.Hypot(dx2, dy2)
		if sl2 > 1e-9 {
			t1x, t1y := dx2/sl2, dy2/sl2
			cross := tx*t1y - ty*t1x
			dot := tx*t1x + ty*t1y
			if math.Abs(cross) >= 1e-7 || dot <= 0.0 {
				sgn := -1.0
				if cross < 0.0 {
					sgn = 1.0
				}
				n0x, n0y := sgn*(-ty), sgn*tx
				n1x, n1y := sgn*(-t1y), sgn*t1x
				a0, a1 := math.Atan2(n0y, n0x), math.Atan2(n1y, n1x)
				da := a1 - a0
				if cross > 0.0 && da < 0.0 {
					da += 2.0 * pi
				} else if cross < 0.0 && da > 0.0 {
					da -= 2.0 * pi
				}
				ada := math.Abs(da)
				rMax := hw
				if rMax < 1.0 {
					rMax = 1.0
				}
				steps := clampI(int(math.Ceil(ada*0.5*math.Sqrt(rMax))), 2, 24)
				start := a0
				if da < 0.0 {
					start = a0 + da
				}
				stp := ada / float64(steps)
				fan[0] = Pt{x1, y1}
				for m := 0; m <= steps; m++ {
					ang := start + float64(m)*stp
					fan[m+1] = Pt{x1 + hw*math.Cos(ang), y1 + hw*math.Sin(ang)}
				}
				es = addPolyEdges(es, mnx, mny, mxx, mxy, fan[:steps+2])
			}
		}
	}
	return es
}

func main() {
	buf := make([]byte, W*H*4)
	t0 := time.Now()
	for i := 0; i < len(buf); i += 4 {
		buf[i], buf[i+1], buf[i+2], buf[i+3] = 248, 250, 252, 255
	}
	var st uint32 = 42
	lut := make([]byte, 1024)
	edges := make([]Edge, 0, 4096)
	pts := make([]Pt, 0, 1024)
	for i := 0; i < 500; i++ {
		s1 := lcgNext(st)
		s2 := lcgNext(s1)
		s3 := lcgNext(s2)
		s4 := lcgNext(s3)
		s5 := lcgNext(s4)
		s6 := lcgNext(s5)
		s7 := lcgNext(s6)
		st = s7
		cx := 64.0 + lcgF64(s1)*896.0
		cy := 64.0 + lcgF64(s2)*896.0
		rad := 24.0 + lcgF64(s3)*76.0
		ang := lcgF64(s4) * 6.283185307179586
		cr, cg, cb := int(s5%256), int(s6%256), int(s7%256)
		ca := 110 + int((s7>>8)%130)
		a := [4]float64{ang, ang + 1.5707963267948966, ang + 3.141592653589793, ang + 4.71238898038469}
		rIn, rCt := rad*0.55, rad*1.15
		px := [4]float64{cx + rad*math.Cos(a[0]), cx + rIn*math.Cos(a[1]), cx + rad*math.Cos(a[2]), cx + rIn*math.Cos(a[3])}
		py := [4]float64{cy + rad*math.Sin(a[0]), cy + rIn*math.Sin(a[1]), cy + rad*math.Sin(a[2]), cy + rIn*math.Sin(a[3])}
		var c1x, c1y, c2x, c2y [4]float64
		for s := 0; s < 4; s++ {
			nx := (s + 1) & 3
			c1x[s], c1y[s] = cx+rCt*math.Cos(a[s]+0.5), cy+rCt*math.Sin(a[s]+0.5)
			c2x[s], c2y[s] = cx+rCt*math.Cos(a[nx]-0.5), cy+rCt*math.Sin(a[nx]-0.5)
		}
		edges = edges[:0]
		pts = pts[:0]
		var mnx, mny, mxx, mxy float64
		pts = append(pts, Pt{px[0], py[0]})
		curx, cury := px[0], py[0]
		for s := 0; s < 4; s++ {
			nx := (s + 1) & 3
			steps := cubicSteps(px[s], py[s], c1x[s], c1y[s], c2x[s], c2y[s], px[nx], py[nx])
			for m := 1; m <= steps; m++ {
				t := 1.0
				if m < steps {
					t = float64(m) / float64(steps)
				}
				u := 1.0 - t
				u2, u3, t2, t3 := u*u, u*u*u, t*t, t*t*t
				b1, b2 := 3.0*u2*t, 3.0*u*t2
				nx1 := u3*px[s] + b1*c1x[s] + b2*c2x[s] + t3*px[nx]
				ny1 := u3*py[s] + b1*c1y[s] + b2*c2y[s] + t3*py[nx]
				edges = addEdge(edges, &mnx, &mny, &mxx, &mxy, curx, cury, nx1, ny1)
				pts = append(pts, Pt{nx1, ny1})
				curx, cury = nx1, ny1
			}
		}
		kind := i % 3
		if kind == 0 {
			rasterEdges(buf, edges, mnx, mny, mxx, mxy, 0, cr, cg, cb, ca, 0, 0, 0, 0, 0, 0, 1, nil)
		} else if kind == 1 {
			buildLut2Stop(lut, cr, cg, cb, ca, 255-cr, 255-cg, 255-cb, ca)
			x0, y0, dx, dy := cx-rad, cy-rad, 2.0*rad, 2.0*rad
			inv := 1.0 / (dx*dx + dy*dy)
			rasterEdges(buf, edges, mnx, mny, mxx, mxy, 1, 0, 0, 0, 0, x0, y0, dx*inv, dy*inv, 0, 0, 1, lut)
		} else {
			buildLut2Stop(lut, 255, 255, 255, ca, cr, cg, cb, ca)
			rasterEdges(buf, edges, mnx, mny, mxx, mxy, 2, 0, 0, 0, 0, 0, 0, 0, 0, cx, cy, rad, lut)
		}
		if (i & 1) == 0 {
			edges = edges[:0]
			var smnx, smny, smxx, smxy float64
			edges = strokeClosedSub(pts, 1.0, edges, &smnx, &smny, &smxx, &smxy)
			rasterEdges(buf, edges, smnx, smny, smxx, smxy, 0, 15, 23, 42, 180, 0, 0, 0, 0, 0, 0, 1, nil)
		}
	}
	ms := float64(time.Since(t0).Nanoseconds()) / 1e6
	sum := sha256.Sum256(buf)
	fmt.Printf("SCENE_OK ms=%.3f sha256=%s\n", ms, hex.EncodeToString(sum[:]))
}
