// [Alien pure view (go) | 34 fns, 3 structs | 21 effectful]
// effects: spawn=2
package acr_grpc_tls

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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alRecv() any { return nil }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_grpc_tls

// export: grpc-send, grpctlsdir, make-grpctlsdir, grpctlsdir-secret, grpctlsdir-key, grpctlsdir-iv, grpctlsdir-seq-hi, grpctlsdir-seq-lo, grpctlspost, make-grpctlspost, grpctlspost-parts, grpctlspost-have, grpctlspost-need, tls-until, tls-left, tls-dir-live, tls-dir-next, tls-dir-rotate, tls-record-write, tls-write-update, tls-record-read, tls-ticket-ok, tr-watch, tr-read, tr-write-all, tr-close, grpctlsctl, grpctlskeyupdate, grpctlspeerupdated, tls-split

// import acr_net as net

// import acr_h2 as h2

// import acr_tls as tls

// import acr_tls_pqc as tpq

// import acr_grpc_codec as gc

// import acr_supervisor as sup

// Catch mailbox-full errors on control paths that must still release ownership.
// !caps: (!actors !try)
func grpcSend[M any](to AlPid[M], msg M) bool {
	r := xaTry(
		func() bool {
			send(to, msg)
			return true
		},
	)
	return (vecp(r) && alEq(alAt(r, 0), alSym("ok")))
}

// A single TLS application direction; each actor owns its non-moving SecretSlots (zero GC key copies) and sequence.
type GrpcTlsDir struct {
	Secret string
	Key string
	Iv string
	SeqHi int64
	SeqLo int64
	Cipher int64
	KeySlot int64
	SecSlot int64
}

func makeGrpctlsdir(secret string, key string, iv string, seqHi int64, seqLo int64, cipher int64, keySlot int64, secSlot int64) GrpcTlsDir {
	return GrpcTlsDir{Secret: secret, Key: key, Iv: iv, SeqHi: seqHi, SeqLo: seqLo, Cipher: cipher, KeySlot: keySlot, SecSlot: secSlot}
}

// Create an I/O deadline once, not once per record or TCP wait.
// !caps: !io
func tlsUntil(ms int64) int64 {
	if (ms < 0) {
		return -1
	} else {
		return alWrap((net.acrMonotonicNs() + alWrap((gc.imin(ms, 86400000) * 1000000))))
	}
}

// Get the remaining budget for a record-layer socket operation.
// !caps: !io
func tlsLeft(until int64) int64 {
	if (until < 0) {
		return -1
	} else {
		return gc.msUntil(until, net.acrMonotonicNs())
	}
}

// Reserve the final record number to detect exhaustion before nonce reuse.
func tlsDirLive(d GrpcTlsDir) bool {
	return (!((grpctlsdirSeqHi(d) == 4294967295) && (grpctlsdirSeqLo(d) == 4294967295)))
}

// Compare sequence limbs directly so an out-of-budget count cannot wrap a fixnum.
// local
func tlsDirCountGe(d GrpcTlsDir, n int64) bool {
	hi := alShr(n, 32)
	return ((grpctlsdirSeqHi(d) > hi) ||
		((grpctlsdirSeqHi(d) == hi) && (grpctlsdirSeqLo(d) >= (n & 4294967295))))
}

// Effective key-length tag of a direction for RFC 8446 5.5 record budgets.
// local
func tlsDirKlen(d GrpcTlsDir) int64 {
	if (grpctlsdirKeySlot(d) > 0) {
		return tpq.tlsSlotKlenTag(grpctlsdirCipher(d))
	} else {
		return alLen(grpctlsdirKey(d))
	}
}

// Wipe a direction's SecretSlots deterministically on actor exit/teardown.
// local
func tlsDirWipeBang(d GrpcTlsDir) bool {
	return tpq.tlsSlotWipeAllBang(grpctlsdirKeySlot(d), grpctlsdirSecSlot(d), 0, 0)
}

// The next record of a sending direction must be a KeyUpdate (RFC 8446 5.5 budget of tls/acr-tls-record-limit).
// local
func tlsDirTxFull(d GrpcTlsDir) bool {
	return tlsDirCountGe(d, alWrap((tls.acrTlsRecordLimit(tlsDirKlen(d), nil) - 1)))
}

