// Independent Go references using only the standard library.
package main

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"io"
	"mime"
	"mime/multipart"
	"net/netip"
	"net/url"
	"os"
	"path"
	"slices"
	"sort"
	"strconv"
	"strings"
)

func check[T any](v T, err error) T {
	if err != nil {
		panic(err)
	}
	return v
}
func word(b []byte, v uint32) []byte { return binary.LittleEndian.AppendUint32(b, v) }
func words(b []byte, v []uint32) []byte {
	for _, x := range v {
		b = word(b, x)
	}
	return b
}
func frame(b []byte, v string) []byte { return append(word(b, uint32(len(v))), v...) }
func lane(b []byte) uint32            { return binary.LittleEndian.Uint32(b) }
func filled(n int, v uint32) []uint32 {
	x := make([]uint32, n)
	for i := range x {
		x[i] = v
	}
	return x
}

const nilID = ^uint32(0)

type edge struct{ u, v, w uint32 }
type arc struct{ v, w uint32 }
type csr struct {
	off  []uint32
	arcs []arc
}

func build(n int, es []edge, dag bool) csr {
	off := make([]uint32, n+1)
	for _, e := range es {
		if !dag || e.u < e.v {
			off[e.u+1]++
		}
	}
	for i := 1; i <= n; i++ {
		off[i] += off[i-1]
	}
	to := make([]arc, off[n])
	next := slices.Clone(off)
	for _, e := range es {
		if !dag || e.u < e.v {
			to[next[e.u]] = arc{e.v, e.w}
			next[e.u]++
		}
	}
	return csr{off, to}
}
func (g csr) row(u uint32) []arc { return g.arcs[g.off[u]:g.off[u+1]] }

// Pack distance and vertex to keep deterministic tie ordering in one native heap word.
type heap []uint64

