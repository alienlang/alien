// bench/datalog/datalog_go.go -- Go indexed semi-naive Datalog baseline.
package main

import (
	"bufio"
	"fmt"
	"os"
	"sort"
	"strconv"
	"strings"
	"time"
)

type Pair struct{ a, b int32 }

func hash1(a int32) uint32 {
	h := uint64(uint32(a+1)) * 2654435761
	return uint32((h ^ (h >> 16)) & 0x3FFFFFFF)
}

func hash2(a, b int32) uint32 {
	h0 := uint64(uint32(a+1)) * 2654435761
	h1 := uint64(uint32(b+1)) * 2246822519
	h := h0 ^ h1 ^ (h0 >> 15)
	return uint32((h ^ (h >> 16)) & 0x3FFFFFFF)
}

func nextPow2(n int) int {
	p := 64
	for p < n {
		p <<= 1
	}
	return p
}

type Rel2 struct {
	data []Pair
	ht   []uint32
	mask uint32
}

func newRel2(capHint int) *Rel2 {
	if capHint < 64 {
		capHint = 64
	}
	hcap := nextPow2(capHint * 2)
	return &Rel2{data: make([]Pair, 0, capHint), ht: make([]uint32, hcap), mask: uint32(hcap - 1)}
}

func (r *Rel2) rehash(newCap int) {
	nht := make([]uint32, newCap)
	mask := uint32(newCap - 1)
	for i, p := range r.data {
		slot := hash2(p.a, p.b) & mask
		for nht[slot] != 0 {
			slot = (slot + 1) & mask
		}
		nht[slot] = uint32(i + 1)
	}
	r.ht = nht
	r.mask = mask
}

func (r *Rel2) contains(a, b int32) bool {
	if len(r.data) == 0 {
		return false
	}
	mask := r.mask
	slot := hash2(a, b) & mask
	for {
		ent := r.ht[slot]
		if ent == 0 {
			return false
		}
		p := r.data[ent-1]
		if p.a == a && p.b == b {
			return true
		}
		slot = (slot + 1) & mask
	}
}

func (r *Rel2) insert(a, b int32) bool {
	mask := r.mask
	slot := hash2(a, b) & mask
	for {
		ent := r.ht[slot]
		if ent == 0 {
			break
		}
		p := r.data[ent-1]
		if p.a == a && p.b == b {
			return false
		}
		slot = (slot + 1) & mask
	}
	r.data = append(r.data, Pair{a, b})
	if len(r.data)*10 >= len(r.ht)*6 {
		r.rehash(len(r.ht) * 2)
	} else {
		r.ht[slot] = uint32(len(r.data))
	}
	return true
}

type Rel1 struct {
	data []int32
	ht   []uint32
	mask uint32
}

func newRel1(capHint int) *Rel1 {
	if capHint < 64 {
		capHint = 64
	}
	hcap := nextPow2(capHint * 2)
	return &Rel1{data: make([]int32, 0, capHint), ht: make([]uint32, hcap), mask: uint32(hcap - 1)}
}

func (r *Rel1) rehash(newCap int) {
	nht := make([]uint32, newCap)
	mask := uint32(newCap - 1)
	for i, a := range r.data {
		slot := hash1(a) & mask
		for nht[slot] != 0 {
			slot = (slot + 1) & mask
		}
		nht[slot] = uint32(i + 1)
	}
	r.ht = nht
	r.mask = mask
}

func (r *Rel1) contains(a int32) bool {
	if len(r.data) == 0 {
		return false
	}
	mask := r.mask
	slot := hash1(a) & mask
	for {
		ent := r.ht[slot]
		if ent == 0 {
			return false
		}
		if r.data[ent-1] == a {
			return true
		}
		slot = (slot + 1) & mask
	}
}