// Advance after exactly one successfully authenticated or transmitted record.
func tlsDirNext(d GrpcTlsDir) GrpcTlsDir {
	lo := alWrap((grpctlsdirSeqLo(d) + 1))
	if (lo > 4294967295) {
		return grpctlsdirWithSeqHi(grpctlsdirWithSeqLo(d, 0), alWrap((grpctlsdirSeqHi(d) + 1)))
	} else {
		return grpctlsdirWithSeqLo(d, lo)
	}
}

// KeyUpdate installs the next traffic secret directly SecretSlot -> SecretSlot (wiping old slots) and restarts at seq 0.
func tlsDirRotate(d GrpcTlsDir) GrpcTlsDir {
	if (grpctlsdirSecSlot(d) > 0) {
		nx := tpq.tlsSlotNextTraffic(grpctlsdirCipher(d), grpctlsdirSecSlot(d), grpctlsdirKeySlot(d))
		return makeGrpctlsdir("", "", alAt(nx, 2), 0, 0, grpctlsdirCipher(d), alAt(nx, 1), alAt(nx, 0))
	} else {
		nx := tpq.tlsNextTraffic(grpctlsdirSecret(d), grpctlsdirKey(d))
		return makeGrpctlsdir(alAt(nx, 0), alAt(nx, 1), alAt(nx, 2), 0, 0, grpctlsdirCipher(d), 0, 0)
	}
}

// XOR the TLS static IV and padded sequence number into sb without secret-indexed table lookups.
// local
// !unique: sb: !strbuf
func tlsNonceXor(iv string, seq string, i int64, sb Strbuf) string {
	if (i >= 12) {
		return strbufToStr(sb)
	} else {
		return tlsNonceXor(iv, seq, alWrap((i + 1)), strbufPushByteBang(sb, (alAt(iv, i) ^ alAt(seq, i))))
	}
}

// Derive the nonce from the current direction's record sequence.
// local
func tlsDirNonce(d GrpcTlsDir) string {
	return tlsNonceXor(
		grpctlsdirIv(d),
		alCat(gc.u32Be(0), gc.u32Be(grpctlsdirSeqHi(d)), gc.u32Be(grpctlsdirSeqLo(d))),
		0,
		strbufNew(12),
	)
}

// Encrypt one TLSInnerPlaintext using the negotiated cipher's SecretSlot (or legacy key) and outer header as AAD.
// !caps: !io
func tlsRecordWrite(fd int64, d GrpcTlsDir, typ int64, body string, until int64) bool {
	if ((!alTruthy(tlsDirLive(d))) ||
		alTruthy(tlsDirCountGe(d, tls.acrTlsRecordLimit(tlsDirKlen(d), nil)))) {
		return nil
	} else {
		nonce := tlsDirNonce(d)
		header := alCat(bytesByte(23), gc.u16Be(771), gc.u16Be(alWrap((alLen(body) + 17))))
		inner := alCat(body, bytesByte(typ))
		ct := func() any { if (grpctlsdirKeySlot(d) > 0) { return tpq.tlsSlotSeal(grpctlsdirCipher(d), grpctlsdirKeySlot(d), nonce, header, inner) }; return tpq.tlsRecordSeal(grpctlsdirKey(d), nonce, header, inner) }()
		wire := alCat(header, ct)
		left := tlsLeft(until)
		return ((!(left == 0)) && alEqual(net.acrTcpWriteOpt(fd, wire, left), alLen(wire)))
	}
}

// Emit one KeyUpdate under the old key; return the next write epoch only on success.
// !caps: !io
func tlsWriteUpdate(fd int64, d GrpcTlsDir, request bool, until int64) *GrpcTlsDir {
	if alTruthy(tlsRecordWrite(
		fd,
		d,
		22,
		alCat(bytesByte(24), gc.u32Be(func() any { if alTruthy(request) { return 257 }; return 256 }())),
		until,
	)) {
		return tlsDirRotate(d)
	} else {
		panic("non-exhaustive")
	}
}

// Read-ahead chunk: the largest read acr-tcp-read serves from its stack buffer (larger reads map and unmap a
// temporary buffer every call).
// local
func tlsReadChunk() int64 {
	return 4096
}

// Read chunks under one absolute deadline until have + the chunks (newest first) reach n bytes, then join them
// once; nil on EOF, error or deadline.
// local
// !caps: !io
func tlsFillLoop(fd int64, have int64, n int64, until int64, acc []string) *string {
	if (have >= n) {
		return bytesConcat(reverse(acc))
	} else {
		left := tlsLeft(until)
		c := func() any { if (left == 0) { return nil }; return net.acrTcpReadOpt(fd, tlsReadChunk(), left) }()
		if ((c == nil) || (alLen(c) == 0)) {
			return nil
		} else {
			return tlsFillLoop(fd, alWrap((have + alLen(c))), n, until, alCons(c, acc))
		}
	}
}

