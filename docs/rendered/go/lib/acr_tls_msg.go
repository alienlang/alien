// [Alien pure view (go) | 119 fns, 4 structs | 11 effectful]
package acr_tls_msg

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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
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
func alRecvTimeout(ms int64) any { _ = ms; return nil }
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

// module acr_tls_msg

// export: number-to-string, tlsrecord, tlsmeta, make-tlsmeta, tlsmeta-update-owed, tlsmeta-cipher, tlsmeta-alpn, tlsmeta-peer-cert, tlsclientcfg, make-tlsclientcfg, tlsclientcfg-sni, tlsclientcfg-pin, tlsclientcfg-ca-pem, tlsclientcfg-require-ca, tlsclientcfg-ciphers, tlsclientcfg-alpn, tlsclientcfg-cert-chain, tlsclientcfg-key, tlsclientcfg-key-kind, tlsclientcfg-groups, tlsclientcfg-insecure, tlsclientcfg-with-insecure, tlshello, tlshandshake, tls-header, tls-plain-record, tls-write-record, tls-seq-ok, tls-seq-next, tls-seq-zero, tls-nonce, tls-deadline, tls-ms-left, tls-record-header-ok, tls-read-record, tls-strip-inner, tls-dummy-ccs, tls-hs-type-ok, tls-chunk-end, tls-abort, tls-alpn-csv-ok, tls-alpn-csv, tls-alpn-wire, tls-alpn-parse, tls-alpn-select, tls-build-client-hello, tls-build-server-hello, tls-build-server-hello-psk, tls-ext-at, tls-id-offered, i64-member, tls-parse-client-hello, tls-ch-psk-info, tls-key-scheme, tls-hrr-random, tls-build-hrr, tls-parse-server-hello, tls-parse-server-hello-psk, be-words, tls-negotiation-self-check, tls-cert-msg-self-check, tls-build-ee, tls-build-cert, tls-build-cert-request, tls-build-finished, tls-ee-cache, tls-ee-cache-get, tls-client-cfg, tls-opt-ms, tls-client-suites, tls-server-suite, tls-client-identity, tls-cv-context, tls-ee-alpn, tls-parse-cert-request, tls-finished-ok, tls-opt-flag, tls-empty-cert-msg, tls-max-client-chain, tls-max-peer-chain, tls-ticket-ok, tls-ph-split, httpsworkermsg, tlshttpsreapermsg, acr-https-accept-loop, httpacc, httpacc-total, httpacc-want, http-acc-new, http-acc-bytes, tlshttpreq, tlshttpresp, http-acc-push, call-http-handler, build-http-resp, find-http-body-start, parse-http-content-length, https-wire-atom-p, https-self-check, https-host-header, tlsposths, tls-group-x25519, tls-group-hybrid, tls-groups-opt, tls-kem-client-share, tls-kem-server-encaps, tls-kem-client-decaps, tls-record-limit, tls-seq-count, tls-kex-self-check, tls-client-trust-ok, tls-system-ca-pem, tls-hello-share, tls-group-with-share, tls-group-supported, tls-client-groups-default, tls-sigalgs-wire, tls-key-kind-opt

// import acr_net

// import acr_tls_crypto

// import acr_tls_asn1

// import acr_tls_psk

// import result as res

// import crypto_mlkem as kem

// Format a decimal length or HTTP status on the wire.
func numberToString(n int64) string {
	return alStr(n)
}

// Record tuple preserves the exact transmitted header for AEAD additional data.
type TLSRecord = []any

// Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite (4865, 4866 or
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

// Client handshake profile: SNI, optional Ed25519 pin, CA bundle and whether it is enforced, offered
// suites in preference order, offered ALPN protocols, the optional mTLS chain and signing key, the key
// exchange groups to offer shares for (preference order), and the explicit unauthenticated opt-in.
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
	Groups []int64
	Insecure bool
}

func makeTlsclientcfg(sni string, pin string, caPem string, requireCa bool, ciphers []int64, alpn []string, certChain []string, key string, keyKind AlSym, groups []int64, insecure bool) TLSClientCfg {
	return TLSClientCfg{Sni: sni, Pin: pin, CaPem: caPem, RequireCa: requireCa, Ciphers: ciphers, Alpn: alpn, CertChain: certChain, Key: key, KeyKind: keyKind, Groups: groups, Insecure: insecure}
}

// Parsed ClientHello: X25519 share ("" when absent), legacy session ID, supported offered suites in
// client order, offered ALPN protocols, the raw signature_algorithms extension, the X25519MLKEM768 share
// ("" when absent) and the supported_groups vector.
type TLSHello = []any

// One reassembled handshake message, unconsumed data, and the next record sequence number.
type TLSHandshake = []any

// Post-handshake reassembly result: complete messages, held fragments, bytes held, full length or -1.
type TLSPostHs = []any

// Build one record header, shared by framing and AEAD.
func tlsHeader(ct int64, n int64) string {
	return alCat(bytesByte(ct), bytesByte(3), bytesByte(3), bytesU16Be(n))
}

// Frame a nonempty TLSPlaintext record, or return nil if its length is out of range.
func tlsPlainRecord(ct int64, body string) *string {
	n := alLen(body)
	if ((n > 0) && (n <= 16384)) {
		return alCat(tlsHeader(ct, n), body)
	} else {
		panic("non-exhaustive")
	}
}

// Write a bounded nonempty TLSPlaintext record.
// !caps: !io
func tlsWriteRecord(fd int64, ct int64, body string) *int64 {
	wire := tlsPlainRecord(ct, body)
	if (wire == nil) {
		return nil
	} else {
		return acrTcpWrite(fd, wire, 10000)
	}
}

// Leave the final sequence number unused, so a direction that reaches it fails closed instead of wrapping.
func tlsSeqOk(seq Word64) bool {
	return (!((word64Hi(seq) == 4294967295) && (word64Lo(seq) == 4294967295)))
}

// Advance one record after checking the sequence is not exhausted.
func tlsSeqNext(seq Word64) Word64 {
	return word64Add(seq, makeWord64(0, 1))
}

// The first record at each encryption level uses the all-zero sequence number.
func tlsSeqZero() Word64 {
	return makeWord64(0, 0)
}

// XOR the 96-bit IV with four zero bytes followed by the network-order sequence number.
func tlsNonce(iv string, seq Word64) string {
	return bytesXor(iv, alCat(bytesU32(0), word64Be(seq)))
}

// Convert a caller timeout into an absolute sys-time-ns deadline (-1 waits forever, capped at one day).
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

