package main

import (
	"bytes"
	"fmt"
	"io"
	"math"
	"math/bits"
	"os"
	"os/exec"
	"path/filepath"
	"plugin"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
)

// ============================================================================
// 1. ASCII Tables & Hashing
// ============================================================================

var (
	isWS    [256]bool
	isDelim [256]bool
)

func init() {
	for _, c := range []byte{' ', '\t', '\n', '\r', '\v', '\f'} {
		isWS[c] = true
		isDelim[c] = true
	}
	for _, c := range []byte{'(', ')', ';', '"', '\''} {
		isDelim[c] = true
	}
}

func fnv1aBytes(b []byte) uint64 {
	var h uint64 = 14695981039346656037
	for _, c := range b {
		h ^= uint64(c)
		h *= 1099511628211
	}
	return h
}

func fnv1aString(s string) uint64 {
	var h uint64 = 14695981039346656037
	for i := 0; i < len(s); i++ {
		h ^= uint64(s[i])
		h *= 1099511628211
	}
	return h
}

func splitmix64(x uint64) uint64 {
	x += 0x9e3779b97f4a7c15
	x = (x ^ (x >> 30)) * 0xbf58476d1ce4e5b9
	x = (x ^ (x >> 27)) * 0x94d049bb133111eb
	return x ^ (x >> 31)
}

func die(format string, args ...any) {
	fmt.Fprintf(os.Stderr, "mini_alien: error: "+format+"\n", args...)
	os.Exit(1)
}

func dieMsg(op, msg string) {
	fmt.Fprintf(os.Stderr, "mini_alien: error: %s %s\n", op, msg)
	os.Exit(1)
}

func readFileInto(path string, buf []byte) []byte {
	f, err := os.Open(path)
	if err != nil {
		die("cannot open '%s': %v", path, err)
	}
	defer f.Close()
	fi, err := f.Stat()
	if err != nil {
		die("cannot stat '%s': %v", path, err)
	}
	sz := int(fi.Size())
	if cap(buf) < sz {
		buf = make([]byte, sz)
	} else {
		buf = buf[:sz]
	}
	if sz > 0 {
		if _, err := io.ReadFull(f, buf); err != nil {
			die("cannot read '%s': %v", path, err)
		}
	}
	return buf
}

// ============================================================================
// 2. Pointer-Free Symbol Interner
// ============================================================================

type SymID uint32

const (
	symT          SymID = 0
	symQuote      SymID = 1
	symDot        SymID = 2
	symDefun      SymID = 3
	symDefunLocal SymID = 4
	symDefvar     SymID = 5
	symDef        SymID = 6
	symDefLocal   SymID = 7
)

const (
	symFlagBuiltin uint8 = 1 << 0
	symFlagSpecial uint8 = 1 << 1
	symFlagDefun   uint8 = 1 << 2
	symFlagGlobal  uint8 = 1 << 3
	symFlagConst   uint8 = 1 << 4
)

type SpecialKind uint8

const (
	spNone SpecialKind = iota
	spQuote
	spIf
	spLet
	spLetStar
	spAnd
	spOr
	spCond
	spCase
	spLambda
	spProgn
	spSetq
	spWhile
	spCatchReturn
	spReturnVal
	spValues
	spMvLet
	spDefun
	spDefunLocal
	spDefvar
	spExport
	spStruct
)

type SymInfo struct {
	nameOff    uint32
	nameLen    uint32
	hash       uint64
	flags      uint8
	special    SpecialKind
	arity      int32
	boundCount uint32
}

type SymTable struct {
	entries []SymInfo
	nameBuf []byte
	buckets []int32 // SymID + 1; 0 means empty
}

func newSymTable(initCap int) *SymTable {
	capPow2 := 1024
	for capPow2 < initCap {
		capPow2 <<= 1
	}
	st := &SymTable{
		entries: make([]SymInfo, 0, capPow2/2),
		nameBuf: make([]byte, 0, capPow2*8),
		buckets: make([]int32, capPow2),
	}
	st.initCore()
	return st
}

func (st *SymTable) initCore() {
	st.internString("t")
	st.internString("quote")
	st.internString(".")
	st.internString("defun")
	st.internString("defun-local")
	st.internString("defvar")
	st.internString("def")
	st.internString("def-")
}

func (st *SymTable) reset() {
	st.entries = st.entries[:0]
	st.nameBuf = st.nameBuf[:0]
	clear(st.buckets)
	st.initCore()
}

func (st *SymTable) grow() {
	ncap := len(st.buckets) * 2
	nb := make([]int32, ncap)
	mask := uint64(ncap - 1)
	for i := range st.entries {
		idx := st.entries[i].hash & mask
		for nb[idx] != 0 {
			idx = (idx + 1) & mask
		}
		nb[idx] = int32(i + 1)
	}
	st.buckets = nb
}

func (st *SymTable) internLowerBytes(b []byte, h uint64) SymID {
	if (len(st.entries)+1)*10 >= len(st.buckets)*7 {
		st.grow()
	}
	mask := uint64(len(st.buckets) - 1)
	idx := h & mask
	n := uint32(len(b))
	for {
		slot := st.buckets[idx]
		if slot == 0 {
			break
		}
		id := SymID(slot - 1)
		e := &st.entries[id]
		if e.hash == h && e.nameLen == n && bytes.Equal(st.nameBuf[e.nameOff:e.nameOff+n], b) {
			return id
		}
		idx = (idx + 1) & mask
	}
	id := SymID(len(st.entries))
	off := uint32(len(st.nameBuf))
	st.nameBuf = append(st.nameBuf, b...)
	st.entries = append(st.entries, SymInfo{
		nameOff: off,
		nameLen: n,
		hash:    h,
		arity:   -1,
	})
	st.buckets[idx] = int32(id + 1)
	return id
}

func (st *SymTable) internString(s string) SymID {
	b := []byte(s)
	return st.internLowerBytes(b, fnv1aBytes(b))
}

func (st *SymTable) name(id SymID) string {
	e := &st.entries[id]
	return string(st.nameBuf[e.nameOff : e.nameOff+e.nameLen])
}

// ============================================================================
// 3. Flat Pointer-Free Arena AST & Single-Pass S-Expression Parser
// ============================================================================

type NodeKind uint8

const (
	nodeNil NodeKind = iota
	nodeInt
	nodeBigInt
	nodeStr
	nodeSym
	nodeList   // children[val : val+cnt]
	nodeDotted // children[val : val+cnt], tail = children[val+cnt]
	nodeVec    // children[val : val+cnt]
)

type ASTNode struct {
	kind NodeKind
	cnt  uint32 // element count for List/Dotted/Vec; index into strs for Str/BigInt
	val  int64  // Int value; SymID; or start offset in children[]
}

type parseFrame struct {
	kind    uint8 // 0=top, 1=list, 2=vec
	itemOff int
	quotes  uint32
}

type Parser struct {
	syms         *SymTable
	nodes        []ASTNode
	children     []uint32
	strs         []string
	frames       []parseFrame
	itemStack    []uint32
	strScratch   []byte
	lowerScratch []byte
}

func newParser(syms *SymTable) *Parser {
	return &Parser{
		syms:         syms,
		nodes:        make([]ASTNode, 0, 16384),
		children:     make([]uint32, 0, 16384),
		strs:         make([]string, 0, 1024),
		frames:       make([]parseFrame, 0, 64),
		itemStack:    make([]uint32, 0, 2048),
		strScratch:   make([]byte, 0, 256),
		lowerScratch: make([]byte, 0, 128),
	}
}

func (p *Parser) reset() {
	p.nodes = p.nodes[:0]
	p.children = p.children[:0]
	p.strs = p.strs[:0]
	p.frames = p.frames[:0]
	p.itemStack = p.itemStack[:0]
}

func (p *Parser) addNode(n ASTNode) uint32 {
	id := uint32(len(p.nodes))
	p.nodes = append(p.nodes, n)
	return id
}

func (p *Parser) wrapQuotes(nodeID uint32, quotes uint32) uint32 {
	for q := uint32(0); q < quotes; q++ {
		qSym := p.addNode(ASTNode{kind: nodeSym, val: int64(symQuote)})
		off := int64(len(p.children))
		p.children = append(p.children, qSym, nodeID)
		nodeID = p.addNode(ASTNode{kind: nodeList, cnt: 2, val: off})
	}
	return nodeID
}

func (p *Parser) closeFrame(kind uint8, items []uint32) uint32 {
	if kind == 2 { // vector
		off := int64(len(p.children))
		p.children = append(p.children, items...)
		return p.addNode(ASTNode{kind: nodeVec, cnt: uint32(len(items)), val: off})
	}
	// list
	n := len(items)
	if n == 0 {
		return p.addNode(ASTNode{kind: nodeNil})
	}
	if n >= 3 {
		pen := p.nodes[items[n-2]]
		if pen.kind == nodeSym && SymID(pen.val) == symDot {
			tailID := items[n-1]
			prefix := items[:n-2]
			tailNode := p.nodes[tailID]
			switch tailNode.kind {
			case nodeNil:
				off := int64(len(p.children))
				p.children = append(p.children, prefix...)
				return p.addNode(ASTNode{kind: nodeList, cnt: uint32(len(prefix)), val: off})
			case nodeList:
				off := int64(len(p.children))
				p.children = append(p.children, prefix...)
				tOff := int(tailNode.val)
				p.children = append(p.children, p.children[tOff:tOff+int(tailNode.cnt)]...)
				return p.addNode(ASTNode{kind: nodeList, cnt: uint32(len(prefix)) + tailNode.cnt, val: off})
			case nodeDotted:
				off := int64(len(p.children))
				p.children = append(p.children, prefix...)
				tOff := int(tailNode.val)
				p.children = append(p.children, p.children[tOff:tOff+int(tailNode.cnt)+1]...)
				return p.addNode(ASTNode{kind: nodeDotted, cnt: uint32(len(prefix)) + tailNode.cnt, val: off})
			default:
				off := int64(len(p.children))
				p.children = append(p.children, prefix...)
				p.children = append(p.children, tailID)
				return p.addNode(ASTNode{kind: nodeDotted, cnt: uint32(len(prefix)), val: off})
			}
		}
	}
	off := int64(len(p.children))
	p.children = append(p.children, items...)
	return p.addNode(ASTNode{kind: nodeList, cnt: uint32(n), val: off})
}

func (p *Parser) parseAtom(src []byte, start, end int) uint32 {
	tok := src[start:end]
	tlen := len(tok)
	b0 := tok[0]

	// Integer fast path: optional '-' followed by 1+ ASCII digits.
	if (b0 >= '0' && b0 <= '9') || (b0 == '-' && tlen > 1 && tok[1] >= '0' && tok[1] <= '9') {
		neg := b0 == '-'
		dstart := 0
		if neg {
			dstart = 1
		}
		allDigits := true
		var limit uint64 = math.MaxInt64
		if neg {
			limit = uint64(math.MaxInt64) + 1
		}
		var mag uint64
		overflow := false
		for k := dstart; k < tlen; k++ {
			c := tok[k]
			if c < '0' || c > '9' {
				allDigits = false
				break
			}
			if !overflow {
				d := uint64(c - '0')
				if mag > (limit-d)/10 {
					overflow = true
				} else {
					mag = mag*10 + d
				}
			}
		}
		if allDigits {
			if overflow {
				idx := uint32(len(p.strs))
				p.strs = append(p.strs, string(tok))
				return p.addNode(ASTNode{kind: nodeBigInt, cnt: idx})
			}
			var iv int64
			if !neg {
				iv = int64(mag)
			} else if mag == uint64(math.MaxInt64)+1 {
				iv = math.MinInt64
			} else {
				iv = -int64(mag)
			}
			return p.addNode(ASTNode{kind: nodeInt, val: iv})
		}
	}

	// Fast path: hash directly when already lowercase (99%+ of symbols).
	var h uint64 = 14695981039346656037
	hasUpper := false
	for i := 0; i < tlen; i++ {
		c := tok[i]
		if c >= 'A' && c <= 'Z' {
			hasUpper = true
			break
		}
		h ^= uint64(c)
		h *= 1099511628211
	}
	if !hasUpper {
		if tlen == 3 && tok[0] == 'n' && tok[1] == 'i' && tok[2] == 'l' {
			return p.addNode(ASTNode{kind: nodeNil})
		}
		id := p.syms.internLowerBytes(tok, h)
		return p.addNode(ASTNode{kind: nodeSym, val: int64(id)})
	}

	// Slow path: lowercase into stack buffer and hash.
	var stackBuf [128]byte
	var low []byte
	if tlen <= len(stackBuf) {
		low = stackBuf[:tlen]
	} else {
		if cap(p.lowerScratch) < tlen {
			p.lowerScratch = make([]byte, tlen)
		}
		low = p.lowerScratch[:tlen]
	}
	h = 14695981039346656037
	for i := 0; i < tlen; i++ {
		c := tok[i]
		if c >= 'A' && c <= 'Z' {
			c += 'a' - 'A'
		}
		low[i] = c
		h ^= uint64(c)
		h *= 1099511628211
	}
	if tlen == 3 && low[0] == 'n' && low[1] == 'i' && low[2] == 'l' {
		return p.addNode(ASTNode{kind: nodeNil})
	}
	id := p.syms.internLowerBytes(low, h)
	return p.addNode(ASTNode{kind: nodeSym, val: int64(id)})
}

