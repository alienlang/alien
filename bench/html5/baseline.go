// Go stdlib baseline for bench/html5: parse, 200 querySelectorAll queries, and allowlist sanitize + serialize.
// Implements the benchmark document profile (well-formed HTML5 with explicit end tags, raw-text script/style/
// iframe, RCDATA title/textarea, named and numeric character references) with an arena DOM, a right-to-left CSS
// selector matcher and the same allowlist rules as exp.html5_sanitize (port of baseline.c).
// Usage: baseline <dir> <parse|query|sanitize> <verify|time>
package main

import (
	"bytes"
	"fmt"
	"os"
	"strconv"
	"strings"
	"time"
)

const (
	kDoc = iota
	kElem
	kText
	kComment
	kDoctype
)

type node struct {
	kind, tag, parent, first, last, next, prev int
	attr0, nattr                               int
	data                                       []byte
	esib, nelem                                int
}

type attr struct{ name, val []byte }

type doc struct {
	nodes []node
	attrs []attr
	elems []int
}

var tagNames []string
var tagIDs = map[string]int{}
var voidTab, rawTab, clsTab []byte
var tHTML, tHead, tBody, tScript, tStyle, tIframe, tTitle, tTextarea int

func intern(name string) int {
	if t, ok := tagIDs[name]; ok {
		return t
	}
	t := len(tagNames)
	tagNames = append(tagNames, name)
	tagIDs[name] = t
	voidTab = append(voidTab, 0)
	rawTab = append(rawTab, 0)
	clsTab = append(clsTab, 0)
	classify(t)
	return t
}

var voids = map[string]bool{"area": true, "base": true, "br": true, "col": true, "embed": true, "hr": true, "img": true,
	"input": true, "link": true, "meta": true, "source": true, "track": true, "wbr": true, "param": true, "keygen": true}

var allowTags = set("a abbr acronym address article aside b bdi bdo big blockquote br caption center cite code col colgroup data dd del details dfn div dl dt em figcaption figure footer h1 h2 h3 h4 h5 h6 header hgroup hr i img ins kbd li main mark nav ol p picture pre q rp rt ruby s samp section small span strike strong sub summary sup table tbody td tfoot th thead time tr tt u ul var wbr")
var forbidTags = set("script style iframe frame frameset object embed applet noscript noembed noframes template svg math xmp plaintext title textarea select head base link meta param")
var allowAttrs = set("abbr align alt cite class colspan datetime dir headers height href hreflang id lang rel reversed rowspan scope span src start title type valign value width")
var urlAttrs = set("href src cite action formaction background poster longdesc lowsrc data codebase xlink:href ping manifest dynsrc")

func set(s string) map[string]bool {
	m := map[string]bool{}
	for _, w := range strings.Fields(s) {
		m[w] = true
	}
	return m
}

func classify(t int) {
	n := tagNames[t]
	if voids[n] {
		voidTab[t] = 1
	}
	switch n {
	case "script", "style", "iframe":
		rawTab[t] = 1
	case "title", "textarea":
		rawTab[t] = 2
	}
	if forbidTags[n] {
		clsTab[t] = 2
	} else if allowTags[n] {
		clsTab[t] = 1
	}
}

var ents = []struct {
	name string
	cp   rune
}{{"amp", 38}, {"lt", 60}, {"gt", 62}, {"quot", 34}, {"apos", 39}, {"nbsp", 160}, {"copy", 169}, {"mdash", 8212},
	{"ndash", 8211}, {"hellip", 8230}, {"ldquo", 8220}, {"rdquo", 8221}, {"lsquo", 8216}, {"rsquo", 8217}}

