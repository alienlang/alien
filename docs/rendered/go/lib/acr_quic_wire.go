// [Alien pure view (go) | 119 fns, 9 structs | 2 effectful]
package acr_quic_wire

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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

// module acr_quic_wire

// export: b1, be32, rd24, rd32, be-int, zeros, xor-bytes, ct-eq, imin, imax, hex-loop, unhex, hexc, vlq-ceiling, vlq-encode, vlq, vlq-size-at, vlq-ok, vlq-at, vlq-decode, vlqs, pn-bytes, enc-ack, max-stream-count, zero-run, stream-count-at, dec-ack-ranges, dec-lenbytes, pn-nonce, hp-mask, pad-min, reserved-set, qsent, make-qsent, qsent-pn, qsent-time, qsent-size, qsent-frames, chunktree, cktip, senttree, sntip, qstream, make-qstream, qstream-id, qstream-tx-buf, qstream-tx-off, qstream-tx-fin, qstream-tx-fin-sent, qstream-tx-max, qstream-tx-reset, qstream-rx-chunks, qstream-rx-off, qstream-rx-ready, qstream-rx-ready-len, qstream-rx-fin, qstream-rx-high, qstream-rx-max, qstream-rx-read, qstream-rx-reset, qstream-fin-delivered, qstream-with-tx-buf, qstream-with-tx-off, qstream-with-tx-fin, qstream-with-tx-fin-sent, qstream-with-tx-max, qstream-with-tx-reset, qstream-with-rx-chunks, qstream-with-rx-ready, qstream-with-rx-ready-len, qstream-with-rx-fin, qstream-with-rx-max, qstream-with-rx-read, qstream-with-rx-reset, qstream-with-fin-delivered, qcong, make-qcong, qcong-cwnd, qcong-ssthresh, qcong-bif, qcong-srtt, qcong-pto-count, qcong-probes, qcong-with-bif, qcong-with-pto-count, qcong-with-probes, qflow, make-qflow, qflow-peer-max-data, qflow-tx-data, qflow-rx-max-data, qflow-rx-data, qflow-rx-read, qflow-peer-sd-bl, qflow-peer-sd-br, qflow-peer-sd-uni, qflow-peer-max-bidi, qflow-peer-max-uni, qflow-next-bidi, qflow-next-uni, qflow-peer-bidi-count, qflow-peer-uni-count, qflow-our-max-bidi, qflow-our-max-uni, qflow-peer-bidi-closed, qflow-peer-uni-closed, qflow-with-peer-max-data, qflow-with-tx-data, qflow-with-rx-max-data, qflow-with-rx-data, qflow-with-rx-read, qflow-with-peer-max-bidi, qflow-with-peer-max-uni, qflow-with-next-bidi, qflow-with-next-uni, qflow-with-peer-bidi-count, qflow-with-peer-uni-count, qflow-with-our-max-bidi, qflow-with-our-max-uni, qflow-with-peer-bidi-closed, qflow-with-peer-uni-closed, qcnt, make-qcnt, qcnt-sent, qcnt-recv, qcnt-lost, qcnt-retx, qcnt-dropped, qcnt-app-elic, qcnt-with-sent, qcnt-with-recv, qcnt-with-lost, qcnt-with-retx, qcnt-with-dropped, qcnt-with-app-elic, qhs, make-qhs, qhs-priv, qhs-pub, qhs-random, qhs-transcript, qhs-hs-secret, qhs-c-hs, qhs-s-hs, qhs-peer-key, qhs-step, qhs-with-transcript, qhs-with-hs-secret, qhs-with-c-hs, qhs-with-s-hs, qhs-with-peer-key, qhs-with-step, new-stream, seed-bytes, random-seed, sent-bytes, take-ranges, ranges-add-loop, drop-ranges, ranges-has, rxins, rxins-chunks, rxins-off, rxins-data, rxins-ok, stream-chunk-cap, crypto-chunk-cap, ck-count, ck-bytes, reasm-insert, chunks-len, rev-onto, tp-int, tp-bytes, decode-tp, peer-tp-flow, hs-wrap, hs-secrets, ap-secrets, finished-mac, cv-content, alpn-bytes, sn-count, sn-tmax, sn-put, sn-get, sn-min, sn-drop-min, sn-del, sn-range-desc, sn-all, loss-delay, pto-period, rtt-update, cc-on-ack, cc-on-loss, acked-packets, lost-packets, loss-deadline-loop, dl-min, uni-sid, stream-sendable, drop-sid, max-path-resps, pn-sum, max-pkt, deadline-after, max-server-conns, dgram-dcid, call-tag

