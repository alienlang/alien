// Go baseline for bench/tsdb (port of tsdb_c.c): the exp.tsdb_gorilla chunk format (LSB-first Gorilla
// delta-of-delta timestamps and XOR values), decode + range aggregate, and the multi-series label query + rate +
// 1-minute rollup. Usage: tsdb_go <compress|decompress|query> <dir> <reps> [verify-out]
package main

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"math"
	"math/bits"
	"os"
	"strconv"
	"strings"
	"time"
)

type bw struct {
	buf []byte
	acc uint64
	n   uint
}

func (w *bw) put(b uint64, width uint) {
	if width == 0 {
		return
	}
	w.acc |= b << w.n
	total := w.n + width
	if total >= 64 {
		w.buf = binary.LittleEndian.AppendUint64(w.buf, w.acc)
		used := 64 - w.n
		if used == 64 {
			w.acc = 0
		} else {
			w.acc = b >> used
		}
		w.n = total - 64
	} else {
		w.n = total
	}
}

func (w *bw) finish() {
	for w.n > 0 {
		w.buf = append(w.buf, byte(w.acc&255))
		w.acc >>= 8
		if w.n >= 8 {
			w.n -= 8
		} else {
			w.n = 0
		}
	}
}

func putDod(w *bw, d int64) {
	switch {
	case d == 0:
		w.put(0, 1)
	case d >= -63 && d <= 64:
		w.put(1|(uint64(d)&127)<<2, 9)
	case d >= -255 && d <= 256:
		w.put(3|(uint64(d)&511)<<3, 12)
	case d >= -2047 && d <= 2048:
		w.put(7|(uint64(d)&4095)<<4, 16)
	case d >= -2147483647 && d <= 2147483648:
		w.put(15|(uint64(d)&0xffffffff)<<4, 36)
	default:
		w.put(15, 36)
		w.put(uint64(d)&0xffffffff, 32)
		w.put(uint64(d)>>32, 32)
	}
}

func putXor(w *bw, x uint64, pl, pt *int) {
	if x == 0 {
		w.put(0, 1)
		return
	}
	lead := bits.LeadingZeros64(x)
	trail := bits.TrailingZeros64(x)
	if *pl >= 0 && lead >= *pl && trail >= *pt {
		m := uint(64 - *pl - *pt)
		w.put(1, 2)
		v := x >> uint(*pt)
		if m > 32 {
			w.put(v&0xffffffff, 32)
			w.put(v>>32, m-32)
		} else {
			w.put(v, m)
		}
		return
	}
	if lead > 31 {
		lead = 31
	}
	sig := uint(64 - lead - trail)
	w.put(3|uint64(lead)<<2|uint64(sig&63)<<7, 13)
	v := x >> uint(trail)
	if sig > 32 {
		w.put(v&0xffffffff, 32)
		w.put(v>>32, sig-32)
	} else {
		w.put(v, sig)
	}
	*pl = lead
	*pt = trail
}

func gorillaEncode(ts []int64, vb []uint64) []byte {
	n := len(ts)
	w := &bw{buf: make([]byte, 0, 64+n*2)}
	w.buf = append(w.buf, "TSG1"...)
	w.buf = binary.LittleEndian.AppendUint32(w.buf, uint32(n))
	if n > 0 {
		w.buf = binary.LittleEndian.AppendUint64(w.buf, uint64(ts[0]))
		w.buf = binary.LittleEndian.AppendUint64(w.buf, vb[0])
		pt, pd, pv := uint64(ts[0]), uint64(0), vb[0]
		pl, ptz := -1, 0
		for i := 1; i < n; i++ {
			d := uint64(ts[i]) - pt
			putDod(w, int64(d-pd))
			putXor(w, vb[i]^pv, &pl, &ptz)
			pt = uint64(ts[i])
			pd = d
			pv = vb[i]
		}
		w.finish()
	}
	return w.buf
}

