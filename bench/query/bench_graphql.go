// Go stdlib GraphQL October 2021 parser + 12-rule validator + graphql-js canonical printer comparator.
package main

import (
	"encoding/hex"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"
)

type gVal struct {
	kind   string
	s      string
	b      bool
	block  bool
	items  []gVal
	fields []gArg
}
type gArg struct {
	name string
	val  gVal
}
type gDir struct {
	name string
	args []gArg
}
type gType struct {
	kind string
	name string
	of   *gType
}
type gSel struct {
	kind  string
	alias string
	name  string
	on    string
	args  []gArg
	dirs  []gDir
	sub   []gSel
}
type gVarDef struct {
	name   string
	typ    gType
	hasDef bool
	defVal gVal
	dirs   []gDir
}
type gInputVal struct {
	hasDesc bool
	desc    gVal
	name    string
	typ     gType
	hasDef  bool
	defVal  gVal
	dirs    []gDir
}
type gFieldDef struct {
	hasDesc bool
	desc    gVal
	name    string
	args    []gInputVal
	typ     gType
	dirs    []gDir
}
type gEnumVal struct {
	hasDesc bool
	desc    gVal
	name    string
	dirs    []gDir
}
type gOpType struct {
	op  string
	typ string
}
type gDef struct {
	kind    string
	ext     bool
	iface   bool
	rep     bool
	hasDesc bool
	desc    gVal
	op      string
	name    string
	on      string
	vars    []gVarDef
	dirs    []gDir
	sel     []gSel
	ops     []gOpType
	ifs     []string
	fields  []gFieldDef
	types   []string
	evals   []gEnumVal
	inputs  []gInputVal
	locs    []string
}

var isStart [256]bool
var isCont [256]bool

func init() {
	for c := 'A'; c <= 'Z'; c++ {
		isStart[c] = true
		isCont[c] = true
	}
	for c := 'a'; c <= 'z'; c++ {
		isStart[c] = true
		isCont[c] = true
	}
	isStart['_'] = true
	isCont['_'] = true
	for c := '0'; c <= '9'; c++ {
		isCont[c] = true
	}
}

type gqlParser struct {
	s   string
	pos int
}

func (p *gqlParser) skipIgnored() {
	s, n := p.s, len(p.s)
	for p.pos < n {
		c := s[p.pos]
		if c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == ',' {
			p.pos++
		} else if c == '#' {
			p.pos++
			for p.pos < n && s[p.pos] != '\n' && s[p.pos] != '\r' {
				p.pos++
			}
		} else if c == 0xef && p.pos+2 < n && s[p.pos+1] == 0xbb && s[p.pos+2] == 0xbf {
			p.pos += 3
		} else {
			break
		}
	}
}

func (p *gqlParser) peek() int {
	if p.pos < len(p.s) {
		return int(p.s[p.pos])
	}
	return -1
}

func (p *gqlParser) kw(w string) bool {
	if !strings.HasPrefix(p.s[p.pos:], w) {
		return false
	}
	e := p.pos + len(w)
	return e >= len(p.s) || !isCont[p.s[e]]
}

func (p *gqlParser) expectByte(b byte) {
	if p.peek() != int(b) {
		panic(fmt.Sprintf("expected %c at %d", b, p.pos))
	}
	p.pos++
	p.skipIgnored()
}

func (p *gqlParser) expectKw(w string) {
	if !p.kw(w) {
		panic(fmt.Sprintf("expected %s at %d", w, p.pos))
	}
	p.pos += len(w)
	p.skipIgnored()
}

func (p *gqlParser) pName() string {
	st := p.pos
	if st >= len(p.s) || !isStart[p.s[st]] {
		panic(fmt.Sprintf("expected Name at %d", st))
	}
	p.pos++
	for p.pos < len(p.s) && isCont[p.s[p.pos]] {
		p.pos++
	}
	res := p.s[st:p.pos]
	p.skipIgnored()
	return res
}