func decode(s []byte) []byte {
	if bytes.IndexByte(s, '&') < 0 {
		return s
	}
	out := make([]byte, 0, len(s))
	i := 0
	for i < len(s) {
		j := bytes.IndexByte(s[i:], '&')
		if j < 0 {
			out = append(out, s[i:]...)
			break
		}
		out = append(out, s[i:i+j]...)
		i += j + 1
		if i < len(s) && s[i] == '#' {
			k := i + 1
			hex := false
			if k < len(s) && (s[k] == 'x' || s[k] == 'X') {
				hex = true
				k++
			}
			v, digits := 0, 0
			for k < len(s) {
				c := s[k]
				dv := -1
				if c >= '0' && c <= '9' {
					dv = int(c - '0')
				} else if hex && c >= 'a' && c <= 'f' {
					dv = int(c-'a') + 10
				} else if hex && c >= 'A' && c <= 'F' {
					dv = int(c-'A') + 10
				}
				if dv < 0 {
					break
				}
				if v < 0x110000 {
					if hex {
						v = v*16 + dv
					} else {
						v = v*10 + dv
					}
				}
				digits++
				k++
			}
			if digits > 0 && k < len(s) && s[k] == ';' {
				if v == 0 || v > 0x10FFFF || (v >= 0xD800 && v <= 0xDFFF) {
					v = 0xFFFD
				}
				out = appendRune(out, rune(v))
				i = k + 1
				continue
			}
			out = append(out, '&')
			continue
		}
		done := false
		for _, e := range ents {
			L := len(e.name)
			if i+L < len(s) && string(s[i:i+L]) == e.name && s[i+L] == ';' {
				out = appendRune(out, e.cp)
				i += L + 1
				done = true
				break
			}
		}
		if !done {
			out = append(out, '&')
		}
	}
	return out
}

func appendRune(b []byte, r rune) []byte {
	switch {
	case r < 0x80:
		return append(b, byte(r))
	case r < 0x800:
		return append(b, byte(0xC0|r>>6), byte(0x80|r&63))
	case r < 0x10000:
		return append(b, byte(0xE0|r>>12), byte(0x80|(r>>6)&63), byte(0x80|r&63))
	}
	return append(b, byte(0xF0|r>>18), byte(0x80|(r>>12)&63), byte(0x80|(r>>6)&63), byte(0x80|r&63))
}

func isWS(c byte) bool { return c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '\f' }
func lower(c byte) byte {
	if c >= 'A' && c <= 'Z' {
		return c + 32
	}
	return c
}

func (d *doc) newNode(kind int) int {
	d.nodes = append(d.nodes, node{kind: kind, tag: -1, parent: -1, first: -1, last: -1, next: -1, prev: -1})
	return len(d.nodes) - 1
}

func (d *doc) appendChild(p, c int) {
	P, C := &d.nodes[p], &d.nodes[c]
	C.parent, C.prev, C.next = p, P.last, -1
	if P.last >= 0 {
		d.nodes[P.last].next = c
	} else {
		P.first = c
	}
	P.last = c
}

func (d *doc) addText(parent int, data []byte) {
	if len(data) == 0 {
		return
	}
	if l := d.nodes[parent].last; l >= 0 && d.nodes[l].kind == kText {
		d.nodes[l].data = append(append([]byte{}, d.nodes[l].data...), data...)
		return
	}
	t := d.newNode(kText)
	d.nodes[t].data = data
	d.appendChild(parent, t)
}

func rawEnd(s []byte, i int, name string) int {
	L := len(name)
	for i < len(s) {
		j := bytes.IndexByte(s[i:], '<')
		if j < 0 {
			return len(s)
		}
		j += i
		if j+2+L <= len(s) && s[j+1] == '/' {
			k := 0
			for k < L && lower(s[j+2+k]) == name[k] {
				k++
			}
			if k == L && (j+2+L == len(s) || isWS(s[j+2+L]) || s[j+2+L] == '/' || s[j+2+L] == '>') {
				return j
			}
		}
		i = j + 1
	}
	return len(s)
}