func (r *Rel1) insert(a int32) bool {
	mask := r.mask
	slot := hash1(a) & mask
	for {
		ent := r.ht[slot]
		if ent == 0 {
			break
		}
		if r.data[ent-1] == a {
			return false
		}
		slot = (slot + 1) & mask
	}
	r.data = append(r.data, a)
	if len(r.data)*10 >= len(r.ht)*6 {
		r.rehash(len(r.ht) * 2)
	} else {
		r.ht[slot] = uint32(len(r.data))
	}
	return true
}

type Idx2 struct {
	heads   []int32
	mask    uint32
	next    []int32
	indexed int
	col     int
}

func newIdx2(col int) *Idx2 { return &Idx2{col: col} }

func (ix *Idx2) sync(r *Rel2) {
	n := len(r.data)
	if n == 0 || ix.indexed >= n {
		return
	}
	rehash := len(ix.heads) == 0 || n > len(ix.heads)
	if n > len(ix.next) {
		nn := make([]int32, nextPow2(n))
		copy(nn, ix.next[:ix.indexed])
		ix.next = nn
	}
	if rehash {
		hcap := nextPow2(n * 2)
		ix.heads = make([]int32, hcap)
		for i := range ix.heads {
			ix.heads[i] = -1
		}
		ix.mask = uint32(hcap - 1)
		ix.indexed = 0
	}
	mask := ix.mask
	for row := ix.indexed; row < n; row++ {
		var k int32
		if ix.col == 0 {
			k = r.data[row].a
		} else {
			k = r.data[row].b
		}
		b := hash1(k) & mask
		ix.next[row] = ix.heads[b]
		ix.heads[b] = int32(row)
	}
	ix.indexed = n
}

type Row struct {
	pred string
	a, b int32
}

func loadFixture(path string) []Row {
	f, err := os.Open(path)
	if err != nil {
		panic(err)
	}
	defer f.Close()
	var rows []Row
	sc := bufio.NewScanner(f)
	for sc.Scan() {
		fs := strings.Fields(sc.Text())
		if len(fs) >= 2 {
			a, _ := strconv.Atoi(fs[1])
			b := 0
			if len(fs) >= 3 {
				b, _ = strconv.Atoi(fs[2])
			}
			rows = append(rows, Row{pred: fs[0], a: int32(a), b: int32(b)})
		}
	}
	return rows
}

func sortRel2(r *Rel2) {
	sort.Slice(r.data, func(i, j int) bool {
		if r.data[i].a != r.data[j].a {
			return r.data[i].a < r.data[j].a
		}
		return r.data[i].b < r.data[j].b
	})
}

func runTC(rows []Row, vout string) int {
	edge := newRel2(2048)
	tc := newRel2(16384)
	edgeC0 := newIdx2(0)
	for _, r := range rows {
		if r.pred == "edge" {
			edge.insert(r.a, r.b)
			tc.insert(r.a, r.b)
		}
	}
	edgeC0.sync(edge)
	dstart := 0
	for dstart < len(tc.data) {
		nd := newRel2(1024)
		dend := len(tc.data)
		mask := edgeC0.mask
		for r0 := dstart; r0 < dend; r0++ {
			x, z := tc.data[r0].a, tc.data[r0].b
			for er := edgeC0.heads[hash1(z)&mask]; er >= 0; er = edgeC0.next[er] {
				if edge.data[er].a == z {
					y := edge.data[er].b
					if !tc.contains(x, y) {
						nd.insert(x, y)
					}
				}
			}
		}
		dstart = dend
		for _, p := range nd.data {
			tc.insert(p.a, p.b)
		}
	}
	if vout != "" {
		sortRel2(tc)
		f, _ := os.Create(vout)
		w := bufio.NewWriter(f)
		for _, p := range tc.data {
			fmt.Fprintf(w, "tc %d %d\n", p.a, p.b)
		}
		w.Flush()
		f.Close()
	}
	return len(tc.data)
}

