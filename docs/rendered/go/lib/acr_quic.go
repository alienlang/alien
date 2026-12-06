// [Alien pure view (go) | 293 fns, 25 structs | 46 effectful]
// effects: spawn=5
package acr_quic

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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alList(xs ...any) []any { return xs }
func alGet(m map[any]any, k any) any { return m[k] }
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
func alRecvTimeout(ms int64) any { _ = ms; return nil }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }

// module acr_quic

// export: quicconfig, quicidentity, quicconn, quiclistener, quicstats, qkeys, qhdr, qpacket, qframe, fpadding, fping, fack, fresetstream, fstopsending, fcrypto, fnewtoken, fstream, fmaxdata, fmaxstreamdata, fmaxstreams, fblocked, fpathchallenge, fpathresponse, fconnclose, fhandshakedone, qmsg, qreply, qrbool, qrint, qrdata, qrconn, qrinfo, make-quicconfig, quicconfig-alpn, quicconfig-drop-every, quicconfig-pub, quicidentity-seed, quicidentity-pub, make-qkeys, qkeys-key, qkeys-iv, qkeys-hp, qhdr-long, qhdr-ptype, qhdr-dcid, qhdr-scid, qhdr-token, qhdr-pnoff, qhdr-end, qpacket-pn, qpacket-payload, make-quicconn, quicconn-pid, quicconn-client, quiclistener-port, quicstats-state, quicstats-cwnd, quicstats-ssthresh, quicstats-bif, quicstats-sent, quicstats-recv, quicstats-lost, quicstats-retx, quicstats-dropped, quicstats-srtt-us, quicstats-peer-code, quicstats-local-code, quicstats-streams, quic-hex, quic-unhex, quic-vlq-len, quic-vlq-encode, quic-vlq-decode, quic-vlq-decode-min, quic-pn-encode-len, quic-pn-decode, quic-encode-frame, quic-encode-frames, quic-decode-frames, quic-initial-secrets, quic-derive-keys, quic-protect-long, quic-protect-short, quic-parse-header, quic-unprotect, quic-new-identity, quic-server-config, quic-client-config, quic-config-with-drop, quic-config-with-windows, quic-listen, quic-listener-port, quic-listener-conns, quic-accept, quic-accept-async, quic-listener-close, quic-pn-window-add, quic-pn-window-dup, quic-debug-frames, quic-debug-dgrams, quic-debug-acks, quic-connect, quic-open-stream, quic-stream-send, quic-stream-recv, quic-stream-reset, quic-accept-stream, quic-accept-stream-async, quic-close, quic-stats

// import acr_net

// import acr_tls as tls

// import acr_supervisor as sup

// Encode the low 8 bits of v as one byte.
// local
func b1(v int64) string {
	return bytesByte((v & 255))
}

// Encode the low 16 bits of v big-endian.
// local
func be16(v int64) string {
	return alCat(b1(alShr(v, 8)), b1(v))
}

// Encode the low 24 bits of v big-endian (handshake message lengths).
// local
func be24(v int64) string {
	return alCat(b1(alShr(v, 16)), b1(alShr(v, 8)), b1(v))
}

// Encode the low 32 bits of v big-endian.
// local
func be32(v int64) string {
	return alCat(be16(alShr(v, 16)), be16(v))
}

// Encode a non-negative fixnum as 8 big-endian bytes (AEAD nonce packet number).
// local
func be64(v int64) string {
	return alCat(be32(alShr(v, 32)), be32(v))
}

// Read a big-endian 24-bit integer at offset i.
// local
func rd24(s string, i int64) int64 {
	return (alWrap(alShl(alAt(s, i), 16)) | (alWrap(alShl(alAt(s, alWrap((i + 1))), 8)) | alAt(s, alWrap((i + 2)))))
}

// Read a big-endian 32-bit integer at offset i.
// local
func rd32(s string, i int64) int64 {
	return (alWrap(alShl(rd24(s, i), 8)) | alAt(s, alWrap((i + 3))))
}

// Fold a bounded big-endian byte span into an integer for packet numbers and varints.
// local
func beInt(s string, i int64, end int64, acc int64) int64 {
	if (i >= end) {
		return acc
	} else {
		return beInt(s, alWrap((i + 1)), end, (alWrap(alShl(acc, 8)) | alAt(s, i)))
	}
}

// Accumulate n copies of byte b into chunk list acc.
// local
func repLoop(n int64, b string, acc []string) string {
	if (n <= 0) {
		return bytesConcat(acc)
	} else {
		return repLoop(alWrap((n - 1)), b, alCons(b, acc))
	}
}

// Build n zero bytes for padding, nonces and HKDF inputs.
// local
func zeros(n int64) string {
	if (n <= 0) {
		return ""
	} else {
		return zerosPos(n)
	}
}

// n > 0 zero bytes built from 8-byte chunks.
// local
func zerosPos(n int64) string {
	return repLoop(alShr(n, 3), bytesU64(0), []any{alSub(bytesU64(0), 0, (n & 7))})
}

// XOR two byte strings over the length of a, building the result back to front.
// local
func xorLoop(a string, b string, i int64, acc []string) string {
	if (i < 0) {
		return bytesConcat(acc)
	} else {
		return xorLoop(a, b, alWrap((i - 1)), alCons(b1((alAt(a, i) ^ alAt(b, i))), acc))
	}
}

// XOR equal-length byte strings (nonce construction and header protection masks).
// local
func xorBytes(a string, b string) string {
	return xorLoop(a, b, alWrap((alLen(a) - 1)), nil)
}

// Accumulate byte differences so the comparison time depends only on the length.
// local
func ctEqLoop(a string, b string, i int64, d int64) bool {
	if (i >= alLen(a)) {
		return (d == 0)
	} else {
		return ctEqLoop(a, b, alWrap((i + 1)), (d | (alAt(a, i) ^ alAt(b, i))))
	}
}

// Constant-time equality for Finished verification.
// local
func ctEq(a string, b string) bool {
	return ((alLen(a) == alLen(b)) && alTruthy(ctEqLoop(a, b, 0, 0)))
}

// Smaller of two fixnums.
// local
func imin(a int64, b int64) int64 {
	if (a < b) {
		return a
	} else {
		return b
	}
}

// Larger of two fixnums.
// local
func imax(a int64, b int64) int64 {
	if (a > b) {
		return a
	} else {
		return b
	}
}

// Lowercase hex digit for a nibble.
// local
func hexNib(v int64) string {
	return bytesByte(func() any { if (v < 10) { return alWrap((48 + v)) }; return alWrap((87 + v)) }())
}

// Hex-encode s from the end so the chunk list comes out in order.
// local
func hexLoop(s string, i int64, acc []string) string {
	if (i < 0) {
		return bytesConcat(acc)
	} else {
		return hexLoop(
			s,
			alWrap((i - 1)),
			alCons(hexNib(alShr(alAt(s, i), 4)), alCons(hexNib((alAt(s, i) & 15)), acc)),
		)
	}
}

// Lowercase hex encoding of a byte string, used by tests and diagnostics.
func quicHex(s string) string {
	return hexLoop(s, alWrap((alLen(s) - 1)), nil)
}

// Decode one hex digit to 0..15, or -1 when invalid.
// local
func unhexVal(c int64) int64 {
	if ((c >= 48) && (c <= 57)) {
		return alWrap((c - 48))
	} else if ((c >= 97) && (c <= 102)) {
		return alWrap((c - 87))
	} else if ((c >= 65) && (c <= 70)) {
		return alWrap((c - 55))
	} else {
		return -1
	}
}

// Decode hex pairs from offset i, failing on any invalid digit.
// local
func unhexLoop(s string, i int64, acc []string) *string {
	if (i >= alLen(s)) {
		return bytesConcat(reverse(acc))
	} else {
		h := unhexVal(alAt(s, i))
		l := unhexVal(alAt(s, alWrap((i + 1))))
		if ((h < 0) || (l < 0)) {
			return nil
		} else {
			return unhexLoop(s, alWrap((i + 2)), alCons(b1((alWrap(alShl(h, 4)) | l)), acc))
		}
	}
}

// Decode a hex string to bytes, or nil for odd length or invalid digits.
func quicUnhex(s string) *string {
	if ((alLen(s) & 1) == 1) {
		return nil
	} else {
		return unhexLoop(s, 0, nil)
	}
}

// Decode a trusted constant hex string, failing loudly on a typo.
// local
func hexc(s string) string {
	r := quicUnhex(s)
	if (r == nil) {
		panic("acr_quic: bad hex constant")
	} else {
		return r
	}
}

// Largest varint this implementation represents (fixnum ceiling 2^60-1, below the RFC's 2^62-1).
// local
func vlqCeiling() int64 {
	return 1152921504606846975
}

// Minimal encoded size of v in bytes (1, 2, 4 or 8).
func quicVlqLen(v int64) int64 {
	if (v < 64) {
		return 1
	} else if (v < 16384) {
		return 2
	} else if (v < 1073741824) {
		return 4
	} else {
		return 8
	}
}

// Minimal varint encoding of v, or nil when v is negative or above the fixnum ceiling.
func quicVlqEncode(v int64) *string {
	if ((v < 0) || (v > vlqCeiling())) {
		return nil
	} else if (v < 64) {
		return b1(v)
	} else if (v < 16384) {
		return be16((v | 16384))
	} else if (v < 1073741824) {
		return be32((v | 2147483648))
	} else {
		return alCat(be32((alShr(v, 32) | 3221225472)), be32(v))
	}
}

// Encode a varint the implementation produced itself; an out-of-range value is a bug.
// local
func vlq(v int64) string {
	e := quicVlqEncode(v)
	if (e == nil) {
		panic("acr_quic: varint out of range")
	} else {
		return e
	}
}

// Encoded size announced by the two high bits of the first byte.
// local
func vlqSizeAt(s string, off int64) int64 {
	return alWrap(alShl(1, alShr(alAt(s, off), 6)))
}

// True when a complete varint fits before end and its value stays within the fixnum ceiling.
// local
func vlqOk(s string, off int64, end int64) bool {
	return ((off >= 0) &&
		(off < end) &&
		(alWrap((off + vlqSizeAt(s, off))) <= end) &&
		((alAt(s, off) < 192) || ((alAt(s, off) & 63) < 16)))
}

// Value of the varint at off (caller has checked vlq-ok).
// local
func vlqAt(s string, off int64) int64 {
	return beInt(s, alWrap((off + 1)), alWrap((off + vlqSizeAt(s, off))), (alAt(s, off) & 63))
}

// Decode a varint at off as (value . next-offset), or nil when truncated or overflowing.
func quicVlqDecode(s string, off int64) *struct{ Head int64; Tail int64 } {
	if alTruthy(vlqOk(s, off, alLen(s))) {
		return alCons(vlqAt(s, off), alWrap((off + vlqSizeAt(s, off))))
	} else {
		panic("non-exhaustive")
	}
}

// Like quic-vlq-decode but also rejects non-minimal encodings (required for frame types).
func quicVlqDecodeMin(s string, off int64) *struct{ Head int64; Tail int64 } {
	if (alTruthy(vlqOk(s, off, alLen(s))) && (vlqSizeAt(s, off) == quicVlqLen(vlqAt(s, off)))) {
		return alCons(vlqAt(s, off), alWrap((off + vlqSizeAt(s, off))))
	} else {
		panic("non-exhaustive")
	}
}

// Read n consecutive varints before end as (values . next-offset), or nil when malformed.
// local
func vlqs(s string, off int64, end int64, n int64, acc []int64) *struct{ Head []int64; Tail int64 } {
	if (n <= 0) {
		return alCons(reverse(acc), off)
	} else if alTruthy(vlqOk(s, off, end)) {
		return vlqs(s, alWrap((off + vlqSizeAt(s, off))), end, alWrap((n - 1)), alCons(vlqAt(s, off), acc))
	} else {
		return nil
	}
}

// Bytes needed to encode pn so the peer can recover it given our largest acknowledged packet.
func quicPnEncodeLen(pn int64, largestAcked int64) int64 {
	num := func() any { if (largestAcked < 0) { return alWrap((pn + 1)) }; return alWrap((pn - largestAcked)) }()
	if (num < 128) {
		return 1
	} else if (num < 32768) {
		return 2
	} else if (num < 8388608) {
		return 3
	} else {
		return 4
	}
}

// Recover a full packet number from its truncated nbits encoding (RFC 9000 Appendix A.3).
func quicPnDecode(largest int64, truncated int64, nbits int64) int64 {
	expected := func() any {
		if (largest < 0) {
			return 0
		} else if (largest >= vlqCeiling()) {
			return vlqCeiling()
		} else {
			return alWrap((largest + 1))
		}
	}()
	win := alWrap(alShl(1, imax(1, imin(32, nbits))))
	hwin := alShr(win, 1)
	mask := alWrap((win - 1))
	cand := (alWrap((expected - (expected & mask))) | truncated)
	if ((cand <= alWrap((expected - hwin))) && (cand < alWrap((vlqCeiling() - win)))) {
		return alWrap((cand + win))
	} else if ((alWrap((cand - hwin)) > expected) && (cand >= win)) {
		return alWrap((cand - win))
	} else {
		return cand
	}
}

// Low n bytes of pn, big-endian.
// local
func pnBytes(pn int64, n int64) string {
	return alSub(be32(pn), alWrap((4 - n)), 4)
}

// QUIC frames; FAck ranges are descending (largest . smallest) pairs, FBlocked kind is the
// wire type 0x14..0x17 (DATA_BLOCKED, STREAM_DATA_BLOCKED, STREAMS_BLOCKED bidi/uni).
type QFrame interface {
	isQFrame()
}

type FPadding struct {
	N int64
}

func (FPadding) isQFrame() {}

type FPing struct{}

func (FPing) isQFrame() {}

type FAck struct {
	Delay int64
	Ranges []struct{ Head int64; Tail int64 }
}

func (FAck) isQFrame() {}

type FResetStream struct {
	Sid int64
	Code int64
	Final int64
}

func (FResetStream) isQFrame() {}

type FStopSending struct {
	Sid int64
	Code int64
}

func (FStopSending) isQFrame() {}

type FCrypto struct {
	Off int64
	Data string
}

func (FCrypto) isQFrame() {}

type FNewToken struct {
	Token string
}

func (FNewToken) isQFrame() {}

type FStream struct {
	Sid int64
	Off int64
	Data string
	Fin bool
}

func (FStream) isQFrame() {}

type FMaxData struct {
	Limit int64
}

func (FMaxData) isQFrame() {}

type FMaxStreamData struct {
	Sid int64
	Limit int64
}

func (FMaxStreamData) isQFrame() {}

type FMaxStreams struct {
	Bidi bool
	Limit int64
}

func (FMaxStreams) isQFrame() {}

type FBlocked struct {
	Kind int64
	Sid int64
	Limit int64
}

func (FBlocked) isQFrame() {}

type FPathChallenge struct {
	Data string
}

func (FPathChallenge) isQFrame() {}

type FPathResponse struct {
	Data string
}

func (FPathResponse) isQFrame() {}

type FConnClose struct {
	App bool
	Code int64
	Ftype int64
	Reason string
}

func (FConnClose) isQFrame() {}

type FHandshakeDone struct{}

func (FHandshakeDone) isQFrame() {}

// Encode the additional ACK ranges as gap/length varint pairs after the first range.
// local
func encAckRanges(prevLo int64, rs []struct{ Head int64; Tail int64 }, acc []string) string {
	if (rs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		hi := alHead(alHead(rs))
		lo := alTail(alHead(rs))
		return encAckRanges(
			lo,
			alTail(rs),
			alCons(alCat(vlq(alWrap((alWrap((prevLo - hi)) - 2))), vlq(alWrap((hi - lo)))), acc),
		)
	}
}

// Encode an ACK frame (type 0x02) from descending ranges.
// local
func encAck(delay int64, rs []struct{ Head int64; Tail int64 }) string {
	hi := alHead(alHead(rs))
	lo := alTail(alHead(rs))
	return alCat(b1(2), vlq(hi), vlq(delay), vlq(alWrap((alLen(rs) - 1))), vlq(alWrap((hi - lo))), encAckRanges(lo, alTail(rs), nil))
}

// Wire encoding of one frame; STREAM frames always carry an explicit length.
func quicEncodeFrame(f QFrame) string {
	__xar_m := f
	if __xar_v, ok := __xar_m.(FPadding); ok {
		n := __xar_v.N
		_ = n
		return zeros(n)
	}
	if _, ok := __xar_m.(FPing); ok {
		return b1(1)
	}
	if __xar_v, ok := __xar_m.(FAck); ok {
		delay := __xar_v.Delay
		_ = delay
		rs := __xar_v.Ranges
		_ = rs
		return encAck(delay, rs)
	}
	if __xar_v, ok := __xar_m.(FResetStream); ok {
		sid := __xar_v.Sid
		_ = sid
		code := __xar_v.Code
		_ = code
		fin := __xar_v.Final
		_ = fin
		return alCat(b1(4), vlq(sid), vlq(code), vlq(fin))
	}
	if __xar_v, ok := __xar_m.(FStopSending); ok {
		sid := __xar_v.Sid
		_ = sid
		code := __xar_v.Code
		_ = code
		return alCat(b1(5), vlq(sid), vlq(code))
	}
	if __xar_v, ok := __xar_m.(FCrypto); ok {
		off := __xar_v.Off
		_ = off
		d := __xar_v.Data
		_ = d
		return alCat(b1(6), vlq(off), vlq(alLen(d)), d)
	}
	if __xar_v, ok := __xar_m.(FNewToken); ok {
		tk := __xar_v.Token
		_ = tk
		return alCat(b1(7), vlq(alLen(tk)), tk)
	}
	if __xar_v, ok := __xar_m.(FStream); ok {
		sid := __xar_v.Sid
		_ = sid
		off := __xar_v.Off
		_ = off
		d := __xar_v.Data
		_ = d
		fin := __xar_v.Fin
		_ = fin
		return alCat(b1((10 | (func() any { if (off > 0) { return 4 }; return 0 }() | func() any { if alTruthy(fin) { return 1 }; return 0 }()))), vlq(sid), func() any { if (off > 0) { return vlq(off) }; return "" }(), vlq(alLen(d)), d)
	}
	if __xar_v, ok := __xar_m.(FMaxData); ok {
		n := __xar_v.Limit
		_ = n
		return alCat(b1(16), vlq(n))
	}
	if __xar_v, ok := __xar_m.(FMaxStreamData); ok {
		sid := __xar_v.Sid
		_ = sid
		n := __xar_v.Limit
		_ = n
		return alCat(b1(17), vlq(sid), vlq(n))
	}
	if __xar_v, ok := __xar_m.(FMaxStreams); ok {
		bidi := __xar_v.Bidi
		_ = bidi
		n := __xar_v.Limit
		_ = n
		return alCat(b1(func() any { if alTruthy(bidi) { return 18 }; return 19 }()), vlq(n))
	}
	if __xar_v, ok := __xar_m.(FBlocked); ok {
		kind := __xar_v.Kind
		_ = kind
		sid := __xar_v.Sid
		_ = sid
		n := __xar_v.Limit
		_ = n
		if (kind == 21) {
			return alCat(b1(21), vlq(sid), vlq(n))
		} else {
			return alCat(b1(kind), vlq(n))
		}
	}
	if __xar_v, ok := __xar_m.(FPathChallenge); ok {
		d := __xar_v.Data
		_ = d
		return alCat(b1(26), d)
	}
	if __xar_v, ok := __xar_m.(FPathResponse); ok {
		d := __xar_v.Data
		_ = d
		return alCat(b1(27), d)
	}
	if __xar_v, ok := __xar_m.(FConnClose); ok {
		app := __xar_v.App
		_ = app
		code := __xar_v.Code
		_ = code
		ft := __xar_v.Ftype
		_ = ft
		reason := __xar_v.Reason
		_ = reason
		if alTruthy(app) {
			return alCat(b1(29), vlq(code), vlq(alLen(reason)), reason)
		} else {
			return alCat(b1(28), vlq(code), vlq(ft), vlq(alLen(reason)), reason)
		}
	}
	if _, ok := __xar_m.(FHandshakeDone); ok {
		return b1(30)
	}
	panic("non-exhaustive")
}

// Encode frames into chunks, preserving order.
// local
func encFramesLoop(fs []QFrame, acc []string) string {
	if (fs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return encFramesLoop(alTail(fs), alCons(quicEncodeFrame(alHead(fs)), acc))
	}
}

// Concatenated wire encoding of a frame list (a packet payload).
func quicEncodeFrames(fs []QFrame) string {
	return encFramesLoop(fs, nil)
}

// Largest stream count we open or grant (index n has ID 4n+3, so more would pass the fixnum ceiling 2^60-1);
// received counts up to the RFC 9000 maximum 2^60 are legal and are clamped to it.
// local
func maxStreamCount() int64 {
	return 288230376151711744
}

// Count a run of zero bytes (consecutive PADDING frames).
// local
func zeroRun(s string, i int64, end int64) int64 {
	if ((i < end) && (alAt(s, i) == 0)) {
		return zeroRun(s, alWrap((i + 1)), end)
	} else {
		return i
	}
}

// Stream count at off as (count . next-offset), nil when truncated or above the RFC 9000 maximum 2^60 (Sections
// 4.6, 18.2, 19.11, 19.14); 2^60's only encoding (d0 00 .. 00) exceeds the fixnum ceiling and reads as 2^60-1.
// local
func streamCountAt(s string, off int64, end int64) *struct{ Head int64; Tail int64 } {
	if alTruthy(vlqOk(s, off, end)) {
		return alCons(vlqAt(s, off), alWrap((off + vlqSizeAt(s, off))))
	} else if ((off >= 0) &&
		(alWrap((off + 8)) <= end) &&
		(alAt(s, off) == 208) &&
		(zeroRun(s, alWrap((off + 1)), alWrap((off + 8))) == alWrap((off + 8)))) {
		return alCons(vlqCeiling(), alWrap((off + 8)))
	} else {
		return nil
	}
}

// Decode additional ACK ranges, rejecting any that would go below packet number zero.
// local
func decAckRanges(s string, p int64, end int64, n int64, prevLo int64, acc []struct{ Head int64; Tail int64 }) *struct{ Head []struct{ Head int64; Tail int64 }; Tail int64 } {
	if (n <= 0) {
		return alCons(reverse(acc), p)
	} else {
		r := vlqs(s, p, end, 2, nil)
		if (r == nil) {
			return nil
		} else {
			gap := nth(0, alHead(r))
			rl := nth(1, alHead(r))
			if ((gap < 0) || (prevLo < 2) || (gap > alWrap((prevLo - 2)))) {
				return nil
			} else {
				hi := alWrap((alWrap((prevLo - gap)) - 2))
				if ((rl < 0) || (rl > hi)) {
					return nil
				} else {
					return decAckRanges(
						s,
						alTail(r),
						end,
						alWrap((n - 1)),
						alWrap((hi - rl)),
						alCons(alCons(hi, alWrap((hi - rl))), acc),
					)
				}
			}
		}
	}
}

// Decode an ACK frame body (ECN counts are parsed and discarded for type 0x03).
// local
func decAck(s string, p int64, end int64, ecn bool) *struct{ Head QFrame; Tail int64 } {
	r := vlqs(s, p, end, 4, nil)
	if (r == nil) {
		return nil
	} else {
		vs := alHead(r)
		largest := nth(0, vs)
		delay := nth(1, vs)
		cnt := nth(2, vs)
		first := nth(3, vs)
		if ((first > largest) || (cnt > 256)) {
			return nil
		} else {
			rr := decAckRanges(s, alTail(r), end, cnt, alWrap((largest - first)), nil)
			if (rr == nil) {
				return nil
			} else {
				after := func() any { if alTruthy(ecn) { return vlqs(s, alTail(rr), end, 3, nil) }; return alCons(nil, alTail(rr)) }()
				if (after == nil) {
					return nil
				} else {
					return alCons(FAck{Delay: delay, Ranges: alCons(alCons(largest, alWrap((largest - first))), alHead(rr))}, alTail(after))
				}
			}
		}
	}
}

// Decode a varint length followed by that many bytes as (bytes . next), or nil.
// local
func decLenbytes(s string, p int64, end int64) *struct{ Head string; Tail int64 } {
	if (!(alTruthy(vlqOk(s, p, end)))) {
		return nil
	} else {
		n := vlqAt(s, p)
		q := alWrap((p + vlqSizeAt(s, p)))
		if ((n < 0) || (n > alWrap((end - q)))) {
			return nil
		} else {
			return alCons(alSub(s, q, alWrap((q + n))), alWrap((q + n)))
		}
	}
}

// Decode a STREAM frame body using the OFF/LEN/FIN bits of its type byte.
// local
func decStream(s string, p int64, end int64, ft int64) *struct{ Head QFrame; Tail int64 } {
	if (!(alTruthy(vlqOk(s, p, end)))) {
		return nil
	} else {
		sid := vlqAt(s, p)
		p1 := alWrap((p + vlqSizeAt(s, p)))
		hasOff := ((ft & 4) == 4)
		hasLen := ((ft & 2) == 2)
		if (alTruthy(hasOff) && (!(alTruthy(vlqOk(s, p1, end))))) {
			return nil
		} else {
			off := func() any { if alTruthy(hasOff) { return vlqAt(s, p1) }; return 0 }()
			p2 := func() any { if alTruthy(hasOff) { return alWrap((p1 + vlqSizeAt(s, p1))) }; return p1 }()
			if (alTruthy(hasLen) && (!(alTruthy(vlqOk(s, p2, end))))) {
				return nil
			} else {
				n := func() any { if alTruthy(hasLen) { return vlqAt(s, p2) }; return alWrap((end - p2)) }()
				p3 := func() any { if alTruthy(hasLen) { return alWrap((p2 + vlqSizeAt(s, p2))) }; return p2 }()
				if ((n < 0) || (n > alWrap((end - p3))) || (off > alWrap((vlqCeiling() - n)))) {
					return nil
				} else {
					return alCons(FStream{Sid: sid, Off: off, Data: alSub(s, p3, alWrap((p3 + n))), Fin: ((ft & 1) == 1)}, alWrap((p3 + n)))
				}
			}
		}
	}
}

// Decode a CONNECTION_CLOSE body (transport 0x1c carries the offending frame type).
// local
func decClose(s string, p int64, end int64, app bool) *struct{ Head QFrame; Tail int64 } {
	r := vlqs(s, p, end, func() any { if alTruthy(app) { return 1 }; return 2 }(), nil)
	if (r == nil) {
		return nil
	} else {
		rs := decLenbytes(s, alTail(r), end)
		if (rs == nil) {
			return nil
		} else {
			return alCons(FConnClose{App: app, Code: nth(0, alHead(r)), Ftype: func() any { if alTruthy(app) { return 0 }; return nth(1, alHead(r)) }(), Reason: alHead(rs)}, alTail(rs))
		}
	}
}