func parse(s []byte, frag bool) *doc {
	d := &doc{nodes: make([]node, 0, len(s)/16), attrs: make([]attr, 0, len(s)/40)}
	root := d.newNode(kDoc)
	stack := []int{root}
	i, n := 0, len(s)
	name := make([]byte, 0, 32)
	for i < n {
		if s[i] != '<' {
			j := bytes.IndexByte(s[i:], '<')
			if j < 0 {
				j = n
			} else {
				j += i
			}
			d.addText(stack[len(stack)-1], decode(s[i:j]))
			i = j
			continue
		}
		if bytes.HasPrefix(s[i:], []byte("<!--")) {
			e := bytes.Index(s[i+4:], []byte("-->"))
			j := n
			if e >= 0 {
				j = i + 4 + e
			}
			c := d.newNode(kComment)
			d.nodes[c].data = s[i+4 : j]
			d.appendChild(stack[len(stack)-1], c)
			if e >= 0 {
				i = j + 3
			} else {
				i = n
			}
			continue
		}
		if i+2 < n && s[i+1] == '!' {
			gt := bytes.IndexByte(s[i:], '>')
			j := n
			if gt >= 0 {
				j = i + gt
			}
			if !frag {
				k := i + 9
				for k < j && isWS(s[k]) {
					k++
				}
				k2 := k
				for k2 < j && !isWS(s[k2]) {
					k2++
				}
				c := d.newNode(kDoctype)
				d.nodes[c].data = bytes.ToLower(s[k:k2])
				d.appendChild(root, c)
			}
			i = j + 1
			continue
		}
		end := i+1 < n && s[i+1] == '/'
		k := i + 1
		if end {
			k++
		}
		name = name[:0]
		for k < n && !isWS(s[k]) && s[k] != '>' && s[k] != '/' {
			name = append(name, lower(s[k]))
			k++
		}
		t, ok := tagIDs[string(name)]
		if !ok {
			t = intern(string(name))
		}
		skip := frag && (t == tHTML || t == tHead || t == tBody)
		if end {
			gt := bytes.IndexByte(s[k:], '>')
			if gt < 0 {
				i = n
			} else {
				i = k + gt + 1
			}
			if skip {
				continue
			}
			for q := len(stack) - 1; q > 0; q-- {
				if d.nodes[stack[q]].tag == t {
					stack = stack[:q]
					break
				}
			}
			continue
		}
		el := -1
		if !skip {
			el = d.newNode(kElem)
			d.nodes[el].tag = t
			d.nodes[el].attr0 = len(d.attrs)
		}
		for {
			for k < n && (isWS(s[k]) || s[k] == '/') {
				k++
			}
			if k >= n || s[k] == '>' {
				break
			}
			a0 := k
			for k < n && !isWS(s[k]) && s[k] != '=' && s[k] != '>' && s[k] != '/' {
				k++
			}
			a1 := k
			for k < n && isWS(s[k]) {
				k++
			}
			var val []byte
			if k < n && s[k] == '=' {
				k++
				for k < n && isWS(s[k]) {
					k++
				}
				if k < n && (s[k] == '"' || s[k] == '\'') {
					q := s[k]
					e := bytes.IndexByte(s[k+1:], q)
					if e < 0 {
						val = s[k+1:]
						k = n
					} else {
						val = s[k+1 : k+1+e]
						k = k + 2 + e
					}
				} else {
					v0 := k
					for k < n && !isWS(s[k]) && s[k] != '>' {
						k++
					}
					val = s[v0:k]
				}
			}
			if skip {
				continue
			}
			an := bytes.ToLower(s[a0:a1])
			dup := false
			for q := d.nodes[el].attr0; q < len(d.attrs); q++ {
				if bytes.Equal(d.attrs[q].name, an) {
					dup = true
					break
				}
			}
			if !dup {
				d.attrs = append(d.attrs, attr{an, decode(val)})
			}
		}
		if k < n {
			i = k + 1
		} else {
			i = n
		}
		if skip {
			continue
		}
		d.nodes[el].nattr = len(d.attrs) - d.nodes[el].attr0
		d.appendChild(stack[len(stack)-1], el)
		if voidTab[t] == 1 {
			continue
		}
		if rawTab[t] != 0 {
			j := rawEnd(s, i, tagNames[t])
			if rawTab[t] == 1 {
				d.addText(el, s[i:j])
			} else {
				d.addText(el, decode(s[i:j]))
			}
			gt := -1
			if j < n {
				gt = bytes.IndexByte(s[j:], '>')
			}
			if gt < 0 {
				i = n
			} else {
				i = j + gt + 1
			}
			continue
		}
		stack = append(stack, el)
	}
	// element index and sibling positions
	cur := d.nodes[root].first
	for cur >= 0 {
		x := &d.nodes[cur]
		if x.kind == kElem {
			d.elems = append(d.elems, cur)
			p := &d.nodes[x.parent]
			p.nelem++
			x.esib = p.nelem
		}
		if x.first >= 0 {
			cur = x.first
			continue
		}
		for cur >= 0 && d.nodes[cur].next < 0 {
			cur = d.nodes[cur].parent
		}
		if cur >= 0 {
			cur = d.nodes[cur].next
		}
	}
	return d
}