func runAndersen(rows []Row, vout string) int {
	loadR := newRel2(256)
	storeR := newRel2(256)
	pts := newRel2(16384)
	assign := newRel2(8192)
	loadC1 := newIdx2(1)
	storeC0 := newIdx2(0)
	ptsC0 := newIdx2(0)
	assignC1 := newIdx2(1)
	for _, r := range rows {
		switch r.pred {
		case "alloc":
			pts.insert(r.a, r.b)
		case "base_assign":
			assign.insert(r.a, r.b)
		case "load":
			loadR.insert(r.a, r.b)
		case "store":
			storeR.insert(r.a, r.b)
		}
	}
	loadC1.sync(loadR)
	storeC0.sync(storeR)
	dPts, dAsg := 0, 0
	for dPts < len(pts.data) || dAsg < len(assign.data) {
		ptsC0.sync(pts)
		assignC1.sync(assign)
		ndPts := newRel2(1024)
		ndAsg := newRel2(1024)
		ePts, eAsg := len(pts.data), len(assign.data)
		if dAsg < eAsg && len(pts.data) > 0 {
			m := ptsC0.mask
			for r0 := dAsg; r0 < eAsg; r0++ {
				x, y := assign.data[r0].a, assign.data[r0].b
				for r1 := ptsC0.heads[hash1(y)&m]; r1 >= 0; r1 = ptsC0.next[r1] {
					if pts.data[r1].a == y {
						h := pts.data[r1].b
						if !pts.contains(x, h) {
							ndPts.insert(x, h)
						}
					}
				}
			}
		}
		if dPts < ePts && dAsg > 0 {
			m := assignC1.mask
			for r0 := dPts; r0 < ePts; r0++ {
				y, h := pts.data[r0].a, pts.data[r0].b
				for r1 := assignC1.heads[hash1(y)&m]; r1 >= 0; r1 = assignC1.next[r1] {
					if int(r1) < dAsg && assign.data[r1].b == y {
						x := assign.data[r1].a
						if !pts.contains(x, h) {
							ndPts.insert(x, h)
						}
					}
				}
			}
		}
		if dPts < ePts && len(loadR.data) > 0 {
			m := loadC1.mask
			for r0 := dPts; r0 < ePts; r0++ {
				y, z := pts.data[r0].a, pts.data[r0].b
				for r1 := loadC1.heads[hash1(y)&m]; r1 >= 0; r1 = loadC1.next[r1] {
					if loadR.data[r1].b == y {
						x := loadR.data[r1].a
						if !assign.contains(x, z) {
							ndAsg.insert(x, z)
						}
					}
				}
			}
		}
		if dPts < ePts && len(storeR.data) > 0 {
			m := storeC0.mask
			for r0 := dPts; r0 < ePts; r0++ {
				x, z := pts.data[r0].a, pts.data[r0].b
				for r1 := storeC0.heads[hash1(x)&m]; r1 >= 0; r1 = storeC0.next[r1] {
					if storeR.data[r1].a == x {
						y := storeR.data[r1].b
						if !assign.contains(z, y) {
							ndAsg.insert(z, y)
						}
					}
				}
			}
		}
		dPts, dAsg = ePts, eAsg
		for _, p := range ndPts.data {
			pts.insert(p.a, p.b)
		}
		for _, p := range ndAsg.data {
			assign.insert(p.a, p.b)
		}
	}
	if vout != "" {
		sortRel2(assign)
		sortRel2(pts)
		f, _ := os.Create(vout)
		w := bufio.NewWriter(f)
		for _, p := range assign.data {
			fmt.Fprintf(w, "assign %d %d\n", p.a, p.b)
		}
		for _, p := range pts.data {
			fmt.Fprintf(w, "pts %d %d\n", p.a, p.b)
		}
		w.Flush()
		f.Close()
	}
	return len(pts.data) + len(assign.data)
}