func peek(s []byte, p uint64) uint64 { return binary.LittleEndian.Uint64(s[p>>3:]) >> (p & 7) }
func getbits(s []byte, p uint64, w uint) uint64 {
	if w == 0 {
		return 0
	}
	return peek(s, p) & ((uint64(1) << w) - 1)
}
func sfield(f uint64, w uint) int64 {
	if f > uint64(1)<<(w-1) {
		return int64(f) - int64(uint64(1)<<w)
	}
	return int64(f)
}

// gorillaDecode decodes a well-formed chunk; c carries 16 zero bytes of padding after the chunk.
func gorillaDecode(c []byte) ([]int64, []uint64, bool) {
	if len(c) < 8 || string(c[0:4]) != "TSG1" {
		return nil, nil, false
	}
	n := int(binary.LittleEndian.Uint32(c[4:]))
	ts := make([]int64, n)
	vb := make([]uint64, n)
	if n == 0 {
		return ts, vb, true
	}
	ts[0] = int64(binary.LittleEndian.Uint64(c[8:]))
	vb[0] = binary.LittleEndian.Uint64(c[16:])
	s := c[24:]
	p, t, d, v := uint64(0), uint64(ts[0]), uint64(0), vb[0]
	pl, pt := -1, 0
	for i := 1; i < n; i++ {
		wd := peek(s, p)
		var dd int64
		switch {
		case wd&1 == 0:
			dd = 0
			p += 1
		case wd&2 == 0:
			dd = sfield((wd>>2)&127, 7)
			p += 9
		case wd&4 == 0:
			dd = sfield((wd>>3)&511, 9)
			p += 12
		case wd&8 == 0:
			dd = sfield((wd>>4)&4095, 12)
			p += 16
		default:
			f := (wd >> 4) & 0xffffffff
			if f == 0 {
				lo := getbits(s, p+36, 32)
				hi := getbits(s, p+68, 32)
				dd = int64(hi<<32 | lo)
				p += 100
			} else {
				dd = sfield(f, 32)
				p += 36
			}
		}
		d += uint64(dd)
		t += d
		wv := peek(s, p)
		if wv&1 == 0 {
			p += 1
		} else {
			var l, tz int
			if wv&2 == 0 {
				if pl < 0 {
					return nil, nil, false
				}
				l, tz = pl, pt
				p += 2
			} else {
				l = int((wv >> 2) & 31)
				s6 := int((wv >> 7) & 63)
				sig := s6
				if s6 == 0 {
					sig = 64
				}
				tz = 64 - l - sig
				if tz < 0 {
					return nil, nil, false
				}
				pl, pt = l, tz
				p += 13
			}
			m := uint(64 - l - tz)
			var x uint64
			if m > 32 {
				lo := getbits(s, p, 32)
				hi := getbits(s, p+32, m-32)
				x = (hi<<32 | lo) << uint(tz)
			} else {
				x = getbits(s, p, m) << uint(tz)
			}
			p += uint64(m)
			v ^= x
		}
		ts[i] = int64(t)
		vb[i] = v
	}
	return ts, vb, true
}

func putF(x float64) string {
	if x != x {
		return "nan"
	}
	return fmt.Sprintf("%016x", math.Float64bits(x))
}

func mustRead(path string) []byte {
	b, err := os.ReadFile(path)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(2)
	}
	return b
}

func runCompress(dir, verify string, reps int) {
	raw := mustRead(dir + "/samples.bin")
	n := len(raw) / 16
	ts := make([]int64, n)
	vb := make([]uint64, n)
	for i := 0; i < n; i++ {
		ts[i] = int64(binary.LittleEndian.Uint64(raw[16*i:]))
		vb[i] = binary.LittleEndian.Uint64(raw[16*i+8:])
	}
	best := int64(math.MaxInt64)
	var chunk []byte
	for r := 0; r < reps; r++ {
		t0 := time.Now()
		chunk = gorillaEncode(ts, vb)
		if dt := time.Since(t0).Nanoseconds(); dt < best {
			best = dt
		}
	}
	if verify != "" {
		os.WriteFile(verify, chunk, 0o644)
	} else {
		fmt.Printf("n=%d bytes=%d kernel_ns=%d\n", n, len(chunk), best)
	}
}

