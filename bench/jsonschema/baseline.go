// Go comparator for bench/jsonschema: JSON Schema subset validator compiled to closures, RFC 6902 diff/apply and the
// ten benchmark queries as native code (standard library only).
// Usage: baseline <verify|validate|patch|query> <fixture-dir>
package main

import (
	"bufio"
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"math"
	"os"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"time"
	"unicode/utf8"
)

type obj = map[string]interface{}
type arr = []interface{}
type check func(interface{}) bool

func isNum(x interface{}) bool { _, ok := x.(float64); return ok }

// same is JSON equality (numbers by value, booleans never equal numbers).
func same(a, b interface{}) bool {
	switch av := a.(type) {
	case nil:
		return b == nil
	case bool:
		bv, ok := b.(bool)
		return ok && av == bv
	case float64:
		bv, ok := b.(float64)
		return ok && av == bv
	case string:
		bv, ok := b.(string)
		return ok && av == bv
	case arr:
		bv, ok := b.(arr)
		if !ok || len(av) != len(bv) {
			return false
		}
		for i := range av {
			if !same(av[i], bv[i]) {
				return false
			}
		}
		return true
	case obj:
		bv, ok := b.(obj)
		if !ok || len(av) != len(bv) {
			return false
		}
		for k, v := range av {
			w, ok := bv[k]
			if !ok || !same(v, w) {
				return false
			}
		}
		return true
	}
	return false
}

var types = map[string]check{
	"null":    func(x interface{}) bool { return x == nil },
	"boolean": func(x interface{}) bool { _, ok := x.(bool); return ok },
	"integer": func(x interface{}) bool { f, ok := x.(float64); return ok && f == math.Trunc(f) },
	"number":  isNum,
	"string":  func(x interface{}) bool { _, ok := x.(string); return ok },
	"array":   func(x interface{}) bool { _, ok := x.(arr); return ok },
	"object":  func(x interface{}) bool { _, ok := x.(obj); return ok },
}

type compiler struct {
	root obj
	refs map[string]check
}

func (c *compiler) ref(r string) check {
	if f, ok := c.refs[r]; ok && f != nil {
		return f
	}
	var node interface{} = c.root
	for _, tok := range strings.Split(r[2:], "/") {
		node = node.(obj)[strings.ReplaceAll(strings.ReplaceAll(tok, "~1", "/"), "~0", "~")]
	}
	f := c.compile(node)
	c.refs[r] = f
	return f
}

func num(v interface{}) float64 { return v.(float64) }