func (p *Parser) parseAll(src []byte) []uint32 {
	p.reset()
	est := len(src)/5 + 64
	if cap(p.nodes) < est {
		p.nodes = make([]ASTNode, 0, est)
	}
	if cap(p.children) < est {
		p.children = make([]uint32, 0, est)
	}
	p.frames = append(p.frames, parseFrame{kind: 0, itemOff: 0, quotes: 0})

	n := len(src)
	pos := 0
	for pos < n {
		b := src[pos]
		if isWS[b] {
			pos++
			continue
		}
		if b == ';' {
			pos++
			for pos < n && src[pos] != '\n' {
				pos++
			}
			continue
		}
		if b == '\'' {
			p.frames[len(p.frames)-1].quotes++
			pos++
			continue
		}
		if b == '(' {
			p.frames = append(p.frames, parseFrame{kind: 1, itemOff: len(p.itemStack)})
			pos++
			continue
		}
		if b == '#' && pos+1 < n && src[pos+1] == '(' {
			p.frames = append(p.frames, parseFrame{kind: 2, itemOff: len(p.itemStack)})
			pos += 2
			continue
		}
		if b == ')' {
			if len(p.frames) <= 1 {
				die("unexpected ')' at offset %d", pos)
			}
			fr := p.frames[len(p.frames)-1]
			p.frames = p.frames[:len(p.frames)-1]
			if fr.quotes != 0 {
				die("dangling quote before ')' at offset %d", pos)
			}
			items := p.itemStack[fr.itemOff:]
			exprID := p.closeFrame(fr.kind, items)
			p.itemStack = p.itemStack[:fr.itemOff]
			parent := &p.frames[len(p.frames)-1]
			if parent.quotes > 0 {
				exprID = p.wrapQuotes(exprID, parent.quotes)
				parent.quotes = 0
			}
			p.itemStack = append(p.itemStack, exprID)
			pos++
			continue
		}
		if b == '"' {
			pos++
			start := pos
			hasEsc := false
			for pos < n {
				c := src[pos]
				if c == '"' {
					break
				}
				if c == '\\' {
					hasEsc = true
					break
				}
				pos++
			}
			var sval string
			if !hasEsc {
				if pos >= n {
					die("unterminated string literal")
				}
				sval = string(src[start:pos])
				pos++
			} else {
				p.strScratch = append(p.strScratch[:0], src[start:pos]...)
				closed := false
				for pos < n {
					c := src[pos]
					if c == '"' {
						pos++
						closed = true
						break
					}
					if c == '\\' && pos+1 < n {
						esc := src[pos+1]
						pos += 2
						switch esc {
						case 'n':
							p.strScratch = append(p.strScratch, '\n')
						case 't':
							p.strScratch = append(p.strScratch, '\t')
						case 'r':
							p.strScratch = append(p.strScratch, '\r')
						case '"':
							p.strScratch = append(p.strScratch, '"')
						case '\\':
							p.strScratch = append(p.strScratch, '\\')
						default:
							p.strScratch = append(p.strScratch, esc)
						}
					} else {
						p.strScratch = append(p.strScratch, c)
						pos++
					}
				}
				if !closed {
					die("unterminated string literal")
				}
				sval = string(p.strScratch)
			}
			idx := uint32(len(p.strs))
			p.strs = append(p.strs, sval)
			exprID := p.addNode(ASTNode{kind: nodeStr, cnt: idx})
			parent := &p.frames[len(p.frames)-1]
			if parent.quotes > 0 {
				exprID = p.wrapQuotes(exprID, parent.quotes)
				parent.quotes = 0
			}
			p.itemStack = append(p.itemStack, exprID)
			continue
		}

		// Atom
		start := pos
		pos++
		for pos < n && !isDelim[src[pos]] {
			pos++
		}
		exprID := p.parseAtom(src, start, pos)
		parent := &p.frames[len(p.frames)-1]
		if parent.quotes > 0 {
			exprID = p.wrapQuotes(exprID, parent.quotes)
			parent.quotes = 0
		}
		p.itemStack = append(p.itemStack, exprID)
	}

	if len(p.frames) != 1 || p.frames[0].quotes != 0 {
		die("unclosed list/vector or dangling quote")
	}
	return p.itemStack
}

func (p *Parser) countNodes(root uint32) int64 {
	nd := p.nodes[root]
	if nd.kind < nodeList {
		return 1
	}
	total := int64(1)
	off := int(nd.val)
	end := off + int(nd.cnt)
	if nd.kind == nodeDotted {
		end++
	}
	nodes := p.nodes
	children := p.children
	for i := off; i < end; i++ {
		cid := children[i]
		if nodes[cid].kind < nodeList {
			total++
		} else {
			total += p.countNodes(cid)
		}
	}
	return total
}

// ============================================================================
// 4. Workload 1: parse-audit <aln-file>
// ============================================================================

var alienBuiltins = [...]string{
	"cons", "car", "cdr", "cadr", "cddr", "caar", "cdar", "list",
	"null", "not", "pairp", "symbolp", "stringp", "numberp", "functionp",
	"eq", "equal", "append", "reverse", "length", "nth", "elt", "assoc",
	"member", "+", "-", "*", "/", "mod", "<", ">", "<=", ">=", "=",
	"string-length", "string-ref", "substring", "string-append",
	"string-downcase", "char-code", "symbol-to-string", "string-to-symbol",
	"string-to-number", "number-to-string", "format-sexp", "parse-lisp",
	"format-program", "print", "print-err", "read-file", "write-file",
	"cli-args", "apply", "funcall", "error", "vec", "vec-ref", "vec-set",
	"vec-len", "vecp", "make-map", "map-get", "map-put", "map-del",
	"map-has", "map-len", "map-keys", "mapp", "bytes-byte", "bytes-u32",
	"bytes-u64", "bytes-concat", "bytes-patch-u32", "bytes-write-file",
	"bytes-u32-at", "bytes-u64-at", "char-code-at", "string-eq-at",
	"string-find", "string-join", "xa-jit-call", "fx+", "fx-", "fx*",
	"fx/", "fxmod", "fx<", "fx>", "fx<=", "fx>=", "fx=", "fxand", "fxor",
	"fxxor", "fxshl", "fxshr", "spawn", "self", "pidp", "send", "recv",
	"recv-timeout", "monitor", "node-listen", "node-connect", "make-pid",
	"sys-argv", "sys-stat", "sys-mkdir", "sys-rename", "sys-unlink",
	"sys-time-ns", "sys-readdir", "sys-exec",
	"len", "at", "put", "str", "sym", "int", "cat", "sub", "byte",
	"get", "has", "del", "map",
}

type specialSpec struct {
	name string
	kind SpecialKind
}

var alienSpecials = [...]specialSpec{
	{"quote", spQuote},
	{"if", spIf},
	{"let", spLet},
	{"let*", spLetStar},
	{"and", spAnd},
	{"or", spOr},
	{"cond", spCond},
	{"case", spCase},
	{"lambda", spLambda},
	{"progn", spProgn},
	{"setq", spSetq},
	{"while", spWhile},
	{"catch-return", spCatchReturn},
	{"return-val", spReturnVal},
	{"values", spValues},
	{"mv-let", spMvLet},
	{"bind", spMvLet},
	{"defun", spDefun},
	{"defun-local", spDefunLocal},
	{"def", spDefun},
	{"def-", spDefunLocal},
	{"struct", spStruct},
	{"defvar", spDefvar},
	{"export", spExport},
}

func registerAuditSymbols(syms *SymTable) {
	for _, name := range alienBuiltins {
		id := syms.internString(name)
		syms.entries[id].flags |= symFlagBuiltin
	}
	for _, sp := range alienSpecials {
		id := syms.internString(sp.name)
		syms.entries[id].flags |= symFlagSpecial
		syms.entries[id].special = sp.kind
	}
	syms.entries[symT].flags |= symFlagConst
	nilID := syms.internString("nil")
	syms.entries[nilID].flags |= symFlagConst
}

type auditor struct {
	p      *Parser
	syms   *SymTable
	issues int64
}

func (a *auditor) bindParamList(nodeID uint32, delta int32) {
	nd := a.p.nodes[nodeID]
	if nd.kind != nodeList && nd.kind != nodeDotted {
		return
	}
	off := int(nd.val)
	end := off + int(nd.cnt)
	for i := off; i < end; i++ {
		el := a.p.nodes[a.p.children[i]]
		if el.kind == nodeSym {
			if delta > 0 {
				a.syms.entries[SymID(el.val)].boundCount++
			} else {
				a.syms.entries[SymID(el.val)].boundCount--
			}
		}
	}
}

func (a *auditor) auditSlice(ids []uint32) {
	nodes := a.p.nodes
	entries := a.syms.entries
	for _, id := range ids {
		nd := nodes[id]
		switch nd.kind {
		case nodeSym:
			s := &entries[SymID(nd.val)]
			if s.boundCount == 0 && (s.flags&(symFlagDefun|symFlagGlobal|symFlagBuiltin|symFlagConst)) == 0 {
				a.issues++
			}
		case nodeList, nodeDotted, nodeVec:
			a.auditExpr(id)
		}
	}
}

