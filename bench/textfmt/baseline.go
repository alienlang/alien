package main

import (
	"bytes"
	"encoding/xml"
	"fmt"
	"io"
	"math"
	"os"
	"strconv"
	"strings"
	"time"
)

func writeQStr(b *bytes.Buffer, s string) {
	b.WriteByte('"')
	for i := 0; i < len(s); i++ {
		switch s[i] {
		case '\\':
			b.WriteString(`\\`)
		case '"':
			b.WriteString(`\"`)
		case '\n':
			b.WriteString(`\n`)
		case '\r':
			b.WriteString(`\r`)
		case '\t':
			b.WriteString(`\t`)
		default:
			b.WriteByte(s[i])
		}
	}
	b.WriteByte('"')
}

func writeF64Milli(b *bytes.Buffer, x float64) {
	v := x * 1000.0
	var iv int64
	if v < 0 {
		iv = int64(v - 0.5)
	} else {
		iv = int64(v + 0.5)
	}
	b.WriteString(strconv.FormatInt(iv, 10))
}

// ---------- XML (Go stdlib encoding/xml) ----------

type xmlAttr struct {
	space, local, value string
}

type xmlChild struct {
	isText bool
	text   string
	elem   *xmlElem
}

type xmlElem struct {
	space, local string
	attrs        []xmlAttr
	children     []xmlChild
}

func parseXMLGo(src []byte) (*xmlElem, error) {
	dec := xml.NewDecoder(bytes.NewReader(src))
	var stack []*xmlElem
	var root *xmlElem
	for {
		tok, err := dec.Token()
		if err == io.EOF {
			break
		}
		if err != nil {
			return nil, err
		}
		switch t := tok.(type) {
		case xml.StartElement:
			el := &xmlElem{space: t.Name.Space, local: t.Name.Local}
			if len(t.Attr) > 0 {
				el.attrs = make([]xmlAttr, 0, len(t.Attr))
				for _, a := range t.Attr {
					if a.Name.Local == "xmlns" && a.Name.Space == "" {
						continue
					}
					if a.Name.Space == "xmlns" {
						continue
					}
					el.attrs = append(el.attrs, xmlAttr{space: a.Name.Space, local: a.Name.Local, value: a.Value})
				}
			}
			if len(stack) > 0 {
				parent := stack[len(stack)-1]
				parent.children = append(parent.children, xmlChild{elem: el})
			} else {
				root = el
			}
			stack = append(stack, el)
		case xml.EndElement:
			stack = stack[:len(stack)-1]
		case xml.CharData:
			if len(stack) > 0 && len(t) > 0 {
				parent := stack[len(stack)-1]
				s := string(t)
				if n := len(parent.children); n > 0 && parent.children[n-1].isText {
					parent.children[n-1].text += s
				} else {
					parent.children = append(parent.children, xmlChild{isText: true, text: s})
				}
			}
		}
	}
	return root, nil
}

func writeXMLName(b *bytes.Buffer, space, local string) {
	if space != "" {
		b.WriteByte('{')
		b.WriteString(space)
		b.WriteByte('}')
	}
	b.WriteString(local)
}

func dumpXMLElem(b *bytes.Buffer, el *xmlElem) {
	b.WriteString("E:")
	writeXMLName(b, el.space, el.local)
	for _, a := range el.attrs {
		b.WriteByte(' ')
		writeXMLName(b, a.space, a.local)
		b.WriteByte('=')
		writeQStr(b, a.value)
	}
	b.WriteByte('\n')
	for _, ch := range el.children {
		if ch.isText {
			b.WriteString("T:")
			writeQStr(b, ch.text)
			b.WriteByte('\n')
		} else {
			dumpXMLElem(b, ch.elem)
		}
	}
	b.WriteString("/E\n")
}

func xmlTextLen(el *xmlElem) int {
	tot := 0
	for _, ch := range el.children {
		if ch.isText {
			tot += len(ch.text)
		} else {
			tot += xmlTextLen(ch.elem)
		}
	}
	return tot
}

func xmlElemCount(el *xmlElem) int {
	n := 0
	for _, ch := range el.children {
		if !ch.isText {
			n++
		}
	}
	return n
}

// ---------- Shared Value DOM for YAML & TOML ----------

type valKind int

const (
	vNull valKind = iota
	vBool
	vInt
	vFloat
	vStr
	vDateTime
	vSeq
	vMap
)

type kvPair struct {
	key string
	val *valNode
}

type valNode struct {
	kind valKind
	b    bool
	i    int64
	f    float64
	s    string
	seq  []*valNode
	kvs  []kvPair
	idx  map[string]int
}

func newMap() *valNode {
	return &valNode{kind: vMap, idx: make(map[string]int, 8)}
}

func (m *valNode) set(k string, v *valNode) {
	if pos, ok := m.idx[k]; ok {
		m.kvs[pos].val = v
		return
	}
	m.idx[k] = len(m.kvs)
	m.kvs = append(m.kvs, kvPair{key: k, val: v})
}

func (m *valNode) get(k string) *valNode {
	if pos, ok := m.idx[k]; ok {
		return m.kvs[pos].val
	}
	return nil
}

