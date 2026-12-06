// [Alien pure view (go) | 124 fns, 10 structs | 28 effectful]
// effects: spawn=6
package acr_h3

// Alien semantics helpers used below
type AlSym string

type AlPid[M any] any

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	default:
		return 0
	}
}
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alList(xs ...any) []any { return xs }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
}
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alRecvTimeout(ms int64) any { _ = ms; return nil }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
func alNarrow[T any](x any) T {
	var zero T
	if x == nil { return zero }
	if v, ok := x.(T); ok { return v }
	switch any(zero).(type) {
	case int64:
		if n, ok := x.(int); ok { return any(int64(n)).(T) }
		if p, ok := x.(*int64); ok && p != nil { return any(*p).(T) }
	case *int64:
		switch n := x.(type) {
		case int64: return any(&n).(T)
		case int: v := int64(n); return any(&v).(T)
		}
	case *string:
		if s, ok := x.(string); ok { return any(&s).(T) }
	case *bool:
		if b, ok := x.(bool); ok { return any(&b).(T) }
	case *float64:
		if f, ok := x.(float64); ok { return any(&f).(T) }
	}
	return x.(T)
}

// module acr_h3

// export: h3frame, h3data, h3headers, h3settings, h3goaway, h3cancelpush, h3maxpushid, h3unknown, h3request, h3response, h3server, h3client, make-h3request, h3request-method, h3request-path, h3request-authority, h3request-headers, h3request-body, make-h3response, h3response-status, h3response-headers, h3response-body, h3client-conn, qpack-static-count, qpack-static-entry, qpack-encode-int, qpack-decode-int, qpack-encode-field-section, qpack-decode-field-section, h3-encode-frame, h3-encode-frames, h3-decode-frames, h3-header-get, h3-parse-request, h3-parse-response, h3-control-check, h3-control-check-client, h3-request-frame-check, h3-uni-check, acr-h3-start, acr-h3-start-opts, acr-h3-port, acr-h3-stop, acr-h3-connect, acr-h3-request, acr-h3-goaway, acr-h3-client-polling, acr-h3-close

// import acr_quic as q

// Emit the continuation bytes of a prefix integer, 7 bits at a time.
// local
func qintTail(v int64, acc []string) string {
	if (v < 128) {
		return bytesConcat(reverse(alCons(bytesByte(v), acc)))
	} else {
		return qintTail(alShr(v, 7), alCons(bytesByte((128 | (v & 127))), acc))
	}
}

// Encode v with an n-bit prefix; flags supplies the bits above the prefix in the first byte.
func qpackEncodeInt(flags int64, n int64, v int64) string {
	maxp := alWrap((alWrap(alShl(1, n)) - 1))
	if (v < maxp) {
		return bytesByte((flags | v))
	} else {
		return alCat(bytesByte((flags | maxp)), qintTail(alWrap((v - maxp)), nil))
	}
}

// Largest prefix integer accepted (2^53 - 1), far below the fixnum range so sums never wrap.
// local
func qintMax() int64 {
	return 9007199254740991
}

// Fold continuation bytes, rejecting a shift beyond 49 bits and any value above qint-max, so a
// hostile encoding can never wrap into a negative index or length.
// local
func qintLoop(s string, off int64, acc int64, shift int64) *struct{ Head int64; Tail int64 } {
	if ((off >= alLen(s)) || (shift > 49)) {
		return nil
	} else if (alAt(s, off) < 128) {
		v := alWrap((acc + alWrap(alShl(alAt(s, off), shift))))
		if ((v < 0) || (v > qintMax())) {
			return nil
		} else {
			return alCons(v, alWrap((off + 1)))
		}
	} else {
		return qintLoop(
			s,
			alWrap((off + 1)),
			alWrap((acc + alWrap(alShl((alAt(s, off) & 127), shift)))),
			alWrap((shift + 7)),
		)
	}
}

// Decode an n-bit prefix integer at off as (value . next-offset), or nil when truncated/oversized.
func qpackDecodeInt(s string, off int64, n int64) *struct{ Head int64; Tail int64 } {
	if ((off < 0) || (off >= alLen(s)) || (n < 1) || (n > 8)) {
		return nil
	} else {
		maxp := alWrap((alWrap(alShl(1, n)) - 1))
		v := (alAt(s, off) & maxp)
		if (v < maxp) {
			return alCons(v, alWrap((off + 1)))
		} else {
			return qintLoop(s, alWrap((off + 1)), maxp, 0)
		}
	}
}

// Encode a raw (non-Huffman) string literal with an n-bit length prefix under flags.
// local
func qstr(flags int64, n int64, s string) string {
	return alCat(qpackEncodeInt(flags, n, alLen(s)), s)
}

// Decode a string literal whose H bit is bit n of the first byte; Huffman strings are rejected.
// local
func qstrDec(s string, off int64, n int64) *struct{ Head string; Tail int64 } {
	if ((off >= alLen(s)) || ((alAt(s, off) & alWrap(alShl(1, n))) == alWrap(alShl(1, n)))) {
		return nil
	} else {
		r := qpackDecodeInt(s, off, n)
		if ((r == nil) || (alHead(r) < 0) || (alWrap((alTail(r) + alHead(r))) > alLen(s))) {
			return nil
		} else {
			return alCons(alSub(s, alTail(r), alWrap((alTail(r) + alHead(r)))), alWrap((alTail(r) + alHead(r))))
		}
	}
}

// Static table names, indexed 0..98.
// local
func stNames() []string {
	return []any{
		":authority",
		":path",
		"age",
		"content-disposition",
		"content-length",
		"cookie",
		"date",
		"etag",
		"if-modified-since",
		"if-none-match",
		"last-modified",
		"link",
		"location",
		"referer",
		"set-cookie",
		":method",
		":method",
		":method",
		":method",
		":method",
		":method",
		":method",
		":scheme",
		":scheme",
		":status",
		":status",
		":status",
		":status",
		":status",
		"accept",
		"accept",
		"accept-encoding",
		"accept-ranges",
		"access-control-allow-headers",
		"access-control-allow-headers",
		"access-control-allow-origin",
		"cache-control",
		"cache-control",
		"cache-control",
		"cache-control",
		"cache-control",
		"cache-control",
		"content-encoding",
		"content-encoding",
		"content-type",
		"content-type",
		"content-type",
		"content-type",
		"content-type",
		"content-type",
		"content-type",
		"content-type",
		"content-type",
		"content-type",
		"content-type",
		"range",
		"strict-transport-security",
		"strict-transport-security",
		"strict-transport-security",
		"vary",
		"vary",
		"x-content-type-options",
		"x-xss-protection",
		":status",
		":status",
		":status",
		":status",
		":status",
		":status",
		":status",
		":status",
		":status",
		"accept-language",
		"access-control-allow-credentials",
		"access-control-allow-credentials",
		"access-control-allow-headers",
		"access-control-allow-methods",
		"access-control-allow-methods",
		"access-control-allow-methods",
		"access-control-expose-headers",
		"access-control-request-headers",
		"access-control-request-method",
		"access-control-request-method",
		"alt-svc",
		"authorization",
		"content-security-policy",
		"early-data",
		"expect-ct",
		"forwarded",
		"if-range",
		"origin",
		"purpose",
		"server",
		"timing-allow-origin",
		"upgrade-insecure-requests",
		"user-agent",
		"x-forwarded-for",
		"x-frame-options",
		"x-frame-options",
	}
}

// Static table values, indexed 0..98.
// local
func stValues() []string {
	return []any{
		"",
		"/",
		"0",
		"",
		"0",
		"",
		"",
		"",
		"",
		"",
		"",
		"",
		"",
		"",
		"",
		"CONNECT",
		"DELETE",
		"GET",
		"HEAD",
		"OPTIONS",
		"POST",
		"PUT",
		"http",
		"https",
		"103",
		"200",
		"304",
		"404",
		"503",
		"*/*",
		"application/dns-message",
		"gzip, deflate, br",
		"bytes",
		"cache-control",
		"content-type",
		"*",
		"max-age=0",
		"max-age=2592000",
		"max-age=604800",
		"no-cache",
		"no-store",
		"public, max-age=31536000",
		"br",
		"gzip",
		"application/dns-message",
		"application/javascript",
		"application/json",
		"application/x-www-form-urlencoded",
		"image/gif",
		"image/jpeg",
		"image/png",
		"text/css",
		"text/html; charset=utf-8",
		"text/plain",
		"text/plain;charset=utf-8",
		"bytes=0-",
		"max-age=31536000",
		"max-age=31536000; includesubdomains",
		"max-age=31536000; includesubdomains; preload",
		"accept-encoding",
		"origin",
		"nosniff",
		"1; mode=block",
		"100",
		"204",
		"206",
		"302",
		"400",
		"403",
		"421",
		"425",
		"500",
		"",
		"FALSE",
		"TRUE",
		"*",
		"get",
		"get, post, options",
		"options",
		"content-length",
		"content-type",
		"get",
		"post",
		"clear",
		"",
		"script-src 'none'; object-src 'none'; base-uri 'none'",
		"1",
		"",
		"",
		"",
		"",
		"prefetch",
		"",
		"*",
		"1",
		"",
		"",
		"deny",
		"sameorigin",
	}
}

// Number of static table entries.
func qpackStaticCount() int64 {
	return 99
}

// Static table entry i as (name . value); i must be 0..98.
func qpackStaticEntry(i int64) struct{ Head string; Tail string } {
	return struct{ Head string; Tail string }{Head: alAt(stNames(), i), Tail: alAt(stValues(), i)}
}

// Index of the first entry matching name (and value when want-value), or -1.
// local
func stFind(ns []string, vs []string, name string, value string, wantValue bool, i int64) int64 {
	if (i >= 99) {
		return -1
	} else if (alEqual(alAt(ns, i), name) && ((!alTruthy(wantValue)) || alEqual(alAt(vs, i), value))) {
		return i
	} else {
		return stFind(ns, vs, name, value, wantValue, alWrap((i + 1)))
	}
}

// Fast-path static QPACK encoding for the common HTTP/3 pseudo-headers, returning "" on miss.
// local
func encFieldFast(name string, value string) string {
	if (alEqual(name, ":method") && alEqual(value, "GET")) {
		return bytesByte(209)
	} else if (alEqual(name, ":method") && alEqual(value, "POST")) {
		return bytesByte(212)
	} else if (alEqual(name, ":scheme") && alEqual(value, "https")) {
		return bytesByte(215)
	} else if (alEqual(name, ":status") && alEqual(value, "200")) {
		return bytesByte(217)
	} else if (alEqual(name, ":path") && alEqual(value, "/")) {
		return bytesByte(193)
	} else if alEqual(name, ":path") {
		return alCat(bytesByte(81), qstr(0, 7, value))
	} else if (alEqual(name, ":authority") && (alLen(value) > 0)) {
		return alCat(bytesByte(80), qstr(0, 7, value))
	} else {
		return ""
	}
}

// Encode one field line: indexed (static) when exact, else literal with static name reference,
// else literal with literal name; values are never Huffman coded and N (never-index) stays clear.
// local
func encField(ns []string, vs []string, name string, value string) string {
	fast := encFieldFast(name, value)
	if (alLen(fast) > 0) {
		return fast
	} else {
		exact := stFind(ns, vs, name, value, true, 0)
		if (exact >= 0) {
			return qpackEncodeInt(192, 6, exact)
		} else {
			ni := stFind(ns, vs, name, "", nil, 0)
			if (ni >= 0) {
				return alCat(qpackEncodeInt(80, 4, ni), qstr(0, 7, value))
			} else {
				return alCat(qstr(32, 3, name), qstr(0, 7, value))
			}
		}
	}
}