func (a *auditor) auditExpr(id uint32) {
	nd := a.p.nodes[id]
	switch nd.kind {
	case nodeSym:
		s := &a.syms.entries[SymID(nd.val)]
		if s.boundCount == 0 && (s.flags&(symFlagDefun|symFlagGlobal|symFlagBuiltin|symFlagConst)) == 0 {
			a.issues++
		}
		return
	case nodeVec:
		off := int(nd.val)
		a.auditSlice(a.p.children[off : off+int(nd.cnt)])
		return
	case nodeList, nodeDotted:
		// fall through to call / special form dispatch
	default:
		return
	}

	off := int(nd.val)
	cnt := int(nd.cnt)
	hasTail := nd.kind == nodeDotted
	headID := a.p.children[off]
	args := a.p.children[off+1 : off+cnt]
	headNd := a.p.nodes[headID]

	if headNd.kind != nodeSym {
		a.auditExpr(headID)
		a.auditSlice(args)
		if hasTail {
			a.auditExpr(a.p.children[off+cnt])
		}
		return
	}

	hs := &a.syms.entries[SymID(headNd.val)]
	if (hs.flags & symFlagSpecial) != 0 {
		switch hs.special {
		case spQuote:
			return

		case spLet:
			if len(args) == 0 {
				return
			}
			bNode := a.p.nodes[args[0]]
			body := args[1:]
			if bNode.kind == nodeList || bNode.kind == nodeDotted {
				bOff := int(bNode.val)
				bEnd := bOff + int(bNode.cnt)
				// Parallel: check all init expressions first.
				for i := bOff; i < bEnd; i++ {
					pair := a.p.nodes[a.p.children[i]]
					if (pair.kind == nodeList || pair.kind == nodeDotted) && pair.cnt >= 2 {
						a.auditExpr(a.p.children[int(pair.val)+1])
					}
				}
				// Then bind all variables.
				for i := bOff; i < bEnd; i++ {
					pairID := a.p.children[i]
					pair := a.p.nodes[pairID]
					vsym := pair
					if pair.kind == nodeList || pair.kind == nodeDotted {
						vsym = a.p.nodes[a.p.children[int(pair.val)]]
					}
					if vsym.kind == nodeSym {
						a.syms.entries[SymID(vsym.val)].boundCount++
					}
				}
				a.auditSlice(body)
				if hasTail {
					a.auditExpr(a.p.children[off+cnt])
				}
				for i := bOff; i < bEnd; i++ {
					pairID := a.p.children[i]
					pair := a.p.nodes[pairID]
					vsym := pair
					if pair.kind == nodeList || pair.kind == nodeDotted {
						vsym = a.p.nodes[a.p.children[int(pair.val)]]
					}
					if vsym.kind == nodeSym {
						a.syms.entries[SymID(vsym.val)].boundCount--
					}
				}
			} else {
				a.auditSlice(body)
				if hasTail {
					a.auditExpr(a.p.children[off+cnt])
				}
			}
			return

		case spLetStar:
			if len(args) == 0 {
				return
			}
			bNode := a.p.nodes[args[0]]
			body := args[1:]
			if bNode.kind == nodeList || bNode.kind == nodeDotted {
				bOff := int(bNode.val)
				bEnd := bOff + int(bNode.cnt)
				for i := bOff; i < bEnd; i++ {
					pair := a.p.nodes[a.p.children[i]]
					if pair.kind == nodeList || pair.kind == nodeDotted {
						if pair.cnt >= 2 {
							a.auditExpr(a.p.children[int(pair.val)+1])
						}
						vsym := a.p.nodes[a.p.children[int(pair.val)]]
						if vsym.kind == nodeSym {
							a.syms.entries[SymID(vsym.val)].boundCount++
						}
					} else if pair.kind == nodeSym {
						a.syms.entries[SymID(pair.val)].boundCount++
					}
				}
				a.auditSlice(body)
				if hasTail {
					a.auditExpr(a.p.children[off+cnt])
				}
				for i := bOff; i < bEnd; i++ {
					pair := a.p.nodes[a.p.children[i]]
					vsym := pair
					if pair.kind == nodeList || pair.kind == nodeDotted {
						vsym = a.p.nodes[a.p.children[int(pair.val)]]
					}
					if vsym.kind == nodeSym {
						a.syms.entries[SymID(vsym.val)].boundCount--
					}
				}
			} else {
				a.auditSlice(body)
				if hasTail {
					a.auditExpr(a.p.children[off+cnt])
				}
			}
			return

		case spLambda:
			if len(args) == 0 {
				return
			}
			a.bindParamList(args[0], +1)
			a.auditSlice(args[1:])
			if hasTail {
				a.auditExpr(a.p.children[off+cnt])
			}
			a.bindParamList(args[0], -1)
			return

		case spMvLet:
			if len(args) < 2 {
				return
			}
			a.auditExpr(args[1])
			a.bindParamList(args[0], +1)
			a.auditSlice(args[2:])
			if hasTail {
				a.auditExpr(a.p.children[off+cnt])
			}
			a.bindParamList(args[0], -1)
			return

		case spCase:
			if len(args) == 0 {
				return
			}
			a.auditExpr(args[0])
			for _, clID := range args[1:] {
				cl := a.p.nodes[clID]
				if cl.kind == nodeList || cl.kind == nodeDotted {
					cOff := int(cl.val)
					cCnt := int(cl.cnt)
					if cCnt > 1 {
						a.auditSlice(a.p.children[cOff+1 : cOff+cCnt])
					}
					if cl.kind == nodeDotted {
						a.auditExpr(a.p.children[cOff+cCnt])
					}
				}
			}
			return

		case spCond:
			for _, clID := range args {
				cl := a.p.nodes[clID]
				if cl.kind == nodeList || cl.kind == nodeDotted {
					cOff := int(cl.val)
					cCnt := int(cl.cnt)
					a.auditSlice(a.p.children[cOff : cOff+cCnt])
					if cl.kind == nodeDotted {
						a.auditExpr(a.p.children[cOff+cCnt])
					}
				} else {
					a.auditExpr(clID)
				}
			}
			return

		default:
			a.auditSlice(args)
			if hasTail {
				a.auditExpr(a.p.children[off+cnt])
			}
			return
		}
	}

	// Regular function call
	if hs.boundCount > 0 {
		a.issues++
	} else if (hs.flags & symFlagDefun) != 0 {
		if int32(len(args)) != hs.arity {
			a.issues++
		}
	} else if (hs.flags & symFlagBuiltin) == 0 {
		a.issues++
	}
	a.auditSlice(args)
	if hasTail {
		a.auditExpr(a.p.children[off+cnt])
	}
}

func cmdParseAudit(path string) {
	src, err := os.ReadFile(path)
	if err != nil {
		die("cannot read '%s': %v", path, err)
	}
	syms := newSymTable(4096)
	registerAuditSymbols(syms)
	parser := newParser(syms)
	forms := parser.parseAll(src)

	var defuns int64
	var nodes int64
	type defunEntry struct {
		paramsID uint32
		bodyOff  int
		bodyEnd  int
		tailID   uint32
		hasTail  bool
	}
	defunList := make([]defunEntry, 0, len(forms))

	for _, fID := range forms {
		nodes += parser.countNodes(fID)
		f := parser.nodes[fID]
		if f.kind != nodeList && f.kind != nodeDotted {
			continue
		}
		off := int(f.val)
		cnt := int(f.cnt)
		head := parser.nodes[parser.children[off]]
		if head.kind != nodeSym {
			continue
		}
		hSpec := syms.entries[SymID(head.val)].special
		if (hSpec == spDefun || hSpec == spDefunLocal) && cnt >= 3 {
			nameNd := parser.nodes[parser.children[off+1]]
			if nameNd.kind == nodeSym {
				defuns++
				fname := &syms.entries[SymID(nameNd.val)]
				paramsID := parser.children[off+2]
				pNode := parser.nodes[paramsID]
				var arity int32
				if pNode.kind == nodeList || pNode.kind == nodeDotted {
					arity = int32(pNode.cnt)
				}
				fname.flags |= symFlagDefun
				fname.arity = arity
				entry := defunEntry{
					paramsID: paramsID,
					bodyOff:  off + 3,
					bodyEnd:  off + cnt,
					hasTail:  f.kind == nodeDotted,
				}
				if entry.hasTail {
					entry.tailID = parser.children[off+cnt]
				}
				defunList = append(defunList, entry)
			}
		} else if hSpec == spDefvar && cnt >= 2 {
			nameNd := parser.nodes[parser.children[off+1]]
			if nameNd.kind == nodeSym {
				syms.entries[SymID(nameNd.val)].flags |= symFlagGlobal
			}
		}
	}

	aud := auditor{p: parser, syms: syms}
	for _, d := range defunList {
		aud.bindParamList(d.paramsID, +1)
		aud.auditSlice(parser.children[d.bodyOff:d.bodyEnd])
		if d.hasTail {
			aud.auditExpr(d.tailID)
		}
		aud.bindParamList(d.paramsID, -1)
	}

	fmt.Printf("AUDIT defuns=%d forms=%d nodes=%d issues=%d\n",
		defuns, len(forms), nodes, aud.issues)
}

// ============================================================================
// 5. Persistent 32-Way HAMT (Genuinely Immutable Hash Map)
// ============================================================================

const (
	hamtBranch    uint8 = 0
	hamtLeaf      uint8 = 1
	hamtCollision uint8 = 2
)

type hamtEntry struct {
	key Val
	val Val
}

type hamtNode struct {
	kind     uint8
	bitmap   uint32
	hash     uint64
	key      Val
	val      Val
	children []*hamtNode
	entries  []hamtEntry
}

type PersistentMap struct {
	root   *hamtNode
	length int64
}

func hamtMergeTwo(n1 *hamtNode, h1 uint64, n2 *hamtNode, h2 uint64, shift uint) *hamtNode {
	c1 := uint32((h1 >> shift) & 31)
	c2 := uint32((h2 >> shift) & 31)
	if c1 == c2 {
		child := hamtMergeTwo(n1, h1, n2, h2, shift+5)
		return &hamtNode{
			kind:     hamtBranch,
			bitmap:   1 << c1,
			children: []*hamtNode{child},
		}
	}
	kids := make([]*hamtNode, 2)
	if c1 < c2 {
		kids[0] = n1
		kids[1] = n2
	} else {
		kids[0] = n2
		kids[1] = n1
	}
	return &hamtNode{
		kind:     hamtBranch,
		bitmap:   (1 << c1) | (1 << c2),
		children: kids,
	}
}

func hamtPut(node *hamtNode, h uint64, key, val Val, shift uint) (*hamtNode, bool) {
	if node == nil {
		return &hamtNode{kind: hamtLeaf, hash: h, key: key, val: val}, true
	}
	switch node.kind {
	case hamtLeaf:
		if node.hash == h {
			if valEqual(node.key, key) {
				return &hamtNode{kind: hamtLeaf, hash: h, key: key, val: val}, false
			}
			return &hamtNode{
				kind:    hamtCollision,
				hash:    h,
				entries: []hamtEntry{{node.key, node.val}, {key, val}},
			}, true
		}
		leaf := &hamtNode{kind: hamtLeaf, hash: h, key: key, val: val}
		return hamtMergeTwo(node, node.hash, leaf, h, shift), true

	case hamtCollision:
		if node.hash == h {
			for i := range node.entries {
				if valEqual(node.entries[i].key, key) {
					cp := make([]hamtEntry, len(node.entries))
					copy(cp, node.entries)
					cp[i].val = val
					return &hamtNode{kind: hamtCollision, hash: h, entries: cp}, false
				}
			}
			cp := make([]hamtEntry, len(node.entries)+1)
			copy(cp, node.entries)
			cp[len(node.entries)] = hamtEntry{key: key, val: val}
			return &hamtNode{kind: hamtCollision, hash: h, entries: cp}, true
		}
		leaf := &hamtNode{kind: hamtLeaf, hash: h, key: key, val: val}
		return hamtMergeTwo(node, node.hash, leaf, h, shift), true

	default: // hamtBranch
		chunk := uint32((h >> shift) & 31)
		bit := uint32(1) << chunk
		idx := bits.OnesCount32(node.bitmap & (bit - 1))
		nkids := len(node.children)
		if (node.bitmap & bit) != 0 {
			updated, added := hamtPut(node.children[idx], h, key, val, shift+5)
			kids := make([]*hamtNode, nkids)
			copy(kids, node.children)
			kids[idx] = updated
			return &hamtNode{kind: hamtBranch, bitmap: node.bitmap, children: kids}, added
		}
		leaf := &hamtNode{kind: hamtLeaf, hash: h, key: key, val: val}
		kids := make([]*hamtNode, nkids+1)
		copy(kids[:idx], node.children[:idx])
		kids[idx] = leaf
		copy(kids[idx+1:], node.children[idx:])
		return &hamtNode{kind: hamtBranch, bitmap: node.bitmap | bit, children: kids}, true
	}
}