func (c *compiler) compile(sv interface{}) check {
	if b, ok := sv.(bool); ok {
		return func(interface{}) bool { return b }
	}
	s := sv.(obj)
	var cs []check
	add := func(f check) { cs = append(cs, f) }
	if r, ok := s["$ref"].(string); ok {
		add(func(x interface{}) bool { return c.ref(r)(x) })
	}
	if t, ok := s["type"]; ok {
		var ts []check
		if list, ok := t.(arr); ok {
			for _, n := range list {
				ts = append(ts, types[n.(string)])
			}
		} else {
			ts = append(ts, types[t.(string)])
		}
		add(func(x interface{}) bool {
			for _, f := range ts {
				if f(x) {
					return true
				}
			}
			return false
		})
	}
	if e, ok := s["enum"].(arr); ok {
		add(func(x interface{}) bool {
			for _, v := range e {
				if same(x, v) {
					return true
				}
			}
			return false
		})
	}
	if cv, ok := s["const"]; ok {
		add(func(x interface{}) bool { return same(x, cv) })
	}
	numCheck := func(kw string, ok func(x, m float64) bool) {
		if mv, has := s[kw]; has {
			m := num(mv)
			add(func(x interface{}) bool { f, isf := x.(float64); return !isf || ok(f, m) })
		}
	}
	numCheck("minimum", func(x, m float64) bool { return x >= m })
	numCheck("maximum", func(x, m float64) bool { return x <= m })
	numCheck("exclusiveMinimum", func(x, m float64) bool { return x > m })
	numCheck("exclusiveMaximum", func(x, m float64) bool { return x < m })
	numCheck("multipleOf", func(x, m float64) bool { q := x / m; return q == math.Trunc(q) })
	lenCheck := func(kw string, ok func(n, m int) bool) {
		if mv, has := s[kw]; has {
			m := int(num(mv))
			add(func(x interface{}) bool { str, iss := x.(string); return !iss || ok(utf8.RuneCountInString(str), m) })
		}
	}
	lenCheck("minLength", func(n, m int) bool { return n >= m })
	lenCheck("maxLength", func(n, m int) bool { return n <= m })
	if p, ok := s["pattern"].(string); ok {
		rx := regexp.MustCompile(p)
		add(func(x interface{}) bool { str, iss := x.(string); return !iss || rx.MatchString(str) })
	}
	cntCheck := func(kw string, ok func(n, m int) bool) {
		if mv, has := s[kw]; has {
			m := int(num(mv))
			add(func(x interface{}) bool { a, isa := x.(arr); return !isa || ok(len(a), m) })
		}
	}
	cntCheck("minItems", func(n, m int) bool { return n >= m })
	cntCheck("maxItems", func(n, m int) bool { return n <= m })
	if u, ok := s["uniqueItems"].(bool); ok && u {
		add(func(x interface{}) bool {
			a, isa := x.(arr)
			if !isa {
				return true
			}
			for i := range a {
				for j := i + 1; j < len(a); j++ {
					if same(a[i], a[j]) {
						return false
					}
				}
			}
			return true
		})
	}
	if it, ok := s["items"]; ok {
		f := c.compile(it)
		add(func(x interface{}) bool {
			a, isa := x.(arr)
			if !isa {
				return true
			}
			for _, e := range a {
				if !f(e) {
					return false
				}
			}
			return true
		})
	}
	if req, ok := s["required"].(arr); ok {
		add(func(x interface{}) bool {
			o, iso := x.(obj)
			if !iso {
				return true
			}
			for _, k := range req {
				if _, has := o[k.(string)]; !has {
					return false
				}
			}
			return true
		})
	}
	_, hasProps := s["properties"]
	_, hasAddl := s["additionalProperties"]
	if hasProps || hasAddl {
		props := map[string]check{}
		if ps, ok := s["properties"].(obj); ok {
			for k, v := range ps {
				props[k] = c.compile(v)
			}
		}
		var addl check
		if hasAddl {
			addl = c.compile(s["additionalProperties"])
		}
		add(func(x interface{}) bool {
			o, iso := x.(obj)
			if !iso {
				return true
			}
			for k, v := range o {
				if f, has := props[k]; has {
					if !f(v) {
						return false
					}
				} else if addl != nil && !addl(v) {
					return false
				}
			}
			return true
		})
	}
	for _, kw := range []string{"allOf", "anyOf", "oneOf"} {
		list, ok := s[kw].(arr)
		if !ok {
			continue
		}
		var fs []check
		for _, t := range list {
			fs = append(fs, c.compile(t))
		}
		mode := kw
		add(func(x interface{}) bool {
			n := 0
			for _, f := range fs {
				if f(x) {
					n++
					if mode == "anyOf" {
						return true
					}
				} else if mode == "allOf" {
					return false
				}
			}
			switch mode {
			case "allOf":
				return true
			case "anyOf":
				return false
			}
			return n == 1
		})
	}
	if nv, ok := s["not"]; ok {
		f := c.compile(nv)
		add(func(x interface{}) bool { return !f(x) })
	}
	return func(x interface{}) bool {
		for _, f := range cs {
			if !f(x) {
				return false
			}
		}
		return true
	}
}

func esc(t string) string { return strings.ReplaceAll(strings.ReplaceAll(t, "~", "~0"), "/", "~1") }
func unesc(t string) string { return strings.ReplaceAll(strings.ReplaceAll(t, "~1", "/"), "~0", "~") }

type op struct {
	kind, path, from string
	value            interface{}
}

func diff(a, b interface{}, path string, ops []op) []op {
	ao, aIsObj := a.(obj)
	bo, bIsObj := b.(obj)
	if aIsObj && bIsObj {
		for k := range ao {
			if _, has := bo[k]; !has {
				ops = append(ops, op{kind: "remove", path: path + "/" + esc(k)})
			}
		}
		for k, v := range bo {
			if av, has := ao[k]; has {
				ops = diff(av, v, path+"/"+esc(k), ops)
			} else {
				ops = append(ops, op{kind: "add", path: path + "/" + esc(k), value: v})
			}
		}
		return ops
	}
	aa, aIsArr := a.(arr)
	ba, bIsArr := b.(arr)
	if aIsArr && bIsArr {
		n := len(aa)
		if len(ba) < n {
			n = len(ba)
		}
		for i := 0; i < n; i++ {
			ops = diff(aa[i], ba[i], path+"/"+strconv.Itoa(i), ops)
		}
		for i := n; i < len(ba); i++ {
			ops = append(ops, op{kind: "add", path: path + "/" + strconv.Itoa(i), value: ba[i]})
		}
		for i := len(aa) - 1; i >= n; i-- {
			ops = append(ops, op{kind: "remove", path: path + "/" + strconv.Itoa(i)})
		}
		return ops
	}
	if !same(a, b) {
		ops = append(ops, op{kind: "replace", path: path, value: b})
	}
	return ops
}

