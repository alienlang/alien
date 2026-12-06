// bench/vision/vision_go.go -- Go 2048x2048 Computer Vision benchmark arm
// Implements the exact same algorithms as Alien, C, Node, and Python/NumPy with bit-exact checksum parity.
package main

import (
	"fmt"
	"math"
	"os"
	"sort"
	"strconv"
	"time"
)

const (
	W     = 2048
	H     = 2048
	NPIX  = W * H
	piVal = 3.141592653589793
)

func clampI(x, lo, hi int) int {
	if x < lo {
		return lo
	}
	if x > hi {
		return hi
	}
	return x
}

func roundU8(x float64) uint8 {
	if math.IsNaN(x) || x <= 0.0 {
		return 0
	}
	if x >= 255.0 {
		return 255
	}
	v := int(x + 0.5)
	if v < 0 {
		return 0
	}
	if v > 255 {
		return 255
	}
	return uint8(v)
}

func fnv32U8(buf []uint8) uint32 {
	var h uint32 = 2166136261
	for _, b := range buf {
		h ^= uint32(b)
		h *= 16777619
	}
	return h
}

func fnv32I32(buf []int32) uint32 {
	var h uint32 = 2166136261
	for _, v := range buf {
		h ^= uint32(v)
		h *= 16777619
	}
	return h
}

func makeBenchImg() []uint8 {
	src := make([]uint8, NPIX)
	var st int64 = 20261206
	for y := 0; y < H; y++ {
		ym := y & 255
		row := y * W
		for x := 0; x < W; x++ {
			st = (st*1103515245 + 12345) & 2147483647
			noise := int((st>>16)%13) - 6
			xm := x & 255
			var base int
			if xm >= 40 && xm < 140 && ym >= 40 && ym < 140 {
				base = 220
			} else if xm >= 160 && xm < 220 && ym >= 160 && ym < 220 {
				base = 25
			} else {
				base = 60 + (((x + y) * 110) >> 12)
			}
			src[row+x] = uint8(clampI(base+noise, 0, 255))
		}
	}
	return src
}

func buildGaussHalf(sigma float64) ([]float64, int) {
	r := int(math.Ceil(3.0 * sigma))
	if r < 1 {
		r = 1
	}
	kh := make([]float64, r+1)
	inv2s2 := -0.5 / (sigma * sigma)
	kh[0] = 1.0
	sum := 1.0
	for j := 1; j <= r; j++ {
		w := math.Exp(float64(j*j) * inv2s2)
		kh[j] = w
		sum += 2.0 * w
	}
	inv := 1.0 / sum
	for j := 0; j <= r; j++ {
		kh[j] *= inv
	}
	return kh, r
}

func gaussBlurF64FromU8(src []uint8, tmp, dst []float64, w, h int, sigma float64) {
	kh, r := buildGaussHalf(sigma)
	k0 := kh[0]
	for y := 0; y < h; y++ {
		sr := src[y*w : (y+1)*w]
		tr := tmp[y*w : (y+1)*w]
		for x := 0; x < w; x++ {
			acc := float64(sr[x]) * k0
			for j := 1; j <= r; j++ {
				xm := x - j
				if xm < 0 {
					xm = 0
				}
				xp := x + j
				if xp >= w {
					xp = w - 1
				}
				acc += kh[j] * float64(sr[xm])
				acc += kh[j] * float64(sr[xp])
			}
			tr[x] = acc
		}
	}
	for y := 0; y < h; y++ {
		dr := dst[y*w : (y+1)*w]
		r0 := tmp[y*w : (y+1)*w]
		for x := 0; x < w; x++ {
			dr[x] = r0[x] * k0
		}
		for j := 1; j <= r; j++ {
			ym := y - j
			if ym < 0 {
				ym = 0
			}
			yp := y + j
			if yp >= h {
				yp = h - 1
			}
			rm := tmp[ym*w : (ym+1)*w]
			rp := tmp[yp*w : (yp+1)*w]
			kj := kh[j]
			for x := 0; x < w; x++ {
				dr[x] += kj * rm[x]
				dr[x] += kj * rp[x]
			}
		}
	}
}