func dumpVal(b *bytes.Buffer, v *valNode) {
	switch v.kind {
	case vNull:
		b.WriteByte('N')
	case vBool:
		if v.b {
			b.WriteByte('T')
		} else {
			b.WriteByte('F')
		}
	case vInt:
		b.WriteByte('I')
		b.WriteString(strconv.FormatInt(v.i, 10))
	case vFloat:
		b.WriteByte('D')
		writeF64Milli(b, v.f)
	case vStr:
		b.WriteByte('S')
		writeQStr(b, v.s)
	case vDateTime:
		b.WriteByte('T')
		writeQStr(b, v.s)
	case vSeq:
		b.WriteByte('[')
		for i, it := range v.seq {
			if i > 0 {
				b.WriteByte(',')
			}
			dumpVal(b, it)
		}
		b.WriteByte(']')
	case vMap:
		b.WriteByte('{')
		for i, kv := range v.kvs {
			if i > 0 {
				b.WriteByte(',')
			}
			writeQStr(b, kv.key)
			b.WriteByte(':')
			dumpVal(b, kv.val)
		}
		b.WriteByte('}')
	}
}

// ---------- YAML 1.2 Parser (self-contained Go) ----------

type yamlParser struct {
	s       string
	pos     int
	n       int
	anchors map[string]*valNode
}

func (p *yamlParser) skipBlanks() {
	for p.pos < p.n {
		ls := p.pos
		for p.pos < p.n && (p.s[p.pos] == ' ' || p.s[p.pos] == '\t') {
			p.pos++
		}
		if p.pos >= p.n {
			return
		}
		if p.s[p.pos] == '#' {
			for p.pos < p.n && p.s[p.pos] != '\n' {
				p.pos++
			}
		}
		if p.pos < p.n && p.s[p.pos] == '\n' {
			p.pos++
			continue
		}
		p.pos = ls
		return
	}
}

func (p *yamlParser) lineIndent() (int, int) {
	i := p.pos
	for i < p.n && p.s[i] == ' ' {
		i++
	}
	return i - p.pos, i
}

func (p *yamlParser) parseDQuote() string {
	p.pos++ // skip '"'
	var b strings.Builder
	start := p.pos
	for p.pos < p.n {
		c := p.s[p.pos]
		if c == '"' {
			b.WriteString(p.s[start:p.pos])
			p.pos++
			return b.String()
		}
		if c == '\\' {
			b.WriteString(p.s[start:p.pos])
			p.pos++
			if p.pos < p.n {
				e := p.s[p.pos]
				p.pos++
				switch e {
				case 'n':
					b.WriteByte('\n')
				case 't':
					b.WriteByte('\t')
				case 'r':
					b.WriteByte('\r')
				case '"':
					b.WriteByte('"')
				case '\\':
					b.WriteByte('\\')
				default:
					b.WriteByte(e)
				}
			}
			start = p.pos
			continue
		}
		p.pos++
	}
	return b.String()
}

func (p *yamlParser) parseSQuote() string {
	p.pos++ // skip '\''
	var b strings.Builder
	start := p.pos
	for p.pos < p.n {
		if p.s[p.pos] == '\'' {
			b.WriteString(p.s[start:p.pos])
			if p.pos+1 < p.n && p.s[p.pos+1] == '\'' {
				b.WriteByte('\'')
				p.pos += 2
				start = p.pos
				continue
			}
			p.pos++
			return b.String()
		}
		p.pos++
	}
	return b.String()
}

func resolveYAMLScalar(raw string) *valNode {
	switch raw {
	case "", "~", "null", "Null", "NULL":
		return &valNode{kind: vNull}
	case "true", "True", "TRUE":
		return &valNode{kind: vBool, b: true}
	case "false", "False", "FALSE":
		return &valNode{kind: vBool, b: false}
	}
	if i, err := strconv.ParseInt(raw, 10, 64); err == nil {
		return &valNode{kind: vInt, i: i}
	}
	if strings.ContainsAny(raw, ".eE") {
		if f, err := strconv.ParseFloat(raw, 64); err == nil && !math.IsNaN(f) && !math.IsInf(f, 0) {
			return &valNode{kind: vFloat, f: f}
		}
	}
	return &valNode{kind: vStr, s: raw}
}

func (p *yamlParser) skipFlowWS() {
	for p.pos < p.n && (p.s[p.pos] == ' ' || p.s[p.pos] == '\t' || p.s[p.pos] == '\n' || p.s[p.pos] == '\r') {
		p.pos++
	}
}

func (p *yamlParser) parseFlowVal() *valNode {
	p.skipFlowWS()
	if p.pos >= p.n {
		return &valNode{kind: vNull}
	}
	c := p.s[p.pos]
	if c == '[' {
		p.pos++
		var items []*valNode
		for {
			p.skipFlowWS()
			if p.pos >= p.n || p.s[p.pos] == ']' {
				if p.pos < p.n {
					p.pos++
				}
				return &valNode{kind: vSeq, seq: items}
			}
			items = append(items, p.parseFlowVal())
			p.skipFlowWS()
			if p.pos < p.n && p.s[p.pos] == ',' {
				p.pos++
			}
		}
	}
	if c == '{' {
		p.pos++
		m := newMap()
		for {
			p.skipFlowWS()
			if p.pos >= p.n || p.s[p.pos] == '}' {
				if p.pos < p.n {
					p.pos++
				}
				return m
			}
			var k string
			if p.s[p.pos] == '"' {
				k = p.parseDQuote()
			} else if p.s[p.pos] == '\'' {
				k = p.parseSQuote()
			} else {
				st := p.pos
				for p.pos < p.n && p.s[p.pos] != ':' && p.s[p.pos] != ',' && p.s[p.pos] != '}' {
					p.pos++
				}
				k = strings.TrimSpace(p.s[st:p.pos])
			}
			p.skipFlowWS()
			if p.pos < p.n && p.s[p.pos] == ':' {
				p.pos++
			}
			m.set(k, p.parseFlowVal())
			p.skipFlowWS()
			if p.pos < p.n && p.s[p.pos] == ',' {
				p.pos++
			}
		}
	}
	if c == '"' {
		return &valNode{kind: vStr, s: p.parseDQuote()}
	}
	if c == '\'' {
		return &valNode{kind: vStr, s: p.parseSQuote()}
	}
	st := p.pos
	for p.pos < p.n && p.s[p.pos] != ',' && p.s[p.pos] != ']' && p.s[p.pos] != '}' && p.s[p.pos] != '\n' {
		p.pos++
	}
	return resolveYAMLScalar(strings.TrimSpace(p.s[st:p.pos]))
}