func (p *gqlParser) pString() gVal {
	s, n := p.s, len(p.s)
	if strings.HasPrefix(s[p.pos:], `"""`) {
		p.pos += 3
		st := p.pos
		esc := false
		for p.pos < n {
			if strings.HasPrefix(s[p.pos:], `\"""`) {
				esc = true
				p.pos += 4
			} else if strings.HasPrefix(s[p.pos:], `"""`) {
				break
			} else {
				p.pos++
			}
		}
		raw := s[st:p.pos]
		p.pos += 3
		p.skipIgnored()
		if esc {
			raw = strings.ReplaceAll(raw, `\"""`, `"""`)
		}
		raw = strings.ReplaceAll(raw, "\r\n", "\n")
		raw = strings.ReplaceAll(raw, "\r", "\n")
		lines := strings.Split(raw, "\n")
		cmin := -1
		for i := 1; i < len(lines); i++ {
			ind := 0
			for ind < len(lines[i]) && (lines[i][ind] == ' ' || lines[i][ind] == '\t') {
				ind++
			}
			if ind < len(lines[i]) && (cmin < 0 || ind < cmin) {
				cmin = ind
			}
		}
		if cmin > 0 {
			for i := 1; i < len(lines); i++ {
				if len(lines[i]) >= cmin {
					lines[i] = lines[i][cmin:]
				} else {
					lines[i] = ""
				}
			}
		}
		isBlank := func(l string) bool {
			for i := 0; i < len(l); i++ {
				if l[i] != ' ' && l[i] != '\t' {
					return false
				}
			}
			return true
		}
		f, l := 0, len(lines)-1
		for f <= l && isBlank(lines[f]) {
			f++
		}
		for l >= f && isBlank(lines[l]) {
			l--
		}
		val := ""
		if f <= l {
			val = strings.Join(lines[f:l+1], "\n")
		}
		return gVal{kind: "str", s: val, block: true}
	}
	p.pos++
	st := p.pos
	esc := false
	for p.pos < n && s[p.pos] != '"' {
		if s[p.pos] == '\\' {
			esc = true
			p.pos += 2
		} else {
			p.pos++
		}
	}
	var out string
	if !esc {
		out = s[st:p.pos]
	} else {
		if err := json.Unmarshal([]byte(s[st-1:p.pos+1]), &out); err != nil {
			panic(err)
		}
	}
	p.pos++
	p.skipIgnored()
	return gVal{kind: "str", s: out, block: false}
}

func (p *gqlParser) pNumber() gVal {
	s, n := p.s, len(p.s)
	st := p.pos
	if s[p.pos] == '-' {
		p.pos++
	}
	for p.pos < n && s[p.pos] >= '0' && s[p.pos] <= '9' {
		p.pos++
	}
	fl := false
	if p.pos < n && s[p.pos] == '.' {
		fl = true
		p.pos++
		for p.pos < n && s[p.pos] >= '0' && s[p.pos] <= '9' {
			p.pos++
		}
	}
	if p.pos < n && (s[p.pos] == 'e' || s[p.pos] == 'E') {
		fl = true
		p.pos++
		if p.pos < n && (s[p.pos] == '+' || s[p.pos] == '-') {
			p.pos++
		}
		for p.pos < n && s[p.pos] >= '0' && s[p.pos] <= '9' {
			p.pos++
		}
	}
	raw := s[st:p.pos]
	p.skipIgnored()
	k := "int"
	if fl {
		k = "float"
	}
	return gVal{kind: k, s: raw}
}

func (p *gqlParser) pValue(isConst bool) gVal {
	c := p.peek()
	if c == '[' {
		p.pos++
		p.skipIgnored()
		var items []gVal
		for p.peek() != ']' {
			items = append(items, p.pValue(isConst))
		}
		p.pos++
		p.skipIgnored()
		return gVal{kind: "list", items: items}
	}
	if c == '{' {
		p.pos++
		p.skipIgnored()
		var fields []gArg
		for p.peek() != '}' {
			nm := p.pName()
			p.expectByte(':')
			fields = append(fields, gArg{name: nm, val: p.pValue(isConst)})
		}
		p.pos++
		p.skipIgnored()
		return gVal{kind: "obj", fields: fields}
	}
	if c == '$' {
		p.pos++
		p.skipIgnored()
		return gVal{kind: "var", s: p.pName()}
	}
	if c == '"' {
		return p.pString()
	}
	if c == '-' || (c >= '0' && c <= '9') {
		return p.pNumber()
	}
	nm := p.pName()
	switch nm {
	case "true":
		return gVal{kind: "bool", b: true}
	case "false":
		return gVal{kind: "bool", b: false}
	case "null":
		return gVal{kind: "null"}
	default:
		return gVal{kind: "enum", s: nm}
	}
}

func (p *gqlParser) pArgs(isConst bool) []gArg {
	if p.peek() != '(' {
		return nil
	}
	p.pos++
	p.skipIgnored()
	var args []gArg
	for {
		nm := p.pName()
		p.expectByte(':')
		args = append(args, gArg{name: nm, val: p.pValue(isConst)})
		if p.peek() == ')' {
			p.pos++
			p.skipIgnored()
			return args
		}
	}
}

func (p *gqlParser) pDirs(isConst bool) []gDir {
	var dirs []gDir
	for p.peek() == '@' {
		p.pos++
		p.skipIgnored()
		dirs = append(dirs, gDir{name: p.pName(), args: p.pArgs(isConst)})
	}
	return dirs
}

func (p *gqlParser) pType() gType {
	var t gType
	if p.peek() == '[' {
		p.pos++
		p.skipIgnored()
		inner := p.pType()
		t = gType{kind: "list", of: &inner}
		p.expectByte(']')
	} else {
		t = gType{kind: "named", name: p.pName()}
	}
	if p.peek() == '!' {
		p.pos++
		p.skipIgnored()
		inner := t
		t = gType{kind: "nn", of: &inner}
	}
	return t
}