// Encode field lines in order.
// local
func encFields(ns []string, vs []string, fs []struct{ Head string; Tail string }, acc []string) string {
	if (fs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return encFields(
			ns,
			vs,
			alTail(fs),
			alCons(encField(ns, vs, alHead(alHead(fs)), alTail(alHead(fs))), acc),
		)
	}
}

// Encode a field section: zero Required Insert Count and Delta Base prefix, then the field lines.
func qpackEncodeFieldSection(fields []struct{ Head string; Tail string }) string {
	return alCat(bytesByte(0), bytesByte(0), encFields(stNames(), stValues(), fields, nil))
}

// Decode one field line at off as ((name . value) . next), or nil for dynamic references or errors; the
// never-index N bit (0x20 of a name reference, 0x10 of a literal name) is accepted either way.
// local
func decField(ns []string, vs []string, s string, off int64) *struct{ Head struct{ Head string; Tail string }; Tail int64 } {
	b := alAt(s, off)
	if ((b & 192) == 192) {
		r := qpackDecodeInt(s, off, 6)
		if ((r == nil) || (alHead(r) < 0) || (alHead(r) >= 99)) {
			return nil
		} else {
			return alCons(alCons(alAt(ns, alHead(r)), alAt(vs, alHead(r))), alTail(r))
		}
	} else if ((b & 208) == 80) {
		r := qpackDecodeInt(s, off, 4)
		if ((r == nil) || (alHead(r) < 0) || (alHead(r) >= 99)) {
			return nil
		} else {
			v := qstrDec(s, alTail(r), 7)
			if (v == nil) {
				return nil
			} else {
				return alCons(alCons(alAt(ns, alHead(r)), alHead(v)), alTail(v))
			}
		}
	} else if ((b & 224) == 32) {
		nm := qstrDec(s, off, 3)
		if (nm == nil) {
			return nil
		} else {
			v := qstrDec(s, alTail(nm), 7)
			if (v == nil) {
				return nil
			} else {
				return alCons(alCons(alHead(nm), alHead(v)), alTail(v))
			}
		}
	} else {
		return nil
	}
}

// Advertised SETTINGS_MAX_FIELD_SECTION_SIZE: the most uncompressed field section bytes accepted,
// counted as name + value + 32 per field line (RFC 9114 Section 4.2.2).
// local
func maxFieldSectionSize() int64 {
	return 65536
}

// Most field lines accepted in one field section.
// local
func maxFieldLines() int64 {
	return 1024
}

// Decode field lines until the end of the section, failing as soon as the decoded size (size so far)
// or the line count passes its limit, so a small encoded block cannot expand without bound.
// local
func decFields(ns []string, vs []string, s string, off int64, size int64, n int64, acc []struct{ Head string; Tail string }) *[]struct{ Head string; Tail string } {
	if (off >= alLen(s)) {
		return reverse(acc)
	} else {
		r := decField(ns, vs, s, off)
		if (r == nil) {
			return nil
		} else {
			sz := alWrap((size + alWrap((32 + alWrap((alLen(alHead(alHead(r))) + alLen(alTail(alHead(r)))))))))
			if ((sz > maxFieldSectionSize()) || (n >= maxFieldLines())) {
				return nil
			} else {
				return decFields(ns, vs, s, alTail(r), sz, alWrap((n + 1)), alCons(alHead(r), acc))
			}
		}
	}
}

// Decode a field section; a nonzero Required Insert Count (dynamic table use) is rejected, as is a
// Sign bit of 1, whose Base would be negative (RFC 9204 Section 4.5.1.2); any Delta Base with Sign 0 is
// allowed since the section references no dynamic entry. Sections larger than the advertised
// field section size are rejected, and an empty section decodes to the empty list.
func qpackDecodeFieldSection(s string) *[]struct{ Head string; Tail string } {
	ric := qpackDecodeInt(s, 0, 8)
	if ((ric == nil) ||
		(!(alHead(ric) == 0)) ||
		(alTail(ric) >= alLen(s)) ||
		((alAt(s, alTail(ric)) & 128) == 128)) {
		return nil
	} else {
		base := qpackDecodeInt(s, alTail(ric), 7)
		if (base == nil) {
			return nil
		} else {
			return decFields(stNames(), stValues(), s, alTail(base), 0, 0, nil)
		}
	}
}

// Value of the first field named name, or "".
func h3HeaderGet(fs []struct{ Head string; Tail string }, name string) string {
	if (fs == nil) {
		return ""
	} else if alEqual(alHead(alHead(fs)), name) {
		return alTail(alHead(fs))
	} else {
		return h3HeaderGet(alTail(fs), name)
	}
}

// HTTP/3 frames; H3Unknown keeps reserved/unknown frame types so receivers can skip them.
type H3Frame interface {
	isH3Frame()
}

type H3Data struct {
	Data string
}

func (H3Data) isH3Frame() {}

type H3Headers struct {
	Block string
}

func (H3Headers) isH3Frame() {}

type H3Settings struct {
	Pairs []struct{ Head int64; Tail int64 }
}

func (H3Settings) isH3Frame() {}

type H3Goaway struct {
	Id int64
}

func (H3Goaway) isH3Frame() {}

type H3CancelPush struct {
	Id int64
}

func (H3CancelPush) isH3Frame() {}

type H3MaxPushId struct {
	Id int64
}

func (H3MaxPushId) isH3Frame() {}

type H3Unknown struct {
	Ftype int64
	Payload string
}

func (H3Unknown) isH3Frame() {}

// Encode a varint the library produced itself; an out-of-range value is a bug.
// local
func vlq(v int64) string {
	e := q.quicVlqEncode(v)
	if (e == nil) {
		panic("acr_h3: varint out of range")
	} else {
		return e
	}
}

// Encode SETTINGS identifier/value pairs.
// local
func encSettings(ps []struct{ Head int64; Tail int64 }, acc []string) string {
	if (ps == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return encSettings(alTail(ps), alCons(alCat(vlq(alHead(alHead(ps))), vlq(alTail(alHead(ps)))), acc))
	}
}

// Frame type and payload of a frame.
// local
func frameParts(f H3Frame) struct{ Head int64; Tail string } {
	__xar_m := f
	if __xar_v, ok := __xar_m.(H3Data); ok {
		d := __xar_v.Data
		_ = d
		return struct{ Head int64; Tail string }{Head: 0, Tail: d}
	}
	if __xar_v, ok := __xar_m.(H3Headers); ok {
		b := __xar_v.Block
		_ = b
		return struct{ Head int64; Tail string }{Head: 1, Tail: b}
	}
	if __xar_v, ok := __xar_m.(H3Settings); ok {
		ps := __xar_v.Pairs
		_ = ps
		return struct{ Head int64; Tail string }{Head: 4, Tail: encSettings(ps, nil)}
	}
	if __xar_v, ok := __xar_m.(H3Goaway); ok {
		id := __xar_v.Id
		_ = id
		return struct{ Head int64; Tail string }{Head: 7, Tail: vlq(id)}
	}
	if __xar_v, ok := __xar_m.(H3CancelPush); ok {
		id := __xar_v.Id
		_ = id
		return struct{ Head int64; Tail string }{Head: 3, Tail: vlq(id)}
	}
	if __xar_v, ok := __xar_m.(H3MaxPushId); ok {
		id := __xar_v.Id
		_ = id
		return struct{ Head int64; Tail string }{Head: 13, Tail: vlq(id)}
	}
	if __xar_v, ok := __xar_m.(H3Unknown); ok {
		ft := __xar_v.Ftype
		_ = ft
		p := __xar_v.Payload
		_ = p
		return struct{ Head int64; Tail string }{Head: ft, Tail: p}
	}
	panic("non-exhaustive")
}

// Wire encoding: type varint, length varint, payload.
func h3EncodeFrame(f H3Frame) string {
	p := frameParts(f)
	return alCat(vlq(alHead(p)), vlq(alLen(alTail(p))), alTail(p))
}

// Concatenated wire encoding of several frames.
func h3EncodeFrames(fs []H3Frame) string {
	return bytesConcat(h3EncList(fs, nil))
}

// Encode frames into an ordered chunk list.
// local
func h3EncList(fs []H3Frame, acc []string) []string {
	if (fs == nil) {
		return reverse(acc)
	} else {
		return h3EncList(alTail(fs), alCons(h3EncodeFrame(alHead(fs)), acc))
	}
}

// True for identifiers reserved for greasing (0x1f * N + 0x21).
// local
func reservedId(v int64) bool {
	return ((v >= 33) && (alMod(alWrap((v - 33)), 31) == 0))
}

// True when a SETTINGS payload is a complete list of pairs with no duplicate and no HTTP/2-only ids;
// seen ids live in a map so the duplicate check stays linear.
// local
func settingsValid(s string, off int64, seen map[int64]bool) bool {
	if (off >= alLen(s)) {
		return true
	} else {
		k := q.quicVlqDecode(s, off)
		if (k == nil) {
			return nil
		} else {
			v := q.quicVlqDecode(s, alTail(k))
			if (v == nil) {
				return nil
			} else if ((alHead(k) == 0) || ((alHead(k) >= 2) && (alHead(k) <= 5))) {
				return nil
			} else if alHas(seen, alHead(k)) {
				return nil
			} else {
				return settingsValid(s, alTail(v), alPut(seen, alHead(k), true))
			}
		}
	}
}

// Bind adjacent QUIC varint results without attempting the second read when the first fails.
// macro
func withVlqPair(names any, s any, off any, body ...any) any {
	fst := alHead(names)
	snd := alHead(alTail(names))
	return alQuasiquote(alList(alSym("let*"), alList(alList(alUnquote(fst), alList(alSym("q/quic-vlq-decode"), alUnquote(s), alUnquote(off))), alList(alUnquote(snd), alList(alSym("if"), alList(alSym("null"), alUnquote(fst)), nil, alList(alSym("q/quic-vlq-decode"), alUnquote(s), alList(alSym("cdr"), alUnquote(fst)))))), alUnquoteSplice(body)))
}

// Decode the pairs of a validated SETTINGS payload.
// local
func decSettings(s string, off int64, acc []struct{ Head int64; Tail int64 }) []struct{ Head int64; Tail int64 } {
	return withVlqPair(
		k(v),
		s,
		off,
		func() any { if ((k == nil) || (v == nil)) { return reverse(acc) }; return decSettings(s, alTail(v), alCons(alCons(alHead(k), alHead(v)), acc)) }(),
	)
}

// Decode a payload that must be exactly one varint.
// local
func decOne(p string) int64 {
	r := q.quicVlqDecode(p, 0)
	if ((!(r == nil)) && (alTail(r) == alLen(p))) {
		return alHead(r)
	} else {
		return -1
	}
}

