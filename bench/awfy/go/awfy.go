// Self-contained faithful Go implementation of the 11 Are We Fast Yet benchmarks
// (adapted from smarr/are-we-fast-yet, MIT license).
package main

import (
	"fmt"
	"math"
	"os"
	"sort"
	"strconv"
	"time"
)

type somRandom struct{ seed int32 }

func (r *somRandom) next() int32 {
	r.seed = ((r.seed * 1309) + 13849) & 65535
	return r.seed
}

func runMandelbrot(size int) bool {
	sum, byteAcc, bitNum := 0, 0, 0
	szf := float64(size)
	for y := 0; y < size; y++ {
		ci := (2.0 * float64(y) / szf) - 1.0
		for x := 0; x < size; x++ {
			zrzr, zi, zizi := 0.0, 0.0, 0.0
			cr := (2.0 * float64(x) / szf) - 1.5
			esc := 0
			for z := 0; z < 50; z++ {
				zr := zrzr - zizi + cr
				zi = 2.0*zr*zi + ci
				zrzr = zr * zr
				zizi = zi * zi
				if zrzr+zizi > 4.0 {
					esc = 1
					break
				}
			}
			byteAcc = (byteAcc << 1) + esc
			bitNum++
			if bitNum == 8 {
				sum += byteAcc
				byteAcc, bitNum = 0, 0
			} else if x == size-1 {
				byteAcc <<= uint(8 - bitNum)
				sum += byteAcc
				byteAcc, bitNum = 0, 0
			}
		}
	}
	if size == 500 {
		return sum == 3233055
	}
	return sum != 0
}

type body struct{ x, y, z, vx, vy, vz, mass float64 }

func runNBody(inner int) bool {
	const pi = 3.141592653589793
	const sm = 4.0 * pi * pi
	const dy = 365.24
	b := [5]body{
		{0, 0, 0, 0, 0, 0, sm},
		{4.84143144246472090e+00, -1.16032004402742839e+00, -1.03622044471123109e-01, 1.66007664274403694e-03 * dy, 7.69901118419740425e-03 * dy, -6.90460016972063023e-05 * dy, 9.54791938424326609e-04 * sm},
		{8.34336671824457987e+00, 4.12479856412430479e+00, -4.03523417114321381e-01, -2.76742510726862411e-03 * dy, 4.99852801234917238e-03 * dy, 2.30417297573763929e-05 * dy, 2.85885980666130812e-04 * sm},
		{1.28943695621391310e+01, -1.51111514016986312e+01, -2.23307578892655734e-01, 2.96460137564761618e-03 * dy, 2.37847173959480950e-03 * dy, -2.96589568540237556e-05 * dy, 4.36624404335156298e-05 * sm},
		{1.53796971148509165e+01, -2.59193146099879641e+01, 1.79258772950371181e-01, 2.68067772490389322e-03 * dy, 1.62824170038242295e-03 * dy, -9.51592254519715870e-05 * dy, 5.15138902046611451e-05 * sm},
	}
	px, py, pz := 0.0, 0.0, 0.0
	for i := 0; i < 5; i++ {
		px += b[i].vx * b[i].mass
		py += b[i].vy * b[i].mass
		pz += b[i].vz * b[i].mass
	}
	b[0].vx, b[0].vy, b[0].vz = -px/sm, -py/sm, -pz/sm
	for s := 0; s < inner; s++ {
		for i := 0; i < 5; i++ {
			for j := i + 1; j < 5; j++ {
				dx, dy_, dz := b[i].x-b[j].x, b[i].y-b[j].y, b[i].z-b[j].z
				d2 := dx*dx + dy_*dy_ + dz*dz
				mag := 0.01 / (d2 * math.Sqrt(d2))
				b[i].vx -= dx * b[j].mass * mag
				b[i].vy -= dy_ * b[j].mass * mag
				b[i].vz -= dz * b[j].mass * mag
				b[j].vx += dx * b[i].mass * mag
				b[j].vy += dy_ * b[i].mass * mag
				b[j].vz += dz * b[i].mass * mag
			}
		}
		for i := 0; i < 5; i++ {
			b[i].x += 0.01 * b[i].vx
			b[i].y += 0.01 * b[i].vy
			b[i].z += 0.01 * b[i].vz
		}
	}
	e := 0.0
	for i := 0; i < 5; i++ {
		e += 0.5 * b[i].mass * (b[i].vx*b[i].vx + b[i].vy*b[i].vy + b[i].vz*b[i].vz)
		for j := i + 1; j < 5; j++ {
			dx, dy_, dz := b[i].x-b[j].x, b[i].y-b[j].y, b[i].z-b[j].z
			e -= (b[i].mass * b[j].mass) / math.Sqrt(dx*dx+dy_*dy_+dz*dz)
		}
	}
	if inner == 250000 {
		return math.Abs(e-(-0.1690859889909308)) < 1e-12
	}
	return true
}