func gaussBlurF64Buf(src, tmp, dst []float64, w, h int, sigma float64) {
	kh, r := buildGaussHalf(sigma)
	k0 := kh[0]
	for y := 0; y < h; y++ {
		sr := src[y*w : (y+1)*w]
		tr := tmp[y*w : (y+1)*w]
		for x := 0; x < w; x++ {
			acc := sr[x] * k0
			for j := 1; j <= r; j++ {
				xm := x - j
				if xm < 0 {
					xm = 0
				}
				xp := x + j
				if xp >= w {
					xp = w - 1
				}
				acc += kh[j] * sr[xm]
				acc += kh[j] * sr[xp]
			}
			tr[x] = acc
		}
	}
	for y := 0; y < h; y++ {
		dr := dst[y*w : (y+1)*w]
		r0 := tmp[y*w : (y+1)*w]
		for x := 0; x < w; x++ {
			dr[x] = r0[x] * k0
		}
		for j := 1; j <= r; j++ {
			ym := y - j
			if ym < 0 {
				ym = 0
			}
			yp := y + j
			if yp >= h {
				yp = h - 1
			}
			rm := tmp[ym*w : (ym+1)*w]
			rp := tmp[yp*w : (yp+1)*w]
			kj := kh[j]
			for x := 0; x < w; x++ {
				dr[x] += kj * rm[x]
				dr[x] += kj * rp[x]
			}
		}
	}
}

func runGauss(src, dst []uint8) {
	tmp := make([]float64, NPIX)
	out := make([]float64, NPIX)
	gaussBlurF64FromU8(src, tmp, out, W, H, 3.0)
	for i := 0; i < NPIX; i++ {
		dst[i] = roundU8(out[i])
	}
}

func runCanny(src, edges []uint8) {
	tmp := make([]float64, NPIX)
	blur := make([]float64, NPIX)
	m2 := make([]float64, NPIX)
	dir := make([]uint8, NPIX)
	stk := make([]int32, NPIX)
	gaussBlurF64FromU8(src, tmp, blur, W, H, 1.4)
	for y := 1; y < H-1; y++ {
		r0 := blur[(y-1)*W : y*W]
		r1 := blur[y*W : (y+1)*W]
		r2 := blur[(y+1)*W : (y+2)*W]
		mr := m2[y*W : (y+1)*W]
		dr := dir[y*W : (y+1)*W]
		for x := 1; x < W-1; x++ {
			gx := (r0[x+1] - r0[x-1]) + (r2[x+1] - r2[x-1]) + 2.0*(r1[x+1]-r1[x-1])
			gy := (r2[x-1] - r0[x-1]) + (r2[x+1] - r0[x+1]) + 2.0*(r2[x]-r0[x])
			mr[x] = gx*gx + gy*gy
			ax, ay := math.Abs(gx), math.Abs(gy)
			if ay <= 0.41421356237309505*ax {
				dr[x] = 0
			} else if ay >= 2.414213562373095*ax {
				dr[x] = 2
			} else if gx*gy > 0.0 {
				dr[x] = 1
			} else {
				dr[x] = 3
			}
		}
	}
	clear(edges)
	low2, high2 := 35.0*35.0, 95.0*95.0
	sp := 0
	for y := 1; y < H-1; y++ {
		for x := 1; x < W-1; x++ {
			c := y*W + x
			v := m2[c]
			if v < low2 {
				continue
			}
			var n1, n2 float64
			switch dir[c] {
			case 0:
				n1, n2 = m2[c-1], m2[c+1]
			case 1:
				n1, n2 = m2[c-W-1], m2[c+W+1]
			case 2:
				n1, n2 = m2[c-W], m2[c+W]
			default:
				n1, n2 = m2[c-W+1], m2[c+W-1]
			}
			if v >= n1 && v >= n2 {
				if v >= high2 {
					edges[c] = 255
					stk[sp] = int32(c)
					sp++
				} else {
					edges[c] = 128
				}
			}
		}
	}
	offs := [8]int{-W - 1, -W, -W + 1, -1, 1, W - 1, W, W + 1}
	for sp > 0 {
		sp--
		idx := int(stk[sp])
		y := idx / W
		x := idx - y*W
		if x <= 0 || x >= W-1 || y <= 0 || y >= H-1 {
			continue
		}
		for _, off := range offs {
			nb := idx + off
			if edges[nb] == 128 {
				edges[nb] = 255
				stk[sp] = int32(nb)
				sp++
			}
		}
	}
	for i := 0; i < NPIX; i++ {
		if edges[i] == 128 {
			edges[i] = 0
		}
	}
}