// Decode a frame whose body is n varints, building it with mk.
// local
func decInts(s string, p int64, end int64, n int64, mk func([]int64) QFrame) *struct{ Head QFrame; Tail int64 } {
	r := vlqs(s, p, end, n, nil)
	if (r == nil) {
		return nil
	} else {
		return alCons(mk(alHead(r)), alTail(r))
	}
}

// Decode the body of a non-PADDING frame of wire type ft starting at p.
// local
func decFrame(s string, p int64, end int64, ft int64) *struct{ Head QFrame; Tail int64 } {
	if (ft == 1) {
		return alCons(FPing{}, p)
	} else if ((ft == 2) || (ft == 3)) {
		return decAck(s, p, end, (ft == 3))
	} else if (ft == 4) {
		return decInts(
			s,
			p,
			end,
			3,
			func(v []int64) QFrame {
				return FResetStream{Sid: nth(0, v), Code: nth(1, v), Final: nth(2, v)}
			},
		)
	} else if (ft == 5) {
		return decInts(
			s,
			p,
			end,
			2,
			func(v []int64) QFrame {
				return FStopSending{Sid: nth(0, v), Code: nth(1, v)}
			},
		)
	} else if (ft == 6) {
		if (!(alTruthy(vlqOk(s, p, end)))) {
			return nil
		} else {
			rs := decLenbytes(s, alWrap((p + vlqSizeAt(s, p))), end)
			if ((rs == nil) || (vlqAt(s, p) > alWrap((vlqCeiling() - alLen(alHead(rs)))))) {
				return nil
			} else {
				return alCons(FCrypto{Off: vlqAt(s, p), Data: alHead(rs)}, alTail(rs))
			}
		}
	} else if (ft == 7) {
		rs := decLenbytes(s, p, end)
		if ((rs == nil) || (alLen(alHead(rs)) == 0)) {
			return nil
		} else {
			return alCons(FNewToken{Token: alHead(rs)}, alTail(rs))
		}
	} else if ((ft >= 8) && (ft <= 15)) {
		return decStream(s, p, end, ft)
	} else if (ft == 16) {
		return decInts(
			s,
			p,
			end,
			1,
			func(v []int64) QFrame {
				return FMaxData{Limit: nth(0, v)}
			},
		)
	} else if (ft == 17) {
		return decInts(
			s,
			p,
			end,
			2,
			func(v []int64) QFrame {
				return FMaxStreamData{Sid: nth(0, v), Limit: nth(1, v)}
			},
		)
	} else if ((ft == 18) || (ft == 19)) {
		r := streamCountAt(s, p, end)
		if (r == nil) {
			return nil
		} else {
			return alCons(FMaxStreams{Bidi: (ft == 18), Limit: alHead(r)}, alTail(r))
		}
	} else if (ft == 21) {
		return decInts(
			s,
			p,
			end,
			2,
			func(v []int64) QFrame {
				return FBlocked{Kind: 21, Sid: nth(0, v), Limit: nth(1, v)}
			},
		)
	} else if (ft == 20) {
		return decInts(
			s,
			p,
			end,
			1,
			func(v []int64) QFrame {
				return FBlocked{Kind: 20, Sid: 0, Limit: nth(0, v)}
			},
		)
	} else if ((ft == 22) || (ft == 23)) {
		r := streamCountAt(s, p, end)
		if (r == nil) {
			return nil
		} else {
			return alCons(FBlocked{Kind: ft, Sid: 0, Limit: alHead(r)}, alTail(r))
		}
	} else if ((ft == 26) || (ft == 27)) {
		if (alWrap((p + 8)) > end) {
			return nil
		} else {
			return alCons(func() any { if (ft == 26) { return FPathChallenge{Data: alSub(s, p, alWrap((p + 8)))} }; return FPathResponse{Data: alSub(s, p, alWrap((p + 8)))} }(), alWrap((p + 8)))
		}
	} else if ((ft == 28) || (ft == 29)) {
		return decClose(s, p, end, (ft == 29))
	} else if (ft == 30) {
		return alCons(FHandshakeDone{}, p)
	} else {
		return nil
	}
}

// Decode frames until end; frame types must be minimally encoded and fully present.
// local
func decFramesLoop(s string, off int64, end int64, acc []QFrame) *[]QFrame {
	if (off >= end) {
		return reverse(acc)
	} else if (!(alTruthy(vlqOk(s, off, end)))) {
		return nil
	} else {
		ft := vlqAt(s, off)
		sz := vlqSizeAt(s, off)
		if (!(sz == quicVlqLen(ft))) {
			return nil
		} else if (ft == 0) {
			stop := zeroRun(s, off, end)
			return decFramesLoop(s, stop, end, alCons(FPadding{N: alWrap((stop - off))}, acc))
		} else {
			r := decFrame(s, alWrap((off + sz)), end, ft)
			if (r == nil) {
				return nil
			} else {
				return decFramesLoop(s, alTail(r), end, alCons(alHead(r), acc))
			}
		}
	}
}

// Decode a packet payload into frames, or nil when empty or malformed (FRAME_ENCODING_ERROR).
func quicDecodeFrames(payload string) *[]QFrame {
	if (alLen(payload) == 0) {
		return nil
	} else {
		return decFramesLoop(payload, 0, alLen(payload), nil)
	}
}

// True when a frame obliges the peer to acknowledge its packet.
// local
func frameEliciting(f QFrame) bool {
	__xar_m := f
	if _, ok := __xar_m.(FPadding); ok {
		return nil
	}
	if _, ok := __xar_m.(FAck); ok {
		return nil
	}
	if _, ok := __xar_m.(FConnClose); ok {
		return nil
	}
	return true
}

// True when any frame in fs is ack-eliciting.
// local
func framesEliciting(fs []QFrame) bool {
	if (fs == nil) {
		return nil
	} else if alTruthy(frameEliciting(alHead(fs))) {
		return true
	} else {
		return framesEliciting(alTail(fs))
	}
}

// Packet protection material for one direction of one packet number space ("" key = absent).
type QKeys struct {
	Key string
	Iv string
	Hp string
}

func makeQkeys(key string, iv string, hp string) QKeys {
	return QKeys{Key: key, Iv: iv, Hp: hp}
}

// Parsed but still protected packet header; pnoff and end are offsets into the packet bytes.
type QHdr struct {
	Long bool
	Ptype int64
	Dcid string
	Scid string
	Token string
	Pnoff int64
	End int64
}

func makeQhdr(long bool, ptype int64, dcid string, scid string, token string, pnoff int64, end int64) QHdr {
	return QHdr{Long: long, Ptype: ptype, Dcid: dcid, Scid: scid, Token: token, Pnoff: pnoff, End: end}
}

// Successfully authenticated packet: full packet number, plaintext payload, unmasked first byte.
type QPacket struct {
	Pn int64
	Payload string
	First int64
}

func makeQpacket(pn int64, payload string, first int64) QPacket {
	return QPacket{Pn: pn, Payload: payload, First: first}
}

// Absent key material for spaces whose keys are not yet derived or already discarded.
// local
func noKeys() QKeys {
	return makeQkeys("", "", "")
}

// True when the keys can protect packets.
// local
func keysOk(k QKeys) bool {
	return (alLen(qkeysKey(k)) == 32)
}

// Derive ChaCha20-Poly1305 packet keys from a traffic secret with the RFC 9001 labels.
func quicDeriveKeys(secret string) QKeys {
	return makeQkeys(
		tls.hkdfExpandLabel(secret, "quic key", "", 32),
		tls.hkdfExpandLabel(secret, "quic iv", "", 12),
		tls.hkdfExpandLabel(secret, "quic hp", "", 32),
	)
}

// RFC 9001 Section 5.2 Initial secrets (client . server) for the client's original DCID.
func quicInitialSecrets(odcid string) struct{ Head string; Tail string } {
	init := tls.hkdfExtract(hexc("38762cf7f55934b34d179ae6a4c80cadccbb7f0a"), odcid)
	return alCons(tls.hkdfExpandLabel(init, "client in", "", 32), tls.hkdfExpandLabel(init, "server in", "", 32))
}

// Per-packet AEAD nonce: the IV XORed with the left-padded packet number.
// local
func pnNonce(iv string, pn int64) string {
	return xorBytes(iv, alCat(zeros(4), be64(pn)))
}

// ChaCha20 header protection mask (RFC 9001 Section 5.4.4): counter and nonce come from the sample.
// local
func hpMask(hp string, sample string) string {
	return alSub(tls.chacha20Block(hp, bytesU32At(sample, 0), alSub(sample, 4, 16)), 0, 5)
}

// Append zero bytes (PADDING frames) until payload has at least n bytes.
// local
func padMin(payload string, n int64) string {
	if (alLen(payload) >= n) {
		return payload
	} else {
		return alCat(payload, zeros(alWrap((n - alLen(payload)))))
	}
}

// Encrypt payload under hdr (ending with the packet number) and apply header protection.
// local
func protect(hdr string, pnoff int64, pnlen int64, pn int64, payload string, k QKeys, long bool) string {
	ct := tls.aeadEncrypt(qkeysKey(k), pnNonce(qkeysIv(k), pn), hdr, payload)
	soff := alWrap((4 - pnlen))
	mask := hpMask(qkeysHp(k), alSub(ct, soff, alWrap((soff + 16))))
	b0 := (alAt(hdr, 0) ^ (alAt(mask, 0) & func() any { if alTruthy(long) { return 15 }; return 31 }()))
	pnm := xorBytes(alSub(hdr, pnoff, alWrap((pnoff + pnlen))), alSub(mask, 1, alWrap((1 + pnlen))))
	return alCat(b1(b0), alSub(hdr, 1, pnoff), pnm, ct)
}

// Build a protected 1-RTT short header packet (spin and key phase bits zero).
func quicProtectShort(dcid string, pn int64, largestAcked int64, payload string, k QKeys) string {
	pnlen := quicPnEncodeLen(pn, largestAcked)
	hdr := alCat(b1((64 | alWrap((pnlen - 1)))), dcid, pnBytes(pn, pnlen))
	return protect(hdr, alWrap((1 + alLen(dcid))), pnlen, pn, padMin(payload, alWrap((4 - pnlen))), k, nil)
}

// Build a protected long header packet; ptype 0 is Initial (with token) and 2 is Handshake.
func quicProtectLong(ptype int64, dcid string, scid string, token string, pn int64, largestAcked int64, payload string, k QKeys) string {
	pnlen := quicPnEncodeLen(pn, largestAcked)
	pl := padMin(payload, alWrap((4 - pnlen)))
	h0 := alCat(b1((192 | (alWrap(alShl(ptype, 4)) | alWrap((pnlen - 1))))), be32(1), b1(alLen(dcid)), dcid, b1(alLen(scid)), scid, func() any { if (ptype == 0) { return alCat(vlq(alLen(token)), token) }; return "" }())
	lenv := vlq(alWrap((pnlen + alWrap((alLen(pl) + 16)))))
	hdr := alCat(h0, lenv, pnBytes(pn, pnlen))
	return protect(hdr, alWrap((alLen(h0) + alLen(lenv))), pnlen, pn, pl, k, true)
}

// Parse the invariant and version 1 header fields of the first packet in s; short headers use
// short-dcid-len. Returns nil for malformed, Retry, 0-RTT-less version mismatches and truncation.
func quicParseHeader(s string, shortDcidLen int64) *QHdr {
	n := alLen(s)
	if (n < 1) {
		return nil
	} else if ((alAt(s, 0) & 64) == 0) {
		return nil
	} else if ((alAt(s, 0) & 128) == 0) {
		if ((shortDcidLen < 0) || (shortDcidLen > 20) || (n < alWrap((1 + shortDcidLen)))) {
			return nil
		} else {
			return makeQhdr(nil, 3, alSub(s, 1, alWrap((1 + shortDcidLen))), "", "", alWrap((1 + shortDcidLen)), n)
		}
	} else if ((n < 7) || (!(rd32(s, 1) == 1))) {
		return nil
	} else {
		ptype := (alShr(alAt(s, 0), 4) & 3)
		dl := alAt(s, 5)
		p1 := alWrap((6 + dl))
		if ((dl > 20) || (p1 >= n) || (ptype == 3)) {
			return nil
		} else {
			sl := alAt(s, p1)
			p2 := alWrap((alWrap((p1 + 1)) + sl))
			if ((sl > 20) || (p2 > n)) {
				return nil
			} else {
				tk := func() any { if (ptype == 0) { return decLenbytes(s, p2, n) }; return alCons("", p2) }()
				if ((tk == nil) || (!(alTruthy(vlqOk(s, alTail(tk), n))))) {
					return nil
				} else {
					plen := vlqAt(s, alTail(tk))
					pnoff := alWrap((alTail(tk) + vlqSizeAt(s, alTail(tk))))
					if ((plen < 0) || (plen > alWrap((n - pnoff)))) {
						return nil
					} else {
						return makeQhdr(
							true,
							ptype,
							alSub(s, 6, p1),
							alSub(s, alWrap((p1 + 1)), p2),
							alHead(tk),
							pnoff,
							alWrap((pnoff + plen)),
						)
					}
				}
			}
		}
	}
}

// True when the reserved bits of an unmasked first byte are set (long 0x0c, short 0x18).
// local
func reservedSet(long bool, b0 int64) bool {
	return (!((b0 & func() any { if alTruthy(long) { return 12 }; return 24 }()) == 0))
}

// Remove header protection and authenticate the packet; nil on any failure, including nonzero
// reserved bits after unmasking and a short header Key Phase of 1 (key updates are not implemented).
func quicUnprotect(pkt string, h QHdr, k QKeys, largest int64) *QPacket {
	up := unprotectAny(pkt, h, k, largest)
	if ((up == nil) || alTruthy(reservedSet(qhdrLong(h), qpacketFirst(up)))) {
		return nil
	} else {
		return up
	}
}

// Header protection removal and AEAD authentication leaving the reserved bits to the caller, which
// must close with PROTOCOL_VIOLATION when they are set (RFC 9000 Section 17.2); a short header with
// Key Phase 1 is dropped before decryption since this endpoint never holds next-phase keys.
// local
func unprotectAny(pkt string, h QHdr, k QKeys, largest int64) *QPacket {
	pnoff := qhdrPnoff(h)
	end := qhdrEnd(h)
	long := qhdrLong(h)
	if ((!alTruthy(keysOk(k))) || (alWrap((pnoff + 20)) > end) || (end > alLen(pkt))) {
		return nil
	} else {
		mask := hpMask(qkeysHp(k), alSub(pkt, alWrap((pnoff + 4)), alWrap((pnoff + 20))))
		b0 := (alAt(pkt, 0) ^ (alAt(mask, 0) & func() any { if alTruthy(long) { return 15 }; return 31 }()))
		pnlen := alWrap(((b0 & 3) + 1))
		pnraw := xorBytes(alSub(pkt, pnoff, alWrap((pnoff + pnlen))), alSub(mask, 1, alWrap((1 + pnlen))))
		pn := quicPnDecode(largest, beInt(pnraw, 0, alLen(pnraw), 0), alWrap((8 * pnlen)))
		if ((!alTruthy(long)) && ((b0 & 4) == 4)) {
			return nil
		} else {
			hdr := alCat(b1(b0), alSub(pkt, 1, pnoff), pnraw)
			pt := tls.aeadDecrypt(
				qkeysKey(k),
				pnNonce(qkeysIv(k), pn),
				hdr,
				alSub(pkt, alWrap((pnoff + pnlen)), end),
			)
			if (pt == nil) {
				return nil
			} else {
				return makeQpacket(pn, pt, b0)
			}
		}
	}
}

// Endpoint configuration: Ed25519 seed (server), server public key (server) or pinned key (client,
// "" accepts any key that proves possession), ALPN, simulated loss (drop every Nth outbound 1-RTT
// ack-eliciting packet, 0 = off), idle timeout, flow control windows and the peer stream limit.
type QuicConfig struct {
	Seed string
	Pub string
	Alpn string
	DropEvery int64
	IdleMs int64
	MaxData int64
	MaxStreamData int64
	MaxStreams int64
}

func makeQuicconfig(seed string, pub string, alpn string, dropEvery int64, idleMs int64, maxData int64, maxStreamData int64, maxStreams int64) QuicConfig {
	return QuicConfig{Seed: seed, Pub: pub, Alpn: alpn, DropEvery: dropEvery, IdleMs: idleMs, MaxData: maxData, MaxStreamData: maxStreamData, MaxStreams: maxStreams}
}

// Server Ed25519 identity: 32-byte private seed and raw public key.
type QuicIdentity struct {
	Seed string
	Pub string
}

func makeQuicidentity(seed string, pub string) QuicIdentity {
	return QuicIdentity{Seed: seed, Pub: pub}
}

// Snapshot of connection state: state 0 handshake, 1 established, 2 closing, 3 draining/closed;
// close codes are -1 until a CONNECTION_CLOSE is received (peer) or sent (local).
type QuicStats struct {
	State int64
	Cwnd int64
	Ssthresh int64
	Bif int64
	Sent int64
	Recv int64
	Lost int64
	Retx int64
	Dropped int64
	SrttUs int64
	PeerCode int64
	LocalCode int64
	Streams int64
}

func makeQuicstats(state int64, cwnd int64, ssthresh int64, bif int64, sent int64, recv int64, lost int64, retx int64, dropped int64, srttUs int64, peerCode int64, localCode int64, streams int64) QuicStats {
	return QuicStats{State: state, Cwnd: cwnd, Ssthresh: ssthresh, Bif: bif, Sent: sent, Recv: recv, Lost: lost, Retx: retx, Dropped: dropped, SrttUs: srttUs, PeerCode: peerCode, LocalCode: localCode, Streams: streams}
}

// Mailbox protocol of the QUIC endpoint (listener) and connection actors.
type QMsg interface {
	isQMsg()
}

type QDgram struct {
	Data string
	Ip string
	Port int64
}

func (QDgram) isQMsg() {}

type QOpen struct {
	Reply AlPid[QReply]
	Tag int64
	Bidi bool
}

func (QOpen) isQMsg() {}

type QSend struct {
	Reply AlPid[QReply]
	Tag int64
	Sid int64
	Data string
	Fin bool
}

func (QSend) isQMsg() {}

type QRecv struct {
	Reply AlPid[QReply]
	Tag int64
	Sid int64
	Tmo int64
}

func (QRecv) isQMsg() {}

type QReset struct {
	Reply AlPid[QReply]
	Tag int64
	Sid int64
	Code int64
}

func (QReset) isQMsg() {}

type QAcceptStream struct {
	Reply AlPid[QReply]
	Tag int64
	Tmo int64
}

func (QAcceptStream) isQMsg() {}

type QWaitReady struct {
	Reply AlPid[QReply]
	Tag int64
	Tmo int64
}

func (QWaitReady) isQMsg() {}

type QClose struct {
	Reply AlPid[QReply]
	Tag int64
	Code int64
	Reason string
}

func (QClose) isQMsg() {}

type QInfo struct {
	Reply AlPid[QReply]
	Tag int64
}

func (QInfo) isQMsg() {}

type QConnUp struct {
	Conn AlPid[QMsg]
}

func (QConnUp) isQMsg() {}

type QConnDown struct {
	Cids []string
}

func (QConnDown) isQMsg() {}

type QAccept struct {
	Reply AlPid[QReply]
	Tag int64
	Tmo int64
}

func (QAccept) isQMsg() {}

type QStop struct {
	Reply AlPid[QReply]
	Tag int64
}

func (QStop) isQMsg() {}

// Replies to API callers, correlated by the caller's tag. QRData: ok nil means error/reset/closed,
// ok t with empty data and fin nil means the receive timed out.
type QReply interface {
	isQReply()
}

type QRBool struct {
	Tag int64
	Ok bool
}

func (QRBool) isQReply() {}

type QRInt struct {
	Tag int64
	V int64
}

func (QRInt) isQReply() {}

type QRData struct {
	Tag int64
	Data string
	Fin bool
	Ok bool
}

func (QRData) isQReply() {}

type QRConn struct {
	Tag int64
	Conn *AlPid[QMsg]
}

func (QRConn) isQReply() {}

type QRInfo struct {
	Tag int64
	Info QuicStats
}

func (QRInfo) isQReply() {}

// Handle to a QUIC connection actor.
type QuicConn struct {
	Pid AlPid[QMsg]
	Client bool
}

func makeQuicconn(pid AlPid[QMsg], client bool) QuicConn {
	return QuicConn{Pid: pid, Client: client}
}

// Handle to a QUIC listener (endpoint actor, bound port and UDP socket handle).
type QuicListener struct {
	Pid AlPid[QMsg]
	Port int64
	Fd int64
}

func makeQuiclistener(pid AlPid[QMsg], port int64, fd int64) QuicListener {
	return QuicListener{Pid: pid, Port: port, Fd: fd}
}

// Create a fresh server identity from the kernel CSPRNG.
// !caps: !fs-ro
func quicNewIdentity() QuicIdentity {
	cert := tls.acrTlsSelfSignedCert()
	pub := tls.acrTlsCertPubkey(alHead(cert))
	if (pub == nil) {
		panic("acr_quic: identity generation failed")
	} else {
		return makeQuicidentity(alTail(cert), pub)
	}
}

// Server configuration with defaults (30 s idle, 1 MiB connection / 256 KiB stream windows).
func quicServerConfig(id QuicIdentity, alpn string) QuicConfig {
	return makeQuicconfig(quicidentitySeed(id), quicidentityPub(id), alpn, 0, 30000, 1048576, 262144, 100)
}

// Client configuration pinning the server Ed25519 key (pin "" accepts any authenticated key).
func quicClientConfig(pin string, alpn string) QuicConfig {
	return makeQuicconfig("", pin, alpn, 0, 30000, 1048576, 262144, 100)
}

// Enable deterministic simulated loss of every nth outbound 1-RTT ack-eliciting packet.
func quicConfigWithDrop(c QuicConfig, n int64) QuicConfig {
	return quicconfigWithDropEvery(c, n)
}

// Override the advertised connection and per-stream receive windows.
func quicConfigWithWindows(c QuicConfig, maxData int64, maxStreamData int64) QuicConfig {
	return quicconfigWithMaxStreamData(quicconfigWithMaxData(c, maxData), maxStreamData)
}

// One sent ack-eliciting packet awaiting acknowledgement.
type QSent struct {
	Pn int64
	Time int64
	Size int64
	Frames []QFrame
}

func makeQsent(pn int64, time int64, size int64, frames []QFrame) QSent {
	return QSent{Pn: pn, Time: time, Size: size, Frames: frames}
}

// Out-of-order reassembly chunks of one CRYPTO or STREAM receive side, ordered by start offset: an AVL
// tree whose nodes cache their height and chunk count (CkTip is the empty tree).
type ChunkTree interface {
	isChunkTree()
}

type CkTip struct{}

func (CkTip) isChunkTree() {}

type CkNode struct {
	L ChunkTree
	K int64
	V string
	R ChunkTree
	H int64
	N int64
}

func (CkNode) isChunkTree() {}

// In-flight packets of one packet number space, ordered by packet number: an AVL tree whose nodes cache
// their height, packet count and latest send time (SnTip is the empty tree).
type SentTree interface {
	isSentTree()
}

type SnTip struct{}

func (SnTip) isSentTree() {}

type SnNode struct {
	L SentTree
	P QSent
	R SentTree
	H int64
	N int64
	Tmax int64
}

func (SnNode) isSentTree() {}

// One packet number space: numbering, received ranges and replay floor, sent packets, queued frames, CRYPTO
// stream state (reassembly chunks, contiguous offset, unparsed handshake bytes) and keys.
type QSpace struct {
	NextPn int64
	LargestRx int64
	RxRanges []struct{ Head int64; Tail int64 }
	RxFloor int64
	AckPending bool
	LargestAcked int64
	Sent SentTree
	Pending []QFrame
	CryptoTx int64
	CryptoRx ChunkTree
	CryptoRxOff int64
	CryptoBuf string
	Tx QKeys
	Rx QKeys
}

func makeQspace(nextPn int64, largestRx int64, rxRanges []struct{ Head int64; Tail int64 }, rxFloor int64, ackPending bool, largestAcked int64, sent SentTree, pending []QFrame, cryptoTx int64, cryptoRx ChunkTree, cryptoRxOff int64, cryptoBuf string, tx QKeys, rx QKeys) QSpace {
	return QSpace{NextPn: nextPn, LargestRx: largestRx, RxRanges: rxRanges, RxFloor: rxFloor, AckPending: ackPending, LargestAcked: largestAcked, Sent: sent, Pending: pending, CryptoTx: cryptoTx, CryptoRx: cryptoRx, CryptoRxOff: cryptoRxOff, CryptoBuf: cryptoBuf, Tx: tx, Rx: rx}
}

// One stream: send buffer/offset/FIN/peer limit/reset, and receive reassembly, readable queue
// (reversed), final size, highest offset, advertised limit, bytes read and reset code.
type QStream struct {
	Id int64
	TxBuf string
	TxOff int64
	TxFin bool
	TxFinSent bool
	TxMax int64
	TxReset bool
	RxChunks ChunkTree
	RxOff int64
	RxReady []string
	RxReadyLen int64
	RxFin int64
	RxHigh int64
	RxMax int64
	RxRead int64
	RxReset int64
	FinDelivered bool
}

func makeQstream(id int64, txBuf string, txOff int64, txFin bool, txFinSent bool, txMax int64, txReset bool, rxChunks ChunkTree, rxOff int64, rxReady []string, rxReadyLen int64, rxFin int64, rxHigh int64, rxMax int64, rxRead int64, rxReset int64, finDelivered bool) QStream {
	return QStream{Id: id, TxBuf: txBuf, TxOff: txOff, TxFin: txFin, TxFinSent: txFinSent, TxMax: txMax, TxReset: txReset, RxChunks: rxChunks, RxOff: rxOff, RxReady: rxReady, RxReadyLen: rxReadyLen, RxFin: rxFin, RxHigh: rxHigh, RxMax: rxMax, RxRead: rxRead, RxReset: rxReset, FinDelivered: finDelivered}
}

// RFC 9002 congestion and RTT state (nanoseconds).
type QCong struct {
	Cwnd int64
	Ssthresh int64
	Bif int64
	Recovery int64
	Srtt int64
	Rttvar int64
	Latest int64
	PtoCount int64
	Probes int64
}