func runSG(rows []Row, vout string) int {
	up := newRel2(2048)
	down := newRel2(2048)
	sg := newRel2(16384)
	sgUnreach := newRel2(8192)
	node := newRel1(1024)
	reach := newRel1(512)
	unreach := newRel1(512)
	upC1 := newIdx2(1)
	upC0 := newIdx2(0)
	downC0 := newIdx2(0)
	for _, r := range rows {
		switch r.pred {
		case "up":
			up.insert(r.a, r.b)
		case "down":
			down.insert(r.a, r.b)
		case "flat":
			sg.insert(r.a, r.b)
		case "node":
			node.insert(r.a)
		case "root":
			reach.insert(r.a)
		}
	}
	upC1.sync(up)
	upC0.sync(up)
	downC0.sync(down)

	dSG := 0
	for dSG < len(sg.data) {
		nd := newRel2(1024)
		eSG := len(sg.data)
		mUp, mDn := upC1.mask, downC0.mask
		for r0 := dSG; r0 < eSG; r0++ {
			a, b := sg.data[r0].a, sg.data[r0].b
			for ru := upC1.heads[hash1(a)&mUp]; ru >= 0; ru = upC1.next[ru] {
				if up.data[ru].b == a {
					x := up.data[ru].a
					for rd := downC0.heads[hash1(b)&mDn]; rd >= 0; rd = downC0.next[rd] {
						if down.data[rd].a == b {
							y := down.data[rd].b
							if !sg.contains(x, y) {
								nd.insert(x, y)
							}
						}
					}
				}
			}
		}
		dSG = eSG
		for _, p := range nd.data {
			sg.insert(p.a, p.b)
		}
	}

	dR := 0
	for dR < len(reach.data) {
		nd := newRel1(128)
		eR := len(reach.data)
		mUp := upC0.mask
		for i := dR; i < eR; i++ {
			x := reach.data[i]
			for ru := upC0.heads[hash1(x)&mUp]; ru >= 0; ru = upC0.next[ru] {
				if up.data[ru].a == x {
					y := up.data[ru].b
					if !reach.contains(y) {
						nd.insert(y)
					}
				}
			}
		}
		dR = eR
		for _, v := range nd.data {
			reach.insert(v)
		}
	}

	for _, x := range node.data {
		if !reach.contains(x) {
			unreach.insert(x)
		}
	}
	for _, p := range sg.data {
		if p.a != p.b && !reach.contains(p.a) && !reach.contains(p.b) {
			sgUnreach.insert(p.a, p.b)
		}
	}
	if vout != "" {
		sortRel2(sg)
		sortRel2(sgUnreach)
		sort.Slice(unreach.data, func(i, j int) bool { return unreach.data[i] < unreach.data[j] })
		f, _ := os.Create(vout)
		w := bufio.NewWriter(f)
		for _, p := range sg.data {
			fmt.Fprintf(w, "sg %d %d\n", p.a, p.b)
		}
		for _, p := range sgUnreach.data {
			fmt.Fprintf(w, "sg_unreach %d %d\n", p.a, p.b)
		}
		for _, a := range unreach.data {
			fmt.Fprintf(w, "unreachable %d\n", a)
		}
		w.Flush()
		f.Close()
	}
	return len(sg.data) + len(sgUnreach.data) + len(unreach.data)
}

func main() {
	if len(os.Args) < 4 {
		fmt.Fprintln(os.Stderr, "usage: datalog_go <tc|andersen|sg> <dir> <reps> [vout]")
		os.Exit(1)
	}
	wl := os.Args[1]
	dir := os.Args[2]
	reps, _ := strconv.Atoi(os.Args[3])
	if reps < 1 {
		reps = 1
	}
	vout := ""
	if len(os.Args) >= 5 {
		vout = os.Args[4]
	}
	rows := loadFixture(fmt.Sprintf("%s/%s.dat", dir, wl))
	t0 := time.Now()
	tups := 0
	for r := 0; r < reps; r++ {
		vo := ""
		if r == reps-1 {
			vo = vout
		}
		switch wl {
		case "tc":
			tups = runTC(rows, vo)
		case "andersen":
			tups = runAndersen(rows, vo)
		default:
			tups = runSG(rows, vo)
		}
	}
	dtNs := time.Since(t0).Nanoseconds() / int64(reps)
	fmt.Printf("RESULT workload=%s tuples=%d kernel_ns=%d\n", wl, tups, dtNs)
}