func (p *gqlParser) pSelSet() []gSel {
	p.expectByte('{')
	var sels []gSel
	for {
		if strings.HasPrefix(p.s[p.pos:], "...") {
			p.pos += 3
			p.skipIgnored()
			if p.kw("on") {
				p.pos += 2
				p.skipIgnored()
				on := p.pName()
				sels = append(sels, gSel{kind: "inline", on: on, dirs: p.pDirs(false), sub: p.pSelSet()})
			} else if p.peek() >= 0 && isStart[p.peek()] {
				sels = append(sels, gSel{kind: "spread", name: p.pName(), dirs: p.pDirs(false)})
			} else {
				sels = append(sels, gSel{kind: "inline", dirs: p.pDirs(false), sub: p.pSelSet()})
			}
		} else {
			n1 := p.pName()
			alias, name := "", n1
			if p.peek() == ':' {
				p.pos++
				p.skipIgnored()
				alias = n1
				name = p.pName()
			}
			args := p.pArgs(false)
			dirs := p.pDirs(false)
			var sub []gSel
			if p.peek() == '{' {
				sub = p.pSelSet()
			}
			sels = append(sels, gSel{kind: "field", alias: alias, name: name, args: args, dirs: dirs, sub: sub})
		}
		if p.peek() == '}' {
			p.pos++
			p.skipIgnored()
			return sels
		}
	}
}

func (p *gqlParser) pVarDefs() []gVarDef {
	if p.peek() != '(' {
		return nil
	}
	p.pos++
	p.skipIgnored()
	var vs []gVarDef
	for {
		p.expectByte('$')
		nm := p.pName()
		p.expectByte(':')
		ty := p.pType()
		var dv gVal
		hasDef := false
		if p.peek() == '=' {
			p.pos++
			p.skipIgnored()
			dv = p.pValue(true)
			hasDef = true
		}
		vs = append(vs, gVarDef{name: nm, typ: ty, hasDef: hasDef, defVal: dv, dirs: p.pDirs(true)})
		if p.peek() == ')' {
			p.pos++
			p.skipIgnored()
			return vs
		}
	}
}

func (p *gqlParser) pDesc() (gVal, bool) {
	if p.peek() == '"' {
		return p.pString(), true
	}
	return gVal{}, false
}

func (p *gqlParser) pInputBlock(ob, cb byte) []gInputVal {
	if p.peek() != int(ob) {
		return nil
	}
	p.pos++
	p.skipIgnored()
	var items []gInputVal
	for {
		desc, hd := p.pDesc()
		nm := p.pName()
		p.expectByte(':')
		ty := p.pType()
		var dv gVal
		hasDef := false
		if p.peek() == '=' {
			p.pos++
			p.skipIgnored()
			dv = p.pValue(true)
			hasDef = true
		}
		items = append(items, gInputVal{hasDesc: hd, desc: desc, name: nm, typ: ty, hasDef: hasDef, defVal: dv, dirs: p.pDirs(true)})
		if p.peek() == int(cb) {
			p.pos++
			p.skipIgnored()
			return items
		}
	}
}

func (p *gqlParser) pDelimited(delim byte) []string {
	if p.peek() == int(delim) {
		p.pos++
		p.skipIgnored()
	}
	out := []string{p.pName()}
	for p.peek() == int(delim) {
		p.pos++
		p.skipIgnored()
		out = append(out, p.pName())
	}
	return out
}