// Buffered input raw extended to at least n bytes. Each socket read asks for a whole chunk, so a small record
// (or several queued ones) costs one read instead of two.
// local
// !caps: !io
func tlsFill(fd int64, raw string, n int64, until int64) *string {
	if (alLen(raw) >= n) {
		return raw
	} else {
		return tlsFillLoop(fd, alLen(raw), n, until, []any{raw})
	}
}

// Remove authenticated padding and reject invalid inner types or oversized content.
// local
func tlsInner(s string, i int64) *struct{ Head int64; Tail string } {
	if (i < 0) {
		return nil
	} else {
		typ := alAt(s, i)
		if (typ == 0) {
			return tlsInner(s, alWrap((i - 1)))
		} else if ((i <= 16384) && ((typ == 23) || ((i > 0) && ((typ == 21) || (typ == 22))))) {
			return alCons(typ, alSub(s, 0, i))
		} else {
			return nil
		}
	}
}

// Authenticate exactly one encrypted application-epoch record from buffered input raw (read ahead as
// needed), returning its (type . content) and the unconsumed input, or nil.
// !caps: !io
func tlsRecordRead(fd int64, d GrpcTlsDir, raw string, until int64) *struct{ Head struct{ Head int64; Tail string }; Tail string } {
	buf := func() any {
		if (alTruthy(tlsDirLive(d)) &&
			(!(alTruthy(tlsDirCountGe(d, tls.acrTlsRecordLimit(tlsDirKlen(d), true)))))) {
			return tlsFill(fd, raw, 5, until)
		} else {
			return nil
		}
	}()
	if ((buf == nil) || (!(alAt(buf, 0) == 23)) || (!(gc.rdU16(buf, 1) == 771))) {
		return nil
	} else {
		n := gc.rdU16(buf, 3)
		all := func() any { if ((n >= 17) && (n <= 16640)) { return tlsFill(fd, buf, alWrap((5 + n)), until) }; return nil }()
		if (all == nil) {
			return nil
		} else {
			header := alSub(all, 0, 5)
			wire := alSub(all, 5, alWrap((5 + n)))
			nonce := tlsDirNonce(d)
			inner := func() any { if (grpctlsdirKeySlot(d) > 0) { return tpq.tlsSlotOpen(grpctlsdirCipher(d), grpctlsdirKeySlot(d), nonce, header, wire) }; return tpq.tlsRecordOpen(grpctlsdirKey(d), nonce, header, wire) }()
			rec := func() any { if (inner == nil) { return nil }; return tlsInner(inner, alWrap((alLen(inner) - 1))) }()
			if (rec == nil) {
				return nil
			} else {
				return alCons(rec, alSub(all, alWrap((5 + n)), alLen(all)))
			}
		}
	}
}

// Skip length-prefixed NewSessionTicket extensions, rejecting any truncated extension.
// local
func tlsTicketExtensions(msg string, off int64, end int64) bool {
	if (off == end) {
		return true
	} else if (alWrap((off + 4)) > end) {
		return nil
	} else {
		return tlsTicketExtensions(msg, alWrap((alWrap((off + 4)) + gc.rdU16(msg, alWrap((off + 2))))), end)
	}
}

// Tickets are deliberately not cached, but must still have well-formed vectors.
func tlsTicketOk(msg string) bool {
	end := alLen(msg)
	return ((end >= 17) &&
		alTruthy(func() any {
			ticket := alWrap((13 + alAt(msg, 12)))
			return alAnd(
				(alWrap((ticket + 2)) <= end),
				func() any {
					return func() any {
						n := gc.rdU16(msg, ticket)
						ext := alWrap((alWrap((ticket + 2)) + n))
						return alAnd(
							(n > 0),
							func() any {
								return alAnd(
									(alWrap((ext + 2)) <= end),
									func() any {
										return alAnd(
											(alWrap((alWrap((ext + 2)) + gc.rdU16(msg, ext))) == end),
											func() any {
												return tlsTicketExtensions(msg, alWrap((ext + 2)), end)
											},
										)
									},
								)
							},
						)
					}()
				},
			)
		}()))
}