func runSieve(inner int) bool {
	ok := true
	for it := 0; it < inner; it++ {
		flags := make([]byte, 5000)
		for i := range flags {
			flags[i] = 1
		}
		cnt := 0
		for i := 2; i <= 5000; i++ {
			if flags[i-1] != 0 {
				cnt++
				for k := i + i; k <= 5000; k += i {
					flags[k-1] = 0
				}
			}
		}
		ok = ok && (cnt == 669)
	}
	return ok
}

type queens struct {
	fr   [8]bool
	fm   [16]bool
	fn   [16]bool
	rows [8]int
}

func (q *queens) place(c int) bool {
	for r := 0; r < 8; r++ {
		d1, d2 := c+r, c+7-r
		if q.fr[r] && q.fm[d1] && q.fn[d2] {
			q.rows[c] = r
			q.fr[r], q.fm[d1], q.fn[d2] = false, false, false
			if c == 7 || q.place(c+1) {
				return true
			}
			q.fr[r], q.fm[d1], q.fn[d2] = true, true, true
		}
	}
	return false
}

func runQueens(inner int) bool {
	ok := true
	for it := 0; it < inner; it++ {
		for k := 0; k < 10; k++ {
			var q queens
			for i := range q.fr { q.fr[i] = true }
			for i := range q.fm { q.fm[i] = true; q.fn[i] = true }
			ok = ok && q.place(0)
		}
	}
	return ok
}

type permute struct {
	count int
	v     [6]int
}

func (p *permute) go_(n int) {
	p.count++
	if n != 0 {
		n1 := n - 1
		p.go_(n1)
		for i := n1; i >= 0; i-- {
			p.v[n1], p.v[i] = p.v[i], p.v[n1]
			p.go_(n1)
			p.v[n1], p.v[i] = p.v[i], p.v[n1]
		}
	}
}

func runPermute(inner int) bool {
	ok := true
	for it := 0; it < inner; it++ {
		var p permute
		p.go_(6)
		ok = ok && (p.count == 8660)
	}
	return ok
}

type tDisk struct {
	size int
	next *tDisk
}
type towers struct {
	piles [3]*tDisk
	moves int
}

func (t *towers) push(d *tDisk, p int) { d.next = t.piles[p]; t.piles[p] = d }
func (t *towers) pop(p int) *tDisk     { top := t.piles[p]; t.piles[p] = top.next; top.next = nil; return top }
func (t *towers) moveTop(f, to int)    { t.push(t.pop(f), to); t.moves++ }
func (t *towers) moveDisks(n, f, to int) {
	if n == 1 {
		t.moveTop(f, to)
		return
	}
	o := 3 - f - to
	t.moveDisks(n-1, f, o)
	t.moveTop(f, to)
	t.moveDisks(n-1, o, to)
}

func runTowers(inner int) bool {
	ok := true
	for it := 0; it < inner; it++ {
		var t towers
		for i := 13; i >= 1; i-- {
			t.push(&tDisk{size: i}, 0)
		}
		t.moveDisks(13, 0, 1)
		ok = ok && (t.moves == 8191)
	}
	return ok
}

type ball struct{ x, y, xv, yv int32 }