func makeQcong(cwnd int64, ssthresh int64, bif int64, recovery int64, srtt int64, rttvar int64, latest int64, ptoCount int64, probes int64) QCong {
	return QCong{Cwnd: cwnd, Ssthresh: ssthresh, Bif: bif, Recovery: recovery, Srtt: srtt, Rttvar: rttvar, Latest: latest, PtoCount: ptoCount, Probes: probes}
}

// Connection flow control and stream accounting.
type QFlow struct {
	PeerMaxData int64
	TxData int64
	RxMaxData int64
	RxData int64
	RxRead int64
	PeerSdBl int64
	PeerSdBr int64
	PeerSdUni int64
	PeerMaxBidi int64
	PeerMaxUni int64
	NextBidi int64
	NextUni int64
	PeerBidiCount int64
	PeerUniCount int64
	OurMaxBidi int64
	OurMaxUni int64
	PeerBidiClosed int64
	PeerUniClosed int64
}

func makeQflow(peerMaxData int64, txData int64, rxMaxData int64, rxData int64, rxRead int64, peerSdBl int64, peerSdBr int64, peerSdUni int64, peerMaxBidi int64, peerMaxUni int64, nextBidi int64, nextUni int64, peerBidiCount int64, peerUniCount int64, ourMaxBidi int64, ourMaxUni int64, peerBidiClosed int64, peerUniClosed int64) QFlow {
	return QFlow{PeerMaxData: peerMaxData, TxData: txData, RxMaxData: rxMaxData, RxData: rxData, RxRead: rxRead, PeerSdBl: peerSdBl, PeerSdBr: peerSdBr, PeerSdUni: peerSdUni, PeerMaxBidi: peerMaxBidi, PeerMaxUni: peerMaxUni, NextBidi: nextBidi, NextUni: nextUni, PeerBidiCount: peerBidiCount, PeerUniCount: peerUniCount, OurMaxBidi: ourMaxBidi, OurMaxUni: ourMaxUni, PeerBidiClosed: peerBidiClosed, PeerUniClosed: peerUniClosed}
}

// Packet counters.
type QCnt struct {
	Sent int64
	Recv int64
	Lost int64
	Retx int64
	Dropped int64
	AppElic int64
}

func makeQcnt(sent int64, recv int64, lost int64, retx int64, dropped int64, appElic int64) QCnt {
	return QCnt{Sent: sent, Recv: recv, Lost: lost, Retx: retx, Dropped: dropped, AppElic: appElic}
}

// Handshake secrets and progress (client steps 0..5, server steps 10..12).
type QHs struct {
	Priv string
	Pub string
	Random string
	Transcript string
	HsSecret string
	CHs string
	SHs string
	PeerKey string
	Step int64
}

func makeQhs(priv string, pub string, random string, transcript string, hsSecret string, cHs string, sHs string, peerKey string, step int64) QHs {
	return QHs{Priv: priv, Pub: pub, Random: random, Transcript: transcript, HsSecret: hsSecret, CHs: cHs, SHs: sHs, PeerKey: peerKey, Step: step}
}

// A blocked API call waiting for data, a peer stream or handshake completion.
type QPend struct {
	Reply AlPid[QReply]
	Tag int64
	Sid int64
	Deadline int64
}

func makeQpend(reply AlPid[QReply], tag int64, sid int64, deadline int64) QPend {
	return QPend{Reply: reply, Tag: tag, Sid: sid, Deadline: deadline}
}

// Complete connection actor state; born, rx-bytes, tx-bytes and validated drive the server
// handshake timeout and the RFC 9000 Section 8.1 anti-amplification limit, and path-resps counts
// queued PATH_RESPONSE frames so a PATH_CHALLENGE flood cannot grow the send queue.
type QConn struct {
	Client bool
	Fd int64
	Ip string
	Port int64
	Dcid string
	Scid string
	Odcid string
	Cfg QuicConfig
	State int64
	Sp0 QSpace
	Sp1 QSpace
	Sp2 QSpace
	Streams map[int64]QStream
	Sendq []int64
	NewStreams []int64
	Flow QFlow
	Cc QCong
	Cnt QCnt
	Hs QHs
	Reads []QPend
	Accepts []QPend
	Readys []QPend
	Endpoint *AlPid[QMsg]
	Early []string
	LastRx int64
	ErrCode int64
	ErrReason string
	PeerCode int64
	LocalCode int64
	CloseReq *QPend
	CloseCode int64
	CloseReason string
	CloseDgram string
	CloseResends int64
	CloseDue bool
	Linger int64
	Discard int64
	Announced bool
	Born int64
	RxBytes int64
	TxBytes int64
	Validated bool
	PathResps int64
}

func makeQconn(client bool, fd int64, ip string, port int64, dcid string, scid string, odcid string, cfg QuicConfig, state int64, sp0 QSpace, sp1 QSpace, sp2 QSpace, streams map[int64]QStream, sendq []int64, newStreams []int64, flow QFlow, cc QCong, cnt QCnt, hs QHs, reads []QPend, accepts []QPend, readys []QPend, endpoint *AlPid[QMsg], early []string, lastRx int64, errCode int64, errReason string, peerCode int64, localCode int64, closeReq *QPend, closeCode int64, closeReason string, closeDgram string, closeResends int64, closeDue bool, linger int64, discard int64, announced bool, born int64, rxBytes int64, txBytes int64, validated bool, pathResps int64) QConn {
	return QConn{Client: client, Fd: fd, Ip: ip, Port: port, Dcid: dcid, Scid: scid, Odcid: odcid, Cfg: cfg, State: state, Sp0: sp0, Sp1: sp1, Sp2: sp2, Streams: streams, Sendq: sendq, NewStreams: newStreams, Flow: flow, Cc: cc, Cnt: cnt, Hs: hs, Reads: reads, Accepts: accepts, Readys: readys, Endpoint: endpoint, Early: early, LastRx: lastRx, ErrCode: errCode, ErrReason: errReason, PeerCode: peerCode, LocalCode: localCode, CloseReq: closeReq, CloseCode: closeCode, CloseReason: closeReason, CloseDgram: closeDgram, CloseResends: closeResends, CloseDue: closeDue, Linger: linger, Discard: discard, Announced: announced, Born: born, RxBytes: rxBytes, TxBytes: txBytes, Validated: validated, PathResps: pathResps}
}

// Fresh packet number space with the given keys.
// local
func newSpace(tx QKeys, rx QKeys) QSpace {
	return makeQspace(0, -1, nil, 0, nil, -1, SnTip{}, nil, 0, CkTip{}, 0, "", tx, rx)
}

// Fresh stream with the given send and receive limits.
// local
func newStream(sid int64, txMax int64, rxMax int64) QStream {
	return makeQstream(sid, "", 0, nil, nil, txMax, nil, CkTip{}, 0, nil, 0, -1, 0, rxMax, 0, -1, nil)
}

// Derive 32 independent bytes for purpose label from a connection seed.
// local
func seedBytes(seed string, label string) string {
	return hmacSha256(seed, label)
}

// 32-byte seed from three kernel CSPRNG UUIDs.
// local
// !caps: !fs-ro
func randomSeed() string {
	return sha256(alCat(readFile("/proc/sys/kernel/random/uuid"), readFile("/proc/sys/kernel/random/uuid"), readFile("/proc/sys/kernel/random/uuid")))
}

// Build connection state; Initial keys come from the client's original DCID.
// local
func newConn(client bool, fd int64, ip string, port int64, dcid string, scid string, odcid string, cfg QuicConfig, seed string, now int64, endpoint *AlPid[QMsg]) QConn {
	secs := quicInitialSecrets(odcid)
	ck := quicDeriveKeys(alHead(secs))
	sk := quicDeriveKeys(alTail(secs))
	priv := seedBytes(seed, "x25519")
	ms := quicconfigMaxStreams(cfg)
	flow := makeQflow(0, 0, quicconfigMaxData(cfg), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, ms, ms, 0, 0)
	hs := makeQhs(
		priv,
		tls.x25519Base(priv),
		seedBytes(seed, "random"),
		"",
		"",
		"",
		"",
		"",
		func() any { if alTruthy(client) { return 0 }; return 10 }(),
	)
	return makeQconn(
		client,
		fd,
		ip,
		port,
		dcid,
		scid,
		odcid,
		cfg,
		0,
		func() any { if alTruthy(client) { return newSpace(ck, sk) }; return newSpace(sk, ck) }(),
		newSpace(noKeys(), noKeys()),
		newSpace(noKeys(), noKeys()),
		map[any]any{},
		nil,
		nil,
		flow,
		makeQcong(12000, 1000000000000, 0, 0, 333000000, 166000000, 0, 0, 0),
		makeQcnt(0, 0, 0, 0, 0, 0),
		hs,
		nil,
		nil,
		nil,
		endpoint,
		nil,
		now,
		-1,
		"",
		-1,
		-1,
		nil,
		0,
		"",
		"",
		0,
		nil,
		0,
		0,
		nil,
		now,
		0,
		0,
		client,
		0,
	)
}

// Space i of the connection (0 Initial, 1 Handshake, 2 application).
// local
func cspace(c QConn, i int64) QSpace {
	if (i == 0) {
		return qconnSp0(c)
	} else if (i == 1) {
		return qconnSp1(c)
	} else {
		return qconnSp2(c)
	}
}

// Replace space i.
// local
func cset(c QConn, i int64, sp QSpace) QConn {
	if (i == 0) {
		return qconnWithSp0(c, sp)
	} else if (i == 1) {
		return qconnWithSp1(c, sp)
	} else {
		return qconnWithSp2(c, sp)
	}
}

// Record the first fatal error; the connection step closes with this transport error code.
// local
func fail(c QConn, code int64, reason string) QConn {
	if (qconnErrCode(c) >= 0) {
		return c
	} else {
		return qconnWithErrReason(qconnWithErrCode(c, code), reason)
	}
}

// True once the connection stopped processing packets.
// local
func connDone(c QConn) bool {
	return ((qconnErrCode(c) >= 0) || (qconnState(c) >= 2))
}

// True when n more bytes may be sent: a server whose client address is not yet validated may send
// at most three times the bytes it received (RFC 9000 Section 8.1).
// local
func ampOk(c QConn, n int64) bool {
	return (alTruthy(qconnValidated(c)) ||
		(alWrap((qconnTxBytes(c) + n)) <= alWrap((3 * qconnRxBytes(c)))))
}

// Account n transmitted bytes against the anti-amplification budget.
// local
func addTx(c QConn, n int64) QConn {
	return qconnWithTxBytes(c, alWrap((qconnTxBytes(c) + n)))
}

// Server handshake deadline: an unestablished server connection is dropped after 5 s (or the idle
// timeout when shorter) so unauthenticated Initials cannot pin connection slots.
// local
func hsTimeoutNs(c QConn) int64 {
	return alWrap((imin(5000, quicconfigIdleMs(qconnCfg(c))) * 1000000))
}

// Append a control frame to space i.
// local
func queueFrame(c QConn, i int64, f QFrame) QConn {
	sp := cspace(c, i)
	return cset(c, i, qspaceWithPending(sp, append(qspacePending(sp), []any{f})))
}

// Split handshake bytes into CRYPTO frames of at most 900 bytes.
// local
func cryptoFrames(data string, off int64, pos int64, acc []QFrame) []QFrame {
	if (pos >= alLen(data)) {
		return reverse(acc)
	} else {
		n := imin(900, alWrap((alLen(data) - pos)))
		return cryptoFrames(
			data,
			off,
			alWrap((pos + n)),
			alCons(FCrypto{Off: alWrap((off + pos)), Data: alSub(data, pos, alWrap((pos + n)))}, acc),
		)
	}
}

// Queue handshake bytes on the CRYPTO stream of space i.
// local
func queueCrypto(c QConn, i int64, data string) QConn {
	sp := cspace(c, i)
	fs := cryptoFrames(data, qspaceCryptoTx(sp), 0, nil)
	return cset(
		c,
		i,
		qspaceWithCryptoTx(
			qspaceWithPending(sp, append(qspacePending(sp), fs)),
			alWrap((qspaceCryptoTx(sp) + alLen(data))),
		),
	)
}

// Install traffic keys for space i.
// local
func installKeys(c QConn, i int64, tx QKeys, rx QKeys) QConn {
	return cset(c, i, qspaceWithRx(qspaceWithTx(cspace(c, i), tx), rx))
}

// Sum the in-flight bytes of sent packets.
// local
func sentBytes(ps []QSent, acc int64) int64 {
	if (ps == nil) {
		return acc
	} else {
		return sentBytes(alTail(ps), alWrap((acc + qsentSize(alHead(ps)))))
	}
}

// Discard space i (RFC 9001 Section 4.9): drop keys, queued frames and in-flight accounting.
// local
func discardSpace(c QConn, i int64) QConn {
	sp := cspace(c, i)
	sent := qspaceSent(sp)
	cc := qconnCc(c)
	freed := sentBytes(snAll(sent, nil), 0)
	return qconnWithCc(
		cset(
			c,
			i,
			qspaceWithAckPending(
				qspaceWithPending(
					qspaceWithSent(qspaceWithRx(qspaceWithTx(sp, noKeys()), noKeys()), SnTip{}),
					nil,
				),
				nil,
			),
		),
		qcongWithBif(cc, imax(0, alWrap((qcongBif(cc) - freed)))),
	)
}

// Keep at most n leading ranges.
// local
func takeRanges(rs []struct{ Head int64; Tail int64 }, n int64, acc []struct{ Head int64; Tail int64 }) []struct{ Head int64; Tail int64 } {
	if ((rs == nil) || (n <= 0)) {
		return reverse(acc)
	} else {
		return takeRanges(alTail(rs), alWrap((n - 1)), alCons(alHead(rs), acc))
	}
}

// Insert pn into descending disjoint ranges, merging neighbours; prefix holds ranges already passed.
// local
func rangesAddLoop(rs []struct{ Head int64; Tail int64 }, pn int64, prefix []struct{ Head int64; Tail int64 }) []struct{ Head int64; Tail int64 } {
	if (rs == nil) {
		return append(reverse(prefix), []any{alCons(pn, pn)})
	} else {
		hi := alHead(alHead(rs))
		lo := alTail(alHead(rs))
		if (pn > alWrap((hi + 1))) {
			return append(reverse(prefix), alCons(alCons(pn, pn), rs))
		} else if (pn == alWrap((hi + 1))) {
			return append(reverse(prefix), alCons(alCons(pn, lo), alTail(rs)))
		} else if (pn >= lo) {
			return append(reverse(prefix), rs)
		} else if (pn == alWrap((lo - 1))) {
			rest := alTail(rs)
			if ((!(rest == nil)) && (alHead(alHead(rest)) == alWrap((pn - 1)))) {
				return append(reverse(prefix), alCons(alCons(hi, alTail(alHead(rest))), alTail(rest)))
			} else {
				return append(reverse(prefix), alCons(alCons(hi, pn), rest))
			}
		} else {
			return rangesAddLoop(alTail(rs), pn, alCons(alHead(rs), prefix))
		}
	}
}

// Ranges after the first n (the ones take-ranges drops).
// local
func dropRanges(rs []struct{ Head int64; Tail int64 }, n int64) []struct{ Head int64; Tail int64 } {
	if ((rs == nil) || (n <= 0)) {
		return rs
	} else {
		return dropRanges(alTail(rs), alWrap((n - 1)))
	}
}

// Record pn in the received ranges (keeping the 32 most recent) and raise the replay floor past every
// evicted range so an evicted packet can never be processed again; returns (ranges . floor).
func quicPnWindowAdd(rs []struct{ Head int64; Tail int64 }, floor int64, pn int64) struct{ Head []struct{ Head int64; Tail int64 }; Tail int64 } {
	all := rangesAddLoop(rs, pn, nil)
	gone := dropRanges(all, 32)
	return alCons(takeRanges(all, 32, nil), func() any { if (gone == nil) { return floor }; return imax(floor, alWrap((alHead(alHead(gone)) + 1))) }())
}

// True when pn must be ignored: already received or below the replay floor (RFC 9000 Section 12.3).
func quicPnWindowDup(rs []struct{ Head int64; Tail int64 }, floor int64, pn int64) bool {
	return ((pn < floor) || alTruthy(rangesHas(rs, pn)))
}

// True when pn was already received (duplicate suppression).
// local
func rangesHas(rs []struct{ Head int64; Tail int64 }, pn int64) bool {
	if (rs == nil) {
		return nil
	} else if ((pn <= alHead(alHead(rs))) && (pn >= alTail(alHead(rs)))) {
		return true
	} else {
		return rangesHas(alTail(rs), pn)
	}
}

// True when pn lies in one of the acknowledged ranges.
// local
func inRanges(rs []struct{ Head int64; Tail int64 }, pn int64) bool {
	return rangesHas(rs, pn)
}

// Reassembly outcome: remaining out-of-order chunks (disjoint, all above off), new contiguous offset,
// newly contiguous data, and ok nil when the insert would exceed the chunk-count cap.
type RxIns struct {
	Chunks ChunkTree
	Off int64
	Data []string
	Ok bool
}

func makeRxins(chunks ChunkTree, off int64, data []string, ok bool) RxIns {
	return RxIns{Chunks: chunks, Off: off, Data: data, Ok: ok}
}

// Most out-of-order chunks buffered per stream (legitimate 1000-byte framing of a 256 KiB window
// needs about 262).
// local
func streamChunkCap() int64 {
	return 1024
}

// Most out-of-order CRYPTO chunks buffered per packet number space (a 64 KiB window of 900-byte
// frames needs about 73).
// local
func cryptoChunkCap() int64 {
	return 256
}

// Height of a chunk tree (0 when empty).
// local
func ckHeight(ck ChunkTree) int64 {
	__xar_m := ck
	if __xar_v, ok := __xar_m.(CkNode); ok {
		h := __xar_v.H
		_ = h
		return h
	}
	return 0
}

// Number of chunks in a chunk tree, cached in every node so the chunk-cap check is O(1).
// local
func ckCount(ck ChunkTree) int64 {
	__xar_m := ck
	if __xar_v, ok := __xar_m.(CkNode); ok {
		n := __xar_v.N
		_ = n
		return n
	}
	return 0
}

// Node over two subtrees with its cached height and chunk count.
// local
func ckNode(l ChunkTree, k int64, v string, r ChunkTree) ChunkTree {
	return CkNode{L: l, K: k, V: v, R: r, H: alWrap((1 + imax(ckHeight(l), ckHeight(r)))), N: alWrap((1 + alWrap((ckCount(l) + ckCount(r)))))}
}

// Node over subtrees whose heights differ by at most 2, rotated back into AVL balance.
// local
func ckBalance(l ChunkTree, k int64, v string, r ChunkTree) ChunkTree {
	hl := ckHeight(l)
	hr := ckHeight(r)
	if (hl > alWrap((hr + 1))) {
		__xar_m := l
		if __xar_v, ok := __xar_m.(CkNode); ok {
			ll := __xar_v.L
			_ = ll
			lk := __xar_v.K
			_ = lk
			lv := __xar_v.V
			_ = lv
			lr := __xar_v.R
			_ = lr
			if (ckHeight(ll) >= ckHeight(lr)) {
				return ckNode(ll, lk, lv, ckNode(lr, k, v, r))
			} else {
				__xar_m_2 := lr
				if __xar_v_2, ok := __xar_m_2.(CkNode); ok {
					ml := __xar_v_2.L
					_ = ml
					mk := __xar_v_2.K
					_ = mk
					mv := __xar_v_2.V
					_ = mv
					mr := __xar_v_2.R
					_ = mr
					return ckNode(ckNode(ll, lk, lv, ml), mk, mv, ckNode(mr, k, v, r))
				}
				return ckNode(l, k, v, r)
			}
		}
		return ckNode(l, k, v, r)
	} else if (hr > alWrap((hl + 1))) {
		__xar_m := r
		if __xar_v, ok := __xar_m.(CkNode); ok {
			rl := __xar_v.L
			_ = rl
			rk := __xar_v.K
			_ = rk
			rv := __xar_v.V
			_ = rv
			rr := __xar_v.R
			_ = rr
			if (ckHeight(rr) >= ckHeight(rl)) {
				return ckNode(ckNode(l, k, v, rl), rk, rv, rr)
			} else {
				__xar_m_2 := rl
				if __xar_v_2, ok := __xar_m_2.(CkNode); ok {
					ml := __xar_v_2.L
					_ = ml
					mk := __xar_v_2.K
					_ = mk
					mv := __xar_v_2.V
					_ = mv
					mr := __xar_v_2.R
					_ = mr
					return ckNode(ckNode(l, k, v, ml), mk, mv, ckNode(mr, rk, rv, rr))
				}
				return ckNode(l, k, v, r)
			}
		}
		return ckNode(l, k, v, r)
	} else {
		return ckNode(l, k, v, r)
	}
}

// Insert the chunk v starting at k (replacing a chunk with an equal start).
// local
func ckPut(ck ChunkTree, k int64, v string) ChunkTree {
	__xar_m := ck
	if __xar_v, ok := __xar_m.(CkNode); ok {
		l := __xar_v.L
		_ = l
		k0 := __xar_v.K
		_ = k0
		v0 := __xar_v.V
		_ = v0
		r := __xar_v.R
		_ = r
		if (k < k0) {
			return ckBalance(ckPut(l, k, v), k0, v0, r)
		} else if (k > k0) {
			return ckBalance(l, k0, v0, ckPut(r, k, v))
		} else {
			return ckNode(l, k, v, r)
		}
	}
	return ckNode(CkTip{}, k, v, CkTip{})
}

// Lowest chunk as (start . data), or nil when the tree is empty.
// local
func ckMin(ck ChunkTree) *struct{ Head int64; Tail string } {
	__xar_m := ck
	if __xar_v, ok := __xar_m.(CkNode); ok {
		l := __xar_v.L
		_ = l
		k := __xar_v.K
		_ = k
		v := __xar_v.V
		_ = v
		if (ckCount(l) == 0) {
			return alCons(k, v)
		} else {
			return ckMin(l)
		}
	}
	return nil
}

// Tree without its lowest chunk.
// local
func ckDropMin(ck ChunkTree) ChunkTree {
	__xar_m := ck
	if __xar_v, ok := __xar_m.(CkNode); ok {
		l := __xar_v.L
		_ = l
		k := __xar_v.K
		_ = k
		v := __xar_v.V
		_ = v
		r := __xar_v.R
		_ = r
		if (ckCount(l) == 0) {
			return r
		} else {
			return ckBalance(ckDropMin(l), k, v, r)
		}
	}
	return ck
}

// Chunk with the greatest start at or below x as (start . data), else best.
// local
func ckFloor(ck ChunkTree, x int64, best *struct{ Head int64; Tail string }) *struct{ Head int64; Tail string } {
	__xar_m := ck
	if __xar_v, ok := __xar_m.(CkNode); ok {
		l := __xar_v.L
		_ = l
		k := __xar_v.K
		_ = k
		v := __xar_v.V
		_ = v
		r := __xar_v.R
		_ = r
		if (k == x) {
			return alCons(k, v)
		} else if (k < x) {
			return ckFloor(r, x, alCons(k, v))
		} else {
			return ckFloor(l, x, best)
		}
	}
	return best
}

// Chunks starting in [lo, hi) as (start . data) in ascending start order, prepended to acc.
// local
func ckRange(ck ChunkTree, lo int64, hi int64, acc []struct{ Head int64; Tail string }) []struct{ Head int64; Tail string } {
	__xar_m := ck
	if __xar_v, ok := __xar_m.(CkNode); ok {
		l := __xar_v.L
		_ = l
		k := __xar_v.K
		_ = k
		v := __xar_v.V
		_ = v
		r := __xar_v.R
		_ = r
		acc1 := func() any { if (alWrap((k + 1)) < hi) { return ckRange(r, lo, hi, acc) }; return acc }()
		acc2 := func() any { if ((k >= lo) && (k < hi)) { return alCons(alCons(k, v), acc1) }; return acc1 }()
		if (k > lo) {
			return ckRange(l, lo, hi, acc2)
		} else {
			return acc2
		}
	}
	return acc
}

// Total bytes buffered in a chunk tree.
// local
func ckBytes(ck ChunkTree) int64 {
	__xar_m := ck
	if __xar_v, ok := __xar_m.(CkNode); ok {
		l := __xar_v.L
		_ = l
		v := __xar_v.V
		_ = v
		r := __xar_v.R
		_ = r
		return alWrap((alLen(v) + alWrap((ckBytes(l) + ckBytes(r)))))
	}
	return 0
}

// Maximal sub-ranges of d (placed at off, ending at end) that the ascending buffered chunks cs leave
// uncovered from a onward, prepended to acc.
// local
func gapPieces(d string, off int64, end int64, a int64, cs []struct{ Head int64; Tail string }, acc []struct{ Head int64; Tail string }) []struct{ Head int64; Tail string } {
	if (cs == nil) {
		if (a < end) {
			return alCons(alCons(a, alSub(d, alWrap((a - off)), alWrap((end - off)))), acc)
		} else {
			return acc
		}
	} else {
		k := alHead(alHead(cs))
		acc1 := func() any { if (a < k) { return alCons(alCons(a, alSub(d, alWrap((a - off)), alWrap((k - off)))), acc) }; return acc }()
		return gapPieces(d, off, end, imax(a, alWrap((k + alLen(alTail(alHead(cs)))))), alTail(cs), acc1)
	}
}

// Pieces of d at off that no buffered chunk covers yet. Only the chunk starting at or below off and the
// chunks starting inside the frame can overlap it, so this costs O(log n) plus the overlapped chunks.
// local
func uncoveredPieces(ck ChunkTree, off int64, d string) []struct{ Head int64; Tail string } {
	end := alWrap((off + alLen(d)))
	p := ckFloor(ck, off, nil)
	a := func() any { if (p == nil) { return off }; return imax(off, alWrap((alHead(p) + alLen(alTail(p))))) }()
	return gapPieces(d, off, end, a, ckRange(ck, alWrap((off + 1)), end, nil), nil)
}

// Store disjoint pieces in the chunk tree.
// local
func putPieces(ck ChunkTree, ps []struct{ Head int64; Tail string }) ChunkTree {
	if (ps == nil) {
		return ck
	} else {
		return putPieces(ckPut(ck, alHead(alHead(ps)), alTail(alHead(ps))), alTail(ps))
	}
}