func runDecompress(dir, verify string, reps int) {
	c := append(mustRead(dir+"/chunk.bin"), make([]byte, 16)...)
	f := strings.Fields(string(mustRead(dir + "/range.txt")))
	lo, _ := strconv.ParseInt(f[0], 10, 64)
	hi, _ := strconv.ParseInt(f[1], 10, 64)
	best := int64(math.MaxInt64)
	out := ""
	for r := 0; r < reps; r++ {
		t0 := time.Now()
		ts, vb, ok := gorillaDecode(c)
		if !ok {
			fmt.Fprintln(os.Stderr, "decode failed")
			os.Exit(1)
		}
		cnt := int64(0)
		sum, mn, mx := 0.0, 0.0, 0.0
		have := false
		for i := range ts {
			t := ts[i]
			if t < lo || t > hi {
				continue
			}
			x := math.Float64frombits(vb[i])
			cnt++
			sum += x
			if x == x {
				if !have || x < mn {
					mn = x
				}
				if !have || x > mx {
					mx = x
				}
				have = true
			}
		}
		if dt := time.Since(t0).Nanoseconds(); dt < best {
			best = dt
		}
		mnv, mxv := math.NaN(), math.NaN()
		if have {
			mnv, mxv = mn, mx
		}
		out = fmt.Sprintf("n=%d count=%d sum=%s min=%s max=%s\n", len(ts), cnt, putF(sum), putF(mnv), putF(mxv))
	}
	if verify != "" {
		os.WriteFile(verify, []byte(out), 0o644)
	} else {
		fmt.Printf("%skernel_ns=%d\n", out, best)
	}
}

type series struct {
	metric string
	names  []string
	vals   []string
	chunk  []byte
}

func rdStr(b []byte, p *int) string {
	n := int(binary.LittleEndian.Uint32(b[*p:]))
	s := string(b[*p+4 : *p+4+n])
	*p += 4 + n
	return s
}

func labelOf(s *series, name string) (string, bool) {
	for i, k := range s.names {
		if k == name {
			return s.vals[i], true
		}
	}
	return "", false
}

// promRate is Prometheus extrapolatedRate over the samples with ts in (end - win, end], per second of window.
func promRate(ts []int64, v []float64, a, b int, end, win int64) (float64, bool) {
	if b < a+2 {
		return 0, false
	}
	rs, re := float64(end-win), float64(end)
	result, last := v[b-1]-v[a], 0.0
	for i := a; i < b; i++ {
		if v[i] < last {
			result += last
		}
		last = v[i]
	}
	firstT, lastT := float64(ts[a]), float64(ts[b-1])
	dstart, dend := (firstT-rs)/1000.0, (re-lastT)/1000.0
	sampled := (lastT - firstT) / 1000.0
	avg := sampled / float64(b-a-1)
	if result > 0.0 && v[a] >= 0.0 {
		dzero := float64(sampled * (v[a] / result))
		if dzero < dstart {
			dstart = dzero
		}
	}
	thr, ext := float64(avg*1.1), sampled
	if dstart < thr {
		ext += dstart
	} else {
		ext += avg / 2.0
	}
	if dend < thr {
		ext += dend
	} else {
		ext += avg / 2.0
	}
	result = float64(result * (ext / sampled))
	return result / (float64(win) / 1000.0), true
}

func fnv(h, w uint32) uint32 { return (h ^ w) * 16777619 }
func fnvF(h uint32, x float64) uint32 {
	b := math.Float64bits(x)
	if x != x {
		b = 0x7ff8000000000000
	}
	return fnv(fnv(h, uint32(b)), uint32(b>>32))
}

