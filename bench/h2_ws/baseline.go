// bench/h2_ws/baseline.go -- Go (stdlib only) arm of the HPACK / HTTP/2 frame / WebSocket benchmark.
// Usage: baseline hpack - [OUT] | baseline h2frames FILE [OUT] | baseline ws FILE [OUT]
// Same canonical algorithms as driver.aln and baseline.c (see README.md); prints "<signature> ns=<codec ns>" or
// writes the full output to OUT.
package main

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"os"
	"strconv"
	"time"
)

var hc = [257]uint32{
	0x1ff8, 0x7fffd8, 0xfffffe2, 0xfffffe3, 0xfffffe4, 0xfffffe5, 0xfffffe6, 0xfffffe7, 0xfffffe8, 0xffffea, 0x3ffffffc, 0xfffffe9, 0xfffffea, 0x3ffffffd, 0xfffffeb, 0xfffffec,
	0xfffffed, 0xfffffee, 0xfffffef, 0xffffff0, 0xffffff1, 0xffffff2, 0x3ffffffe, 0xffffff3, 0xffffff4, 0xffffff5, 0xffffff6, 0xffffff7, 0xffffff8, 0xffffff9, 0xffffffa, 0xffffffb,
	0x14, 0x3f8, 0x3f9, 0xffa, 0x1ff9, 0x15, 0xf8, 0x7fa, 0x3fa, 0x3fb, 0xf9, 0x7fb, 0xfa, 0x16, 0x17, 0x18,
	0x0, 0x1, 0x2, 0x19, 0x1a, 0x1b, 0x1c, 0x1d, 0x1e, 0x1f, 0x5c, 0xfb, 0x7ffc, 0x20, 0xffb, 0x3fc,
	0x1ffa, 0x21, 0x5d, 0x5e, 0x5f, 0x60, 0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a,
	0x6b, 0x6c, 0x6d, 0x6e, 0x6f, 0x70, 0x71, 0x72, 0xfc, 0x73, 0xfd, 0x1ffb, 0x7fff0, 0x1ffc, 0x3ffc, 0x22,
	0x7ffd, 0x3, 0x23, 0x4, 0x24, 0x5, 0x25, 0x26, 0x27, 0x6, 0x74, 0x75, 0x28, 0x29, 0x2a, 0x7,
	0x2b, 0x76, 0x2c, 0x8, 0x9, 0x2d, 0x77, 0x78, 0x79, 0x7a, 0x7b, 0x7ffe, 0x7fc, 0x3ffd, 0x1ffd, 0xffffffc,
	0xfffe6, 0x3fffd2, 0xfffe7, 0xfffe8, 0x3fffd3, 0x3fffd4, 0x3fffd5, 0x7fffd9, 0x3fffd6, 0x7fffda, 0x7fffdb, 0x7fffdc, 0x7fffdd, 0x7fffde, 0xffffeb, 0x7fffdf,
	0xffffec, 0xffffed, 0x3fffd7, 0x7fffe0, 0xffffee, 0x7fffe1, 0x7fffe2, 0x7fffe3, 0x7fffe4, 0x1fffdc, 0x3fffd8, 0x7fffe5, 0x3fffd9, 0x7fffe6, 0x7fffe7, 0xffffef,
	0x3fffda, 0x1fffdd, 0xfffe9, 0x3fffdb, 0x3fffdc, 0x7fffe8, 0x7fffe9, 0x1fffde, 0x7fffea, 0x3fffdd, 0x3fffde, 0xfffff0, 0x1fffdf, 0x3fffdf, 0x7fffeb, 0x7fffec,
	0x1fffe0, 0x1fffe1, 0x3fffe0, 0x1fffe2, 0x7fffed, 0x3fffe1, 0x7fffee, 0x7fffef, 0xfffea, 0x3fffe2, 0x3fffe3, 0x3fffe4, 0x7ffff0, 0x3fffe5, 0x3fffe6, 0x7ffff1,
	0x3ffffe0, 0x3ffffe1, 0xfffeb, 0x7fff1, 0x3fffe7, 0x7ffff2, 0x3fffe8, 0x1ffffec, 0x3ffffe2, 0x3ffffe3, 0x3ffffe4, 0x7ffffde, 0x7ffffdf, 0x3ffffe5, 0xfffff1, 0x1ffffed,
	0x7fff2, 0x1fffe3, 0x3ffffe6, 0x7ffffe0, 0x7ffffe1, 0x3ffffe7, 0x7ffffe2, 0xfffff2, 0x1fffe4, 0x1fffe5, 0x3ffffe8, 0x3ffffe9, 0xffffffd, 0x7ffffe3, 0x7ffffe4, 0x7ffffe5,
	0xfffec, 0xfffff3, 0xfffed, 0x1fffe6, 0x3fffe9, 0x1fffe7, 0x1fffe8, 0x7ffff3, 0x3fffea, 0x3fffeb, 0x1ffffee, 0x1ffffef, 0xfffff4, 0xfffff5, 0x3ffffea, 0x7ffff4,
	0x3ffffeb, 0x7ffffe6, 0x3ffffec, 0x3ffffed, 0x7ffffe7, 0x7ffffe8, 0x7ffffe9, 0x7ffffea, 0x7ffffeb, 0xffffffe, 0x7ffffec, 0x7ffffed, 0x7ffffee, 0x7ffffef, 0x7fffff0, 0x3ffffee,
	0x3fffffff,
}
var hl = [257]uint8{
	13, 23, 28, 28, 28, 28, 28, 28, 28, 24, 30, 28, 28, 30, 28, 28, 28, 28, 28, 28, 28, 28, 30, 28, 28, 28, 28, 28, 28, 28, 28, 28,
	6, 10, 10, 12, 13, 6, 8, 11, 10, 10, 8, 11, 8, 6, 6, 6, 5, 5, 5, 6, 6, 6, 6, 6, 6, 6, 7, 8, 15, 6, 12, 10,
	13, 6, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 8, 7, 8, 13, 19, 13, 14, 6,
	15, 5, 6, 5, 6, 5, 6, 6, 6, 5, 7, 7, 6, 6, 6, 5, 6, 7, 6, 5, 5, 6, 7, 7, 7, 7, 7, 15, 11, 14, 13, 28,
	20, 22, 20, 20, 22, 22, 22, 23, 22, 23, 23, 23, 23, 23, 24, 23, 24, 24, 22, 23, 24, 23, 23, 23, 23, 21, 22, 23, 22, 23, 23, 24,
	22, 21, 20, 22, 22, 23, 23, 21, 23, 22, 22, 24, 21, 22, 23, 23, 21, 21, 22, 21, 23, 22, 23, 23, 20, 22, 22, 22, 23, 22, 22, 23,
	26, 26, 20, 19, 22, 23, 22, 25, 26, 26, 26, 27, 27, 26, 24, 25, 19, 21, 26, 27, 27, 26, 27, 24, 21, 21, 26, 26, 28, 27, 27, 27,
	20, 24, 20, 21, 22, 21, 21, 23, 22, 22, 25, 25, 24, 24, 26, 23, 26, 27, 26, 26, 27, 27, 27, 27, 27, 28, 27, 27, 27, 27, 27, 26,
	30,
}