// Drop buffered chunks that start below end (newly covered by contiguous data), lowest first, returning
// (chunks . tail) where tail is the part of the one chunk that may straddle end.
// local
func absorb(ck ChunkTree, end int64, tail string) struct{ Head ChunkTree; Tail string } {
	m := ckMin(ck)
	if (m == nil) {
		return alCons(ck, tail)
	} else {
		k := alHead(m)
		x := alTail(m)
		if (k >= end) {
			return alCons(ck, tail)
		} else {
			return absorb(
				ckDropMin(ck),
				end,
				func() any { if (alWrap((k + alLen(x))) > end) { return alSub(x, alWrap((end - k)), alLen(x)) }; return tail }(),
			)
		}
	}
}

// Pull buffered chunks that start exactly at the contiguous offset rxo (chunks are disjoint and above rxo).
// local
func reasmDrain(ck ChunkTree, rxo int64, acc []string) RxIns {
	m := ckMin(ck)
	if (m == nil) {
		return makeRxins(ck, rxo, reverse(acc), true)
	} else if (!(alHead(m) == rxo)) {
		return makeRxins(ck, rxo, reverse(acc), true)
	} else {
		return reasmDrain(ckDropMin(ck), alWrap((rxo + alLen(alTail(m)))), alCons(alTail(m), acc))
	}
}

// Insert data at off into a reassembly buffer whose contiguous prefix ends at rxo. Overlaps are
// trimmed on insert so buffered bytes never exceed the receive window, and at most cap chunks are
// held (ok nil when an insert would exceed it); empty data is a no-op so it never replaces a
// buffered chunk or spends the chunk cap. The ordered chunk tree keeps every frame, duplicates
// included, at O(log n) plus the chunks it overlaps, never a pass over every buffered chunk.
// local
func reasmInsert(chunks ChunkTree, rxo int64, off int64, d string, cap_2 int64) RxIns {
	end := alWrap((off + alLen(d)))
	if ((alLen(d) == 0) || (end <= rxo)) {
		return makeRxins(chunks, rxo, nil, true)
	} else if (off <= rxo) {
		head := alSub(d, alWrap((rxo - off)), alLen(d))
		ab := absorb(chunks, end, "")
		first := func() any { if (alLen(alTail(ab)) == 0) { return []any{head} }; return []any{alTail(ab), head} }()
		return reasmDrain(alHead(ab), alWrap((end + alLen(alTail(ab)))), first)
	} else {
		ps := uncoveredPieces(chunks, off, d)
		if (ps == nil) {
			return makeRxins(chunks, rxo, nil, true)
		} else if (alWrap((ckCount(chunks) + alLen(ps))) > cap_2) {
			return makeRxins(chunks, rxo, nil, nil)
		} else {
			return makeRxins(putPieces(chunks, ps), rxo, nil, true)
		}
	}
}

// Total length of byte chunks.
// local
func chunksLen(xs []string, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else {
		return chunksLen(alTail(xs), alWrap((acc + alLen(alHead(xs)))))
	}
}

// Prepend xs onto acc in reverse (pushes in-order chunks onto a reversed queue).
// local
func revOnto(xs []string, acc []string) []string {
	if (xs == nil) {
		return acc
	} else {
		return revOnto(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Encode one integer transport parameter.
// local
func tpInt(id int64, v int64) string {
	e := vlq(v)
	return alCat(vlq(id), vlq(alLen(e)), e)
}

// Encode one byte-string transport parameter.
// local
func tpBytes(id int64, b string) string {
	return alCat(vlq(id), vlq(alLen(b)), b)
}

// Our transport parameters (the server also echoes original_destination_connection_id).
// local
func encodeTp(c QConn) string {
	cfg := qconnCfg(c)
	msd := quicconfigMaxStreamData(cfg)
	ms := quicconfigMaxStreams(cfg)
	return alCat(func() any { if alTruthy(qconnClient(c)) { return "" }; return tpBytes(0, qconnOdcid(c)) }(), tpInt(1, quicconfigIdleMs(cfg)), tpInt(3, 1452), tpInt(4, quicconfigMaxData(cfg)), tpInt(5, msd), tpInt(6, msd), tpInt(7, msd), tpInt(8, ms), tpInt(9, ms), tpInt(11, 5), tpBytes(15, qconnScid(c)))
}

// Decode transport parameters into id -> raw value, rejecting duplicates and truncation.
// local
func decodeTp(s string, off int64, acc map[int64]string) *map[int64]string {
	if (off >= alLen(s)) {
		return acc
	} else if (!(alTruthy(vlqOk(s, off, alLen(s))))) {
		return nil
	} else {
		id := vlqAt(s, off)
		rs := decLenbytes(s, alWrap((off + vlqSizeAt(s, off))), alLen(s))
		if ((rs == nil) || alHas(acc, id)) {
			return nil
		} else {
			return decodeTp(s, alTail(rs), alPut(acc, id, alHead(rs)))
		}
	}
}

// Integer transport parameter id, dflt when absent, or -1 when malformed.
// local
func tpGet(m map[int64]string, id int64, dflt int64) int64 {
	if (!(alHas(m, id))) {
		return dflt
	} else {
		raw := alGet(m, id)
		r := quicVlqDecode(raw, 0)
		if ((!(r == nil)) && (alTail(r) == alLen(raw))) {
			return alHead(r)
		} else {
			return -1
		}
	}
}

// Stream-count transport parameter (initial_max_streams_bidi/uni) clamped to max-stream-count, dflt when
// absent, or -1 when malformed or above the RFC 9000 Section 18.2 maximum 2^60.
// local
func tpStreamCount(m map[int64]string, id int64, dflt int64) int64 {
	if (!(alHas(m, id))) {
		return dflt
	} else {
		raw := alGet(m, id)
		r := streamCountAt(raw, 0, alLen(raw))
		if ((!(r == nil)) && (alTail(r) == alLen(raw))) {
			return imin(alHead(r), maxStreamCount())
		} else {
			return -1
		}
	}
}

// Apply and authenticate the peer's transport parameters (RFC 9000 Sections 7.3, 18.2): a client must
// not send server-only parameters (0x00, 0x02, 0x0d, 0x10) and, without Retry, neither side sends 0x10.
// local
func applyPeerTp(c QConn, m map[int64]string) QConn {
	fl := qconnFlow(c)
	idle := tpGet(m, 1, 0)
	udp := tpGet(m, 3, 65527)
	md := tpGet(m, 4, 0)
	bl := tpGet(m, 5, 0)
	br := tpGet(m, 6, 0)
	uni := tpGet(m, 7, 0)
	mb := tpStreamCount(m, 8, 0)
	mu := tpStreamCount(m, 9, 0)
	ade := tpGet(m, 10, 3)
	mad := tpGet(m, 11, 25)
	acl := tpGet(m, 14, 2)
	migBad := (alHas(m, 12) && (!(alLen(alGet(m, 12)) == 0)))
	cidOk := (alHas(m, 15) && alEqual(alGet(m, 15), qconnDcid(c)))
	odcidOk := ((!alTruthy(qconnClient(c))) || (alHas(m, 0) && alEqual(alGet(m, 0), qconnOdcid(c))))
	roleOk := func() any { if alTruthy(qconnClient(c)) { return (!(alHas(m, 16))) }; return (!(alHas(m, 0) || alHas(m, 2) || alHas(m, 13) || alHas(m, 16))) }()
	bad := alOr(
		migBad,
		func() any {
			return ((idle < 0) ||
				(udp < 1200) ||
				(md < 0) ||
				(bl < 0) ||
				(br < 0) ||
				(uni < 0) ||
				(mb < 0) ||
				(mu < 0) ||
				(ade < 0) ||
				(ade > 20) ||
				(mad < 0) ||
				(mad >= 16384) ||
				(acl < 2))
		},
	)
	if (alTruthy(bad) || (!alTruthy(cidOk)) || (!alTruthy(odcidOk)) || (!alTruthy(roleOk))) {
		return fail(c, 8, "transport parameter error")
	} else {
		return qconnWithFlow(
			c,
			qflowWithPeerMaxUni(
				qflowWithPeerMaxBidi(
					qflowWithPeerSdUni(
						qflowWithPeerSdBr(qflowWithPeerSdBl(qflowWithPeerMaxData(fl, md), bl), br),
						uni,
					),
					mb,
				),
				mu,
			),
		)
	}
}

// Frame one handshake message as type, 24-bit length and body.
// local
func hsWrap(mt int64, body string) string {
	return alCat(b1(mt), be24(alLen(body)), body)
}

// TLS 1.3 handshake secrets (hs-secret c-hs s-hs) from the X25519 secret and hello transcript hash.
// local
func hsSecrets(shared string, th string) []string {
	z := zeros(32)
	early := tls.hkdfExtract(z, z)
	hs := tls.hkdfExtract(tls.deriveSecret(early, "derived", ""), shared)
	return []any{
		hs,
		tls.hkdfExpandLabel(hs, "c hs traffic", th, 32),
		tls.hkdfExpandLabel(hs, "s hs traffic", th, 32),
	}
}

// TLS 1.3 application secrets (c-ap . s-ap) from the handshake secret and full transcript hash.
// local
func apSecrets(hs string, th string) struct{ Head string; Tail string } {
	master := tls.hkdfExtract(tls.deriveSecret(hs, "derived", ""), zeros(32))
	return alCons(tls.hkdfExpandLabel(master, "c ap traffic", th, 32), tls.hkdfExpandLabel(master, "s ap traffic", th, 32))
}

// Finished verify_data: HMAC of the transcript hash under the finished key of base.
// local
func finishedMac(base string, th string) string {
	return hmacSha256(tls.hkdfExpandLabel(base, "finished", "", 32), th)
}

// TLS 1.3 CertificateVerify signed content for the server.
// local
func cvContent(th string) string {
	return alCat(repLoop(64, " ", nil), "TLS 1.3, server CertificateVerify", b1(0), th)
}

// Encode ALPN as a one-byte length prefix and the protocol name.
// local
func alpnBytes(alpn string) string {
	return alCat(b1(alLen(alpn)), alpn)
}

// Start the client handshake by queueing the ClientHello in the Initial space.
// local
func clientStart(c QConn) QConn {
	hs := qconnHs(c)
	ch := hsWrap(1, alCat(qhsRandom(hs), qhsPub(hs), alpnBytes(quicconfigAlpn(qconnCfg(c))), encodeTp(c)))
	return queueCrypto(qconnWithHs(c, qhsWithTranscript(hs, ch)), 0, ch)
}

// Client: ServerHello -> X25519 secret, handshake keys.
// local
func cliOnSh(c QConn, body string, raw string) QConn {
	if (!(alLen(body) == 64)) {
		return fail(c, 306, "bad ServerHello")
	} else {
		hs := qconnHs(c)
		shared := tls.x25519Scalarmult(qhsPriv(hs), alSub(body, 32, 64))
		if alEqual(shared, zeros(32)) {
			return fail(c, 303, "degenerate X25519 share")
		} else {
			tr := alCat(qhsTranscript(hs), raw)
			sec := hsSecrets(shared, sha256(tr))
			hs2 := qhsWithStep(
				qhsWithSHs(
					qhsWithCHs(qhsWithHsSecret(qhsWithTranscript(hs, tr), nth(0, sec)), nth(1, sec)),
					nth(2, sec),
				),
				1,
			)
			return installKeys(qconnWithHs(c, hs2), 1, quicDeriveKeys(nth(1, sec)), quicDeriveKeys(nth(2, sec)))
		}
	}
}

// Client: EncryptedExtensions -> ALPN check and peer transport parameters.
// local
func cliOnEe(c QConn, body string, raw string) QConn {
	if ((alLen(body) < 1) || (alWrap((1 + alAt(body, 0))) > alLen(body))) {
		return fail(c, 306, "bad EncryptedExtensions")
	} else {
		al := alAt(body, 0)
		alpn := alSub(body, 1, alWrap((1 + al)))
		tpm := decodeTp(body, alWrap((1 + al)), map[any]any{})
		hs := qconnHs(c)
		if (!(alEqual(alpn, quicconfigAlpn(qconnCfg(c))))) {
			return fail(c, 376, "ALPN mismatch")
		} else if (tpm == nil) {
			return fail(c, 8, "malformed transport parameters")
		} else {
			return qconnWithHs(
				applyPeerTp(c, tpm),
				qhsWithStep(qhsWithTranscript(hs, alCat(qhsTranscript(hs), raw)), 2),
			)
		}
	}
}

// Client: Certificate (raw Ed25519 key) -> pin check.
// local
func cliOnCert(c QConn, body string, raw string) QConn {
	pin := quicconfigPub(qconnCfg(c))
	hs := qconnHs(c)
	if (!(alLen(body) == 32)) {
		return fail(c, 298, "bad certificate")
	} else if ((alLen(pin) > 0) && (!(alEqual(pin, body)))) {
		return fail(c, 298, "server key does not match pin")
	} else {
		return qconnWithHs(
			c,
			qhsWithStep(qhsWithPeerKey(qhsWithTranscript(hs, alCat(qhsTranscript(hs), raw)), body), 3),
		)
	}
}

// Client: CertificateVerify -> Ed25519 proof of possession over the transcript.
// local
func cliOnCv(c QConn, body string, raw string) QConn {
	hs := qconnHs(c)
	th := sha256(qhsTranscript(hs))
	if ((!(alLen(body) == 64)) ||
		(!(alTruthy(tls.ed25519Verify(qhsPeerKey(hs), cvContent(th), body))))) {
		return fail(c, 307, "CertificateVerify failed")
	} else {
		return qconnWithHs(c, qhsWithStep(qhsWithTranscript(hs, alCat(qhsTranscript(hs), raw)), 4))
	}
}

// Client: server Finished -> 1-RTT keys, client Finished, Initial keys discarded after the flush.
// local
func cliOnFin(c QConn, body string, raw string) QConn {
	hs := qconnHs(c)
	expect := finishedMac(qhsSHs(hs), sha256(qhsTranscript(hs)))
	if (!(alTruthy(ctEq(body, expect)))) {
		return fail(c, 307, "server Finished mismatch")
	} else {
		tr := alCat(qhsTranscript(hs), raw)
		th := sha256(tr)
		aps := apSecrets(qhsHsSecret(hs), th)
		cfin := hsWrap(20, finishedMac(qhsCHs(hs), th))
		c1 := queueCrypto(qconnWithHs(c, qhsWithStep(qhsWithTranscript(hs, tr), 5)), 1, cfin)
		c2 := installKeys(c1, 2, quicDeriveKeys(alHead(aps)), quicDeriveKeys(alTail(aps)))
		return qconnWithDiscard(qconnWithState(c2, 1), (qconnDiscard(c2) | 1))
	}
}

// Server: ClientHello -> ServerHello, full server flight, handshake and 1-RTT keys.
// local
func srvOnCh(c QConn, body string, raw string) QConn {
	if ((alLen(body) < 65) || (alWrap((65 + alAt(body, 64))) > alLen(body))) {
		return fail(c, 306, "bad ClientHello")
	} else {
		al := alAt(body, 64)
		alpn := alSub(body, 65, alWrap((65 + al)))
		tpm := decodeTp(body, alWrap((65 + al)), map[any]any{})
		cfg := qconnCfg(c)
		hs := qconnHs(c)
		shared := tls.x25519Scalarmult(qhsPriv(hs), alSub(body, 32, 64))
		if (!(alEqual(alpn, quicconfigAlpn(cfg)))) {
			return fail(c, 376, "ALPN mismatch")
		} else if (tpm == nil) {
			return fail(c, 8, "malformed transport parameters")
		} else if alEqual(shared, zeros(32)) {
			return fail(c, 303, "degenerate X25519 share")
		} else {
			return srvFlight(applyPeerTp(c, tpm), hs, shared, alpn, raw)
		}
	}
}

// Server flight after a valid ClientHello: ServerHello, EncryptedExtensions, Certificate,
// CertificateVerify and Finished with handshake and 1-RTT keys. A connection that already failed
// (rejected transport parameters) is returned untouched so its close goes out in the Initial space.
// local
func srvFlight(c0 QConn, hs QHs, shared string, alpn string, raw string) QConn {
	if alTruthy(connDone(c0)) {
		return c0
	} else {
		cfg := qconnCfg(c0)
		sh := hsWrap(2, alCat(qhsRandom(hs), qhsPub(hs)))
		tr1 := alCat(raw, sh)
		sec := hsSecrets(shared, sha256(tr1))
		ee := hsWrap(8, alCat(alpnBytes(alpn), encodeTp(c0)))
		cert := hsWrap(11, quicconfigPub(cfg))
		tr2 := alCat(tr1, ee, cert)
		cv := hsWrap(15, tls.ed25519Sign(quicconfigSeed(cfg), cvContent(sha256(tr2))))
		tr3 := alCat(tr2, cv)
		sfin := hsWrap(20, finishedMac(nth(2, sec), sha256(tr3)))
		tr4 := alCat(tr3, sfin)
		aps := apSecrets(nth(0, sec), sha256(tr4))
		hs2 := qhsWithStep(
			qhsWithSHs(
				qhsWithCHs(qhsWithHsSecret(qhsWithTranscript(hs, tr4), nth(0, sec)), nth(1, sec)),
				nth(2, sec),
			),
			11,
		)
		c1 := queueCrypto(qconnWithHs(c0, hs2), 0, sh)
		c2 := installKeys(c1, 1, quicDeriveKeys(nth(2, sec)), quicDeriveKeys(nth(1, sec)))
		c3 := queueCrypto(c2, 1, alCat(ee, cert, cv, sfin))
		return installKeys(c3, 2, quicDeriveKeys(alTail(aps)), quicDeriveKeys(alHead(aps)))
	}
}

// Server: client Finished -> established; HANDSHAKE_DONE queued, Handshake keys discarded after the flush.
// local
func srvOnFin(c QConn, body string, raw string) QConn {
	hs := qconnHs(c)
	expect := finishedMac(qhsCHs(hs), sha256(qhsTranscript(hs)))
	if (!(alTruthy(ctEq(body, expect)))) {
		return fail(c, 307, "client Finished mismatch")
	} else {
		c1 := queueFrame(qconnWithHs(c, qhsWithStep(hs, 12)), 2, FHandshakeDone{})
		return qconnWithDiscard(qconnWithState(c1, 1), (qconnDiscard(c1) | 2))
	}
}

// Dispatch one complete handshake message by role, space and expected step.
// local
func hsMsg(c QConn, i int64, mt int64, body string, raw string) QConn {
	step := qhsStep(qconnHs(c))
	cl := qconnClient(c)
	if (alTruthy(cl) && (i == 0) && (mt == 2) && (step == 0)) {
		return cliOnSh(c, body, raw)
	} else if (alTruthy(cl) && (i == 1) && (mt == 8) && (step == 1)) {
		return cliOnEe(c, body, raw)
	} else if (alTruthy(cl) && (i == 1) && (mt == 11) && (step == 2)) {
		return cliOnCert(c, body, raw)
	} else if (alTruthy(cl) && (i == 1) && (mt == 15) && (step == 3)) {
		return cliOnCv(c, body, raw)
	} else if (alTruthy(cl) && (i == 1) && (mt == 20) && (step == 4)) {
		return cliOnFin(c, body, raw)
	} else if ((!alTruthy(cl)) && (i == 0) && (mt == 1) && (step == 10)) {
		return srvOnCh(c, body, raw)
	} else if ((!alTruthy(cl)) && (i == 1) && (mt == 20) && (step == 11)) {
		return srvOnFin(c, body, raw)
	} else {
		return fail(c, 266, "unexpected handshake message")
	}
}

// Parse and dispatch every complete handshake message buffered in space i.
// local
func hsDrive(c QConn, i int64) QConn {
	sp := cspace(c, i)
	buf := qspaceCryptoBuf(sp)
	if ((alLen(buf) < 4) || alTruthy(connDone(c))) {
		return c
	} else {
		mlen := rd24(buf, 1)
		if (mlen > 16384) {
			return fail(c, 306, "handshake message too large")
		} else if (alWrap((4 + mlen)) > alLen(buf)) {
			return c
		} else {
			raw := alSub(buf, 0, alWrap((4 + mlen)))
			c1 := cset(c, i, qspaceWithCryptoBuf(sp, alSub(buf, alWrap((4 + mlen)), alLen(buf))))
			return hsDrive(hsMsg(c1, i, alAt(raw, 0), alSub(raw, 4, alLen(raw)), raw), i)
		}
	}
}

// Reassemble CRYPTO data in space i and run the handshake on any newly contiguous bytes.
// local
func onCrypto(c QConn, i int64, off int64, d string) QConn {
	sp := cspace(c, i)
	rxo := qspaceCryptoRxOff(sp)
	if (off < 0) {
		return fail(c, 7, "negative CRYPTO offset")
	} else if (off > alWrap((alWrap((rxo + 65536)) - alLen(d)))) {
		return fail(c, 13, "CRYPTO buffer exceeded")
	} else if (off <= alWrap((rxo - alLen(d)))) {
		return c
	} else {
		ins := reasmInsert(qspaceCryptoRx(sp), rxo, off, d, cryptoChunkCap())
		if (!alTruthy(rxinsOk(ins))) {
			return fail(c, 13, "too many CRYPTO fragments")
		} else {
			sp2 := qspaceWithCryptoBuf(
				qspaceWithCryptoRxOff(qspaceWithCryptoRx(sp, rxinsChunks(ins)), rxinsOff(ins)),
				bytesConcat(alCons(qspaceCryptoBuf(sp), rxinsData(ins))),
			)
			return hsDrive(cset(c, i, sp2), i)
		}
	}
}

// Height of a sent-packet tree (0 when empty).
// local
func snHeight(st SentTree) int64 {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode); ok {
		h := __xar_v.H
		_ = h
		return h
	}
	return 0
}

// Number of in-flight packets in a sent-packet tree, cached in every node.
// local
func snCount(st SentTree) int64 {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode); ok {
		n := __xar_v.N
		_ = n
		return n
	}
	return 0
}

// Latest send time in a sent-packet tree, cached in every node; never below -1, the empty tree's value.
// local
func snTmax(st SentTree) int64 {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode); ok {
		tm := __xar_v.Tmax
		_ = tm
		return tm
	}
	return -1
}

// Node over two subtrees with its cached height, packet count and latest send time.
// local
func snNode(l SentTree, p QSent, r SentTree) SentTree {
	return SnNode{L: l, P: p, R: r, H: alWrap((1 + imax(snHeight(l), snHeight(r)))), N: alWrap((1 + alWrap((snCount(l) + snCount(r))))), Tmax: imax(qsentTime(p), imax(snTmax(l), snTmax(r)))}
}

// Node over subtrees whose heights differ by at most 2, rotated back into AVL balance.
// local
func snBalance(l SentTree, p QSent, r SentTree) SentTree {
	hl := snHeight(l)
	hr := snHeight(r)
	if (hl > alWrap((hr + 1))) {
		__xar_m := l
		if __xar_v, ok := __xar_m.(SnNode); ok {
			ll := __xar_v.L
			_ = ll
			lp := __xar_v.P
			_ = lp
			lr := __xar_v.R
			_ = lr
			if (snHeight(ll) >= snHeight(lr)) {
				return snNode(ll, lp, snNode(lr, p, r))
			} else {
				__xar_m_2 := lr
				if __xar_v_2, ok := __xar_m_2.(SnNode); ok {
					ml := __xar_v_2.L
					_ = ml
					mp := __xar_v_2.P
					_ = mp
					mr := __xar_v_2.R
					_ = mr
					return snNode(snNode(ll, lp, ml), mp, snNode(mr, p, r))
				}
				return snNode(l, p, r)
			}
		}
		return snNode(l, p, r)
	} else if (hr > alWrap((hl + 1))) {
		__xar_m := r
		if __xar_v, ok := __xar_m.(SnNode); ok {
			rl := __xar_v.L
			_ = rl
			rp := __xar_v.P
			_ = rp
			rr := __xar_v.R
			_ = rr
			if (snHeight(rr) >= snHeight(rl)) {
				return snNode(snNode(l, p, rl), rp, rr)
			} else {
				__xar_m_2 := rl
				if __xar_v_2, ok := __xar_m_2.(SnNode); ok {
					ml := __xar_v_2.L
					_ = ml
					mp := __xar_v_2.P
					_ = mp
					mr := __xar_v_2.R
					_ = mr
					return snNode(snNode(l, p, ml), mp, snNode(mr, rp, rr))
				}
				return snNode(l, p, r)
			}
		}
		return snNode(l, p, r)
	} else {
		return snNode(l, p, r)
	}
}

// Insert packet p (replacing an entry with the same packet number).
// local
func snPut(st SentTree, p QSent) SentTree {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode); ok {
		l := __xar_v.L
		_ = l
		q := __xar_v.P
		_ = q
		r := __xar_v.R
		_ = r
		if (qsentPn(p) < qsentPn(q)) {
			return snBalance(snPut(l, p), q, r)
		} else if (qsentPn(p) > qsentPn(q)) {
			return snBalance(l, q, snPut(r, p))
		} else {
			return snNode(l, p, r)
		}
	}
	return snNode(SnTip{}, p, SnTip{})
}

// In-flight packet pn, or nil.
// local
func snGet(st SentTree, pn int64) *QSent {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode); ok {
		l := __xar_v.L
		_ = l
		q := __xar_v.P
		_ = q
		r := __xar_v.R
		_ = r
		if (pn < qsentPn(q)) {
			return snGet(l, pn)
		} else if (pn > qsentPn(q)) {
			return snGet(r, pn)
		} else {
			return q
		}
	}
	return nil
}

// Oldest (lowest numbered) in-flight packet, or nil when the tree is empty.
// local
func snMin(st SentTree) *QSent {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode); ok {
		l := __xar_v.L
		_ = l
		q := __xar_v.P
		_ = q
		if (snCount(l) == 0) {
			return q
		} else {
			return snMin(l)
		}
	}
	return nil
}

// Tree without its lowest numbered packet.
// local
func snDropMin(st SentTree) SentTree {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode); ok {
		l := __xar_v.L
		_ = l
		q := __xar_v.P
		_ = q
		r := __xar_v.R
		_ = r
		if (snCount(l) == 0) {
			return r
		} else {
			return snBalance(snDropMin(l), q, r)
		}
	}
	return st
}

// Tree without packet pn (unchanged when pn is not in flight).
// local
func snDel(st SentTree, pn int64) SentTree {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode); ok {
		l := __xar_v.L
		_ = l
		q := __xar_v.P
		_ = q
		r := __xar_v.R
		_ = r
		if (pn < qsentPn(q)) {
			return snBalance(snDel(l, pn), q, r)
		} else if (pn > qsentPn(q)) {
			return snBalance(l, q, snDel(r, pn))
		} else {
			m := snMin(r)
			if (m == nil) {
				return l
			} else {
				return snBalance(l, m, snDropMin(r))
			}
		}
	}
	return st
}