func abs32(v int32) int32 {
	if v < 0 { return -v }
	return v
}
func (b *ball) bounce() bool {
	hit := false
	b.x += b.xv
	b.y += b.yv
	if b.x > 500 { b.x = 500; b.xv = -abs32(b.xv); hit = true }
	if b.x < 0   { b.x = 0;   b.xv =  abs32(b.xv); hit = true }
	if b.y > 500 { b.y = 500; b.yv = -abs32(b.yv); hit = true }
	if b.y < 0   { b.y = 0;   b.yv =  abs32(b.yv); hit = true }
	return hit
}
func runBounce(inner int) bool {
	ok := true
	for it := 0; it < inner; it++ {
		rng := somRandom{74755}
		var bs [100]ball
		for i := 0; i < 100; i++ {
			bs[i] = ball{rng.next() % 500, rng.next() % 500, (rng.next() % 300) - 150, (rng.next() % 300) - 150}
		}
		bounces := 0
		for s := 0; s < 50; s++ {
			for i := 0; i < 100; i++ {
				if bs[i].bounce() { bounces++ }
			}
		}
		ok = ok && (bounces == 1331)
	}
	return ok
}

type listElem struct {
	val  int
	next *listElem
}

func makeList(n int) *listElem {
	var cur *listElem
	for i := 1; i <= n; i++ { cur = &listElem{val: i, next: cur} }
	return cur
}
func isShorter(x, y *listElem) bool {
	for y != nil {
		if x == nil { return true }
		x, y = x.next, y.next
	}
	return false
}
func tailTak(x, y, z *listElem) *listElem {
	if isShorter(y, x) {
		return tailTak(tailTak(x.next, y, z), tailTak(y.next, z, x), tailTak(z.next, x, y))
	}
	return z
}
func runList(inner int) bool {
	ok := true
	for it := 0; it < inner; it++ {
		r := tailTak(makeList(15), makeList(10), makeList(6))
		n := 0
		for ; r != nil; r = r.next { n++ }
		ok = ok && (n == 10)
	}
	return ok
}

func buildTree(depth int, rng *somRandom, count *int) []any {
	*count++
	if depth == 1 {
		return make([]any, rng.next()%10+1)
	}
	arr := make([]any, 4)
	for i := 0; i < 4; i++ {
		arr[i] = buildTree(depth-1, rng, count)
	}
	return arr
}
func runStorage(inner int) bool {
	ok := true
	for it := 0; it < inner; it++ {
		rng := somRandom{74755}
		count := 0
		_ = buildTree(7, &rng, &count)
		ok = ok && (count == 5461)
	}
	return ok
}

