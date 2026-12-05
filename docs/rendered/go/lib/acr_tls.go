// [Alien pure view (go) | 421 fns, 12 structs | 63 effectful]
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
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_tls

// export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-gcm-encrypt, aes128-gcm-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-close, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

// import acr_net

// Accumulate differences in four lanes where possible; the trip count depends only on length.
// local
func bytesCtEqLoop(a string, b string, i int64, n int64, diff int64) bool {
	if (i >= n) {
		return (diff == 0)
	} else if (alWrap((i + 4)) <= n) {
		return bytesCtEqLoop(a, b, alWrap((i + 4)), n, (diff | (bytesU32At(a, i) ^ bytesU32At(b, i))))
	} else {
		return bytesCtEqLoop(a, b, alWrap((i + 1)), n, (diff | (alAt(a, i) ^ alAt(b, i))))
	}
}

// Constant-time byte-string equality comparison for MAC/Finished verification.
// local
func bytesCtEq(a string, b string) bool {
	na := alLen(a)
	nb := alLen(b)
	if (!(na == nb)) {
		return nil
	} else {
		return bytesCtEqLoop(a, b, 0, na, 0)
	}
}

// Format a decimal length or HTTP status on the wire.
// local
func numberToString(n int64) string {
	return alStr(n)
}

// Lowercase one ASCII byte while leaving nonletters unchanged.
// local
func asciiLowerByte(c int64) int64 {
	if ((c >= 65) && (c <= 90)) {
		return alWrap((c + 32))
	} else {
		return c
	}
}

// Compare ASCII DNS names case-insensitively without allocating normalized copies.
// local
func dnsEqualLoop(a string, b string, i int64) bool {
	return alOr(
		(i == alLen(a)),
		func() any {
			return alAnd(
				(asciiLowerByte(alAt(a, i)) == asciiLowerByte(alAt(b, i))),
				func() any {
					return dnsEqualLoop(a, b, alWrap((i + 1)))
				},
			)
		},
	)
}

// Compare complete ASCII DNS names case-insensitively and reject embedded NUL bytes.
// local
func dnsEqual(a string, b string) bool {
	return alAnd(
		(alLen(a) == alLen(b)),
		func() any {
			return alAnd(
				(bytesFindByte(a, 0, 0) < 0),
				func() any {
					return alAnd((bytesFindByte(b, 0, 0) < 0), func() any { return dnsEqualLoop(a, b, 0) })
				},
			)
		},
	)
}

// Parse one canonical IPv4 decimal octet (0..255, no leading zeros) at s[off..end).
// local
func parseIpv4Octet(s string, off int64, end int64, val int64, digits int64) *struct{ Head int64; Tail int64 } {
	if (off >= end) {
		if (digits > 0) {
			return alCons(val, off)
		} else {
			panic("non-exhaustive")
		}
	} else {
		c := alAt(s, off)
		if (c == 46) {
			if (digits > 0) {
				return alCons(val, off)
			} else {
				panic("non-exhaustive")
			}
		} else if ((c >= 48) && (c <= 57)) {
			if ((digits >= 3) || ((digits > 0) && (val == 0))) {
				return nil
			} else {
				next := alWrap((alWrap((val * 10)) + alWrap((c - 48))))
				if (next > 255) {
					return nil
				} else {
					return parseIpv4Octet(s, alWrap((off + 1)), end, next, alWrap((digits + 1)))
				}
			}
		} else {
			return nil
		}
	}
}

// Parse dotted-quad IPv4 literal into its 4-byte binary representation, or nil if not IPv4.
// local
func parseIpv4Bytes(s string) *string {
	n := alLen(s)
	o1 := parseIpv4Octet(s, 0, n, 0, 0)
	if ((o1 == nil) || (alTail(o1) >= n) || (!(alAt(s, alTail(o1)) == 46))) {
		return nil
	} else {
		o2 := parseIpv4Octet(s, alWrap((alTail(o1) + 1)), n, 0, 0)
		if ((o2 == nil) || (alTail(o2) >= n) || (!(alAt(s, alTail(o2)) == 46))) {
			return nil
		} else {
			o3 := parseIpv4Octet(s, alWrap((alTail(o2) + 1)), n, 0, 0)
			if ((o3 == nil) || (alTail(o3) >= n) || (!(alAt(s, alTail(o3)) == 46))) {
				return nil
			} else {
				o4 := parseIpv4Octet(s, alWrap((alTail(o3) + 1)), n, 0, 0)
				if ((o4 == nil) || (!(alTail(o4) == n))) {
					return nil
				} else {
					return alCat(bytesByte(alHead(o1)), bytesByte(alHead(o2)), bytesByte(alHead(o3)), bytesByte(alHead(o4)))
				}
			}
		}
	}
}

// Decode one ASCII hexadecimal digit to 0..15, or -1 on invalid input.
// local
func ipv6HexNibble(c int64) int64 {
	if ((c >= 48) && (c <= 57)) {
		return alWrap((c - 48))
	} else if ((c >= 65) && (c <= 70)) {
		return alWrap((c - 55))
	} else if ((c >= 97) && (c <= 102)) {
		return alWrap((c - 87))
	} else {
		return -1
	}
}

// Format one nibble 0..15 as a lowercase ASCII hex byte.
// local
func ipv6NibbleChar(n int64) string {
	return bytesByte(func() any { if (n < 10) { return alWrap((48 + n)) }; return alWrap((87 + n)) }())
}

// Format a 16-byte binary IPv6 address as eight colon-separated 4-hex-digit groups.
// local
func formatIpv6Hex(raw string, i int64, acc []string) string {
	if (i >= 16) {
		return bytesConcat(reverse(acc))
	} else {
		hi := alAt(raw, i)
		lo := alAt(raw, alWrap((i + 1)))
		grp := alCat(ipv6NibbleChar(alShr(hi, 4)), ipv6NibbleChar((hi & 15)), ipv6NibbleChar(alShr(lo, 4)), ipv6NibbleChar((lo & 15)))
		acc2 := func() any { if (i == 0) { return alCons(grp, acc) }; return alCons(grp, alCons(":", acc)) }()
		return formatIpv6Hex(raw, alWrap((i + 2)), acc2)
	}
}

// Parse one 1..4 hex-digit IPv6 group at s[off..end), returning (cons val next-off) or nil.
// local
func parseIpv6Group(s string, off int64, end int64, val int64, digits int64) *struct{ Head int64; Tail int64 } {
	if (off >= end) {
		if (digits > 0) {
			return alCons(val, off)
		} else {
			panic("non-exhaustive")
		}
	} else {
		c := alAt(s, off)
		if (c == 58) {
			if (digits > 0) {
				return alCons(val, off)
			} else {
				panic("non-exhaustive")
			}
		} else {
			d := ipv6HexNibble(c)
			if ((d < 0) || (digits >= 4)) {
				return nil
			} else {
				return parseIpv6Group(s, alWrap((off + 1)), end, (alWrap(alShl(val, 4)) | d), alWrap((digits + 1)))
			}
		}
	}
}

// Parse colon-separated 16-bit IPv6 groups in non-empty slice s[off..end), returning nil on syntax error.
// local
func parseIpv6Groups(s string, off int64, end int64, acc []int64) *[]int64 {
	g := parseIpv6Group(s, off, end, 0, 0)
	if (g == nil) {
		return nil
	} else {
		next := alTail(g)
		acc2 := alCons(alHead(g), acc)
		if (next == end) {
			return reverse(acc2)
		} else if ((alAt(s, next) == 58) && (alWrap((next + 1)) < end)) {
			return parseIpv6Groups(s, alWrap((next + 1)), end, acc2)
		} else {
			return nil
		}
	}
}

// Prepend count zero 16-bit groups onto acc.
// local
func prependZeros(count int64, acc []int64) []int64 {
	if (count <= 0) {
		return acc
	} else {
		return prependZeros(alWrap((count - 1)), alCons(0, acc))
	}
}

// Serialize a list of 16-bit big-endian IPv6 groups into a binary string.
// local
func encodeIpv6Groups(gs []int64, acc []string) string {
	if (gs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return encodeIpv6Groups(alTail(gs), alCons(bytesU16Be(alHead(gs)), acc))
	}
}

// Format a 16-bit value as four lowercase hex digits (one IPv6 group).
// local
func ipv6Hex16(v int64) string {
	return alCat(ipv6NibbleChar((alShr(v, 12) & 15)), ipv6NibbleChar((alShr(v, 8) & 15)), ipv6NibbleChar((alShr(v, 4) & 15)), ipv6NibbleChar((v & 15)))
}

// Index of the last ":" in s at or before byte i, or -1.
// local
func ipv6LastColon(s string, i int64) int64 {
	if (i < 0) {
		return -1
	} else if (alAt(s, i) == 58) {
		return i
	} else {
		return ipv6LastColon(s, alWrap((i - 1)))
	}
}

// Rewrite the RFC 4291 section 2.2 trailing dotted quad (x:x:x:x:x:x:d.d.d.d, e.g. ::ffff:127.0.0.1) as its two
// 16-bit groups. Returns s unchanged when it has no dot, and "" (never a valid literal) when the text after the
// last colon is not a canonical IPv4 literal.
// local
func ipv6ExpandDottedTail(s string) string {
	if (bytesFindByte(s, 0, 46) < 0) {
		return s
	} else {
		c := ipv6LastColon(s, alWrap((alLen(s) - 1)))
		v4 := func() any { if (c < 0) { return nil }; return parseIpv4Bytes(alSub(s, alWrap((c + 1)), alLen(s))) }()
		if (v4 == nil) {
			return ""
		} else {
			return alCat(alSub(s, 0, alWrap((c + 1))), ipv6Hex16((alWrap(alShl(alAt(v4, 0), 8)) | alAt(v4, 1))), ":", ipv6Hex16((alWrap(alShl(alAt(v4, 2), 8)) | alAt(v4, 3))))
		}
	}
}

// Parse an RFC 4291 IPv6 literal (supporting :: compression, a trailing dotted-quad IPv4 part and optional
// brackets) to 16 bytes, or nil.
// local
func parseIpv6Bytes(s0 string) *string {
	n0 := alLen(s0)
	s := ipv6ExpandDottedTail(func() any { if ((n0 >= 2) && (alAt(s0, 0) == 91) && (alAt(s0, alWrap((n0 - 1))) == 93)) { return alSub(s0, 1, alWrap((n0 - 1))) }; return s0 }())
	n := alLen(s)
	dpos := stringFind(s, "::", 0)
	if (dpos < 0) {
		gs := func() any { if (n == 0) { return nil }; return parseIpv6Groups(s, 0, n, nil) }()
		if ((gs == nil) || (!(alLen(gs) == 8))) {
			return nil
		} else {
			return encodeIpv6Groups(gs, nil)
		}
	} else if (stringFind(s, "::", alWrap((dpos + 2))) >= 0) {
		return nil
	} else {
		rstart := alWrap((dpos + 2))
		leftOk := (dpos == 0)
		rightOk := (rstart == n)
		left := func() any { if alTruthy(leftOk) { return nil }; return parseIpv6Groups(s, 0, dpos, nil) }()
		right := func() any { if alTruthy(rightOk) { return nil }; return parseIpv6Groups(s, rstart, n, nil) }()
		if (((!alTruthy(leftOk)) && (left == nil)) || ((!alTruthy(rightOk)) && (right == nil))) {
			return nil
		} else {
			missing := alWrap((8 - alWrap((alLen(left) + alLen(right)))))
			if (missing <= 0) {
				return nil
			} else {
				return encodeIpv6Groups(append(left, prependZeros(missing, right)), nil)
			}
		}
	}
}

// Return t if s is a valid IPv4 or IPv6 literal (or contains a colon), never misclassifying digit-leading DNS names.
// local
func hostnameIpLiteral(s string) bool {
	return ((bytesFindByte(s, 0, 58) >= 0) ||
		(!(parseIpv4Bytes(s) == nil)) ||
		(!(parseIpv6Bytes(s) == nil)))
}

// Drop one trailing root dot from an absolute DNS name; RFC 6125 compares names without it.
// local
func dnsStripRootDot(s string) string {
	if ((alLen(s) > 0) && (alAt(s, alWrap((alLen(s) - 1))) == 46)) {
		return alSub(s, 0, alWrap((alLen(s) - 1)))
	} else {
		return s
	}
}

// Return t if DNS name s is empty or has an empty label (a leading or trailing dot, or two adjacent dots).
// local
func dnsEmptyLabelP(s string) bool {
	return ((alLen(s) == 0) ||
		(alAt(s, 0) == 46) ||
		(alAt(s, alWrap((alLen(s) - 1))) == 46) ||
		(stringFind(s, "..", 0) >= 0))
}

// Match one RFC 6125 DNS identity after dropping one trailing root dot from each side: an exact name, or a
// single left-most "*" label standing for one non-empty host label over a suffix of at least two labels.
// Empty labels, NULs, IP literals (as host or pattern), a "*" in the host and any other "*" never match.
// local
func hostnameDnsPatternMatch(host0 string, pattern0 string) bool {
	host := dnsStripRootDot(host0)
	pattern := dnsStripRootDot(pattern0)
	if (alTruthy(dnsEmptyLabelP(host)) ||
		alTruthy(dnsEmptyLabelP(pattern)) ||
		(bytesFindByte(host, 0, 0) >= 0) ||
		(bytesFindByte(pattern, 0, 0) >= 0) ||
		(bytesFindByte(host, 0, 42) >= 0) ||
		alTruthy(hostnameIpLiteral(host)) ||
		alTruthy(hostnameIpLiteral(pattern))) {
		return nil
	} else if (!((alLen(pattern) > 2) && (alAt(pattern, 0) == 42) && (alAt(pattern, 1) == 46))) {
		return alAnd((bytesFindByte(pattern, 0, 42) < 0), func() any { return dnsEqual(host, pattern) })
	} else {
		suffix := alSub(pattern, 1, alLen(pattern))
		dot2 := bytesFindByte(suffix, 1, 46)
		split := bytesFindByte(host, 0, 46)
		return alAnd(
			(bytesFindByte(suffix, 0, 42) < 0),
			func() any {
				return alAnd(
					(dot2 >= 0),
					func() any {
						return alAnd(
							(split > 0),
							func() any {
								return alAnd(
									(alWrap((alLen(host) - split)) == alLen(suffix)),
									func() any {
										return dnsEqual(alSub(host, split, alLen(host)), suffix)
									},
								)
							},
						)
					},
				)
			},
		)
	}
}

// Match one IPv4 or IPv6 literal against a presented iPAddress SAN string.
// local
func hostnameIpPatternMatch(host string, pattern string) bool {
	if ((alLen(host) == 0) ||
		(alLen(pattern) == 0) ||
		(bytesFindByte(host, 0, 0) >= 0) ||
		(bytesFindByte(pattern, 0, 0) >= 0)) {
		return nil
	} else if (!(parseIpv6Bytes(host) == nil)) {
		hb := parseIpv6Bytes(host)
		pb := parseIpv6Bytes(pattern)
		return ((!(hb == nil)) && (!(pb == nil)) && alEqual(hb, pb))
	} else if (!(parseIpv4Bytes(host) == nil)) {
		hb := parseIpv4Bytes(host)
		pb := parseIpv4Bytes(pattern)
		return ((!(hb == nil)) && (!(pb == nil)) && alEqual(hb, pb))
	} else {
		return nil
	}
}

// Match one RFC 6125 DNS or IP identity, allowing wildcards only on non-IP DNS names.
// local
func hostnamePatternMatch(host string, pattern string) bool {
	if alTruthy(hostnameIpLiteral(host)) {
		return hostnameIpPatternMatch(host, pattern)
	} else {
		return hostnameDnsPatternMatch(host, pattern)
	}
}

// Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4.
// local
func x509EndpointMatch(host string, sanDns []string, sanIps []string, commonName string, sanPresent bool) bool {
	if alTruthy(hostnameIpLiteral(host)) {
		return hostnameIpAnyMatch(host, sanIps)
	} else if alTruthy(sanPresent) {
		return hostnameDnsAnyMatch(host, sanDns)
	} else {
		return hostnameDnsPatternMatch(host, commonName)
	}
}

// Match a host against SAN identities, falling back to CN only when SAN is absent.
func acrTlsHostnameMatch(host string, sanNames []string, commonName string, sanPresent bool) bool {
	if alTruthy(hostnameIpLiteral(host)) {
		return alAnd(sanPresent, func() any { return hostnameIpAnyMatch(host, sanNames) })
	} else if alTruthy(sanPresent) {
		return hostnameDnsAnyMatch(host, sanNames)
	} else {
		return hostnameDnsPatternMatch(host, commonName)
	}
}

// Match a DNS host against any presented dNSName SAN identity.
// local
func hostnameDnsAnyMatch(host string, names []string) bool {
	return alAnd(
		(!(names == nil)),
		func() any {
			return alOr(
				hostnameDnsPatternMatch(host, alHead(names)),
				func() any {
					return hostnameDnsAnyMatch(host, alTail(names))
				},
			)
		},
	)
}

// Match an IP literal against any presented iPAddress SAN identity.
// local
func hostnameIpAnyMatch(host string, names []string) bool {
	return alAnd(
		(!(names == nil)),
		func() any {
			return alOr(
				hostnameIpPatternMatch(host, alHead(names)),
				func() any {
					return hostnameIpAnyMatch(host, alTail(names))
				},
			)
		},
	)
}

// Decode one Base64 character, returning -1 for whitespace and -2 for invalid input.
// local
func base64Value(c int64) int64 {
	if ((c >= 65) && (c <= 90)) {
		return alWrap((c - 65))
	} else if ((c >= 97) && (c <= 122)) {
		return alWrap((c - 71))
	} else if ((c >= 48) && (c <= 57)) {
		return alWrap((alWrap((c - 48)) + 52))
	} else if (c == 43) {
		return 62
	} else if (c == 47) {
		return 63
	} else if ((c == 9) || (c == 10) || (c == 13) || (c == 32)) {
		return -1
	} else {
		return -2
	}
}

// Decode strict padded Base64 while ignoring ASCII whitespace.
// local
func base64DecodeLoop(s string, i int64, bits int64, nbits int64, padded bool, acc []string) *string {
	if (i >= alLen(s)) {
		if ((nbits >= 6) || ((nbits > 0) && (!((bits & alWrap((alWrap(alShl(1, nbits)) - 1))) == 0)))) {
			return nil
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		c := alAt(s, i)
		if (c == 61) {
			return base64PaddingOnly(s, alWrap((i + 1)), bits, nbits, acc)
		} else {
			v := base64Value(c)
			if (v == -1) {
				return base64DecodeLoop(s, alWrap((i + 1)), bits, nbits, padded, acc)
			} else if ((v < 0) || alTruthy(padded)) {
				return nil
			} else {
				next := (alWrap(alShl(bits, 6)) | v)
				count := alWrap((nbits + 6))
				if (count >= 8) {
					return base64DecodeLoop(
						s,
						alWrap((i + 1)),
						next,
						alWrap((count - 8)),
						nil,
						alCons(bytesByte((alShr(next, alWrap((count - 8))) & 255)), acc),
					)
				} else {
					return base64DecodeLoop(s, alWrap((i + 1)), next, count, nil, acc)
				}
			}
		}
	}
}

// Accept only padding and whitespace after the first Base64 equals sign.
// local
func base64PaddingOnly(s string, i int64, bits int64, nbits int64, acc []string) *string {
	if (i >= alLen(s)) {
		if ((nbits == 0) || (nbits >= 6) || (!((bits & alWrap((alWrap(alShl(1, nbits)) - 1))) == 0))) {
			return nil
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		c := alAt(s, i)
		if ((c == 61) || (base64Value(c) == -1)) {
			return base64PaddingOnly(s, alWrap((i + 1)), bits, nbits, acc)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body.
func acrTlsParsePem(pem string) []string {
	return pemCertLoop(pem, 0, nil)
}

// Scan a PEM bundle without accepting unterminated or mislabeled blocks.
// local
func pemCertLoop(pem string, off int64, acc []string) []string {
	begin := "-----BEGIN CERTIFICATE-----"
	finish := "-----END CERTIFICATE-----"
	start := stringFind(pem, begin, off)
	if (start < 0) {
		return reverse(acc)
	} else {
		body := alWrap((start + alLen(begin)))
		end := stringFind(pem, finish, body)
		if (end < 0) {
			return reverse(acc)
		} else {
			der := base64DecodeLoop(alSub(pem, body, end), 0, 0, 0, nil, nil)
			return pemCertLoop(
				pem,
				alWrap((end + alLen(finish))),
				func() any { if (der == nil) { return acc }; return alCons(der, acc) }(),
			)
		}
	}
}

// Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
// !caps: (!fs-ro !try)
func acrTlsLoadSystemCa() string {
	first := xaTry(
		func() any {
			return readFile("/etc/ssl/certs/ca-certificates.crt")
		},
	)
	if alEq(alAt(first, 0), alSym("ok")) {
		return alAt(first, 1)
	} else {
		second := xaTry(
			func() any {
				return readFile("/etc/pki/tls/certs/ca-bundle.crt")
			},
		)
		if alEq(alAt(second, 0), alSym("ok")) {
			return alAt(second, 1)
		} else {
			return ""
		}
	}
}

// Read a fresh Linux CSPRNG UUID; do not substitute a predictable fallback on failure.
// local
// !caps: !fs-ro
func randomUuid() string {
	u := readFile("/proc/sys/kernel/random/uuid")
	if (alLen(u) == 37) {
		return u
	} else {
		panic("Could not read kernel random UUID")
	}
}

// Hash independent kernel UUIDs so a 32-byte seed is not limited to one UUID's 122 random bits.
// local
// !caps: !fs-ro
func random32() string {
	return sha256(alCat(randomUuid(), randomUuid(), randomUuid()))
}

// XOR equal-length byte strings from end to front to produce a forward byte list.
// local
func bytesXorLoop(a string, b string, i int64, acc []string) string {
	if (i < 0) {
		return bytesConcat(acc)
	} else {
		return bytesXorLoop(a, b, alWrap((i - 1)), alCons(bytesByte((alAt(a, i) ^ alAt(b, i))), acc))
	}
}

// XOR equal-length byte strings for the per-record nonce.
// local
func bytesXor(a string, b string) string {
	return bytesXorLoop(a, b, alWrap((alLen(a) - 1)), nil)
}

// Encode 16-bit big-endian.
// local
func bytesU16Be(v int64) string {
	return alCat(bytesByte((alShr(v, 8) & 255)), bytesByte((v & 255)))
}

// Encode 24-bit big-endian.
// local
func bytesU24Be(v int64) string {
	return alCat(bytesByte((alShr(v, 16) & 255)), bytesByte((alShr(v, 8) & 255)), bytesByte((v & 255)))
}

// Serialize an unsigned 32-bit word without shifting BigInts.
// local
func bytesU32Be(v int64) string {
	return alCat(bytesByte(alShr(v, 24)), bytesByte(alShr(v, 16)), bytesByte(alShr(v, 8)), bytesByte(v))
}

// Represent an unsigned 64-bit word as two independent fixnum lanes.
type Word64 struct {
	Hi int64
	Lo int64
}

func makeWord64(hi int64, lo int64) Word64 {
	return Word64{Hi: hi, Lo: lo}
}

// Serialize the two lanes most-significant first, including values beyond the fixnum range.
// local
func word64Be(v Word64) string {
	return alCat(bytesU32Be(word64Hi(v)), bytesU32Be(word64Lo(v)))
}

// Read 16-bit big-endian from string.
// local
func u16BeAt(s string, i int64) int64 {
	return (alWrap(alShl(alAt(s, i), 8)) | alAt(s, alWrap((i + 1))))
}

// Read 24-bit big-endian from string.
// local
func u24BeAt(s string, i int64) int64 {
	return (alWrap(alShl(alAt(s, i), 16)) | (alWrap(alShl(alAt(s, alWrap((i + 1))), 8)) | alAt(s, alWrap((i + 2)))))
}

// Encode the exact integer written in decimal text as 32 little-endian bytes. Ed25519 scalar reduction uses exact
// local arithmetic and crosses function boundaries as decimal text or bytes (strict typing has no BigInt type).
// local
func decimalToLe32(dec string) string {
	number := alInt(dec)
	radix := alBigInt("18446744073709551616")
	hi := alDiv(number, radix)
	hi2 := alDiv(hi, radix)
	return alCat(bytesU64(alMod(number, radix)), bytesU64(alMod(hi, radix)), bytesU64(alMod(hi2, radix)), bytesU64(alDiv(hi2, radix)))
}

// Decode four exact little-endian words as decimal text, without introducing a fixnum guard on the value.
// local
func le32Decimal(input string) string {
	radix := alBigInt("18446744073709551616")
	return alStr((bytesU64At(input, 0) + (radix * (bytesU64At(input, 8) + (radix * (bytesU64At(input, 16) + (radix * bytesU64At(input, 24))))))))
}

// Mask a fixnum to the low 32 bits.
// local
func u32(x int64) int64 {
	return (x & 4294967295)
}

// Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD.
// local
func zeroBytes(n int64) string {
	if (n <= 8) {
		return alSub(bytesU64(0), 0, n)
	} else {
		return alCat(bytesU64(0), zeroBytes(alWrap((n - 8))))
	}
}

// Fifteen radix-2^17 limbs span exactly 255 bits. 2^255 folds to 19 modulo p.
type Field = []int64 /* len=15 */

// Reduce fifteen unreduced limb sums through three unrolled carry passes and materialize one Field vector.
// local
func fpReduce(v0 int64, v1 int64, v2 int64, v3 int64, v4 int64, v5 int64, v6 int64, v7 int64, v8 int64, v9 int64, v10 int64, v11 int64, v12 int64, v13 int64, v14 int64) Field {
	c := alShr(v0, 17)
	v0_2 := (v0 & 131071)
	v1_2 := alWrap((v1 + c))
	c_2 := alShr(v1_2, 17)
	v1_3 := (v1_2 & 131071)
	v2_2 := alWrap((v2 + c_2))
	c_3 := alShr(v2_2, 17)
	v2_3 := (v2_2 & 131071)
	v3_2 := alWrap((v3 + c_3))
	c_4 := alShr(v3_2, 17)
	v3_3 := (v3_2 & 131071)
	v4_2 := alWrap((v4 + c_4))
	c_5 := alShr(v4_2, 17)
	v4_3 := (v4_2 & 131071)
	v5_2 := alWrap((v5 + c_5))
	c_6 := alShr(v5_2, 17)
	v5_3 := (v5_2 & 131071)
	v6_2 := alWrap((v6 + c_6))
	c_7 := alShr(v6_2, 17)
	v6_3 := (v6_2 & 131071)
	v7_2 := alWrap((v7 + c_7))
	c_8 := alShr(v7_2, 17)
	v7_3 := (v7_2 & 131071)
	v8_2 := alWrap((v8 + c_8))
	c_9 := alShr(v8_2, 17)
	v8_3 := (v8_2 & 131071)
	v9_2 := alWrap((v9 + c_9))
	c_10 := alShr(v9_2, 17)
	v9_3 := (v9_2 & 131071)
	v10_2 := alWrap((v10 + c_10))
	c_11 := alShr(v10_2, 17)
	v10_3 := (v10_2 & 131071)
	v11_2 := alWrap((v11 + c_11))
	c_12 := alShr(v11_2, 17)
	v11_3 := (v11_2 & 131071)
	v12_2 := alWrap((v12 + c_12))
	c_13 := alShr(v12_2, 17)
	v12_3 := (v12_2 & 131071)
	v13_2 := alWrap((v13 + c_13))
	c_14 := alShr(v13_2, 17)
	v13_3 := (v13_2 & 131071)
	v14_2 := alWrap((v14 + c_14))
	c_15 := alShr(v14_2, 17)
	v14_3 := (v14_2 & 131071)
	v0_3 := alWrap((v0_2 + alWrap((c_15 * 19))))
	c_16 := alShr(v0_3, 17)
	v0_4 := (v0_3 & 131071)
	v1_4 := alWrap((v1_3 + c_16))
	c_17 := alShr(v1_4, 17)
	v1_5 := (v1_4 & 131071)
	v2_4 := alWrap((v2_3 + c_17))
	c_18 := alShr(v2_4, 17)
	v2_5 := (v2_4 & 131071)
	v3_4 := alWrap((v3_3 + c_18))
	c_19 := alShr(v3_4, 17)
	v3_5 := (v3_4 & 131071)
	v4_4 := alWrap((v4_3 + c_19))
	c_20 := alShr(v4_4, 17)
	v4_5 := (v4_4 & 131071)
	v5_4 := alWrap((v5_3 + c_20))
	c_21 := alShr(v5_4, 17)
	v5_5 := (v5_4 & 131071)
	v6_4 := alWrap((v6_3 + c_21))
	c_22 := alShr(v6_4, 17)
	v6_5 := (v6_4 & 131071)
	v7_4 := alWrap((v7_3 + c_22))
	c_23 := alShr(v7_4, 17)
	v7_5 := (v7_4 & 131071)
	v8_4 := alWrap((v8_3 + c_23))
	c_24 := alShr(v8_4, 17)
	v8_5 := (v8_4 & 131071)
	v9_4 := alWrap((v9_3 + c_24))
	c_25 := alShr(v9_4, 17)
	v9_5 := (v9_4 & 131071)
	v10_4 := alWrap((v10_3 + c_25))
	c_26 := alShr(v10_4, 17)
	v10_5 := (v10_4 & 131071)
	v11_4 := alWrap((v11_3 + c_26))
	c_27 := alShr(v11_4, 17)
	v11_5 := (v11_4 & 131071)
	v12_4 := alWrap((v12_3 + c_27))
	c_28 := alShr(v12_4, 17)
	v12_5 := (v12_4 & 131071)
	v13_4 := alWrap((v13_3 + c_28))
	c_29 := alShr(v13_4, 17)
	v13_5 := (v13_4 & 131071)
	v14_4 := alWrap((v14_3 + c_29))
	c_30 := alShr(v14_4, 17)
	v14_5 := (v14_4 & 131071)
	v0_5 := alWrap((v0_4 + alWrap((c_30 * 19))))
	c_31 := alShr(v0_5, 17)
	v0_6 := (v0_5 & 131071)
	v1_6 := alWrap((v1_5 + c_31))
	c_32 := alShr(v1_6, 17)
	v1_7 := (v1_6 & 131071)
	v2_6 := alWrap((v2_5 + c_32))
	c_33 := alShr(v2_6, 17)
	v2_7 := (v2_6 & 131071)
	v3_6 := alWrap((v3_5 + c_33))
	c_34 := alShr(v3_6, 17)
	v3_7 := (v3_6 & 131071)
	v4_6 := alWrap((v4_5 + c_34))
	c_35 := alShr(v4_6, 17)
	v4_7 := (v4_6 & 131071)
	v5_6 := alWrap((v5_5 + c_35))
	c_36 := alShr(v5_6, 17)
	v5_7 := (v5_6 & 131071)
	v6_6 := alWrap((v6_5 + c_36))
	c_37 := alShr(v6_6, 17)
	v6_7 := (v6_6 & 131071)
	v7_6 := alWrap((v7_5 + c_37))
	c_38 := alShr(v7_6, 17)
	v7_7 := (v7_6 & 131071)
	v8_6 := alWrap((v8_5 + c_38))
	c_39 := alShr(v8_6, 17)
	v8_7 := (v8_6 & 131071)
	v9_6 := alWrap((v9_5 + c_39))
	c_40 := alShr(v9_6, 17)
	v9_7 := (v9_6 & 131071)
	v10_6 := alWrap((v10_5 + c_40))
	c_41 := alShr(v10_6, 17)
	v10_7 := (v10_6 & 131071)
	v11_6 := alWrap((v11_5 + c_41))
	c_42 := alShr(v11_6, 17)
	v11_7 := (v11_6 & 131071)
	v12_6 := alWrap((v12_5 + c_42))
	c_43 := alShr(v12_6, 17)
	v12_7 := (v12_6 & 131071)
	v13_6 := alWrap((v13_5 + c_43))
	c_44 := alShr(v13_6, 17)
	v13_7 := (v13_6 & 131071)
	v14_6 := alWrap((v14_5 + c_44))
	c_45 := alShr(v14_6, 17)
	v14_7 := (v14_6 & 131071)
	v0_7 := alWrap((v0_6 + alWrap((c_45 * 19))))
	var r []int64 /* len=15 */ = alVecFromList([]any{
		v0_7,
		v1_7,
		v2_7,
		v3_7,
		v4_7,
		v5_7,
		v6_7,
		v7_7,
		v8_7,
		v9_7,
		v10_7,
		v11_7,
		v12_7,
		v13_7,
		v14_7,
	})
	return r
}

// Add two field elements modulo p.
// local
func fpAdd(a Field, b Field) Field {
	return fpReduce(
		alWrap((alVecRef(a, 0) + alVecRef(b, 0))),
		alWrap((alVecRef(a, 1) + alVecRef(b, 1))),
		alWrap((alVecRef(a, 2) + alVecRef(b, 2))),
		alWrap((alVecRef(a, 3) + alVecRef(b, 3))),
		alWrap((alVecRef(a, 4) + alVecRef(b, 4))),
		alWrap((alVecRef(a, 5) + alVecRef(b, 5))),
		alWrap((alVecRef(a, 6) + alVecRef(b, 6))),
		alWrap((alVecRef(a, 7) + alVecRef(b, 7))),
		alWrap((alVecRef(a, 8) + alVecRef(b, 8))),
		alWrap((alVecRef(a, 9) + alVecRef(b, 9))),
		alWrap((alVecRef(a, 10) + alVecRef(b, 10))),
		alWrap((alVecRef(a, 11) + alVecRef(b, 11))),
		alWrap((alVecRef(a, 12) + alVecRef(b, 12))),
		alWrap((alVecRef(a, 13) + alVecRef(b, 13))),
		alWrap((alVecRef(a, 14) + alVecRef(b, 14))),
	)
}

// Subtract two field elements modulo p; negative limbs are carried with arithmetic shifts.
// local
func fpSub(a Field, b Field) Field {
	return fpReduce(
		alWrap((alVecRef(a, 0) - alVecRef(b, 0))),
		alWrap((alVecRef(a, 1) - alVecRef(b, 1))),
		alWrap((alVecRef(a, 2) - alVecRef(b, 2))),
		alWrap((alVecRef(a, 3) - alVecRef(b, 3))),
		alWrap((alVecRef(a, 4) - alVecRef(b, 4))),
		alWrap((alVecRef(a, 5) - alVecRef(b, 5))),
		alWrap((alVecRef(a, 6) - alVecRef(b, 6))),
		alWrap((alVecRef(a, 7) - alVecRef(b, 7))),
		alWrap((alVecRef(a, 8) - alVecRef(b, 8))),
		alWrap((alVecRef(a, 9) - alVecRef(b, 9))),
		alWrap((alVecRef(a, 10) - alVecRef(b, 10))),
		alWrap((alVecRef(a, 11) - alVecRef(b, 11))),
		alWrap((alVecRef(a, 12) - alVecRef(b, 12))),
		alWrap((alVecRef(a, 13) - alVecRef(b, 13))),
		alWrap((alVecRef(a, 14) - alVecRef(b, 14))),
	)
}

// Reduced schoolbook product. In coefficient k, terms with i+j=k+15 contribute 19*a[i]*b[j].
// Each coefficient is below 15*19*2^34 < 2^43, well within signed fixnums.
// local
func fpMul(a Field, b Field) Field {
	a0 := alVecRef(a, 0)
	a1 := alVecRef(a, 1)
	a2 := alVecRef(a, 2)
	a3 := alVecRef(a, 3)
	a4 := alVecRef(a, 4)
	a5 := alVecRef(a, 5)
	a6 := alVecRef(a, 6)
	a7 := alVecRef(a, 7)
	a8 := alVecRef(a, 8)
	a9 := alVecRef(a, 9)
	a10 := alVecRef(a, 10)
	a11 := alVecRef(a, 11)
	a12 := alVecRef(a, 12)
	a13 := alVecRef(a, 13)
	a14 := alVecRef(a, 14)
	b0 := alVecRef(b, 0)
	b1 := alVecRef(b, 1)
	b2 := alVecRef(b, 2)
	b3 := alVecRef(b, 3)
	b4 := alVecRef(b, 4)
	b5 := alVecRef(b, 5)
	b6 := alVecRef(b, 6)
	b7 := alVecRef(b, 7)
	b8 := alVecRef(b, 8)
	b9 := alVecRef(b, 9)
	b10 := alVecRef(b, 10)
	b11 := alVecRef(b, 11)
	b12 := alVecRef(b, 12)
	b13 := alVecRef(b, 13)
	b14 := alVecRef(b, 14)
	return fpReduce(
		alWrap((alWrap((a0 * b0)) + alWrap((19 * alWrap((alWrap((alWrap((alWrap((a1 * b14)) + alWrap((alWrap((a2 * b13)) + alWrap((a3 * b12)))))) + alWrap((alWrap((alWrap((a4 * b11)) + alWrap((a5 * b10)))) + alWrap((alWrap((a6 * b9)) + alWrap((a7 * b8)))))))) + alWrap((alWrap((alWrap((a8 * b7)) + alWrap((alWrap((a9 * b6)) + alWrap((a10 * b5)))))) + alWrap((alWrap((alWrap((a11 * b4)) + alWrap((a12 * b3)))) + alWrap((alWrap((a13 * b2)) + alWrap((a14 * b1)))))))))))))),
		alWrap((alWrap((alWrap((a0 * b1)) + alWrap((a1 * b0)))) + alWrap((19 * alWrap((alWrap((alWrap((alWrap((a2 * b14)) + alWrap((alWrap((a3 * b13)) + alWrap((a4 * b12)))))) + alWrap((alWrap((a5 * b11)) + alWrap((alWrap((a6 * b10)) + alWrap((a7 * b9)))))))) + alWrap((alWrap((alWrap((a8 * b8)) + alWrap((alWrap((a9 * b7)) + alWrap((a10 * b6)))))) + alWrap((alWrap((alWrap((a11 * b5)) + alWrap((a12 * b4)))) + alWrap((alWrap((a13 * b3)) + alWrap((a14 * b2)))))))))))))),
		alWrap((alWrap((alWrap((a0 * b2)) + alWrap((alWrap((a1 * b1)) + alWrap((a2 * b0)))))) + alWrap((19 * alWrap((alWrap((alWrap((alWrap((a3 * b14)) + alWrap((alWrap((a4 * b13)) + alWrap((a5 * b12)))))) + alWrap((alWrap((a6 * b11)) + alWrap((alWrap((a7 * b10)) + alWrap((a8 * b9)))))))) + alWrap((alWrap((alWrap((a9 * b8)) + alWrap((alWrap((a10 * b7)) + alWrap((a11 * b6)))))) + alWrap((alWrap((a12 * b5)) + alWrap((alWrap((a13 * b4)) + alWrap((a14 * b3)))))))))))))),
		alWrap((alWrap((alWrap((alWrap((a0 * b3)) + alWrap((a1 * b2)))) + alWrap((alWrap((a2 * b1)) + alWrap((a3 * b0)))))) + alWrap((19 * alWrap((alWrap((alWrap((alWrap((a4 * b14)) + alWrap((a5 * b13)))) + alWrap((alWrap((a6 * b12)) + alWrap((alWrap((a7 * b11)) + alWrap((a8 * b10)))))))) + alWrap((alWrap((alWrap((a9 * b9)) + alWrap((alWrap((a10 * b8)) + alWrap((a11 * b7)))))) + alWrap((alWrap((a12 * b6)) + alWrap((alWrap((a13 * b5)) + alWrap((a14 * b4)))))))))))))),
		alWrap((alWrap((alWrap((alWrap((a0 * b4)) + alWrap((a1 * b3)))) + alWrap((alWrap((a2 * b2)) + alWrap((alWrap((a3 * b1)) + alWrap((a4 * b0)))))))) + alWrap((19 * alWrap((alWrap((alWrap((alWrap((a5 * b14)) + alWrap((a6 * b13)))) + alWrap((alWrap((a7 * b12)) + alWrap((alWrap((a8 * b11)) + alWrap((a9 * b10)))))))) + alWrap((alWrap((alWrap((a10 * b9)) + alWrap((a11 * b8)))) + alWrap((alWrap((a12 * b7)) + alWrap((alWrap((a13 * b6)) + alWrap((a14 * b5)))))))))))))),
		alWrap((alWrap((alWrap((alWrap((a0 * b5)) + alWrap((alWrap((a1 * b4)) + alWrap((a2 * b3)))))) + alWrap((alWrap((a3 * b2)) + alWrap((alWrap((a4 * b1)) + alWrap((a5 * b0)))))))) + alWrap((19 * alWrap((alWrap((alWrap((alWrap((a6 * b14)) + alWrap((a7 * b13)))) + alWrap((alWrap((a8 * b12)) + alWrap((a9 * b11)))))) + alWrap((alWrap((alWrap((a10 * b10)) + alWrap((a11 * b9)))) + alWrap((alWrap((a12 * b8)) + alWrap((alWrap((a13 * b7)) + alWrap((a14 * b6)))))))))))))),
		alWrap((alWrap((alWrap((alWrap((a0 * b6)) + alWrap((alWrap((a1 * b5)) + alWrap((a2 * b4)))))) + alWrap((alWrap((alWrap((a3 * b3)) + alWrap((a4 * b2)))) + alWrap((alWrap((a5 * b1)) + alWrap((a6 * b0)))))))) + alWrap((19 * alWrap((alWrap((alWrap((alWrap((a7 * b14)) + alWrap((a8 * b13)))) + alWrap((alWrap((a9 * b12)) + alWrap((a10 * b11)))))) + alWrap((alWrap((alWrap((a11 * b10)) + alWrap((a12 * b9)))) + alWrap((alWrap((a13 * b8)) + alWrap((a14 * b7)))))))))))),
		alWrap((alWrap((alWrap((alWrap((alWrap((a0 * b7)) + alWrap((a1 * b6)))) + alWrap((alWrap((a2 * b5)) + alWrap((a3 * b4)))))) + alWrap((alWrap((alWrap((a4 * b3)) + alWrap((a5 * b2)))) + alWrap((alWrap((a6 * b1)) + alWrap((a7 * b0)))))))) + alWrap((19 * alWrap((alWrap((alWrap((a8 * b14)) + alWrap((alWrap((a9 * b13)) + alWrap((a10 * b12)))))) + alWrap((alWrap((alWrap((a11 * b11)) + alWrap((a12 * b10)))) + alWrap((alWrap((a13 * b9)) + alWrap((a14 * b8)))))))))))),
		alWrap((alWrap((alWrap((alWrap((alWrap((a0 * b8)) + alWrap((a1 * b7)))) + alWrap((alWrap((a2 * b6)) + alWrap((a3 * b5)))))) + alWrap((alWrap((alWrap((a4 * b4)) + alWrap((a5 * b3)))) + alWrap((alWrap((a6 * b2)) + alWrap((alWrap((a7 * b1)) + alWrap((a8 * b0)))))))))) + alWrap((19 * alWrap((alWrap((alWrap((a9 * b14)) + alWrap((alWrap((a10 * b13)) + alWrap((a11 * b12)))))) + alWrap((alWrap((a12 * b11)) + alWrap((alWrap((a13 * b10)) + alWrap((a14 * b9)))))))))))),
		alWrap((alWrap((alWrap((alWrap((alWrap((a0 * b9)) + alWrap((a1 * b8)))) + alWrap((alWrap((a2 * b7)) + alWrap((alWrap((a3 * b6)) + alWrap((a4 * b5)))))))) + alWrap((alWrap((alWrap((a5 * b4)) + alWrap((a6 * b3)))) + alWrap((alWrap((a7 * b2)) + alWrap((alWrap((a8 * b1)) + alWrap((a9 * b0)))))))))) + alWrap((19 * alWrap((alWrap((alWrap((a10 * b14)) + alWrap((a11 * b13)))) + alWrap((alWrap((a12 * b12)) + alWrap((alWrap((a13 * b11)) + alWrap((a14 * b10)))))))))))),
		alWrap((alWrap((alWrap((alWrap((alWrap((a0 * b10)) + alWrap((a1 * b9)))) + alWrap((alWrap((a2 * b8)) + alWrap((alWrap((a3 * b7)) + alWrap((a4 * b6)))))))) + alWrap((alWrap((alWrap((a5 * b5)) + alWrap((alWrap((a6 * b4)) + alWrap((a7 * b3)))))) + alWrap((alWrap((a8 * b2)) + alWrap((alWrap((a9 * b1)) + alWrap((a10 * b0)))))))))) + alWrap((19 * alWrap((alWrap((alWrap((a11 * b14)) + alWrap((a12 * b13)))) + alWrap((alWrap((a13 * b12)) + alWrap((a14 * b11)))))))))),
		alWrap((alWrap((alWrap((alWrap((alWrap((a0 * b11)) + alWrap((alWrap((a1 * b10)) + alWrap((a2 * b9)))))) + alWrap((alWrap((a3 * b8)) + alWrap((alWrap((a4 * b7)) + alWrap((a5 * b6)))))))) + alWrap((alWrap((alWrap((a6 * b5)) + alWrap((alWrap((a7 * b4)) + alWrap((a8 * b3)))))) + alWrap((alWrap((a9 * b2)) + alWrap((alWrap((a10 * b1)) + alWrap((a11 * b0)))))))))) + alWrap((19 * alWrap((alWrap((a12 * b14)) + alWrap((alWrap((a13 * b13)) + alWrap((a14 * b12)))))))))),
		alWrap((alWrap((alWrap((alWrap((alWrap((a0 * b12)) + alWrap((alWrap((a1 * b11)) + alWrap((a2 * b10)))))) + alWrap((alWrap((a3 * b9)) + alWrap((alWrap((a4 * b8)) + alWrap((a5 * b7)))))))) + alWrap((alWrap((alWrap((a6 * b6)) + alWrap((alWrap((a7 * b5)) + alWrap((a8 * b4)))))) + alWrap((alWrap((alWrap((a9 * b3)) + alWrap((a10 * b2)))) + alWrap((alWrap((a11 * b1)) + alWrap((a12 * b0)))))))))) + alWrap((19 * alWrap((alWrap((a13 * b14)) + alWrap((a14 * b13)))))))),
		alWrap((alWrap((alWrap((alWrap((alWrap((a0 * b13)) + alWrap((alWrap((a1 * b12)) + alWrap((a2 * b11)))))) + alWrap((alWrap((alWrap((a3 * b10)) + alWrap((a4 * b9)))) + alWrap((alWrap((a5 * b8)) + alWrap((a6 * b7)))))))) + alWrap((alWrap((alWrap((a7 * b6)) + alWrap((alWrap((a8 * b5)) + alWrap((a9 * b4)))))) + alWrap((alWrap((alWrap((a10 * b3)) + alWrap((a11 * b2)))) + alWrap((alWrap((a12 * b1)) + alWrap((a13 * b0)))))))))) + alWrap((19 * alWrap((a14 * b14)))))),
		alWrap((alWrap((alWrap((alWrap((a0 * b14)) + alWrap((alWrap((a1 * b13)) + alWrap((a2 * b12)))))) + alWrap((alWrap((alWrap((a3 * b11)) + alWrap((a4 * b10)))) + alWrap((alWrap((a5 * b9)) + alWrap((a6 * b8)))))))) + alWrap((alWrap((alWrap((alWrap((a7 * b7)) + alWrap((a8 * b6)))) + alWrap((alWrap((a9 * b5)) + alWrap((a10 * b4)))))) + alWrap((alWrap((alWrap((a11 * b3)) + alWrap((a12 * b2)))) + alWrap((alWrap((a13 * b1)) + alWrap((a14 * b0)))))))))),
	)
}

// Multiply by the public Montgomery coefficient without a full convolution.
// local
func fpScale(a Field, k int64) Field {
	return fpReduce(
		alWrap((k * alVecRef(a, 0))),
		alWrap((k * alVecRef(a, 1))),
		alWrap((k * alVecRef(a, 2))),
		alWrap((k * alVecRef(a, 3))),
		alWrap((k * alVecRef(a, 4))),
		alWrap((k * alVecRef(a, 5))),
		alWrap((k * alVecRef(a, 6))),
		alWrap((k * alVecRef(a, 7))),
		alWrap((k * alVecRef(a, 8))),
		alWrap((k * alVecRef(a, 9))),
		alWrap((k * alVecRef(a, 10))),
		alWrap((k * alVecRef(a, 11))),
		alWrap((k * alVecRef(a, 12))),
		alWrap((k * alVecRef(a, 13))),
		alWrap((k * alVecRef(a, 14))),
	)
}

// Build the public field constants smaller than one limb.
// local
func fpSmall(x int64) Field {
	return alPut(i64VecMake(15, 0), 0, x)
}

// Load successive 17-bit little-endian digits, ignoring bit 255.
// local
func fpLoad(s string, i int64, v []int64 /* len=15 */) Field {
	if (i == 15) {
		return v
	} else {
		bit := alWrap((i * 17))
		off := alShr(bit, 3)
		x := (alAt(s, off) | (alWrap(alShl(alAt(s, alWrap((off + 1))), 8)) | alWrap(alShl(alAt(s, alWrap((off + 2))), 16))))
		var v_2 []int64 /* len=15 */ = alPut(v, i, (alShr(x, (bit & 7)) & 131071))
		return fpLoad(s, alWrap((i + 1)), v_2)
	}
}

// Evaluate whether every limb above limb zero is all ones, without early exits.
// local
func fpHighDifference(v Field, i int64, d int64) int64 {
	if (i == 15) {
		return d
	} else {
		return fpHighDifference(v, alWrap((i + 1)), (d | (alVecRef(v, i) ^ 131071)))
	}
}

// Serialize the field value one byte at a time; the subtraction mask selects v or v-p.
// local
func fpStore(v Field, low int64, highMask int64, i int64, acc []string) string {
	if (i < 0) {
		return bytesConcat(acc)
	} else {
		bit := alWrap((i * 8))
		j := alWrap(alDiv(bit, 17))
		shift := alMod(bit, 17)
		a := func() any { if (j == 0) { return low }; return (highMask & alVecRef(v, j)) }()
		b := func() any { if (j == 14) { return 0 }; return (highMask & alVecRef(v, alWrap((j + 1)))) }()
		x := (a | alWrap(alShl(b, 17)))
		return fpStore(v, low, highMask, alWrap((i - 1)), alCons(bytesByte(alShr(x, shift)), acc))
	}
}

// Canonicalize [0, 2^255) by subtracting p precisely when all high limbs are full and low >= p mod 2^17.
// local
func fpToBytes(v Field) string {
	lo := alVecRef(v, 0)
	subMask := (alShr(alWrap((fpHighDifference(v, 1, 0) - 1)), 17) & alWrap((-(alShr(alWrap((lo + 19)), 17)))))
	low := alWrap((lo - (subMask & 131053)))
	return fpStore(v, low, (subMask ^ -1), 31, nil)
}

// Public curve-point validation compares canonical field encodings.
// local
func fpEq(a Field, b Field) bool {
	return alEqual(fpToBytes(a), fpToBytes(b))
}

// One limb of a masked coordinate selection.
// local
func fpSelectLimb(a Field, b Field, mask int64, i int64) int64 {
	x := alVecRef(a, i)
	return (x ^ (mask & (x ^ alVecRef(b, i))))
}

// Keep the first coordinate for bit zero or the second for bit one, with a mask rather than a branch on
// an X25519 scalar bit.
// local
func fpSelect(a Field, b Field, bit int64) Field {
	mask := alWrap((-bit))
	var r []int64 /* len=15 */ = alVecFromList([]any{
		fpSelectLimb(a, b, mask, 0),
		fpSelectLimb(a, b, mask, 1),
		fpSelectLimb(a, b, mask, 2),
		fpSelectLimb(a, b, mask, 3),
		fpSelectLimb(a, b, mask, 4),
		fpSelectLimb(a, b, mask, 5),
		fpSelectLimb(a, b, mask, 6),
		fpSelectLimb(a, b, mask, 7),
		fpSelectLimb(a, b, mask, 8),
		fpSelectLimb(a, b, mask, 9),
		fpSelectLimb(a, b, mask, 10),
		fpSelectLimb(a, b, mask, 11),
		fpSelectLimb(a, b, mask, 12),
		fpSelectLimb(a, b, mask, 13),
		fpSelectLimb(a, b, mask, 14),
	})
	return r
}

// Square in radix 2^17. Off-diagonal terms occur twice; terms beyond limb 14 fold by 19.
// The access pattern is fixed and the coefficient bound matches fp-mul.
// local
func fpSquare(a Field) Field {
	a0 := alVecRef(a, 0)
	a1 := alVecRef(a, 1)
	a2 := alVecRef(a, 2)
	a3 := alVecRef(a, 3)
	a4 := alVecRef(a, 4)
	a5 := alVecRef(a, 5)
	a6 := alVecRef(a, 6)
	a7 := alVecRef(a, 7)
	a8 := alVecRef(a, 8)
	a9 := alVecRef(a, 9)
	a10 := alVecRef(a, 10)
	a11 := alVecRef(a, 11)
	a12 := alVecRef(a, 12)
	a13 := alVecRef(a, 13)
	a14 := alVecRef(a, 14)
	return fpReduce(
		alWrap((alWrap((a0 * a0)) + alWrap((38 * alWrap((alWrap((alWrap((a1 * a14)) + alWrap((alWrap((a2 * a13)) + alWrap((a3 * a12)))))) + alWrap((alWrap((alWrap((a4 * a11)) + alWrap((a5 * a10)))) + alWrap((alWrap((a6 * a9)) + alWrap((a7 * a8)))))))))))),
		alWrap((alWrap((2 * alWrap((a0 * a1)))) + alWrap((alWrap((19 * alWrap((a8 * a8)))) + alWrap((38 * alWrap((alWrap((alWrap((a2 * a14)) + alWrap((alWrap((a3 * a13)) + alWrap((a4 * a12)))))) + alWrap((alWrap((a5 * a11)) + alWrap((alWrap((a6 * a10)) + alWrap((a7 * a9)))))))))))))),
		alWrap((alWrap((a1 * a1)) + alWrap((alWrap((2 * alWrap((a0 * a2)))) + alWrap((38 * alWrap((alWrap((alWrap((a3 * a14)) + alWrap((alWrap((a4 * a13)) + alWrap((a5 * a12)))))) + alWrap((alWrap((a6 * a11)) + alWrap((alWrap((a7 * a10)) + alWrap((a8 * a9)))))))))))))),
		alWrap((alWrap((2 * alWrap((alWrap((a0 * a3)) + alWrap((a1 * a2)))))) + alWrap((alWrap((19 * alWrap((a9 * a9)))) + alWrap((38 * alWrap((alWrap((alWrap((a4 * a14)) + alWrap((a5 * a13)))) + alWrap((alWrap((a6 * a12)) + alWrap((alWrap((a7 * a11)) + alWrap((a8 * a10)))))))))))))),
		alWrap((alWrap((a2 * a2)) + alWrap((alWrap((2 * alWrap((alWrap((a0 * a4)) + alWrap((a1 * a3)))))) + alWrap((38 * alWrap((alWrap((alWrap((a5 * a14)) + alWrap((a6 * a13)))) + alWrap((alWrap((a7 * a12)) + alWrap((alWrap((a8 * a11)) + alWrap((a9 * a10)))))))))))))),
		alWrap((alWrap((2 * alWrap((alWrap((a0 * a5)) + alWrap((alWrap((a1 * a4)) + alWrap((a2 * a3)))))))) + alWrap((alWrap((19 * alWrap((a10 * a10)))) + alWrap((38 * alWrap((alWrap((alWrap((a6 * a14)) + alWrap((a7 * a13)))) + alWrap((alWrap((a8 * a12)) + alWrap((a9 * a11)))))))))))),
		alWrap((alWrap((a3 * a3)) + alWrap((alWrap((2 * alWrap((alWrap((a0 * a6)) + alWrap((alWrap((a1 * a5)) + alWrap((a2 * a4)))))))) + alWrap((38 * alWrap((alWrap((alWrap((a7 * a14)) + alWrap((a8 * a13)))) + alWrap((alWrap((a9 * a12)) + alWrap((a10 * a11)))))))))))),
		alWrap((alWrap((2 * alWrap((alWrap((alWrap((a0 * a7)) + alWrap((a1 * a6)))) + alWrap((alWrap((a2 * a5)) + alWrap((a3 * a4)))))))) + alWrap((alWrap((19 * alWrap((a11 * a11)))) + alWrap((38 * alWrap((alWrap((a8 * a14)) + alWrap((alWrap((a9 * a13)) + alWrap((a10 * a12)))))))))))),
		alWrap((alWrap((a4 * a4)) + alWrap((alWrap((2 * alWrap((alWrap((alWrap((a0 * a8)) + alWrap((a1 * a7)))) + alWrap((alWrap((a2 * a6)) + alWrap((a3 * a5)))))))) + alWrap((38 * alWrap((alWrap((a9 * a14)) + alWrap((alWrap((a10 * a13)) + alWrap((a11 * a12)))))))))))),
		alWrap((alWrap((2 * alWrap((alWrap((alWrap((a0 * a9)) + alWrap((a1 * a8)))) + alWrap((alWrap((a2 * a7)) + alWrap((alWrap((a3 * a6)) + alWrap((a4 * a5)))))))))) + alWrap((alWrap((19 * alWrap((a12 * a12)))) + alWrap((38 * alWrap((alWrap((a10 * a14)) + alWrap((a11 * a13)))))))))),
		alWrap((alWrap((a5 * a5)) + alWrap((alWrap((2 * alWrap((alWrap((alWrap((a0 * a10)) + alWrap((a1 * a9)))) + alWrap((alWrap((a2 * a8)) + alWrap((alWrap((a3 * a7)) + alWrap((a4 * a6)))))))))) + alWrap((38 * alWrap((alWrap((a11 * a14)) + alWrap((a12 * a13)))))))))),
		alWrap((alWrap((2 * alWrap((alWrap((alWrap((a0 * a11)) + alWrap((alWrap((a1 * a10)) + alWrap((a2 * a9)))))) + alWrap((alWrap((a3 * a8)) + alWrap((alWrap((a4 * a7)) + alWrap((a5 * a6)))))))))) + alWrap((alWrap((19 * alWrap((a13 * a13)))) + alWrap((38 * alWrap((a12 * a14)))))))),
		alWrap((alWrap((a6 * a6)) + alWrap((alWrap((2 * alWrap((alWrap((alWrap((a0 * a12)) + alWrap((alWrap((a1 * a11)) + alWrap((a2 * a10)))))) + alWrap((alWrap((a3 * a9)) + alWrap((alWrap((a4 * a8)) + alWrap((a5 * a7)))))))))) + alWrap((38 * alWrap((a13 * a14)))))))),
		alWrap((alWrap((2 * alWrap((alWrap((alWrap((a0 * a13)) + alWrap((alWrap((a1 * a12)) + alWrap((a2 * a11)))))) + alWrap((alWrap((alWrap((a3 * a10)) + alWrap((a4 * a9)))) + alWrap((alWrap((a5 * a8)) + alWrap((a6 * a7)))))))))) + alWrap((19 * alWrap((a14 * a14)))))),
		alWrap((alWrap((a7 * a7)) + alWrap((2 * alWrap((alWrap((alWrap((a0 * a14)) + alWrap((alWrap((a1 * a13)) + alWrap((a2 * a12)))))) + alWrap((alWrap((alWrap((a3 * a11)) + alWrap((a4 * a10)))) + alWrap((alWrap((a5 * a9)) + alWrap((a6 * a8)))))))))))),
	)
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

// Read a scalar bit directly from a byte rather than repeatedly dividing a BigInt.
// local
func scalarBit(s string, i int64) int64 {
	return (alShr(alAt(s, alShr(i, 3)), (i & 7)) & 1)
}

// Clear the low three bits and top bit, then set bit 254 (RFC 7748).
// local
func x25519ClampScalar(k string) string {
	return alCat(bytesByte((alAt(k, 0) & 248)), alSub(k, 1, 31), bytesByte(((alAt(k, 31) & 127) | 64)))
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
		coord := fpLoad(u, 0, i64VecMake(15, 0))
		return x25519Ladder(x25519ClampScalar(k), coord, 254, fpSmall(1), fpSmall(0), coord, fpSmall(1), 0)
	}
}

// X25519 base-point multiplication (u = 9).
func x25519Base(k string) string {
	base9 := alCat(bytesByte(9), zeroBytes(31))
	return x25519Scalarmult(k, base9)
}

// XOR the 64 bytes at data[off..off+64) with the keystream block for counter ctr. All twenty rounds
// are unrolled directly in locals (zero defmacro overhead) so the state stays in registers/frame.
// local
func chacha20Xor64(key string, ctr int64, nonce string, data string, off int64) string {
	k0 := bytesU32At(key, 0)
	k1 := bytesU32At(key, 4)
	k2 := bytesU32At(key, 8)
	k3 := bytesU32At(key, 12)
	k4 := bytesU32At(key, 16)
	k5 := bytesU32At(key, 20)
	k6 := bytesU32At(key, 24)
	k7 := bytesU32At(key, 28)
	n0 := bytesU32At(nonce, 0)
	n1 := bytesU32At(nonce, 4)
	n2 := bytesU32At(nonce, 8)
	x0 := 1634760805
	x1 := 857760878
	x2 := 2036477234
	x3 := 1797285236
	x4 := k0
	x5 := k1
	x6 := k2
	x7 := k3
	x8 := k4
	x9 := k5
	x10 := k6
	x11 := k7
	x12 := ctr
	x13 := n0
	x14 := n1
	x15 := n2
	x0_2 := (alWrap((x0 + x4)) & 4294967295)
	x12_2 := (x12 ^ x0_2)
	x12_3 := ((alWrap(alShl(x12_2, 16)) | alShr(x12_2, 16)) & 4294967295)
	x8_2 := (alWrap((x8 + x12_3)) & 4294967295)
	x4_2 := (x4 ^ x8_2)
	x4_3 := ((alWrap(alShl(x4_2, 12)) | alShr(x4_2, 20)) & 4294967295)
	x0_3 := (alWrap((x0_2 + x4_3)) & 4294967295)
	x12_4 := (x12_3 ^ x0_3)
	x12_5 := ((alWrap(alShl(x12_4, 8)) | alShr(x12_4, 24)) & 4294967295)
	x8_3 := (alWrap((x8_2 + x12_5)) & 4294967295)
	x4_4 := (x4_3 ^ x8_3)
	x4_5 := ((alWrap(alShl(x4_4, 7)) | alShr(x4_4, 25)) & 4294967295)
	x1_2 := (alWrap((x1 + x5)) & 4294967295)
	x13_2 := (x13 ^ x1_2)
	x13_3 := ((alWrap(alShl(x13_2, 16)) | alShr(x13_2, 16)) & 4294967295)
	x9_2 := (alWrap((x9 + x13_3)) & 4294967295)
	x5_2 := (x5 ^ x9_2)
	x5_3 := ((alWrap(alShl(x5_2, 12)) | alShr(x5_2, 20)) & 4294967295)
	x1_3 := (alWrap((x1_2 + x5_3)) & 4294967295)
	x13_4 := (x13_3 ^ x1_3)
	x13_5 := ((alWrap(alShl(x13_4, 8)) | alShr(x13_4, 24)) & 4294967295)
	x9_3 := (alWrap((x9_2 + x13_5)) & 4294967295)
	x5_4 := (x5_3 ^ x9_3)
	x5_5 := ((alWrap(alShl(x5_4, 7)) | alShr(x5_4, 25)) & 4294967295)
	x2_2 := (alWrap((x2 + x6)) & 4294967295)
	x14_2 := (x14 ^ x2_2)
	x14_3 := ((alWrap(alShl(x14_2, 16)) | alShr(x14_2, 16)) & 4294967295)
	x10_2 := (alWrap((x10 + x14_3)) & 4294967295)
	x6_2 := (x6 ^ x10_2)
	x6_3 := ((alWrap(alShl(x6_2, 12)) | alShr(x6_2, 20)) & 4294967295)
	x2_3 := (alWrap((x2_2 + x6_3)) & 4294967295)
	x14_4 := (x14_3 ^ x2_3)
	x14_5 := ((alWrap(alShl(x14_4, 8)) | alShr(x14_4, 24)) & 4294967295)
	x10_3 := (alWrap((x10_2 + x14_5)) & 4294967295)
	x6_4 := (x6_3 ^ x10_3)
	x6_5 := ((alWrap(alShl(x6_4, 7)) | alShr(x6_4, 25)) & 4294967295)
	x3_2 := (alWrap((x3 + x7)) & 4294967295)
	x15_2 := (x15 ^ x3_2)
	x15_3 := ((alWrap(alShl(x15_2, 16)) | alShr(x15_2, 16)) & 4294967295)
	x11_2 := (alWrap((x11 + x15_3)) & 4294967295)
	x7_2 := (x7 ^ x11_2)
	x7_3 := ((alWrap(alShl(x7_2, 12)) | alShr(x7_2, 20)) & 4294967295)
	x3_3 := (alWrap((x3_2 + x7_3)) & 4294967295)
	x15_4 := (x15_3 ^ x3_3)
	x15_5 := ((alWrap(alShl(x15_4, 8)) | alShr(x15_4, 24)) & 4294967295)
	x11_3 := (alWrap((x11_2 + x15_5)) & 4294967295)
	x7_4 := (x7_3 ^ x11_3)
	x7_5 := ((alWrap(alShl(x7_4, 7)) | alShr(x7_4, 25)) & 4294967295)
	x0_4 := (alWrap((x0_3 + x5_5)) & 4294967295)
	x15_6 := (x15_5 ^ x0_4)
	x15_7 := ((alWrap(alShl(x15_6, 16)) | alShr(x15_6, 16)) & 4294967295)
	x10_4 := (alWrap((x10_3 + x15_7)) & 4294967295)
	x5_6 := (x5_5 ^ x10_4)
	x5_7 := ((alWrap(alShl(x5_6, 12)) | alShr(x5_6, 20)) & 4294967295)
	x0_5 := (alWrap((x0_4 + x5_7)) & 4294967295)
	x15_8 := (x15_7 ^ x0_5)
	x15_9 := ((alWrap(alShl(x15_8, 8)) | alShr(x15_8, 24)) & 4294967295)
	x10_5 := (alWrap((x10_4 + x15_9)) & 4294967295)
	x5_8 := (x5_7 ^ x10_5)
	x5_9 := ((alWrap(alShl(x5_8, 7)) | alShr(x5_8, 25)) & 4294967295)
	x1_4 := (alWrap((x1_3 + x6_5)) & 4294967295)
	x12_6 := (x12_5 ^ x1_4)
	x12_7 := ((alWrap(alShl(x12_6, 16)) | alShr(x12_6, 16)) & 4294967295)
	x11_4 := (alWrap((x11_3 + x12_7)) & 4294967295)
	x6_6 := (x6_5 ^ x11_4)
	x6_7 := ((alWrap(alShl(x6_6, 12)) | alShr(x6_6, 20)) & 4294967295)
	x1_5 := (alWrap((x1_4 + x6_7)) & 4294967295)
	x12_8 := (x12_7 ^ x1_5)
	x12_9 := ((alWrap(alShl(x12_8, 8)) | alShr(x12_8, 24)) & 4294967295)
	x11_5 := (alWrap((x11_4 + x12_9)) & 4294967295)
	x6_8 := (x6_7 ^ x11_5)
	x6_9 := ((alWrap(alShl(x6_8, 7)) | alShr(x6_8, 25)) & 4294967295)
	x2_4 := (alWrap((x2_3 + x7_5)) & 4294967295)
	x13_6 := (x13_5 ^ x2_4)
	x13_7 := ((alWrap(alShl(x13_6, 16)) | alShr(x13_6, 16)) & 4294967295)
	x8_4 := (alWrap((x8_3 + x13_7)) & 4294967295)
	x7_6 := (x7_5 ^ x8_4)
	x7_7 := ((alWrap(alShl(x7_6, 12)) | alShr(x7_6, 20)) & 4294967295)
	x2_5 := (alWrap((x2_4 + x7_7)) & 4294967295)
	x13_8 := (x13_7 ^ x2_5)
	x13_9 := ((alWrap(alShl(x13_8, 8)) | alShr(x13_8, 24)) & 4294967295)
	x8_5 := (alWrap((x8_4 + x13_9)) & 4294967295)
	x7_8 := (x7_7 ^ x8_5)
	x7_9 := ((alWrap(alShl(x7_8, 7)) | alShr(x7_8, 25)) & 4294967295)
	x3_4 := (alWrap((x3_3 + x4_5)) & 4294967295)
	x14_6 := (x14_5 ^ x3_4)
	x14_7 := ((alWrap(alShl(x14_6, 16)) | alShr(x14_6, 16)) & 4294967295)
	x9_4 := (alWrap((x9_3 + x14_7)) & 4294967295)
	x4_6 := (x4_5 ^ x9_4)
	x4_7 := ((alWrap(alShl(x4_6, 12)) | alShr(x4_6, 20)) & 4294967295)
	x3_5 := (alWrap((x3_4 + x4_7)) & 4294967295)
	x14_8 := (x14_7 ^ x3_5)
	x14_9 := ((alWrap(alShl(x14_8, 8)) | alShr(x14_8, 24)) & 4294967295)
	x9_5 := (alWrap((x9_4 + x14_9)) & 4294967295)
	x4_8 := (x4_7 ^ x9_5)
	x4_9 := ((alWrap(alShl(x4_8, 7)) | alShr(x4_8, 25)) & 4294967295)
	x0_6 := (alWrap((x0_5 + x4_9)) & 4294967295)
	x12_10 := (x12_9 ^ x0_6)
	x12_11 := ((alWrap(alShl(x12_10, 16)) | alShr(x12_10, 16)) & 4294967295)
	x8_6 := (alWrap((x8_5 + x12_11)) & 4294967295)
	x4_10 := (x4_9 ^ x8_6)
	x4_11 := ((alWrap(alShl(x4_10, 12)) | alShr(x4_10, 20)) & 4294967295)
	x0_7 := (alWrap((x0_6 + x4_11)) & 4294967295)
	x12_12 := (x12_11 ^ x0_7)
	x12_13 := ((alWrap(alShl(x12_12, 8)) | alShr(x12_12, 24)) & 4294967295)
	x8_7 := (alWrap((x8_6 + x12_13)) & 4294967295)
	x4_12 := (x4_11 ^ x8_7)
	x4_13 := ((alWrap(alShl(x4_12, 7)) | alShr(x4_12, 25)) & 4294967295)
	x1_6 := (alWrap((x1_5 + x5_9)) & 4294967295)
	x13_10 := (x13_9 ^ x1_6)
	x13_11 := ((alWrap(alShl(x13_10, 16)) | alShr(x13_10, 16)) & 4294967295)
	x9_6 := (alWrap((x9_5 + x13_11)) & 4294967295)
	x5_10 := (x5_9 ^ x9_6)
	x5_11 := ((alWrap(alShl(x5_10, 12)) | alShr(x5_10, 20)) & 4294967295)
	x1_7 := (alWrap((x1_6 + x5_11)) & 4294967295)
	x13_12 := (x13_11 ^ x1_7)
	x13_13 := ((alWrap(alShl(x13_12, 8)) | alShr(x13_12, 24)) & 4294967295)
	x9_7 := (alWrap((x9_6 + x13_13)) & 4294967295)
	x5_12 := (x5_11 ^ x9_7)
	x5_13 := ((alWrap(alShl(x5_12, 7)) | alShr(x5_12, 25)) & 4294967295)
	x2_6 := (alWrap((x2_5 + x6_9)) & 4294967295)
	x14_10 := (x14_9 ^ x2_6)
	x14_11 := ((alWrap(alShl(x14_10, 16)) | alShr(x14_10, 16)) & 4294967295)
	x10_6 := (alWrap((x10_5 + x14_11)) & 4294967295)
	x6_10 := (x6_9 ^ x10_6)
	x6_11 := ((alWrap(alShl(x6_10, 12)) | alShr(x6_10, 20)) & 4294967295)
	x2_7 := (alWrap((x2_6 + x6_11)) & 4294967295)
	x14_12 := (x14_11 ^ x2_7)
	x14_13 := ((alWrap(alShl(x14_12, 8)) | alShr(x14_12, 24)) & 4294967295)
	x10_7 := (alWrap((x10_6 + x14_13)) & 4294967295)
	x6_12 := (x6_11 ^ x10_7)
	x6_13 := ((alWrap(alShl(x6_12, 7)) | alShr(x6_12, 25)) & 4294967295)
	x3_6 := (alWrap((x3_5 + x7_9)) & 4294967295)
	x15_10 := (x15_9 ^ x3_6)
	x15_11 := ((alWrap(alShl(x15_10, 16)) | alShr(x15_10, 16)) & 4294967295)
	x11_6 := (alWrap((x11_5 + x15_11)) & 4294967295)
	x7_10 := (x7_9 ^ x11_6)
	x7_11 := ((alWrap(alShl(x7_10, 12)) | alShr(x7_10, 20)) & 4294967295)
	x3_7 := (alWrap((x3_6 + x7_11)) & 4294967295)
	x15_12 := (x15_11 ^ x3_7)
	x15_13 := ((alWrap(alShl(x15_12, 8)) | alShr(x15_12, 24)) & 4294967295)
	x11_7 := (alWrap((x11_6 + x15_13)) & 4294967295)
	x7_12 := (x7_11 ^ x11_7)
	x7_13 := ((alWrap(alShl(x7_12, 7)) | alShr(x7_12, 25)) & 4294967295)
	x0_8 := (alWrap((x0_7 + x5_13)) & 4294967295)
	x15_14 := (x15_13 ^ x0_8)
	x15_15 := ((alWrap(alShl(x15_14, 16)) | alShr(x15_14, 16)) & 4294967295)
	x10_8 := (alWrap((x10_7 + x15_15)) & 4294967295)
	x5_14 := (x5_13 ^ x10_8)
	x5_15 := ((alWrap(alShl(x5_14, 12)) | alShr(x5_14, 20)) & 4294967295)
	x0_9 := (alWrap((x0_8 + x5_15)) & 4294967295)
	x15_16 := (x15_15 ^ x0_9)
	x15_17 := ((alWrap(alShl(x15_16, 8)) | alShr(x15_16, 24)) & 4294967295)
	x10_9 := (alWrap((x10_8 + x15_17)) & 4294967295)
	x5_16 := (x5_15 ^ x10_9)
	x5_17 := ((alWrap(alShl(x5_16, 7)) | alShr(x5_16, 25)) & 4294967295)
	x1_8 := (alWrap((x1_7 + x6_13)) & 4294967295)
	x12_14 := (x12_13 ^ x1_8)
	x12_15 := ((alWrap(alShl(x12_14, 16)) | alShr(x12_14, 16)) & 4294967295)
	x11_8 := (alWrap((x11_7 + x12_15)) & 4294967295)
	x6_14 := (x6_13 ^ x11_8)
	x6_15 := ((alWrap(alShl(x6_14, 12)) | alShr(x6_14, 20)) & 4294967295)
	x1_9 := (alWrap((x1_8 + x6_15)) & 4294967295)
	x12_16 := (x12_15 ^ x1_9)
	x12_17 := ((alWrap(alShl(x12_16, 8)) | alShr(x12_16, 24)) & 4294967295)
	x11_9 := (alWrap((x11_8 + x12_17)) & 4294967295)
	x6_16 := (x6_15 ^ x11_9)
	x6_17 := ((alWrap(alShl(x6_16, 7)) | alShr(x6_16, 25)) & 4294967295)
	x2_8 := (alWrap((x2_7 + x7_13)) & 4294967295)
	x13_14 := (x13_13 ^ x2_8)
	x13_15 := ((alWrap(alShl(x13_14, 16)) | alShr(x13_14, 16)) & 4294967295)
	x8_8 := (alWrap((x8_7 + x13_15)) & 4294967295)
	x7_14 := (x7_13 ^ x8_8)
	x7_15 := ((alWrap(alShl(x7_14, 12)) | alShr(x7_14, 20)) & 4294967295)
	x2_9 := (alWrap((x2_8 + x7_15)) & 4294967295)
	x13_16 := (x13_15 ^ x2_9)
	x13_17 := ((alWrap(alShl(x13_16, 8)) | alShr(x13_16, 24)) & 4294967295)
	x8_9 := (alWrap((x8_8 + x13_17)) & 4294967295)
	x7_16 := (x7_15 ^ x8_9)
	x7_17 := ((alWrap(alShl(x7_16, 7)) | alShr(x7_16, 25)) & 4294967295)
	x3_8 := (alWrap((x3_7 + x4_13)) & 4294967295)
	x14_14 := (x14_13 ^ x3_8)
	x14_15 := ((alWrap(alShl(x14_14, 16)) | alShr(x14_14, 16)) & 4294967295)
	x9_8 := (alWrap((x9_7 + x14_15)) & 4294967295)
	x4_14 := (x4_13 ^ x9_8)
	x4_15 := ((alWrap(alShl(x4_14, 12)) | alShr(x4_14, 20)) & 4294967295)
	x3_9 := (alWrap((x3_8 + x4_15)) & 4294967295)
	x14_16 := (x14_15 ^ x3_9)
	x14_17 := ((alWrap(alShl(x14_16, 8)) | alShr(x14_16, 24)) & 4294967295)
	x9_9 := (alWrap((x9_8 + x14_17)) & 4294967295)
	x4_16 := (x4_15 ^ x9_9)
	x4_17 := ((alWrap(alShl(x4_16, 7)) | alShr(x4_16, 25)) & 4294967295)
	x0_10 := (alWrap((x0_9 + x4_17)) & 4294967295)
	x12_18 := (x12_17 ^ x0_10)
	x12_19 := ((alWrap(alShl(x12_18, 16)) | alShr(x12_18, 16)) & 4294967295)
	x8_10 := (alWrap((x8_9 + x12_19)) & 4294967295)
	x4_18 := (x4_17 ^ x8_10)
	x4_19 := ((alWrap(alShl(x4_18, 12)) | alShr(x4_18, 20)) & 4294967295)
	x0_11 := (alWrap((x0_10 + x4_19)) & 4294967295)
	x12_20 := (x12_19 ^ x0_11)
	x12_21 := ((alWrap(alShl(x12_20, 8)) | alShr(x12_20, 24)) & 4294967295)
	x8_11 := (alWrap((x8_10 + x12_21)) & 4294967295)
	x4_20 := (x4_19 ^ x8_11)
	x4_21 := ((alWrap(alShl(x4_20, 7)) | alShr(x4_20, 25)) & 4294967295)
	x1_10 := (alWrap((x1_9 + x5_17)) & 4294967295)
	x13_18 := (x13_17 ^ x1_10)
	x13_19 := ((alWrap(alShl(x13_18, 16)) | alShr(x13_18, 16)) & 4294967295)
	x9_10 := (alWrap((x9_9 + x13_19)) & 4294967295)
	x5_18 := (x5_17 ^ x9_10)
	x5_19 := ((alWrap(alShl(x5_18, 12)) | alShr(x5_18, 20)) & 4294967295)
	x1_11 := (alWrap((x1_10 + x5_19)) & 4294967295)
	x13_20 := (x13_19 ^ x1_11)
	x13_21 := ((alWrap(alShl(x13_20, 8)) | alShr(x13_20, 24)) & 4294967295)
	x9_11 := (alWrap((x9_10 + x13_21)) & 4294967295)
	x5_20 := (x5_19 ^ x9_11)
	x5_21 := ((alWrap(alShl(x5_20, 7)) | alShr(x5_20, 25)) & 4294967295)
	x2_10 := (alWrap((x2_9 + x6_17)) & 4294967295)
	x14_18 := (x14_17 ^ x2_10)
	x14_19 := ((alWrap(alShl(x14_18, 16)) | alShr(x14_18, 16)) & 4294967295)
	x10_10 := (alWrap((x10_9 + x14_19)) & 4294967295)
	x6_18 := (x6_17 ^ x10_10)
	x6_19 := ((alWrap(alShl(x6_18, 12)) | alShr(x6_18, 20)) & 4294967295)
	x2_11 := (alWrap((x2_10 + x6_19)) & 4294967295)
	x14_20 := (x14_19 ^ x2_11)
	x14_21 := ((alWrap(alShl(x14_20, 8)) | alShr(x14_20, 24)) & 4294967295)
	x10_11 := (alWrap((x10_10 + x14_21)) & 4294967295)
	x6_20 := (x6_19 ^ x10_11)
	x6_21 := ((alWrap(alShl(x6_20, 7)) | alShr(x6_20, 25)) & 4294967295)
	x3_10 := (alWrap((x3_9 + x7_17)) & 4294967295)
	x15_18 := (x15_17 ^ x3_10)
	x15_19 := ((alWrap(alShl(x15_18, 16)) | alShr(x15_18, 16)) & 4294967295)
	x11_10 := (alWrap((x11_9 + x15_19)) & 4294967295)
	x7_18 := (x7_17 ^ x11_10)
	x7_19 := ((alWrap(alShl(x7_18, 12)) | alShr(x7_18, 20)) & 4294967295)
	x3_11 := (alWrap((x3_10 + x7_19)) & 4294967295)
	x15_20 := (x15_19 ^ x3_11)
	x15_21 := ((alWrap(alShl(x15_20, 8)) | alShr(x15_20, 24)) & 4294967295)
	x11_11 := (alWrap((x11_10 + x15_21)) & 4294967295)
	x7_20 := (x7_19 ^ x11_11)
	x7_21 := ((alWrap(alShl(x7_20, 7)) | alShr(x7_20, 25)) & 4294967295)
	x0_12 := (alWrap((x0_11 + x5_21)) & 4294967295)
	x15_22 := (x15_21 ^ x0_12)
	x15_23 := ((alWrap(alShl(x15_22, 16)) | alShr(x15_22, 16)) & 4294967295)
	x10_12 := (alWrap((x10_11 + x15_23)) & 4294967295)
	x5_22 := (x5_21 ^ x10_12)
	x5_23 := ((alWrap(alShl(x5_22, 12)) | alShr(x5_22, 20)) & 4294967295)
	x0_13 := (alWrap((x0_12 + x5_23)) & 4294967295)
	x15_24 := (x15_23 ^ x0_13)
	x15_25 := ((alWrap(alShl(x15_24, 8)) | alShr(x15_24, 24)) & 4294967295)
	x10_13 := (alWrap((x10_12 + x15_25)) & 4294967295)
	x5_24 := (x5_23 ^ x10_13)
	x5_25 := ((alWrap(alShl(x5_24, 7)) | alShr(x5_24, 25)) & 4294967295)
	x1_12 := (alWrap((x1_11 + x6_21)) & 4294967295)
	x12_22 := (x12_21 ^ x1_12)
	x12_23 := ((alWrap(alShl(x12_22, 16)) | alShr(x12_22, 16)) & 4294967295)
	x11_12 := (alWrap((x11_11 + x12_23)) & 4294967295)
	x6_22 := (x6_21 ^ x11_12)
	x6_23 := ((alWrap(alShl(x6_22, 12)) | alShr(x6_22, 20)) & 4294967295)
	x1_13 := (alWrap((x1_12 + x6_23)) & 4294967295)
	x12_24 := (x12_23 ^ x1_13)
	x12_25 := ((alWrap(alShl(x12_24, 8)) | alShr(x12_24, 24)) & 4294967295)
	x11_13 := (alWrap((x11_12 + x12_25)) & 4294967295)
	x6_24 := (x6_23 ^ x11_13)
	x6_25 := ((alWrap(alShl(x6_24, 7)) | alShr(x6_24, 25)) & 4294967295)
	x2_12 := (alWrap((x2_11 + x7_21)) & 4294967295)
	x13_22 := (x13_21 ^ x2_12)
	x13_23 := ((alWrap(alShl(x13_22, 16)) | alShr(x13_22, 16)) & 4294967295)
	x8_12 := (alWrap((x8_11 + x13_23)) & 4294967295)
	x7_22 := (x7_21 ^ x8_12)
	x7_23 := ((alWrap(alShl(x7_22, 12)) | alShr(x7_22, 20)) & 4294967295)
	x2_13 := (alWrap((x2_12 + x7_23)) & 4294967295)
	x13_24 := (x13_23 ^ x2_13)
	x13_25 := ((alWrap(alShl(x13_24, 8)) | alShr(x13_24, 24)) & 4294967295)
	x8_13 := (alWrap((x8_12 + x13_25)) & 4294967295)
	x7_24 := (x7_23 ^ x8_13)
	x7_25 := ((alWrap(alShl(x7_24, 7)) | alShr(x7_24, 25)) & 4294967295)
	x3_12 := (alWrap((x3_11 + x4_21)) & 4294967295)
	x14_22 := (x14_21 ^ x3_12)
	x14_23 := ((alWrap(alShl(x14_22, 16)) | alShr(x14_22, 16)) & 4294967295)
	x9_12 := (alWrap((x9_11 + x14_23)) & 4294967295)
	x4_22 := (x4_21 ^ x9_12)
	x4_23 := ((alWrap(alShl(x4_22, 12)) | alShr(x4_22, 20)) & 4294967295)
	x3_13 := (alWrap((x3_12 + x4_23)) & 4294967295)
	x14_24 := (x14_23 ^ x3_13)
	x14_25 := ((alWrap(alShl(x14_24, 8)) | alShr(x14_24, 24)) & 4294967295)
	x9_13 := (alWrap((x9_12 + x14_25)) & 4294967295)
	x4_24 := (x4_23 ^ x9_13)
	x4_25 := ((alWrap(alShl(x4_24, 7)) | alShr(x4_24, 25)) & 4294967295)
	x0_14 := (alWrap((x0_13 + x4_25)) & 4294967295)
	x12_26 := (x12_25 ^ x0_14)
	x12_27 := ((alWrap(alShl(x12_26, 16)) | alShr(x12_26, 16)) & 4294967295)
	x8_14 := (alWrap((x8_13 + x12_27)) & 4294967295)
	x4_26 := (x4_25 ^ x8_14)
	x4_27 := ((alWrap(alShl(x4_26, 12)) | alShr(x4_26, 20)) & 4294967295)
	x0_15 := (alWrap((x0_14 + x4_27)) & 4294967295)
	x12_28 := (x12_27 ^ x0_15)
	x12_29 := ((alWrap(alShl(x12_28, 8)) | alShr(x12_28, 24)) & 4294967295)
	x8_15 := (alWrap((x8_14 + x12_29)) & 4294967295)
	x4_28 := (x4_27 ^ x8_15)
	x4_29 := ((alWrap(alShl(x4_28, 7)) | alShr(x4_28, 25)) & 4294967295)
	x1_14 := (alWrap((x1_13 + x5_25)) & 4294967295)
	x13_26 := (x13_25 ^ x1_14)
	x13_27 := ((alWrap(alShl(x13_26, 16)) | alShr(x13_26, 16)) & 4294967295)
	x9_14 := (alWrap((x9_13 + x13_27)) & 4294967295)
	x5_26 := (x5_25 ^ x9_14)
	x5_27 := ((alWrap(alShl(x5_26, 12)) | alShr(x5_26, 20)) & 4294967295)
	x1_15 := (alWrap((x1_14 + x5_27)) & 4294967295)
	x13_28 := (x13_27 ^ x1_15)
	x13_29 := ((alWrap(alShl(x13_28, 8)) | alShr(x13_28, 24)) & 4294967295)
	x9_15 := (alWrap((x9_14 + x13_29)) & 4294967295)
	x5_28 := (x5_27 ^ x9_15)
	x5_29 := ((alWrap(alShl(x5_28, 7)) | alShr(x5_28, 25)) & 4294967295)
	x2_14 := (alWrap((x2_13 + x6_25)) & 4294967295)
	x14_26 := (x14_25 ^ x2_14)
	x14_27 := ((alWrap(alShl(x14_26, 16)) | alShr(x14_26, 16)) & 4294967295)
	x10_14 := (alWrap((x10_13 + x14_27)) & 4294967295)
	x6_26 := (x6_25 ^ x10_14)
	x6_27 := ((alWrap(alShl(x6_26, 12)) | alShr(x6_26, 20)) & 4294967295)
	x2_15 := (alWrap((x2_14 + x6_27)) & 4294967295)
	x14_28 := (x14_27 ^ x2_15)
	x14_29 := ((alWrap(alShl(x14_28, 8)) | alShr(x14_28, 24)) & 4294967295)
	x10_15 := (alWrap((x10_14 + x14_29)) & 4294967295)
	x6_28 := (x6_27 ^ x10_15)
	x6_29 := ((alWrap(alShl(x6_28, 7)) | alShr(x6_28, 25)) & 4294967295)
	x3_14 := (alWrap((x3_13 + x7_25)) & 4294967295)
	x15_26 := (x15_25 ^ x3_14)
	x15_27 := ((alWrap(alShl(x15_26, 16)) | alShr(x15_26, 16)) & 4294967295)
	x11_14 := (alWrap((x11_13 + x15_27)) & 4294967295)
	x7_26 := (x7_25 ^ x11_14)
	x7_27 := ((alWrap(alShl(x7_26, 12)) | alShr(x7_26, 20)) & 4294967295)
	x3_15 := (alWrap((x3_14 + x7_27)) & 4294967295)
	x15_28 := (x15_27 ^ x3_15)
	x15_29 := ((alWrap(alShl(x15_28, 8)) | alShr(x15_28, 24)) & 4294967295)
	x11_15 := (alWrap((x11_14 + x15_29)) & 4294967295)
	x7_28 := (x7_27 ^ x11_15)
	x7_29 := ((alWrap(alShl(x7_28, 7)) | alShr(x7_28, 25)) & 4294967295)
	x0_16 := (alWrap((x0_15 + x5_29)) & 4294967295)
	x15_30 := (x15_29 ^ x0_16)
	x15_31 := ((alWrap(alShl(x15_30, 16)) | alShr(x15_30, 16)) & 4294967295)
	x10_16 := (alWrap((x10_15 + x15_31)) & 4294967295)
	x5_30 := (x5_29 ^ x10_16)
	x5_31 := ((alWrap(alShl(x5_30, 12)) | alShr(x5_30, 20)) & 4294967295)
	x0_17 := (alWrap((x0_16 + x5_31)) & 4294967295)
	x15_32 := (x15_31 ^ x0_17)
	x15_33 := ((alWrap(alShl(x15_32, 8)) | alShr(x15_32, 24)) & 4294967295)
	x10_17 := (alWrap((x10_16 + x15_33)) & 4294967295)
	x5_32 := (x5_31 ^ x10_17)
	x5_33 := ((alWrap(alShl(x5_32, 7)) | alShr(x5_32, 25)) & 4294967295)
	x1_16 := (alWrap((x1_15 + x6_29)) & 4294967295)
	x12_30 := (x12_29 ^ x1_16)
	x12_31 := ((alWrap(alShl(x12_30, 16)) | alShr(x12_30, 16)) & 4294967295)
	x11_16 := (alWrap((x11_15 + x12_31)) & 4294967295)
	x6_30 := (x6_29 ^ x11_16)
	x6_31 := ((alWrap(alShl(x6_30, 12)) | alShr(x6_30, 20)) & 4294967295)
	x1_17 := (alWrap((x1_16 + x6_31)) & 4294967295)
	x12_32 := (x12_31 ^ x1_17)
	x12_33 := ((alWrap(alShl(x12_32, 8)) | alShr(x12_32, 24)) & 4294967295)
	x11_17 := (alWrap((x11_16 + x12_33)) & 4294967295)
	x6_32 := (x6_31 ^ x11_17)
	x6_33 := ((alWrap(alShl(x6_32, 7)) | alShr(x6_32, 25)) & 4294967295)
	x2_16 := (alWrap((x2_15 + x7_29)) & 4294967295)
	x13_30 := (x13_29 ^ x2_16)
	x13_31 := ((alWrap(alShl(x13_30, 16)) | alShr(x13_30, 16)) & 4294967295)
	x8_16 := (alWrap((x8_15 + x13_31)) & 4294967295)
	x7_30 := (x7_29 ^ x8_16)
	x7_31 := ((alWrap(alShl(x7_30, 12)) | alShr(x7_30, 20)) & 4294967295)
	x2_17 := (alWrap((x2_16 + x7_31)) & 4294967295)
	x13_32 := (x13_31 ^ x2_17)
	x13_33 := ((alWrap(alShl(x13_32, 8)) | alShr(x13_32, 24)) & 4294967295)
	x8_17 := (alWrap((x8_16 + x13_33)) & 4294967295)
	x7_32 := (x7_31 ^ x8_17)
	x7_33 := ((alWrap(alShl(x7_32, 7)) | alShr(x7_32, 25)) & 4294967295)
	x3_16 := (alWrap((x3_15 + x4_29)) & 4294967295)
	x14_30 := (x14_29 ^ x3_16)
	x14_31 := ((alWrap(alShl(x14_30, 16)) | alShr(x14_30, 16)) & 4294967295)
	x9_16 := (alWrap((x9_15 + x14_31)) & 4294967295)
	x4_30 := (x4_29 ^ x9_16)
	x4_31 := ((alWrap(alShl(x4_30, 12)) | alShr(x4_30, 20)) & 4294967295)
	x3_17 := (alWrap((x3_16 + x4_31)) & 4294967295)
	x14_32 := (x14_31 ^ x3_17)
	x14_33 := ((alWrap(alShl(x14_32, 8)) | alShr(x14_32, 24)) & 4294967295)
	x9_17 := (alWrap((x9_16 + x14_33)) & 4294967295)
	x4_32 := (x4_31 ^ x9_17)
	x4_33 := ((alWrap(alShl(x4_32, 7)) | alShr(x4_32, 25)) & 4294967295)
	x0_18 := (alWrap((x0_17 + x4_33)) & 4294967295)
	x12_34 := (x12_33 ^ x0_18)
	x12_35 := ((alWrap(alShl(x12_34, 16)) | alShr(x12_34, 16)) & 4294967295)
	x8_18 := (alWrap((x8_17 + x12_35)) & 4294967295)
	x4_34 := (x4_33 ^ x8_18)
	x4_35 := ((alWrap(alShl(x4_34, 12)) | alShr(x4_34, 20)) & 4294967295)
	x0_19 := (alWrap((x0_18 + x4_35)) & 4294967295)
	x12_36 := (x12_35 ^ x0_19)
	x12_37 := ((alWrap(alShl(x12_36, 8)) | alShr(x12_36, 24)) & 4294967295)
	x8_19 := (alWrap((x8_18 + x12_37)) & 4294967295)
	x4_36 := (x4_35 ^ x8_19)
	x4_37 := ((alWrap(alShl(x4_36, 7)) | alShr(x4_36, 25)) & 4294967295)
	x1_18 := (alWrap((x1_17 + x5_33)) & 4294967295)
	x13_34 := (x13_33 ^ x1_18)
	x13_35 := ((alWrap(alShl(x13_34, 16)) | alShr(x13_34, 16)) & 4294967295)
	x9_18 := (alWrap((x9_17 + x13_35)) & 4294967295)
	x5_34 := (x5_33 ^ x9_18)
	x5_35 := ((alWrap(alShl(x5_34, 12)) | alShr(x5_34, 20)) & 4294967295)
	x1_19 := (alWrap((x1_18 + x5_35)) & 4294967295)
	x13_36 := (x13_35 ^ x1_19)
	x13_37 := ((alWrap(alShl(x13_36, 8)) | alShr(x13_36, 24)) & 4294967295)
	x9_19 := (alWrap((x9_18 + x13_37)) & 4294967295)
	x5_36 := (x5_35 ^ x9_19)
	x5_37 := ((alWrap(alShl(x5_36, 7)) | alShr(x5_36, 25)) & 4294967295)
	x2_18 := (alWrap((x2_17 + x6_33)) & 4294967295)
	x14_34 := (x14_33 ^ x2_18)
	x14_35 := ((alWrap(alShl(x14_34, 16)) | alShr(x14_34, 16)) & 4294967295)
	x10_18 := (alWrap((x10_17 + x14_35)) & 4294967295)
	x6_34 := (x6_33 ^ x10_18)
	x6_35 := ((alWrap(alShl(x6_34, 12)) | alShr(x6_34, 20)) & 4294967295)
	x2_19 := (alWrap((x2_18 + x6_35)) & 4294967295)
	x14_36 := (x14_35 ^ x2_19)
	x14_37 := ((alWrap(alShl(x14_36, 8)) | alShr(x14_36, 24)) & 4294967295)
	x10_19 := (alWrap((x10_18 + x14_37)) & 4294967295)
	x6_36 := (x6_35 ^ x10_19)
	x6_37 := ((alWrap(alShl(x6_36, 7)) | alShr(x6_36, 25)) & 4294967295)
	x3_18 := (alWrap((x3_17 + x7_33)) & 4294967295)
	x15_34 := (x15_33 ^ x3_18)
	x15_35 := ((alWrap(alShl(x15_34, 16)) | alShr(x15_34, 16)) & 4294967295)
	x11_18 := (alWrap((x11_17 + x15_35)) & 4294967295)
	x7_34 := (x7_33 ^ x11_18)
	x7_35 := ((alWrap(alShl(x7_34, 12)) | alShr(x7_34, 20)) & 4294967295)
	x3_19 := (alWrap((x3_18 + x7_35)) & 4294967295)
	x15_36 := (x15_35 ^ x3_19)
	x15_37 := ((alWrap(alShl(x15_36, 8)) | alShr(x15_36, 24)) & 4294967295)
	x11_19 := (alWrap((x11_18 + x15_37)) & 4294967295)
	x7_36 := (x7_35 ^ x11_19)
	x7_37 := ((alWrap(alShl(x7_36, 7)) | alShr(x7_36, 25)) & 4294967295)
	x0_20 := (alWrap((x0_19 + x5_37)) & 4294967295)
	x15_38 := (x15_37 ^ x0_20)
	x15_39 := ((alWrap(alShl(x15_38, 16)) | alShr(x15_38, 16)) & 4294967295)
	x10_20 := (alWrap((x10_19 + x15_39)) & 4294967295)
	x5_38 := (x5_37 ^ x10_20)
	x5_39 := ((alWrap(alShl(x5_38, 12)) | alShr(x5_38, 20)) & 4294967295)
	x0_21 := (alWrap((x0_20 + x5_39)) & 4294967295)
	x15_40 := (x15_39 ^ x0_21)
	x15_41 := ((alWrap(alShl(x15_40, 8)) | alShr(x15_40, 24)) & 4294967295)
	x10_21 := (alWrap((x10_20 + x15_41)) & 4294967295)
	x5_40 := (x5_39 ^ x10_21)
	x5_41 := ((alWrap(alShl(x5_40, 7)) | alShr(x5_40, 25)) & 4294967295)
	x1_20 := (alWrap((x1_19 + x6_37)) & 4294967295)
	x12_38 := (x12_37 ^ x1_20)
	x12_39 := ((alWrap(alShl(x12_38, 16)) | alShr(x12_38, 16)) & 4294967295)
	x11_20 := (alWrap((x11_19 + x12_39)) & 4294967295)
	x6_38 := (x6_37 ^ x11_20)
	x6_39 := ((alWrap(alShl(x6_38, 12)) | alShr(x6_38, 20)) & 4294967295)
	x1_21 := (alWrap((x1_20 + x6_39)) & 4294967295)
	x12_40 := (x12_39 ^ x1_21)
	x12_41 := ((alWrap(alShl(x12_40, 8)) | alShr(x12_40, 24)) & 4294967295)
	x11_21 := (alWrap((x11_20 + x12_41)) & 4294967295)
	x6_40 := (x6_39 ^ x11_21)
	x6_41 := ((alWrap(alShl(x6_40, 7)) | alShr(x6_40, 25)) & 4294967295)
	x2_20 := (alWrap((x2_19 + x7_37)) & 4294967295)
	x13_38 := (x13_37 ^ x2_20)
	x13_39 := ((alWrap(alShl(x13_38, 16)) | alShr(x13_38, 16)) & 4294967295)
	x8_20 := (alWrap((x8_19 + x13_39)) & 4294967295)
	x7_38 := (x7_37 ^ x8_20)
	x7_39 := ((alWrap(alShl(x7_38, 12)) | alShr(x7_38, 20)) & 4294967295)
	x2_21 := (alWrap((x2_20 + x7_39)) & 4294967295)
	x13_40 := (x13_39 ^ x2_21)
	x13_41 := ((alWrap(alShl(x13_40, 8)) | alShr(x13_40, 24)) & 4294967295)
	x8_21 := (alWrap((x8_20 + x13_41)) & 4294967295)
	x7_40 := (x7_39 ^ x8_21)
	x7_41 := ((alWrap(alShl(x7_40, 7)) | alShr(x7_40, 25)) & 4294967295)
	x3_20 := (alWrap((x3_19 + x4_37)) & 4294967295)
	x14_38 := (x14_37 ^ x3_20)
	x14_39 := ((alWrap(alShl(x14_38, 16)) | alShr(x14_38, 16)) & 4294967295)
	x9_20 := (alWrap((x9_19 + x14_39)) & 4294967295)
	x4_38 := (x4_37 ^ x9_20)
	x4_39 := ((alWrap(alShl(x4_38, 12)) | alShr(x4_38, 20)) & 4294967295)
	x3_21 := (alWrap((x3_20 + x4_39)) & 4294967295)
	x14_40 := (x14_39 ^ x3_21)
	x14_41 := ((alWrap(alShl(x14_40, 8)) | alShr(x14_40, 24)) & 4294967295)
	x9_21 := (alWrap((x9_20 + x14_41)) & 4294967295)
	x4_40 := (x4_39 ^ x9_21)
	x4_41 := ((alWrap(alShl(x4_40, 7)) | alShr(x4_40, 25)) & 4294967295)
	x0_22 := (alWrap((x0_21 + x4_41)) & 4294967295)
	x12_42 := (x12_41 ^ x0_22)
	x12_43 := ((alWrap(alShl(x12_42, 16)) | alShr(x12_42, 16)) & 4294967295)
	x8_22 := (alWrap((x8_21 + x12_43)) & 4294967295)
	x4_42 := (x4_41 ^ x8_22)
	x4_43 := ((alWrap(alShl(x4_42, 12)) | alShr(x4_42, 20)) & 4294967295)
	x0_23 := (alWrap((x0_22 + x4_43)) & 4294967295)
	x12_44 := (x12_43 ^ x0_23)
	x12_45 := ((alWrap(alShl(x12_44, 8)) | alShr(x12_44, 24)) & 4294967295)
	x8_23 := (alWrap((x8_22 + x12_45)) & 4294967295)
	x4_44 := (x4_43 ^ x8_23)
	x4_45 := ((alWrap(alShl(x4_44, 7)) | alShr(x4_44, 25)) & 4294967295)
	x1_22 := (alWrap((x1_21 + x5_41)) & 4294967295)
	x13_42 := (x13_41 ^ x1_22)
	x13_43 := ((alWrap(alShl(x13_42, 16)) | alShr(x13_42, 16)) & 4294967295)
	x9_22 := (alWrap((x9_21 + x13_43)) & 4294967295)
	x5_42 := (x5_41 ^ x9_22)
	x5_43 := ((alWrap(alShl(x5_42, 12)) | alShr(x5_42, 20)) & 4294967295)
	x1_23 := (alWrap((x1_22 + x5_43)) & 4294967295)
	x13_44 := (x13_43 ^ x1_23)
	x13_45 := ((alWrap(alShl(x13_44, 8)) | alShr(x13_44, 24)) & 4294967295)
	x9_23 := (alWrap((x9_22 + x13_45)) & 4294967295)
	x5_44 := (x5_43 ^ x9_23)
	x5_45 := ((alWrap(alShl(x5_44, 7)) | alShr(x5_44, 25)) & 4294967295)
	x2_22 := (alWrap((x2_21 + x6_41)) & 4294967295)
	x14_42 := (x14_41 ^ x2_22)
	x14_43 := ((alWrap(alShl(x14_42, 16)) | alShr(x14_42, 16)) & 4294967295)
	x10_22 := (alWrap((x10_21 + x14_43)) & 4294967295)
	x6_42 := (x6_41 ^ x10_22)
	x6_43 := ((alWrap(alShl(x6_42, 12)) | alShr(x6_42, 20)) & 4294967295)
	x2_23 := (alWrap((x2_22 + x6_43)) & 4294967295)
	x14_44 := (x14_43 ^ x2_23)
	x14_45 := ((alWrap(alShl(x14_44, 8)) | alShr(x14_44, 24)) & 4294967295)
	x10_23 := (alWrap((x10_22 + x14_45)) & 4294967295)
	x6_44 := (x6_43 ^ x10_23)
	x6_45 := ((alWrap(alShl(x6_44, 7)) | alShr(x6_44, 25)) & 4294967295)
	x3_22 := (alWrap((x3_21 + x7_41)) & 4294967295)
	x15_42 := (x15_41 ^ x3_22)
	x15_43 := ((alWrap(alShl(x15_42, 16)) | alShr(x15_42, 16)) & 4294967295)
	x11_22 := (alWrap((x11_21 + x15_43)) & 4294967295)
	x7_42 := (x7_41 ^ x11_22)
	x7_43 := ((alWrap(alShl(x7_42, 12)) | alShr(x7_42, 20)) & 4294967295)
	x3_23 := (alWrap((x3_22 + x7_43)) & 4294967295)
	x15_44 := (x15_43 ^ x3_23)
	x15_45 := ((alWrap(alShl(x15_44, 8)) | alShr(x15_44, 24)) & 4294967295)
	x11_23 := (alWrap((x11_22 + x15_45)) & 4294967295)
	x7_44 := (x7_43 ^ x11_23)
	x7_45 := ((alWrap(alShl(x7_44, 7)) | alShr(x7_44, 25)) & 4294967295)
	x0_24 := (alWrap((x0_23 + x5_45)) & 4294967295)
	x15_46 := (x15_45 ^ x0_24)
	x15_47 := ((alWrap(alShl(x15_46, 16)) | alShr(x15_46, 16)) & 4294967295)
	x10_24 := (alWrap((x10_23 + x15_47)) & 4294967295)
	x5_46 := (x5_45 ^ x10_24)
	x5_47 := ((alWrap(alShl(x5_46, 12)) | alShr(x5_46, 20)) & 4294967295)
	x0_25 := (alWrap((x0_24 + x5_47)) & 4294967295)
	x15_48 := (x15_47 ^ x0_25)
	x15_49 := ((alWrap(alShl(x15_48, 8)) | alShr(x15_48, 24)) & 4294967295)
	x10_25 := (alWrap((x10_24 + x15_49)) & 4294967295)
	x5_48 := (x5_47 ^ x10_25)
	x5_49 := ((alWrap(alShl(x5_48, 7)) | alShr(x5_48, 25)) & 4294967295)
	x1_24 := (alWrap((x1_23 + x6_45)) & 4294967295)
	x12_46 := (x12_45 ^ x1_24)
	x12_47 := ((alWrap(alShl(x12_46, 16)) | alShr(x12_46, 16)) & 4294967295)
	x11_24 := (alWrap((x11_23 + x12_47)) & 4294967295)
	x6_46 := (x6_45 ^ x11_24)
	x6_47 := ((alWrap(alShl(x6_46, 12)) | alShr(x6_46, 20)) & 4294967295)
	x1_25 := (alWrap((x1_24 + x6_47)) & 4294967295)
	x12_48 := (x12_47 ^ x1_25)
	x12_49 := ((alWrap(alShl(x12_48, 8)) | alShr(x12_48, 24)) & 4294967295)
	x11_25 := (alWrap((x11_24 + x12_49)) & 4294967295)
	x6_48 := (x6_47 ^ x11_25)
	x6_49 := ((alWrap(alShl(x6_48, 7)) | alShr(x6_48, 25)) & 4294967295)
	x2_24 := (alWrap((x2_23 + x7_45)) & 4294967295)
	x13_46 := (x13_45 ^ x2_24)
	x13_47 := ((alWrap(alShl(x13_46, 16)) | alShr(x13_46, 16)) & 4294967295)
	x8_24 := (alWrap((x8_23 + x13_47)) & 4294967295)
	x7_46 := (x7_45 ^ x8_24)
	x7_47 := ((alWrap(alShl(x7_46, 12)) | alShr(x7_46, 20)) & 4294967295)
	x2_25 := (alWrap((x2_24 + x7_47)) & 4294967295)
	x13_48 := (x13_47 ^ x2_25)
	x13_49 := ((alWrap(alShl(x13_48, 8)) | alShr(x13_48, 24)) & 4294967295)
	x8_25 := (alWrap((x8_24 + x13_49)) & 4294967295)
	x7_48 := (x7_47 ^ x8_25)
	x7_49 := ((alWrap(alShl(x7_48, 7)) | alShr(x7_48, 25)) & 4294967295)
	x3_24 := (alWrap((x3_23 + x4_45)) & 4294967295)
	x14_46 := (x14_45 ^ x3_24)
	x14_47 := ((alWrap(alShl(x14_46, 16)) | alShr(x14_46, 16)) & 4294967295)
	x9_24 := (alWrap((x9_23 + x14_47)) & 4294967295)
	x4_46 := (x4_45 ^ x9_24)
	x4_47 := ((alWrap(alShl(x4_46, 12)) | alShr(x4_46, 20)) & 4294967295)
	x3_25 := (alWrap((x3_24 + x4_47)) & 4294967295)
	x14_48 := (x14_47 ^ x3_25)
	x14_49 := ((alWrap(alShl(x14_48, 8)) | alShr(x14_48, 24)) & 4294967295)
	x9_25 := (alWrap((x9_24 + x14_49)) & 4294967295)
	x4_48 := (x4_47 ^ x9_25)
	x4_49 := ((alWrap(alShl(x4_48, 7)) | alShr(x4_48, 25)) & 4294967295)
	x0_26 := (alWrap((x0_25 + x4_49)) & 4294967295)
	x12_50 := (x12_49 ^ x0_26)
	x12_51 := ((alWrap(alShl(x12_50, 16)) | alShr(x12_50, 16)) & 4294967295)
	x8_26 := (alWrap((x8_25 + x12_51)) & 4294967295)
	x4_50 := (x4_49 ^ x8_26)
	x4_51 := ((alWrap(alShl(x4_50, 12)) | alShr(x4_50, 20)) & 4294967295)
	x0_27 := (alWrap((x0_26 + x4_51)) & 4294967295)
	x12_52 := (x12_51 ^ x0_27)
	x12_53 := ((alWrap(alShl(x12_52, 8)) | alShr(x12_52, 24)) & 4294967295)
	x8_27 := (alWrap((x8_26 + x12_53)) & 4294967295)
	x4_52 := (x4_51 ^ x8_27)
	x4_53 := ((alWrap(alShl(x4_52, 7)) | alShr(x4_52, 25)) & 4294967295)
	x1_26 := (alWrap((x1_25 + x5_49)) & 4294967295)
	x13_50 := (x13_49 ^ x1_26)
	x13_51 := ((alWrap(alShl(x13_50, 16)) | alShr(x13_50, 16)) & 4294967295)
	x9_26 := (alWrap((x9_25 + x13_51)) & 4294967295)
	x5_50 := (x5_49 ^ x9_26)
	x5_51 := ((alWrap(alShl(x5_50, 12)) | alShr(x5_50, 20)) & 4294967295)
	x1_27 := (alWrap((x1_26 + x5_51)) & 4294967295)
	x13_52 := (x13_51 ^ x1_27)
	x13_53 := ((alWrap(alShl(x13_52, 8)) | alShr(x13_52, 24)) & 4294967295)
	x9_27 := (alWrap((x9_26 + x13_53)) & 4294967295)
	x5_52 := (x5_51 ^ x9_27)
	x5_53 := ((alWrap(alShl(x5_52, 7)) | alShr(x5_52, 25)) & 4294967295)
	x2_26 := (alWrap((x2_25 + x6_49)) & 4294967295)
	x14_50 := (x14_49 ^ x2_26)
	x14_51 := ((alWrap(alShl(x14_50, 16)) | alShr(x14_50, 16)) & 4294967295)
	x10_26 := (alWrap((x10_25 + x14_51)) & 4294967295)
	x6_50 := (x6_49 ^ x10_26)
	x6_51 := ((alWrap(alShl(x6_50, 12)) | alShr(x6_50, 20)) & 4294967295)
	x2_27 := (alWrap((x2_26 + x6_51)) & 4294967295)
	x14_52 := (x14_51 ^ x2_27)
	x14_53 := ((alWrap(alShl(x14_52, 8)) | alShr(x14_52, 24)) & 4294967295)
	x10_27 := (alWrap((x10_26 + x14_53)) & 4294967295)
	x6_52 := (x6_51 ^ x10_27)
	x6_53 := ((alWrap(alShl(x6_52, 7)) | alShr(x6_52, 25)) & 4294967295)
	x3_26 := (alWrap((x3_25 + x7_49)) & 4294967295)
	x15_50 := (x15_49 ^ x3_26)
	x15_51 := ((alWrap(alShl(x15_50, 16)) | alShr(x15_50, 16)) & 4294967295)
	x11_26 := (alWrap((x11_25 + x15_51)) & 4294967295)
	x7_50 := (x7_49 ^ x11_26)
	x7_51 := ((alWrap(alShl(x7_50, 12)) | alShr(x7_50, 20)) & 4294967295)
	x3_27 := (alWrap((x3_26 + x7_51)) & 4294967295)
	x15_52 := (x15_51 ^ x3_27)
	x15_53 := ((alWrap(alShl(x15_52, 8)) | alShr(x15_52, 24)) & 4294967295)
	x11_27 := (alWrap((x11_26 + x15_53)) & 4294967295)
	x7_52 := (x7_51 ^ x11_27)
	x7_53 := ((alWrap(alShl(x7_52, 7)) | alShr(x7_52, 25)) & 4294967295)
	x0_28 := (alWrap((x0_27 + x5_53)) & 4294967295)
	x15_54 := (x15_53 ^ x0_28)
	x15_55 := ((alWrap(alShl(x15_54, 16)) | alShr(x15_54, 16)) & 4294967295)
	x10_28 := (alWrap((x10_27 + x15_55)) & 4294967295)
	x5_54 := (x5_53 ^ x10_28)
	x5_55 := ((alWrap(alShl(x5_54, 12)) | alShr(x5_54, 20)) & 4294967295)
	x0_29 := (alWrap((x0_28 + x5_55)) & 4294967295)
	x15_56 := (x15_55 ^ x0_29)
	x15_57 := ((alWrap(alShl(x15_56, 8)) | alShr(x15_56, 24)) & 4294967295)
	x10_29 := (alWrap((x10_28 + x15_57)) & 4294967295)
	x5_56 := (x5_55 ^ x10_29)
	x5_57 := ((alWrap(alShl(x5_56, 7)) | alShr(x5_56, 25)) & 4294967295)
	x1_28 := (alWrap((x1_27 + x6_53)) & 4294967295)
	x12_54 := (x12_53 ^ x1_28)
	x12_55 := ((alWrap(alShl(x12_54, 16)) | alShr(x12_54, 16)) & 4294967295)
	x11_28 := (alWrap((x11_27 + x12_55)) & 4294967295)
	x6_54 := (x6_53 ^ x11_28)
	x6_55 := ((alWrap(alShl(x6_54, 12)) | alShr(x6_54, 20)) & 4294967295)
	x1_29 := (alWrap((x1_28 + x6_55)) & 4294967295)
	x12_56 := (x12_55 ^ x1_29)
	x12_57 := ((alWrap(alShl(x12_56, 8)) | alShr(x12_56, 24)) & 4294967295)
	x11_29 := (alWrap((x11_28 + x12_57)) & 4294967295)
	x6_56 := (x6_55 ^ x11_29)
	x6_57 := ((alWrap(alShl(x6_56, 7)) | alShr(x6_56, 25)) & 4294967295)
	x2_28 := (alWrap((x2_27 + x7_53)) & 4294967295)
	x13_54 := (x13_53 ^ x2_28)
	x13_55 := ((alWrap(alShl(x13_54, 16)) | alShr(x13_54, 16)) & 4294967295)
	x8_28 := (alWrap((x8_27 + x13_55)) & 4294967295)
	x7_54 := (x7_53 ^ x8_28)
	x7_55 := ((alWrap(alShl(x7_54, 12)) | alShr(x7_54, 20)) & 4294967295)
	x2_29 := (alWrap((x2_28 + x7_55)) & 4294967295)
	x13_56 := (x13_55 ^ x2_29)
	x13_57 := ((alWrap(alShl(x13_56, 8)) | alShr(x13_56, 24)) & 4294967295)
	x8_29 := (alWrap((x8_28 + x13_57)) & 4294967295)
	x7_56 := (x7_55 ^ x8_29)
	x7_57 := ((alWrap(alShl(x7_56, 7)) | alShr(x7_56, 25)) & 4294967295)
	x3_28 := (alWrap((x3_27 + x4_53)) & 4294967295)
	x14_54 := (x14_53 ^ x3_28)
	x14_55 := ((alWrap(alShl(x14_54, 16)) | alShr(x14_54, 16)) & 4294967295)
	x9_28 := (alWrap((x9_27 + x14_55)) & 4294967295)
	x4_54 := (x4_53 ^ x9_28)
	x4_55 := ((alWrap(alShl(x4_54, 12)) | alShr(x4_54, 20)) & 4294967295)
	x3_29 := (alWrap((x3_28 + x4_55)) & 4294967295)
	x14_56 := (x14_55 ^ x3_29)
	x14_57 := ((alWrap(alShl(x14_56, 8)) | alShr(x14_56, 24)) & 4294967295)
	x9_29 := (alWrap((x9_28 + x14_57)) & 4294967295)
	x4_56 := (x4_55 ^ x9_29)
	x4_57 := ((alWrap(alShl(x4_56, 7)) | alShr(x4_56, 25)) & 4294967295)
	x0_30 := (alWrap((x0_29 + x4_57)) & 4294967295)
	x12_58 := (x12_57 ^ x0_30)
	x12_59 := ((alWrap(alShl(x12_58, 16)) | alShr(x12_58, 16)) & 4294967295)
	x8_30 := (alWrap((x8_29 + x12_59)) & 4294967295)
	x4_58 := (x4_57 ^ x8_30)
	x4_59 := ((alWrap(alShl(x4_58, 12)) | alShr(x4_58, 20)) & 4294967295)
	x0_31 := (alWrap((x0_30 + x4_59)) & 4294967295)
	x12_60 := (x12_59 ^ x0_31)
	x12_61 := ((alWrap(alShl(x12_60, 8)) | alShr(x12_60, 24)) & 4294967295)
	x8_31 := (alWrap((x8_30 + x12_61)) & 4294967295)
	x4_60 := (x4_59 ^ x8_31)
	x4_61 := ((alWrap(alShl(x4_60, 7)) | alShr(x4_60, 25)) & 4294967295)
	x1_30 := (alWrap((x1_29 + x5_57)) & 4294967295)
	x13_58 := (x13_57 ^ x1_30)
	x13_59 := ((alWrap(alShl(x13_58, 16)) | alShr(x13_58, 16)) & 4294967295)
	x9_30 := (alWrap((x9_29 + x13_59)) & 4294967295)
	x5_58 := (x5_57 ^ x9_30)
	x5_59 := ((alWrap(alShl(x5_58, 12)) | alShr(x5_58, 20)) & 4294967295)
	x1_31 := (alWrap((x1_30 + x5_59)) & 4294967295)
	x13_60 := (x13_59 ^ x1_31)
	x13_61 := ((alWrap(alShl(x13_60, 8)) | alShr(x13_60, 24)) & 4294967295)
	x9_31 := (alWrap((x9_30 + x13_61)) & 4294967295)
	x5_60 := (x5_59 ^ x9_31)
	x5_61 := ((alWrap(alShl(x5_60, 7)) | alShr(x5_60, 25)) & 4294967295)
	x2_30 := (alWrap((x2_29 + x6_57)) & 4294967295)
	x14_58 := (x14_57 ^ x2_30)
	x14_59 := ((alWrap(alShl(x14_58, 16)) | alShr(x14_58, 16)) & 4294967295)
	x10_30 := (alWrap((x10_29 + x14_59)) & 4294967295)
	x6_58 := (x6_57 ^ x10_30)
	x6_59 := ((alWrap(alShl(x6_58, 12)) | alShr(x6_58, 20)) & 4294967295)
	x2_31 := (alWrap((x2_30 + x6_59)) & 4294967295)
	x14_60 := (x14_59 ^ x2_31)
	x14_61 := ((alWrap(alShl(x14_60, 8)) | alShr(x14_60, 24)) & 4294967295)
	x10_31 := (alWrap((x10_30 + x14_61)) & 4294967295)
	x6_60 := (x6_59 ^ x10_31)
	x6_61 := ((alWrap(alShl(x6_60, 7)) | alShr(x6_60, 25)) & 4294967295)
	x3_30 := (alWrap((x3_29 + x7_57)) & 4294967295)
	x15_58 := (x15_57 ^ x3_30)
	x15_59 := ((alWrap(alShl(x15_58, 16)) | alShr(x15_58, 16)) & 4294967295)
	x11_30 := (alWrap((x11_29 + x15_59)) & 4294967295)
	x7_58 := (x7_57 ^ x11_30)
	x7_59 := ((alWrap(alShl(x7_58, 12)) | alShr(x7_58, 20)) & 4294967295)
	x3_31 := (alWrap((x3_30 + x7_59)) & 4294967295)
	x15_60 := (x15_59 ^ x3_31)
	x15_61 := ((alWrap(alShl(x15_60, 8)) | alShr(x15_60, 24)) & 4294967295)
	x11_31 := (alWrap((x11_30 + x15_61)) & 4294967295)
	x7_60 := (x7_59 ^ x11_31)
	x7_61 := ((alWrap(alShl(x7_60, 7)) | alShr(x7_60, 25)) & 4294967295)
	x0_32 := (alWrap((x0_31 + x5_61)) & 4294967295)
	x15_62 := (x15_61 ^ x0_32)
	x15_63 := ((alWrap(alShl(x15_62, 16)) | alShr(x15_62, 16)) & 4294967295)
	x10_32 := (alWrap((x10_31 + x15_63)) & 4294967295)
	x5_62 := (x5_61 ^ x10_32)
	x5_63 := ((alWrap(alShl(x5_62, 12)) | alShr(x5_62, 20)) & 4294967295)
	x0_33 := (alWrap((x0_32 + x5_63)) & 4294967295)
	x15_64 := (x15_63 ^ x0_33)
	x15_65 := ((alWrap(alShl(x15_64, 8)) | alShr(x15_64, 24)) & 4294967295)
	x10_33 := (alWrap((x10_32 + x15_65)) & 4294967295)
	x5_64 := (x5_63 ^ x10_33)
	x5_65 := ((alWrap(alShl(x5_64, 7)) | alShr(x5_64, 25)) & 4294967295)
	x1_32 := (alWrap((x1_31 + x6_61)) & 4294967295)
	x12_62 := (x12_61 ^ x1_32)
	x12_63 := ((alWrap(alShl(x12_62, 16)) | alShr(x12_62, 16)) & 4294967295)
	x11_32 := (alWrap((x11_31 + x12_63)) & 4294967295)
	x6_62 := (x6_61 ^ x11_32)
	x6_63 := ((alWrap(alShl(x6_62, 12)) | alShr(x6_62, 20)) & 4294967295)
	x1_33 := (alWrap((x1_32 + x6_63)) & 4294967295)
	x12_64 := (x12_63 ^ x1_33)
	x12_65 := ((alWrap(alShl(x12_64, 8)) | alShr(x12_64, 24)) & 4294967295)
	x11_33 := (alWrap((x11_32 + x12_65)) & 4294967295)
	x6_64 := (x6_63 ^ x11_33)
	x6_65 := ((alWrap(alShl(x6_64, 7)) | alShr(x6_64, 25)) & 4294967295)
	x2_32 := (alWrap((x2_31 + x7_61)) & 4294967295)
	x13_62 := (x13_61 ^ x2_32)
	x13_63 := ((alWrap(alShl(x13_62, 16)) | alShr(x13_62, 16)) & 4294967295)
	x8_32 := (alWrap((x8_31 + x13_63)) & 4294967295)
	x7_62 := (x7_61 ^ x8_32)
	x7_63 := ((alWrap(alShl(x7_62, 12)) | alShr(x7_62, 20)) & 4294967295)
	x2_33 := (alWrap((x2_32 + x7_63)) & 4294967295)
	x13_64 := (x13_63 ^ x2_33)
	x13_65 := ((alWrap(alShl(x13_64, 8)) | alShr(x13_64, 24)) & 4294967295)
	x8_33 := (alWrap((x8_32 + x13_65)) & 4294967295)
	x7_64 := (x7_63 ^ x8_33)
	x7_65 := ((alWrap(alShl(x7_64, 7)) | alShr(x7_64, 25)) & 4294967295)
	x3_32 := (alWrap((x3_31 + x4_61)) & 4294967295)
	x14_62 := (x14_61 ^ x3_32)
	x14_63 := ((alWrap(alShl(x14_62, 16)) | alShr(x14_62, 16)) & 4294967295)
	x9_32 := (alWrap((x9_31 + x14_63)) & 4294967295)
	x4_62 := (x4_61 ^ x9_32)
	x4_63 := ((alWrap(alShl(x4_62, 12)) | alShr(x4_62, 20)) & 4294967295)
	x3_33 := (alWrap((x3_32 + x4_63)) & 4294967295)
	x14_64 := (x14_63 ^ x3_33)
	x14_65 := ((alWrap(alShl(x14_64, 8)) | alShr(x14_64, 24)) & 4294967295)
	x9_33 := (alWrap((x9_32 + x14_65)) & 4294967295)
	x4_64 := (x4_63 ^ x9_33)
	x4_65 := ((alWrap(alShl(x4_64, 7)) | alShr(x4_64, 25)) & 4294967295)
	x0_34 := (alWrap((x0_33 + x4_65)) & 4294967295)
	x12_66 := (x12_65 ^ x0_34)
	x12_67 := ((alWrap(alShl(x12_66, 16)) | alShr(x12_66, 16)) & 4294967295)
	x8_34 := (alWrap((x8_33 + x12_67)) & 4294967295)
	x4_66 := (x4_65 ^ x8_34)
	x4_67 := ((alWrap(alShl(x4_66, 12)) | alShr(x4_66, 20)) & 4294967295)
	x0_35 := (alWrap((x0_34 + x4_67)) & 4294967295)
	x12_68 := (x12_67 ^ x0_35)
	x12_69 := ((alWrap(alShl(x12_68, 8)) | alShr(x12_68, 24)) & 4294967295)
	x8_35 := (alWrap((x8_34 + x12_69)) & 4294967295)
	x4_68 := (x4_67 ^ x8_35)
	x4_69 := ((alWrap(alShl(x4_68, 7)) | alShr(x4_68, 25)) & 4294967295)
	x1_34 := (alWrap((x1_33 + x5_65)) & 4294967295)
	x13_66 := (x13_65 ^ x1_34)
	x13_67 := ((alWrap(alShl(x13_66, 16)) | alShr(x13_66, 16)) & 4294967295)
	x9_34 := (alWrap((x9_33 + x13_67)) & 4294967295)
	x5_66 := (x5_65 ^ x9_34)
	x5_67 := ((alWrap(alShl(x5_66, 12)) | alShr(x5_66, 20)) & 4294967295)
	x1_35 := (alWrap((x1_34 + x5_67)) & 4294967295)
	x13_68 := (x13_67 ^ x1_35)
	x13_69 := ((alWrap(alShl(x13_68, 8)) | alShr(x13_68, 24)) & 4294967295)
	x9_35 := (alWrap((x9_34 + x13_69)) & 4294967295)
	x5_68 := (x5_67 ^ x9_35)
	x5_69 := ((alWrap(alShl(x5_68, 7)) | alShr(x5_68, 25)) & 4294967295)
	x2_34 := (alWrap((x2_33 + x6_65)) & 4294967295)
	x14_66 := (x14_65 ^ x2_34)
	x14_67 := ((alWrap(alShl(x14_66, 16)) | alShr(x14_66, 16)) & 4294967295)
	x10_34 := (alWrap((x10_33 + x14_67)) & 4294967295)
	x6_66 := (x6_65 ^ x10_34)
	x6_67 := ((alWrap(alShl(x6_66, 12)) | alShr(x6_66, 20)) & 4294967295)
	x2_35 := (alWrap((x2_34 + x6_67)) & 4294967295)
	x14_68 := (x14_67 ^ x2_35)
	x14_69 := ((alWrap(alShl(x14_68, 8)) | alShr(x14_68, 24)) & 4294967295)
	x10_35 := (alWrap((x10_34 + x14_69)) & 4294967295)
	x6_68 := (x6_67 ^ x10_35)
	x6_69 := ((alWrap(alShl(x6_68, 7)) | alShr(x6_68, 25)) & 4294967295)
	x3_34 := (alWrap((x3_33 + x7_65)) & 4294967295)
	x15_66 := (x15_65 ^ x3_34)
	x15_67 := ((alWrap(alShl(x15_66, 16)) | alShr(x15_66, 16)) & 4294967295)
	x11_34 := (alWrap((x11_33 + x15_67)) & 4294967295)
	x7_66 := (x7_65 ^ x11_34)
	x7_67 := ((alWrap(alShl(x7_66, 12)) | alShr(x7_66, 20)) & 4294967295)
	x3_35 := (alWrap((x3_34 + x7_67)) & 4294967295)
	x15_68 := (x15_67 ^ x3_35)
	x15_69 := ((alWrap(alShl(x15_68, 8)) | alShr(x15_68, 24)) & 4294967295)
	x11_35 := (alWrap((x11_34 + x15_69)) & 4294967295)
	x7_68 := (x7_67 ^ x11_35)
	x7_69 := ((alWrap(alShl(x7_68, 7)) | alShr(x7_68, 25)) & 4294967295)
	x0_36 := (alWrap((x0_35 + x5_69)) & 4294967295)
	x15_70 := (x15_69 ^ x0_36)
	x15_71 := ((alWrap(alShl(x15_70, 16)) | alShr(x15_70, 16)) & 4294967295)
	x10_36 := (alWrap((x10_35 + x15_71)) & 4294967295)
	x5_70 := (x5_69 ^ x10_36)
	x5_71 := ((alWrap(alShl(x5_70, 12)) | alShr(x5_70, 20)) & 4294967295)
	x0_37 := (alWrap((x0_36 + x5_71)) & 4294967295)
	x15_72 := (x15_71 ^ x0_37)
	x15_73 := ((alWrap(alShl(x15_72, 8)) | alShr(x15_72, 24)) & 4294967295)
	x10_37 := (alWrap((x10_36 + x15_73)) & 4294967295)
	x5_72 := (x5_71 ^ x10_37)
	x5_73 := ((alWrap(alShl(x5_72, 7)) | alShr(x5_72, 25)) & 4294967295)
	x1_36 := (alWrap((x1_35 + x6_69)) & 4294967295)
	x12_70 := (x12_69 ^ x1_36)
	x12_71 := ((alWrap(alShl(x12_70, 16)) | alShr(x12_70, 16)) & 4294967295)
	x11_36 := (alWrap((x11_35 + x12_71)) & 4294967295)
	x6_70 := (x6_69 ^ x11_36)
	x6_71 := ((alWrap(alShl(x6_70, 12)) | alShr(x6_70, 20)) & 4294967295)
	x1_37 := (alWrap((x1_36 + x6_71)) & 4294967295)
	x12_72 := (x12_71 ^ x1_37)
	x12_73 := ((alWrap(alShl(x12_72, 8)) | alShr(x12_72, 24)) & 4294967295)
	x11_37 := (alWrap((x11_36 + x12_73)) & 4294967295)
	x6_72 := (x6_71 ^ x11_37)
	x6_73 := ((alWrap(alShl(x6_72, 7)) | alShr(x6_72, 25)) & 4294967295)
	x2_36 := (alWrap((x2_35 + x7_69)) & 4294967295)
	x13_70 := (x13_69 ^ x2_36)
	x13_71 := ((alWrap(alShl(x13_70, 16)) | alShr(x13_70, 16)) & 4294967295)
	x8_36 := (alWrap((x8_35 + x13_71)) & 4294967295)
	x7_70 := (x7_69 ^ x8_36)
	x7_71 := ((alWrap(alShl(x7_70, 12)) | alShr(x7_70, 20)) & 4294967295)
	x2_37 := (alWrap((x2_36 + x7_71)) & 4294967295)
	x13_72 := (x13_71 ^ x2_37)
	x13_73 := ((alWrap(alShl(x13_72, 8)) | alShr(x13_72, 24)) & 4294967295)
	x8_37 := (alWrap((x8_36 + x13_73)) & 4294967295)
	x7_72 := (x7_71 ^ x8_37)
	x7_73 := ((alWrap(alShl(x7_72, 7)) | alShr(x7_72, 25)) & 4294967295)
	x3_36 := (alWrap((x3_35 + x4_69)) & 4294967295)
	x14_70 := (x14_69 ^ x3_36)
	x14_71 := ((alWrap(alShl(x14_70, 16)) | alShr(x14_70, 16)) & 4294967295)
	x9_36 := (alWrap((x9_35 + x14_71)) & 4294967295)
	x4_70 := (x4_69 ^ x9_36)
	x4_71 := ((alWrap(alShl(x4_70, 12)) | alShr(x4_70, 20)) & 4294967295)
	x3_37 := (alWrap((x3_36 + x4_71)) & 4294967295)
	x14_72 := (x14_71 ^ x3_37)
	x14_73 := ((alWrap(alShl(x14_72, 8)) | alShr(x14_72, 24)) & 4294967295)
	x9_37 := (alWrap((x9_36 + x14_73)) & 4294967295)
	x4_72 := (x4_71 ^ x9_37)
	x4_73 := ((alWrap(alShl(x4_72, 7)) | alShr(x4_72, 25)) & 4294967295)
	x0_38 := (alWrap((x0_37 + x4_73)) & 4294967295)
	x12_74 := (x12_73 ^ x0_38)
	x12_75 := ((alWrap(alShl(x12_74, 16)) | alShr(x12_74, 16)) & 4294967295)
	x8_38 := (alWrap((x8_37 + x12_75)) & 4294967295)
	x4_74 := (x4_73 ^ x8_38)
	x4_75 := ((alWrap(alShl(x4_74, 12)) | alShr(x4_74, 20)) & 4294967295)
	x0_39 := (alWrap((x0_38 + x4_75)) & 4294967295)
	x12_76 := (x12_75 ^ x0_39)
	x12_77 := ((alWrap(alShl(x12_76, 8)) | alShr(x12_76, 24)) & 4294967295)
	x8_39 := (alWrap((x8_38 + x12_77)) & 4294967295)
	x4_76 := (x4_75 ^ x8_39)
	x4_77 := ((alWrap(alShl(x4_76, 7)) | alShr(x4_76, 25)) & 4294967295)
	x1_38 := (alWrap((x1_37 + x5_73)) & 4294967295)
	x13_74 := (x13_73 ^ x1_38)
	x13_75 := ((alWrap(alShl(x13_74, 16)) | alShr(x13_74, 16)) & 4294967295)
	x9_38 := (alWrap((x9_37 + x13_75)) & 4294967295)
	x5_74 := (x5_73 ^ x9_38)
	x5_75 := ((alWrap(alShl(x5_74, 12)) | alShr(x5_74, 20)) & 4294967295)
	x1_39 := (alWrap((x1_38 + x5_75)) & 4294967295)
	x13_76 := (x13_75 ^ x1_39)
	x13_77 := ((alWrap(alShl(x13_76, 8)) | alShr(x13_76, 24)) & 4294967295)
	x9_39 := (alWrap((x9_38 + x13_77)) & 4294967295)
	x5_76 := (x5_75 ^ x9_39)
	x5_77 := ((alWrap(alShl(x5_76, 7)) | alShr(x5_76, 25)) & 4294967295)
	x2_38 := (alWrap((x2_37 + x6_73)) & 4294967295)
	x14_74 := (x14_73 ^ x2_38)
	x14_75 := ((alWrap(alShl(x14_74, 16)) | alShr(x14_74, 16)) & 4294967295)
	x10_38 := (alWrap((x10_37 + x14_75)) & 4294967295)
	x6_74 := (x6_73 ^ x10_38)
	x6_75 := ((alWrap(alShl(x6_74, 12)) | alShr(x6_74, 20)) & 4294967295)
	x2_39 := (alWrap((x2_38 + x6_75)) & 4294967295)
	x14_76 := (x14_75 ^ x2_39)
	x14_77 := ((alWrap(alShl(x14_76, 8)) | alShr(x14_76, 24)) & 4294967295)
	x10_39 := (alWrap((x10_38 + x14_77)) & 4294967295)
	x6_76 := (x6_75 ^ x10_39)
	x6_77 := ((alWrap(alShl(x6_76, 7)) | alShr(x6_76, 25)) & 4294967295)
	x3_38 := (alWrap((x3_37 + x7_73)) & 4294967295)
	x15_74 := (x15_73 ^ x3_38)
	x15_75 := ((alWrap(alShl(x15_74, 16)) | alShr(x15_74, 16)) & 4294967295)
	x11_38 := (alWrap((x11_37 + x15_75)) & 4294967295)
	x7_74 := (x7_73 ^ x11_38)
	x7_75 := ((alWrap(alShl(x7_74, 12)) | alShr(x7_74, 20)) & 4294967295)
	x3_39 := (alWrap((x3_38 + x7_75)) & 4294967295)
	x15_76 := (x15_75 ^ x3_39)
	x15_77 := ((alWrap(alShl(x15_76, 8)) | alShr(x15_76, 24)) & 4294967295)
	x11_39 := (alWrap((x11_38 + x15_77)) & 4294967295)
	x7_76 := (x7_75 ^ x11_39)
	x7_77 := ((alWrap(alShl(x7_76, 7)) | alShr(x7_76, 25)) & 4294967295)
	x0_40 := (alWrap((x0_39 + x5_77)) & 4294967295)
	x15_78 := (x15_77 ^ x0_40)
	x15_79 := ((alWrap(alShl(x15_78, 16)) | alShr(x15_78, 16)) & 4294967295)
	x10_40 := (alWrap((x10_39 + x15_79)) & 4294967295)
	x5_78 := (x5_77 ^ x10_40)
	x5_79 := ((alWrap(alShl(x5_78, 12)) | alShr(x5_78, 20)) & 4294967295)
	x0_41 := (alWrap((x0_40 + x5_79)) & 4294967295)
	x15_80 := (x15_79 ^ x0_41)
	x15_81 := ((alWrap(alShl(x15_80, 8)) | alShr(x15_80, 24)) & 4294967295)
	x10_41 := (alWrap((x10_40 + x15_81)) & 4294967295)
	x5_80 := (x5_79 ^ x10_41)
	x5_81 := ((alWrap(alShl(x5_80, 7)) | alShr(x5_80, 25)) & 4294967295)
	x1_40 := (alWrap((x1_39 + x6_77)) & 4294967295)
	x12_78 := (x12_77 ^ x1_40)
	x12_79 := ((alWrap(alShl(x12_78, 16)) | alShr(x12_78, 16)) & 4294967295)
	x11_40 := (alWrap((x11_39 + x12_79)) & 4294967295)
	x6_78 := (x6_77 ^ x11_40)
	x6_79 := ((alWrap(alShl(x6_78, 12)) | alShr(x6_78, 20)) & 4294967295)
	x1_41 := (alWrap((x1_40 + x6_79)) & 4294967295)
	x12_80 := (x12_79 ^ x1_41)
	x12_81 := ((alWrap(alShl(x12_80, 8)) | alShr(x12_80, 24)) & 4294967295)
	x11_41 := (alWrap((x11_40 + x12_81)) & 4294967295)
	x6_80 := (x6_79 ^ x11_41)
	x6_81 := ((alWrap(alShl(x6_80, 7)) | alShr(x6_80, 25)) & 4294967295)
	x2_40 := (alWrap((x2_39 + x7_77)) & 4294967295)
	x13_78 := (x13_77 ^ x2_40)
	x13_79 := ((alWrap(alShl(x13_78, 16)) | alShr(x13_78, 16)) & 4294967295)
	x8_40 := (alWrap((x8_39 + x13_79)) & 4294967295)
	x7_78 := (x7_77 ^ x8_40)
	x7_79 := ((alWrap(alShl(x7_78, 12)) | alShr(x7_78, 20)) & 4294967295)
	x2_41 := (alWrap((x2_40 + x7_79)) & 4294967295)
	x13_80 := (x13_79 ^ x2_41)
	x13_81 := ((alWrap(alShl(x13_80, 8)) | alShr(x13_80, 24)) & 4294967295)
	x8_41 := (alWrap((x8_40 + x13_81)) & 4294967295)
	x7_80 := (x7_79 ^ x8_41)
	x7_81 := ((alWrap(alShl(x7_80, 7)) | alShr(x7_80, 25)) & 4294967295)
	x3_40 := (alWrap((x3_39 + x4_77)) & 4294967295)
	x14_78 := (x14_77 ^ x3_40)
	x14_79 := ((alWrap(alShl(x14_78, 16)) | alShr(x14_78, 16)) & 4294967295)
	x9_40 := (alWrap((x9_39 + x14_79)) & 4294967295)
	x4_78 := (x4_77 ^ x9_40)
	x4_79 := ((alWrap(alShl(x4_78, 12)) | alShr(x4_78, 20)) & 4294967295)
	x3_41 := (alWrap((x3_40 + x4_79)) & 4294967295)
	x14_80 := (x14_79 ^ x3_41)
	x14_81 := ((alWrap(alShl(x14_80, 8)) | alShr(x14_80, 24)) & 4294967295)
	x9_41 := (alWrap((x9_40 + x14_81)) & 4294967295)
	x4_80 := (x4_79 ^ x9_41)
	x4_81 := ((alWrap(alShl(x4_80, 7)) | alShr(x4_80, 25)) & 4294967295)
	return alCat(bytesU32((alWrap((x0_41 + 1634760805)) ^ bytesU32At(data, off))), bytesU32((alWrap((x1_41 + 857760878)) ^ bytesU32At(data, alWrap((off + 4))))), bytesU32((alWrap((x2_41 + 2036477234)) ^ bytesU32At(data, alWrap((off + 8))))), bytesU32((alWrap((x3_41 + 1797285236)) ^ bytesU32At(data, alWrap((off + 12))))), bytesU32((alWrap((x4_81 + k0)) ^ bytesU32At(data, alWrap((off + 16))))), bytesU32((alWrap((x5_81 + k1)) ^ bytesU32At(data, alWrap((off + 20))))), bytesU32((alWrap((x6_81 + k2)) ^ bytesU32At(data, alWrap((off + 24))))), bytesU32((alWrap((x7_81 + k3)) ^ bytesU32At(data, alWrap((off + 28))))), bytesU32((alWrap((x8_41 + k4)) ^ bytesU32At(data, alWrap((off + 32))))), bytesU32((alWrap((x9_41 + k5)) ^ bytesU32At(data, alWrap((off + 36))))), bytesU32((alWrap((x10_41 + k6)) ^ bytesU32At(data, alWrap((off + 40))))), bytesU32((alWrap((x11_41 + k7)) ^ bytesU32At(data, alWrap((off + 44))))), bytesU32((alWrap((x12_81 + ctr)) ^ bytesU32At(data, alWrap((off + 48))))), bytesU32((alWrap((x13_81 + n0)) ^ bytesU32At(data, alWrap((off + 52))))), bytesU32((alWrap((x14_81 + n1)) ^ bytesU32At(data, alWrap((off + 56))))), bytesU32((alWrap((x15_81 + n2)) ^ bytesU32At(data, alWrap((off + 60))))))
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

// Encrypt the little-endian input words w0..w3 under ks and XOR the result with data[off..off+16).
// All ten rounds are unrolled directly in locals (zero defmacro overhead).
// local
func aesXorBlock(sbox string, ks AesKeys, w0 int64, w1 int64, w2 int64, w3 int64, data string, off int64) string {
	s0 := (w0 ^ alVecRef(ks, 0))
	s1 := (w1 ^ alVecRef(ks, 1))
	s2 := (w2 ^ alVecRef(ks, 2))
	s3 := (w3 ^ alVecRef(ks, 3))
	t0 := aesMixColumn(aesSubShift(sbox, s0, s1, s2, s3), alVecRef(ks, 4))
	t1 := aesMixColumn(aesSubShift(sbox, s1, s2, s3, s0), alVecRef(ks, 5))
	t2 := aesMixColumn(aesSubShift(sbox, s2, s3, s0, s1), alVecRef(ks, 6))
	t3 := aesMixColumn(aesSubShift(sbox, s3, s0, s1, s2), alVecRef(ks, 7))
	s0_2 := t0
	s1_2 := t1
	s2_2 := t2
	s3_2 := t3
	t0_2 := aesMixColumn(aesSubShift(sbox, s0_2, s1_2, s2_2, s3_2), alVecRef(ks, 8))
	t1_2 := aesMixColumn(aesSubShift(sbox, s1_2, s2_2, s3_2, s0_2), alVecRef(ks, 9))
	t2_2 := aesMixColumn(aesSubShift(sbox, s2_2, s3_2, s0_2, s1_2), alVecRef(ks, 10))
	t3_2 := aesMixColumn(aesSubShift(sbox, s3_2, s0_2, s1_2, s2_2), alVecRef(ks, 11))
	s0_3 := t0_2
	s1_3 := t1_2
	s2_3 := t2_2
	s3_3 := t3_2
	t0_3 := aesMixColumn(aesSubShift(sbox, s0_3, s1_3, s2_3, s3_3), alVecRef(ks, 12))
	t1_3 := aesMixColumn(aesSubShift(sbox, s1_3, s2_3, s3_3, s0_3), alVecRef(ks, 13))
	t2_3 := aesMixColumn(aesSubShift(sbox, s2_3, s3_3, s0_3, s1_3), alVecRef(ks, 14))
	t3_3 := aesMixColumn(aesSubShift(sbox, s3_3, s0_3, s1_3, s2_3), alVecRef(ks, 15))
	s0_4 := t0_3
	s1_4 := t1_3
	s2_4 := t2_3
	s3_4 := t3_3
	t0_4 := aesMixColumn(aesSubShift(sbox, s0_4, s1_4, s2_4, s3_4), alVecRef(ks, 16))
	t1_4 := aesMixColumn(aesSubShift(sbox, s1_4, s2_4, s3_4, s0_4), alVecRef(ks, 17))
	t2_4 := aesMixColumn(aesSubShift(sbox, s2_4, s3_4, s0_4, s1_4), alVecRef(ks, 18))
	t3_4 := aesMixColumn(aesSubShift(sbox, s3_4, s0_4, s1_4, s2_4), alVecRef(ks, 19))
	s0_5 := t0_4
	s1_5 := t1_4
	s2_5 := t2_4
	s3_5 := t3_4
	t0_5 := aesMixColumn(aesSubShift(sbox, s0_5, s1_5, s2_5, s3_5), alVecRef(ks, 20))
	t1_5 := aesMixColumn(aesSubShift(sbox, s1_5, s2_5, s3_5, s0_5), alVecRef(ks, 21))
	t2_5 := aesMixColumn(aesSubShift(sbox, s2_5, s3_5, s0_5, s1_5), alVecRef(ks, 22))
	t3_5 := aesMixColumn(aesSubShift(sbox, s3_5, s0_5, s1_5, s2_5), alVecRef(ks, 23))
	s0_6 := t0_5
	s1_6 := t1_5
	s2_6 := t2_5
	s3_6 := t3_5
	t0_6 := aesMixColumn(aesSubShift(sbox, s0_6, s1_6, s2_6, s3_6), alVecRef(ks, 24))
	t1_6 := aesMixColumn(aesSubShift(sbox, s1_6, s2_6, s3_6, s0_6), alVecRef(ks, 25))
	t2_6 := aesMixColumn(aesSubShift(sbox, s2_6, s3_6, s0_6, s1_6), alVecRef(ks, 26))
	t3_6 := aesMixColumn(aesSubShift(sbox, s3_6, s0_6, s1_6, s2_6), alVecRef(ks, 27))
	s0_7 := t0_6
	s1_7 := t1_6
	s2_7 := t2_6
	s3_7 := t3_6
	t0_7 := aesMixColumn(aesSubShift(sbox, s0_7, s1_7, s2_7, s3_7), alVecRef(ks, 28))
	t1_7 := aesMixColumn(aesSubShift(sbox, s1_7, s2_7, s3_7, s0_7), alVecRef(ks, 29))
	t2_7 := aesMixColumn(aesSubShift(sbox, s2_7, s3_7, s0_7, s1_7), alVecRef(ks, 30))
	t3_7 := aesMixColumn(aesSubShift(sbox, s3_7, s0_7, s1_7, s2_7), alVecRef(ks, 31))
	s0_8 := t0_7
	s1_8 := t1_7
	s2_8 := t2_7
	s3_8 := t3_7
	t0_8 := aesMixColumn(aesSubShift(sbox, s0_8, s1_8, s2_8, s3_8), alVecRef(ks, 32))
	t1_8 := aesMixColumn(aesSubShift(sbox, s1_8, s2_8, s3_8, s0_8), alVecRef(ks, 33))
	t2_8 := aesMixColumn(aesSubShift(sbox, s2_8, s3_8, s0_8, s1_8), alVecRef(ks, 34))
	t3_8 := aesMixColumn(aesSubShift(sbox, s3_8, s0_8, s1_8, s2_8), alVecRef(ks, 35))
	s0_9 := t0_8
	s1_9 := t1_8
	s2_9 := t2_8
	s3_9 := t3_8
	t0_9 := aesMixColumn(aesSubShift(sbox, s0_9, s1_9, s2_9, s3_9), alVecRef(ks, 36))
	t1_9 := aesMixColumn(aesSubShift(sbox, s1_9, s2_9, s3_9, s0_9), alVecRef(ks, 37))
	t2_9 := aesMixColumn(aesSubShift(sbox, s2_9, s3_9, s0_9, s1_9), alVecRef(ks, 38))
	t3_9 := aesMixColumn(aesSubShift(sbox, s3_9, s0_9, s1_9, s2_9), alVecRef(ks, 39))
	s0_10 := t0_9
	s1_10 := t1_9
	s2_10 := t2_9
	s3_10 := t3_9
	return alCat(bytesU32(((aesSubShift(sbox, s0_10, s1_10, s2_10, s3_10) ^ alVecRef(ks, 40)) ^ bytesU32At(data, off))), bytesU32(((aesSubShift(sbox, s1_10, s2_10, s3_10, s0_10) ^ alVecRef(ks, 41)) ^ bytesU32At(data, alWrap((off + 4))))), bytesU32(((aesSubShift(sbox, s2_10, s3_10, s0_10, s1_10) ^ alVecRef(ks, 42)) ^ bytesU32At(data, alWrap((off + 8))))), bytesU32(((aesSubShift(sbox, s3_10, s0_10, s1_10, s2_10) ^ alVecRef(ks, 43)) ^ bytesU32At(data, alWrap((off + 12))))))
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

// Absorb data[off..end), then each (bytes . end) segment, into the GHASH state y0..y3 with hash subkey
// h0..h3, using branch-free table-free Karatsuba carry-less multiplication (zero defmacro overhead).
// local
func ghashLoop(data string, off int64, end int64, segs []struct{ Head string; Tail int64 }, h0 int64, h1 int64, h2 int64, h3 int64, y0 int64, y1 int64, y2 int64, y3 int64) string {
	rem := alWrap((end - off))
	if (rem >= 16) {
		a0 := (y0 ^ bswap32(bytesU32At(data, off)))
		a1 := (y1 ^ bswap32(bytesU32At(data, alWrap((off + 4)))))
		a2 := (y2 ^ bswap32(bytesU32At(data, alWrap((off + 8)))))
		a3 := (y3 ^ bswap32(bytesU32At(data, alWrap((off + 12)))))
		pl_u1 := a2
		pl_u0 := a3
		pl_v1 := h2
		pl_v0 := h3
		pl_l_x := pl_u0
		pl_l_y := pl_v0
		pl_l_xa := (pl_l_x & 1227133513)
		pl_l_xb := (pl_l_x & 2454267026)
		pl_l_xc := (pl_l_x & 613566756)
		pl_l_rl := clmul32x16(pl_l_xa, pl_l_xb, pl_l_xc, (pl_l_y & 65535))
		pl_l_rh := clmul32x16(pl_l_xa, pl_l_xb, pl_l_xc, alShr(pl_l_y, 16))
		pl_l0 := ((pl_l_rl ^ alWrap(alShl(pl_l_rh, 16))) & 4294967295)
		pl_l1 := (alShr(pl_l_rh, 16) ^ alShr(pl_l_rl, 32))
		pl_h_x := pl_u1
		pl_h_y := pl_v1
		pl_h_xa := (pl_h_x & 1227133513)
		pl_h_xb := (pl_h_x & 2454267026)
		pl_h_xc := (pl_h_x & 613566756)
		pl_h_rl := clmul32x16(pl_h_xa, pl_h_xb, pl_h_xc, (pl_h_y & 65535))
		pl_h_rh := clmul32x16(pl_h_xa, pl_h_xb, pl_h_xc, alShr(pl_h_y, 16))
		pl_h0 := ((pl_h_rl ^ alWrap(alShl(pl_h_rh, 16))) & 4294967295)
		pl_h1 := (alShr(pl_h_rh, 16) ^ alShr(pl_h_rl, 32))
		pl_m_x := (pl_u0 ^ pl_u1)
		pl_m_y := (pl_v0 ^ pl_v1)
		pl_m_xa := (pl_m_x & 1227133513)
		pl_m_xb := (pl_m_x & 2454267026)
		pl_m_xc := (pl_m_x & 613566756)
		pl_m_rl := clmul32x16(pl_m_xa, pl_m_xb, pl_m_xc, (pl_m_y & 65535))
		pl_m_rh := clmul32x16(pl_m_xa, pl_m_xb, pl_m_xc, alShr(pl_m_y, 16))
		pl_m0 := ((pl_m_rl ^ alWrap(alShl(pl_m_rh, 16))) & 4294967295)
		pl_m1 := (alShr(pl_m_rh, 16) ^ alShr(pl_m_rl, 32))
		pl3 := pl_h1
		pl2 := (pl_h0 ^ (pl_m1 ^ (pl_l1 ^ pl_h1)))
		pl1 := (pl_l1 ^ (pl_m0 ^ (pl_l0 ^ pl_h0)))
		pl0 := pl_l0
		ph_u1 := a0
		ph_u0 := a1
		ph_v1 := h0
		ph_v0 := h1
		ph_l_x := ph_u0
		ph_l_y := ph_v0
		ph_l_xa := (ph_l_x & 1227133513)
		ph_l_xb := (ph_l_x & 2454267026)
		ph_l_xc := (ph_l_x & 613566756)
		ph_l_rl := clmul32x16(ph_l_xa, ph_l_xb, ph_l_xc, (ph_l_y & 65535))
		ph_l_rh := clmul32x16(ph_l_xa, ph_l_xb, ph_l_xc, alShr(ph_l_y, 16))
		ph_l0 := ((ph_l_rl ^ alWrap(alShl(ph_l_rh, 16))) & 4294967295)
		ph_l1 := (alShr(ph_l_rh, 16) ^ alShr(ph_l_rl, 32))
		ph_h_x := ph_u1
		ph_h_y := ph_v1
		ph_h_xa := (ph_h_x & 1227133513)
		ph_h_xb := (ph_h_x & 2454267026)
		ph_h_xc := (ph_h_x & 613566756)
		ph_h_rl := clmul32x16(ph_h_xa, ph_h_xb, ph_h_xc, (ph_h_y & 65535))
		ph_h_rh := clmul32x16(ph_h_xa, ph_h_xb, ph_h_xc, alShr(ph_h_y, 16))
		ph_h0 := ((ph_h_rl ^ alWrap(alShl(ph_h_rh, 16))) & 4294967295)
		ph_h1 := (alShr(ph_h_rh, 16) ^ alShr(ph_h_rl, 32))
		ph_m_x := (ph_u0 ^ ph_u1)
		ph_m_y := (ph_v0 ^ ph_v1)
		ph_m_xa := (ph_m_x & 1227133513)
		ph_m_xb := (ph_m_x & 2454267026)
		ph_m_xc := (ph_m_x & 613566756)
		ph_m_rl := clmul32x16(ph_m_xa, ph_m_xb, ph_m_xc, (ph_m_y & 65535))
		ph_m_rh := clmul32x16(ph_m_xa, ph_m_xb, ph_m_xc, alShr(ph_m_y, 16))
		ph_m0 := ((ph_m_rl ^ alWrap(alShl(ph_m_rh, 16))) & 4294967295)
		ph_m1 := (alShr(ph_m_rh, 16) ^ alShr(ph_m_rl, 32))
		ph3 := ph_h1
		ph2 := (ph_h0 ^ (ph_m1 ^ (ph_l1 ^ ph_h1)))
		ph1 := (ph_l1 ^ (ph_m0 ^ (ph_l0 ^ ph_h0)))
		ph0 := ph_l0
		pm_u1 := (a0 ^ a2)
		pm_u0 := (a1 ^ a3)
		pm_v1 := (h0 ^ h2)
		pm_v0 := (h1 ^ h3)
		pm_l_x := pm_u0
		pm_l_y := pm_v0
		pm_l_xa := (pm_l_x & 1227133513)
		pm_l_xb := (pm_l_x & 2454267026)
		pm_l_xc := (pm_l_x & 613566756)
		pm_l_rl := clmul32x16(pm_l_xa, pm_l_xb, pm_l_xc, (pm_l_y & 65535))
		pm_l_rh := clmul32x16(pm_l_xa, pm_l_xb, pm_l_xc, alShr(pm_l_y, 16))
		pm_l0 := ((pm_l_rl ^ alWrap(alShl(pm_l_rh, 16))) & 4294967295)
		pm_l1 := (alShr(pm_l_rh, 16) ^ alShr(pm_l_rl, 32))
		pm_h_x := pm_u1
		pm_h_y := pm_v1
		pm_h_xa := (pm_h_x & 1227133513)
		pm_h_xb := (pm_h_x & 2454267026)
		pm_h_xc := (pm_h_x & 613566756)
		pm_h_rl := clmul32x16(pm_h_xa, pm_h_xb, pm_h_xc, (pm_h_y & 65535))
		pm_h_rh := clmul32x16(pm_h_xa, pm_h_xb, pm_h_xc, alShr(pm_h_y, 16))
		pm_h0 := ((pm_h_rl ^ alWrap(alShl(pm_h_rh, 16))) & 4294967295)
		pm_h1 := (alShr(pm_h_rh, 16) ^ alShr(pm_h_rl, 32))
		pm_m_x := (pm_u0 ^ pm_u1)
		pm_m_y := (pm_v0 ^ pm_v1)
		pm_m_xa := (pm_m_x & 1227133513)
		pm_m_xb := (pm_m_x & 2454267026)
		pm_m_xc := (pm_m_x & 613566756)
		pm_m_rl := clmul32x16(pm_m_xa, pm_m_xb, pm_m_xc, (pm_m_y & 65535))
		pm_m_rh := clmul32x16(pm_m_xa, pm_m_xb, pm_m_xc, alShr(pm_m_y, 16))
		pm_m0 := ((pm_m_rl ^ alWrap(alShl(pm_m_rh, 16))) & 4294967295)
		pm_m1 := (alShr(pm_m_rh, 16) ^ alShr(pm_m_rl, 32))
		pm3 := pm_h1
		pm2 := (pm_h0 ^ (pm_m1 ^ (pm_l1 ^ pm_h1)))
		pm1 := (pm_l1 ^ (pm_m0 ^ (pm_l0 ^ pm_h0)))
		pm0 := pm_l0
		p2 := (pl2 ^ (pm0 ^ (pl0 ^ ph0)))
		p3 := (pl3 ^ (pm1 ^ (pl1 ^ ph1)))
		p4 := (ph0 ^ (pm2 ^ (pl2 ^ ph2)))
		p5 := (ph1 ^ (pm3 ^ (pl3 ^ ph3)))
		d0 := (alWrap(alShl(pl0, 1)) & 4294967295)
		d1 := ((alWrap(alShl(pl1, 1)) | alShr(pl0, 31)) & 4294967295)
		d2 := ((alWrap(alShl(p2, 1)) | alShr(pl1, 31)) & 4294967295)
		d3 := ((alWrap(alShl(p3, 1)) | alShr(p2, 31)) & 4294967295)
		e3 := (((alWrap(alShl(d0, 31)) ^ alWrap(alShl(d0, 30))) ^ alWrap(alShl(d0, 25))) & 4294967295)
		f0 := ((e3 ^ alShr(e3, 1)) ^ (alShr(e3, 2) ^ alShr(e3, 7)))
		z0 := ((((alWrap(alShl(ph3, 1)) | alShr(ph2, 31)) & 4294967295) ^ f0) ^ ((d3 ^ alShr(d3, 1)) ^ (alShr(d3, 2) ^ alShr(d3, 7))))
		z1 := (((alWrap(alShl(ph2, 1)) | alShr(p5, 31)) & 4294967295) ^ ((d2 ^ shr128Word(d3, d2, 1)) ^ (shr128Word(d3, d2, 2) ^ shr128Word(d3, d2, 7))))
		z2 := (((alWrap(alShl(p5, 1)) | alShr(p4, 31)) & 4294967295) ^ ((d1 ^ shr128Word(d2, d1, 1)) ^ (shr128Word(d2, d1, 2) ^ shr128Word(d2, d1, 7))))
		z3 := (((alWrap(alShl(p4, 1)) | alShr(p3, 31)) & 4294967295) ^ ((d0 ^ shr128Word(d1, d0, 1)) ^ (shr128Word(d1, d0, 2) ^ shr128Word(d1, d0, 7))))
		return ghashLoop(data, alWrap((off + 16)), end, segs, h0, h1, h2, h3, z0, z1, z2, z3)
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

// AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32.
// local
func tlsCipherKeyLen(cipher int64) int64 {
	if (cipher == 4865) {
		return 16
	} else {
		return 32
	}
}

// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
func hkdfExtract(salt string, ikm string) string {
	return hmacSha256(salt, ikm)
}

// Derive HKDF blocks with a one-byte counter that terminates before it can wrap.
// local
func hkdfExpandLoop(prk string, info string, n int64, i int64, prev string, acc string) string {
	if (alLen(acc) >= n) {
		return alSub(acc, 0, n)
	} else {
		block := hmacSha256(prk, alCat(prev, info, bytesByte(i)))
		return hkdfExpandLoop(prk, info, n, alWrap((i + 1)), block, alCat(acc, block))
	}
}

// Expand up to 255 SHA-256 blocks as required by RFC 5869.
func hkdfExpand(prk string, info string, length int64) string {
	if ((length < 0) || (length > 8160)) {
		panic("Invalid HKDF output length")
	} else {
		return hkdfExpandLoop(prk, info, length, 1, "", "")
	}
}

// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
func hkdfExpandLabel(secret string, label string, context string, length int64) string {
	tlsLabel := alCat("tls13 ", label)
	if (alEqual(label, "") ||
		(alLen(tlsLabel) > 255) ||
		(alLen(context) > 255) ||
		(length < 0) ||
		(length > 8160)) {
		panic("Invalid TLS HKDF label or length")
	} else {
		return hkdfExpand(
			secret,
			alCat(bytesU16Be(length), bytesByte(alLen(tlsLabel)), tlsLabel, bytesByte(alLen(context)), context),
			length,
		)
	}
}

// Derive-Secret for TLS 1.3 key schedule.
func deriveSecret(secret string, label string, messages string) string {
	return hkdfExpandLabel(secret, label, sha256(messages), 32)
}

// 32 zero bytes for HKDF inputs.
// local
func zeroKey() string {
	return zeroBytes(32)
}

// Derive TLS 1.3 handshake secrets; key-len is the suite AEAD key size (16 AES-128-GCM, 32 ChaCha20).
// local
func tls13DeriveHsSecrets(sharedSecret string, helloHash string, keyLen int64) map[AlSym]string {
	earlySecret := hkdfExtract(zeroKey(), zeroKey())
	derived := deriveSecret(earlySecret, "derived", "")
	hsSecret := hkdfExtract(derived, sharedSecret)
	cHs := hkdfExpandLabel(hsSecret, "c hs traffic", helloHash, 32)
	sHs := hkdfExpandLabel(hsSecret, "s hs traffic", helloHash, 32)
	cKey := hkdfExpandLabel(cHs, "key", "", keyLen)
	cIv := hkdfExpandLabel(cHs, "iv", "", 12)
	sKey := hkdfExpandLabel(sHs, "key", "", keyLen)
	sIv := hkdfExpandLabel(sHs, "iv", "", 12)
	return map[any]any{
		alSym("hs-secret"): hsSecret,
		alSym("c-hs"): cHs,
		alSym("s-hs"): sHs,
		alSym("c-key"): cKey,
		alSym("c-iv"): cIv,
		alSym("s-key"): sKey,
		alSym("s-iv"): sIv,
	}
}

// Derive TLS 1.3 application secrets from the hash through server Finished, with suite key-len.
// local
func tls13DeriveAppSecrets(hsSecret string, fullHash string, keyLen int64) map[AlSym]string {
	derived := deriveSecret(hsSecret, "derived", "")
	master := hkdfExtract(derived, zeroKey())
	cAp := hkdfExpandLabel(master, "c ap traffic", fullHash, 32)
	sAp := hkdfExpandLabel(master, "s ap traffic", fullHash, 32)
	cKey := hkdfExpandLabel(cAp, "key", "", keyLen)
	cIv := hkdfExpandLabel(cAp, "iv", "", 12)
	sKey := hkdfExpandLabel(sAp, "key", "", keyLen)
	sIv := hkdfExpandLabel(sAp, "iv", "", 12)
	return map[any]any{
		alSym("c-key"): cKey,
		alSym("c-iv"): cIv,
		alSym("s-key"): sKey,
		alSym("s-iv"): sIv,
		alSym("c-ap"): cAp,
		alSym("s-ap"): sAp,
	}
}

// Compute finished verify data.
// local
func tls13FinishedVerify(baseKey string, th string) string {
	fk := hkdfExpandLabel(baseKey, "finished", "", 32)
	return hmacSha256(fk, th)
}

// Add two SHA-512 words, propagating the low-lane carry before truncating.
// local
func word64Add(a Word64, b Word64) Word64 {
	lo := alWrap((word64Lo(a) + word64Lo(b)))
	return makeWord64(u32(alWrap((alWrap((word64Hi(a) + word64Hi(b))) + alShr(lo, 32)))), u32(lo))
}

// Rotate right across the two lanes; SHA-512 never requests a multiple of 32.
// local
func word64Rotr(v Word64, n int64) Word64 {
	lo := word64Lo(v)
	hi := word64Hi(v)
	a := func() any { if (n < 32) { return hi }; return lo }()
	b := func() any { if (n < 32) { return lo }; return hi }()
	k := (n & 31)
	return makeWord64(
		u32((alShr(a, k) | alWrap(alShl(b, alWrap((32 - k)))))),
		u32((alShr(b, k) | alWrap(alShl(a, alWrap((32 - k)))))),
	)
}

// Shift by the public schedule count, which is always strictly between zero and 32.
// local
func word64Shr(v Word64, n int64) Word64 {
	return makeWord64(
		alShr(word64Hi(v), n),
		u32((alShr(word64Lo(v), n) | alWrap(alShl(word64Hi(v), alWrap((32 - n)))))),
	)
}

// XOR the three outputs of a SHA-512 sigma function without extra intermediate words.
// local
func word64Xor3(a Word64, b Word64, c Word64) Word64 {
	return makeWord64(
		((word64Hi(a) ^ word64Hi(b)) ^ word64Hi(c)),
		((word64Lo(a) ^ word64Lo(b)) ^ word64Lo(c)),
	)
}

// Select y or z bitwise with x as the per-lane mask.
// local
func choose32(x int64, y int64, z int64) int64 {
	return (z ^ (x & (y ^ z)))
}

// Apply SHA-512's choose operation independently to the two lanes.
// local
func sha512Ch(x Word64, y Word64, z Word64) Word64 {
	return makeWord64(
		choose32(word64Hi(x), word64Hi(y), word64Hi(z)),
		choose32(word64Lo(x), word64Lo(y), word64Lo(z)),
	)
}

// Take the majority of three bits in parallel across a lane.
// local
func majority32(x int64, y int64, z int64) int64 {
	return ((x & y) | ((x | y) & z))
}

// Apply SHA-512's majority operation independently to the two lanes.
// local
func sha512Maj(x Word64, y Word64, z Word64) Word64 {
	return makeWord64(
		majority32(word64Hi(x), word64Hi(y), word64Hi(z)),
		majority32(word64Lo(x), word64Lo(y), word64Lo(z)),
	)
}

// SHA-512 lowercase sigma0 combines shifts used by the message schedule.
// local
func sha512S0(x Word64) Word64 {
	return word64Xor3(word64Rotr(x, 1), word64Rotr(x, 8), word64Shr(x, 7))
}

// SHA-512 lowercase sigma1 combines shifts used by the message schedule.
// local
func sha512S1(x Word64) Word64 {
	return word64Xor3(word64Rotr(x, 19), word64Rotr(x, 61), word64Shr(x, 6))
}

// SHA-512 uppercase Sigma0 mixes the a lane of the compressor.
// local
func sha512CapS0(x Word64) Word64 {
	return word64Xor3(word64Rotr(x, 28), word64Rotr(x, 34), word64Rotr(x, 39))
}

// SHA-512 uppercase Sigma1 mixes the e lane of the compressor.
// local
func sha512CapS1(x Word64) Word64 {
	return word64Xor3(word64Rotr(x, 14), word64Rotr(x, 18), word64Rotr(x, 41))
}

// Read a 32-bit word in SHA-512's big-endian wire order.
// local
func u32BeAt(s string, i int64) int64 {
	return (alWrap(alShl(u16BeAt(s, i), 16)) | u16BeAt(s, alWrap((i + 2))))
}

// Read a full packed word without needing an unsigned integer type.
// local
func getU64Be(s string, i int64) Word64 {
	return makeWord64(u32BeAt(s, i), u32BeAt(s, alWrap((i + 4))))
}

// SHA-512 round constants.
// local
func sha512K() []Word64 /* len=80 */ {
	return []any{
		makeWord64(1116352408, 3609767458),
		makeWord64(1899447441, 602891725),
		makeWord64(3049323471, 3964484399),
		makeWord64(3921009573, 2173295548),
		makeWord64(961987163, 4081628472),
		makeWord64(1508970993, 3053834265),
		makeWord64(2453635748, 2937671579),
		makeWord64(2870763221, 3664609560),
		makeWord64(3624381080, 2734883394),
		makeWord64(310598401, 1164996542),
		makeWord64(607225278, 1323610764),
		makeWord64(1426881987, 3590304994),
		makeWord64(1925078388, 4068182383),
		makeWord64(2162078206, 991336113),
		makeWord64(2614888103, 633803317),
		makeWord64(3248222580, 3479774868),
		makeWord64(3835390401, 2666613458),
		makeWord64(4022224774, 944711139),
		makeWord64(264347078, 2341262773),
		makeWord64(604807628, 2007800933),
		makeWord64(770255983, 1495990901),
		makeWord64(1249150122, 1856431235),
		makeWord64(1555081692, 3175218132),
		makeWord64(1996064986, 2198950837),
		makeWord64(2554220882, 3999719339),
		makeWord64(2821834349, 766784016),
		makeWord64(2952996808, 2566594879),
		makeWord64(3210313671, 3203337956),
		makeWord64(3336571891, 1034457026),
		makeWord64(3584528711, 2466948901),
		makeWord64(113926993, 3758326383),
		makeWord64(338241895, 168717936),
		makeWord64(666307205, 1188179964),
		makeWord64(773529912, 1546045734),
		makeWord64(1294757372, 1522805485),
		makeWord64(1396182291, 2643833823),
		makeWord64(1695183700, 2343527390),
		makeWord64(1986661051, 1014477480),
		makeWord64(2177026350, 1206759142),
		makeWord64(2456956037, 344077627),
		makeWord64(2730485921, 1290863460),
		makeWord64(2820302411, 3158454273),
		makeWord64(3259730800, 3505952657),
		makeWord64(3345764771, 106217008),
		makeWord64(3516065817, 3606008344),
		makeWord64(3600352804, 1432725776),
		makeWord64(4094571909, 1467031594),
		makeWord64(275423344, 851169720),
		makeWord64(430227734, 3100823752),
		makeWord64(506948616, 1363258195),
		makeWord64(659060556, 3750685593),
		makeWord64(883997877, 3785050280),
		makeWord64(958139571, 3318307427),
		makeWord64(1322822218, 3812723403),
		makeWord64(1537002063, 2003034995),
		makeWord64(1747873779, 3602036899),
		makeWord64(1955562222, 1575990012),
		makeWord64(2024104815, 1125592928),
		makeWord64(2227730452, 2716904306),
		makeWord64(2361852424, 442776044),
		makeWord64(2428436474, 593698344),
		makeWord64(2756734187, 3733110249),
		makeWord64(3204031479, 2999351573),
		makeWord64(3329325298, 3815920427),
		makeWord64(3391569614, 3928383900),
		makeWord64(3515267271, 566280711),
		makeWord64(3940187606, 3454069534),
		makeWord64(4118630271, 4000239992),
		makeWord64(116418474, 1914138554),
		makeWord64(174292421, 2731055270),
		makeWord64(289380356, 3203993006),
		makeWord64(460393269, 320620315),
		makeWord64(685471733, 587496836),
		makeWord64(852142971, 1086792851),
		makeWord64(1017036298, 365543100),
		makeWord64(1126000580, 2618297676),
		makeWord64(1288033470, 3409855158),
		makeWord64(1501505948, 4234509866),
		makeWord64(1607167915, 987167468),
		makeWord64(1816402316, 1246189591),
	}
}

// SHA-512 initial hash values.
// local
func sha512H0() []Word64 /* len=8 */ {
	return []any{
		makeWord64(1779033703, 4089235720),
		makeWord64(3144134277, 2227873595),
		makeWord64(1013904242, 4271175723),
		makeWord64(2773480762, 1595750129),
		makeWord64(1359893119, 2917565137),
		makeWord64(2600822924, 725511199),
		makeWord64(528734635, 4215389547),
		makeWord64(1541459225, 327033209),
	}
}

// Pad message for SHA-512.
// local
func sha512Pad(msg string) string {
	ml := alLen(msg)
	mlBits := (ml * 8)
	padded := alCat(msg, bytesByte(128))
	pl := alLen(padded)
	rem := alMod(pl, 128)
	zerosNeeded := func() any { if (alInt(rem) > 112) { return alWrap((240 - alInt(rem))) }; return alWrap((112 - alInt(rem))) }()
	padded_2 := alCat(padded, zeroBytes(zerosNeeded))
	padded_3 := alCat(padded_2, bytesU64(0), bytesU32Be(alDiv(mlBits, 4294967296)), bytesU32Be(alMod(mlBits, 4294967296)))
	return padded_3
}

// Fill the 80-word message schedule, with the first 16 words loaded from the block.
// local
func sha512Schedule(msg string, off int64, i int64, w []Word64 /* len=80 */) []Word64 /* len=80 */ {
	if (i == 80) {
		return w
	} else {
		x := func() any {
			if (i < 16) {
				return getU64Be(msg, alWrap((off + alWrap((i * 8)))))
			} else {
				return word64Add(
					word64Add(sha512S1(alAt(w, alWrap((i - 2)))), alAt(w, alWrap((i - 7)))),
					word64Add(sha512S0(alAt(w, alWrap((i - 15)))), alAt(w, alWrap((i - 16)))),
				)
			}
		}()
		return sha512Schedule(msg, off, alWrap((i + 1)), alPut(w, i, x))
	}
}

// Compress 80 rounds, then add the chaining state modulo 2^64.
// local
func sha512Rounds(k []Word64 /* len=80 */, w []Word64 /* len=80 */, h []Word64 /* len=8 */, i int64, a Word64, b Word64, c Word64, d Word64, e Word64, f Word64, g Word64, hh Word64) []Word64 /* len=8 */ {
	if (i == 80) {
		return []any{
			word64Add(alAt(h, 0), a),
			word64Add(alAt(h, 1), b),
			word64Add(alAt(h, 2), c),
			word64Add(alAt(h, 3), d),
			word64Add(alAt(h, 4), e),
			word64Add(alAt(h, 5), f),
			word64Add(alAt(h, 6), g),
			word64Add(alAt(h, 7), hh),
		}
	} else {
		t1 := word64Add(
			word64Add(word64Add(hh, sha512CapS1(e)), sha512Ch(e, f, g)),
			word64Add(alAt(k, i), alAt(w, i)),
		)
		t2 := word64Add(sha512CapS0(a), sha512Maj(a, b, c))
		return sha512Rounds(k, w, h, alWrap((i + 1)), word64Add(t1, t2), a, b, c, word64Add(d, t1), e, f, g)
	}
}

// Walk SHA-512 blocks without copying a block or rebuilding round constants.
// local
func sha512Loop(msg string, off int64, k []Word64 /* len=80 */, h []Word64 /* len=8 */) string {
	if (off >= alLen(msg)) {
		return alCat(word64Be(alAt(h, 0)), word64Be(alAt(h, 1)), word64Be(alAt(h, 2)), word64Be(alAt(h, 3)), word64Be(alAt(h, 4)), word64Be(alAt(h, 5)), word64Be(alAt(h, 6)), word64Be(alAt(h, 7)))
	} else {
		z := makeWord64(0, 0)
		w := sha512Schedule(
			msg,
			off,
			0,
			[]any{
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
			},
		)
		return sha512Loop(
			msg,
			alWrap((off + 128)),
			k,
			sha512Rounds(
				k,
				w,
				h,
				0,
				alAt(h, 0),
				alAt(h, 1),
				alAt(h, 2),
				alAt(h, 3),
				alAt(h, 4),
				alAt(h, 5),
				alAt(h, 6),
				alAt(h, 7),
			),
		)
	}
}

// Compute the raw, 64-byte SHA-512 digest.
func sha512(msg string) string {
	return sha512Loop(sha512Pad(msg), 0, sha512K(), sha512H0())
}

// Twice the Edwards constant, used in the extended-coordinate addition formula.
// local
func edD2() Field {
	return alVecFromList([]any{
		61785,
		4953,
		108261,
		56698,
		15125,
		54292,
		98386,
		24577,
		62417,
		31095,
		25504,
		105699,
		93695,
		52962,
		36891,
	})
}

// Ed25519 curve constant d = -121665 / 121666 mod p.
// local
func edD() Field {
	return alVecFromList([]any{
		96419,
		68012,
		54130,
		93885,
		7562,
		27146,
		114729,
		77824,
		96744,
		15547,
		78288,
		118385,
		46847,
		92017,
		83981,
	})
}

// Ed25519 base point y coordinate (4/5 mod p).
// local
func edBy() Field {
	return alVecFromList([]any{
		26200,
		78643,
		104857,
		52428,
		26214,
		78643,
		104857,
		52428,
		26214,
		78643,
		104857,
		52428,
		26214,
		78643,
		104857,
	})
}

// RFC 8032 square root of -1, used when the first root candidate has the opposite square.
// local
func edSqrtMinusOne() Field {
	return alVecFromList([]any{
		41136,
		107783,
		100041,
		71837,
		65095,
		13673,
		68704,
		85598,
		130007,
		19614,
		54080,
		123237,
		64541,
		74754,
		44556,
	})
}

// Compute v^((p-5)/8) using 251 squares and 11 general products.
// local
func edPow22523(v Field) Field {
	return fpMul(fpSquares(alHead(fpChain250(v)), 2), v)
}

// Ed25519 base point x coordinate.
// local
func edBx() Field {
	return alVecFromList([]any{
		120090,
		18322,
		101208,
		22826,
		23163,
		66729,
		45853,
		47314,
		120540,
		71934,
		10552,
		32728,
		55013,
		112286,
		34212,
	})
}

// Ed25519 base point in extended coordinates (x, y, z, t).
// local
func edB() []Field {
	return []any{edBx(), edBy(), fpSmall(1), fpMul(edBx(), edBy())}
}

// Ed25519 identity point.
// local
func edIdentity() []Field {
	return []any{fpSmall(0), fpSmall(1), fpSmall(1), fpSmall(0)}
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

// Copy the four 15-limb coordinates of one point into its 60-limb slot of a flat table.
// local
func edTableStore(tbl []int64 /* len=960 */, pt []Field, base int64, i int64) []int64 /* len=960 */ {
	if (i == 60) {
		return tbl
	} else {
		var tbl_2 []int64 /* len=960 */ = alPut(tbl, alWrap((base + i)), alVecRef(nth(alWrap(alDiv(i, 15)), pt), alMod(i, 15)))
		return edTableStore(tbl_2, pt, base, alWrap((i + 1)))
	}
}

// Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry.
// local
func edTableFill(tbl []int64 /* len=960 */, p []Field, prev []Field, j int64) []int64 /* len=960 */ {
	if (j == 16) {
		return tbl
	} else {
		cur := func() any { if (j == 2) { return edPointDouble(p) }; return edPointAdd(prev, p) }()
		var tbl_2 []int64 /* len=960 */ = edTableStore(tbl, cur, alWrap((j * 60)), 0)
		return edTableFill(tbl_2, p, cur, alWrap((j + 1)))
	}
}

// Precompute [0]P..[15]P as one 960-limb table for the radix-16 fixed-window multiplication.
// local
func edTable(p []Field) []int64 /* len=960 */ {
	var tbl []int64 /* len=960 */ = edTableStore(i64VecMake(960, 0), edIdentity(), 0, 0)
	var tbl_2 []int64 /* len=960 */ = edTableStore(tbl, p, 60, 0)
	return edTableFill(tbl_2, p, p, 2)
}

// Build all-ones/all-zero masks for a secret digit with arithmetic only, so no entry choice branches.
// local
func edDigitMasks(digit int64, m []int64 /* len=16 */, j int64) []int64 /* len=16 */ {
	if (j == 16) {
		return m
	} else {
		var m_2 []int64 /* len=16 */ = alPut(m, j, alWrap((0 - (alShr(alWrap(((j ^ digit) - 1)), 8) & 1))))
		return edDigitMasks(digit, m_2, alWrap((j + 1)))
	}
}

// OR one limb of every table entry under its mask; all sixteen entries are read for every digit.
// local
func edTableLimb(tbl []int64 /* len=960 */, masks []int64 /* len=16 */, off int64, j int64, acc int64) int64 {
	if (j == 16) {
		return acc
	} else {
		return edTableLimb(
			tbl,
			masks,
			alWrap((off + 60)),
			alWrap((j + 1)),
			(acc | (alVecRef(masks, j) & alVecRef(tbl, off))),
		)
	}
}

// Materialize coordinate c of the selected entry, either under masks or (masks nil) by direct index.
// local
func edTableCoord(tbl []int64 /* len=960 */, masks *[]int64 /* len=16 */, digit int64, c int64, v []int64 /* len=15 */, i int64) Field {
	if (i == 15) {
		return v
	} else {
		off := alWrap((alWrap((c * 15)) + i))
		x := func() any { if (masks == nil) { return alVecRef(tbl, alWrap((alWrap((digit * 60)) + off))) }; return edTableLimb(tbl, masks, off, 0, 0) }()
		var v_2 []int64 /* len=15 */ = alPut(v, i, x)
		return edTableCoord(tbl, masks, digit, c, v_2, alWrap((i + 1)))
	}
}

// Read [digit]P; secret digits use the constant-time masked scan, public ones a direct index.
// local
func edTableEntry(tbl []int64 /* len=960 */, digit int64, secret bool) []Field {
	masks := func() any { if alTruthy(secret) { return edDigitMasks(digit, i64VecMake(16, 0), 0) }; return nil }()
	return []any{
		edTableCoord(tbl, masks, digit, 0, i64VecMake(15, 0), 0),
		edTableCoord(tbl, masks, digit, 1, i64VecMake(15, 0), 0),
		edTableCoord(tbl, masks, digit, 2, i64VecMake(15, 0), 0),
		edTableCoord(tbl, masks, digit, 3, i64VecMake(15, 0), 0),
	}
}

// Four dedicated doublings and one complete addition per nibble, from the top nibble down, for every scalar.
// local
func edWindowLoop(scalar string, tbl []int64 /* len=960 */, secret bool, w int64, acc []Field) []Field {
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
func edScalarmult(scalar string, tbl []int64 /* len=960 */, secret bool) []Field {
	return edWindowLoop(scalar, tbl, secret, 63, edIdentity())
}

// The masked and direct table walks must agree, including the all-ones digit and [L]B = identity.
// local
func edWindowSelfCheck() bool {
	tbl := edTable(edB())
	k := alCat(bytesU64(-1), bytesU64(81985529216486895), zeroBytes(15), bytesByte(15))
	lb := decimalToLe32("7237005577332262213973186563042994240857116359379907606001950938285454250989")
	return (alEqual(edEncodePoint(edScalarmult(k, tbl, true)), edEncodePoint(edScalarmult(k, tbl, nil))) &&
		alEqual(edEncodePoint(edScalarmult(lb, tbl, true)), edEncodePoint(edIdentity())))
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
func edDecodePoint(s string) *[]Field {
	rawY := alCat(alSub(s, 0, 31), bytesByte((alAt(s, 31) & 127)))
	y := fpLoad(rawY, 0, i64VecMake(15, 0))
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
}

// Expand Ed25519 secret: returns (cons scalar prefix).
// local
func edExpandSecret(seed string) struct{ Head string; Tail string } {
	h := sha512(seed)
	aBytes := alSub(h, 0, 32)
	b0 := (alAt(aBytes, 0) & 248)
	b31 := ((alAt(aBytes, 31) & 63) | 64)
	a := alCat(bytesByte(b0), alSub(aBytes, 1, 31), bytesByte(b31))
	return alCons(a, alSub(h, 32, 64))
}

// Compute Ed25519 public key from seed with the constant-time base-point multiplication.
// local
func ed25519Pubkey(seed string) string {
	expanded := edExpandSecret(seed)
	a := alHead(expanded)
	return edEncodePoint(edScalarmult(a, edTable(edB()), true))
}

// Reduce the 64-byte little-endian hash modulo the group order.
// local
func edHashToScalar(h string) string {
	return decimalToLe32(alStr(alMod((alInt(le32Decimal(alSub(h, 0, 32))) + (alBigInt("115792089237316195423570985008687907853269984665640564039457584007913129639936") * alInt(le32Decimal(alSub(h, 32, 64))))), alBigInt("7237005577332262213973186563042994240857116359379907606001950938285454250989"))))
}

// Sign a message with Ed25519 (returns 64-byte signature). Both secret scalar multiplications
// share one base-point table and use the masked fixed-window lookup, so no table read depends on a key bit.
func ed25519Sign(seed string, msg string) string {
	if (!(alLen(seed) == 32)) {
		panic("Ed25519 requires a 32-byte seed")
	} else {
		expanded := edExpandSecret(seed)
		a := alHead(expanded)
		prefix := alTail(expanded)
		btbl := edTable(edB())
		pub := edEncodePoint(edScalarmult(a, btbl, true))
		rHash := sha512(alCat(prefix, msg))
		rSc := edHashToScalar(rHash)
		rEnc := edEncodePoint(edScalarmult(rSc, btbl, true))
		kHash := sha512(alCat(rEnc, pub, msg))
		k := edHashToScalar(kHash)
		sv := decimalToLe32(alStr(alMod((alInt(le32Decimal(rSc)) + (alInt(le32Decimal(k)) * alInt(le32Decimal(a)))), alBigInt("7237005577332262213973186563042994240857116359379907606001950938285454250989"))))
		return alCat(rEnc, sv)
	}
}

// Three dedicated doublings detect pure torsion without a 256-step multiplication or affine encoding.
// local
func edSmallOrder(p []Field) bool {
	q := edPointDouble(p)
	q_2 := edPointDouble(q)
	q_3 := edPointDouble(q_2)
	return alAnd(fpEq(nth(0, q_3), fpSmall(0)), func() any { return fpEq(nth(1, q_3), nth(2, q_3)) })
}

// Compare two extended points projectively without computing two field inverses.
// local
func edPointEq(a []Field, b []Field) bool {
	az := nth(2, a)
	bz := nth(2, b)
	return alAnd(
		fpEq(fpMul(nth(0, a), bz), fpMul(nth(0, b), az)),
		func() any {
			return fpEq(fpMul(nth(1, a), bz), fpMul(nth(1, b), az))
		},
	)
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
				sb := edScalarmult(sv, edTable(edB()), nil)
				ka := edScalarmult(k, edTable(a), nil)
				return edPointEq(sb, edPointAdd(r, ka))
			}
		}
	}
}

// Multiply a nonnegative decimal string by 256 and add one byte using fixnum digits.
// local
func decimalMulByteLoop(s string, i int64, carry int64, acc string) string {
	if (i < 0) {
		if (carry == 0) {
			return acc
		} else {
			return alCat(alStr(carry), acc)
		}
	} else {
		v := alWrap((alWrap((alWrap((alAt(s, i) - 48)) * 256)) + carry))
		digit := alMod(v, 10)
		return decimalMulByteLoop(
			s,
			alWrap((i - 1)),
			alWrap(alDiv(v, 10)),
			alCat(bytesByte(alWrap((48 + digit))), acc),
		)
	}
}

// Decode bytes to a decimal string so arbitrary integers never cross a typed boundary.
// local
func beToDecimalLoop(s string, i int64, v string) string {
	if (i >= alLen(s)) {
		return v
	} else {
		return beToDecimalLoop(
			s,
			alWrap((i + 1)),
			decimalMulByteLoop(v, alWrap((alLen(v) - 1)), alAt(s, i), ""),
		)
	}
}

// Emit fixed-width bytes while carrying the exact value as a decimal string.
// local
func intStringToBeLoop(v string, n int64, acc []string) string {
	if (n == 0) {
		return bytesConcat(acc)
	} else {
		number := alInt(v)
		return intStringToBeLoop(
			alStr(alDiv(number, 256)),
			alWrap((n - 1)),
			alCons(bytesByte(alInt(alMod(number, 256))), acc),
		)
	}
}

// Count significant bits while carrying the exact value as decimal text.
// local
func intBitLength(v string, n int64) int64 {
	number := alInt(v)
	if (number == 0) {
		return n
	} else {
		return intBitLength(alStr(alDiv(number, 2)), alWrap((n + 1)))
	}
}

// Binary modular exponentiation with exact state serialized across recursive calls.
// local
func modPowLoop(baseStr string, expStr string, mStr string, accStr string) string {
	base := alInt(baseStr)
	exp := alInt(expStr)
	m := alInt(mStr)
	acc := alInt(accStr)
	if (exp == 0) {
		return accStr
	} else {
		return modPowLoop(
			alStr(alMod((base * base), m)),
			alStr(alDiv(exp, 2)),
			mStr,
			alStr(func() any { if (alMod(exp, 2) == 1) { return alMod((acc * base), m) }; return acc }()),
		)
	}
}

// Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields: each function parses the coordinates
// it needs into local exact integers and binds the field prime p (115792...) or the group order n locally.
type P256Point struct {
	X string
	Y string
	Z string
}

func makeP256point(x string, y string, z string) P256Point {
	return P256Point{X: x, Y: y, Z: z}
}

// Return the P-256 identity point.
// local
func p256Infinity() P256Point {
	return makeP256point("0", "1", "0")
}

// Double a Jacobian point using the a=-3 formulas from SEC 1.
// local
func p256Double(p P256Point) P256Point {
	y := alInt(p256pointY(p))
	z := alInt(p256pointZ(p))
	if ((z == 0) || (y == 0)) {
		return p256Infinity()
	} else {
		pp := alBigInt("115792089210356248762697446949407573530086143415290314195533631308867097853951")
		x := alInt(p256pointX(p))
		yy := alMod((y * y), pp)
		yyyy := alMod((yy * yy), pp)
		zz := alMod((z * z), pp)
		s := alMod((4 * (x * yy)), pp)
		m := alMod((3 * (alMod((x - zz), pp) * alMod((x + zz), pp))), pp)
		nx := alMod(((m * m) - (2 * s)), pp)
		ny := alMod(((m * alMod((s - nx), pp)) - (8 * yyyy)), pp)
		nz := alMod((2 * (y * z)), pp)
		return makeP256point(alStr(nx), alStr(ny), alStr(nz))
	}
}

// Add two Jacobian points, handling identity, equality and opposite points explicitly.
// local
func p256Add(p P256Point, q P256Point) P256Point {
	pz := alInt(p256pointZ(p))
	qz := alInt(p256pointZ(q))
	if (pz == 0) {
		return q
	} else if (qz == 0) {
		return p
	} else {
		pp := alBigInt("115792089210356248762697446949407573530086143415290314195533631308867097853951")
		z1z1 := alMod((pz * pz), pp)
		z2z2 := alMod((qz * qz), pp)
		u1 := alMod((alInt(p256pointX(p)) * z2z2), pp)
		u2 := alMod((alInt(p256pointX(q)) * z1z1), pp)
		s1 := alMod((alInt(p256pointY(p)) * (qz * z2z2)), pp)
		s2 := alMod((alInt(p256pointY(q)) * (pz * z1z1)), pp)
		if (u1 == u2) {
			if (s1 == s2) {
				return p256Double(p)
			} else {
				return p256Infinity()
			}
		} else {
			h := alMod((u2 - u1), pp)
			r := alMod((s2 - s1), pp)
			hh := alMod((h * h), pp)
			hhh := alMod((h * hh), pp)
			v := alMod((u1 * hh), pp)
			nx := alMod((((r * r) - hhh) - (2 * v)), pp)
			ny := alMod(((r * alMod((v - nx), pp)) - (s1 * hhh)), pp)
			nz := alMod((h * (pz * qz)), pp)
			return makeP256point(alStr(nx), alStr(ny), alStr(nz))
		}
	}
}

// Multiply a public P-256 point with double-and-add using a serialized scalar.
// local
func p256MulLoop(kStr string, p P256Point, acc P256Point) P256Point {
	k := alInt(kStr)
	if (k == 0) {
		return acc
	} else {
		return p256MulLoop(
			alStr(alDiv(k, 2)),
			p256Double(p),
			func() any { if (alMod(k, 2) == 1) { return p256Add(acc, p) }; return acc }(),
		)
	}
}

// Convert a non-infinity Jacobian x coordinate to serialized affine form.
// local
func p256AffineX(p P256Point) string {
	pp := alBigInt("115792089210356248762697446949407573530086143415290314195533631308867097853951")
	zi := alInt(modPowLoop(alStr(alMod(alInt(p256pointZ(p)), pp)), alStr((pp - 2)), alStr(pp), "1"))
	zi2 := alMod((zi * zi), pp)
	return alStr(alMod((alInt(p256pointX(p)) * zi2), pp))
}

// Validate and decode an uncompressed SEC1 P-256 public point.
// local
func p256DecodePublic(wire string) *P256Point {
	if ((!(alLen(wire) == 65)) || (!(alAt(wire, 0) == 4))) {
		return nil
	} else {
		pp := alBigInt("115792089210356248762697446949407573530086143415290314195533631308867097853951")
		x := alInt(beToDecimalLoop(alSub(wire, 1, 33), 0, "0"))
		y := alInt(beToDecimalLoop(alSub(wire, 33, 65), 0, "0"))
		if ((x >= pp) ||
			(y >= pp) ||
			(!(alMod((y * y), pp) == alMod(((((x * x) * x) - (3 * x)) + alBigInt("41058363725152142129326129780047268409114441015993725554835256314039467401291")), pp)))) {
			return nil
		} else {
			return makeP256point(alStr(x), alStr(y), "1")
		}
	}
}

// Parse one canonical positive DER INTEGER and return its value and next offset.
// local
func derPositiveInteger(s string, off int64, end int64) *struct{ Head string; Tail int64 } {
	if ((alWrap((off + 2)) > end) || (!(alAt(s, off) == 2))) {
		return nil
	} else {
		n := alAt(s, alWrap((off + 1)))
		start := alWrap((off + 2))
		next := alWrap((start + n))
		if ((n == 0) ||
			(n >= 128) ||
			(next > end) ||
			(!((alAt(s, start) & 128) == 0)) ||
			((n > 1) && (alAt(s, start) == 0) && ((alAt(s, alWrap((start + 1))) & 128) == 0))) {
			return nil
		} else {
			return alCons(alStr(alInt(beToDecimalLoop(alSub(s, start, next), 0, "0"))), next)
		}
	}
}

// Parse a strict ECDSA-Sig-Value SEQUENCE containing exactly canonical r and s.
// local
func ecdsaDerRs(sig string) *struct{ Head string; Tail string } {
	if ((alLen(sig) < 6) ||
		(!(alAt(sig, 0) == 48)) ||
		(!(alAt(sig, 1) == alWrap((alLen(sig) - 2)))) ||
		(alLen(sig) >= 128)) {
		return nil
	} else {
		r := derPositiveInteger(sig, 2, alLen(sig))
		if (r == nil) {
			return nil
		} else {
			s := derPositiveInteger(sig, alTail(r), alLen(sig))
			if ((s == nil) || (!(alTail(s) == alLen(sig)))) {
				return nil
			} else {
				return alCons(alHead(r), alHead(s))
			}
		}
	}
}

// Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
func ecdsaP256Verify(publicKey string, msg string, signature string) bool {
	q := p256DecodePublic(publicKey)
	rs := ecdsaDerRs(signature)
	if ((q == nil) || (rs == nil)) {
		return nil
	} else {
		pn := alBigInt("115792089210356248762697446949407573529996955224135760342422259061068512044369")
		r := alInt(alHead(rs))
		s := alInt(alTail(rs))
		if ((r <= 0) || (r >= pn) || (s <= 0) || (s >= pn)) {
			return nil
		} else {
			w := alInt(modPowLoop(alStr(alMod(s, pn)), alStr((pn - 2)), alStr(pn), "1"))
			z := alInt(beToDecimalLoop(sha256(msg), 0, "0"))
			u1 := alMod((z * w), pn)
			u2 := alMod((r * w), pn)
			g := makeP256point(
				"48439561293906451759052585252797914202762949526041747995844080717082404635286",
				"36134250956749795798585127919587881956611106672985015071877198253568414405109",
				"1",
			)
			rpoint := p256Add(p256MulLoop(alStr(u1), g, p256Infinity()), p256MulLoop(alStr(u2), q, p256Infinity()))
			return ((!(alInt(p256pointZ(rpoint)) == 0)) && (alMod(alInt(p256AffineX(rpoint)), pn) == r))
		}
	}
}

// The NIST P-256 base point G in Jacobian form.
// local
func p256Generator() P256Point {
	return makeP256point(
		"48439561293906451759052585252797914202762949526041747995844080717082404635286",
		"36134250956749795798585127919587881956611106672985015071877198253568414405109",
		"1",
	)
}

// Montgomery ladder over the 33-byte big-endian scalar kb from bit i down to 0, keeping r1 = r0 + G.
// Each step performs exactly one add and one double whatever the bit, so the step sequence is fixed.
// local
func p256Ladder(kb string, i int64, r0 P256Point, r1 P256Point) P256Point {
	if (i < 0) {
		return r0
	} else {
		bit := (alShr(alAt(kb, alWrap((32 - alShr(i, 3)))), (i & 7)) & 1)
		sum := p256Add(r0, r1)
		dbl := p256Double(func() any { if (bit == 1) { return r1 }; return r0 }())
		if (bit == 1) {
			return p256Ladder(kb, alWrap((i - 1)), sum, dbl)
		} else {
			return p256Ladder(kb, alWrap((i - 1)), dbl, sum)
		}
	}
}

// Multiply G by a secret scalar 1 <= k < n given as 32 bytes. k + n (or k + 2n) lies in [2^256, 2^257) and is
// congruent to k, so every signature runs 257 ladder steps whatever the leading zero bits of k (n is the order).
// local
func p256MulBaseSecret(kb string) P256Point {
	pn := alBigInt("115792089210356248762697446949407573529996955224135760342422259061068512044369")
	k1 := (alInt(beToDecimalLoop(kb, 0, "0")) + pn)
	k2 := func() any { if (k1 < alBigInt("115792089237316195423570985008687907853269984665640564039457584007913129639936")) { return (k1 + pn) }; return k1 }()
	return p256Ladder(
		intStringToBeLoop(alStr(k2), 33, nil),
		255,
		p256Generator(),
		p256Double(p256Generator()),
	)
}

// Encode a non-infinity Jacobian point as an uncompressed 65-byte SEC1 point (p is the field prime).
// local
func p256EncodeAffine(p P256Point) string {
	pp := alBigInt("115792089210356248762697446949407573530086143415290314195533631308867097853951")
	zi := alInt(modPowLoop(alStr(alMod(alInt(p256pointZ(p)), pp)), alStr((pp - 2)), alStr(pp), "1"))
	zi2 := alMod((zi * zi), pp)
	zi3 := alMod((zi2 * zi), pp)
	return alCat(bytesByte(4), intStringToBeLoop(alStr(alMod((alInt(p256pointX(p)) * zi2), pp)), 32, nil), intStringToBeLoop(alStr(alMod((alInt(p256pointY(p)) * zi3), pp)), 32, nil))
}

// A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n.
// local
func p256ScalarOk(d string) bool {
	return alAnd(
		(alLen(d) == 32),
		func() any {
			return func() any {
				v := alInt(beToDecimalLoop(d, 0, "0"))
				return ((v > 0) &&
					(v < alBigInt("115792089210356248762697446949407573529996955224135760342422259061068512044369")))
			}()
		},
	)
}

// Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
func ecdsaP256PublicKey(privateKey string) *string {
	if (!alTruthy(p256ScalarOk(privateKey))) {
		return nil
	} else {
		return p256EncodeAffine(p256MulBaseSecret(privateKey))
	}
}

// Minimal positive DER INTEGER for a 32-byte unsigned big-endian value (zero bytes stripped from i).
// local
func derUint32Bytes(v string, i int64) string {
	if ((i < 31) && (alAt(v, i) == 0)) {
		return derUint32Bytes(v, alWrap((i + 1)))
	} else if (alAt(v, i) >= 128) {
		return derWrap(2, alCat(bytesByte(0), alSub(v, i, 32)))
	} else {
		return derWrap(2, alSub(v, i, 32))
	}
}

// One ECDSA attempt with nonce bytes kb (1 <= k < n): DER ECDSA-Sig-Value, or nil if r or s is zero.
// local
func ecdsaP256SignWith(dBytes string, zBytes string, kb string) *string {
	pn := alBigInt("115792089210356248762697446949407573529996955224135760342422259061068512044369")
	d := alInt(beToDecimalLoop(dBytes, 0, "0"))
	z := alInt(beToDecimalLoop(zBytes, 0, "0"))
	k := alInt(beToDecimalLoop(kb, 0, "0"))
	r := alMod(alInt(p256AffineX(p256MulBaseSecret(kb))), pn)
	s := alMod((alInt(modPowLoop(alStr(alMod(k, pn)), alStr((pn - 2)), alStr(pn), "1")) * (z + (r * d))), pn)
	if ((r == 0) || (s == 0)) {
		return nil
	} else {
		return derSeq(alCat(derUint32Bytes(intStringToBeLoop(alStr(r), 32, nil), 0), derUint32Bytes(intStringToBeLoop(alStr(s), 32, nil), 0)))
	}
}

// RFC 6979 3.2 step h for qlen = hlen = 256: T = V = HMAC_K(V); sign when 1 <= T < n and r, s are
// nonzero, else K = HMAC_K(V || 0x00), V = HMAC_K(V) and retry (bounded; failure is astronomically rare).
// local
func ecdsaRfc6979Loop(d string, z string, kk string, v0 string, tries int64) *string {
	if (tries <= 0) {
		return nil
	} else {
		v := hmacSha256(kk, v0)
		sig := func() any { if alTruthy(p256ScalarOk(v)) { return ecdsaP256SignWith(d, z, v) }; return nil }()
		if (!(sig == nil)) {
			return sig
		} else {
			kk2 := hmacSha256(kk, alCat(v, bytesByte(0)))
			return ecdsaRfc6979Loop(d, z, kk2, hmacSha256(kk2, v), alWrap((tries - 1)))
		}
	}
}

// Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
// outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
func ecdsaP256Sign(privateKey string, msg string) *string {
	if (!alTruthy(p256ScalarOk(privateKey))) {
		return nil
	} else {
		h1 := intStringToBeLoop(
			alStr(alMod(alInt(beToDecimalLoop(sha256(msg), 0, "0")), alBigInt("115792089210356248762697446949407573529996955224135760342422259061068512044369"))),
			32,
			nil,
		)
		one := bytesU64(72340172838076673)
		v0 := alCat(one, one, one, one)
		k1 := hmacSha256(zeroBytes(32), alCat(v0, bytesByte(0), privateKey, h1))
		v1 := hmacSha256(k1, v0)
		k2 := hmacSha256(k1, alCat(v1, bytesByte(1), privateKey, h1))
		return ecdsaRfc6979Loop(privateKey, h1, k2, hmacSha256(k2, v1), 64)
	}
}

// DER OID value octets for id-ecPublicKey (1.2.840.10045.2.1).
// local
func oidEcPublicKey() string {
	return alCat(bytesByte(42), bytesByte(134), bytesByte(72), bytesByte(206), bytesByte(61), bytesByte(2), bytesByte(1))
}

// DER OID value octets for prime256v1 / secp256r1 (1.2.840.10045.3.1.7).
// local
func oidPrime256v1() string {
	return alCat(bytesByte(42), bytesByte(134), bytesByte(72), bytesByte(206), bytesByte(61), bytesByte(3), bytesByte(1), bytesByte(7))
}

// True when tlv is an OID TLV whose value octets equal oid.
// local
func derTlvOidIs(der string, tlv *[]int64, oid string) bool {
	return ((!(tlv == nil)) && (nth(0, tlv) == 6) && alEqual(alSub(der, nth(1, tlv), nth(2, tlv)), oid))
}

// Check optional ECPrivateKey [1] publicKey: absent, or a BIT STRING holding exactly d*G.
// local
func sec1PublicOk(der string, tlv *[]int64, end int64, d string) bool {
	if (tlv == nil) {
		return true
	} else if ((!(nth(0, tlv) == 161)) || (!(nth(3, tlv) == end))) {
		return nil
	} else {
		bits := derReadTlv(der, nth(1, tlv), nth(2, tlv))
		return ((!(bits == nil)) &&
			(nth(0, bits) == 3) &&
			(nth(3, bits) == nth(2, tlv)) &&
			(alWrap((nth(2, bits) - nth(1, bits))) == 66) &&
			(alAt(der, nth(1, bits)) == 0) &&
			alEqual(alSub(der, alWrap((nth(1, bits) + 1)), nth(2, bits)), ecdsaP256PublicKey(d)))
	}
}

// Parse a SEC 1 ECPrivateKey spanning der[start..end) on prime256v1: version 1, a 32-byte scalar in
// [1, n), optional [0] curve (required unless curve-known) and optional [1] matching public key.
// local
func parseSec1P256(der string, start int64, end int64, curveKnown bool) *string {
	seq := derReadTlv(der, start, end)
	okSeq := ((!(seq == nil)) && (nth(0, seq) == 48) && (nth(3, seq) == end))
	ver := func() any { if alTruthy(okSeq) { return derReadTlv(der, nth(1, seq), nth(2, seq)) }; return nil }()
	okVer := ((!(ver == nil)) &&
		(nth(0, ver) == 2) &&
		(alWrap((nth(2, ver) - nth(1, ver))) == 1) &&
		(alAt(der, nth(1, ver)) == 1))
	key := func() any { if alTruthy(okVer) { return derReadTlv(der, nth(3, ver), nth(2, seq)) }; return nil }()
	if ((key == nil) || (!(nth(0, key) == 4)) || (!(alWrap((nth(2, key) - nth(1, key))) == 32))) {
		return nil
	} else {
		d := alSub(der, nth(1, key), nth(2, key))
		stop := nth(2, seq)
		afterKey := nth(3, key)
		t0 := func() any { if (afterKey == stop) { return nil }; return derReadTlv(der, afterKey, stop) }()
		params := func() any { if ((!(t0 == nil)) && (nth(0, t0) == 160)) { return t0 }; return nil }()
		afterParams := func() any { if (params == nil) { return afterKey }; return nth(3, params) }()
		t1 := func() any { if (afterParams == stop) { return nil }; return derReadTlv(der, afterParams, stop) }()
		curve := func() any { if (params == nil) { return nil }; return derReadTlv(der, nth(1, params), nth(2, params)) }()
		curveOk := func() any {
			if (params == nil) {
				return curveKnown
			} else {
				return alAnd(
					derTlvOidIs(der, curve, oidPrime256v1()),
					func() any {
						return (nth(3, curve) == nth(2, params))
					},
				)
			}
		}()
		if (((afterParams == stop) || (!(t1 == nil))) &&
			alTruthy(curveOk) &&
			alTruthy(p256ScalarOk(d)) &&
			alTruthy(sec1PublicOk(der, t1, stop, d))) {
			return d
		} else {
			panic("non-exhaustive")
		}
	}
}

// Parse a PKCS #8 PrivateKeyInfo for Ed25519 (32-byte CurvePrivateKey) or id-ecPublicKey on prime256v1.
// local
func parsePkcs8Key(der string) *struct{ Head AlSym; Tail string } {
	seq := derReadTlv(der, 0, alLen(der))
	okSeq := ((!(seq == nil)) && (nth(0, seq) == 48) && (nth(3, seq) == alLen(der)))
	ver := func() any { if alTruthy(okSeq) { return derReadTlv(der, nth(1, seq), nth(2, seq)) }; return nil }()
	okVer := ((!(ver == nil)) &&
		(nth(0, ver) == 2) &&
		(alWrap((nth(2, ver) - nth(1, ver))) == 1) &&
		(alAt(der, nth(1, ver)) <= 1))
	alg := func() any { if alTruthy(okVer) { return derReadTlv(der, nth(3, ver), nth(2, seq)) }; return nil }()
	oid := func() any { if ((alg == nil) || (!(nth(0, alg) == 48))) { return nil }; return derReadTlv(der, nth(1, alg), nth(2, alg)) }()
	key := func() any { if (oid == nil) { return nil }; return derReadTlv(der, nth(3, alg), nth(2, seq)) }()
	if ((key == nil) || (!(nth(0, key) == 4))) {
		return nil
	} else if (alTruthy(derTlvOidIs(der, oid, alCat(bytesByte(43), bytesByte(101), bytesByte(112)))) &&
		(nth(3, oid) == nth(2, alg))) {
		inner := derReadTlv(der, nth(1, key), nth(2, key))
		if ((!(inner == nil)) &&
			(nth(0, inner) == 4) &&
			(nth(3, inner) == nth(2, key)) &&
			(alWrap((nth(2, inner) - nth(1, inner))) == 32)) {
			return alCons(alSym("ed25519"), alSub(der, nth(1, inner), nth(2, inner)))
		} else {
			panic("non-exhaustive")
		}
	} else if alTruthy(derTlvOidIs(der, oid, oidEcPublicKey())) {
		curve := func() any { if (nth(3, oid) == nth(2, alg)) { return nil }; return derReadTlv(der, nth(3, oid), nth(2, alg)) }()
		if (alTruthy(derTlvOidIs(der, curve, oidPrime256v1())) && (nth(3, curve) == nth(2, alg))) {
			d := parseSec1P256(der, nth(1, key), nth(2, key), true)
			if (d == nil) {
				return nil
			} else {
				return alCons(alSym("p256"), d)
			}
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Base64-decode the body of the first PEM block labelled label, or nil if absent, unterminated or malformed.
// local
func pemBlock(pem string, label string) *string {
	begin := alCat("-----BEGIN ", label, "-----")
	finish := alCat("-----END ", label, "-----")
	at := stringFind(pem, begin, 0)
	if (at < 0) {
		return nil
	} else {
		body := alWrap((at + alLen(begin)))
		stop := stringFind(pem, finish, body)
		if (stop < 0) {
			return nil
		} else {
			return base64DecodeLoop(alSub(pem, body, stop), 0, 0, 0, nil, nil)
		}
	}
}

// Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
// (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
func acrTlsParseEcKey(pem string) *struct{ Head AlSym; Tail string } {
	sec1 := pemBlock(pem, "EC PRIVATE KEY")
	if (!(sec1 == nil)) {
		d := parseSec1P256(sec1, 0, alLen(sec1), nil)
		if (d == nil) {
			return nil
		} else {
			return alCons(alSym("p256"), d)
		}
	} else {
		pk8 := pemBlock(pem, "PRIVATE KEY")
		if (pk8 == nil) {
			return nil
		} else {
			return parsePkcs8Key(pk8)
		}
	}
}

// Expand MGF1-SHA256 blocks until exactly mask-len bytes have been produced.
// local
func mgf1Loop(seed string, maskLen int64, counter int64, acc string) string {
	if (alLen(acc) >= maskLen) {
		return alSub(acc, 0, maskLen)
	} else {
		return mgf1Loop(
			seed,
			maskLen,
			alWrap((counter + 1)),
			alCat(acc, sha256(alCat(seed, bytesU32Be(counter)))),
		)
	}
}

// MGF1 with SHA-256.
// local
func mgf1Sha256(seed string, maskLen int64) string {
	return mgf1Loop(seed, maskLen, 0, "")
}

// Require a run of zero bytes followed by the PSS 0x01 delimiter.
// local
func pssDbPrefixOk(db string, i int64, one int64) bool {
	if (i == one) {
		return (alAt(db, i) == 1)
	} else if (!(alAt(db, i) == 0)) {
		return nil
	} else {
		return pssDbPrefixOk(db, alWrap((i + 1)), one)
	}
}

// Recover a fixed-width RSA encoded message after checking signature range.
// local
func rsaRecover(modulus string, exponent int64, signature string) *string {
	n := alInt(beToDecimalLoop(modulus, 0, "0"))
	s := alInt(beToDecimalLoop(signature, 0, "0"))
	k := alLen(modulus)
	if ((k < 256) ||
		(k > 512) ||
		(!(alLen(signature) == k)) ||
		(exponent <= 1) ||
		((exponent & 1) == 0) ||
		(s >= n) ||
		(n == 0) ||
		(alMod(n, 2) == 0) ||
		(!((alAt(modulus, 0) & 128) == 128))) {
		return nil
	} else {
		return intStringToBeLoop(modPowLoop(alStr(alMod(s, n)), alStr(exponent), alStr(n), "1"), k, nil)
	}
}

// Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
func rsaPssSha256Verify(modulus string, exponent int64, msg string, signature string) bool {
	em := rsaRecover(modulus, exponent, signature)
	if (em == nil) {
		return nil
	} else {
		emLen := alLen(em)
		emBits := alWrap((intBitLength(beToDecimalLoop(modulus, 0, "0"), 0) - 1))
		unused := alWrap((alWrap((emLen * 8)) - emBits))
		dbLen := alWrap((emLen - 33))
		if ((dbLen <= 32) || (unused < 1) || (unused > 8) || (!(alAt(em, alWrap((emLen - 1))) == 188))) {
			return nil
		} else {
			masked := alSub(em, 0, dbLen)
			h := alSub(em, dbLen, alWrap((emLen - 1)))
			mask := mgf1Sha256(h, dbLen)
			db0 := bytesXor(masked, mask)
			topMask := alShr(255, unused)
			db := alCat(bytesByte((alAt(db0, 0) & topMask)), alSub(db0, 1, dbLen))
			one := alWrap((dbLen - 33))
			salt := alSub(db, alWrap((dbLen - 32)), dbLen)
			hp := sha256(alCat(zeroBytes(8), sha256(msg), salt))
			return alAnd(
				((alAt(masked, 0) & (topMask ^ 255)) == 0),
				func() any {
					return alAnd(pssDbPrefixOk(db, 0, one), func() any { return bytesCtEq(h, hp) })
				},
			)
		}
	}
}

// Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
func rsaPkcs1Sha256Verify(modulus string, exponent int64, msg string, signature string) bool {
	em := rsaRecover(modulus, exponent, signature)
	prefix := alCat(bytesByte(48), bytesByte(49), bytesByte(48), bytesByte(13), bytesByte(6), bytesByte(9), bytesByte(96), bytesByte(134), bytesByte(72), bytesByte(1), bytesByte(101), bytesByte(3), bytesByte(4), bytesByte(2), bytesByte(1), bytesByte(5), bytesByte(0), bytesByte(4), bytesByte(32))
	if (em == nil) {
		return nil
	} else {
		tail := alCat(prefix, sha256(msg))
		sep := alWrap((alLen(em) - alLen(tail)))
		psEnd := alWrap((sep - 1))
		return alAnd(
			(psEnd >= 10),
			func() any {
				return alAnd(
					(alAt(em, 0) == 0),
					func() any {
						return alAnd(
							(alAt(em, 1) == 1),
							func() any {
								return alAnd(
									rsaPkcsPaddingOk(em, 2, psEnd),
									func() any {
										return alAnd((alAt(em, psEnd) == 0), func() any { return bytesCtEq(alSub(em, sep, alLen(em)), tail) })
									},
								)
							},
						)
					},
				)
			},
		)
	}
}

// Check every PKCS1 v1.5 padding byte is 0xff.
// local
func rsaPkcsPaddingOk(em string, i int64, end int64) bool {
	return alOr(
		(i >= end),
		func() any {
			return alAnd((alAt(em, i) == 255), func() any { return rsaPkcsPaddingOk(em, alWrap((i + 1)), end) })
		},
	)
}

// DER encode length.
// local
func derLength(n int64) string {
	if (n < 128) {
		return bytesByte(n)
	} else if (n < 256) {
		return alCat(bytesByte(129), bytesByte(n))
	} else {
		return alCat(bytesByte(130), bytesU16Be(n))
	}
}

// DER wrap content with tag.
// local
func derWrap(tag int64, content string) string {
	return alCat(bytesByte(tag), derLength(alLen(content)), content)
}

// DER SEQUENCE.
// local
func derSeq(content string) string {
	return derWrap(48, content)
}

// DER BIT STRING with 0 unused bits.
// local
func derBitstring(content string) string {
	return derWrap(3, alCat(bytesByte(0), content))
}

// Ed25519 OID: 1.3.101.112.
// local
func ed25519Oid() string {
	return alCat(bytesByte(6), bytesByte(3), bytesByte(43), bytesByte(101), bytesByte(112))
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

// Record tuple preserves the exact transmitted header for AEAD additional data.
type TLSRecord = []any

// Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite (4865 or
// 4867), the ALPN protocol ("" for none) and the authenticated peer leaf DER ("" when none was sent).
type TLSMeta struct {
	UpdateOwed bool
	Cipher int64
	Alpn string
	PeerCert string
}

func makeTlsmeta(updateOwed bool, cipher int64, alpn string, peerCert string) TLSMeta {
	return TLSMeta{UpdateOwed: updateOwed, Cipher: cipher, Alpn: alpn, PeerCert: peerCert}
}

// Opaque application traffic state; use only the latest returned state for each socket. It keeps
// both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
// interface: lib/acr_http.aln and tests match all 11 positions to read fd.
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
	Meta TLSMeta
}

func makeTlsconnection(fd int64, client bool, cKey string, cIv string, sKey string, sIv string, cSeq Word64, sSeq Word64, cSecret string, sSecret string, meta TLSMeta) TLSConnection {
	return TLSConnection{Fd: fd, Client: client, CKey: cKey, CIv: cIv, SKey: sKey, SIv: sIv, CSeq: cSeq, SSeq: sSeq, CSecret: cSecret, SSecret: sSecret, Meta: meta}
}

// Client handshake profile: SNI, optional Ed25519 pin, CA bundle and whether it is enforced, offered
// suites in preference order, offered ALPN protocols, and the optional mTLS chain and signing key.
type TLSClientCfg struct {
	Sni string
	Pin string
	CaPem string
	RequireCa bool
	Ciphers []int64
	Alpn []string
	CertChain []string
	Key string
	KeyKind AlSym
}

func makeTlsclientcfg(sni string, pin string, caPem string, requireCa bool, ciphers []int64, alpn []string, certChain []string, key string, keyKind AlSym) TLSClientCfg {
	return TLSClientCfg{Sni: sni, Pin: pin, CaPem: caPem, RequireCa: requireCa, Ciphers: ciphers, Alpn: alpn, CertChain: certChain, Key: key, KeyKind: keyKind}
}

// Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
// server preference order, client trust anchors (non-empty requests a client certificate), whether a
// client certificate is mandatory, and an optional single permitted suite (0 accepts the client's order).
type TLSServerCfg struct {
	Chain []string
	Key string
	KeyKind AlSym
	Alpn []string
	ClientRoots []X509Certificate
	RequireClient bool
	CipherPref int64
}

func makeTlsservercfg(chain []string, key string, keyKind AlSym, alpn []string, clientRoots []X509Certificate, requireClient bool, cipherPref int64) TLSServerCfg {
	return TLSServerCfg{Chain: chain, Key: key, KeyKind: keyKind, Alpn: alpn, ClientRoots: clientRoots, RequireClient: requireClient, CipherPref: cipherPref}
}

// Parsed ClientHello: X25519 share ("" asks for a retry), legacy session ID, supported offered suites in
// client order, offered ALPN protocols, and the raw signature_algorithms extension.
type TLSHello = []any

// One reassembled handshake message, unconsumed data, and the next record sequence number.
type TLSHandshake = []any

// Post-handshake reassembly result: complete messages, held fragments, bytes held, full length or -1.
type TLSPostHs = []any

// Build one record header, shared by framing and AEAD.
// local
func tlsHeader(ct int64, n int64) string {
	return alCat(bytesByte(ct), bytesByte(3), bytesByte(3), bytesU16Be(n))
}

// Write a bounded nonempty TLSPlaintext record.
// local
// !caps: !io
func tlsWriteRecord(fd int64, ct int64, body string) *int64 {
	if ((alLen(body) == 0) || (alLen(body) > 16384)) {
		return nil
	} else {
		return acrTcpWrite(fd, alCat(tlsHeader(ct, alLen(body)), body), 10000)
	}
}

// Leave the final sequence number unused, so a direction that reaches it fails closed instead of wrapping.
// local
func tlsSeqOk(seq Word64) bool {
	return (!((word64Hi(seq) == 4294967295) && (word64Lo(seq) == 4294967295)))
}

// Advance one record after checking the sequence is not exhausted.
// local
func tlsSeqNext(seq Word64) Word64 {
	return word64Add(seq, makeWord64(0, 1))
}

// The first record at each encryption level uses the all-zero sequence number.
// local
func tlsSeqZero() Word64 {
	return makeWord64(0, 0)
}

// XOR the 96-bit IV with four zero bytes followed by the network-order sequence number.
// local
func tlsNonce(iv string, seq Word64) string {
	return bytesXor(iv, alCat(bytesU32(0), word64Be(seq)))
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

// Convert a caller timeout into an absolute sys-time-ns deadline (-1 waits forever, capped at one day).
// local
// !caps: !io
func tlsDeadline(timeoutMs int64) int64 {
	if (timeoutMs < 0) {
		return -1
	} else {
		return alWrap((sysTimeNs() + alWrap((func() any { if (timeoutMs > 86400000) { return 86400000 }; return timeoutMs }() * 1000000))))
	}
}

// Milliseconds left before deadline for one socket wait: -1 forever, 0 once expired (a non-blocking
// attempt that only consumes bytes already received), otherwise at least 1.
// local
// !caps: !io
func tlsMsLeft(deadline int64) int64 {
	if (deadline < 0) {
		return -1
	} else {
		left := alWrap((deadline - sysTimeNs()))
		if (left <= 0) {
			return 0
		} else {
			return alWrap((alWrap(alDiv(left, 1000000)) + 1))
		}
	}
}

// Collect exact bytes without repeatedly copying partial reads. Every wait shares one deadline, so a
// peer that trickles bytes cannot keep the read alive past it.
// local
// !caps: !io
func tcpReadExactLoop(fd int64, remaining int64, deadline int64, acc []string) *string {
	if (remaining <= 0) {
		return bytesConcat(reverse(acc))
	} else {
		chunk := acrTcpRead(fd, remaining, tlsMsLeft(deadline))
		if ((chunk == nil) || alEqual(chunk, "")) {
			return nil
		} else {
			return tcpReadExactLoop(fd, alWrap((remaining - alLen(chunk))), deadline, alCons(chunk, acc))
		}
	}
}

// Check the framing bounds before allocating or reading an untrusted record body.
// local
func tlsRecordHeaderOk(hdr string) bool {
	if (!(alLen(hdr) == 5)) {
		return nil
	} else {
		ct := alAt(hdr, 0)
		n := u16BeAt(hdr, 3)
		if (ct == 20) {
			return (n == 1)
		} else if (ct == 21) {
			return (n == 2)
		} else if (ct == 22) {
			return ((n > 0) && (n <= 16384))
		} else if (ct == 23) {
			return ((u16BeAt(hdr, 1) == 771) && (n >= 17) && (n <= 16640))
		} else {
			return nil
		}
	}
}

// Read exactly one bounded record before deadline, retaining the original five header bytes.
// local
// !caps: !io
func tlsReadRecord(fd int64, deadline int64) *TLSRecord {
	hdr := tcpReadExactLoop(fd, 5, deadline, nil)
	if ((hdr == nil) || (!alTruthy(tlsRecordHeaderOk(hdr)))) {
		return nil
	} else {
		body := tcpReadExactLoop(fd, u16BeAt(hdr, 3), deadline, nil)
		if (body == nil) {
			return nil
		} else {
			return []any{alAt(hdr, 0), hdr, body}
		}
	}
}

// Search only the padding suffix for the nonzero inner type; all-zero inner records are invalid.
// local
func tlsStripInner(inner string, i int64) *struct{ Head int64; Tail string } {
	if (i < 0) {
		return nil
	} else {
		ct := alAt(inner, i)
		if (ct == 0) {
			return tlsStripInner(inner, alWrap((i - 1)))
		} else if ((i > 16384) || ((!(ct == 23)) && (i == 0))) {
			return nil
		} else if ((ct == 21) || (ct == 22) || (ct == 23)) {
			return alCons(ct, alSub(inner, 0, i))
		} else {
			return nil
		}
	}
}

// Authenticate and decode one encrypted record, including its exact wire header.
// Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
// tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
// local
func tlsDecryptRecord(rec TLSRecord, key string, iv string, seq Word64) *struct{ Head int64; Tail string } {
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

// Drop exactly the compatibility-mode CCS defined by RFC 8446, during the handshake only.
// local
func tlsDummyCcs(rec TLSRecord) bool {
	return ((alAt(rec, 0) == 20) && (alAt(alAt(rec, 2), 0) == 1))
}

// Read one handshake fragment under the current traffic keys (empty key means plaintext).
// When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
// local
// !caps: !io
func tlsReadHsFragment(fd int64, deadline int64, key string, iv string, seq Word64, allowCcs bool) *struct{ Head Word64; Tail string } {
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
}

// Gather a known-length handshake body, copying all fragments only once at completion.
// Disallows interleaved CCS records mid-message.
// local
// !caps: !io
func tlsGatherHs(fd int64, deadline int64, key string, iv string, seq Word64, want int64, acc []string) *TLSHandshake {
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

// Match a handshake type against an expectation; 1311 admits CertificateRequest (13) or Certificate (11).
// local
func tlsHsTypeOk(got int64, want int64) bool {
	return ((got == want) || ((want == 1311) && ((got == 13) || (got == 11))))
}

// Reassemble one expected message across record boundaries before deadline, with a 256 KiB message cap.
// Only allows a single dummy CCS before the first byte of the expected message.
// local
// !caps: !io
func tlsReadHs(fd int64, deadline int64, key string, iv string, seq Word64, buf string, expectedType int64, allowCcs bool) *TLSHandshake {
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

// Bound an outgoing record to at most 16 KiB of source bytes.
// local
func tlsChunkEnd(data string, off int64) int64 {
	end := alWrap((off + 16384))
	if (end < alLen(data)) {
		return end
	} else {
		return alLen(data)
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

// Close an unsuccessful handshake exactly once and return failure to its owner.
// local
// !caps: !io
func tlsAbort[R any](fd int64) *R {
	acrTcpClose(fd)
	return nil
}

// Encode u16 identifiers in order.
// local
func tlsU16List(ids []int64, acc []string) string {
	if (ids == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return tlsU16List(alTail(ids), alCons(bytesU16Be(alHead(ids)), acc))
	}
}

// A comma-separated ALPN option is "" (no ALPN) or names of 1..255 bytes with no empty entries.
// local
func tlsAlpnCsvOk(s string, off int64) bool {
	return alOr(
		(alLen(s) == 0),
		func() any {
			return func() any {
				comma := bytesFindByte(s, off, 44)
				stop := func() any { if (comma < 0) { return alLen(s) }; return comma }()
				n := alWrap((stop - off))
				return alAnd(
					(n > 0),
					func() any {
						return alAnd(
							(n <= 255),
							func() any {
								return alOr((comma < 0), func() any { return tlsAlpnCsvOk(s, alWrap((comma + 1))) })
							},
						)
					},
				)
			}()
		},
	)
}

// Split a validated comma-separated ALPN option into protocol names in order.
// local
func tlsAlpnCsv(s string, off int64, acc []string) []string {
	if (alLen(s) == 0) {
		return nil
	} else {
		comma := bytesFindByte(s, off, 44)
		if (comma < 0) {
			return reverse(alCons(alSub(s, off, alLen(s)), acc))
		} else {
			return tlsAlpnCsv(s, alWrap((comma + 1)), alCons(alSub(s, off, comma), acc))
		}
	}
}

// RFC 7301 ProtocolNameList body: each name as a u8 length and its bytes.
// local
func tlsAlpnWire(names []string, acc []string) string {
	if (names == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return tlsAlpnWire(alTail(names), alCons(alCat(bytesByte(alLen(alHead(names))), alHead(names)), acc))
	}
}

// The application_layer_protocol_negotiation extension (type 16) for names, or "" when names is empty.
// local
func tlsAlpnExt(names []string) string {
	if (names == nil) {
		return ""
	} else {
		body := tlsAlpnWire(names, nil)
		return alCat(bytesU16Be(16), bytesU16Be(alWrap((2 + alLen(body)))), bytesU16Be(alLen(body)), body)
	}
}

// Decode ProtocolNameList entries in s[off..end); nil when a name is empty or overruns the vector.
// local
func tlsAlpnNames(s string, off int64, end int64, acc []string) *[]string {
	if (off == end) {
		return reverse(acc)
	} else {
		n := alAt(s, off)
		next := alWrap((alWrap((off + 1)) + n))
		if ((n == 0) || (next > end)) {
			return nil
		} else {
			return tlsAlpnNames(s, next, end, alCons(alSub(s, alWrap((off + 1)), next), acc))
		}
	}
}

// Decode an ALPN extension body: a u16-length vector covering the body with at least one name, else nil.
// local
func tlsAlpnParse(body string) *[]string {
	n := alLen(body)
	if ((n < 3) || (!(u16BeAt(body, 0) == alWrap((n - 2))))) {
		return nil
	} else {
		return tlsAlpnNames(body, 2, n, nil)
	}
}

// Exact string membership.
// local
func strMember(x string, xs []string) bool {
	return alAnd(
		(!(xs == nil)),
		func() any {
			return alOr(alEqual(x, alHead(xs)), func() any { return strMember(x, alTail(xs)) })
		},
	)
}

// RFC 7301 server selection: the first server protocol the client also offered, else "".
// local
func tlsAlpnSelect(server []string, client []string) string {
	if (server == nil) {
		return ""
	} else if alTruthy(strMember(alHead(server), client)) {
		return alHead(server)
	} else {
		return tlsAlpnSelect(alTail(server), client)
	}
}

// Build ClientHello offering ciphers in preference order and ALPN names, omitting RFC 6066 SNI for
// empty or IP-literal hosts.
// local
func tlsBuildClientHello(random string, pubKey string, sniHost string, cipherIds []int64, alpn []string) string {
	ciphers := alCat(bytesU16Be(alWrap((2 * alLen(cipherIds)))), tlsU16List(cipherIds, nil))
	comp := alCat(bytesByte(1), bytesByte(0))
	extVer := alCat(bytesU16Be(43), bytesU16Be(3), bytesByte(2), bytesByte(3), bytesByte(4))
	extGrp := alCat(bytesU16Be(10), bytesU16Be(4), bytesU16Be(2), bytesU16Be(29))
	extSig := alCat(bytesU16Be(13), bytesU16Be(8), bytesU16Be(6), bytesByte(8), bytesByte(7), bytesByte(4), bytesByte(3), bytesByte(8), bytesByte(4))
	ke := alCat(bytesU16Be(29), bytesU16Be(32), pubKey)
	extKs := alCat(bytesU16Be(51), bytesU16Be(alWrap((2 + alLen(ke)))), bytesU16Be(alLen(ke)), ke)
	extSni := func() any {
		if ((alLen(sniHost) == 0) || alTruthy(hostnameIpLiteral(sniHost))) {
			return ""
		} else {
			sniE := alCat(bytesByte(0), bytesU16Be(alLen(sniHost)), sniHost)
			return alCat(bytesU16Be(0), bytesU16Be(alWrap((2 + alLen(sniE)))), bytesU16Be(alLen(sniE)), sniE)
		}
	}()
	exts := alCat(extSni, extVer, extGrp, extSig, extKs, tlsAlpnExt(alpn))
	chBody := alCat(bytesByte(3), bytesByte(3), random, bytesByte(0), ciphers, comp, bytesU16Be(alLen(exts)), exts)
	return alCat(bytesByte(1), bytesU24Be(alLen(chBody)), chBody)
}

// Build ServerHello selecting cipher.
// local
func tlsBuildServerHello(random string, pubKey string, sessionId string, cipher int64) string {
	extVer := alCat(bytesU16Be(43), bytesU16Be(2), bytesByte(3), bytesByte(4))
	extKs := alCat(bytesU16Be(51), bytesU16Be(36), bytesU16Be(29), bytesU16Be(32), pubKey)
	exts := alCat(extVer, extKs)
	shBody := alCat(bytesByte(3), bytesByte(3), random, bytesByte(alLen(sessionId)), sessionId, bytesU16Be(cipher), bytesByte(0), bytesU16Be(alLen(exts)), exts)
	return alCat(bytesByte(2), bytesU24Be(alLen(shBody)), shBody)
}

// Parse a vector of TLS extensions into a duplicate-free map of its raw contents.
// local
func tlsExtensions(s string, off int64, end int64, out map[int64]string) *map[int64]string {
	if (off == end) {
		return out
	} else if (alWrap((off + 4)) > end) {
		return nil
	} else {
		tag := u16BeAt(s, off)
		start := alWrap((off + 4))
		next := alWrap((start + u16BeAt(s, alWrap((off + 2)))))
		if ((next > end) || alHas(out, tag)) {
			return nil
		} else {
			return tlsExtensions(s, next, end, alPut(out, tag, alSub(s, start, next)))
		}
	}
}

// Read the extension vector only when it consumes the remainder of the enclosing message.
// local
func tlsExtAt(s string, off int64) *map[int64]string {
	start := alWrap((off + 2))
	if ((start > alLen(s)) || (!(u16BeAt(s, off) == alWrap((alLen(s) - start))))) {
		return nil
	} else {
		return tlsExtensions(s, start, alLen(s), map[any]any{})
	}
}

// Scan aligned big-endian identifiers in a vector that has already been bounds checked.
// local
func tlsU16Member(s string, off int64, end int64, code int64) bool {
	return alAnd(
		(off < end),
		func() any {
			return alOr(
				(u16BeAt(s, off) == code),
				func() any {
					return tlsU16Member(s, alWrap((off + 2)), end, code)
				},
			)
		},
	)
}

// Validate a one- or two-byte length prefixed vector of identifiers and check membership.
// local
func tlsIdOffered(wire string, prefix int64, id int64) bool {
	n := alLen(wire)
	return alAnd(
		(n >= alWrap((prefix + 2))),
		func() any {
			return alAnd(
				((alWrap((n - prefix)) & 1) == 0),
				func() any {
					return alAnd(
						(func() any { if (prefix == 1) { return alAt(wire, 0) }; return u16BeAt(wire, 0) }() == alWrap((n - prefix))),
						func() any {
							return tlsU16Member(wire, prefix, n, id)
						},
					)
				},
			)
		},
	)
}

// Select a correctly sized X25519 share only after validating the entire key_share vector.
// A well-formed vector without an X25519 entry yields "", which the server answers with HelloRetryRequest.
// local
func tlsChShare(s string, off int64, pub string, seen map[int64]bool) *string {
	end := alLen(s)
	start := alWrap((off + 4))
	if (off == end) {
		return pub
	} else if (start > end) {
		return nil
	} else {
		group := u16BeAt(s, off)
		n := u16BeAt(s, alWrap((off + 2)))
		next := alWrap((start + n))
		if ((next > end) || (n == 0) || alHas(seen, group) || ((group == 29) && (!(n == 32)))) {
			return nil
		} else {
			return tlsChShare(
				s,
				next,
				func() any { if (group == 29) { return alSub(s, start, next) }; return pub }(),
				alPut(seen, group, true),
			)
		}
	}
}

// Collect the supported suites (0x1301 AES-128-GCM, 0x1303 ChaCha20-Poly1305) in client order.
// local
func tlsSupportedSuites(s string, off int64, end int64, acc []int64) []int64 {
	if (off >= end) {
		return reverse(acc)
	} else {
		id := u16BeAt(s, off)
		return tlsSupportedSuites(
			s,
			alWrap((off + 2)),
			end,
			func() any { if (((id == 4865) || (id == 4867)) && (!(alTruthy(i64Member(id, acc))))) { return alCons(id, acc) }; return acc }(),
		)
	}
}

// Fixnum membership.
// local
func i64Member(x int64, xs []int64) bool {
	return alAnd(
		(!(xs == nil)),
		func() any {
			return alOr((x == alHead(xs)), func() any { return i64Member(x, alTail(xs)) })
		},
	)
}

// Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID.
// The share is "" when X25519 is offered in supported_groups without a key share (retry needed).
// A present but malformed ALPN extension, or a signature_algorithms list that is not a well-formed
// vector, rejects the hello; the caller checks the offered schemes against its key.
// local
func tlsParseClientHello(ch string) *TLSHello {
	if ((alLen(ch) < 45) || (!(u16BeAt(ch, 4) == 771))) {
		return nil
	} else {
		sidLen := alAt(ch, 38)
		off := alWrap((39 + sidLen))
		csStart := alWrap((off + 2))
		if ((sidLen > 32) || (csStart > alLen(ch))) {
			return nil
		} else {
			csLen := u16BeAt(ch, off)
			cm := alWrap((csStart + csLen))
			suites := func() any { if (cm > alLen(ch)) { return nil }; return tlsSupportedSuites(ch, csStart, cm, nil) }()
			if ((csLen < 2) ||
				((csLen & 1) == 1) ||
				(alWrap((cm + 4)) > alLen(ch)) ||
				(suites == nil) ||
				(!(u16BeAt(ch, cm) == 256))) {
				return nil
			} else {
				ext := tlsExtAt(ch, alWrap((cm + 2)))
				if ((ext == nil) ||
					(!(alTruthy(tlsIdOffered(alMapGetOr(ext, 43, ""), 1, 772)))) ||
					(!(alTruthy(tlsIdOffered(alMapGetOr(ext, 10, ""), 2, 29)))) ||
					(!(alTruthy(tlsSigalgsOk(alMapGetOr(ext, 13, "")))))) {
					return nil
				} else {
					shares := alMapGetOr(ext, 51, "")
					pub := func() any { if ((alLen(shares) >= 2) && (u16BeAt(shares, 0) == alWrap((alLen(shares) - 2)))) { return tlsChShare(shares, 2, "", map[any]any{}) }; return nil }()
					alpn := func() any { if alHas(ext, 16) { return tlsAlpnParse(alGet(ext, 16)) }; return nil }()
					if ((pub == nil) || (alHas(ext, 16) && (alpn == nil))) {
						return nil
					} else {
						return []any{pub, alSub(ch, 39, off), suites, alpn, alGet(ext, 13)}
					}
				}
			}
		}
	}
}

// A signature_algorithms body: a u16-length vector of at least one u16 scheme covering the body.
// local
func tlsSigalgsOk(body string) bool {
	n := alLen(body)
	return ((n >= 4) && ((n & 1) == 0) && (u16BeAt(body, 0) == alWrap((n - 2))))
}

// The TLS 1.3 SignatureScheme this endpoint uses for a key kind: ecdsa_secp256r1_sha256 or ed25519.
// local
func tlsKeyScheme(kind AlSym) int64 {
	if alEq(kind, alSym("p256")) {
		return 1027
	} else {
		return 2055
	}
}

// RFC 8446 §4.1.3 HelloRetryRequest magic random value (SHA-256 of "HelloRetryRequest").
// local
func tlsHrrRandom() string {
	return bytesConcat(
		[]any{
			bytesByte(207),
			bytesByte(33),
			bytesByte(173),
			bytesByte(116),
			bytesByte(229),
			bytesByte(154),
			bytesByte(97),
			bytesByte(17),
			bytesByte(190),
			bytesByte(29),
			bytesByte(140),
			bytesByte(2),
			bytesByte(30),
			bytesByte(101),
			bytesByte(184),
			bytesByte(145),
			bytesByte(194),
			bytesByte(162),
			bytesByte(17),
			bytesByte(22),
			bytesByte(122),
			bytesByte(187),
			bytesByte(140),
			bytesByte(94),
			bytesByte(7),
			bytesByte(158),
			bytesByte(9),
			bytesByte(226),
			bytesByte(200),
			bytesByte(168),
			bytesByte(51),
			bytesByte(156),
		},
	)
}

// Build a HelloRetryRequest (RFC 8446 4.1.4) that selects X25519 and echoes the legacy session ID.
// Its random is the fixed SHA-256("HelloRetryRequest") value that marks a retry.
// The suite is the one the ServerHello will repeat.
// local
func tlsBuildHrr(sessionId string, cipher int64) string {
	exts := alCat(bytesU16Be(43), bytesU16Be(2), bytesU16Be(772), bytesU16Be(51), bytesU16Be(2), bytesU16Be(29))
	body := alCat(bytesU16Be(771), tlsHrrRandom(), bytesByte(alLen(sessionId)), sessionId, bytesU16Be(cipher), bytesByte(0), bytesU16Be(alLen(exts)), exts)
	return alCat(bytesByte(2), bytesU24Be(alLen(body)), body)
}

// Reject ServerHello randoms carrying the HelloRetryRequest magic or TLS 1.2/1.1 downgrade sentinels.
// local
func tlsShRandomOk(sh string) bool {
	rand := alSub(sh, 6, 38)
	tail8 := alSub(sh, 30, 38)
	return ((!(alEqual(rand, tlsHrrRandom()))) &&
		(!(alEqual(tail8, alCat("DOWNGRD", bytesByte(1))))) &&
		(!(alEqual(tail8, alCat("DOWNGRD", bytesByte(0))))))
}

// Require the offered TLS version, one of the offered suites, group, and valid random; this client sent
// an empty legacy session ID. Returns (cons suite server-share).
// local
func tlsParseServerHello(sh string, offered []int64) *struct{ Head int64; Tail string } {
	if ((alLen(sh) < 44) ||
		(!(u16BeAt(sh, 4) == 771)) ||
		(!(alAt(sh, 38) == 0)) ||
		(!(alTruthy(i64Member(u16BeAt(sh, 39), offered)))) ||
		(!(alAt(sh, 41) == 0)) ||
		(!alTruthy(tlsShRandomOk(sh)))) {
		return nil
	} else {
		ext := tlsExtAt(sh, 42)
		if ((ext == nil) || (!(alLen(ext) == 2)) || (!(alEqual(alMapGetOr(ext, 43, ""), bytesU16Be(772))))) {
			return nil
		} else {
			share := alMapGetOr(ext, 51, "")
			if ((alLen(share) == 36) && (u16BeAt(share, 0) == 29) && (u16BeAt(share, 2) == 32)) {
				return alCons(u16BeAt(sh, 39), alSub(share, 4, 36))
			} else {
				panic("non-exhaustive")
			}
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
	return alAnd(
		tlsRecordHeaderOk(tlsHeader(22, 16384)),
		func() any {
			return alAnd(
				(!(alTruthy(tlsRecordHeaderOk(tlsHeader(22, 16385))))),
				func() any {
					return alAnd(
						tlsRecordHeaderOk(tlsHeader(23, 16640)),
						func() any {
							return alAnd(
								(!(alTruthy(tlsRecordHeaderOk(tlsHeader(23, 16641))))),
								func() any {
									return alAnd(
										(!(alTruthy(tlsRecordHeaderOk(tlsHeader(23, 16))))),
										func() any {
											return alAnd(
												tlsSeqOk(last),
												func() any {
													return alAnd(
														(!alTruthy(tlsSeqOk(spent))),
														func() any {
															return alAnd(
																alEqual(word64Be(carry), alCat(bytesU32Be(1), bytesU32Be(0))),
																func() any {
																	return alAnd(
																		(!(inner == nil)),
																		func() any {
																			return alAnd(
																				(alHead(inner) == 23),
																				func() any {
																					return alAnd(
																						alEqual(alTail(inner), alCat(bytesByte(0), "abc")),
																						func() any {
																							return alAnd(
																								(tlsStripInner(zeroBytes(16), 15) == nil),
																								func() any {
																									return alAnd(
																										(tlsStripInner(bytesByte(20), 0) == nil),
																										func() any {
																											return alAnd(
																												(!(full == nil)),
																												func() any {
																													return alAnd(
																														(alHead(full) == 23),
																														func() any {
																															return alAnd(
																																(alLen(alTail(full)) == 16384),
																																func() any {
																																	return alAnd(
																																		(tlsStripInner(alCat(zeroBytes(16385), bytesByte(23)), 16385) == nil),
																																		func() any {
																																			return alAnd(
																																				(tlsSharedSecret(priv, zeroKey()) == nil),
																																				func() any {
																																					return alAnd(
																																						(tlsSharedSecret(priv, alCat(bytesByte(1), zeroBytes(31))) == nil),
																																						func() any {
																																							return alAnd(
																																								alEqual(tlsHrrRandom(), sha256("HelloRetryRequest")),
																																								func() any {
																																									return alAnd(
																																										edWindowSelfCheck(),
																																										func() any {
																																											return alAnd(
																																												tlsPostHsSelfCheck(),
																																												func() any {
																																													return alAnd(
																																														httpsSelfCheck(),
																																														func() any {
																																															return alAnd(
																																																tlsCertMsgSelfCheck(),
																																																func() any {
																																																	return alAnd(tlsAesAlpnSelfCheck(), func() any { return x509SelfCheck() })
																																																},
																																															)
																																														},
																																													)
																																												},
																																											)
																																										},
																																									)
																																								},
																																							)
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Pack four big-endian 32-bit words, for fixed test vectors.
// local
func beWords(a int64, b int64, c int64, d int64) string {
	return alCat(bytesU32Be(a), bytesU32Be(b), bytesU32Be(c), bytesU32Be(d))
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
	return alAnd(
		alEqual(tc1, beWords(1491270862, 4202573921, 914300247, 2766619994)),
		func() any {
			return alAnd(
				alEqual(tc2, alCat(beWords(59300558, 1622582162, 4079534777, 1907555960), beWords(2876131284, 753669053, 4114245554, 307740127))),
				func() any {
					return alAnd(
						alEqual(aes128GcmDecrypt(k, iv, "", tc2), zeroBytes(16)),
						func() any {
							return alAnd(
								(aes128GcmDecrypt(k, iv, "", bad) == nil),
								func() any {
									return alAnd(
										(aes128GcmDecrypt(k, iv, "x", tc2) == nil),
										func() any {
											return alAnd(
												tlsAlpnCsvOk("", 0),
												func() any {
													return alAnd(
														tlsAlpnCsvOk("h2,http/1.1", 0),
														func() any {
															return alAnd(
																(!(alTruthy(tlsAlpnCsvOk(",h2", 0)))),
																func() any {
																	return alAnd(
																		(!(alTruthy(tlsAlpnCsvOk("h2,", 0)))),
																		func() any {
																			return alAnd(
																				(!(alTruthy(tlsAlpnCsvOk("a,,b", 0)))),
																				func() any {
																					return alAnd(
																						alEqual(tlsAlpnCsv("h2,http/1.1", 0, nil), []any{"h2", "http/1.1"}),
																						func() any {
																							return alAnd(
																								alEqual(tlsAlpnParse(alCat(bytesU16Be(alLen(wire)), wire)), []any{"h2", "http/1.1"}),
																								func() any {
																									return alAnd(
																										(tlsAlpnParse(alCat(bytesU16Be(3), bytesByte(0), "h2")) == nil),
																										func() any {
																											return alAnd(
																												(tlsAlpnParse(alCat(bytesU16Be(3), bytesByte(3), "h2")) == nil),
																												func() any {
																													return alAnd(
																														(tlsAlpnParse(bytesU16Be(0)) == nil),
																														func() any {
																															return alAnd(
																																alEqual(tlsAlpnSelect([]any{"h2", "http/1.1"}, []any{"http/1.1", "h2"}), "h2"),
																																func() any {
																																	return alAnd(
																																		alEqual(tlsAlpnSelect([]any{"h2"}, []any{"http/1.1"}), ""),
																																		func() any {
																																			return tlsNegotiationSelfCheck()
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Client-side negotiation guards: EncryptedExtensions may only select one offered ALPN protocol, the
// ServerHello suite must be one this client offered, and CertificateRequest/empty Certificate framing.
// local
func tlsNegotiationSelfCheck() bool {
	h2 := tlsAlpnExt([]any{"h2"})
	h2Body := alSub(h2, 4, alLen(h2))
	two := tlsAlpnExt([]any{"h2", "http/1.1"})
	twoBody := alSub(two, 4, alLen(two))
	sh := tlsBuildServerHello(zeroBytes(32), zeroBytes(32), "", 4865)
	cr := tlsBuildCertRequest()
	return alAnd(
		alEqual(tlsEeAlpn(map[any]any{}, nil), ""),
		func() any {
			return alAnd(
				alEqual(tlsEeAlpn(map[any]any{}, []any{"h2"}), ""),
				func() any {
					return alAnd(
						alEqual(tlsEeAlpn(map[any]any{16: h2Body}, []any{"http/1.1", "h2"}), "h2"),
						func() any {
							return alAnd(
								(tlsEeAlpn(map[any]any{16: h2Body}, []any{"http/1.1"}) == nil),
								func() any {
									return alAnd(
										(tlsEeAlpn(map[any]any{16: h2Body}, nil) == nil),
										func() any {
											return alAnd(
												(tlsEeAlpn(map[any]any{16: twoBody}, []any{"h2", "http/1.1"}) == nil),
												func() any {
													return alAnd(
														(tlsEeAlpn(map[any]any{5: ""}, nil) == nil),
														func() any {
															return alAnd(
																(!(tlsParseServerHello(sh, []any{4867, 4865}) == nil)),
																func() any {
																	return alAnd(
																		(tlsParseServerHello(sh, []any{4867}) == nil),
																		func() any {
																			return alAnd(
																				alEqual(tlsParseCertRequest(cr), alSub(cr, 11, alLen(cr))),
																				func() any {
																					return alAnd(
																						(tlsParseCertRequest(alCat(alSub(cr, 0, 4), bytesByte(1), alSub(cr, 5, alLen(cr)))) == nil),
																						func() any {
																							return alAnd(
																								(tlsParseCertRequest(alCat(bytesByte(13), bytesU24Be(3), bytesByte(0), bytesU16Be(0))) == nil),
																								func() any {
																									return alAnd(
																										tlsEmptyCertMsg(tlsBuildCert(nil)),
																										func() any {
																											return (!alTruthy(tlsEmptyCertMsg(tlsBuildCert([]any{"x"}))))
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Frame one Certificate message around a fixed leaf DER and the given CertificateEntry extension vector.
// local
func tlsCertMsgFixture(der string, ext string) string {
	entry := alCat(bytesU24Be(alLen(der)), der, bytesU16Be(alLen(ext)), ext)
	body := alCat(bytesByte(0), bytesU24Be(alLen(entry)), entry)
	return alCat(bytesByte(11), bytesU24Be(alLen(body)), body)
}

// A Certificate entry may not carry extensions this client never requested; an empty vector is accepted.
// local
func tlsCertMsgSelfCheck() bool {
	der := alCat(bytesByte(48), bytesByte(1), bytesByte(0))
	return (alEqual(tlsExtractLeafCert(tlsCertMsgFixture(der, "")), der) &&
		(tlsExtractLeafCert(tlsCertMsgFixture(der, alCat(bytesU16Be(18), bytesU16Be(0)))) == nil) &&
		(tlsExtractCertChain(tlsCertMsgFixture(der, alCat(bytesU16Be(5), bytesU16Be(0)))) == nil))
}

// Decode a BasicConstraints extnValue given as a byte list, or nil when x509-parse-basic-constraints rejects it.
// local
func x509BcProbe(bytes []int64, acc []string) *X509Extensions {
	if (bytes == nil) {
		der := bytesConcat(reverse(acc))
		return x509ParseBasicConstraints(der, 0, alLen(der), x509ExtensionDefaults())
	} else {
		return x509BcProbe(alTail(bytes), alCons(bytesByte(alHead(bytes)), acc))
	}
}

// A CA certificate stub valid from nb through na, for validity-window checks.
// local
func x509WindowCert(nb int64, na int64) X509Certificate {
	return makeX509certificate(
		"",
		"",
		alSym("none"),
		"",
		"",
		"",
		nb,
		na,
		"",
		nil,
		nil,
		nil,
		true,
		-1,
		nil,
		nil,
		nil,
		true,
		makeX509publickey(alSym("none"), "", 0),
		true,
	)
}

// Regression checks for strict BasicConstraints DER, RFC 6125 DNS identities, dotted-quad IPv6 literals and the
// certificate validity window under the trailing epoch clock.
// local
func x509SelfCheck() bool {
	empty := x509BcProbe([]any{48, 0}, nil)
	ca := x509BcProbe([]any{48, 3, 1, 1, 255}, nil)
	ca0 := x509BcProbe([]any{48, 6, 1, 1, 255, 2, 1, 0}, nil)
	v6 := parseIpv6Bytes("::ffff:127.0.0.1")
	return alAnd(
		(!(empty == nil)),
		func() any {
			return alAnd(
				(!alTruthy(x509extensionsIsCa(empty))),
				func() any {
					return alAnd(
						(x509extensionsPathLen(empty) == -1),
						func() any {
							return alAnd(
								(!(ca == nil)),
								func() any {
									return alAnd(
										x509extensionsIsCa(ca),
										func() any {
											return alAnd(
												(x509extensionsPathLen(ca) == -1),
												func() any {
													return alAnd(
														(!(ca0 == nil)),
														func() any {
															return alAnd(
																x509extensionsIsCa(ca0),
																func() any {
																	return alAnd(
																		(x509extensionsPathLen(ca0) == 0),
																		func() any {
																			return alAnd(
																				(x509BcProbe([]any{48, 2, 255, 255}, nil) == nil),
																				func() any {
																					return alAnd(
																						(x509BcProbe([]any{48, 3, 1, 1, 1}, nil) == nil),
																						func() any {
																							return alAnd(
																								(x509BcProbe([]any{48, 4, 1, 2, 255, 255}, nil) == nil),
																								func() any {
																									return alAnd(
																										(x509BcProbe([]any{48, 5, 1, 1, 255, 255, 255}, nil) == nil),
																										func() any {
																											return alAnd(
																												(x509BcProbe([]any{48, 8, 1, 1, 255, 2, 1, 0, 5, 0}, nil) == nil),
																												func() any {
																													return alAnd(
																														(x509BcProbe([]any{48, 3, 4, 1, 0}, nil) == nil),
																														func() any {
																															return alAnd(
																																(!(alTruthy(hostnameDnsPatternMatch("bank.com.", "*.com.")))),
																																func() any {
																																	return alAnd(
																																		(!(alTruthy(hostnameDnsPatternMatch("bank.com", "*.com")))),
																																		func() any {
																																			return alAnd(
																																				(!(alTruthy(hostnameDnsPatternMatch("a..com", "*..com")))),
																																				func() any {
																																					return alAnd(
																																						(!(alTruthy(hostnameDnsPatternMatch("a.b.com", "*.*.com")))),
																																						func() any {
																																							return alAnd(
																																								(!(alTruthy(hostnameDnsPatternMatch("127.0.0.1.", "127.0.0.1.")))),
																																								func() any {
																																									return alAnd(
																																										(!(alTruthy(hostnameDnsPatternMatch("www.example.com..", "www.example.com")))),
																																										func() any {
																																											return alAnd(
																																												hostnameDnsPatternMatch("www.example.com.", "www.example.com"),
																																												func() any {
																																													return alAnd(
																																														hostnameDnsPatternMatch("a.example.com", "*.example.com."),
																																														func() any {
																																															return alAnd(
																																																(!(v6 == nil)),
																																																func() any {
																																																	return alAnd(
																																																		alEqual(v6, parseIpv6Bytes("0:0:0:0:0:ffff:7f00:1")),
																																																		func() any {
																																																			return alAnd(
																																																				(!(parseIpv6Bytes("[::1.2.3.4]") == nil)),
																																																				func() any {
																																																					return alAnd(
																																																						alEqual(parseIpv6Bytes("[::1.2.3.4]"), parseIpv6Bytes("::102:304")),
																																																						func() any {
																																																							return alAnd(
																																																								(parseIpv6Bytes("::ffff:127.0.0.256") == nil),
																																																								func() any {
																																																									return alAnd(
																																																										(parseIpv6Bytes("1:2:3:4:5:6:7:1.2.3.4") == nil),
																																																										func() any {
																																																											return alAnd(
																																																												(parseIpv6Bytes("::ffff:1.2.3.4:5") == nil),
																																																												func() any {
																																																													return alAnd(
																																																														(parseIpv6Bytes("1.2.3.4") == nil),
																																																														func() any {
																																																															return alAnd(
																																																																x509IssuerValid(x509WindowCert(1001, 2000), 1000),
																																																																func() any {
																																																																	return alAnd(
																																																																		(!(alTruthy(x509IssuerValid(x509WindowCert(1002, 2000), 1000)))),
																																																																		func() any {
																																																																			return alAnd(
																																																																				x509IssuerValid(x509WindowCert(0, 1000), 1000),
																																																																				func() any {
																																																																					return (!(alTruthy(x509IssuerValid(x509WindowCert(0, 999), 1000))))
																																																																				},
																																																																			)
																																																																		},
																																																																	)
																																																																},
																																																															)
																																																														},
																																																													)
																																																												},
																																																											)
																																																										},
																																																									)
																																																								},
																																																							)
																																																						},
																																																					)
																																																				},
																																																			)
																																																		},
																																																	)
																																																},
																																															)
																																														},
																																													)
																																												},
																																											)
																																										},
																																									)
																																								},
																																							)
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Build EncryptedExtensions carrying only the selected ALPN protocol, if any.
// local
func tlsBuildEe(alpn string) string {
	exts := func() any { if alEqual(alpn, "") { return "" }; return tlsAlpnExt([]any{alpn}) }()
	body := alCat(bytesU16Be(alLen(exts)), exts)
	return alCat(bytesByte(8), bytesU24Be(alLen(body)), body)
}

// CertificateEntry list for a leaf-first DER chain, each with an empty extension vector.
// local
func tlsCertEntries(ders []string, acc []string) string {
	if (ders == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return tlsCertEntries(
			alTail(ders),
			alCons(alCat(bytesU24Be(alLen(alHead(ders))), alHead(ders), bytesU16Be(0)), acc),
		)
	}
}

// Build a Certificate message with an empty request context; an empty chain is the mTLS "no certificate".
// local
func tlsBuildCert(ders []string) string {
	entries := tlsCertEntries(ders, nil)
	clist := alCat(bytesByte(0), bytesU24Be(alLen(entries)), entries)
	return alCat(bytesByte(11), bytesU24Be(alLen(clist)), clist)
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

// CertificateRequest with an empty context and the schemes this server verifies: ed25519,
// ecdsa_secp256r1_sha256 and rsa_pss_rsae_sha256.
// local
func tlsBuildCertRequest() string {
	algs := alCat(bytesU16Be(6), bytesU16Be(2055), bytesU16Be(1027), bytesU16Be(2052))
	exts := alCat(bytesU16Be(13), bytesU16Be(alLen(algs)), algs)
	body := alCat(bytesByte(0), bytesU16Be(alLen(exts)), exts)
	return alCat(bytesByte(13), bytesU24Be(alLen(body)), body)
}

// Build Finished message.
// local
func tlsBuildFinished(baseKey string, th string) string {
	verify := tls13FinishedVerify(baseKey, th)
	return alCat(bytesByte(20), bytesU24Be(alLen(verify)), verify)
}

// Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
// Fails closed before connecting when require-ca is true and sni or the CA trust store is invalid/empty.
// timeout-ms bounds the TCP connect and the whole handshake together, not each record read.
// local
// !caps: (!io !fs-ro)
func tlsConnectImpl(host string, port int64, cfg TLSClientCfg, timeoutMs int64) *TLSConnection {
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
			priv := random32()
			pub := x25519Base(priv)
			ch := tlsBuildClientHello(
				random32(),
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

// Default client profile: both suites (ChaCha20-Poly1305 preferred), no ALPN and no client certificate.
// local
func tlsClientCfg(sni string, pin string, caPem string, requireCa bool) TLSClientCfg {
	return makeTlsclientcfg(sni, pin, caPem, requireCa, []any{4867, 4865}, nil, nil, "", alSym("none"))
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

// Parse a millisecond option: default when absent, -2 when it is not a plain decimal of at most 9 digits.
// local
func tlsOptMs(opts map[AlSym]string, key AlSym, default_ int64) int64 {
	s := alMapGetOr(opts, key, "")
	if (alLen(s) == 0) {
		return default_
	} else if ((alLen(s) > 9) || (!(alTruthy(httpDigitsOk(s, 0))))) {
		return -2
	} else {
		return decimalAt(s, 0, 0)
	}
}

// Read a PEM option that is inline text (contains "-----BEGIN ") or else a file path; "" stays "".
// local
// !caps: !fs-ro
func tlsLoadPemArgument(pemOrPath string) string {
	if (alLen(pemOrPath) == 0) {
		return ""
	} else if (stringFind(pemOrPath, "-----BEGIN ", 0) >= 0) {
		return pemOrPath
	} else {
		return readFile(pemOrPath)
	}
}

// Client suite option: "" offers both (ChaCha20 first), "aes128gcm" or "chacha20" offer one; nil if unknown.
// local
func tlsClientSuites(s string) *[]int64 {
	if alEqual(s, "") {
		return []any{4867, 4865}
	} else if alEqual(s, "aes128gcm") {
		return []any{4865}
	} else if alEqual(s, "chacha20") {
		return []any{4867}
	} else {
		return nil
	}
}

// Server suite option: 0 follows the client's order, else the only permitted suite; -1 if unknown.
// local
func tlsServerSuite(s string) int64 {
	if alEqual(s, "") {
		return 0
	} else if alEqual(s, "aes128gcm") {
		return 4865
	} else if alEqual(s, "chacha20") {
		return 4867
	} else {
		return -1
	}
}

// Client mTLS identity from options as (cons (cons kind key) chain): 'client-cert-pem / 'client-key-pem
// (PEM text or paths), or raw 'client-cert-der / 'client-key / 'client-key-kind. Kind 'none means no
// identity is configured; nil means it is incomplete, unparsable or holds an out-of-range key.
// local
// !caps: !fs-ro
func tlsClientIdentity(opts map[AlSym]string) *struct{ Head struct{ Head AlSym; Tail string }; Tail []string } {
	certPem := tlsLoadPemArgument(alMapGetOr(opts, alSym("client-cert-pem"), ""))
	keyPem := tlsLoadPemArgument(alMapGetOr(opts, alSym("client-key-pem"), ""))
	certDer := alMapGetOr(opts, alSym("client-cert-der"), "")
	rawKey := alMapGetOr(opts, alSym("client-key"), "")
	kindS := alMapGetOr(opts, alSym("client-key-kind"), "")
	chain := func() any { if alEqual(certPem, "") { return func() any { if alEqual(certDer, "") { return nil }; return []any{certDer} }() }; return acrTlsParsePem(certPem) }()
	key := func() any {
		if (!(alEqual(keyPem, ""))) {
			return acrTlsParseEcKey(keyPem)
		} else if alEqual(rawKey, "") {
			return nil
		} else if alEqual(kindS, "p256") {
			return alCons(alSym("p256"), rawKey)
		} else if (alEqual(kindS, "") || alEqual(kindS, "ed25519")) {
			return alCons(alSym("ed25519"), rawKey)
		} else {
			return nil
		}
	}()
	if ((chain == nil) && alEqual(keyPem, "") && alEqual(rawKey, "")) {
		return alCons(alCons(alSym("none"), ""), nil)
	} else if ((chain == nil) || (key == nil) || (!(alLen(alTail(key)) == 32))) {
		return nil
	} else if (alEq(alHead(key), alSym("p256")) && (!alTruthy(p256ScalarOk(alTail(key))))) {
		return nil
	} else {
		return alCons(key, chain)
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

// Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil.
// local
func derReadTlv(buf string, off int64, end int64) *[]int64 {
	if (alWrap((off + 2)) > end) {
		return nil
	} else {
		tag := alAt(buf, off)
		l0 := alAt(buf, alWrap((off + 1)))
		if (l0 < 128) {
			vstart := alWrap((off + 2))
			vend := alWrap((alWrap((off + 2)) + l0))
			if (vend > end) {
				return nil
			} else {
				return []any{tag, vstart, vend, vend}
			}
		} else if (l0 == 129) {
			if (alWrap((off + 3)) > end) {
				return nil
			} else {
				vlen := alAt(buf, alWrap((off + 2)))
				vstart := alWrap((off + 3))
				vend := alWrap((vstart + vlen))
				if ((vlen < 128) || (vend > end)) {
					return nil
				} else {
					return []any{tag, vstart, vend, vend}
				}
			}
		} else if (l0 == 130) {
			if (alWrap((off + 4)) > end) {
				return nil
			} else {
				vlen := (alWrap(alShl(alAt(buf, alWrap((off + 2))), 8)) | alAt(buf, alWrap((off + 3))))
				vstart := alWrap((off + 4))
				vend := alWrap((vstart + vlen))
				if ((vlen < 256) || (vend > end)) {
					return nil
				} else {
					return []any{tag, vstart, vend, vend}
				}
			}
		} else {
			return nil
		}
	}
}

// Skip n ASN.1 DER TLVs in buf[off..end), returning the next offset or -1 on malformed DER.
// local
func derSkipN(buf string, off int64, end int64, n int64) int64 {
	if (n <= 0) {
		return off
	} else {
		tlv := derReadTlv(buf, off, end)
		if (tlv == nil) {
			return -1
		} else {
			return derSkipN(buf, nth(3, tlv), end, alWrap((n - 1)))
		}
	}
}

// Public-key material decoded from SubjectPublicKeyInfo.
type X509PublicKey struct {
	Kind AlSym
	Key string
	Exponent int64
}

func makeX509publickey(kind AlSym, key string, exponent int64) X509PublicKey {
	return X509PublicKey{Kind: kind, Key: key, Exponent: exponent}
}

// Parsed extension state accumulated while walking an Extensions sequence.
type X509Extensions struct {
	SanDnsNames []string
	SanIpNames []string
	SanPresent bool
	IsCa bool
	PathLen int64
	KeyUsagePresent bool
	KeyCertSign bool
	DigitalSignature bool
	EkuServerAuth bool
	EkuClientAuth bool
}

func makeX509extensions(sanDnsNames []string, sanIpNames []string, sanPresent bool, isCa bool, pathLen int64, keyUsagePresent bool, keyCertSign bool, digitalSignature bool, ekuServerAuth bool, ekuClientAuth bool) X509Extensions {
	return X509Extensions{SanDnsNames: sanDnsNames, SanIpNames: sanIpNames, SanPresent: sanPresent, IsCa: isCa, PathLen: pathLen, KeyUsagePresent: keyUsagePresent, KeyCertSign: keyCertSign, DigitalSignature: digitalSignature, EkuServerAuth: ekuServerAuth, EkuClientAuth: ekuClientAuth}
}

// Parsed certificate fields required by path and endpoint validation.
type X509Certificate struct {
	Der string
	Tbs string
	SigAlg AlSym
	Signature string
	Issuer string
	Subject string
	NotBefore int64
	NotAfter int64
	CommonName string
	SanDnsNames []string
	SanIpNames []string
	SanPresent bool
	IsCa bool
	PathLen int64
	KeyUsagePresent bool
	KeyCertSign bool
	DigitalSignature bool
	EkuServerAuth bool
	PublicKey X509PublicKey
	EkuClientAuth bool
}

func makeX509certificate(der string, tbs string, sigAlg AlSym, signature string, issuer string, subject string, notBefore int64, notAfter int64, commonName string, sanDnsNames []string, sanIpNames []string, sanPresent bool, isCa bool, pathLen int64, keyUsagePresent bool, keyCertSign bool, digitalSignature bool, ekuServerAuth bool, publicKey X509PublicKey, ekuClientAuth bool) X509Certificate {
	return X509Certificate{Der: der, Tbs: tbs, SigAlg: sigAlg, Signature: signature, Issuer: issuer, Subject: subject, NotBefore: notBefore, NotAfter: notAfter, CommonName: commonName, SanDnsNames: sanDnsNames, SanIpNames: sanIpNames, SanPresent: sanPresent, IsCa: isCa, PathLen: pathLen, KeyUsagePresent: keyUsagePresent, KeyCertSign: keyCertSign, DigitalSignature: digitalSignature, EkuServerAuth: ekuServerAuth, PublicKey: publicKey, EkuClientAuth: ekuClientAuth}
}

// Compare an OID value against its compact DER value octets.
// local
func derOidEqual(buf string, tlv []int64, value string) bool {
	return ((nth(0, tlv) == 6) && alEqual(alSub(buf, nth(1, tlv), nth(2, tlv)), value))
}

// Map supported X.509 signature OIDs to internal names.
// local
func x509SignatureKind(buf string, alg []int64) *AlSym {
	oid := derReadTlv(buf, nth(1, alg), nth(2, alg))
	if (oid == nil) {
		return nil
	} else {
		v := alSub(buf, nth(1, oid), nth(2, oid))
		if alEqual(v, alCat(bytesByte(43), bytesByte(101), bytesByte(112))) {
			return alSym("ed25519")
		} else if alEqual(v, alCat(bytesByte(42), bytesByte(134), bytesByte(72), bytesByte(206), bytesByte(61), bytesByte(4), bytesByte(3), bytesByte(2))) {
			return alSym("ecdsa-sha256")
		} else if alEqual(v, alCat(bytesByte(42), bytesByte(134), bytesByte(72), bytesByte(134), bytesByte(247), bytesByte(13), bytesByte(1), bytesByte(1), bytesByte(11))) {
			return alSym("rsa-sha256")
		} else if alEqual(v, alCat(bytesByte(42), bytesByte(134), bytesByte(72), bytesByte(134), bytesByte(247), bytesByte(13), bytesByte(1), bytesByte(1), bytesByte(10))) {
			return alSym("rsa-pss-sha256")
		} else {
			return nil
		}
	}
}

// Read a small nonnegative DER INTEGER, rejecting values outside fixnum range.
// local
func derSmallUintLoop(buf string, off int64, end int64, v int64) *int64 {
	if (off == end) {
		return v
	} else if (v > 4503599627370495) {
		return nil
	} else {
		return derSmallUintLoop(buf, alWrap((off + 1)), end, alWrap((alWrap((v * 256)) + alAt(buf, off))))
	}
}

// Decode one canonical DER INTEGER used for exponents and path lengths.
// local
func derUnsignedValue(buf string, tlv []int64) *int64 {
	start := nth(1, tlv)
	end := nth(2, tlv)
	n := alWrap((end - start))
	if ((!(nth(0, tlv) == 2)) ||
		(n == 0) ||
		(!((alAt(buf, start) & 128) == 0)) ||
		((n > 1) && (alAt(buf, start) == 0) && ((alAt(buf, alWrap((start + 1))) & 128) == 0))) {
		return nil
	} else {
		return derSmallUintLoop(buf, start, end, 0)
	}
}

// Decode Ed25519, P-256 or RSA SubjectPublicKeyInfo.
// local
func x509ParseSpki(buf string, spki []int64) *X509PublicKey {
	alg := derReadTlv(buf, nth(1, spki), nth(2, spki))
	bits := func() any { if (alg == nil) { return nil }; return derReadTlv(buf, nth(3, alg), nth(2, spki)) }()
	if ((alg == nil) ||
		(bits == nil) ||
		(!(nth(0, alg) == 48)) ||
		(!(nth(0, bits) == 3)) ||
		(nth(2, bits) <= nth(1, bits)) ||
		(!(alAt(buf, nth(1, bits)) == 0)) ||
		(!(nth(3, bits) == nth(2, spki)))) {
		return nil
	} else {
		oid := derReadTlv(buf, nth(1, alg), nth(2, alg))
		key := alSub(buf, alWrap((nth(1, bits) + 1)), nth(2, bits))
		if (oid == nil) {
			return nil
		} else {
			ov := alSub(buf, nth(1, oid), nth(2, oid))
			if alEqual(ov, alCat(bytesByte(43), bytesByte(101), bytesByte(112))) {
				if ((alLen(key) == 32) && (nth(3, oid) == nth(2, alg))) {
					return makeX509publickey(alSym("ed25519"), key, 0)
				} else {
					panic("non-exhaustive")
				}
			} else if alEqual(ov, alCat(bytesByte(42), bytesByte(134), bytesByte(72), bytesByte(206), bytesByte(61), bytesByte(2), bytesByte(1))) {
				curve := derReadTlv(buf, nth(3, oid), nth(2, alg))
				if ((!(curve == nil)) &&
					alTruthy(derOidEqual(
						buf,
						curve,
						alCat(bytesByte(42), bytesByte(134), bytesByte(72), bytesByte(206), bytesByte(61), bytesByte(3), bytesByte(1), bytesByte(7)),
					)) &&
					(!(p256DecodePublic(key) == nil))) {
					return makeX509publickey(alSym("p256"), key, 0)
				} else {
					panic("non-exhaustive")
				}
			} else if alEqual(ov, alCat(bytesByte(42), bytesByte(134), bytesByte(72), bytesByte(134), bytesByte(247), bytesByte(13), bytesByte(1), bytesByte(1), bytesByte(1))) {
				return x509ParseRsaKey(key)
			} else {
				return nil
			}
		}
	}
}

// Decode the RSAPublicKey SEQUENCE nested in an RSA SPKI bit string.
// local
func x509ParseRsaKey(wire string) *X509PublicKey {
	seq := derReadTlv(wire, 0, alLen(wire))
	if ((seq == nil) || (!(nth(0, seq) == 48)) || (!(nth(3, seq) == alLen(wire)))) {
		return nil
	} else {
		nt := derReadTlv(wire, nth(1, seq), nth(2, seq))
		et := func() any { if (nt == nil) { return nil }; return derReadTlv(wire, nth(3, nt), nth(2, seq)) }()
		if ((nt == nil) || (et == nil) || (!(nth(3, et) == nth(2, seq)))) {
			return nil
		} else {
			e := derUnsignedValue(wire, et)
			nStart := nth(1, nt)
			nStart_2 := func() any { if ((nth(2, nt) > nStart) && (alAt(wire, nStart) == 0)) { return alWrap((nStart + 1)) }; return nStart }()
			nLen := alWrap((nth(2, nt) - nStart_2))
			if ((e == nil) ||
				(!(nth(0, nt) == 2)) ||
				(nLen < 256) ||
				(nLen > 512) ||
				(alWrap((nth(2, nt) - nth(1, nt))) <= 1) ||
				(!(alAt(wire, nth(1, nt)) == 0)) ||
				(!((alAt(wire, nStart_2) & 128) == 128)) ||
				((alAt(wire, alWrap((nth(1, nt) + 1))) & 128) == 0) ||
				(e <= 1) ||
				((e & 1) == 0)) {
				return nil
			} else {
				return makeX509publickey(alSym("rsa"), alSub(wire, nStart_2, nth(2, nt)), e)
			}
		}
	}
}

// Parse two decimal digits at a fixed offset, returning -1 on malformed input.
// local
func decimal2(s string, off int64) int64 {
	if ((alWrap((off + 2)) > alLen(s)) ||
		(alAt(s, off) < 48) ||
		(alAt(s, off) > 57) ||
		(alAt(s, alWrap((off + 1))) < 48) ||
		(alAt(s, alWrap((off + 1))) > 57)) {
		return -1
	} else {
		return alWrap((alWrap((alWrap((alAt(s, off) - 48)) * 10)) + alWrap((alAt(s, alWrap((off + 1))) - 48))))
	}
}

// Gregorian leap-year predicate.
// local
func leapYear(year int64) bool {
	return ((alMod(year, 400) == 0) || ((!(alMod(year, 100) == 0)) && (alMod(year, 4) == 0)))
}

// Count complete days before a year from the Unix epoch.
// local
func daysBeforeYear(year int64, cur int64, days int64) int64 {
	if (cur >= year) {
		return days
	} else {
		return daysBeforeYear(
			year,
			alWrap((cur + 1)),
			alWrap((days + func() any { if alTruthy(leapYear(cur)) { return 366 }; return 365 }())),
		)
	}
}

// Days in one Gregorian month.
// local
func monthDays(year int64, month int64) int64 {
	if ((month == 1) ||
		(month == 3) ||
		(month == 5) ||
		(month == 7) ||
		(month == 8) ||
		(month == 10) ||
		(month == 12)) {
		return 31
	} else if (month == 2) {
		if alTruthy(leapYear(year)) {
			return 29
		} else {
			return 28
		}
	} else {
		return 30
	}
}

// Count complete days before a month.
// local
func daysBeforeMonth(year int64, month int64, cur int64, days int64) int64 {
	if (cur >= month) {
		return days
	} else {
		return daysBeforeMonth(year, month, alWrap((cur + 1)), alWrap((days + monthDays(year, cur))))
	}
}

// Convert a validated UTC calendar tuple to Unix seconds.
// local
func calendarToEpoch(year int64, month int64, day int64, hour int64, minute int64, second int64) int64 {
	if ((year < 1970) ||
		(year > 9999) ||
		(month < 1) ||
		(month > 12) ||
		(day < 1) ||
		(day > monthDays(year, month)) ||
		(hour < 0) ||
		(hour > 23) ||
		(minute < 0) ||
		(minute > 59) ||
		(second < 0) ||
		(second > 59)) {
		return -1
	} else {
		return alWrap((alWrap((alWrap((daysBeforeYear(year, 1970, 0) + alWrap((daysBeforeMonth(year, month, 1, 0) + alWrap((day - 1)))))) * 86400)) + alWrap((alWrap((hour * 3600)) + alWrap((alWrap((minute * 60)) + second))))))
	}
}

// Decode canonical Zulu UTCTime or GeneralizedTime to Unix seconds, rejecting non-digit years.
// local
func x509Time(buf string, tlv []int64) int64 {
	s := alSub(buf, nth(1, tlv), nth(2, tlv))
	tag := nth(0, tlv)
	general := (tag == 24)
	want := func() any { if alTruthy(general) { return 15 }; return 13 }()
	if ((!(alTruthy(general) || (tag == 23))) ||
		(!(alLen(s) == want)) ||
		(!(alAt(s, alWrap((want - 1))) == 90))) {
		return -1
	} else {
		yy := decimal2(s, 0)
		ylo := func() any { if alTruthy(general) { return decimal2(s, 2) }; return 0 }()
		if ((yy < 0) || (ylo < 0)) {
			return -1
		} else {
			year := func() any {
				if alTruthy(general) {
					return alWrap((alWrap((yy * 100)) + ylo))
				} else if (yy >= 50) {
					return alWrap((1900 + yy))
				} else {
					return alWrap((2000 + yy))
				}
			}()
			off := func() any { if alTruthy(general) { return 4 }; return 2 }()
			return calendarToEpoch(
				year,
				decimal2(s, off),
				decimal2(s, alWrap((off + 2))),
				decimal2(s, alWrap((off + 4))),
				decimal2(s, alWrap((off + 6))),
				decimal2(s, alWrap((off + 8))),
			)
		}
	}
}

// Extract the first commonName value from a Name.
// local
func x509NameCn(buf string, name []int64, off int64) string {
	if (off >= nth(2, name)) {
		return ""
	} else {
		setv := derReadTlv(buf, off, nth(2, name))
		if ((setv == nil) || (!(nth(0, setv) == 49))) {
			return ""
		} else {
			seq := derReadTlv(buf, nth(1, setv), nth(2, setv))
			if ((seq == nil) || (!(nth(0, seq) == 48))) {
				return x509NameCn(buf, name, nth(3, setv))
			} else {
				oid := derReadTlv(buf, nth(1, seq), nth(2, seq))
				val := func() any { if (oid == nil) { return nil }; return derReadTlv(buf, nth(3, oid), nth(2, seq)) }()
				if ((!(oid == nil)) &&
					(!(val == nil)) &&
					alTruthy(derOidEqual(buf, oid, alCat(bytesByte(85), bytesByte(4), bytesByte(3))))) {
					return alSub(buf, nth(1, val), nth(2, val))
				} else {
					return x509NameCn(buf, name, nth(3, setv))
				}
			}
		}
	}
}

// Default extension state: DNS/IP SANs, SAN-presence, CA, pathLen, KU, keyCertSign, digitalSignature,
// EKU serverAuth and EKU clientAuth (an absent EKU permits every purpose).
// local
func x509ExtensionDefaults() X509Extensions {
	return makeX509extensions(nil, nil, nil, nil, -1, nil, nil, nil, true, true)
}

// Decode dNSName and IPv4/IPv6 iPAddress GeneralNames into typed lists, or nil on malformed SAN DER.
// local
func x509SanLoop(buf string, off int64, end int64, dnsAcc []string, ipAcc []string) *struct{ Head []string; Tail []string } {
	if (off == end) {
		return alCons(reverse(dnsAcc), reverse(ipAcc))
	} else {
		name := derReadTlv(buf, off, end)
		if (name == nil) {
			return nil
		} else if (nth(0, name) == 130) {
			return x509SanLoop(
				buf,
				nth(3, name),
				end,
				alCons(alSub(buf, nth(1, name), nth(2, name)), dnsAcc),
				ipAcc,
			)
		} else if (nth(0, name) == 135) {
			n := alWrap((nth(2, name) - nth(1, name)))
			if (n == 4) {
				return x509SanLoop(
					buf,
					nth(3, name),
					end,
					dnsAcc,
					alCons(alCat(alStr(alAt(buf, nth(1, name))), ".", alStr(alAt(buf, alWrap((nth(1, name) + 1)))), ".", alStr(alAt(buf, alWrap((nth(1, name) + 2)))), ".", alStr(alAt(buf, alWrap((nth(1, name) + 3))))), ipAcc),
				)
			} else if (n == 16) {
				return x509SanLoop(
					buf,
					nth(3, name),
					end,
					dnsAcc,
					alCons(formatIpv6Hex(alSub(buf, nth(1, name), nth(2, name)), 0, nil), ipAcc),
				)
			} else {
				return nil
			}
		} else {
			return x509SanLoop(buf, nth(3, name), end, dnsAcc, ipAcc)
		}
	}
}

// Validate X.690 DER OID value octets: non-empty, terminated, no leading 0x80 subidentifier padding.
// local
func derOidValidLoop(buf string, off int64, end int64, atStart bool) bool {
	if (off >= end) {
		return atStart
	} else {
		b := alAt(buf, off)
		if (alTruthy(atStart) && (b == 128)) {
			return nil
		} else if (b >= 128) {
			return derOidValidLoop(buf, alWrap((off + 1)), end, nil)
		} else {
			return derOidValidLoop(buf, alWrap((off + 1)), end, true)
		}
	}
}

// Validate all EKU OID TLVs in a SEQUENCE and return (cons has-server-auth has-client-auth), where
// anyExtendedKeyUsage grants both, or nil on malformed DER.
// local
func x509EkuWalk(buf string, off int64, end int64, server bool, client bool) *struct{ Head bool; Tail bool } {
	if (off >= end) {
		return alCons(server, client)
	} else {
		tlv := derReadTlv(buf, off, end)
		if ((tlv == nil) ||
			(!(nth(0, tlv) == 6)) ||
			(nth(1, tlv) >= nth(2, tlv)) ||
			(!(alTruthy(derOidValidLoop(buf, nth(1, tlv), nth(2, tlv), true))))) {
			return nil
		} else {
			ov := alSub(buf, nth(1, tlv), nth(2, tlv))
			kp := alCat(bytesByte(43), bytesByte(6), bytesByte(1), bytesByte(5), bytesByte(5), bytesByte(7), bytesByte(3))
			any_2 := alEqual(ov, alCat(bytesByte(85), bytesByte(29), bytesByte(37), bytesByte(0)))
			return x509EkuWalk(
				buf,
				nth(3, tlv),
				end,
				alOr(
					server,
					func() any {
						return alOr(any_2, func() any { return alEqual(ov, alCat(kp, bytesByte(1))) })
					},
				),
				alOr(
					client,
					func() any {
						return alOr(any_2, func() any { return alEqual(ov, alCat(kp, bytesByte(2))) })
					},
				),
			)
		}
	}
}

// Apply one recognized X.509 extension to the path-validation state.
// local
func x509ApplyExtension(buf string, ext []int64, state X509Extensions) *X509Extensions {
	oid := derReadTlv(buf, nth(1, ext), nth(2, ext))
	next0 := func() any { if (oid == nil) { return nil }; return derReadTlv(buf, nth(3, oid), nth(2, ext)) }()
	critical := ((!(next0 == nil)) && (nth(0, next0) == 1))
	value := func() any { if alTruthy(critical) { return derReadTlv(buf, nth(3, next0), nth(2, ext)) }; return next0 }()
	if ((oid == nil) || (value == nil) || (!(nth(0, value) == 4)) || (!(nth(3, value) == nth(2, ext)))) {
		return nil
	} else {
		ov := alSub(buf, nth(1, oid), nth(2, oid))
		innerStart := nth(1, value)
		innerEnd := nth(2, value)
		if alEqual(ov, alCat(bytesByte(85), bytesByte(29), bytesByte(17))) {
			seq := derReadTlv(buf, innerStart, innerEnd)
			if ((seq == nil) || (!(nth(0, seq) == 48)) || (!(nth(3, seq) == innerEnd))) {
				return nil
			} else {
				parsed := x509SanLoop(buf, nth(1, seq), nth(2, seq), nil, nil)
				if (parsed == nil) {
					return nil
				} else {
					return makeX509extensions(
						alHead(parsed),
						alTail(parsed),
						true,
						x509extensionsIsCa(state),
						x509extensionsPathLen(state),
						x509extensionsKeyUsagePresent(state),
						x509extensionsKeyCertSign(state),
						x509extensionsDigitalSignature(state),
						x509extensionsEkuServerAuth(state),
						x509extensionsEkuClientAuth(state),
					)
				}
			}
		} else if alEqual(ov, alCat(bytesByte(85), bytesByte(29), bytesByte(19))) {
			return x509ParseBasicConstraints(buf, innerStart, innerEnd, state)
		} else if alEqual(ov, alCat(bytesByte(85), bytesByte(29), bytesByte(30))) {
			return nil
		} else if alEqual(ov, alCat(bytesByte(85), bytesByte(29), bytesByte(15))) {
			bits := derReadTlv(buf, innerStart, innerEnd)
			if ((bits == nil) ||
				(!(nth(0, bits) == 3)) ||
				(!(nth(3, bits) == innerEnd)) ||
				(alWrap((nth(2, bits) - nth(1, bits))) < 2)) {
				return nil
			} else {
				unused := alAt(buf, nth(1, bits))
				last := alAt(buf, alWrap((nth(2, bits) - 1)))
				b0 := alAt(buf, alWrap((nth(1, bits) + 1)))
				if ((unused > 7) ||
					(!((last & alWrap((alWrap(alShl(1, unused)) - 1))) == 0)) ||
					((last & alWrap(alShl(1, unused))) == 0)) {
					return nil
				} else {
					return makeX509extensions(
						x509extensionsSanDnsNames(state),
						x509extensionsSanIpNames(state),
						x509extensionsSanPresent(state),
						x509extensionsIsCa(state),
						x509extensionsPathLen(state),
						true,
						(!((b0 & 4) == 0)),
						(!((b0 & 128) == 0)),
						x509extensionsEkuServerAuth(state),
						x509extensionsEkuClientAuth(state),
					)
				}
			}
		} else if alEqual(ov, alCat(bytesByte(85), bytesByte(29), bytesByte(37))) {
			seq := derReadTlv(buf, innerStart, innerEnd)
			if ((seq == nil) ||
				(!(nth(0, seq) == 48)) ||
				(!(nth(3, seq) == innerEnd)) ||
				(nth(1, seq) >= nth(2, seq))) {
				return nil
			} else {
				ek := x509EkuWalk(buf, nth(1, seq), nth(2, seq), nil, nil)
				if (ek == nil) {
					return nil
				} else {
					return makeX509extensions(
						x509extensionsSanDnsNames(state),
						x509extensionsSanIpNames(state),
						x509extensionsSanPresent(state),
						x509extensionsIsCa(state),
						x509extensionsPathLen(state),
						x509extensionsKeyUsagePresent(state),
						x509extensionsKeyCertSign(state),
						x509extensionsDigitalSignature(state),
						alHead(ek),
						alTail(ek),
					)
				}
			}
		} else if alTruthy(critical) {
			return nil
		} else {
			return state
		}
	}
}

// Decode BasicConstraints strictly: the SEQUENCE holds an optional cA BOOLEAN (exactly one 0x00 or 0xFF octet)
// and then an optional canonical pathLenConstraint INTEGER, nothing else; any other or trailing content is nil.
// local
func x509ParseBasicConstraints(buf string, start int64, end int64, state X509Extensions) *X509Extensions {
	seq := derReadTlv(buf, start, end)
	if ((seq == nil) || (!(nth(0, seq) == 48)) || (!(nth(3, seq) == end))) {
		return nil
	} else {
		cend := nth(2, seq)
		first := func() any { if (nth(1, seq) == cend) { return nil }; return derReadTlv(buf, nth(1, seq), cend) }()
		boolP := ((!(first == nil)) && (nth(0, first) == 1))
		bval := func() any { if (alTruthy(boolP) && (alWrap((nth(2, first) - nth(1, first))) == 1)) { return alAt(buf, nth(1, first)) }; return -1 }()
		poff := func() any { if alTruthy(boolP) { return nth(3, first) }; return nth(1, seq) }()
		pt := func() any { if (poff == cend) { return nil }; return derReadTlv(buf, poff, cend) }()
		pv := func() any { if (pt == nil) { return -1 }; return derUnsignedValue(buf, pt) }()
		if (((first == nil) && (!(nth(1, seq) == cend))) ||
			(alTruthy(boolP) && (!(bval == 0)) && (!(bval == 255))) ||
			((pt == nil) && (!(poff == cend))) ||
			((!(pt == nil)) && ((pv == nil) || (!(nth(3, pt) == cend))))) {
			return nil
		} else {
			return makeX509extensions(
				x509extensionsSanDnsNames(state),
				x509extensionsSanIpNames(state),
				x509extensionsSanPresent(state),
				(bval == 255),
				func() any { if (pt == nil) { return -1 }; return alInt(pv) }(),
				x509extensionsKeyUsagePresent(state),
				x509extensionsKeyCertSign(state),
				x509extensionsDigitalSignature(state),
				x509extensionsEkuServerAuth(state),
				x509extensionsEkuClientAuth(state),
			)
		}
	}
}

// Walk the Extensions SEQUENCE and reject duplicates.
// local
func x509ExtensionsLoop(buf string, off int64, end int64, seen map[string]bool, state X509Extensions) *X509Extensions {
	if (off == end) {
		return state
	} else {
		ext := derReadTlv(buf, off, end)
		if ((ext == nil) || (!(nth(0, ext) == 48))) {
			return nil
		} else {
			oid := derReadTlv(buf, nth(1, ext), nth(2, ext))
			if (oid == nil) {
				return nil
			} else {
				ov := alSub(buf, nth(1, oid), nth(2, oid))
				if alHas(seen, ov) {
					return nil
				} else {
					next := x509ApplyExtension(buf, ext, state)
					if (next == nil) {
						return nil
					} else {
						return x509ExtensionsLoop(buf, nth(3, ext), end, alPut(seen, ov, true), next)
					}
				}
			}
		}
	}
}

// Decode the optional v3 Extensions wrapper.
// local
func x509ParseExtensions(buf string, off int64, end int64) *X509Extensions {
	if (off == end) {
		return x509ExtensionDefaults()
	} else {
		wrap := derReadTlv(buf, off, end)
		if ((wrap == nil) || (!(nth(0, wrap) == 163)) || (!(nth(3, wrap) == end))) {
			return nil
		} else {
			seq := derReadTlv(buf, nth(1, wrap), nth(2, wrap))
			if ((seq == nil) || (!(nth(0, seq) == 48)) || (!(nth(3, seq) == nth(2, wrap)))) {
				return nil
			} else {
				return x509ExtensionsLoop(buf, nth(1, seq), nth(2, seq), map[any]any{}, x509ExtensionDefaults())
			}
		}
	}
}

// Parse the X.509 fields needed for TLS authentication and path validation.
// local
func x509ParseCertificate(der string) *X509Certificate {
	cert := derReadTlv(der, 0, alLen(der))
	if ((cert == nil) || (!(nth(0, cert) == 48)) || (!(nth(3, cert) == alLen(der)))) {
		return nil
	} else {
		tbs := derReadTlv(der, nth(1, cert), nth(2, cert))
		outerAlg := func() any { if (tbs == nil) { return nil }; return derReadTlv(der, nth(3, tbs), nth(2, cert)) }()
		sigbits := func() any { if (outerAlg == nil) { return nil }; return derReadTlv(der, nth(3, outerAlg), nth(2, cert)) }()
		if ((tbs == nil) ||
			(outerAlg == nil) ||
			(sigbits == nil) ||
			(!(nth(0, tbs) == 48)) ||
			(!(nth(0, outerAlg) == 48)) ||
			(!(nth(0, sigbits) == 3)) ||
			(nth(2, sigbits) <= nth(1, sigbits)) ||
			(!(nth(3, sigbits) == nth(2, cert))) ||
			(!(alAt(der, nth(1, sigbits)) == 0))) {
			return nil
		} else {
			first := derReadTlv(der, nth(1, tbs), nth(2, tbs))
			base := func() any { if ((!(first == nil)) && (nth(0, first) == 160)) { return nth(3, first) }; return nth(1, tbs) }()
			serial := derReadTlv(der, base, nth(2, tbs))
			innerAlg := func() any { if (serial == nil) { return nil }; return derReadTlv(der, nth(3, serial), nth(2, tbs)) }()
			issuer := func() any { if (innerAlg == nil) { return nil }; return derReadTlv(der, nth(3, innerAlg), nth(2, tbs)) }()
			validity := func() any { if (issuer == nil) { return nil }; return derReadTlv(der, nth(3, issuer), nth(2, tbs)) }()
			subject := func() any { if (validity == nil) { return nil }; return derReadTlv(der, nth(3, validity), nth(2, tbs)) }()
			spki := func() any { if (subject == nil) { return nil }; return derReadTlv(der, nth(3, subject), nth(2, tbs)) }()
			if ((serial == nil) ||
				(innerAlg == nil) ||
				(issuer == nil) ||
				(validity == nil) ||
				(subject == nil) ||
				(spki == nil) ||
				(!(nth(0, issuer) == 48)) ||
				(!(nth(0, validity) == 48)) ||
				(!(nth(0, subject) == 48)) ||
				(!(nth(0, spki) == 48)) ||
				(!(alEqual(alSub(der, nth(3, serial), nth(3, innerAlg)), alSub(der, nth(3, tbs), nth(3, outerAlg)))))) {
				return nil
			} else {
				nb := derReadTlv(der, nth(1, validity), nth(2, validity))
				na := func() any { if (nb == nil) { return nil }; return derReadTlv(der, nth(3, nb), nth(2, validity)) }()
				key := x509ParseSpki(der, spki)
				ext := x509ParseExtensions(der, nth(3, spki), nth(2, tbs))
				kind := x509SignatureKind(der, outerAlg)
				nbSec := func() any { if (nb == nil) { return -1 }; return x509Time(der, nb) }()
				naSec := func() any { if (na == nil) { return -1 }; return x509Time(der, na) }()
				if ((nb == nil) ||
					(na == nil) ||
					(key == nil) ||
					(ext == nil) ||
					(kind == nil) ||
					(nbSec < 0) ||
					(naSec < 0) ||
					(nbSec > naSec) ||
					(!(nth(3, na) == nth(2, validity)))) {
					return nil
				} else {
					return makeX509certificate(
						der,
						alSub(der, nth(1, cert), nth(3, tbs)),
						kind,
						alSub(der, alWrap((nth(1, sigbits) + 1)), nth(2, sigbits)),
						alSub(der, nth(3, innerAlg), nth(3, issuer)),
						alSub(der, nth(3, validity), nth(3, subject)),
						nbSec,
						naSec,
						x509NameCn(der, subject, nth(1, subject)),
						x509extensionsSanDnsNames(ext),
						x509extensionsSanIpNames(ext),
						x509extensionsSanPresent(ext),
						x509extensionsIsCa(ext),
						x509extensionsPathLen(ext),
						x509extensionsKeyUsagePresent(ext),
						x509extensionsKeyCertSign(ext),
						x509extensionsDigitalSignature(ext),
						x509extensionsEkuServerAuth(ext),
						key,
						x509extensionsEkuClientAuth(ext),
					)
				}
			}
		}
	}
}

// Extract Ed25519 32-byte public key structurally from X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo.
// local
func tlsExtractCertEd25519Pub(certDer string) *string {
	n := alLen(certDer)
	cTlv := derReadTlv(certDer, 0, n)
	if ((cTlv == nil) || (!(nth(0, cTlv) == 48)) || (!(nth(3, cTlv) == n))) {
		return nil
	} else {
		tbs := derReadTlv(certDer, nth(1, cTlv), nth(2, cTlv))
		if ((tbs == nil) || (!(nth(0, tbs) == 48))) {
			return nil
		} else {
			tstart := nth(1, tbs)
			tend := nth(2, tbs)
			first := derReadTlv(certDer, tstart, tend)
			if (first == nil) {
				return nil
			} else {
				afterVer := func() any { if (nth(0, first) == 160) { return nth(3, first) }; return tstart }()
				spkiOff := derSkipN(certDer, afterVer, tend, 5)
				if (spkiOff < 0) {
					return nil
				} else {
					spki := derReadTlv(certDer, spkiOff, tend)
					if ((spki == nil) || (!(nth(0, spki) == 48))) {
						return nil
					} else {
						alg := derReadTlv(certDer, nth(1, spki), nth(2, spki))
						bs := func() any { if (alg == nil) { return nil }; return derReadTlv(certDer, nth(3, alg), nth(2, spki)) }()
						if ((alg == nil) || (!(nth(0, alg) == 48)) || (bs == nil) || (!(nth(0, bs) == 3))) {
							return nil
						} else {
							oidTlv := derReadTlv(certDer, nth(1, alg), nth(2, alg))
							bsStart := nth(1, bs)
							bsEnd := nth(2, bs)
							if ((oidTlv == nil) ||
								(!(nth(0, oidTlv) == 6)) ||
								(!(nth(3, oidTlv) == nth(2, alg))) ||
								(!(nth(3, bs) == nth(2, spki))) ||
								(!(alEqual(alSub(certDer, nth(1, oidTlv), nth(2, oidTlv)), bytesConcat([]any{bytesByte(43), bytesByte(101), bytesByte(112)})))) ||
								(!(alWrap((bsEnd - bsStart)) == 33)) ||
								(!(alAt(certDer, bsStart) == 0))) {
								return nil
							} else {
								return alSub(certDer, alWrap((bsStart + 1)), bsEnd)
							}
						}
					}
				}
			}
		}
	}
}

// Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
func acrTlsCertPubkey(certDer string) *string {
	return tlsExtractCertEd25519Pub(certDer)
}

// Parse a decimal integer beginning at off, stopping at the first nondigit.
// local
func decimalAt(s string, off int64, v int64) int64 {
	if (off >= alLen(s)) {
		return v
	} else {
		c := alAt(s, off)
		if ((c >= 48) && (c <= 57)) {
			return decimalAt(s, alWrap((off + 1)), alWrap((alWrap((v * 10)) + alWrap((c - 48)))))
		} else {
			return v
		}
	}
}

// Obtain current Unix epoch seconds: combines /proc/stat btime + /proc/uptime and refines with
// /sys/class/rtc/rtc0/since_epoch when present and within 2s (eliminating floor(btime)+floor(uptime)
// 0..1.99s truncation lag without trusting an unsynced or local-time hardware RTC).
// local
// !caps: !fs-ro
func x509NowSeconds() int64 {
	stat := readFile("/proc/stat")
	at := stringFind(stat, "btime ", 0)
	uptime := readFile("/proc/uptime")
	procNow := func() any { if (at < 0) { return -1 }; return alWrap((decimalAt(stat, alWrap((at + 6)), 0) + decimalAt(uptime, 0, 0))) }()
	if ((procNow < 0) || (sysStat("/sys/class/rtc/rtc0/since_epoch") == nil)) {
		return procNow
	} else {
		rtcS := readFile("/sys/class/rtc/rtc0/since_epoch")
		if ((alLen(rtcS) > 0) && (alAt(rtcS, 0) >= 48) && (alAt(rtcS, 0) <= 57)) {
			rtc := decimalAt(rtcS, 0, 0)
			if ((rtc >= procNow) && (alWrap((rtc - procNow)) <= 2)) {
				return rtc
			} else {
				return procNow
			}
		} else {
			return procNow
		}
	}
}

// Verify one certificate signature with the issuer public key.
// local
func x509VerifySignature(cert X509Certificate, issuer X509Certificate) bool {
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

// Whole seconds the true time may exceed x509-now-seconds: that clock is floor(btime) + floor(uptime), trailing
// true time by under 2 s, so a certificate whose notBefore is the next second may already be valid.
// local
func x509ClockSlack() int64 {
	return 1
}

// Return t if cert's validity period can contain the true time, which lies in [now, now + 2) seconds: a
// certificate issued within the last 2 s is never read as not yet valid (notAfter keeps the lower bound).
// local
func x509TimeValid(cert X509Certificate, now int64) bool {
	return ((alWrap((now + x509ClockSlack())) >= x509certificateNotBefore(cert)) &&
		(now <= x509certificateNotAfter(cert)))
}

// Require current validity and CA/keyCertSign constraints for an issuing certificate.
// local
func x509IssuerValid(cert X509Certificate, now int64) bool {
	return alAnd(
		x509TimeValid(cert, now),
		func() any {
			return alAnd(
				x509certificateIsCa(cert),
				func() any {
					return alOr(
						(!alTruthy(x509certificateKeyUsagePresent(cert))),
						func() any {
							return x509certificateKeyCertSign(cert)
						},
					)
				},
			)
		},
	)
}

// Outcome of one path search: ok when a trusted path was found, budget the signature-verification
// allowance left, so an exhaustive search can never cost more checks than it started with.
type X509PathRes struct {
	Ok bool
	Budget int64
}

func makeX509pathres(ok bool, budget int64) X509PathRes {
	return X509PathRes{Ok: ok, Budget: budget}
}

// Signature verifications one chain validation may spend in total (matching Go's crypto/x509 budget).
// Colliding CA candidates would otherwise make path building factorial in the chain length.
// local
func x509MaxSigChecks() int64 {
	return 100
}

// Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint.
// local
func x509IssuerEligible(cert X509Certificate, issuer X509Certificate, now int64, caBelow int64) bool {
	return alAnd(
		alEqual(x509certificateIssuer(cert), x509certificateSubject(issuer)),
		func() any {
			return alAnd(
				x509IssuerValid(issuer, now),
				func() any {
					return ((x509certificatePathLen(issuer) < 0) || (caBelow <= x509certificatePathLen(issuer)))
				},
			)
		},
	)
}

// EKU permits purpose: clientAuth when client-auth, else serverAuth (both hold when EKU is absent).
// local
func x509EkuPermits(cert X509Certificate, clientAuth bool) bool {
	if alTruthy(clientAuth) {
		return x509certificateEkuClientAuth(cert)
	} else {
		return x509certificateEkuServerAuth(cert)
	}
}

// Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
// enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
// local
func x509TryRoots(cert X509Certificate, roots []X509Certificate, now int64, caBelow int64, clientAuth bool, budget int64) X509PathRes {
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

// Drop every intermediate whose DER equals used, so a path never revisits a certificate.
// local
func x509Without(certs []X509Certificate, used X509Certificate, acc []X509Certificate) []X509Certificate {
	if (certs == nil) {
		return reverse(acc)
	} else if alEqual(x509certificateDer(alHead(certs)), x509certificateDer(used)) {
		return x509Without(alTail(certs), used, acc)
	} else {
		return x509Without(alTail(certs), used, alCons(alHead(certs), acc))
	}
}

// Try every matching intermediate candidate in cands and continue path building toward roots; each
// intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
// from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
// is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
// rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
// or renewed intermediate sharing a subject and key with a rejected one is still tried.
// local
func x509TryIntermediates(cert X509Certificate, cands []X509Certificate, allInter []X509Certificate, roots []X509Certificate, now int64, caBelow int64, depth int64, clientAuth bool, budget int64) X509PathRes {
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
func x509ValidatePathLoop(cert X509Certificate, intermediates []X509Certificate, roots []X509Certificate, now int64, caBelow int64, depth int64, clientAuth bool, budget int64) X509PathRes {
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

// Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present.
// local
func x509LeafUsageOk(cert X509Certificate, clientAuth bool) bool {
	return alAnd(
		alOr(
			(!alTruthy(x509certificateKeyUsagePresent(cert))),
			func() any {
				return x509certificateDigitalSignature(cert)
			},
		),
		func() any {
			return x509EkuPermits(cert, clientAuth)
		},
	)
}

// Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
// spending at most x509-max-sig-checks signature verifications on the whole search.
// local
func x509ValidateChain(chain []X509Certificate, roots []X509Certificate, hostname string, now int64) bool {
	return alAnd(
		(!(chain == nil)),
		func() any {
			return alAnd(
				(!(roots == nil)),
				func() any {
					return alAnd(
						(now >= 0),
						func() any {
							return alAnd(
								(alLen(chain) <= tlsMaxPeerChain()),
								func() any {
									return func() any {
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
									}()
								},
							)
						},
					)
				},
			)
		},
	)
}

// Validate an mTLS client chain (no endpoint name): leaf validity, digitalSignature and clientAuth usage,
// and a path to one client trust anchor whose intermediates also permit clientAuth.
// local
func x509ValidateClientChain(chain []X509Certificate, roots []X509Certificate, now int64) bool {
	return alAnd(
		(!(chain == nil)),
		func() any {
			return alAnd(
				(!(roots == nil)),
				func() any {
					return alAnd(
						(now >= 0),
						func() any {
							return alAnd(
								(alLen(chain) <= tlsMaxPeerChain()),
								func() any {
									return func() any {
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
									}()
								},
							)
						},
					)
				},
			)
		},
	)
}

// Parse all certificates in a DER list, failing closed if any is malformed.
// local
func x509ParseList(ders []string, acc []X509Certificate) *[]X509Certificate {
	if (ders == nil) {
		return reverse(acc)
	} else {
		cert := x509ParseCertificate(alHead(ders))
		if (cert == nil) {
			return nil
		} else {
			return x509ParseList(alTail(ders), alCons(cert, acc))
		}
	}
}

// Parse usable anchors from a heterogeneous system bundle, skipping unsupported algorithms.
// local
func x509ParseRoots(ders []string, acc []X509Certificate) []X509Certificate {
	if (ders == nil) {
		return reverse(acc)
	} else {
		cert := x509ParseCertificate(alHead(ders))
		return x509ParseRoots(
			alTail(ders),
			func() any { if (cert == nil) { return acc }; return alCons(cert, acc) }(),
		)
	}
}

// Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path.
// local
// !caps: !fs-ro
func x509LoadCaArgument(pemOrPath string) string {
	if (alLen(pemOrPath) == 0) {
		return ""
	} else if (stringFind(pemOrPath, "-----BEGIN CERTIFICATE-----", 0) >= 0) {
		return pemOrPath
	} else {
		return readFile(pemOrPath)
	}
}

// Check each CertificateEntry length without treating the chain as PKI trust. This client requests
// no status_request or SCT, so any CertificateEntry extension is unsolicited and rejected (RFC 8446 4.4.2).
// local
func tlsCertEntriesOk(msg string, i int64, end int64) bool {
	if (i == end) {
		return true
	} else if (alWrap((i + 5)) > end) {
		return nil
	} else {
		n := u24BeAt(msg, i)
		ext := alWrap((alWrap((i + 3)) + n))
		off := alWrap((ext + 2))
		return alAnd(
			(n > 0),
			func() any {
				return alAnd(
					(off <= end),
					func() any {
						return alAnd((u16BeAt(msg, ext) == 0), func() any { return tlsCertEntriesOk(msg, off, end) })
					},
				)
			},
		)
	}
}

// Extract leaf DER only from a well-framed server Certificate with an empty request context.
// local
func tlsExtractLeafCert(msg string) *string {
	n := alLen(msg)
	if ((n >= 14) &&
		(alAt(msg, 4) == 0) &&
		(u24BeAt(msg, 5) == alWrap((n - 8))) &&
		alTruthy(tlsCertEntriesOk(msg, 8, n))) {
		return alSub(msg, 11, alWrap((11 + u24BeAt(msg, 8))))
	} else {
		panic("non-exhaustive")
	}
}

// Collect every DER certificate from a validated TLS Certificate list.
// local
func tlsCertListLoop(msg string, i int64, end int64, acc []string) []string {
	if (i == end) {
		return reverse(acc)
	} else {
		n := u24BeAt(msg, i)
		certEnd := alWrap((alWrap((i + 3)) + n))
		next := alWrap((alWrap((certEnd + 2)) + u16BeAt(msg, certEnd)))
		return tlsCertListLoop(msg, next, end, alCons(alSub(msg, alWrap((i + 3)), certEnd), acc))
	}
}

// Extract a complete, nonempty DER chain from a framed TLS Certificate message.
// local
func tlsExtractCertChain(msg string) *[]string {
	n := alLen(msg)
	if ((n >= 14) &&
		(alAt(msg, 4) == 0) &&
		(u24BeAt(msg, 5) == alWrap((n - 8))) &&
		alTruthy(tlsCertEntriesOk(msg, 8, n))) {
		out := tlsCertListLoop(msg, 8, n, nil)
		if (out == nil) {
			return nil
		} else {
			return out
		}
	} else {
		panic("non-exhaustive")
	}
}

// Bind the signature to the RFC 8446 server or client CertificateVerify context and handshake hash.
// local
func tlsCvContext(thHash string, client bool) string {
	return alCat("                                                                ", func() any { if alTruthy(client) { return "TLS 1.3, client CertificateVerify" }; return "TLS 1.3, server CertificateVerify" }(), bytesByte(0), thHash)
}

// Parse and verify a supported TLS 1.3 CertificateVerify signature over the transcript, using the client
// context when client is true (mTLS) and the server context otherwise.
// local
func tlsVerifyCv(msg string, certPub X509PublicKey, transcript string, client bool) bool {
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
func tlsClientFlight(fd int64, hk map[AlSym]string, tr string, cfg TLSClientCfg, deadline int64, expected int64, seq Word64, buf string, pub X509PublicKey, cipher int64, alpn string, creq string, peer string) *TLSConnection {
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

// Validate EncryptedExtensions for this ClientHello: only the empty SNI acknowledgement, a well-formed
// supported_groups hint and, when ALPN was offered, exactly one offered protocol. Returns the selected
// protocol ("" when none) or nil to reject.
// local
func tlsEeAlpn(ext map[int64]string, offered []string) *string {
	sni := alHas(ext, 0)
	groups := alHas(ext, 10)
	alpn := alHas(ext, 16)
	if ((alLen(ext) == alWrap((alWrap((func() any { if alTruthy(sni) { return 1 }; return 0 }() + func() any { if alTruthy(groups) { return 1 }; return 0 }())) + func() any { if alTruthy(alpn) { return 1 }; return 0 }()))) &&
		((!alTruthy(sni)) || alEqual(alGet(ext, 0), "")) &&
		((!alTruthy(groups)) ||
			alTruthy(func() any {
				ids := alGet(ext, 10)
				n := alLen(ids)
				return ((n >= 4) && ((n & 1) == 0) && (u16BeAt(ids, 0) == alWrap((n - 2))))
			}()))) {
		if (!alTruthy(alpn)) {
			return ""
		} else {
			names := tlsAlpnParse(alGet(ext, 16))
			if ((!(names == nil)) && (alTail(names) == nil) && alTruthy(strMember(alHead(names), offered))) {
				return alHead(names)
			} else {
				panic("non-exhaustive")
			}
		}
	} else {
		panic("non-exhaustive")
	}
}

// Parse an in-handshake CertificateRequest: empty context and a well-formed extension vector holding
// signature_algorithms. Returns that extension body, or nil to reject.
// local
func tlsParseCertRequest(msg string) *string {
	if ((alLen(msg) < 7) || (!(alAt(msg, 4) == 0))) {
		return nil
	} else {
		ext := tlsExtAt(msg, 5)
		if ((!(ext == nil)) && alHas(ext, 13) && alTruthy(tlsSigalgsOk(alGet(ext, 13)))) {
			return alGet(ext, 13)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Finished is exactly one SHA-256 HMAC. Comparison always scans all 32 verify bytes.
// local
func tlsFinishedOk(msg string, key string, th string) bool {
	return alAnd(
		(alLen(msg) == 36),
		func() any {
			return bytesCtEq(alSub(msg, 4, 36), tls13FinishedVerify(key, th))
		},
	)
}

// Start the authenticated server flight with EncryptedExtensions, before accepting any certificate.
// local
// !caps: (!io !fs-ro)
func tlsClientProcessHs(fd int64, hk map[AlSym]string, tr string, cfg TLSClientCfg, deadline int64, cipher int64) *TLSConnection {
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
		makeTlsmeta(nil, cipher, alpn, peer),
	)
}

// Send the client's second flight, then install application keys derived from the transcript through
// server Finished (tr). After a CertificateRequest it first sends Certificate (empty when no identity is
// configured or the server did not offer this key's scheme) and, with a certificate, CertificateVerify.
// local
// !caps: !io
func tlsClientSendFinished(fd int64, hk map[AlSym]string, cfg TLSClientCfg, tr string, cipher int64, alpn string, creq string, peer string) *TLSConnection {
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

// A boolean option is set unless absent, "0", "false" or "no".
// local
func tlsOptFlag(opts map[AlSym]string, key AlSym) bool {
	s := alMapGetOr(opts, key, "")
	return (!(alEqual(s, "") || alEqual(s, "0") || alEqual(s, "false") || alEqual(s, "no")))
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
		return makeTlsservercfg([]any{certDer}, key, kind, tlsAlpnCsv(alpnS, 0, nil), roots, required, pref)
	}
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
func tlsServerPick(hello TLSHello, cfg TLSServerCfg) int64 {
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
		(!(alLen(tlsservercfgKey(cfg)) == 32))) {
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
func tlsServerRetry(fd int64, cfg TLSServerCfg, deadline int64, ch1 string, hello1 TLSHello, cipher int64) *TLSConnection {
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
func tlsServerHello(fd int64, cfg TLSServerCfg, deadline int64, prefix string, hello TLSHello, cipher int64, ccsSent bool) *TLSConnection {
	priv := random32()
	shared := tlsSharedSecret(priv, alAt(hello, 0))
	sid := alAt(hello, 1)
	if (shared == nil) {
		return tlsAbort(fd)
	} else {
		sh := tlsBuildServerHello(random32(), x25519Base(priv), sid, cipher)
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

// True for the mTLS "no certificate" Certificate: empty context and empty certificate_list.
// local
func tlsEmptyCertMsg(msg string) bool {
	return ((alLen(msg) == 8) && (alAt(msg, 4) == 0) && (u24BeAt(msg, 5) == 0))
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

// Most certificates (leaf plus intermediates) an unauthenticated mTLS client may present; this bounds
// path-building work done before any client signature is checked.
// local
func tlsMaxClientChain() int64 {
	return 5
}

// Most certificates any peer chain (server or client) may carry before it is rejected unparsed, so a
// chain of colliding CA candidates cannot drive path building at all.
// local
func tlsMaxPeerChain() int64 {
	return 16
}

// Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
// CertificateVerify must sign the transcript through that Certificate with the client context.
// local
// !caps: (!io !fs-ro)
func tlsServerClientCert(fd int64, cfg TLSServerCfg, hk map[AlSym]string, tr string, deadline int64, cm TLSHandshake, cipher int64, alpn string) *TLSConnection {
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
	return tlsmetaUpdateOwed(tlsconnectionMeta(c))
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
		func() any {
			m := tlsconnectionMeta(c)
			return makeTlsmeta(owed, tlsmetaCipher(m), tlsmetaAlpn(m), tlsmetaPeerCert(m))
		}(),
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
		hkdfExpandLabel(next, "key", "", tlsCipherKeyLen(tlsmetaCipher(tlsconnectionMeta(c)))),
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

// Validate one NewSessionTicket's vectors. This profile intentionally discards tickets.
// local
func tlsTicketOk(msg string) bool {
	n := alLen(msg)
	return alAnd(
		(n >= 17),
		func() any {
			return func() any {
				ticket := alWrap((13 + alAt(msg, 12)))
				return alAnd(
					(alWrap((ticket + 2)) <= n),
					func() any {
						return func() any {
							size := u16BeAt(msg, ticket)
							return ((size > 0) && (!(tlsExtAt(msg, alWrap((alWrap((ticket + 2)) + size))) == nil)))
						}()
					},
				)
			}()
		},
	)
}

// Split one post-handshake record into complete messages, holding at most one partial message as
// fragments joined once, so reassembly stays linear. Only NewSessionTicket (clients) and 5-byte
// KeyUpdate types are accepted, checked as soon as the 4-byte header is known.
// local
func tlsPhSplit(body string, off int64, pend []string, have int64, want int64, msgs []string, client bool) *TLSPostHs {
	n := alLen(body)
	if (off == n) {
		return []any{reverse(msgs), pend, have, want}
	} else if (want < 0) {
		take := func() any { if (alWrap((n - off)) < alWrap((4 - have))) { return alWrap((n - off)) }; return alWrap((4 - have)) }()
		hdr := alCat(bytesConcat(reverse(pend)), alSub(body, off, alWrap((off + take))))
		if (alLen(hdr) < 4) {
			return []any{reverse(msgs), []any{hdr}, alLen(hdr), -1}
		} else {
			typ := alAt(hdr, 0)
			total := alWrap((4 + u24BeAt(hdr, 1)))
			if (((typ == 4) && alTruthy(client) && (total <= 131850)) || ((typ == 24) && (total == 5))) {
				return tlsPhSplit(body, alWrap((off + take)), []any{hdr}, 4, total, msgs, client)
			} else {
				panic("non-exhaustive")
			}
		}
	} else {
		take := func() any { if (alWrap((n - off)) < alWrap((want - have))) { return alWrap((n - off)) }; return alWrap((want - have)) }()
		pend_2 := alCons(alSub(body, off, alWrap((off + take))), pend)
		have_2 := alWrap((have + take))
		if (have_2 < want) {
			return []any{reverse(msgs), pend_2, have_2, want}
		} else {
			return tlsPhSplit(
				body,
				alWrap((off + take)),
				nil,
				0,
				-1,
				alCons(bytesConcat(reverse(pend_2)), msgs),
				client,
			)
		}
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
		rec := tlsReadRecord(tlsconnectionFd(conn), deadline)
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
			next := tlsUpdateSeq(conn, (!alTruthy(client)), tlsSeqNext(seq))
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
		makeTlsmeta(nil, 4867, "", ""),
	)
	ku := alCat(bytesByte(24), bytesU24Be(1), bytesByte(1))
	nst := alCat(bytesByte(4), bytesU24Be(15), bytesU32Be(3600), bytesU32Be(0), bytesByte(1), "a", bytesU16Be(1), "b", bytesU16Be(0))
	both := tlsPhSplit(alCat(nst, ku), 0, nil, 0, -1, nil, true)
	rot := func() any { if (both == nil) { return nil }; return tlsPhApply(conn, alAt(both, 0), (alAt(both, 2) == 0)) }()
	half := tlsPhSplit(alSub(ku, 0, 2), 0, nil, 0, -1, nil, true)
	rest := func() any { if (half == nil) { return nil }; return tlsPhSplit(alSub(ku, 2, 5), 0, alAt(half, 1), alAt(half, 2), alAt(half, 3), nil, true) }()
	late := tlsPhSplit(alCat(ku, nst), 0, nil, 0, -1, nil, true)
	return alAnd(
		(!(rot == nil)),
		func() any {
			return alAnd(
				tlsUpdateOwed(rot),
				func() any {
					return (alEqual(tlsconnectionSSecret(rot), hkdfExpandLabel(sec, "traffic upd", "", 32)) &&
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
				},
			)
		},
	)
}

// Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
// timeout-ms bounds the whole call. nil is terminal, including timeout; the caller must close the socket.
// !caps: !io
func acrTlsRead[R any](conn TLSConnection, timeoutMs int64) *struct{ Head TLSConnection; Tail R } {
	return tlsReadLoop(conn, tlsDeadline(timeoutMs), nil, 0, -1, 32)
}

// Send close_notify when the write sequence is still usable, then release the socket once.
// !caps: !io
func acrTlsClose(conn TLSConnection) bool {
	fd := tlsconnectionFd(conn)
	client := tlsconnectionClient(conn)
	tlsWriteEnc(
		fd,
		func() any { if alTruthy(client) { return tlsconnectionCKey(conn) }; return tlsconnectionSKey(conn) }(),
		func() any { if alTruthy(client) { return tlsconnectionCIv(conn) }; return tlsconnectionSIv(conn) }(),
		tlsWriteSeq(conn),
		21,
		bytesU16Be(256),
	)
	return acrTcpClose(fd)
}

// Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256) or 4867 (TLS_CHACHA20_POLY1305_SHA256).
func acrTlsCipher(conn TLSConnection) int64 {
	return tlsmetaCipher(tlsconnectionMeta(conn))
}

// Negotiated ALPN protocol, or "" when none was agreed.
func acrTlsAlpn(conn TLSConnection) string {
	return tlsmetaAlpn(tlsconnectionMeta(conn))
}

// Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response.
func acrTlsUpdateOwed(conn TLSConnection) bool {
	return tlsmetaUpdateOwed(tlsconnectionMeta(conn))
}

// DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
// verified client certificate on an mTLS server connection, or "" when the peer sent none.
func acrTlsPeerCert(conn TLSConnection) string {
	return tlsmetaPeerCert(tlsconnectionMeta(conn))
}

// Bytes allowed before the blank line ending an HTTP header block (the lib/acr_http.aln default).
// local
func httpsMaxHeader() int64 {
	return 65536
}

// Empty mailbox marker for an HTTPS worker actor monitored by https-reaper.
type HttpsWorkerMsg interface {
	isHttpsWorkerMsg()
}

type HttpsWorkerUnused struct{}

func (HttpsWorkerUnused) isHttpsWorkerMsg() {}

// Reaper commands for the legacy HTTPS accept loop: 'stop, (list 'accept fd), or (list 'closed worker-pid).
type TlsHttpsReaperMsg = any /* AlSym | []any */

// Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper.
// local
// !caps: (!io !fs-ro !actors !e)
func httpsConnActor[R any](fd int64, certDer string, privSeed string, handler func(map[AlSym]string) map[AlSym]R, reaper AlPid[TlsHttpsReaperMsg]) bool {
	acrHttpsHandleConn(fd, certDer, privSeed, handler)
	{
		var me AlPid[HttpsWorkerMsg] = self()
		send(reaper, alCons(alSym("closed"), alCons(me, nil)))
	}
	return true
}

// Spawn and monitor one worker per accepted socket, closing the socket of any worker that crashes or is
// killed (a stale handle close is a no-op), so handler failures never leak descriptors or hang clients.
// After 'stop it exits once every worker has finished.
// local
// !caps: (!io !fs-ro !actors !e)
func httpsReaper[R any](certDer string, privSeed string, handler func(map[AlSym]string) map[AlSym]R, active map[AlPid[HttpsWorkerMsg]]int64, stopping bool) bool {
	if (alTruthy(stopping) && (alLen(active) == 0)) {
		return true
	} else {
		msg := recv()
		if (pairp(msg) && alEq(alHead(msg), alSym("accept"))) {
			fd := nth(1, msg)
			var me AlPid[TlsHttpsReaperMsg] = self()
			var w AlPid[HttpsWorkerMsg] = spawn(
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

// Accept until acr-https-stop closes the listener. A zero-byte read reports whether the listener handle is
// still open, so transient accept failures (EMFILE, a full handle table) back off and retry instead of
// silently ending the server; accept itself waits indefinitely, so idle periods are harmless.
// local
// !caps: (!io !actors)
func acrHttpsAcceptLoop(lfd int64, reaper AlPid[TlsHttpsReaperMsg]) bool {
	fd := acrTcpAccept(lfd, -1)
	if (!(fd == nil)) {
		send(reaper, alCons(alSym("accept"), alCons(fd, nil)))
		return acrHttpsAcceptLoop(lfd, reaper)
	} else if (acrTcpRead(lfd, 0, 0) == nil) {
		send(reaper, alSym("stop"))
		return true
	} else {
		{
			__xar_msg := alRecvTimeout(20) // recv-match
			if __xar_msg == nil {
				_ = nil
			} else {
			}
		}
		return acrHttpsAcceptLoop(lfd, reaper)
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

// Incremental HTTP message reader: reversed chunks, byte count, last three bytes, header end (-1 until
// seen) and message length (-1 unknown, -2 without Content-Length, else header end plus Content-Length).
type HttpAcc struct {
	Chunks []string
	Total int64
	Tail string
	BodyStart int64
	Want int64
}

func makeHttpacc(chunks []string, total int64, tail string, bodyStart int64, want int64) HttpAcc {
	return HttpAcc{Chunks: chunks, Total: total, Tail: tail, BodyStart: bodyStart, Want: want}
}

// An empty reader.
// local
func httpAccNew() HttpAcc {
	return makeHttpacc(nil, 0, "", -1, -1)
}

// Offset just past the first CRLFCRLF that ends in data appended at stream offset base, or -1.
// Only the three bytes before data need rescanning, so every byte is searched a bounded number of times.
// local
func httpAccFindEnd(tail string, data string, base int64) int64 {
	j := stringFind(
		alCat(tail, alSub(data, 0, func() any { if (alLen(data) < 3) { return alLen(data) }; return 3 }())),
		"\r\n\r\n",
		0,
	)
	if (j >= 0) {
		return alWrap((alWrap((base - alLen(tail))) + alWrap((j + 4))))
	} else {
		k := stringFind(data, "\r\n\r\n", 0)
		if (k < 0) {
			return -1
		} else {
			return alWrap((base + alWrap((k + 4))))
		}
	}
}

// The last three stream bytes after appending data.
// local
func httpAccTail(tail string, data string) string {
	if (alLen(data) >= 3) {
		return alSub(data, alWrap((alLen(data) - 3)), alLen(data))
	} else {
		j := alCat(tail, data)
		return alSub(j, func() any { if (alLen(j) > 3) { return alWrap((alLen(j) - 3)) }; return 0 }(), alLen(j))
	}
}

// Join the received chunks once.
// local
func httpAccBytes(a HttpAcc) string {
	return bytesConcat(reverse(httpaccChunks(a)))
}

// Append one decrypted chunk in linear time, parsing Content-Length once when the header block ends.
// An empty chunk (a zero-length RFC 8446 Application Data record) leaves the reader unchanged. nil
// rejects an oversized header block or message, or a malformed/duplicate Content-Length or any
// Transfer-Encoding.
// local
func httpAccPush(a HttpAcc, data string, maxLen int64) *HttpAcc {
	if (alLen(data) == 0) {
		return a
	} else {
		base := httpaccTotal(a)
		total := alWrap((base + alLen(data)))
		chunks := alCons(data, httpaccChunks(a))
		if (total > maxLen) {
			return nil
		} else if (httpaccBodyStart(a) >= 0) {
			return makeHttpacc(chunks, total, "", httpaccBodyStart(a), httpaccWant(a))
		} else {
			bs := httpAccFindEnd(httpaccTail(a), data, base)
			if (bs < 0) {
				if (total > httpsMaxHeader()) {
					return nil
				} else {
					return makeHttpacc(chunks, total, httpAccTail(httpaccTail(a), data), -1, -1)
				}
			} else if (bs > httpsMaxHeader()) {
				return nil
			} else {
				buf := bytesConcat(reverse(chunks))
				cl := parseHttpContentLength(buf, 0, bs, -2)
				if (cl == -1) {
					return nil
				} else if (cl == -2) {
					return makeHttpacc([]any{buf}, total, "", bs, -2)
				} else if (alWrap((bs + cl)) > maxLen) {
					return nil
				} else {
					return makeHttpacc([]any{buf}, total, "", bs, alWrap((bs + cl)))
				}
			}
		}
	}
}

// Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
// Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
// Application Data records are tolerated, so an empty-record peer fails fast.
// local
// !caps: !io
func acrHttpsReadReqLoop(conn TLSConnection, deadline int64, acc HttpAcc, maxLen int64, remEmpty int64) *struct{ Head TLSConnection; Tail string } {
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

// Dispatch a simple HTTP/1.1 request as a string-valued map; headers are not exposed by this profile.
// local
// !caps: !e
func callHttpHandler[R any](handler func(map[AlSym]string) map[AlSym]R, data string) map[AlSym]R {
	nl := stringFind(data, "\r\n", 0)
	line := func() any { if (nl < 0) { return "" }; return alSub(data, 0, nl) }()
	sp1 := bytesFindByte(line, 0, 32)
	sp2 := func() any { if (sp1 < 0) { return -1 }; return bytesFindByte(line, alWrap((sp1 + 1)), 32) }()
	method := func() any { if (sp1 < 0) { return "" }; return alSub(line, 0, sp1) }()
	fpath := func() any { if (sp2 < 0) { return "" }; return alSub(line, alWrap((sp1 + 1)), sp2) }()
	qpos := bytesFindByte(fpath, 0, 63)
	path := func() any { if (qpos < 0) { return fpath }; return alSub(fpath, 0, qpos) }()
	query := func() any { if (qpos < 0) { return "" }; return alSub(fpath, alWrap((qpos + 1)), alLen(fpath)) }()
	start := findHttpBodyStart(data, 0)
	body := func() any { if (start < 0) { return "" }; return alSub(data, start, alLen(data)) }()
	return handler(map[any]any{
		alSym(":method"): method,
		alSym(":path"): path,
		alSym(":query"): query,
		alSym(":body"): body,
	})
}

// Accept a header field value only if it is field-vchar, SP or HTAB throughout (RFC 9110 5.5): no CR or LF.
// local
func httpValueOk(s string, i int64) bool {
	return alOr(
		(i >= alLen(s)),
		func() any {
			return func() any {
				c := alAt(s, i)
				return alAnd(
					((c == 9) || ((c >= 32) && (!(c == 127)))),
					func() any {
						return httpValueOk(s, alWrap((i + 1)))
					},
				)
			}()
		},
	)
}

// True when s[i..) is all ASCII digits.
// local
func httpDigitsOk(s string, i int64) bool {
	return alOr(
		(i >= alLen(s)),
		func() any {
			return alAnd(
				(alAt(s, i) >= 48),
				func() any {
					return alAnd((alAt(s, i) <= 57), func() any { return httpDigitsOk(s, alWrap((i + 1))) })
				},
			)
		},
	)
}

// Standard reason phrases for common codes; other valid codes get a neutral phrase.
// local
func httpReason(code int64) string {
	if (code == 200) {
		return "OK"
	} else if (code == 201) {
		return "Created"
	} else if (code == 204) {
		return "No Content"
	} else if (code == 301) {
		return "Moved Permanently"
	} else if (code == 302) {
		return "Found"
	} else if (code == 304) {
		return "Not Modified"
	} else if (code == 400) {
		return "Bad Request"
	} else if (code == 401) {
		return "Unauthorized"
	} else if (code == 403) {
		return "Forbidden"
	} else if (code == 404) {
		return "Not Found"
	} else if (code == 405) {
		return "Method Not Allowed"
	} else if (code == 413) {
		return "Content Too Large"
	} else if (code == 500) {
		return "Internal Server Error"
	} else if (code == 503) {
		return "Service Unavailable"
	} else {
		return "Status"
	}
}

// Serialize a validated status line, Content-Type, exact Content-Length and body.
// local
func httpRespWire(code int64, ct string, body string) string {
	return alCat("HTTP/1.1 ", numberToString(code), " ", httpReason(code), "\r\n", "Content-Type: ", ct, "\r\n", "Content-Length: ", numberToString(alLen(body)), "\r\n", "Connection: close\r\n\r\n", body)
}

// Build the HTTP/1.1 response. A status outside 100..999 (integer or three-digit string), a Content-Type
// that is not one header field value, or a non-string body becomes a 500, so handler output that echoes
// request data can never split the response or inject headers.
// local
func buildHttpResp[V any](resp map[AlSym]V) string {
	status := func() any { if alHas(resp, alSym(":status")) { return alGet(resp, alSym(":status")) }; return 200 }()
	body := func() any { if alHas(resp, alSym(":body")) { return alGet(resp, alSym(":body")) }; return "" }()
	ct := func() any { if alHas(resp, alSym(":content-type")) { return alGet(resp, alSym(":content-type")) }; return "text/plain" }()
	code := func() any {
		if (numberp(status) && (status >= 100) && (status <= 999)) {
			return alInt(status)
		} else if (stringp(status) &&
			(alLen(status) == 3) &&
			alTruthy(httpDigitsOk(status, 0)) &&
			(!(alAt(status, 0) == 48))) {
			return alInt(status)
		} else {
			return -1
		}
	}()
	if ((code > 0) && stringp(body) && stringp(ct) && (alLen(ct) > 0) && alTruthy(httpValueOk(ct, 0))) {
		return httpRespWire(code, ct, body)
	} else {
		return httpRespWire(500, "text/plain", "Internal Server Error")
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

// Find the offset after the HTTP header terminator, or -1 when incomplete.
// local
func findHttpBodyStart(resp string, i int64) int64 {
	end := stringFind(resp, "\r\n\r\n", i)
	if (end < 0) {
		return -1
	} else {
		return alWrap((end + 4))
	}
}

// Accept only trailing spaces/tabs after the decimal header value.
// local
func httpOwsOnly(s string, i int64, end int64) bool {
	return alOr(
		(i == end),
		func() any {
			return func() any {
				c := alAt(s, i)
				return alAnd(((c == 32) || (c == 9)), func() any { return httpOwsOnly(s, alWrap((i + 1)), end) })
			}()
		},
	)
}

// Parse a bounded decimal Content-Length with optional whitespace on either side.
// local
func parseClDigits(s string, i int64, end int64, acc int64, seen bool) int64 {
	if (i >= end) {
		if alTruthy(seen) {
			return acc
		} else {
			return -1
		}
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			if (acc > 419430) {
				return -1
			} else {
				v := alWrap((alWrap((acc * 10)) + alWrap((c - 48))))
				if (v > 4194304) {
					return -1
				} else {
					return parseClDigits(s, alWrap((i + 1)), end, v, true)
				}
			}
		} else if ((c == 32) || (c == 9)) {
			if alTruthy(seen) {
				if alTruthy(httpOwsOnly(s, alWrap((i + 1)), end)) {
					return acc
				} else {
					return -1
				}
			} else {
				return parseClDigits(s, alWrap((i + 1)), end, acc, nil)
			}
		} else {
			return -1
		}
	}
}

// Case-insensitive prefix check for "content-length:" at s[i..end).
// local
func isClHeaderAt(s string, i int64, end int64, pat string, j int64) bool {
	if (j >= alLen(pat)) {
		return true
	} else if (alWrap((i + j)) >= end) {
		return nil
	} else {
		c := alAt(s, alWrap((i + j)))
		lc := func() any { if ((c >= 65) && (c <= 90)) { return alWrap((c + 32)) }; return c }()
		if (lc == alAt(pat, j)) {
			return isClHeaderAt(s, i, end, pat, alWrap((j + 1)))
		} else {
			panic("non-exhaustive")
		}
	}
}

// Scan ALL HTTP headers for Content-Length / Transfer-Encoding conflicts.
// Returns -2 if absent, -1 if malformed/duplicate Content-Length/Transfer-Encoding present, >=0 exact value.
// local
func parseHttpContentLength(hdrs string, i int64, end int64, found int64) int64 {
	if (i >= end) {
		return found
	} else {
		nl0 := bytesFindByte(hdrs, i, 10)
		nextI := func() any { if ((nl0 < 0) || (nl0 >= end)) { return end }; return alWrap((nl0 + 1)) }()
		if alTruthy(isClHeaderAt(hdrs, i, end, "transfer-encoding:", 0)) {
			return -1
		} else if alTruthy(isClHeaderAt(hdrs, i, end, "content-length:", 0)) {
			if (!(found == -2)) {
				return -1
			} else {
				v := func() any { if ((nl0 < alWrap((i + 16))) || (!(alAt(hdrs, alWrap((nl0 - 1))) == 13))) { return -1 }; return parseClDigits(hdrs, alWrap((i + 15)), alWrap((nl0 - 1)), 0, nil) }()
				if (v < 0) {
					return -1
				} else {
					return parseHttpContentLength(hdrs, nextI, end, v)
				}
			}
		} else {
			return parseHttpContentLength(hdrs, nextI, end, found)
		}
	}
}

// Return t if every byte of s[i..n) is printable non-whitespace ASCII (safe for HTTP request line/Host).
// local
func httpsWireAtomLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if alTruthy(func() any {
		b := alAt(s, i)
		return ((b <= 32) || (b == 127))
	}()) {
		return nil
	} else {
		return httpsWireAtomLoop(s, alWrap((i + 1)), n)
	}
}

// Validate that s is non-empty and free of spaces, CR, LF, NUL, and control bytes.
// local
func httpsWireAtomP(s string) bool {
	return alAnd((alLen(s) > 0), func() any { return httpsWireAtomLoop(s, 0, alLen(s)) })
}

// Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
// linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
// local
// !caps: !io
func acrHttpsReadLoop(conn TLSConnection, deadline int64, acc HttpAcc, maxLen int64, remEmpty int64) *struct{ Head TLSConnection; Tail string } {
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

// A header terminator split across byte-sized chunks is found once, Content-Length completes the request,
// empty chunks change nothing, oversized or smuggling-shaped headers fail, and CR/LF never reaches a
// request or response line.
// local
func httpsSelfCheck() bool {
	a1 := httpAccPush(httpAccNew(), "GET / HTTP/1.1\r\nContent-Length: 3\r", 4194304)
	a2 := func() any { if (a1 == nil) { return nil }; return httpAccPush(a1, "\n\r", 4194304) }()
	a3 := func() any { if (a2 == nil) { return nil }; return httpAccPush(a2, "\nab", 4194304) }()
	a4 := func() any { if (a3 == nil) { return nil }; return httpAccPush(a3, "c", 4194304) }()
	a5 := func() any { if (a4 == nil) { return nil }; return httpAccPush(a4, "", 4194304) }()
	badCt := buildHttpResp(
		map[any]any{
			alSym(":status"): "200",
			alSym(":content-type"): "text/html\r\nSet-Cookie: a=b",
			alSym(":body"): "x",
		},
	)
	ok := buildHttpResp(map[any]any{alSym(":status"): "404", alSym(":body"): "none"})
	return alAnd(
		(!(a2 == nil)),
		func() any {
			return alAnd(
				(httpaccBodyStart(a2) < 0),
				func() any {
					return alAnd(
						(!(a3 == nil)),
						func() any {
							return alAnd(
								(httpaccBodyStart(a3) == 37),
								func() any {
									return alAnd(
										(httpaccWant(a3) == 40),
										func() any {
											return alAnd(
												(httpaccTotal(a3) == 39),
												func() any {
													return alAnd(
														(!(a4 == nil)),
														func() any {
															return alAnd(
																alEqual(alSub(httpAccBytes(a4), 0, 40), "GET / HTTP/1.1\r\nContent-Length: 3\r\n\r\nabc"),
																func() any {
																	return alAnd(
																		(!(a5 == nil)),
																		func() any {
																			return alAnd(
																				(httpaccTotal(a5) == 40),
																				func() any {
																					return alAnd(
																						(alLen(httpaccChunks(a5)) == alLen(httpaccChunks(a4))),
																						func() any {
																							return alAnd(
																								(httpAccPush(httpAccNew(), zeroBytes(65537), 4194304) == nil),
																								func() any {
																									return alAnd(
																										(httpAccPush(
																											httpAccNew(),
																											"POST / HTTP/1.1\r\nContent-Length: 2305843009213693957\r\n\r\n",
																											4194304,
																										) == nil),
																										func() any {
																											return alAnd(
																												(httpAccPush(httpAccNew(), "POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n", 4194304) == nil),
																												func() any {
																													return alAnd(
																														(stringFind(badCt, "HTTP/1.1 500 ", 0) == 0),
																														func() any {
																															return alAnd(
																																(stringFind(badCt, "Set-Cookie", 0) < 0),
																																func() any {
																																	return alAnd(
																																		(stringFind(ok, "HTTP/1.1 404 Not Found\r\n", 0) == 0),
																																		func() any {
																																			return alAnd(
																																				(stringFind(
																																					buildHttpResp(map[any]any{alSym(":status"): "2x0", alSym(":body"): ""}),
																																					"HTTP/1.1 500 ",
																																					0,
																																				) == 0),
																																				func() any {
																																					return alAnd(
																																						httpsWireAtomP("/ok?x=1"),
																																						func() any {
																																							return ((!(alTruthy(httpsWireAtomP("/a\r\nX: y")))) && (!(alTruthy(httpsWireAtomP("GE T")))))
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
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

// Format an HTTP Host header value from sni, wrapping bare IPv6 literals in brackets per RFC 9110.
// local
func httpsHostHeader(sni string) string {
	if ((bytesFindByte(sni, 0, 58) >= 0) &&
		(!((alLen(sni) >= 2) && (alAt(sni, 0) == 91) && (alAt(sni, alWrap((alLen(sni) - 1))) == 93)))) {
		return alCat("[", sni, "]")
	} else {
		return sni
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