// Packets numbered in [lo, hi] in descending packet number order, prepended to acc: O(log n) plus the
// packets returned.
// local
func snRangeDesc(st SentTree, lo int64, hi int64, acc []QSent) []QSent {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode); ok {
		l := __xar_v.L
		_ = l
		q := __xar_v.P
		_ = q
		r := __xar_v.R
		_ = r
		k := qsentPn(q)
		acc1 := func() any { if (k > lo) { return snRangeDesc(l, lo, hi, acc) }; return acc }()
		acc2 := func() any { if ((k >= lo) && (k <= hi)) { return alCons(q, acc1) }; return acc1 }()
		if (k < hi) {
			return snRangeDesc(r, lo, hi, acc2)
		} else {
			return acc2
		}
	}
	return acc
}

// Every in-flight packet in descending packet number order, prepended to acc.
// local
func snAll(st SentTree, acc []QSent) []QSent {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode); ok {
		l := __xar_v.L
		_ = l
		q := __xar_v.P
		_ = q
		r := __xar_v.R
		_ = r
		return snAll(r, alCons(q, snAll(l, acc)))
	}
	return acc
}

// Time-threshold loss delay: 9/8 of the larger RTT estimate, at least 1 ms.
// local
func lossDelay(c QConn) int64 {
	cc := qconnCc(c)
	return imax(1000000, alWrap(alDiv(alWrap((9 * imax(qcongSrtt(cc), qcongLatest(cc)))), 8)))
}

// Probe timeout period for space i, before exponential backoff.
// local
func ptoPeriod(c QConn, i int64) int64 {
	cc := qconnCc(c)
	return alWrap((qcongSrtt(cc) + alWrap((imax(alWrap((4 * qcongRttvar(cc))), 1000000) + func() any { if (i == 2) { return 5000000 }; return 0 }()))))
}

// Fold an RTT sample into the smoothed estimates (RFC 9002 Section 5.3).
// local
func rttUpdate(c QConn, sample int64) QConn {
	cc := qconnCc(c)
	s := imax(sample, 1000)
	return qconnWithCc(
		c,
		func() any {
			if (qcongLatest(cc) == 0) {
				return qcongWithLatest(qcongWithRttvar(qcongWithSrtt(cc, s), alWrap(alDiv(s, 2))), s)
			} else {
				var_ := alWrap((alWrap(alDiv(alWrap((3 * qcongRttvar(cc))), 4)) + alWrap(alDiv(imax(alWrap((qcongSrtt(cc) - s)), alWrap((s - qcongSrtt(cc)))), 4))))
				return qcongWithLatest(
					qcongWithRttvar(
						qcongWithSrtt(cc, alWrap((alWrap(alDiv(alWrap((7 * qcongSrtt(cc))), 8)) + alWrap(alDiv(s, 8))))),
						var_,
					),
					s,
				)
			}
		}(),
	)
}

// NewReno growth for one acknowledged packet: slow start below ssthresh, else congestion avoidance.
// local
func ccOnAck(cc QCong, p QSent) QCong {
	bif := qcongWithBif(cc, imax(0, alWrap((qcongBif(cc) - qsentSize(p)))))
	if (qsentTime(p) <= qcongRecovery(cc)) {
		return bif
	} else if (qcongCwnd(cc) < qcongSsthresh(cc)) {
		return qcongWithCwnd(bif, alWrap((qcongCwnd(cc) + qsentSize(p))))
	} else {
		return qcongWithCwnd(
			bif,
			alWrap((qcongCwnd(cc) + imax(1, alWrap(alDiv(alWrap((1200 * qsentSize(p))), qcongCwnd(cc)))))),
		)
	}
}

// NewReno congestion event: halve the window once per recovery period.
// local
func ccOnLoss(cc QCong, sentTime int64, now int64) QCong {
	if (sentTime <= qcongRecovery(cc)) {
		return cc
	} else {
		half := imax(2400, alWrap(alDiv(qcongCwnd(cc), 2)))
		return qcongWithCwnd(qcongWithSsthresh(qcongWithRecovery(cc, now), half), half)
	}
}

// Keep only frames worth retransmitting (ACK, PADDING, CLOSE and PATH_RESPONSE are regenerated).
// local
func retxFrames(fs []QFrame, acc []QFrame) []QFrame {
	if (fs == nil) {
		return reverse(acc)
	} else {
		f := alHead(fs)
		__xar_m := f
		if _, ok := __xar_m.(FAck); ok {
			return retxFrames(alTail(fs), acc)
		}
		if _, ok := __xar_m.(FPadding); ok {
			return retxFrames(alTail(fs), acc)
		}
		if _, ok := __xar_m.(FConnClose); ok {
			return retxFrames(alTail(fs), acc)
		}
		if _, ok := __xar_m.(FPathResponse); ok {
			return retxFrames(alTail(fs), acc)
		}
		return retxFrames(alTail(fs), alCons(f, acc))
	}
}

// Drop retransmissions of STREAM data for streams that were reset or garbage collected after FIN.
// local
func liveFrames(c QConn, fs []QFrame, acc []QFrame) []QFrame {
	if (fs == nil) {
		return reverse(acc)
	} else {
		f := alHead(fs)
		__xar_m := f
		if __xar_v, ok := __xar_m.(FStream); ok {
			sid := __xar_v.Sid
			_ = sid
			if (alHas(qconnStreams(c), sid) && alTruthy(qstreamTxReset(alGet(qconnStreams(c), sid)))) {
				return liveFrames(c, alTail(fs), acc)
			} else {
				return liveFrames(c, alTail(fs), alCons(f, acc))
			}
		}
		return liveFrames(c, alTail(fs), alCons(f, acc))
	}
}

// Requeue the retransmittable frames of a lost packet ahead of other queued frames in space i.
// local
func requeue(c QConn, i int64, p QSent) QConn {
	fs := liveFrames(c, retxFrames(qsentFrames(p), nil), nil)
	sp := cspace(c, i)
	cnt := qconnCnt(c)
	return qconnWithCnt(
		cset(c, i, qspaceWithPending(sp, append(fs, qspacePending(sp)))),
		qcntWithRetx(cnt, alWrap((qcntRetx(cnt) + alLen(fs)))),
	)
}

// Process each newly acknowledged packet of space i, in descending packet number order.
// local
func ackEach(c QConn, i int64, ps []QSent) QConn {
	if (ps == nil) {
		return c
	} else {
		sp := cspace(c, i)
		p := alHead(ps)
		c1 := cset(c, i, qspaceWithSent(sp, snDel(qspaceSent(sp), qsentPn(p))))
		return ackEach(qconnWithCc(c1, ccOnAck(qconnCc(c1), p)), i, alTail(ps))
	}
}

// True when every range of rs is non-empty and lies strictly below the range before it, as in every
// decoded ACK frame, so no packet number falls in two ranges.
// local
func rangesDescending(rs []struct{ Head int64; Tail int64 }) bool {
	if (rs == nil) {
		return true
	} else {
		return rangesDescLoop(alTail(rs), alHead(rs))
	}
}

// ranges-descending step: prev is the range before rs.
// local
func rangesDescLoop(rs []struct{ Head int64; Tail int64 }, prev struct{ Head int64; Tail int64 }) bool {
	if (alTail(prev) > alHead(prev)) {
		return nil
	} else if (rs == nil) {
		return true
	} else if (alHead(alHead(rs)) >= alTail(prev)) {
		return nil
	} else {
		return rangesDescLoop(alTail(rs), alHead(rs))
	}
}

// In-flight packets of ps (ascending) inside any range of rs, prepended to acc (so in descending order).
// local
func ackedScan(ps []QSent, rs []struct{ Head int64; Tail int64 }, acc []QSent) []QSent {
	if (ps == nil) {
		return acc
	} else {
		return ackedScan(
			alTail(ps),
			rs,
			func() any { if alTruthy(inRanges(rs, qsentPn(alHead(ps)))) { return alCons(alHead(ps), acc) }; return acc }(),
		)
	}
}

// In-flight packets of the ascending disjoint ranges rs, each range prepended to acc in descending order.
// local
func ackedRangesLoop(sent SentTree, rs []struct{ Head int64; Tail int64 }, acc []QSent) []QSent {
	if (rs == nil) {
		return acc
	} else {
		return ackedRangesLoop(
			sent,
			alTail(rs),
			snRangeDesc(sent, alTail(alHead(rs)), alHead(alHead(rs)), acc),
		)
	}
}

// In-flight packets the ACK ranges cover, in descending packet number order. Decoded ranges are disjoint
// and descending, so each costs one O(log n) range query plus the packets it acknowledges, never a pass
// over every packet in flight; any other range list (built only by local callers) is scanned in full.
// local
func ackedPackets(sent SentTree, rs []struct{ Head int64; Tail int64 }) []QSent {
	if alTruthy(rangesDescending(rs)) {
		return ackedRangesLoop(sent, reverse(rs), nil)
	} else {
		return ackedScan(reverse(snAll(sent, nil)), rs, nil)
	}
}

// Packets of ps (in flight, numbered below la, descending) that cross the packet or time threshold, in
// the same order.
// local
func lostPackets(ps []QSent, la int64, cutoff int64, acc []QSent) []QSent {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		return lostPackets(
			alTail(ps),
			la,
			cutoff,
			func() any { if ((alWrap((la - qsentPn(p))) >= 3) || (qsentTime(p) <= cutoff)) { return alCons(p, acc) }; return acc }(),
		)
	}
}

// Declare packets lost: release in-flight bytes, requeue their frames and react once to congestion.
// local
func declareLost(c QConn, i int64, ps []QSent, latest int64, now int64) QConn {
	if (ps == nil) {
		return qconnWithCc(c, ccOnLoss(qconnCc(c), latest, now))
	} else {
		sp := cspace(c, i)
		p := alHead(ps)
		c1 := cset(c, i, qspaceWithSent(sp, snDel(qspaceSent(sp), qsentPn(p))))
		cc := qconnCc(c1)
		cnt := qconnCnt(c1)
		c2 := qconnWithCnt(
			qconnWithCc(c1, qcongWithBif(cc, imax(0, alWrap((qcongBif(cc) - qsentSize(p)))))),
			qcntWithLost(cnt, alWrap((qcntLost(cnt) + 1))),
		)
		return declareLost(requeue(c2, i, p), i, alTail(ps), imax(latest, qsentTime(p)), now)
	}
}

// In-flight packets of space i numbered below its largest acknowledged packet, descending: the only
// candidates for loss and time-threshold deadlines.
// local
func belowLargestAcked(sp QSpace) []QSent {
	return snRangeDesc(qspaceSent(sp), -1, alWrap((qspaceLargestAcked(sp) - 1)), nil)
}

// Run packet- and time-threshold loss detection on space i.
// local
func detectLoss(c QConn, i int64, now int64) QConn {
	sp := cspace(c, i)
	la := qspaceLargestAcked(sp)
	if (la < 0) {
		return c
	} else {
		lost := lostPackets(belowLargestAcked(sp), la, alWrap((now - lossDelay(c))), nil)
		if (lost == nil) {
			return c
		} else {
			return declareLost(c, i, lost, 0, now)
		}
	}
}

// Handle an ACK frame for space i: release acked packets, sample RTT, then detect losses.
// local
func onAck(c QConn, i int64, rs []struct{ Head int64; Tail int64 }, now int64) QConn {
	if (rs == nil) {
		return fail(c, 7, "empty ACK ranges")
	} else {
		return onAckNe(c, i, rs, now)
	}
}

// on-ack body for a non-empty range list.
// local
func onAckNe(c QConn, i int64, rs []struct{ Head int64; Tail int64 }, now int64) QConn {
	sp := cspace(c, i)
	largest := alHead(alHead(rs))
	if (largest >= qspaceNextPn(sp)) {
		return fail(c, 10, "ACK of unsent packet")
	} else {
		sent := qspaceSent(sp)
		acked := ackedPackets(sent, rs)
		if (acked == nil) {
			return c
		} else {
			c1 := ackEach(c, i, acked)
			lp := snGet(sent, largest)
			c2 := func() any { if (lp == nil) { return c1 }; return rttUpdate(c1, alWrap((now - qsentTime(lp)))) }()
			sp2 := cspace(c2, i)
			c3 := cset(c2, i, qspaceWithLargestAcked(sp2, imax(largest, qspaceLargestAcked(sp2))))
			c4 := qconnWithCc(c3, qcongWithPtoCount(qconnCc(c3), 0))
			return detectLoss(c4, i, now)
		}
	}
}

// Earliest non-negative deadline of ps (send time plus delay), else best.
// local
func lossDeadlineLoop(ps []QSent, delay int64, best int64) int64 {
	if (ps == nil) {
		return best
	} else {
		dl := alWrap((qsentTime(alHead(ps)) + delay))
		return lossDeadlineLoop(
			alTail(ps),
			delay,
			func() any { if ((dl >= 0) && ((best < 0) || (dl < best))) { return dl }; return best }(),
		)
	}
}

// Earliest time-threshold loss deadline for space i, or -1.
// local
func lossDeadline(c QConn, i int64) int64 {
	return lossDeadlineLoop(belowLargestAcked(cspace(c, i)), lossDelay(c), -1)
}

// PTO deadline for space i (backoff 2^pto-count), or -1 when nothing is in flight.
// local
func ptoDeadline(c QConn, i int64) int64 {
	sp := cspace(c, i)
	ls := snTmax(qspaceSent(sp))
	if ((ls < 0) || (!alTruthy(keysOk(qspaceTx(sp))))) {
		return -1
	} else {
		return alWrap((ls + alWrap((ptoPeriod(c, i) * alWrap(alShl(1, imin(10, qcongPtoCount(qconnCc(c)))))))))
	}
}

// Minimum of two deadlines where -1 means none.
// local
func dlMin(a int64, b int64) int64 {
	if (a < 0) {
		return b
	} else if (b < 0) {
		return a
	} else if (a < b) {
		return a
	} else {
		return b
	}
}

// Earliest PTO deadline across spaces.
// local
func ptoAny(c QConn) int64 {
	return dlMin(ptoDeadline(c, 0), dlMin(ptoDeadline(c, 1), ptoDeadline(c, 2)))
}

// Requeue the oldest in-flight packet of space i as a probe (counted as lost, without a cwnd cut).
// local
func probeSpace(c QConn, i int64) QConn {
	sp := cspace(c, i)
	p := snMin(qspaceSent(sp))
	if ((p == nil) || (!alTruthy(keysOk(qspaceTx(sp))))) {
		return c
	} else {
		c1 := cset(c, i, qspaceWithSent(sp, snDropMin(qspaceSent(sp))))
		cc := qconnCc(c1)
		return requeue(qconnWithCc(c1, qcongWithBif(cc, imax(0, alWrap((qcongBif(cc) - qsentSize(p)))))), i, p)
	}
}

// PTO expiry: back off and send up to two probe packets that bypass the congestion window.
// local
func onPto(c QConn) QConn {
	c1 := probeSpace(probeSpace(probeSpace(c, 0), 1), 2)
	cc := qconnCc(c1)
	return qconnWithCc(c1, qcongWithProbes(qcongWithPtoCount(cc, alWrap((qcongPtoCount(cc) + 1))), 2))
}

// True when sid was initiated by this endpoint.
// local
func localSid(c QConn, sid int64) bool {
	return ((sid & 1) == func() any { if alTruthy(qconnClient(c)) { return 0 }; return 1 }())
}

// True for unidirectional stream ids.
// local
func uniSid(sid int64) bool {
	return ((sid & 2) == 2)
}

// Replace stream sid.
// local
func putStream(c QConn, st QStream) QConn {
	return qconnWithStreams(c, alPut(qconnStreams(c), qstreamId(st), st))
}

// Append sid to the round-robin send queue unless already present.
// local
func enqueueSend(c QConn, sid int64) QConn {
	if alTruthy(member(sid, qconnSendq(c))) {
		return c
	} else {
		return qconnWithSendq(c, append(qconnSendq(c), []any{sid}))
	}
}

// True when a stream has bytes or a FIN waiting to be sent.
// local
func streamSendable(st QStream) bool {
	return ((!alTruthy(qstreamTxReset(st))) &&
		((alLen(qstreamTxBuf(st)) > 0) ||
			(alTruthy(qstreamTxFin(st)) && (!alTruthy(qstreamTxFinSent(st))))))
}

// Re-enqueue every stream with pending data (after a MAX_DATA credit increase).
// local
func enqueueAll(c QConn, ks []int64) QConn {
	if (ks == nil) {
		return c
	} else {
		return enqueueAll(
			func() any { if alTruthy(streamSendable(alGet(qconnStreams(c), alHead(ks)))) { return enqueueSend(c, alHead(ks)) }; return c }(),
			alTail(ks),
		)
	}
}

// Implicitly open peer streams of one type with indices from..to (RFC 9000 Section 3.2).
// local
func openPeerStreams(c QConn, uni bool, from int64, to_2 int64) QConn {
	if (from > to_2) {
		fl := qconnFlow(c)
		return qconnWithFlow(
			c,
			func() any { if alTruthy(uni) { return qflowWithPeerUniCount(fl, alWrap((to_2 + 1))) }; return qflowWithPeerBidiCount(fl, alWrap((to_2 + 1))) }(),
		)
	} else {
		fl := qconnFlow(c)
		sid := alWrap((alWrap((from * 4)) + alWrap((func() any { if alTruthy(qconnClient(c)) { return 1 }; return 0 }() + func() any { if alTruthy(uni) { return 2 }; return 0 }()))))
		st := newStream(
			sid,
			func() any { if alTruthy(uni) { return 0 }; return qflowPeerSdBl(fl) }(),
			quicconfigMaxStreamData(qconnCfg(c)),
		)
		return openPeerStreams(
			qconnWithNewStreams(putStream(c, st), append(qconnNewStreams(c), []any{sid})),
			uni,
			alWrap((from + 1)),
			to_2,
		)
	}
}

// Garbage collect a stream once both directions are finished; peer streams return MAX_STREAMS credit.
// local
func maybeGc(c QConn, sid int64) QConn {
	if (!(alHas(qconnStreams(c), sid))) {
		return c
	} else {
		st := alGet(qconnStreams(c), sid)
		local := localSid(c, sid)
		uni := uniSid(sid)
		rxDone := alOr(
			alAnd(uni, func() any { return local }),
			func() any {
				return alOr(qstreamFinDelivered(st), func() any { return (qstreamRxReset(st) >= 0) })
			},
		)
		txDone := alOr(
			alAnd(uni, func() any { return (!alTruthy(local)) }),
			func() any {
				return alOr(
					qstreamTxReset(st),
					func() any {
						return alAnd(qstreamTxFinSent(st), func() any { return (alLen(qstreamTxBuf(st)) == 0) })
					},
				)
			},
		)
		if (!(alTruthy(rxDone) && alTruthy(txDone))) {
			return c
		} else {
			c1 := qconnWithNewStreams(
				qconnWithStreams(c, alDel(qconnStreams(c), sid)),
				dropSid(qconnNewStreams(c), sid, nil),
			)
			if alTruthy(local) {
				return c1
			} else {
				return creditStreams(c1, uni)
			}
		}
	}
}

// Remove sid from a pending accept queue, so a collected stream never stays queued and the queue
// stays bounded by the live stream map (itself bounded by MAX_STREAMS).
// local
func dropSid(xs []int64, sid int64, acc []int64) []int64 {
	if (xs == nil) {
		return reverse(acc)
	} else if (alHead(xs) == sid) {
		return dropSid(alTail(xs), sid, acc)
	} else {
		return dropSid(alTail(xs), sid, alCons(alHead(xs), acc))
	}
}

// Count a closed peer stream and raise MAX_STREAMS when half the window has been used.
// local
func creditStreams(c QConn, uni bool) QConn {
	fl := qconnFlow(c)
	w := quicconfigMaxStreams(qconnCfg(c))
	closed := alWrap((1 + func() any { if alTruthy(uni) { return qflowPeerUniClosed(fl) }; return qflowPeerBidiClosed(fl) }()))
	lim := func() any { if alTruthy(uni) { return qflowOurMaxUni(fl) }; return qflowOurMaxBidi(fl) }()
	fl1 := func() any { if alTruthy(uni) { return qflowWithPeerUniClosed(fl, closed) }; return qflowWithPeerBidiClosed(fl, closed) }()
	if (alWrap((lim - closed)) >= imax(1, alWrap(alDiv(w, 2)))) {
		return qconnWithFlow(c, fl1)
	} else {
		nl := alWrap((closed + w))
		return queueFrame(
			qconnWithFlow(
				c,
				func() any { if alTruthy(uni) { return qflowWithOurMaxUni(fl1, nl) }; return qflowWithOurMaxBidi(fl1, nl) }(),
			),
			2,
			FMaxStreams{Bidi: (!alTruthy(uni)), Limit: nl},
		)
	}
}

// Accept STREAM data for an existing stream with flow control and final size checks.
// local
func streamRx(c QConn, sid int64, off int64, d string, fin bool) QConn {
	st := alGet(qconnStreams(c), sid)
	rxfin := qstreamRxFin(st)
	high := qstreamRxHigh(st)
	fl := qconnFlow(c)
	end := func() any { if ((off < 0) || (off > alWrap((qstreamRxMax(st) - alLen(d))))) { return -1 }; return alWrap((off + alLen(d))) }()
	if (off < 0) {
		return fail(c, 7, "negative STREAM offset")
	} else if ((qstreamRxReset(st) >= 0) && (off > alWrap((rxfin - alLen(d))))) {
		return fail(c, 6, "data beyond reset final size")
	} else if ((qstreamRxReset(st) >= 0) && alTruthy(fin) && (!(alWrap((off + alLen(d))) == rxfin))) {
		return fail(c, 6, "final size changed after reset")
	} else if (qstreamRxReset(st) >= 0) {
		return c
	} else if (end < 0) {
		return fail(c, 3, "stream flow control exceeded")
	} else if ((rxfin >= 0) && (end > rxfin)) {
		return fail(c, 6, "data beyond final size")
	} else if (alTruthy(fin) && (rxfin >= 0) && (!(end == rxfin))) {
		return fail(c, 6, "final size changed")
	} else if (alTruthy(fin) && (end < high)) {
		return fail(c, 6, "final size below received data")
	} else {
		delta := imax(0, alWrap((end - high)))
		if (delta > alWrap((qflowRxMaxData(fl) - qflowRxData(fl)))) {
			return fail(c, 3, "connection flow control exceeded")
		} else {
			ins := reasmInsert(qstreamRxChunks(st), qstreamRxOff(st), off, d, streamChunkCap())
			if (!alTruthy(rxinsOk(ins))) {
				return fail(c, 10, "too many out-of-order stream fragments")
			} else {
				new_2 := rxinsData(ins)
				st2 := makeQstream(
					sid,
					qstreamTxBuf(st),
					qstreamTxOff(st),
					qstreamTxFin(st),
					qstreamTxFinSent(st),
					qstreamTxMax(st),
					qstreamTxReset(st),
					rxinsChunks(ins),
					rxinsOff(ins),
					revOnto(new_2, qstreamRxReady(st)),
					alWrap((qstreamRxReadyLen(st) + chunksLen(new_2, 0))),
					func() any { if alTruthy(fin) { return end }; return rxfin }(),
					imax(high, end),
					qstreamRxMax(st),
					qstreamRxRead(st),
					-1,
					qstreamFinDelivered(st),
				)
				return qconnWithFlow(putStream(c, st2), qflowWithRxData(fl, alWrap((qflowRxData(fl) + delta))))
			}
		}
	}
}

// Route a STREAM frame, opening peer streams implicitly and enforcing direction and limits.
// local
func onStream(c QConn, sid int64, off int64, d string, fin bool) QConn {
	local := localSid(c, sid)
	uni := uniSid(sid)
	fl := qconnFlow(c)
	idx := alShr(sid, 2)
	if (alTruthy(local) && alTruthy(uni)) {
		return fail(c, 5, "STREAM on local unidirectional stream")
	} else if alHas(qconnStreams(c), sid) {
		return streamRx(c, sid, off, d, fin)
	} else if alTruthy(local) {
		if (idx < func() any { if alTruthy(uni) { return qflowNextUni(fl) }; return qflowNextBidi(fl) }()) {
			return c
		} else {
			return fail(c, 5, "STREAM on unopened stream")
		}
	} else {
		cnt := func() any { if alTruthy(uni) { return qflowPeerUniCount(fl) }; return qflowPeerBidiCount(fl) }()
		lim := func() any { if alTruthy(uni) { return qflowOurMaxUni(fl) }; return qflowOurMaxBidi(fl) }()
		if (idx < cnt) {
			return c
		} else if (idx >= lim) {
			return fail(c, 4, "stream limit exceeded")
		} else {
			return streamRx(openPeerStreams(c, uni, cnt, idx), sid, off, d, fin)
		}
	}
}

// RESET_STREAM from the peer: validate the final size against the final-size rules and both flow
// control limits (RFC 9000 Sections 4.5, 19.4), drop buffered data, return the discarded bytes as
// connection credit, record the code and collect the stream once both directions are done.
// local
func onReset(c QConn, sid int64, code int64, final int64) QConn {
	if (alTruthy(localSid(c, sid)) && alTruthy(uniSid(sid))) {
		return fail(c, 5, "RESET_STREAM on local unidirectional stream")
	} else if (!(alHas(qconnStreams(c), sid))) {
		uni := uniSid(sid)
		fl := qconnFlow(c)
		idx := alShr(sid, 2)
		cnt := func() any { if alTruthy(uni) { return qflowPeerUniCount(fl) }; return qflowPeerBidiCount(fl) }()
		lim := func() any { if alTruthy(uni) { return qflowOurMaxUni(fl) }; return qflowOurMaxBidi(fl) }()
		if alTruthy(localSid(c, sid)) {
			if (idx < qflowNextBidi(fl)) {
				return c
			} else {
				return fail(c, 5, "RESET_STREAM on unopened stream")
			}
		} else if (idx < cnt) {
			return c
		} else if (idx >= lim) {
			return fail(c, 4, "stream limit exceeded")
		} else {
			return onReset(openPeerStreams(c, uni, cnt, idx), sid, code, final)
		}
	} else {
		st := alGet(qconnStreams(c), sid)
		fl := qconnFlow(c)
		delta := imax(0, alWrap((final - qstreamRxHigh(st))))
		if (qstreamRxReset(st) >= 0) {
			if (final == qstreamRxFin(st)) {
				return c
			} else {
				return fail(c, 6, "reset final size changed")
			}
		} else if (final < qstreamRxHigh(st)) {
			return fail(c, 6, "reset final size below received data")
		} else if ((qstreamRxFin(st) >= 0) && (!(final == qstreamRxFin(st)))) {
			return fail(c, 6, "reset final size changed")
		} else if (final > qstreamRxMax(st)) {
			return fail(c, 3, "reset final size exceeds stream flow control")
		} else if (delta > alWrap((qflowRxMaxData(fl) - qflowRxData(fl)))) {
			return fail(c, 3, "reset final size exceeds connection flow control")
		} else {
			st2 := qstreamWithRxChunks(
				qstreamWithRxReadyLen(
					qstreamWithRxReady(qstreamWithRxFin(qstreamWithRxReset(st, code), final), nil),
					0,
				),
				CkTip{},
			)
			c1 := qconnWithFlow(putStream(c, st2), qflowWithRxData(fl, alWrap((qflowRxData(fl) + delta))))
			c2 := consumeCredit(c1, st2, imax(0, alWrap((final - qstreamRxRead(st)))))
			return maybeGc(c2, sid)
		}
	}
}