func die(m string) {
	fmt.Fprintln(os.Stderr, "baseline.go:", m)
	os.Exit(1)
}

// ---------------- Huffman ----------------
func huffLen(s []byte) int {
	var bits uint64
	for _, b := range s {
		bits += uint64(hl[b])
	}
	return int((bits + 7) >> 3)
}

func huffEnc(out []byte, s []byte) []byte {
	var acc uint64
	nb := uint(0)
	for _, b := range s {
		acc = acc<<hl[b] | uint64(hc[b])
		nb += uint(hl[b])
		for nb >= 8 {
			nb -= 8
			out = append(out, byte(acc>>nb))
		}
	}
	if nb > 0 {
		out = append(out, byte(acc<<(8-nb))|byte(0xff>>nb))
	}
	return out
}

type hState struct {
	next       uint16
	sym, flags uint8 // flags: 1 emit, 2 accept, 4 fail
}

var ht [][16]hState

func huffBuild() {
	tree := make([][2]int, 1024)
	sym := make([]int, 1024)
	for i := range tree {
		tree[i] = [2]int{-1, -1}
		sym[i] = -1
	}
	nodes := 1
	for s := 0; s < 257; s++ {
		node := 0
		for k := int(hl[s]) - 1; k >= 0; k-- {
			bit := int(hc[s]>>uint(k)) & 1
			if tree[node][bit] < 0 {
				tree[node][bit] = nodes
				nodes++
			}
			node = tree[node][bit]
		}
		sym[node] = s
	}
	id := make([]int, 1024)
	n := 0
	for i := 0; i < nodes; i++ {
		id[i] = -1
		if sym[i] < 0 {
			id[i] = n
			n++
		}
	}
	depth := make([]int, 1024)
	ones := make([]bool, 1024)
	ones[0] = true
	for i := 0; i < nodes; i++ {
		for b := 0; b < 2; b++ {
			if c := tree[i][b]; c >= 0 {
				depth[c] = depth[i] + 1
				ones[c] = ones[i] && b == 1
			}
		}
	}
	ht = make([][16]hState, n)
	for i := 0; i < nodes; i++ {
		if sym[i] >= 0 {
			continue
		}
		for nib := 0; nib < 16; nib++ {
			node, flags, sy, fail := i, uint8(0), uint8(0), false
			for k := 3; k >= 0; k-- {
				c := tree[node][(nib>>uint(k))&1]
				if c < 0 {
					fail = true
					break
				}
				node = c
				if sym[node] >= 0 {
					if sym[node] == 256 {
						fail = true
						break
					}
					sy = uint8(sym[node])
					flags |= 1
					node = 0
				}
			}
			if fail {
				ht[id[i]][nib] = hState{0, 0, 4}
				continue
			}
			if ones[node] && depth[node] < 8 {
				flags |= 2
			}
			ht[id[i]][nib] = hState{uint16(id[node]), sy, flags}
		}
	}
}