func sincPi(x float64) float64 {
	ax := math.Abs(x)
	if ax < 1e-12 {
		return 1.0
	}
	px := piVal * ax
	return math.Sin(px) / px
}

func lanczos3(x float64) float64 {
	ax := math.Abs(x)
	if ax < 3.0 {
		return sincPi(ax) * sincPi(ax*(1.0/3.0))
	}
	return 0.0
}

func runLanczos(src, dst []uint8) {
	const dw, dh, maxTaps = 1024, 1024, 15
	ratio, support, invScale := 2.0, 6.0, 0.5
	lefts := make([]int, dw)
	counts := make([]int, dw)
	weights := make([]float64, dw*maxTaps)
	for i := 0; i < dw; i++ {
		center := (float64(i)+0.5)*ratio - 0.5
		left := clampI(int(math.Floor(center-support)), 0, W-1)
		right := clampI(int(math.Ceil(center+support)), 0, W-1)
		cnt := right - left + 1
		if cnt > maxTaps {
			cnt = maxTaps
		}
		lefts[i] = left
		counts[i] = cnt
		sum := 0.0
		base := i * maxTaps
		for k := 0; k < cnt; k++ {
			wt := lanczos3((float64(left+k) - center) * invScale)
			weights[base+k] = wt
			sum += wt
		}
		inv := 1.0 / sum
		for k := 0; k < cnt; k++ {
			weights[base+k] *= inv
		}
	}
	tmp := make([]float64, H*dw)
	for y := 0; y < H; y++ {
		sr := src[y*W : (y+1)*W]
		tr := tmp[y*dw : (y+1)*dw]
		for x := 0; x < dw; x++ {
			l, cnt := lefts[x], counts[x]
			wt := weights[x*maxTaps : x*maxTaps+cnt]
			acc := 0.0
			for k := 0; k < cnt; k++ {
				acc += wt[k] * float64(sr[l+k])
			}
			tr[x] = acc
		}
	}
	row := make([]float64, dw)
	for y := 0; y < dh; y++ {
		l, cnt := lefts[y], counts[y]
		wt := weights[y*maxTaps : y*maxTaps+cnt]
		clear(row)
		for k := 0; k < cnt; k++ {
			tr := tmp[(l+k)*dw : (l+k+1)*dw]
			wv := wt[k]
			for x := 0; x < dw; x++ {
				row[x] += wv * tr[x]
			}
		}
		dr := dst[y*dw : (y+1)*dw]
		for x := 0; x < dw; x++ {
			dr[x] = roundU8(row[x])
		}
	}
}

type Corner struct {
	x, y int
	r    float64
}

func ufUnion(parent []int32, a, b int32) {
	for a != b {
		pa, pb := parent[a], parent[b]
		if pa == a && pb == b {
			if a < b {
				parent[b] = a
			} else {
				parent[a] = b
			}
			return
		}
		if pa != a {
			gpa := parent[pa]
			parent[a] = gpa
			a = gpa
		} else {
			gpb := parent[pb]
			parent[b] = gpb
			b = gpb
		}
	}
}