// import acr_tls as tls

// Encode the low 8 bits of v as one byte.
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
func be32(v int64) string {
	return alCat(be16(alShr(v, 16)), be16(v))
}

// Encode a non-negative fixnum as 8 big-endian bytes (AEAD nonce packet number).
// local
func be64(v int64) string {
	return alCat(be32(alShr(v, 32)), be32(v))
}

// Read a big-endian 24-bit integer at offset i.
func rd24(s string, i int64) int64 {
	return (alWrap(alShl(alAt(s, i), 16)) | (alWrap(alShl(alAt(s, alWrap((i + 1))), 8)) | alAt(s, alWrap((i + 2)))))
}

// Read a big-endian 32-bit integer at offset i.
func rd32(s string, i int64) int64 {
	return (alWrap(alShl(rd24(s, i), 8)) | alAt(s, alWrap((i + 3))))
}

// Fold a bounded big-endian byte span into an integer for packet numbers and varints.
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
func ctEq(a string, b string) bool {
	return ((alLen(a) == alLen(b)) && alTruthy(ctEqLoop(a, b, 0, 0)))
}

// Smaller of two fixnums.
func imin(a int64, b int64) int64 {
	if (a < b) {
		return a
	} else {
		return b
	}
}

// Larger of two fixnums.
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
func unhex(s string) *string {
	if ((alLen(s) & 1) == 1) {
		return nil
	} else {
		return unhexLoop(s, 0, nil)
	}
}

// Decode a trusted constant hex string, failing loudly on a typo.
func hexc(s string) string {
	r := unhex(s)
	if (r == nil) {
		panic("acr_quic: bad hex constant")
	} else {
		return r
	}
}

// Largest varint this implementation represents (fixnum ceiling 2^60-1, below the RFC's 2^62-1).
func vlqCeiling() int64 {
	return 1152921504606846975
}