func huffDec(out []byte, s []byte) ([]byte, bool) {
	state, accept := 0, true
	for _, c := range s {
		a := ht[state][c>>4]
		if a.flags&4 != 0 {
			return out, false
		}
		if a.flags&1 != 0 {
			out = append(out, a.sym)
		}
		b := ht[a.next][c&15]
		if b.flags&4 != 0 {
			return out, false
		}
		if b.flags&1 != 0 {
			out = append(out, b.sym)
		}
		state = int(b.next)
		accept = b.flags&2 != 0
	}
	return out, accept
}

// ---------------- HPACK tables ----------------
var sn = [61]string{":authority", ":method", ":method", ":path", ":path", ":scheme", ":scheme", ":status", ":status",
	":status", ":status", ":status", ":status", ":status", "accept-charset", "accept-encoding", "accept-language",
	"accept-ranges", "accept", "access-control-allow-origin", "age", "allow", "authorization", "cache-control",
	"content-disposition", "content-encoding", "content-language", "content-length", "content-location", "content-range",
	"content-type", "cookie", "date", "etag", "expect", "expires", "from", "host", "if-match", "if-modified-since",
	"if-none-match", "if-range", "if-unmodified-since", "last-modified", "link", "location", "max-forwards",
	"proxy-authenticate", "proxy-authorization", "range", "referer", "refresh", "retry-after", "server", "set-cookie",
	"strict-transport-security", "transfer-encoding", "user-agent", "vary", "via", "www-authenticate"}
var sv = [16]string{"", "GET", "POST", "/", "/index.html", "http", "https", "200", "204", "206", "304", "400", "404",
	"500", "", "gzip, deflate"}

func sval(i int) string {
	if i < 16 {
		return sv[i]
	}
	return ""
}

func fnv(s []byte) uint64 {
	h := uint64(1469598103934665603)
	for _, b := range s {
		h ^= uint64(b)
		h *= 1099511628211
	}
	return h
}

func pairHash(nh, vh uint64) uint64 { return (nh ^ vh*0x9e3779b97f4a7c15) * 1099511628211 }

type entry struct {
	name, value              []byte
	nh, ph, id, nnext, pnext uint64
}

type table struct {
	e        [256]entry
	inserted uint64
	count    int
	size     int
	cap      int
	nb, pb   [256]uint64
}

func (t *table) get(d int) *entry { return &t.e[(t.inserted-uint64(d))&255] }

func (t *table) evict(target int) {
	for t.size > target && t.count > 0 {
		o := &t.e[(t.inserted-uint64(t.count)+1)&255]
		t.size -= len(o.name) + len(o.value) + 32
		o.name, o.value = nil, nil
		t.count--
	}
}

