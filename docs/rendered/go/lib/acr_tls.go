// [Alien pure view (go) | 166 fns, 3 structs | 54 effectful]
// effects: spawn=3
package acr_tls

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
func alVecRef(v any, i int64) any { return alAt(v, i) }
func alVecFromList(xs any) []any {
	if s, ok := xs.([]any); ok {
		out := make([]any, len(s))
		copy(out, s)
		return out
	}
	var out []any
	for p, ok := xs.(AlPair); ok; p, ok = xs.(AlPair) {
		out = append(out, p.Head)
		xs = p.Tail
	}
	return out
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
func alInt(x any) int64 {
	switch v := x.(type) {
	case int64:
		return v
	case float64:
		return int64(v)
	default:
		return 0
	}
}
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alGet(m map[any]any, k any) any { return m[k] }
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
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_tls

// export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-gcm-encrypt, aes128-gcm-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-close, acr-tls-close-notify, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

// import acr_net

// import acr_tls_crypto

// import acr_tls_asn1

// import acr_tls_msg

// Match a host against SAN identities, falling back to CN only when SAN is absent.
func acrTlsHostnameMatch(host string, sanNames []string, commonName string, sanPresent bool) bool {
	return x509HostnameMatch(host, sanNames, commonName, sanPresent)
}

// Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body.
func acrTlsParsePem(pem string) []string {
	return pemParseCerts(pem)
}

// Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
// !caps: (!fs-ro !try)
func acrTlsLoadSystemCa() string {
	return pemLoadSystemCa()
}

// Emit n carry passes over the ten radix-2^25.5 limbs v0..v9 (26 bits for even limbs, 25 for odd; the carry out
// of v9 folds into v0 as 2^255 = 19 mod p), then one more v0 -> v1 carry, and pack the limbs into a Field vector.
// macro
func fpReducePasses(n any) any {
	limb := func(i any) any {
		return alSym(alCat("v", alStr(i)))
	}
	width := func(i any) any {
		if (alMod(i, 2) == 0) {
			return 26
		} else {
			return 25
		}
	}
	mask := func(i any) any {
		if (alMod(i, 2) == 0) {
			return 67108863
		} else {
			return 33554431
		}
	}
	addPass := func(self any, i any, acc any) any {
		if (i >= 10) {
			return alCons([]any{alSym("v0"), []any{alSym("fx+"), alSym("v0"), []any{alSym("fx*"), alSym("c"), 19}}}, acc)
		} else {
			v := limb(i)
			acc1 := func() any { if (i == 0) { return acc }; return alCons([]any{v, []any{alSym("fx+"), v, alSym("c")}}, acc) }()
			acc2 := alCons([]any{alSym("c"), []any{alSym("fxshr"), v, width(i)}}, acc1)
			acc3 := alCons([]any{v, []any{alSym("fxand"), v, mask(i)}}, acc2)
			return self(self, (i + 1), acc3)
		}
	}
	passes := func(self any, p any, acc any) any {
		if (p >= n) {
			return acc
		} else {
			return self(self, (p + 1), addPass(addPass, 0, acc))
		}
	}
	tail := []any{
		[]any{alSym("v0"), []any{alSym("fxand"), alSym("v0"), 67108863}},
		[]any{alSym("v1"), []any{alSym("fx+"), alSym("v1"), []any{alSym("fxshr"), alSym("v0"), 26}}},
	}
	limbs := func(self any, i any, acc any) any {
		if (i < 0) {
			return acc
		} else {
			return self(self, (i - 1), alCons(limb(i), acc))
		}
	}
	bnds := reverse(
		alCons([]any{
			[]any{alSym("r"), []any{alSym("!i64-vec"), 10}},
			[]any{alSym("i64-vec-from-list"), alCons(alSym("list"), limbs(limbs, 9, nil))},
		}, append(tail, passes(passes, 0, nil))),
	)
	return []any{alSym("let*"), bnds, alSym("r")}
}

// Emit a 10-limb fp-reduce call applying binary op to corresponding limbs of a and b.
// macro
func fpBinopReduce(op any, a any, b any) any {
	go_ := func(self any, i any, acc any) any {
		if (i < 0) {
			return alCons(alSym("fp-reduce"), acc)
		} else {
			return self(
				self,
				(i - 1),
				alCons([]any{op, []any{alSym("i64-vec-ref"), a, i}, []any{alSym("i64-vec-ref"), b, i}}, acc),
			)
		}
	}
	return go_(go_, 9, nil)
}

// Emit a 10-limb fp-reduce call of a - b + 4p, whose limbs (each at least the matching limb of a reduced b)
// keep every intermediate limb nonnegative.
// macro
func fpSubReduce(a any, b any) any {
	go_ := func(self any, i any, acc any) any {
		if (i < 0) {
			return alCons(alSym("fp-reduce"), acc)
		} else {
			return self(
				self,
				(i - 1),
				alCons([]any{
					alSym("fx+"),
					[]any{alSym("fx-"), []any{alSym("i64-vec-ref"), a, i}, []any{alSym("i64-vec-ref"), b, i}},
					func() any {
						if (i == 0) {
							return 268435380
						} else if (alMod(i, 2) == 0) {
							return 268435452
						} else {
							return 134217724
						}
					}(),
				}, acc),
			)
		}
	}
	return go_(go_, 9, nil)
}

// Emit a 10-limb fp-reduce call scaling each limb of a by constant or scalar k.
// macro
func fpScaleReduce(a any, k any) any {
	go_ := func(self any, i any, acc any) any {
		if (i < 0) {
			return alCons(alSym("fp-reduce"), acc)
		} else {
			return self(self, (i - 1), alCons([]any{alSym("fx*"), k, []any{alSym("i64-vec-ref"), a, i}}, acc))
		}
	}
	return go_(go_, 9, nil)
}

// Emit a 10-limb masked selection packed into a Field vector.
// macro
func fpSelectLimbs(a any, b any, mask any) any {
	go_ := func(self any, i any, acc any) any {
		if (i < 0) {
			return []any{alSym("i64-vec-from-list"), alCons(alSym("list"), acc)}
		} else {
			return self(self, (i - 1), alCons([]any{alSym("fp-select-limb"), a, b, mask, i}, acc))
		}
	}
	return go_(go_, 9, nil)
}

// Emit the unrolled radix-2^25.5 product. Coefficient k sums a[i]*b[j] over i+j = k plus 19*a[i]*b[j] over
// i+j = k+10, doubling a[i] when i and j are both odd (two odd limb weights overshoot their sum by one bit);
// 19*b[j] and 2*a[i] are computed once.
// macro
func fpMulBody(a any, b any) any {
	lsym := func(pfx any, i any) any {
		return alSym(alCat(pfx, alStr(i)))
	}
	sumFold := func(self any, acc any, xs any) any {
		if (xs == nil) {
			return acc
		} else {
			return self(self, []any{alSym("fx+"), acc, alHead(xs)}, alTail(xs))
		}
	}
	sumList := func(xs any) any {
		return sumFold(sumFold, alHead(xs), alTail(xs))
	}
	term := func(i any, j any) any {
		return []any{
			alSym("fx*"),
			func() any { if ((alMod(i, 2) == 1) && (alMod(j, 2) == 1)) { return lsym("a2_", i) }; return lsym("a", i) }(),
			func() any { if ((i + j) >= 10) { return lsym("b19_", j) }; return lsym("b", j) }(),
		}
	}
	terms := func(self any, k any, i any, acc any) any {
		if (i > 9) {
			return reverse(acc)
		} else {
			return self(self, k, (i + 1), alCons(term(i, alMod(((k - i) + 10), 10)), acc))
		}
	}
	coeffs := func(self any, k any, acc any) any {
		if (k < 0) {
			return acc
		} else {
			return self(self, (k - 1), alCons(sumList(terms(terms, k, 0, nil)), acc))
		}
	}
	loads := func(self any, i any, acc any) any {
		if (i < 0) {
			return acc
		} else {
			return self(
				self,
				(i - 1),
				alCons([]any{lsym("a", i), []any{alSym("i64-vec-ref"), a, i}}, alCons([]any{lsym("b", i), []any{alSym("i64-vec-ref"), b, i}}, acc)),
			)
		}
	}
	scaled := func(self any, i any, acc any) any {
		if (i > 9) {
			return acc
		} else {
			return self(
				self,
				(i + 1),
				append(
					acc,
					alCons([]any{lsym("b19_", i), []any{alSym("fx*"), 19, lsym("b", i)}}, func() any { if (alMod(i, 2) == 1) { return []any{[]any{lsym("a2_", i), []any{alSym("fx*"), 2, lsym("a", i)}}} }; return nil }()),
				),
			)
		}
	}
	bnds := scaled(scaled, 1, loads(loads, 9, nil))
	return []any{alSym("let*"), bnds, alCons(alSym("fp-reduce"), coeffs(coeffs, 9, nil))}
}

// Emit the unrolled radix-2^25.5 square: each pair i < j counts twice, odd-odd pairs double again and pairs with
// i+j >= 10 fold by 19 (so 55 limb products instead of 100).
// macro
func fpSquareBody(a any) any {
	asym := func(i any) any {
		return alSym(alCat("a", alStr(i)))
	}
	sumFold := func(self any, acc any, xs any) any {
		if (xs == nil) {
			return acc
		} else {
			return self(self, []any{alSym("fx+"), acc, alHead(xs)}, alTail(xs))
		}
	}
	sumList := func(xs any) any {
		return sumFold(sumFold, alHead(xs), alTail(xs))
	}
	loads := func(self any, i any, acc any) any {
		if (i < 0) {
			return acc
		} else {
			return self(self, (i - 1), alCons([]any{asym(i), []any{alSym("i64-vec-ref"), a, i}}, acc))
		}
	}
	term := func(i any, j any) any {
		f := (func() any { if (i < j) { return 2 }; return 1 }() * func() any { if ((alMod(i, 2) == 1) && (alMod(j, 2) == 1)) { return 2 }; return 1 }() * func() any { if ((i + j) >= 10) { return 19 }; return 1 }())
		prod := []any{alSym("fx*"), asym(i), asym(j)}
		if (f == 1) {
			return prod
		} else {
			return []any{alSym("fx*"), f, prod}
		}
	}
	pairs := func(self any, k any, i any, acc any) any {
		if (i > 9) {
			return reverse(acc)
		} else {
			j := alMod(((k - i) + 10), 10)
			return self(
				self,
				k,
				(i + 1),
				func() any { if (i <= j) { return alCons(term(i, j), acc) }; return acc }(),
			)
		}
	}
	coeffs := func(self any, k any, acc any) any {
		if (k < 0) {
			return acc
		} else {
			return self(self, (k - 1), alCons(sumList(pairs(pairs, k, 0, nil)), acc))
		}
	}
	return []any{alSym("let*"), loads(loads, 9, nil), alCons(alSym("fp-reduce"), coeffs(coeffs, 9, nil))}
}

// Carry ten nonnegative limb sums once through every limb (folding 2^255 -> 19) and once more from limb 0 into
// limb 1, then materialize one Field vector. Each limb ends within its width except limb 1, which may exceed
// 2^25 by less than 2^13; with such inputs every product coefficient stays below 125*2^52 < 2^59, inside the
// signed 61-bit fixnum range.
// local
func fpReduce(v0 int64, v1 int64, v2 int64, v3 int64, v4 int64, v5 int64, v6 int64, v7 int64, v8 int64, v9 int64) Field {
	return fpReducePasses(1)
}

// Add two field elements modulo p.
// local
func fpAdd(a Field, b Field) Field {
	return fpBinopReduce(fxPlus, a, b)
}

// Subtract two field elements modulo p (adding 4p keeps every limb nonnegative).
// local
func fpSub(a Field, b Field) Field {
	return fpSubReduce(a, b)
}

// Reduced schoolbook product of two reduced elements (see fp-reduce for the coefficient bound).
// local
func fpMul(a Field, b Field) Field {
	return fpMulBody(a, b)
}

// Multiply by the public Montgomery coefficient without a full convolution.
// local
func fpScale(a Field, k int64) Field {
	return fpScaleReduce(a, k)
}

// Keep the first coordinate for bit zero or the second for bit one, with a mask rather than a branch on
// an X25519 scalar bit.
// local
func fpSelect(a Field, b Field, bit int64) Field {
	mask := alWrap((-bit))
	var r []int64 /* len=10 */ = fpSelectLimbs(a, b, mask)
	return r
}

// Square in radix 2^25.5 with a fixed access pattern; the coefficient bound matches fp-mul.
// local
func fpSquare(a Field) Field {
	return fpSquareBody(a)
}

// Repeated squares over a fixed field exponent or addition-chain segment.
// local
func fpSquares(a Field, count int64) Field {
	if (count == 0) {
		return a
	} else {
		return fpSquares(fpSquare(a), alWrap((count - 1)))
	}
}

// Compute z^(2^250-1) and z^11, the common chain for inversion and the Ed25519 square root.
// local
func fpChain250(z Field) struct{ Head Field; Tail Field } {
	z2 := fpSquare(z)
	z8 := fpSquares(z2, 2)
	z9 := fpMul(z, z8)
	z11 := fpMul(z2, z9)
	p5 := fpMul(fpSquare(z11), z9)
	p10 := fpMul(fpSquares(p5, 5), p5)
	p20 := fpMul(fpSquares(p10, 10), p10)
	p40 := fpMul(fpSquares(p20, 20), p20)
	p50 := fpMul(fpSquares(p40, 10), p10)
	p100 := fpMul(fpSquares(p50, 50), p50)
	p200 := fpMul(fpSquares(p100, 100), p100)
	p250 := fpMul(fpSquares(p200, 50), p50)
	return alCons(p250, z11)
}

// Invert with the fixed exponent p-2. Zero maps to zero for the X25519 ladder.
// local
func fpInv(z Field) Field {
	chain := fpChain250(z)
	return fpMul(fpSquares(alHead(chain), 5), alTail(chain))
}

// Advance the RFC 7748 Montgomery ladder in projective coordinates.
// The ladder uses fixed-width field operations and masked swaps on every scalar bit.
// local
func x25519Ladder(scalar string, u Field, i int64, x2 Field, z2 Field, x3 Field, z3 Field, swap int64) string {
	if (i < 0) {
		x := fpSelect(x2, x3, swap)
		z := fpSelect(z2, z3, swap)
		return fpToBytes(fpMul(x, fpInv(z)))
	} else {
		bit := scalarBit(scalar, i)
		s := (swap ^ bit)
		nx2 := fpSelect(x2, x3, s)
		nz2 := fpSelect(z2, z3, s)
		nx3 := fpSelect(x3, x2, s)
		nz3 := fpSelect(z3, z2, s)
		a := fpAdd(nx2, nz2)
		aa := fpSquare(a)
		b := fpSub(nx2, nz2)
		bb := fpSquare(b)
		e := fpSub(aa, bb)
		c := fpAdd(nx3, nz3)
		d := fpSub(nx3, nz3)
		da := fpMul(d, a)
		cb := fpMul(c, b)
		sum := fpAdd(da, cb)
		diff := fpSub(da, cb)
		return x25519Ladder(
			scalar,
			u,
			alWrap((i - 1)),
			fpMul(aa, bb),
			fpMul(e, fpAdd(aa, fpScale(e, 121665))),
			fpSquare(sum),
			fpMul(u, fpSquare(diff)),
			bit,
		)
	}
}

// Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys.
func x25519Scalarmult(k string, u string) string {
	if ((!(alLen(k) == 32)) || (!(alLen(u) == 32))) {
		panic("X25519 requires 32-byte inputs")
	} else {
		coord := fpLoad(u)
		return x25519Ladder(x25519ClampScalar(k), coord, 254, fpSmall(1), fpSmall(0), coord, fpSmall(1), 0)
	}
}

// X25519 base-point multiplication (u = 9) through the birationally equivalent Ed25519 base point: the fixed-base
// comb gives [k]B and u = (1 + y) / (1 - y) = (Z + Y) / (Z - Y), byte-identical to the ladder on u = 9.
func x25519Base(k string) string {
	if (!(alLen(k) == 32)) {
		panic("X25519 requires 32-byte inputs")
	} else {
		pt := edScalarmultBase(x25519ClampScalar(k))
		y := nth(1, pt)
		z := nth(2, pt)
		return fpToBytes(fpMul(fpAdd(z, y), fpInv(fpSub(z, y))))
	}
}

// Emit 20-round unrolled ChaCha20 keystream XOR into flat let* locals so state stays in registers.
// macro
func chacha20UnrolledXor64(key any, ctr any, nonce any, data any, off any) any {
	xsym := func(i any) any {
		return alSym(alCat("x", alStr(i)))
	}
	rot32 := func(v any, l any, r any) any {
		return []any{
			alSym("fxand"),
			[]any{alSym("fxor"), []any{alSym("fxshl"), v, l}, []any{alSym("fxshr"), v, r}},
			4294967295,
		}
	}
	qrStep := func(a any, b any, d any, l any, r any, acc any) any {
		return alCons([]any{d, rot32(d, l, r)}, alCons([]any{d, []any{alSym("fxxor"), d, a}}, alCons([]any{a, []any{alSym("fxand"), []any{alSym("fx+"), a, b}, 4294967295}}, acc)))
	}
	qr := func(ia any, ib any, ic any, id any, acc any) any {
		a := xsym(ia)
		b := xsym(ib)
		c := xsym(ic)
		d := xsym(id)
		return qrStep(
			c,
			d,
			b,
			7,
			25,
			qrStep(a, b, d, 8, 24, qrStep(c, d, b, 12, 20, qrStep(a, b, d, 16, 16, acc))),
		)
	}
	dr := func(acc any) any {
		return qr(
			3,
			4,
			9,
			14,
			qr(
				2,
				7,
				8,
				13,
				qr(
					1,
					6,
					11,
					12,
					qr(0, 5, 10, 15, qr(3, 7, 11, 15, qr(2, 6, 10, 14, qr(1, 5, 9, 13, qr(0, 4, 8, 12, acc))))),
				),
			),
		)
	}
	rounds := func(self any, n any, acc any) any {
		if (n <= 0) {
			return acc
		} else {
			return self(self, (n - 1), dr(acc))
		}
	}
	initBnds := []any{
		[]any{alSym("k0"), []any{alSym("bytes-u32-at"), key, 0}},
		[]any{alSym("k1"), []any{alSym("bytes-u32-at"), key, 4}},
		[]any{alSym("k2"), []any{alSym("bytes-u32-at"), key, 8}},
		[]any{alSym("k3"), []any{alSym("bytes-u32-at"), key, 12}},
		[]any{alSym("k4"), []any{alSym("bytes-u32-at"), key, 16}},
		[]any{alSym("k5"), []any{alSym("bytes-u32-at"), key, 20}},
		[]any{alSym("k6"), []any{alSym("bytes-u32-at"), key, 24}},
		[]any{alSym("k7"), []any{alSym("bytes-u32-at"), key, 28}},
		[]any{alSym("n0"), []any{alSym("bytes-u32-at"), nonce, 0}},
		[]any{alSym("n1"), []any{alSym("bytes-u32-at"), nonce, 4}},
		[]any{alSym("n2"), []any{alSym("bytes-u32-at"), nonce, 8}},
		[]any{alSym("x0"), 1634760805},
		[]any{alSym("x1"), 857760878},
		[]any{alSym("x2"), 2036477234},
		[]any{alSym("x3"), 1797285236},
		[]any{alSym("x4"), alSym("k0")},
		[]any{alSym("x5"), alSym("k1")},
		[]any{alSym("x6"), alSym("k2")},
		[]any{alSym("x7"), alSym("k3")},
		[]any{alSym("x8"), alSym("k4")},
		[]any{alSym("x9"), alSym("k5")},
		[]any{alSym("x10"), alSym("k6")},
		[]any{alSym("x11"), alSym("k7")},
		[]any{alSym("x12"), ctr},
		[]any{alSym("x13"), alSym("n0")},
		[]any{alSym("x14"), alSym("n1")},
		[]any{alSym("x15"), alSym("n2")},
	}
	inits := []any{
		1634760805,
		857760878,
		2036477234,
		1797285236,
		alSym("k0"),
		alSym("k1"),
		alSym("k2"),
		alSym("k3"),
		alSym("k4"),
		alSym("k5"),
		alSym("k6"),
		alSym("k7"),
		ctr,
		alSym("n0"),
		alSym("n1"),
		alSym("n2"),
	}
	outWords := func(self any, i any, ys any, acc any) any {
		if (ys == nil) {
			return alCons(alSym("cat"), reverse(acc))
		} else {
			pos := func() any { if (i == 0) { return off }; return []any{alSym("fx+"), off, (i * 4)} }()
			return self(
				self,
				(i + 1),
				alTail(ys),
				alCons([]any{
					alSym("bytes-u32"),
					[]any{
						alSym("fxxor"),
						[]any{alSym("fx+"), xsym(i), alHead(ys)},
						[]any{alSym("bytes-u32-at"), data, pos},
					},
				}, acc),
			)
		}
	}
	allBnds := reverse(rounds(rounds, 10, reverse(initBnds)))
	return []any{alSym("let*"), allBnds, outWords(outWords, 0, inits, nil)}
}

// XOR the 64 bytes at data[off..off+64) with the keystream block for counter ctr. All twenty rounds
// are unrolled at compile time into flat locals so the state stays in registers/frame.
// local
func chacha20Xor64(key string, ctr int64, nonce string, data string, off int64) string {
	return chacha20UnrolledXor64(key, ctr, nonce, data, off)
}

// Produce a block after the caller has checked key, nonce and counter bounds.
// local
func chacha20BlockCore(key string, counter int64, nonce string) string {
	return chacha20Xor64(key, counter, nonce, zeroBytes(64), 0)
}

// Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter.
// local
func chacha20InputsOk(key string, ctr int64, nonce string, n int64) bool {
	return ((alLen(key) == 32) &&
		(alLen(nonce) == 12) &&
		(ctr >= 0) &&
		(ctr <= 4294967295) &&
		(n <= ((4294967296 - ctr) * 64)))
}

// Produce one 64-byte ChaCha20 block; reject invalid inputs before doing word arithmetic.
func chacha20Block(key string, counter int64, nonce string) string {
	if alTruthy(chacha20InputsOk(key, counter, nonce, 64)) {
		return chacha20BlockCore(key, counter, nonce)
	} else {
		panic("Invalid ChaCha20 key, nonce or counter")
	}
}

// Encrypt/decrypt data[off..end) in place-read 64-byte blocks, one output string per block, joined once.
// Only a final partial block slices its input and keystream.
// local
func chacha20Stream(key string, ctr int64, nonce string, data string, off int64, end int64, acc []string) string {
	rem := alWrap((end - off))
	if (rem <= 0) {
		return bytesConcat(reverse(acc))
	} else if (rem >= 64) {
		return chacha20Stream(
			key,
			alWrap((ctr + 1)),
			nonce,
			data,
			alWrap((off + 64)),
			end,
			alCons(chacha20Xor64(key, ctr, nonce, data, off), acc),
		)
	} else {
		return bytesConcat(reverse(alCons(bytesXor(alSub(data, off, end), alSub(chacha20BlockCore(key, ctr, nonce), 0, rem)), acc)))
	}
}

// Encrypt/decrypt a stream without ever reusing block counter zero on overflow.
func chacha20Encrypt(key string, counter int64, nonce string, plaintext string) string {
	if alTruthy(chacha20InputsOk(key, counter, nonce, alLen(plaintext))) {
		return chacha20Stream(key, counter, nonce, plaintext, 0, alLen(plaintext), nil)
	} else {
		panic("Invalid ChaCha20 key, nonce or counter range")
	}
}

// Finish Poly1305 by fully carrying, selecting h or h-p without a branch, and adding s.
// local
func poly1305Finish(key string, h0 int64, h1 int64, h2 int64, h3 int64, h4 int64) string {
	mask := 67108863
	h2_2 := alWrap((h2 + alShr(h1, 26)))
	h1_2 := (h1 & mask)
	h3_2 := alWrap((h3 + alShr(h2_2, 26)))
	h2_3 := (h2_2 & mask)
	h4_2 := alWrap((h4 + alShr(h3_2, 26)))
	h3_3 := (h3_2 & mask)
	h0_2 := alWrap((h0 + alWrap((alShr(h4_2, 26) * 5))))
	h4_3 := (h4_2 & mask)
	h1_3 := alWrap((h1_2 + alShr(h0_2, 26)))
	h0_3 := (h0_2 & mask)
	g0 := alWrap((h0_3 + 5))
	g1 := alWrap((h1_3 + alShr(g0, 26)))
	g2 := alWrap((h2_3 + alShr(g1, 26)))
	g3 := alWrap((h3_3 + alShr(g2, 26)))
	g4 := alWrap((alWrap((h4_3 + alShr(g3, 26))) - 67108864))
	keep := alShr(g4, 26)
	reduce := (keep ^ -1)
	h0_4 := ((h0_3 & keep) | ((g0 & mask) & reduce))
	h1_4 := ((h1_3 & keep) | ((g1 & mask) & reduce))
	h2_4 := ((h2_3 & keep) | ((g2 & mask) & reduce))
	h3_4 := ((h3_3 & keep) | ((g3 & mask) & reduce))
	h4_4 := ((h4_3 & keep) | (g4 & reduce))
	f0 := alWrap((u32((h0_4 | alWrap(alShl(h1_4, 26)))) + bytesU32At(key, 16)))
	f1 := alWrap((alWrap((u32((alShr(h1_4, 6) | alWrap(alShl(h2_4, 20)))) + bytesU32At(key, 20))) + alShr(f0, 32)))
	f2 := alWrap((alWrap((u32((alShr(h2_4, 12) | alWrap(alShl(h3_4, 14)))) + bytesU32At(key, 24))) + alShr(f1, 32)))
	f3 := alWrap((alWrap((u32((alShr(h3_4, 18) | alWrap(alShl(h4_4, 8)))) + bytesU32At(key, 28))) + alShr(f2, 32)))
	return alCat(bytesU32(f0), bytesU32(f1), bytesU32(f2), bytesU32(f3))
}

// Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58. Absorbs msg[i..n),
// then each (bytes . end) segment, reading full blocks in place. A short final block gets the 0x01
// terminator, or in padded mode (the RFC 8439 AEAD layout) zero fill as a full 16-byte block.
// local
func poly1305Loop(key string, msg string, i int64, n int64, segs []struct{ Head string; Tail int64 }, padded bool, r0 int64, r1 int64, r2 int64, r3 int64, r4 int64, h0 int64, h1 int64, h2 int64, h3 int64, h4 int64) string {
	remaining := alWrap((n - i))
	if (remaining > 0) {
		mask := 67108863
		full := alOr(padded, func() any { return (remaining >= 16) })
		block := func() any {
			if (remaining >= 16) {
				return msg
			} else if alTruthy(padded) {
				return alCat(alSub(msg, i, n), zeroBytes(16))
			} else {
				return alCat(alSub(msg, i, n), bytesU64(1), bytesU64(0))
			}
		}()
		off := func() any { if (remaining >= 16) { return i }; return 0 }()
		hibit := func() any { if alTruthy(full) { return 16777216 }; return 0 }()
		h0_2 := alWrap((h0 + (bytesU32At(block, off) & mask)))
		h1_2 := alWrap((h1 + (alShr(bytesU32At(block, alWrap((off + 3))), 2) & mask)))
		h2_2 := alWrap((h2 + (alShr(bytesU32At(block, alWrap((off + 6))), 4) & mask)))
		h3_2 := alWrap((h3 + (alShr(bytesU32At(block, alWrap((off + 9))), 6) & mask)))
		h4_2 := alWrap((h4 + alWrap((alShr(bytesU32At(block, alWrap((off + 12))), 8) + hibit))))
		s1 := alWrap((r1 * 5))
		s2 := alWrap((r2 * 5))
		s3 := alWrap((r3 * 5))
		s4 := alWrap((r4 * 5))
		d0 := alWrap((alWrap((alWrap((h0_2 * r0)) + alWrap((h1_2 * s4)))) + alWrap((alWrap((h2_2 * s3)) + alWrap((alWrap((h3_2 * s2)) + alWrap((h4_2 * s1))))))))
		d1 := alWrap((alWrap((alWrap((h0_2 * r1)) + alWrap((h1_2 * r0)))) + alWrap((alWrap((h2_2 * s4)) + alWrap((alWrap((h3_2 * s3)) + alWrap((h4_2 * s2))))))))
		d2 := alWrap((alWrap((alWrap((h0_2 * r2)) + alWrap((h1_2 * r1)))) + alWrap((alWrap((h2_2 * r0)) + alWrap((alWrap((h3_2 * s4)) + alWrap((h4_2 * s3))))))))
		d3 := alWrap((alWrap((alWrap((h0_2 * r3)) + alWrap((h1_2 * r2)))) + alWrap((alWrap((h2_2 * r1)) + alWrap((alWrap((h3_2 * r0)) + alWrap((h4_2 * s4))))))))
		d4 := alWrap((alWrap((alWrap((h0_2 * r4)) + alWrap((h1_2 * r3)))) + alWrap((alWrap((h2_2 * r2)) + alWrap((alWrap((h3_2 * r1)) + alWrap((h4_2 * r0))))))))
		d1_2 := alWrap((d1 + alShr(d0, 26)))
		d2_2 := alWrap((d2 + alShr(d1_2, 26)))
		d3_2 := alWrap((d3 + alShr(d2_2, 26)))
		d4_2 := alWrap((d4 + alShr(d3_2, 26)))
		a0 := alWrap(((d0 & mask) + alWrap((alShr(d4_2, 26) * 5))))
		return poly1305Loop(
			key,
			msg,
			alWrap((i + 16)),
			n,
			segs,
			padded,
			r0,
			r1,
			r2,
			r3,
			r4,
			(a0 & mask),
			alWrap(((d1_2 & mask) + alShr(a0, 26))),
			(d2_2 & mask),
			(d3_2 & mask),
			(d4_2 & mask),
		)
	} else if (segs == nil) {
		return poly1305Finish(key, h0, h1, h2, h3, h4)
	} else {
		seg := alHead(segs)
		return poly1305Loop(
			key,
			alHead(seg),
			0,
			alTail(seg),
			alTail(segs),
			padded,
			r0,
			r1,
			r2,
			r3,
			r4,
			h0,
			h1,
			h2,
			h3,
			h4,
		)
	}
}

// Clamp r from a 32-byte one-time key and authenticate msg[0..n) followed by segs.
// local
func poly1305Run(key string, msg string, n int64, segs []struct{ Head string; Tail int64 }, padded bool) string {
	return poly1305Loop(
		key,
		msg,
		0,
		n,
		segs,
		padded,
		(bytesU32At(key, 0) & 67108863),
		(alShr(bytesU32At(key, 3), 2) & 67108611),
		(alShr(bytesU32At(key, 6), 4) & 67092735),
		(alShr(bytesU32At(key, 9), 6) & 66076671),
		(alShr(bytesU32At(key, 12), 8) & 1048575),
		0,
		0,
		0,
		0,
		0,
	)
}

// Clamp r as five limbs and authenticate msg with a 32-byte one-time key.
func poly1305Mac(key string, msg string) string {
	if (!(alLen(key) == 32)) {
		panic("Poly1305 requires a 32-byte key")
	} else {
		return poly1305Run(key, msg, alLen(msg), nil, nil)
	}
}

// RFC 8439 2.8 tag over pad16(aad) || pad16(ct[0..ct-len)) || len(aad) || len(ct), absorbing every part
// in place instead of first concatenating the whole construction.
// local
func aeadTag(polyKey string, aad string, ct string, ctLen int64) string {
	return poly1305Run(
		polyKey,
		aad,
		alLen(aad),
		[]any{alCons(ct, ctLen), alCons(alCat(bytesU64(alLen(aad)), bytesU64(ctLen)), 16)},
		true,
	)
}

// AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag.
func aeadEncrypt(key string, nonce string, aad string, plaintext string) string {
	polyKey := alSub(chacha20Block(key, 0, nonce), 0, 32)
	ct := chacha20Encrypt(key, 1, nonce, plaintext)
	return alCat(ct, aeadTag(polyKey, aad, ct, alLen(ct)))
}

// AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch. The tag is checked in constant
// time over the ciphertext prefix in place, before any plaintext is produced.
func aeadDecrypt(key string, nonce string, aad string, ciphertextTag string) *string {
	total := alLen(ciphertextTag)
	if ((total < 16) || (!(alTruthy(chacha20InputsOk(key, 1, nonce, alWrap((total - 16))))))) {
		return nil
	} else {
		ctLen := alWrap((total - 16))
		polyKey := alSub(chacha20Block(key, 0, nonce), 0, 32)
		expected := aeadTag(polyKey, aad, ciphertextTag, ctLen)
		if alTruthy(bytesCtEq(alSub(ciphertextTag, ctLen, total), expected)) {
			return chacha20Stream(key, 1, nonce, ciphertextTag, 0, ctLen, nil)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Concatenate 16 byte values into one S-box row.
// local
func bytes16(a int64, b int64, c int64, d int64, e int64, f int64, g int64, h int64, i int64, j int64, k int64, l int64, m int64, n int64, o int64, p int64) string {
	return alCat(bytesByte(a), bytesByte(b), bytesByte(c), bytesByte(d), bytesByte(e), bytesByte(f), bytesByte(g), bytesByte(h), bytesByte(i), bytesByte(j), bytesByte(k), bytesByte(l), bytesByte(m), bytesByte(n), bytesByte(o), bytesByte(p))
}

// FIPS 197 forward S-box (SubBytes lookup table), indexed by the input byte.
// local
func aesSbox() string {
	return bytesConcat(
		[]any{
			bytes16(99, 124, 119, 123, 242, 107, 111, 197, 48, 1, 103, 43, 254, 215, 171, 118),
			bytes16(202, 130, 201, 125, 250, 89, 71, 240, 173, 212, 162, 175, 156, 164, 114, 192),
			bytes16(183, 253, 147, 38, 54, 63, 247, 204, 52, 165, 229, 241, 113, 216, 49, 21),
			bytes16(4, 199, 35, 195, 24, 150, 5, 154, 7, 18, 128, 226, 235, 39, 178, 117),
			bytes16(9, 131, 44, 26, 27, 110, 90, 160, 82, 59, 214, 179, 41, 227, 47, 132),
			bytes16(83, 209, 0, 237, 32, 252, 177, 91, 106, 203, 190, 57, 74, 76, 88, 207),
			bytes16(208, 239, 170, 251, 67, 77, 51, 133, 69, 249, 2, 127, 80, 60, 159, 168),
			bytes16(81, 163, 64, 143, 146, 157, 56, 245, 188, 182, 218, 33, 16, 255, 243, 210),
			bytes16(205, 12, 19, 236, 95, 151, 68, 23, 196, 167, 126, 61, 100, 93, 25, 115),
			bytes16(96, 129, 79, 220, 34, 42, 144, 136, 70, 238, 184, 20, 222, 94, 11, 219),
			bytes16(224, 50, 58, 10, 73, 6, 36, 92, 194, 211, 172, 98, 145, 149, 228, 121),
			bytes16(231, 200, 55, 109, 141, 213, 78, 169, 108, 86, 244, 234, 101, 122, 174, 8),
			bytes16(186, 120, 37, 46, 28, 166, 180, 198, 232, 221, 116, 31, 75, 189, 139, 138),
			bytes16(112, 62, 181, 102, 72, 3, 246, 14, 97, 53, 87, 185, 134, 193, 29, 158),
			bytes16(225, 248, 152, 17, 105, 217, 142, 148, 155, 30, 135, 233, 206, 85, 40, 223),
			bytes16(140, 161, 137, 13, 191, 230, 66, 104, 65, 153, 45, 15, 176, 84, 187, 22),
		},
	)
}

// GF(2^8) doubling modulo the AES polynomial x^8+x^4+x^3+x+1, branch-free in the input byte.
// local
func aesXtime(a int64) int64 {
	return ((alWrap(alShl(a, 1)) & 255) ^ (27 & alWrap((0 - alShr(a, 7)))))
}

// Eleven AES-128 round keys as 44 little-endian 32-bit words.
type AesKeys = []int64

// S-box lookup of byte (w >> sh), placed back at bit sh. Bounds-checked byte indexing into the table.
// local
func aesSubShift(sbox string, a int64, b int64, c int64, d int64) int64 {
	return ((alAt(sbox, (a & 255)) | alWrap(alShl(alAt(sbox, (alShr(b, 8) & 255)), 8))) | (alWrap(alShl(alAt(sbox, (alShr(c, 16) & 255)), 16)) | alWrap(alShl(alAt(sbox, alShr(d, 24)), 24))))
}

// MixColumns of one little-endian packed column u, then AddRoundKey rk.
// local
func aesMixColumn(u int64, rk int64) int64 {
	r1 := ((alShr(u, 8) | alWrap(alShl(u, 24))) & 4294967295)
	t0 := (u ^ r1)
	xt := (alWrap(alShl((t0 & 2139062143), 1)) ^ alWrap(((alShr(t0, 7) & 16843009) * 27)))
	r2 := ((alShr(t0, 16) | alWrap(alShl(t0, 16))) & 4294967295)
	return ((xt ^ r1) ^ (r2 ^ rk))
}

// FIPS 197 5.2 key expansion in little-endian words, carrying the previous four words: RotWord is a
// one-byte right rotation and Rcon lands in the low byte. Branches depend only on the public index.
// local
func aes128Expand(sbox string, i int64, rcon int64, w0 int64, w1 int64, w2 int64, w3 int64, acc []int64) []int64 {
	if (i == 44) {
		return reverse(acc)
	} else {
		word0 := ((i & 3) == 0)
		rot := (alShr(w3, 8) | alWrap(alShl((w3 & 255), 24)))
		w := func() any { if alTruthy(word0) { return ((w0 ^ rcon) ^ aesSubShift(sbox, rot, rot, rot, rot)) }; return (w0 ^ w3) }()
		return aes128Expand(
			sbox,
			alWrap((i + 1)),
			func() any { if alTruthy(word0) { return aesXtime(rcon) }; return rcon }(),
			w1,
			w2,
			w3,
			w,
			alCons(w, acc),
		)
	}
}

// Load the 16-byte key as round key 0 and expand the remaining ten round keys into one packed vector.
// local
func aes128KeySchedule(sbox string, key string) AesKeys {
	k0 := bytesU32At(key, 0)
	k1 := bytesU32At(key, 4)
	k2 := bytesU32At(key, 8)
	k3 := bytesU32At(key, 12)
	ks := alVecFromList(aes128Expand(sbox, 4, 1, k0, k1, k2, k3, []any{k3, k2, k1, k0}))
	return ks
}

// Emit 10-round unrolled AES-128 encryption and XOR with data[off..off+16) in flat let* locals.
// macro
func aes128UnrolledXor(sbox any, ks any, w0 any, w1 any, w2 any, w3 any, data any, off any) any {
	addRound := func(r any, acc any) any {
		base := (r * 4)
		return alCons([]any{alSym("s3"), alSym("t3")}, alCons([]any{alSym("s2"), alSym("t2")}, alCons([]any{alSym("s1"), alSym("t1")}, alCons([]any{alSym("s0"), alSym("t0")}, alCons([]any{
			alSym("t3"),
			[]any{
				alSym("aes-mix-column"),
				[]any{alSym("aes-sub-shift"), sbox, alSym("s3"), alSym("s0"), alSym("s1"), alSym("s2")},
				[]any{alSym("i64-vec-ref"), ks, (base + 3)},
			},
		}, alCons([]any{
			alSym("t2"),
			[]any{
				alSym("aes-mix-column"),
				[]any{alSym("aes-sub-shift"), sbox, alSym("s2"), alSym("s3"), alSym("s0"), alSym("s1")},
				[]any{alSym("i64-vec-ref"), ks, (base + 2)},
			},
		}, alCons([]any{
			alSym("t1"),
			[]any{
				alSym("aes-mix-column"),
				[]any{alSym("aes-sub-shift"), sbox, alSym("s1"), alSym("s2"), alSym("s3"), alSym("s0")},
				[]any{alSym("i64-vec-ref"), ks, (base + 1)},
			},
		}, alCons([]any{
			alSym("t0"),
			[]any{
				alSym("aes-mix-column"),
				[]any{alSym("aes-sub-shift"), sbox, alSym("s0"), alSym("s1"), alSym("s2"), alSym("s3")},
				[]any{alSym("i64-vec-ref"), ks, base},
			},
		}, acc))))))))
	}
	rounds := func(self any, r any, acc any) any {
		if (r >= 10) {
			return acc
		} else {
			return self(self, (r + 1), addRound(r, acc))
		}
	}
	init := []any{
		[]any{alSym("s3"), []any{alSym("fxxor"), w3, []any{alSym("i64-vec-ref"), ks, 3}}},
		[]any{alSym("s2"), []any{alSym("fxxor"), w2, []any{alSym("i64-vec-ref"), ks, 2}}},
		[]any{alSym("s1"), []any{alSym("fxxor"), w1, []any{alSym("i64-vec-ref"), ks, 1}}},
		[]any{alSym("s0"), []any{alSym("fxxor"), w0, []any{alSym("i64-vec-ref"), ks, 0}}},
	}
	finalWord := func(a any, b any, c any, d any, ki any, byteOff any) any {
		pos := func() any { if (byteOff == 0) { return off }; return []any{alSym("fx+"), off, byteOff} }()
		return []any{
			alSym("bytes-u32"),
			[]any{
				alSym("fxxor"),
				[]any{
					alSym("fxxor"),
					[]any{alSym("aes-sub-shift"), sbox, a, b, c, d},
					[]any{alSym("i64-vec-ref"), ks, ki},
				},
				[]any{alSym("bytes-u32-at"), data, pos},
			},
		}
	}
	return []any{
		alSym("let*"),
		reverse(rounds(rounds, 1, init)),
		[]any{
			alSym("cat"),
			finalWord(alSym("s0"), alSym("s1"), alSym("s2"), alSym("s3"), 40, 0),
			finalWord(alSym("s1"), alSym("s2"), alSym("s3"), alSym("s0"), 41, 4),
			finalWord(alSym("s2"), alSym("s3"), alSym("s0"), alSym("s1"), 42, 8),
			finalWord(alSym("s3"), alSym("s0"), alSym("s1"), alSym("s2"), 43, 12),
		},
	}
}

// Encrypt the little-endian input words w0..w3 under ks and XOR the result with data[off..off+16).
// All ten rounds are unrolled at compile time into flat locals so state stays in registers.
// local
func aesXorBlock(sbox string, ks AesKeys, w0 int64, w1 int64, w2 int64, w3 int64, data string, off int64) string {
	return aes128UnrolledXor(sbox, ks, w0, w1, w2, w3, data, off)
}

// Encrypt one 16-byte block.
// local
func aes128Block(sbox string, ks AesKeys, input string) string {
	return aesXorBlock(
		sbox,
		ks,
		bytesU32At(input, 0),
		bytesU32At(input, 4),
		bytesU32At(input, 8),
		bytesU32At(input, 12),
		zeroBytes(16),
		0,
	)
}

// Reverse the byte order of a 32-bit word, converting between little-endian loads and GHASH lanes.
// local
func bswap32(v int64) int64 {
	return ((alWrap(alShl((v & 255), 24)) | alWrap(alShl((v & 65280), 8))) | ((alShr(v, 8) & 65280) | alShr(v, 24)))
}

// XOR two 16-byte blocks in four 32-bit lanes.
// local
func block16Xor(a string, b string) string {
	return alCat(bytesU32((bytesU32At(a, 0) ^ bytesU32At(b, 0))), bytesU32((bytesU32At(a, 4) ^ bytesU32At(b, 4))), bytesU32((bytesU32At(a, 8) ^ bytesU32At(b, 8))), bytesU32((bytesU32At(a, 12) ^ bytesU32At(b, 12))))
}

// Carry-less 32x16-bit product (48 bits) of x (split into 3 bit classes mod 3) and y. Branch-free.
// local
func clmul32x16(xa int64, xb int64, xc int64, y int64) int64 {
	ya := (y & 37449)
	yb := (y & 9362)
	yc := (y & 18724)
	return (((((alWrap((xa * ya)) ^ alWrap((xb * yc))) ^ alWrap((xc * yb))) & 40210710958665) | (((alWrap((xa * yb)) ^ alWrap((xb * ya))) ^ alWrap((xc * yc))) & 80421421917330)) | (((alWrap((xa * yc)) ^ alWrap((xb * yb))) ^ alWrap((xc * ya))) & 160842843834660))
}

// Right shift of a 128-bit value by s, for the word whose next higher word is hi.
// local
func shr128Word(hi int64, lo int64, s int64) int64 {
	return ((alShr(lo, s) | alWrap(alShl(hi, alWrap((32 - s))))) & 4294967295)
}

// Emit branch-free Karatsuba GF(2^128) multiplication of (y xor block) * h into z0..z3, then evaluate body.
// macro
func ghashKaratsubaStep(data any, off any, y0 any, y1 any, y2 any, y3 any, h0 any, h1 any, h2 any, h3 any, body any) any {
	psym := func(pfx any, name any) any {
		return alSym(alCat(pfx, name))
	}
	clmul32 := func(pfx any, xExpr any, yExpr any, out0 any, out1 any, acc any) any {
		vx := psym(pfx, "_x")
		vy := psym(pfx, "_y")
		xa := psym(pfx, "_xa")
		xb := psym(pfx, "_xb")
		xc := psym(pfx, "_xc")
		rl := psym(pfx, "_rl")
		rh := psym(pfx, "_rh")
		return alCons([]any{out1, []any{alSym("fxxor"), []any{alSym("fxshr"), rh, 16}, []any{alSym("fxshr"), rl, 32}}}, alCons([]any{
			out0,
			[]any{alSym("fxand"), []any{alSym("fxxor"), rl, []any{alSym("fxshl"), rh, 16}}, 4294967295},
		}, alCons([]any{rh, []any{alSym("clmul-32x16"), xa, xb, xc, []any{alSym("fxshr"), vy, 16}}}, alCons([]any{rl, []any{alSym("clmul-32x16"), xa, xb, xc, []any{alSym("fxand"), vy, 65535}}}, alCons([]any{xc, []any{alSym("fxand"), vx, 613566756}}, alCons([]any{xb, []any{alSym("fxand"), vx, 2454267026}}, alCons([]any{xa, []any{alSym("fxand"), vx, 1227133513}}, alCons([]any{vy, yExpr}, alCons([]any{vx, xExpr}, acc)))))))))
	}
	clmul64 := func(pfx any, u1E any, u0E any, v1E any, v0E any, acc any) any {
		u1 := psym(pfx, "_u1")
		u0 := psym(pfx, "_u0")
		v1 := psym(pfx, "_v1")
		v0 := psym(pfx, "_v0")
		l0 := psym(pfx, "_l0")
		l1 := psym(pfx, "_l1")
		hh0 := psym(pfx, "_h0")
		hh1 := psym(pfx, "_h1")
		m0 := psym(pfx, "_m0")
		m1 := psym(pfx, "_m1")
		acc0 := alCons([]any{v0, v0E}, alCons([]any{v1, v1E}, alCons([]any{u0, u0E}, alCons([]any{u1, u1E}, acc))))
		acc1 := clmul32(alCat(pfx, "_l"), u0, v0, l0, l1, acc0)
		acc2 := clmul32(alCat(pfx, "_h"), u1, v1, hh0, hh1, acc1)
		acc3 := clmul32(
			alCat(pfx, "_m"),
			[]any{alSym("fxxor"), u0, u1},
			[]any{alSym("fxxor"), v0, v1},
			m0,
			m1,
			acc2,
		)
		return alCons([]any{psym(pfx, "0"), l0}, alCons([]any{
			psym(pfx, "1"),
			[]any{alSym("fxxor"), l1, []any{alSym("fxxor"), m0, []any{alSym("fxxor"), l0, hh0}}},
		}, alCons([]any{
			psym(pfx, "2"),
			[]any{alSym("fxxor"), hh0, []any{alSym("fxxor"), m1, []any{alSym("fxxor"), l1, hh1}}},
		}, alCons([]any{psym(pfx, "3"), hh1}, acc3))))
	}
	init := []any{
		[]any{
			alSym("a3"),
			[]any{
				alSym("fxxor"),
				y3,
				[]any{alSym("bswap32"), []any{alSym("bytes-u32-at"), data, []any{alSym("fx+"), off, 12}}},
			},
		},
		[]any{
			alSym("a2"),
			[]any{
				alSym("fxxor"),
				y2,
				[]any{alSym("bswap32"), []any{alSym("bytes-u32-at"), data, []any{alSym("fx+"), off, 8}}},
			},
		},
		[]any{
			alSym("a1"),
			[]any{
				alSym("fxxor"),
				y1,
				[]any{alSym("bswap32"), []any{alSym("bytes-u32-at"), data, []any{alSym("fx+"), off, 4}}},
			},
		},
		[]any{
			alSym("a0"),
			[]any{alSym("fxxor"), y0, []any{alSym("bswap32"), []any{alSym("bytes-u32-at"), data, off}}},
		},
	}
	afterMuls := clmul64(
		"pm",
		[]any{alSym("fxxor"), alSym("a0"), alSym("a2")},
		[]any{alSym("fxxor"), alSym("a1"), alSym("a3")},
		[]any{alSym("fxxor"), h0, h2},
		[]any{alSym("fxxor"), h1, h3},
		clmul64(
			"ph",
			alSym("a0"),
			alSym("a1"),
			h0,
			h1,
			clmul64("pl", alSym("a2"), alSym("a3"), h2, h3, init),
		),
	)
	shrMix := func(hi any, lo any) any {
		return []any{
			alSym("fxxor"),
			[]any{alSym("fxxor"), lo, []any{alSym("shr128-word"), hi, lo, 1}},
			[]any{
				alSym("fxxor"),
				[]any{alSym("shr128-word"), hi, lo, 2},
				[]any{alSym("shr128-word"), hi, lo, 7},
			},
		}
	}
	reduceBnds := []any{
		[]any{
			alSym("p2"),
			[]any{
				alSym("fxxor"),
				alSym("pl2"),
				[]any{alSym("fxxor"), alSym("pm0"), []any{alSym("fxxor"), alSym("pl0"), alSym("ph0")}},
			},
		},
		[]any{
			alSym("p3"),
			[]any{
				alSym("fxxor"),
				alSym("pl3"),
				[]any{alSym("fxxor"), alSym("pm1"), []any{alSym("fxxor"), alSym("pl1"), alSym("ph1")}},
			},
		},
		[]any{
			alSym("p4"),
			[]any{
				alSym("fxxor"),
				alSym("ph0"),
				[]any{alSym("fxxor"), alSym("pm2"), []any{alSym("fxxor"), alSym("pl2"), alSym("ph2")}},
			},
		},
		[]any{
			alSym("p5"),
			[]any{
				alSym("fxxor"),
				alSym("ph1"),
				[]any{alSym("fxxor"), alSym("pm3"), []any{alSym("fxxor"), alSym("pl3"), alSym("ph3")}},
			},
		},
		[]any{alSym("d0"), []any{alSym("fxand"), []any{alSym("fxshl"), alSym("pl0"), 1}, 4294967295}},
		[]any{
			alSym("d1"),
			[]any{
				alSym("fxand"),
				[]any{
					alSym("fxor"),
					[]any{alSym("fxshl"), alSym("pl1"), 1},
					[]any{alSym("fxshr"), alSym("pl0"), 31},
				},
				4294967295,
			},
		},
		[]any{
			alSym("d2"),
			[]any{
				alSym("fxand"),
				[]any{
					alSym("fxor"),
					[]any{alSym("fxshl"), alSym("p2"), 1},
					[]any{alSym("fxshr"), alSym("pl1"), 31},
				},
				4294967295,
			},
		},
		[]any{
			alSym("d3"),
			[]any{
				alSym("fxand"),
				[]any{
					alSym("fxor"),
					[]any{alSym("fxshl"), alSym("p3"), 1},
					[]any{alSym("fxshr"), alSym("p2"), 31},
				},
				4294967295,
			},
		},
		[]any{
			alSym("e3"),
			[]any{
				alSym("fxand"),
				[]any{
					alSym("fxxor"),
					[]any{
						alSym("fxxor"),
						[]any{alSym("fxshl"), alSym("d0"), 31},
						[]any{alSym("fxshl"), alSym("d0"), 30},
					},
					[]any{alSym("fxshl"), alSym("d0"), 25},
				},
				4294967295,
			},
		},
		[]any{
			alSym("f0"),
			[]any{
				alSym("fxxor"),
				[]any{alSym("fxxor"), alSym("e3"), []any{alSym("fxshr"), alSym("e3"), 1}},
				[]any{
					alSym("fxxor"),
					[]any{alSym("fxshr"), alSym("e3"), 2},
					[]any{alSym("fxshr"), alSym("e3"), 7},
				},
			},
		},
		[]any{
			alSym("z0"),
			[]any{
				alSym("fxxor"),
				[]any{
					alSym("fxxor"),
					[]any{
						alSym("fxand"),
						[]any{
							alSym("fxor"),
							[]any{alSym("fxshl"), alSym("ph3"), 1},
							[]any{alSym("fxshr"), alSym("ph2"), 31},
						},
						4294967295,
					},
					alSym("f0"),
				},
				[]any{
					alSym("fxxor"),
					[]any{alSym("fxxor"), alSym("d3"), []any{alSym("fxshr"), alSym("d3"), 1}},
					[]any{
						alSym("fxxor"),
						[]any{alSym("fxshr"), alSym("d3"), 2},
						[]any{alSym("fxshr"), alSym("d3"), 7},
					},
				},
			},
		},
		[]any{
			alSym("z1"),
			[]any{
				alSym("fxxor"),
				[]any{
					alSym("fxand"),
					[]any{
						alSym("fxor"),
						[]any{alSym("fxshl"), alSym("ph2"), 1},
						[]any{alSym("fxshr"), alSym("p5"), 31},
					},
					4294967295,
				},
				shrMix(alSym("d3"), alSym("d2")),
			},
		},
		[]any{
			alSym("z2"),
			[]any{
				alSym("fxxor"),
				[]any{
					alSym("fxand"),
					[]any{
						alSym("fxor"),
						[]any{alSym("fxshl"), alSym("p5"), 1},
						[]any{alSym("fxshr"), alSym("p4"), 31},
					},
					4294967295,
				},
				shrMix(alSym("d2"), alSym("d1")),
			},
		},
		[]any{
			alSym("z3"),
			[]any{
				alSym("fxxor"),
				[]any{
					alSym("fxand"),
					[]any{
						alSym("fxor"),
						[]any{alSym("fxshl"), alSym("p4"), 1},
						[]any{alSym("fxshr"), alSym("p3"), 31},
					},
					4294967295,
				},
				shrMix(alSym("d1"), alSym("d0")),
			},
		},
	}
	return []any{alSym("let*"), append(reverse(afterMuls), reduceBnds), body}
}

// Absorb data[off..end), then each (bytes . end) segment, into the GHASH state y0..y3 with hash subkey
// h0..h3, using branch-free table-free Karatsuba carry-less multiplication unrolled at compile time.
// local
func ghashLoop(data string, off int64, end int64, segs []struct{ Head string; Tail int64 }, h0 int64, h1 int64, h2 int64, h3 int64, y0 int64, y1 int64, y2 int64, y3 int64) string {
	rem := alWrap((end - off))
	if (rem >= 16) {
		return ghashKaratsubaStep(
			data,
			off,
			y0,
			y1,
			y2,
			y3,
			h0,
			h1,
			h2,
			h3,
			ghashLoop(data, alWrap((off + 16)), end, segs, h0, h1, h2, h3, z0, z1, z2, z3),
		)
	} else if (rem > 0) {
		return ghashLoop(
			alCat(alSub(data, off, end), zeroBytes(alWrap((16 - rem)))),
			0,
			16,
			segs,
			h0,
			h1,
			h2,
			h3,
			y0,
			y1,
			y2,
			y3,
		)
	} else if (segs == nil) {
		return alCat(bytesU32(bswap32(y0)), bytesU32(bswap32(y1)), bytesU32(bswap32(y2)), bytesU32(bswap32(y3)))
	} else {
		seg := alHead(segs)
		return ghashLoop(alHead(seg), 0, alTail(seg), alTail(segs), h0, h1, h2, h3, y0, y1, y2, y3)
	}
}

// Encode a byte length as the 64-bit big-endian bit count used by the GHASH length block.
// local
func ghashBitLength(n int64) string {
	return alCat(bytesU32Be(alShr(n, 29)), bytesU32Be((alWrap(alShl(n, 3)) & 4294967295)))
}

// GHASH_H(A, C) over the AAD, the ciphertext prefix ct[0..ct-len) and their bit lengths.
// local
func ghash(h string, aad string, ct string, ctLen int64) string {
	return ghashLoop(
		aad,
		0,
		alLen(aad),
		[]any{alCons(ct, ctLen), alCons(alCat(ghashBitLength(alLen(aad)), ghashBitLength(ctLen)), 16)},
		bswap32(bytesU32At(h, 0)),
		bswap32(bytesU32At(h, 4)),
		bswap32(bytesU32At(h, 8)),
		bswap32(bytesU32At(h, 12)),
		0,
		0,
		0,
		0,
	)
}

// CTR keystream XOR over data[off..end) from counter block nonce||ctr (n0..n2 are the nonce words),
// incrementing only the low 32 bits (inc32). Only a final partial block slices its input.
// local
func aesGcmCtr(sbox string, ks AesKeys, n0 int64, n1 int64, n2 int64, data string, off int64, end int64, ctr int64, acc []string) string {
	rem := alWrap((end - off))
	if (rem <= 0) {
		return bytesConcat(reverse(acc))
	} else if (rem >= 16) {
		return aesGcmCtr(
			sbox,
			ks,
			n0,
			n1,
			n2,
			data,
			alWrap((off + 16)),
			end,
			(alWrap((ctr + 1)) & 4294967295),
			alCons(aesXorBlock(sbox, ks, n0, n1, n2, bswap32(ctr), data, off), acc),
		)
	} else {
		return bytesConcat(
			reverse(
				alCons(bytesXor(
					alSub(data, off, end),
					alSub(aesXorBlock(sbox, ks, n0, n1, n2, bswap32(ctr), zeroBytes(16), 0), 0, rem),
				), acc),
			),
		)
	}
}

// Tag for ciphertext ct[0..ct-len): GHASH xor E(K, J0) with J0 = nonce||1 for 96-bit nonces.
// local
func aesGcmTag(sbox string, ks AesKeys, nonce string, aad string, ct string, ctLen int64) string {
	return block16Xor(
		ghash(aes128Block(sbox, ks, zeroBytes(16)), aad, ct, ctLen),
		aes128Block(sbox, ks, alCat(alSub(nonce, 0, 12), bytesU32Be(1))),
	)
}

// Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks.
// local
func aesGcmInputsOk(key string, nonce string, n int64) bool {
	return ((alLen(key) == 16) && (alLen(nonce) == 12) && (n >= 0) && (n <= 68719476704))
}

// AES-128-GCM encrypt: returns ciphertext || 16-byte tag; errors on a bad key or nonce length.
func aes128GcmEncrypt(key string, nonce string, aad string, plaintext string) string {
	if (!(alTruthy(aesGcmInputsOk(key, nonce, alLen(plaintext))))) {
		panic("AES-128-GCM requires a 16-byte key and a 12-byte nonce")
	} else {
		sbox := aesSbox()
		ks := aes128KeySchedule(sbox, key)
		ct := aesGcmCtr(
			sbox,
			ks,
			bytesU32At(nonce, 0),
			bytesU32At(nonce, 4),
			bytesU32At(nonce, 8),
			plaintext,
			0,
			alLen(plaintext),
			2,
			nil,
		)
		return alCat(ct, aesGcmTag(sbox, ks, nonce, aad, ct, alLen(ct)))
	}
}

// AES-128-GCM decrypt: returns plaintext, or nil on malformed input or a tag mismatch (checked in
// constant time over the ciphertext prefix in place, before any plaintext is produced).
func aes128GcmDecrypt(key string, nonce string, aad string, ciphertextTag string) *string {
	total := alLen(ciphertextTag)
	if ((total < 16) || (!(alTruthy(aesGcmInputsOk(key, nonce, alWrap((total - 16))))))) {
		return nil
	} else {
		ctLen := alWrap((total - 16))
		sbox := aesSbox()
		ks := aes128KeySchedule(sbox, key)
		if alTruthy(bytesCtEq(
			alSub(ciphertextTag, ctLen, total),
			aesGcmTag(sbox, ks, nonce, aad, ciphertextTag, ctLen),
		)) {
			return aesGcmCtr(
				sbox,
				ks,
				bytesU32At(nonce, 0),
				bytesU32At(nonce, 4),
				bytesU32At(nonce, 8),
				ciphertextTag,
				0,
				ctLen,
				2,
				nil,
			)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305.
// local
func tlsAeadEncrypt(key string, nonce string, aad string, plaintext string) string {
	if (alLen(key) == 16) {
		return aes128GcmEncrypt(key, nonce, aad, plaintext)
	} else {
		return aeadEncrypt(key, nonce, aad, plaintext)
	}
}

// Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure.
// local
func tlsAeadDecrypt(key string, nonce string, aad string, ct string) *string {
	if (alLen(key) == 16) {
		return aes128GcmDecrypt(key, nonce, aad, ct)
	} else {
		return aeadDecrypt(key, nonce, aad, ct)
	}
}

// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
func hkdfExtract(salt string, ikm string) string {
	return hkdfExtractImpl(salt, ikm)
}

// Expand up to 255 SHA-256 blocks as required by RFC 5869.
func hkdfExpand(prk string, info string, length int64) string {
	return hkdfExpandImpl(prk, info, length)
}

// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
func hkdfExpandLabel(secret string, label string, context string, length int64) string {
	return hkdfExpandLabelImpl(secret, label, context, length)
}

// Derive-Secret for TLS 1.3 key schedule.
func deriveSecret(secret string, label string, messages string) string {
	return deriveSecretImpl(secret, label, messages)
}

// Compute the raw, 64-byte SHA-512 digest.
func sha512(msg string) string {
	return sha512Impl(msg)
}

// Compute v^((p-5)/8) using 251 squares and 11 general products.
// local
func edPow22523(v Field) Field {
	return fpMul(fpSquares(alHead(fpChain250(v)), 2), v)
}

// Ed25519 base point in extended coordinates (x, y, z, t).
// local
func edB() []Field {
	return []any{edBx(), edBy(), fpSmall(1), fpMul(edBx(), edBy())}
}

// Ed25519 extended point addition.
// local
func edPointAdd(p1 []Field, p2 []Field) []Field {
	x1 := nth(0, p1)
	y1 := nth(1, p1)
	z1 := nth(2, p1)
	t1 := nth(3, p1)
	x2 := nth(0, p2)
	y2 := nth(1, p2)
	z2 := nth(2, p2)
	t2 := nth(3, p2)
	a := fpMul(fpSub(y1, x1), fpSub(y2, x2))
	b := fpMul(fpAdd(y1, x1), fpAdd(y2, x2))
	c := fpMul(edD2(), fpMul(t1, t2))
	zz := fpMul(z1, z2)
	dd := fpAdd(zz, zz)
	e := fpSub(b, a)
	f := fpSub(dd, c)
	g := fpAdd(dd, c)
	hv := fpAdd(b, a)
	x3 := fpMul(e, f)
	y3 := fpMul(g, hv)
	t3 := fpMul(e, hv)
	z3 := fpMul(f, g)
	return []any{x3, y3, z3, t3}
}

// Double an extended Edwards point (a = -1) using four squares and four products.
// local
func edPointDouble(p []Field) []Field {
	x := nth(0, p)
	y := nth(1, p)
	z := nth(2, p)
	a := fpSquare(x)
	b := fpSquare(y)
	z2 := fpSquare(z)
	c := fpAdd(z2, z2)
	d := fpSub(fpSmall(0), a)
	e := fpSub(fpSub(fpSquare(fpAdd(x, y)), a), b)
	g := fpAdd(d, b)
	f := fpSub(g, c)
	h := fpSub(d, b)
	return []any{fpMul(e, f), fpMul(g, h), fpMul(f, g), fpMul(e, h)}
}

// Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry.
// local
func edTableFill(tbl []int64 /* len=640 */, p []Field, prev []Field, j int64) []int64 /* len=640 */ {
	if (j == 16) {
		return tbl
	} else {
		cur := func() any { if (j == 2) { return edPointDouble(p) }; return edPointAdd(prev, p) }()
		var tbl_2 []int64 /* len=640 */ = edTableStore(tbl, cur, alWrap((j * 40)), 0)
		return edTableFill(tbl_2, p, cur, alWrap((j + 1)))
	}
}

// Precompute [0]P..[15]P as one 640-limb table for the radix-16 fixed-window multiplication.
// local
func edTable(p []Field) []int64 /* len=640 */ {
	var tbl []int64 /* len=640 */ = edTableStore(i64VecMake(640, 0), edIdentity(), 0, 0)
	var tbl_2 []int64 /* len=640 */ = edTableStore(tbl, p, 40, 0)
	return edTableFill(tbl_2, p, p, 2)
}

// Four dedicated doublings and one complete addition per nibble, from the top nibble down, for every scalar.
// local
func edWindowLoop(scalar string, tbl []int64 /* len=640 */, secret bool, w int64, acc []Field) []Field {
	if (w < 0) {
		return acc
	} else {
		d := (alShr(alAt(scalar, alShr(w, 1)), alWrap(alShl((w & 1), 2))) & 15)
		acc_2 := edPointDouble(edPointDouble(edPointDouble(edPointDouble(acc))))
		return edWindowLoop(
			scalar,
			tbl,
			secret,
			alWrap((w - 1)),
			edPointAdd(acc_2, edTableEntry(tbl, d, secret)),
		)
	}
}

// Multiply by a 32-byte little-endian scalar; secret scalars run the same operations for every value.
// local
func edScalarmult(scalar string, tbl []int64 /* len=640 */, secret bool) []Field {
	return edWindowLoop(scalar, tbl, secret, 63, edIdentity())
}

// Add a comb entry (Niels y+x, y-x, 2dxy with z = 1) to an extended point in seven products. A negative digit
// swaps y+x with y-x and negates 2dxy under masks, so the sign never selects a branch.
// local
func edCombMadd(p []Field, entry struct{ Head []Field; Tail int64 }) []Field {
	n := alHead(entry)
	neg := alTail(entry)
	ypx := nth(0, n)
	ymx := nth(1, n)
	t2d := nth(2, n)
	qp := fpSelect(ypx, ymx, neg)
	qm := fpSelect(ymx, ypx, neg)
	qt := fpSelect(t2d, fpSub(fpSmall(0), t2d), neg)
	x1 := nth(0, p)
	y1 := nth(1, p)
	z1 := nth(2, p)
	a := fpMul(fpSub(y1, x1), qm)
	b := fpMul(fpAdd(y1, x1), qp)
	c := fpMul(nth(3, p), qt)
	dd := fpAdd(z1, z1)
	e := fpSub(b, a)
	f := fpSub(dd, c)
	g := fpAdd(dd, c)
	h := fpAdd(b, a)
	return []any{fpMul(e, f), fpMul(g, h), fpMul(f, g), fpMul(e, h)}
}

// Add the comb entries of digits i, i+2, .. 63 (row i/2 each) to acc.
// local
func edCombLoop(e []int64 /* len=64 */, i int64, acc []Field) []Field {
	if (i > 63) {
		return acc
	} else {
		return edCombLoop(e, alWrap((i + 2)), edCombMadd(acc, edCombEntry(alShr(i, 1), alVecRef(e, i))))
	}
}

// Fixed-base [s]B for a 32-byte scalar below 2^255 from the precomputed comb: the odd digits, four doublings,
// then the even digits (64 masked lookups and mixed additions, no secret-dependent branch or index).
// local
func edScalarmultBase(s string) []Field {
	e := edCombDigits(s)
	odd := edCombLoop(e, 1, edIdentity())
	return edCombLoop(e, 0, edPointDouble(edPointDouble(edPointDouble(edPointDouble(odd)))))
}

// The masked and direct table walks and the fixed-base comb must agree, including the all-ones digit and
// [L]B = identity.
// local
func edWindowSelfCheck() bool {
	tbl := edTable(edB())
	k := alCat(bytesU64(-1), bytesU64(81985529216486895), zeroBytes(15), bytesByte(15))
	k2 := alCat(bytesU64(-1), bytesU64(-1), bytesU64(-1), bytesU64(9223372036854775807))
	lb := decimalToLe32("7237005577332262213973186563042994240857116359379907606001950938285454250989")
	kb := edEncodePoint(edScalarmult(k, tbl, true))
	return (alEqual(kb, edEncodePoint(edScalarmult(k, tbl, nil))) &&
		alEqual(kb, edEncodePoint(edScalarmultBase(k))) &&
		alEqual(edEncodePoint(edScalarmult(k2, tbl, nil)), edEncodePoint(edScalarmultBase(k2))) &&
		alEqual(edEncodePoint(edScalarmult(lb, tbl, true)), edEncodePoint(edIdentity())) &&
		alEqual(edEncodePoint(edScalarmultBase(lb)), edEncodePoint(edIdentity())))
}

// ed-decode-point accepts only the canonical y < p: y = 3 decodes to a (mixed-order) curve point while its alias
// y = p + 3 is rejected. No signature can expose a decoder that reduces y mod p (every point with y < 19 is torsion
// or has no known discrete log), so this white-box check is what keeps the canonical-y rule mutation-tested.
// local
func edDecodeSelfCheck() bool {
	return ((!(edDecodePoint(alCat(bytesByte(3), zeroBytes(31))) == nil)) &&
		(edDecodePoint(decimalToLe32("57896044618658097711785492504343953926634992332820282019728792003956564819952")) == nil))
}

// Encode Ed25519 point to 32 bytes.
// local
func edEncodePoint(pt []Field) string {
	x := nth(0, pt)
	y := nth(1, pt)
	z := nth(2, pt)
	zi := fpInv(z)
	xn := fpToBytes(fpMul(x, zi))
	yn := fpMul(y, zi)
	enc := fpToBytes(yn)
	if ((alAt(xn, 0) & 1) == 1) {
		return alCat(alSub(enc, 0, 31), bytesByte((alAt(enc, 31) | 128)))
	} else {
		return enc
	}
}

// Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding.
// local
func edDecodePoint(s string) P {
	result := func() P {
		rawY := alCat(alSub(s, 0, 31), bytesByte((alAt(s, 31) & 127)))
		y := fpLoad(rawY)
		xSign := (alAt(s, 31) & 128)
		if (!(alEqual(rawY, fpToBytes(y)))) {
			return nil
		} else {
			y2 := fpMul(y, y)
			num := fpSub(y2, fpSmall(1))
			den := fpAdd(fpMul(edD(), y2), fpSmall(1))
			v2 := fpMul(den, den)
			v3 := fpMul(v2, den)
			v7 := fpMul(fpMul(v3, v3), den)
			x := fpMul(fpMul(num, v3), edPow22523(fpMul(num, v7)))
			check := fpMul(den, fpMul(x, x))
			x_2 := func() any {
				if alTruthy(fpEq(check, num)) {
					return x
				} else if alTruthy(fpEq(check, fpSub(fpSmall(0), num))) {
					return fpMul(x, edSqrtMinusOne())
				} else {
					return nil
				}
			}()
			if (x_2 == nil) {
				return nil
			} else if (alTruthy(fpEq(x_2, fpSmall(0))) && (!(xSign == 0))) {
				return nil
			} else {
				x_3 := func() any {
					if (((alAt(fpToBytes(x_2), 0) & 1) == 0) && (!(xSign == 0))) {
						return fpSub(fpSmall(0), x_2)
					} else if (((alAt(fpToBytes(x_2), 0) & 1) == 1) && (xSign == 0)) {
						return fpSub(fpSmall(0), x_2)
					} else {
						return x_2
					}
				}()
				return []any{x_3, y, fpSmall(1), fpMul(x_3, y)}
			}
		}
	}()
	alAssert(alTruthy([]any{field}), "ensures")
	return result
}

// Compute Ed25519 public key from seed with the constant-time base-point multiplication.
// local
func ed25519Pubkey(seed string) string {
	expanded := edExpandSecret(seed)
	a := alHead(expanded)
	return edEncodePoint(edScalarmultBase(a))
}

// Sign a message with Ed25519 (returns 64-byte signature) from a 32-byte seed.
func ed25519Sign(seed string, msg string) string {
	if (!(alLen(seed) == 32)) {
		panic("Ed25519 requires a 32-byte seed")
	} else {
		return edSignCore(seed, nil, msg)
	}
}

// Ed25519 signature with the public key derived from seed here (pub nil) or once per server configuration
// (pub given), which saves one of the two secret scalar multiplications per signature. Both use one base-point
// table and the masked fixed-window lookup, so no table read depends on a key bit.
// local
func edSignCore(seed string, pub *string, msg string) string {
	expanded := edExpandSecret(seed)
	a := alHead(expanded)
	prefix := alTail(expanded)
	pub_2 := func() any { if (pub == nil) { return edEncodePoint(edScalarmultBase(a)) }; return pub }()
	rHash := sha512(alCat(prefix, msg))
	rSc := edHashToScalar(rHash)
	rEnc := edEncodePoint(edScalarmultBase(rSc))
	kHash := sha512(alCat(rEnc, pub_2, msg))
	k := edHashToScalar(kHash)
	sv := decimalToLe32(alStr(alMod((alInt(le32Decimal(rSc)) + (alInt(le32Decimal(k)) * alInt(le32Decimal(a)))), alBigInt("7237005577332262213973186563042994240857116359379907606001950938285454250989"))))
	return alCat(rEnc, sv)
}

// Three dedicated doublings detect pure torsion without a 256-step multiplication or affine encoding.
// local
func edSmallOrder(p []Field) bool {
	q := edPointDouble(p)
	q_2 := edPointDouble(q)
	q_3 := edPointDouble(q_2)
	return (alTruthy(fpEq(nth(0, q_3), fpSmall(0))) && alTruthy(fpEq(nth(1, q_3), nth(2, q_3))))
}

// Compare two extended points projectively without computing two field inverses.
// local
func edPointEq(a []Field, b []Field) bool {
	az := nth(2, a)
	bz := nth(2, b)
	return (alTruthy(fpEq(fpMul(nth(0, a), bz), fpMul(nth(0, b), az))) &&
		alTruthy(fpEq(fpMul(nth(1, a), bz), fpMul(nth(1, b), az))))
}

// Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points.
func ed25519Verify(pub string, msg string, sig string) bool {
	if ((!(alLen(pub) == 32)) || (!(alLen(sig) == 64))) {
		return nil
	} else {
		sv := alSub(sig, 32, 64)
		if (alInt(le32Decimal(sv)) >= alBigInt("7237005577332262213973186563042994240857116359379907606001950938285454250989")) {
			return nil
		} else {
			rBytes := alSub(sig, 0, 32)
			r := edDecodePoint(rBytes)
			a := edDecodePoint(pub)
			if ((r == nil) || (a == nil) || alTruthy(edSmallOrder(r)) || alTruthy(edSmallOrder(a))) {
				return nil
			} else {
				k := edHashToScalar(sha512(alCat(rBytes, pub, msg)))
				sb := edScalarmultBase(sv)
				ka := edScalarmult(k, edTable(a), nil)
				return edPointEq(sb, edPointAdd(r, ka))
			}
		}
	}
}

// Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
func ecdsaP256Verify(publicKey string, msg string, signature string) bool {
	return ecdsaP256VerifyImpl(publicKey, msg, signature)
}

// Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
func ecdsaP256PublicKey(privateKey string) *string {
	return ecdsaP256PublicKeyImpl(privateKey)
}

// Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
// outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
func ecdsaP256Sign(privateKey string, msg string) *string {
	return ecdsaP256SignImpl(privateKey, msg)
}

// Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
// (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
func acrTlsParseEcKey(pem string) *struct{ Head AlSym; Tail string } {
	return pemParseEcKey(pem)
}

// Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
func rsaPssSha256Verify(modulus string, exponent int64, msg string, signature string) bool {
	return rsaPssSha256VerifyImpl(modulus, exponent, msg, signature)
}

// Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
func rsaPkcs1Sha256Verify(modulus string, exponent int64, msg string, signature string) bool {
	return rsaPkcs1Sha256VerifyImpl(modulus, exponent, msg, signature)
}

// Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
// !caps: !fs-ro
func acrTlsSelfSignedCert() struct{ Head string; Tail string } {
	seed := random32()
	pub := ed25519Pubkey(seed)
	version := derWrap(160, derWrap(2, bytesByte(2)))
	serial := derWrap(2, bytesByte(1))
	sigAlg := derSeq(ed25519Oid())
	cnOid := alCat(bytesByte(85), bytesByte(4), bytesByte(3))
	issuer := derSeq(derWrap(49, derSeq(alCat(derWrap(6, cnOid), derWrap(12, "alien")))))
	validity := derSeq(alCat(derWrap(23, "240101000000Z"), derWrap(23, "340101000000Z")))
	spki := derSeq(alCat(derSeq(ed25519Oid()), derBitstring(pub)))
	tbs := derSeq(alCat(version, serial, sigAlg, issuer, validity, issuer, spki))
	sig := ed25519Sign(seed, tbs)
	cert := derSeq(alCat(tbs, sigAlg, derBitstring(sig)))
	return alCons(cert, seed)
}

// Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite, the ALPN protocol
// ("" for none), the authenticated peer leaf DER ("" when none), and ciphertext read ahead past the last record
// (unread bytes of rbuf from offset roff).
type TLSConnMeta struct {
	UpdateOwed bool
	Cipher int64
	Alpn string
	PeerCert string
	Rbuf string
	Roff int64
}

func makeTlsconnmeta(updateOwed bool, cipher int64, alpn string, peerCert string, rbuf string, roff int64) TLSConnMeta {
	return TLSConnMeta{UpdateOwed: updateOwed, Cipher: cipher, Alpn: alpn, PeerCert: peerCert, Rbuf: rbuf, Roff: roff}
}

// Opaque application traffic state; use only the latest returned state for each socket. It keeps
// both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
// interface: lib/acr_http.aln, lib/acr_grpc*.aln and tests match all 11 positions to read fd.
// The handshake reads exact records, so a fresh connection holds no read-ahead; acr-tls-read keeps what it reads
// ahead in the metadata. lib/acr_grpc_tls.aln splits a connection without its metadata, which lib/acr_grpc.aln does
// right after the handshake; a split after acr-tls-read would drop read-ahead and fail closed on the next record.
type TLSConnection struct {
	Fd int64
	Client bool
	CKey string
	CIv string
	SKey string
	SIv string
	CSeq Word64
	SSeq Word64
	CSecret string
	SSecret string
	Meta TLSConnMeta
}

func makeTlsconnection(fd int64, client bool, cKey string, cIv string, sKey string, sIv string, cSeq Word64, sSeq Word64, cSecret string, sSecret string, meta TLSConnMeta) TLSConnection {
	return TLSConnection{Fd: fd, Client: client, CKey: cKey, CIv: cIv, SKey: sKey, SIv: sIv, CSeq: cSeq, SSeq: sSeq, CSecret: cSecret, SSecret: sSecret, Meta: meta}
}

// Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
// server preference order, client trust anchors (non-empty requests a client certificate), whether a
// client certificate is mandatory, and an optional single permitted suite (0 accepts the client's order).
type TLSServerCfg struct {
	Chain []string
	Key string
	KeyKind AlSym
	Alpn []string
	ClientRoots []X509certificate
	RequireClient bool
	CipherPref int64
}

func makeTlsservercfg(chain []string, key string, keyKind AlSym, alpn []string, clientRoots []X509certificate, requireClient bool, cipherPref int64) TLSServerCfg {
	return TLSServerCfg{Chain: chain, Key: key, KeyKind: keyKind, Alpn: alpn, ClientRoots: clientRoots, RequireClient: requireClient, CipherPref: cipherPref}
}

// Encrypt a bounded TLSInnerPlaintext and authenticate the exact outer header.
// local
// !caps: !io
func tlsWriteEnc(fd int64, key string, iv string, seq Word64, ct int64, body string) *int64 {
	if ((!alTruthy(tlsSeqOk(seq))) || (alLen(body) > 16384)) {
		return nil
	} else {
		inner := alCat(body, bytesByte(ct))
		aad := tlsHeader(23, alWrap((alLen(inner) + 16)))
		encrypted := tlsAeadEncrypt(key, tlsNonce(iv, seq), aad, inner)
		return acrTcpWrite(fd, alCat(aad, encrypted), 10000)
	}
}

// Authenticate and decode one encrypted record, including its exact wire header.
// Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
// tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
// local
func tlsDecryptRecord(rec Tlsrecord, key string, iv string, seq Word64) *struct{ Head int64; Tail string } {
	if ((!(alAt(rec, 0) == 23)) || (!alTruthy(tlsSeqOk(seq)))) {
		return nil
	} else {
		inner := tlsAeadDecrypt(key, tlsNonce(iv, seq), alAt(rec, 1), alAt(rec, 2))
		if ((inner == nil) || (alLen(inner) > 16624)) {
			return nil
		} else {
			return tlsStripInner(inner, alWrap((alLen(inner) - 1)))
		}
	}
}

// Read one handshake fragment under the current traffic keys (empty key means plaintext).
// When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
// local
// !caps: !io
func tlsReadHsFragment(fd int64, deadline int64, key string, iv string, seq Word64, allowCcs bool) P {
	result := func() P {
		rec := tlsReadRecord(fd, deadline)
		if (rec == nil) {
			return nil
		} else if (alTruthy(allowCcs) && alTruthy(tlsDummyCcs(rec))) {
			return tlsReadHsFragment(fd, deadline, key, iv, seq, nil)
		} else if alEqual(key, "") {
			if (alAt(rec, 0) == 22) {
				return alCons(seq, alAt(rec, 2))
			} else {
				panic("non-exhaustive")
			}
		} else {
			dec := tlsDecryptRecord(rec, key, iv, seq)
			if ((!(dec == nil)) && (alHead(dec) == 22)) {
				return alCons(tlsSeqNext(seq), alTail(dec))
			} else {
				panic("non-exhaustive")
			}
		}
	}()
	alAssert(alTruthy(pair(word64, str)), "ensures")
	return result
}

// Gather a known-length handshake body, copying all fragments only once at completion.
// Disallows interleaved CCS records mid-message.
// local
// !caps: !io
func tlsGatherHs(fd int64, deadline int64, key string, iv string, seq Word64, want int64, acc []string) *Tlshandshake {
	part := tlsReadHsFragment(fd, deadline, key, iv, seq, nil)
	if (part == nil) {
		return nil
	} else {
		seq_2 := alHead(part)
		body := alTail(part)
		n := alLen(body)
		if (n < want) {
			return tlsGatherHs(fd, deadline, key, iv, seq_2, alWrap((want - n)), alCons(body, acc))
		} else {
			return []any{bytesConcat(reverse(alCons(alSub(body, 0, want), acc))), alSub(body, want, n), seq_2}
		}
	}
}

// Reassemble one expected message across record boundaries before deadline, with a 256 KiB message cap.
// Only allows a single dummy CCS before the first byte of the expected message.
// local
// !caps: !io
func tlsReadHs(fd int64, deadline int64, key string, iv string, seq Word64, buf string, expectedType int64, allowCcs bool) *Tlshandshake {
	n := alLen(buf)
	if ((n > 0) && (!(alTruthy(tlsHsTypeOk(alAt(buf, 0), expectedType))))) {
		return nil
	} else if (n < 4) {
		part := tlsReadHsFragment(fd, deadline, key, iv, seq, alAnd(allowCcs, func() any { return (n == 0) }))
		if (part == nil) {
			return nil
		} else {
			return tlsReadHs(fd, deadline, key, iv, alHead(part), alCat(buf, alTail(part)), expectedType, nil)
		}
	} else {
		end := alWrap((4 + u24BeAt(buf, 1)))
		if (end > 262144) {
			return nil
		} else if (n >= end) {
			return []any{alSub(buf, 0, end), alSub(buf, end, n), seq}
		} else {
			return tlsGatherHs(fd, deadline, key, iv, seq, alWrap((end - n)), []any{buf})
		}
	}
}

// Send a handshake message in one or more encrypted TLS records, returning the next sequence.
// local
// !caps: !io
func tlsWriteHs(fd int64, key string, iv string, seq Word64, msg string, off int64) *Word64 {
	if (off == alLen(msg)) {
		return seq
	} else {
		end := tlsChunkEnd(msg, off)
		if (tlsWriteEnc(fd, key, iv, seq, 22, alSub(msg, off, end)) == nil) {
			return nil
		} else {
			return tlsWriteHs(fd, key, iv, tlsSeqNext(seq), msg, end)
		}
	}
}

// Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes.
// local
func tlsSharedSecret(priv string, peer string) *string {
	shared := x25519Scalarmult(priv, peer)
	if alTruthy(bytesCtEq(shared, zeroKey())) {
		return nil
	} else {
		return shared
	}
}

// Check profile invariants without sockets, random inputs, or unreproducible sequence counts.
// Also covers the HelloRetryRequest random, maximal padded records, the masked Ed25519 window,
// post-handshake reassembly, the HTTP reader and validators, CertificateEntry extensions, strict
// X.509 extension DER, identity matching and the certificate validity window.
func acrTlsSelfCheck() bool {
	last := makeWord64(4294967295, 4294967294)
	spent := tlsSeqNext(last)
	carry := tlsSeqNext(makeWord64(0, 4294967295))
	pad := alCat(bytesByte(0), "abc", bytesByte(23), zeroBytes(5))
	inner := tlsStripInner(pad, alWrap((alLen(pad) - 1)))
	full := tlsStripInner(alCat(zeroBytes(16384), bytesByte(23), zeroBytes(239)), 16623)
	priv := alCat("abcd", zeroBytes(28))
	return (alTruthy(tlsRecordHeaderOk(tlsHeader(22, 16384))) &&
		(!(alTruthy(tlsRecordHeaderOk(tlsHeader(22, 16385))))) &&
		alTruthy(tlsRecordHeaderOk(tlsHeader(23, 16640))) &&
		(!(alTruthy(tlsRecordHeaderOk(tlsHeader(23, 16641))))) &&
		(!(alTruthy(tlsRecordHeaderOk(tlsHeader(23, 16))))) &&
		alTruthy(tlsSeqOk(last)) &&
		(!alTruthy(tlsSeqOk(spent))) &&
		alEqual(word64Be(carry), alCat(bytesU32Be(1), bytesU32Be(0))) &&
		(!(inner == nil)) &&
		(alHead(inner) == 23) &&
		alEqual(alTail(inner), alCat(bytesByte(0), "abc")) &&
		(tlsStripInner(zeroBytes(16), 15) == nil) &&
		(tlsStripInner(bytesByte(20), 0) == nil) &&
		(!(full == nil)) &&
		(alHead(full) == 23) &&
		(alLen(alTail(full)) == 16384) &&
		(tlsStripInner(alCat(zeroBytes(16385), bytesByte(23)), 16385) == nil) &&
		(tlsSharedSecret(priv, zeroKey()) == nil) &&
		(tlsSharedSecret(priv, alCat(bytesByte(1), zeroBytes(31))) == nil) &&
		alEqual(tlsHrrRandom(), sha256("HelloRetryRequest")) &&
		alTruthy(edWindowSelfCheck()) &&
		alTruthy(edDecodeSelfCheck()) &&
		alTruthy(tlsPostHsSelfCheck()) &&
		alTruthy(httpsSelfCheck()) &&
		alTruthy(tlsCertMsgSelfCheck()) &&
		alTruthy(tlsAesAlpnSelfCheck()) &&
		alTruthy(x509SelfCheck()))
}

// NIST GCM test cases 1 and 2 (all-zero key and IV), tag tamper rejection, and ALPN option and wire rules.
// local
func tlsAesAlpnSelfCheck() bool {
	k := zeroBytes(16)
	iv := zeroBytes(12)
	tc1 := aes128GcmEncrypt(k, iv, "", "")
	tc2 := aes128GcmEncrypt(k, iv, "", zeroBytes(16))
	bad := alCat(alSub(tc2, 0, 31), bytesByte((alAt(tc2, 31) ^ 1)))
	wire := tlsAlpnWire([]any{"h2", "http/1.1"}, nil)
	return (alEqual(tc1, beWords(1491270862, 4202573921, 914300247, 2766619994)) &&
		alEqual(tc2, alCat(beWords(59300558, 1622582162, 4079534777, 1907555960), beWords(2876131284, 753669053, 4114245554, 307740127))) &&
		alEqual(aes128GcmDecrypt(k, iv, "", tc2), zeroBytes(16)) &&
		(aes128GcmDecrypt(k, iv, "", bad) == nil) &&
		(aes128GcmDecrypt(k, iv, "x", tc2) == nil) &&
		alTruthy(tlsAlpnCsvOk("", 0)) &&
		alTruthy(tlsAlpnCsvOk("h2,http/1.1", 0)) &&
		(!(alTruthy(tlsAlpnCsvOk(",h2", 0)))) &&
		(!(alTruthy(tlsAlpnCsvOk("h2,", 0)))) &&
		(!(alTruthy(tlsAlpnCsvOk("a,,b", 0)))) &&
		alEqual(tlsAlpnCsv("h2,http/1.1", 0, nil), []any{"h2", "http/1.1"}) &&
		alEqual(tlsAlpnParse(alCat(bytesU16Be(alLen(wire)), wire)), []any{"h2", "http/1.1"}) &&
		(tlsAlpnParse(alCat(bytesU16Be(3), bytesByte(0), "h2")) == nil) &&
		(tlsAlpnParse(alCat(bytesU16Be(3), bytesByte(3), "h2")) == nil) &&
		(tlsAlpnParse(bytesU16Be(0)) == nil) &&
		alEqual(tlsAlpnSelect([]any{"h2", "http/1.1"}, []any{"http/1.1", "h2"}), "h2") &&
		alEqual(tlsAlpnSelect([]any{"h2"}, []any{"http/1.1"}), "") &&
		alTruthy(tlsNegotiationSelfCheck()))
}

// Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519 or
// ECDSA-P256-SHA256; nil when the signing key is unusable.
// local
func tlsBuildCv(key string, kind AlSym, th string, client bool) *string {
	ctx := tlsCvContext(th, client)
	sig := func() any {
		if alEq(kind, alSym("p256")) {
			return ecdsaP256Sign(key, ctx)
		} else if (alLen(key) == 32) {
			return ed25519Sign(key, ctx)
		} else if (alLen(key) == 64) {
			return edSignCore(alSub(key, 0, 32), alSub(key, 32, 64), ctx)
		} else {
			return nil
		}
	}()
	if (sig == nil) {
		return nil
	} else {
		body := alCat(bytesU16Be(tlsKeyScheme(kind)), bytesU16Be(alLen(sig)), sig)
		return alCat(bytesByte(15), bytesU24Be(alLen(body)), body)
	}
}

// Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
// Fails closed before connecting when require-ca is true and sni or the CA trust store is invalid/empty.
// timeout-ms bounds the TCP connect and the whole handshake together, not each record read.
// local
// !caps: (!io !fs-ro)
func tlsConnectImpl(host string, port int64, cfg Tlsclientcfg, timeoutMs int64) *TLSConnection {
	if (alTruthy(tlsclientcfgRequireCa(cfg)) &&
		((!alTruthy(httpsWireAtomP(tlsclientcfgSni(cfg)))) ||
			alEqual(tlsclientcfgCaPem(cfg), "") ||
			(x509ParseRoots(acrTlsParsePem(tlsclientcfgCaPem(cfg)), nil) == nil))) {
		return nil
	} else {
		deadline := tlsDeadline(timeoutMs)
		fd := acrTcpConnect(host, port, timeoutMs)
		if (fd == nil) {
			return nil
		} else {
			rnd := random32Pair()
			priv := alHead(rnd)
			pub := x25519Base(priv)
			ch := tlsBuildClientHello(
				alTail(rnd),
				pub,
				tlsclientcfgSni(cfg),
				tlsclientcfgCiphers(cfg),
				tlsclientcfgAlpn(cfg),
			)
			wr := tlsWriteRecord(fd, 22, ch)
			rec := func() any { if (wr == nil) { return nil }; return tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 2, nil) }()
			if ((rec == nil) || (!(alEqual(alAt(rec, 1), "")))) {
				return tlsAbort(fd)
			} else {
				sh := alAt(rec, 0)
				parsed := tlsParseServerHello(sh, tlsclientcfgCiphers(cfg))
				if (parsed == nil) {
					return tlsAbort(fd)
				} else {
					shared := tlsSharedSecret(priv, alTail(parsed))
					cipher := alHead(parsed)
					if (shared == nil) {
						return tlsAbort(fd)
					} else {
						tr := alCat(ch, sh)
						hk := tls13DeriveHsSecrets(shared, sha256(tr), tlsCipherKeyLen(cipher))
						return tlsClientProcessHs(fd, hk, tr, cfg, deadline, cipher)
					}
				}
			}
		}
	}
}

// Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
// Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
// !caps: (!io !fs-ro)
func acrTlsConnectPinned(host string, port int64, expectedPub string, timeoutMs int64) *TLSConnection {
	if (!(alLen(expectedPub) == 32)) {
		return nil
	} else {
		return tlsConnectImpl(host, port, tlsClientCfg(host, expectedPub, "", nil), timeoutMs)
	}
}

// Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
// Use acr-tls-connect-pinned when authenticating a specific server identity.
// !caps: (!io !fs-ro)
func acrTlsConnect(host string, port int64, timeoutMs int64) *TLSConnection {
	return tlsConnectImpl(host, port, tlsClientCfg(host, "", "", nil), timeoutMs)
}

// Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
// Always fails closed when the CA bundle is empty or contains no usable trust anchors.
// !caps: (!io !fs-ro)
func acrTlsConnectCa(host string, port int64, sni string, caPemOrPath string) *TLSConnection {
	if (!alTruthy(httpsWireAtomP(sni))) {
		return nil
	} else {
		pem := x509LoadCaArgument(caPemOrPath)
		return tlsConnectImpl(host, port, tlsClientCfg(sni, "", pem, true), 15000)
	}
}

// Connect with an options map (all values strings): 'ca-pem (PEM or path; when set the server chain and
// sni are verified, failing closed), 'pin (32-byte Ed25519 key), 'alpn ("h2,http/1.1"), 'cipher-pref
// ("aes128gcm" or "chacha20"), 'timeout-ms, and the client identity options of tls-client-identity.
// Invalid options return nil before connecting.
// !caps: (!io !fs-ro)
func acrTlsConnectOpts(host string, port int64, sni string, opts map[AlSym]string) *TLSConnection {
	caArg := alMapGetOr(opts, alSym("ca-pem"), "")
	pin := alMapGetOr(opts, alSym("pin"), "")
	alpnS := alMapGetOr(opts, alSym("alpn"), "")
	suites := tlsClientSuites(alMapGetOr(opts, alSym("cipher-pref"), ""))
	timeout := tlsOptMs(opts, alSym("timeout-ms"), 15000)
	ident := tlsClientIdentity(opts)
	if ((suites == nil) ||
		(ident == nil) ||
		(timeout < 0) ||
		(!(alTruthy(tlsAlpnCsvOk(alpnS, 0)))) ||
		(!(alEqual(pin, "") || (alLen(pin) == 32))) ||
		((!(alEqual(caArg, ""))) && (!alTruthy(httpsWireAtomP(sni))))) {
		return nil
	} else {
		pem := func() any { if alEqual(caArg, "") { return "" }; return x509LoadCaArgument(caArg) }()
		hasId := (!(alEq(alHead(alHead(ident)), alSym("none"))))
		cfg := makeTlsclientcfg(
			sni,
			pin,
			pem,
			(!(alEqual(caArg, ""))),
			suites,
			tlsAlpnCsv(alpnS, 0, nil),
			func() any { if alTruthy(hasId) { return alTail(ident) }; return nil }(),
			func() any { if alTruthy(hasId) { return alTail(alHead(ident)) }; return "" }(),
			func() any { if alTruthy(hasId) { return alHead(alHead(ident)) }; return alSym("none") }(),
		)
		return tlsConnectImpl(host, port, cfg, timeout)
	}
}

// Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
func acrTlsCertPubkey(certDer string) *string {
	return x509CertPubkey(certDer)
}

// Verify one certificate signature with the issuer public key.
// local
func x509VerifySignature(cert X509certificate, issuer X509certificate) bool {
	key := x509certificatePublicKey(issuer)
	kind := x509certificateSigAlg(cert)
	msg := x509certificateTbs(cert)
	sig := x509certificateSignature(cert)
	if (alEq(kind, alSym("ed25519")) && alEq(x509publickeyKind(key), alSym("ed25519"))) {
		return ed25519Verify(x509publickeyKey(key), msg, sig)
	} else if (alEq(kind, alSym("ecdsa-sha256")) && alEq(x509publickeyKind(key), alSym("p256"))) {
		return ecdsaP256Verify(x509publickeyKey(key), msg, sig)
	} else if (alEq(kind, alSym("rsa-sha256")) && alEq(x509publickeyKind(key), alSym("rsa"))) {
		return rsaPkcs1Sha256Verify(x509publickeyKey(key), x509publickeyExponent(key), msg, sig)
	} else if (alEq(kind, alSym("rsa-pss-sha256")) && alEq(x509publickeyKind(key), alSym("rsa"))) {
		return rsaPssSha256Verify(x509publickeyKey(key), x509publickeyExponent(key), msg, sig)
	} else {
		return nil
	}
}

// Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
// enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
// local
func x509TryRoots(cert X509certificate, roots []X509certificate, now int64, caBelow int64, clientAuth bool, budget int64) X509pathres {
	if (roots == nil) {
		return makeX509pathres(nil, budget)
	} else if (budget <= 0) {
		return makeX509pathres(nil, 0)
	} else if ((!(alTruthy(x509EkuPermits(alHead(roots), clientAuth)))) ||
		(!(alTruthy(x509IssuerEligible(cert, alHead(roots), now, caBelow))))) {
		return x509TryRoots(cert, alTail(roots), now, caBelow, clientAuth, budget)
	} else if alTruthy(x509VerifySignature(cert, alHead(roots))) {
		return makeX509pathres(true, alWrap((budget - 1)))
	} else {
		return x509TryRoots(cert, alTail(roots), now, caBelow, clientAuth, alWrap((budget - 1)))
	}
}

// Try every matching intermediate candidate in cands and continue path building toward roots; each
// intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
// from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
// is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
// rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
// or renewed intermediate sharing a subject and key with a rejected one is still tried.
// local
func x509TryIntermediates(cert X509certificate, cands []X509certificate, allInter []X509certificate, roots []X509certificate, now int64, caBelow int64, depth int64, clientAuth bool, budget int64) X509pathres {
	if (cands == nil) {
		return makeX509pathres(nil, budget)
	} else if (budget <= 0) {
		return makeX509pathres(nil, 0)
	} else {
		cand := alHead(cands)
		if ((!(alTruthy(x509EkuPermits(cand, clientAuth)))) ||
			(!(alTruthy(x509IssuerEligible(cert, cand, now, caBelow))))) {
			return x509TryIntermediates(
				cert,
				alTail(cands),
				allInter,
				roots,
				now,
				caBelow,
				depth,
				clientAuth,
				budget,
			)
		} else if (!(alTruthy(x509VerifySignature(cert, cand)))) {
			return x509TryIntermediates(
				cert,
				alTail(cands),
				allInter,
				roots,
				now,
				caBelow,
				depth,
				clientAuth,
				alWrap((budget - 1)),
			)
		} else {
			deeper := x509ValidatePathLoop(
				cand,
				x509Without(allInter, cand, nil),
				roots,
				now,
				alWrap((caBelow + 1)),
				alWrap((depth + 1)),
				clientAuth,
				alWrap((budget - 1)),
			)
			if alTruthy(x509pathresOk(deeper)) {
				return deeper
			} else {
				return x509TryIntermediates(
					cert,
					alTail(cands),
					allInter,
					roots,
					now,
					caBelow,
					depth,
					clientAuth,
					x509pathresBudget(deeper),
				)
			}
		}
	}
}

// Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen
// constraints, bounded by the depth limit and the shared signature-verification budget.
// local
func x509ValidatePathLoop(cert X509certificate, intermediates []X509certificate, roots []X509certificate, now int64, caBelow int64, depth int64, clientAuth bool, budget int64) X509pathres {
	if ((depth > 16) || (budget <= 0)) {
		return makeX509pathres(nil, func() any { if (budget <= 0) { return 0 }; return budget }())
	} else {
		r := x509TryRoots(cert, roots, now, caBelow, clientAuth, budget)
		if alTruthy(x509pathresOk(r)) {
			return r
		} else {
			return x509TryIntermediates(
				cert,
				intermediates,
				intermediates,
				roots,
				now,
				caBelow,
				depth,
				clientAuth,
				x509pathresBudget(r),
			)
		}
	}
}

// Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
// spending at most x509-max-sig-checks signature verifications on the whole search.
// local
func x509ValidateChain(chain []X509certificate, roots []X509certificate, hostname string, now int64) bool {
	return ((!(chain == nil)) &&
		(!(roots == nil)) &&
		(now >= 0) &&
		(alLen(chain) <= tlsMaxPeerChain()) &&
		alTruthy(func() any {
			leaf := alHead(chain)
			return alAnd(
				x509TimeValid(leaf, now),
				func() any {
					return alAnd(
						x509LeafUsageOk(leaf, nil),
						func() any {
							return alAnd(
								x509EndpointMatch(
									hostname,
									x509certificateSanDnsNames(leaf),
									x509certificateSanIpNames(leaf),
									x509certificateCommonName(leaf),
									x509certificateSanPresent(leaf),
								),
								func() any {
									return x509pathresOk(x509ValidatePathLoop(leaf, alTail(chain), roots, now, 0, 0, nil, x509MaxSigChecks()))
								},
							)
						},
					)
				},
			)
		}()))
}

// Validate an mTLS client chain (no endpoint name): leaf validity, digitalSignature and clientAuth usage,
// and a path to one client trust anchor whose intermediates also permit clientAuth.
// local
func x509ValidateClientChain(chain []X509certificate, roots []X509certificate, now int64) bool {
	return ((!(chain == nil)) &&
		(!(roots == nil)) &&
		(now >= 0) &&
		(alLen(chain) <= tlsMaxPeerChain()) &&
		alTruthy(func() any {
			leaf := alHead(chain)
			return alAnd(
				x509TimeValid(leaf, now),
				func() any {
					return alAnd(
						x509LeafUsageOk(leaf, true),
						func() any {
							return x509pathresOk(x509ValidatePathLoop(leaf, alTail(chain), roots, now, 0, 0, true, x509MaxSigChecks()))
						},
					)
				},
			)
		}()))
}

// Parse and verify a supported TLS 1.3 CertificateVerify signature over the transcript, using the client
// context when client is true (mTLS) and the server context otherwise.
// local
func tlsVerifyCv(msg string, certPub X509publickey, transcript string, client bool) bool {
	if (alLen(msg) < 8) {
		return nil
	} else {
		scheme := u16BeAt(msg, 4)
		sigLen := u16BeAt(msg, 6)
		if (!(alLen(msg) == alWrap((8 + sigLen)))) {
			return nil
		} else {
			sig := alSub(msg, 8, alWrap((8 + sigLen)))
			ctx := tlsCvContext(sha256(transcript), client)
			if ((scheme == 2055) && alEq(x509publickeyKind(certPub), alSym("ed25519")) && (sigLen == 64)) {
				return ed25519Verify(x509publickeyKey(certPub), ctx, sig)
			} else if ((scheme == 1027) && alEq(x509publickeyKind(certPub), alSym("p256"))) {
				return ecdsaP256Verify(x509publickeyKey(certPub), ctx, sig)
			} else if ((scheme == 2052) && alEq(x509publickeyKind(certPub), alSym("rsa"))) {
				return rsaPssSha256Verify(x509publickeyKey(certPub), x509publickeyExponent(certPub), ctx, sig)
			} else {
				return nil
			}
		}
	}
}

// Read EncryptedExtensions, an optional CertificateRequest, Certificate, CertificateVerify and Finished
// in exactly that order (1311 admits CertificateRequest or Certificate right after EncryptedExtensions).
// Each complete message is hashed once, regardless of where records split or coalesce it.
// Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
// alpn is the accepted ALPN protocol, creq the requested signature_algorithms ("" without a request)
// and peer the server leaf DER.
// local
// !caps: (!io !fs-ro)
func tlsClientFlight(fd int64, hk map[AlSym]string, tr string, cfg Tlsclientcfg, deadline int64, expected int64, seq Word64, buf string, pub X509publickey, cipher int64, alpn string, creq string, peer string) *TLSConnection {
	allowCcs := ((expected == 8) && (word64Hi(seq) == 0) && (word64Lo(seq) == 0) && alEqual(buf, ""))
	part := tlsReadHs(
		fd,
		deadline,
		alGet(hk, alSym("s-key")),
		alGet(hk, alSym("s-iv")),
		seq,
		buf,
		expected,
		allowCcs,
	)
	if (part == nil) {
		return tlsAbort(fd)
	} else {
		msg := alAt(part, 0)
		rest := alAt(part, 1)
		next := alAt(part, 2)
		if (expected == 8) {
			ext := tlsExtAt(msg, 4)
			sel := func() any { if (ext == nil) { return nil }; return tlsEeAlpn(ext, tlsclientcfgAlpn(cfg)) }()
			if (sel == nil) {
				return tlsAbort(fd)
			} else {
				return tlsClientFlight(
					fd,
					hk,
					alCat(tr, msg),
					cfg,
					deadline,
					1311,
					next,
					rest,
					pub,
					cipher,
					sel,
					creq,
					peer,
				)
			}
		} else if (alAt(msg, 0) == 13) {
			algs := tlsParseCertRequest(msg)
			if (algs == nil) {
				return tlsAbort(fd)
			} else {
				return tlsClientFlight(
					fd,
					hk,
					alCat(tr, msg),
					cfg,
					deadline,
					11,
					next,
					rest,
					pub,
					cipher,
					alpn,
					algs,
					peer,
				)
			}
		} else if (alAt(msg, 0) == 11) {
			requireCa := tlsclientcfgRequireCa(cfg)
			pin := tlsclientcfgPin(cfg)
			ders0 := tlsExtractCertChain(msg)
			ders := func() any { if ((ders0 == nil) || (alLen(ders0) > tlsMaxPeerChain())) { return nil }; return ders0 }()
			edKey := func() any { if (ders == nil) { return nil }; return tlsExtractCertEd25519Pub(alHead(ders)) }()
			fastKey := func() any { if (edKey == nil) { return nil }; return makeX509publickey(alSym("ed25519"), edKey, 0) }()
			chain := func() any { if (alTruthy(requireCa) || (fastKey == nil)) { return func() any { if (ders == nil) { return nil }; return x509ParseList(ders, nil) }() }; return nil }()
			leaf := func() any { if (chain == nil) { return nil }; return alHead(chain) }()
			key := func() any { if (fastKey == nil) { return func() any { if (leaf == nil) { return nil }; return x509certificatePublicKey(leaf) }() }; return fastKey }()
			roots := func() any { if (!alTruthy(requireCa)) { return nil }; return x509ParseRoots(acrTlsParsePem(tlsclientcfgCaPem(cfg)), nil) }()
			trusted := func() any {
				if (!alTruthy(requireCa)) {
					return true
				} else {
					return alAnd(
						(!(roots == nil)),
						func() any {
							return x509ValidateChain(chain, roots, tlsclientcfgSni(cfg), x509NowSeconds())
						},
					)
				}
			}()
			pinned := alOr(
				alEqual(pin, ""),
				func() any {
					return alAnd(
						(!(key == nil)),
						func() any {
							return alAnd(
								alEq(x509publickeyKind(key), alSym("ed25519")),
								func() any {
									return bytesCtEq(x509publickeyKey(key), pin)
								},
							)
						},
					)
				},
			)
			if ((key == nil) || (!alTruthy(trusted)) || (!alTruthy(pinned))) {
				return tlsAbort(fd)
			} else {
				return tlsClientFlight(
					fd,
					hk,
					alCat(tr, msg),
					cfg,
					deadline,
					15,
					next,
					rest,
					key,
					cipher,
					alpn,
					creq,
					alHead(ders),
				)
			}
		} else if (expected == 15) {
			if alTruthy(tlsVerifyCv(msg, pub, tr, nil)) {
				return tlsClientFlight(
					fd,
					hk,
					alCat(tr, msg),
					cfg,
					deadline,
					20,
					next,
					rest,
					pub,
					cipher,
					alpn,
					creq,
					peer,
				)
			} else {
				return tlsAbort(fd)
			}
		} else if (expected == 20) {
			if (alEqual(rest, "") && alTruthy(tlsFinishedOk(msg, alGet(hk, alSym("s-hs")), sha256(tr)))) {
				return tlsClientSendFinished(fd, hk, cfg, alCat(tr, msg), cipher, alpn, creq, peer)
			} else {
				return tlsAbort(fd)
			}
		} else {
			return tlsAbort(fd)
		}
	}
}

// Start the authenticated server flight with EncryptedExtensions, before accepting any certificate.
// local
// !caps: (!io !fs-ro)
func tlsClientProcessHs(fd int64, hk map[AlSym]string, tr string, cfg Tlsclientcfg, deadline int64, cipher int64) *TLSConnection {
	return tlsClientFlight(
		fd,
		hk,
		tr,
		cfg,
		deadline,
		8,
		tlsSeqZero(),
		"",
		makeX509publickey(alSym("none"), "", 0),
		cipher,
		"",
		"",
		"",
	)
}

// Install application traffic keys and secrets only after the expected Finished is verified.
// local
func tlsAppConnection(fd int64, ak map[AlSym]string, client bool, cipher int64, alpn string, peer string) TLSConnection {
	return makeTlsconnection(
		fd,
		client,
		alGet(ak, alSym("c-key")),
		alGet(ak, alSym("c-iv")),
		alGet(ak, alSym("s-key")),
		alGet(ak, alSym("s-iv")),
		tlsSeqZero(),
		tlsSeqZero(),
		alGet(ak, alSym("c-ap")),
		alGet(ak, alSym("s-ap")),
		makeTlsconnmeta(nil, cipher, alpn, peer, "", 0),
	)
}

// Send the client's second flight, then install application keys derived from the transcript through
// server Finished (tr). After a CertificateRequest it first sends Certificate (empty when no identity is
// configured or the server did not offer this key's scheme) and, with a certificate, CertificateVerify.
// local
// !caps: !io
func tlsClientSendFinished(fd int64, hk map[AlSym]string, cfg Tlsclientcfg, tr string, cipher int64, alpn string, creq string, peer string) *TLSConnection {
	kind := tlsclientcfgKeyKind(cfg)
	asked := (!(alEqual(creq, "")))
	useCert := alAnd(
		asked,
		func() any {
			return alAnd(
				(!(tlsclientcfgCertChain(cfg) == nil)),
				func() any {
					return tlsIdOffered(creq, 2, tlsKeyScheme(kind))
				},
			)
		},
	)
	certMsg := func() any {
		if (!alTruthy(asked)) {
			return ""
		} else if alTruthy(useCert) {
			return tlsBuildCert(tlsclientcfgCertChain(cfg))
		} else {
			return tlsBuildCert(nil)
		}
	}()
	tr2 := alCat(tr, certMsg)
	cv := func() any { if alTruthy(useCert) { return tlsBuildCv(tlsclientcfgKey(cfg), kind, sha256(tr2), true) }; return "" }()
	if (cv == nil) {
		return tlsAbort(fd)
	} else {
		ck := alGet(hk, alSym("c-key"))
		civ := alGet(hk, alSym("c-iv"))
		fin := tlsBuildFinished(alGet(hk, alSym("c-hs")), sha256(alCat(tr2, cv)))
		s1 := tlsWriteHs(fd, ck, civ, tlsSeqZero(), certMsg, 0)
		s2 := func() any { if (s1 == nil) { return nil }; return tlsWriteHs(fd, ck, civ, s1, cv, 0) }()
		s3 := func() any { if (s2 == nil) { return nil }; return tlsWriteHs(fd, ck, civ, s2, fin, 0) }()
		if (s3 == nil) {
			return tlsAbort(fd)
		} else {
			return tlsAppConnection(
				fd,
				tls13DeriveAppSecrets(alGet(hk, alSym("hs-secret")), sha256(tr), tlsCipherKeyLen(cipher)),
				true,
				cipher,
				alpn,
				peer,
			)
		}
	}
}

// Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order.
// local
func tlsServerCfg(certDer string, seed string) TLSServerCfg {
	return makeTlsservercfg([]any{certDer}, seed, alSym("ed25519"), nil, nil, nil, 0)
}

// Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
// timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
// !caps: (!io !fs-ro)
func acrTlsAccept(lfd int64, certDer string, privSeed string, timeoutMs int64) *TLSConnection {
	fd := acrTcpAccept(lfd, timeoutMs)
	if (fd == nil) {
		return nil
	} else {
		return tlsServerHs(fd, tlsServerCfg(certDer, privSeed), tlsDeadline(timeoutMs))
	}
}

// Accept with an options map (all values strings): 'key-kind ("ed25519" default, or "p256" with a
// 32-byte scalar from acr-tls-parse-ec-key), 'alpn (server preference, "h2,http/1.1"), 'cipher-pref
// ("aes128gcm" or "chacha20" to permit only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
// CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
// clients without a certificate; needs 'client-ca-pem). Invalid options return nil without accepting.
// !caps: (!io !fs-ro)
func acrTlsAcceptOpts(lfd int64, certDer string, key string, opts map[AlSym]string) *TLSConnection {
	cfg := acrTlsServerCfgOpts(certDer, key, opts)
	timeout := tlsOptMs(opts, alSym("timeout-ms"), 10000)
	if ((cfg == nil) || (timeout < 0)) {
		return nil
	} else {
		fd := acrTcpAccept(lfd, timeout)
		if (fd == nil) {
			return nil
		} else {
			return tlsServerHs(fd, cfg, tlsDeadline(timeout))
		}
	}
}

// Validate and parse acr-tls-accept-opts server options once (key kind, ALPN, suite preference,
// client CA roots, required client certificate, and a well-formed 'timeout-ms) for reuse across many
// acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
// !caps: (!io !fs-ro)
func acrTlsServerCfgOpts(certDer string, key string, opts map[AlSym]string) *TLSServerCfg {
	kindS := alMapGetOr(opts, alSym("key-kind"), "ed25519")
	kind := func() any {
		if alEqual(kindS, "p256") {
			return alSym("p256")
		} else if alEqual(kindS, "ed25519") {
			return alSym("ed25519")
		} else {
			return alSym("none")
		}
	}()
	alpnS := alMapGetOr(opts, alSym("alpn"), "")
	caArg := alMapGetOr(opts, alSym("client-ca-pem"), "")
	roots := func() any { if alEqual(caArg, "") { return nil }; return x509ParseRoots(acrTlsParsePem(x509LoadCaArgument(caArg)), nil) }()
	required := tlsOptFlag(opts, alSym("require-client-cert"))
	pref := tlsServerSuite(alMapGetOr(opts, alSym("cipher-pref"), ""))
	timeout := tlsOptMs(opts, alSym("timeout-ms"), 10000)
	if (alEq(kind, alSym("none")) ||
		(!(alLen(key) == 32)) ||
		(alEq(kind, alSym("p256")) && (!alTruthy(p256ScalarOk(key)))) ||
		alEqual(certDer, "") ||
		(!(alTruthy(tlsAlpnCsvOk(alpnS, 0)))) ||
		(pref < 0) ||
		(timeout < 0) ||
		((!(alEqual(caArg, ""))) && (roots == nil)) ||
		(alTruthy(required) && (roots == nil))) {
		return nil
	} else {
		return makeTlsservercfg(
			[]any{certDer},
			func() any { if alEq(kind, alSym("ed25519")) { return alCat(key, ed25519Pubkey(key)) }; return key }(),
			kind,
			tlsAlpnCsv(alpnS, 0, nil),
			roots,
			required,
			pref,
		)
	}
}

// A server key is a 32-byte Ed25519 seed or P-256 scalar, or an Ed25519 seed followed by its public key as
// acr-tls-server-cfg-opts stores it, so each handshake signs with one scalar multiplication.
// local
func tlsServerKeyOk(cfg TLSServerCfg) bool {
	n := alLen(tlsservercfgKey(cfg))
	return ((n == 32) || ((n == 64) && alEq(tlsservercfgKeyKind(cfg), alSym("ed25519"))))
}

// Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
// accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
// timeout-ms bounds the whole handshake; on failure the socket is closed and nil returned.
// !caps: (!io !fs-ro)
func acrTlsAcceptFdOpts(fd int64, cfg TLSServerCfg, timeoutMs int64) *TLSConnection {
	return tlsServerHs(fd, cfg, tlsDeadline(timeoutMs))
}

// Choose the suite for a parsed ClientHello, or 0 to reject: the client's first supported suite (or the
// configured one if offered), provided it offers this key's signature scheme and, when both sides list
// ALPN protocols, at least one is shared (RFC 7301 no_application_protocol otherwise).
// local
func tlsServerPick(hello Tlshello, cfg TLSServerCfg) int64 {
	suites := alAt(hello, 2)
	pref := tlsservercfgCipherPref(cfg)
	cipher := func() any {
		if (pref == 0) {
			return alHead(suites)
		} else if alTruthy(i64Member(pref, suites)) {
			return pref
		} else {
			return 0
		}
	}()
	salpn := tlsservercfgAlpn(cfg)
	calpn := alAt(hello, 3)
	if ((cipher == 0) ||
		(!(alTruthy(tlsIdOffered(alAt(hello, 4), 2, tlsKeyScheme(tlsservercfgKeyKind(cfg))))))) {
		return 0
	} else if ((!(salpn == nil)) && (!(calpn == nil)) && alEqual(tlsAlpnSelect(salpn, calpn), "")) {
		return 0
	} else {
		return cipher
	}
}

// Run the TLS 1.3 server handshake on an already-accepted socket the caller owns until it returns,
// so the accept loop never blocks on a slow client. timeout-ms bounds the whole handshake; on failure
// the socket is closed and nil returned.
// !caps: (!io !fs-ro)
func acrTlsAcceptFd(fd int64, certDer string, privSeed string, timeoutMs int64) *TLSConnection {
	return tlsServerHs(fd, tlsServerCfg(certDer, privSeed), tlsDeadline(timeoutMs))
}

// Reassemble and validate ClientHello before deriving keys or writing the server flight. A hello that
// supports X25519 without sending its share gets exactly one HelloRetryRequest (RFC 8446 4.1.1).
// local
// !caps: (!io !fs-ro)
func tlsServerHs(fd int64, cfg TLSServerCfg, deadline int64) *TLSConnection {
	rec := tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1, nil)
	if ((rec == nil) ||
		(!(alEqual(alAt(rec, 1), ""))) ||
		(alLen(tlsBuildCert(tlsservercfgChain(cfg))) > 262144) ||
		(!alTruthy(tlsServerKeyOk(cfg)))) {
		return tlsAbort(fd)
	} else {
		ch := alAt(rec, 0)
		hello := tlsParseClientHello(ch)
		if (hello == nil) {
			return tlsAbort(fd)
		} else {
			cipher := tlsServerPick(hello, cfg)
			if (cipher == 0) {
				return tlsAbort(fd)
			} else if alEqual(alAt(hello, 0), "") {
				return tlsServerRetry(fd, cfg, deadline, ch, hello, cipher)
			} else {
				return tlsServerHello(fd, cfg, deadline, ch, hello, cipher, nil)
			}
		}
	}
}

// Send HelloRetryRequest (plus the compatibility CCS), then require the second ClientHello to carry an
// X25519 share, the same session ID and the retry's suite. The transcript restarts with message_hash(ClientHello1).
// local
// !caps: (!io !fs-ro)
func tlsServerRetry(fd int64, cfg TLSServerCfg, deadline int64, ch1 string, hello1 Tlshello, cipher int64) *TLSConnection {
	sid := alAt(hello1, 1)
	hrr := tlsBuildHrr(sid, cipher)
	sent := ((!(tlsWriteRecord(fd, 22, hrr) == nil)) &&
		(alEqual(sid, "") || (!(tlsWriteRecord(fd, 20, bytesByte(1)) == nil))))
	rec := func() any { if alTruthy(sent) { return tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1, true) }; return nil }()
	if ((rec == nil) || (!(alEqual(alAt(rec, 1), "")))) {
		return tlsAbort(fd)
	} else {
		ch2 := alAt(rec, 0)
		hello := tlsParseClientHello(ch2)
		if (hello == nil) {
			return tlsAbort(fd)
		} else if (alEqual(alAt(hello, 0), "") ||
			(!(alEqual(alAt(hello, 1), sid))) ||
			(tlsServerPick(hello, cfg) == 0) ||
			(!(alTruthy(i64Member(cipher, alAt(hello, 2)))))) {
			return tlsAbort(fd)
		} else {
			return tlsServerHello(
				fd,
				cfg,
				deadline,
				alCat(bytesByte(254), bytesU24Be(32), sha256(ch1), hrr, ch2),
				hello,
				cipher,
				true,
			)
		}
	}
}

// Answer with ServerHello after the transcript prefix, sending the compatibility CCS once (unless a
// retry already did) for a nonempty legacy session ID, then write the encrypted server flight.
// local
// !caps: (!io !fs-ro)
func tlsServerHello(fd int64, cfg TLSServerCfg, deadline int64, prefix string, hello Tlshello, cipher int64, ccsSent bool) *TLSConnection {
	rnd := random32Pair()
	priv := alHead(rnd)
	shared := tlsSharedSecret(priv, alAt(hello, 0))
	sid := alAt(hello, 1)
	if (shared == nil) {
		return tlsAbort(fd)
	} else {
		sh := tlsBuildServerHello(alTail(rnd), x25519Base(priv), sid, cipher)
		tr := alCat(prefix, sh)
		hk := tls13DeriveHsSecrets(shared, sha256(tr), tlsCipherKeyLen(cipher))
		if ((tlsWriteRecord(fd, 22, sh) == nil) ||
			((!alTruthy(ccsSent)) && (!(alEqual(sid, ""))) && (tlsWriteRecord(fd, 20, bytesByte(1)) == nil))) {
			return tlsAbort(fd)
		} else {
			return tlsServerSendFlight(
				fd,
				cfg,
				hk,
				tr,
				deadline,
				cipher,
				tlsAlpnSelect(tlsservercfgAlpn(cfg), alAt(hello, 3)),
			)
		}
	}
}

// Write EncryptedExtensions, CertificateRequest (when client roots are configured), Certificate,
// CertificateVerify and Finished, splitting large messages without resetting their sequence number.
// local
// !caps: (!io !fs-ro)
func tlsServerSendFlight(fd int64, cfg TLSServerCfg, hk map[AlSym]string, tr string, deadline int64, cipher int64, alpn string) *TLSConnection {
	sk := alGet(hk, alSym("s-key"))
	iv := alGet(hk, alSym("s-iv"))
	ee := tlsBuildEe(alpn)
	cr := func() any { if (tlsservercfgClientRoots(cfg) == nil) { return "" }; return tlsBuildCertRequest() }()
	cert := tlsBuildCert(tlsservercfgChain(cfg))
	tr_2 := alCat(tr, ee, cr, cert)
	cv := tlsBuildCv(tlsservercfgKey(cfg), tlsservercfgKeyKind(cfg), sha256(tr_2), nil)
	if (cv == nil) {
		return tlsAbort(fd)
	} else {
		tr_3 := alCat(tr_2, cv)
		fin := tlsBuildFinished(alGet(hk, alSym("s-hs")), sha256(tr_3))
		seq := tlsWriteHs(fd, sk, iv, tlsSeqZero(), ee, 0)
		seq_2 := func() any { if (seq == nil) { return nil }; return tlsWriteHs(fd, sk, iv, seq, cr, 0) }()
		seq_3 := func() any { if (seq_2 == nil) { return nil }; return tlsWriteHs(fd, sk, iv, seq_2, cert, 0) }()
		seq_4 := func() any { if (seq_3 == nil) { return nil }; return tlsWriteHs(fd, sk, iv, seq_3, cv, 0) }()
		seq_5 := func() any { if (seq_4 == nil) { return nil }; return tlsWriteHs(fd, sk, iv, seq_4, fin, 0) }()
		if (seq_5 == nil) {
			return tlsAbort(fd)
		} else {
			return tlsServerReadFin(fd, cfg, hk, alCat(tr_3, fin), deadline, cipher, alpn)
		}
	}
}

// Read the client's second flight. Without client authentication only Finished is expected; otherwise
// Certificate comes first, and an empty one is accepted only when a client certificate is optional.
// tr runs through server Finished and keys the application secrets.
// local
// !caps: (!io !fs-ro)
func tlsServerReadFin(fd int64, cfg TLSServerCfg, hk map[AlSym]string, tr string, deadline int64, cipher int64, alpn string) *TLSConnection {
	if (tlsservercfgClientRoots(cfg) == nil) {
		return tlsServerClientFin(fd, hk, tr, tr, deadline, tlsSeqZero(), "", true, cipher, alpn, "")
	} else {
		cm := tlsReadHs(
			fd,
			deadline,
			alGet(hk, alSym("c-key")),
			alGet(hk, alSym("c-iv")),
			tlsSeqZero(),
			"",
			11,
			true,
		)
		if (cm == nil) {
			return tlsAbort(fd)
		} else if alTruthy(tlsEmptyCertMsg(alAt(cm, 0))) {
			if alTruthy(tlsservercfgRequireClient(cfg)) {
				return tlsAbort(fd)
			} else {
				return tlsServerClientFin(
					fd,
					hk,
					tr,
					alCat(tr, alAt(cm, 0)),
					deadline,
					alAt(cm, 2),
					alAt(cm, 1),
					nil,
					cipher,
					alpn,
					"",
				)
			}
		} else {
			return tlsServerClientCert(fd, cfg, hk, tr, deadline, cm, cipher, alpn)
		}
	}
}

// Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
// CertificateVerify must sign the transcript through that Certificate with the client context.
// local
// !caps: (!io !fs-ro)
func tlsServerClientCert(fd int64, cfg TLSServerCfg, hk map[AlSym]string, tr string, deadline int64, cm Tlshandshake, cipher int64, alpn string) *TLSConnection {
	msg := alAt(cm, 0)
	ders := tlsExtractCertChain(msg)
	chain := func() any { if ((ders == nil) || (alLen(ders) > tlsMaxClientChain())) { return nil }; return x509ParseList(ders, nil) }()
	trusted := alAnd(
		(!(chain == nil)),
		func() any {
			return x509ValidateClientChain(chain, tlsservercfgClientRoots(cfg), x509NowSeconds())
		},
	)
	if (!alTruthy(trusted)) {
		return tlsAbort(fd)
	} else {
		tr2 := alCat(tr, msg)
		cv := tlsReadHs(
			fd,
			deadline,
			alGet(hk, alSym("c-key")),
			alGet(hk, alSym("c-iv")),
			alAt(cm, 2),
			alAt(cm, 1),
			15,
			nil,
		)
		if ((cv == nil) ||
			(!(alTruthy(tlsVerifyCv(alAt(cv, 0), x509certificatePublicKey(alHead(chain)), tr2, true))))) {
			return tlsAbort(fd)
		} else {
			return tlsServerClientFin(
				fd,
				hk,
				tr,
				alCat(tr2, alAt(cv, 0)),
				deadline,
				alAt(cv, 2),
				alAt(cv, 1),
				nil,
				cipher,
				alpn,
				alHead(ders),
			)
		}
	}
}

// Verify the reassembled client Finished over ftr (the transcript through the client's last message),
// then derive application keys from tr (through server Finished).
// local
// !caps: !io
func tlsServerClientFin(fd int64, hk map[AlSym]string, tr string, ftr string, deadline int64, seq Word64, buf string, allowCcs bool, cipher int64, alpn string, peer string) *TLSConnection {
	fin := tlsReadHs(
		fd,
		deadline,
		alGet(hk, alSym("c-key")),
		alGet(hk, alSym("c-iv")),
		seq,
		buf,
		20,
		allowCcs,
	)
	if ((!(fin == nil)) &&
		alEqual(alAt(fin, 1), "") &&
		alTruthy(tlsFinishedOk(alAt(fin, 0), alGet(hk, alSym("c-hs")), sha256(ftr)))) {
		return tlsAppConnection(
			fd,
			tls13DeriveAppSecrets(alGet(hk, alSym("hs-secret")), sha256(tr), tlsCipherKeyLen(cipher)),
			nil,
			cipher,
			alpn,
			peer,
		)
	} else {
		return tlsAbort(fd)
	}
}

// Whether this side still owes the peer its own KeyUpdate.
// local
func tlsUpdateOwed(c TLSConnection) bool {
	return tlsconnmetaUpdateOwed(tlsconnectionMeta(c))
}

// Copy the state with one direction's traffic secret, key, IV and sequence replaced.
// local
func tlsSetDir(c TLSConnection, clientDir bool, secret string, key string, iv string, seq Word64, owed bool) TLSConnection {
	return makeTlsconnection(
		tlsconnectionFd(c),
		tlsconnectionClient(c),
		func() any { if alTruthy(clientDir) { return key }; return tlsconnectionCKey(c) }(),
		func() any { if alTruthy(clientDir) { return iv }; return tlsconnectionCIv(c) }(),
		func() any { if alTruthy(clientDir) { return tlsconnectionSKey(c) }; return key }(),
		func() any { if alTruthy(clientDir) { return tlsconnectionSIv(c) }; return iv }(),
		func() any { if alTruthy(clientDir) { return seq }; return tlsconnectionCSeq(c) }(),
		func() any { if alTruthy(clientDir) { return tlsconnectionSSeq(c) }; return seq }(),
		func() any { if alTruthy(clientDir) { return secret }; return tlsconnectionCSecret(c) }(),
		func() any { if alTruthy(clientDir) { return tlsconnectionSSecret(c) }; return secret }(),
		tlsconnmetaWithUpdateOwed(tlsconnectionMeta(c), owed),
	)
}

// Copy the state with one current direction's record sequence advanced.
// local
func tlsUpdateSeq(c TLSConnection, clientDir bool, seq Word64) TLSConnection {
	return tlsSetDir(
		c,
		clientDir,
		func() any { if alTruthy(clientDir) { return tlsconnectionCSecret(c) }; return tlsconnectionSSecret(c) }(),
		func() any { if alTruthy(clientDir) { return tlsconnectionCKey(c) }; return tlsconnectionSKey(c) }(),
		func() any { if alTruthy(clientDir) { return tlsconnectionCIv(c) }; return tlsconnectionSIv(c) }(),
		seq,
		tlsUpdateOwed(c),
	)
}

// RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor, restart its
// sequence at zero, and record whether this side now owes the peer a KeyUpdate.
// local
func tlsRotate(c TLSConnection, clientDir bool, owed bool) TLSConnection {
	next := hkdfExpandLabel(
		func() any { if alTruthy(clientDir) { return tlsconnectionCSecret(c) }; return tlsconnectionSSecret(c) }(),
		"traffic upd",
		"",
		32,
	)
	return tlsSetDir(
		c,
		clientDir,
		next,
		hkdfExpandLabel(next, "key", "", tlsCipherKeyLen(acrTlsCipher(c))),
		hkdfExpandLabel(next, "iv", "", 12),
		tlsSeqZero(),
		owed,
	)
}

// This endpoint's write sequence (the client direction for a client).
// local
func tlsWriteSeq(c TLSConnection) Word64 {
	if alTruthy(tlsconnectionClient(c)) {
		return tlsconnectionCSeq(c)
	} else {
		return tlsconnectionSSeq(c)
	}
}

// Send KeyUpdate under the current write key, then switch this side's sending keys (RFC 8446 4.6.3).
// local
// !caps: !io
func tlsSendKeyUpdate(c TLSConnection, request bool) *TLSConnection {
	client := tlsconnectionClient(c)
	seq := tlsWriteSeq(c)
	if ((!alTruthy(tlsSeqOk(seq))) ||
		(tlsWriteEnc(
			tlsconnectionFd(c),
			func() any { if alTruthy(client) { return tlsconnectionCKey(c) }; return tlsconnectionSKey(c) }(),
			func() any { if alTruthy(client) { return tlsconnectionCIv(c) }; return tlsconnectionSIv(c) }(),
			seq,
			22,
			alCat(bytesByte(24), bytesU24Be(1), bytesByte(func() any { if alTruthy(request) { return 1 }; return 0 }())),
		) == nil)) {
		return nil
	} else {
		return tlsRotate(c, client, nil)
	}
}

// Write application records without wrapping or resetting the current key's sequence.
// local
// !caps: !io
func tlsWriteLoop(conn TLSConnection, key string, iv string, data string, off int64, seq Word64) *TLSConnection {
	if (off >= alLen(data)) {
		return tlsUpdateSeq(conn, tlsconnectionClient(conn), seq)
	} else {
		fd := tlsconnectionFd(conn)
		end := tlsChunkEnd(data, off)
		wr := tlsWriteEnc(fd, key, iv, seq, 23, alSub(data, off, end))
		if (wr == nil) {
			return tlsAbort(fd)
		} else {
			return tlsWriteLoop(conn, key, iv, data, end, tlsSeqNext(seq))
		}
	}
}

// Write application data, first sending any KeyUpdate the peer requested.
// Use only the returned state; nil is terminal and already closes the socket.
// !caps: !io
func acrTlsWrite(conn TLSConnection, data string) *TLSConnection {
	c := func() any { if alTruthy(tlsUpdateOwed(conn)) { return tlsSendKeyUpdate(conn, nil) }; return conn }()
	if ((c == nil) || (!alTruthy(tlsSeqOk(tlsWriteSeq(c))))) {
		return tlsAbort(tlsconnectionFd(conn))
	} else {
		client := tlsconnectionClient(c)
		return tlsWriteLoop(
			c,
			func() any { if alTruthy(client) { return tlsconnectionCKey(c) }; return tlsconnectionSKey(c) }(),
			func() any { if alTruthy(client) { return tlsconnectionCIv(c) }; return tlsconnectionSIv(c) }(),
			data,
			0,
			tlsWriteSeq(c),
		)
	}
}

// Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
// Use only the returned state; nil is terminal and already closes the socket.
// !caps: !io
func acrTlsKeyUpdate(conn TLSConnection, requestPeer bool) *TLSConnection {
	c := tlsSendKeyUpdate(conn, requestPeer)
	if (c == nil) {
		return tlsAbort(tlsconnectionFd(conn))
	} else {
		return c
	}
}

// Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
// with nothing held (it changes keys); it installs the peer's next secret, and update_requested makes
// this side owe its own KeyUpdate before its next application data.
// local
func tlsPhApply(c TLSConnection, msgs []string, aligned bool) *TLSConnection {
	if (msgs == nil) {
		return c
	} else {
		m := alHead(msgs)
		if (alAt(m, 0) == 4) {
			if alTruthy(tlsTicketOk(m)) {
				return tlsPhApply(c, alTail(msgs), aligned)
			} else {
				panic("non-exhaustive")
			}
		} else if ((alAt(m, 0) == 24) && alTruthy(aligned) && (alTail(msgs) == nil) && (alAt(m, 4) <= 1)) {
			return tlsRotate(
				c,
				(!alTruthy(tlsconnectionClient(c))),
				alOr(tlsUpdateOwed(c), func() any { return (alAt(m, 4) == 1) }),
			)
		} else {
			return nil
		}
	}
}

// Consume application records, authenticated warning close_notify, NewSessionTicket and KeyUpdate;
// reject invalid alert levels and other alerts. One call shares a single deadline and accepts at most
// budget post-handshake records, so ticket or KeyUpdate floods cannot pin it.
// local
// !caps: !io
func tlsReadLoop[R any](conn TLSConnection, deadline int64, pend []string, have int64, want int64, budget int64) *struct{ Head TLSConnection; Tail R } {
	client := tlsconnectionClient(conn)
	seq := func() any { if alTruthy(client) { return tlsconnectionSSeq(conn) }; return tlsconnectionCSeq(conn) }()
	if ((budget <= 0) || (!alTruthy(tlsSeqOk(seq)))) {
		return nil
	} else {
		m := tlsconnectionMeta(conn)
		rr := tlsBufRecord(tlsconnectionFd(conn), tlsconnmetaRbuf(m), tlsconnmetaRoff(m), deadline)
		rec := func() any { if (rr == nil) { return nil }; return alAt(rr, 0) }()
		dec := func() any {
			if (rec == nil) {
				return nil
			} else {
				return tlsDecryptRecord(
					rec,
					func() any { if alTruthy(client) { return tlsconnectionSKey(conn) }; return tlsconnectionCKey(conn) }(),
					func() any { if alTruthy(client) { return tlsconnectionSIv(conn) }; return tlsconnectionCIv(conn) }(),
					seq,
				)
			}
		}()
		if (dec == nil) {
			return nil
		} else {
			ct := alHead(dec)
			body := alTail(dec)
			c1 := tlsUpdateSeq(conn, (!alTruthy(client)), tlsSeqNext(seq))
			m1 := tlsconnmetaWithRbuf(
				tlsconnectionMeta(c1),
				func() any { if (rr == nil) { return "" }; return alAt(rr, 1) }(),
			)
			next := tlsconnectionWithMeta(
				c1,
				tlsconnmetaWithRoff(m1, func() any { if (rr == nil) { return 0 }; return alAt(rr, 2) }()),
			)
			if (ct == 22) {
				sp := tlsPhSplit(body, 0, pend, have, want, nil, client)
				if (sp == nil) {
					return nil
				} else {
					c2 := tlsPhApply(next, alAt(sp, 0), (alAt(sp, 2) == 0))
					if (c2 == nil) {
						return nil
					} else {
						return tlsReadLoop(c2, deadline, alAt(sp, 1), alAt(sp, 2), alAt(sp, 3), alWrap((budget - 1)))
					}
				}
			} else if (!(have == 0)) {
				return nil
			} else if ((ct == 23) ||
				((ct == 21) && (alLen(body) == 2) && (alAt(body, 0) == 1) && (alAt(body, 1) == 0))) {
				return alCons(next, func() any { if (ct == 23) { return body }; return alSym("eof") }())
			} else {
				return nil
			}
		}
	}
}

// Join socket reads (newest first in acc) until have reaches need, sharing one deadline; nil on EOF, error or
// timeout (acr-tls-read's nil is terminal, so bytes read before it are dropped as the exact reader dropped them).
// A read asks for 4 KiB, the runtime's stack-buffer size, or for the missing bytes plus 4 KiB.
// local
// !caps: !io
func tlsFillLoop(fd int64, have int64, need int64, deadline int64, acc []string) *string {
	if (have >= need) {
		if (alTail(acc) == nil) {
			return alHead(acc)
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		miss := alWrap((need - have))
		c := acrTcpReadOpt(
			fd,
			func() any { if (miss > 4096) { return alWrap((miss + 4096)) }; return 4096 }(),
			tlsMsLeft(deadline),
		)
		if ((c == nil) || (alLen(c) == 0)) {
			return nil
		} else {
			return tlsFillLoop(fd, alWrap((have + alLen(c))), need, deadline, alCons(c, acc))
		}
	}
}

// Read-ahead buffer buf extended to at least need bytes.
// local
// !caps: !io
func tlsFill(fd int64, buf string, need int64, deadline int64) *string {
	if (alLen(buf) >= need) {
		return buf
	} else if (alLen(buf) == 0) {
		return tlsFillLoop(fd, 0, need, deadline, nil)
	} else {
		return tlsFillLoop(fd, alLen(buf), need, deadline, []any{buf})
	}
}

// The read-ahead bytes buf[off..] extended to at least need bytes (from offset 0 once anything is read).
// local
// !caps: !io
func tlsFillAt(fd int64, buf string, off int64, need int64, deadline int64) *string {
	return tlsFill(
		fd,
		func() any { if (off == 0) { return buf }; return alSub(buf, off, alLen(buf)) }(),
		need,
		deadline,
	)
}

// Slice one bounded record out of the read-ahead bytes buf[off..], reading only what is missing, and return it with
// the buffer and offset of the bytes after it: queued small records cost one socket read between them instead of
// two per record, and slicing never copies the unread tail.
// local
// !caps: !io
func tlsBufRecord(fd int64, buf string, off int64, deadline int64) P {
	result := func() P {
		ok5 := (alWrap((alLen(buf) - off)) >= 5)
		b0 := func() any { if alTruthy(ok5) { return buf }; return tlsFillAt(fd, buf, off, 5, deadline) }()
		var b string = func() any { if (b0 == nil) { return "" }; return b0 }()
		o := func() any { if alTruthy(ok5) { return off }; return 0 }()
		hdr := func() any { if (b0 == nil) { return "" }; return alSub(b, o, alWrap((o + 5))) }()
		if (!alTruthy(tlsRecordHeaderOk(hdr))) {
			return nil
		} else {
			n := alWrap((5 + u16BeAt(hdr, 3)))
			okb := (alWrap((alLen(b) - o)) >= n)
			all := func() any { if alTruthy(okb) { return b }; return tlsFillAt(fd, b, o, n, deadline) }()
			o2 := func() any { if alTruthy(okb) { return o }; return 0 }()
			end := alWrap((o2 + n))
			if (all == nil) {
				return nil
			} else if (end == alLen(all)) {
				return []any{[]any{alAt(hdr, 0), hdr, alSub(all, alWrap((o2 + 5)), end)}, "", 0}
			} else {
				return []any{[]any{alAt(hdr, 0), hdr, alSub(all, alWrap((o2 + 5)), end)}, all, end}
			}
		}
	}()
	alAssert(alTruthy(tuple(tlsrecord, str, i64)), "ensures")
	return result
}

// Coalesced and fragmented NewSessionTicket/KeyUpdate records reassemble; a KeyUpdate that is not last in
// its record, an unknown request value, a server-bound ticket or an unexpected type are all rejected.
// local
func tlsPostHsSelfCheck() bool {
	sec := zeroBytes(32)
	iv := zeroBytes(12)
	conn := makeTlsconnection(
		-1,
		true,
		sec,
		iv,
		sec,
		iv,
		tlsSeqZero(),
		makeWord64(0, 7),
		sec,
		sec,
		makeTlsconnmeta(nil, 4867, "", "", "", 0),
	)
	ku := alCat(bytesByte(24), bytesU24Be(1), bytesByte(1))
	nst := alCat(bytesByte(4), bytesU24Be(15), bytesU32Be(3600), bytesU32Be(0), bytesByte(1), "a", bytesU16Be(1), "b", bytesU16Be(0))
	both := tlsPhSplit(alCat(nst, ku), 0, nil, 0, -1, nil, true)
	rot := func() any { if (both == nil) { return nil }; return tlsPhApply(conn, alAt(both, 0), (alAt(both, 2) == 0)) }()
	half := tlsPhSplit(alSub(ku, 0, 2), 0, nil, 0, -1, nil, true)
	rest := func() any { if (half == nil) { return nil }; return tlsPhSplit(alSub(ku, 2, 5), 0, alAt(half, 1), alAt(half, 2), alAt(half, 3), nil, true) }()
	late := tlsPhSplit(alCat(ku, nst), 0, nil, 0, -1, nil, true)
	return ((!(rot == nil)) &&
		alTruthy(tlsUpdateOwed(rot)) &&
		alEqual(tlsconnectionSSecret(rot), hkdfExpandLabel(sec, "traffic upd", "", 32)) &&
		alEqual(word64Be(tlsconnectionSSeq(rot)), word64Be(tlsSeqZero())) &&
		alEqual(tlsconnectionCSecret(rot), sec) &&
		(!(half == nil)) &&
		(alAt(half, 0) == nil) &&
		(alAt(half, 2) == 2) &&
		(!(rest == nil)) &&
		(alLen(alAt(rest, 0)) == 1) &&
		(alAt(rest, 2) == 0) &&
		(!(late == nil)) &&
		(tlsPhApply(conn, alAt(late, 0), true) == nil) &&
		(tlsPhApply(conn, []any{alCat(bytesByte(24), bytesU24Be(1), bytesByte(2))}, true) == nil) &&
		(tlsPhSplit(nst, 0, nil, 0, -1, nil, nil) == nil) &&
		(tlsPhSplit(alCat(bytesByte(13), bytesU24Be(1), bytesByte(0)), 0, nil, 0, -1, nil, true) == nil) &&
		(tlsPhSplit(alCat(bytesByte(24), bytesU24Be(2), bytesU16Be(0)), 0, nil, 0, -1, nil, true) == nil))
}

// Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
// timeout-ms bounds the whole call. nil is terminal, including timeout; the caller must close the socket.
// !caps: !io
func acrTlsRead[R any](conn TLSConnection, timeoutMs int64) *struct{ Head TLSConnection; Tail R } {
	return tlsReadLoop(conn, tlsDeadline(timeoutMs), nil, 0, -1, 32)
}

// Send close_notify when the write sequence is still usable but keep the socket open, so a server can drain
// pipelined input before closing (RFC 9112 9.6). Returns whether the alert was written; conn is spent either way.
// !caps: !io
func acrTlsCloseNotify(conn TLSConnection) bool {
	client := tlsconnectionClient(conn)
	return (!(tlsWriteEnc(
		tlsconnectionFd(conn),
		func() any { if alTruthy(client) { return tlsconnectionCKey(conn) }; return tlsconnectionSKey(conn) }(),
		func() any { if alTruthy(client) { return tlsconnectionCIv(conn) }; return tlsconnectionSIv(conn) }(),
		tlsWriteSeq(conn),
		21,
		bytesU16Be(256),
	) == nil))
}

// Send close_notify when the write sequence is still usable, then release the socket once.
// !caps: !io
func acrTlsClose(conn TLSConnection) bool {
	fd := tlsconnectionFd(conn)
	acrTlsCloseNotify(conn)
	return acrTcpClose(fd)
}

// Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256) or 4867 (TLS_CHACHA20_POLY1305_SHA256).
func acrTlsCipher(conn TLSConnection) int64 {
	return tlsconnmetaCipher(tlsconnectionMeta(conn))
}

// Negotiated ALPN protocol, or "" when none was agreed.
func acrTlsAlpn(conn TLSConnection) string {
	return tlsconnmetaAlpn(tlsconnectionMeta(conn))
}

// Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response.
func acrTlsUpdateOwed(conn TLSConnection) bool {
	return tlsUpdateOwed(conn)
}

// DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
// verified client certificate on an mTLS server connection, or "" when the peer sent none.
func acrTlsPeerCert(conn TLSConnection) string {
	return tlsconnmetaPeerCert(tlsconnectionMeta(conn))
}

// Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper.
// local
// !caps: (!io !fs-ro !actors !e)
func httpsConnActor[R any](fd int64, certDer string, privSeed string, handler func(map[AlSym]string) map[AlSym]R, reaper AlPid[Tlshttpsreapermsg]) bool {
	acrHttpsHandleConn(fd, certDer, privSeed, handler)
	{
		var me AlPid[Httpsworkermsg] = self()
		send(reaper, alCons(alSym("closed"), alCons(me, nil)))
	}
	return true
}

// Spawn and monitor one worker per accepted socket, closing the socket of any worker that crashes or is
// killed (a stale handle close is a no-op), so handler failures never leak descriptors or hang clients.
// After 'stop it exits once every worker has finished.
// local
// !caps: (!io !fs-ro !actors !e)
func httpsReaper[R any](certDer string, privSeed string, handler func(map[AlSym]string) map[AlSym]R, active map[AlPid[Httpsworkermsg]]int64, stopping bool) bool {
	if (alTruthy(stopping) && (alLen(active) == 0)) {
		return true
	} else {
		msg := recv()
		if (pairp(msg) && alEq(alHead(msg), alSym("accept"))) {
			fd := nth(1, msg)
			var me AlPid[Tlshttpsreapermsg] = self()
			var w AlPid[Httpsworkermsg] = spawn(
				func() any {
					return httpsConnActor(fd, certDer, privSeed, handler, me)
				},
				nil,
			)
			monitor(w)
			return httpsReaper(certDer, privSeed, handler, alPut(active, w, fd), stopping)
		} else if (pairp(msg) &&
			(alEq(alHead(msg), alSym("closed")) || alEq(alHead(msg), alSym("down"))) &&
			alHas(active, nth(1, msg))) {
			if alEq(alHead(msg), alSym("down")) {
				acrTcpClose(alGet(active, nth(1, msg)))
			}
			return httpsReaper(certDer, privSeed, handler, alDel(active, nth(1, msg)), stopping)
		} else if alEq(msg, alSym("stop")) {
			return httpsReaper(certDer, privSeed, handler, active, true)
		} else {
			return httpsReaper(certDer, privSeed, handler, active, stopping)
		}
	}
}

// Start HTTPS with a handler receiving :method, :path, :query and :body strings.
// The returned listener handle supplies the bound port and supports stop.
// !caps: (!io !fs-ro !actors !e)
func acrHttpsStart[R any](port int64, handler func(map[AlSym]string) map[AlSym]R, certDer string, privSeed string) map[AlSym]int64 {
	lr := acrTcpListen(port)
	if (lr == nil) {
		panic("acr-https-start: cannot listen")
	} else {
		lfd := alHead(lr)
		actualPort := alTail(lr)
		parent := self()
		reaper := spawn(
			func() any {
				return httpsReaper(certDer, privSeed, handler, map[any]any{}, nil)
			},
			nil,
		)
		srvPid := spawn(
			func() any {
				send(parent, []any{alSym("ready"), actualPort})
				return acrHttpsAcceptLoop(lfd, reaper)
			},
			nil,
		)
		__xar_msg := alRecvTimeout(5000) // recv-match
		if __xar_msg == nil {
			panic("acr-https-start timeout")
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("ready")) &&
				(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
				p := alHead(alTail(__xar_m))
				_ = p
				return map[any]any{alSym("lfd"): lfd, alSym("port"): p}
			}
			panic("non-exhaustive")
		}
	}
}

// Get HTTPS server port.
func acrHttpsPort(handle map[AlSym]int64) int64 {
	return alGet(handle, alSym("port"))
}

// Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper.
// !caps: (!io !actors)
func acrHttpsStop(handle map[AlSym]int64) bool {
	acrTcpClose(alGet(handle, alSym("lfd")))
	return true
}

// Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
// Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
// Application Data records are tolerated, so an empty-record peer fails fast.
// local
// !caps: !io
func acrHttpsReadReqLoop(conn TLSConnection, deadline int64, acc Httpacc, maxLen int64, remEmpty int64) *struct{ Head TLSConnection; Tail string } {
	if (httpaccWant(acc) == -2) {
		return alCons(conn, httpAccBytes(acc))
	} else if ((httpaccWant(acc) >= 0) && (httpaccTotal(acc) >= httpaccWant(acc))) {
		return alCons(conn, alSub(httpAccBytes(acc), 0, httpaccWant(acc)))
	} else {
		rd := acrTlsRead(conn, tlsMsLeft(deadline))
		if ((rd == nil) || alEq(alTail(rd), alSym("eof"))) {
			return nil
		} else if (alLen(alTail(rd)) == 0) {
			if (remEmpty <= 0) {
				return nil
			} else {
				return acrHttpsReadReqLoop(alHead(rd), deadline, acc, maxLen, alWrap((remEmpty - 1)))
			}
		} else {
			next := httpAccPush(acc, alTail(rd), maxLen)
			if (next == nil) {
				return nil
			} else {
				return acrHttpsReadReqLoop(alHead(rd), deadline, next, maxLen, 16)
			}
		}
	}
}

// Handle one HTTPS connection: a 10 s handshake and 30 s request budget, then one response.
// local
// !caps: (!io !fs-ro !actors !e)
func acrHttpsHandleConn[R any](fd int64, certDer string, privSeed string, handler func(map[AlSym]string) map[AlSym]R) bool {
	conn := tlsServerHs(fd, tlsServerCfg(certDer, privSeed), tlsDeadline(10000))
	if (conn == nil) {
		return nil
	} else {
		rd := acrHttpsReadReqLoop(conn, tlsDeadline(30000), httpAccNew(), 4194304, 16)
		if (rd == nil) {
			return acrTcpClose(tlsconnectionFd(conn))
		} else {
			conn2 := alHead(rd)
			respWire := buildHttpResp(callHttpHandler(handler, alTail(rd)))
			conn3 := acrTlsWrite(conn2, respWire)
			if (conn3 == nil) {
				return nil
			} else {
				return acrTlsClose(conn3)
			}
		}
	}
}

// Make HTTPS GET request (unpinned).
// !caps: (!io !fs-ro)
func acrHttpsGet(host string, port int64, path string) *string {
	return acrHttpsRequest(host, port, "GET", path, "", 10000)
}

// Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
// !caps: (!io !fs-ro)
func acrHttpsGetPinned(host string, port int64, path string, expectedPub string) *string {
	if (!(alLen(expectedPub) == 32)) {
		return nil
	} else {
		return acrHttpsRequestImpl(host, port, "GET", path, "", expectedPub, 10000)
	}
}

// Make a CA-verified HTTPS GET request using host as both HTTP authority and SNI identity.
// !caps: (!io !fs-ro)
func acrHttpsGetCa(host string, port int64, path string, caPemOrPath string) *string {
	return acrHttpsRequestCa(host, port, host, "GET", path, "", caPemOrPath, 10000)
}

// Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
// linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
// local
// !caps: !io
func acrHttpsReadLoop(conn TLSConnection, deadline int64, acc Httpacc, maxLen int64, remEmpty int64) *struct{ Head TLSConnection; Tail string } {
	if ((httpaccWant(acc) >= 0) && (httpaccTotal(acc) >= httpaccWant(acc))) {
		return alCons(conn, httpAccBytes(acc))
	} else {
		rd := acrTlsRead(conn, tlsMsLeft(deadline))
		if (rd == nil) {
			return nil
		} else if alEq(alTail(rd), alSym("eof")) {
			return alCons(alHead(rd), httpAccBytes(acc))
		} else if (alLen(alTail(rd)) == 0) {
			if (remEmpty <= 0) {
				return nil
			} else {
				return acrHttpsReadLoop(alHead(rd), deadline, acc, maxLen, alWrap((remEmpty - 1)))
			}
		} else {
			next := httpAccPush(acc, alTail(rd), maxLen)
			if (next == nil) {
				return nil
			} else {
				return acrHttpsReadLoop(alHead(rd), deadline, next, maxLen, 16)
			}
		}
	}
}

// Internal HTTPS request implementation with optional Ed25519 pubkey pinning. timeout-ms bounds the
// whole exchange. Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
// local
// !caps: (!io !fs-ro)
func acrHttpsRequestImpl(host string, port int64, method string, path string, body string, pinPub string, timeoutMs int64) *string {
	reqPath := func() any { if (alLen(path) > 0) { return path }; return "/" }()
	if (!(alTruthy(httpsWireAtomP(host)) &&
		alTruthy(httpsWireAtomP(method)) &&
		alTruthy(httpsWireAtomP(reqPath)))) {
		return nil
	} else {
		deadline := tlsDeadline(timeoutMs)
		conn := func() any { if (alLen(pinPub) > 0) { return acrTlsConnectPinned(host, port, pinPub, timeoutMs) }; return acrTlsConnect(host, port, timeoutMs) }()
		return acrHttpsRequestConnection(conn, host, method, reqPath, body, deadline)
	}
}

// Send one HTTP/1.1 request over an already authenticated TLS connection, reading the response before deadline.
// local
// !caps: !io
func acrHttpsRequestConnection(conn *TLSConnection, host string, method string, path string, body string, deadline int64) *string {
	reqPath := func() any { if (alLen(path) > 0) { return path }; return "/" }()
	if ((conn == nil) ||
		(!(alTruthy(httpsWireAtomP(host)) &&
			alTruthy(httpsWireAtomP(method)) &&
			alTruthy(httpsWireAtomP(reqPath))))) {
		if (conn == nil) {
			return nil
		} else {
			_ = acrTcpClose(tlsconnectionFd(conn))
			return nil
		}
	} else {
		req := alCat(method, " ", reqPath, " HTTP/1.1\r\n", "Host: ", host, "\r\n", "Content-Length: ", numberToString(alLen(body)), "\r\n", "Connection: close\r\n\r\n", body)
		conn2 := acrTlsWrite(conn, req)
		if (conn2 == nil) {
			return nil
		} else {
			rdResult := acrHttpsReadLoop(conn2, deadline, httpAccNew(), 4194304, 16)
			if (rdResult == nil) {
				_ = acrTcpClose(tlsconnectionFd(conn2))
				return nil
			} else {
				conn3 := alHead(rdResult)
				resp := alTail(rdResult)
				acrTlsClose(conn3)
				bs := findHttpBodyStart(resp, 0)
				if (bs < 0) {
					return nil
				} else {
					cl := parseHttpContentLength(resp, 0, bs, -2)
					gotBody := alSub(resp, bs, alLen(resp))
					if (cl == -1) {
						return nil
					} else if ((cl >= 0) && (!(alLen(gotBody) == cl))) {
						return nil
					} else {
						return gotBody
					}
				}
			}
		}
	}
}

// Make HTTPS request (unpinned). Returns verified response body or nil.
// !caps: (!io !fs-ro)
func acrHttpsRequest(host string, port int64, method string, path string, body string, timeoutMs int64) *string {
	return acrHttpsRequestImpl(host, port, method, path, body, "", timeoutMs)
}

// Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
// !caps: (!io !fs-ro)
func acrHttpsRequestPinned(host string, port int64, method string, path string, body string, expectedPub string, timeoutMs int64) *string {
	if (!(alLen(expectedPub) == 32)) {
		return nil
	} else {
		return acrHttpsRequestImpl(host, port, method, path, body, expectedPub, timeoutMs)
	}
}

// Make a CA-verified HTTPS request with an explicit SNI/hostname identity; timeout-ms bounds the whole exchange.
// Rejects control/whitespace/empty sni, host, method, or path and empty CA bundles before connecting.
// !caps: (!io !fs-ro)
func acrHttpsRequestCa(host string, port int64, sni string, method string, path string, body string, caPemOrPath string, timeoutMs int64) *string {
	reqPath := func() any { if (alLen(path) > 0) { return path }; return "/" }()
	if (!(alTruthy(httpsWireAtomP(host)) &&
		alTruthy(httpsWireAtomP(sni)) &&
		alTruthy(httpsWireAtomP(method)) &&
		alTruthy(httpsWireAtomP(reqPath)))) {
		return nil
	} else {
		deadline := tlsDeadline(timeoutMs)
		pem := x509LoadCaArgument(caPemOrPath)
		return acrHttpsRequestConnection(
			tlsConnectImpl(host, port, tlsClientCfg(sni, "", pem, true), timeoutMs),
			httpsHostHeader(sni),
			method,
			reqPath,
			body,
			deadline,
		)
	}
}