// Build a frame of type ft from its payload; nil for malformed payloads, PUSH_PROMISE and HTTP/2 types.
// local
func makeFrame(ft int64, p string) *H3Frame {
	if (ft == 0) {
		return H3Data{Data: p}
	} else if (ft == 1) {
		return H3Headers{Block: p}
	} else if (ft == 4) {
		if alTruthy(settingsValid(p, 0, map[any]any{})) {
			return H3Settings{Pairs: decSettings(p, 0, nil)}
		} else {
			panic("non-exhaustive")
		}
	} else if ((ft == 3) || (ft == 7) || (ft == 13)) {
		v := decOne(p)
		if (v < 0) {
			return nil
		} else if (ft == 3) {
			return H3CancelPush{Id: v}
		} else if (ft == 7) {
			return H3Goaway{Id: v}
		} else {
			return H3MaxPushId{Id: v}
		}
	} else if ((ft == 2) || (ft == 5) || (ft == 6) || (ft == 8) || (ft == 9)) {
		return nil
	} else {
		return H3Unknown{Ftype: ft, Payload: p}
	}
}

// Status of the frame at off: 1 complete, 0 incomplete, -1 malformed (a varint that does not decode
// although 8 bytes are present); bounds use subtraction so a huge length cannot wrap.
// local
func frameStatus(s string, off int64) int64 {
	t1 := q.quicVlqDecode(s, off)
	if (t1 == nil) {
		if (8 <= alWrap((alLen(s) - off))) {
			return -1
		} else {
			return 0
		}
	} else {
		l1 := q.quicVlqDecode(s, alTail(t1))
		if (l1 == nil) {
			if (8 <= alWrap((alLen(s) - alTail(t1)))) {
				return -1
			} else {
				return 0
			}
		} else if ((alHead(l1) < 0) || (alHead(l1) > alWrap((alLen(s) - alTail(l1))))) {
			return 0
		} else {
			return 1
		}
	}
}

// Decode the complete frame at off as (frame . next).
// local
func frameAt(s string, off int64) *struct{ Head H3Frame; Tail int64 } {
	return withVlqPair(
		t1(l1),
		s,
		off,
		func() any {
			if ((t1 == nil) || (l1 == nil)) {
				return nil
			} else {
				p0 := alTail(l1)
				n := alHead(l1)
				f := func() any { if ((n < 0) || (n > alWrap((alLen(s) - p0)))) { return nil }; return makeFrame(alHead(t1), alSub(s, p0, alWrap((p0 + n)))) }()
				if (f == nil) {
					return nil
				} else {
					return alCons(f, alWrap((p0 + n)))
				}
			}
		}(),
	)
}

// Decode every frame in a complete buffer.
// local
func decFrames(s string, off int64, acc []H3Frame) *[]H3Frame {
	if (off >= alLen(s)) {
		return reverse(acc)
	} else {
		r := frameAt(s, off)
		if (r == nil) {
			return nil
		} else {
			return decFrames(s, alTail(r), alCons(alHead(r), acc))
		}
	}
}

// Decode a complete sequence of frames (a finished request or response stream), or nil.
func h3DecodeFrames(s string) *[]H3Frame {
	return decFrames(s, 0, nil)
}

// An HTTP/3 request as seen by handlers (headers exclude pseudo-header fields).
type H3Request struct {
	Method string
	Path string
	Authority string
	Headers []struct{ Head string; Tail string }
	Body string
}

func makeH3request(method string, path string, authority string, headers []struct{ Head string; Tail string }, body string) H3Request {
	return H3Request{Method: method, Path: path, Authority: authority, Headers: headers, Body: body}
}

// An HTTP/3 response (headers exclude :status).
type H3Response struct {
	Status int64
	Headers []struct{ Head string; Tail string }
	Body string
}

func makeH3response(status int64, headers []struct{ Head string; Tail string }, body string) H3Response {
	return H3Response{Status: status, Headers: headers, Body: body}
}

// Control protocol of HTTP/3 server and client helper actors. H3Charge asks a server connection
// actor to reserve n buffered request-body bytes for the sending stream (n <= 0 releases, unanswered).
type H3Ctl interface {
	isH3Ctl()
}

type H3Stop struct {
	Reply AlPid[H3Ack]
	Tag int64
}

func (H3Stop) isH3Ctl() {}

type H3GoawaySeen struct {
	Id int64
}

func (H3GoawaySeen) isH3Ctl() {}

type H3Query struct {
	Reply AlPid[H3Ack]
	Tag int64
}

func (H3Query) isH3Ctl() {}

type H3Polling struct {
	Reply AlPid[H3Ack]
	Tag int64
}

func (H3Polling) isH3Ctl() {}

type H3Claim struct {
	Reply AlPid[H3Ack]
	Tag int64
	Ty int64
}

func (H3Claim) isH3Ctl() {}

type H3Charge struct {
	Reply AlPid[H3Ack]
	Tag int64
	N int64
}

func (H3Charge) isH3Ctl() {}

// Replies to H3Stop, H3Query, H3Polling, H3Claim and a positive H3Charge (1 granted, 0 refused).
type H3Ack interface {
	isH3Ack()
}

type H3Ok struct {
	Tag int64
	V int64
}

func (H3Ok) isH3Ack() {}

// Running HTTP/3 server handle.
type H3Server struct {
	Lst q.Quiclistener
	Pid AlPid[H3Ctl]
	Port int64
}

func makeH3server(lst q.Quiclistener, pid AlPid[H3Ctl], port int64) H3Server {
	return H3Server{Lst: lst, Pid: pid, Port: port}
}

// Connected HTTP/3 client handle: QUIC connection, control stream id and helper actor.
type H3Client struct {
	Conn q.Quicconn
	CtlSid int64
	Ctl AlPid[H3Ctl]
	Host string
}

func makeH3client(conn q.Quicconn, ctlSid int64, ctl AlPid[H3Ctl], host string) H3Client {
	return H3Client{Conn: conn, CtlSid: ctlSid, Ctl: ctl, Host: host}
}

// Our SETTINGS: no dynamic table, no blocked streams, 64 KiB field sections, plus one grease pair.
// local
func ourSettings() H3Frame {
	return H3Settings{Pairs: []any{alCons(1, 0), alCons(7, 0), alCons(6, 65536), alCons(64, 7)}}
}

// Control stream preface: stream type 0x00, SETTINGS, then a reserved frame receivers must skip.
// local
func controlPreface() string {
	return alCat(bytesByte(0), h3EncodeFrame(ourSettings()), h3EncodeFrame(H3Unknown{Ftype: 33, Payload: "grease"}))
}

// Lowercase ASCII header names (RFC 9114 Section 4.2 requires lowercase field names).
// local
func lowerLoop(s string, i int64, acc []string) string {
	if (i >= alLen(s)) {
		return bytesConcat(reverse(acc))
	} else {
		c := alAt(s, i)
		return lowerLoop(
			s,
			alWrap((i + 1)),
			alCons(bytesByte(func() any { if ((c >= 65) && (c <= 90)) { return alWrap((c + 32)) }; return c }()), acc),
		)
	}
}

// Lowercase every header name.
// local
func lowerHeaders(hs []struct{ Head string; Tail string }, acc []struct{ Head string; Tail string }) []struct{ Head string; Tail string } {
	if (hs == nil) {
		return reverse(acc)
	} else {
		return lowerHeaders(
			alTail(hs),
			alCons(alCons(lowerLoop(alHead(alHead(hs)), 0, nil), alTail(alHead(hs))), acc),
		)
	}
}

// True for an RFC 9110 tchar that may appear in an HTTP/3 field name: lowercase letters, digits and
// !#$%&'*+-.^_`|~ (uppercase is malformed in HTTP/3, RFC 9114 Section 4.2).
// local
func tcharLower(c int64) bool {
	return (((c >= 97) && (c <= 122)) ||
		((c >= 48) && (c <= 57)) ||
		(c == 33) ||
		(c == 35) ||
		(c == 36) ||
		(c == 37) ||
		(c == 38) ||
		(c == 39) ||
		(c == 42) ||
		(c == 43) ||
		(c == 45) ||
		(c == 46) ||
		(c == 94) ||
		(c == 95) ||
		(c == 96) ||
		(c == 124) ||
		(c == 126))
}

// True when s[i..] is non-empty and made only of lowercase tchar bytes (an RFC 9110 token).
// local
func tokenLower(s string, i int64) bool {
	if (i >= alLen(s)) {
		return (i > 0)
	} else if alTruthy(tcharLower(alAt(s, i))) {
		return tokenLower(s, alWrap((i + 1)))
	} else {
		return nil
	}
}

// True for any RFC 9110 tchar byte (including uppercase letters, used to validate :method).
// local
func tchar(c int64) bool {
	return (((c >= 65) && (c <= 90)) || alTruthy(tcharLower(c)))
}

// True when s[i..] is non-empty and made only of RFC 9110 tchar bytes.
// local
func tokenOk(s string, i int64) bool {
	if (i >= alLen(s)) {
		return (i > 0)
	} else if alTruthy(tchar(alAt(s, i))) {
		return tokenOk(s, alWrap((i + 1)))
	} else {
		return nil
	}
}

// True for an ASCII letter (A-Z or a-z).
// local
func alphaP(c int64) bool {
	return (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)))
}

// True when s[i..] matches RFC 3986 Section 3.1 scheme tail characters (ALPHA / DIGIT / "+" / "-" / ".").
// local
func schemeTail(s string, i int64) bool {
	if (i >= alLen(s)) {
		return true
	} else {
		c := alAt(s, i)
		if (alTruthy(alphaP(c)) || ((c >= 48) && (c <= 57)) || (c == 43) || (c == 45) || (c == 46)) {
			return schemeTail(s, alWrap((i + 1)))
		} else {
			panic("non-exhaustive")
		}
	}
}

// True when s is a valid RFC 3986 URI scheme.
// local
func schemeOk(s string) bool {
	return ((alLen(s) > 0) && alTruthy(alphaP(alAt(s, 0))) && alTruthy(schemeTail(s, 1)))
}

// True when s contains ASCII space or horizontal tab.
// local
func hasWs(s string) bool {
	return ((bytesFindByte(s, 0, 32) >= 0) || (bytesFindByte(s, 0, 9) >= 0))
}

// True when s is a well-formed :authority or host value (non-empty, no whitespace, userinfo or path/query/fragment).
// local
func authorityOk(s string) bool {
	return ((alLen(s) > 0) &&
		(!alTruthy(hasWs(s))) &&
		(bytesFindByte(s, 0, 64) < 0) &&
		(bytesFindByte(s, 0, 47) < 0) &&
		(bytesFindByte(s, 0, 63) < 0) &&
		(bytesFindByte(s, 0, 35) < 0))
}

// True when n is a valid field name: a lowercase token, or ':' followed by one for pseudo-headers.
// local
func nameOk(n string) bool {
	if alTruthy(pseudoP(n)) {
		return ((alLen(n) > 1) && alTruthy(tokenLower(alSub(n, 1, alLen(n)), 0)))
	} else {
		return tokenLower(n, 0)
	}
}

// True for a byte allowed in a field value: HTAB, SP, VCHAR or obs-text (RFC 9110 Section 5.5).
// local
func valueByte(b int64) bool {
	return ((b == 9) || ((b >= 32) && (b <= 126)) || (b >= 128))
}

// True when s[i..] holds only field value bytes.
// local
func valueBytes(s string, i int64) bool {
	if (i >= alLen(s)) {
		return true
	} else if alTruthy(valueByte(alAt(s, i))) {
		return valueBytes(s, alWrap((i + 1)))
	} else {
		return nil
	}
}

// True when b is SP or HTAB.
// local
func owsByte(b int64) bool {
	return ((b == 32) || (b == 9))
}

