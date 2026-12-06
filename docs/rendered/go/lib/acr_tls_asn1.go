// [Alien pure view (go) | 88 fns, 4 structs | 3 effectful]
package acr_tls_asn1

// Alien semantics helpers used below
type AlSym string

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
	case int:
		return int64(v)
	case float64:
		return int64(v)
	case string:
		var n int64
		neg := false
		i := 0
		if i < len(v) && v[i] == '-' { neg = true; i++ }
		for ; i < len(v) && v[i] >= '0' && v[i] <= '9'; i++ { n = n*10 + int64(v[i]-'0') }
		if neg { return -n }
		return n
	default:
		return 0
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

// module acr_tls_asn1

// export: hostname-ip-literal, x509-endpoint-match, x509-hostname-match, pem-parse-certs, pem-load-system-ca, pem-parse-ec-key, x509-self-check, x509publickey, make-x509publickey, x509publickey-kind, x509publickey-key, x509publickey-exponent, x509certificate, x509certificate-tbs, x509certificate-sig-alg, x509certificate-signature, x509certificate-common-name, x509certificate-san-dns-names, x509certificate-san-ip-names, x509certificate-san-present, x509certificate-public-key, tls-extract-cert-ed25519-pub, x509-cert-pubkey, decimal-at, x509-now-seconds, x509-time-valid, x509pathres, make-x509pathres, x509pathres-ok, x509pathres-budget, x509-max-sig-checks, x509-issuer-eligible, x509-eku-permits, x509-without, x509-leaf-usage-ok, x509-parse-list, x509-parse-roots, x509-load-ca-argument, tls-extract-leaf-cert, tls-extract-cert-chain, x509extensions

// import acr_net

// import acr_tls_crypto

// import result as r

// import exp.x509_pqc as pqc

// Compare ASCII DNS names case-insensitively without allocating normalized copies.
// local
func dnsEqualLoop(a string, b string, i int64) bool {
	return ((i == alLen(a)) ||
		((asciiLowerByte(alAt(a, i)) == asciiLowerByte(alAt(b, i))) &&
			alTruthy(dnsEqualLoop(a, b, alWrap((i + 1))))))
}

