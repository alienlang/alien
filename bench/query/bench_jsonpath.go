// Go stdlib RFC 9535 JSONPath comparator (encoding/json + real query parser & AST evaluator).
package main

import (
	"encoding/hex"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
)

type selKind int

const (
	selName selKind = iota
	selWild
	selIdx
	selSlice
	selFilter
)

type jpSel struct {
	kind       selKind
	name       string
	idx        int
	hasStart   bool
	hasEnd     bool
	start, end int
	step       int
	expr       *jpExpr
}

type jpSeg struct {
	desc bool
	sels []jpSel
}

type jpQuery struct {
	rel  bool
	segs []jpSeg
}

type exprKind int

const (
	exAnd exprKind = iota
	exOr
	exNot
	exExists
	exCmp
)

type jpOperand struct {
	isLit bool
	lit   any
	q     jpQuery
}

type jpExpr struct {
	kind exprKind
	xs   []*jpExpr
	sub  *jpExpr
	q    jpQuery
	op   string
	l, r jpOperand
}

type parser struct {
	s string
	i int
}

func (p *parser) skipWs() {
	for p.i < len(p.s) {
		c := p.s[p.i]
		if c == ' ' || c == '\t' || c == '\n' || c == '\r' {
			p.i++
		} else {
			break
		}
	}
}

func (p *parser) peek() byte {
	if p.i < len(p.s) {
		return p.s[p.i]
	}
	return 0
}

func isNameCh(c byte) bool {
	return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_'
}

func (p *parser) parseName() string {
	st := p.i
	for p.i < len(p.s) && isNameCh(p.s[p.i]) {
		p.i++
	}
	return p.s[st:p.i]
}

func (p *parser) parseStr() string {
	q := p.s[p.i]
	p.i++
	var b strings.Builder
	for p.i < len(p.s) && p.s[p.i] != q {
		if p.s[p.i] == '\\' {
			p.i++
		}
		b.WriteByte(p.s[p.i])
		p.i++
	}
	p.i++
	return b.String()
}

func (p *parser) parseNum() float64 {
	st := p.i
	if p.peek() == '-' {
		p.i++
	}
	for p.i < len(p.s) && p.s[p.i] >= '0' && p.s[p.i] <= '9' {
		p.i++
	}
	if p.peek() == '.' {
		p.i++
		for p.i < len(p.s) && p.s[p.i] >= '0' && p.s[p.i] <= '9' {
			p.i++
		}
	}
	v, err := strconv.ParseFloat(p.s[st:p.i], 64)
	if err != nil {
		panic(err)
	}
	return v
}

func (p *parser) parseIntOpt() (int, bool) {
	p.skipWs()
	c := p.peek()
	if c == '-' || (c >= '0' && c <= '9') {
		return int(p.parseNum()), true
	}
	return 0, false
}

func (p *parser) parsePrimary() jpOperand {
	p.skipWs()
	c := p.peek()
	if c == '@' || c == '$' {
		rel := c == '@'
		p.i++
		return jpOperand{isLit: false, q: jpQuery{rel: rel, segs: p.parseSegs()}}
	}
	if c == '\'' || c == '"' {
		return jpOperand{isLit: true, lit: p.parseStr()}
	}
	if c == '-' || (c >= '0' && c <= '9') {
		return jpOperand{isLit: true, lit: p.parseNum()}
	}
	if strings.HasPrefix(p.s[p.i:], "true") {
		p.i += 4
		return jpOperand{isLit: true, lit: true}
	}
	if strings.HasPrefix(p.s[p.i:], "false") {
		p.i += 5
		return jpOperand{isLit: true, lit: false}
	}
	if strings.HasPrefix(p.s[p.i:], "null") {
		p.i += 4
		return jpOperand{isLit: true, lit: nil}
	}
	panic("unexpected primary")
}

func (p *parser) parseBasic() *jpExpr {
	p.skipWs()
	if p.peek() == '!' {
		p.i++
		return &jpExpr{kind: exNot, sub: p.parseBasic()}
	}
	if p.peek() == '(' {
		p.i++
		e := p.parseOr()
		p.skipWs()
		p.i++
		return e
	}
	l := p.parsePrimary()
	p.skipWs()
	for _, op := range []string{"==", "!=", "<=", ">=", "<", ">"} {
		if strings.HasPrefix(p.s[p.i:], op) {
			p.i += len(op)
			return &jpExpr{kind: exCmp, op: op, l: l, r: p.parsePrimary()}
		}
	}
	return &jpExpr{kind: exExists, q: l.q}
}

func (p *parser) parseAnd() *jpExpr {
	xs := []*jpExpr{p.parseBasic()}
	for {
		p.skipWs()
		if strings.HasPrefix(p.s[p.i:], "&&") {
			p.i += 2
			xs = append(xs, p.parseBasic())
		} else {
			break
		}
	}
	if len(xs) == 1 {
		return xs[0]
	}
	return &jpExpr{kind: exAnd, xs: xs}
}