func (p *yamlParser) parseBlockScalar(parentIndent int, folded bool) string {
	for p.pos < p.n && p.s[p.pos] != '\n' {
		p.pos++
	}
	if p.pos < p.n {
		p.pos++
	}
	// detect content indent
	cind := -1
	scan := p.pos
	for scan < p.n {
		ls := scan
		for scan < p.n && p.s[scan] == ' ' {
			scan++
		}
		if scan >= p.n {
			break
		}
		if p.s[scan] == '\n' {
			scan++
			continue
		}
		if scan-ls > parentIndent {
			cind = scan - ls
		}
		break
	}
	if cind < 0 {
		return ""
	}
	var b strings.Builder
	pend := 0
	started := false
	for p.pos < p.n {
		ls := p.pos
		sp := ls
		for sp < p.n && p.s[sp] == ' ' {
			sp++
		}
		eol := sp
		for eol < p.n && p.s[eol] != '\n' {
			eol++
		}
		if sp == eol {
			pend++
			if eol < p.n {
				p.pos = eol + 1
			} else {
				p.pos = eol
			}
			continue
		}
		if sp-ls < cind {
			break
		}
		if started {
			if !folded {
				for k := 0; k <= pend; k++ {
					b.WriteByte('\n')
				}
			} else if pend == 0 {
				b.WriteByte(' ')
			} else {
				for k := 0; k < pend; k++ {
					b.WriteByte('\n')
				}
			}
		} else {
			for k := 0; k < pend; k++ {
				b.WriteByte('\n')
			}
			started = true
		}
		pend = 0
		b.WriteString(p.s[ls+cind : eol])
		if eol < p.n {
			p.pos = eol + 1
		} else {
			p.pos = eol
		}
	}
	if started {
		b.WriteByte('\n')
	}
	return b.String()
}

func (p *yamlParser) parseBlock(minIndent int) *valNode {
	p.skipBlanks()
	if p.pos >= p.n {
		return &valNode{kind: vNull}
	}
	ind, at := p.lineIndent()
	if ind < minIndent {
		return &valNode{kind: vNull}
	}
	if p.s[at] == '-' && (at+1 >= p.n || p.s[at+1] == ' ' || p.s[at+1] == '\n') {
		return p.parseBlockSeq(ind)
	}
	return p.parseBlockMap(ind)
}

func (p *yamlParser) parseBlockSeq(seqIndent int) *valNode {
	var items []*valNode
	for {
		p.skipBlanks()
		if p.pos >= p.n {
			break
		}
		ind, at := p.lineIndent()
		if ind != seqIndent || p.s[at] != '-' || (at+1 < p.n && p.s[at+1] != ' ' && p.s[at+1] != '\n') {
			break
		}
		p.pos = at + 1
		for p.pos < p.n && p.s[p.pos] == ' ' {
			p.pos++
		}
		if p.pos < p.n && p.s[p.pos] == '\n' {
			p.pos++
			items = append(items, p.parseBlock(seqIndent+1))
			continue
		}
		// compact mapping inside sequence item?
		itemCol := p.pos - (at - ind)
		if p.lineHasColon(p.pos) {
			items = append(items, p.parseBlockMapInlineFirst(itemCol))
		} else {
			items = append(items, p.parseInlineValue(seqIndent))
		}
	}
	return &valNode{kind: vSeq, seq: items}
}

func (p *yamlParser) lineHasColon(i int) bool {
	for i < p.n && p.s[i] != '\n' {
		if p.s[i] == ':' && (i+1 >= p.n || p.s[i+1] == ' ' || p.s[i+1] == '\t' || p.s[i+1] == '\n') {
			return true
		}
		if p.s[i] == '"' || p.s[i] == '\'' || p.s[i] == '[' || p.s[i] == '{' {
			return false
		}
		i++
	}
	return false
}

func (p *yamlParser) parseBlockMap(mapIndent int) *valNode {
	m := newMap()
	for {
		p.skipBlanks()
		if p.pos >= p.n {
			break
		}
		ind, at := p.lineIndent()
		if ind != mapIndent {
			break
		}
		p.pos = at
		p.parseMapEntry(m, mapIndent)
	}
	return m
}

func (p *yamlParser) parseBlockMapInlineFirst(mapIndent int) *valNode {
	m := newMap()
	p.parseMapEntry(m, mapIndent)
	for {
		p.skipBlanks()
		if p.pos >= p.n {
			break
		}
		ind, at := p.lineIndent()
		if ind != mapIndent {
			break
		}
		p.pos = at
		p.parseMapEntry(m, mapIndent)
	}
	return m
}

