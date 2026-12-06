// [Alien pure view (go) | 197 fns, 16 structs | 54 effectful]
// effects: spawn=6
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
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alRecvTimeout(ms int64) any { _ = ms; return nil }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }

// module acr_quic

// export: quicconfig, quicidentity, quicconn, quiclistener, quicstats, qkeys, qhdr, qpacket, qframe, fpadding, fping, fack, fresetstream, fstopsending, fcrypto, fnewtoken, fstream, fmaxdata, fmaxstreamdata, fmaxstreams, fblocked, fnewconnid, fretireconnid, fpathchallenge, fpathresponse, fconnclose, fhandshakedone, qmsg, qreply, qrbool, qrint, qrdata, qrconn, qrinfo, make-quicconfig, quicconfig-alpn, quicconfig-drop-every, quicconfig-pub, quicidentity-seed, quicidentity-pub, make-qkeys, qkeys-key, qkeys-iv, qkeys-hp, qhdr-long, qhdr-ptype, qhdr-dcid, qhdr-scid, qhdr-token, qhdr-pnoff, qhdr-end, qpacket-pn, qpacket-payload, make-quicconn, quicconn-pid, quicconn-client, quiclistener-port, quicstats-state, quicstats-cwnd, quicstats-ssthresh, quicstats-bif, quicstats-sent, quicstats-recv, quicstats-lost, quicstats-retx, quicstats-dropped, quicstats-srtt-us, quicstats-peer-code, quicstats-local-code, quicstats-streams, quicstats-dcid, quic-hex, quic-unhex, quic-vlq-len, quic-vlq-encode, quic-vlq-decode, quic-vlq-decode-min, quic-pn-encode-len, quic-pn-decode, quic-encode-frame, quic-encode-frames, quic-decode-frames, quic-initial-secrets, quic-derive-keys, quic-derive-aes128-keys, quic-derive-keys-for, quic-protect-long, quic-protect-short, quic-parse-header, quic-unprotect, quic-new-identity, quic-server-config, quic-client-config, quic-config-with-drop, quic-config-with-windows, quic-listen, quic-listen-cipher, quic-listen-no-mig, quic-listener-port, quic-listener-conns, quic-accept, quic-accept-async, quic-listener-close, quic-pn-window-add, quic-pn-window-dup, quic-debug-frames, quic-debug-dgrams, quic-debug-acks, quic-debug-mig, quic-connect, quic-connect-cipher, quic-migrate, quic-open-stream, quic-stream-send, quic-stream-recv, quic-stream-reset, quic-accept-stream, quic-accept-stream-async, quic-close, quic-stats

// import acr_net

// import acr_tls as tls

// import acr_supervisor as sup

// import acr_quic_wire

// import acr_quic_crypto as qc

// import acr_quic_cc as qcc

// Lowercase hex encoding of a byte string, used by tests and diagnostics.
func quicHex(s string) string {
	return hexLoop(s, alWrap((alLen(s) - 1)), nil)
}

// Decode a hex string to bytes, or nil for odd length or invalid digits.
func quicUnhex(s string) *string {
	return unhex(s)
}

// Minimal encoded size of v in bytes (1, 2, 4 or 8).
func quicVlqLen(v int64) int64 {
	return vlqLen(v)
}

// Minimal varint encoding of v, or nil when v is negative or above the fixnum ceiling.
func quicVlqEncode(v int64) *string {
	return vlqEncode(v)
}

// Decode a varint at off as (value . next-offset), or nil when truncated or overflowing.
func quicVlqDecode(s string, off int64) *struct{ Head int64; Tail int64 } {
	return vlqDecode(s, off)
}

// Like quic-vlq-decode but also rejects non-minimal encodings (required for frame types).
func quicVlqDecodeMin(s string, off int64) *struct{ Head int64; Tail int64 } {
	return vlqDecodeMin(s, off)
}

// Bytes needed to encode pn so the peer can recover it given our largest acknowledged packet.
func quicPnEncodeLen(pn int64, largestAcked int64) int64 {
	return pnEncodeLen(pn, largestAcked)
}