func esc(o *bytes.Buffer, s []byte, attrMode bool) {
	run := 0
	for i := 0; i < len(s); i++ {
		c := s[i]
		r := ""
		skip := 1
		switch {
		case c == '&':
			r = "&amp;"
		case c == '<':
			r = "&lt;"
		case c == '>':
			r = "&gt;"
		case attrMode && c == '"':
			r = "&quot;"
		case c == 0xC2 && i+1 < len(s) && s[i+1] == 0xA0:
			r = "&nbsp;"
			skip = 2
		}
		if r != "" {
			o.Write(s[run:i])
			o.WriteString(r)
			i += skip - 1
			run = i + 1
		}
	}
	o.Write(s[run:])
}

func closeTag(o *bytes.Buffer, t int) {
	o.WriteString("</")
	o.WriteString(tagNames[t])
	o.WriteByte('>')
}

func serialize(d *doc, o *bytes.Buffer) {
	cur := d.nodes[0].first
	for cur >= 0 {
		x := &d.nodes[cur]
		switch x.kind {
		case kElem:
			o.WriteByte('<')
			o.WriteString(tagNames[x.tag])
			for q := 0; q < x.nattr; q++ {
				a := &d.attrs[x.attr0+q]
				o.WriteByte(' ')
				o.Write(a.name)
				o.WriteString("=\"")
				esc(o, a.val, true)
				o.WriteByte('"')
			}
			o.WriteByte('>')
			if voidTab[x.tag] == 0 && x.first >= 0 {
				cur = x.first
				continue
			}
		case kText:
			p := &d.nodes[x.parent]
			if p.kind == kElem && rawTab[p.tag] == 1 {
				o.Write(x.data)
			} else {
				esc(o, x.data, false)
			}
		case kComment:
			o.WriteString("<!--")
			o.Write(x.data)
			o.WriteString("-->")
		case kDoctype:
			o.WriteString("<!DOCTYPE ")
			o.Write(x.data)
			o.WriteByte('>')
		}
		for {
			y := &d.nodes[cur]
			if y.kind == kElem && voidTab[y.tag] == 0 {
				closeTag(o, y.tag)
			}
			if y.next >= 0 {
				cur = y.next
				break
			}
			cur = y.parent
			if cur <= 0 {
				cur = -1
				break
			}
		}
	}
}

// ---------- selectors ----------
const (
	sTag = iota
	sID
	sClass
	sAttr
	sFirst
	sLast
	sOnly
	sEmpty
	sFirstT
	sLastT
	sNth
	sNthL
	sNthT
	sNthLT
	sNot
)

type simple struct {
	kind, tag, op, a, b int
	name, val           []byte
	inner               []simple
}
type complexSel struct {
	parts [][]simple // parts[0] = subject
	combs []int
}

func identEnd(q string, i int) int {
	for i < len(q) {
		c := q[i]
		if c == '-' || c == '_' || (c >= '0' && c <= '9') || (c|32 >= 'a' && c|32 <= 'z') || c >= 128 {
			i++
		} else {
			break
		}
	}
	return i
}

