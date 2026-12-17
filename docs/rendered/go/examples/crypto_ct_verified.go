// [Alien pure view (go) | 8 fns, 0 structs | 0 effectful]
package alien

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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }

// Fold the XOR of every byte pair into diff, so the loop never exits early on a mismatch; the trip count
// depends only on the public length.
// ct-declassify
// local
func bytesCtEqLoop(a string, b string, i int64, n int64, diff int64) bool {
	if (i >= n) {
		return (diff == 0)
	} else {
		return bytesCtEqLoop(a, b, alWrap((i + 1)), n, (diff | (alAt(a, i) ^ alAt(b, i))))
	}
}

// Constant-time byte-string equality: lengths are public, contents are compared without early exit.
// ct-check: 0s,1s
func bytesCtEq(a string, b string) bool {
	return ((alLen(a) == alLen(b)) && alTruthy(bytesCtEqLoop(a, b, 0, alLen(a), 0)))
}

// Check a request tag against HMAC-SHA256(key, body) in constant time; key, body and tag may all be secret.
// ct-check: 0s,1s,2s
func verifyApiHmac(key string, body string, tag string) bool {
	return bytesCtEq(hmacSha256(key, body), tag)
}

// Append b ^ (mask & (a ^ b)) for bytes i..n: every byte of both keys is read whatever the mask.
// local
// !unique: sb: !strbuf, -> !strbuf
func selectLoop(mask int64, a string, b string, i int64, n int64, sb Strbuf) Strbuf {
	if (i >= n) {
		return sb
	} else {
		xb := alAt(b, i)
		return selectLoop(
			mask,
			a,
			b,
			alWrap((i + 1)),
			n,
			strbufPushByteBang(sb, (xb ^ (mask & (alAt(a, i) ^ xb)))),
		)
	}
}

// Pick the primary key when use-primary is 1 and the fallback key when it is 0, with no secret branch or index:
// the bit becomes an all-ones or all-zero mask. Both keys have the same public length.
// ct-check: 0x,1s,2s
func selectFallbackKey(usePrimary int64, primary string, fallback string) string {
	n := alLen(fallback)
	if (alLen(primary) == n) {
		return strbufToStr(selectLoop(alWrap((0 - (usePrimary & 1))), primary, fallback, 0, n, strbufNew(n)))
	} else {
		panic("select-fallback-key: key length mismatch")
	}
}

// INSECURE, kept as a counterexample. It returns the same answers as bytes-ct-eq but stops at the first differing
// byte, so its running time tells an attacker how many leading tag bytes are right. alien-ir-verify --ct-check
// insecure-early-exit-eq:0s,1s rejects it at Level A (br on the byte compare) and Level B (jcc / b.cond on secret
// flags) on both targets. Do not annotate it with `ct-check:`.
func insecureEarlyExitEq(a string, b string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if (!(alAt(a, i) == alAt(b, i))) {
		return nil
	} else {
		return insecureEarlyExitEq(a, b, alWrap((i + 1)), n)
	}
}

// One "name=ok" line, or "name=FAIL" when a self-check does not hold.
// local
func check(name string, ok bool) string {
	return alCat(name, func() any { if alTruthy(ok) { return "=ok" }; return "=FAIL" }())
}

// Pure demo driver: RFC 4231 test case 2 MAC verification, a forged tag, key selection and the leaky compare.
func main() string {
	key := "Jefe"
	body := "what do ya want for nothing?"
	tag := hmacSha256(key, body)
	forged := alCat(alSub(tag, 0, 31), alSub(tag, 0, 1))
	k1 := "primary-key-0123456789abcdef0123"
	k2 := "fallback-key-0123456789abcdef012"
	return stringJoin(
		[]any{
			check("rfc4231-tc2", ((alLen(tag) == 32) && (bytesU32beAt(tag, 0) == 1541194054))),
			check("verify-good", verifyApiHmac(key, body, tag)),
			check("reject-forged", (!(alTruthy(verifyApiHmac(key, body, forged))))),
			check("select-primary", alEqual(selectFallbackKey(1, k1, k2), k1)),
			check("select-fallback", alEqual(selectFallbackKey(0, k1, k2), k2)),
			check(
				"leaky-same-answer",
				alEqual(insecureEarlyExitEq(tag, forged, 0, 32), bytesCtEq(tag, forged)),
			),
		},
		" ",
	)
}