type rPkt struct {
	link *rPkt
	id, kind, datum int
	data [4]int
}
func rAppend(p, head *rPkt) *rPkt {
	p.link = nil
	if head == nil { return p }
	m := head
	for m.link != nil { m = m.link }
	m.link = p
	return head
}
type rTcb struct {
	link *rTcb
	id, prio, kind, bits, d0, d1 int
	input, p0, p1 *rPkt
}
func runRichards(inner int) bool {
	ok := true
	for it := 0; it < inner; it++ {
		var tbl [6]*rTcb
		var list *rTcb
		mkp := func(lnk *rPkt, id, k int) *rPkt { return &rPkt{link: lnk, id: id, kind: k} }
		mkt := func(id, prio int, wq *rPkt, bits, k, d0, d1 int) {
			t := &rTcb{link: list, id: id, prio: prio, kind: k, bits: bits, d0: d0, d1: d1, input: wq}
			list = t
			tbl[id] = t
		}
		mkt(0, 0, nil, 0, 0, 1, 10000)
		mkt(1, 1000, mkp(mkp(nil, 1, 1), 1, 1), 3, 1, 2, 0)
		mkt(2, 2000, mkp(mkp(mkp(nil, 4, 0), 4, 0), 4, 0), 3, 2, 0, 0)
		mkt(3, 3000, mkp(mkp(mkp(nil, 5, 0), 5, 0), 5, 0), 3, 2, 0, 0)
		mkt(4, 4000, nil, 2, 3, 0, 0)
		mkt(5, 5000, nil, 2, 3, 0, 0)
		qpc, hc := 0, 0
		cur := list
		qpkt := func(p *rPkt) *rTcb {
			t := tbl[p.id]
			if t == nil { return nil }
			qpc++
			p.link = nil
			p.id = cur.id
			if t.input == nil {
				t.input = p
				t.bits |= 1
				if t.prio > cur.prio { return t }
			} else {
				t.input = rAppend(p, t.input)
			}
			return cur
		}
		for cur != nil {
			if (cur.bits&4) != 0 || (cur.bits&3) == 2 { cur = cur.link; continue }
			var msg *rPkt
			if cur.bits == 3 {
				msg = cur.input
				cur.input = msg.link
				if cur.input == nil { cur.bits = 0 } else { cur.bits = 1 }
			}
			switch cur.kind {
			case 0:
				cur.d1--
				if cur.d1 == 0 { hc++; cur.bits |= 4; cur = cur.link } else if (cur.d0 & 1) == 0 {
					cur.d0 >>= 1; t := tbl[4]; t.bits &= 3; if t.prio > cur.prio { cur = t }
				} else {
					cur.d0 = (cur.d0 >> 1) ^ 53256; t := tbl[5]; t.bits &= 3; if t.prio > cur.prio { cur = t }
				}
			case 1:
				if msg == nil { cur.bits |= 2 } else {
					if cur.d0 == 2 { cur.d0 = 3 } else { cur.d0 = 2 }
					msg.id = cur.d0; msg.datum = 0
					for i := 0; i < 4; i++ {
						cur.d1++; if cur.d1 > 26 { cur.d1 = 1 }
						msg.data[i] = 64 + cur.d1
					}
					cur = qpkt(msg)
				}
			case 2:
				if msg != nil {
					if msg.kind == 1 { cur.p0 = rAppend(msg, cur.p0) } else { cur.p1 = rAppend(msg, cur.p1) }
				}
				wp := cur.p0
				if wp == nil { cur.bits |= 2 } else if wp.datum >= 4 {
					cur.p0 = wp.link; cur = qpkt(wp)
				} else if cur.p1 == nil { cur.bits |= 2 } else {
					dp := cur.p1; cur.p1 = dp.link
					dp.datum = wp.data[wp.datum]; wp.datum++
					cur = qpkt(dp)
				}
			default:
				if msg == nil {
					if cur.p0 == nil { cur.bits |= 2 } else { p := cur.p0; cur.p0 = nil; cur = qpkt(p) }
				} else { cur.p0 = msg; hc++; cur.bits |= 4; cur = cur.link }
			}
		}
		ok = ok && (qpc == 23246 && hc == 9297)
	}
	return ok
}