func hamtDel(node *hamtNode, h uint64, key Val, shift uint) (*hamtNode, bool) {
	if node == nil {
		return nil, false
	}
	switch node.kind {
	case hamtLeaf:
		if node.hash == h && valEqual(node.key, key) {
			return nil, true
		}
		return node, false
	case hamtCollision:
		if node.hash != h {
			return node, false
		}
		for i := range node.entries {
			if valEqual(node.entries[i].key, key) {
				if len(node.entries) == 2 {
					other := node.entries[1-i]
					return &hamtNode{kind: hamtLeaf, hash: h, key: other.key, val: other.val}, true
				}
				cp := make([]hamtEntry, len(node.entries)-1)
				copy(cp[:i], node.entries[:i])
				copy(cp[i:], node.entries[i+1:])
				return &hamtNode{kind: hamtCollision, hash: h, entries: cp}, true
			}
		}
		return node, false
	default: // hamtBranch
		chunk := uint32((h >> shift) & 31)
		bit := uint32(1) << chunk
		if (node.bitmap & bit) == 0 {
			return node, false
		}
		idx := bits.OnesCount32(node.bitmap & (bit - 1))
		sub, removed := hamtDel(node.children[idx], h, key, shift+5)
		if !removed {
			return node, false
		}
		if sub == nil {
			if len(node.children) == 1 {
				return nil, true
			}
			kids := make([]*hamtNode, len(node.children)-1)
			copy(kids[:idx], node.children[:idx])
			copy(kids[idx:], node.children[idx+1:])
			return &hamtNode{kind: hamtBranch, bitmap: node.bitmap &^ bit, children: kids}, true
		}
		kids := make([]*hamtNode, len(node.children))
		copy(kids, node.children)
		kids[idx] = sub
		return &hamtNode{kind: hamtBranch, bitmap: node.bitmap, children: kids}, true
	}
}

func hamtLookup(node *hamtNode, h uint64, key Val) (Val, bool) {
	var shift uint
	for node != nil {
		switch node.kind {
		case hamtBranch:
			bit := uint32(1) << ((h >> shift) & 31)
			if (node.bitmap & bit) == 0 {
				return Val{}, false
			}
			idx := bits.OnesCount32(node.bitmap & (bit - 1))
			node = node.children[idx]
			shift += 5
		case hamtLeaf:
			if node.hash == h && valEqual(node.key, key) {
				return node.val, true
			}
			return Val{}, false
		default: // hamtCollision
			if node.hash != h {
				return Val{}, false
			}
			for i := range node.entries {
				if valEqual(node.entries[i].key, key) {
					return node.entries[i].val, true
				}
			}
			return Val{}, false
		}
	}
	return Val{}, false
}

func hamtCollectKeys(node *hamtNode, acc Val) Val {
	if node == nil {
		return acc
	}
	switch node.kind {
	case hamtLeaf:
		return valCons(node.key, acc)
	case hamtCollision:
		for i := range node.entries {
			acc = valCons(node.entries[i].key, acc)
		}
		return acc
	default:
		for _, ch := range node.children {
			acc = hamtCollectKeys(ch, acc)
		}
		return acc
	}
}

func (m *PersistentMap) put(key, val Val, syms *SymTable) *PersistentMap {
	nroot, added := hamtPut(m.root, valHash(key, syms), key, val, 0)
	nl := m.length
	if added {
		nl++
	}
	return &PersistentMap{root: nroot, length: nl}
}

func (m *PersistentMap) del(key Val, syms *SymTable) *PersistentMap {
	nroot, removed := hamtDel(m.root, valHash(key, syms), key, 0)
	if !removed {
		return m
	}
	return &PersistentMap{root: nroot, length: m.length - 1}
}

func (m *PersistentMap) get(key Val, syms *SymTable) (Val, bool) {
	if m.root == nil {
		return Val{}, false
	}
	return hamtLookup(m.root, valHash(key, syms), key)
}

// ============================================================================
// 6. Workload 2: eval-symbolic (Compiled IR + TCO Trampoline + Closures + HAMT)
// ============================================================================

type ValKind uint8

const (
	valNil ValKind = iota
	valInt
	valBigInt
	valSym
	valStr
	valConsKind
	valVecKind
	valMapKind
	valClosureKind
	valUserFnKind
	valBuiltinKind
)

type StrVal struct {
	s    string
	hash uint64
}

func makeStrVal(s string) *StrVal {
	return &StrVal{s: s, hash: fnv1aString(s)}
}

type ConsCell struct {
	car Val
	cdr Val
}

type VecVal struct {
	items []Val
}

type envFrame struct {
	parent   *envFrame
	slots    []Val
	inline   [2]Val
	captured bool
}

func makeEnvFrame(parent *envFrame, n int) *envFrame {
	f := &envFrame{parent: parent}
	if n <= len(f.inline) {
		f.slots = f.inline[:n]
	} else {
		f.slots = make([]Val, n)
	}
	return f
}

type ClosureVal struct {
	fnID int
	env  *envFrame
}

type Val struct {
	kind ValKind
	num  int64
	obj  any
}

func valMakeInt(n int64) Val     { return Val{kind: valInt, num: n} }
func valMakeSym(id SymID) Val    { return Val{kind: valSym, num: int64(id)} }
func valMakeStr(s string) Val    { return Val{kind: valStr, obj: makeStrVal(s)} }
func valMakeBigInt(s string) Val { return Val{kind: valBigInt, obj: makeStrVal(s)} }
func valCons(car, cdr Val) Val   { return Val{kind: valConsKind, obj: &ConsCell{car: car, cdr: cdr}} }
func valMakeBool(cond bool) Val {
	if cond {
		return Val{kind: valSym, num: int64(symT)}
	}
	return Val{}
}
func valMakeUserFn(fid int) Val      { return Val{kind: valUserFnKind, num: int64(fid)} }
func valMakeBuiltin(b BuiltinID) Val { return Val{kind: valBuiltinKind, num: int64(b)} }

func (v Val) isTruthy() bool { return v.kind != valNil }

func (v Val) asInt(op string) int64 {
	if v.kind != valInt {
		dieMsg(op, "expects integer")
	}
	return v.num
}

func (v Val) asStr(op string) *StrVal {
	if v.kind != valStr {
		dieMsg(op, "expects string")
	}
	return v.obj.(*StrVal)
}

func (v Val) asMap(op string) *PersistentMap {
	if v.kind != valMapKind {
		dieMsg(op, "expects map")
	}
	return v.obj.(*PersistentMap)
}

func valEq(a, b Val) bool {
	if a.kind != b.kind {
		return false
	}
	switch a.kind {
	case valNil:
		return true
	case valInt, valSym, valUserFnKind, valBuiltinKind:
		return a.num == b.num
	case valBigInt:
		sa := a.obj.(*StrVal)
		sb := b.obj.(*StrVal)
		return sa.hash == sb.hash && sa.s == sb.s
	default:
		return a.obj == b.obj
	}
}

func valEqual(a, b Val) bool {
	for {
		if a.kind != b.kind {
			return false
		}
		switch a.kind {
		case valNil:
			return true
		case valInt, valSym, valUserFnKind, valBuiltinKind:
			return a.num == b.num
		case valStr, valBigInt:
			if a.obj == b.obj {
				return true
			}
			sa := a.obj.(*StrVal)
			sb := b.obj.(*StrVal)
			return sa.hash == sb.hash && sa.s == sb.s
		case valConsKind:
			if a.obj == b.obj {
				return true
			}
			ca := a.obj.(*ConsCell)
			cb := b.obj.(*ConsCell)
			if !valEqual(ca.car, cb.car) {
				return false
			}
			a = ca.cdr
			b = cb.cdr
		case valVecKind:
			if a.obj == b.obj {
				return true
			}
			va := a.obj.(*VecVal).items
			vb := b.obj.(*VecVal).items
			if len(va) != len(vb) {
				return false
			}
			for i := range va {
				if !valEqual(va[i], vb[i]) {
					return false
				}
			}
			return true
		default:
			return a.obj == b.obj
		}
	}
}

func valHash(v Val, syms *SymTable) uint64 {
	switch v.kind {
	case valNil:
		return 0x9e3779b97f4a7c15
	case valInt:
		return splitmix64(uint64(v.num) ^ 0x1111111111111111)
	case valSym:
		return syms.entries[SymID(v.num)].hash ^ 0x2222222222222222
	case valStr:
		return v.obj.(*StrVal).hash
	case valBigInt:
		return v.obj.(*StrVal).hash ^ 0x3333333333333333
	case valConsKind:
		var h uint64 = 0x517cc1b727220a95
		cur := v
		for cur.kind == valConsKind {
			c := cur.obj.(*ConsCell)
			h = splitmix64(h ^ valHash(c.car, syms))
			cur = c.cdr
		}
		if cur.kind != valNil {
			h = splitmix64(h ^ valHash(cur, syms))
		}
		return h
	case valVecKind:
		var h uint64 = 0x6a09e667f3bcc909
		for _, el := range v.obj.(*VecVal).items {
			h = splitmix64(h ^ valHash(el, syms))
		}
		return h
	default:
		return splitmix64(uint64(v.num) ^ uint64(v.kind))
	}
}

func formatVal(v Val, syms *SymTable, sb *strings.Builder) {
	switch v.kind {
	case valNil:
		sb.WriteString("nil")
	case valInt:
		sb.WriteString(strconv.FormatInt(v.num, 10))
	case valBigInt:
		sb.WriteString(v.obj.(*StrVal).s)
	case valSym:
		sb.WriteString(syms.name(SymID(v.num)))
	case valStr:
		s := v.obj.(*StrVal).s
		sb.WriteByte('"')
		for i := 0; i < len(s); i++ {
			switch s[i] {
			case '"':
				sb.WriteString(`\"`)
			case '\\':
				sb.WriteString(`\\`)
			case '\n':
				sb.WriteString(`\n`)
			case '\t':
				sb.WriteString(`\t`)
			case '\r':
				sb.WriteString(`\r`)
			default:
				sb.WriteByte(s[i])
			}
		}
		sb.WriteByte('"')
	case valConsKind:
		sb.WriteByte('(')
		cur := v
		first := true
		for cur.kind == valConsKind {
			if !first {
				sb.WriteByte(' ')
			}
			first = false
			c := cur.obj.(*ConsCell)
			formatVal(c.car, syms, sb)
			cur = c.cdr
		}
		if cur.kind != valNil {
			sb.WriteString(" . ")
			formatVal(cur, syms, sb)
		}
		sb.WriteByte(')')
	case valVecKind:
		sb.WriteString("#(")
		for i, el := range v.obj.(*VecVal).items {
			if i > 0 {
				sb.WriteByte(' ')
			}
			formatVal(el, syms, sb)
		}
		sb.WriteByte(')')
	case valMapKind:
		sb.WriteString("#<map>")
	default:
		sb.WriteString("#<closure>")
	}
}

func astToVal(p *Parser, id uint32) Val {
	nd := p.nodes[id]
	switch nd.kind {
	case nodeNil:
		return Val{}
	case nodeInt:
		return valMakeInt(nd.val)
	case nodeBigInt:
		return valMakeBigInt(p.strs[nd.cnt])
	case nodeStr:
		return valMakeStr(p.strs[nd.cnt])
	case nodeSym:
		return valMakeSym(SymID(nd.val))
	case nodeList:
		off := int(nd.val)
		acc := Val{}
		for i := off + int(nd.cnt) - 1; i >= off; i-- {
			acc = valCons(astToVal(p, p.children[i]), acc)
		}
		return acc
	case nodeDotted:
		off := int(nd.val)
		acc := astToVal(p, p.children[off+int(nd.cnt)])
		for i := off + int(nd.cnt) - 1; i >= off; i-- {
			acc = valCons(astToVal(p, p.children[i]), acc)
		}
		return acc
	case nodeVec:
		off := int(nd.val)
		items := make([]Val, nd.cnt)
		for i := 0; i < int(nd.cnt); i++ {
			items[i] = astToVal(p, p.children[off+i])
		}
		return Val{kind: valVecKind, obj: &VecVal{items: items}}
	default:
		return Val{}
	}
}

type BuiltinID uint8