func (p *yamlParser) parseMapEntry(m *valNode, mapIndent int) {
	st := p.pos
	for p.pos < p.n && p.s[p.pos] != ':' && p.s[p.pos] != '\n' {
		p.pos++
	}
	k := strings.TrimSpace(p.s[st:p.pos])
	if p.pos < p.n && p.s[p.pos] == ':' {
		p.pos++
	}
	for p.pos < p.n && (p.s[p.pos] == ' ' || p.s[p.pos] == '\t') {
		p.pos++
	}
	anchor := ""
	if p.pos < p.n && p.s[p.pos] == '&' {
		p.pos++
		as := p.pos
		for p.pos < p.n && p.s[p.pos] != ' ' && p.s[p.pos] != '\t' && p.s[p.pos] != '\n' {
			p.pos++
		}
		anchor = p.s[as:p.pos]
		for p.pos < p.n && (p.s[p.pos] == ' ' || p.s[p.pos] == '\t') {
			p.pos++
		}
	}
	var val *valNode
	if p.pos >= p.n || p.s[p.pos] == '\n' {
		if p.pos < p.n {
			p.pos++
		}
		p.skipBlanks()
		if p.pos < p.n {
			nind, nat := p.lineIndent()
			if nind > mapIndent {
				val = p.parseBlock(nind)
			} else if nind == mapIndent && p.s[nat] == '-' && (nat+1 >= p.n || p.s[nat+1] == ' ' || p.s[nat+1] == '\n') {
				val = p.parseBlockSeq(mapIndent)
			} else {
				val = &valNode{kind: vNull}
			}
		} else {
			val = &valNode{kind: vNull}
		}
	} else {
		val = p.parseInlineValue(mapIndent)
	}
	if anchor != "" {
		p.anchors[anchor] = val
	}
	m.set(k, val)
}

func (p *yamlParser) parseInlineValue(parentIndent int) *valNode {
	c := p.s[p.pos]
	var v *valNode
	switch c {
	case '|':
		return &valNode{kind: vStr, s: p.parseBlockScalar(parentIndent, false)}
	case '>':
		return &valNode{kind: vStr, s: p.parseBlockScalar(parentIndent, true)}
	case '*':
		p.pos++
		st := p.pos
		for p.pos < p.n && p.s[p.pos] != ' ' && p.s[p.pos] != '\t' && p.s[p.pos] != '\n' {
			p.pos++
		}
		v = p.anchors[p.s[st:p.pos]]
	case '[':
		v = p.parseFlowVal()
	case '{':
		v = p.parseFlowVal()
	case '"':
		v = &valNode{kind: vStr, s: p.parseDQuote()}
	case '\'':
		v = &valNode{kind: vStr, s: p.parseSQuote()}
	default:
		st := p.pos
		for p.pos < p.n && p.s[p.pos] != '\n' {
			p.pos++
		}
		v = resolveYAMLScalar(strings.TrimSpace(p.s[st:p.pos]))
	}
	for p.pos < p.n && p.s[p.pos] != '\n' {
		p.pos++
	}
	if p.pos < p.n {
		p.pos++
	}
	return v
}

// ---------- TOML 1.0 Parser (self-contained Go) ----------

type tomlParser struct {
	s   string
	pos int
	n   int
}

func (p *tomlParser) skipWS() {
	for p.pos < p.n && (p.s[p.pos] == ' ' || p.s[p.pos] == '\t') {
		p.pos++
	}
}

func (p *tomlParser) skipLineWSAndComments() {
	for p.pos < p.n {
		c := p.s[p.pos]
		if c == ' ' || c == '\t' || c == '\n' || c == '\r' {
			p.pos++
			continue
		}
		if c == '#' {
			for p.pos < p.n && p.s[p.pos] != '\n' {
				p.pos++
			}
			continue
		}
		break
	}
}

func (p *tomlParser) parseBasicStr(ml bool) string {
	if ml {
		p.pos += 3
		if p.pos < p.n && p.s[p.pos] == '\n' {
			p.pos++
		}
	} else {
		p.pos++
	}
	var b strings.Builder
	start := p.pos
	for p.pos < p.n {
		c := p.s[p.pos]
		if c == '"' {
			if !ml {
				b.WriteString(p.s[start:p.pos])
				p.pos++
				return b.String()
			}
			if p.pos+2 < p.n && p.s[p.pos+1] == '"' && p.s[p.pos+2] == '"' {
				b.WriteString(p.s[start:p.pos])
				p.pos += 3
				return b.String()
			}
		}
		if c == '\\' {
			b.WriteString(p.s[start:p.pos])
			p.pos++
			if p.pos < p.n {
				e := p.s[p.pos]
				p.pos++
				switch e {
				case 'n':
					b.WriteByte('\n')
				case 't':
					b.WriteByte('\t')
				case 'r':
					b.WriteByte('\r')
				case '"':
					b.WriteByte('"')
				case '\\':
					b.WriteByte('\\')
				default:
					b.WriteByte(e)
				}
			}
			start = p.pos
			continue
		}
		p.pos++
	}
	return b.String()
}

func (p *tomlParser) parseLiteralStr(ml bool) string {
	if ml {
		p.pos += 3
		if p.pos < p.n && p.s[p.pos] == '\n' {
			p.pos++
		}
		st := p.pos
		for p.pos+2 < p.n {
			if p.s[p.pos] == '\'' && p.s[p.pos+1] == '\'' && p.s[p.pos+2] == '\'' {
				res := p.s[st:p.pos]
				p.pos += 3
				return res
			}
			p.pos++
		}
		return p.s[st:]
	}
	p.pos++
	st := p.pos
	for p.pos < p.n && p.s[p.pos] != '\'' {
		p.pos++
	}
	res := p.s[st:p.pos]
	if p.pos < p.n {
		p.pos++
	}
	return res
}

func (p *tomlParser) parseKeyPath() []string {
	var path []string
	for {
		p.skipWS()
		var k string
		if p.s[p.pos] == '"' {
			k = p.parseBasicStr(false)
		} else if p.s[p.pos] == '\'' {
			k = p.parseLiteralStr(false)
		} else {
			st := p.pos
			for p.pos < p.n {
				c := p.s[p.pos]
				if (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_' || c == '-' {
					p.pos++
				} else {
					break
				}
			}
			k = p.s[st:p.pos]
		}
		path = append(path, k)
		p.skipWS()
		if p.pos < p.n && p.s[p.pos] == '.' {
			p.pos++
			continue
		}
		break
	}
	return path
}