func (t *table) insert(n, v []byte, nh, vh uint64) {
	sz := len(n) + len(v) + 32
	if sz > t.cap {
		t.evict(0)
		return
	}
	t.evict(t.cap - sz)
	t.inserted++
	id := t.inserted
	ph := pairHash(nh, vh)
	t.e[id&255] = entry{append([]byte(nil), n...), append([]byte(nil), v...), nh, ph, id, t.nb[nh&255], t.pb[ph&255]}
	t.nb[nh&255] = id
	t.pb[ph&255] = id
	t.count++
	t.size += sz
}

func (t *table) live(id uint64) *entry {
	if id == 0 || id+uint64(t.count) <= t.inserted {
		return nil
	}
	e := &t.e[id&255]
	if e.id == id {
		return e
	}
	return nil
}

var snh, svh [61]uint64
var sfirst [256]int

func staticInit() {
	for i := range sfirst {
		sfirst[i] = -1
	}
	for i := 0; i < 61; i++ {
		snh[i] = fnv([]byte(sn[i]))
		svh[i] = fnv([]byte(sval(i)))
	}
	for i := 0; i < 61; i++ {
		if i > 0 && snh[i] == snh[i-1] {
			continue
		}
		b := snh[i] & 255
		for sfirst[b] >= 0 {
			b = (b + 1) & 255
		}
		sfirst[b] = i
	}
}

func lookup(t *table, n, v []byte, nh, vh uint64) (int, int) {
	nx := 0
	for b := nh & 255; sfirst[b] >= 0; b = (b + 1) & 255 {
		i := sfirst[b]
		if snh[i] != nh || sn[i] != string(n) {
			continue
		}
		nx = i + 1
		for j := i; j < 61 && snh[j] == nh; j++ {
			if svh[j] == vh && sval(j) == string(v) {
				return j + 1, nx
			}
		}
		break
	}
	ph := pairHash(nh, vh)
	for e := t.live(t.pb[ph&255]); e != nil; e = t.live(e.pnext) {
		if e.ph == ph && bytes.Equal(e.name, n) && bytes.Equal(e.value, v) {
			return 62 + int(t.inserted-e.id), nx
		}
	}
	if nx == 0 {
		for e := t.live(t.nb[nh&255]); e != nil; e = t.live(e.nnext) {
			if e.nh == nh && bytes.Equal(e.name, n) {
				return 0, 62 + int(t.inserted-e.id)
			}
		}
	}
	return 0, nx
}

func pushInt(b []byte, flags byte, n uint, v uint64) []byte {
	mx := uint64(1)<<n - 1
	if v < mx {
		return append(b, flags|byte(v))
	}
	b = append(b, flags|byte(mx))
	v -= mx
	for v >= 128 {
		b = append(b, byte(v&127)|128)
		v >>= 7
	}
	return append(b, byte(v))
}

func pushStr(b []byte, s []byte) []byte {
	if h := huffLen(s); h < len(s) {
		return huffEnc(pushInt(b, 128, 7, uint64(h)), s)
	}
	return append(pushInt(b, 0, 7, uint64(len(s))), s...)
}

type field struct {
	n, v  []byte
	never bool
}

func encode(t *table, b []byte, fs []field) []byte {
	for _, f := range fs {
		nh, vh := fnv(f.n), fnv(f.v)
		ex, nx := lookup(t, f.n, f.v, nh, vh)
		switch {
		case f.never:
			b = pushInt(b, 16, 4, uint64(nx))
			if nx == 0 {
				b = pushStr(b, f.n)
			}
			b = pushStr(b, f.v)
		case ex > 0:
			b = pushInt(b, 128, 7, uint64(ex))
		case len(f.n)+len(f.v)+32 > t.cap:
			b = pushInt(b, 0, 4, uint64(nx))
			if nx == 0 {
				b = pushStr(b, f.n)
			}
			b = pushStr(b, f.v)
		default:
			b = pushInt(b, 64, 6, uint64(nx))
			if nx == 0 {
				b = pushStr(b, f.n)
			}
			b = pushStr(b, f.v)
			t.insert(f.n, f.v, nh, vh)
		}
	}
	return b
}

func readInt(s []byte, p *int, n uint) (uint64, bool) {
	mx := uint64(1)<<n - 1
	v := uint64(s[*p]) & mx
	*p++
	if v < mx {
		return v, true
	}
	sh := uint(0)
	for k := 0; k < 5; k++ {
		if *p >= len(s) {
			return 0, false
		}
		c := s[*p]
		*p++
		v += uint64(c&127) << sh
		if v > 0x7fffffff {
			return 0, false
		}
		if c < 128 {
			return v, true
		}
		sh += 7
	}
	return 0, false
}