func (p *gqlParser) pDef() gDef {
	if p.peek() == '{' {
		return gDef{kind: "op", op: "query", sel: p.pSelSet()}
	}
	desc, hd := p.pDesc()
	ext := false
	if !hd && p.kw("extend") {
		ext = true
		p.pos += 6
		p.skipIgnored()
	}
	if !hd && !ext && (p.kw("query") || p.kw("mutation") || p.kw("subscription")) {
		op := p.pName()
		nm := ""
		if p.peek() >= 0 && isStart[p.peek()] {
			nm = p.pName()
		}
		return gDef{kind: "op", op: op, name: nm, vars: p.pVarDefs(), dirs: p.pDirs(false), sel: p.pSelSet()}
	}
	if !hd && !ext && p.kw("fragment") {
		p.pos += 8
		p.skipIgnored()
		nm := p.pName()
		p.expectKw("on")
		return gDef{kind: "frag", name: nm, on: p.pName(), dirs: p.pDirs(false), sel: p.pSelSet()}
	}
	if p.kw("schema") {
		p.pos += 6
		p.skipIgnored()
		dirs := p.pDirs(true)
		var ops []gOpType
		if p.peek() == '{' {
			p.pos++
			p.skipIgnored()
			for {
				op := p.pName()
				p.expectByte(':')
				ops = append(ops, gOpType{op: op, typ: p.pName()})
				if p.peek() == '}' {
					p.pos++
					p.skipIgnored()
					break
				}
			}
		}
		return gDef{kind: "schema", ext: ext, hasDesc: hd, desc: desc, dirs: dirs, ops: ops}
	}
	if p.kw("scalar") {
		p.pos += 6
		p.skipIgnored()
		return gDef{kind: "scalar", ext: ext, hasDesc: hd, desc: desc, name: p.pName(), dirs: p.pDirs(true)}
	}
	if p.kw("type") || p.kw("interface") {
		iface := p.kw("interface")
		if iface {
			p.pos += 9
		} else {
			p.pos += 4
		}
		p.skipIgnored()
		nm := p.pName()
		var ifs []string
		if p.kw("implements") {
			p.pos += 10
			p.skipIgnored()
			ifs = p.pDelimited('&')
		}
		dirs := p.pDirs(true)
		var fields []gFieldDef
		if p.peek() == '{' {
			p.pos++
			p.skipIgnored()
			for {
				fd, hfd := p.pDesc()
				fn := p.pName()
				fa := p.pInputBlock('(', ')')
				p.expectByte(':')
				ft := p.pType()
				fields = append(fields, gFieldDef{hasDesc: hfd, desc: fd, name: fn, args: fa, typ: ft, dirs: p.pDirs(true)})
				if p.peek() == '}' {
					p.pos++
					p.skipIgnored()
					break
				}
			}
		}
		return gDef{kind: "obj", ext: ext, iface: iface, hasDesc: hd, desc: desc, name: nm, ifs: ifs, dirs: dirs, fields: fields}
	}
	if p.kw("union") {
		p.pos += 5
		p.skipIgnored()
		nm := p.pName()
		dirs := p.pDirs(true)
		var tys []string
		if p.peek() == '=' {
			p.pos++
			p.skipIgnored()
			tys = p.pDelimited('|')
		}
		return gDef{kind: "union", ext: ext, hasDesc: hd, desc: desc, name: nm, dirs: dirs, types: tys}
	}
	if p.kw("enum") {
		p.pos += 4
		p.skipIgnored()
		nm := p.pName()
		dirs := p.pDirs(true)
		var vals []gEnumVal
		if p.peek() == '{' {
			p.pos++
			p.skipIgnored()
			for {
				ed, hed := p.pDesc()
				vals = append(vals, gEnumVal{hasDesc: hed, desc: ed, name: p.pName(), dirs: p.pDirs(true)})
				if p.peek() == '}' {
					p.pos++
					p.skipIgnored()
					break
				}
			}
		}
		return gDef{kind: "enum", ext: ext, hasDesc: hd, desc: desc, name: nm, dirs: dirs, evals: vals}
	}
	if p.kw("input") {
		p.pos += 5
		p.skipIgnored()
		nm := p.pName()
		return gDef{kind: "input", ext: ext, hasDesc: hd, desc: desc, name: nm, dirs: p.pDirs(true), inputs: p.pInputBlock('{', '}')}
	}
	if p.kw("directive") {
		p.pos += 9
		p.skipIgnored()
		p.expectByte('@')
		nm := p.pName()
		args := p.pInputBlock('(', ')')
		rep := false
		if p.kw("repeatable") {
			rep = true
			p.pos += 10
			p.skipIgnored()
		}
		p.expectKw("on")
		return gDef{kind: "dir", hasDesc: hd, desc: desc, name: nm, inputs: args, rep: rep, locs: p.pDelimited('|')}
	}
	panic(fmt.Sprintf("unexpected def at %d", p.pos))
}

func parseGraphQL(src string) []gDef {
	p := &gqlParser{s: src}
	p.skipIgnored()
	var defs []gDef
	for p.pos < len(p.s) {
		defs = append(defs, p.pDef())
	}
	return defs
}

func collectValUses(v gVal, uses *[]string) {
	switch v.kind {
	case "var":
		*uses = append(*uses, v.s)
	case "list":
		for _, x := range v.items {
			collectValUses(x, uses)
		}
	case "obj":
		for _, f := range v.fields {
			collectValUses(f.val, uses)
		}
	}
}
func collectArgsUses(args []gArg, uses *[]string) {
	for _, a := range args {
		collectValUses(a.val, uses)
	}
}
func collectDirsUses(dirs []gDir, uses *[]string) {
	for _, d := range dirs {
		collectArgsUses(d.args, uses)
	}
}
func collectSelsUses(sels []gSel, uses, spreads *[]string) {
	for _, s := range sels {
		switch s.kind {
		case "spread":
			*spreads = append(*spreads, s.name)
			collectDirsUses(s.dirs, uses)
		case "field":
			collectArgsUses(s.args, uses)
			collectDirsUses(s.dirs, uses)
			if len(s.sub) > 0 {
				collectSelsUses(s.sub, uses, spreads)
			}
		default:
			collectDirsUses(s.dirs, uses)
			collectSelsUses(s.sub, uses, spreads)
		}
	}
}