func normalizeTOMLDT(s string) string {
	dot := strings.IndexByte(s, '.')
	if dot < 0 {
		return s
	}
	end := dot + 1
	for end < len(s) && s[end] >= '0' && s[end] <= '9' {
		end++
	}
	frac := strings.TrimRight(s[dot+1:end], "0")
	if frac == "" {
		return s[:dot] + s[end:]
	}
	return s[:dot+1] + frac + s[end:]
}

func (p *tomlParser) parseValue() *valNode {
	p.skipWS()
	c := p.s[p.pos]
	if c == '"' {
		ml := p.pos+2 < p.n && p.s[p.pos+1] == '"' && p.s[p.pos+2] == '"'
		return &valNode{kind: vStr, s: p.parseBasicStr(ml)}
	}
	if c == '\'' {
		ml := p.pos+2 < p.n && p.s[p.pos+1] == '\'' && p.s[p.pos+2] == '\''
		return &valNode{kind: vStr, s: p.parseLiteralStr(ml)}
	}
	if c == '[' {
		p.pos++
		var items []*valNode
		for {
			p.skipLineWSAndComments()
			if p.pos >= p.n || p.s[p.pos] == ']' {
				if p.pos < p.n {
					p.pos++
				}
				return &valNode{kind: vSeq, seq: items}
			}
			items = append(items, p.parseValue())
			p.skipLineWSAndComments()
			if p.pos < p.n && p.s[p.pos] == ',' {
				p.pos++
			}
		}
	}
	if c == '{' {
		p.pos++
		m := newMap()
		for {
			p.skipWS()
			if p.pos >= p.n || p.s[p.pos] == '}' {
				if p.pos < p.n {
					p.pos++
				}
				return m
			}
			kp := p.parseKeyPath()
			p.skipWS()
			if p.pos < p.n && p.s[p.pos] == '=' {
				p.pos++
			}
			v := p.parseValue()
			insertDotted(m, kp, v)
			p.skipWS()
			if p.pos < p.n && p.s[p.pos] == ',' {
				p.pos++
			}
		}
	}
	st := p.pos
	for p.pos < p.n {
		ch := p.s[p.pos]
		if ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r' || ch == ',' || ch == ']' || ch == '}' || ch == '#' {
			break
		}
		p.pos++
	}
	tok := p.s[st:p.pos]
	if tok == "true" {
		return &valNode{kind: vBool, b: true}
	}
	if tok == "false" {
		return &valNode{kind: vBool, b: false}
	}
	if (len(tok) >= 10 && tok[4] == '-' && tok[7] == '-') || (len(tok) >= 8 && tok[2] == ':' && tok[5] == ':') {
		return &valNode{kind: vDateTime, s: normalizeTOMLDT(tok)}
	}
	clean := strings.ReplaceAll(tok, "_", "")
	if strings.HasPrefix(clean, "0x") {
		iv, _ := strconv.ParseInt(clean[2:], 16, 64)
		return &valNode{kind: vInt, i: iv}
	}
	if strings.HasPrefix(clean, "0o") {
		iv, _ := strconv.ParseInt(clean[2:], 8, 64)
		return &valNode{kind: vInt, i: iv}
	}
	if strings.HasPrefix(clean, "0b") {
		iv, _ := strconv.ParseInt(clean[2:], 2, 64)
		return &valNode{kind: vInt, i: iv}
	}
	if strings.ContainsAny(clean, ".eE") {
		fv, _ := strconv.ParseFloat(clean, 64)
		return &valNode{kind: vFloat, f: fv}
	}
	iv, _ := strconv.ParseInt(clean, 10, 64)
	return &valNode{kind: vInt, i: iv}
}

func insertDotted(cur *valNode, path []string, v *valNode) {
	for i := 0; i < len(path)-1; i++ {
		next := cur.get(path[i])
		if next == nil {
			next = newMap()
			cur.set(path[i], next)
		}
		cur = next
	}
	cur.set(path[len(path)-1], v)
}

func parseTOMLGo(src string) *valNode {
	p := &tomlParser{s: src, n: len(src)}
	root := newMap()
	cur := root
	for {
		p.skipLineWSAndComments()
		if p.pos >= p.n {
			break
		}
		if p.s[p.pos] == '[' {
			isAOT := p.pos+1 < p.n && p.s[p.pos+1] == '['
			if isAOT {
				p.pos += 2
			} else {
				p.pos++
			}
			hp := p.parseKeyPath()
			p.skipWS()
			if isAOT {
				p.pos += 2
			} else {
				p.pos++
			}
			t := root
			for i := 0; i < len(hp)-1; i++ {
				nxt := t.get(hp[i])
				if nxt == nil {
					nxt = newMap()
					t.set(hp[i], nxt)
				} else if nxt.kind == vSeq {
					nxt = nxt.seq[len(nxt.seq)-1]
				}
				t = nxt
			}
			last := hp[len(hp)-1]
			if isAOT {
				arr := t.get(last)
				if arr == nil {
					arr = &valNode{kind: vSeq}
					t.set(last, arr)
				}
				elem := newMap()
				arr.seq = append(arr.seq, elem)
				cur = elem
			} else {
				nxt := t.get(last)
				if nxt == nil {
					nxt = newMap()
					t.set(last, nxt)
				}
				cur = nxt
			}
			continue
		}
		kp := p.parseKeyPath()
		p.skipWS()
		if p.pos < p.n && p.s[p.pos] == '=' {
			p.pos++
		}
		v := p.parseValue()
		insertDotted(cur, kp, v)
	}
	return root
}

// ---------- Markdown to HTML (self-contained Go) ----------