func (h *heap) push(x uint64) {
	a := append(*h, x)
	i := len(a) - 1
	for i > 0 {
		p := (i - 1) / 2
		if a[p] <= x {
			break
		}
		a[i] = a[p]
		i = p
	}
	a[i] = x
	*h = a
}
func (h *heap) pop() uint64 {
	a := *h
	out, x := a[0], a[len(a)-1]
	a = a[:len(a)-1]
	if len(a) > 0 {
		i := 0
		for 2*i+1 < len(a) {
			j := 2*i + 1
			if j+1 < len(a) && a[j+1] < a[j] {
				j++
			}
			if x <= a[j] {
				break
			}
			a[i] = a[j]
			i = j
		}
		a[i] = x
	}
	*h = a
	return out
}
func paths(n int, g csr, weighted bool) []byte {
	d, p := filled(n, nilID), filled(n, nilID)
	d[0] = 0
	if weighted {
		h := heap{0}
		for len(h) > 0 {
			x := h.pop()
			u, dist := uint32(x), uint32(x>>32)
			if d[u] != dist {
				continue
			}
			for _, a := range g.row(u) {
				if next := dist + a.w; next < d[a.v] {
					d[a.v], p[a.v] = next, u
					h.push(uint64(next)<<32 | uint64(a.v))
				}
			}
		}
	} else {
		q := make([]uint32, 1, n)
		for i := 0; i < len(q); i++ {
			u := q[i]
			for _, a := range g.row(u) {
				if d[a.v] == nilID {
					d[a.v], p[a.v] = d[u]+1, u
					q = append(q, a.v)
				}
			}
		}
	}
	return words(words(make([]byte, 0, 8*n), d), p)
}
func tarjan(n int, g csr) []byte {
	num, low, id := filled(n, nilID), make([]uint32, n), filled(n, nilID)
	active, stack := make([]uint32, 0, n), make([]struct{ u, i uint32 }, 0, n)
	var time uint32
	enter := func(u uint32) {
		num[u], low[u] = time, time
		time++
		active = append(active, u)
		stack = append(stack, struct{ u, i uint32 }{u, g.off[u]})
	}
	for start := uint32(0); start < uint32(n); start++ {
		if num[start] != nilID {
			continue
		}
		enter(start)
		for len(stack) > 0 {
			f := &stack[len(stack)-1]
			u := f.u
			if f.i < g.off[u+1] {
				v := g.arcs[f.i].v
				f.i++
				if num[v] == nilID {
					enter(v)
				} else if id[v] == nilID {
					low[u] = min(low[u], num[v])
				}
				continue
			}
			stack = stack[:len(stack)-1]
			if len(stack) > 0 {
				p := stack[len(stack)-1].u
				low[p] = min(low[p], low[u])
			}
			if low[u] == num[u] {
				k := len(active) - 1
				lo := active[k]
				for active[k] != u {
					k--
					lo = min(lo, active[k])
				}
				for _, v := range active[k:] {
					id[v] = lo
				}
				active = active[:k]
			}
		}
	}
	return words(make([]byte, 0, 4*n), id)
}
func topo(n int, g csr) []byte {
	in := make([]uint32, n)
	for _, a := range g.arcs {
		in[a.v]++
	}
	ready := heap{}
	for u, d := range in {
		if d == 0 {
			ready = append(ready, uint64(u))
		}
	}
	b := make([]byte, 0, 4*n)
	for len(ready) > 0 {
		u := uint32(ready.pop())
		b = word(b, u)
		for _, a := range g.row(u) {
			in[a.v]--
			if in[a.v] == 0 {
				ready.push(uint64(a.v))
			}
		}
	}
	if len(b) != 4*n {
		panic("cycle in DAG fixture")
	}
	return b
}
func mst(n int, es []edge) []byte {
	slices.SortFunc(es, func(a, b edge) int { return int(a.w) - int(b.w) })
	p, size := make([]uint32, n), filled(n, 1)
	for i := range p {
		p[i] = uint32(i)
	}
	find := func(v uint32) uint32 {
		for p[v] != v {
			p[v] = p[p[v]]
			v = p[v]
		}
		return v
	}
	var total uint32
	count := uint32(n)
	for _, e := range es {
		a, b := find(e.u), find(e.v)
		if a != b {
			if size[a] < size[b] {
				a, b = b, a
			}
			p[b] = a
			size[a] += size[b]
			total += e.w
			count--
			if count == 1 {
				break
			}
		}
	}
	return word(word(nil, total), count)
}
func flow(n int, es []edge) []byte {
	rows := make([][]int, n)
	a := make([]arc, 0, 2*len(es))
	for _, e := range es {
		j := len(a)
		rows[e.u] = append(rows[e.u], j)
		rows[e.v] = append(rows[e.v], j+1)
		a = append(a, arc{e.v, e.w}, arc{e.u, 0})
	}
	lev, cur, q := make([]int, n), make([]int, n), make([]uint32, 1, n)
	sink := uint32(n - 1)
	var send func(uint32, uint32) uint32
	send = func(u, cap uint32) uint32 {
		if u == sink {
			return cap
		}
		for cur[u] < len(rows[u]) {
			j := rows[u][cur[u]]
			e := a[j]
			if e.w != 0 && lev[e.v] == lev[u]+1 {
				if f := send(e.v, min(cap, e.w)); f > 0 {
					a[j].w -= f
					a[j^1].w += f
					return f
				}
			}
			cur[u]++
		}
		return 0
	}
	var total uint32
	for {
		for i := range lev {
			lev[i] = -1
		}
		lev[0] = 0
		q = q[:1]
		clear(cur)
		for i := 0; i < len(q); i++ {
			u := q[i]
			for _, j := range rows[u] {
				e := a[j]
				if e.w != 0 && lev[e.v] < 0 {
					lev[e.v] = lev[u] + 1
					q = append(q, e.v)
				}
			}
		}
		if lev[sink] < 0 {
			return word(nil, total)
		}
		for {
			f := send(0, nilID)
			if f == 0 {
				break
			}
			total += f
		}
	}
}
func graph(work string, s []byte) []byte {
	n := int(lane(s))
	es := make([]edge, (len(s)-4)/12)
	for i := range es {
		off := 4 + 12*i
		es[i] = edge{lane(s[off:]), lane(s[off+4:]), lane(s[off+8:])}
	}
	switch work {
	case "flow":
		return flow(n, es)
	case "mst":
		return mst(n, es)
	case "topo":
		return topo(n, build(n, es, true))
	case "scc":
		return tarjan(n, build(n, es, false))
	default:
		return paths(n, build(n, es, false), work == "dijkstra")
	}
}