// True when s is not a valid field-content sequence: a control byte (NUL, CR, LF and other CTLs, DEL)
// or leading/trailing SP/HTAB makes the field malformed (RFC 9114 Sections 4.2 and 10.3).
// local
func hasCtl(s string) bool {
	return ((!(alTruthy(valueBytes(s, 0)))) ||
		((alLen(s) > 0) &&
			(alTruthy(owsByte(alAt(s, 0))) || alTruthy(owsByte(alAt(s, alWrap((alLen(s) - 1))))))))
}

// True when field names are lowercase RFC 9110 tokens, every value is valid field-content and every
// pseudo-header precedes the regular fields.
// local
func fieldsValid(fs []struct{ Head string; Tail string }, seenRegular bool) bool {
	if (fs == nil) {
		return true
	} else {
		n := alHead(alHead(fs))
		pseudo := pseudoP(n)
		if ((!alTruthy(nameOk(n))) || alTruthy(hasCtl(alTail(alHead(fs))))) {
			return nil
		} else if (alTruthy(pseudo) && alTruthy(seenRegular)) {
			return nil
		} else {
			return fieldsValid(alTail(fs), alOr(seenRegular, func() any { return (!alTruthy(pseudo)) }))
		}
	}
}

// True for a pseudo-header field name (leading colon).
// local
func pseudoP(n string) bool {
	return ((alLen(n) > 0) && (alAt(n, 0) == 58))
}

// True for connection-specific fields that make an HTTP/3 message malformed (RFC 9114 Section 4.2);
// te is allowed only with the value "trailers".
// local
func connSpecific(n string, v string) bool {
	return (alEqual(n, "connection") ||
		alEqual(n, "keep-alive") ||
		alEqual(n, "proxy-connection") ||
		alEqual(n, "transfer-encoding") ||
		alEqual(n, "upgrade") ||
		(alEqual(n, "te") && (!(alEqual(v, "trailers")))))
}

// True when every pseudo-header is one of allowed and appears once, and no connection-specific
// field is present (RFC 9114 Sections 4.2 and 4.3).
// local
func fieldsAllowed(fs []struct{ Head string; Tail string }, allowed []string, seen []string) bool {
	if (fs == nil) {
		return true
	} else {
		n := alHead(alHead(fs))
		if alTruthy(connSpecific(n, alTail(alHead(fs)))) {
			return nil
		} else if alTruthy(pseudoP(n)) {
			if ((member(n, allowed) == nil) || (!(member(n, seen) == nil))) {
				return nil
			} else {
				return fieldsAllowed(alTail(fs), allowed, alCons(n, seen))
			}
		} else {
			return fieldsAllowed(alTail(fs), allowed, seen)
		}
	}
}