// Drop exactly the compatibility-mode CCS defined by RFC 8446, during the handshake only.
func tlsDummyCcs(rec TLSRecord) bool {
	return ((alAt(rec, 0) == 20) && (alAt(alAt(rec, 2), 0) == 1))
}

// Match a handshake type against an expectation; 1311 admits CertificateRequest (13) or Certificate (11).
func tlsHsTypeOk(got int64, want int64) bool {
	return ((got == want) || ((want == 1311) && ((got == 13) || (got == 11))))
}

// Bound an outgoing record to at most 16 KiB of source bytes.
func tlsChunkEnd(data string, off int64) int64 {
	end := alWrap((off + 16384))
	if (end < alLen(data)) {
		return end
	} else {
		return alLen(data)
	}
}

// Close an unsuccessful handshake exactly once and return failure to its owner.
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
func tlsAlpnCsvOk(s string, off int64) bool {
	return ((alLen(s) == 0) ||
		alTruthy(func() any {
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
		}()))
}

// Split a validated comma-separated ALPN option into protocol names in order.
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
	return ((!(xs == nil)) && (alEqual(x, alHead(xs)) || alTruthy(strMember(x, alTail(xs)))))
}

// RFC 7301 server selection: the first server protocol the client also offered, else "".
func tlsAlpnSelect(server []string, client []string) string {
	if (server == nil) {
		return ""
	} else if alTruthy(strMember(alHead(server), client)) {
		return alHead(server)
	} else {
		return tlsAlpnSelect(alTail(server), client)
	}
}

// KeyShareEntry vector body for (group . key_exchange) shares in order.
// local
func tlsShareEntries(shares []struct{ Head int64; Tail string }, acc []string) string {
	if (shares == nil) {
		return bytesConcat(reverse(acc))
	} else {
		e := alHead(shares)
		return tlsShareEntries(
			alTail(shares),
			alCons(alCat(bytesU16Be(alHead(e)), bytesU16Be(alLen(alTail(e))), alTail(e)), acc),
		)
	}
}

// Group identifiers of shares, in order.
// local
func tlsShareGroups(shares []struct{ Head int64; Tail string }, acc []int64) []int64 {
	if (shares == nil) {
		return reverse(acc)
	} else {
		return tlsShareGroups(alTail(shares), alCons(alHead(alHead(shares)), acc))
	}
}

// Build ClientHello offering ciphers in preference order, one key share per offered group (supported_groups
// lists exactly those groups, so a server never needs a retry) and ALPN names, omitting RFC 6066 SNI for
// empty or IP-literal hosts.
func tlsBuildClientHello(random string, shares []struct{ Head int64; Tail string }, sniHost string, cipherIds []int64, alpn []string) string {
	ciphers := alCat(bytesU16Be(alWrap((2 * alLen(cipherIds)))), tlsU16List(cipherIds, nil))
	comp := alCat(bytesByte(1), bytesByte(0))
	extVer := alCat(bytesU16Be(43), bytesU16Be(3), bytesByte(2), bytesByte(3), bytesByte(4))
	gids := tlsU16List(tlsShareGroups(shares, nil), nil)
	extGrp := alCat(bytesU16Be(10), bytesU16Be(alWrap((2 + alLen(gids)))), bytesU16Be(alLen(gids)), gids)
	extSig := alCat(bytesU16Be(13), bytesU16Be(14), bytesU16Be(12), tlsSigalgsWire())
	ke := tlsShareEntries(shares, nil)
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

// Build ServerHello selecting cipher, group/share and optional pre_shared_key index (psk-idx < 0 omits ext 41).
func tlsBuildServerHelloPsk(random string, group int64, share string, sessionId string, cipher int64, pskIdx int64) string {
	extVer := alCat(bytesU16Be(43), bytesU16Be(2), bytesByte(3), bytesByte(4))
	extKs := alCat(bytesU16Be(51), bytesU16Be(alWrap((4 + alLen(share)))), bytesU16Be(group), bytesU16Be(alLen(share)), share)
	extPsk := func() any { if (pskIdx < 0) { return "" }; return alCat(bytesU16Be(41), bytesU16Be(2), bytesU16Be(pskIdx)) }()
	exts := alCat(extVer, extKs, extPsk)
	shBody := alCat(bytesByte(3), bytesByte(3), random, bytesByte(alLen(sessionId)), sessionId, bytesU16Be(cipher), bytesByte(0), bytesU16Be(alLen(exts)), exts)
	return alCat(bytesByte(2), bytesU24Be(alLen(shBody)), shBody)
}

// Build ServerHello selecting cipher and answering with this server's share for group (no PSK).
func tlsBuildServerHello(random string, group int64, share string, sessionId string, cipher int64) string {
	return tlsBuildServerHelloPsk(random, group, share, sessionId, cipher, -1)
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
	return ((off < end) &&
		((u16BeAt(s, off) == code) || alTruthy(tlsU16Member(s, alWrap((off + 2)), end, code))))
}

// Validate a one- or two-byte length prefixed vector of identifiers and check membership.
func tlsIdOffered(wire string, prefix int64, id int64) bool {
	n := alLen(wire)
	return ((n >= alWrap((prefix + 2))) &&
		((alWrap((n - prefix)) & 1) == 0) &&
		(func() any { if (prefix == 1) { return alAt(wire, 0) }; return u16BeAt(wire, 0) }() == alWrap((n - prefix))) &&
		alTruthy(tlsU16Member(wire, prefix, n, id)))
}

// Select correctly sized X25519 (32 B) and X25519MLKEM768 (1216 B) shares, as (x25519 . hybrid) with ""
// for an absent one, only after validating the entire key_share vector; a duplicate group, an empty entry
// or a wrongly sized known share rejects the hello. Missing shares lead to HelloRetryRequest.
// local
func tlsChShare(s string, off int64, xs string, hs string, seen map[int64]bool) *struct{ Head string; Tail string } {
	end := alLen(s)
	start := alWrap((off + 4))
	if (off == end) {
		return alCons(xs, hs)
	} else if (start > end) {
		return nil
	} else {
		group := u16BeAt(s, off)
		n := u16BeAt(s, alWrap((off + 2)))
		next := alWrap((start + n))
		if ((next > end) ||
			(n == 0) ||
			alHas(seen, group) ||
			((group == 29) && (!(n == 32))) ||
			((group == 4588) && (!(n == 1216)))) {
			return nil
		} else {
			return tlsChShare(
				s,
				next,
				func() any { if (group == 29) { return alSub(s, start, next) }; return xs }(),
				func() any { if (group == 4588) { return alSub(s, start, next) }; return hs }(),
				alPut(seen, group, true),
			)
		}
	}
}

// Collect the supported suites (0x1301 AES-128-GCM, 0x1302 AES-256-GCM, 0x1303 ChaCha20-Poly1305) in client order.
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
			func() any { if ((id >= 4865) && (id <= 4867) && (!(alTruthy(i64Member(id, acc))))) { return alCons(id, acc) }; return acc }(),
		)
	}
}