func readStr(s []byte, p *int) ([]byte, bool) {
	if *p >= len(s) {
		return nil, false
	}
	huff := s[*p] >= 128
	n64, ok := readInt(s, p, 7)
	if !ok || n64 > uint64(len(s)-*p) {
		return nil, false
	}
	n := int(n64)
	raw := s[*p : *p+n]
	*p += n
	if !huff {
		return append([]byte(nil), raw...), true
	}
	return huffDec(make([]byte, 0, n*2), raw)
}

func decode(t *table, s []byte, fields, nbytes *int) bool {
	p := 0
	for p < len(s) {
		c := s[p]
		if c >= 128 {
			ix64, ok := readInt(s, &p, 7)
			if !ok || ix64 == 0 {
				return false
			}
			ix := int(ix64)
			var nl, vl int
			if ix <= 61 {
				nl, vl = len(sn[ix-1]), len(sval(ix-1))
			} else {
				if ix-62 >= t.count {
					return false
				}
				e := t.get(ix - 62)
				nl, vl = len(e.name), len(e.value)
			}
			*fields++
			*nbytes += nl + vl
		} else if c >= 32 && c < 64 {
			v, ok := readInt(s, &p, 5)
			if !ok || v > 4096 {
				return false
			}
			t.cap = int(v)
			t.evict(int(v))
		} else {
			n := uint(4)
			if c >= 64 {
				n = 6
			}
			ix64, ok := readInt(s, &p, n)
			if !ok {
				return false
			}
			ix := int(ix64)
			var name []byte
			if ix == 0 {
				if name, ok = readStr(s, &p); !ok {
					return false
				}
			} else if ix <= 61 {
				name = []byte(sn[ix-1])
			} else {
				if ix-62 >= t.count {
					return false
				}
				name = t.get(ix - 62).name
			}
			value, ok := readStr(s, &p)
			if !ok {
				return false
			}
			*fields++
			*nbytes += len(name) + len(value)
			if c >= 64 {
				t.insert(name, value, 0, 0)
			}
		}
	}
	return true
}

func hex8(b []byte, v uint32) []byte {
	const d = "0123456789abcdef"
	for i := 7; i >= 0; i-- {
		b = append(b, d[(v>>(uint(i)*4))&15])
	}
	return b
}

func runHpack(out string) {
	huffBuild()
	staticInit()
	enc, dec := &table{cap: 4096}, &table{cap: 4096}
	var blocks, blk []byte
	encb, fields, nbytes := 0, 0, 0
	t0 := time.Now()
	for i := uint32(0); i < 50000; i++ {
		post := i&3 == 0
		path := []byte("/v1/users/" + strconv.Itoa(int(i%1000)) + "/orders?page=" + strconv.Itoa(int(i%7)))
		auth := hex8(hex8([]byte("Bearer "), (i/100)*2654435761), (i/100)*40503)
		rid := hex8(hex8(nil, i*2246822519), i*3266489917)
		cookie := append(hex8([]byte("session="), (i/1000)*668265263), "; theme=dark"...)
		method := []byte("GET")
		if post {
			method = []byte("POST")
		}
		fs := []field{{[]byte(":method"), method, false}, {[]byte(":scheme"), []byte("https"), false},
			{[]byte(":authority"), []byte("api.example.com"), false}, {[]byte(":path"), path, false},
			{[]byte("user-agent"), []byte("example-client/2.4.1 (linux; x86_64)"), false},
			{[]byte("accept"), []byte("application/json"), false}, {[]byte("accept-encoding"), []byte("gzip, deflate, br"), false},
			{[]byte("accept-language"), []byte("en-US,en;q=0.9"), false}, {[]byte("authorization"), auth, true},
			{[]byte("x-request-id"), rid, false}, {[]byte("cookie"), cookie, false}}
		if post {
			fs = append(fs, field{[]byte("content-type"), []byte("application/json"), false},
				field{[]byte("content-length"), []byte(strconv.Itoa(int(100 + i%900))), false})
		}
		blk = encode(enc, blk[:0], fs)
		encb += len(blk)
		if out != "" {
			blocks = append(blocks, blk...)
		}
		if !decode(dec, blk, &fields, &nbytes) {
			die("hpack decode failed")
		}
	}
	dt := time.Since(t0).Nanoseconds()
	if out != "" {
		if os.WriteFile(out, blocks, 0o644) != nil {
			die("write")
		}
		return
	}
	fmt.Printf("hpack 50000 %d %d %d ns=%d\n", encb, fields, nbytes, dt)
}