const (
	biNone BuiltinID = iota
	biAdd
	biSub
	biMul
	biDiv
	biMod
	biLt
	biGt
	biLe
	biGe
	biNumEq
	biCons
	biCar
	biCdr
	biCadr
	biCddr
	biCaar
	biCdar
	biList
	biNull
	biNot
	biPairp
	biSymbolp
	biStringp
	biNumberp
	biFunctionp
	biVecp
	biMapp
	biEq
	biEqual
	biAppend
	biReverse
	biLength
	biNth
	biElt
	biAssoc
	biMember
	biStringLength
	biStringRef
	biSubstring
	biStringAppend
	biStringDowncase
	biCharCode
	biCharCodeAt
	biSymbolToString
	biStringToSymbol
	biStringToNumber
	biNumberToString
	biFormatSexp
	biMakeMap
	biMapGet
	biMapPut
	biMapDel
	biMapHas
	biMapLen
	biMapKeys
	biVec
	biVecRef
	biVecSet
	biVecLen
	biPrint
	biError
)

type builtinSpec struct {
	name string
	id   BuiltinID
}

var evalBuiltins = [...]builtinSpec{
	{"+", biAdd}, {"fx+", biAdd},
	{"-", biSub}, {"fx-", biSub},
	{"*", biMul}, {"fx*", biMul},
	{"/", biDiv}, {"fx/", biDiv},
	{"mod", biMod}, {"fxmod", biMod},
	{"<", biLt}, {"fx<", biLt},
	{">", biGt}, {"fx>", biGt},
	{"<=", biLe}, {"fx<=", biLe},
	{">=", biGe}, {"fx>=", biGe},
	{"=", biNumEq}, {"fx=", biNumEq},
	{"cons", biCons},
	{"car", biCar},
	{"cdr", biCdr},
	{"cadr", biCadr},
	{"cddr", biCddr},
	{"caar", biCaar},
	{"cdar", biCdar},
	{"list", biList},
	{"null", biNull},
	{"not", biNot},
	{"pairp", biPairp},
	{"symbolp", biSymbolp},
	{"stringp", biStringp},
	{"numberp", biNumberp},
	{"functionp", biFunctionp},
	{"vecp", biVecp},
	{"mapp", biMapp},
	{"eq", biEq},
	{"equal", biEqual},
	{"append", biAppend},
	{"reverse", biReverse},
	{"length", biLength},
	{"nth", biNth},
	{"elt", biElt},
	{"assoc", biAssoc},
	{"member", biMember},
	{"string-length", biStringLength},
	{"string-ref", biStringRef},
	{"substring", biSubstring},
	{"string-append", biStringAppend},
	{"string-downcase", biStringDowncase},
	{"char-code", biCharCode},
	{"char-code-at", biCharCodeAt},
	{"symbol-to-string", biSymbolToString},
	{"string-to-symbol", biStringToSymbol},
	{"string-to-number", biStringToNumber},
	{"number-to-string", biNumberToString},
	{"format-sexp", biFormatSexp},
	{"make-map", biMakeMap},
	{"map-get", biMapGet},
	{"map-put", biMapPut},
	{"map-del", biMapDel},
	{"map-has", biMapHas},
	{"map-len", biMapLen},
	{"map-keys", biMapKeys},
	{"vec", biVec},
	{"vec-ref", biVecRef},
	{"vec-set", biVecSet},
	{"vec-len", biVecLen},
	{"print", biPrint},
	{"error", biError},
}

type irKind uint8

const (
	irLit irKind = iota
	irLocal
	irGlobal
	irIf
	irLet
	irAnd
	irOr
	irCond
	irProgn
	irMakeClosure
	irCallUser
	irCallBuiltin
	irFuncall
	irApply
	irCallDyn
)

type condClause struct {
	test *irNode
	body *irNode // nil means return test value
}

type irNode struct {
	kind    irKind
	lit     Val
	depth   int
	slot    int
	sym     SymID
	fnID    int
	bi      BuiltinID
	a       *irNode
	b       *irNode
	c       *irNode
	args    []*irNode
	clauses []condClause
}

type fnDef struct {
	arity int
	body  *irNode
}

type compiler struct {
	p          *Parser
	syms       *SymTable
	builtins   map[SymID]BuiltinID
	defunIDs   map[SymID]int
	funcs      []fnDef
	symIf      SymID
	symLet     SymID
	symLetStar SymID
	symAnd     SymID
	symOr      SymID
	symCond    SymID
	symLambda  SymID
	symProgn   SymID
	symFuncall SymID
	symApply   SymID
}

func newCompiler(p *Parser, syms *SymTable) *compiler {
	bis := make(map[SymID]BuiltinID, len(evalBuiltins))
	for _, spec := range evalBuiltins {
		bis[syms.internString(spec.name)] = spec.id
	}
	return &compiler{
		p:          p,
		syms:       syms,
		builtins:   bis,
		defunIDs:   make(map[SymID]int, 64),
		symIf:      syms.internString("if"),
		symLet:     syms.internString("let"),
		symLetStar: syms.internString("let*"),
		symAnd:     syms.internString("and"),
		symOr:      syms.internString("or"),
		symCond:    syms.internString("cond"),
		symLambda:  syms.internString("lambda"),
		symProgn:   syms.internString("progn"),
		symFuncall: syms.internString("funcall"),
		symApply:   syms.internString("apply"),
	}
}

func resolveLocal(scopes [][]SymID, sym SymID) (int, int, bool) {
	for depth := 0; depth < len(scopes); depth++ {
		frame := scopes[len(scopes)-1-depth]
		for slot, id := range frame {
			if id == sym {
				return depth, slot, true
			}
		}
	}
	return 0, 0, false
}

func (c *compiler) compileBody(ids []uint32, scopes *[][]SymID) *irNode {
	switch len(ids) {
	case 0:
		return &irNode{kind: irLit}
	case 1:
		return c.compileExpr(ids[0], scopes)
	default:
		exprs := make([]*irNode, len(ids))
		for i, id := range ids {
			exprs[i] = c.compileExpr(id, scopes)
		}
		return &irNode{kind: irProgn, args: exprs}
	}
}

func (c *compiler) compileLetStar(bindings []uint32, body []uint32, scopes *[][]SymID) *irNode {
	if len(bindings) == 0 {
		return c.compileBody(body, scopes)
	}
	pair := c.p.nodes[bindings[0]]
	if pair.kind != nodeList || pair.cnt < 2 {
		die("invalid let* binding")
	}
	pOff := int(pair.val)
	vNd := c.p.nodes[c.p.children[pOff]]
	if vNd.kind != nodeSym {
		die("invalid let* binding var")
	}
	initNode := c.compileExpr(c.p.children[pOff+1], scopes)
	*scopes = append(*scopes, []SymID{SymID(vNd.val)})
	rest := c.compileLetStar(bindings[1:], body, scopes)
	*scopes = (*scopes)[:len(*scopes)-1]
	return &irNode{kind: irLet, args: []*irNode{initNode}, a: rest}
}

func (c *compiler) compileArgs(ids []uint32, scopes *[][]SymID) []*irNode {
	out := make([]*irNode, len(ids))
	for i, id := range ids {
		out[i] = c.compileExpr(id, scopes)
	}
	return out
}

func (c *compiler) compileExpr(id uint32, scopes *[][]SymID) *irNode {
	nd := c.p.nodes[id]
	switch nd.kind {
	case nodeNil:
		return &irNode{kind: irLit}
	case nodeInt:
		return &irNode{kind: irLit, lit: valMakeInt(nd.val)}
	case nodeBigInt:
		return &irNode{kind: irLit, lit: valMakeBigInt(c.p.strs[nd.cnt])}
	case nodeStr:
		return &irNode{kind: irLit, lit: valMakeStr(c.p.strs[nd.cnt])}
	case nodeVec, nodeDotted:
		return &irNode{kind: irLit, lit: astToVal(c.p, id)}
	case nodeSym:
		sid := SymID(nd.val)
		if sid == symT {
			return &irNode{kind: irLit, lit: valMakeSym(symT)}
		}
		if depth, slot, ok := resolveLocal(*scopes, sid); ok {
			return &irNode{kind: irLocal, depth: depth, slot: slot}
		}
		if fid, ok := c.defunIDs[sid]; ok {
			return &irNode{kind: irLit, lit: valMakeUserFn(fid)}
		}
		if bid, ok := c.builtins[sid]; ok {
			return &irNode{kind: irLit, lit: valMakeBuiltin(bid)}
		}
		return &irNode{kind: irGlobal, sym: sid}
	case nodeList:
		off := int(nd.val)
		xs := c.p.children[off : off+int(nd.cnt)]
		if len(xs) == 0 {
			return &irNode{kind: irLit}
		}
		hNd := c.p.nodes[xs[0]]
		if hNd.kind == nodeSym {
			h := SymID(hNd.val)
			switch h {
			case symQuote:
				if len(xs) >= 2 {
					return &irNode{kind: irLit, lit: astToVal(c.p, xs[1])}
				}
				return &irNode{kind: irLit}
			case c.symIf:
				test := c.compileExpr(xs[1], scopes)
				thenBr := c.compileExpr(xs[2], scopes)
				var elseBr *irNode
				if len(xs) >= 4 {
					elseBr = c.compileExpr(xs[3], scopes)
				} else {
					elseBr = &irNode{kind: irLit}
				}
				return &irNode{kind: irIf, a: test, b: thenBr, c: elseBr}
			case c.symLet:
				var vars []SymID
				var inits []*irNode
				bNd := c.p.nodes[xs[1]]
				if bNd.kind == nodeList {
					bOff := int(bNd.val)
					for i := bOff; i < bOff+int(bNd.cnt); i++ {
						pair := c.p.nodes[c.p.children[i]]
						if pair.kind == nodeList && pair.cnt >= 2 {
							pOff := int(pair.val)
							vNd := c.p.nodes[c.p.children[pOff]]
							if vNd.kind == nodeSym {
								inits = append(inits, c.compileExpr(c.p.children[pOff+1], scopes))
								vars = append(vars, SymID(vNd.val))
							}
						}
					}
				}
				if len(vars) == 0 {
					return c.compileBody(xs[2:], scopes)
				}
				*scopes = append(*scopes, vars)
				body := c.compileBody(xs[2:], scopes)
				*scopes = (*scopes)[:len(*scopes)-1]
				return &irNode{kind: irLet, args: inits, a: body}
			case c.symLetStar:
				bNd := c.p.nodes[xs[1]]
				if bNd.kind == nodeNil {
					return c.compileBody(xs[2:], scopes)
				}
				if bNd.kind != nodeList {
					die("invalid let* bindings")
				}
				bOff := int(bNd.val)
				return c.compileLetStar(c.p.children[bOff:bOff+int(bNd.cnt)], xs[2:], scopes)
			case c.symAnd:
				return &irNode{kind: irAnd, args: c.compileArgs(xs[1:], scopes)}
			case c.symOr:
				return &irNode{kind: irOr, args: c.compileArgs(xs[1:], scopes)}
			case c.symCond:
				clauses := make([]condClause, 0, len(xs)-1)
				for _, clID := range xs[1:] {
					cl := c.p.nodes[clID]
					if cl.kind == nodeList && cl.cnt > 0 {
						cOff := int(cl.val)
						cItems := c.p.children[cOff : cOff+int(cl.cnt)]
						tst := c.compileExpr(cItems[0], scopes)
						var body *irNode
						if len(cItems) > 1 {
							body = c.compileBody(cItems[1:], scopes)
						}
						clauses = append(clauses, condClause{test: tst, body: body})
					}
				}
				return &irNode{kind: irCond, clauses: clauses}
			case c.symProgn:
				return c.compileBody(xs[1:], scopes)
			case c.symLambda:
				var params []SymID
				pNd := c.p.nodes[xs[1]]
				if pNd.kind == nodeList {
					pOff := int(pNd.val)
					for i := pOff; i < pOff+int(pNd.cnt); i++ {
						el := c.p.nodes[c.p.children[i]]
						if el.kind == nodeSym {
							params = append(params, SymID(el.val))
						}
					}
				}
				arity := len(params)
				*scopes = append(*scopes, params)
				body := c.compileBody(xs[2:], scopes)
				*scopes = (*scopes)[:len(*scopes)-1]
				fid := len(c.funcs)
				c.funcs = append(c.funcs, fnDef{arity: arity, body: body})
				return &irNode{kind: irMakeClosure, fnID: fid}
			case c.symFuncall:
				callee := c.compileExpr(xs[1], scopes)
				return &irNode{kind: irFuncall, a: callee, args: c.compileArgs(xs[2:], scopes)}
			case c.symApply:
				callee := c.compileExpr(xs[1], scopes)
				return &irNode{kind: irApply, a: callee, args: c.compileArgs(xs[2:], scopes)}
			}
			// Direct call to top-level defun or builtin when not shadowed by a local.
			if _, _, isLocal := resolveLocal(*scopes, h); !isLocal {
				if fid, ok := c.defunIDs[h]; ok {
					return &irNode{kind: irCallUser, fnID: fid, args: c.compileArgs(xs[1:], scopes)}
				}
				if bid, ok := c.builtins[h]; ok {
					return &irNode{kind: irCallBuiltin, bi: bid, args: c.compileArgs(xs[1:], scopes)}
				}
			}
		}
		return &irNode{kind: irCallDyn, a: c.compileExpr(xs[0], scopes), args: c.compileArgs(xs[1:], scopes)}
	default:
		return &irNode{kind: irLit}
	}
}