func escapeHTML(b *bytes.Buffer, s string) {
	start := 0
	for i := 0; i < len(s); i++ {
		var rep string
		switch s[i] {
		case '&':
			rep = "&amp;"
		case '<':
			rep = "&lt;"
		case '>':
			rep = "&gt;"
		case '"':
			rep = "&quot;"
		case '\'':
			rep = "&#39;"
		default:
			continue
		}
		if i > start {
			b.WriteString(s[start:i])
		}
		b.WriteString(rep)
		start = i + 1
	}
	if start < len(s) {
		b.WriteString(s[start:])
	}
}

func decodeEntity(s string, pos int) (string, int) {
	if pos+2 >= len(s) {
		return "", pos
	}
	if s[pos+1] == '#' {
		hex := s[pos+2] == 'x' || s[pos+2] == 'X'
		j := pos + 2
		if hex {
			j++
		}
		st := j
		for j < len(s) && s[j] != ';' && j-st < 8 {
			j++
		}
		if j < len(s) && s[j] == ';' && j > st {
			base := 10
			if hex {
				base = 16
			}
			if cp, err := strconv.ParseInt(s[st:j], base, 32); err == nil && cp > 0 && cp <= 0x10FFFF {
				return string(rune(cp)), j + 1
			}
		}
		return "", pos
	}
	j := pos + 1
	for j < len(s) && s[j] != ';' && j-pos < 32 {
		j++
	}
	if j < len(s) && s[j] == ';' {
		switch s[pos+1 : j] {
		case "amp", "AMP":
			return "&", j + 1
		case "lt", "LT":
			return "<", j + 1
		case "gt", "GT":
			return ">", j + 1
		case "quot", "QUOT":
			return "\"", j + 1
		case "apos":
			return "'", j + 1
		case "mdash":
			return "\u2014", j + 1
		case "ndash":
			return "\u2013", j + 1
		}
	}
	return "", pos
}

type mdRef struct{ url, title string }

func renderInlineGo(b *bytes.Buffer, s string, refs map[string]mdRef) {
	n := len(s)
	i := 0
	for i < n {
		c := s[i]
		if c == '\\' && i+1 < n {
			nx := s[i+1]
			if strings.IndexByte("!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~", nx) >= 0 {
				escapeHTML(b, s[i+1:i+2])
				i += 2
				continue
			}
		}
		if c == '&' {
			if dec, nxt := decodeEntity(s, i); dec != "" {
				escapeHTML(b, dec)
				i = nxt
				continue
			}
			b.WriteString("&amp;")
			i++
			continue
		}
		if c == '`' {
			end := strings.IndexByte(s[i+1:], '`')
			if end >= 0 {
				b.WriteString("<code>")
				escapeHTML(b, s[i+1:i+1+end])
				b.WriteString("</code>")
				i = i + 2 + end
				continue
			}
		}
		if c == '*' && i+1 < n && s[i+1] == '*' {
			end := strings.Index(s[i+2:], "**")
			if end >= 0 {
				b.WriteString("<strong>")
				renderInlineGo(b, s[i+2:i+2+end], refs)
				b.WriteString("</strong>")
				i = i + 4 + end
				continue
			}
		}
		if c == '*' {
			end := strings.IndexByte(s[i+1:], '*')
			if end >= 0 {
				b.WriteString("<em>")
				renderInlineGo(b, s[i+1:i+1+end], refs)
				b.WriteString("</em>")
				i = i + 2 + end
				continue
			}
		}
		if c == '~' && i+1 < n && s[i+1] == '~' {
			end := strings.Index(s[i+2:], "~~")
			if end >= 0 {
				b.WriteString("<del>")
				renderInlineGo(b, s[i+2:i+2+end], refs)
				b.WriteString("</del>")
				i = i + 4 + end
				continue
			}
		}
		if c == '<' {
			if strings.HasPrefix(s[i+1:], "https://") || strings.HasPrefix(s[i+1:], "http://") {
				gt := strings.IndexByte(s[i+1:], '>')
				if gt > 0 {
					u := s[i+1 : i+1+gt]
					b.WriteString(`<a href="`)
					escapeHTML(b, u)
					b.WriteString(`">`)
					escapeHTML(b, u)
					b.WriteString(`</a>`)
					i = i + 2 + gt
					continue
				}
			}
			b.WriteString("&lt;")
			i++
			continue
		}
		if c == '!' && i+1 < n && s[i+1] == '[' {
			rb := strings.IndexByte(s[i+2:], ']')
			if rb >= 0 && i+2+rb+1 < n && s[i+2+rb+1] == '(' {
				rp := strings.IndexByte(s[i+2+rb+2:], ')')
				if rp >= 0 {
					alt := s[i+2 : i+2+rb]
					body := strings.TrimSpace(s[i+2+rb+2 : i+2+rb+2+rp])
					url, title := splitURLTitle(body)
					b.WriteString(`<img src="`)
					escapeHTML(b, url)
					b.WriteString(`" alt="`)
					escapeHTML(b, alt)
					b.WriteByte('"')
					if title != "" {
						b.WriteString(` title="`)
						escapeHTML(b, title)
						b.WriteByte('"')
					}
					b.WriteString(` />`)
					i = i + 2 + rb + 2 + rp + 1
					continue
				}
			}
		}
		if c == '[' {
			rb := strings.IndexByte(s[i+1:], ']')
			if rb >= 0 {
				lbl := s[i+1 : i+1+rb]
				after := i + 2 + rb
				if after < n && s[after] == '(' {
					rp := strings.IndexByte(s[after+1:], ')')
					if rp >= 0 {
						url, title := splitURLTitle(strings.TrimSpace(s[after+1 : after+1+rp]))
						b.WriteString(`<a href="`)
						escapeHTML(b, url)
						b.WriteByte('"')
						if title != "" {
							b.WriteString(` title="`)
							escapeHTML(b, title)
							b.WriteByte('"')
						}
						b.WriteByte('>')
						renderInlineGo(b, lbl, refs)
						b.WriteString(`</a>`)
						i = after + 2 + rp
						continue
					}
				} else if after < n && s[after] == '[' {
					rb2 := strings.IndexByte(s[after+1:], ']')
					if rb2 >= 0 {
						rk := strings.ToLower(strings.TrimSpace(s[after+1 : after+1+rb2]))
						if rf, ok := refs[rk]; ok {
							b.WriteString(`<a href="`)
							escapeHTML(b, rf.url)
							b.WriteByte('"')
							if rf.title != "" {
								b.WriteString(` title="`)
								escapeHTML(b, rf.title)
								b.WriteByte('"')
							}
							b.WriteByte('>')
							renderInlineGo(b, lbl, refs)
							b.WriteString(`</a>`)
							i = after + 2 + rb2
							continue
						}
					}
				}
			}
		}
		// bulk plain run
		j := i + 1
		for j < n {
			ch := s[j]
			if ch == '\\' || ch == '&' || ch == '`' || ch == '*' || ch == '~' || ch == '<' || ch == '>' || ch == '"' || ch == '\'' || ch == '!' || ch == '[' {
				break
			}
			j++
		}
		escapeHTML(b, s[i:j])
		i = j
	}
}