func uriWork(raw []byte) []byte {
	out := make([]byte, 0, 2*len(raw))
	for line := range strings.SplitSeq(strings.TrimSuffix(string(raw), "\n"), "\n") {
		base, ref, _ := strings.Cut(line, "\t")
		u := check(url.Parse(base))
		q := check(url.ParseQuery(u.RawQuery)).Encode()
		u.Host = strings.TrimSuffix(strings.ToLower(u.Host), ":443")
		u.Scheme = strings.ToLower(u.Scheme)
		u.Path = path.Clean(u.Path)
		u.RawPath = ""
		u.RawQuery = strings.ReplaceAll(u.RawQuery, "%2f", "%2F")
		out = append(out, u.String()...)
		out = append(out, '\t')
		out = append(out, u.ResolveReference(check(url.Parse(ref))).String()...)
		out = append(out, '\t')
		out = append(out, q...)
		out = append(out, '\n')
	}
	return out
}
func address(out []byte, ip netip.Addr) []byte {
	out = word(out, uint32(ip.BitLen()))
	if ip.Is4() {
		v := ip.As4()
		return word(word(word(word(out, binary.BigEndian.Uint32(v[:])), 0), 0), 0)
	}
	v := ip.As16()
	for i := 0; i < 16; i += 4 {
		out = word(out, binary.BigEndian.Uint32(v[i:]))
	}
	return out
}
func network(out []byte, p netip.Prefix) []byte {
	return word(address(out, p.Addr()), uint32(p.Bits()))
}
func collapse(nets []netip.Prefix) []netip.Prefix {
	sort.Slice(nets, func(i, j int) bool {
		a, b := nets[i], nets[j]
		if c := a.Addr().Compare(b.Addr()); c != 0 {
			return c < 0
		}
		return a.Bits() < b.Bits()
	})
	out := make([]netip.Prefix, 0, len(nets))
	for _, p := range nets {
		for len(out) > 0 {
			prev := out[len(out)-1]
			if prev.Contains(p.Addr()) {
				p = netip.Prefix{}
				break
			}
			k := p.Bits()
			if k == 0 || prev.Bits() != k || prev.Addr().BitLen() != p.Addr().BitLen() {
				break
			}
			parent := netip.PrefixFrom(p.Addr(), k-1).Masked()
			if !parent.Contains(prev.Addr()) {
				break
			}
			out = out[:len(out)-1]
			p = parent
		}
		if p.IsValid() {
			out = append(out, p)
		}
	}
	return out
}
func cidrWork(raw []byte) []byte {
	prefixes, queries, _ := strings.Cut(string(raw), "\n\n")
	table := map[netip.Prefix]uint32{}
	nets := []netip.Prefix{}
	var lengths [2][]int
	family := func(ip netip.Addr) int {
		if ip.Is4() {
			return 0
		}
		return 1
	}
	for i, line := range strings.Split(prefixes, "\n") {
		p := check(netip.ParsePrefix(line)).Masked()
		table[p] = uint32(i + 1)
		nets = append(nets, p)
		f := family(p.Addr())
		if !slices.Contains(lengths[f], p.Bits()) {
			lengths[f] = append(lengths[f], p.Bits())
		}
	}
	for _, ls := range lengths {
		sort.Sort(sort.Reverse(sort.IntSlice(ls)))
	}
	probes := []netip.Prefix{netip.MustParsePrefix("10.32.0.0/16"), netip.MustParsePrefix("2001:db8::/40")}
	compact := collapse(nets)
	out := word(make([]byte, 0, 10400200), uint32(len(compact)))
	for _, p := range compact {
		out = network(out, p)
	}
	for line := range strings.SplitSeq(strings.TrimSuffix(queries, "\n"), "\n") {
		text, _, _ := strings.Cut(line, "/")
		ip := check(netip.ParseAddr(text))
		p := check(netip.ParsePrefix(line)).Masked()
		f := family(ip)
		var route uint32
		for _, k := range lengths[f] {
			route = table[netip.PrefixFrom(ip, k).Masked()]
			if route != 0 {
				break
			}
		}
		out = word(network(address(out, ip), p), route)
		if p.Overlaps(probes[f]) {
			out = word(out, 1)
		} else {
			out = word(out, 0)
		}
	}
	return out
}
func mimeWork(raw []byte) []byte {
	out := make([]byte, 0, len(raw))
	dec := new(mime.WordDecoder)
	for len(raw) > 0 {
		n := int(lane(raw))
		r := multipart.NewReader(bytes.NewReader(raw[4:4+n]), "mix-boundary")
		raw = raw[4+n:]
		at := len(out)
		out = word(out, 0)
		var count uint32
		for {
			p, err := r.NextRawPart()
			if err == io.EOF {
				break
			}
			check(p, err)
			count++
			ct, params, err := mime.ParseMediaType(p.Header.Get("Content-Type"))
			check(ct, err)
			disp, dp, err := mime.ParseMediaType(p.Header.Get("Content-Disposition"))
			check(disp, err)
			for _, s := range []string{dp["name"], dp["filename"], ct, params["charset"], check(dec.DecodeHeader(p.Header.Get("Subject"))), string(check(io.ReadAll(p)))} {
				out = frame(out, s)
			}
		}
		binary.LittleEndian.PutUint32(out[at:], count)
	}
	return out
}
func cronField(s string, n int) []int {
	out := []int{}
	if s[0] == '*' {
		step := 1
		if len(s) > 1 {
			step = check(strconv.Atoi(s[2:]))
		}
		for i := 0; i < n; i += step {
			out = append(out, i)
		}
	} else {
		for x := range strings.SplitSeq(s, ",") {
			out = append(out, check(strconv.Atoi(x)))
		}
		slices.Sort(out)
	}
	return out
}
func cronWork(raw []byte) []byte {
	out := make([]byte, 0, 2000000)
	for line := range strings.SplitSeq(strings.TrimSuffix(string(raw), "\n"), "\n") {
		f := strings.Fields(line)
		if f[2] != "*" || f[3] != "*" {
			panic("outside benchmark cron grammar")
		}
		mins, hours, days := cronField(f[0], 60), cronField(f[1], 24), cronField(f[4], 7)
		times := []int{}
		for _, h := range hours {
			for _, m := range mins {
				times = append(times, 60*h+m)
			}
		}
		const start = 1704067200 / 60
		day, k, left := start/1440, sort.SearchInts(times, start%1440+1), 1000
		for left > 0 {
			if slices.Contains(days, (day+4)%7) {
				next := min(len(times), k+left)
				for _, m := range times[k:next] {
					out = word(out, uint32((day*1440+m)*60))
				}
				left -= next - k
			}
			day++
			k = 0
		}
	}
	return out
}
func main() {
	work := os.Args[1]
	raw := check(os.ReadFile(os.Args[2]))
	var out []byte
	switch work {
	case "uri":
		out = uriWork(raw)
	case "cidr":
		out = cidrWork(raw)
	case "mime":
		out = mimeWork(raw)
	case "cron":
		out = cronWork(raw)
	default:
		out = graph(work, raw)
	}
	if len(os.Args) > 3 {
		if err := os.WriteFile(os.Args[3], out, 0600); err != nil {
			panic(err)
		}
	}
	fmt.Println(len(out), out[len(out)/2])
}
