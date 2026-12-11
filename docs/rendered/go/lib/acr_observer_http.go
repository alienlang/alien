// [Alien pure view (go) | 21 fns, 1 structs | 0 effectful]
package acr_observer_http

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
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

// module acr_observer_http

// export: queryparamres, qpmissing, qpfound, qpduplicate, parse-nonneg-i64, parse-pos-i64, const-time-eq-p, origin-loopback-syntax-p, allowed-origin-p, host-header-ok-p, parse-unique-query-param, json-escape-str, json-str, html-escape-str, bytes-to-hex

// Result of parsing a unique HTTP query parameter (distinguishing missing, found, and duplicate).
type QueryParamRes interface {
	isQueryParamRes()
}

type QpMissing struct{}

func (QpMissing) isQueryParamRes() {}

type QpFound struct {
	Val string
}

func (QpFound) isQueryParamRes() {}

type QpDuplicate struct{}

func (QpDuplicate) isQueryParamRes() {}

// Convert a 4-bit nibble 0..15 into its lowercase hexadecimal ASCII character.
// local
func hexDigit(n int64) string {
	return bytesByte(func() any { if (n < 10) { return alWrap((48 + n)) }; return alWrap((87 + n)) }())
}

// Escape a single byte according to RFC 8259 JSON string rules.
// local
func jsonEscapeByte(b int64) string {
	if (b == 34) {
		return "\\\""
	} else if (b == 92) {
		return "\\\\"
	} else if (b == 8) {
		return "\\b"
	} else if (b == 12) {
		return "\\f"
	} else if (b == 10) {
		return "\\n"
	} else if (b == 13) {
		return "\\r"
	} else if (b == 9) {
		return "\\t"
	} else if (b < 32) {
		return alCat("\\u00", hexDigit(alShr(b, 4)), hexDigit((b & 15)))
	} else {
		return bytesByte(b)
	}
}

// Tail-recursively escape bytes of s for RFC 8259 JSON string output.
// local
func jsonEscapeLoop(s string, i int64, n int64, acc []string) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		return jsonEscapeLoop(s, alWrap((i + 1)), n, alCons(jsonEscapeByte(alAt(s, i)), acc))
	}
}

// Escape string s for safe embedding inside double-quoted RFC 8259 JSON strings.
func jsonEscapeStr(s string) string {
	return jsonEscapeLoop(s, 0, alLen(s), nil)
}

// Wrap string s in double quotes with full RFC 8259 JSON escaping.
func jsonStr(s string) string {
	return alCat("\"", jsonEscapeStr(s), "\"")
}

// Escape a single byte for safe HTML text and attribute rendering (XSS prevention).
// local
func htmlEscapeByte(b int64) string {
	if (b == 38) {
		return "&amp;"
	} else if (b == 60) {
		return "&lt;"
	} else if (b == 62) {
		return "&gt;"
	} else if (b == 34) {
		return "&quot;"
	} else if (b == 39) {
		return "&#39;"
	} else {
		return bytesByte(b)
	}
}

// Tail-recursively escape bytes of s for HTML XSS safety.
// local
func htmlEscapeLoop(s string, i int64, n int64, acc []string) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		return htmlEscapeLoop(s, alWrap((i + 1)), n, alCons(htmlEscapeByte(alAt(s, i)), acc))
	}
}

// Escape HTML metacharacters (&, <, >, ", ') to prevent XSS injection.
func htmlEscapeStr(s string) string {
	return htmlEscapeLoop(s, 0, alLen(s), nil)
}

// Encode raw binary bytes as a lowercase hexadecimal string.
// local
func bytesToHexLoop(b string, i int64, n int64, acc []string) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		v := alAt(b, i)
		return bytesToHexLoop(
			b,
			alWrap((i + 1)),
			n,
			alCons(hexDigit((v & 15)), alCons(hexDigit(alShr(v, 4)), acc)),
		)
	}
}

// Encode raw bytes as lowercase hexadecimal (two characters per byte, high nibble first).
func bytesToHex(b string) string {
	return bytesToHexLoop(b, 0, alLen(b), nil)
}

// Constant-time byte comparison loop accumulating XOR differences across all bytes.
// local
func constTimeEqLoop(a string, b string, i int64, n int64, diff int64) bool {
	if (i >= n) {
		return (diff == 0)
	} else {
		return constTimeEqLoop(a, b, alWrap((i + 1)), n, (diff | (alAt(a, i) ^ alAt(b, i))))
	}
}

// Constant-time equality check for non-empty secret tokens; returns nil if empty or length differs.
func constTimeEqP(a string, b string) bool {
	na := alLen(a)
	nb := alLen(b)
	if ((na <= 0) || (!(na == nb))) {
		return nil
	} else {
		return constTimeEqLoop(a, b, 0, na, 0)
	}
}

// Parse a non-negative base-10 ASCII integer strictly within signed 61-bit fixnum (<= 2^60 - 1).
// Returns -1 on non-digit bytes or overflow (never wraps 2^61 + 1 to 1).
// local
func parseNonnegI64Loop(s string, i int64, n int64, acc int64) int64 {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		if ((c < 48) || (c > 57)) {
			return -1
		} else {
			d := alWrap((c - 48))
			if ((acc > 115292150460684697) || ((acc == 115292150460684697) && (d > 5))) {
				return -1
			} else {
				return parseNonnegI64Loop(s, alWrap((i + 1)), n, alWrap((alWrap((acc * 10)) + d)))
			}
		}
	}
}