func deepCopy(x interface{}) interface{} {
	switch v := x.(type) {
	case obj:
		o := make(obj, len(v))
		for k, e := range v {
			o[k] = deepCopy(e)
		}
		return o
	case arr:
		a := make(arr, len(v))
		for i, e := range v {
			a[i] = deepCopy(e)
		}
		return a
	}
	return x
}

func toks(p string) []string {
	parts := strings.Split(p, "/")[1:]
	for i := range parts {
		parts[i] = unesc(parts[i])
	}
	return parts
}

// set replaces the container at toks inside doc (Go slices may move when they grow).
func edit(doc interface{}, ts []string, fn func(interface{}) interface{}) interface{} {
	if len(ts) == 0 {
		return fn(doc)
	}
	switch v := doc.(type) {
	case obj:
		v[ts[0]] = edit(v[ts[0]], ts[1:], fn)
		return v
	case arr:
		i, _ := strconv.Atoi(ts[0])
		v[i] = edit(v[i], ts[1:], fn)
		return v
	}
	panic("bad path")
}

func walk(doc interface{}, ts []string) interface{} {
	for _, t := range ts {
		switch v := doc.(type) {
		case obj:
			doc = v[t]
		case arr:
			i, _ := strconv.Atoi(t)
			doc = v[i]
		}
	}
	return doc
}

func applyOne(doc interface{}, kind string, ts []string, value interface{}) interface{} {
	if len(ts) == 0 {
		return deepCopy(value)
	}
	last := ts[len(ts)-1]
	return edit(doc, ts[:len(ts)-1], func(parent interface{}) interface{} {
		switch p := parent.(type) {
		case obj:
			if kind == "remove" {
				delete(p, last)
			} else {
				p[last] = deepCopy(value)
			}
			return p
		case arr:
			i := len(p)
			if last != "-" {
				i, _ = strconv.Atoi(last)
			}
			switch kind {
			case "add":
				p = append(p, nil)
				copy(p[i+1:], p[i:])
				p[i] = deepCopy(value)
			case "remove":
				p = append(p[:i], p[i+1:]...)
			default:
				p[i] = deepCopy(value)
			}
			return p
		}
		panic("bad parent")
	})
}

func applyPatch(doc interface{}, ops []op) interface{} {
	doc = deepCopy(doc)
	for _, o := range ops {
		ts := toks(o.path)
		switch o.kind {
		case "move", "copy":
			fts := toks(o.from)
			v := deepCopy(walk(doc, fts))
			if o.kind == "move" {
				doc = applyOne(doc, "remove", fts, nil)
			}
			doc = applyOne(doc, "add", ts, v)
		case "test":
			if !same(walk(doc, ts), o.value) {
				panic("test failed")
			}
		default:
			doc = applyOne(doc, o.kind, ts, o.value)
		}
	}
	return doc
}

func field(x interface{}, k string) interface{} {
	if o, ok := x.(obj); ok {
		return o[k]
	}
	return nil
}

func query(d interface{}, i int) interface{} {
	items, _ := field(d, "items").(arr)
	switch i {
	case 0:
		if field(d, "items") == nil {
			return nil
		}
		out := arr{}
		for _, it := range items {
			q, ok := field(it, "qty").(float64)
			if s := field(it, "sku"); ok && q > 2 && s != nil {
				out = append(out, s)
			}
		}
		return out
	case 1:
		s := 0.0
		for _, it := range items {
			if q, ok := field(it, "qty").(float64); ok {
				s += q
			}
		}
		return s
	case 2:
		return field(field(d, "customer"), "email")
	case 3:
		var m interface{}
		for _, it := range items {
			if p, ok := field(it, "price").(float64); ok && (m == nil || p > m.(float64)) {
				m = p
			}
		}
		return m
	case 4:
		return float64(len(items))
	case 5:
		s := append(arr{}, items...)
		sort.SliceStable(s, func(a, b int) bool { return num(field(s[a], "price")) < num(field(s[b], "price")) })
		if len(s) == 0 {
			return nil
		}
		return field(s[0], "sku")
	case 6:
		return obj{"id": field(d, "id"), "n": float64(len(items)), "vip": field(field(d, "customer"), "vip")}
	case 7:
		n := 0.0
		for _, it := range items {
			p, okp := field(it, "price").(float64)
			q, okq := field(it, "qty").(float64)
			if okp && p >= 10 && okq && q < 5 {
				n++
			}
		}
		return n
	case 8:
		tags, _ := field(d, "tags").(arr)
		for _, t := range tags {
			if same(t, "gift") {
				return true
			}
		}
		return false
	}
	if field(d, "status") != "paid" {
		return false
	}
	t, ok := field(d, "total").(float64)
	if !ok {
		return nil
	}
	return t > 100
}