// Abandon sending on a stream with RESET_STREAM carrying the bytes already sent as final size.
// local
func resetLocal(c QConn, sid int64, code int64) QConn {
	if (!(alHas(qconnStreams(c), sid))) {
		return c
	} else {
		st := alGet(qconnStreams(c), sid)
		if (alTruthy(qstreamTxReset(st)) || (alTruthy(uniSid(sid)) && (!(alTruthy(localSid(c, sid)))))) {
			return c
		} else {
			return maybeGc(
				queueFrame(
					putStream(c, qstreamWithTxBuf(qstreamWithTxReset(st, true), "")),
					2,
					FResetStream{Sid: sid, Code: code, Final: qstreamTxOff(st)},
				),
				sid,
			)
		}
	}
}

// Apply a MAX_STREAM_DATA credit and wake the stream's sender.
// local
func onMaxStreamData(c QConn, sid int64, n int64) QConn {
	if (!(alHas(qconnStreams(c), sid))) {
		return c
	} else {
		st := alGet(qconnStreams(c), sid)
		if (n <= qstreamTxMax(st)) {
			return c
		} else {
			c1 := putStream(c, qstreamWithTxMax(st, n))
			if alTruthy(streamSendable(st)) {
				return enqueueSend(c1, sid)
			} else {
				return c1
			}
		}
	}
}

// Validate a STOP_SENDING or MAX_STREAM_DATA frame, both about our sending part of sid: a receive-only
// (peer unidirectional) stream or an unopened local stream is STREAM_STATE_ERROR (RFC 9000 Sections
// 19.5 and 19.10), and an unopened peer bidirectional stream is opened implicitly (Section 3.2).
// local
func sendPartFrame(c QConn, sid int64, what string) QConn {
	local := localSid(c, sid)
	uni := uniSid(sid)
	fl := qconnFlow(c)
	idx := alShr(sid, 2)
	if (alTruthy(uni) && (!alTruthy(local))) {
		return fail(c, 5, alCat(what, " on receive-only stream"))
	} else if alHas(qconnStreams(c), sid) {
		return c
	} else if alTruthy(local) {
		if (idx < func() any { if alTruthy(uni) { return qflowNextUni(fl) }; return qflowNextBidi(fl) }()) {
			return c
		} else {
			return fail(c, 5, alCat(what, " on unopened stream"))
		}
	} else if (idx < qflowPeerBidiCount(fl)) {
		return c
	} else if (idx >= qflowOurMaxBidi(fl)) {
		return fail(c, 4, "stream limit exceeded")
	} else {
		return openPeerStreams(c, nil, qflowPeerBidiCount(fl), idx)
	}
}

// Most PATH_RESPONSE frames queued at once; further PATH_CHALLENGEs are dropped until one is sent.
// local
func maxPathResps() int64 {
	return 8
}

// Answer a PATH_CHALLENGE by prepending its PATH_RESPONSE (O(1), sent first) while fewer than
// max-path-resps responses are queued.
// local
func onPathChallenge(c QConn, d string) QConn {
	if (qconnPathResps(c) >= maxPathResps()) {
		return c
	} else {
		sp := cspace(c, 2)
		return qconnWithPathResps(
			cset(c, 2, qspaceWithPending(sp, alCons(FPathResponse{Data: d}, qspacePending(sp)))),
			alWrap((qconnPathResps(c) + 1)),
		)
	}
}

// Number of PATH_RESPONSE frames among fs.
// local
func countPathResps(fs []QFrame, acc int64) int64 {
	if (fs == nil) {
		return acc
	} else {
		return countPathResps(
			alTail(fs),
			func() any {
				__xar_m := alHead(fs)
				if _, ok := __xar_m.(FPathResponse); ok {
					return alWrap((acc + 1))
				}
				return acc
			}(),
		)
	}
}

// Validate DATA_BLOCKED, STREAM_DATA_BLOCKED and STREAMS_BLOCKED (RFC 9000 Sections 19.12..19.14); only the
// stream states of STREAM_DATA_BLOCKED can fail, as STREAMS_BLOCKED counts above 2^60 already fail decoding.
// local
func onBlocked(c QConn, kind int64, sid int64) QConn {
	if ((kind == 20) || (kind == 22) || (kind == 23)) {
		return c
	} else if (kind == 21) {
		local := localSid(c, sid)
		uni := uniSid(sid)
		fl := qconnFlow(c)
		idx := alShr(sid, 2)
		if (alTruthy(local) && alTruthy(uni)) {
			return fail(c, 5, "STREAM_DATA_BLOCKED on send-only stream")
		} else if alHas(qconnStreams(c), sid) {
			return c
		} else if alTruthy(local) {
			if (idx < qflowNextBidi(fl)) {
				return c
			} else {
				return fail(c, 5, "STREAM_DATA_BLOCKED on unopened stream")
			}
		} else {
			cnt := func() any { if alTruthy(uni) { return qflowPeerUniCount(fl) }; return qflowPeerBidiCount(fl) }()
			mlim := func() any { if alTruthy(uni) { return qflowOurMaxUni(fl) }; return qflowOurMaxBidi(fl) }()
			if (idx < cnt) {
				return c
			} else if (idx >= mlim) {
				return fail(c, 4, "stream limit exceeded")
			} else {
				return openPeerStreams(c, uni, cnt, idx)
			}
		}
	} else {
		return c
	}
}

// Process an application-space-only frame.
// local
func onAppFrame(c QConn, f QFrame) QConn {
	__xar_m := f
	if __xar_v, ok := __xar_m.(FStream); ok {
		sid := __xar_v.Sid
		_ = sid
		off := __xar_v.Off
		_ = off
		d := __xar_v.Data
		_ = d
		fin := __xar_v.Fin
		_ = fin
		return onStream(c, sid, off, d, fin)
	}
	if __xar_v, ok := __xar_m.(FResetStream); ok {
		sid := __xar_v.Sid
		_ = sid
		code := __xar_v.Code
		_ = code
		final := __xar_v.Final
		_ = final
		return onReset(c, sid, code, final)
	}
	if __xar_v, ok := __xar_m.(FStopSending); ok {
		sid := __xar_v.Sid
		_ = sid
		code := __xar_v.Code
		_ = code
		c1 := sendPartFrame(c, sid, "STOP_SENDING")
		if alTruthy(connDone(c1)) {
			return c1
		} else {
			return resetLocal(c1, sid, code)
		}
	}
	if __xar_v, ok := __xar_m.(FMaxData); ok {
		n := __xar_v.Limit
		_ = n
		fl := qconnFlow(c)
		if (n <= qflowPeerMaxData(fl)) {
			return c
		} else {
			return enqueueAll(qconnWithFlow(c, qflowWithPeerMaxData(fl, n)), mapKeys(qconnStreams(c)))
		}
	}
	if __xar_v, ok := __xar_m.(FMaxStreamData); ok {
		sid := __xar_v.Sid
		_ = sid
		n := __xar_v.Limit
		_ = n
		c1 := sendPartFrame(c, sid, "MAX_STREAM_DATA")
		if alTruthy(connDone(c1)) {
			return c1
		} else {
			return onMaxStreamData(c1, sid, n)
		}
	}
	if __xar_v, ok := __xar_m.(FMaxStreams); ok {
		bidi := __xar_v.Bidi
		_ = bidi
		n := __xar_v.Limit
		_ = n
		fl := qconnFlow(c)
		lim := imin(n, maxStreamCount())
		return qconnWithFlow(
			c,
			func() any { if alTruthy(bidi) { return qflowWithPeerMaxBidi(fl, imax(lim, qflowPeerMaxBidi(fl))) }; return qflowWithPeerMaxUni(fl, imax(lim, qflowPeerMaxUni(fl))) }(),
		)
	}
	if __xar_v, ok := __xar_m.(FBlocked); ok {
		kind := __xar_v.Kind
		_ = kind
		sid := __xar_v.Sid
		_ = sid
		return onBlocked(c, kind, sid)
	}
	if __xar_v, ok := __xar_m.(FPathChallenge); ok {
		d := __xar_v.Data
		_ = d
		return onPathChallenge(c, d)
	}
	if _, ok := __xar_m.(FNewToken); ok {
		if alTruthy(qconnClient(c)) {
			return c
		} else {
			return fail(c, 10, "NEW_TOKEN from client")
		}
	}
	if _, ok := __xar_m.(FHandshakeDone); ok {
		if alTruthy(qconnClient(c)) {
			return qconnWithDiscard(c, (qconnDiscard(c) | 2))
		} else {
			return fail(c, 10, "HANDSHAKE_DONE from client")
		}
	}
	return c
}

// Process one frame from space i.
// local
func onFrame(c QConn, i int64, f QFrame, now int64) QConn {
	__xar_m := f
	if _, ok := __xar_m.(FPadding); ok {
		return c
	}
	if _, ok := __xar_m.(FPing); ok {
		return c
	}
	if __xar_v, ok := __xar_m.(FAck); ok {
		rs := __xar_v.Ranges
		_ = rs
		return onAck(c, i, rs, now)
	}
	if __xar_v, ok := __xar_m.(FCrypto); ok {
		off := __xar_v.Off
		_ = off
		d := __xar_v.Data
		_ = d
		return onCrypto(c, i, off, d)
	}
	if __xar_v, ok := __xar_m.(FConnClose); ok {
		app := __xar_v.App
		_ = app
		code := __xar_v.Code
		_ = code
		if (alTruthy(app) && (i < 2)) {
			return fail(c, 10, "application CONNECTION_CLOSE in handshake space")
		} else {
			return qconnWithPeerCode(qconnWithState(c, 3), code)
		}
	}
	if (i < 2) {
		return fail(c, 10, "frame not permitted in handshake space")
	} else {
		return onAppFrame(c, f)
	}
}

// Process frames in order until an error or close.
// local
func framesLoop(c QConn, i int64, fs []QFrame, now int64) QConn {
	if ((fs == nil) || alTruthy(connDone(c))) {
		return c
	} else {
		return framesLoop(onFrame(c, i, alHead(fs), now), i, alTail(fs), now)
	}
}

// Record an authenticated packet and process its frames; a server treats an authenticated Handshake
// packet as client address validation (RFC 9000 Section 8.1). Set reserved bits are PROTOCOL_VIOLATION
// and a duplicate is only re-acknowledged when it is ack-eliciting and not below the replay floor.
// local
func acceptPacket(c QConn, i int64, h QHdr, up QPacket, now int64) QConn {
	sp := cspace(c, i)
	pn := qpacketPn(up)
	fs := quicDecodeFrames(qpacketPayload(up))
	if alTruthy(reservedSet(qhdrLong(h), qpacketFirst(up))) {
		return fail(c, 10, "reserved header bits set")
	} else if alTruthy(quicPnWindowDup(qspaceRxRanges(sp), qspaceRxFloor(sp), pn)) {
		if ((pn >= qspaceRxFloor(sp)) && (!(fs == nil)) && alTruthy(framesEliciting(fs))) {
			return cset(c, i, qspaceWithAckPending(sp, true))
		} else {
			return c
		}
	} else if (fs == nil) {
		return fail(c, 7, "frame encoding error")
	} else {
		win := quicPnWindowAdd(qspaceRxRanges(sp), qspaceRxFloor(sp), pn)
		sp2 := qspaceWithAckPending(
			qspaceWithLargestRx(
				qspaceWithRxFloor(qspaceWithRxRanges(sp, alHead(win)), alTail(win)),
				imax(pn, qspaceLargestRx(sp)),
			),
			alOr(qspaceAckPending(sp), func() any { return framesEliciting(fs) }),
		)
		c1 := cset(c, i, sp2)
		c2 := func() any { if (alTruthy(qconnClient(c1)) && (i < 2) && alEqual(qconnDcid(c1), qconnOdcid(c1))) { return qconnWithDcid(c1, qhdrScid(h)) }; return c1 }()
		cnt := qconnCnt(c2)
		c3 := qconnWithLastRx(qconnWithCnt(c2, qcntWithRecv(cnt, alWrap((qcntRecv(cnt) + 1)))), now)
		c3v := func() any { if (i == 1) { return qconnWithValidated(c3, true) }; return c3 }()
		c4 := framesLoop(c3v, i, fs, now)
		if ((!alTruthy(qconnClient(c4))) && (i == 1) && alTruthy(keysOk(qspaceTx(qconnSp0(c4))))) {
			return discardSpace(c4, 0)
		} else {
			return c4
		}
	}
}

// Decrypt and process one packet (pkt starts at the packet; h parsed from it); a client drops server
// Initials with a non-empty token (RFC 9000 Section 17.2.2).
// local
func onPacket(c QConn, pkt string, h QHdr, now int64) QConn {
	i := func() any {
		if (!alTruthy(qhdrLong(h))) {
			return 2
		} else if (qhdrPtype(h) == 0) {
			return 0
		} else if (qhdrPtype(h) == 2) {
			return 1
		} else {
			return -1
		}
	}()
	dcid := qhdrDcid(h)
	dcidOk := (alEqual(dcid, qconnScid(c)) ||
		((!alTruthy(qconnClient(c))) && (i < 2) && alEqual(dcid, qconnOdcid(c))))
	if ((i < 0) ||
		(!alTruthy(dcidOk)) ||
		(alTruthy(qconnClient(c)) && (i == 0) && (alLen(qhdrToken(h)) > 0))) {
		return c
	} else {
		sp := cspace(c, i)
		if ((i == 2) && (!alTruthy(qconnClient(c))) && (qconnState(c) == 0)) {
			if (alLen(qconnEarly(c)) < 16) {
				return qconnWithEarly(c, append(qconnEarly(c), []any{pkt}))
			} else {
				return c
			}
		} else if alTruthy(keysOk(qspaceRx(sp))) {
			up := unprotectAny(pkt, h, qspaceRx(sp), qspaceLargestRx(sp))
			if (up == nil) {
				return c
			} else {
				return acceptPacket(c, i, h, up, now)
			}
		} else {
			return c
		}
	}
}

// Server: 1-RTT packets that arrived before the handshake completed.
// local
func replayEarly(c QConn, xs []string, now int64) QConn {
	if ((xs == nil) || alTruthy(connDone(c))) {
		return c
	} else {
		h := quicParseHeader(alHead(xs), 8)
		return replayEarly(
			func() any { if (h == nil) { return c }; return onPacket(c, alHead(xs), h, now) }(),
			alTail(xs),
			now,
		)
	}
}

// Process every coalesced packet in a datagram; a packet that would not advance strictly past its
// packet number offset (or past the datagram) ends processing, so the loop always terminates.
// local
func pktLoop(c QConn, d string, now int64) QConn {
	if ((alLen(d) == 0) || alTruthy(connDone(c))) {
		return c
	} else {
		h := quicParseHeader(d, 8)
		if (h == nil) {
			return c
		} else {
			end := qhdrEnd(h)
			if ((end <= qhdrPnoff(h)) || (end <= 0) || (end > alLen(d))) {
				return c
			} else {
				return pktLoop(onPacket(c, alSub(d, 0, end), h, now), alSub(d, end, alLen(d)), now)
			}
		}
	}
}

// Entry point for a datagram from the network; closing connections answer with CONNECTION_CLOSE.
// local
func onDgram(c QConn, d string, ip string, port int64, now int64) QConn {
	if (!(alEqual(ip, qconnIp(c)) && (port == qconnPort(c)))) {
		return c
	} else if (qconnState(c) == 2) {
		c1 := qconnWithRxBytes(c, alWrap((qconnRxBytes(c) + alLen(d))))
		if (qconnCloseResends(c1) < 3) {
			return qconnWithCloseDue(c1, true)
		} else {
			return c1
		}
	} else if (qconnState(c) == 3) {
		return c
	} else {
		c1 := pktLoop(qconnWithRxBytes(c, alWrap((qconnRxBytes(c) + alLen(d)))), d, now)
		if ((qconnState(c1) == 1) && (!alTruthy(qconnClient(c1))) && (!(qconnEarly(c1) == nil))) {
			return replayEarly(qconnWithEarly(c1, nil), qconnEarly(c1), now)
		} else {
			return c1
		}
	}
}

// Sum (buffered-bytes chunk-count contiguous-offset) over the streams in ks.
// local
func streamTotals(c QConn, ks []int64, b int64, n int64, off int64) []int64 {
	if (ks == nil) {
		return []any{b, n, off}
	} else {
		st := alGet(qconnStreams(c), alHead(ks))
		ch := qstreamRxChunks(st)
		return streamTotals(
			c,
			alTail(ks),
			alWrap((b + ckBytes(ch))),
			alWrap((n + ckCount(ch))),
			alWrap((off + qstreamRxOff(st))),
		)
	}
}

// Test hook: process frames as the payload of one packet in space i of a fresh connection (space 2
// starts established) and report (err-code close-space streams rx-data buffered-bytes chunks
// contiguous-offset accept-queue app-pending rx-max-data), the buffered/chunk/offset fields totalled over every
// stream plus the CRYPTO buffer of space i; accept-queue is the number of peer streams awaiting accept,
// app-pending the number of frames queued in the application space and rx-max-data the connection receive limit.
func quicDebugFrames(cfg QuicConfig, client bool, i int64, fs []QFrame) []int64 {
	c0 := newConn(
		client,
		-1,
		"",
		0,
		"peerscid",
		"ourscid1",
		"origdcid",
		cfg,
		sha256("acr_quic debug"),
		0,
		nil,
	)
	c := framesLoop(func() any { if (i == 2) { return qconnWithState(c0, 1) }; return c0 }(), i, fs, 0)
	sp := cspace(c, i)
	cr := qspaceCryptoRx(sp)
	tot := streamTotals(c, mapKeys(qconnStreams(c)), 0, 0, 0)
	return []any{
		qconnErrCode(c),
		closeSpace(c),
		alLen(qconnStreams(c)),
		qflowRxData(qconnFlow(c)),
		alWrap((nth(0, tot) + ckBytes(cr))),
		alWrap((nth(1, tot) + ckCount(cr))),
		alWrap((nth(2, tot) + qspaceCryptoRxOff(sp))),
		alLen(qconnNewStreams(c)),
		alLen(qspacePending(qconnSp2(c))),
		qflowRxMaxData(qconnFlow(c)),
	}
}

// Feed datagrams into conn (from its peer address) one at a time, recording (err-code ack-pending recv)
// after each and clearing ack-pending as a flush would.
// local
func debugDgramsLoop(c QConn, i int64, ds []string, acc [][]int64) [][]int64 {
	if (ds == nil) {
		return reverse(acc)
	} else {
		c1 := onDgram(c, alHead(ds), qconnIp(c), qconnPort(c), 0)
		sp := cspace(c1, i)
		return debugDgramsLoop(
			cset(c1, i, qspaceWithAckPending(sp, nil)),
			i,
			alTail(ds),
			alCons([]any{
				qconnErrCode(c1),
				func() any { if alTruthy(qspaceAckPending(sp)) { return 1 }; return 0 }(),
				qcntRecv(qconnCnt(c1)),
			}, acc),
		)
	}
}

// Test hook: run raw datagrams through the receive path of a fresh connection (scid "ourscid1",
// original DCID "origdcid", Initial keys only) and report (err-code ack-pending recv-count) of space i
// after each datagram.
func quicDebugDgrams(cfg QuicConfig, client bool, i int64, ds []string) [][]int64 {
	return debugDgramsLoop(
		newConn(
			client,
			-1,
			"",
			0,
			"peerscid",
			"ourscid1",
			"origdcid",
			cfg,
			sha256("acr_quic debug"),
			0,
			nil,
		),
		i,
		ds,
		nil,
	)
}

// Packets pn, pn+step, ... below hi added to st: packet pn has 1000 + 50 * (pn mod 5) bytes, was sent at
// time 10 + pn and carries MAX_DATA pn.
// local
func debugSent(pn int64, hi int64, step int64, st SentTree) SentTree {
	if (pn >= hi) {
		return st
	} else {
		return debugSent(
			alWrap((pn + step)),
			hi,
			step,
			snPut(
				st,
				makeQsent(
					pn,
					alWrap((10 + pn)),
					alWrap((1000 + alWrap((50 * alMod(pn, 5))))),
					[]any{FMaxData{Limit: pn}},
				),
			),
		)
	}
}

// Sum of the packet numbers of ps.
// local
func pnSum(ps []QSent, acc int64) int64 {
	if (ps == nil) {
		return acc
	} else {
		return pnSum(alTail(ps), alWrap((acc + qsentPn(alHead(ps)))))
	}
}

// Order-sensitive digest of queued MAX_DATA frames: the sum of (position + 1) * limit.
// local
func pendingDigest(fs []QFrame, i int64, acc int64) int64 {
	if (fs == nil) {
		return acc
	} else {
		return pendingDigest(
			alTail(fs),
			alWrap((i + 1)),
			func() any {
				__xar_m := alHead(fs)
				if __xar_v, ok := __xar_m.(FMaxData); ok {
					v := __xar_v.Limit
					_ = v
					return alWrap((acc + alWrap((alWrap((i + 1)) * v))))
				}
				return acc
			}(),
		)
	}
}

// Run k PTO expiries.
// local
func debugPtos(c QConn, k int64) QConn {
	if (k <= 0) {
		return c
	} else {
		return debugPtos(onPto(c), alWrap((k - 1)))
	}
}

// Test hook: an established connection with application keys whose application space has packets 0,
// step, 2*step, ... below n in flight (see debug-sent; the next packet number is n) processes frames as
// the payload of one packet at time now, then runs ptos PTO expiries. Reports (err-code in-flight
// bytes-in-flight largest-acked cwnd lost queued-frames pn-sum loss-deadline pto-deadline queued-digest)
// of that space, pn-sum being the sum of the packet numbers still in flight.
func quicDebugAcks(cfg QuicConfig, n int64, step int64, fs []QFrame, now int64, ptos int64) []int64 {
	k := quicDeriveKeys(sha256("acr_quic debug acks"))
	c0 := installKeys(
		qconnWithState(
			newConn(
				nil,
				-1,
				"",
				0,
				"peerscid",
				"ourscid1",
				"origdcid",
				cfg,
				sha256("acr_quic debug"),
				0,
				nil,
			),
			1,
		),
		2,
		k,
		k,
	)
	sp := cspace(c0, 2)
	sent := debugSent(0, n, imax(step, 1), SnTip{})
	c1 := qconnWithCc(
		cset(c0, 2, qspaceWithNextPn(qspaceWithSent(sp, sent), n)),
		qcongWithBif(qconnCc(c0), sentBytes(snAll(sent, nil), 0)),
	)
	c := debugPtos(framesLoop(c1, 2, fs, now), ptos)
	sp2 := cspace(c, 2)
	left := snAll(qspaceSent(sp2), nil)
	return []any{
		qconnErrCode(c),
		alLen(left),
		qcongBif(qconnCc(c)),
		qspaceLargestAcked(sp2),
		qcongCwnd(qconnCc(c)),
		qcntLost(qconnCnt(c)),
		alLen(qspacePending(sp2)),
		pnSum(left, 0),
		lossDeadline(c, 2),
		ptoDeadline(c, 2),
		pendingDigest(qspacePending(sp2), 0, 0),
	}
}

// ACK frame for the received ranges of a space.
// local
func makeAck(sp QSpace) QFrame {
	return FAck{Delay: 0, Ranges: takeRanges(qspaceRxRanges(sp), 16, nil)}
}

// Take queued frames in order while they fit in room bytes; returns (taken-reversed . rest).
// local
func takePending(fs []QFrame, room int64, acc []QFrame) struct{ Head []QFrame; Tail []QFrame } {
	if (fs == nil) {
		return alCons(acc, nil)
	} else {
		n := alLen(quicEncodeFrame(alHead(fs)))
		if (n > room) {
			return alCons(acc, fs)
		} else {
			return takePending(alTail(fs), alWrap((room - n)), alCons(alHead(fs), acc))
		}
	}
}

// Fill room bytes with STREAM frames round-robin across streams, honouring stream and connection
// credit; flow-blocked streams leave the queue until a MAX_DATA or MAX_STREAM_DATA arrives.
// local
func fillStreams(c QConn, room int64, acc []QFrame, tries int64) struct{ Head QConn; Tail []QFrame } {
	q := qconnSendq(c)
	if ((q == nil) || (room < 48) || (tries > 64)) {
		return alCons(c, acc)
	} else {
		sid := alHead(q)
		rest := alTail(q)
		if (!(alHas(qconnStreams(c), sid))) {
			return fillStreams(qconnWithSendq(c, rest), room, acc, tries)
		} else {
			st := alGet(qconnStreams(c), sid)
			fl := qconnFlow(c)
			buf := qstreamTxBuf(st)
			blen := alLen(buf)
			off := qstreamTxOff(st)
			hdr := alWrap((3 + alWrap((quicVlqLen(sid) + quicVlqLen(off)))))
			credit := imin(alWrap((qstreamTxMax(st) - off)), alWrap((qflowPeerMaxData(fl) - qflowTxData(fl))))
			n := imax(0, imin(imin(blen, credit), imin(1000, alWrap((room - hdr)))))
			finNow := alAnd(
				qstreamTxFin(st),
				func() any {
					return ((!alTruthy(qstreamTxFinSent(st))) && (n == blen))
				},
			)
			if (alTruthy(qstreamTxReset(st)) || ((n == 0) && (!alTruthy(finNow)))) {
				return fillStreams(qconnWithSendq(c, rest), room, acc, alWrap((tries + 1)))
			} else {
				st2 := qstreamWithTxFinSent(
					qstreamWithTxOff(qstreamWithTxBuf(st, alSub(buf, n, blen)), alWrap((off + n))),
					alOr(qstreamTxFinSent(st), func() any { return finNow }),
				)
				more := streamSendable(st2)
				c1 := qconnWithFlow(
					qconnWithSendq(
						putStream(c, st2),
						func() any { if alTruthy(more) { return append(rest, []any{sid}) }; return rest }(),
					),
					qflowWithTxData(fl, alWrap((qflowTxData(fl) + n))),
				)
				c2 := func() any { if alTruthy(finNow) { return maybeGc(c1, sid) }; return c1 }()
				return fillStreams(
					c2,
					alWrap((room - alWrap((hdr + n)))),
					alCons(FStream{Sid: sid, Off: off, Data: alSub(buf, 0, n), Fin: finNow}, acc),
					tries,
				)
			}
		}
	}
}