// ---------------- HTTP/2 frames ----------------
func frameHdr(b []byte, ln uint32, ty, fl byte, sid uint32) []byte {
	b = append(b, byte(ln>>16), byte(ln>>8), byte(ln), ty, fl)
	return binary.BigEndian.AppendUint32(b, sid&0x7fffffff)
}

func windowUpdate(b []byte, sid, inc uint32) []byte {
	return binary.BigEndian.AppendUint32(frameHdr(b, 4, 8, 0, sid), inc&0x7fffffff)
}

func runH2(input, out string) {
	s, err := os.ReadFile(input)
	if err != nil {
		die("read input")
	}
	var recv, pend, send [256]int64
	for i := range recv {
		recv[i], send[i] = 65535, 65535
	}
	crecv, cpend, csend := int64(65535), int64(0), int64(65535)
	frames, emitted, data := 0, 0, 0
	o := make([]byte, 0, 1024)
	resp := []byte{136, 15, 13, 1, '0'}
	t0 := time.Now()
	for p := 0; p < len(s); {
		if len(s)-p < 9 {
			die("truncated")
		}
		ln := int(s[p])<<16 | int(s[p+1])<<8 | int(s[p+2])
		ty, fl, sid := s[p+3], s[p+4], binary.BigEndian.Uint32(s[p+5:])&0x7fffffff
		if ln > 16384 {
			die("frame too large")
		}
		if len(s)-p-9 < ln {
			die("truncated")
		}
		pl := s[p+9 : p+9+ln]
		switch ty {
		case 0:
			if sid == 0 {
				die("DATA on stream 0")
			}
			dl := ln
			if fl&8 != 0 {
				if ln == 0 || int(pl[0]) >= ln {
					die("bad padding")
				}
				dl = ln - 1 - int(pl[0])
			}
			k := sid >> 1
			crecv -= int64(ln)
			recv[k] -= int64(ln)
			if crecv < 0 || recv[k] < 0 {
				die("flow control")
			}
			cpend += int64(ln)
			pend[k] += int64(ln)
			if cpend >= 32768 {
				o = windowUpdate(o, 0, uint32(cpend))
				crecv += cpend
				cpend = 0
				emitted++
			}
			if pend[k] >= 32768 {
				o = windowUpdate(o, sid, uint32(pend[k]))
				recv[k] += pend[k]
				pend[k] = 0
				emitted++
			}
			data += dl
		case 1:
			if sid == 0 {
				die("HEADERS on stream 0")
			}
			hdr := 0
			if fl&8 != 0 {
				hdr++
			}
			if fl&32 != 0 {
				hdr += 5
			}
			if ln < hdr {
				die("short HEADERS")
			}
			pad := 0
			if fl&8 != 0 {
				pad = int(pl[0])
			}
			if hdr+pad > ln {
				die("bad padding")
			}
			o = append(frameHdr(o, 5, 1, 4, sid), resp...)
			emitted++
		case 2:
			if sid == 0 || ln != 5 || binary.BigEndian.Uint32(pl)&0x7fffffff == sid {
				die("bad PRIORITY")
			}
		case 3:
			if sid == 0 || ln != 4 {
				die("bad RST_STREAM")
			}
		case 4:
			if sid != 0 {
				die("SETTINGS on a stream")
			}
			if fl&1 != 0 {
				if ln != 0 {
					die("SETTINGS ACK with payload")
				}
				break
			}
			if ln%6 != 0 {
				die("SETTINGS length")
			}
			for q := 0; q < ln; q += 6 {
				id := uint16(pl[q])<<8 | uint16(pl[q+1])
				v := binary.BigEndian.Uint32(pl[q+2:])
				if (id == 2 && v > 1) || (id == 4 && v > 0x7fffffff) || (id == 5 && (v < 16384 || v > 16777215)) {
					die("bad setting")
				}
			}
			o = frameHdr(o, 0, 4, 1, 0)
			emitted++
		case 6:
			if sid != 0 || ln != 8 {
				die("bad PING")
			}
			if fl&1 == 0 {
				o = append(frameHdr(o, 8, 6, 1, 0), pl...)
				emitted++
			}
		case 7:
			if sid != 0 || ln < 8 {
				die("bad GOAWAY")
			}
		case 8:
			if ln != 4 {
				die("bad WINDOW_UPDATE")
			}
			inc := int64(binary.BigEndian.Uint32(pl) & 0x7fffffff)
			if inc == 0 {
				die("zero increment")
			}
			if sid == 0 {
				csend += inc
				if csend > 0x7fffffff {
					die("overflow")
				}
			} else {
				k := sid >> 1
				send[k] += inc
				if send[k] > 0x7fffffff {
					die("overflow")
				}
			}
		case 9:
			if sid == 0 {
				die("CONTINUATION on stream 0")
			}
		}
		frames++
		p += 9 + ln
	}
	dt := time.Since(t0).Nanoseconds()
	if out != "" {
		if os.WriteFile(out, o, 0o644) != nil {
			die("write")
		}
		return
	}
	fmt.Printf("h2 %d %d %d %d ns=%d\n", frames, emitted, len(o), data, dt)
}