// Recover a full packet number from its truncated nbits encoding (RFC 9000 Appendix A.3).
func quicPnDecode(largest int64, truncated int64, nbits int64) int64 {
	return pnDecode(largest, truncated, nbits)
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

type FNewConnId struct {
	Seq int64
	Retire int64
	Cid string
	Token string
}

func (FNewConnId) isQFrame() {}

type FRetireConnId struct {
	Seq int64
}

func (FRetireConnId) isQFrame() {}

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
	if __xar_v, ok := __xar_m.(FNewConnId); ok {
		seq := __xar_v.Seq
		_ = seq
		ret := __xar_v.Retire
		_ = ret
		cid := __xar_v.Cid
		_ = cid
		tok := __xar_v.Token
		_ = tok
		return alCat(b1(24), vlq(seq), vlq(ret), b1(alLen(cid)), cid, tok)
	}
	if __xar_v, ok := __xar_m.(FRetireConnId); ok {
		seq := __xar_v.Seq
		_ = seq
		return alCat(b1(25), vlq(seq))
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

// Decode an ACK frame body (ECN counts are parsed and discarded for type 0x03).
// local
func decAck(s string, p int64, end int64, ecn bool) *struct{ Head QFrame; Tail int64 } {
	r := decAckRaw(s, p, end, ecn)
	if (r == nil) {
		return nil
	} else {
		return alCons(FAck{Delay: alHead(alHead(r)), Ranges: alTail(alHead(r))}, alTail(r))
	}
}

// Decode a STREAM frame body using the OFF/LEN/FIN bits of its type byte.
// local
func decStream(s string, p int64, end int64, ft int64) *struct{ Head QFrame; Tail int64 } {
	r := decStreamRaw(s, p, end, ft)
	if (r == nil) {
		return nil
	} else {
		meta := alHead(alHead(r))
		body := alTail(alHead(r))
		return alCons(FStream{Sid: alHead(meta), Off: alTail(meta), Data: alHead(body), Fin: alTail(body)}, alTail(r))
	}
}

// Decode a CONNECTION_CLOSE body (transport 0x1c carries the offending frame type).
// local
func decClose(s string, p int64, end int64, app bool) *struct{ Head QFrame; Tail int64 } {
	r := decCloseRaw(s, p, end, app)
	if (r == nil) {
		return nil
	} else {
		meta := alHead(alHead(r))
		return alCons(FConnClose{App: app, Code: alHead(meta), Ftype: alTail(meta), Reason: alTail(alHead(r))}, alTail(r))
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
	} else if (ft == 24) {
		r := decNewCidRaw(s, p, end)
		if (r == nil) {
			return nil
		} else {
			return alCons(FNewConnId{Seq: alHead(alHead(r)), Retire: alTail(alHead(r)), Cid: alHead(alHead(alTail(r))), Token: alTail(alHead(alTail(r)))}, alTail(alTail(r)))
		}
	} else if (ft == 25) {
		if (!(alTruthy(vlqOk(s, p, end)))) {
			return nil
		} else {
			return alCons(FRetireConnId{Seq: vlqAt(s, p)}, alWrap((p + vlqSizeAt(s, p))))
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

// True when the keys can protect packets (16 B AES-128-GCM or 32 B ChaCha20-Poly1305).
// local
func keysOk(k QKeys) bool {
	return ((alLen(qkeysKey(k)) == 16) || (alLen(qkeysKey(k)) == 32))
}

// Derive ChaCha20-Poly1305 packet keys from a traffic secret with the RFC 9001 labels.
func quicDeriveKeys(secret string) QKeys {
	return makeQkeys(
		tls.hkdfExpandLabel(secret, "quic key", "", 32),
		tls.hkdfExpandLabel(secret, "quic iv", "", 12),
		tls.hkdfExpandLabel(secret, "quic hp", "", 32),
	)
}

// Derive RFC 9001 AES-128-GCM packet keys (16-byte key/hp, 12-byte iv) for Initial and TLS_AES_128_GCM_SHA256.
func quicDeriveAes128Keys(secret string) QKeys {
	return makeQkeys(
		tls.hkdfExpandLabel(secret, "quic key", "", 16),
		tls.hkdfExpandLabel(secret, "quic iv", "", 12),
		tls.hkdfExpandLabel(secret, "quic hp", "", 16),
	)
}

// Derive packet keys matching the negotiated TLS 1.3 cipher suite (0x1301 AES-128-GCM or 0x1303 ChaCha20).
func quicDeriveKeysFor(cipher int64, secret string) QKeys {
	if (cipher == qc.cipherChacha20Poly1305()) {
		return quicDeriveKeys(secret)
	} else {
		return quicDeriveAes128Keys(secret)
	}
}

// RFC 9001 Section 5.2 Initial secrets (client . server) for the client's original DCID.
func quicInitialSecrets(odcid string) struct{ Head string; Tail string } {
	init := tls.hkdfExtract(hexc("38762cf7f55934b34d179ae6a4c80cadccbb7f0a"), odcid)
	return struct{ Head string; Tail string }{Head: tls.hkdfExpandLabel(init, "client in", "", 32), Tail: tls.hkdfExpandLabel(init, "server in", "", 32)}
}

// Build a protected 1-RTT short header packet (spin and key phase bits zero).
func quicProtectShort(dcid string, pn int64, largestAcked int64, payload string, k QKeys) string {
	return qc.protectShortRaw(dcid, pn, largestAcked, payload, qkeysKey(k), qkeysIv(k), qkeysHp(k))
}

// Build a protected long header packet; ptype 0 is Initial (with token) and 2 is Handshake.
func quicProtectLong(ptype int64, dcid string, scid string, token string, pn int64, largestAcked int64, payload string, k QKeys) string {
	return qc.protectLongRaw(
		ptype,
		dcid,
		scid,
		token,
		pn,
		largestAcked,
		payload,
		qkeysKey(k),
		qkeysIv(k),
		qkeysHp(k),
	)
}

// Parse the invariant and version 1 header fields of the first packet in s; short headers use
// short-dcid-len. Returns nil for malformed, Retry, 0-RTT-less version mismatches and truncation.
func quicParseHeader(s string, shortDcidLen int64) *QHdr {
	r := parseHdrRaw(s, shortDcidLen)
	if (r == nil) {
		return nil
	} else {
		return makeQhdr(
			hdrrawLong(r),
			hdrrawPtype(r),
			hdrrawDcid(r),
			hdrrawScid(r),
			hdrrawToken(r),
			hdrrawPnoff(r),
			hdrrawEnd(r),
		)
	}
}

// Remove header protection and authenticate the packet; nil on any failure, including nonzero
// reserved bits after unmasking and a short header Key Phase of 1 (key updates are not implemented).
func quicUnprotect(pkt string, h QHdr, k QKeys, largest int64) *QPacket {
	r := qc.unprotectRaw(
		pkt,
		qhdrPnoff(h),
		qhdrEnd(h),
		qhdrLong(h),
		qkeysKey(k),
		qkeysIv(k),
		qkeysHp(k),
		largest,
	)
	if (r == nil) {
		return nil
	} else {
		return makeQpacket(alHead(r), alHead(alTail(r)), alTail(alTail(r)))
	}
}

// Header protection removal and AEAD authentication leaving the reserved bits to the caller.
// local
func unprotectAny(pkt string, h QHdr, k QKeys, largest int64) *QPacket {
	r := qc.unprotectRawAny(
		pkt,
		qhdrPnoff(h),
		qhdrEnd(h),
		qhdrLong(h),
		qkeysKey(k),
		qkeysIv(k),
		qkeysHp(k),
		largest,
	)
	if (r == nil) {
		return nil
	} else {
		return makeQpacket(alHead(r), alHead(alTail(r)), alTail(alTail(r)))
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
	Dcid string
}

func makeQuicstats(state int64, cwnd int64, ssthresh int64, bif int64, sent int64, recv int64, lost int64, retx int64, dropped int64, srttUs int64, peerCode int64, localCode int64, streams int64, dcid string) QuicStats {
	return QuicStats{State: state, Cwnd: cwnd, Ssthresh: ssthresh, Bif: bif, Sent: sent, Recv: recv, Lost: lost, Retx: retx, Dropped: dropped, SrttUs: srttUs, PeerCode: peerCode, LocalCode: localCode, Streams: streams, Dcid: dcid}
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

type QDgrams struct {
	Items []struct{ Head string; Tail struct{ Head string; Tail []int64 } }
}

func (QDgrams) isQMsg() {}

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

type QMigrate struct {
	Reply AlPid[QReply]
	Tag int64
}

func (QMigrate) isQMsg() {}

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

type QRegCids struct {
	Conn AlPid[QMsg]
	Cids []string
}

func (QRegCids) isQMsg() {}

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

// One packet number space: numbering, received ranges and replay floor, sent packets, queued frames, CRYPTO
// stream state (reassembly chunks, contiguous offset, unparsed handshake bytes) and keys.
type QSpace struct {
	NextPn int64
	LargestRx int64
	RxRanges []struct{ Head int64; Tail int64 }
	RxFloor int64
	AckPending bool
	LargestAcked int64
	Sent Senttree[QFrame]
	Pending []QFrame
	CryptoTx int64
	CryptoRx Chunktree
	CryptoRxOff int64
	CryptoBuf string
	Tx QKeys
	Rx QKeys
}

func makeQspace(nextPn int64, largestRx int64, rxRanges []struct{ Head int64; Tail int64 }, rxFloor int64, ackPending bool, largestAcked int64, sent Senttree[QFrame], pending []QFrame, cryptoTx int64, cryptoRx Chunktree, cryptoRxOff int64, cryptoBuf string, tx QKeys, rx QKeys) QSpace {
	return QSpace{NextPn: nextPn, LargestRx: largestRx, RxRanges: rxRanges, RxFloor: rxFloor, AckPending: ackPending, LargestAcked: largestAcked, Sent: sent, Pending: pending, CryptoTx: cryptoTx, CryptoRx: cryptoRx, CryptoRxOff: cryptoRxOff, CryptoBuf: cryptoBuf, Tx: tx, Rx: rx}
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
	Streams map[int64]Qstream
	Sendq []int64
	NewStreams []int64
	Flow Qflow
	Cc Qcong
	Cnt Qcnt
	Hs Qhs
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
	Path qcc.Qpath
	Cids qcc.Qcids
	Rd *AlPid[QMsg]
}

func makeQconn(client bool, fd int64, ip string, port int64, dcid string, scid string, odcid string, cfg QuicConfig, state int64, sp0 QSpace, sp1 QSpace, sp2 QSpace, streams map[int64]Qstream, sendq []int64, newStreams []int64, flow Qflow, cc Qcong, cnt Qcnt, hs Qhs, reads []QPend, accepts []QPend, readys []QPend, endpoint *AlPid[QMsg], early []string, lastRx int64, errCode int64, errReason string, peerCode int64, localCode int64, closeReq *QPend, closeCode int64, closeReason string, closeDgram string, closeResends int64, closeDue bool, linger int64, discard int64, announced bool, born int64, rxBytes int64, txBytes int64, validated bool, pathResps int64, path qcc.Qpath, cids qcc.Qcids, rd *AlPid[QMsg]) QConn {
	return QConn{Client: client, Fd: fd, Ip: ip, Port: port, Dcid: dcid, Scid: scid, Odcid: odcid, Cfg: cfg, State: state, Sp0: sp0, Sp1: sp1, Sp2: sp2, Streams: streams, Sendq: sendq, NewStreams: newStreams, Flow: flow, Cc: cc, Cnt: cnt, Hs: hs, Reads: reads, Accepts: accepts, Readys: readys, Endpoint: endpoint, Early: early, LastRx: lastRx, ErrCode: errCode, ErrReason: errReason, PeerCode: peerCode, LocalCode: localCode, CloseReq: closeReq, CloseCode: closeCode, CloseReason: closeReason, CloseDgram: closeDgram, CloseResends: closeResends, CloseDue: closeDue, Linger: linger, Discard: discard, Announced: announced, Born: born, RxBytes: rxBytes, TxBytes: txBytes, Validated: validated, PathResps: pathResps, Path: path, Cids: cids, Rd: rd}
}

// Fresh packet number space with the given keys.
// local
func newSpace(tx QKeys, rx QKeys) QSpace {
	return makeQspace(0, -1, nil, 0, nil, -1, sntip(), nil, 0, cktip(), 0, "", tx, rx)
}

// Build connection state; RFC 9001 Initial keys (AES-128-GCM) come from the client's original DCID.
// local
func newConn(client bool, fd int64, ip string, port int64, dcid string, scid string, odcid string, cfg QuicConfig, seed string, now int64, endpoint *AlPid[QMsg], cipherPref int64, noMig bool, rd *AlPid[QMsg]) QConn {
	secs := quicInitialSecrets(odcid)
	ck := quicDeriveAes128Keys(alHead(secs))
	sk := quicDeriveAes128Keys(alTail(secs))
	priv := seedBytes(seed, "x25519")
	ms := quicconfigMaxStreams(cfg)
	flow := makeQflow(
		0,
		0,
		quicconfigMaxData(cfg),
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		ms,
		ms,
		0,
		0,
		2,
		nil,
		noMig,
	)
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
		qc.cipherAes128Gcm(),
		cipherPref,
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
		qcc.cubicNewCong(),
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
		qcc.emptyPath(seedBytes(seed, "path-secret")),
		qcc.cidsInit(scid),
		rd,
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
					qspaceWithSent(qspaceWithRx(qspaceWithTx(sp, noKeys()), noKeys()), sntip()),
					nil,
				),
				nil,
			),
		),
		qcongWithBif(cc, imax(0, alWrap((qcongBif(cc) - freed)))),
	)
}

// Record pn in the received ranges (keeping the 32 most recent) and raise the replay floor past evicted ranges.
func quicPnWindowAdd(rs []struct{ Head int64; Tail int64 }, floor int64, pn int64) struct{ Head []struct{ Head int64; Tail int64 }; Tail int64 } {
	return pnWindowAdd(rs, floor, pn)
}

// True when pn must be ignored: already received or below the replay floor (RFC 9000 Section 12.3).
func quicPnWindowDup(rs []struct{ Head int64; Tail int64 }, floor int64, pn int64) bool {
	return pnWindowDup(rs, floor, pn)
}

// Our RFC 9000 Section 18 transport parameters (the server also echoes original_destination_connection_id).
// local
func encodeTp(c QConn) string {
	cfg := qconnCfg(c)
	return encodeTpRaw(
		qconnClient(c),
		qconnOdcid(c),
		qconnScid(c),
		quicconfigIdleMs(cfg),
		quicconfigMaxData(cfg),
		quicconfigMaxStreamData(cfg),
		quicconfigMaxStreams(cfg),
		qflowLocalNoMig(qconnFlow(c)),
	)
}

// Apply and authenticate the peer's transport parameters, failing the connection on any violation.
// local
func applyPeerTp(c QConn, m map[int64]string) QConn {
	fl := peerTpFlow(m, qconnFlow(c), qconnClient(c), qconnDcid(c), qconnOdcid(c))
	if (fl == nil) {
		return fail(c, 8, "transport parameter error")
	} else {
		return qconnWithFlow(c, fl)
	}
}

// Start the client handshake by queueing a standard RFC 8446 TLS 1.3 ClientHello in the Initial space.
// local
func clientStart(c QConn) QConn {
	hs := qconnHs(c)
	ch := qc.quicBuildCh(
		qhsRandom(hs),
		qhsPriv(hs),
		quicconfigAlpn(qconnCfg(c)),
		encodeTp(c),
		qhsCipherPref(hs),
	)
	return queueCrypto(qconnWithHs(c, qhsWithTranscript(hs, ch)), 0, ch)
}

// Client: ServerHello -> cipher suite, X25519 or X25519MLKEM768 secret, handshake keys.
// local
func cliOnSh(c QConn, body string, raw string) QConn {
	hs := qconnHs(c)
	sh := qc.tlsParseSh(body, qhsCipherPref(hs))
	if (sh == nil) {
		return fail(c, 306, "bad ServerHello")
	} else {
		cipher := alHead(sh)
		shared := qc.quicCliKex(qhsPriv(hs), alTail(sh))
		if (alLen(shared) == 0) {
			return fail(c, 303, "degenerate key share")
		} else {
			tr := alCat(qhsTranscript(hs), raw)
			sec := hsSecrets(shared, sha256(tr))
			hs2 := qhsWithCipher(
				qhsWithStep(
					qhsWithSHs(
						qhsWithCHs(qhsWithHsSecret(qhsWithTranscript(hs, tr), nth(0, sec)), nth(1, sec)),
						nth(2, sec),
					),
					1,
				),
				cipher,
			)
			return installKeys(
				qconnWithHs(c, hs2),
				1,
				quicDeriveKeysFor(cipher, nth(1, sec)),
				quicDeriveKeysFor(cipher, nth(2, sec)),
			)
		}
	}
}

// Client: EncryptedExtensions -> ALPN check and peer transport parameters.
// local
func cliOnEe(c QConn, body string, raw string) QConn {
	ee := qc.tlsParseEe(body)
	if (ee == nil) {
		return fail(c, 306, "bad EncryptedExtensions")
	} else {
		alpn := alHead(ee)
		tpm := decodeTp(alTail(ee), 0, map[any]any{})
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

// Client: Certificate (X.509 DER Ed25519) -> extract public key and verify pin.
// local
func cliOnCert(c QConn, body string, raw string) QConn {
	pin := quicconfigPub(qconnCfg(c))
	pub := qc.tlsParseCert(body)
	hs := qconnHs(c)
	if ((pub == nil) || (!(alLen(pub) == 32))) {
		return fail(c, 298, "bad certificate")
	} else if ((alLen(pin) > 0) && (!(alEqual(pin, pub)))) {
		return fail(c, 298, "server key does not match pin")
	} else {
		return qconnWithHs(
			c,
			qhsWithStep(qhsWithPeerKey(qhsWithTranscript(hs, alCat(qhsTranscript(hs), raw)), pub), 3),
		)
	}
}

// Client: CertificateVerify -> Ed25519 proof of possession over the transcript.
// local
func cliOnCv(c QConn, body string, raw string) QConn {
	hs := qconnHs(c)
	th := sha256(qhsTranscript(hs))
	cv := qc.tlsParseCv(body)
	if ((cv == nil) ||
		(!(alHead(cv) == 2055)) ||
		(!(alLen(alTail(cv)) == 64)) ||
		(!(alTruthy(tls.ed25519Verify(qhsPeerKey(hs), cvContent(th), alTail(cv)))))) {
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
		cipher := qhsCipher(hs)
		c1 := queueCrypto(qconnWithHs(c, qhsWithStep(qhsWithTranscript(hs, tr), 5)), 1, cfin)
		c2 := installKeys(
			c1,
			2,
			quicDeriveKeysFor(cipher, alHead(aps)),
			quicDeriveKeysFor(cipher, alTail(aps)),
		)
		return qconnWithDiscard(qconnWithState(c2, 1), (qconnDiscard(c2) | 1))
	}
}

// Server: ClientHello -> ServerHello, full server flight, handshake and 1-RTT keys.
// local
func srvOnCh(c QConn, body string, raw string) QConn {
	cfg := qconnCfg(c)
	hs := qconnHs(c)
	ch := qc.tlsParseCh(body, quicconfigAlpn(cfg), qhsCipherPref(hs))
	if (!(qc.tlschparsedErr(ch) == 0)) {
		return fail(c, qc.tlschparsedErr(ch), "bad ClientHello")
	} else {
		tpm := decodeTp(qc.tlschparsedTp(ch), 0, map[any]any{})
		kx := qc.quicSrvKex(qhsPriv(hs), qc.tlschparsedPeerPub(ch))
		if (tpm == nil) {
			return fail(c, 8, "malformed transport parameters")
		} else if (alLen(alTail(kx)) == 0) {
			return fail(c, 303, "degenerate key share")
		} else {
			return srvFlight(applyPeerTp(c, tpm), hs, kx, ch, raw)
		}
	}
}

// Server flight after a valid ClientHello: ServerHello, EncryptedExtensions, Certificate,
// CertificateVerify and Finished with negotiated handshake and 1-RTT keys.
// local
func srvFlight(c0 QConn, hs Qhs, kx struct{ Head string; Tail string }, ch qc.Tlschparsed, raw string) QConn {
	if alTruthy(connDone(c0)) {
		return c0
	} else {
		cfg := qconnCfg(c0)
		cipher := qc.tlschparsedCipher(ch)
		sh := qc.tlsBuildSh(qhsRandom(hs), qc.tlschparsedSessionId(ch), cipher, kx.Head)
		tr1 := alCat(raw, sh)
		sec := hsSecrets(kx.Tail, sha256(tr1))
		ee := qc.tlsBuildEe(qc.tlschparsedAlpn(ch), encodeTp(c0))
		cert := qc.tlsBuildCert(qc.quicEd25519Cert(quicconfigSeed(cfg), quicconfigPub(cfg)))
		tr2 := alCat(tr1, ee, cert)
		cv := qc.tlsBuildCv(tls.ed25519Sign(quicconfigSeed(cfg), cvContent(sha256(tr2))))
		tr3 := alCat(tr2, cv)
		sfin := hsWrap(20, finishedMac(nth(2, sec), sha256(tr3)))
		tr4 := alCat(tr3, sfin)
		aps := apSecrets(nth(0, sec), sha256(tr4))
		hs2 := qhsWithCipher(
			qhsWithStep(
				qhsWithSHs(
					qhsWithCHs(qhsWithHsSecret(qhsWithTranscript(hs, tr4), nth(0, sec)), nth(1, sec)),
					nth(2, sec),
				),
				11,
			),
			cipher,
		)
		c1 := queueCrypto(qconnWithHs(c0, hs2), 0, sh)
		c2 := installKeys(
			c1,
			1,
			quicDeriveKeysFor(cipher, nth(2, sec)),
			quicDeriveKeysFor(cipher, nth(1, sec)),
		)
		c3 := queueCrypto(c2, 1, alCat(ee, cert, cv, sfin))
		return installKeys(
			c3,
			2,
			quicDeriveKeysFor(cipher, alTail(aps)),
			quicDeriveKeysFor(cipher, alHead(aps)),
		)
	}
}

// Queue NEW_CONNECTION_ID frames for newly minted local spare CIDs.
// local
func queueNewCids(c QConn, xs []struct{ Head int64; Tail struct{ Head string; Tail string } }) QConn {
	if (xs == nil) {
		return c
	} else {
		e := alHead(xs)
		return queueNewCids(
			queueFrame(
				c,
				2,
				FNewConnId{Seq: alHead(e), Retire: 0, Cid: alHead(alTail(e)), Token: alTail(alTail(e))},
			),
			alTail(xs),
		)
	}
}

// Server: client Finished -> established; HANDSHAKE_DONE + spare NEW_CONNECTION_IDs queued.
// local
func srvOnFin(c QConn, body string, raw string) QConn {
	hs := qconnHs(c)
	expect := finishedMac(qhsCHs(hs), sha256(qhsTranscript(hs)))
	if (!(alTruthy(ctEq(body, expect)))) {
		return fail(c, 307, "client Finished mismatch")
	} else {
		c1 := queueFrame(qconnWithHs(c, qhsWithStep(hs, 12)), 2, FHandshakeDone{})
		n := imin(2, imax(0, alWrap((qflowPeerAcl(qconnFlow(c1)) - 1))))
		r := qcc.cidsIssueLocal(qconnCids(c1), qcc.qpathSecret(qconnPath(c1)), n)
		c2 := queueNewCids(qconnWithCids(c1, alHead(r)), alTail(r))
		return qconnWithDiscard(qconnWithState(c2, 1), (qconnDiscard(c2) | 2))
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
func requeue(c QConn, i int64, p Qsent[QFrame]) QConn {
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
func ackEach(c QConn, i int64, ps []Qsent[QFrame], now int64) QConn {
	if (ps == nil) {
		return c
	} else {
		sp := cspace(c, i)
		p := alHead(ps)
		c1 := cset(c, i, qspaceWithSent(sp, snDel(qspaceSent(sp), qsentPn(p))))
		return ackEach(qconnWithCc(c1, qcc.cubicOnAck(qconnCc(c1), p, now)), i, alTail(ps), now)
	}
}

// Declare packets lost: release in-flight bytes, requeue their frames and react once to congestion.
// local
func declareLost(c QConn, i int64, ps []Qsent[QFrame], latest int64, now int64) QConn {
	if (ps == nil) {
		return qconnWithCc(c, qcc.cubicOnLoss(qconnCc(c), latest, now))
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
func belowLargestAcked(sp QSpace) []any {
	result := snRangeDesc(qspaceSent(sp), -1, alWrap((qspaceLargestAcked(sp) - 1)), nil)
	alAssert(alTruthy(qsent(qframe)), "ensures")
	return result
}

// Run packet- and time-threshold loss detection on space i.
// local
func detectLoss(c QConn, i int64, now int64) QConn {
	sp := cspace(c, i)
	la := qspaceLargestAcked(sp)
	if (la < 0) {
		return c
	} else {
		lost := lostPackets(belowLargestAcked(sp), la, alWrap((now - lossDelay(qconnCc(c)))), nil)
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
			c1 := ackEach(c, i, acked, now)
			lp := snGet(sent, largest)
			c2 := func() any { if (lp == nil) { return c1 }; return qconnWithCc(c1, qcc.cubicRttUpdate(qconnCc(c1), alWrap((now - qsentTime(lp))))) }()
			sp2 := cspace(c2, i)
			c3 := cset(c2, i, qspaceWithLargestAcked(sp2, imax(largest, qspaceLargestAcked(sp2))))
			c4 := qconnWithCc(c3, qcongWithPtoCount(qconnCc(c3), 0))
			return detectLoss(c4, i, now)
		}
	}
}

// Earliest time-threshold loss deadline for space i, or -1.
// local
func lossDeadline(c QConn, i int64) int64 {
	return lossDeadlineLoop(belowLargestAcked(cspace(c, i)), lossDelay(qconnCc(c)), -1)
}

// PTO deadline for space i (backoff 2^pto-count), or -1 when nothing is in flight.
// local
func ptoDeadline(c QConn, i int64) int64 {
	sp := cspace(c, i)
	ls := snTmax(qspaceSent(sp))
	if ((ls < 0) || (!alTruthy(keysOk(qspaceTx(sp))))) {
		return -1
	} else {
		return alWrap((ls + alWrap((ptoPeriod(qconnCc(c), i) * alWrap(alShl(1, imin(10, qcongPtoCount(qconnCc(c)))))))))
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

// Replace stream sid.
// local
func putStream(c QConn, st Qstream) QConn {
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

// Count a closed peer stream and raise MAX_STREAMS when half the window has been used.
// local
func creditStreams(c QConn, uni bool) QConn {
	r := flowCreditStreams(qconnFlow(c), quicconfigMaxStreams(qconnCfg(c)), uni)
	c1 := qconnWithFlow(c, alHead(r))
	if (alTail(r) > 0) {
		return queueFrame(c1, 2, FMaxStreams{Bidi: (!alTruthy(uni)), Limit: alTail(r)})
	} else {
		return c1
	}
}

// Accept STREAM data for an existing stream with flow control and final size checks.
// local
func streamRx(c QConn, sid int64, off int64, d string, fin bool) QConn {
	r := streamRxStep(alGet(qconnStreams(c), sid), qconnFlow(c), off, d, fin)
	if (streamrxresErr(r) >= 0) {
		return fail(c, streamrxresErr(r), streamrxresMsg(r))
	} else {
		return qconnWithFlow(putStream(c, streamrxresSt(r)), streamrxresFl(r))
	}
}

// Validate a receive-side stream frame (STREAM, RESET_STREAM, STREAM_DATA_BLOCKED), implicitly opening peer streams.
// local
func recvPartFrame(c QConn, sid int64, what string) QConn {
	local := localSid(c, sid)
	uni := uniSid(sid)
	fl := qconnFlow(c)
	idx := alShr(sid, 2)
	if (alTruthy(local) && alTruthy(uni)) {
		return fail(c, 5, alCat(what, " on send-only stream"))
	} else if alHas(qconnStreams(c), sid) {
		return c
	} else if alTruthy(local) {
		if (idx < qflowNextBidi(fl)) {
			return c
		} else {
			return fail(c, 5, alCat(what, " on unopened stream"))
		}
	} else {
		cnt := func() any { if alTruthy(uni) { return qflowPeerUniCount(fl) }; return qflowPeerBidiCount(fl) }()
		lim := func() any { if alTruthy(uni) { return qflowOurMaxUni(fl) }; return qflowOurMaxBidi(fl) }()
		if (idx < cnt) {
			return c
		} else if (idx >= lim) {
			return fail(c, 4, "stream limit exceeded")
		} else {
			return openPeerStreams(c, uni, cnt, idx)
		}
	}
}

// Route a STREAM frame, opening peer streams implicitly and enforcing direction and limits.
// local
func onStream(c QConn, sid int64, off int64, d string, fin bool) QConn {
	c1 := recvPartFrame(c, sid, "STREAM")
	if (alTruthy(connDone(c1)) || (!(alHas(qconnStreams(c1), sid)))) {
		return c1
	} else {
		return streamRx(c1, sid, off, d, fin)
	}
}

// RESET_STREAM from the peer: validate final size and flow limits (RFC 9000 Sections 4.5, 19.4),
// drop buffered data, return credit and collect the stream once both directions are done.
// local
func onReset(c QConn, sid int64, code int64, final int64) QConn {
	c1 := recvPartFrame(c, sid, "RESET_STREAM")
	if (alTruthy(connDone(c1)) || (!(alHas(qconnStreams(c1), sid)))) {
		return c1
	} else {
		r := streamResetStep(alGet(qconnStreams(c1), sid), qconnFlow(c1), code, final)
		if (streamresetresErr(r) >= 0) {
			return fail(c1, streamresetresErr(r), streamresetresMsg(r))
		} else if (streamresetresCredit(r) < 0) {
			return c1
		} else {
			st2 := streamresetresSt(r)
			c2 := qconnWithFlow(putStream(c1, st2), streamresetresFl(r))
			return maybeGc(consumeCredit(c2, st2, streamresetresCredit(r)), sid)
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

// Validate DATA_BLOCKED, STREAM_DATA_BLOCKED and STREAMS_BLOCKED (RFC 9000 Sections 19.12..19.14).
// local
func onBlocked(c QConn, kind int64, sid int64) QConn {
	if (kind == 21) {
		return recvPartFrame(c, sid, "STREAM_DATA_BLOCKED")
	} else {
		return c
	}
}

// Queue RETIRE_CONNECTION_ID frames for sequence numbers retired by retire_prior_to.
// local
func queueRetires(c QConn, seqs []int64) QConn {
	if (seqs == nil) {
		return c
	} else {
		return queueRetires(queueFrame(c, 2, FRetireConnId{Seq: alHead(seqs)}), alTail(seqs))
	}
}

// Validate and apply a peer NEW_CONNECTION_ID frame (RFC 9000 Section 19.15).
// local
func onNewConnId(c QConn, seq int64, ret int64, cid string, tok string) QConn {
	if ((seq < 1) ||
		(ret < 0) ||
		(ret > seq) ||
		(alLen(cid) < 1) ||
		(alLen(cid) > 20) ||
		(!(alLen(tok) == 16))) {
		return fail(c, 7, "invalid NEW_CONNECTION_ID")
	} else {
		r := qcc.cidsOnPeerNew(qconnCids(c), qconnDcid(c), seq, ret, cid, tok)
		c1 := qconnWithDcid(qconnWithCids(c, alHead(r)), alHead(alTail(r)))
		return queueRetires(c1, alTail(alTail(r)))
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
	if __xar_v, ok := __xar_m.(FNewConnId); ok {
		seq := __xar_v.Seq
		_ = seq
		ret := __xar_v.Retire
		_ = ret
		cid := __xar_v.Cid
		_ = cid
		tok := __xar_v.Token
		_ = tok
		return onNewConnId(c, seq, ret, cid, tok)
	}
	if __xar_v, ok := __xar_m.(FRetireConnId); ok {
		seq := __xar_v.Seq
		_ = seq
		r := qcc.cidsRetireLocal(qconnCids(c), seq)
		if (!(alTail(r) == 0)) {
			return fail(c, 10, "invalid RETIRE_CONNECTION_ID")
		} else {
			return qconnWithCids(c, alHead(r))
		}
	}
	if __xar_v, ok := __xar_m.(FPathChallenge); ok {
		d := __xar_v.Data
		_ = d
		return onPathChallenge(c, d)
	}
	if __xar_v, ok := __xar_m.(FPathResponse); ok {
		d := __xar_v.Data
		_ = d
		if ((alLen(qcc.qpathChallenge(qconnPath(c))) > 0) && alEqual(d, qcc.qpathChallenge(qconnPath(c)))) {
			return qconnWithPath(c, qcc.pathClear(qconnPath(c)))
		} else {
			return c
		}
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
	dcidOk := alOr(
		qcc.cidsHasLocal(qconnCids(c), dcid),
		func() any {
			return ((!alTruthy(qconnClient(c))) && (i < 2) && alEqual(dcid, qconnOdcid(c)))
		},
	)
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

// Find a PATH_RESPONSE matching want in fs.
// local
func hasPathResp(fs []QFrame, want string) bool {
	if (fs == nil) {
		return nil
	} else {
		__xar_m := alHead(fs)
		if __xar_v, ok := __xar_m.(FPathResponse); ok {
			d := __xar_v.Data
			_ = d
			if alEqual(d, want) {
				return true
			} else {
				return hasPathResp(alTail(fs), want)
			}
		}
		return hasPathResp(alTail(fs), want)
	}
}

// Extract the first PATH_CHALLENGE token in fs, or "".
// local
func firstPathChal(fs []QFrame) string {
	if (fs == nil) {
		return ""
	} else {
		__xar_m := alHead(fs)
		if __xar_v, ok := __xar_m.(FPathChallenge); ok {
			d := __xar_v.Data
			_ = d
			return d
		}
		return firstPathChal(alTail(fs))
	}
}

// Handle an authenticated 1-RTT datagram from a new peer address (RFC 9000 Section 9):
// drop unauthenticated or replayed (duplicate PN) packets before touching candidate state, promote on
// matching PATH_RESPONSE (resetting CC/RTT on IP change per Section 9.4), else probe padded to 1200 B
// when the 3x anti-amplification budget allows (RFC 9000 Section 8.2.1).
// local
func onMigDgram(c QConn, d string, ip string, port int64, now int64) QConn {
	if (!(qconnState(c) == 1)) {
		return c
	} else {
		h := quicParseHeader(d, 8)
		if ((h == nil) ||
			alTruthy(qhdrLong(h)) ||
			(!(alTruthy(qcc.cidsHasLocal(qconnCids(c), qhdrDcid(h))))) ||
			(!alTruthy(keysOk(qspaceRx(qconnSp2(c)))))) {
			return c
		} else {
			sp2 := qconnSp2(c)
			up := quicUnprotect(d, h, qspaceRx(sp2), qspaceLargestRx(sp2))
			if ((up == nil) ||
				alTruthy(quicPnWindowDup(qspaceRxRanges(sp2), qspaceRxFloor(sp2), qpacketPn(up)))) {
				return c
			} else {
				fs := quicDecodeFrames(qpacketPayload(up))
				if (fs == nil) {
					return c
				} else {
					p0 := qconnPath(c)
					if (alEqual(ip, qcc.qpathIp(p0)) &&
						(port == qcc.qpathPort(p0)) &&
						(alLen(qcc.qpathChallenge(p0)) > 0) &&
						alTruthy(hasPathResp(fs, qcc.qpathChallenge(p0)))) {
						c1 := qconnWithCc(c, qcc.cubicOnPathChange(qconnCc(c), qconnIp(c), ip))
						return acceptPacket(
							qconnWithPath(qconnWithPort(qconnWithIp(c1, ip), port), qcc.pathClear(p0)),
							2,
							h,
							up,
							now,
						)
					} else {
						p1 := qcc.pathStartProbe(p0, ip, port, alLen(d), now)
						chal := qcc.qpathChallenge(p1)
						rchal := firstPathChal(fs)
						pfs := func() any { if (alLen(rchal) > 0) { return []any{FPathResponse{Data: rchal}, FPathChallenge{Data: chal}} }; return []any{FPathChallenge{Data: chal}} }()
						pn := qspaceNextPn(sp2)
						la := qspaceLargestAcked(sp2)
						raw := quicEncodeFrames(pfs)
						pl := func() any { if alTruthy(qcc.pathAmpOk(p1, 1200)) { return padShort1200(raw, alLen(qconnDcid(c)), pn, la) }; return raw }()
						ppkt := quicProtectShort(qconnDcid(c), pn, la, pl, qspaceTx(sp2))
						ok := qcc.pathAmpOk(p1, alLen(ppkt))
						p2 := func() any { if alTruthy(ok) { return qcc.qpathWithProbe(qcc.pathAddTx(p1, alLen(ppkt)), ppkt) }; return p1 }()
						c1 := func() any { if alTruthy(ok) { return cset(c, 2, qspaceWithNextPn(sp2, alWrap((pn + 1)))) }; return c }()
						return acceptPacket(qconnWithPath(c1, p2), 2, h, up, now)
					}
				}
			}
		}
	}
}

// Entry point for a datagram from the network; closing connections answer with CONNECTION_CLOSE.
// local
func onDgram(c QConn, d string, ip string, port int64, now int64) QConn {
	if (!(alEqual(ip, qconnIp(c)) && (port == qconnPort(c)))) {
		return onMigDgram(c, d, ip, port, now)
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

// Process a batch of datagrams returned by udp-recv-batch.
// local
func onDgrams(c QConn, ds []struct{ Head string; Tail struct{ Head string; Tail []int64 } }, now int64) QConn {
	if (ds == nil) {
		return c
	} else {
		it := alHead(ds)
		return onDgrams(
			onDgram(c, alHead(it), alHead(alTail(it)), alHead(alTail(alTail(it))), now),
			alTail(ds),
			now,
		)
	}
}

// Test hook: process frames as the payload of one packet in space i of a fresh connection (space 2
// starts established) and report (err-code close-space streams rx-data buffered-bytes chunks
// contiguous-offset accept-queue app-pending rx-max-data).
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
		0,
		nil,
		nil,
	)
	c := framesLoop(func() any { if (i == 2) { return qconnWithState(c0, 1) }; return c0 }(), i, fs, 0)
	sp := cspace(c, i)
	cr := qspaceCryptoRx(sp)
	tot := streamTotalsMap(qconnStreams(c), mapKeys(qconnStreams(c)), 0, 0, 0)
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
			0,
			nil,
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
func debugSent(pn int64, hi int64, step int64, st Senttree[QFrame]) Senttree[QFrame] {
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
				0,
				nil,
				nil,
			),
			1,
		),
		2,
		k,
		k,
	)
	sp := cspace(c0, 2)
	sent := debugSent(0, n, imax(step, 1), sntip())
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

// Feed (dgram . (ip . port)) migration test datagrams into c.
// local
func debugMigLoop(c QConn, ds []struct{ Head string; Tail struct{ Head string; Tail int64 } }, now int64) QConn {
	if (ds == nil) {
		return c
	} else {
		x := alHead(ds)
		return debugMigLoop(
			onDgram(c, alHead(x), alHead(alTail(x)), alTail(alTail(x)), now),
			alTail(ds),
			alWrap((now + 1000)),
		)
	}
}

// Test hook: run 1-RTT migration datagrams against an established connection seeded with seed
// (peer 10.0.0.1:4433, cwnd=60000, srtt=20ms) and return (ip port cwnd srtt challenge probe-len).
func quicDebugMig(cfg QuicConfig, seed string, ds []struct{ Head string; Tail struct{ Head string; Tail int64 } }) []string {
	k := quicDeriveKeys(sha256("acr_quic debug mig"))
	cc0 := qcongWithSrtt(qcongWithCwnd(qcc.cubicNewCong(), 60000), 20000000)
	c0 := qconnWithCc(
		installKeys(
			qconnWithState(
				newConn(
					nil,
					-1,
					"10.0.0.1",
					4433,
					"peerscid",
					"ourscid1",
					"origdcid",
					cfg,
					seed,
					0,
					nil,
					0,
					nil,
					nil,
				),
				1,
			),
			2,
			k,
			k,
		),
		cc0,
	)
	c := debugMigLoop(c0, ds, 1000)
	return []any{
		qconnIp(c),
		alStr(qconnPort(c)),
		alStr(qcongCwnd(qconnCc(c))),
		alStr(qcongSrtt(qconnCc(c))),
		qcc.qpathChallenge(qconnPath(c)),
		alStr(alLen(qcc.qpathProbe(qconnPath(c)))),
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
		return struct{ Head []QFrame; Tail []QFrame }{Head: acc, Tail: nil}
	} else {
		n := alLen(quicEncodeFrame(alHead(fs)))
		if (n > room) {
			return struct{ Head []QFrame; Tail []QFrame }{Head: acc, Tail: fs}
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
		return struct{ Head QConn; Tail []QFrame }{Head: c, Tail: acc}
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
		return struct{ Head QConn; Tail []QFrame }{Head: cset(c, i, sp1), Tail: ack}
	} else {
		tp := takePending(qspacePending(sp1), room, nil)
		taken := alHead(tp)
		used := alLen(quicEncodeFrames(taken))
		c0 := cset(c, i, qspaceWithPending(sp1, alTail(tp)))
		c1 := qconnWithPathResps(c0, imax(0, alWrap((qconnPathResps(c0) - countPathResps(taken, 0)))))
		if ((i == 2) && (qconnState(c) == 1)) {
			fr := fillStreams(c1, alWrap((room - used)), nil, 0)
			return struct{ Head QConn; Tail []QFrame }{Head: alHead(fr), Tail: append(ack, reverse(taken), reverse(alTail(fr)))}
		} else {
			return struct{ Head QConn; Tail []QFrame }{Head: c1, Tail: append(ack, reverse(taken))}
		}
	}
}

// True when fs contains PATH_CHALLENGE or PATH_RESPONSE (must be padded to 1200 B per RFC 9000 Section 8.2.1).
// local
func hasPathFrame(fs []QFrame) bool {
	if (fs == nil) {
		return nil
	} else {
		__xar_m := alHead(fs)
		if _, ok := __xar_m.(FPathChallenge); ok {
			return true
		}
		if _, ok := __xar_m.(FPathResponse); ok {
			return true
		}
		return hasPathFrame(alTail(fs))
	}
}

// Protect frames as the next packet of space i and return (updated-conn . wire-packet-or-empty-if-dropped).
// local
func buildPacket(c QConn, i int64, fs []QFrame, now int64) struct{ Head QConn; Tail string } {
	sp := cspace(c, i)
	pn := qspaceNextPn(sp)
	la := qspaceLargestAcked(sp)
	elic := framesEliciting(fs)
	raw := quicEncodeFrames(fs)
	payload := func() any {
		if (i == 0) {
			return padMin(raw, 1162)
		} else if ((i == 2) && alTruthy(hasPathFrame(fs)) && alTruthy(ampOk(c, 1200))) {
			return padShort1200(raw, alLen(qconnDcid(c)), pn, la)
		} else {
			return raw
		}
	}()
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
	return struct{ Head QConn; Tail string }{Head: addTx(qconnWithCnt(qconnWithCc(cset(c, i, sp2), cc2), cnt2), alLen(pkt)), Tail: func() any { if alTruthy(drop) { return "" }; return pkt }()}
}

// Transmit a reversed packet list: direct sendto for 1 packet, sendmmsg(2) batch for 2+.
// local
// !caps: !io
func txBatch(c QConn, acc []string) int64 {
	if (acc == nil) {
		return 0
	} else if (alTail(acc) == nil) {
		acr_net.acrUdpSendToOpt(qconnFd(c), qconnIp(c), qconnPort(c), alHead(acc), 0)
		return 1
	} else {
		return acr_net.udpSendBatch(qconnFd(c), qconnIp(c), qconnPort(c), reverse(acc), 0)
	}
}

// Collect packets for space i up to burst cap and transmit them via sendmmsg(2) batching.
// local
// !caps: !io
func flushBatch(c QConn, i int64, now int64, n int64, lim int64, acc []string) QConn {
	if ((n >= lim) ||
		(!(alTruthy(keysOk(qspaceTx(cspace(c, i)))))) ||
		(!(alTruthy(ampOk(c, maxPkt()))))) {
		txBatch(c, acc)
		return c
	} else {
		r := nextPacket(c, i)
		fs := alTail(r)
		if (fs == nil) {
			txBatch(alHead(r), acc)
			return alHead(r)
		} else {
			bp := buildPacket(alHead(r), i, fs, now)
			return flushBatch(
				alHead(bp),
				i,
				now,
				alWrap((n + 1)),
				lim,
				func() any { if (alLen(alTail(bp)) > 0) { return alCons(alTail(bp), acc) }; return acc }(),
			)
		}
	}
}

// Send packets in space i honouring CUBIC paced burst cap and anti-amplification budget.
// local
// !caps: !io
func flushSpace(c QConn, i int64, now int64, n int64) QConn {
	return flushBatch(
		c,
		i,
		now,
		n,
		func() any { if (i == 2) { return qcc.cubicBurstCap(qconnCc(c)) }; return 16 }(),
		nil,
	)
}

// Send any pending migration PATH_CHALLENGE/PATH_RESPONSE probe to the candidate peer address.
// local
// !caps: !io
func flushMigProbe(c QConn) QConn {
	p := qconnPath(c)
	pkt := qcc.qpathProbe(p)
	if (alLen(pkt) == 0) {
		return c
	} else {
		acr_net.acrUdpSendToOpt(qconnFd(c), qcc.qpathIp(p), qcc.qpathPort(p), pkt, 0)
		return qconnWithPath(c, qcc.qpathWithProbe(p, ""))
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
		return applyDiscards(flushSpace(flushSpace(flushSpace(flushMigProbe(c), 0, now, 0), 1, now, 0), 2, now, 0))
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

// Raise the stream and connection receive windows after the application consumed n bytes.
// local
func consumeCredit(c QConn, st Qstream, n int64) QConn {
	cfg := qconnCfg(c)
	r := flowConsumeCredit(st, qconnFlow(c), quicconfigMaxStreamData(cfg), quicconfigMaxData(cfg), n)
	c1 := qconnWithFlow(putStream(c, creditresSt(r)), creditresFl(r))
	c2 := func() any { if (creditresSmax(r) > 0) { return queueFrame(c1, 2, FMaxStreamData{Sid: qstreamId(st), Limit: creditresSmax(r)}) }; return c1 }()
	if (creditresCmax(r) > 0) {
		return queueFrame(c2, 2, FMaxData{Limit: creditresCmax(r)})
	} else {
		return c2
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
		qconnDcid(c),
	)
}

// Open a local stream if the peer's stream limit allows; returns (conn . sid or -1).
// local
func apiOpen(c QConn, bidi bool) struct{ Head QConn; Tail int64 } {
	if (!(qconnState(c) == 1)) {
		return struct{ Head QConn; Tail int64 }{Head: c, Tail: -1}
	} else {
		r := flowOpenStream(qconnFlow(c), qconnClient(c), bidi, quicconfigMaxStreamData(qconnCfg(c)))
		if (r == nil) {
			return struct{ Head QConn; Tail int64 }{Head: c, Tail: -1}
		} else {
			return struct{ Head QConn; Tail int64 }{Head: qconnWithFlow(putStream(c, alTail(r)), alHead(r)), Tail: qstreamId(alTail(r))}
		}
	}
}

// Buffer application data (and FIN) on a stream we may send on.
// local
func apiSend(c QConn, sid int64, data string, fin bool) struct{ Head QConn; Tail bool } {
	if ((!(alHas(qconnStreams(c), sid))) || (!(qconnState(c) == 1))) {
		return struct{ Head QConn; Tail bool }{Head: c, Tail: nil}
	} else {
		st := alGet(qconnStreams(c), sid)
		if (alTruthy(qstreamTxFin(st)) ||
			alTruthy(qstreamTxReset(st)) ||
			(alTruthy(uniSid(sid)) && (!(alTruthy(localSid(c, sid)))))) {
			return struct{ Head QConn; Tail bool }{Head: c, Tail: nil}
		} else {
			return struct{ Head QConn; Tail bool }{Head: enqueueSend(
				putStream(c, qstreamWithTxFin(qstreamWithTxBuf(st, alCat(qstreamTxBuf(st), data)), fin)),
				sid,
			), Tail: true}
		}
	}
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
				QConnDown{Cids: func() any { if (qconnState(c2) == 2) { return []any{qconnOdcid(c2)} }; return alCons(qconnOdcid(c2), qcc.cidsLocalList(qconnCids(c2))) }()},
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
			if __xar_v, ok := __xar_m.(QDgrams); ok {
				ds := __xar_v.Items
				_ = ds
				return drainDgrams(onDgrams(c, ds, sysTimeNs()), alWrap((n + alLen(ds))))
			}
			panic("non-exhaustive")
		}
	}
}

// Rebind the client UDP socket to a fresh ephemeral port and initiate RFC 9000 Section 9 active
// migration: refuse if peer sent disable_active_migration (0x0c) or no unused spare peer CID exists
// (Section 9.5), rotate DCID, retire the old CID, and send a padded PATH_CHALLENGE awaiting response.
// local
// !caps: (!io !actors)
func apiMigrate(c QConn) struct{ Head QConn; Tail bool } {
	if ((!alTruthy(qconnClient(c))) ||
		(!(qconnState(c) == 1)) ||
		alTruthy(qflowPeerNoMig(qconnFlow(c)))) {
		return struct{ Head QConn; Tail bool }{Head: c, Tail: nil}
	} else {
		popped := qcc.cidsPopPeer(qconnCids(c))
		if (popped == nil) {
			return struct{ Head QConn; Tail bool }{Head: c, Tail: nil}
		} else {
			v6 := (bytesFindByte(qconnIp(c), 0, 58) >= 0)
			b := acr_net.acrUdpBindOpt(func() any { if alTruthy(v6) { return "::" }; return "0.0.0.0" }(), 0)
			if (b == nil) {
				return struct{ Head QConn; Tail bool }{Head: c, Tail: nil}
			} else {
				nfd := alHead(b)
				me := self()
				nrd := spawn(
					func() any {
						return readerStart(nfd, me)
					},
					nil,
				)
				_m := monitor(nrd)
				oldRd := qconnRd(c)
				_cl := func() any { if (oldRd == nil) { return true }; return closeAfterReader(oldRd, qconnFd(c)) }()
				nt := qcc.pathNextToken(qconnPath(c), qconnIp(c), qconnPort(c))
				p1 := qcc.pathRecordClientChal(alHead(nt), alTail(nt), sysTimeNs())
				c1 := qconnWithDcid(
					qconnWithCids(qconnWithPath(qconnWithRd(qconnWithFd(c, nfd), nrd), p1), alHead(popped)),
					alTail(alTail(popped)),
				)
				c2 := queueFrame(
					queueFrame(c1, 2, FPathChallenge{Data: alTail(nt)}),
					2,
					FRetireConnId{Seq: alHead(alTail(popped))},
				)
				return struct{ Head QConn; Tail bool }{Head: c2, Tail: true}
			}
		}
	}
}

// Synchronize newly issued or retired local CIDs with the endpoint's routing table before flushing.
// local
// !caps: !actors
func syncEpCids(c QConn) QConn {
	ep := qconnEndpoint(c)
	cs := qconnCids(c)
	if ((ep == nil) || ((qcc.qcidsEpReg(cs) == nil) && (qcc.qcidsEpUnreg(cs) == nil))) {
		return c
	} else {
		if (qcc.qcidsEpReg(cs) == nil) {
			_ = nil
		} else {
			send(ep, QRegCids{Conn: self(), Cids: qcc.qcidsEpReg(cs)})
		}
		if (qcc.qcidsEpUnreg(cs) == nil) {
			_ = nil
		} else {
			send(ep, QConnDown{Cids: qcc.qcidsEpUnreg(cs)})
		}
		return qconnWithCids(c, qcc.cidsClearEp(cs))
	}
}

// Answer every pending call before the connection actor exits and close client reader/socket if owned.
// local
// !caps: (!io !actors)
func connExit(c QConn) AlSym {
	service(c, alWrap((sysTimeNs() + 1000000000000000)))
	{
		rd := qconnRd(c)
		if (alTruthy(qconnClient(c)) && (!(rd == nil))) {
			closeAfterReader(rd, qconnFd(c))
		}
	}
	return alSym("closed")
}

// After any event: close handling, endpoint CID sync, transmission, call servicing, then wait.
// local
// !caps: (!io !actors)
func connStep(c QConn) AlSym {
	now := sysTimeNs()
	c1 := syncEpCids(checkClose(c, now))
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
		if __xar_v, ok := __xar_m.(QDgrams); ok {
			ds := __xar_v.Items
			_ = ds
			return connStep(drainDgrams(onDgrams(c, ds, sysTimeNs()), 0))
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
		if __xar_v, ok := __xar_m.(QMigrate); ok {
			reply := __xar_v.Reply
			_ = reply
			tag := __xar_v.Tag
			_ = tag
			r := apiMigrate(c)
			send(reply, QRBool{Tag: tag, Ok: alTail(r)})
			return connStep(alHead(r))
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

// Forward batched datagrams from the UDP socket via recvmmsg(2) until the owner exits or kills the reader.
// local
// !caps: (!io !actors)
func readerLoop(fd int64, target AlPid[QMsg]) AlSym {
	batch := acr_net.udpRecvBatch(fd, 4096, 16, 100)
	if (batch == nil) {
		_ = nil
	} else if (alTail(batch) == nil) {
		r := alHead(batch)
		send(target, QDgram{Data: alHead(r), Ip: alHead(alTail(r)), Port: alHead(alTail(alTail(r)))})
	} else {
		send(target, QDgrams{Items: batch})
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

// Client connection actor: own the UDP socket and reader, run the connection (conn-exit closes socket/reader).
// local
// !caps: (!io !actors)
func clientActor(fd int64, ip string, port int64, cfg QuicConfig, seed string, cipherPref int64) AlSym {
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
	c := newConn(true, fd, ip, port, dcid, scid, dcid, cfg, seed, sysTimeNs(), nil, cipherPref, nil, rd)
	return connStep(clientStart(c))
}

// Server connection actor: created by the endpoint for a new client Initial.
// local
// !caps: (!io !actors)
func serverActor(fd int64, ip string, port int64, peerScid string, odcid string, scid string, cfg QuicConfig, seed string, ep AlPid[QMsg], cipherPref int64, noMig bool) AlSym {
	return connLoop(
		newConn(
			nil,
			fd,
			ip,
			port,
			peerScid,
			scid,
			odcid,
			cfg,
			seed,
			sysTimeNs(),
			ep,
			cipherPref,
			noMig,
			nil,
		),
	)
}

// Listener state: socket, routing table DCID -> connection, monitored live server connection actors,
// accept queue, waiters, optional TLS 1.3 cipher preference and disable_active_migration flag.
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
	CipherPref int64
	NoMig bool
}

func makeQep(fd int64, port int64, cfg QuicConfig, conns map[string]AlPid[QMsg], live map[AlPid[QMsg]]int64, ready []AlPid[QMsg], waiters []QPend, stopping *QPend, kills int64, cipherPref int64, noMig bool) QEp {
	return QEp{Fd: fd, Port: port, Cfg: cfg, Conns: conns, Live: live, Ready: ready, Waiters: waiters, Stopping: stopping, Kills: kills, CipherPref: cipherPref, NoMig: noMig}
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

// True when a new connection's first packet authenticates under RFC 9001 AES-128-GCM Initial keys
// of its DCID and carries CRYPTO data; checked before any actor or routing entry exists.
// local
func initialOk(d string, h QHdr) bool {
	k := quicDeriveAes128Keys(alHead(quicInitialSecrets(qhdrDcid(h))))
	up := quicUnprotect(d, h, k, -1)
	fs := func() any { if (up == nil) { return nil }; return quicDecodeFrames(qpacketPayload(up)) }()
	return ((!(fs == nil)) && alTruthy(hasCrypto(fs)))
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
			cp := qepCipherPref(ep)
			nm := qepNoMig(ep)
			pscid := qhdrScid(h)
			pid := spawn(
				func() any {
					return serverActor(fd, ip, port, pscid, dcid, scid, cfg, seed, me, cp, nm)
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

// Route a batch of datagrams returned by udp-recv-batch.
// local
// !caps: (!io !actors !fs-ro)
func epRouteBatch(ep QEp, ds []struct{ Head string; Tail struct{ Head string; Tail []int64 } }) QEp {
	if (ds == nil) {
		return ep
	} else {
		it := alHead(ds)
		return epRouteBatch(
			epRoute(ep, alHead(it), alHead(alTail(it)), alHead(alTail(alTail(it)))),
			alTail(ds),
		)
	}
}

// A server connection actor exited: forget it, remove it from the ready queue and drop its routing keys.
// local
func epDown(ep QEp, p AlPid[QMsg]) QEp {
	conns := qepConns(ep)
	live := qepLive(ep)
	return qepWithReady(
		qepWithLive(
			qepWithConns(ep, mapDelKeys(conns, mapKeysFor(conns, mapKeys(conns), p, nil))),
			func() any { if alHas(live, p) { return alDel(live, p) }; return live }(),
		),
		listDropEq(qepReady(ep), p, nil),
	)
}

// Remove routing entries of a closed connection.
// local
func epForget(conns map[string]AlPid[QMsg], cids []string) map[string]AlPid[QMsg] {
	return mapDelKeys(conns, cids)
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
			if __xar_v, ok := __xar_m.(QDgrams); ok {
				ds := __xar_v.Items
				_ = ds
				return epLoop(epRouteBatch(ep, ds), rd)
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
			if __xar_v, ok := __xar_m.(QRegCids); ok {
				p := __xar_v.Conn
				_ = p
				cids := __xar_v.Cids
				_ = cids
				return epLoop(
					func() any { if alHas(qepLive(ep), p) { return qepWithConns(ep, mapPutVal(qepConns(ep), cids, p)) }; return ep }(),
					rd,
				)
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
func epStart(fd int64, port int64, cfg QuicConfig, cipherPref int64, noMig bool) AlSym {
	me := self()
	rd := spawn(
		func() any {
			return readerStart(fd, me)
		},
		nil,
	)
	monitor(rd)
	return epLoop(
		makeQep(fd, port, cfg, map[any]any{}, map[any]any{}, nil, nil, nil, 0, cipherPref, noMig),
		rd,
	)
}

// Bind a UDP socket on host:port and start a QUIC listener with optional cipher preference and disable_active_migration.
// local
// !caps: (!io !actors !fs-ro)
func listenOpts(host string, port int64, cfg QuicConfig, cipherPref int64, noMig bool) *QuicListener {
	b := acr_net.acrUdpBindOpt(host, port)
	if (b == nil) {
		return nil
	} else {
		fd := alHead(b)
		p := alTail(b)
		pid := spawn(
			func() any {
				return epStart(fd, p, cfg, cipherPref, noMig)
			},
			nil,
		)
		return makeQuiclistener(pid, p, fd)
	}
}

// Bind a UDP socket on host:port and start a QUIC listener with an optional cipher preference OR qc/kex-* bits.
// !caps: (!io !actors !fs-ro)
func quicListenCipher(host string, port int64, cfg QuicConfig, cipherPref int64) *QuicListener {
	return listenOpts(host, port, cfg, cipherPref, nil)
}

// Bind a UDP socket on host:port and start a QUIC listener advertising disable_active_migration (0x0c).
// !caps: (!io !actors !fs-ro)
func quicListenNoMig(host string, port int64, cfg QuicConfig) *QuicListener {
	return listenOpts(host, port, cfg, 0, true)
}

// Bind a UDP socket on host:port (port 0 picks an ephemeral port) and start a QUIC listener.
// !caps: (!io !actors !fs-ro)
func quicListen(host string, port int64, cfg QuicConfig) *QuicListener {
	return quicListenCipher(host, port, cfg, 0)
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

// Connect to host:port with an optional TLS 1.3 cipher preference (0, 0x1301 or 0x1303) OR qc/kex-* X25519MLKEM768 bits.
// !caps: (!io !actors !fs-ro)
func quicConnectCipher(host string, port int64, cfg QuicConfig, tmo int64, cipherPref int64) *QuicConn {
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
				return clientActor(fd, ip, port, cfg, seed, cipherPref)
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

// Connect to host:port (IP literal or "localhost") and complete the authenticated handshake.
// !caps: (!io !actors !fs-ro)
func quicConnect(host string, port int64, cfg QuicConfig, tmo int64) *QuicConn {
	return quicConnectCipher(host, port, cfg, tmo, 0)
}

// Trigger RFC 9000 Section 9 active connection migration on a client connection (rebind UDP socket + PATH_CHALLENGE).
// !caps: (!io !actors)
func quicMigrate(c QuicConn) bool {
	tag := callTag()
	return callBool(c, QMigrate{Reply: self(), Tag: tag}, tag, 10000)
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