func validateGraphQL(defs []gDef) int {
	errs := 0
	type finfo struct {
		uses    []string
		spreads []string
	}
	frags := map[string]finfo{}
	opNames := map[string]bool{}
	fragNames := map[string]bool{}
	uniqDirs := map[string]bool{"include": true, "skip": true, "deprecated": true, "specifiedBy": true}
	opCount := 0
	for _, d := range defs {
		switch d.kind {
		case "dir":
			uniqDirs[d.name] = !d.rep
		case "op":
			opCount++
			if d.name != "" {
				if opNames[d.name] {
					errs++
				} else {
					opNames[d.name] = true
				}
			}
		case "frag":
			if fragNames[d.name] {
				errs++
			} else {
				fragNames[d.name] = true
			}
			var u, sp []string
			collectDirsUses(d.dirs, &u)
			collectSelsUses(d.sel, &u, &sp)
			frags[d.name] = finfo{uses: u, spreads: sp}
		}
	}
	if opCount > 1 {
		for _, d := range defs {
			if d.kind == "op" && d.name == "" {
				errs++
			}
		}
	}
	usedFrags := map[string]bool{}
	for _, d := range defs {
		if d.kind == "op" {
			var ownU, sp []string
			collectDirsUses(d.dirs, &ownU)
			collectSelsUses(d.sel, &ownU, &sp)
			seen := map[string]bool{}
			st := append([]string(nil), sp...)
			for len(st) > 0 {
				f := st[len(st)-1]
				st = st[:len(st)-1]
				if seen[f] {
					continue
				}
				seen[f] = true
				usedFrags[f] = true
				if fi, ok := frags[f]; ok {
					ownU = append(ownU, fi.uses...)
					st = append(st, fi.spreads...)
				}
			}
			vm := map[string]int{}
			for _, v := range d.vars {
				vm[v.name]++
			}
			for _, c := range vm {
				if c > 1 {
					errs++
				}
			}
			for _, u := range ownU {
				if vm[u] == 0 {
					errs++
				}
			}
			uset := map[string]bool{}
			for _, u := range ownU {
				uset[u] = true
			}
			for _, v := range d.vars {
				if !uset[v.name] {
					errs++
				}
			}
		}
	}
	for _, d := range defs {
		if d.kind == "op" || d.kind == "frag" {
			var u, sp []string
			collectSelsUses(d.sel, &u, &sp)
			for _, f := range sp {
				if _, ok := frags[f]; !ok {
					errs++
				}
			}
		}
		if d.kind == "frag" && !usedFrags[d.name] {
			errs++
		}
	}
	state := map[string]int{}
	type frame struct {
		nm  string
		sp  []string
		idx int
	}
	for nm, fi := range frags {
		if state[nm] != 0 {
			continue
		}
		st := []frame{{nm: nm, sp: fi.spreads, idx: 0}}
		state[nm] = 1
		for len(st) > 0 {
			top := &st[len(st)-1]
			if top.idx >= len(top.sp) {
				state[top.nm] = 2
				st = st[:len(st)-1]
				continue
			}
			nxt := top.sp[top.idx]
			top.idx++
			k := state[nxt]
			if k == 1 {
				errs++
			} else if k == 0 {
				if nfi, ok := frags[nxt]; ok {
					state[nxt] = 1
					st = append(st, frame{nm: nxt, sp: nfi.spreads, idx: 0})
				}
			}
		}
	}
	groups := map[string]map[string]bool{}
	var checkVal func(gVal)
	checkVal = func(v gVal) {
		if v.kind == "list" {
			for _, x := range v.items {
				checkVal(x)
			}
		} else if v.kind == "obj" {
			if len(v.fields) > 1 {
				s := map[string]bool{}
				for _, f := range v.fields {
					if s[f.name] {
						errs++
					} else {
						s[f.name] = true
					}
				}
			}
			for _, f := range v.fields {
				checkVal(f.val)
			}
		}
	}
	checkArgs := func(args []gArg) {
		if len(args) > 1 {
			c := map[string]int{}
			for _, a := range args {
				c[a.name]++
			}
			for _, n := range c {
				if n > 1 {
					errs++
				}
			}
		}
		for _, a := range args {
			checkVal(a.val)
		}
	}
	checkDirs := func(dirs []gDir, key string) {
		if len(dirs) == 0 {
			return
		}
		var seen map[string]bool
		if key != "" {
			seen = groups[key]
			if seen == nil {
				seen = map[string]bool{}
				groups[key] = seen
			}
		} else {
			seen = map[string]bool{}
		}
		for _, d := range dirs {
			if uniqDirs[d.name] {
				if seen[d.name] {
					errs++
				} else {
					seen[d.name] = true
				}
			}
			checkArgs(d.args)
		}
	}
	var checkSels func([]gSel)
	checkSels = func(sels []gSel) {
		for _, s := range sels {
			switch s.kind {
			case "field":
				checkArgs(s.args)
				checkDirs(s.dirs, "")
				if len(s.sub) > 0 {
					checkSels(s.sub)
				}
			case "spread":
				checkDirs(s.dirs, "")
			default:
				checkDirs(s.dirs, "")
				checkSels(s.sub)
			}
		}
	}
	for _, d := range defs {
		switch d.kind {
		case "op":
			for _, v := range d.vars {
				if v.hasDef {
					checkVal(v.defVal)
				}
				checkDirs(v.dirs, "")
			}
			checkDirs(d.dirs, "")
			checkSels(d.sel)
		case "frag":
			checkDirs(d.dirs, "")
			checkSels(d.sel)
		case "schema":
			checkDirs(d.dirs, "!schema")
		case "scalar", "union":
			checkDirs(d.dirs, d.name)
		case "obj":
			checkDirs(d.dirs, d.name)
			for _, f := range d.fields {
				checkDirs(f.dirs, "")
				for _, a := range f.args {
					if a.hasDef {
						checkVal(a.defVal)
					}
					checkDirs(a.dirs, "")
				}
			}
		case "enum":
			checkDirs(d.dirs, d.name)
			for _, v := range d.evals {
				checkDirs(v.dirs, "")
			}
		case "input":
			checkDirs(d.dirs, d.name)
			for _, f := range d.inputs {
				if f.hasDef {
					checkVal(f.defVal)
				}
				checkDirs(f.dirs, "")
			}
		case "dir":
			for _, a := range d.inputs {
				if a.hasDef {
					checkVal(a.defVal)
				}
				checkDirs(a.dirs, "")
			}
		}
	}
	return errs
}