// A bounded in-progress post-handshake message, with fragments held newest first.
type GrpcTlsPost struct {
	Parts []string
	Have int64
	Need int64
}

func makeGrpctlspost(parts []string, have int64, need int64) GrpcTlsPost {
	return GrpcTlsPost{Parts: parts, Have: have, Need: need}
}

// Monitor an actor-backed transport's reader so a blocked read wakes if it exits.
// !caps: !actors
func trWatch(tr h2.H2transport) bool {
	_ = tr
	if false {
		monitor(reader)
		return true
	}
	return nil
}

// Read up to max-bytes from tr waiting indefinitely; "" on EOF and nil on error.
// !caps: (!io !actors)
func trRead(tr h2.H2transport, maxBytes int64) *string {
	__xar_m := tr
	if false {
		return net.acrTcpReadOpt(fd, maxBytes, -1)
	}
	if false {
		var me AlPid[h2.H2transportreply] = self()
		send(reader, h2.h2trread(me, maxBytes, -1))
		__xar_msg := alRecv() // recv-match
		if false {
			if alEqual(from, reader) {
				return data
			}
		}
		if (alIsPair(__xar_msg) &&
			(alHead(__xar_msg) == alSym("down")) &&
			(alIsPair(alTail(__xar_msg)) &&
				(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
			p := alHead(alTail(__xar_msg))
			_ = p
			if alEqual(p, reader) {
				return nil
			}
		}
		panic("non-exhaustive")
	}
	panic("non-exhaustive")
}

// Write all bytes under one budget, treating a full writer mailbox as a transport failure.
// !caps: (!io !actors !try)
func trWriteAll(tr h2.H2transport, data string, tmo int64) bool {
	__xar_m := tr
	if false {
		w := net.acrTcpWriteOpt(fd, data, tmo)
		return ((!(w == nil)) && (w >= alLen(data)))
	}
	if false {
		var me AlPid[h2.H2transportreply] = self()
		return (alTruthy(grpcSend(writer, h2.h2trwrite(me, data, tmo))) &&
			alTruthy(func() any {
				w := func() any {
					__xar_msg := alRecvTimeout(tmo) // recv-match
					if __xar_msg == nil {
						return nil
					} else {
						__xar_m_2 := alAt(__xar_msg, 1)
						if false {
							if alEqual(from, writer) {
								return wrote
							}
						}
						return nil
					}
				}()
				return ((!(w == nil)) && (w >= alLen(data)))
			}()))
	}
	panic("non-exhaustive")
}

// Close the transport and report success only when its socket closure is confirmed.
// !caps: (!io !actors !try)
func trClose(tr h2.H2transport) bool {
	__xar_m := tr
	if false {
		return net.acrTcpClose(fd)
	}
	if false {
		var me AlPid[h2.H2transportreply] = self()
		ok := alAnd(
			grpcSend(writer, h2.h2trclose(me)),
			func() any {
				return func() any {
					__xar_msg := alRecvTimeout(5000) // recv-match
					if __xar_msg == nil {
						return nil
					} else {
						__xar_m_2 := alAt(__xar_msg, 1)
						if false {
							if alEqual(from, writer) {
								return res
							}
						}
						return nil
					}
				}()
			},
		)
		grpcSend(reader, h2.h2trclose(me))
		return ok
	}
	panic("non-exhaustive")
}

// Control messages accepted by a TLS transport writer actor besides the H2TransportCmd protocol: an explicit
// KeyUpdate, or the reader's report that the peer requested one.
type GrpcTlsCtl interface {
	isGrpcTlsCtl()
}

type GrpcTlsKeyUpdate struct {
	RequestPeer bool
}

func (GrpcTlsKeyUpdate) isGrpcTlsCtl() {}

type GrpcTlsPeerUpdated struct{}

func (GrpcTlsPeerUpdated) isGrpcTlsCtl() {}

// Give each authenticated requested KeyUpdate priority over the next application record.
// local
// !caps: (!io !actors)
func tlsWriteOwed(fd int64, d GrpcTlsDir, until int64) *GrpcTlsDir {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return d
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if _, ok := __xar_m.(GrpcTlsPeerUpdated); ok {
			next := tlsWriteUpdate(fd, d, nil, until)
			res := func() any { if (next == nil) { return nil }; return tlsWriteOwed(fd, next, until) }()
			if ((!(next == nil)) && (res == nil)) {
				tlsDirWipeBang(next)
			}
			return res
		}
		panic("non-exhaustive")
	}
}

// Chunk a transport write into TLS records, sharing the same deadline throughout, and rotate with an unrequested
// KeyUpdate before a key reaches its record budget; wipe any rotated slots before returning nil on failure.
// local
// !caps: (!io !actors)
func tlsWriteData(fd int64, d GrpcTlsDir, data string, off int64, until int64) *GrpcTlsDir {
	if (off == alLen(data)) {
		return d
	} else {
		end := gc.imin(alLen(data), alWrap((off + 16384)))
		owed := tlsWriteOwed(fd, d, until)
		ready := func() any {
			if ((owed == nil) || (!alTruthy(tlsDirTxFull(owed)))) {
				return owed
			} else {
				r := tlsWriteUpdate(fd, owed, nil, until)
				if (r == nil) {
					tlsDirWipeBang(owed)
					return nil
				} else {
					return r
				}
			}
		}()
		if (ready == nil) {
			return nil
		} else if (!(alTruthy(tlsRecordWrite(fd, ready, 23, alSub(data, off, end), until)))) {
			tlsDirWipeBang(ready)
			return nil
		} else {
			res := tlsWriteData(fd, tlsDirNext(ready), data, end, until)
			if (res == nil) {
				tlsDirWipeBang(ready)
				return nil
			} else {
				return res
			}
		}
	}
}

// Serialize all writes and close_notify. A failed or partial record write closes the socket
// without attempting another encrypted record at that record number.
// local
// !caps: (!io !actors !try)
func tlsWriterLoop(fd int64, d *GrpcTlsDir, closed bool) AlSym {
	me := self()
	__xar_msg := alRecv() // recv-match
	if false {
		next := func() any { if (d == nil) { return nil }; return tlsWriteData(fd, d, data, 0, tlsUntil(ms)) }()
		_w := func() any { if ((!(d == nil)) && (next == nil)) { return tlsDirWipeBang(d) }; return nil }()
		done := func() any { if ((d == nil) || (!(next == nil))) { return closed }; return net.acrTcpClose(fd) }()
		if alTruthy(grpcSend(
			reply,
			h2.h2trwriteres(me, func() any { if (next == nil) { return nil }; return alLen(data) }()),
		)) {
			return tlsWriterLoop(fd, next, done)
		} else {
			if (next == nil) {
				_ = nil
			} else {
				tlsDirWipeBang(next)
				net.acrTcpClose(fd)
			}
			return alSym("reply-failed")
		}
	}
	if __xar_v, ok := __xar_msg.(GrpcTlsKeyUpdate); ok {
		request := __xar_v.RequestPeer
		_ = request
		return tlsWriterUpdate(fd, d, closed, request)
	}
	if _, ok := __xar_msg.(GrpcTlsPeerUpdated); ok {
		return tlsWriterUpdate(fd, d, closed, nil)
	}
	if false {
		grpcSend(reply, h2.h2trreadres(me, nil))
		return tlsWriterLoop(fd, d, closed)
	}
	if false {
		done := func() any {
			if (d == nil) {
				return closed
			} else {
				tlsRecordWrite(fd, d, 21, gc.u16Be(256), tlsUntil(500))
				tlsDirWipeBang(d)
				return net.acrTcpClose(fd)
			}
		}()
		grpcSend(reply, h2.h2trcloseres(me, done))
		if alTruthy(done) {
			return alSym("closed")
		} else {
			panic("TLS socket close unconfirmed")
		}
	}
	return tlsWriterLoop(fd, d, closed)
}

// An explicit or peer-requested update follows the same failure-to-close rule as application writes.
// local
// !caps: (!io !actors !try)
func tlsWriterUpdate(fd int64, d *GrpcTlsDir, closed bool, request bool) AlSym {
	if (d == nil) {
		return tlsWriterLoop(fd, nil, closed)
	} else {
		next := tlsWriteUpdate(fd, d, request, tlsUntil(1500))
		if (next == nil) {
			tlsDirWipeBang(d)
		}
		return tlsWriterLoop(
			fd,
			next,
			func() any { if (next == nil) { return net.acrTcpClose(fd) }; return nil }(),
		)
	}
}

// Consume post-handshake messages in order. KeyUpdate changes read epochs immediately and
// queues exactly one write notification for each update_requested, never for an unrequested update.
// local
// !caps: (!actors !try)
func tlsPostRead(d GrpcTlsDir, body string, off int64, p GrpcTlsPost, client bool, writer AlPid[GrpcTlsCtl]) *struct{ Head GrpcTlsDir; Tail GrpcTlsPost } {
	if (off == alLen(body)) {
		return alCons(d, p)
	} else {
		have := grpctlspostHave(p)
		need := grpctlspostNeed(p)
		n := gc.imin(alWrap((need - have)), alWrap((alLen(body) - off)))
		end := alWrap((off + n))
		parts := alCons(alSub(body, off, end), grpctlspostParts(p))
		total := alWrap((have + n))
		if (total < need) {
			return alCons(d, makeGrpctlspost(parts, total, need))
		} else if (need == 4) {
			hdr := bytesConcat(reverse(parts))
			typ := alAt(hdr, 0)
			size := alWrap((4 + (gc.rdU32(hdr, 0) & 16777215)))
			if ((alTruthy(client) && (typ == 4) && (size >= 17) && (size <= 131850)) ||
				((typ == 24) && (size == 5))) {
				return tlsPostRead(d, body, end, makeGrpctlspost([]any{hdr}, 4, size), client, writer)
			} else {
				panic("non-exhaustive")
			}
		} else {
			msg := bytesConcat(reverse(parts))
			empty := makeGrpctlspost(nil, 0, 4)
			if (alAt(msg, 0) == 4) {
				if alTruthy(tlsTicketOk(msg)) {
					return tlsPostRead(d, body, end, empty, client, writer)
				} else {
					panic("non-exhaustive")
				}
			} else {
				request := alAt(msg, 4)
				if ((end == alLen(body)) &&
					(request <= 1) &&
					((request == 0) || alTruthy(grpcSend(writer, GrpcTlsPeerUpdated{})))) {
					return alCons(tlsDirRotate(d), empty)
				} else {
					panic("non-exhaustive")
				}
			}
		}
	}
}

// Read through post-handshake records while reporting updates immediately, even without HTTP/2 data.
// Returns the next read epoch, the application data and the input read ahead past it.
// local
// !caps: (!io !actors !try)
func tlsReadData(fd int64, d GrpcTlsDir, raw string, client bool, writer AlPid[GrpcTlsCtl], until int64, p GrpcTlsPost, budget int64) *[]any {
	rr := func() any { if (budget > 0) { return tlsRecordRead(fd, d, raw, until) }; return nil }()
	if (rr == nil) {
		return nil
	} else {
		next := tlsDirNext(d)
		typ := alHead(alHead(rr))
		body := alTail(alHead(rr))
		rest := alTail(rr)
		if (typ == 22) {
			up := tlsPostRead(next, body, 0, p, client, writer)
			if (up == nil) {
				return nil
			} else {
				r2 := tlsReadData(fd, alHead(up), rest, client, writer, until, alTail(up), alWrap((budget - 1)))
				if (r2 == nil) {
					tlsDirWipeBang(alHead(up))
					return nil
				} else {
					return r2
				}
			}
		} else if (!(grpctlspostHave(p) == 0)) {
			return nil
		} else if ((typ == 23) && (alLen(body) > 0)) {
			return []any{next, body, rest}
		} else if (typ == 23) {
			return tlsReadData(fd, next, rest, client, writer, until, p, alWrap((budget - 1)))
		} else if alEqual(body, gc.u16Be(256)) {
			return []any{next, "", rest}
		} else {
			return nil
		}
	}
}

// Read for the H2 consumer; terminal reads end the actor, which the consumer can monitor. buf holds
// decrypted bytes not yet delivered, raw the ciphertext read ahead.
// local
// !caps: (!io !actors !try)
func tlsReaderLoop(fd int64, d GrpcTlsDir, buf string, raw string, client bool, writer AlPid[GrpcTlsCtl]) AlSym {
	me := self()
	__xar_msg := alRecv() // recv-match
	if false {
		r := func() any { if (alLen(buf) > 0) { return []any{d, buf, raw} }; return tlsReadData(fd, d, raw, client, writer, tlsUntil(ms), makeGrpctlspost(nil, 0, 4), 32) }()
		if ((r == nil) || (alLen(alAt(r, 1)) == 0)) {
			tlsDirWipeBang(d)
			if (r == nil) {
				net.acrTcpClose(fd)
			}
			grpcSend(reply, h2.h2trreadres(me, func() any { if (r == nil) { return nil }; return "" }()))
			return alSym("input-ended")
		} else {
			data := alAt(r, 1)
			n := alLen(data)
			take := func() any { if (maxBytes > 0) { return gc.imin(n, maxBytes) }; return n }()
			if alTruthy(grpcSend(reply, h2.h2trreadres(me, alSub(data, 0, take)))) {
				return tlsReaderLoop(fd, alAt(r, 0), alSub(data, take, n), alAt(r, 2), client, writer)
			} else {
				tlsDirWipeBang(alAt(r, 0))
				return alSym("reply-failed")
			}
		}
	}
	if false {
		tlsDirWipeBang(d)
		grpcSend(reply, h2.h2trcloseres(me, true))
		return alSym("closed")
	}
	if false {
		grpcSend(reply, h2.h2trwriteres(me, nil))
		return tlsReaderLoop(fd, d, buf, raw, client, writer)
	}
	return tlsReaderLoop(fd, d, buf, raw, client, writer)
}

// Publish a transport only after both actors have started. Partial startup closes the owned socket and
// terminates the unpublished writer, which cannot have received a write request yet.
// local
// !caps: (!io !actors !try)
func tlsStartSplit(fd int64, out GrpcTlsDir, in GrpcTlsDir, raw string, client bool) P {
	result := func() P {
		w := xaTry(
			func() any {
				return spawn(
					func() any {
						return tlsWriterLoop(fd, out, nil)
					},
					nil,
				)
			},
		)
		if (!(vecp(w) && alEq(alAt(w, 0), alSym("ok")))) {
			tlsDirWipeBang(out)
			tlsDirWipeBang(in)
			net.acrTcpClose(fd)
			return nil
		} else {
			var wCtl AlPid[GrpcTlsCtl] = alAt(w, 1)
			var wCmd AlPid[h2.H2transportcmd] = alAt(w, 1)
			r := xaTry(
				func() any {
					return spawn(
						func() any {
							return tlsReaderLoop(fd, in, "", raw, client, wCtl)
						},
						nil,
					)
				},
			)
			if (!(vecp(r) && alEq(alAt(r, 0), alSym("ok")))) {
				tlsDirWipeBang(out)
				tlsDirWipeBang(in)
				net.acrTcpClose(fd)
				sup.exitActor(wCmd, alSym("kill"))
				return nil
			} else {
				return alCons(h2.h2actortransport(alAt(r, 1), wCmd), wCtl)
			}
		}
	}()
	alAssert(alTruthy(pair(h2.h2transport, pid(grpctlsctl))), "ensures")
	return result
}

// Split a handshaken connection into disjoint read/write state, consuming it through the one-shot
// acr-tls-handoff: afterwards neither conn nor any copy of it can read or write, and a second split of the same
// connection returns nil. The reader starts with the ciphertext conn had already read ahead. TLSConnection carries
// two Word64 structs with the high and low lanes at slots 1 and 2; preserve both if the caller has used TLS I/O.
// !caps: (!io !actors !try)
func tlsSplit(conn tls.Tlsconnection) P {
	result := func() P {
		owned := tls.acrTlsHandoff(conn)
		if (owned == nil) {
			return nil
		} else {
			_ = owned
			if false {
				sl := tls.acrTlsDirSlots(owned)
				c := makeGrpctlsdir(cs, ck, ci, alAt(cq, 1), alAt(cq, 2), alAt(sl, 0), alAt(sl, 1), alAt(sl, 3))
				s := makeGrpctlsdir(ss, sk, si, alAt(sq, 1), alAt(sq, 2), alAt(sl, 0), alAt(sl, 2), alAt(sl, 4))
				raw := tls.acrTlsReadAhead(owned)
				out := func() any { if alTruthy(client) { return c }; return s }()
				in := func() any { if alTruthy(client) { return s }; return c }()
				ready := func() any { if alTruthy(tls.acrTlsUpdateOwed(owned)) { return tlsWriteUpdate(fd, out, nil, tlsUntil(1500)) }; return out }()
				if (ready == nil) {
					tlsDirWipeBang(out)
					tlsDirWipeBang(in)
					net.acrTcpClose(fd)
					return nil
				} else {
					return tlsStartSplit(fd, ready, in, raw, client)
				}
			}
			panic("non-exhaustive")
		}
	}()
	alAssert(alTruthy(pair(h2.h2transport, pid(grpctlsctl))), "ensures")
	return result
}

