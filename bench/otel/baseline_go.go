//go:build !otel_disabled && !otel_uninst

// bench/otel/baseline_go.go -- Matched idiomatic Go 1.27 OpenTelemetry benchmark baseline
// Covers W2a, W2b, W3a-1T, W3a-8T, W3b-sat, W4, W5 (byte-identical OTLP/Protobuf v1.3.2),
// W6 (net/http loopback server off/ratio1/all), W7a (100k parked goroutines), W7b (10k open-span goroutines).
package main

import (
	"bufio"
	"context"
	"encoding/binary"
	"fmt"
	"net"
	"net/http"
	"os"
	"runtime"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"time"
)

// ---------------------------------------------------------------------------
// RSS, FNV-1a, and xoshiro256** PRNG
// ---------------------------------------------------------------------------

func readVmRssKiB() int64 {
	f, err := os.Open("/proc/self/status")
	if err != nil {
		return 0
	}
	defer f.Close()
	sc := bufio.NewScanner(f)
	for sc.Scan() {
		line := sc.Text()
		if strings.HasPrefix(line, "VmRSS:") {
			fields := strings.Fields(line[6:])
			if len(fields) > 0 {
				v, _ := strconv.ParseInt(fields[0], 10, 64)
				return v
			}
		}
	}
	return 0
}

func fnv1a32(data []byte) uint32 {
	h := uint32(2166136261)
	for _, b := range data {
		h ^= uint32(b)
		h *= 16777619
	}
	return h
}

type xoshiro256 struct {
	s [4]uint64
}

func newXoshiro(seed uint64) xoshiro256 {
	sm := func(x *uint64) uint64 {
		*x += 0x9e3779b97f4a7c15
		z := *x
		z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9
		z = (z ^ (z >> 27)) * 0x94d049bb133111eb
		return z ^ (z >> 31)
	}
	var r xoshiro256
	for i := 0; i < 4; i++ {
		r.s[i] = sm(&seed)
	}
	return r
}

func (r *xoshiro256) next() uint64 {
	p := r.s[1] * 5
	res := ((p << 7) | (p >> 57)) * 9
	t := r.s[1] << 17
	r.s[2] ^= r.s[0]
	r.s[3] ^= r.s[1]
	r.s[1] ^= r.s[2]
	r.s[0] ^= r.s[3]
	r.s[2] ^= t
	r.s[3] = (r.s[3] << 45) | (r.s[3] >> 19)
	return res
}

// ---------------------------------------------------------------------------
// Matched OTel Hot-Path Runtime (Atomic Single-Word Sampler, 128B SPSC Shard)
// ---------------------------------------------------------------------------

type otelCtx26 struct {
	tidHi      uint64
	tidLo      uint64
	spanID     uint64
	flags      byte
	remote     byte
	valid      bool
	tracestate string
	baggage    string
}

type otelFrame struct {
	prevTidHi   uint64
	prevTidLo   uint64
	prevSpanID  uint64
	prevFlags   byte
	prevRemote  byte
	prevValid   bool
	startNs     int64
	spanKind    uint8
	sampled     bool
	httpAttrs   bool
	nameLen     uint32
	hasAttr     bool
	attrVal     int64
	nameBuf     [48]byte
}

type rawSpanRecord struct {
	tidHi         uint64
	tidLo         uint64
	spanID        uint64
	parentSpanID  uint64
	startNs       int64
	endNs         int64
	flagsU32      uint32
	nameLen       uint32
	payloadLen    uint32
	_pad          uint32
	inlinePayload [128]byte
}

type spscShard struct {
	tail    atomic.Uint64
	_pad0   [56]byte
	head    atomic.Uint64
	_pad1   [56]byte
	dropped atomic.Uint64
	_pad2   [56]byte
	mask    uint64
	slots   []rawSpanRecord
}

func newSpscShard(capPow2 int) *spscShard {
	return &spscShard{
		mask:  uint64(capPow2 - 1),
		slots: make([]rawSpanRecord, capPow2),
	}
}

func (s *spscShard) push(rec *rawSpanRecord) bool {
	t := s.tail.Load()
	h := s.head.Load()
	if t-h > s.mask {
		s.dropped.Add(1)
		return false
	}
	s.slots[t&s.mask] = *rec
	s.tail.Store(t + 1)
	return true
}

func (s *spscShard) drainOwned(out *[][]byte, maxN int) int {
	h := s.head.Load()
	t := s.tail.Load()
	avail := int(t - h)
	if avail > maxN {
		avail = maxN
	}
	*out = (*out)[:0]
	for i := 0; i < avail; i++ {
		r := &s.slots[(h+uint64(i))&s.mask]
		tot := 80 + int(r.nameLen) + int(r.payloadLen)
		bin := make([]byte, tot)
		copy(bin[0:4], "OTR1")
		binary.LittleEndian.PutUint32(bin[4:8], r.flagsU32)
		binary.BigEndian.PutUint64(bin[8:16], r.tidHi)
		binary.BigEndian.PutUint64(bin[16:24], r.tidLo)
		binary.BigEndian.PutUint64(bin[24:32], r.spanID)
		binary.BigEndian.PutUint64(bin[32:40], r.parentSpanID)
		binary.LittleEndian.PutUint64(bin[40:48], uint64(r.startNs))
		binary.LittleEndian.PutUint64(bin[48:56], uint64(r.endNs))
		binary.LittleEndian.PutUint32(bin[64:68], r.nameLen)
		binary.LittleEndian.PutUint32(bin[72:76], r.payloadLen)
		copy(bin[80:], r.inlinePayload[:r.nameLen+r.payloadLen])
		*out = append(*out, bin)
	}
	if avail > 0 {
		s.head.Store(h + uint64(avail))
	}
	return avail
}

var (
	gProviderState atomic.Uint64
	gSamplerWord   atomic.Uint64
)

func packSamplerWord(kind uint32, ratioPPM uint32) uint64 {
	hi := uint64(ratioPPM) << 30
	qHi := hi / 1000000
	rHi := hi % 1000000
	thr := (qHi << 20) + ((rHi << 20) / 1000000)
	return (uint64(kind&7) << 51) | thr
}

type localTracer struct {
	ctx   otelCtx26
	rng   xoshiro256
	frame otelFrame
	shard *spscShard
}