// ---------------- WebSocket ----------------
func maskCopy(dst, src []byte, key [4]byte) {
	k32 := uint64(binary.LittleEndian.Uint32(key[:]))
	k64 := k32<<32 | k32
	n, i := len(src), 0
	for ; i+8 <= n; i += 8 {
		binary.LittleEndian.PutUint64(dst[i:], binary.LittleEndian.Uint64(src[i:])^k64)
	}
	for ; i < n; i++ {
		dst[i] = src[i] ^ key[i&3]
	}
}

func runWs(input, out string) {
	in, err := os.ReadFile(input)
	if err != nil || len(in) != 67108864 {
		die("ws.bin must be 64 MiB")
	}
	const F, FL = 1048576, 1048576 + 14
	wire := make([]byte, 64*FL)
	plain := make([]byte, len(in))
	t0 := time.Now()
	for k := 0; k < 64; k++ {
		w := wire[k*FL : (k+1)*FL]
		var key [4]byte
		binary.LittleEndian.PutUint32(key[:], uint32(k)*2654435761+12345)
		w[0], w[1] = 0x82, 0xff
		binary.BigEndian.PutUint64(w[2:], F)
		copy(w[10:14], key[:])
		maskCopy(w[14:], in[k*F:(k+1)*F], key)
	}
	off := 0
	for k := 0; k < 64; k++ {
		w := wire[k*FL : (k+1)*FL]
		b0, b1 := w[0], w[1]
		if b0&0x70 != 0 || b0&0x0f != 2 || b0&0x80 == 0 || b1&0x80 == 0 {
			die("bad frame header")
		}
		l7, ln, hl := int(b1&127), 0, 0
		switch {
		case l7 < 126:
			ln, hl = l7, 2
		case l7 == 126:
			ln, hl = int(w[2])<<8|int(w[3]), 4
			if ln < 126 {
				die("non-minimal")
			}
		default:
			v := binary.BigEndian.Uint64(w[2:])
			if v>>63 != 0 || v < 65536 || v > F {
				die("bad 64-bit length")
			}
			ln, hl = int(v), 10
		}
		var key [4]byte
		copy(key[:], w[hl:hl+4])
		maskCopy(plain[off:off+ln], w[hl+4:hl+4+ln], key)
		off += ln
	}
	ok := 0
	if off == len(in) && bytes.Equal(plain, in) {
		ok = 1
	}
	dt := time.Since(t0).Nanoseconds()
	if out != "" {
		if os.WriteFile(out, wire, 0o644) != nil {
			die("write")
		}
		return
	}
	fmt.Printf("ws 64 %d %d %d ns=%d\n", len(wire), off, ok, dt)
}

func main() {
	if len(os.Args) < 3 {
		die("usage: baseline hpack|h2frames|ws FILE|- [OUT]")
	}
	out := ""
	if len(os.Args) > 3 {
		out = os.Args[3]
	}
	switch os.Args[1] {
	case "hpack":
		runHpack(out)
	case "h2frames":
		runH2(os.Args[2], out)
	case "ws":
		runWs(os.Args[2], out)
	default:
		die("unknown workload")
	}
}