// Choose the frames of the next packet in space i: ACK first, then queued frames, then stream data,
// with ack-eliciting content limited by the congestion window unless PTO probes are owed.
// local
func nextPacket(c QConn, i int64) struct{ Head QConn; Tail []QFrame } {
	sp := cspace(c, i)
	cc := qconnCc(c)
	ack := func() any { if alTruthy(qspaceAckPending(sp)) { return []any{makeAck(sp)} }; return nil }()
	room := alWrap((func() any { if (i == 2) { return 1140 }; return 1080 }() - func() any { if (ack == nil) { return 0 }; return alLen(quicEncodeFrame(alHead(ack))) }()))
	can := ((qcongProbes(cc) > 0) || (alWrap((qcongBif(cc) + 1200)) <= qcongCwnd(cc)))
	sp1 := qspaceWithAckPending(sp, nil)
	if (!alTruthy(can)) {
		return alCons(cset(c, i, sp1), ack)
	} else {
		tp := takePending(qspacePending(sp1), room, nil)
		taken := alHead(tp)
		used := alLen(quicEncodeFrames(taken))
		c0 := cset(c, i, qspaceWithPending(sp1, alTail(tp)))
		c1 := qconnWithPathResps(c0, imax(0, alWrap((qconnPathResps(c0) - countPathResps(taken, 0)))))
		if ((i == 2) && (qconnState(c) == 1)) {
			fr := fillStreams(c1, alWrap((room - used)), nil, 0)
			return alCons(alHead(fr), append(ack, reverse(taken), reverse(alTail(fr))))
		} else {
			return alCons(c1, append(ack, reverse(taken)))
		}
	}
}

// Protect frames as the next packet of space i and transmit it (unless simulated loss drops it).
// local
// !caps: !io
func sendPacket(c QConn, i int64, fs []QFrame, now int64) QConn {
	sp := cspace(c, i)
	pn := qspaceNextPn(sp)
	la := qspaceLargestAcked(sp)
	elic := framesEliciting(fs)
	raw := quicEncodeFrames(fs)
	payload := func() any { if (i == 0) { return padMin(raw, 1162) }; return raw }()
	pkt := func() any {
		if (i == 2) {
			return quicProtectShort(qconnDcid(c), pn, la, payload, qspaceTx(sp))
		} else {
			return quicProtectLong(
				func() any { if (i == 0) { return 0 }; return 2 }(),
				qconnDcid(c),
				qconnScid(c),
				"",
				pn,
				la,
				payload,
				qspaceTx(sp),
			)
		}
	}()
	cnt := qconnCnt(c)
	app := alAnd((i == 2), func() any { return elic })
	every := quicconfigDropEvery(qconnCfg(c))
	drop := alAnd(
		app,
		func() any {
			return ((every > 0) && (alMod(qcntAppElic(cnt), every) == alWrap((every - 1))))
		},
	)
	_s := func() any { if alTruthy(drop) { return nil }; return acr_net.acrUdpSendToOpt(qconnFd(c), qconnIp(c), qconnPort(c), pkt, 0) }()
	cc := qconnCc(c)
	sp2 := qspaceWithNextPn(
		func() any { if alTruthy(elic) { return qspaceWithSent(sp, snPut(qspaceSent(sp), makeQsent(pn, now, alLen(pkt), fs))) }; return sp }(),
		alWrap((pn + 1)),
	)
	cc2 := func() any {
		if alTruthy(elic) {
			return qcongWithProbes(
				qcongWithBif(cc, alWrap((qcongBif(cc) + alLen(pkt)))),
				imax(0, alWrap((qcongProbes(cc) - 1))),
			)
		} else {
			return cc
		}
	}()
	cnt2 := qcntWithDropped(
		qcntWithAppElic(
			qcntWithSent(cnt, alWrap((qcntSent(cnt) + 1))),
			alWrap((qcntAppElic(cnt) + func() any { if alTruthy(app) { return 1 }; return 0 }())),
		),
		alWrap((qcntDropped(cnt) + func() any { if alTruthy(drop) { return 1 }; return 0 }())),
	)
	return addTx(qconnWithCnt(qconnWithCc(cset(c, i, sp2), cc2), cnt2), alLen(pkt))
}

// Largest protected packet the send path builds (padded Initial with a 20-byte DCID), used to keep
// the anti-amplification check conservative.
// local
func maxPkt() int64 {
	return 1300
}

// Send packets in space i until nothing remains, the congestion window is full or the
// anti-amplification budget could be exceeded by one more packet.
// local
// !caps: !io
func flushSpace(c QConn, i int64, now int64, n int64) QConn {
	if ((n >= 256) ||
		(!(alTruthy(keysOk(qspaceTx(cspace(c, i)))))) ||
		(!(alTruthy(ampOk(c, maxPkt()))))) {
		return c
	} else {
		r := nextPacket(c, i)
		fs := alTail(r)
		if (fs == nil) {
			return alHead(r)
		} else {
			return flushSpace(sendPacket(alHead(r), i, fs, now), i, now, alWrap((n + 1)))
		}
	}
}

// Discard the spaces flagged by the handshake once their final ACKs went out.
// local
func applyDiscards(c QConn) QConn {
	d := qconnDiscard(c)
	c1 := func() any { if ((d & 1) == 1) { return discardSpace(c, 0) }; return c }()
	c2 := func() any { if ((d & 2) == 2) { return discardSpace(c1, 1) }; return c1 }()
	return qconnWithDiscard(c2, 0)
}

// Transmit everything that is ready in all spaces; closing connections only repeat their close.
// local
// !caps: !io
func flush(c QConn, now int64) QConn {
	if (qconnState(c) == 3) {
		return c
	} else if (qconnState(c) == 2) {
		if (!alTruthy(qconnCloseDue(c))) {
			return c
		} else if (!(alTruthy(ampOk(c, alLen(qconnCloseDgram(c)))))) {
			return qconnWithCloseDue(c, nil)
		} else {
			acr_net.acrUdpSendToOpt(qconnFd(c), qconnIp(c), qconnPort(c), qconnCloseDgram(c), 0)
			return addTx(
				qconnWithCloseResends(qconnWithCloseDue(c, nil), alWrap((qconnCloseResends(c) + 1))),
				alLen(qconnCloseDgram(c)),
			)
		}
	} else {
		return applyDiscards(flushSpace(flushSpace(flushSpace(c, 0, now, 0), 1, now, 0), 2, now, 0))
	}
}

// Highest space with send keys, preferring 1-RTT for application closes.
// local
func closeSpace(c QConn) int64 {
	if alTruthy(keysOk(qspaceTx(qconnSp2(c)))) {
		if (qconnState(c) == 1) {
			return 2
		} else if alTruthy(keysOk(qspaceTx(qconnSp1(c)))) {
			return 1
		} else {
			return 2
		}
	} else if alTruthy(keysOk(qspaceTx(qconnSp1(c)))) {
		return 1
	} else if alTruthy(keysOk(qspaceTx(qconnSp0(c)))) {
		return 0
	} else {
		return -1
	}
}

// Send CONNECTION_CLOSE immediately and enter the closing state; application errors are sent as
// APPLICATION_ERROR (0x0c) outside 1-RTT (RFC 9000 Section 10.2.3).
// local
// !caps: !io
func localClose(c QConn, app bool, code int64, reason string, now int64) QConn {
	i := closeSpace(c)
	f := func() any { if (alTruthy(app) && (i == 2)) { return FConnClose{App: true, Code: code, Ftype: 0, Reason: reason} }; return FConnClose{App: nil, Code: func() any { if alTruthy(app) { return 12 }; return code }(), Ftype: 0, Reason: reason} }()
	sp := func() any { if (i < 0) { return cspace(c, 0) }; return cspace(c, i) }()
	pn := qspaceNextPn(sp)
	la := qspaceLargestAcked(sp)
	payload := func() any { if (i == 0) { return padMin(quicEncodeFrame(f), 1162) }; return quicEncodeFrame(f) }()
	pkt := func() any {
		if (i < 0) {
			return ""
		} else if (i == 2) {
			return quicProtectShort(qconnDcid(c), pn, la, payload, qspaceTx(sp))
		} else {
			return quicProtectLong(
				func() any { if (i == 0) { return 0 }; return 2 }(),
				qconnDcid(c),
				qconnScid(c),
				"",
				pn,
				la,
				payload,
				qspaceTx(sp),
			)
		}
	}()
	sendable := alAnd((alLen(pkt) > 0), func() any { return ampOk(c, alLen(pkt)) })
	_s := func() any { if alTruthy(sendable) { return acr_net.acrUdpSendToOpt(qconnFd(c), qconnIp(c), qconnPort(c), pkt, 0) }; return nil }()
	return addTx(
		qconnWithLocalCode(qconnWithCloseDgram(qconnWithState(c, 2), pkt), code),
		func() any { if alTruthy(sendable) { return alLen(pkt) }; return 0 }(),
	)
}

// Result of a read attempt: status 0 nothing yet, 1 data/FIN delivered, 2 error.
type RdRes struct {
	C QConn
	Status int64
	Data string
	Fin bool
}

func makeRdres(c QConn, status int64, data string, fin bool) RdRes {
	return RdRes{C: c, Status: status, Data: data, Fin: fin}
}

// Receive limit consumed + w, capped at the varint ceiling 2^60-1 instead of wrapping past it.
// local
func windowEnd(consumed int64, w int64) int64 {
	if (w > alWrap((vlqCeiling() - consumed))) {
		return vlqCeiling()
	} else {
		return alWrap((consumed + w))
	}
}

// Raise the stream and connection receive windows after the application consumed n bytes; a window already at the
// varint ceiling stays there without queueing another MAX_STREAM_DATA or MAX_DATA frame.
// local
func consumeCredit(c QConn, st QStream, n int64) QConn {
	w := quicconfigMaxStreamData(qconnCfg(c))
	cw := quicconfigMaxData(qconnCfg(c))
	read := alWrap((qstreamRxRead(st) + n))
	smax := windowEnd(read, w)
	bump := ((qstreamRxFin(st) < 0) &&
		(alWrap((qstreamRxMax(st) - read)) < imax(1, alWrap(alDiv(w, 2)))) &&
		(smax > qstreamRxMax(st)))
	st2 := qstreamWithRxMax(
		qstreamWithRxRead(st, read),
		func() any { if alTruthy(bump) { return smax }; return qstreamRxMax(st) }(),
	)
	c1 := func() any { if alTruthy(bump) { return queueFrame(putStream(c, st2), 2, FMaxStreamData{Sid: qstreamId(st), Limit: smax}) }; return putStream(c, st2) }()
	fl := qconnFlow(c1)
	tot := alWrap((qflowRxRead(fl) + n))
	cmax := windowEnd(tot, cw)
	cbump := ((alWrap((qflowRxMaxData(fl) - tot)) < imax(1, alWrap(alDiv(cw, 2)))) &&
		(cmax > qflowRxMaxData(fl)))
	fl2 := qflowWithRxMaxData(
		qflowWithRxRead(fl, tot),
		func() any { if alTruthy(cbump) { return cmax }; return qflowRxMaxData(fl) }(),
	)
	if alTruthy(cbump) {
		return queueFrame(qconnWithFlow(c1, fl2), 2, FMaxData{Limit: cmax})
	} else {
		return qconnWithFlow(c1, fl2)
	}
}

// Deliver everything readable on stream sid.
// local
func readReady(c QConn, sid int64) RdRes {
	if (!(alHas(qconnStreams(c), sid))) {
		return makeRdres(c, 2, "", nil)
	} else {
		st := alGet(qconnStreams(c), sid)
		fin := ((qstreamRxFin(st) >= 0) && (qstreamRxOff(st) == qstreamRxFin(st)))
		if (qstreamRxReset(st) >= 0) {
			return makeRdres(c, 2, "", nil)
		} else if (qstreamRxReadyLen(st) > 0) {
			n := qstreamRxReadyLen(st)
			data := bytesConcat(reverse(qstreamRxReady(st)))
			st2 := qstreamWithFinDelivered(qstreamWithRxReadyLen(qstreamWithRxReady(st, nil), 0), fin)
			c1 := consumeCredit(c, st2, n)
			return makeRdres(
				func() any { if alTruthy(fin) { return maybeGc(c1, sid) }; return c1 }(),
				1,
				data,
				fin,
			)
		} else if alTruthy(fin) {
			return makeRdres(maybeGc(putStream(c, qstreamWithFinDelivered(st, true)), sid), 1, "", true)
		} else if (qconnState(c) >= 2) {
			return makeRdres(c, 2, "", nil)
		} else if (alTruthy(localSid(c, sid)) && alTruthy(uniSid(sid))) {
			return makeRdres(c, 2, "", nil)
		} else {
			return makeRdres(c, 0, "", nil)
		}
	}
}

// Answer or keep pending stream reads.
// local
// !caps: !actors
func serviceReads(c QConn, ps []QPend, keep []QPend, now int64) QConn {
	if (ps == nil) {
		return qconnWithReads(c, reverse(keep))
	} else {
		p := alHead(ps)
		r := readReady(c, qpendSid(p))
		st := rdresStatus(r)
		if (st == 1) {
			send(qpendReply(p), QRData{Tag: qpendTag(p), Data: rdresData(r), Fin: rdresFin(r), Ok: true})
			return serviceReads(rdresC(r), alTail(ps), keep, now)
		} else if (st == 2) {
			send(qpendReply(p), QRData{Tag: qpendTag(p), Data: "", Fin: nil, Ok: nil})
			return serviceReads(rdresC(r), alTail(ps), keep, now)
		} else if (qpendDeadline(p) <= now) {
			send(qpendReply(p), QRData{Tag: qpendTag(p), Data: "", Fin: nil, Ok: true})
			return serviceReads(rdresC(r), alTail(ps), keep, now)
		} else {
			return serviceReads(rdresC(r), alTail(ps), alCons(p, keep), now)
		}
	}
}

// Hand newly opened peer streams to waiting accept-stream calls.
// local
// !caps: !actors
func serviceAccepts(c QConn, ps []QPend, keep []QPend, now int64) QConn {
	if (ps == nil) {
		return qconnWithAccepts(c, reverse(keep))
	} else {
		p := alHead(ps)
		ns := qconnNewStreams(c)
		if (!(ns == nil)) {
			send(qpendReply(p), QRInt{Tag: qpendTag(p), V: alHead(ns)})
			return serviceAccepts(qconnWithNewStreams(c, alTail(ns)), alTail(ps), keep, now)
		} else if ((qconnState(c) >= 2) || (qpendDeadline(p) <= now)) {
			send(qpendReply(p), QRInt{Tag: qpendTag(p), V: -1})
			return serviceAccepts(c, alTail(ps), keep, now)
		} else {
			return serviceAccepts(c, alTail(ps), alCons(p, keep), now)
		}
	}
}

// Answer handshake completion waiters.
// local
// !caps: !actors
func serviceReadys(c QConn, ps []QPend, keep []QPend, now int64) QConn {
	if (ps == nil) {
		return qconnWithReadys(c, reverse(keep))
	} else {
		p := alHead(ps)
		if (qconnState(c) == 1) {
			send(qpendReply(p), QRBool{Tag: qpendTag(p), Ok: true})
			return serviceReadys(c, alTail(ps), keep, now)
		} else if ((qconnState(c) >= 2) || (qpendDeadline(p) <= now)) {
			send(qpendReply(p), QRBool{Tag: qpendTag(p), Ok: nil})
			return serviceReadys(c, alTail(ps), keep, now)
		} else {
			return serviceReadys(c, alTail(ps), alCons(p, keep), now)
		}
	}
}

// Answer every kind of pending call.
// local
// !caps: !actors
func service(c QConn, now int64) QConn {
	c1 := serviceReads(c, qconnReads(c), nil, now)
	c2 := serviceAccepts(c1, qconnAccepts(c1), nil, now)
	return serviceReadys(c2, qconnReadys(c2), nil, now)
}

// True when every byte queued on every stream was sent and acknowledged.
// local
func allAcked(c QConn) bool {
	return ((qconnSendq(c) == nil) &&
		(qspacePending(qconnSp2(c)) == nil) &&
		(snCount(qspaceSent(qconnSp2(c))) == 0))
}

// Number of open streams.
// local
func streamCount(c QConn) int64 {
	return alLen(mapKeys(qconnStreams(c)))
}

// Snapshot connection statistics.
// local
func statsOf(c QConn) QuicStats {
	cc := qconnCc(c)
	cnt := qconnCnt(c)
	return makeQuicstats(
		qconnState(c),
		qcongCwnd(cc),
		imin(qcongSsthresh(cc), 1000000000),
		qcongBif(cc),
		qcntSent(cnt),
		qcntRecv(cnt),
		qcntLost(cnt),
		qcntRetx(cnt),
		qcntDropped(cnt),
		alWrap(alDiv(qcongSrtt(cc), 1000)),
		qconnPeerCode(c),
		qconnLocalCode(c),
		streamCount(c),
	)
}

// Open a local stream if the peer's stream limit allows; returns (conn . sid or -1).
// local
func apiOpen(c QConn, bidi bool) struct{ Head QConn; Tail int64 } {
	fl := qconnFlow(c)
	n := func() any { if alTruthy(bidi) { return qflowNextBidi(fl) }; return qflowNextUni(fl) }()
	lim := func() any { if alTruthy(bidi) { return qflowPeerMaxBidi(fl) }; return qflowPeerMaxUni(fl) }()
	sid := alWrap((alWrap((n * 4)) + alWrap((func() any { if alTruthy(qconnClient(c)) { return 0 }; return 1 }() + func() any { if alTruthy(bidi) { return 0 }; return 2 }()))))
	if ((!(qconnState(c) == 1)) || (n >= lim)) {
		return alCons(c, -1)
	} else {
		st := newStream(
			sid,
			func() any { if alTruthy(bidi) { return qflowPeerSdBr(fl) }; return qflowPeerSdUni(fl) }(),
			func() any { if alTruthy(bidi) { return quicconfigMaxStreamData(qconnCfg(c)) }; return 0 }(),
		)
		return alCons(qconnWithFlow(
			putStream(c, st),
			func() any { if alTruthy(bidi) { return qflowWithNextBidi(fl, alWrap((n + 1))) }; return qflowWithNextUni(fl, alWrap((n + 1))) }(),
		), sid)
	}
}

// Buffer application data (and FIN) on a stream we may send on.
// local
func apiSend(c QConn, sid int64, data string, fin bool) struct{ Head QConn; Tail bool } {
	if ((!(alHas(qconnStreams(c), sid))) || (!(qconnState(c) == 1))) {
		return alCons(c, nil)
	} else {
		st := alGet(qconnStreams(c), sid)
		if (alTruthy(qstreamTxFin(st)) ||
			alTruthy(qstreamTxReset(st)) ||
			(alTruthy(uniSid(sid)) && (!(alTruthy(localSid(c, sid)))))) {
			return alCons(c, nil)
		} else {
			return alCons(enqueueSend(
				putStream(c, qstreamWithTxFin(qstreamWithTxBuf(st, alCat(qstreamTxBuf(st), data)), fin)),
				sid,
			), true)
		}
	}
}

// Absolute deadline tmo milliseconds after now.
// local
func deadlineAfter(now int64, tmo int64) int64 {
	return alWrap((now + alWrap((imax(0, tmo) * 1000000))))
}

// Earliest pending-call deadline.
// local
func pendDeadline(ps []QPend, best int64) int64 {
	if (ps == nil) {
		return best
	} else {
		return pendDeadline(alTail(ps), dlMin(best, qpendDeadline(alHead(ps))))
	}
}

// Next timer deadline: loss, PTO, call deadlines, idle and handshake timeouts, close drain and linger.
// local
func nextDeadline(c QConn) int64 {
	calls := pendDeadline(qconnReads(c), pendDeadline(qconnAccepts(c), pendDeadline(qconnReadys(c), -1)))
	cr := qconnCloseReq(c)
	crd := func() any { if (cr == nil) { return -1 }; return qpendDeadline(cr) }()
	if (qconnState(c) >= 2) {
		return dlMin(calls, qconnLinger(c))
	} else {
		return dlMin(
			dlMin(calls, crd),
			dlMin(
				func() any { if (alTruthy(qconnClient(c)) || (!(qconnState(c) == 0))) { return -1 }; return alWrap((qconnBorn(c) + hsTimeoutNs(c))) }(),
				dlMin(
					alWrap((qconnLastRx(c) + alWrap((quicconfigIdleMs(qconnCfg(c)) * 1000000)))),
					dlMin(ptoAny(c), dlMin(lossDeadline(c, 0), dlMin(lossDeadline(c, 1), lossDeadline(c, 2)))),
				),
			),
		)
	}
}

// Timer expiry: time-threshold losses, PTO probes, idle timeout and the server handshake timeout.
// local
func onTimer(c QConn, now int64) QConn {
	if (qconnState(c) >= 2) {
		return c
	} else {
		c1 := detectLoss(detectLoss(detectLoss(c, 0, now), 1, now), 2, now)
		pto := ptoAny(c1)
		c2 := func() any { if ((pto >= 0) && (pto <= now)) { return onPto(c1) }; return c1 }()
		if ((alWrap((now - qconnLastRx(c2))) >= alWrap((quicconfigIdleMs(qconnCfg(c2)) * 1000000))) ||
			((!alTruthy(qconnClient(c2))) &&
				(qconnState(c2) == 0) &&
				(alWrap((now - qconnBorn(c2))) >= hsTimeoutNs(c2)))) {
			return qconnWithState(c2, 3)
		} else {
			return c2
		}
	}
}

// Fail pending reads that can no longer complete and close requests once the connection closed.
// local
// !caps: !actors
func finishCloseReq(c QConn) QConn {
	cr := qconnCloseReq(c)
	if (cr == nil) {
		return c
	} else {
		send(qpendReply(cr), QRBool{Tag: qpendTag(cr), Ok: true})
		return qconnWithCloseReq(c, nil)
	}
}

// Apply fatal errors and graceful close requests, notify the endpoint and set the linger deadline
// (1 s for server connections sharing the listener socket, 3 s for clients owning their socket).
// local
// !caps: (!io !actors)
func checkClose(c QConn, now int64) QConn {
	cr := qconnCloseReq(c)
	c1 := func() any {
		if ((qconnErrCode(c) >= 0) && (qconnState(c) < 2)) {
			return localClose(c, nil, qconnErrCode(c), qconnErrReason(c), now)
		} else if ((!(cr == nil)) &&
			(qconnState(c) < 2) &&
			((qconnState(c) == 0) || alTruthy(allAcked(c)) || (qpendDeadline(cr) <= now))) {
			return localClose(c, true, qconnCloseCode(c), qconnCloseReason(c), now)
		} else {
			return c
		}
	}()
	done := (qconnState(c1) >= 2)
	c2 := func() any { if alTruthy(done) { return finishCloseReq(c1) }; return c1 }()
	ep := qconnEndpoint(c2)
	if (alTruthy(done) && (qconnLinger(c2) == 0)) {
		if (ep == nil) {
			_ = nil
		} else {
			send(
				ep,
				QConnDown{Cids: func() any { if (qconnState(c2) == 2) { return []any{qconnOdcid(c2)} }; return []any{qconnScid(c2), qconnOdcid(c2)} }()},
			)
		}
		return qconnWithLinger(
			c2,
			alWrap((now + func() any { if alTruthy(qconnClient(c2)) { return 3000000000 }; return 1000000000 }())),
		)
	} else {
		return c2
	}
}

// Tell the endpoint a server connection is ready to be accepted (once).
// local
// !caps: !actors
func announce(c QConn) QConn {
	ep := qconnEndpoint(c)
	if (alTruthy(qconnAnnounced(c)) || (!(qconnState(c) == 1)) || (ep == nil)) {
		return c
	} else {
		send(ep, QConnUp{Conn: self()})
		return qconnWithAnnounced(c, true)
	}
}

// Absorb further queued datagrams before flushing so one flush acknowledges a burst.
// local
// !caps: (!io !actors)
func drainDgrams(c QConn, n int64) QConn {
	if (n >= 32) {
		return c
	} else {
		__xar_msg := alRecvTimeout(0) // recv-match
		if __xar_msg == nil {
			return c
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(QDgram); ok {
				d := __xar_v.Data
				_ = d
				ip := __xar_v.Ip
				_ = ip
				port := __xar_v.Port
				_ = port
				return drainDgrams(onDgram(c, d, ip, port, sysTimeNs()), alWrap((n + 1)))
			}
			panic("non-exhaustive")
		}
	}
}

// Answer every pending call before the connection actor exits (client sockets are closed by
// client-actor once its reader has stopped).
// local
// !caps: (!io !actors)
func connExit(c QConn) AlSym {
	service(c, alWrap((sysTimeNs() + 1000000000000000)))
	return alSym("closed")
}

// After any event: close handling, transmission, call servicing, then wait for the next event.
// local
// !caps: (!io !actors)
func connStep(c QConn) AlSym {
	now := sysTimeNs()
	c1 := checkClose(c, now)
	c2 := announce(flush(c1, now))
	c3 := service(c2, now)
	if ((qconnState(c3) >= 2) && (qconnLinger(c3) > 0) && (now >= qconnLinger(c3))) {
		return connExit(c3)
	} else {
		return connLoop(c3)
	}
}