func (lt *localTracer) spanEnter(name string, kind uint8, hasAttr bool, attrVal int64) uint8 {
	if gProviderState.Load() == 0 {
		return 0
	}
	fr := &lt.frame
	fr.prevTidHi = lt.ctx.tidHi
	fr.prevTidLo = lt.ctx.tidLo
	fr.prevSpanID = lt.ctx.spanID
	fr.prevFlags = lt.ctx.flags
	fr.prevRemote = lt.ctx.remote
	fr.prevValid = lt.ctx.valid
	if !lt.ctx.valid {
		lt.ctx.tidHi = lt.rng.next()
		lt.ctx.tidLo = lt.rng.next()
		if (lt.ctx.tidHi | lt.ctx.tidLo) == 0 {
			lt.ctx.tidLo = 1
		}
	}
	sid := lt.rng.next()
	if sid == 0 {
		sid = 1
	}
	sw := gSamplerWord.Load()
	skind := (sw >> 51) & 7
	thr := sw & ((uint64(1) << 51) - 1)
	sampled := false
	if skind == 1 {
		sampled = true
	} else if skind == 2 {
		sampled = (lt.ctx.tidLo & ((uint64(1) << 50) - 1)) < thr
	}
	lt.ctx.spanID = sid
	if sampled {
		lt.ctx.flags = (lt.ctx.flags & 0xfe) | 1
	} else {
		lt.ctx.flags = lt.ctx.flags & 0xfe
	}
	lt.ctx.remote = 0
	lt.ctx.valid = true
	if !sampled {
		return 1
	}
	fr.startNs = time.Now().UnixNano()
	fr.spanKind = kind
	fr.sampled = true
	nl := len(name)
	if nl > 48 {
		nl = 48
	}
	fr.nameLen = uint32(nl)
	copy(fr.nameBuf[:nl], name)
	fr.hasAttr = hasAttr
	fr.attrVal = attrVal
	fr.httpAttrs = false
	return 2
}

func putStrAttr(dst []byte, k, v string) int {
	kl := len(k)
	vl := len(v)
	alen := uint32(2 + kl + 1 + 4 + vl)
	dst[0] = 0x04
	binary.LittleEndian.PutUint32(dst[1:5], alen)
	binary.LittleEndian.PutUint16(dst[5:7], uint16(kl))
	copy(dst[7:7+kl], k)
	dst[7+kl] = 0x04
	binary.LittleEndian.PutUint32(dst[8+kl:12+kl], uint32(vl))
	copy(dst[12+kl:12+kl+vl], v)
	return int(5 + alen)
}

func putI64Attr(dst []byte, k string, val int64) int {
	kl := len(k)
	alen := uint32(2 + kl + 1 + 8)
	dst[0] = 0x04
	binary.LittleEndian.PutUint32(dst[1:5], alen)
	binary.LittleEndian.PutUint16(dst[5:7], uint16(kl))
	copy(dst[7:7+kl], k)
	dst[7+kl] = 0x01
	binary.LittleEndian.PutUint64(dst[8+kl:16+kl], uint64(val))
	return int(5 + alen)
}

func (lt *localTracer) spanEnd(mode uint8) {
	if mode == 0 {
		return
	}
	fr := &lt.frame
	if mode == 2 && lt.shard != nil {
		endNs := time.Now().UnixNano()
		if endNs < fr.startNs {
			endNs = fr.startNs
		}
		var rec rawSpanRecord
		rec.tidHi = lt.ctx.tidHi
		rec.tidLo = lt.ctx.tidLo
		rec.spanID = lt.ctx.spanID
		rec.parentSpanID = fr.prevSpanID
		rec.startNs = fr.startNs
		rec.endNs = endNs
		f := uint32(lt.ctx.flags) | (uint32(fr.spanKind) << 16)
		if fr.prevSpanID != 0 {
			f |= 256
			if fr.prevRemote != 0 {
				f |= 512
			}
		}
		rec.flagsU32 = f
		rec.nameLen = fr.nameLen
		copy(rec.inlinePayload[:fr.nameLen], fr.nameBuf[:fr.nameLen])
		off := int(fr.nameLen)
		if fr.httpAttrs {
			n1 := putStrAttr(rec.inlinePayload[off:], "http.request.method", "GET")
			n2 := putStrAttr(rec.inlinePayload[off+n1:], "url.path", "/bench")
			n3 := putI64Attr(rec.inlinePayload[off+n1+n2:], "http.response.status_code", fr.attrVal)
			rec.payloadLen = uint32(n1 + n2 + n3)
		} else if fr.hasAttr {
			rec.payloadLen = uint32(putI64Attr(rec.inlinePayload[off:], "seq", fr.attrVal))
		}
		lt.shard.push(&rec)
	}
	lt.ctx.tidHi = fr.prevTidHi
	lt.ctx.tidLo = fr.prevTidLo
	lt.ctx.spanID = fr.prevSpanID
	lt.ctx.flags = fr.prevFlags
	lt.ctx.remote = fr.prevRemote
	lt.ctx.valid = fr.prevValid
}

// ---------------------------------------------------------------------------
// W2a & W2b
// ---------------------------------------------------------------------------

func parseArgInt64(idx int, def int64) int64 {
	if len(os.Args) <= idx {
		return def
	}
	if v, err := strconv.ParseInt(os.Args[idx], 10, 64); err == nil && v > 0 {
		return v
	}
	return def
}

func cmdW2a() {
	n := parseArgInt64(2, 10000000)
	gProviderState.Store(0)
	lt := localTracer{rng: newXoshiro(1)}
	acc := int64(0)
	for i := int64(0); i < 10000; i++ {
		m := lt.spanEnter("w2a.op", 1, false, 0)
		acc++
		lt.spanEnd(m)
	}
	acc = 0
	t0 := time.Now()
	for i := int64(0); i < n; i++ {
		m := lt.spanEnter("w2a.op", 1, false, 0)
		acc++
		lt.spanEnd(m)
	}
	dt := time.Since(t0).Nanoseconds()
	if dt <= 0 {
		dt = 1
	}
	fmt.Printf("RESULT workload=w2a iters=%d elapsed_ns=%d checksum=%d\n", n, dt, acc)
}