func splitURLTitle(body string) (string, string) {
	sp := strings.IndexByte(body, ' ')
	if sp < 0 {
		return body, ""
	}
	u := body[:sp]
	rest := strings.TrimSpace(body[sp+1:])
	if len(rest) >= 2 && rest[0] == '"' && rest[len(rest)-1] == '"' {
		return u, rest[1 : len(rest)-1]
	}
	return u, ""
}

func splitPipeRow(line string) []string {
	s := strings.TrimSpace(line)
	if strings.HasPrefix(s, "|") {
		s = s[1:]
	}
	if strings.HasSuffix(s, "|") {
		s = s[:len(s)-1]
	}
	parts := strings.Split(s, "|")
	for i := range parts {
		parts[i] = strings.TrimSpace(parts[i])
	}
	return parts
}

func renderMarkdownGo(src string) string {
	lines := strings.Split(src, "\n")
	if len(lines) > 0 && lines[len(lines)-1] == "" {
		lines = lines[:len(lines)-1]
	}
	refs := make(map[string]mdRef)
	kept := make([]string, 0, len(lines))
	for _, ln := range lines {
		if strings.HasPrefix(ln, "[") {
			if ci := strings.Index(ln, "]: "); ci > 1 {
				k := strings.ToLower(strings.TrimSpace(ln[1:ci]))
				u, t := splitURLTitle(strings.TrimSpace(ln[ci+3:]))
				refs[k] = mdRef{url: u, title: t}
				continue
			}
		}
		kept = append(kept, ln)
	}
	var b bytes.Buffer
	b.Grow(len(src) * 2)
	i := 0
	n := len(kept)
	for i < n {
		ln := kept[i]
		tr := strings.TrimSpace(ln)
		if tr == "" {
			i++
			continue
		}
		if tr == "---" {
			b.WriteString("<hr />\n")
			i++
			continue
		}
		if strings.HasPrefix(tr, "#") {
			lvl := 0
			for lvl < len(tr) && tr[lvl] == '#' {
				lvl++
			}
			if lvl >= 1 && lvl <= 6 && (lvl == len(tr) || tr[lvl] == ' ') {
				content := strings.TrimSpace(tr[lvl:])
				b.WriteString("<h")
				b.WriteByte(byte('0' + lvl))
				b.WriteByte('>')
				renderInlineGo(&b, content, refs)
				b.WriteString("</h")
				b.WriteByte(byte('0' + lvl))
				b.WriteString(">\n")
				i++
				continue
			}
		}
		if strings.HasPrefix(tr, "```") {
			lang := strings.TrimSpace(tr[3:])
			b.WriteString("<pre><code")
			if lang != "" {
				b.WriteString(` class="language-`)
				escapeHTML(&b, lang)
				b.WriteByte('"')
			}
			b.WriteByte('>')
			i++
			for i < n && strings.TrimSpace(kept[i]) != "```" {
				escapeHTML(&b, kept[i])
				b.WriteByte('\n')
				i++
			}
			if i < n {
				i++
			}
			b.WriteString("</code></pre>\n")
			continue
		}
		if strings.HasPrefix(tr, "> ") {
			b.WriteString("<blockquote>\n<p>")
			renderInlineGo(&b, tr[2:], refs)
			b.WriteString("</p>\n</blockquote>\n")
			i++
			continue
		}
		if strings.HasPrefix(tr, "|") && i+1 < n && strings.HasPrefix(strings.TrimSpace(kept[i+1]), "|") {
			hdr := splitPipeRow(tr)
			dels := splitPipeRow(kept[i+1])
			aligns := make([]string, len(dels))
			for k, d := range dels {
				l := strings.HasPrefix(d, ":")
				r := strings.HasSuffix(d, ":")
				if l && r {
					aligns[k] = ` align="center"`
				} else if l {
					aligns[k] = ` align="left"`
				} else if r {
					aligns[k] = ` align="right"`
				}
			}
			b.WriteString("<table>\n<thead>\n<tr>\n")
			for k, c := range hdr {
				b.WriteString("<th")
				if k < len(aligns) {
					b.WriteString(aligns[k])
				}
				b.WriteByte('>')
				renderInlineGo(&b, c, refs)
				b.WriteString("</th>\n")
			}
			b.WriteString("</tr>\n</thead>\n<tbody>\n")
			i += 2
			for i < n && strings.HasPrefix(strings.TrimSpace(kept[i]), "|") {
				cells := splitPipeRow(kept[i])
				b.WriteString("<tr>\n")
				for k := 0; k < len(aligns); k++ {
					b.WriteString("<td")
					b.WriteString(aligns[k])
					b.WriteByte('>')
					if k < len(cells) {
						renderInlineGo(&b, cells[k], refs)
					}
					b.WriteString("</td>\n")
				}
				b.WriteString("</tr>\n")
				i++
			}
			b.WriteString("</tbody>\n</table>\n")
			continue
		}
		if strings.HasPrefix(ln, "- ") {
			b.WriteString("<ul>\n")
			for i < n && strings.HasPrefix(kept[i], "- ") {
				item := kept[i][2:]
				cb := ""
				if strings.HasPrefix(item, "[x] ") || strings.HasPrefix(item, "[X] ") {
					cb = `<input type="checkbox" checked="" disabled="" /> `
					item = item[4:]
				} else if strings.HasPrefix(item, "[ ] ") {
					cb = `<input type="checkbox" disabled="" /> `
					item = item[4:]
				}
				b.WriteString("<li>")
				b.WriteString(cb)
				renderInlineGo(&b, item, refs)
				i++
				if i < n && strings.HasPrefix(kept[i], "  - ") {
					b.WriteString("\n<ul>\n")
					for i < n && strings.HasPrefix(kept[i], "  - ") {
						b.WriteString("<li>")
						renderInlineGo(&b, kept[i][4:], refs)
						b.WriteString("</li>\n")
						i++
					}
					b.WriteString("</ul>\n")
				}
				b.WriteString("</li>\n")
			}
			b.WriteString("</ul>\n")
			continue
		}
		// Paragraph
		b.WriteString("<p>")
		first := true
		for i < n && strings.TrimSpace(kept[i]) != "" {
			if !first {
				b.WriteByte('\n')
			}
			renderInlineGo(&b, strings.TrimSpace(kept[i]), refs)
			first = false
			i++
		}
		b.WriteString("</p>\n")
	}
	return b.String()
}