// Parse s as a non-negative 61-bit fixnum, returning -1 on empty, non-decimal, or overflow.
func parseNonnegI64(s string) int64 {
	if (alLen(s) <= 0) {
		return -1
	} else {
		return parseNonnegI64Loop(s, 0, alLen(s), 0)
	}
}

// Parse s as a strictly positive 61-bit fixnum (1 .. 2^60 - 1), returning -1 on invalid/overflow.
func parsePosI64(s string) int64 {
	v := parseNonnegI64(s)
	if (v <= 0) {
		return -1
	} else {
		return v
	}
}

// Validate that an Origin header (if non-empty) has valid loopback http:// syntax with port 1..65535.
func originLoopbackSyntaxP(origin string) bool {
	n := alLen(origin)
	if (n == 0) {
		return true
	} else {
		portStr := func() any {
			if ((n > 17) && alEqual(alSub(origin, 0, 17), "http://127.0.0.1:")) {
				return alSub(origin, 17, n)
			} else if ((n > 17) && alEqual(alSub(origin, 0, 17), "http://localhost:")) {
				return alSub(origin, 17, n)
			} else if ((n > 13) && alEqual(alSub(origin, 0, 13), "http://[::1]:")) {
				return alSub(origin, 13, n)
			} else if (alEqual(origin, "http://127.0.0.1") ||
				alEqual(origin, "http://localhost") ||
				alEqual(origin, "http://[::1]")) {
				return "80"
			} else {
				return ""
			}
		}()
		p := parsePosI64(portStr)
		return ((p >= 1) && (p <= 65535))
	}
}

// Validate that an Origin header (if non-empty) exactly matches our bound loopback HTTP origin.
func allowedOriginP(origin string, httpPort int64) bool {
	if (alLen(origin) == 0) {
		return true
	} else if ((httpPort <= 0) || (httpPort > 65535)) {
		return nil
	} else {
		pstr := alStr(httpPort)
		return (alEqual(origin, alCat("http://127.0.0.1:", pstr)) ||
			alEqual(origin, alCat("http://localhost:", pstr)) ||
			alEqual(origin, alCat("http://[::1]:", pstr)) ||
			((httpPort == 80) &&
				(alEqual(origin, "http://127.0.0.1") ||
					alEqual(origin, "http://localhost") ||
					alEqual(origin, "http://[::1]"))))
	}
}

// Accept a non-empty loopback Host (127.0.0.1, localhost, [::1], optional port 1..65535) so a
// DNS-rebinding page (Host: attacker.example) cannot read the dashboard, its kill token, or the JSON APIs.
// local
func loopbackHostP(host0 string) bool {
	host := stringDowncase(host0)
	n := alLen(host)
	c := func() any {
		if alTruthy(stringEqAt(host, 0, "127.0.0.1")) {
			return 9
		} else if alTruthy(stringEqAt(host, 0, "localhost")) {
			return 9
		} else if alTruthy(stringEqAt(host, 0, "[::1]")) {
			return 5
		} else {
			return -1
		}
	}()
	return ((c >= 0) &&
		((n == c) ||
			((alAt(host, c) == 58) &&
				(parsePosI64(alSub(host, alWrap((c + 1)), n)) <= 65535) &&
				(parsePosI64(alSub(host, alWrap((c + 1)), n)) > 0))))
}

// Accept an absent Host field (HTTP/1.0, already gated by the HTTP parser) or a loopback one, and refuse
// an explicitly empty "Host:" value, which carries no authority the loopback check could vouch for.
func hostHeaderOkP(present bool, host string) bool {
	return ((!alTruthy(present)) || ((alLen(host) > 0) && alTruthy(loopbackHostP(host))))
}

// Scan an entire HTTP query string for key, detecting missing, unique, or duplicate occurrences.
// local
func findUniqueQueryParamLoop(q string, pos int64, qlen int64, key string, klen int64, prefix string, plen int64, found bool, val string) QueryParamRes {
	if (pos >= qlen) {
		if alTruthy(found) {
			return QpFound{Val: val}
		} else {
			return QpMissing{}
		}
	} else {
		amp := stringFind(q, "&", pos)
		segEnd := func() any { if (amp >= 0) { return amp }; return qlen }()
		segLen := alWrap((segEnd - pos))
		nextPos := func() any { if (amp >= 0) { return alWrap((amp + 1)) }; return qlen }()
		isKv := ((segLen >= plen) && alEqual(alSub(q, pos, alWrap((pos + plen))), prefix))
		isBare := ((segLen == klen) && alEqual(alSub(q, pos, segEnd), key))
		if (alTruthy(isKv) || alTruthy(isBare)) {
			if alTruthy(found) {
				return QpDuplicate{}
			} else {
				return findUniqueQueryParamLoop(
					q,
					nextPos,
					qlen,
					key,
					klen,
					prefix,
					plen,
					true,
					func() any { if alTruthy(isKv) { return alSub(q, alWrap((pos + plen)), segEnd) }; return "" }(),
				)
			}
		} else {
			return findUniqueQueryParamLoop(q, nextPos, qlen, key, klen, prefix, plen, found, val)
		}
	}
}

// Extract a unique query parameter value for key, returning QpDuplicate if repeated.
func parseUniqueQueryParam(q string, key string) QueryParamRes {
	prefix := alCat(key, "=")
	return findUniqueQueryParamLoop(q, 0, alLen(q), key, alLen(key), prefix, alLen(prefix), nil, "")
}