func cmdW2b() {
	n := parseArgInt64(2, 10000000)
	gSamplerWord.Store(packSamplerWord(0, 0))
	gProviderState.Store(1)
	var pctx [26]byte
	if !parseTraceparent("00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01", &pctx, true) {
		os.Exit(1)
	}
	lt := localTracer{
		ctx: otelCtx26{
			tidHi:      binary.BigEndian.Uint64(pctx[0:8]),
			tidLo:      binary.BigEndian.Uint64(pctx[8:16]),
			spanID:     binary.BigEndian.Uint64(pctx[16:24]),
			flags:      pctx[24],
			remote:     pctx[25],
			valid:      true,
			tracestate: "congo=t61rcWkgMzE",
			baggage:    "user=42",
		},
		rng: newXoshiro(2),
	}
	acc := int64(0)
	for i := int64(0); i < 10000; i++ {
		m := lt.spanEnter("w2b.op", 1, true, i)
		acc++
		lt.spanEnd(m)
	}
	var ms0, ms1 runtime.MemStats
	runtime.ReadMemStats(&ms0)
	acc = 0
	t0 := time.Now()
	for i := int64(0); i < n; i++ {
		m := lt.spanEnter("w2b.op", 1, true, i)
		acc++
		lt.spanEnd(m)
	}
	dt := time.Since(t0).Nanoseconds()
	runtime.ReadMemStats(&ms1)
	gProviderState.Store(0)
	if dt <= 0 {
		dt = 1
	}
	allocsPerSpan := float64(ms1.Mallocs-ms0.Mallocs) / float64(n)
	bytesPerSpan := float64(ms1.TotalAlloc-ms0.TotalAlloc) / float64(n)
	fmt.Printf("RESULT workload=w2b iters=%d elapsed_ns=%d drained=0 dropped=0 heap_bytes_per_span=%.4f allocs_per_span=%.4f checksum=%d\n",
		n, dt, bytesPerSpan, allocsPerSpan, acc)
}

// ---------------------------------------------------------------------------
// W3a-1T, W3a-8T, W3b-sat
// ---------------------------------------------------------------------------

func cmdW3a(label string, nProds int, total int64, paceNs int64) {
	perProd := total / int64(nProds)
	actualTotal := perProd * int64(nProds)
	// Equal <= 16 MiB total ring byte budget across shards (192 B/slot -> 65536 total slots = ~12.6 MiB <= 16 MiB;
	// 65536 for 1T, 8192 x 8 for 8T).
	shardSlots := 65536 / nProds
	shards := make([]*spscShard, nProds)
	for i := 0; i < nProds; i++ {
		shards[i] = newSpscShard(shardSlots)
	}
	gSamplerWord.Store(packSamplerWord(1, 0))
	gProviderState.Store(1)

	var ready atomic.Int32
	var goFlag atomic.Bool
	var prodsDone atomic.Int32

	var wg sync.WaitGroup
	wg.Add(nProds)
	for p := 0; p < nProds; p++ {
		pid := p
		go func() {
			defer wg.Done()
			lt := localTracer{
				rng:   newXoshiro(uint64(pid+1) * 0x100000001b3),
				shard: shards[pid],
			}
			ready.Add(1)
			for !goFlag.Load() {
				runtime.Gosched()
			}
			base := int64(pid) * perProd
			var pt0 time.Time
			if paceNs > 0 {
				pt0 = time.Now()
			}
			for i := int64(0); i < perProd; i++ {
				if paceNs > 0 && (i&63) == 0 && i > 0 {
					dl := i * paceNs
					for time.Since(pt0).Nanoseconds() < dl {
					}
				}
				// Non-blocking drop-on-full producer semantics matching Alien & C++ (no ring-full spin-wait).
				m := lt.spanEnter("w3.span", 1, true, base+i)
				lt.spanEnd(m)
			}
			prodsDone.Add(1)
		}()
	}

	var totalDrained uint64
	var totalRawBytes uint64
	var cwg sync.WaitGroup
	cwg.Add(1)
	go func() {
		defer cwg.Done()
		batch := make([][]byte, 0, 256)
		for !goFlag.Load() {
			runtime.Gosched()
		}
		for {
			got := 0
			for p := 0; p < nProds; p++ {
				n := shards[p].drainOwned(&batch, 256)
				if n > 0 {
					totalDrained += uint64(n)
					totalRawBytes += uint64(n) * uint64(len(batch[0]))
					got += n
				}
			}
			if got == 0 {
				if int(prodsDone.Load()) == nProds {
					any := false
					for p := 0; p < nProds; p++ {
						for {
							n := shards[p].drainOwned(&batch, 256)
							if n == 0 {
								break
							}
							any = true
							totalDrained += uint64(n)
							totalRawBytes += uint64(n) * uint64(len(batch[0]))
						}
					}
					if !any {
						break
					}
				} else {
					runtime.Gosched()
				}
			}
		}
	}()

	for int(ready.Load()) < nProds {
		runtime.Gosched()
	}
	t0 := time.Now()
	goFlag.Store(true)
	wg.Wait()
	cwg.Wait()
	dt := time.Since(t0).Nanoseconds()
	gProviderState.Store(0)
	if dt <= 0 {
		dt = 1
	}
	var totalDropped uint64
	for p := 0; p < nProds; p++ {
		totalDropped += shards[p].dropped.Load()
	}
	lossless := 0
	if totalDropped == 0 && totalDrained == uint64(actualTotal) {
		lossless = 1
	}
	fmt.Printf("RESULT workload=%s producers=%d target=%d drained=%d dropped=%d lossless=%d raw_bytes=%d elapsed_ns=%d\n",
		label, nProds, actualTotal, totalDrained, totalDropped, lossless, totalRawBytes, dt)
}

func cmdW3bSat() {
	n := parseArgInt64(2, 1000000)
	shard := newSpscShard(1024)
	lt := localTracer{rng: newXoshiro(7), shard: shard}
	gSamplerWord.Store(packSamplerWord(1, 0))
	gProviderState.Store(1)
	for i := int64(0); i < 2048; i++ {
		m := lt.spanEnter("w3.span", 1, true, i)
		lt.spanEnd(m)
	}
	drop0 := shard.dropped.Load()
	acc := int64(0)
	t0 := time.Now()
	for i := int64(0); i < n; i++ {
		m := lt.spanEnter("w3.span", 1, true, i)
		acc++
		lt.spanEnd(m)
	}
	dt := time.Since(t0).Nanoseconds()
	dropped := shard.dropped.Load() - drop0
	gProviderState.Store(0)
	if dt <= 0 {
		dt = 1
	}
	fmt.Printf("RESULT workload=w3b_sat iters=%d elapsed_ns=%d dropped=%d checksum=%d\n", n, dt, dropped, acc)
}

// ---------------------------------------------------------------------------
// W4: W3C traceparent + tracestate + baggage Round-Trip
// ---------------------------------------------------------------------------

func lowerHexVal(c byte) int {
	if c >= '0' && c <= '9' {
		return int(c - '0')
	}
	if c >= 'a' && c <= 'f' {
		return int(c-'a') + 10
	}
	return -1
}