// Fixnum membership.
func i64Member(x int64, xs []int64) bool {
	return ((!(xs == nil)) && ((x == alHead(xs)) || alTruthy(i64Member(x, alTail(xs)))))
}

// Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID. supported_groups must
// list X25519 or X25519MLKEM768; a share is "" when its group has no key share (the server may retry).
// A present but malformed ALPN extension, or a signature_algorithms list that is not a well-formed
// vector, rejects the hello; the caller checks the offered schemes against its key.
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
					(!(alTruthy(tlsIdOffered(alMapGetOr(ext, 10, ""), 2, 29)) ||
						alTruthy(tlsIdOffered(alMapGetOr(ext, 10, ""), 2, 4588)))) ||
					(!(alTruthy(tlsSigalgsOk(alMapGetOr(ext, 13, ""))))) ||
					(!(alTruthy(tlsChPskValid(ch, ext))))) {
					return nil
				} else {
					shares := alMapGetOr(ext, 51, "")
					pub := func() any { if ((alLen(shares) >= 2) && (u16BeAt(shares, 0) == alWrap((alLen(shares) - 2)))) { return tlsChShare(shares, 2, "", "", map[any]any{}) }; return nil }()
					alpn := func() any { if alHas(ext, 16) { return tlsAlpnParse(alGet(ext, 16)) }; return nil }()
					if ((pub == nil) || (alHas(ext, 16) && (alpn == nil))) {
						return nil
					} else {
						return []any{
							alHead(pub),
							alSub(ch, 39, off),
							suites,
							alpn,
							alGet(ext, 13),
							alTail(pub),
							alGet(ext, 10),
						}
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

// The TLS 1.3 SignatureScheme this endpoint uses for a key kind: ecdsa_secp256r1_sha256, ed25519, or
// mldsa44 / mldsa65 / mldsa87 (0x0904 / 0x0905 / 0x0906, draft-ietf-tls-mldsa).
func tlsKeyScheme(kind AlSym) int64 {
	if alEq(kind, alSym("p256")) {
		return 1027
	} else if alEq(kind, alSym("mldsa44")) {
		return 2308
	} else if alEq(kind, alSym("mldsa65")) {
		return 2309
	} else if alEq(kind, alSym("mldsa87")) {
		return 2310
	} else {
		return 2055
	}
}

// Verified SignatureSchemes in preference order: ed25519, ecdsa_secp256r1_sha256, rsa_pss_rsae_sha256 and
// ML-DSA-44/65/87 (12 bytes), offered in ClientHello and CertificateRequest signature_algorithms.
func tlsSigalgsWire() string {
	return alCat(bytesU16Be(2055), bytesU16Be(1027), bytesU16Be(2052), bytesU16Be(2308), bytesU16Be(2309), bytesU16Be(2310))
}

// Key kind named by a 'key-kind / 'client-key-kind option: ed25519, p256 or mldsa44/65/87; 'none otherwise.
func tlsKeyKindOpt(s string) AlSym {
	if alEqual(s, "ed25519") {
		return alSym("ed25519")
	} else if alEqual(s, "p256") {
		return alSym("p256")
	} else if alEqual(s, "mldsa44") {
		return alSym("mldsa44")
	} else if alEqual(s, "mldsa65") {
		return alSym("mldsa65")
	} else if alEqual(s, "mldsa87") {
		return alSym("mldsa87")
	} else {
		return alSym("none")
	}
}

// RFC 8446 §4.1.3 HelloRetryRequest magic random value (SHA-256 of "HelloRetryRequest").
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

// Build a HelloRetryRequest (RFC 8446 4.1.4) that selects group and echoes the legacy session ID.
// Its random is the fixed SHA-256("HelloRetryRequest") value that marks a retry.
// The suite is the one the ServerHello will repeat.
func tlsBuildHrr(sessionId string, cipher int64, group int64) string {
	exts := alCat(bytesU16Be(43), bytesU16Be(2), bytesU16Be(772), bytesU16Be(51), bytesU16Be(2), bytesU16Be(group))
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

// Reject malformed PSK offers even when resumption is disabled. A well-framed modes
// extension need not offer DHE; that only makes its PSKs ineligible for selection.
// local
func tlsChPskValid(ch string, ext map[int64]string) bool {
	return ((!(alHas(ext, 41))) ||
		alTruthy(func() any {
			modes := alMapGetOr(ext, 45, "")
			n := alLen(modes)
			return alAnd(
				(n >= 2),
				func() any {
					return alAnd(
						(alAt(modes, 0) == alWrap((n - 1))),
						func() any {
							return alAnd(tlsPskCheckLastExt(ch), func() any { return (!(tlsPskParseChExt(ch, ext[41]) == nil)) })
						},
					)
				},
			)
		}()))
}

// Check whether a psk_key_exchange_modes (45) extension body offers mode 1 (psk_dhe_ke).
// local
func tlsKexModeDheLoop(s string, i int64, end int64) bool {
	return ((i < end) && ((alAt(s, i) == 1) || alTruthy(tlsKexModeDheLoop(s, alWrap((i + 1)), end))))
}

// Extract (has-psk-dhe-ke . pre_shared_key-body) from a validated ClientHello; "" body means no PSK offered.
func tlsChPskInfo(ch string) struct{ Head bool; Tail string } {
	sidLen := alAt(ch, 38)
	csOff := alWrap((39 + sidLen))
	compOff := alWrap((alWrap((csOff + 2)) + u16BeAt(ch, csOff)))
	extOff := alWrap((alWrap((compOff + 1)) + alAt(ch, compOff)))
	ext := tlsExtAt(ch, extOff)
	if ((ext == nil) || (!(alHas(ext, 41)))) {
		return struct{ Head bool; Tail string }{Head: nil, Tail: ""}
	} else {
		modes := alMapGetOr(ext, 45, "")
		mn := alLen(modes)
		dheOk := alAnd(
			(mn >= 2),
			func() any {
				return alAnd(
					(alAt(modes, 0) == alWrap((mn - 1))),
					func() any {
						return tlsKexModeDheLoop(modes, 1, mn)
					},
				)
			},
		)
		return struct{ Head bool; Tail string }{Head: dheOk, Tail: alGet(ext, 41)}
	}
}

// Require the offered TLS version, one of the offered suites and groups, and valid random; when psk-offered is
// true, also accept pre_shared_key (41) selecting identity 0. Returns #(suite group server-share psk-selected).
func tlsParseServerHelloPsk(sh string, offered []int64, groups []int64, pskOffered bool) *[]any {
	if ((alLen(sh) < 44) ||
		(!(u16BeAt(sh, 4) == 771)) ||
		(!(alAt(sh, 38) == 0)) ||
		(!(alTruthy(i64Member(u16BeAt(sh, 39), offered)))) ||
		(!(alAt(sh, 41) == 0)) ||
		(!alTruthy(tlsShRandomOk(sh)))) {
		return nil
	} else {
		ext := tlsExtAt(sh, 42)
		if ((ext == nil) || (!(alEqual(alMapGetOr(ext, 43, ""), bytesU16Be(772))))) {
			return nil
		} else {
			n := alLen(ext)
			hasPsk := alHas(ext, 41)
			pskOk := alAnd(
				pskOffered,
				func() any {
					return alAnd(hasPsk, func() any { return ((n == 3) && alEqual(alGet(ext, 41), bytesU16Be(0))) })
				},
			)
			fullOk := ((!alTruthy(hasPsk)) && (n == 2))
			share := alMapGetOr(ext, 51, "")
			sn := alLen(share)
			group := func() any { if (sn >= 4) { return u16BeAt(share, 0) }; return 0 }()
			want := func() any { if (group == 29) { return 32 }; return 1120 }()
			if ((alTruthy(pskOk) || alTruthy(fullOk)) &&
				(sn >= 4) &&
				alTruthy(i64Member(group, groups)) &&
				((group == 29) || (group == 4588)) &&
				(u16BeAt(share, 2) == want) &&
				(sn == alWrap((4 + want)))) {
				return []any{u16BeAt(sh, 39), group, alSub(share, 4, sn), pskOk}
			} else {
				panic("non-exhaustive")
			}
		}
	}
}

// Require the offered TLS version, one of the offered suites and groups, and valid random (no PSK).
func tlsParseServerHello(sh string, offered []int64, groups []int64) *[]any {
	r := tlsParseServerHelloPsk(sh, offered, groups, nil)
	if (r == nil) {
		return nil
	} else {
		return []any{alAt(r, 0), alAt(r, 1), alAt(r, 2)}
	}
}

// Pack four big-endian 32-bit words, for fixed test vectors.
func beWords(a int64, b int64, c int64, d int64) string {
	return alCat(bytesU32Be(a), bytesU32Be(b), bytesU32Be(c), bytesU32Be(d))
}

// Client-side negotiation guards: EncryptedExtensions may only select one offered ALPN protocol, the
// ServerHello suite must be one this client offered, and CertificateRequest/empty Certificate framing.
func tlsNegotiationSelfCheck() bool {
	h2 := tlsAlpnExt([]any{"h2"})
	h2Body := alSub(h2, 4, alLen(h2))
	two := tlsAlpnExt([]any{"h2", "http/1.1"})
	twoBody := alSub(two, 4, alLen(two))
	sh := tlsBuildServerHello(zeroBytes(32), 29, zeroBytes(32), "", 4865)
	cr := tlsBuildCertRequest()
	return (alEqual(tlsEeAlpn(map[any]any{}, nil), "") &&
		alEqual(tlsEeAlpn(map[any]any{}, []any{"h2"}), "") &&
		alEqual(tlsEeAlpn(map[any]any{16: h2Body}, []any{"http/1.1", "h2"}), "h2") &&
		(tlsEeAlpn(map[any]any{16: h2Body}, []any{"http/1.1"}) == nil) &&
		(tlsEeAlpn(map[any]any{16: h2Body}, nil) == nil) &&
		(tlsEeAlpn(map[any]any{16: twoBody}, []any{"h2", "http/1.1"}) == nil) &&
		(tlsEeAlpn(map[any]any{5: ""}, nil) == nil) &&
		(!(tlsParseServerHello(sh, []any{4867, 4865}, []any{29}) == nil)) &&
		(tlsParseServerHello(sh, []any{4867}, []any{29}) == nil) &&
		(tlsParseServerHello(sh, []any{4867, 4865}, []any{4588}) == nil) &&
		alEqual(tlsParseCertRequest(cr), alSub(cr, 11, alLen(cr))) &&
		(tlsParseCertRequest(alCat(alSub(cr, 0, 4), bytesByte(1), alSub(cr, 5, alLen(cr)))) == nil) &&
		(tlsParseCertRequest(alCat(bytesByte(13), bytesU24Be(3), bytesByte(0), bytesU16Be(0))) == nil) &&
		alTruthy(tlsEmptyCertMsg(tlsBuildCert(nil))) &&
		(!alTruthy(tlsEmptyCertMsg(tlsBuildCert([]any{"x"})))))
}

// Frame one Certificate message around a fixed leaf DER and the given CertificateEntry extension vector.
// local
func tlsCertMsgFixture(der string, ext string) string {
	entry := alCat(bytesU24Be(alLen(der)), der, bytesU16Be(alLen(ext)), ext)
	body := alCat(bytesByte(0), bytesU24Be(alLen(entry)), entry)
	return alCat(bytesByte(11), bytesU24Be(alLen(body)), body)
}

// A Certificate entry may not carry extensions this client never requested; an empty vector is accepted.
func tlsCertMsgSelfCheck() bool {
	der := alCat(bytesByte(48), bytesByte(1), bytesByte(0))
	return (alEqual(tlsExtractLeafCert(tlsCertMsgFixture(der, "")), der) &&
		(tlsExtractLeafCert(tlsCertMsgFixture(der, alCat(bytesU16Be(18), bytesU16Be(0)))) == nil) &&
		(tlsExtractCertChain(tlsCertMsgFixture(der, alCat(bytesU16Be(5), bytesU16Be(0)))) == nil))
}

// Prebuild the EncryptedExtensions message for every ALPN the server may select ("" included),
// so a handshake reuses the cached bytes instead of rebuilding the same extension per connection.
// local
func tlsEeCacheLoop(names []string, acc []struct{ Head string; Tail string }) []struct{ Head string; Tail string } {
	if (names == nil) {
		return reverse(acc)
	} else {
		return tlsEeCacheLoop(alTail(names), alCons(alCons(alHead(names), tlsBuildEe(alHead(names))), acc))
	}
}

// Cache the no-ALPN message as well as the server's configured ALPN choices.
func tlsEeCache(names []string) []struct{ Head string; Tail string } {
	return alCons(alCons("", tlsBuildEe("")), tlsEeCacheLoop(names, nil))
}

// Cached EncryptedExtensions for alpn, falling back to building it when the cache predates the
// selection (never happens for configs built through acr-tls-server-cfg-opts, kept defensive).
func tlsEeCacheGet(cache []struct{ Head string; Tail string }, alpn string) string {
	if (cache == nil) {
		return tlsBuildEe(alpn)
	} else if alEqual(alHead(alHead(cache)), alpn) {
		return alTail(alHead(cache))
	} else {
		return tlsEeCacheGet(alTail(cache), alpn)
	}
}

// Build EncryptedExtensions carrying only the selected ALPN protocol, if any.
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
func tlsBuildCert(ders []string) string {
	entries := tlsCertEntries(ders, nil)
	clist := alCat(bytesByte(0), bytesU24Be(alLen(entries)), entries)
	return alCat(bytesByte(11), bytesU24Be(alLen(clist)), clist)
}

// CertificateRequest with an empty context and the schemes this server verifies (tls-sigalgs-wire).
func tlsBuildCertRequest() string {
	algs := alCat(bytesU16Be(12), tlsSigalgsWire())
	exts := alCat(bytesU16Be(13), bytesU16Be(alLen(algs)), algs)
	body := alCat(bytesByte(0), bytesU16Be(alLen(exts)), exts)
	return alCat(bytesByte(13), bytesU24Be(alLen(body)), body)
}

// Build Finished message.
func tlsBuildFinished(baseKey string, th string) string {
	verify := tls13FinishedVerify(baseKey, th)
	return alCat(bytesByte(20), bytesU24Be(alLen(verify)), verify)
}

// Default client profile: all three suites (ChaCha20-Poly1305, then AES-128-GCM, then AES-256-GCM), no ALPN,
// no client certificate, and X25519MLKEM768 + X25519 key shares (tls-client-groups-default).
func tlsClientCfg(sni string, pin string, caPem string, requireCa bool) TLSClientCfg {
	return makeTlsclientcfg(
		sni,
		pin,
		caPem,
		requireCa,
		[]any{4867, 4865, 4866},
		nil,
		nil,
		"",
		alSym("none"),
		tlsClientGroupsDefault(),
		nil,
	)
}

// Default client key exchange: post-quantum X25519MLKEM768 first, then X25519, one share each, so PQ servers
// negotiate the hybrid and X25519-only servers select the X25519 share with no HelloRetryRequest.
func tlsClientGroupsDefault() []int64 {
	return []any{4588, 29}
}

// Parse a millisecond option: default when absent, -2 when it is not a plain decimal of at most 9 digits.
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

// Client suite option: "" offers all three (ChaCha20, AES-128-GCM, AES-256-GCM), "aes128gcm", "aes256gcm" or
// "chacha20" offer one; nil if unknown.
func tlsClientSuites(s string) *[]int64 {
	if alEqual(s, "") {
		return []any{4867, 4865, 4866}
	} else if alEqual(s, "aes128gcm") {
		return []any{4865}
	} else if alEqual(s, "aes256gcm") {
		return []any{4866}
	} else if alEqual(s, "chacha20") {
		return []any{4867}
	} else {
		return nil
	}
}

// Server suite option: 0 follows the client's order, else the only permitted suite; -1 if unknown.
func tlsServerSuite(s string) int64 {
	if alEqual(s, "") {
		return 0
	} else if alEqual(s, "aes128gcm") {
		return 4865
	} else if alEqual(s, "aes256gcm") {
		return 4866
	} else if alEqual(s, "chacha20") {
		return 4867
	} else {
		return -1
	}
}

// TLS 1.3 NamedGroup x25519 (RFC 8446 4.2.7).
func tlsGroupX25519() int64 {
	return 29
}

// TLS 1.3 NamedGroup X25519MLKEM768 (0x11EC, draft-ietf-tls-ecdhe-mlkem): ML-KEM-768 then X25519.
func tlsGroupHybrid() int64 {
	return 4588
}

// Parse one comma-separated group name list from off ("x25519", "x25519mlkem768", case-insensitive) into ids.
// local
func tlsGroupsCsv(s string, off int64, acc []int64) *[]int64 {
	comma := bytesFindByte(s, off, 44)
	stop := func() any { if (comma < 0) { return alLen(s) }; return comma }()
	name := bytesAsciiDowncase(alSub(s, off, stop))
	id := func() any {
		if alEqual(name, "x25519") {
			return 29
		} else if alEqual(name, "x25519mlkem768") {
			return 4588
		} else {
			return 0
		}
	}()
	if ((id == 0) || alTruthy(i64Member(id, acc))) {
		return nil
	} else if (comma < 0) {
		return reverse(alCons(id, acc))
	} else {
		return tlsGroupsCsv(s, alWrap((comma + 1)), alCons(id, acc))
	}
}

// Key exchange groups option in preference order: "" keeps default; nil for an unknown, empty or repeated name.
func tlsGroupsOpt(s string, default_ []int64) *[]int64 {
	if alEqual(s, "") {
		return default_
	} else {
		return tlsGroupsCsv(s, 0, nil)
	}
}

// X25519MLKEM768 client share ek (1184 B) || X25519 public key (32 B) from a 64-byte ML-KEM seed and the X25519
// scalar; nil when either input is malformed.
func tlsKemClientShare(seed string, xSk string) *string {
	_ = kem.x25519Mlkem768ClientShare(seed, xSk)
	if false {
		return share
	}
	if false {
		return nil
	}
	panic("non-exhaustive")
}

// Server side of X25519MLKEM768: (ct (1088 B) || X25519 public key . ss_mlkem768 || ss_x25519), or nil for a
// malformed or non-canonical client ek or an all-zero X25519 secret.
func tlsKemServerEncaps(share string, m string, xSk string) *struct{ Head string; Tail string } {
	_ = kem.x25519Mlkem768ServerEncaps(share, m, xSk)
	if false {
		return alCons(kem.kemencCt(enc), kem.kemencSs(enc))
	}
	if false {
		return nil
	}
	panic("non-exhaustive")
}

// Client side of X25519MLKEM768: the 64-byte combined secret from the 1120-byte server share, or nil for a
// wrongly sized share or an all-zero X25519 secret (a bad ciphertext yields FO implicit rejection instead).
func tlsKemClientDecaps(seed string, xSk string, share string) *string {
	_ = kem.x25519Mlkem768ClientDecaps(seed, xSk, share)
	if false {
		return ss
	}
	if false {
		return nil
	}
	panic("non-exhaustive")
}

// Saturate the 64-bit record count at the largest supported budget, avoiding fixnum overflow.
func tlsSeqCount(seq Word64) int64 {
	if (word64Hi(seq) >= 16) {
		return 68719476736
	} else {
		return alWrap((alWrap((word64Hi(seq) * 4294967296)) + word64Lo(seq)))
	}
}

// Conservative local RFC 8446 5.5 record budget, enforced in both sending and receiving directions: 2^23 records
// for AES-GCM keys (16-byte AES-128, 33-byte tagged AES-256), 2^36 for ChaCha20-Poly1305.
func tlsRecordLimit(keyLen int64, _rx bool) int64 {
	if ((keyLen == 16) || (keyLen == 33)) {
		return 8388608
	} else {
		return 68719476736
	}
}

// Group option parsing, record budgets and one X25519MLKEM768 handshake share round trip with fixed seeds.
func tlsKexSelfCheck() bool {
	seed := alCat("alien-kex-seed", zeroBytes(50))
	cx := alCat(bytesByte(7), zeroBytes(31))
	sx := alCat(bytesByte(9), zeroBytes(31))
	m := alCat(bytesByte(3), zeroBytes(31))
	share := tlsKemClientShare(seed, cx)
	enc := func() any { if (share == nil) { return nil }; return tlsKemServerEncaps(share, m, sx) }()
	ss := func() any { if (enc == nil) { return nil }; return tlsKemClientDecaps(seed, cx, alHead(enc)) }()
	return (alEqual(tlsGroupsOpt("", []any{29}), []any{29}) &&
		alEqual(tlsGroupsOpt("X25519MLKEM768,x25519", nil), []any{4588, 29}) &&
		(tlsGroupsOpt("x25519,x25519", nil) == nil) &&
		(tlsGroupsOpt("x25519,", nil) == nil) &&
		(tlsGroupsOpt("secp256r1", nil) == nil) &&
		(tlsRecordLimit(16, nil) == 8388608) &&
		(tlsRecordLimit(32, nil) == 68719476736) &&
		(tlsRecordLimit(16, true) == 8388608) &&
		(tlsRecordLimit(32, true) == 68719476736) &&
		(tlsRecordLimit(33, nil) == 8388608) &&
		(tlsRecordLimit(33, true) == 8388608) &&
		(tlsSeqCount(makeWord64(4294967295, 4294967295)) == 68719476736) &&
		(tlsSeqCount(makeWord64(1, 5)) == 4294967301) &&
		(!(share == nil)) &&
		(alLen(share) == 1216) &&
		(!(enc == nil)) &&
		(alLen(alHead(enc)) == 1120) &&
		(alLen(alTail(enc)) == 64) &&
		alEqual(ss, alTail(enc)) &&
		(tlsKemServerEncaps(alSub(share, 0, 1215), m, sx) == nil) &&
		(tlsKemClientDecaps(seed, cx, alSub(alHead(enc), 0, 1119)) == nil))
}

// Fail closed before connecting unless the server will be authenticated: a usable CA trust store with a valid
// identity (require-ca; the chain must then match it by RFC 6125 SAN DNS/IP rules), a 32-byte Ed25519 pin, or
// the explicit insecure opt-in of acr-tls-connect-insecure or 'insecure-skip-verify.
func tlsClientTrustOk(cfg TLSClientCfg) bool {
	if alTruthy(tlsclientcfgRequireCa(cfg)) {
		return (alTruthy(httpsWireAtomP(tlsclientcfgSni(cfg))) &&
			(!(alEqual(tlsclientcfgCaPem(cfg), ""))) &&
			(!(x509ParseRoots(pemParseCerts(tlsclientcfgCaPem(cfg)), nil) == nil)))
	} else {
		return ((alLen(tlsclientcfgPin(cfg)) == 32) || alTruthy(tlsclientcfgInsecure(cfg)))
	}
}

// System CA bundle text from the conventional Debian-style or Red Hat-style path, or "" when neither is readable.
// !caps: !fs-ro
func tlsSystemCaPem() string {
	if (!(sysStat("/etc/ssl/certs/ca-certificates.crt") == nil)) {
		return readFile("/etc/ssl/certs/ca-certificates.crt")
	} else if (!(sysStat("/etc/pki/tls/certs/ca-bundle.crt") == nil)) {
		return readFile("/etc/pki/tls/certs/ca-bundle.crt")
	} else {
		return ""
	}
}

// The client's key share for group ("" when it sent none).
func tlsHelloShare(hello TLSHello, group int64) string {
	if (group == tlsGroupHybrid()) {
		return alAt(hello, 5)
	} else {
		return alAt(hello, 0)
	}
}

// First enabled group (server preference order) the client both lists in supported_groups and sent a share for,
// as (group . share); a share for an unlisted group is never used (RFC 8446 4.2.8).
func tlsGroupWithShare(hello TLSHello, groups []int64) *struct{ Head int64; Tail string } {
	if (groups == nil) {
		return nil
	} else if ((!(alEqual(tlsHelloShare(hello, alHead(groups)), ""))) &&
		alTruthy(tlsIdOffered(alAt(hello, 6), 2, alHead(groups)))) {
		return alCons(alHead(groups), tlsHelloShare(hello, alHead(groups)))
	} else {
		return tlsGroupWithShare(hello, alTail(groups))
	}
}

// First enabled group listed in the client's supported_groups, as (group . "") asking for HelloRetryRequest.
func tlsGroupSupported(hello TLSHello, groups []int64) *struct{ Head int64; Tail string } {
	if (groups == nil) {
		return nil
	} else if alTruthy(tlsIdOffered(alAt(hello, 6), 2, alHead(groups))) {
		return alCons(alHead(groups), "")
	} else {
		return tlsGroupSupported(hello, alTail(groups))
	}
}

// Client mTLS identity from options as (cons (cons kind key) chain): 'client-cert-pem / 'client-key-pem
// (PEM text or paths), or raw 'client-cert-der / 'client-key / 'client-key-kind. Kind 'none means no
// identity is configured; nil means it is incomplete, unparsable or holds an out-of-range key.
// !caps: !fs-ro
func tlsClientIdentity(opts map[AlSym]string) *struct{ Head struct{ Head AlSym; Tail string }; Tail []string } {
	certPem := tlsLoadPemArgument(alMapGetOr(opts, alSym("client-cert-pem"), ""))
	keyPem := tlsLoadPemArgument(alMapGetOr(opts, alSym("client-key-pem"), ""))
	certDer := alMapGetOr(opts, alSym("client-cert-der"), "")
	rawKey := alMapGetOr(opts, alSym("client-key"), "")
	kindS := alMapGetOr(opts, alSym("client-key-kind"), "")
	rawKind := tlsKeyKindOpt(func() any { if alEqual(kindS, "") { return "ed25519" }; return kindS }())
	chain := func() any { if alEqual(certPem, "") { return func() any { if alEqual(certDer, "") { return nil }; return []any{certDer} }() }; return pemParseCerts(certPem) }()
	key := func() any {
		if (!(alEqual(keyPem, ""))) {
			return pemParseEcKey(keyPem)
		} else if alEqual(rawKey, "") {
			return nil
		} else if alEq(rawKind, alSym("none")) {
			return nil
		} else {
			return alCons(rawKind, rawKey)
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

// Bind the signature to the RFC 8446 server or client CertificateVerify context and handshake hash.
func tlsCvContext(thHash string, client bool) string {
	return alCat("                                                                ", func() any { if alTruthy(client) { return "TLS 1.3, client CertificateVerify" }; return "TLS 1.3, server CertificateVerify" }(), bytesByte(0), thHash)
}

// Validate EncryptedExtensions for this ClientHello: only the empty SNI acknowledgement, a well-formed
// supported_groups hint and, when ALPN was offered, exactly one offered protocol. Returns the selected
// protocol ("" when none) or nil to reject.
func tlsEeAlpn(ext map[int64]string, offered []string) *string {
	sni := alHas(ext, 0)
	groups := alHas(ext, 10)
	alpn := alHas(ext, 16)
	if ((alLen(ext) == alWrap((alWrap((func() any { if alTruthy(sni) { return 1 }; return 0 }() + func() any { if alTruthy(groups) { return 1 }; return 0 }())) + func() any { if alTruthy(alpn) { return 1 }; return 0 }()))) &&
		((!alTruthy(sni)) || alEqual(ext[0], "")) &&
		((!alTruthy(groups)) ||
			alTruthy(func() any {
				ids := ext[10]
				n := alLen(ids)
				return ((n >= 4) && ((n & 1) == 0) && (u16BeAt(ids, 0) == alWrap((n - 2))))
			}()))) {
		if (!alTruthy(alpn)) {
			return ""
		} else {
			names := tlsAlpnParse(ext[16])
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
func tlsParseCertRequest(msg string) *string {
	if ((alLen(msg) < 7) || (!(alAt(msg, 4) == 0))) {
		return nil
	} else {
		ext := tlsExtAt(msg, 5)
		if ((!(ext == nil)) && alHas(ext, 13) && alTruthy(tlsSigalgsOk(alGet(ext, 13)))) {
			return alNarrow[*string](alGet(ext, 13))
		} else {
			panic("non-exhaustive")
		}
	}
}

// Finished is exactly one HMAC of the suite hash (Hash.length = the traffic secret length, 32 or 48).
// Comparison always scans every verify byte.
func tlsFinishedOk(msg string, key string, th string) bool {
	n := alWrap((4 + alLen(key)))
	return ((alLen(msg) == n) && alTruthy(bytesCtEq(alSub(msg, 4, n), tls13FinishedVerify(key, th))))
}

// A boolean option is set unless absent, "0", "false" or "no".
func tlsOptFlag(opts map[AlSym]string, key AlSym) bool {
	s := alMapGetOr(opts, key, "")
	return (!(alEqual(s, "") || alEqual(s, "0") || alEqual(s, "false") || alEqual(s, "no")))
}

// True for the mTLS "no certificate" Certificate: empty context and empty certificate_list.
func tlsEmptyCertMsg(msg string) bool {
	return ((alLen(msg) == 8) && (alAt(msg, 4) == 0) && (u24BeAt(msg, 5) == 0))
}

// Most certificates (leaf plus intermediates) an unauthenticated mTLS client may present; this bounds
// path-building work done before any client signature is checked.
func tlsMaxClientChain() int64 {
	return 5
}

// Most certificates any peer chain (server or client) may carry before it is rejected unparsed, so a
// chain of colliding CA candidates cannot drive path building at all.
func tlsMaxPeerChain() int64 {
	return 16
}

// Validate one NewSessionTicket's vectors. This profile intentionally discards tickets.
func tlsTicketOk(msg string) bool {
	n := alLen(msg)
	return ((n >= 17) &&
		alTruthy(func() any {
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
		}()))
}

// Split one post-handshake record into complete messages, holding at most one partial message as
// fragments joined once, so reassembly stays linear. Only NewSessionTicket (clients) and 5-byte
// KeyUpdate types are accepted, checked as soon as the 4-byte header is known.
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

// Accept until acr-https-stop closes the listener. A zero-byte read reports whether the listener handle is
// still open, so transient accept failures (EMFILE, a full handle table) back off and retry instead of
// silently ending the server; accept itself waits indefinitely, so idle periods are harmless.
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
func httpAccBytes(a HttpAcc) string {
	return bytesConcat(reverse(httpaccChunks(a)))
}

// Append one decrypted chunk in linear time, parsing Content-Length once when the header block ends.
// An empty chunk (a zero-length RFC 8446 Application Data record) leaves the reader unchanged. nil
// rejects an oversized header block or message, or a malformed/duplicate Content-Length or any
// Transfer-Encoding.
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

// Request record passed to legacy HTTPS handlers (headers are not exposed by this profile).
type TlsHttpReq = map[any]any /* record {:body string; :method string; :path string; :query string} */

// Response record accepted by build-http-resp; invalid status or header values still fail closed to 500.
type TlsHttpResp = map[any]any /* record {:body?: string; :content-type?: string; :status?: any} open */

// Narrow a legacy handler response map into TlsHttpResp, failing closed via :status -1 on wrong field types.
// local
func toTlsResp[R any](m map[AlSym]R) TlsHttpResp {
	stOk := alOr(
		(!(alHas(m, alSym(":status")))),
		func() any {
			return func() any {
				s := m[alSym(":status")]
				return ((numberp(s) && (!f64p(s))) || stringp(s))
			}()
		},
	)
	bOk := ((!(alHas(m, alSym(":body")))) || stringp(m[alSym(":body")]))
	ctOk := ((!(alHas(m, alSym(":content-type")))) || stringp(m[alSym(":content-type")]))
	if (!(alTruthy(stOk) && alTruthy(bOk) && alTruthy(ctOk))) {
		return map[any]any{alSym(":status"): -1}
	} else {
		r0 := func() any {
			if alHas(m, alSym(":status")) {
				s := m[alSym(":status")]
				if stringp(s) {
					return map[any]any{alSym(":status"): s}
				} else if (numberp(s) && (!f64p(s)) && (s >= 100) && (s <= 999)) {
					return map[any]any{alSym(":status"): alInt(s)}
				} else {
					return map[any]any{alSym(":status"): -1}
				}
			} else {
				return map[any]any{alSym(":status"): 200}
			}
		}()
		r1 := func() any {
			if alHas(m, alSym(":body")) {
				b := m[alSym(":body")]
				if stringp(b) {
					return alPut(r0, alSym(":body"), b)
				} else {
					return r0
				}
			} else {
				return r0
			}
		}()
		r2 := func() any {
			if alHas(m, alSym(":content-type")) {
				c := m[alSym(":content-type")]
				if stringp(c) {
					return alPut(r1, alSym(":content-type"), c)
				} else {
					return r1
				}
			} else {
				return r1
			}
		}()
		return r2
	}
}

// Dispatch a simple HTTP/1.1 request as a structural record; headers are not exposed by this profile.
// !caps: !e
func callHttpHandler[R any](handler func(TlsHttpReq) map[AlSym]R, data string) TlsHttpResp {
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
	return toTlsResp(
		handler(map[any]any{
			alSym(":method"): method,
			alSym(":path"): path,
			alSym(":query"): query,
			alSym(":body"): body,
		}),
	)
}

// Accept a header field value only if it is field-vchar, SP or HTAB throughout (RFC 9110 5.5): no CR or LF.
// local
func httpValueOk(s string, i int64) bool {
	return ((i >= alLen(s)) ||
		alTruthy(func() any {
			c := alAt(s, i)
			return alAnd(
				((c == 9) || ((c >= 32) && (!(c == 127)))),
				func() any {
					return httpValueOk(s, alWrap((i + 1)))
				},
			)
		}()))
}

// True when s[i..) is all ASCII digits.
// local
func httpDigitsOk(s string, i int64) bool {
	return ((i >= alLen(s)) ||
		((alAt(s, i) >= 48) && (alAt(s, i) <= 57) && alTruthy(httpDigitsOk(s, alWrap((i + 1))))))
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

// Build the HTTP/1.1 response. A status outside 100..999 (integer or three-digit string) or a Content-Type
// that is not one header field value becomes a 500, so handler output that echoes request data can never
// split the response or inject headers.
func buildHttpResp(resp TlsHttpResp) string {
	status := func() any { if alHas(resp, alSym(":status")) { return alGet(resp, alSym(":status")) }; return 200 }()
	body := func() any { if alHas(resp, alSym(":body")) { return alNarrow[*string](alGet(resp, alSym(":body"))) }; return "" }()
	ct := func() any { if alHas(resp, alSym(":content-type")) { return alNarrow[*string](alGet(resp, alSym(":content-type"))) }; return "text/plain" }()
	code := func() any {
		if (numberp(status) && (status >= 100) && (status <= 999)) {
			return status
		} else if (stringp(status) &&
			(alLen(status) == 3) &&
			alTruthy(httpDigitsOk(status, 0)) &&
			(!(alAt(status, 0) == 48))) {
			return decimalAt(status, 0, 0)
		} else {
			return -1
		}
	}()
	if ((code > 0) && (alLen(ct) > 0) && alTruthy(httpValueOk(ct, 0))) {
		return httpRespWire(code, ct, body)
	} else {
		return httpRespWire(500, "text/plain", "Internal Server Error")
	}
}

// Find the offset after the HTTP header terminator, or -1 when incomplete.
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
	return ((i == end) ||
		alTruthy(func() any {
			c := alAt(s, i)
			return alAnd(((c == 32) || (c == 9)), func() any { return httpOwsOnly(s, alWrap((i + 1)), end) })
		}()))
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
func httpsWireAtomP(s string) bool {
	return ((alLen(s) > 0) && alTruthy(httpsWireAtomLoop(s, 0, alLen(s))))
}

// A header terminator split across byte-sized chunks is found once, Content-Length completes the request,
// empty chunks change nothing, oversized or smuggling-shaped headers fail, and CR/LF never reaches a
// request or response line.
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
	return ((!(a2 == nil)) &&
		(httpaccBodyStart(a2) < 0) &&
		(!(a3 == nil)) &&
		(httpaccBodyStart(a3) == 37) &&
		(httpaccWant(a3) == 40) &&
		(httpaccTotal(a3) == 39) &&
		(!(a4 == nil)) &&
		alEqual(alSub(httpAccBytes(a4), 0, 40), "GET / HTTP/1.1\r\nContent-Length: 3\r\n\r\nabc") &&
		(!(a5 == nil)) &&
		(httpaccTotal(a5) == 40) &&
		(alLen(httpaccChunks(a5)) == alLen(httpaccChunks(a4))) &&
		(httpAccPush(httpAccNew(), zeroBytes(65537), 4194304) == nil) &&
		(httpAccPush(
			httpAccNew(),
			"POST / HTTP/1.1\r\nContent-Length: 2305843009213693957\r\n\r\n",
			4194304,
		) == nil) &&
		(httpAccPush(httpAccNew(), "POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n", 4194304) == nil) &&
		(stringFind(badCt, "HTTP/1.1 500 ", 0) == 0) &&
		(stringFind(badCt, "Set-Cookie", 0) < 0) &&
		(stringFind(ok, "HTTP/1.1 404 Not Found\r\n", 0) == 0) &&
		(stringFind(
			buildHttpResp(map[any]any{alSym(":status"): "2x0", alSym(":body"): ""}),
			"HTTP/1.1 500 ",
			0,
		) == 0) &&
		alTruthy(httpsWireAtomP("/ok?x=1")) &&
		(!(alTruthy(httpsWireAtomP("/a\r\nX: y")))) &&
		(!(alTruthy(httpsWireAtomP("GE T")))))
}

// Format an HTTP Host header value from sni, wrapping bare IPv6 literals in brackets per RFC 9110.
func httpsHostHeader(sni string) string {
	if ((bytesFindByte(sni, 0, 58) >= 0) &&
		(!((alLen(sni) >= 2) && (alAt(sni, 0) == 91) && (alAt(sni, alWrap((alLen(sni) - 1))) == 93)))) {
		return alCat("[", sni, "]")
	} else {
		return sni
	}
}