// Minimal varint encoding of v, or nil when v is negative or above the fixnum ceiling.
func vlqEncode(v int64) *string {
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
func vlq(v int64) string {
	e := vlqEncode(v)
	if (e == nil) {
		panic("acr_quic: varint out of range")
	} else {
		return e
	}
}

// Encoded size announced by the two high bits of the first byte.
func vlqSizeAt(s string, off int64) int64 {
	return alWrap(alShl(1, alShr(alAt(s, off), 6)))
}

// True when a complete varint fits before end and its value stays within the fixnum ceiling.
func vlqOk(s string, off int64, end int64) bool {
	return ((off >= 0) &&
		(off < end) &&
		(alWrap((off + vlqSizeAt(s, off))) <= end) &&
		((alAt(s, off) < 192) || ((alAt(s, off) & 63) < 16)))
}

// Value of the varint at off (caller has checked vlq-ok).
func vlqAt(s string, off int64) int64 {
	return beInt(s, alWrap((off + 1)), alWrap((off + vlqSizeAt(s, off))), (alAt(s, off) & 63))
}

// Decode a varint at off as (value . next-offset), or nil when truncated or overflowing.
func vlqDecode(s string, off int64) *struct{ Head int64; Tail int64 } {
	if alTruthy(vlqOk(s, off, alLen(s))) {
		return alCons(vlqAt(s, off), alWrap((off + vlqSizeAt(s, off))))
	} else {
		panic("non-exhaustive")
	}
}

// Read n consecutive varints before end as (values . next-offset), or nil when malformed.
func vlqs(s string, off int64, end int64, n int64, acc []int64) *struct{ Head []int64; Tail int64 } {
	if (n <= 0) {
		return alCons(reverse(acc), off)
	} else if alTruthy(vlqOk(s, off, end)) {
		return vlqs(s, alWrap((off + vlqSizeAt(s, off))), end, alWrap((n - 1)), alCons(vlqAt(s, off), acc))
	} else {
		return nil
	}
}

// Low n bytes of pn, big-endian.
func pnBytes(pn int64, n int64) string {
	return alSub(be32(pn), alWrap((4 - n)), 4)
}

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
func encAck(delay int64, rs []struct{ Head int64; Tail int64 }) string {
	hi := alHead(alHead(rs))
	lo := alTail(alHead(rs))
	return alCat(b1(2), vlq(hi), vlq(delay), vlq(alWrap((alLen(rs) - 1))), vlq(alWrap((hi - lo))), encAckRanges(lo, alTail(rs), nil))
}

// Largest stream count we open or grant (index n has ID 4n+3, so more would pass the fixnum ceiling 2^60-1);
// received counts up to the RFC 9000 maximum 2^60 are legal and are clamped to it.
func maxStreamCount() int64 {
	return 288230376151711744
}

// Count a run of zero bytes (consecutive PADDING frames).
func zeroRun(s string, i int64, end int64) int64 {
	if ((i < end) && (alAt(s, i) == 0)) {
		return zeroRun(s, alWrap((i + 1)), end)
	} else {
		return i
	}
}

// Stream count at off as (count . next-offset), nil when truncated or above the RFC 9000 maximum 2^60 (Sections
// 4.6, 18.2, 19.11, 19.14); 2^60's only encoding (d0 00 .. 00) exceeds the fixnum ceiling and reads as 2^60-1.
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

// Decode a varint length followed by that many bytes as (bytes . next), or nil.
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

// Per-packet AEAD nonce: the IV XORed with the left-padded packet number.
func pnNonce(iv string, pn int64) string {
	return xorBytes(iv, alCat(zeros(4), be64(pn)))
}

// ChaCha20 header protection mask (RFC 9001 Section 5.4.4): counter and nonce come from the sample.
func hpMask(hp string, sample string) string {
	return alSub(tls.chacha20Block(hp, bytesU32At(sample, 0), alSub(sample, 4, 16)), 0, 5)
}

// Append zero bytes (PADDING frames) until payload has at least n bytes.
func padMin(payload string, n int64) string {
	if (alLen(payload) >= n) {
		return payload
	} else {
		return alCat(payload, zeros(alWrap((n - alLen(payload)))))
	}
}

// True when the reserved bits of an unmasked first byte are set (long 0x0c, short 0x18).
func reservedSet(long bool, b0 int64) bool {
	return (!((b0 & func() any { if alTruthy(long) { return 12 }; return 24 }()) == 0))
}

// One sent ack-eliciting packet awaiting acknowledgement.
type QSent[F any] struct {
	Pn int64
	Time int64
	Size int64
	Frames []F
}

func makeQsent[F any](pn int64, time int64, size int64, frames []F) QSent[F] {
	return QSent[F]{Pn: pn, Time: time, Size: size, Frames: frames}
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
type SentTree[F any] interface {
	isSentTree()
}

type SnTip[F any] struct{}

func (SnTip[F]) isSentTree() {}

type SnNode[F any] struct {
	L SentTree[F]
	P QSent[F]
	R SentTree[F]
	H int64
	N int64
	Tmax int64
}

func (SnNode[F]) isSentTree() {}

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

// Fresh stream with the given send and receive limits.
func newStream(sid int64, txMax int64, rxMax int64) QStream {
	return makeQstream(sid, "", 0, nil, nil, txMax, nil, CkTip{}, 0, nil, 0, -1, 0, rxMax, 0, -1, nil)
}

// Derive 32 independent bytes for purpose label from a connection seed.
func seedBytes(seed string, label string) string {
	return hmacSha256(seed, label)
}

// 32-byte seed from three kernel CSPRNG UUIDs.
// !caps: !fs-ro
func randomSeed() string {
	return sha256(alCat(readFile("/proc/sys/kernel/random/uuid"), readFile("/proc/sys/kernel/random/uuid"), readFile("/proc/sys/kernel/random/uuid")))
}

// Sum the in-flight bytes of sent packets.
func sentBytes[F any](ps []QSent[F], acc int64) int64 {
	if (ps == nil) {
		return acc
	} else {
		return sentBytes(alTail(ps), alWrap((acc + qsentSize(alHead(ps)))))
	}
}

// Keep at most n leading ranges.
func takeRanges(rs []struct{ Head int64; Tail int64 }, n int64, acc []struct{ Head int64; Tail int64 }) []struct{ Head int64; Tail int64 } {
	if ((rs == nil) || (n <= 0)) {
		return reverse(acc)
	} else {
		return takeRanges(alTail(rs), alWrap((n - 1)), alCons(alHead(rs), acc))
	}
}

// Insert pn into descending disjoint ranges, merging neighbours; prefix holds ranges already passed.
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
func dropRanges(rs []struct{ Head int64; Tail int64 }, n int64) []struct{ Head int64; Tail int64 } {
	if ((rs == nil) || (n <= 0)) {
		return rs
	} else {
		return dropRanges(alTail(rs), alWrap((n - 1)))
	}
}

// True when pn was already received (duplicate suppression).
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
func streamChunkCap() int64 {
	return 1024
}

// Most out-of-order CRYPTO chunks buffered per packet number space (a 64 KiB window of 900-byte
// frames needs about 73).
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
func chunksLen(xs []string, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else {
		return chunksLen(alTail(xs), alWrap((acc + alLen(alHead(xs)))))
	}
}

// Prepend xs onto acc in reverse (pushes in-order chunks onto a reversed queue).
func revOnto(xs []string, acc []string) []string {
	if (xs == nil) {
		return acc
	} else {
		return revOnto(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Encode one integer transport parameter.
func tpInt(id int64, v int64) string {
	e := vlq(v)
	return alCat(vlq(id), vlq(alLen(e)), e)
}

// Encode one byte-string transport parameter.
func tpBytes(id int64, b string) string {
	return alCat(vlq(id), vlq(alLen(b)), b)
}

// Decode transport parameters into id -> raw value, rejecting duplicates and truncation.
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
		r := vlqDecode(raw, 0)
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

// Authenticate the peer's transport parameters (RFC 9000 Sections 7.3, 18.2) and fold its limits into fl,
// or nil on any violation: a client must not send server-only parameters (0x00, 0x02, 0x0d, 0x10) and,
// without Retry, neither side sends 0x10.
func peerTpFlow(m map[int64]string, fl QFlow, client bool, dcid string, odcid string) *QFlow {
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
	cidOk := (alHas(m, 15) && alEqual(alGet(m, 15), dcid))
	odcidOk := ((!alTruthy(client)) || (alHas(m, 0) && alEqual(alGet(m, 0), odcid)))
	roleOk := func() any { if alTruthy(client) { return (!(alHas(m, 16))) }; return (!(alHas(m, 0) || alHas(m, 2) || alHas(m, 13) || alHas(m, 16))) }()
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
		return nil
	} else {
		return qflowWithPeerMaxUni(
			qflowWithPeerMaxBidi(
				qflowWithPeerSdUni(
					qflowWithPeerSdBr(qflowWithPeerSdBl(qflowWithPeerMaxData(fl, md), bl), br),
					uni,
				),
				mb,
			),
			mu,
		)
	}
}

// Frame one handshake message as type, 24-bit length and body.
func hsWrap(mt int64, body string) string {
	return alCat(b1(mt), be24(alLen(body)), body)
}

// TLS 1.3 handshake secrets (hs-secret c-hs s-hs) from the X25519 secret and hello transcript hash.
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
func apSecrets(hs string, th string) struct{ Head string; Tail string } {
	master := tls.hkdfExtract(tls.deriveSecret(hs, "derived", ""), zeros(32))
	return alCons(tls.hkdfExpandLabel(master, "c ap traffic", th, 32), tls.hkdfExpandLabel(master, "s ap traffic", th, 32))
}

// Finished verify_data: HMAC of the transcript hash under the finished key of base.
func finishedMac(base string, th string) string {
	return hmacSha256(tls.hkdfExpandLabel(base, "finished", "", 32), th)
}

// TLS 1.3 CertificateVerify signed content for the server.
func cvContent(th string) string {
	return alCat(repLoop(64, " ", nil), "TLS 1.3, server CertificateVerify", b1(0), th)
}

// Encode ALPN as a one-byte length prefix and the protocol name.
func alpnBytes(alpn string) string {
	return alCat(b1(alLen(alpn)), alpn)
}

// Height of a sent-packet tree (0 when empty).
// local
func snHeight[F any](st SentTree[F]) int64 {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode[F]); ok {
		h := __xar_v.H
		_ = h
		return h
	}
	return 0
}

// Number of in-flight packets in a sent-packet tree, cached in every node.
func snCount[F any](st SentTree[F]) int64 {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode[F]); ok {
		n := __xar_v.N
		_ = n
		return n
	}
	return 0
}

// Latest send time in a sent-packet tree, cached in every node; never below -1, the empty tree's value.
func snTmax[F any](st SentTree[F]) int64 {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode[F]); ok {
		tm := __xar_v.Tmax
		_ = tm
		return tm
	}
	return -1
}

// Node over two subtrees with its cached height, packet count and latest send time.
// local
func snNode[F any](l SentTree[F], p QSent[F], r SentTree[F]) SentTree[F] {
	return SnNode[F]{L: l, P: p, R: r, H: alWrap((1 + imax(snHeight(l), snHeight(r)))), N: alWrap((1 + alWrap((snCount(l) + snCount(r))))), Tmax: imax(qsentTime(p), imax(snTmax(l), snTmax(r)))}
}

// Node over subtrees whose heights differ by at most 2, rotated back into AVL balance.
// local
func snBalance[F any](l SentTree[F], p QSent[F], r SentTree[F]) SentTree[F] {
	hl := snHeight(l)
	hr := snHeight(r)
	if (hl > alWrap((hr + 1))) {
		__xar_m := l
		if __xar_v, ok := __xar_m.(SnNode[F]); ok {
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
		if __xar_v, ok := __xar_m.(SnNode[F]); ok {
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
func snPut[F any](st SentTree[F], p QSent[F]) SentTree[F] {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode[F]); ok {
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
	return snNode(SnTip[F]{}, p, SnTip[F]{})
}

// In-flight packet pn, or nil.
func snGet[F any](st SentTree[F], pn int64) *QSent[F] {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode[F]); ok {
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
func snMin[F any](st SentTree[F]) *QSent[F] {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode[F]); ok {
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
func snDropMin[F any](st SentTree[F]) SentTree[F] {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode[F]); ok {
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
func snDel[F any](st SentTree[F], pn int64) SentTree[F] {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode[F]); ok {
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
func snRangeDesc[F any](st SentTree[F], lo int64, hi int64, acc []QSent[F]) []QSent[F] {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode[F]); ok {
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
func snAll[F any](st SentTree[F], acc []QSent[F]) []QSent[F] {
	__xar_m := st
	if __xar_v, ok := __xar_m.(SnNode[F]); ok {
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
func lossDelay(cc QCong) int64 {
	return imax(1000000, alWrap(alDiv(alWrap((9 * imax(qcongSrtt(cc), qcongLatest(cc)))), 8)))
}

// Probe timeout period for space i, before exponential backoff.
func ptoPeriod(cc QCong, i int64) int64 {
	return alWrap((qcongSrtt(cc) + alWrap((imax(alWrap((4 * qcongRttvar(cc))), 1000000) + func() any { if (i == 2) { return 5000000 }; return 0 }()))))
}

// Fold an RTT sample into the smoothed estimates (RFC 9002 Section 5.3).
func rttUpdate(cc QCong, sample int64) QCong {
	s := imax(sample, 1000)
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
}

// NewReno growth for one acknowledged packet: slow start below ssthresh, else congestion avoidance.
func ccOnAck[F any](cc QCong, p QSent[F]) QCong {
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
func ccOnLoss(cc QCong, sentTime int64, now int64) QCong {
	if (sentTime <= qcongRecovery(cc)) {
		return cc
	} else {
		half := imax(2400, alWrap(alDiv(qcongCwnd(cc), 2)))
		return qcongWithCwnd(qcongWithSsthresh(qcongWithRecovery(cc, now), half), half)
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
func ackedScan[F any](ps []QSent[F], rs []struct{ Head int64; Tail int64 }, acc []QSent[F]) []QSent[F] {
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
func ackedRangesLoop[F any](sent SentTree[F], rs []struct{ Head int64; Tail int64 }, acc []QSent[F]) []QSent[F] {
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
func ackedPackets[F any](sent SentTree[F], rs []struct{ Head int64; Tail int64 }) []QSent[F] {
	if alTruthy(rangesDescending(rs)) {
		return ackedRangesLoop(sent, reverse(rs), nil)
	} else {
		return ackedScan(reverse(snAll(sent, nil)), rs, nil)
	}
}

// Packets of ps (in flight, numbered below la, descending) that cross the packet or time threshold, in
// the same order.
func lostPackets[F any](ps []QSent[F], la int64, cutoff int64, acc []QSent[F]) []QSent[F] {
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

// Earliest non-negative deadline of ps (send time plus delay), else best.
func lossDeadlineLoop[F any](ps []QSent[F], delay int64, best int64) int64 {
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

// Minimum of two deadlines where -1 means none.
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

// True for unidirectional stream ids.
func uniSid(sid int64) bool {
	return ((sid & 2) == 2)
}

// True when a stream has bytes or a FIN waiting to be sent.
func streamSendable(st QStream) bool {
	return ((!alTruthy(qstreamTxReset(st))) &&
		((alLen(qstreamTxBuf(st)) > 0) ||
			(alTruthy(qstreamTxFin(st)) && (!alTruthy(qstreamTxFinSent(st))))))
}

// Remove sid from a pending accept queue, so a collected stream never stays queued and the queue
// stays bounded by the live stream map (itself bounded by MAX_STREAMS).
func dropSid(xs []int64, sid int64, acc []int64) []int64 {
	if (xs == nil) {
		return reverse(acc)
	} else if (alHead(xs) == sid) {
		return dropSid(alTail(xs), sid, acc)
	} else {
		return dropSid(alTail(xs), sid, alCons(alHead(xs), acc))
	}
}

// Most PATH_RESPONSE frames queued at once; further PATH_CHALLENGEs are dropped until one is sent.
func maxPathResps() int64 {
	return 8
}

// Sum of the packet numbers of ps.
func pnSum[F any](ps []QSent[F], acc int64) int64 {
	if (ps == nil) {
		return acc
	} else {
		return pnSum(alTail(ps), alWrap((acc + qsentPn(alHead(ps)))))
	}
}

// Largest protected packet the send path builds (padded Initial with a 20-byte DCID), used to keep
// the anti-amplification check conservative.
func maxPkt() int64 {
	return 1300
}

// Absolute deadline tmo milliseconds after now.
func deadlineAfter(now int64, tmo int64) int64 {
	return alWrap((now + alWrap((imax(0, tmo) * 1000000))))
}

// Most concurrently live server connections per listener.
func maxServerConns() int64 {
	return 512
}

// Destination connection ID of a datagram's first packet, or "".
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

// Unique tag for correlating one call with its reply.
// !caps: !io
func callTag() int64 {
	return sysTimeNs()
}