type evaluator struct {
	syms    *SymTable
	funcs   []fnDef
	globals map[SymID]Val
}

func listReverse(xs Val) Val {
	acc := Val{}
	for xs.kind == valConsKind {
		c := xs.obj.(*ConsCell)
		acc = valCons(c.car, acc)
		xs = c.cdr
	}
	return acc
}

func listAppendTwo(xs, ys Val) Val {
	if xs.kind != valConsKind {
		return ys
	}
	rev := listReverse(xs)
	acc := ys
	for rev.kind == valConsKind {
		c := rev.obj.(*ConsCell)
		acc = valCons(c.car, acc)
		rev = c.cdr
	}
	return acc
}

func (ev *evaluator) applyBuiltin(bi BuiltinID, args []Val) Val {
	switch bi {
	case biAdd:
		var sum int64
		for _, a := range args {
			sum += a.asInt("+")
		}
		return valMakeInt(sum)
	case biSub:
		if len(args) == 0 {
			return valMakeInt(0)
		}
		acc := args[0].asInt("-")
		if len(args) == 1 {
			return valMakeInt(-acc)
		}
		for _, a := range args[1:] {
			acc -= a.asInt("-")
		}
		return valMakeInt(acc)
	case biMul:
		var prod int64 = 1
		for _, a := range args {
			prod *= a.asInt("*")
		}
		return valMakeInt(prod)
	case biDiv:
		a := args[0].asInt("/")
		b := args[1].asInt("/")
		if b == 0 {
			die("division by zero")
		}
		q := a / b
		r := a % b
		if r != 0 && (r < 0) != (b < 0) {
			q--
		}
		return valMakeInt(q)
	case biMod:
		a := args[0].asInt("mod")
		b := args[1].asInt("mod")
		if b == 0 {
			die("modulo by zero")
		}
		r := a % b
		if r != 0 && (r < 0) != (b < 0) {
			r += b
		}
		return valMakeInt(r)
	case biLt:
		return valMakeBool(args[0].asInt("<") < args[1].asInt("<"))
	case biGt:
		return valMakeBool(args[0].asInt(">") > args[1].asInt(">"))
	case biLe:
		return valMakeBool(args[0].asInt("<=") <= args[1].asInt("<="))
	case biGe:
		return valMakeBool(args[0].asInt(">=") >= args[1].asInt(">="))
	case biNumEq:
		return valMakeBool(args[0].asInt("=") == args[1].asInt("="))
	case biCons:
		return valCons(args[0], args[1])
	case biCar:
		if args[0].kind == valNil {
			return Val{}
		}
		if args[0].kind != valConsKind {
			die("car expects pair")
		}
		return args[0].obj.(*ConsCell).car
	case biCdr:
		if args[0].kind == valNil {
			return Val{}
		}
		if args[0].kind != valConsKind {
			die("cdr expects pair")
		}
		return args[0].obj.(*ConsCell).cdr
	case biCadr:
		x := args[0]
		if x.kind != valConsKind {
			return Val{}
		}
		x = x.obj.(*ConsCell).cdr
		if x.kind != valConsKind {
			return Val{}
		}
		return x.obj.(*ConsCell).car
	case biCddr:
		x := args[0]
		if x.kind != valConsKind {
			return Val{}
		}
		x = x.obj.(*ConsCell).cdr
		if x.kind != valConsKind {
			return Val{}
		}
		return x.obj.(*ConsCell).cdr
	case biCaar:
		x := args[0]
		if x.kind != valConsKind {
			return Val{}
		}
		x = x.obj.(*ConsCell).car
		if x.kind != valConsKind {
			return Val{}
		}
		return x.obj.(*ConsCell).car
	case biCdar:
		x := args[0]
		if x.kind != valConsKind {
			return Val{}
		}
		x = x.obj.(*ConsCell).car
		if x.kind != valConsKind {
			return Val{}
		}
		return x.obj.(*ConsCell).cdr
	case biList:
		acc := Val{}
		for i := len(args) - 1; i >= 0; i-- {
			acc = valCons(args[i], acc)
		}
		return acc
	case biNull, biNot:
		return valMakeBool(args[0].kind == valNil)
	case biPairp:
		return valMakeBool(args[0].kind == valConsKind)
	case biSymbolp:
		return valMakeBool(args[0].kind == valSym)
	case biStringp:
		return valMakeBool(args[0].kind == valStr)
	case biNumberp:
		return valMakeBool(args[0].kind == valInt || args[0].kind == valBigInt)
	case biFunctionp:
		k := args[0].kind
		return valMakeBool(k == valClosureKind || k == valUserFnKind || k == valBuiltinKind)
	case biVecp:
		return valMakeBool(args[0].kind == valVecKind)
	case biMapp:
		return valMakeBool(args[0].kind == valMapKind)
	case biEq:
		return valMakeBool(valEq(args[0], args[1]))
	case biEqual:
		return valMakeBool(valEqual(args[0], args[1]))
	case biAppend:
		if len(args) == 0 {
			return Val{}
		}
		acc := args[len(args)-1]
		for i := len(args) - 2; i >= 0; i-- {
			acc = listAppendTwo(args[i], acc)
		}
		return acc
	case biReverse:
		return listReverse(args[0])
	case biLength:
		switch args[0].kind {
		case valVecKind:
			return valMakeInt(int64(len(args[0].obj.(*VecVal).items)))
		case valStr:
			return valMakeInt(int64(len(args[0].obj.(*StrVal).s)))
		default:
			var n int64
			cur := args[0]
			for cur.kind == valConsKind {
				n++
				cur = cur.obj.(*ConsCell).cdr
			}
			return valMakeInt(n)
		}
	case biNth:
		idx := args[0].asInt("nth")
		if idx < 0 {
			return Val{}
		}
		cur := args[1]
		for idx > 0 && cur.kind == valConsKind {
			cur = cur.obj.(*ConsCell).cdr
			idx--
		}
		if cur.kind == valConsKind {
			return cur.obj.(*ConsCell).car
		}
		return Val{}
	case biElt:
		idx := args[1].asInt("elt")
		if args[0].kind == valVecKind {
			items := args[0].obj.(*VecVal).items
			if idx < 0 || int(idx) >= len(items) {
				return Val{}
			}
			return items[idx]
		}
		if idx < 0 {
			return Val{}
		}
		cur := args[0]
		for idx > 0 && cur.kind == valConsKind {
			cur = cur.obj.(*ConsCell).cdr
			idx--
		}
		if cur.kind == valConsKind {
			return cur.obj.(*ConsCell).car
		}
		return Val{}
	case biAssoc:
		key := args[0]
		cur := args[1]
		for cur.kind == valConsKind {
			c := cur.obj.(*ConsCell)
			if c.car.kind == valConsKind && valEqual(c.car.obj.(*ConsCell).car, key) {
				return c.car
			}
			cur = c.cdr
		}
		return Val{}
	case biMember:
		key := args[0]
		cur := args[1]
		for cur.kind == valConsKind {
			c := cur.obj.(*ConsCell)
			if valEqual(c.car, key) {
				return cur
			}
			cur = c.cdr
		}
		return Val{}
	case biStringLength:
		return valMakeInt(int64(len(args[0].asStr("string-length").s)))
	case biStringRef:
		s := args[0].asStr("string-ref").s
		idx := args[1].asInt("string-ref")
		if idx < 0 {
			idx += int64(len(s))
		}
		if idx < 0 || int(idx) >= len(s) {
			die("string-ref out of bounds")
		}
		return valMakeStr(s[idx : idx+1])
	case biSubstring:
		s := args[0].asStr("substring").s
		a := args[1].asInt("substring")
		b := args[2].asInt("substring")
		if a < 0 {
			a = 0
		}
		if b > int64(len(s)) {
			b = int64(len(s))
		}
		if b < a {
			b = a
		}
		return valMakeStr(s[a:b])
	case biStringAppend:
		if len(args) == 2 {
			return valMakeStr(args[0].asStr("string-append").s + args[1].asStr("string-append").s)
		}
		var sb strings.Builder
		for _, a := range args {
			sb.WriteString(a.asStr("string-append").s)
		}
		return valMakeStr(sb.String())
	case biStringDowncase:
		return valMakeStr(strings.ToLower(args[0].asStr("string-downcase").s))
	case biCharCode:
		s := args[0].asStr("char-code").s
		if len(s) == 0 {
			die("char-code on empty string")
		}
		return valMakeInt(int64(s[0]))
	case biCharCodeAt:
		s := args[0].asStr("char-code-at").s
		idx := args[1].asInt("char-code-at")
		if idx < 0 {
			idx += int64(len(s))
		}
		if idx < 0 || int(idx) >= len(s) {
			die("char-code-at out of bounds")
		}
		return valMakeInt(int64(s[idx]))
	case biSymbolToString:
		if args[0].kind == valNil {
			return valMakeStr("nil")
		}
		if args[0].kind != valSym {
			die("symbol-to-string expects symbol")
		}
		return valMakeStr(ev.syms.name(SymID(args[0].num)))
	case biStringToSymbol:
		low := strings.ToLower(args[0].asStr("string-to-symbol").s)
		if low == "nil" {
			return Val{}
		}
		return valMakeSym(ev.syms.internString(low))
	case biStringToNumber:
		s := args[0].asStr("string-to-number").s
		v, err := strconv.ParseInt(s, 10, 64)
		if err != nil {
			return Val{}
		}
		return valMakeInt(v)
	case biNumberToString:
		if args[0].kind == valBigInt {
			return Val{kind: valStr, obj: args[0].obj}
		}
		return valMakeStr(strconv.FormatInt(args[0].asInt("number-to-string"), 10))
	case biFormatSexp:
		var sb strings.Builder
		formatVal(args[0], ev.syms, &sb)
		return valMakeStr(sb.String())
	case biMakeMap:
		return Val{kind: valMapKind, obj: &PersistentMap{}}
	case biMapGet:
		m := args[0].asMap("map-get")
		if v, ok := m.get(args[1], ev.syms); ok {
			return v
		}
		if len(args) >= 3 {
			return args[2]
		}
		return Val{}
	case biMapPut:
		m := args[0].asMap("map-put")
		return Val{kind: valMapKind, obj: m.put(args[1], args[2], ev.syms)}
	case biMapDel:
		m := args[0].asMap("map-del")
		return Val{kind: valMapKind, obj: m.del(args[1], ev.syms)}
	case biMapHas:
		m := args[0].asMap("map-has")
		_, ok := m.get(args[1], ev.syms)
		return valMakeBool(ok)
	case biMapLen:
		return valMakeInt(args[0].asMap("map-len").length)
	case biMapKeys:
		return hamtCollectKeys(args[0].asMap("map-keys").root, Val{})
	case biVec:
		cp := make([]Val, len(args))
		copy(cp, args)
		return Val{kind: valVecKind, obj: &VecVal{items: cp}}
	case biVecRef:
		if args[0].kind != valVecKind {
			die("vec-ref expects vector")
		}
		idx := args[1].asInt("vec-ref")
		items := args[0].obj.(*VecVal).items
		if idx < 0 || int(idx) >= len(items) {
			die("vec-ref out of bounds")
		}
		return items[idx]
	case biVecSet:
		if args[0].kind != valVecKind {
			die("vec-set expects vector")
		}
		idx := args[1].asInt("vec-set")
		items := args[0].obj.(*VecVal).items
		if idx < 0 || int(idx) >= len(items) {
			die("vec-set out of bounds")
		}
		items[idx] = args[2]
		return args[2]
	case biVecLen:
		if args[0].kind != valVecKind {
			die("vec-len expects vector")
		}
		return valMakeInt(int64(len(args[0].obj.(*VecVal).items)))
	case biPrint:
		if args[0].kind == valStr {
			fmt.Println(args[0].obj.(*StrVal).s)
		} else {
			var sb strings.Builder
			formatVal(args[0], ev.syms, &sb)
			fmt.Println(sb.String())
		}
		return Val{}
	case biError:
		if len(args) > 0 && args[0].kind == valStr {
			die("lisp error: %s", args[0].obj.(*StrVal).s)
		}
		die("lisp error")
		return Val{}
	default:
		die("unimplemented builtin %d", bi)
		return Val{}
	}
}