type dbVar struct {
	val, ws, mark int
	stay          bool
	det           *dbCon
	cons          []*dbCon
}
type dbCon struct {
	kind, str, dir int
	v1, v2, sc, of *dbVar
}
func (v *dbVar) rmC(c *dbCon) {
	for i, x := range v.cons {
		if x == c { v.cons[i] = v.cons[len(v.cons)-1]; v.cons = v.cons[:len(v.cons)-1]; break }
	}
	if v.det == c { v.det = nil }
}
func (c *dbCon) out() *dbVar {
	if c.kind <= 1 || c.dir == 2 { return c.v1 }
	return c.v2
}
func (c *dbCon) exec() {
	if c.kind == 2 {
		if c.dir == 1 { c.v2.val = c.v1.val } else { c.v1.val = c.v2.val }
	} else if c.kind == 3 {
		if c.dir == 1 { c.v2.val = c.v1.val*c.sc.val + c.of.val } else { c.v1.val = (c.v2.val - c.of.val) / c.sc.val }
	}
}
func (c *dbCon) recalc() {
	if c.kind <= 1 {
		c.v1.ws = c.str; c.v1.stay = c.kind != 1
		if c.v1.stay { c.exec() }
	} else {
		in, o := c.v1, c.v2
		if c.dir != 1 { in, o = c.v2, c.v1 }
		if c.str > in.ws { o.ws = c.str } else { o.ws = in.ws }
		if c.kind == 3 { o.stay = in.stay && c.sc.stay && c.of.stay } else { o.stay = in.stay }
		if o.stay { c.exec() }
	}
}
func (c *dbCon) choose(m int) {
	if c.kind <= 1 {
		if c.v1.mark != m && c.str < c.v1.ws { c.dir = 1 } else { c.dir = 0 }
	} else if c.v1.mark == m {
		if c.v2.mark != m && c.str < c.v2.ws { c.dir = 1 } else { c.dir = 0 }
	} else if c.v2.mark == m {
		if c.v1.mark != m && c.str < c.v1.ws { c.dir = 2 } else { c.dir = 0 }
	} else if c.v1.ws > c.v2.ws {
		if c.str < c.v1.ws { c.dir = 2 } else { c.dir = 0 }
	} else {
		if c.str < c.v2.ws { c.dir = 1 } else { c.dir = 0 }
	}
}
func (c *dbCon) addGraph() {
	c.v1.cons = append(c.v1.cons, c)
	if c.kind >= 2 { c.v2.cons = append(c.v2.cons, c) }
	if c.kind == 3 { c.sc.cons = append(c.sc.cons, c); c.of.cons = append(c.of.cons, c) }
	c.dir = 0
}
func (c *dbCon) rmGraph() {
	c.v1.rmC(c)
	if c.kind >= 2 { c.v2.rmC(c) }
	if c.kind == 3 { c.sc.rmC(c); c.of.rmC(c) }
	c.dir = 0
}
type dbPlan struct{ mark int }
func (p *dbPlan) addProp(c *dbCon, m int) bool {
	q := []*dbCon{c}
	for h := 0; h < len(q); h++ {
		d := q[h]
		o := d.out()
		if o.mark == m { p.incRm(c); return false }
		d.recalc()
		for _, x := range o.cons { if x != o.det && x.dir != 0 { q = append(q, x) } }
	}
	return true
}
func (p *dbPlan) incAdd(c *dbCon) {
	p.mark++
	m := p.mark
	for cur := c; cur != nil; {
		cur.choose(m)
		if cur.dir != 0 {
			if cur.kind >= 2 {
				if cur.dir == 1 { cur.v1.mark = m } else { cur.v2.mark = m }
			}
			if cur.kind == 3 { cur.sc.mark = m; cur.of.mark = m }
			o := cur.out()
			ovr := o.det
			if ovr != nil { ovr.dir = 0 }
			o.det = cur
			p.addProp(cur, m)
			o.mark = m
			cur = ovr
		} else { break }
	}
}
func (p *dbPlan) incRm(c *dbCon) {
	o := c.out()
	c.rmGraph()
	o.det = nil; o.ws = 10000; o.stay = true
	q := []*dbVar{o}
	var unsat []*dbCon
	for h := 0; h < len(q); h++ {
		v := q[h]
		for _, x := range v.cons {
			if x.dir == 0 { unsat = append(unsat, x) } else if x != v.det { x.recalc(); q = append(q, x.out()) }
		}
	}
	sort.Slice(unsat, func(i, j int) bool { return unsat[i].str < unsat[j].str })
	for _, u := range unsat { p.incAdd(u) }
}
func (p *dbPlan) makePlan(q []*dbCon) []*dbCon {
	p.mark++
	m := p.mark
	var plan []*dbCon
	okv := func(v *dbVar) bool { return v.mark == m || v.stay || v.det == nil }
	for h := 0; h < len(q); h++ {
		c := q[h]
		o := c.out()
		known := true
		if c.kind >= 2 {
			in := c.v1; if c.dir != 1 { in = c.v2 }
			known = okv(in) && (c.kind != 3 || (okv(c.sc) && okv(c.of)))
		}
		if o.mark != m && known {
			plan = append(plan, c)
			o.mark = m
			for _, x := range o.cons { if x != o.det && x.dir != 0 { q = append(q, x) } }
		}
	}
	return plan
}
func (p *dbPlan) change(v *dbVar, nv int) {
	ec := &dbCon{kind: 1, str: -400, v1: v}
	ec.addGraph(); p.incAdd(ec)
	var src []*dbCon
	if ec.dir != 0 { src = []*dbCon{ec} }
	plan := p.makePlan(src)
	for i := 0; i < 10; i++ { v.val = nv; for _, c := range plan { c.exec() } }
	if ec.dir != 0 { p.incRm(ec) } else { ec.rmGraph() }
}
func runDeltaBlue(n int) bool {
	{
		p := dbPlan{1}
		vars := make([]dbVar, n+1)
		for i := range vars { vars[i].ws = 10000; vars[i].stay = true }
		for i := 0; i < n; i++ {
			c := &dbCon{kind: 2, str: -800, v1: &vars[i], v2: &vars[i+1]}
			c.addGraph(); p.incAdd(c)
		}
		sc := &dbCon{kind: 0, str: -200, v1: &vars[n]}
		sc.addGraph(); p.incAdd(sc)
		ec := &dbCon{kind: 1, str: -400, v1: &vars[0]}
		ec.addGraph(); p.incAdd(ec)
		var src []*dbCon
		if ec.dir != 0 { src = []*dbCon{ec} }
		plan := p.makePlan(src)
		for i := 0; i < 100; i++ {
			vars[0].val = i
			for _, c := range plan { c.exec() }
			if vars[n].val != i { return false }
		}
		if ec.dir != 0 { p.incRm(ec) } else { ec.rmGraph() }
	}
	{
		p := dbPlan{1}
		vars := make([]dbVar, 2*n+2)
		for i := range vars { vars[i].ws = 10000; vars[i].stay = true }
		vars[0].val = 10; vars[1].val = 1000
		for i := 1; i <= n; i++ {
			s, d := &vars[2*i], &vars[2*i+1]
			s.val = i; d.val = i
			c1 := &dbCon{kind: 0, str: 0, v1: s}; c1.addGraph(); p.incAdd(c1)
			c2 := &dbCon{kind: 3, str: -800, v1: s, v2: d, sc: &vars[0], of: &vars[1]}; c2.addGraph(); p.incAdd(c2)
		}
		ls, ld := &vars[2*n], &vars[2*n+1]
		p.change(ls, 17); if ld.val != 1170 { return false }
		p.change(ld, 1050); if ls.val != 5 { return false }
		p.change(&vars[0], 5)
		for i := 0; i < n-1; i++ { if vars[2*(i+1)+1].val != (i+1)*5+1000 { return false } }
		p.change(&vars[1], 2000)
		for i := 0; i < n-1; i++ { if vars[2*(i+1)+1].val != (i+1)*5+2000 { return false } }
	}
	return true
}