func (p *parser) parseOr() *jpExpr {
	xs := []*jpExpr{p.parseAnd()}
	for {
		p.skipWs()
		if strings.HasPrefix(p.s[p.i:], "||") {
			p.i += 2
			xs = append(xs, p.parseAnd())
		} else {
			break
		}
	}
	if len(xs) == 1 {
		return xs[0]
	}
	return &jpExpr{kind: exOr, xs: xs}
}

func (p *parser) parseBracket() []jpSel {
	p.i++
	var sels []jpSel
	for {
		p.skipWs()
		c := p.peek()
		if c == '\'' || c == '"' {
			sels = append(sels, jpSel{kind: selName, name: p.parseStr()})
		} else if c == '*' {
			p.i++
			sels = append(sels, jpSel{kind: selWild})
		} else if c == '?' {
			p.i++
			sels = append(sels, jpSel{kind: selFilter, expr: p.parseOr()})
		} else {
			st, hasSt := p.parseIntOpt()
			p.skipWs()
			if p.peek() == ':' {
				p.i++
				en, hasEn := p.parseIntOpt()
				p.skipWs()
				sp := 1
				if p.peek() == ':' {
					p.i++
					if v, ok := p.parseIntOpt(); ok {
						sp = v
					}
				}
				sels = append(sels, jpSel{kind: selSlice, hasStart: hasSt, hasEnd: hasEn, start: st, end: en, step: sp})
			} else {
				sels = append(sels, jpSel{kind: selIdx, idx: st})
			}
		}
		p.skipWs()
		if p.peek() == ',' {
			p.i++
			continue
		}
		if p.peek() == ']' {
			p.i++
			break
		}
		panic("expected , or ]")
	}
	return sels
}

func (p *parser) parseSegs() []jpSeg {
	var segs []jpSeg
	for p.i < len(p.s) {
		if strings.HasPrefix(p.s[p.i:], "..") {
			p.i += 2
			if p.peek() == '[' {
				segs = append(segs, jpSeg{desc: true, sels: p.parseBracket()})
			} else if p.peek() == '*' {
				p.i++
				segs = append(segs, jpSeg{desc: true, sels: []jpSel{{kind: selWild}}})
			} else {
				segs = append(segs, jpSeg{desc: true, sels: []jpSel{{kind: selName, name: p.parseName()}}})
			}
		} else if p.peek() == '.' {
			p.i++
			if p.peek() == '*' {
				p.i++
				segs = append(segs, jpSeg{desc: false, sels: []jpSel{{kind: selWild}}})
			} else {
				segs = append(segs, jpSeg{desc: false, sels: []jpSel{{kind: selName, name: p.parseName()}}})
			}
		} else if p.peek() == '[' {
			segs = append(segs, jpSeg{desc: false, sels: p.parseBracket()})
		} else {
			break
		}
	}
	return segs
}

type nothingT struct{}

var nothing = nothingT{}

func evalSingular(q jpQuery, cur, root any) any {
	v := root
	if q.rel {
		v = cur
	}
	for _, seg := range q.segs {
		sel := seg.sels[0]
		if sel.kind == selName {
			m, ok := v.(map[string]any)
			if !ok {
				return nothing
			}
			nv, ok := m[sel.name]
			if !ok {
				return nothing
			}
			v = nv
		} else if sel.kind == selIdx {
			xs, ok := v.([]any)
			if !ok {
				return nothing
			}
			k := sel.idx
			if k < 0 {
				k += len(xs)
			}
			if k < 0 || k >= len(xs) {
				return nothing
			}
			v = xs[k]
		} else {
			return nothing
		}
	}
	return v
}

func evalExpr(e *jpExpr, cur, root any) bool {
	switch e.kind {
	case exAnd:
		for _, x := range e.xs {
			if !evalExpr(x, cur, root) {
				return false
			}
		}
		return true
	case exOr:
		for _, x := range e.xs {
			if evalExpr(x, cur, root) {
				return true
			}
		}
		return false
	case exNot:
		return !evalExpr(e.sub, cur, root)
	case exExists:
		return evalSingular(e.q, cur, root) != nothing
	case exCmp:
		var a, b any
		if e.l.isLit {
			a = e.l.lit
		} else {
			a = evalSingular(e.l.q, cur, root)
		}
		if e.r.isLit {
			b = e.r.lit
		} else {
			b = evalSingular(e.r.q, cur, root)
		}
		if e.op == "==" {
			return a == b
		}
		if e.op == "!=" {
			return a != b
		}
		if af, ok := a.(float64); ok {
			if bf, ok2 := b.(float64); ok2 {
				switch e.op {
				case "<":
					return af < bf
				case "<=":
					return af <= bf
				case ">":
					return af > bf
				case ">=":
					return af >= bf
				}
			}
		}
		if as, ok := a.(string); ok {
			if bs, ok2 := b.(string); ok2 {
				switch e.op {
				case "<":
					return as < bs
				case "<=":
					return as <= bs
				case ">":
					return as > bs
				case ">=":
					return as >= bs
				}
			}
		}
	}
	return false
}