func (ev *evaluator) evalBuiltinArgs(bi BuiltinID, args []*irNode, env *envFrame) Val {
	n := len(args)
	var small [4]Val
	var vals []Val
	if n <= len(small) {
		vals = small[:n]
	} else {
		vals = make([]Val, n)
	}
	for i, a := range args {
		vals[i] = ev.evalNode(a, env, false)
	}
	return ev.applyBuiltin(bi, vals)
}

func (ev *evaluator) evalReuseFrame(args []*irNode, env *envFrame, newParent *envFrame) *envFrame {
	n := len(args)
	var small [4]Val
	var tmp []Val
	if n <= len(small) {
		tmp = small[:n]
	} else {
		tmp = make([]Val, n)
	}
	for i, a := range args {
		tmp[i] = ev.evalNode(a, env, false)
	}
	if !env.captured {
		env.parent = newParent
		env.slots = env.slots[:n]
		copy(env.slots, tmp)
		return env
	}
	frame := makeEnvFrame(newParent, n)
	copy(frame.slots, tmp)
	return frame
}

func (ev *evaluator) evalApplyArgs(args []*irNode, env *envFrame) []Val {
	if len(args) == 0 {
		return nil
	}
	last := len(args) - 1
	vals := make([]Val, 0, last+4)
	for i := 0; i < last; i++ {
		vals = append(vals, ev.evalNode(args[i], env, false))
	}
	tail := ev.evalNode(args[last], env, false)
	for tail.kind == valConsKind {
		c := tail.obj.(*ConsCell)
		vals = append(vals, c.car)
		tail = c.cdr
	}
	return vals
}

// Tail-call-optimized evaluator loop (O(1) Go stack across arbitrary tail depth).
func (ev *evaluator) evalNode(node *irNode, env *envFrame, owned bool) Val {
	for {
		switch node.kind {
		case irLit:
			return node.lit

		case irLocal:
			cur := env
			for d := node.depth; d > 0; d-- {
				cur = cur.parent
			}
			return cur.slots[node.slot]

		case irGlobal:
			if v, ok := ev.globals[node.sym]; ok {
				return v
			}
			die("unbound variable: %s", ev.syms.name(node.sym))
			return Val{}

		case irIf:
			if ev.evalNode(node.a, env, false).isTruthy() {
				node = node.b
			} else {
				node = node.c
			}

		case irLet:
			n := len(node.args)
			frame := makeEnvFrame(env, n)
			for i, init := range node.args {
				frame.slots[i] = ev.evalNode(init, env, false)
			}
			env = frame
			owned = true
			node = node.a

		case irAnd:
			n := len(node.args)
			if n == 0 {
				return valMakeSym(symT)
			}
			for i := 0; i < n-1; i++ {
				if !ev.evalNode(node.args[i], env, false).isTruthy() {
					return Val{}
				}
			}
			node = node.args[n-1]

		case irOr:
			n := len(node.args)
			if n == 0 {
				return Val{}
			}
			for i := 0; i < n-1; i++ {
				v := ev.evalNode(node.args[i], env, false)
				if v.isTruthy() {
					return v
				}
			}
			node = node.args[n-1]

		case irCond:
			var matched *irNode
			for i := range node.clauses {
				cl := &node.clauses[i]
				v := ev.evalNode(cl.test, env, false)
				if v.isTruthy() {
					if cl.body == nil {
						return v
					}
					matched = cl.body
					break
				}
			}
			if matched == nil {
				return Val{}
			}
			node = matched

		case irProgn:
			n := len(node.args)
			if n == 0 {
				return Val{}
			}
			for i := 0; i < n-1; i++ {
				ev.evalNode(node.args[i], env, false)
			}
			node = node.args[n-1]

		case irMakeClosure:
			for p := env; p != nil && !p.captured; p = p.parent {
				p.captured = true
			}
			return Val{kind: valClosureKind, obj: &ClosureVal{fnID: node.fnID, env: env}}

		case irCallBuiltin:
			args := node.args
			n := len(args)
			// Fast-path inline dispatch for hot 1..3 arg builtins (zero slice/stack-buffer overhead).
			switch node.bi {
			case biAdd:
				if n == 2 {
					return valMakeInt(ev.evalNode(args[0], env, false).asInt("+") + ev.evalNode(args[1], env, false).asInt("+"))
				}
				if n == 3 {
					a0 := ev.evalNode(args[0], env, false).asInt("+")
					a1 := ev.evalNode(args[1], env, false).asInt("+")
					a2 := ev.evalNode(args[2], env, false).asInt("+")
					return valMakeInt(a0 + a1 + a2)
				}
			case biSub:
				if n == 2 {
					return valMakeInt(ev.evalNode(args[0], env, false).asInt("-") - ev.evalNode(args[1], env, false).asInt("-"))
				}
			case biMul:
				if n == 2 {
					return valMakeInt(ev.evalNode(args[0], env, false).asInt("*") * ev.evalNode(args[1], env, false).asInt("*"))
				}
			case biMod:
				if n == 2 {
					a := ev.evalNode(args[0], env, false).asInt("mod")
					b := ev.evalNode(args[1], env, false).asInt("mod")
					if b == 0 {
						dieMsg("mod", "modulo by zero")
					}
					r := a % b
					if r != 0 && (r < 0) != (b < 0) {
						r += b
					}
					return valMakeInt(r)
				}
			case biGe:
				if n == 2 {
					return valMakeBool(ev.evalNode(args[0], env, false).asInt(">=") >= ev.evalNode(args[1], env, false).asInt(">="))
				}
			case biLe:
				if n == 2 {
					return valMakeBool(ev.evalNode(args[0], env, false).asInt("<=") <= ev.evalNode(args[1], env, false).asInt("<="))
				}
			case biNumEq:
				if n == 2 {
					return valMakeBool(ev.evalNode(args[0], env, false).asInt("=") == ev.evalNode(args[1], env, false).asInt("="))
				}
			case biLt:
				if n == 2 {
					return valMakeBool(ev.evalNode(args[0], env, false).asInt("<") < ev.evalNode(args[1], env, false).asInt("<"))
				}
			case biGt:
				if n == 2 {
					return valMakeBool(ev.evalNode(args[0], env, false).asInt(">") > ev.evalNode(args[1], env, false).asInt(">"))
				}
			case biCons:
				if n == 2 {
					return valCons(ev.evalNode(args[0], env, false), ev.evalNode(args[1], env, false))
				}
			case biCar:
				if n == 1 {
					v := ev.evalNode(args[0], env, false)
					if v.kind == valNil {
						return Val{}
					}
					if v.kind != valConsKind {
						dieMsg("car", "expects pair")
					}
					return v.obj.(*ConsCell).car
				}
			case biCdr:
				if n == 1 {
					v := ev.evalNode(args[0], env, false)
					if v.kind == valNil {
						return Val{}
					}
					if v.kind != valConsKind {
						dieMsg("cdr", "expects pair")
					}
					return v.obj.(*ConsCell).cdr
				}
			case biCadr:
				if n == 1 {
					x := ev.evalNode(args[0], env, false)
					if x.kind != valConsKind {
						return Val{}
					}
					x = x.obj.(*ConsCell).cdr
					if x.kind != valConsKind {
						return Val{}
					}
					return x.obj.(*ConsCell).car
				}
			case biNull, biNot:
				if n == 1 {
					return valMakeBool(ev.evalNode(args[0], env, false).kind == valNil)
				}
			case biNumberp:
				if n == 1 {
					k := ev.evalNode(args[0], env, false).kind
					return valMakeBool(k == valInt || k == valBigInt)
				}
			case biSymbolp:
				if n == 1 {
					return valMakeBool(ev.evalNode(args[0], env, false).kind == valSym)
				}
			case biEq:
				if n == 2 {
					return valMakeBool(valEq(ev.evalNode(args[0], env, false), ev.evalNode(args[1], env, false)))
				}
			case biEqual:
				if n == 2 {
					return valMakeBool(valEqual(ev.evalNode(args[0], env, false), ev.evalNode(args[1], env, false)))
				}
			case biNth:
				if n == 2 {
					idx := ev.evalNode(args[0], env, false).asInt("nth")
					cur := ev.evalNode(args[1], env, false)
					if idx < 0 {
						return Val{}
					}
					for idx > 0 && cur.kind == valConsKind {
						cur = cur.obj.(*ConsCell).cdr
						idx--
					}
					if cur.kind == valConsKind {
						return cur.obj.(*ConsCell).car
					}
					return Val{}
				}
			case biMapGet:
				if n == 2 {
					m := ev.evalNode(args[0], env, false).asMap("map-get")
					k := ev.evalNode(args[1], env, false)
					if v, ok := m.get(k, ev.syms); ok {
						return v
					}
					return Val{}
				}
			case biMapPut:
				if n == 3 {
					m := ev.evalNode(args[0], env, false).asMap("map-put")
					k := ev.evalNode(args[1], env, false)
					v := ev.evalNode(args[2], env, false)
					return Val{kind: valMapKind, obj: m.put(k, v, ev.syms)}
				}
			}
			return ev.evalBuiltinArgs(node.bi, args, env)

		case irCallUser:
			n := len(node.args)
			fdef := &ev.funcs[node.fnID]
			if n != fdef.arity {
				die("arity mismatch: expected %d, got %d", fdef.arity, n)
			}
			if owned && env != nil && !env.captured && cap(env.slots) >= n {
				env = ev.evalReuseFrame(node.args, env, nil)
				owned = true
				node = fdef.body
				continue
			}
			frame := makeEnvFrame(nil, n)
			for i, a := range node.args {
				frame.slots[i] = ev.evalNode(a, env, false)
			}
			env = frame
			owned = true
			node = fdef.body

		case irFuncall, irCallDyn:
			callee := ev.evalNode(node.a, env, false)
			n := len(node.args)
			switch callee.kind {
			case valBuiltinKind:
				return ev.evalBuiltinArgs(BuiltinID(callee.num), node.args, env)
			case valUserFnKind:
				fdef := &ev.funcs[int(callee.num)]
				if n != fdef.arity {
					die("arity mismatch: expected %d, got %d", fdef.arity, n)
				}
				frame := makeEnvFrame(nil, n)
				for i, a := range node.args {
					frame.slots[i] = ev.evalNode(a, env, false)
				}
				env = frame
				owned = true
				node = fdef.body
			case valClosureKind:
				cl := callee.obj.(*ClosureVal)
				fdef := &ev.funcs[cl.fnID]
				if n != fdef.arity {
					die("closure arity mismatch: expected %d, got %d", fdef.arity, n)
				}
				if owned && env != nil && !env.captured && cap(env.slots) >= n {
					env = ev.evalReuseFrame(node.args, env, cl.env)
					owned = true
					node = fdef.body
					continue
				}
				frame := makeEnvFrame(cl.env, n)
				for i, a := range node.args {
					frame.slots[i] = ev.evalNode(a, env, false)
				}
				env = frame
				owned = true
				node = fdef.body
			default:
				dieMsg("funcall", "attempted to call non-function")
				return Val{}
			}

		case irApply:
			callee := ev.evalNode(node.a, env, false)
			vals := ev.evalApplyArgs(node.args, env)
			switch callee.kind {
			case valBuiltinKind:
				return ev.applyBuiltin(BuiltinID(callee.num), vals)
			case valUserFnKind:
				fdef := &ev.funcs[int(callee.num)]
				env = &envFrame{slots: vals}
				owned = true
				node = fdef.body
			case valClosureKind:
				cl := callee.obj.(*ClosureVal)
				fdef := &ev.funcs[cl.fnID]
				env = &envFrame{slots: vals, parent: cl.env}
				owned = true
				node = fdef.body
			default:
				dieMsg("apply", "attempted to apply non-function")
				return Val{}
			}
		}
	}
}