// Number of fields named name.
// local
func countField(fs []struct{ Head string; Tail string }, name string, acc int64) int64 {
	if (fs == nil) {
		return acc
	} else {
		return countField(
			alTail(fs),
			name,
			func() any { if alEqual(alHead(alHead(fs)), name) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// True when :authority and host headers (when present) are valid and consistent (RFC 9114 Section 4.3.1).
// local
func hostAuthorityOk(fs []struct{ Head string; Tail string }) bool {
	ac := countField(fs, ":authority", 0)
	hc := countField(fs, "host", 0)
	au := h3HeaderGet(fs, ":authority")
	ho := h3HeaderGet(fs, "host")
	return ((hc <= 1) &&
		((ac == 0) || alTruthy(authorityOk(au))) &&
		((hc == 0) ||
			(alTruthy(authorityOk(ho)) &&
				((ac == 0) || alEqual(lowerLoop(au, 0, nil), lowerLoop(ho, 0, nil))))))
}

// True when :path is valid for the request scheme and method (RFC 9114 Section 4.3.1).
// local
func pathOk(m string, sc string, p string) bool {
	sl := lowerLoop(sc, 0, nil)
	return ((alLen(p) > 0) &&
		(!alTruthy(hasWs(p))) &&
		((!(alEqual(sl, "http") || alEqual(sl, "https"))) ||
			(alAt(p, 0) == 47) ||
			(alEqual(m, "OPTIONS") && alEqual(p, "*"))))
}

// True for a well-formed request header section: valid names/values, only request pseudo-headers, each at
// most once, valid :method token, consistent :authority/host, and :scheme plus :path for every method but CONNECT.
// local
func requestFieldsOk(fs []struct{ Head string; Tail string }) bool {
	m := h3HeaderGet(fs, ":method")
	sc := h3HeaderGet(fs, ":scheme")
	p := h3HeaderGet(fs, ":path")
	return (alTruthy(fieldsValid(fs, nil)) &&
		alTruthy(fieldsAllowed(fs, []any{":method", ":scheme", ":authority", ":path"}, nil)) &&
		alTruthy(tokenOk(m, 0)) &&
		alTruthy(hostAuthorityOk(fs)) &&
		alTruthy(func() any {
			if alEqual(m, "CONNECT") {
				return ((countField(fs, ":scheme", 0) == 0) &&
					(countField(fs, ":path", 0) == 0) &&
					(countField(fs, ":authority", 0) == 1))
			} else {
				return alAnd(schemeOk(sc), func() any { return pathOk(m, sc, p) })
			}
		}()))
}

// True for a well-formed response header section: valid names and exactly one :status pseudo-header.
// local
func responseFieldsOk(fs []struct{ Head string; Tail string }) bool {
	return (alTruthy(fieldsValid(fs, nil)) &&
		alTruthy(fieldsAllowed(fs, []any{":status"}, nil)) &&
		(countField(fs, ":status", 0) == 1))
}

// True when a trailer section decodes and is well formed: valid names, no pseudo-headers and no
// connection-specific fields (RFC 9114 Section 4.1).
// local
func trailersOk(blk string) bool {
	fs := qpackDecodeFieldSection(blk)
	return ((!(fs == nil)) && alTruthy(fieldsValid(fs, nil)) && alTruthy(fieldsAllowed(fs, nil, nil)))
}

// Regular (non-pseudo) fields in order.
// local
func regularFields(fs []struct{ Head string; Tail string }, acc []struct{ Head string; Tail string }) []struct{ Head string; Tail string } {
	if (fs == nil) {
		return reverse(acc)
	} else {
		return regularFields(
			alTail(fs),
			func() any { if alTruthy(pseudoP(alHead(alHead(fs)))) { return acc }; return alCons(alHead(fs), acc) }(),
		)
	}
}

// Concatenate DATA payloads, skipping unknown frames; nil when HEADERS appear after DATA except one
// valid trailer section, or when anything follows the trailers.
// local
func dataBody(fs []H3Frame, acc []string, trailers bool) *string {
	if (fs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		__xar_m := alHead(fs)
		if __xar_v, ok := __xar_m.(H3Data); ok {
			d := __xar_v.Data
			_ = d
			if alTruthy(trailers) {
				return nil
			} else {
				return dataBody(alTail(fs), alCons(d, acc), nil)
			}
		}
		if __xar_v, ok := __xar_m.(H3Headers); ok {
			b := __xar_v.Block
			_ = b
			if (alTruthy(trailers) || (!alTruthy(trailersOk(b)))) {
				return nil
			} else {
				return dataBody(alTail(fs), acc, true)
			}
		}
		if _, ok := __xar_m.(H3Unknown); ok {
			return dataBody(alTail(fs), acc, trailers)
		}
		return nil
	}
}

// Drop leading unknown frames.
// local
func skipUnknown(fs []H3Frame) []H3Frame {
	if (fs == nil) {
		return fs
	} else {
		__xar_m := alHead(fs)
		if _, ok := __xar_m.(H3Unknown); ok {
			return skipUnknown(alTail(fs))
		}
		return fs
	}
}

// Split DATA bodies into frames of at most 16 KiB.
// local
func dataFrames(body string, off int64, acc []H3Frame) []H3Frame {
	if (off >= alLen(body)) {
		return reverse(acc)
	} else {
		e := func() any { if (alWrap((off + 16384)) < alLen(body)) { return alWrap((off + 16384)) }; return alLen(body) }()
		return dataFrames(body, e, alCons(H3Data{Data: alSub(body, off, e)}, acc))
	}
}

// Parse a complete request stream into an H3Request, or nil when malformed (H3_MESSAGE_ERROR).
func h3ParseRequest(wire string) *H3Request {
	fs0 := h3DecodeFrames(wire)
	if (fs0 == nil) {
		return nil
	} else {
		fs := skipUnknown(fs0)
		if (fs == nil) {
			return nil
		} else {
			__xar_m := alHead(fs)
			if __xar_v, ok := __xar_m.(H3Headers); ok {
				blk := __xar_v.Block
				_ = blk
				fields := qpackDecodeFieldSection(blk)
				body := dataBody(alTail(fs), nil, nil)
				if ((fields == nil) ||
					(body == nil) ||
					(!alTruthy(requestFieldsOk(fields))) ||
					(!(alTruthy(lengthOk(fields, alLen(body), true))))) {
					return nil
				} else {
					return makeH3request(
						h3HeaderGet(fields, ":method"),
						h3HeaderGet(fields, ":path"),
						h3HeaderGet(fields, ":authority"),
						regularFields(fields, nil),
						body,
					)
				}
			}
			return nil
		}
	}
}

// Parse a decimal string of 1..18 digits, or -1.
// local
func parseDec(s string, i int64, acc int64) int64 {
	if ((alLen(s) == 0) || (alLen(s) > 18)) {
		return -1
	} else if (i >= alLen(s)) {
		return acc
	} else if ((alAt(s, i) >= 48) && (alAt(s, i) <= 57)) {
		return parseDec(s, alWrap((i + 1)), alWrap((alWrap((acc * 10)) + alWrap((alAt(s, i) - 48)))))
	} else {
		return -1
	}
}

// True when content-length appears at most once with a decimal value that (when check) equals the
// received body length; duplicate, empty or non-numeric values are malformed.
// local
func lengthOk(fields []struct{ Head string; Tail string }, n int64, check bool) bool {
	k := countField(fields, "content-length", 0)
	if (k == 0) {
		return true
	} else if (k > 1) {
		return nil
	} else {
		v := parseDec(h3HeaderGet(fields, "content-length"), 0, 0)
		return ((v >= 0) && ((!alTruthy(check)) || (v == n)))
	}
}

// Parse a three-digit :status value, or -1.
// local
func parseStatus(s string) int64 {
	if (!(alLen(s) == 3)) {
		return -1
	} else {
		a := alWrap((alAt(s, 0) - 48))
		b := alWrap((alAt(s, 1) - 48))
		c := alWrap((alAt(s, 2) - 48))
		if ((a < 1) || (a > 9) || (b < 0) || (b > 9) || (c < 0) || (c > 9)) {
			return -1
		} else {
			return alWrap((alWrap((a * 100)) + alWrap((alWrap((b * 10)) + c))))
		}
	}
}

// Skip interim (1xx) response header blocks after validating them; 101 is not valid in HTTP/3 and
// content-length or transfer-encoding on a 1xx response is malformed (RFC 9110 Sections 8.6, 15.2).
// local
func finalResponse(fs []H3Frame) *struct{ Head []struct{ Head string; Tail string }; Tail []H3Frame } {
	fs1 := skipUnknown(fs)
	if (fs1 == nil) {
		return nil
	} else {
		__xar_m := alHead(fs1)
		if __xar_v, ok := __xar_m.(H3Headers); ok {
			blk := __xar_v.Block
			_ = blk
			fields := qpackDecodeFieldSection(blk)
			if ((fields == nil) || (!alTruthy(responseFieldsOk(fields)))) {
				return nil
			} else {
				st := parseStatus(h3HeaderGet(fields, ":status"))
				if ((st < 0) || (st == 101)) {
					return nil
				} else if (st < 200) {
					if ((countField(fields, "content-length", 0) > 0) ||
						(countField(fields, "transfer-encoding", 0) > 0)) {
						return nil
					} else {
						return finalResponse(alTail(fs1))
					}
				} else {
					return alCons(fields, alTail(fs1))
				}
			}
		}
		return nil
	}
}

// True for a final response that never has content: any response to HEAD, 204 and 304 (RFC 9110
// Section 6.4.1); its DATA must be empty and its content-length is not compared with the body.
// local
func noContent(status int64, head bool) bool {
	return (alTruthy(head) || (status == 204) || (status == 304))
}

// Parse a complete response stream (interim 1xx blocks skipped; HEAD, 204 and 304 responses must
// carry no DATA bytes and skip the content-length body comparison) into an H3Response, or nil when
// malformed.
func h3ParseResponse(wire string, head bool) *H3Response {
	fs := h3DecodeFrames(wire)
	if (fs == nil) {
		return nil
	} else {
		fr := finalResponse(fs)
		if (fr == nil) {
			return nil
		} else {
			fields := alHead(fr)
			body := dataBody(alTail(fr), nil, nil)
			status := parseStatus(h3HeaderGet(fields, ":status"))
			if ((body == nil) ||
				(status < 0) ||
				(alTruthy(noContent(status, head)) && (alLen(body) > 0)) ||
				(!(alTruthy(lengthOk(fields, alLen(body), (!(alTruthy(noContent(status, head))))))))) {
				return nil
			} else {
				return makeH3response(status, regularFields(fields, nil), body)
			}
		}
	}
}

// Drop pseudo-headers, content-length and connection-specific fields from application headers so
// the library-generated message stays well formed.
// local
func userHeaders(hs []struct{ Head string; Tail string }, acc []struct{ Head string; Tail string }) []struct{ Head string; Tail string } {
	if (hs == nil) {
		return reverse(acc)
	} else {
		n := alHead(alHead(hs))
		return userHeaders(
			alTail(hs),
			func() any {
				if (alTruthy(pseudoP(n)) ||
					alEqual(n, "content-length") ||
					alEqual(n, "te") ||
					alTruthy(connSpecific(n, alTail(alHead(hs))))) {
					return acc
				} else {
					return alCons(alHead(hs), acc)
				}
			}(),
		)
	}
}

// Wire form of a response: HEADERS (with :status and content-length) and DATA frames; 204 and 304
// responses carry neither content-length nor DATA (RFC 9110 Sections 8.6, 15.3.5, 15.4.5) and HEAD
// responses keep content-length without DATA.
// local
func responseWire(r H3Response, head bool) string {
	body := h3responseBody(r)
	st := h3responseStatus(r)
	bare := ((st == 204) || (st == 304))
	fields := append(
		[]any{alCons(":status", alStr(st))},
		userHeaders(lowerHeaders(h3responseHeaders(r), nil), nil),
		func() any { if alTruthy(bare) { return nil }; return []any{alCons("content-length", alStr(alLen(body)))} }(),
	)
	return h3EncodeFrames(alCons(H3Headers{Block: qpackEncodeFieldSection(fields)}, func() any { if (alTruthy(head) || alTruthy(bare)) { return nil }; return dataFrames(body, 0, nil) }()))
}

// H3 connection error for the first frame that may not appear on a request stream (RFC 9114 Sections
// 7.1, 7.2): HTTP/2-only types (0x02, 0x06, 0x08, 0x09) and control-only frames (CANCEL_PUSH,
// SETTINGS, GOAWAY, MAX_PUSH_ID) are H3_FRAME_UNEXPECTED (261), as is a client's PUSH_PROMISE; a
// server's PUSH_PROMISE is H3_ID_ERROR (264) since push is never enabled, and a frame truncated by the
// end of the stream is H3_FRAME_ERROR (262). Returns 0 when every frame is permitted.
// local
func requestFrameCode(s string, off int64, fromServer bool) int64 {
	if (off >= alLen(s)) {
		return 0
	} else {
		return withVlqPair(
			t1(l1),
			s,
			off,
			func() any {
				ft := func() any { if (t1 == nil) { return -1 }; return alHead(t1) }()
				if ((ft == 2) ||
					(ft == 3) ||
					(ft == 4) ||
					(ft == 6) ||
					(ft == 7) ||
					(ft == 8) ||
					(ft == 9) ||
					(ft == 13)) {
					return 261
				} else if (ft == 5) {
					if alTruthy(fromServer) {
						return 264
					} else {
						return 261
					}
				} else if ((l1 == nil) || (alHead(l1) > alWrap((alLen(s) - alTail(l1))))) {
					return 262
				} else {
					return requestFrameCode(s, alWrap((alTail(l1) + alHead(l1))), fromServer)
				}
			}(),
		)
	}
}

// Test hook: the H3 connection error for a complete request (from-server nil) or response stream, or 0.
func h3RequestFrameCheck(wire string, fromServer bool) int64 {
	return requestFrameCode(wire, 0, fromServer)
}

// Read a stream to FIN within deadline-ns, refusing more than limit bytes; nil on error or timeout.
// local
// !caps: (!io !actors)
func readToFin(c q.Quicconn, sid int64, acc []string, total int64, limit int64, deadline int64) *string {
	left := alWrap(alDiv(alWrap((deadline - sysTimeNs())), 1000000))
	if (left <= 0) {
		return nil
	} else {
		r := q.quicStreamRecv(c, sid, func() any { if (left < 5000) { return left }; return 5000 }())
		if (r == nil) {
			return nil
		} else if (alWrap((total + alLen(alHead(r)))) > limit) {
			return nil
		} else if alTruthy(alTail(r)) {
			return bytesConcat(reverse(alCons(alHead(r), acc)))
		} else {
			return readToFin(c, sid, alCons(alHead(r), acc), alWrap((total + alLen(alHead(r)))), limit, deadline)
		}
	}
}

// Outcome of examining the start of a control stream buffer: code 0 means more data is needed, 1
// means one frame was consumed (next offset, GOAWAY id or -1, SETTINGS flag), and any code >= 256
// is the H3 error to close the connection with.
type H3CtlStep struct {
	Code int64
	Next int64
	Goaway int64
	Settings bool
}

func makeH3ctlstep(code int64, next int64, goaway int64, settings bool) H3CtlStep {
	return H3CtlStep{Code: code, Next: next, Goaway: goaway, Settings: settings}
}

// Largest control stream buffer kept while waiting for a frame to complete (64 KiB).
// local
func ctlBufMax() int64 {
	return 65536
}

// H3 error for a complete control frame that failed to decode: malformed SETTINGS is
// H3_SETTINGS_ERROR, other malformed known frames H3_FRAME_ERROR and reserved HTTP/2 or
// PUSH_PROMISE types H3_FRAME_UNEXPECTED, all preceded by the SETTINGS-first rule.
// local
func badCtlCode(buf string, got bool) int64 {
	t1 := q.quicVlqDecode(buf, 0)
	ft := func() any { if (t1 == nil) { return -1 }; return alHead(t1) }()
	if (ft == 4) {
		if alTruthy(got) {
			return 261
		} else {
			return 265
		}
	} else if (!alTruthy(got)) {
		return 266
	} else if ((ft == 3) || (ft == 7) || (ft == 13)) {
		return 262
	} else {
		return 261
	}
}

// Declared payload length of the frame at the start of buf, or -1 while its header is incomplete.
// local
func declaredLen(buf string) int64 {
	return withVlqPair(t1(l1), buf, 0, func() any { if (l1 == nil) { return -1 }; return alHead(l1) }())
}

// Apply the control stream rules (RFC 9114 Sections 5.2, 6.2.1, 7.2) to the first frame in buf:
// SETTINGS must come first and only once, DATA/HEADERS are unexpected, and a buffer or declared frame
// payload over 64 KiB is H3_EXCESSIVE_LOAD before anything is decoded. A GOAWAY id may never exceed
// the previous one (last, -1 = none) and a client (the receiving side is a client) needs a
// client-initiated bidirectional stream id in GOAWAY (else H3_ID_ERROR) and never accepts MAX_PUSH_ID.
// local
func controlNext(buf string, got bool, client bool, last int64) H3CtlStep {
	st := frameStatus(buf, 0)
	if (st < 0) {
		return makeH3ctlstep(262, 0, -1, nil)
	} else if (declaredLen(buf) > ctlBufMax()) {
		return makeH3ctlstep(263, 0, -1, nil)
	} else if (st == 0) {
		if (alLen(buf) > alWrap((ctlBufMax() + 16))) {
			return makeH3ctlstep(263, 0, -1, nil)
		} else {
			return makeH3ctlstep(0, 0, -1, nil)
		}
	} else {
		r := frameAt(buf, 0)
		if (r == nil) {
			return makeH3ctlstep(badCtlCode(buf, got), 0, -1, nil)
		} else {
			nx := alTail(r)
			__xar_m := alHead(r)
			if _, ok := __xar_m.(H3Settings); ok {
				if alTruthy(got) {
					return makeH3ctlstep(261, 0, -1, nil)
				} else {
					return makeH3ctlstep(1, nx, -1, true)
				}
			}
			if __xar_v, ok := __xar_m.(H3Goaway); ok {
				id := __xar_v.Id
				_ = id
				if (!alTruthy(got)) {
					return makeH3ctlstep(266, 0, -1, nil)
				} else if ((alTruthy(client) && (!((id & 3) == 0))) || ((last >= 0) && (id > last))) {
					return makeH3ctlstep(264, 0, -1, nil)
				} else {
					return makeH3ctlstep(1, nx, id, nil)
				}
			}
			if _, ok := __xar_m.(H3Unknown); ok {
				if alTruthy(got) {
					return makeH3ctlstep(1, nx, -1, nil)
				} else {
					return makeH3ctlstep(266, 0, -1, nil)
				}
			}
			if _, ok := __xar_m.(H3MaxPushId); ok {
				if (!alTruthy(got)) {
					return makeH3ctlstep(266, 0, -1, nil)
				} else if alTruthy(client) {
					return makeH3ctlstep(261, 0, -1, nil)
				} else {
					return makeH3ctlstep(1, nx, -1, nil)
				}
			}
			if _, ok := __xar_m.(H3CancelPush); ok {
				if alTruthy(got) {
					return makeH3ctlstep(1, nx, -1, nil)
				} else {
					return makeH3ctlstep(266, 0, -1, nil)
				}
			}
			return makeH3ctlstep(func() any { if alTruthy(got) { return 261 }; return 266 }(), 0, -1, nil)
		}
	}
}

// Fold control-next over a whole buffer, returning the first H3 error code or 0.
// local
func ctlCheck(buf string, got bool, client bool, last int64) int64 {
	s := controlNext(buf, got, client, last)
	if (h3ctlstepCode(s) == 1) {
		return ctlCheck(
			alSub(buf, h3ctlstepNext(s), alLen(buf)),
			alOr(got, func() any { return h3ctlstepSettings(s) }),
			client,
			func() any { if (h3ctlstepGoaway(s) >= 0) { return h3ctlstepGoaway(s) }; return last }(),
		)
	} else {
		return h3ctlstepCode(s)
	}
}

// Test hook: run the control stream rules a server applies to a client's control stream bytes
// (after the stream type); returns the H3 error code the connection would close with, or 0.
func h3ControlCheck(buf string) int64 {
	return ctlCheck(buf, nil, nil, -1)
}

// Test hook: the control stream rules a client applies to a server's control stream bytes.
func h3ControlCheckClient(buf string) int64 {
	return ctlCheck(buf, nil, true, -1)
}

// H3 error for a new peer unidirectional stream of type ty given the critical types already seen:
// push streams and duplicate control/QPACK streams are H3_STREAM_CREATION_ERROR (259), else 0.
func h3UniCheck(claimed []int64, ty int64) int64 {
	if (ty == 1) {
		return 259
	} else if (((ty == 0) || (ty == 2) || (ty == 3)) && (!(member(ty, claimed) == nil))) {
		return 259
	} else {
		return 0
	}
}

// True while the QUIC connection is still open (a closed or vanished connection ends reads quietly).
// local
// !caps: (!io !actors)
func connOpen(c q.Quicconn) bool {
	st := q.quicStats(c)
	return ((!(st == nil)) && (q.quicstatsState(st) < 2))
}

// A critical stream ended: close with H3_CLOSED_CRITICAL_STREAM unless the connection is already closing.
// local
// !caps: (!io !actors)
func criticalClosed(c q.Quicconn) AlSym {
	if alTruthy(connOpen(c)) {
		q.quicClose(c, 260, "critical stream closed")
		return alSym("error")
	} else {
		return alSym("closed")
	}
}

// Read and act on a peer control stream: SETTINGS first, GOAWAY reported to owner; violations close
// the connection with the H3 error from control-next, and the stream ending closes it with 260.
// local
// !caps: (!io !actors)
func controlLoop(c q.Quicconn, sid int64, buf string, gotSettings bool, owner AlPid[H3Ctl], client bool, last int64) AlSym {
	s := controlNext(buf, gotSettings, client, last)
	code := h3ctlstepCode(s)
	if (code >= 256) {
		q.quicClose(c, code, "control stream error")
		return alSym("error")
	} else if (code == 1) {
		if (h3ctlstepGoaway(s) >= 0) {
			send(owner, H3GoawaySeen{Id: h3ctlstepGoaway(s)})
		}
		return controlLoop(
			c,
			sid,
			alSub(buf, h3ctlstepNext(s), alLen(buf)),
			alOr(gotSettings, func() any { return h3ctlstepSettings(s) }),
			owner,
			client,
			func() any { if (h3ctlstepGoaway(s) >= 0) { return h3ctlstepGoaway(s) }; return last }(),
		)
	} else {
		r := q.quicStreamRecv(c, sid, 30000)
		if (r == nil) {
			return criticalClosed(c)
		} else if alTruthy(alTail(r)) {
			return criticalClosed(c)
		} else {
			return controlLoop(c, sid, alCat(buf, alHead(r)), gotSettings, owner, client, last)
		}
	}
}

// Discard the rest of an unknown unidirectional stream.
// local
// !caps: (!io !actors)
func drainLoop(c q.Quicconn, sid int64) AlSym {
	r := q.quicStreamRecv(c, sid, 30000)
	if ((r == nil) || alTruthy(alTail(r))) {
		return alSym("done")
	} else {
		return drainLoop(c, sid)
	}
}

// Discard QPACK encoder/decoder instructions (the dynamic table is disabled); the stream ending is
// H3_CLOSED_CRITICAL_STREAM.
// local
// !caps: (!io !actors)
func criticalDrain(c q.Quicconn, sid int64) AlSym {
	r := q.quicStreamRecv(c, sid, 30000)
	if ((r == nil) || alTruthy(alTail(r))) {
		return criticalClosed(c)
	} else {
		return criticalDrain(c, sid)
	}
}

// Ask the connection owner to register a critical stream type; returns the H3 error code (0 = ok,
// -1 when the owner did not answer).
// local
// !caps: (!io !actors)
func claimType(owner AlPid[H3Ctl], ty int64) int64 {
	tag := sysTimeNs()
	send(owner, H3Claim{Reply: self(), Tag: tag, Ty: ty})
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return -1
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(H3Ok); ok {
			tg := __xar_v.Tag
			_ = tg
			v := __xar_v.V
			_ = v
			if (tg == tag) {
				return v
			}
		}
		panic("non-exhaustive")
	}
}

// Peer unidirectional stream: dispatch on the stream type varint (at most 8 bytes; larger types
// are unknown and drained); control and QPACK streams are registered with the owner first.
// local
// !caps: (!io !actors)
func uniStream(c q.Quicconn, sid int64, owner AlPid[H3Ctl], buf string, client bool) AlSym {
	ty := q.quicVlqDecode(buf, 0)
	if ((ty == nil) && (alLen(buf) >= 8)) {
		return drainLoop(c, sid)
	} else if (ty == nil) {
		r := q.quicStreamRecv(c, sid, 30000)
		if ((r == nil) || (alTruthy(alTail(r)) && (alLen(alHead(r)) == 0))) {
			return alSym("closed")
		} else {
			return uniStream(c, sid, owner, alCat(buf, alHead(r)), client)
		}
	} else if (alHead(ty) > 3) {
		return drainLoop(c, sid)
	} else {
		code := claimType(owner, alHead(ty))
		rest := alSub(buf, alTail(ty), alLen(buf))
		if (code < 0) {
			return alSym("closed")
		} else if (code > 0) {
			q.quicClose(c, code, "unidirectional stream not allowed")
			return alSym("error")
		} else if (alHead(ty) == 0) {
			return controlLoop(c, sid, rest, nil, owner, client, -1)
		} else {
			return criticalDrain(c, sid)
		}
	}
}

// Largest request (frames as received) one stream may buffer before it is refused (16 MiB).
// local
func maxRequestBytes() int64 {
	return 16777216
}

// Default request-body bytes one server connection may buffer across all of its unfinished request
// streams (16 MiB, the acr_h2 per-connection cap; acr-h3-start-opts sets another); without it a single peer
// could pin up to 100 streams x 16 MiB, since QUIC keeps granting credit while each stream's reader consumes.
// local
func connBodyBudget() int64 {
	return 16777216
}

// Bytes each request stream buffers before charging the connection budget, and the reservation step
// after that, so requests up to 64 KiB never message the connection actor.
// local
func bodyQuantum() int64 {
	return 65536
}

// Ask the connection actor to reserve n more buffered request bytes for this stream; nil when the
// connection budget is exhausted or the actor does not answer.
// local
// !caps: (!io !actors)
func reserve(owner AlPid[H3Ctl], n int64) bool {
	tag := sysTimeNs()
	send(owner, H3Charge{Reply: self(), Tag: tag, N: n})
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(H3Ok); ok {
			tg := __xar_v.Tag
			_ = tg
			v := __xar_v.V
			_ = v
			if (tg == tag) {
				return (v == 1)
			}
		}
		panic("non-exhaustive")
	}
}

// Outcome of reading one request stream: the frames (nil on error, timeout, size limit or refusal),
// the bytes reserved from the connection budget (to release) and whether the budget refused it.
type H3Body struct {
	Wire *string
	Held int64
	Refused bool
}

func makeH3body(wire *string, held int64, refused bool) H3Body {
	return H3Body{Wire: wire, Held: held, Refused: refused}
}

// Server read-to-fin: past the free first quantum, buffered bytes are reserved from the connection
// budget one quantum at a time, and a refusal stops buffering at once.
// local
// !caps: (!io !actors)
func readRequest(c q.Quicconn, sid int64, owner AlPid[H3Ctl], acc []string, total int64, held int64, deadline int64) H3Body {
	left := alWrap(alDiv(alWrap((deadline - sysTimeNs())), 1000000))
	if (left <= 0) {
		return makeH3body(nil, held, nil)
	} else {
		r := q.quicStreamRecv(c, sid, func() any { if (left < 5000) { return left }; return 5000 }())
		if (r == nil) {
			return makeH3body(nil, held, nil)
		} else {
			n := alWrap((total + alLen(alHead(r))))
			need := alWrap((n - alWrap((bodyQuantum() + held))))
			grant := func() any { if (need <= 0) { return 0 }; return alWrap((bodyQuantum() * alWrap(alDiv(alWrap((need + alWrap((bodyQuantum() - 1)))), bodyQuantum())))) }()
			if (n > maxRequestBytes()) {
				return makeH3body(nil, held, nil)
			} else if ((grant > 0) && (!(alTruthy(reserve(owner, grant))))) {
				return makeH3body(nil, held, true)
			} else if alTruthy(alTail(r)) {
				return makeH3body(bytesConcat(reverse(alCons(alHead(r), acc))), alWrap((held + grant)), nil)
			} else {
				return readRequest(c, sid, owner, alCons(alHead(r), acc), n, alWrap((held + grant)), deadline)
			}
		}
	}
}

// Discard the rest of a refused request stream until FIN, reset or the deadline: without
// STOP_SENDING the peer keeps sending, and only reading returns that flow-control credit.
// local
// !caps: (!io !actors)
func drainUntil(c q.Quicconn, sid int64, deadline int64) AlSym {
	left := alWrap(alDiv(alWrap((deadline - sysTimeNs())), 1000000))
	if (left <= 0) {
		return alSym("drained")
	} else {
		r := q.quicStreamRecv(c, sid, func() any { if (left < 5000) { return left }; return 5000 }())
		if ((r == nil) || alTruthy(alTail(r))) {
			return alSym("drained")
		} else {
			return drainUntil(c, sid, deadline)
		}
	}
}

// Request stream actor: read within the connection budget, release the reservation, run the
// handler and write the response with FIN. A frame that may not appear on a request stream closes the
// connection with its H3 error code; a malformed or oversized request resets the stream with
// H3_MESSAGE_ERROR and a budget refusal with H3_EXCESSIVE_LOAD, then the rest is drained.
// The !e parameter publishes the handler's capabilities, so calling it needs no dynamic dispatch.
// local
// !caps: (!io !actors !e)
func requestActor(c q.Quicconn, sid int64, owner AlPid[H3Ctl], handler func(H3Request) H3Response) AlSym {
	deadline := alWrap((sysTimeNs() + 30000000000))
	rd := readRequest(c, sid, owner, nil, 0, 0, deadline)
	_rel := func() any { if (h3bodyHeld(rd) > 0) { return send(owner, H3Charge{Reply: self(), Tag: 0, N: alWrap((0 - h3bodyHeld(rd)))}) }; return nil }()
	wire := h3bodyWire(rd)
	code := func() any { if (wire == nil) { return 0 }; return requestFrameCode(wire, 0, nil) }()
	req := func() any { if ((wire == nil) || (code > 0)) { return nil }; return h3ParseRequest(wire) }()
	if (code > 0) {
		q.quicClose(c, code, "frame not allowed on request stream")
		return alSym("error")
	} else if (req == nil) {
		q.quicStreamReset(
			c,
			sid,
			func() any { if alTruthy(h3bodyRefused(rd)) { return 263 }; return 270 }(),
		)
		if (wire == nil) {
			return drainUntil(c, sid, deadline)
		} else {
			return alSym("malformed")
		}
	} else {
		resp := handler(req)
		q.quicStreamSend(c, sid, responseWire(resp, alEqual(h3requestMethod(req), "HEAD")), true)
		return alSym("served")
	}
}

// Per-connection request-body accounting: the byte cap, the bytes currently reserved and each request
// actor's share (released when its body is complete or the actor exits).
type H3Budget struct {
	Cap int64
	Held int64
	Charged map[AlPid[H3Ack]]int64
}

func makeH3budget(cap int64, held int64, charged map[AlPid[H3Ack]]int64) H3Budget {
	return H3Budget{Cap: cap, Held: held, Charged: charged}
}

// Apply one H3Charge of n bytes from requester r (n <= 0 releases at most what r holds): returns
// (reply . budget), reply 1 when granted and 0 when the cap would be exceeded.
// local
func budgetStep(b H3Budget, r AlPid[H3Ack], n int64) struct{ Head int64; Tail H3Budget } {
	charged := h3budgetCharged(b)
	held := h3budgetHeld(b)
	have := alMapGetOr(charged, r, 0)
	d := func() any {
		if (n > 0) {
			if (alWrap((held + n)) <= h3budgetCap(b)) {
				return n
			} else {
				return 0
			}
		} else if (have < alWrap((0 - n))) {
			return alWrap((0 - have))
		} else {
			return n
		}
	}()
	left := alWrap((have + d))
	return struct{ Head int64; Tail H3Budget }{Head: func() any { if ((n <= 0) || (d > 0)) { return 1 }; return 0 }(), Tail: makeH3budget(
		h3budgetCap(b),
		alWrap((held + d)),
		func() any {
			if (left > 0) {
				return alPut(charged, r, left)
			} else if alHas(charged, r) {
				return alDel(charged, r)
			} else {
				return charged
			}
		}(),
	)}
}

// Release whatever an exited request actor p still held.
// local
func budgetDrop(b H3Budget, p AlPid[H3Ack]) H3Budget {
	charged := h3budgetCharged(b)
	if alHas(charged, p) {
		return makeH3budget(h3budgetCap(b), alWrap((h3budgetHeld(b) - alGet(charged, p))), alDel(charged, p))
	} else {
		return b
	}
}

// Remove one entry from a request tracking map if present.
// local
func untrack(active map[AlPid[H3Ctl]]int64, p AlPid[H3Ctl]) map[AlPid[H3Ctl]]int64 {
	if alHas(active, p) {
		return alNarrow[map[AlPid[H3Ctl]]int64](alDel(active, p))
	} else {
		return active
	}
}

// Wait for in-flight requests to finish (bounded), then close with H3_NO_ERROR. Budget requests keep
// being answered so uploads already in flight can complete during the drain.
// local
// !caps: (!io !actors)
func connDrain(c q.Quicconn, active map[AlPid[H3Ctl]]int64, deadline int64, bud H3Budget) bool {
	if ((alLen(mapKeys(active)) == 0) || (sysTimeNs() >= deadline)) {
		return q.quicClose(c, 256, "server shutdown")
	} else {
		__xar_msg := alRecvTimeout(50) // recv-match
		if __xar_msg == nil {
			return connDrain(c, active, deadline, bud)
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				return connDrain(c, untrack(active, p), deadline, budgetDrop(bud, p))
			}
			if __xar_v, ok := __xar_m.(H3Charge); ok {
				reply := __xar_v.Reply
				_ = reply
				rtag := __xar_v.Tag
				_ = rtag
				n := __xar_v.N
				_ = n
				r := budgetStep(bud, reply, n)
				if (n > 0) {
					send(reply, H3Ok{Tag: rtag, V: alHead(r)})
				}
				return connDrain(c, active, deadline, alTail(r))
			}
			panic("non-exhaustive")
		}
	}
}

// Per-connection server actor: control stream, request dispatch, critical unidirectional stream
// registration (claimed types), the request-body budget and graceful GOAWAY shutdown.
// local
// !caps: (!io !actors !e)
func serverConn(c q.Quicconn, handler func(H3Request) H3Response, ctlSid int64, tag int64, active map[AlPid[H3Ctl]]int64, maxBidi int64, claimed []int64, bud H3Budget) AlSym {
	__xar_msg := alRecvTimeout(60000) // recv-match
	if __xar_msg == nil {
		return serverConn(c, handler, ctlSid, tag, active, maxBidi, claimed, bud)
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if false {
			if (tg == tag) {
				if (sid >= 0) {
					me := self()
					p := func() any {
						if ((sid & 2) == 2) {
							return spawn(
								func() any {
									return uniStream(c, sid, me, "", nil)
								},
								nil,
							)
						} else {
							return spawn(
								func() any {
									return requestActor(c, sid, me, handler)
								},
								nil,
							)
						}
					}()
					ntag := sysTimeNs()
					monitor(p)
					q.quicAcceptStreamAsync(c, ntag, 1000)
					return serverConn(
						c,
						handler,
						ctlSid,
						ntag,
						func() any { if ((sid & 2) == 2) { return active }; return alPut(active, p, sid) }(),
						func() any { if ((sid & 2) == 2) { return maxBidi }; return func() any { if (sid > maxBidi) { return sid }; return maxBidi }() }(),
						claimed,
						bud,
					)
				} else {
					if (!alTruthy(connOpen(c))) {
						return alSym("closed")
					} else {
						ntag := sysTimeNs()
						q.quicAcceptStreamAsync(c, ntag, 1000)
						return serverConn(c, handler, ctlSid, ntag, active, maxBidi, claimed, bud)
					}
				}
			}
		}
		if __xar_v, ok := __xar_m.(H3Claim); ok {
			reply := __xar_v.Reply
			_ = reply
			rtag := __xar_v.Tag
			_ = rtag
			ty := __xar_v.Ty
			_ = ty
			code := h3UniCheck(claimed, ty)
			send(reply, H3Ok{Tag: rtag, V: code})
			return serverConn(
				c,
				handler,
				ctlSid,
				tag,
				active,
				maxBidi,
				func() any { if (code == 0) { return alCons(ty, claimed) }; return claimed }(),
				bud,
			)
		}
		if __xar_v, ok := __xar_m.(H3Charge); ok {
			reply := __xar_v.Reply
			_ = reply
			rtag := __xar_v.Tag
			_ = rtag
			n := __xar_v.N
			_ = n
			r := budgetStep(bud, reply, n)
			if (n > 0) {
				send(reply, H3Ok{Tag: rtag, V: alHead(r)})
			}
			return serverConn(c, handler, ctlSid, tag, active, maxBidi, claimed, alTail(r))
		}
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			reason := alHead(alTail(alTail(__xar_m)))
			_ = reason
			if (alHas(active, p) && (!(alEq(reason, alSym("normal"))))) {
				q.quicStreamReset(c, active[p], 258)
			}
			return serverConn(c, handler, ctlSid, tag, untrack(active, p), maxBidi, claimed, budgetDrop(bud, p))
		}
		if __xar_v, ok := __xar_m.(H3Stop); ok {
			reply := __xar_v.Reply
			_ = reply
			rtag := __xar_v.Tag
			_ = rtag
			goaway := func() any { if (maxBidi < 0) { return 0 }; return alWrap((maxBidi + 4)) }()
			q.quicStreamSend(c, ctlSid, h3EncodeFrame(H3Goaway{Id: goaway}), nil)
			connDrain(c, active, alWrap((sysTimeNs() + 5000000000)), bud)
			send(reply, H3Ok{Tag: rtag, V: goaway})
			return alSym("stopped")
		}
		if _, ok := __xar_m.(H3GoawaySeen); ok {
			return serverConn(c, handler, ctlSid, tag, active, maxBidi, claimed, bud)
		}
		panic("non-exhaustive")
	}
}