func runCcHarris(src []uint8) (int, int, uint32) {
	var hist [256]int64
	for _, v := range src {
		hist[v]++
	}
	sumAll := 0.0
	for b := 0; b < 256; b++ {
		sumAll += float64(b) * float64(hist[b])
	}
	w0, sum0, bestVar := 0.0, 0.0, -1.0
	otsu := 0
	for t := 0; t < 256; t++ {
		w0 += float64(hist[t])
		sum0 += float64(t) * float64(hist[t])
		w1 := float64(NPIX) - w0
		if w0 > 0.0 && w1 > 0.0 {
			diff := sum0/w0 - (sumAll-sum0)/w1
			vb := w0 * w1 * diff * diff
			if vb > bestVar {
				bestVar = vb
				otsu = t
			}
		}
	}
	labels := make([]int32, NPIX)
	parent := make([]int32, NPIX/2+16)
	var nextID int32 = 1
	otU8 := uint8(otsu)
	for y := 0; y < H; y++ {
		row := y * W
		for x := 0; x < W; x++ {
			idx := row + x
			if src[idx] <= otU8 {
				continue
			}
			var ll, lu, lul, lur int32
			if x > 0 {
				ll = labels[idx-1]
			}
			if y > 0 {
				lu = labels[idx-W]
				if x > 0 {
					lul = labels[idx-W-1]
				}
				if x+1 < W {
					lur = labels[idx-W+1]
				}
			}
			base := ll
			if base == 0 {
				base = lu
			}
			if base == 0 {
				base = lul
			}
			if base == 0 {
				base = lur
			}
			if base == 0 {
				labels[idx] = nextID
				parent[nextID] = nextID
				nextID++
			} else {
				if lu != 0 && lu != base {
					ufUnion(parent, base, lu)
				}
				if lul != 0 && lul != base {
					ufUnion(parent, base, lul)
				}
				if lur != 0 && lur != base {
					ufUnion(parent, base, lur)
				}
				labels[idx] = base
			}
		}
	}
	remap := make([]int32, nextID)
	var cnt int32 = 0
	for i := int32(1); i < nextID; i++ {
		if parent[i] == i {
			cnt++
			remap[i] = cnt
		} else {
			remap[i] = remap[parent[i]]
		}
	}
	for i, l := range labels {
		if l != 0 {
			labels[i] = remap[l]
		}
	}
	lh := fnv32I32(labels)

	ixx := make([]float64, NPIX)
	iyy := make([]float64, NPIX)
	ixy := make([]float64, NPIX)
	tmp := make([]float64, NPIX)
	sxx := make([]float64, NPIX)
	syy := make([]float64, NPIX)
	sxy := make([]float64, NPIX)
	rmap := make([]float64, NPIX)
	const sc = 4.901960784313726e-4
	for y := 0; y < H; y++ {
		ym := y - 1
		if ym < 0 {
			ym = 0
		}
		yp := y + 1
		if yp >= H {
			yp = H - 1
		}
		r0, r1, r2 := src[ym*W:(ym+1)*W], src[y*W:(y+1)*W], src[yp*W:(yp+1)*W]
		row := y * W
		for x := 0; x < W; x++ {
			xm := x - 1
			if xm < 0 {
				xm = 0
			}
			xp := x + 1
			if xp >= W {
				xp = W - 1
			}
			ix := float64((int(r0[xp])-int(r0[xm]))+(int(r2[xp])-int(r2[xm]))+2*(int(r1[xp])-int(r1[xm]))) * sc
			iy := float64((int(r2[xm])-int(r0[xm]))+(int(r2[xp])-int(r0[xp]))+2*(int(r2[x])-int(r0[x]))) * sc
			idx := row + x
			ixx[idx] = ix * ix
			iyy[idx] = iy * iy
			ixy[idx] = ix * iy
		}
	}
	gaussBlurF64Buf(ixx, tmp, sxx, W, H, 1.5)
	gaussBlurF64Buf(iyy, tmp, syy, W, H, 1.5)
	gaussBlurF64Buf(ixy, tmp, sxy, W, H, 1.5)
	for i := 0; i < NPIX; i++ {
		a, b, d := sxx[i], syy[i], sxy[i]
		tr := a + b
		rmap[i] = (a*b - d*d) - 0.04*tr*tr
	}
	cs := make([]Corner, 0, 1024)
	for y := 1; y < H-1; y++ {
		for x := 1; x < W-1; x++ {
			v := rmap[y*W+x]
			if v <= 1e-4 {
				continue
			}
			ok := true
			for dy := -1; dy <= 1 && ok; dy++ {
				for dx := -1; dx <= 1; dx++ {
					if dx == 0 && dy == 0 {
						continue
					}
					nv := rmap[(y+dy)*W+(x+dx)]
					if dy < 0 || (dy == 0 && dx < 0) {
						if nv >= v {
							ok = false
							break
						}
					} else if nv > v {
						ok = false
						break
					}
				}
			}
			if ok {
				cs = append(cs, Corner{x: x, y: y, r: v})
			}
		}
	}
	sort.Slice(cs, func(i, j int) bool {
		if cs[i].r != cs[j].r {
			return cs[i].r > cs[j].r
		}
		if cs[i].y != cs[j].y {
			return cs[i].y < cs[j].y
		}
		return cs[i].x < cs[j].x
	})
	if len(cs) > 100000 {
		cs = cs[:100000]
	}
	k := len(cs)
	if k > 100 {
		k = 100
	}
	ch := lh
	for i := 0; i < k; i++ {
		ch = (ch ^ uint32(cs[i].x)) * 16777619
		ch = (ch ^ uint32(cs[i].y)) * 16777619
	}
	return int(cnt), len(cs), ch
}