func sortedKeys(m map[string]any) []string {
	ks := make([]string, 0, len(m))
	for k := range m {
		ks = append(ks, k)
	}
	sort.Strings(ks)
	return ks
}

func applySel(sel jpSel, v, root any, out *[]any) {
	switch sel.kind {
	case selName:
		if m, ok := v.(map[string]any); ok {
			if val, exists := m[sel.name]; exists {
				*out = append(*out, val)
			}
		}
	case selWild:
		switch x := v.(type) {
		case []any:
			*out = append(*out, x...)
		case map[string]any:
			for _, k := range sortedKeys(x) {
				*out = append(*out, x[k])
			}
		}
	case selIdx:
		if xs, ok := v.([]any); ok {
			k := sel.idx
			if k < 0 {
				k += len(xs)
			}
			if k >= 0 && k < len(xs) {
				*out = append(*out, xs[k])
			}
		}
	case selSlice:
		if xs, ok := v.([]any); ok && sel.step != 0 {
			n := len(xs)
			st := 0
			if sel.hasStart {
				st = sel.start
				if st < 0 {
					st += n
				}
			} else if sel.step < 0 {
				st = n - 1
			}
			en := n
			if sel.hasEnd {
				en = sel.end
				if en < 0 {
					en += n
				}
			} else if sel.step < 0 {
				en = -n - 1
			}
			if sel.step > 0 {
				if st < 0 {
					st = 0
				}
				if st > n {
					st = n
				}
				if en < 0 {
					en = 0
				}
				if en > n {
					en = n
				}
				for i := st; i < en; i += sel.step {
					*out = append(*out, xs[i])
				}
			} else {
				if st < -1 {
					st = -1
				}
				if st >= n {
					st = n - 1
				}
				if en < -1 {
					en = -1
				}
				if en >= n {
					en = n - 1
				}
				for i := st; i > en; i += sel.step {
					*out = append(*out, xs[i])
				}
			}
		}
	case selFilter:
		switch x := v.(type) {
		case []any:
			for _, item := range x {
				if evalExpr(sel.expr, item, root) {
					*out = append(*out, item)
				}
			}
		case map[string]any:
			for _, k := range sortedKeys(x) {
				if evalExpr(sel.expr, x[k], root) {
					*out = append(*out, x[k])
				}
			}
		}
	}
}

func visitDesc(sels []jpSel, v, root any, out *[]any) {
	for _, sel := range sels {
		applySel(sel, v, root, out)
	}
	switch x := v.(type) {
	case []any:
		for _, item := range x {
			visitDesc(sels, item, root, out)
		}
	case map[string]any:
		for _, k := range sortedKeys(x) {
			visitDesc(sels, x[k], root, out)
		}
	}
}

func evalQuery(segs []jpSeg, root any) []any {
	nodes := []any{root}
	for _, seg := range segs {
		next := make([]any, 0, len(nodes))
		if seg.desc {
			for _, nd := range nodes {
				visitDesc(seg.sels, nd, root, &next)
			}
		} else {
			for _, nd := range nodes {
				for _, sel := range seg.sels {
					applySel(sel, nd, root, &next)
				}
			}
		}
		nodes = next
	}
	return nodes
}

func main() {
	if len(os.Args) < 3 || os.Args[1] != "jsonpath" {
		fmt.Fprintln(os.Stderr, "usage: bench_jsonpath jsonpath DIR [VERIFY_PATH]")
		os.Exit(1)
	}
	dir := os.Args[2]
	raw, err := os.ReadFile(filepath.Join(dir, "catalog.json"))
	if err != nil {
		panic(err)
	}
	var doc any
	if err := json.Unmarshal(raw, &doc); err != nil {
		panic(err)
	}
	qraw, err := os.ReadFile(filepath.Join(dir, "jsonpath_queries.txt"))
	if err != nil {
		panic(err)
	}
	var results [][]any
	for _, line := range strings.Split(string(qraw), "\n") {
		line = strings.TrimSpace(line)
		if line == "" {
			continue
		}
		p := &parser{s: line, i: 1}
		results = append(results, evalQuery(p.parseSegs(), doc))
	}
	out, err := json.Marshal(results)
	if err != nil {
		panic(err)
	}
	if len(os.Args) > 3 {
		if err := os.WriteFile(os.Args[3], out, 0600); err != nil {
			panic(err)
		}
		return
	}
	n := len(out)
	var sample [64]byte
	for i := 0; i < 64; i++ {
		sample[i] = out[i*(n-1)/63]
	}
	fmt.Printf("%d:%s\n", n, hex.EncodeToString(sample[:]))
}