func quote(buf *bytes.Buffer, s string) {
	buf.WriteByte('"')
	for i := 0; i < len(s); i++ {
		c := s[i]
		switch {
		case c == '"':
			buf.WriteString("\\\"")
		case c == '\\':
			buf.WriteString("\\\\")
		case c == '\n':
			buf.WriteString("\\n")
		case c == '\r':
			buf.WriteString("\\r")
		case c == '\t':
			buf.WriteString("\\t")
		case c == '\b':
			buf.WriteString("\\b")
		case c == '\f':
			buf.WriteString("\\f")
		case c < 0x20:
			fmt.Fprintf(buf, "\\u%04x", c)
		default:
			buf.WriteByte(c)
		}
	}
	buf.WriteByte('"')
}

func canon(x interface{}, buf *bytes.Buffer) {
	switch v := x.(type) {
	case nil:
		buf.WriteString("null")
	case bool:
		if v {
			buf.WriteString("true")
		} else {
			buf.WriteString("false")
		}
	case float64:
		if v == math.Trunc(v) && math.Abs(v) < 9e15 {
			buf.WriteString(strconv.FormatInt(int64(v), 10))
		} else {
			buf.WriteString(strconv.FormatFloat(v, 'f', -1, 64))
		}
	case string:
		quote(buf, v)
	case arr:
		buf.WriteByte('[')
		for i, e := range v {
			if i > 0 {
				buf.WriteByte(',')
			}
			canon(e, buf)
		}
		buf.WriteByte(']')
	case obj:
		keys := make([]string, 0, len(v))
		for k := range v {
			keys = append(keys, k)
		}
		sort.Strings(keys)
		buf.WriteByte('{')
		for i, k := range keys {
			if i > 0 {
				buf.WriteByte(',')
			}
			quote(buf, k)
			buf.WriteByte(':')
			canon(v[k], buf)
		}
		buf.WriteByte('}')
	}
}

func digest(values []interface{}) string {
	var buf bytes.Buffer
	for _, v := range values {
		canon(v, &buf)
		buf.WriteByte('\n')
	}
	sum := sha256.Sum256(buf.Bytes())
	return hex.EncodeToString(sum[:])
}

func load(path string) []interface{} {
	f, err := os.Open(path)
	if err != nil {
		panic(err)
	}
	defer f.Close()
	var out []interface{}
	sc := bufio.NewScanner(f)
	sc.Buffer(make([]byte, 1<<20), 1<<26)
	for sc.Scan() {
		if len(bytes.TrimSpace(sc.Bytes())) == 0 {
			continue
		}
		var v interface{}
		if err := json.Unmarshal(sc.Bytes(), &v); err != nil {
			panic(err)
		}
		out = append(out, v)
	}
	return out
}

func runValidate(schema obj, orders []interface{}) string {
	c := &compiler{root: schema, refs: map[string]check{}}
	f := c.compile(schema)
	b := make([]byte, len(orders))
	for i, o := range orders {
		if f(o) {
			b[i] = '1'
		} else {
			b[i] = '0'
		}
	}
	return string(b)
}

func runPatch(pairs []interface{}) []interface{} {
	out := make([]interface{}, 0, len(pairs))
	for _, p := range pairs {
		ab := p.(arr)
		r := applyPatch(ab[0], diff(ab[0], ab[1], "", nil))
		if !same(r, ab[1]) {
			panic("round trip mismatch")
		}
		out = append(out, r)
	}
	return out
}

func runQuery(orders []interface{}) []interface{} {
	out := make([]interface{}, 0, 20000)
	for _, d := range orders[:2000] {
		for i := 0; i < 10; i++ {
			out = append(out, query(d, i))
		}
	}
	return out
}

func main() {
	action, dir := os.Args[1], os.Args[2]
	raw, err := os.ReadFile(dir + "/schema.json")
	if err != nil {
		panic(err)
	}
	var schema obj
	if err := json.Unmarshal(raw, &schema); err != nil {
		panic(err)
	}
	orders := load(dir + "/orders.jsonl")
	var pairs []interface{}
	if action == "patch" || action == "verify" {
		pairs = load(dir + "/pairs.jsonl")
	}
	t0 := time.Now()
	switch action {
	case "validate":
		runValidate(schema, orders)
	case "patch":
		runPatch(pairs)
	case "query":
		runQuery(orders)
	default:
		v := runValidate(schema, orders)
		p := runPatch(pairs)
		q := runQuery(orders)
		vs := sha256.Sum256([]byte(v))
		fmt.Printf("validate %d %s\n", strings.Count(v, "1"), hex.EncodeToString(vs[:]))
		fmt.Printf("patch %d %s\n", len(p), digest(p))
		fmt.Printf("query %d %s\n", len(q), digest(q))
		return
	}
	fmt.Printf("%.3f\n", float64(time.Since(t0).Nanoseconds())/1e6)
}