func textSample(s string) string {
	n := len(s)
	var hex bytes.Buffer
	const digits = "0123456789abcdef"
	for k := 0; k < 64 && n > 0; k++ {
		c := s[(k*n)/64]
		hex.WriteByte(digits[c>>4])
		hex.WriteByte(digits[c&15])
	}
	return fmt.Sprintf("%s:%d", hex.String(), n)
}

func main() {
	if len(os.Args) < 3 {
		fmt.Fprintln(os.Stderr, "usage: baseline WORKLOAD INPUT [VERIFY_OUT]")
		os.Exit(2)
	}
	work := os.Args[1]
	inPath := os.Args[2]
	verify := ""
	if len(os.Args) >= 4 {
		verify = os.Args[3]
	}
	raw, err := os.ReadFile(inPath)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	switch work {
	case "yaml":
		src := string(raw)
		t0 := time.Now()
		p := &yamlParser{s: src, n: len(src), anchors: make(map[string]*valNode)}
		doc := p.parseBlock(0)
		dt := time.Since(t0).Microseconds()
		services := doc.get("services").seq
		acc := int64(0)
		for i := 0; i < len(services); i += 32 {
			it := services[i]
			acc += int64(len(it.get("name").s)) + it.get("replicas").i + int64(len(it.get("deploy_script").s))
		}
		if verify != "" {
			var b bytes.Buffer
			b.Grow(len(raw))
			dumpVal(&b, doc)
			_ = os.WriteFile(verify, b.Bytes(), 0644)
		}
		fmt.Printf("yaml:%d:%d %d\n", len(services), acc, dt)
	case "toml":
		src := string(raw)
		t0 := time.Now()
		doc := parseTOMLGo(src)
		dt := time.Since(t0).Microseconds()
		pkgs := doc.get("packages").seq
		acc := int64(0)
		for i := 0; i < len(pkgs); i += 32 {
			it := pkgs[i]
			acc += int64(len(it.get("name").s)) + int64(len(it.get("notes").s)) + (it.get("max_items").i % 10000)
		}
		if verify != "" {
			var b bytes.Buffer
			b.Grow(len(raw))
			dumpVal(&b, doc)
			_ = os.WriteFile(verify, b.Bytes(), 0644)
		}
		fmt.Printf("toml:%d:%d %d\n", len(pkgs), acc, dt)
	case "xml":
		t0 := time.Now()
		root, err := parseXMLGo(raw)
		if err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		dt := time.Since(t0).Microseconds()
		var kids []*xmlElem
		for _, ch := range root.children {
			if !ch.isText {
				kids = append(kids, ch.elem)
			}
		}
		acc := 0
		for i := 0; i < len(kids); i += 32 {
			el := kids[i]
			acc += len(el.attrs) + xmlElemCount(el) + xmlTextLen(el)
		}
		if verify != "" {
			var b bytes.Buffer
			b.Grow(len(raw))
			dumpXMLElem(&b, root)
			_ = os.WriteFile(verify, b.Bytes(), 0644)
		}
		fmt.Printf("xml:%d:%d %d\n", len(kids), acc, dt)
	case "markdown":
		src := string(raw)
		t0 := time.Now()
		html := renderMarkdownGo(src)
		dt := time.Since(t0).Microseconds()
		if verify != "" {
			_ = os.WriteFile(verify, []byte(html), 0644)
		}
		fmt.Printf("%s %d\n", textSample(html), dt)
	default:
		fmt.Fprintln(os.Stderr, "unknown workload:", work)
		os.Exit(2)
	}
}