func parseTraceparent(h string, ctx *[26]byte, remote bool) bool {
	if len(h) < 55 || h[2] != '-' || h[35] != '-' || h[52] != '-' {
		return false
	}
	v0, v1 := lowerHexVal(h[0]), lowerHexVal(h[1])
	if v0 < 0 || v1 < 0 {
		return false
	}
	ver := (v0 << 4) | v1
	if ver == 0xff || (ver == 0 && len(h) != 55) {
		return false
	}
	var tidOr byte
	for i := 0; i < 16; i++ {
		a, b := lowerHexVal(h[3+i*2]), lowerHexVal(h[4+i*2])
		if a < 0 || b < 0 {
			return false
		}
		ctx[i] = byte((a << 4) | b)
		tidOr |= ctx[i]
	}
	if tidOr == 0 {
		return false
	}
	var sidOr byte
	for i := 0; i < 8; i++ {
		a, b := lowerHexVal(h[36+i*2]), lowerHexVal(h[37+i*2])
		if a < 0 || b < 0 {
			return false
		}
		ctx[16+i] = byte((a << 4) | b)
		sidOr |= ctx[16+i]
	}
	if sidOr == 0 {
		return false
	}
	f0, f1 := lowerHexVal(h[53]), lowerHexVal(h[54])
	if f0 < 0 || f1 < 0 {
		return false
	}
	ctx[24] = byte((f0 << 4) | f1)
	if remote {
		ctx[25] = 1
	} else {
		ctx[25] = 0
	}
	return true
}

const hexChars = "0123456789abcdef"

func formatTraceparent(ctx *[26]byte) string {
	var b [55]byte
	b[0], b[1], b[2] = '0', '0', '-'
	for i := 0; i < 16; i++ {
		b[3+i*2] = hexChars[ctx[i]>>4]
		b[4+i*2] = hexChars[ctx[i]&0xf]
	}
	b[35] = '-'
	for i := 0; i < 8; i++ {
		b[36+i*2] = hexChars[ctx[16+i]>>4]
		b[37+i*2] = hexChars[ctx[16+i]&0xf]
	}
	b[52] = '-'
	b[53] = hexChars[ctx[24]>>4]
	b[54] = hexChars[ctx[24]&0xf]
	return string(b[:])
}