func runQuery(dir, verify string, reps int) {
	raw := mustRead(dir + "/series.bin")
	q := strings.Fields(string(mustRead(dir + "/query.txt")))
	num := func(i int) int64 { x, _ := strconv.ParseInt(q[i], 10, 64); return x }
	start, end, step, win, bucket := num(0), num(1), num(2), num(3), num(4)
	env, hostp := q[5], q[6]
	ns := int(binary.LittleEndian.Uint32(raw))
	p := 4
	ss := make([]series, ns)
	for i := 0; i < ns; i++ {
		s := &ss[i]
		s.metric = rdStr(raw, &p)
		nl := int(binary.LittleEndian.Uint32(raw[p:]))
		p += 4
		for k := 0; k < nl; k++ {
			s.names = append(s.names, rdStr(raw, &p))
			s.vals = append(s.vals, rdStr(raw, &p))
		}
		clen := int(binary.LittleEndian.Uint32(raw[p:]))
		s.chunk = append(append([]byte{}, raw[p+4:p+4+clen]...), make([]byte, 16)...)
		p += 4 + clen
	}
	best := int64(math.MaxInt64)
	var out bytes.Buffer
	for r := 0; r < reps; r++ {
		out.Reset()
		nsel, nrateAll, nbuckAll := 0, 0, 0
		t0 := time.Now()
		for i := range ss {
			s := &ss[i]
			if s.metric != "http_requests_total" {
				continue
			}
			e, ok1 := labelOf(s, "env")
			h, ok2 := labelOf(s, "host")
			if !ok1 || e != env || !ok2 || !strings.HasPrefix(h, hostp) {
				continue
			}
			ts, vb, ok := gorillaDecode(s.chunk)
			if !ok {
				os.Exit(1)
			}
			n := len(ts)
			lo, hi := 0, n
			for lo < n && ts[lo] < start-win {
				lo++
			}
			for hi > lo && ts[hi-1] > end {
				hi--
			}
			v := make([]float64, n)
			for k := 0; k < n; k++ {
				v[k] = math.Float64frombits(vb[k])
			}
			hash := uint32(2166136261)
			nrate, nbuck := 0, 0
			a, b := lo, lo
			for t := start; t <= end; t += step {
				for b < hi && ts[b] <= t {
					b++
				}
				for a < b && ts[a] <= t-win {
					a++
				}
				if rv, ok := promRate(ts, v, a, b, t, win); ok {
					hash = fnvF(fnv(hash, uint32(t)), rv)
					nrate++
				}
			}
			k := lo
			for k < hi {
				bt := ts[k] - (((ts[k] % bucket) + bucket) % bucket)
				sum, mx, cnt := 0.0, v[k], 0
				for k < hi && ts[k] < bt+bucket {
					sum += v[k]
					if v[k] > mx {
						mx = v[k]
					}
					cnt++
					k++
				}
				hash = fnvF(fnvF(fnv(fnv(hash, uint32(bt)), uint32(cnt)), sum/float64(cnt)), mx)
				nbuck++
			}
			fmt.Fprintf(&out, "S %s %d %d %08x\n", h, nrate, nbuck, hash)
			nsel++
			nrateAll += nrate
			nbuckAll += nbuck
		}
		fmt.Fprintf(&out, "T %d %d %d\n", nsel, nrateAll, nbuckAll)
		if dt := time.Since(t0).Nanoseconds(); dt < best {
			best = dt
		}
	}
	if verify != "" {
		os.WriteFile(verify, out.Bytes(), 0o644)
	} else {
		fmt.Printf("bytes=%d kernel_ns=%d\n", out.Len(), best)
	}
}

func main() {
	if len(os.Args) < 4 {
		fmt.Fprintln(os.Stderr, "usage: tsdb_go compress|decompress|query <dir> <reps> [verify-out]")
		os.Exit(2)
	}
	reps, _ := strconv.Atoi(os.Args[3])
	if reps < 1 {
		reps = 1
	}
	verify := ""
	if len(os.Args) > 4 {
		verify = os.Args[4]
	}
	switch os.Args[1] {
	case "compress":
		runCompress(os.Args[2], verify, reps)
	case "decompress":
		runDecompress(os.Args[2], verify, reps)
	case "query":
		runQuery(os.Args[2], verify, reps)
	default:
		fmt.Fprintln(os.Stderr, "unknown workload")
		os.Exit(2)
	}
}