func main() {
	wl := "all"
	reps := 1
	if len(os.Args) > 1 {
		wl = os.Args[1]
	}
	if len(os.Args) > 2 {
		if r, err := strconv.Atoi(os.Args[2]); err == nil && r > 0 {
			reps = r
		}
	}
	src := makeBenchImg()
	if wl == "all" || wl == "gauss" {
		dst := make([]uint8, NPIX)
		runGauss(src, dst)
		t0 := time.Now()
		for r := 0; r < reps; r++ {
			runGauss(src, dst)
		}
		ms := float64(time.Since(t0).Nanoseconds()) / (float64(reps) * 1e6)
		var sum int64
		for _, v := range dst {
			sum += int64(v)
		}
		fmt.Printf("WL=gauss MS=%.4f HASH=%08x SUM=%d\n", ms, fnv32U8(dst), sum)
	}
	if wl == "all" || wl == "canny" {
		dst := make([]uint8, NPIX)
		runCanny(src, dst)
		t0 := time.Now()
		for r := 0; r < reps; r++ {
			runCanny(src, dst)
		}
		ms := float64(time.Since(t0).Nanoseconds()) / (float64(reps) * 1e6)
		var edges int64
		for _, v := range dst {
			if v == 255 {
				edges++
			}
		}
		fmt.Printf("WL=canny MS=%.4f HASH=%08x EDGES=%d\n", ms, fnv32U8(dst), edges)
	}
	if wl == "all" || wl == "lanczos" {
		dst := make([]uint8, 1024*1024)
		runLanczos(src, dst)
		t0 := time.Now()
		for r := 0; r < reps; r++ {
			runLanczos(src, dst)
		}
		ms := float64(time.Since(t0).Nanoseconds()) / (float64(reps) * 1e6)
		var sum int64
		for _, v := range dst {
			sum += int64(v)
		}
		fmt.Printf("WL=lanczos MS=%.4f HASH=%08x SUM=%d\n", ms, fnv32U8(dst), sum)
	}
	if wl == "all" || wl == "cc_harris" {
		cc, nc, h := runCcHarris(src)
		t0 := time.Now()
		for r := 0; r < reps; r++ {
			cc, nc, h = runCcHarris(src)
		}
		ms := float64(time.Since(t0).Nanoseconds()) / (float64(reps) * 1e6)
		fmt.Printf("WL=cc_harris MS=%.4f HASH=%08x CC=%d CORNERS=%d\n", ms, h, cc, nc)
	}
}