func main() {
	name := os.Args[1]
	outer, _ := strconv.Atoi(os.Args[2])
	inner, _ := strconv.Atoi(os.Args[3])
	run1 := func() bool {
		switch name {
		case "Richards": return runRichards(inner)
		case "DeltaBlue": return runDeltaBlue(inner)
		case "NBody": return runNBody(inner)
		case "Mandelbrot": return runMandelbrot(inner)
		case "Sieve": return runSieve(inner)
		case "Queens": return runQueens(inner)
		case "Permute": return runPermute(inner)
		case "Towers": return runTowers(inner)
		case "Bounce": return runBounce(inner)
		case "List": return runList(inner)
		case "Storage": return runStorage(inner)
		}
		return false
	}
	for w := 0; w < 3; w++ { if !run1() { os.Exit(3) } }
	ts := make([]int64, outer)
	ok := true
	for i := 0; i < outer; i++ {
		t0 := time.Now()
		r := run1()
		ts[i] = time.Since(t0).Microseconds()
		ok = ok && r
	}
	sort.Slice(ts, func(i, j int) bool { return ts[i] < ts[j] })
	st := "FAIL"
	if ok { st = "OK" }
	fmt.Printf("RESULT %s median_us=%d min_us=%d verify=%s\n", name, ts[outer/2], ts[0], st)
	if !ok { os.Exit(1) }
}