// Connection actor event loop (tail-recursive recv-match); now only sizes the wait, and every arm
// reads the clock again after waking so receive times, RTT samples and call deadlines stay live.
// local
// !caps: (!io !actors)
func connLoop(c QConn) AlSym {
	now := sysTimeNs()
	dl := nextDeadline(c)
	ms := func() any { if (dl < 0) { return 60000 }; return imax(0, imin(60000, alWrap(alDiv(alWrap((alWrap((dl - now)) + 999999)), 1000000)))) }()
	__xar_msg := alRecvTimeout(ms) // recv-match
	if __xar_msg == nil {
		return connStep(onTimer(c, sysTimeNs()))
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(QDgram); ok {
			d := __xar_v.Data
			_ = d
			ip := __xar_v.Ip
			_ = ip
			port := __xar_v.Port
			_ = port
			return connStep(drainDgrams(onDgram(c, d, ip, port, sysTimeNs()), 0))
		}
		if __xar_v, ok := __xar_m.(QOpen); ok {
			reply := __xar_v.Reply
			_ = reply
			tag := __xar_v.Tag
			_ = tag
			bidi := __xar_v.Bidi
			_ = bidi
			r := apiOpen(c, bidi)
			send(reply, QRInt{Tag: tag, V: alTail(r)})
			return connStep(alHead(r))
		}
		if __xar_v, ok := __xar_m.(QSend); ok {
			reply := __xar_v.Reply
			_ = reply
			tag := __xar_v.Tag
			_ = tag
			sid := __xar_v.Sid
			_ = sid
			data := __xar_v.Data
			_ = data
			fin := __xar_v.Fin
			_ = fin
			r := apiSend(c, sid, data, fin)
			send(reply, QRBool{Tag: tag, Ok: alTail(r)})
			return connStep(alHead(r))
		}
		if __xar_v, ok := __xar_m.(QRecv); ok {
			reply := __xar_v.Reply
			_ = reply
			tag := __xar_v.Tag
			_ = tag
			sid := __xar_v.Sid
			_ = sid
			tmo := __xar_v.Tmo
			_ = tmo
			return connStep(
				qconnWithReads(
					c,
					append(qconnReads(c), []any{makeQpend(reply, tag, sid, deadlineAfter(sysTimeNs(), tmo))}),
				),
			)
		}
		if __xar_v, ok := __xar_m.(QReset); ok {
			reply := __xar_v.Reply
			_ = reply
			tag := __xar_v.Tag
			_ = tag
			sid := __xar_v.Sid
			_ = sid
			code := __xar_v.Code
			_ = code
			ok := ((qconnState(c) == 1) &&
				alHas(qconnStreams(c), sid) &&
				(!(alTruthy(uniSid(sid)) && (!(alTruthy(localSid(c, sid)))))))
			send(reply, QRBool{Tag: tag, Ok: ok})
			return connStep(func() any { if alTruthy(ok) { return resetLocal(c, sid, code) }; return c }())
		}
		if __xar_v, ok := __xar_m.(QAcceptStream); ok {
			reply := __xar_v.Reply
			_ = reply
			tag := __xar_v.Tag
			_ = tag
			tmo := __xar_v.Tmo
			_ = tmo
			return connStep(
				qconnWithAccepts(
					c,
					append(qconnAccepts(c), []any{makeQpend(reply, tag, -1, deadlineAfter(sysTimeNs(), tmo))}),
				),
			)
		}
		if __xar_v, ok := __xar_m.(QWaitReady); ok {
			reply := __xar_v.Reply
			_ = reply
			tag := __xar_v.Tag
			_ = tag
			tmo := __xar_v.Tmo
			_ = tmo
			return connStep(
				qconnWithReadys(
					c,
					append(qconnReadys(c), []any{makeQpend(reply, tag, -1, deadlineAfter(sysTimeNs(), tmo))}),
				),
			)
		}
		if __xar_v, ok := __xar_m.(QClose); ok {
			reply := __xar_v.Reply
			_ = reply
			tag := __xar_v.Tag
			_ = tag
			code := __xar_v.Code
			_ = code
			reason := __xar_v.Reason
			_ = reason
			if ((qconnState(c) >= 2) || (!(qconnCloseReq(c) == nil))) {
				send(reply, QRBool{Tag: tag, Ok: true})
				return connStep(c)
			} else {
				return connStep(
					qconnWithCloseReason(
						qconnWithCloseCode(
							qconnWithCloseReq(c, makeQpend(reply, tag, -1, deadlineAfter(sysTimeNs(), 2000))),
							code,
						),
						reason,
					),
				)
			}
		}
		if __xar_v, ok := __xar_m.(QInfo); ok {
			reply := __xar_v.Reply
			_ = reply
			tag := __xar_v.Tag
			_ = tag
			send(reply, QRInfo{Tag: tag, Info: statsOf(c)})
			return connLoop(c)
		}
		return connLoop(c)
	}
}

// Forward datagrams from the UDP socket to target until the owner exits or kills the reader.
// local
// !caps: (!io !actors)
func readerLoop(fd int64, target AlPid[QMsg]) AlSym {
	r := acr_net.acrUdpRecvFromOpt(fd, 4096, 100)
	if (r == nil) {
		_ = nil
	} else {
		send(target, QDgram{Data: alHead(r), Ip: alHead(alTail(r)), Port: alHead(alTail(alTail(r)))})
	}
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return readerLoop(fd, target)
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			return alSym("owner-down")
		}
		panic("non-exhaustive")
	}
}

// Reader actor entry: monitor the owner so the reader never outlives it.
// local
// !caps: (!io !actors)
func readerStart(fd int64, target AlPid[QMsg]) AlSym {
	monitor(target)
	return readerLoop(fd, target)
}

// Kill a monitored socket reader and wait for its :DOWN notice, re-sending the kill up to tries
// times (2 s each); true only once the exit is confirmed, so callers close the socket only then.
// local
// !caps: (!io !actors)
func stopReader(rd AlPid[QMsg], tries int64) bool {
	if (tries <= 0) {
		return nil
	} else {
		sup.exitActor(rd, alSym("kill"))
		__xar_msg := alRecvTimeout(2000) // recv-match
		if __xar_msg == nil {
			return stopReader(rd, alWrap((tries - 1)))
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				if alEqual(p, rd) {
					return true
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Close fd only after the reader's exit is confirmed; an unconfirmed reader leaks the socket
// rather than risk it reading a reused descriptor.
// local
// !caps: (!io !actors)
func closeAfterReader(rd AlPid[QMsg], fd int64) bool {
	if alTruthy(stopReader(rd, 10)) {
		acr_net.acrUdpClose(fd)
		return true
	} else {
		panic("non-exhaustive")
	}
}

// Client connection actor: own the UDP socket and reader, run the connection, then stop the reader
// before closing the socket.
// local
// !caps: (!io !actors)
func clientActor(fd int64, ip string, port int64, cfg QuicConfig, seed string) AlSym {
	me := self()
	rd := spawn(
		func() any {
			return readerStart(fd, me)
		},
		nil,
	)
	_m := monitor(rd)
	dcid := alSub(seedBytes(seed, "dcid"), 0, 8)
	scid := alSub(seedBytes(seed, "scid"), 0, 8)
	c := newConn(true, fd, ip, port, dcid, scid, dcid, cfg, seed, sysTimeNs(), nil)
	r := connStep(clientStart(c))
	closeAfterReader(rd, fd)
	return r
}

// Server connection actor: created by the endpoint for a new client Initial.
// local
// !caps: (!io !actors)
func serverActor(fd int64, ip string, port int64, peerScid string, odcid string, scid string, cfg QuicConfig, seed string, ep AlPid[QMsg]) AlSym {
	return connLoop(newConn(nil, fd, ip, port, peerScid, scid, odcid, cfg, seed, sysTimeNs(), ep))
}

// Listener state: socket, routing table DCID -> connection, monitored live server connection actors,
// accept queue and waiters.
type QEp struct {
	Fd int64
	Port int64
	Cfg QuicConfig
	Conns map[string]AlPid[QMsg]
	Live map[AlPid[QMsg]]int64
	Ready []AlPid[QMsg]
	Waiters []QPend
	Stopping *QPend
	Kills int64
}

func makeQep(fd int64, port int64, cfg QuicConfig, conns map[string]AlPid[QMsg], live map[AlPid[QMsg]]int64, ready []AlPid[QMsg], waiters []QPend, stopping *QPend, kills int64) QEp {
	return QEp{Fd: fd, Port: port, Cfg: cfg, Conns: conns, Live: live, Ready: ready, Waiters: waiters, Stopping: stopping, Kills: kills}
}

// Most concurrently live server connections per listener.
// local
func maxServerConns() int64 {
	return 512
}

// True when any frame is a CRYPTO frame.
// local
func hasCrypto(fs []QFrame) bool {
	if (fs == nil) {
		return nil
	} else {
		__xar_m := alHead(fs)
		if _, ok := __xar_m.(FCrypto); ok {
			return true
		}
		return hasCrypto(alTail(fs))
	}
}

// True when a new connection's first packet authenticates under the Initial keys of its DCID and
// carries CRYPTO data; checked before any actor or routing entry exists for the connection.
// local
func initialOk(d string, h QHdr) bool {
	k := quicDeriveKeys(alHead(quicInitialSecrets(qhdrDcid(h))))
	up := quicUnprotect(d, h, k, -1)
	fs := func() any { if (up == nil) { return nil }; return quicDecodeFrames(qpacketPayload(up)) }()
	return ((!(fs == nil)) && alTruthy(hasCrypto(fs)))
}

// Destination connection ID of a datagram's first packet, or "".
// local
func dgramDcid(d string) string {
	if (alLen(d) < 9) {
		return ""
	} else if ((alAt(d, 0) & 128) == 0) {
		return alSub(d, 1, 9)
	} else if (alWrap((6 + alAt(d, 5))) > alLen(d)) {
		return ""
	} else {
		return alSub(d, 6, alWrap((6 + alAt(d, 5))))
	}
}

// Route a datagram to its connection, or create a server connection for a new Initial only after
// the packet authenticated (junk never allocates an actor or a routing entry).
// local
// !caps: (!io !actors !fs-ro)
func epRoute(ep QEp, d string, ip string, port int64) QEp {
	dcid := dgramDcid(d)
	conns := qepConns(ep)
	if alHas(conns, dcid) {
		send(alGet(conns, dcid), QDgram{Data: d, Ip: ip, Port: port})
		return ep
	} else if ((!(qepStopping(ep) == nil)) || (alLen(d) < 1200) || (alLen(qepLive(ep)) >= maxServerConns())) {
		return ep
	} else {
		h := quicParseHeader(d, 8)
		if ((h == nil) ||
			(!alTruthy(qhdrLong(h))) ||
			(!(qhdrPtype(h) == 0)) ||
			(alLen(qhdrDcid(h)) < 8) ||
			(!(alTruthy(initialOk(d, h))))) {
			return ep
		} else {
			seed := randomSeed()
			scid := alSub(seedBytes(seed, "scid"), 0, 8)
			me := self()
			fd := qepFd(ep)
			cfg := qepCfg(ep)
			pscid := qhdrScid(h)
			pid := spawn(
				func() any {
					return serverActor(fd, ip, port, pscid, dcid, scid, cfg, seed, me)
				},
				nil,
			)
			monitor(pid)
			send(pid, QDgram{Data: d, Ip: ip, Port: port})
			return qepWithLive(
				qepWithConns(ep, alPut(alPut(conns, dcid, pid), scid, pid)),
				alPut(qepLive(ep), pid, 1),
			)
		}
	}
}

// Routing keys of the table that point at pid.
// local
func keysOf(conns map[string]AlPid[QMsg], ks []string, p AlPid[QMsg], acc []string) []string {
	if (ks == nil) {
		return acc
	} else if alEqual(alGet(conns, alHead(ks)), p) {
		return keysOf(conns, alTail(ks), p, alCons(alHead(ks), acc))
	} else {
		return keysOf(conns, alTail(ks), p, acc)
	}
}

// Remove a dead server connection pid from the pending accept queue.
// local
func dropPid(ps []AlPid[QMsg], p AlPid[QMsg], acc []AlPid[QMsg]) []AlPid[QMsg] {
	if (ps == nil) {
		return reverse(acc)
	} else if alEqual(alHead(ps), p) {
		return dropPid(alTail(ps), p, acc)
	} else {
		return dropPid(alTail(ps), p, alCons(alHead(ps), acc))
	}
}

// A server connection actor exited: forget it, remove it from the ready queue and drop its routing keys.
// local
func epDown(ep QEp, p AlPid[QMsg]) QEp {
	conns := qepConns(ep)
	live := qepLive(ep)
	return qepWithReady(
		qepWithLive(
			qepWithConns(ep, epForget(conns, keysOf(conns, mapKeys(conns), p, nil))),
			func() any { if alHas(live, p) { return alDel(live, p) }; return live }(),
		),
		dropPid(qepReady(ep), p, nil),
	)
}

// Remove routing entries of a closed connection.
// local
func epForget(conns map[string]AlPid[QMsg], cids []string) map[string]AlPid[QMsg] {
	if (cids == nil) {
		return conns
	} else {
		return epForget(
			func() any { if alHas(conns, alHead(cids)) { return alDel(conns, alHead(cids)) }; return conns }(),
			alTail(cids),
		)
	}
}

// Match ready connections with accept waiters and expire waiters.
// local
// !caps: !actors
func epService(ep QEp, ws []QPend, keep []QPend, now int64) QEp {
	if (ws == nil) {
		return qepWithWaiters(ep, reverse(keep))
	} else {
		w := alHead(ws)
		rd := qepReady(ep)
		if (!(rd == nil)) {
			send(qpendReply(w), QRConn{Tag: qpendTag(w), Conn: alHead(rd)})
			return epService(qepWithReady(ep, alTail(rd)), alTail(ws), keep, now)
		} else if (qpendDeadline(w) <= now) {
			send(qpendReply(w), QRConn{Tag: qpendTag(w), Conn: nil})
			return epService(ep, alTail(ws), keep, now)
		} else {
			return epService(ep, alTail(ws), alCons(w, keep), now)
		}
	}
}

// Force-kill every still-live server connection actor (their :DOWN notices drain qep-live).
// local
// !caps: !actors
func epKillAll(ps []AlPid[QMsg]) bool {
	if (ps == nil) {
		return true
	} else {
		sup.exitActor(alHead(ps), alSym("kill"))
		return epKillAll(alTail(ps))
	}
}

// Close every connection still routed by the endpoint.
// local
// !caps: !actors
func epCloseAll(ps []AlPid[QMsg], seen []AlPid[QMsg]) bool {
	if (ps == nil) {
		return true
	} else if alTruthy(member(alHead(ps), seen)) {
		return epCloseAll(alTail(ps), seen)
	} else {
		send(alHead(ps), QClose{Reply: self(), Tag: 0, Code: 0, Reason: "listener closed"})
		return epCloseAll(alTail(ps), alCons(alHead(ps), seen))
	}
}

// Endpoint event loop (message arms re-read the clock after waking); after QStop it waits for every server connection actor to exit, force-killing
// lingering ones at each soft deadline (up to 10 rounds of 2 s), and closes the shared socket only
// once every connection actor and the reader confirmed their exit with :DOWN.
// local
// !caps: (!io !actors !fs-ro)
func epLoop(ep QEp, rd AlPid[QMsg]) AlSym {
	now := sysTimeNs()
	st := qepStopping(ep)
	dl := dlMin(
		pendDeadline(qepWaiters(ep), -1),
		func() any { if (st == nil) { return -1 }; return qpendDeadline(st) }(),
	)
	ms := func() any { if (dl < 0) { return 60000 }; return imax(0, imin(60000, alWrap(alDiv(alWrap((alWrap((dl - now)) + 999999)), 1000000)))) }()
	if ((!(st == nil)) &&
		((alLen(qepLive(ep)) == 0) || ((qpendDeadline(st) <= now) && (qepKills(ep) >= 10)))) {
		clean := alAnd((alLen(qepLive(ep)) == 0), func() any { return stopReader(rd, 10) })
		if alTruthy(clean) {
			acr_net.acrUdpClose(qepFd(ep))
		}
		epService(qepWithReady(ep, nil), qepWaiters(ep), nil, alWrap((now + 1000000000000000)))
		send(qpendReply(st), QRBool{Tag: qpendTag(st), Ok: clean})
		return alSym("stopped")
	} else if ((!(st == nil)) && (qpendDeadline(st) <= now)) {
		epKillAll(mapKeys(qepLive(ep)))
		return epLoop(
			qepWithKills(
				qepWithStopping(ep, makeQpend(qpendReply(st), qpendTag(st), -1, deadlineAfter(now, 2000))),
				alWrap((qepKills(ep) + 1)),
			),
			rd,
		)
	} else {
		__xar_msg := alRecvTimeout(ms) // recv-match
		if __xar_msg == nil {
			return epLoop(epService(ep, qepWaiters(ep), nil, sysTimeNs()), rd)
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(QDgram); ok {
				d := __xar_v.Data
				_ = d
				ip := __xar_v.Ip
				_ = ip
				port := __xar_v.Port
				_ = port
				return epLoop(epRoute(ep, d, ip, port), rd)
			}
			if __xar_v, ok := __xar_m.(QConnUp); ok {
				p := __xar_v.Conn
				_ = p
				return epLoop(
					epService(qepWithReady(ep, append(qepReady(ep), []any{p})), qepWaiters(ep), nil, sysTimeNs()),
					rd,
				)
			}
			if __xar_v, ok := __xar_m.(QConnDown); ok {
				cids := __xar_v.Cids
				_ = cids
				return epLoop(qepWithConns(ep, epForget(qepConns(ep), cids)), rd)
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				return epLoop(epDown(ep, p), rd)
			}
			if __xar_v, ok := __xar_m.(QInfo); ok {
				reply := __xar_v.Reply
				_ = reply
				tag := __xar_v.Tag
				_ = tag
				send(reply, QRInt{Tag: tag, V: alLen(qepLive(ep))})
				return epLoop(ep, rd)
			}
			if __xar_v, ok := __xar_m.(QAccept); ok {
				reply := __xar_v.Reply
				_ = reply
				tag := __xar_v.Tag
				_ = tag
				tmo := __xar_v.Tmo
				_ = tmo
				t1 := sysTimeNs()
				return epLoop(
					epService(
						ep,
						append(qepWaiters(ep), []any{makeQpend(reply, tag, -1, deadlineAfter(t1, tmo))}),
						nil,
						t1,
					),
					rd,
				)
			}
			if __xar_v, ok := __xar_m.(QStop); ok {
				reply := __xar_v.Reply
				_ = reply
				tag := __xar_v.Tag
				_ = tag
				if (!(qepStopping(ep) == nil)) {
					send(reply, QRBool{Tag: tag, Ok: nil})
					return epLoop(ep, rd)
				} else {
					epCloseAll(mapKeys(qepLive(ep)), nil)
					return epLoop(qepWithStopping(ep, makeQpend(reply, tag, -1, deadlineAfter(sysTimeNs(), 3000))), rd)
				}
			}
			return epLoop(ep, rd)
		}
	}
}

// Endpoint actor entry: spawn the socket reader, then serve.
// local
// !caps: (!io !actors !fs-ro)
func epStart(fd int64, port int64, cfg QuicConfig) AlSym {
	me := self()
	rd := spawn(
		func() any {
			return readerStart(fd, me)
		},
		nil,
	)
	monitor(rd)
	return epLoop(makeQep(fd, port, cfg, map[any]any{}, map[any]any{}, nil, nil, nil, 0), rd)
}

// Unique tag for correlating one call with its reply.
// local
// !caps: !io
func callTag() int64 {
	return sysTimeNs()
}

// Bind a UDP socket on host:port (port 0 picks an ephemeral port) and start a QUIC listener.
// !caps: (!io !actors !fs-ro)
func quicListen(host string, port int64, cfg QuicConfig) *QuicListener {
	b := acr_net.acrUdpBindOpt(host, port)
	if (b == nil) {
		return nil
	} else {
		fd := alHead(b)
		p := alTail(b)
		pid := spawn(
			func() any {
				return epStart(fd, p, cfg)
			},
			nil,
		)
		return makeQuiclistener(pid, p, fd)
	}
}

// Bound UDP port of a listener.
func quicListenerPort(l QuicListener) int64 {
	return quiclistenerPort(l)
}

// Ask the listener for the next established connection; the reply is (QRConn tag conn-or-nil).
// !caps: !actors
func quicAcceptAsync(l QuicListener, tag int64, tmo int64) bool {
	return send(quiclistenerPid(l), QAccept{Reply: self(), Tag: tag, Tmo: tmo})
}

// Wait for a reply whose first field matches the request tag, or use the timeout result.
// macro
func quicAwait(tag any, wait any, reply any, result any, timedOut any) any {
	return alQuasiquote(alList(alSym("recv-match"), alList(alUnquote(reply), alSym(":when"), alList(alSym("fx="), alUnquote(alHead(alTail(reply))), alUnquote(tag)), alUnquote(result)), alList(alList(alSym(":after"), alUnquote(wait)), alUnquote(timedOut))))
}

// Wait up to tmo ms for the next established server connection.
// !caps: (!io !actors)
func quicAccept(l QuicListener, tmo int64) *QuicConn {
	tag := callTag()
	quicAcceptAsync(l, tag, tmo)
	return quicAwait(
		tag,
		alWrap((tmo + 5000)),
		QRConn{Tag: tg, Conn: p},
		func() any { if alTruthy(pidp(p)) { return makeQuicconn(p, nil) }; return nil }(),
		nil,
	)
}

// Number of live server connection actors of a listener (handshaking, established or lingering),
// or -1 when the listener does not answer.
// !caps: (!io !actors)
func quicListenerConns(l QuicListener) int64 {
	tag := callTag()
	send(quiclistenerPid(l), QInfo{Reply: self(), Tag: tag})
	return quicAwait(tag, 5000, QRInt{Tag: tg, V: v}, v, -1)
}

// Close every connection of the listener, stop it and release its socket; true only when every
// connection actor and the reader confirmed their exit before the socket was closed.
// !caps: (!io !actors)
func quicListenerClose(l QuicListener) bool {
	tag := callTag()
	send(quiclistenerPid(l), QStop{Reply: self(), Tag: tag})
	return quicAwait(tag, 60000, QRBool{Tag: tg, Ok: ok}, ok, nil)
}

// Connect to host:port (IP literal or "localhost") and complete the authenticated handshake.
// !caps: (!io !actors !fs-ro)
func quicConnect(host string, port int64, cfg QuicConfig, tmo int64) *QuicConn {
	ip := func() any { if alEqual(host, "localhost") { return "127.0.0.1" }; return host }()
	v6 := (bytesFindByte(ip, 0, 58) >= 0)
	b := acr_net.acrUdpBindOpt(func() any { if alTruthy(v6) { return "::" }; return "0.0.0.0" }(), 0)
	if (b == nil) {
		return nil
	} else {
		fd := alHead(b)
		seed := randomSeed()
		pid := spawn(
			func() any {
				return clientActor(fd, ip, port, cfg, seed)
			},
			nil,
		)
		tag := callTag()
		send(pid, QWaitReady{Reply: self(), Tag: tag, Tmo: tmo})
		ok := quicAwait(tag, alWrap((tmo + 5000)), QRBool{Tag: tg, Ok: ok}, ok, nil)
		if alTruthy(ok) {
			return makeQuicconn(pid, true)
		} else {
			ctag := callTag()
			callBool(
				makeQuicconn(pid, true),
				QClose{Reply: self(), Tag: ctag, Code: 0, Reason: "connect failed"},
				ctag,
				3000,
			)
			return nil
		}
	}
}

// Send a request and wait for its QRInt reply.
// local
// !caps: (!io !actors)
func callInt(c QuicConn, msg QMsg, tag int64, wait int64) int64 {
	send(quicconnPid(c), msg)
	return quicAwait(tag, wait, QRInt{Tag: tg, V: v}, v, -1)
}

// Send a request and wait for its QRBool reply.
// local
// !caps: (!io !actors)
func callBool(c QuicConn, msg QMsg, tag int64, wait int64) bool {
	send(quicconnPid(c), msg)
	return quicAwait(tag, wait, QRBool{Tag: tg, Ok: v}, v, nil)
}

// Open a bidirectional (bidi t) or unidirectional stream; returns its id or -1.
// !caps: (!io !actors)
func quicOpenStream(c QuicConn, bidi bool) int64 {
	tag := callTag()
	return callInt(c, QOpen{Reply: self(), Tag: tag, Bidi: bidi}, tag, 10000)
}

// Queue data (and optionally FIN) on a stream; returns nil if the stream cannot send.
// !caps: (!io !actors)
func quicStreamSend(c QuicConn, sid int64, data string, fin bool) bool {
	tag := callTag()
	return callBool(c, QSend{Reply: self(), Tag: tag, Sid: sid, Data: data, Fin: fin}, tag, 10000)
}

// Receive available stream data: (data . fin), ("" . nil) on timeout, nil on reset/close/error.
// !caps: (!io !actors)
func quicStreamRecv(c QuicConn, sid int64, tmo int64) *struct{ Head string; Tail bool } {
	tag := callTag()
	send(quicconnPid(c), QRecv{Reply: self(), Tag: tag, Sid: sid, Tmo: tmo})
	return quicAwait(
		tag,
		alWrap((tmo + 5000)),
		QRData{Tag: tg, Data: d, Fin: fin, Ok: ok},
		func() any { if alTruthy(ok) { return alCons(d, fin) }; return nil }(),
		nil,
	)
}

// Abort sending on a stream with RESET_STREAM and an application error code.
// !caps: (!io !actors)
func quicStreamReset(c QuicConn, sid int64, code int64) bool {
	tag := callTag()
	return callBool(c, QReset{Reply: self(), Tag: tag, Sid: sid, Code: code}, tag, 10000)
}

// Ask for the next peer-initiated stream; the reply is (QRInt tag sid-or--1).
// !caps: !actors
func quicAcceptStreamAsync(c QuicConn, tag int64, tmo int64) bool {
	return send(quicconnPid(c), QAcceptStream{Reply: self(), Tag: tag, Tmo: tmo})
}

// Wait up to tmo ms for the next peer-initiated stream id, or -1.
// !caps: (!io !actors)
func quicAcceptStream(c QuicConn, tmo int64) int64 {
	tag := callTag()
	return callInt(c, QAcceptStream{Reply: self(), Tag: tag, Tmo: tmo}, tag, alWrap((tmo + 5000)))
}

// Gracefully close: wait (up to 2 s) for queued stream data to be acknowledged, then send an
// application CONNECTION_CLOSE with code and reason.
// !caps: (!io !actors)
func quicClose(c QuicConn, code int64, reason string) bool {
	tag := callTag()
	return callBool(c, QClose{Reply: self(), Tag: tag, Code: code, Reason: reason}, tag, 10000)
}

// Snapshot of congestion, loss and close statistics, or nil if the connection actor is gone.
// !caps: (!io !actors)
func quicStats(c QuicConn) *QuicStats {
	tag := callTag()
	send(quicconnPid(c), QInfo{Reply: self(), Tag: tag})
	return quicAwait(tag, 5000, QRInfo{Tag: tg, Info: info}, info, nil)
}