func parseANB(q string, i int) (int, int, int) {
	for i < len(q) && q[i] == ' ' {
		i++
	}
	if strings.HasPrefix(q[i:], "odd") {
		return 2, 1, i + 3
	}
	if strings.HasPrefix(q[i:], "even") {
		return 2, 0, i + 4
	}
	sign := 1
	if q[i] == '-' {
		sign = -1
		i++
	} else if q[i] == '+' {
		i++
	}
	v, digits := 0, 0
	for i < len(q) && q[i] >= '0' && q[i] <= '9' {
		v = v*10 + int(q[i]-'0')
		i++
		digits++
	}
	var a, b int
	if i < len(q) && q[i] == 'n' {
		if digits > 0 {
			a = sign * v
		} else {
			a = sign
		}
		i++
		for i < len(q) && q[i] == ' ' {
			i++
		}
		if i < len(q) && (q[i] == '+' || q[i] == '-') {
			s2 := 1
			if q[i] == '-' {
				s2 = -1
			}
			i++
			for i < len(q) && q[i] == ' ' {
				i++
			}
			w := 0
			for i < len(q) && q[i] >= '0' && q[i] <= '9' {
				w = w*10 + int(q[i]-'0')
				i++
			}
			b = s2 * w
		}
	} else {
		b = sign * v
	}
	for i < len(q) && q[i] == ' ' {
		i++
	}
	return a, b, i
}

func parseCompound(q string, i int) ([]simple, int) {
	var out []simple
	if i < len(q) && q[i] == '*' {
		i++
	} else if i < len(q) && q[i]|32 >= 'a' && q[i]|32 <= 'z' {
		e := identEnd(q, i)
		t, ok := tagIDs[q[i:e]]
		if !ok {
			t = -2
		}
		out = append(out, simple{kind: sTag, tag: t})
		i = e
	}
	for i < len(q) && (q[i] == '#' || q[i] == '.' || q[i] == '[' || q[i] == ':') {
		var s simple
		s, i = parseSimple(q, i)
		out = append(out, s)
	}
	return out, i
}

func parseSimple(q string, i int) (simple, int) {
	var s simple
	switch q[i] {
	case '#', '.':
		if q[i] == '#' {
			s.kind = sID
		} else {
			s.kind = sClass
		}
		e := identEnd(q, i+1)
		s.name = []byte(q[i+1 : e])
		return s, e
	case '[':
		s.kind = sAttr
		e := identEnd(q, i+1)
		s.name = []byte(q[i+1 : e])
		i = e
		if q[i] == ']' {
			return s, i + 1
		}
		switch q[i] {
		case '=':
			s.op = 1
			i++
		case '~':
			s.op = 2
			i += 2
		case '|':
			s.op = 3
			i += 2
		case '^':
			s.op = 4
			i += 2
		case '$':
			s.op = 5
			i += 2
		default:
			s.op = 6
			i += 2
		}
		qc := q[i]
		i++
		e = strings.IndexByte(q[i:], qc) + i
		s.val = []byte(q[i:e])
		i = e + 1
		for i < len(q) && q[i] == ' ' {
			i++
		}
		if i < len(q) && q[i] == ']' {
			i++
		}
		return s, i
	}
	e := identEnd(q, i+1)
	nm := q[i+1 : e]
	i = e
	switch nm {
	case "first-child":
		s.kind = sFirst
	case "last-child":
		s.kind = sLast
	case "only-child":
		s.kind = sOnly
	case "empty":
		s.kind = sEmpty
	case "first-of-type":
		s.kind = sFirstT
	case "last-of-type":
		s.kind = sLastT
	case "not":
		s.kind = sNot
		s.inner, i = parseCompound(q, i+1)
		if i < len(q) && q[i] == ')' {
			i++
		}
	default:
		switch nm {
		case "nth-child":
			s.kind = sNth
		case "nth-last-child":
			s.kind = sNthL
		case "nth-of-type":
			s.kind = sNthT
		default:
			s.kind = sNthLT
		}
		s.a, s.b, i = parseANB(q, i+1)
		if i < len(q) && q[i] == ')' {
			i++
		}
	}
	return s, i
}