func indentStr(lvl int) string {
	return strings.Repeat("  ", lvl)
}

func pBlockStr(v string, lvl int) string {
	esc := strings.ReplaceAll(v, `"""`, `\"""`)
	lines := strings.Split(esc, "\n")
	single := len(lines) == 1
	leadOk := !single
	if leadOk {
		for i := 1; i < len(lines); i++ {
			if len(lines[i]) > 0 && lines[i][0] != ' ' && lines[i][0] != '\t' {
				leadOk = false
				break
			}
		}
	}
	last := byte(0)
	if len(esc) > 0 {
		last = esc[len(esc)-1]
	}
	forceTrail := (last == '"' && !strings.HasSuffix(esc, `\"""`)) || last == '\\'
	multi := !single || len(v) > 70 || forceTrail || leadOk || strings.HasSuffix(esc, `\"""`)
	skipLead := single && len(v) > 0 && (v[0] == ' ' || v[0] == '\t')
	lead := (multi && !skipLead) || leadOk
	trail := multi || forceTrail
	pad := "\n" + indentStr(lvl)
	var b strings.Builder
	b.WriteString(`"""`)
	if lead {
		b.WriteString(pad)
	}
	b.WriteString(strings.Join(lines, pad))
	if trail {
		b.WriteString(pad)
	}
	b.WriteString(`"""`)
	return b.String()
}

func pStr(v string) string {
	raw, _ := json.Marshal(v)
	return string(raw)
}

func pVal(v gVal, lvl int) string {
	switch v.kind {
	case "var":
		return "$" + v.s
	case "int", "float", "enum":
		return v.s
	case "str":
		if v.block {
			return pBlockStr(v.s, lvl)
		}
		return pStr(v.s)
	case "bool":
		if v.b {
			return "true"
		}
		return "false"
	case "null":
		return "null"
	case "list":
		ps := make([]string, len(v.items))
		for i, x := range v.items {
			ps[i] = pVal(x, lvl)
		}
		return "[" + strings.Join(ps, ", ") + "]"
	default:
		ps := make([]string, len(v.fields))
		for i, f := range v.fields {
			ps[i] = f.name + ": " + pVal(f.val, lvl)
		}
		return "{" + strings.Join(ps, ", ") + "}"
	}
}

func pType(t gType) string {
	switch t.kind {
	case "named":
		return t.name
	case "list":
		return "[" + pType(*t.of) + "]"
	default:
		return pType(*t.of) + "!"
	}
}

func pDirs(dirs []gDir, lvl int) string {
	if len(dirs) == 0 {
		return ""
	}
	var b strings.Builder
	for _, d := range dirs {
		b.WriteByte(' ')
		b.WriteByte('@')
		b.WriteString(d.name)
		if len(d.args) > 0 {
			b.WriteByte('(')
			for i, a := range d.args {
				if i > 0 {
					b.WriteString(", ")
				}
				b.WriteString(a.name)
				b.WriteString(": ")
				b.WriteString(pVal(a.val, lvl))
			}
			b.WriteByte(')')
		}
	}
	return b.String()
}

func pDesc(has bool, d gVal, lvl int) string {
	if !has {
		return ""
	}
	return pVal(d, lvl) + "\n" + indentStr(lvl)
}

func pInput(a gInputVal, lvl int) string {
	var b strings.Builder
	b.WriteString(pDesc(a.hasDesc, a.desc, lvl))
	b.WriteString(a.name)
	b.WriteString(": ")
	b.WriteString(pType(a.typ))
	if a.hasDef {
		b.WriteString(" = ")
		b.WriteString(pVal(a.defVal, lvl))
	}
	b.WriteString(pDirs(a.dirs, lvl))
	return b.String()
}