// Per-connection actor entry: open the control stream, then serve with a request-body budget of cap bytes.
// local
// !caps: (!io !actors !e)
func serverConnStart(c q.Quicconn, handler func(H3Request) H3Response, cap_2 int64) AlSym {
	ctl := q.quicOpenStream(c, nil)
	tag := sysTimeNs()
	if (ctl < 0) {
		q.quicClose(c, 259, "cannot open control stream")
		return alSym("error")
	} else {
		q.quicStreamSend(c, ctl, controlPreface(), nil)
		q.quicAcceptStreamAsync(c, tag, 1000)
		return serverConn(c, handler, ctl, tag, map[any]any{}, -1, nil, makeH3budget(cap_2, 0, map[any]any{}))
	}
}

// Ask every connection actor to shut down gracefully, all at once.
// local
// !caps: !actors
func sendStops(ps []AlPid[H3Ctl], tag int64) bool {
	if (ps == nil) {
		return true
	} else {
		send(alHead(ps), H3Stop{Reply: self(), Tag: tag})
		return sendStops(alTail(ps), tag)
	}
}

// Wait (bounded by deadline) until every connection actor acknowledged or exited.
// local
// !caps: (!io !actors)
func awaitStops(ps []AlPid[H3Ctl], tag int64, deadline int64) bool {
	left := alWrap(alDiv(alWrap((deadline - sysTimeNs())), 1000000))
	if ((ps == nil) || (left <= 0)) {
		return (ps == nil)
	} else {
		__xar_msg := alRecvTimeout(left) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				return awaitStops(removePid(ps, p, nil), tag, deadline)
			}
			if __xar_v, ok := __xar_m.(H3Ok); ok {
				tg := __xar_v.Tag
				_ = tg
				if (tg == tag) {
					return awaitStops(ps, tag, deadline)
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Remove a pid from a list.
// local
func removePid(ps []AlPid[H3Ctl], p AlPid[H3Ctl], acc []AlPid[H3Ctl]) []AlPid[H3Ctl] {
	if (ps == nil) {
		return reverse(acc)
	} else if alEqual(alHead(ps), p) {
		return removePid(alTail(ps), p, acc)
	} else {
		return removePid(alTail(ps), p, alCons(alHead(ps), acc))
	}
}

// Acceptor actor: accept QUIC connections and spawn a server actor (request-body budget cap) for each
// until stopped.
// local
// !caps: (!io !actors !e)
func acceptor(l q.Quiclistener, handler func(H3Request) H3Response, tag int64, conns []AlPid[H3Ctl], cap_2 int64) AlSym {
	__xar_msg := alRecvTimeout(60000) // recv-match
	if __xar_msg == nil {
		return acceptor(l, handler, tag, conns, cap_2)
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if false {
			if (tg == tag) {
				ntag := sysTimeNs()
				q.quicAcceptAsync(l, ntag, 1000)
				if alTruthy(pidp(p)) {
					qc := q.makeQuicconn(p, nil)
					cp := spawn(
						func() any {
							return serverConnStart(qc, handler, cap_2)
						},
						nil,
					)
					monitor(cp)
					return acceptor(l, handler, ntag, alCons(cp, conns), cap_2)
				} else {
					return acceptor(l, handler, ntag, conns, cap_2)
				}
			}
		}
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			return acceptor(l, handler, tag, removePid(conns, p, nil), cap_2)
		}
		if __xar_v, ok := __xar_m.(H3Stop); ok {
			reply := __xar_v.Reply
			_ = reply
			rtag := __xar_v.Tag
			_ = rtag
			{
				tag2 := sysTimeNs()
				sendStops(conns, tag2)
				awaitStops(conns, tag2, alWrap((sysTimeNs() + 20000000000)))
			}
			q.quicListenerClose(l)
			send(reply, H3Ok{Tag: rtag, V: alLen(conns)})
			return alSym("stopped")
		}
		panic("non-exhaustive")
	}
}

// Start an HTTP/3 server on 127.0.0.1-or-any host:port with an Ed25519 identity config, holding at most
// max-buffered bytes of unfinished request bodies per connection (a request past it is refused with
// H3_EXCESSIVE_LOAD, so it also bounds the largest request body).
// !caps: (!io !actors !fs-ro !e)
func acrH3StartOpts(host string, port int64, cfg q.Quicconfig, handler func(H3Request) H3Response, maxBuffered int64) *H3Server {
	l := q.quicListen(host, port, cfg)
	cap_2 := func() any { if (maxBuffered < 0) { return 0 }; return maxBuffered }()
	if (l == nil) {
		return nil
	} else {
		p := spawn(
			func() any {
				tag := sysTimeNs()
				q.quicAcceptAsync(l, tag, 1000)
				return acceptor(l, handler, tag, nil, cap_2)
			},
			nil,
		)
		return makeH3server(l, p, q.quicListenerPort(l))
	}
}

// Start an HTTP/3 server with the default 16 MiB per-connection request-body budget.
// !caps: (!io !actors !fs-ro !e)
func acrH3Start(host string, port int64, cfg q.Quicconfig, handler func(H3Request) H3Response) *H3Server {
	return acrH3StartOpts(host, port, cfg, handler, connBodyBudget())
}

// Bound UDP port of a server.
func acrH3Port(s H3Server) int64 {
	return h3serverPort(s)
}

// Gracefully stop: GOAWAY on every connection, drain in-flight requests, CONNECTION_CLOSE
// with H3_NO_ERROR, then close the listener. Returns t once stopped.
// !caps: (!io !actors)
func acrH3Stop(s H3Server) bool {
	tag := sysTimeNs()
	send(h3serverPid(s), H3Stop{Reply: self(), Tag: tag})
	__xar_msg := alRecvTimeout(30000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(H3Ok); ok {
			tg := __xar_v.Tag
			_ = tg
			if (tg == tag) {
				return true
			}
		}
		panic("non-exhaustive")
	}
}

// Client helper actor: read server unidirectional streams (a server-initiated bidirectional stream is
// H3_STREAM_CREATION_ERROR, RFC 9114 Section 6.1), register critical stream types and remember the
// GOAWAY id (-1 = none, validated by control-next); once the QUIC connection is gone (negative accept reply, :DOWN
// of the monitored QUIC actor, or a failed liveness check on the idle timeout) it stops polling.
// local
// !caps: (!io !actors)
func clientCtl(c q.Quicconn, tag int64, goaway int64, claimed []int64) AlSym {
	__xar_msg := alRecvTimeout(60000) // recv-match
	if __xar_msg == nil {
		if alTruthy(connOpen(c)) {
			return clientCtl(c, tag, goaway, claimed)
		} else {
			return clientCtlClosed(goaway)
		}
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			if alEqual(p, q.quicconnPid(c)) {
				return clientCtlClosed(goaway)
			}
		}
		if false {
			if (tg == tag) {
				if ((sid < 0) && (!alTruthy(connOpen(c)))) {
					return clientCtlClosed(goaway)
				} else if ((sid >= 0) && ((sid & 2) == 0)) {
					q.quicClose(c, 259, "server-initiated bidirectional stream")
					return clientCtlClosed(goaway)
				} else {
					ntag := sysTimeNs()
					me := self()
					if (sid >= 0) {
						spawn(
							func() any {
								return uniStream(c, sid, me, "", true)
							},
							nil,
						)
					}
					q.quicAcceptStreamAsync(c, ntag, 1000)
					return clientCtl(c, ntag, goaway, claimed)
				}
			}
		}
		if __xar_v, ok := __xar_m.(H3Claim); ok {
			reply := __xar_v.Reply
			_ = reply
			rtag := __xar_v.Tag
			_ = rtag
			ty := __xar_v.Ty
			_ = ty
			code := h3UniCheck(claimed, ty)
			send(reply, H3Ok{Tag: rtag, V: code})
			return clientCtl(
				c,
				tag,
				goaway,
				func() any { if (code == 0) { return alCons(ty, claimed) }; return claimed }(),
			)
		}
		if __xar_v, ok := __xar_m.(H3GoawaySeen); ok {
			id := __xar_v.Id
			_ = id
			if ((goaway >= 0) && (id > goaway)) {
				q.quicClose(c, 264, "GOAWAY id increased")
				return clientCtl(c, tag, goaway, claimed)
			} else {
				return clientCtl(c, tag, id, claimed)
			}
		}
		if __xar_v, ok := __xar_m.(H3Query); ok {
			reply := __xar_v.Reply
			_ = reply
			rtag := __xar_v.Tag
			_ = rtag
			send(reply, H3Ok{Tag: rtag, V: goaway})
			return clientCtl(c, tag, goaway, claimed)
		}
		if __xar_v, ok := __xar_m.(H3Polling); ok {
			reply := __xar_v.Reply
			_ = reply
			rtag := __xar_v.Tag
			_ = rtag
			send(reply, H3Ok{Tag: rtag, V: 1})
			return clientCtl(c, tag, goaway, claimed)
		}
		if __xar_v, ok := __xar_m.(H3Stop); ok {
			reply := __xar_v.Reply
			_ = reply
			rtag := __xar_v.Tag
			_ = rtag
			send(reply, H3Ok{Tag: rtag, V: goaway})
			return alSym("stopped")
		}
		panic("non-exhaustive")
	}
}

// Client helper after the QUIC connection closed: answer queries without polling the connection and
// exit on H3Stop or after 60 s without messages.
// local
// !caps: !actors
func clientCtlClosed(goaway int64) AlSym {
	__xar_msg := alRecvTimeout(60000) // recv-match
	if __xar_msg == nil {
		return alSym("closed")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(H3GoawaySeen); ok {
			id := __xar_v.Id
			_ = id
			return clientCtlClosed(func() any { if (goaway < 0) { return id }; return goaway }())
		}
		if __xar_v, ok := __xar_m.(H3Claim); ok {
			reply := __xar_v.Reply
			_ = reply
			rtag := __xar_v.Tag
			_ = rtag
			send(reply, H3Ok{Tag: rtag, V: 0})
			return clientCtlClosed(goaway)
		}
		if __xar_v, ok := __xar_m.(H3Query); ok {
			reply := __xar_v.Reply
			_ = reply
			rtag := __xar_v.Tag
			_ = rtag
			send(reply, H3Ok{Tag: rtag, V: goaway})
			return clientCtlClosed(goaway)
		}
		if __xar_v, ok := __xar_m.(H3Polling); ok {
			reply := __xar_v.Reply
			_ = reply
			rtag := __xar_v.Tag
			_ = rtag
			send(reply, H3Ok{Tag: rtag, V: 0})
			return clientCtlClosed(goaway)
		}
		if __xar_v, ok := __xar_m.(H3Stop); ok {
			reply := __xar_v.Reply
			_ = reply
			rtag := __xar_v.Tag
			_ = rtag
			send(reply, H3Ok{Tag: rtag, V: goaway})
			return alSym("closed")
		}
		panic("non-exhaustive")
	}
}

// Connect to an HTTP/3 server: QUIC handshake (ALPN from cfg), control stream with SETTINGS.
// !caps: (!io !actors !fs-ro)
func acrH3Connect(host string, port int64, cfg q.Quicconfig, tmo int64) *H3Client {
	c := q.quicConnect(host, port, cfg, tmo)
	if (c == nil) {
		return nil
	} else {
		ctl := q.quicOpenStream(c, nil)
		if ((ctl < 0) || (!(alTruthy(q.quicStreamSend(c, ctl, controlPreface(), nil))))) {
			q.quicClose(c, 258, "control stream")
			return nil
		} else {
			p := spawn(
				func() any {
					tag := sysTimeNs()
					monitor(q.quicconnPid(c))
					q.quicAcceptStreamAsync(c, tag, 1000)
					return clientCtl(c, tag, -1, nil)
				},
				nil,
			)
			return makeH3client(c, ctl, p, host)
		}
	}
}

// GOAWAY stream id received from the server, or -1 when none arrived yet.
// !caps: (!io !actors)
func acrH3Goaway(cl H3Client) int64 {
	tag := sysTimeNs()
	send(h3clientCtl(cl), H3Query{Reply: self(), Tag: tag})
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return -1
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(H3Ok); ok {
			tg := __xar_v.Tag
			_ = tg
			v := __xar_v.V
			_ = v
			if (tg == tag) {
				return v
			}
		}
		panic("non-exhaustive")
	}
}