func parseSelector(q string) []complexSel {
	var out []complexSel
	i := 0
	for {
		var parts [][]simple
		var combs []int
		for i < len(q) && q[i] == ' ' {
			i++
		}
		var c []simple
		c, i = parseCompound(q, i)
		parts = append(parts, c)
		for {
			j := i
			for j < len(q) && q[j] == ' ' {
				j++
			}
			if j >= len(q) || q[j] == ',' {
				i = j
				break
			}
			cb := 0
			switch q[j] {
			case '>':
				cb = 1
				j++
			case '+':
				cb = 2
				j++
			case '~':
				cb = 3
				j++
			}
			for j < len(q) && q[j] == ' ' {
				j++
			}
			combs = append(combs, cb)
			c, i = parseCompound(q, j)
			parts = append(parts, c)
		}
		cx := complexSel{}
		for k := len(parts) - 1; k >= 0; k-- {
			cx.parts = append(cx.parts, parts[k])
		}
		for k := len(combs) - 1; k >= 0; k-- {
			cx.combs = append(cx.combs, combs[k])
		}
		out = append(out, cx)
		if i < len(q) && q[i] == ',' {
			i++
			continue
		}
		return out
	}
}

func (d *doc) attrFind(e int, nm []byte) int {
	x := &d.nodes[e]
	for q := 0; q < x.nattr; q++ {
		if bytes.Equal(d.attrs[x.attr0+q].name, nm) {
			return x.attr0 + q
		}
	}
	return -1
}

var bID, bClass = []byte("id"), []byte("class")

func hasToken(v, w []byte) bool {
	i := 0
	for i < len(v) {
		for i < len(v) && isWS(v[i]) {
			i++
		}
		j := i
		for j < len(v) && !isWS(v[j]) {
			j++
		}
		if j > i && bytes.Equal(v[i:j], w) {
			return true
		}
		i = j
	}
	return false
}

func (d *doc) prevElem(e int) int {
	p := d.nodes[e].prev
	for p >= 0 && d.nodes[p].kind != kElem {
		p = d.nodes[p].prev
	}
	return p
}
func (d *doc) nextElem(e int) int {
	p := d.nodes[e].next
	for p >= 0 && d.nodes[p].kind != kElem {
		p = d.nodes[p].next
	}
	return p
}
func (d *doc) parentElem(e int) int {
	p := d.nodes[e].parent
	if p >= 0 && d.nodes[p].kind == kElem {
		return p
	}
	return -1
}
func nthOK(a, b, i int) bool {
	if a == 0 {
		return i == b
	}
	if a > 0 {
		return i >= b && (i-b)%a == 0
	}
	return i <= b && (b-i)%(-a) == 0
}
func (d *doc) typePos(e int) (int, int) {
	t := d.nodes[e].tag
	before, after := 0, 0
	for s := d.prevElem(e); s >= 0; s = d.prevElem(s) {
		if d.nodes[s].tag == t {
			before++
		}
	}
	for s := d.nextElem(e); s >= 0; s = d.nextElem(s) {
		if d.nodes[s].tag == t {
			after++
		}
	}
	return before + 1, before + after + 1
}

func (d *doc) matchSimple(s *simple, e int) bool {
	x := &d.nodes[e]
	cnt := 1
	if x.parent >= 0 {
		cnt = d.nodes[x.parent].nelem
	}
	switch s.kind {
	case sTag:
		return x.tag == s.tag
	case sID:
		r := d.attrFind(e, bID)
		return r >= 0 && bytes.Equal(d.attrs[r].val, s.name)
	case sClass:
		r := d.attrFind(e, bClass)
		return r >= 0 && hasToken(d.attrs[r].val, s.name)
	case sAttr:
		r := d.attrFind(e, s.name)
		if r < 0 {
			return false
		}
		v, w := d.attrs[r].val, s.val
		switch s.op {
		case 0:
			return true
		case 1:
			return bytes.Equal(v, w)
		case 2:
			return len(w) > 0 && hasToken(v, w)
		case 3:
			return bytes.Equal(v, w) || (len(v) > len(w) && bytes.HasPrefix(v, w) && v[len(w)] == '-')
		case 4:
			return len(w) > 0 && bytes.HasPrefix(v, w)
		case 5:
			return len(w) > 0 && bytes.HasSuffix(v, w)
		default:
			return len(w) > 0 && bytes.Contains(v, w)
		}
	case sFirst:
		return x.esib == 1
	case sLast:
		return x.esib == cnt
	case sOnly:
		return cnt == 1
	case sEmpty:
		for c := x.first; c >= 0; c = d.nodes[c].next {
			if d.nodes[c].kind == kElem || d.nodes[c].kind == kText {
				return false
			}
		}
		return true
	case sFirstT:
		i, _ := d.typePos(e)
		return i == 1
	case sLastT:
		i, c := d.typePos(e)
		return i == c
	case sNth:
		return nthOK(s.a, s.b, x.esib)
	case sNthL:
		return nthOK(s.a, s.b, cnt-x.esib+1)
	case sNthT:
		i, _ := d.typePos(e)
		return nthOK(s.a, s.b, i)
	case sNthLT:
		i, c := d.typePos(e)
		return nthOK(s.a, s.b, c-i+1)
	case sNot:
		for k := range s.inner {
			if !d.matchSimple(&s.inner[k], e) {
				return true
			}
		}
		return false
	}
	return false
}