func pArgDefs(args []gInputVal, lvl int) string {
	if len(args) == 0 {
		return ""
	}
	multi := false
	for _, a := range args {
		if a.hasDesc || (a.hasDef && strings.Contains(pVal(a.defVal, 0), "\n")) || strings.Contains(pDirs(a.dirs, 0), "\n") {
			multi = true
			break
		}
	}
	var b strings.Builder
	if multi {
		b.WriteString("(\n")
		for i, a := range args {
			if i > 0 {
				b.WriteByte('\n')
			}
			b.WriteString(indentStr(lvl + 1))
			b.WriteString(pInput(a, lvl+1))
		}
		b.WriteByte('\n')
		b.WriteString(indentStr(lvl))
		b.WriteByte(')')
	} else {
		b.WriteByte('(')
		for i, a := range args {
			if i > 0 {
				b.WriteString(", ")
			}
			b.WriteString(pInput(a, lvl))
		}
		b.WriteByte(')')
	}
	return b.String()
}

func pSelSet(sels []gSel, lvl int) string {
	pad := indentStr(lvl + 1)
	var b strings.Builder
	b.WriteString("{\n")
	for i, s := range sels {
		if i > 0 {
			b.WriteByte('\n')
		}
		b.WriteString(pad)
		switch s.kind {
		case "spread":
			b.WriteString("...")
			b.WriteString(s.name)
			b.WriteString(pDirs(s.dirs, lvl+1))
		case "inline":
			b.WriteString("...")
			if s.on != "" {
				b.WriteString(" on ")
				b.WriteString(s.on)
			}
			b.WriteString(pDirs(s.dirs, lvl+1))
			b.WriteByte(' ')
			b.WriteString(pSelSet(s.sub, lvl+1))
		default:
			head := s.name
			if s.alias != "" {
				head = s.alias + ": " + s.name
			}
			b.WriteString(head)
			if len(s.args) > 0 {
				var one strings.Builder
				one.WriteByte('(')
				for j, a := range s.args {
					if j > 0 {
						one.WriteString(", ")
					}
					one.WriteString(a.name)
					one.WriteString(": ")
					one.WriteString(pVal(a.val, lvl+1))
				}
				one.WriteByte(')')
				os := one.String()
				if len(head)+len(os) > 80 {
					b.WriteString("(\n")
					for j, a := range s.args {
						if j > 0 {
							b.WriteByte('\n')
						}
						b.WriteString(indentStr(lvl + 2))
						b.WriteString(a.name)
						b.WriteString(": ")
						b.WriteString(pVal(a.val, lvl+2))
					}
					b.WriteByte('\n')
					b.WriteString(pad)
					b.WriteByte(')')
				} else {
					b.WriteString(os)
				}
			}
			b.WriteString(pDirs(s.dirs, lvl+1))
			if len(s.sub) > 0 {
				b.WriteByte(' ')
				b.WriteString(pSelSet(s.sub, lvl+1))
			}
		}
	}
	b.WriteByte('\n')
	b.WriteString(indentStr(lvl))
	b.WriteByte('}')
	return b.String()
}