// Diagnostic hook: 1 while the client helper still polls the QUIC connection for peer streams, 0
// once it noticed the connection is gone, -1 when the helper does not answer.
// !caps: (!io !actors)
func acrH3ClientPolling(cl H3Client) int64 {
	tag := sysTimeNs()
	send(h3clientCtl(cl), H3Polling{Reply: self(), Tag: tag})
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return -1
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(H3Ok); ok {
			tg := __xar_v.Tag
			_ = tg
			v := __xar_v.V
			_ = v
			if (tg == tag) {
				return v
			}
		}
		panic("non-exhaustive")
	}
}

// Send one request on a new bidirectional stream and wait up to tmo ms for the full response.
// Returns nil after GOAWAY, on stream errors, malformed responses or timeout; a frame that may not
// appear on a request stream also closes the connection with its H3 error code.
// !caps: (!io !actors)
func acrH3Request(cl H3Client, method string, path string, headers []struct{ Head string; Tail string }, body string, tmo int64) *H3Response {
	if (acrH3Goaway(cl) >= 0) {
		return nil
	} else {
		c := h3clientConn(cl)
		sid := q.quicOpenStream(c, true)
		fields := append(
			[]any{
				alCons(":method", method),
				alCons(":scheme", "https"),
				alCons(":authority", h3clientHost(cl)),
				alCons(":path", path),
			},
			userHeaders(lowerHeaders(headers, nil), nil),
			func() any { if (alLen(body) > 0) { return []any{alCons("content-length", alStr(alLen(body)))} }; return nil }(),
		)
		wire := h3EncodeFrames(alCons(H3Headers{Block: qpackEncodeFieldSection(fields)}, dataFrames(body, 0, nil)))
		if ((sid < 0) || (!(alTruthy(q.quicStreamSend(c, sid, wire, true))))) {
			return nil
		} else {
			resp := readToFin(c, sid, nil, 0, 67108864, alWrap((sysTimeNs() + alWrap((tmo * 1000000)))))
			code := func() any { if (resp == nil) { return 0 }; return requestFrameCode(resp, 0, true) }()
			if (resp == nil) {
				return nil
			} else if (code > 0) {
				q.quicClose(c, code, "frame not allowed on request stream")
				return nil
			} else {
				return h3ParseResponse(resp, alEqual(method, "HEAD"))
			}
		}
	}
}

// Close the client: GOAWAY on the control stream, then CONNECTION_CLOSE with H3_NO_ERROR.
// !caps: (!io !actors)
func acrH3Close(cl H3Client) bool {
	c := h3clientConn(cl)
	tag := sysTimeNs()
	q.quicStreamSend(c, h3clientCtlSid(cl), h3EncodeFrame(H3Goaway{Id: 0}), nil)
	send(h3clientCtl(cl), H3Stop{Reply: self(), Tag: tag})
	{
		__xar_msg := alRecvTimeout(2000) // recv-match
		if __xar_msg == nil {
			_ = nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (func() bool { _, ok := __xar_m.(H3Ok); return ok }() &&
				func() bool { tg := __xar_m.(H3Ok).Tag; _ = tg; return (tg == tag) }()) {
				tg := __xar_m.(H3Ok).Tag
				_ = tg
				_ = true
			}
		}
	}
	return q.quicClose(c, 256, "client done")
}