func (d *doc) matchFrom(cx *complexSel, k, e int) bool {
	for i := range cx.parts[k] {
		if !d.matchSimple(&cx.parts[k][i], e) {
			return false
		}
	}
	if k == len(cx.parts)-1 {
		return true
	}
	switch cx.combs[k] {
	case 0:
		for a := d.parentElem(e); a >= 0; a = d.parentElem(a) {
			if d.matchFrom(cx, k+1, a) {
				return true
			}
		}
		return false
	case 1:
		a := d.parentElem(e)
		return a >= 0 && d.matchFrom(cx, k+1, a)
	case 2:
		a := d.prevElem(e)
		return a >= 0 && d.matchFrom(cx, k+1, a)
	}
	for a := d.prevElem(e); a >= 0; a = d.prevElem(a) {
		if d.matchFrom(cx, k+1, a) {
			return true
		}
	}
	return false
}

func (d *doc) query(sel []complexSel, out *bytes.Buffer) int {
	count := 0
	var idx bytes.Buffer
	for i, e := range d.elems {
		ok := false
		for k := range sel {
			if d.matchFrom(&sel[k], 0, e) {
				ok = true
				break
			}
		}
		if ok {
			if out != nil {
				if count > 0 {
					idx.WriteByte(',')
				}
				idx.WriteString(strconv.Itoa(i))
			}
			count++
		}
	}
	if out != nil {
		out.WriteString(strconv.Itoa(count))
		out.WriteByte(':')
		out.Write(idx.Bytes())
	}
	return count
}

// ---------- sanitizer ----------
func urlSafe(v []byte) bool {
	t := make([]byte, 0, len(v))
	for _, c := range v {
		if c != '\t' && c != '\n' && c != '\r' {
			t = append(t, c)
		}
	}
	a := 0
	for a < len(t) && t[a] <= 32 {
		a++
	}
	if a >= len(t) || !(t[a]|32 >= 'a' && t[a]|32 <= 'z') {
		return true
	}
	e := a
	for e < len(t) && ((t[e]|32 >= 'a' && t[e]|32 <= 'z') || (t[e] >= '0' && t[e] <= '9') || t[e] == '+' || t[e] == '-' || t[e] == '.') {
		e++
	}
	if e >= len(t) || t[e] != ':' {
		return true
	}
	sch := strings.ToLower(string(t[a:e]))
	return sch == "http" || sch == "https" || sch == "mailto"
}