func printGraphQL(defs []gDef) string {
	var out strings.Builder
	prevOpen := false
	for idx, d := range defs {
		if idx > 0 {
			out.WriteString("\n\n")
		}
		switch d.kind {
		case "op":
			if d.op == "query" && d.name == "" && len(d.vars) == 0 && len(d.dirs) == 0 && !prevOpen {
				out.WriteString(pSelSet(d.sel, 0))
			} else {
				out.WriteString(d.op)
				if d.name != "" || len(d.vars) > 0 {
					out.WriteByte(' ')
					out.WriteString(d.name)
					if len(d.vars) > 0 {
						out.WriteByte('(')
						for i, v := range d.vars {
							if i > 0 {
								out.WriteString(", ")
							}
							out.WriteByte('$')
							out.WriteString(v.name)
							out.WriteString(": ")
							out.WriteString(pType(v.typ))
							if v.hasDef {
								out.WriteString(" = ")
								out.WriteString(pVal(v.defVal, 0))
							}
							out.WriteString(pDirs(v.dirs, 0))
						}
						out.WriteByte(')')
					}
				}
				out.WriteString(pDirs(d.dirs, 0))
				out.WriteByte(' ')
				out.WriteString(pSelSet(d.sel, 0))
			}
			prevOpen = false
		case "frag":
			out.WriteString("fragment ")
			out.WriteString(d.name)
			out.WriteString(" on ")
			out.WriteString(d.on)
			out.WriteString(pDirs(d.dirs, 0))
			out.WriteByte(' ')
			out.WriteString(pSelSet(d.sel, 0))
			prevOpen = false
		case "schema":
			out.WriteString(pDesc(d.hasDesc, d.desc, 0))
			if d.ext {
				out.WriteString("extend schema")
			} else {
				out.WriteString("schema")
			}
			out.WriteString(pDirs(d.dirs, 0))
			if len(d.ops) > 0 {
				out.WriteString(" {\n")
				for i, o := range d.ops {
					if i > 0 {
						out.WriteByte('\n')
					}
					out.WriteString("  ")
					out.WriteString(o.op)
					out.WriteString(": ")
					out.WriteString(o.typ)
				}
				out.WriteString("\n}")
			}
			prevOpen = len(d.ops) == 0
		case "scalar":
			out.WriteString(pDesc(d.hasDesc, d.desc, 0))
			if d.ext {
				out.WriteString("extend scalar ")
			} else {
				out.WriteString("scalar ")
			}
			out.WriteString(d.name)
			out.WriteString(pDirs(d.dirs, 0))
			prevOpen = false
		case "obj":
			out.WriteString(pDesc(d.hasDesc, d.desc, 0))
			if d.ext {
				out.WriteString("extend ")
			}
			if d.iface {
				out.WriteString("interface ")
			} else {
				out.WriteString("type ")
			}
			out.WriteString(d.name)
			if len(d.ifs) > 0 {
				out.WriteString(" implements ")
				out.WriteString(strings.Join(d.ifs, " & "))
			}
			out.WriteString(pDirs(d.dirs, 0))
			if len(d.fields) > 0 {
				out.WriteString(" {\n")
				for i, f := range d.fields {
					if i > 0 {
						out.WriteByte('\n')
					}
					out.WriteString("  ")
					out.WriteString(pDesc(f.hasDesc, f.desc, 1))
					out.WriteString(f.name)
					out.WriteString(pArgDefs(f.args, 1))
					out.WriteString(": ")
					out.WriteString(pType(f.typ))
					out.WriteString(pDirs(f.dirs, 1))
				}
				out.WriteString("\n}")
			}
			prevOpen = len(d.fields) == 0
		case "union":
			out.WriteString(pDesc(d.hasDesc, d.desc, 0))
			if d.ext {
				out.WriteString("extend union ")
			} else {
				out.WriteString("union ")
			}
			out.WriteString(d.name)
			out.WriteString(pDirs(d.dirs, 0))
			if len(d.types) > 0 {
				out.WriteString(" = ")
				out.WriteString(strings.Join(d.types, " | "))
			}
			prevOpen = false
		case "enum":
			out.WriteString(pDesc(d.hasDesc, d.desc, 0))
			if d.ext {
				out.WriteString("extend enum ")
			} else {
				out.WriteString("enum ")
			}
			out.WriteString(d.name)
			out.WriteString(pDirs(d.dirs, 0))
			if len(d.evals) > 0 {
				out.WriteString(" {\n")
				for i, v := range d.evals {
					if i > 0 {
						out.WriteByte('\n')
					}
					out.WriteString("  ")
					out.WriteString(pDesc(v.hasDesc, v.desc, 1))
					out.WriteString(v.name)
					out.WriteString(pDirs(v.dirs, 1))
				}
				out.WriteString("\n}")
			}
			prevOpen = len(d.evals) == 0
		case "input":
			out.WriteString(pDesc(d.hasDesc, d.desc, 0))
			if d.ext {
				out.WriteString("extend input ")
			} else {
				out.WriteString("input ")
			}
			out.WriteString(d.name)
			out.WriteString(pDirs(d.dirs, 0))
			if len(d.inputs) > 0 {
				out.WriteString(" {\n")
				for i, f := range d.inputs {
					if i > 0 {
						out.WriteByte('\n')
					}
					out.WriteString("  ")
					out.WriteString(pInput(f, 1))
				}
				out.WriteString("\n}")
			}
			prevOpen = len(d.inputs) == 0
		case "dir":
			out.WriteString(pDesc(d.hasDesc, d.desc, 0))
			out.WriteString("directive @")
			out.WriteString(d.name)
			out.WriteString(pArgDefs(d.inputs, 0))
			if d.rep {
				out.WriteString(" repeatable")
			}
			out.WriteString(" on ")
			out.WriteString(strings.Join(d.locs, " | "))
			prevOpen = false
		}
	}
	return out.String()
}

func main() {
	if len(os.Args) < 3 || os.Args[1] != "graphql" {
		fmt.Fprintln(os.Stderr, "usage: bench_graphql graphql DIR [VERIFY_PATH]")
		os.Exit(1)
	}
	raw, err := os.ReadFile(filepath.Join(os.Args[2], "graphql.txt"))
	if err != nil {
		panic(err)
	}
	chunks := strings.Split(string(raw), "\x1e")
	var out strings.Builder
	out.Grow(len(raw) + 65536)
	for _, ch := range chunks {
		ast := parseGraphQL(ch)
		errs := validateGraphQL(ast)
		out.WriteString(strconv.Itoa(errs))
		out.WriteByte('\n')
		out.WriteString(printGraphQL(ast))
		out.WriteByte('\n')
	}
	res := []byte(out.String())
	if len(os.Args) > 3 {
		if err := os.WriteFile(os.Args[3], res, 0600); err != nil {
			panic(err)
		}
		return
	}
	n := len(res)
	var sample [64]byte
	for i := 0; i < 64; i++ {
		sample[i] = res[i*(n-1)/63]
	}
	fmt.Printf("%d:%s\n", n, hex.EncodeToString(sample[:]))
}