func tsKeyPartOK(s string, capLen int, digitOK bool) bool {
	if len(s) == 0 || len(s) > capLen {
		return false
	}
	c0 := s[0]
	if !((c0 >= 'a' && c0 <= 'z') || (digitOK && c0 >= '0' && c0 <= '9')) {
		return false
	}
	for i := 0; i < len(s); i++ {
		c := s[i]
		if !((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '-' || c == '*' || c == '/') {
			return false
		}
	}
	return true
}

func isHexAny(c byte) bool {
	return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F')
}

func tsCanonicalFast(s string) bool {
	if len(s) == 0 || len(s) > 512 {
		return false
	}
	var keys [32]string
	nEnt := 0
	i := 0
	n := len(s)
	for i < n {
		if nEnt >= 32 {
			return false
		}
		kstart := i
		atPos := -1
		c0 := s[i]
		if !((c0 >= 'a' && c0 <= 'z') || (c0 >= '0' && c0 <= '9')) {
			return false
		}
		for i < n && s[i] != '=' {
			c := s[i]
			if c == '@' {
				if atPos >= 0 {
					return false
				}
				atPos = i
			} else if !((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '-' || c == '*' || c == '/') {
				return false
			}
			i++
		}
		if i == n || i == kstart {
			return false
		}
		k := s[kstart:i]
		if atPos < 0 {
			if c0 < 'a' || c0 > 'z' || len(k) > 256 {
				return false
			}
		} else {
			tl := atPos - kstart
			sl := i - atPos - 1
			if tl == 0 || tl > 241 || sl == 0 || sl > 14 || s[atPos+1] < 'a' || s[atPos+1] > 'z' {
				return false
			}
		}
		for j := 0; j < nEnt; j++ {
			if keys[j] == k {
				return false
			}
		}
		keys[nEnt] = k
		nEnt++
		i++ // '='
		vstart := i
		for i < n && s[i] != ',' {
			c := s[i]
			if c < 0x20 || c > 0x7e || c == '=' {
				return false
			}
			i++
		}
		vlen := i - vstart
		if vlen == 0 || vlen > 256 || s[i-1] == ' ' {
			return false
		}
		if i < n {
			i++
			if i == n {
				return false
			}
		}
	}
	return true
}

func propagateTracestate(s string) (string, bool) {
	if len(s) == 0 {
		return "", true
	}
	if tsCanonicalFast(s) {
		return s, true
	}
	type kv struct{ k, v string }
	var entries [32]kv
	nEnt := 0
	pos := 0
	for pos < len(s) {
		end := strings.IndexByte(s[pos:], ',')
		if end < 0 {
			end = len(s)
		} else {
			end += pos
		}
		a, b := pos, end
		for a < b && (s[a] == ' ' || s[a] == '\t') {
			a++
		}
		for b > a && (s[b-1] == ' ' || s[b-1] == '\t') {
			b--
		}
		if a < b {
			if nEnt >= 32 {
				return "", false
			}
			eq := strings.IndexByte(s[a:b], '=')
			if eq <= 0 {
				return "", false
			}
			k := s[a : a+eq]
			v := s[a+eq+1 : b]
			at := strings.IndexByte(k, '@')
			if at < 0 {
				if !tsKeyPartOK(k, 256, false) {
					return "", false
				}
			} else {
				if !tsKeyPartOK(k[:at], 241, true) || !tsKeyPartOK(k[at+1:], 14, false) {
					return "", false
				}
			}
			if len(v) == 0 || len(v) > 256 || v[len(v)-1] == ' ' {
				return "", false
			}
			for i := 0; i < len(v); i++ {
				c := v[i]
				if c < 0x20 || c > 0x7e || c == ',' || c == '=' {
					return "", false
				}
			}
			for j := 0; j < nEnt; j++ {
				if entries[j].k == k {
					return "", false
				}
			}
			entries[nEnt] = kv{k, v}
			nEnt++
		}
		if end < len(s) {
			pos = end + 1
		} else {
			pos = len(s)
		}
	}
	var sb strings.Builder
	sb.Grow(len(s))
	for i := 0; i < nEnt; i++ {
		if i > 0 {
			sb.WriteByte(',')
		}
		sb.WriteString(entries[i].k)
		sb.WriteByte('=')
		sb.WriteString(entries[i].v)
	}
	out := sb.String()
	return out, len(out) <= 512
}

func bagValValid(v string) bool {
	semi := strings.IndexByte(v, ';')
	base := v
	if semi >= 0 {
		base = v[:semi]
	}
	for i := 0; i < len(base); i++ {
		c := base[i]
		if c <= 0x20 || c >= 0x7f || c == ',' || c == ';' || c == '"' || c == '\\' {
			return false
		}
		if c == '%' {
			if i+2 >= len(base) || !isHexAny(base[i+1]) || !isHexAny(base[i+2]) {
				return false
			}
			i += 2
		}
	}
	if semi < 0 {
		return true
	}
	p := semi + 1
	for p <= len(v) {
		nx := strings.IndexByte(v[p:], ';')
		if nx < 0 {
			nx = len(v)
		} else {
			nx += p
		}
		prop := v[p:nx]
		if len(prop) == 0 {
			return false
		}
		peq := strings.IndexByte(prop, '=')
		pk := prop
		if peq >= 0 {
			pk = prop[:peq]
		}
		if len(pk) == 0 {
			return false
		}
		for i := 0; i < len(pk); i++ {
			c := pk[i]
			if c <= 0x20 || c >= 0x7f || c == ',' || c == ';' || c == '=' || c == '"' || c == '\\' {
				return false
			}
		}
		if peq >= 0 {
			pv := prop[peq+1:]
			if len(pv) == 0 {
				return false
			}
			for i := 0; i < len(pv); i++ {
				c := pv[i]
				if c <= 0x20 || c >= 0x7f || c == ',' || c == ';' || c == '"' || c == '\\' {
					return false
				}
			}
		}
		if nx == len(v) {
			break
		}
		p = nx + 1
	}
	return true
}

func bagCanonicalFast(s string) bool {
	if len(s) == 0 {
		return true
	}
	if len(s) > 8192 {
		return false
	}
	var keys [64]string
	nIt := 0
	i := 0
	n := len(s)
	for i < n {
		if nIt >= 64 {
			return false
		}
		kstart := i
		for i < n && s[i] != '=' {
			c := s[i]
			if c <= 0x20 || c >= 0x7f || c == ',' || c == ';' || c == '"' || c == '\\' {
				return false
			}
			i++
		}
		if i == n || i == kstart {
			return false
		}
		k := s[kstart:i]
		for j := 0; j < nIt; j++ {
			if keys[j] == k {
				return false
			}
		}
		keys[nIt] = k
		nIt++
		i++ // '='
		for i < n && s[i] != ',' {
			c := s[i]
			if c <= 0x20 || c >= 0x7f || c == '"' || c == '\\' || c == ';' {
				return false
			}
			if c == '%' {
				if i+2 >= n || !isHexAny(s[i+1]) || !isHexAny(s[i+2]) {
					return false
				}
				i += 2
			}
			i++
		}
		if i < n {
			i++
			if i == n {
				return false
			}
		}
	}
	return true
}

func parseAndFormatBaggage(s string) (string, bool) {
	if len(s) == 0 {
		return "", true
	}
	if len(s) > 8192 {
		return "", false
	}
	if bagCanonicalFast(s) {
		return s, true
	}
	type kv struct{ k, v string }
	var items [64]kv
	nIt := 0
	pos := 0
	for pos < len(s) {
		end := strings.IndexByte(s[pos:], ',')
		if end < 0 {
			end = len(s)
		} else {
			end += pos
		}
		a, b := pos, end
		for a < b && (s[a] == ' ' || s[a] == '\t') {
			a++
		}
		for b > a && (s[b-1] == ' ' || s[b-1] == '\t') {
			b--
		}
		if a == b || nIt >= 64 {
			return "", false
		}
		eq := strings.IndexByte(s[a:b], '=')
		if eq <= 0 {
			return "", false
		}
		k := strings.TrimRight(s[a:a+eq], " \t")
		v := strings.TrimLeft(s[a+eq+1:b], " \t")
		if len(k) == 0 {
			return "", false
		}
		for i := 0; i < len(k); i++ {
			c := k[i]
			if c <= 0x20 || c >= 0x7f || c == ',' || c == ';' || c == '=' || c == '"' || c == '\\' {
				return "", false
			}
		}
		if !bagValValid(v) {
			return "", false
		}
		for j := 0; j < nIt; j++ {
			if items[j].k == k {
				copy(items[j:nIt-1], items[j+1:nIt])
				nIt--
				break
			}
		}
		items[nIt] = kv{k, v}
		nIt++
		if end < len(s) {
			pos = end + 1
			if pos == len(s) {
				return "", false
			}
		} else {
			pos = len(s)
		}
	}
	var sb strings.Builder
	sb.Grow(len(s))
	for i := 0; i < nIt; i++ {
		if i > 0 {
			sb.WriteByte(',')
		}
		sb.WriteString(items[i].k)
		sb.WriteByte('=')
		sb.WriteString(items[i].v)
	}
	out := sb.String()
	return out, len(out) <= 8192
}

func w4Mix(tp, ts, bag string) int64 {
	n0, n1, n2 := len(tp), len(ts), len(bag)
	var b0, b1, b2 int64
	if n0 > 0 {
		b0 = int64(tp[n0-1])
	}
	if n1 > 0 {
		b1 = int64(ts[0])
	}
	if n2 > 0 {
		b2 = int64(bag[n2-1])
	}
	return int64(n0+n1+n2) + (b0 ^ b1 ^ b2)
}

func cmdW4() {
	n := parseArgInt64(2, 1000000)
	tps := [4]string{
		"00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01",
		"00-0af7651916cd43dd8448eb211c80319c-b7ad6b7169203331-00",
		"00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01",
		"00-0af7651916cd43dd8448eb211c80319c-b7ad6b7169203331-00",
	}
	tss := [4]string{
		"rojo=00f067aa0ba902b7,congo=t61rcWkgMzE",
		"vendor1=val1,vendor2=val2,vendor3=val3",
		" rojo=00f067aa0ba902b7 , congo=t61rcWkgMzE ",
		"congo=t61rcWkgMzE",
	}
	bags := [4]string{
		"userId=alice,serverNode=DF%2028,isProduction=false",
		"tenant=acme,region=us-west,tier=gold",
		"env=dev, userId=alice, env=prod",
		" k1 = v1%20a;prop=1 , k2 = v2 ",
	}
	var ctx [26]byte
	var fixSb strings.Builder
	for f := 0; f < 4; f++ {
		if !parseTraceparent(tps[f], &ctx, true) {
			os.Exit(1)
		}
		ots, ok1 := propagateTracestate(tss[f])
		obag, ok2 := parseAndFormatBaggage(bags[f])
		if !ok1 || !ok2 {
			os.Exit(1)
		}
		otp := formatTraceparent(&ctx)
		if f > 0 {
			fixSb.WriteByte('\n')
		}
		fixSb.WriteString(otp)
		fixSb.WriteByte('|')
		fixSb.WriteString(ots)
		fixSb.WriteByte('|')
		fixSb.WriteString(obag)
	}
	fixH32 := fnv1a32([]byte(fixSb.String()))
	acc := int64(0)
	for i := int64(0); i < 2000; i++ {
		idx := i & 3
		if !parseTraceparent(tps[idx], &ctx, true) {
			os.Exit(1)
		}
		ots, ok1 := propagateTracestate(tss[idx])
		obag, ok2 := parseAndFormatBaggage(bags[idx])
		if !ok1 || !ok2 {
			os.Exit(1)
		}
		otp := formatTraceparent(&ctx)
		acc += w4Mix(otp, ots, obag)
	}
	acc = 0
	t0 := time.Now()
	for i := int64(0); i < n; i++ {
		idx := i & 3
		if !parseTraceparent(tps[idx], &ctx, true) {
			os.Exit(1)
		}
		ots, ok1 := propagateTracestate(tss[idx])
		obag, ok2 := parseAndFormatBaggage(bags[idx])
		if !ok1 || !ok2 {
			os.Exit(1)
		}
		otp := formatTraceparent(&ctx)
		acc += w4Mix(otp, ots, obag)
	}
	dt := time.Since(t0).Nanoseconds()
	if dt <= 0 {
		dt = 1
	}
	fmt.Printf("RESULT workload=w4 iters=%d elapsed_ns=%d fixtures_fnv1a=%d checksum=%d\n", n, dt, fixH32, acc)
}

// ---------------------------------------------------------------------------
// W5: OTLP/Protobuf v1.3.2 Batch Encode (Byte-Identical to Alien & C++)
// ---------------------------------------------------------------------------

type pbAttr struct {
	key   string
	isStr bool
	sval  string
	ival  int64
}

type pbSpan struct {
	traceID      [16]byte
	spanID       [8]byte
	parentSpanID [8]byte
	hasParent    bool
	traceFlags   uint32
	hasIsRemote  bool
	isRemote     bool
	kind         uint32
	statusCode   uint32
	tracestate   string
	name         string
	startNs      uint64
	endNs        uint64
	attrs        []pbAttr
}

func pbVarint(dst []byte, v uint64) []byte {
	for v >= 0x80 {
		dst = append(dst, byte((v&0x7f)|0x80))
		v >>= 7
	}
	return append(dst, byte(v))
}

func pbVarintSize(v uint64) int {
	n := 1
	for v >= 0x80 {
		v >>= 7
		n++
	}
	return n
}

func pbTag(dst []byte, field uint32, wire uint32) []byte {
	return pbVarint(dst, (uint64(field)<<3)|uint64(wire))
}

func pbFixed32(dst []byte, field uint32, v uint32) []byte {
	dst = pbTag(dst, field, 5)
	return append(dst, byte(v), byte(v>>8), byte(v>>16), byte(v>>24))
}

func pbFixed64(dst []byte, field uint32, v uint64) []byte {
	dst = pbTag(dst, field, 1)
	return append(dst, byte(v), byte(v>>8), byte(v>>16), byte(v>>24),
		byte(v>>32), byte(v>>40), byte(v>>48), byte(v>>56))
}

func pbBytes(dst []byte, field uint32, b []byte) []byte {
	dst = pbTag(dst, field, 2)
	dst = pbVarint(dst, uint64(len(b)))
	return append(dst, b...)
}

func pbStr(dst []byte, field uint32, s string) []byte {
	dst = pbTag(dst, field, 2)
	dst = pbVarint(dst, uint64(len(s)))
	return append(dst, s...)
}

func pbStrNZ(dst []byte, field uint32, s string) []byte {
	if len(s) == 0 {
		return dst
	}
	return pbStr(dst, field, s)
}

func pbU32NZ(dst []byte, field uint32, v uint32) []byte {
	if v == 0 {
		return dst
	}
	dst = pbTag(dst, field, 0)
	return pbVarint(dst, uint64(v))
}

func pbPushAttrs(dst []byte, attrs []pbAttr, fnum uint32) []byte {
	for i := range attrs {
		a := &attrs[i]
		var vlen int
		if a.isStr {
			vlen = 1 + pbVarintSize(uint64(len(a.sval))) + len(a.sval)
		} else {
			vlen = 1 + pbVarintSize(uint64(a.ival))
		}
		klen := 1 + pbVarintSize(uint64(vlen)) + vlen
		if len(a.key) > 0 {
			klen += 1 + pbVarintSize(uint64(len(a.key))) + len(a.key)
		}
		dst = pbTag(dst, fnum, 2)
		dst = pbVarint(dst, uint64(klen))
		if len(a.key) > 0 {
			dst = pbStr(dst, 1, a.key)
		}
		dst = pbTag(dst, 2, 2)
		dst = pbVarint(dst, uint64(vlen))
		if a.isStr {
			dst = pbStr(dst, 1, a.sval)
		} else {
			dst = pbTag(dst, 3, 0)
			dst = pbVarint(dst, uint64(a.ival))
		}
	}
	return dst
}

func encodeTraceRequest(resAttrs []pbAttr, scName, scVer string, spans []pbSpan, schemaURL string) []byte {
	resBuf := pbPushAttrs(make([]byte, 0, 128), resAttrs, 1)
	scBuf := make([]byte, 0, 64)
	scBuf = pbStrNZ(scBuf, 1, scName)
	scBuf = pbStrNZ(scBuf, 2, scVer)

	ssBuf := make([]byte, 0, len(spans)*240+128)
	ssBuf = pbBytes(ssBuf, 1, scBuf)
	spBuf := make([]byte, 0, 256)
	stBuf := make([]byte, 0, 16)
	for i := range spans {
		sp := &spans[i]
		spBuf = spBuf[:0]
		spBuf = pbBytes(spBuf, 1, sp.traceID[:])
		spBuf = pbBytes(spBuf, 2, sp.spanID[:])
		spBuf = pbStrNZ(spBuf, 3, sp.tracestate)
		if sp.hasParent {
			spBuf = pbBytes(spBuf, 4, sp.parentSpanID[:])
		}
		spBuf = pbStrNZ(spBuf, 5, sp.name)
		spBuf = pbU32NZ(spBuf, 6, sp.kind)
		spBuf = pbFixed64(spBuf, 7, sp.startNs)
		spBuf = pbFixed64(spBuf, 8, sp.endNs)
		spBuf = pbPushAttrs(spBuf, sp.attrs, 9)
		if sp.statusCode != 0 {
			stBuf = pbU32NZ(stBuf[:0], 3, sp.statusCode)
			spBuf = pbBytes(spBuf, 15, stBuf)
		}
		sflags := sp.traceFlags & 255
		if sp.hasIsRemote {
			sflags |= 256
		}
		if sp.isRemote {
			sflags |= 512
		}
		if sflags != 0 {
			spBuf = pbFixed32(spBuf, 16, sflags)
		}
		ssBuf = pbBytes(ssBuf, 2, spBuf)
	}
	ssBuf = pbStrNZ(ssBuf, 3, schemaURL)

	rsBuf := make([]byte, 0, len(resBuf)+len(ssBuf)+64)
	rsBuf = pbBytes(rsBuf, 1, resBuf)
	rsBuf = pbBytes(rsBuf, 2, ssBuf)
	rsBuf = pbStrNZ(rsBuf, 3, schemaURL)

	req := make([]byte, 0, len(rsBuf)+16)
	req = pbBytes(req, 1, rsBuf)
	return req
}

func cmdW5() {
	batches := parseArgInt64(2, 1000)
	resAttrs := []pbAttr{
		{key: "service.name", isStr: true, sval: "otel-bench-svc"},
		{key: "service.version", isStr: true, sval: "1.0.0"},
		{key: "deployment.environment", isStr: true, sval: "production"},
	}
	scName := "alien.otel.bench"
	scVer := "1.3.2"
	schema := "https://opentelemetry.io/schemas/1.26.0"
	spans := make([]pbSpan, 512)
	for i := 0; i < 512; i++ {
		sp := &spans[i]
		for j := 0; j < 14; j++ {
			sp.traceID[j] = byte(j + 1)
		}
		sp.traceID[14] = byte((i >> 8) & 0xff)
		sp.traceID[15] = byte(i & 0xff)
		for j := 0; j < 6; j++ {
			sp.spanID[j] = byte((j + 1) * 16)
		}
		sp.spanID[6] = byte(((i >> 8) + 1) & 0xff)
		sp.spanID[7] = byte(i & 0xff)
		sp.hasParent = i != 0
		if i != 0 {
			sp.parentSpanID = [8]byte{0xa0, 0xb0, 0xc0, 0xd0, 0xe0, 0xf0, 0x00, 0x01}
		}
		sp.traceFlags = 1
		sp.hasIsRemote = true
		sp.isRemote = (i & 1) == 1
		sp.kind = 2
		sp.statusCode = 1
		sp.tracestate = "congo=t61rcWkgMzE"
		sp.name = "GET /api/v1/orders"
		sp.startNs = 1700000000000000000 + uint64(i)*1000
		sp.endNs = sp.startNs + 250000
		sp.attrs = []pbAttr{
			{key: "http.request.method", isStr: true, sval: "GET"},
			{key: "url.path", isStr: true, sval: "/api/v1/orders"},
			{key: "http.response.status_code", isStr: false, ival: 200},
			{key: "net.peer.port", isStr: false, ival: int64(443 + (i & 63))},
		}
	}
	sample := encodeTraceRequest(resAttrs, scName, scVer, spans, schema)
	if len(os.Args) > 3 && len(os.Args[3]) > 0 {
		_ = os.WriteFile(os.Args[3], sample, 0644)
	}
	h32 := fnv1a32(sample)
	blen := len(sample)

	tot := int64(0)
	for i := 0; i < 5; i++ {
		w := encodeTraceRequest(resAttrs, scName, scVer, spans, schema)
		tot += int64(len(w))
	}
	tot = 0
	t0 := time.Now()
	for i := int64(0); i < batches; i++ {
		w := encodeTraceRequest(resAttrs, scName, scVer, spans, schema)
		tot += int64(len(w))
	}
	dt := time.Since(t0).Nanoseconds()
	if dt <= 0 {
		dt = 1
	}
	fmt.Printf("RESULT workload=w5 batches=%d spans_per_batch=512 elapsed_ns=%d batch_bytes=%d fnv1a_32=%d total_bytes=%d\n",
		batches, dt, blen, h32, tot)
}

// ---------------------------------------------------------------------------
// W6: Idiomatic Go net/http Loopback Server (off / ratio1 / all)
// ---------------------------------------------------------------------------

func cmdW6Server() {
	mode := "off"
	if len(os.Args) > 2 {
		mode = os.Args[2]
	}
	port := "0"
	if len(os.Args) > 3 {
		port = os.Args[3]
	}
	otelOn := mode != "off"
	const numShards = 8
	var shards [numShards]*spscShard
	var shardMus [numShards]sync.Mutex
	var shardIdx atomic.Uint64
	if otelOn {
		for i := 0; i < numShards; i++ {
			shards[i] = newSpscShard(16384)
		}
		if mode == "ratio1" {
			gSamplerWord.Store(packSamplerWord(2, 10000))
		} else {
			gSamplerWord.Store(packSamplerWord(1, 0))
		}
		gProviderState.Store(1)
		go func() {
			batch := make([][]byte, 0, 128)
			for {
				got := 0
				for i := 0; i < numShards; i++ {
					got += shards[i].drainOwned(&batch, 128)
				}
				if got == 0 {
					time.Sleep(time.Millisecond)
				}
			}
		}()
	} else {
		gProviderState.Store(0)
	}

	body := []byte(`{"ok":true,"service":"otel_bench"}`)
	var rngPool = sync.Pool{
		New: func() any {
			id := shardIdx.Add(1)
			r := newXoshiro(0x9e3779b97f4a7c15 * id)
			return &r
		},
	}

	mux := http.NewServeMux()
	mux.HandleFunc("/bench", func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet || r.URL.Path != "/bench" {
			w.Header().Set("Content-Type", "application/json; charset=utf-8")
			w.WriteHeader(404)
			_, _ = w.Write([]byte(`{"error":"not_found"}`))
			return
		}
		w.Header().Set("Content-Type", "application/json; charset=utf-8")
		if otelOn {
			tp := r.Header.Get("traceparent")
			ts := r.Header.Get("tracestate")
			var pctx [26]byte
			hasP := parseTraceparent(tp, &pctx, true)
			rng := rngPool.Get().(*xoshiro256)
			idx := int(rng.next() & (numShards - 1))
			lt := localTracer{rng: *rng, shard: shards[idx]}
			if hasP {
				lt.ctx = otelCtx26{
					tidHi:      binary.BigEndian.Uint64(pctx[0:8]),
					tidLo:      binary.BigEndian.Uint64(pctx[8:16]),
					spanID:     binary.BigEndian.Uint64(pctx[16:24]),
					flags:      pctx[24],
					remote:     1,
					valid:      true,
					tracestate: ts,
				}
			}
			m := lt.spanEnter("GET /bench", 2, true, 200)
			if m == 2 {
				lt.frame.httpAttrs = true
			}
			var cctx [26]byte
			binary.BigEndian.PutUint64(cctx[0:8], lt.ctx.tidHi)
			binary.BigEndian.PutUint64(cctx[8:16], lt.ctx.tidLo)
			binary.BigEndian.PutUint64(cctx[16:24], lt.ctx.spanID)
			cctx[24] = lt.ctx.flags
			w.Header().Set("traceparent", formatTraceparent(&cctx))
			if m == 2 {
				shardMus[idx].Lock()
				lt.spanEnd(m)
				shardMus[idx].Unlock()
			} else {
				lt.spanEnd(m)
			}
			*rng = lt.rng
			rngPool.Put(rng)
		}
		w.WriteHeader(200)
		_, _ = w.Write(body)
	})

	ln, err := net.Listen("tcp4", "127.0.0.1:"+port)
	if err != nil {
		fmt.Fprintf(os.Stderr, "listen failed: %v\n", err)
		os.Exit(1)
	}
	tcpAddr := ln.Addr().(*net.TCPAddr)
	fmt.Printf("READY %d\n", tcpAddr.Port)
	_ = os.Stdout.Sync()
	srv := &http.Server{Handler: mux}
	_ = srv.Serve(ln)
}

// ---------------------------------------------------------------------------
// W7a & W7b: Parked Goroutines (100k Contexts / 10k Open Recording Spans)
// ---------------------------------------------------------------------------

type otelCtxKey struct{}

func cmdW7a() {
	n := int(parseArgInt64(2, 100000))
	root := otelCtx26{
		tidHi:  0x4bf92f3577b34da6,
		tidLo:  0xa3ce929d0e0e4736,
		spanID: 0x00f067aa0ba902b7,
		flags:  1,
		remote: 1,
		valid:  true,
	}
	runtime.GC()
	rssBefore := readVmRssKiB()

	wakeCh := make(chan struct{})
	var readyWg, doneWg sync.WaitGroup
	var okCnt atomic.Int64
	readyWg.Add(n)
	doneWg.Add(n)
	for i := 0; i < n; i++ {
		ctx := context.WithValue(context.Background(), otelCtxKey{}, root)
		go func(c context.Context) {
			defer doneWg.Done()
			readyWg.Done()
			<-wakeCh
			if sc, ok := c.Value(otelCtxKey{}).(otelCtx26); ok && sc.valid && (sc.tidHi|sc.tidLo) != 0 && sc.spanID != 0 {
				okCnt.Add(1)
			}
		}(ctx)
	}
	readyWg.Wait()
	runtime.GC()
	rssParked := readVmRssKiB()

	t0 := time.Now()
	close(wakeCh)
	doneWg.Wait()
	dt := time.Since(t0).Nanoseconds()
	if dt <= 0 {
		dt = 1
	}
	delta := rssParked - rssBefore
	if delta < 0 {
		delta = 0
	}
	fmt.Printf("RESULT workload=w7a actors=%d ok_ctx=%d rss_before_kib=%d rss_parked_kib=%d rss_delta_kib=%d wake_elapsed_ns=%d scope_oom_drops=0 overflow_spans=0\n",
		n, okCnt.Load(), rssBefore, rssParked, delta, dt)
}

func cmdW7b() {
	n := int(parseArgInt64(2, 10000))
	shard := newSpscShard(16384)
	var shardMu sync.Mutex
	runtime.GC()
	rssBefore := readVmRssKiB()

	wakeCh := make(chan struct{})
	var readyWg, doneWg sync.WaitGroup
	var okCnt atomic.Int64
	readyWg.Add(n)
	doneWg.Add(n)
	for i := 0; i < n; i++ {
		idx := uint64(i)
		go func() {
			defer doneWg.Done()
			fr := otelFrame{
				startNs:  time.Now().UnixNano(),
				spanKind: 1,
				sampled:  true,
				nameLen:  8,
			}
			copy(fr.nameBuf[:8], "w7b.open")
			tidHi := uint64(0x4bf92f3577b34da6)
			tidLo := uint64(0xa3ce929d0e0e0001) + idx
			sid := uint64(0x00f067aa00000001) + idx
			readyWg.Done()
			<-wakeCh
			endNs := time.Now().UnixNano()
			if endNs < fr.startNs {
				endNs = fr.startNs
			}
			var rec rawSpanRecord
			rec.tidHi = tidHi
			rec.tidLo = tidLo
			rec.spanID = sid
			rec.startNs = fr.startNs
			rec.endNs = endNs
			rec.flagsU32 = 1 | (1 << 16)
			rec.nameLen = 8
			copy(rec.inlinePayload[:8], fr.nameBuf[:8])
			shardMu.Lock()
			shard.push(&rec)
			shardMu.Unlock()
			okCnt.Add(1)
		}()
	}
	readyWg.Wait()
	runtime.GC()
	rssParked := readVmRssKiB()

	t0 := time.Now()
	close(wakeCh)
	doneWg.Wait()
	dt := time.Since(t0).Nanoseconds()
	if dt <= 0 {
		dt = 1
	}
	batch := make([][]byte, 0, 128)
	drained := 0
	for {
		k := shard.drainOwned(&batch, 128)
		if k == 0 {
			break
		}
		drained += k
	}
	delta := rssParked - rssBefore
	if delta < 0 {
		delta = 0
	}
	fmt.Printf("RESULT workload=w7b actors=%d ok_resumed=%d recorded_spans=%d ring_dropped=%d rss_before_kib=%d rss_parked_kib=%d rss_delta_kib=%d resume_elapsed_ns=%d scope_oom_drops=0 overflow_spans=0\n",
		n, okCnt.Load(), drained, shard.dropped.Load(), rssBefore, rssParked, delta, dt)
}

func main() {
	if len(os.Args) < 2 {
		fmt.Fprintln(os.Stderr, "Usage: baseline_go <w2a|w2b|w3a_1t|w3a_8t|w3b_sat|w4|w5|w6_server|w7a|w7b> [args]")
		os.Exit(2)
	}
	switch os.Args[1] {
	case "w2a":
		cmdW2a()
	case "w2b":
		cmdW2b()
	case "w3a_1t":
		cmdW3a("w3a_1t", 1, parseArgInt64(2, 1000000), parseArgInt64(3, 0))
	case "w3a_8t":
		cmdW3a("w3a_8t", 8, parseArgInt64(2, 1000000), parseArgInt64(3, 0))
	case "w3b_sat":
		cmdW3bSat()
	case "w4":
		cmdW4()
	case "w5":
		cmdW5()
	case "w6_server":
		cmdW6Server()
	case "w7a":
		cmdW7a()
	case "w7b":
		cmdW7b()
	default:
		fmt.Fprintf(os.Stderr, "unknown cmd: %s\n", os.Args[1])
		os.Exit(2)
	}
}