func cmdEvalSymbolic(path string) {
	src, err := os.ReadFile(path)
	if err != nil {
		die("cannot read '%s': %v", path, err)
	}
	syms := newSymTable(1024)
	parser := newParser(syms)
	forms := parser.parseAll(src)

	comp := newCompiler(parser, syms)

	type rawDefun struct {
		fid    int
		params []SymID
		bodies []uint32
	}
	type rawDefvar struct {
		name SymID
		init uint32
	}
	var defuns []rawDefun
	var defvars []rawDefvar

	for _, fID := range forms {
		f := parser.nodes[fID]
		if f.kind != nodeList || f.cnt < 3 {
			continue
		}
		off := int(f.val)
		xs := parser.children[off : off+int(f.cnt)]
		hNd := parser.nodes[xs[0]]
		nNd := parser.nodes[xs[1]]
		if hNd.kind != nodeSym || nNd.kind != nodeSym {
			continue
		}
		h := SymID(hNd.val)
		nm := SymID(nNd.val)
		if (h == symDefun || h == symDefunLocal || h == symDef || h == symDefLocal) && len(xs) >= 4 {
			var params []SymID
			pNd := parser.nodes[xs[2]]
			if pNd.kind == nodeList {
				pOff := int(pNd.val)
				for i := pOff; i < pOff+int(pNd.cnt); i++ {
					el := parser.nodes[parser.children[i]]
					if el.kind == nodeSym {
						params = append(params, SymID(el.val))
					}
				}
			}
			fid := len(comp.funcs)
			comp.defunIDs[nm] = fid
			comp.funcs = append(comp.funcs, fnDef{arity: len(params)})
			defuns = append(defuns, rawDefun{fid: fid, params: params, bodies: xs[3:]})
		} else if h == symDefvar && len(xs) >= 3 {
			defvars = append(defvars, rawDefvar{name: nm, init: xs[2]})
		}
	}

	var scopes [][]SymID
	for _, d := range defuns {
		scopes = append(scopes[:0], d.params)
		comp.funcs[d.fid].body = comp.compileBody(d.bodies, &scopes)
	}
	type compiledDefvar struct {
		name SymID
		node *irNode
	}
	cDefvars := make([]compiledDefvar, len(defvars))
	for i, dv := range defvars {
		scopes = scopes[:0]
		cDefvars[i] = compiledDefvar{name: dv.name, node: comp.compileExpr(dv.init, &scopes)}
	}

	benchMainSym := syms.internString("bench-main")
	mainID, ok := comp.defunIDs[benchMainSym]
	if !ok {
		die("bench-main not defined in '%s'", path)
	}

	ev := &evaluator{
		syms:    syms,
		funcs:   comp.funcs,
		globals: make(map[SymID]Val),
	}
	for _, dv := range cDefvars {
		ev.globals[dv.name] = ev.evalNode(dv.node, nil, false)
	}

	res := ev.evalNode(ev.funcs[mainID].body, &envFrame{}, true)
	var sb strings.Builder
	formatVal(res, syms, &sb)
	fmt.Printf("EVAL %s\n", sb.String())
}

// ============================================================================
// 7. Workload 3: parallel-batch <repo-root> <workers>
// ============================================================================

var parRelFiles = [18]string{
	"src/xa_comp_mac.aln",
	"src/xa_comp_traits.aln",
	"src/xa_comp_types.aln",
	"src/xa_comp_o2.aln",
	"src/xa_comp_caps.aln",
	"tools/xa_self_test.aln",
	"src/xa_be_a64.aln",
	"src/xa_be_x64.aln",
	"src/xa_air_lower.aln",
	"tools/xa_eval_ext.aln",
	"tools/xa_xao_linker.aln",
	"src/xa_comp_mod.aln",
	"src/xa_air_rt_w1_data.aln",
	"src/xa_air.aln",
	"tools/xa_cli.aln",
	"src/xa_ir_asm.aln",
	"src/xa_stdlib_embed.aln",
	"src/xa_stdlib.aln",
}

func cmdParallelBatch(repoRoot string, workers int) {
	const totalJobs = 72
	if workers < 1 {
		workers = 1
	}
	if workers > totalJobs {
		workers = totalJobs
	}

	var paths [18]string
	for i, rel := range parRelFiles {
		paths[i] = filepath.Join(repoRoot, rel)
	}

	type parResult struct {
		defuns int64
		forms  int64
		nodes  int64
	}
	results := make([]parResult, workers)
	var nextJob atomic.Int64
	var wg sync.WaitGroup
	wg.Add(workers)

	for w := 0; w < workers; w++ {
		go func(wid int) {
			defer wg.Done()
			syms := newSymTable(4096)
			parser := newParser(syms)
			fileBuf := make([]byte, 0, 128*1024)
			var defuns, forms, nodes int64

			for {
				job := int(nextJob.Add(1) - 1)
				if job >= totalJobs {
					break
				}
				syms.reset()
				fileBuf = readFileInto(paths[job/4], fileBuf)
				parsed := parser.parseAll(fileBuf)
				forms += int64(len(parsed))
				for _, fID := range parsed {
					nodes += parser.countNodes(fID)
					f := parser.nodes[fID]
					if (f.kind == nodeList || f.kind == nodeDotted) && f.cnt >= 3 {
						hNd := parser.nodes[parser.children[int(f.val)]]
						if hNd.kind == nodeSym {
							h := SymID(hNd.val)
							if h == symDefun || h == symDefunLocal || h == symDef || h == symDefLocal {
								defuns++
							}
						}
					}
				}
			}
			results[wid] = parResult{defuns: defuns, forms: forms, nodes: nodes}
		}(w)
	}
	wg.Wait()

	var totalDefuns, totalForms, totalNodes int64
	for _, r := range results {
		totalDefuns += r.defuns
		totalForms += r.forms
		totalNodes += r.nodes
	}
	fmt.Printf("PAR files=%d defuns=%d forms=%d nodes=%d\n",
		totalJobs, totalDefuns, totalForms, totalNodes)
}

// ============================================================================
// 8. Workload 4: live-codegen <n-funcs> <iters-per-func> (Go plugins)
// ============================================================================

func cmdLiveCodegen(nFuncs, iters int64) {
	tmpDir, err := os.MkdirTemp("", "ma_go_gen_")
	if err != nil {
		die("cannot create temp dir: %v", err)
	}
	defer os.RemoveAll(tmpDir)

	goModPath := filepath.Join(tmpDir, "go.mod")
	if err := os.WriteFile(goModPath, []byte("module genmod\n\ngo 1.21\n"), 0644); err != nil {
		die("cannot write go.mod: %v", err)
	}

	env := append(os.Environ(), "GOWORK=off")
	var checksum int64

	for k := int64(0); k < nFuncs; k++ {
		fnName := fmt.Sprintf("GenFn_%d", k)
		srcPath := filepath.Join(tmpDir, fmt.Sprintf("gen_%d.go", k))
		soPath := filepath.Join(tmpDir, fmt.Sprintf("gen_%d.so", k))

		src := fmt.Sprintf(
			"package main\n\n"+
				"func %s(n int64) int64 {\n"+
				"\tacc := int64(%d)\n"+
				"\tm := int64(%d)\n"+
				"\tc := int64(%d)\n"+
				"\td := int64(%d)\n"+
				"\tfor i := int64(0); i < n; i++ {\n"+
				"\t\tif acc%%d == 0 {\n"+
				"\t\t\tacc = (acc*m + c + i*3) %% 1048576\n"+
				"\t\t} else {\n"+
				"\t\t\tacc = (acc*(m+2) + c + i) %% 1048576\n"+
				"\t\t}\n"+
				"\t}\n"+
				"\treturn acc\n"+
				"}\n",
			fnName, k+7, k*7+13, k*11+31, k+3,
		)

		if err := os.WriteFile(srcPath, []byte(src), 0644); err != nil {
			die("cannot write '%s': %v", srcPath, err)
		}

		cmd := exec.Command("go", "build", "-buildmode=plugin", "-o", soPath, srcPath)
		cmd.Dir = tmpDir
		cmd.Env = env
		if out, err := cmd.CombinedOutput(); err != nil {
			die("go plugin build failed for '%s': %v\n%s", srcPath, err, string(out))
		}

		plug, err := plugin.Open(soPath)
		if err != nil {
			die("plugin.Open failed for '%s': %v", soPath, err)
		}
		sym, err := plug.Lookup(fnName)
		if err != nil {
			die("plugin.Lookup failed for '%s': %v", fnName, err)
		}
		fn, ok := sym.(func(int64) int64)
		if !ok {
			die("unexpected signature for '%s'", fnName)
		}
		checksum += fn(iters)

		_ = os.Remove(srcPath)
		_ = os.Remove(soPath)
	}

	fmt.Printf("CODEGEN n=%d checksum=%d\n", nFuncs, checksum)
}

// ============================================================================
// 9. CLI Entrypoint
// ============================================================================

func parseCLIInt64(s, label string) int64 {
	v, err := strconv.ParseInt(s, 10, 64)
	if err != nil {
		die("invalid integer for %s: '%s'", label, s)
	}
	return v
}

func usage() {
	fmt.Fprintf(os.Stderr,
		"Usage:\n"+
			"  mini_alien parse-audit <aln-file>\n"+
			"  mini_alien eval-symbolic <bench/workload_eval.aln>\n"+
			"  mini_alien parallel-batch <repo-root> <workers>\n"+
			"  mini_alien live-codegen <n-funcs> <iters-per-func>\n")
	os.Exit(2)
}

func main() {
	if len(os.Args) < 2 {
		usage()
	}
	switch os.Args[1] {
	case "parse-audit":
		if len(os.Args) != 3 {
			usage()
		}
		cmdParseAudit(os.Args[2])
	case "eval-symbolic":
		if len(os.Args) != 3 {
			usage()
		}
		cmdEvalSymbolic(os.Args[2])
	case "parallel-batch":
		if len(os.Args) != 4 {
			usage()
		}
		workers := int(parseCLIInt64(os.Args[3], "workers"))
		cmdParallelBatch(os.Args[2], workers)
	case "live-codegen":
		if len(os.Args) != 4 {
			usage()
		}
		nFuncs := parseCLIInt64(os.Args[2], "n-funcs")
		iters := parseCLIInt64(os.Args[3], "iters-per-func")
		if nFuncs < 0 || iters < 0 {
			die("n-funcs and iters-per-func must be non-negative")
		}
		cmdLiveCodegen(nFuncs, iters)
	default:
		usage()
	}
}