// Compare complete ASCII DNS names case-insensitively and reject embedded NUL bytes.
// local
func dnsEqual(a string, b string) bool {
	return ((alLen(a) == alLen(b)) &&
		(bytesFindByte(a, 0, 0) < 0) &&
		(bytesFindByte(b, 0, 0) < 0) &&
		alTruthy(dnsEqualLoop(a, b, 0)))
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
		return ((bytesFindByte(pattern, 0, 42) < 0) && alTruthy(dnsEqual(host, pattern)))
	} else {
		suffix := alSub(pattern, 1, alLen(pattern))
		dot2 := bytesFindByte(suffix, 1, 46)
		split := bytesFindByte(host, 0, 46)
		return ((bytesFindByte(suffix, 0, 42) < 0) &&
			(dot2 >= 0) &&
			(split > 0) &&
			(alWrap((alLen(host) - split)) == alLen(suffix)) &&
			alTruthy(dnsEqual(alSub(host, split, alLen(host)), suffix)))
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
func x509HostnameMatch(host string, sanNames []string, commonName string, sanPresent bool) bool {
	if alTruthy(hostnameIpLiteral(host)) {
		return (alTruthy(sanPresent) && alTruthy(hostnameIpAnyMatch(host, sanNames)))
	} else if alTruthy(sanPresent) {
		return hostnameDnsAnyMatch(host, sanNames)
	} else {
		return hostnameDnsPatternMatch(host, commonName)
	}
}

// Match a DNS host against any presented dNSName SAN identity.
// local
func hostnameDnsAnyMatch(host string, names []string) bool {
	return ((!(names == nil)) &&
		(alTruthy(hostnameDnsPatternMatch(host, alHead(names))) ||
			alTruthy(hostnameDnsAnyMatch(host, alTail(names)))))
}

// Match an IP literal against any presented iPAddress SAN identity.
// local
func hostnameIpAnyMatch(host string, names []string) bool {
	return ((!(names == nil)) &&
		(alTruthy(hostnameIpPatternMatch(host, alHead(names))) ||
			alTruthy(hostnameIpAnyMatch(host, alTail(names)))))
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
func pemParseCerts(pem string) []string {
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
func pemLoadSystemCa() string {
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
			alEqual(alSub(der, alWrap((nth(1, bits) + 1)), nth(2, bits)), ecdsaP256PublicKeyImpl(d)))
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
	} else if (x509MldsaAlgLevel(der, alg) > 0) {
		return parsePkcs8Mldsa(der)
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

// Decode an ML-DSA PKCS #8 key (seed, expandedKey or both, checked by exp.x509_pqc) to (cons 'mldsaNN seed);
// nil for an expanded-only key, since TLS signing needs the 32-byte seed.
// local
func parsePkcs8Mldsa(der string) *struct{ Head AlSym; Tail string } {
	_ = pqc.mldsaPkcs8Decode(der)
	if false {
		if (alLen(pqc.mldsaprivkeySeed(k)) == 32) {
			return alCons(pqc.mldsaKind(pqc.mldsaprivkeyLevel(k)), pqc.mldsaprivkeySeed(k))
		} else {
			panic("non-exhaustive")
		}
	}
	if false {
		return nil
	}
	panic("non-exhaustive")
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
// (P-256, Ed25519 or seed-bearing ML-DSA). Returns (cons 'p256 d), (cons 'ed25519 seed) or
// (cons 'mldsa44/'mldsa65/'mldsa87 seed), or nil for anything else.
func pemParseEcKey(pem string) *struct{ Head AlSym; Tail string } {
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
func x509SelfCheck() bool {
	empty := x509BcProbe([]any{48, 0}, nil)
	ca := x509BcProbe([]any{48, 3, 1, 1, 255}, nil)
	ca0 := x509BcProbe([]any{48, 6, 1, 1, 255, 2, 1, 0}, nil)
	v6 := parseIpv6Bytes("::ffff:127.0.0.1")
	return ((!(empty == nil)) &&
		(!alTruthy(x509extensionsIsCa(empty))) &&
		(x509extensionsPathLen(empty) == -1) &&
		(!(ca == nil)) &&
		alTruthy(x509extensionsIsCa(ca)) &&
		(x509extensionsPathLen(ca) == -1) &&
		(!(ca0 == nil)) &&
		alTruthy(x509extensionsIsCa(ca0)) &&
		(x509extensionsPathLen(ca0) == 0) &&
		(x509BcProbe([]any{48, 2, 255, 255}, nil) == nil) &&
		(x509BcProbe([]any{48, 3, 1, 1, 1}, nil) == nil) &&
		(x509BcProbe([]any{48, 4, 1, 2, 255, 255}, nil) == nil) &&
		(x509BcProbe([]any{48, 5, 1, 1, 255, 255, 255}, nil) == nil) &&
		(x509BcProbe([]any{48, 8, 1, 1, 255, 2, 1, 0, 5, 0}, nil) == nil) &&
		(x509BcProbe([]any{48, 3, 4, 1, 0}, nil) == nil) &&
		(!(alTruthy(hostnameDnsPatternMatch("bank.com.", "*.com.")))) &&
		(!(alTruthy(hostnameDnsPatternMatch("bank.com", "*.com")))) &&
		(!(alTruthy(hostnameDnsPatternMatch("a..com", "*..com")))) &&
		(!(alTruthy(hostnameDnsPatternMatch("a.b.com", "*.*.com")))) &&
		(!(alTruthy(hostnameDnsPatternMatch("127.0.0.1.", "127.0.0.1.")))) &&
		(!(alTruthy(hostnameDnsPatternMatch("www.example.com..", "www.example.com")))) &&
		alTruthy(hostnameDnsPatternMatch("www.example.com.", "www.example.com")) &&
		alTruthy(hostnameDnsPatternMatch("a.example.com", "*.example.com.")) &&
		(!(v6 == nil)) &&
		alEqual(v6, parseIpv6Bytes("0:0:0:0:0:ffff:7f00:1")) &&
		(!(parseIpv6Bytes("[::1.2.3.4]") == nil)) &&
		alEqual(parseIpv6Bytes("[::1.2.3.4]"), parseIpv6Bytes("::102:304")) &&
		(parseIpv6Bytes("::ffff:127.0.0.256") == nil) &&
		(parseIpv6Bytes("1:2:3:4:5:6:7:1.2.3.4") == nil) &&
		(parseIpv6Bytes("::ffff:1.2.3.4:5") == nil) &&
		(parseIpv6Bytes("1.2.3.4") == nil) &&
		alTruthy(x509IssuerValid(x509WindowCert(1001, 2000), 1000)) &&
		(!(alTruthy(x509IssuerValid(x509WindowCert(1002, 2000), 1000)))) &&
		alTruthy(x509IssuerValid(x509WindowCert(0, 1000), 1000)) &&
		(!(alTruthy(x509IssuerValid(x509WindowCert(0, 999), 1000)))))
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

// ML-DSA level (44, 65 or 87) of an AlgorithmIdentifier TLV holding exactly an id-ml-dsa-* OID with absent
// parameters, else 0.
// local
func x509MldsaAlgLevel(buf string, alg []int64) int64 {
	v := alSub(buf, nth(1, alg), nth(2, alg))
	if (!(alLen(v) == 11)) {
		return 0
	} else if alEqual(v, alSub(pqc.mldsaAlgIdDer(44), 2, 13)) {
		return 44
	} else if alEqual(v, alSub(pqc.mldsaAlgIdDer(65), 2, 13)) {
		return 65
	} else if alEqual(v, alSub(pqc.mldsaAlgIdDer(87), 2, 13)) {
		return 87
	} else {
		return 0
	}
}

// Map supported X.509 signature OIDs to internal names ('mldsa44/'mldsa65/'mldsa87 for pure ML-DSA).
// local
func x509SignatureKind(buf string, alg []int64) *AlSym {
	oid := derReadTlv(buf, nth(1, alg), nth(2, alg))
	lvl := x509MldsaAlgLevel(buf, alg)
	if (oid == nil) {
		return nil
	} else {
		v := alSub(buf, nth(1, oid), nth(2, oid))
		if (lvl > 0) {
			return pqc.mldsaKind(lvl)
		} else if alEqual(v, alCat(bytesByte(43), bytesByte(101), bytesByte(112))) {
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

// Decode Ed25519, P-256, RSA or exact-length ML-DSA-44/65/87 SubjectPublicKeyInfo.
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
		lvl := x509MldsaAlgLevel(buf, alg)
		if (oid == nil) {
			return nil
		} else {
			ov := alSub(buf, nth(1, oid), nth(2, oid))
			if (lvl > 0) {
				if (alLen(key) == pqc.mldsaPkLen(lvl)) {
					return makeX509publickey(pqc.mldsaKind(lvl), key, 0)
				} else {
					panic("non-exhaustive")
				}
			} else if alEqual(ov, alCat(bytesByte(43), bytesByte(101), bytesByte(112))) {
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
func x509CertPubkey(certDer string) *string {
	return tlsExtractCertEd25519Pub(certDer)
}

// Parse a decimal integer beginning at off, stopping at the first nondigit.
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
// /sys/class/rtc/rtc0/since_epoch when present and within [-1, +3]s (eliminating floor(btime)+floor(uptime)
// 0..1.99s truncation lag and preventing a +2s->+3s boundary flap back to proc-now, while still rejecting
// unsynced or local-time hardware RTCs).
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
			diff := alWrap((rtc - procNow))
			if ((diff >= -1) && (diff <= 3)) {
				return rtc
			} else {
				return procNow
			}
		} else {
			return procNow
		}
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
func x509TimeValid(cert X509Certificate, now int64) bool {
	return ((alWrap((now + x509ClockSlack())) >= x509certificateNotBefore(cert)) &&
		(now <= x509certificateNotAfter(cert)))
}

// Require current validity and CA/keyCertSign constraints for an issuing certificate.
// local
func x509IssuerValid(cert X509Certificate, now int64) bool {
	return (alTruthy(x509TimeValid(cert, now)) &&
		alTruthy(x509certificateIsCa(cert)) &&
		((!alTruthy(x509certificateKeyUsagePresent(cert))) ||
			alTruthy(x509certificateKeyCertSign(cert))))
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
func x509MaxSigChecks() int64 {
	return 100
}

// Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint.
func x509IssuerEligible(cert X509Certificate, issuer X509Certificate, now int64, caBelow int64) bool {
	return (alEqual(x509certificateIssuer(cert), x509certificateSubject(issuer)) &&
		alTruthy(x509IssuerValid(issuer, now)) &&
		((x509certificatePathLen(issuer) < 0) || (caBelow <= x509certificatePathLen(issuer))))
}

// EKU permits purpose: clientAuth when client-auth, else serverAuth (both hold when EKU is absent).
func x509EkuPermits(cert X509Certificate, clientAuth bool) bool {
	if alTruthy(clientAuth) {
		return x509certificateEkuClientAuth(cert)
	} else {
		return x509certificateEkuServerAuth(cert)
	}
}

// Drop every intermediate whose DER equals used, so a path never revisits a certificate.
func x509Without(certs []X509Certificate, used X509Certificate, acc []X509Certificate) []X509Certificate {
	if (certs == nil) {
		return reverse(acc)
	} else if alEqual(x509certificateDer(alHead(certs)), x509certificateDer(used)) {
		return x509Without(alTail(certs), used, acc)
	} else {
		return x509Without(alTail(certs), used, alCons(alHead(certs), acc))
	}
}

// Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present.
func x509LeafUsageOk(cert X509Certificate, clientAuth bool) bool {
	return (((!alTruthy(x509certificateKeyUsagePresent(cert))) ||
			alTruthy(x509certificateDigitalSignature(cert))) &&
		alTruthy(x509EkuPermits(cert, clientAuth)))
}

// Parse all certificates in a DER list, failing closed if any is malformed.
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
		return ((n > 0) &&
			(off <= end) &&
			(u16BeAt(msg, ext) == 0) &&
			alTruthy(tlsCertEntriesOk(msg, off, end)))
	}
}

// Extract leaf DER only from a well-framed server Certificate with an empty request context.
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