func sanitize(d *doc, o *bytes.Buffer) {
	cur := d.nodes[0].first
	for cur >= 0 {
		x := &d.nodes[cur]
		if x.kind == kElem && clsTab[x.tag] != 2 {
			if clsTab[x.tag] == 1 {
				o.WriteByte('<')
				o.WriteString(tagNames[x.tag])
				for q := 0; q < x.nattr; q++ {
					a := &d.attrs[x.attr0+q]
					nm := a.name
					if len(nm) >= 2 && nm[0]|32 == 'o' && nm[1]|32 == 'n' {
						continue
					}
					ns := string(nm)
					if !allowAttrs[ns] {
						continue
					}
					if urlAttrs[ns] && !urlSafe(a.val) {
						continue
					}
					o.WriteByte(' ')
					o.Write(nm)
					o.WriteString("=\"")
					esc(o, a.val, true)
					o.WriteByte('"')
				}
				o.WriteByte('>')
			}
			if voidTab[x.tag] == 0 && x.first >= 0 {
				cur = x.first
				continue
			}
		} else if x.kind == kText {
			esc(o, x.data, false)
		}
		for {
			y := &d.nodes[cur]
			if y.kind == kElem && clsTab[y.tag] == 1 && voidTab[y.tag] == 0 {
				closeTag(o, y.tag)
			}
			if y.next >= 0 {
				cur = y.next
				break
			}
			cur = y.parent
			if cur <= 0 {
				cur = -1
				break
			}
		}
	}
}

func main() {
	if len(os.Args) < 4 {
		fmt.Fprintln(os.Stderr, "usage: baseline <dir> <parse|query|sanitize> <verify|time>")
		os.Exit(1)
	}
	dir, wl, mode := os.Args[1], os.Args[2], os.Args[3]
	src, err := os.ReadFile(dir + "/doc.html")
	if err != nil {
		panic(err)
	}
	for _, nm := range []string{"html", "head", "body", "script", "style", "iframe", "title", "textarea"} {
		intern(nm)
	}
	tHTML, tHead, tBody, tScript, tStyle, tIframe, tTitle, tTextarea = 0, 1, 2, 3, 4, 5, 6, 7
	_ = []int{tScript, tStyle, tIframe, tTitle, tTextarea}
	verify := mode == "verify"
	switch wl {
	case "parse":
		if verify {
			d := parse(src, false)
			var o bytes.Buffer
			serialize(d, &o)
			must(os.WriteFile(dir+"/go-parse.out", o.Bytes(), 0o644))
			return
		}
		parse(src, false)
		t0 := time.Now()
		acc := 0
		for r := 0; r < 5; r++ {
			acc += len(parse(src, false).nodes)
		}
		ms := float64(time.Since(t0).Nanoseconds()) / 5e6
		if acc > 0 {
			fmt.Printf("%.3f\n", ms)
		}
	case "query":
		qsrc, err := os.ReadFile(dir + "/queries.txt")
		if err != nil {
			panic(err)
		}
		d := parse(src, false)
		var sels [][]complexSel
		for _, line := range strings.Split(strings.TrimRight(string(qsrc), "\n"), "\n") {
			sels = append(sels, parseSelector(line))
		}
		if verify {
			var o bytes.Buffer
			for k := range sels {
				d.query(sels[k], &o)
				if k+1 < len(sels) {
					o.WriteByte('\n')
				}
			}
			must(os.WriteFile(dir+"/go-query.out", o.Bytes(), 0o644))
			return
		}
		acc := 0
		for k := range sels {
			acc += d.query(sels[k], nil)
		}
		t0 := time.Now()
		for r := 0; r < 3; r++ {
			for k := range sels {
				acc += d.query(sels[k], nil)
			}
		}
		ms := float64(time.Since(t0).Nanoseconds()) / 3e6
		if acc > 0 {
			fmt.Printf("%.3f\n", ms)
		}
	default:
		if verify {
			d := parse(src, true)
			var o bytes.Buffer
			sanitize(d, &o)
			must(os.WriteFile(dir+"/go-sanitize.out", o.Bytes(), 0o644))
			return
		}
		var o bytes.Buffer
		sanitize(parse(src, true), &o)
		t0 := time.Now()
		acc := 0
		for r := 0; r < 5; r++ {
			o.Reset()
			sanitize(parse(src, true), &o)
			acc += o.Len()
		}
		ms := float64(time.Since(t0).Nanoseconds()) / 5e6
		if acc > 0 {
			fmt.Printf("%.3f\n", ms)
		}
	}
}

func must(err error) {
	if err != nil {
		panic(err)
	}
}
