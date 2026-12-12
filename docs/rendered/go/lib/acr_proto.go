// [Alien pure view (go) | 90 fns, 5 structs | 0 effectful]
package acr_proto

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alList(xs ...any) []any { return xs }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }

// module acr_proto

// export: pb-wire-varint, pb-wire-i64, pb-wire-len, pb-wire-i32, pb-max-varint-bytes, pb-max-depth, pb-max-len, pb-max-fields, pb-max-field-num, protou64, make-protou64, protou64-p, protou64-hi, protou64-lo, protoval, pbvarint, pbfixed64, pbbytes, pbfixed32, protofield, make-protofield, protofield-p, protofield-num, protofield-wire-type, protofield-val, grpcframe, make-grpcframe, grpcframe-p, grpcframe-compressed, grpcframe-payload, proto-i64-to-u64, proto-u64-to-i64, proto-encode-varint-u64, proto-decode-varint-u64, proto-encode-varint, proto-decode-varint, proto-zigzag-encode-u64, proto-zigzag-decode-u64, proto-encode-sint64, proto-decode-sint64, proto-encode-fixed32, proto-decode-fixed32, proto-encode-sfixed32, proto-decode-sfixed32, proto-encode-fixed64-u64, proto-decode-fixed64-u64, proto-encode-fixed64, proto-decode-fixed64, proto-encode-tag, proto-decode-tag, proto-field-varint, proto-field-varint-u64, proto-field-sint64, proto-field-bool, proto-field-fixed32, proto-field-fixed64, proto-field-fixed64-u64, proto-field-bytes, proto-field-string, proto-field-submsg, proto-concat, proto-encode-fields, proto-encode-packed-varint, proto-decode-packed-varint, proto-encode-packed-sint64, proto-decode-packed-sint64, proto-encode-packed-fixed32, proto-decode-packed-fixed32, proto-encode-packed-fixed64, proto-decode-packed-fixed64, proto-skip-field, proto-decode-message, proto-decode-submessage, proto-find-field, proto-find-all-fields, grpc-encode-frame, grpc-decode-frame-at, grpc-decode-frame, grpc-decode-stream

// import result

// Protobuf wire type 0: varint (int32, int64, uint32, uint64, sint32, sint64, bool, enum).
func pbWireVarint() int64 {
	return 0
}

// Protobuf wire type 1: 64-bit little-endian (fixed64, sfixed64, double).
func pbWireI64() int64 {
	return 1
}

// Protobuf wire type 2: length-delimited (string, bytes, embedded messages, packed repeated).
func pbWireLen() int64 {
	return 2
}

// Protobuf wire type 5: 32-bit little-endian (fixed32, sfixed32, float).
func pbWireI32() int64 {
	return 5
}

// Maximum encoded bytes for a 64-bit unsigned varint (ceil(64/7) = 10).
func pbMaxVarintBytes() int64 {
	return 10
}

// Maximum nested submessage recursion depth permitted during decoding.
func pbMaxDepth() int64 {
	return 64
}

// Maximum length-delimited payload or gRPC frame payload size (16 MiB).
func pbMaxLen() int64 {
	return 16777216
}

// Maximum fields per decoded message, elements per packed field, and frames per gRPC stream.
func pbMaxFields() int64 {
	return 1048576
}

// Maximum valid Protobuf field number (2^29 - 1).
func pbMaxFieldNum() int64 {
	return 536870911
}

// Full 64-bit unsigned integer represented as two unsigned 32-bit fixnum halves.
type ProtoU64 struct {
	Hi int64
	Lo int64
}

func makeProtou64(hi int64, lo int64) ProtoU64 {
	return ProtoU64{Hi: hi, Lo: lo}
}

// Decoded Protobuf wire value tagged by wire representation.
type ProtoVal interface {
	isProtoVal()
}

type PbVarint struct {
	Val ProtoU64
}

func (PbVarint) isProtoVal() {}

type PbFixed64 struct {
	Val ProtoU64
}

func (PbFixed64) isProtoVal() {}

type PbBytes struct {
	Val string
}

func (PbBytes) isProtoVal() {}

type PbFixed32 struct {
	Val int64
}

func (PbFixed32) isProtoVal() {}

// Single decoded Protobuf field pairing field number, wire type, and wire value.
type ProtoField struct {
	Num int64
	WireType int64
	Val ProtoVal
}

func makeProtofield(num int64, wireType int64, val ProtoVal) ProtoField {
	return ProtoField{Num: num, WireType: wireType, Val: val}
}

// Decoded gRPC 5-byte length-prefixed frame with compression flag and raw payload.
type GrpcFrame struct {
	Compressed bool
	Payload string
}

func makeGrpcframe(compressed bool, payload string) GrpcFrame {
	return GrpcFrame{Compressed: compressed, Payload: payload}
}

// Encode byte value b (0..255) as a 1-byte string.
// local
func byteStr(b int64) string {
	return bytesByte(b)
}

// Mask an integer to its unsigned 32-bit representation (0 .. 4294967295).
// local
func u32(x int64) int64 {
	return (x & 4294967295)
}

// Encode an unsigned 32-bit integer as 4 big-endian bytes in one allocation via bytes-u32.
// local
func encodeU32Be(v int64) string {
	return bytesU32(((alShr(v, 24) & 255) | (alWrap(alShl((alShr(v, 16) & 255), 8)) | (alWrap(alShl((alShr(v, 8) & 255), 16)) | alWrap(alShl((v & 255), 24))))))
}

// Decode an unsigned 32-bit big-endian integer starting at pos (caller ensures pos+4 <= len).
// local
func decodeU32Be(s string, pos int64) int64 {
	return (alWrap(alShl(alAt(s, pos), 24)) | (alWrap(alShl(alAt(s, alWrap((pos + 1))), 16)) | (alWrap(alShl(alAt(s, alWrap((pos + 2))), 8)) | alAt(s, alWrap((pos + 3))))))
}

// Decode an unsigned 32-bit little-endian integer starting at pos (caller ensures pos+4 <= len).
// local
func decodeU32Le(s string, pos int64) int64 {
	return bytesU32At(s, pos)
}

// Convert a signed 61-bit Alien i64 into a full 64-bit two's-complement ProtoU64.
func protoI64ToU64(n int64) ProtoU64 {
	return makeProtou64(u32(alShr(n, 32)), u32(n))
}

// Convert a 64-bit two's-complement ProtoU64 into a signed 61-bit Alien i64, failing if out of range.
func protoU64ToI64(v ProtoU64) Result[int64, string] {
	hi := u32(protou64Hi(v))
	lo := u32(protou64Lo(v))
	if (hi < 268435456) {
		return ok((alWrap(alShl(hi, 32)) | lo))
	} else if (hi >= 4026531840) {
		signedHi := alWrap((hi - 4294967296))
		return ok(alWrap((alWrap(alShl(signedHi, 32)) + lo)))
	} else {
		return err("varint: value outside signed 61-bit i64 range")
	}
}

// Encode a non-negative 61-bit integer (> 34359738367) into base-128 varint bytes.
// local
func encodeVarintPosLoop(n int64, acc []string) string {
	if (n < 128) {
		return bytesConcat(reverse(alCons(byteStr(n), acc)))
	} else {
		return encodeVarintPosLoop(alShr(n, 7), alCons(byteStr(((n & 127) | 128)), acc))
	}
}

// Emit a little-endian word of at most five varint bytes. Fold from the top byte down
// to keep the existing hot path's XOR association and register use.
// macro
func varintWord(value any, first any, width any, terminal any) any {
	last := (width - 1)
	fold := func(self any, i any, acc any) any {
		if (i < 0) {
			return acc
		} else {
			shift := (7 * (first + i))
			bits := func() any { if (shift == 0) { return value }; return []any{alSym("fxshr"), value, shift} }()
			group := func() any { if (alTruthy(terminal) && (i == last)) { return bits }; return []any{alSym("fxor"), []any{alSym("fxand"), bits, 127}, 128} }()
			part := func() any { if (i == 0) { return group }; return []any{alSym("fxshl"), group, (8 * i)} }()
			return self(
				self,
				(i - 1),
				func() any { if (i == last) { return part }; return []any{alSym("fxor"), part, acc} }(),
			)
		}
	}
	return fold(fold, last, nil)
}

// Fast-path base-128 varint encoder for non-negative 61-bit integers (1-2 allocations for 1..5 bytes).
// local
func encodeVarintPos(n int64) string {
	if (n < 128) {
		return bytesByte(n)
	} else if (n < 16384) {
		return alSub(bytesU32(varintWord(n, 0, 2, true)), 0, 2)
	} else if (n < 2097152) {
		return alSub(bytesU32(varintWord(n, 0, 3, true)), 0, 3)
	} else if (n < 268435456) {
		return bytesU32(varintWord(n, 0, 4, true))
	} else if (n < 34359738368) {
		return alSub(bytesU64(varintWord(n, 0, 5, true)), 0, 5)
	} else {
		return encodeVarintPosLoop(n, nil)
	}
}

// Encode a negative 61-bit signed integer as a canonical 10-byte 64-bit two's-complement varint.
// local
func encodeVarintNeg(n int64) string {
	w0 := varintWord(n, 0, 4, nil)
	w1 := varintWord(n, 4, 4, nil)
	return alCat(bytesU32(w0), bytesU32(w1), bytesByte(varintWord(n, 8, 1, nil)), bytesByte(1))
}

// Encode a 64-bit unsigned (hi, lo) with hi > 0 into base-128 varint bytes without ProtoU64 allocs.
// local
func encodeVarintU64Loop(hi int64, lo int64, acc []string) string {
	chunk := (lo & 127)
	nlo := u32((alShr(lo, 7) | alWrap(alShl((hi & 127), 25))))
	nhi := alShr(hi, 7)
	if ((nhi == 0) && (nlo == 0)) {
		return bytesConcat(reverse(alCons(byteStr(chunk), acc)))
	} else {
		return encodeVarintU64Loop(nhi, nlo, alCons(byteStr((chunk | 128)), acc))
	}
}

// Encode a full 64-bit ProtoU64 as a canonical Protobuf base-128 varint (1 to 10 bytes).
func protoEncodeVarintU64(v ProtoU64) string {
	hi := u32(protou64Hi(v))
	lo := u32(protou64Lo(v))
	if (hi == 0) {
		return encodeVarintPos(lo)
	} else {
		return encodeVarintU64Loop(hi, lo, nil)
	}
}

// Decode a base-128 varint into ProtoU64, enforcing the 10-byte and 64-bit overflow bounds.
// local
func decodeVarintU64Loop(buf string, n int64, pos int64, idx int64, hi int64, lo int64) Result[struct{ Head ProtoU64; Tail int64 }, string] {
	if (pos >= n) {
		return err("varint: truncated input")
	} else if (idx >= 10) {
		return err("varint: exceeds 10-byte 64-bit limit")
	} else {
		b := alAt(buf, pos)
		payload := (b & 127)
		cont := (b >= 128)
		if ((idx == 9) && (payload > 1)) {
			return err("varint: 10th byte overflows 64-bit unsigned range")
		} else {
			shift := alWrap((idx * 7))
			newLo := func() any { if (shift < 32) { return u32((lo | alWrap(alShl(payload, shift)))) }; return lo }()
			newHi := func() any {
				if (shift >= 32) {
					return u32((hi | alWrap(alShl(payload, alWrap((shift - 32))))))
				} else if (alWrap((shift + 7)) > 32) {
					return u32((hi | alShr(payload, alWrap((32 - shift)))))
				} else {
					return hi
				}
			}()
			if alTruthy(cont) {
				return decodeVarintU64Loop(buf, n, alWrap((pos + 1)), alWrap((idx + 1)), newHi, newLo)
			} else {
				return ok(alCons(makeProtou64(newHi, newLo), alWrap((pos + 1))))
			}
		}
	}
}

// Decode a Protobuf base-128 varint starting at pos into (Ok (cons ProtoU64 next-pos)).
func protoDecodeVarintU64(buf string, pos int64) Result[struct{ Head ProtoU64; Tail int64 }, string] {
	n := alLen(buf)
	if (pos < 0) {
		return err("varint: negative offset")
	} else if (pos >= n) {
		return err("varint: truncated input")
	} else {
		b0 := alAt(buf, pos)
		if (b0 < 128) {
			return ok(alCons(makeProtou64(0, b0), alWrap((pos + 1))))
		} else {
			p1 := alWrap((pos + 1))
			if (p1 >= n) {
				return err("varint: truncated input")
			} else {
				b1 := alAt(buf, p1)
				if (b1 < 128) {
					return ok(alCons(makeProtou64(0, ((b0 & 127) | alWrap(alShl(b1, 7)))), alWrap((pos + 2))))
				} else {
					return decodeVarintU64Loop(buf, n, pos, 0, 0, 0)
				}
			}
		}
	}
}

// Encode a signed 61-bit i64 as a Protobuf varint (negative values use 10-byte two's complement).
func protoEncodeVarint(n int64) string {
	if (n >= 0) {
		return encodeVarintPos(n)
	} else {
		return encodeVarintNeg(n)
	}
}

// Fast-path varint decoder for 3..8-byte non-negative values (up to 56 bits), falling back to
// proto-decode-varint-u64 on 9..10-byte varints.
// local
func decodeVarintI64Loop(buf string, n int64, pos int64, shift int64, acc int64, start int64) Result[struct{ Head int64; Tail int64 }, string] {
	if (pos >= n) {
		return err("varint: truncated input")
	} else if (shift >= 56) {
		_ = protoDecodeVarintU64(buf, start)
		if false {
			return err(e)
		}
		if false {
			_ = protoU64ToI64(alHead(p))
			if false {
				return err(e)
			}
			if false {
				return ok(alCons(v, alTail(p)))
			}
			panic("non-exhaustive")
		}
		panic("non-exhaustive")
	} else {
		b := alAt(buf, pos)
		val := (acc | alWrap(alShl((b & 127), shift)))
		if (b < 128) {
			return ok(alCons(val, alWrap((pos + 1))))
		} else {
			return decodeVarintI64Loop(buf, n, alWrap((pos + 1)), alWrap((shift + 7)), val, start)
		}
	}
}

// Decode a Protobuf varint starting at pos into a signed 61-bit i64.
func protoDecodeVarint(buf string, pos int64) Result[struct{ Head int64; Tail int64 }, string] {
	n := alLen(buf)
	if (pos < 0) {
		return err("varint: negative offset")
	} else if (pos >= n) {
		return err("varint: truncated input")
	} else {
		b0 := alAt(buf, pos)
		if (b0 < 128) {
			return ok(alCons(b0, alWrap((pos + 1))))
		} else {
			p1 := alWrap((pos + 1))
			if (p1 >= n) {
				return err("varint: truncated input")
			} else {
				b1 := alAt(buf, p1)
				if (b1 < 128) {
					return ok(alCons(((b0 & 127) | alWrap(alShl(b1, 7))), alWrap((pos + 2))))
				} else {
					return decodeVarintI64Loop(
						buf,
						n,
						alWrap((pos + 2)),
						14,
						((b0 & 127) | alWrap(alShl((b1 & 127), 7))),
						pos,
					)
				}
			}
		}
	}
}

// Apply Protobuf 64-bit ZigZag encoding to a two's-complement signed ProtoU64.
func protoZigzagEncodeU64(v ProtoU64) ProtoU64 {
	hi := u32(protou64Hi(v))
	lo := u32(protou64Lo(v))
	sign := func() any { if (hi >= 2147483648) { return 4294967295 }; return 0 }()
	shHi := u32((alWrap(alShl(hi, 1)) | alShr(lo, 31)))
	shLo := u32(alWrap(alShl(lo, 1)))
	return makeProtou64((shHi ^ sign), (shLo ^ sign))
}

// Reverse Protobuf 64-bit ZigZag encoding back to a two's-complement signed ProtoU64.
func protoZigzagDecodeU64(v ProtoU64) ProtoU64 {
	hi := u32(protou64Hi(v))
	lo := u32(protou64Lo(v))
	mask := func() any { if ((lo & 1) == 1) { return 4294967295 }; return 0 }()
	urHi := alShr(hi, 1)
	urLo := u32((alShr(lo, 1) | alWrap(alShl((hi & 1), 31))))
	return makeProtou64((urHi ^ mask), (urLo ^ mask))
}

// Encode a signed 61-bit integer using Protobuf sint64 ZigZag varint encoding.
func protoEncodeSint64(n int64) string {
	if ((n >= -288230376151711744) && (n < 288230376151711744)) {
		return encodeVarintPos(func() any { if (n < 0) { return alWrap((alWrap((-2 * n)) - 1)) }; return alWrap(alShl(n, 1)) }())
	} else {
		return protoEncodeVarintU64(protoZigzagEncodeU64(protoI64ToU64(n)))
	}
}

// Decode a Protobuf sint64 ZigZag varint starting at pos into a signed 61-bit i64.
func protoDecodeSint64(buf string, pos int64) Result[struct{ Head int64; Tail int64 }, string] {
	n := alLen(buf)
	if (pos < 0) {
		return err("varint: negative offset")
	} else if (pos >= n) {
		return err("varint: truncated input")
	} else {
		b0 := alAt(buf, pos)
		if (b0 < 128) {
			return ok(alCons(func() any { if ((b0 & 1) == 1) { return alWrap((0 - alWrap((alShr(b0, 1) + 1)))) }; return alShr(b0, 1) }(), alWrap((pos + 1))))
		} else {
			_ = protoDecodeVarintU64(buf, pos)
			if false {
				return err(e)
			}
			if false {
				_ = protoU64ToI64(protoZigzagDecodeU64(alHead(p)))
				if false {
					return err(e)
				}
				if false {
					return ok(alCons(v, alTail(p)))
				}
				panic("non-exhaustive")
			}
			panic("non-exhaustive")
		}
	}
}

// Encode the low 32 bits of v as 4 little-endian bytes (Protobuf fixed32).
func protoEncodeFixed32(v int64) string {
	return bytesU32(u32(v))
}

// Return t iff [pos, pos+width) lies inside a buffer of n bytes, written as `pos > n - width`
// so an extreme pos can never wrap the 61-bit fixnum sum past the bound.
// local
func spanOk(pos int64, width int64, n int64) bool {
	return ((pos >= 0) && (n >= width) && (pos <= alWrap((n - width))))
}

// Decode an unsigned 32-bit little-endian integer starting at pos.
func protoDecodeFixed32(buf string, pos int64) Result[struct{ Head int64; Tail int64 }, string] {
	if (!(alTruthy(spanOk(pos, 4, alLen(buf))))) {
		return err("fixed32: truncated input")
	} else {
		return ok(alCons(decodeU32Le(buf, pos), alWrap((pos + 4))))
	}
}

// Encode a signed 32-bit integer as 4 little-endian bytes (Protobuf sfixed32).
func protoEncodeSfixed32(v int64) string {
	return bytesU32(u32(v))
}

// Decode a signed 32-bit little-endian integer starting at pos.
func protoDecodeSfixed32(buf string, pos int64) Result[struct{ Head int64; Tail int64 }, string] {
	_ = protoDecodeFixed32(buf, pos)
	if false {
		return err(e)
	}
	if false {
		u := alHead(p)
		return ok(alCons(func() any { if (u >= 2147483648) { return alWrap((u - 4294967296)) }; return u }(), alTail(p)))
	}
	panic("non-exhaustive")
}

// Encode a full 64-bit ProtoU64 as 8 little-endian bytes (Protobuf fixed64).
func protoEncodeFixed64U64(v ProtoU64) string {
	return alCat(bytesU32(u32(protou64Lo(v))), bytesU32(u32(protou64Hi(v))))
}

// Decode 8 little-endian bytes starting at pos into a full 64-bit ProtoU64.
func protoDecodeFixed64U64(buf string, pos int64) Result[struct{ Head ProtoU64; Tail int64 }, string] {
	if (!(alTruthy(spanOk(pos, 8, alLen(buf))))) {
		return err("fixed64: truncated input")
	} else {
		lo := decodeU32Le(buf, pos)
		hi := decodeU32Le(buf, alWrap((pos + 4)))
		return ok(alCons(makeProtou64(hi, lo), alWrap((pos + 8))))
	}
}

// Encode a signed 61-bit i64 as 8 little-endian bytes (Protobuf fixed64/sfixed64).
func protoEncodeFixed64(v int64) string {
	return bytesU64(v)
}

// Decode 8 little-endian bytes starting at pos into a signed 61-bit i64.
func protoDecodeFixed64(buf string, pos int64) Result[struct{ Head int64; Tail int64 }, string] {
	_ = protoDecodeFixed64U64(buf, pos)
	if false {
		return err(e)
	}
	if false {
		_ = protoU64ToI64(alHead(p))
		if false {
			return err(e)
		}
		if false {
			return ok(alCons(v, alTail(p)))
		}
		panic("non-exhaustive")
	}
	panic("non-exhaustive")
}

// Encode a validated field tag `(field-num << 3) | wire-type` directly without Result wrapping.
// local
func encodeTagRaw(fieldNum int64, wireType int64) string {
	return encodeVarintPos((alWrap(alShl(fieldNum, 3)) | wireType))
}

// Encode a Protobuf field tag `(field-num << 3) | wire-type` as a varint, failing closed on a field
// number outside 1..PB-MAX-FIELD-NUM or a wire type other than 0, 1, 2, or 5 (groups are unsupported).
func protoEncodeTag(fieldNum int64, wireType int64) Result[string, string] {
	if ((fieldNum < 1) || (fieldNum > 536870911)) {
		return err("tag: field number out of valid range 1..536870911")
	} else if (!((wireType == 0) || (wireType == 1) || (wireType == 2) || (wireType == 5))) {
		return err("tag: wire type must be 0, 1, 2, or 5")
	} else {
		return ok(encodeTagRaw(fieldNum, wireType))
	}
}

// Prefix an encoded field value with a validated tag without intermediate Result allocation.
// local
func tagged(num int64, wireType int64, payload string) Result[string, string] {
	if ((num < 1) || (num > 536870911)) {
		return err("tag: field number out of valid range 1..536870911")
	} else {
		return ok(alCat(encodeTagRaw(num, wireType), payload))
	}
}

// Concatenate encoded field parts in order, returning the first error if any part failed.
// local
func concatLoop(parts []Result[string, string], acc []string) Result[string, string] {
	if (parts == nil) {
		return ok(bytesConcat(reverse(acc)))
	} else {
		_ = alHead(parts)
		if false {
			return err(e)
		}
		if false {
			return concatLoop(alTail(parts), alCons(s, acc))
		}
		panic("non-exhaustive")
	}
}

// Join a list of fallible field encodings into one message, failing closed on the first error.
func protoConcat(parts []Result[string, string]) Result[string, string] {
	return concatLoop(parts, nil)
}

// Decode a Protobuf field tag starting at pos, validating field number and wire type.
func protoDecodeTag(buf string, pos int64) Result[struct{ Head struct{ Head int64; Tail int64 }; Tail int64 }, string] {
	_ = protoDecodeVarintU64(buf, pos)
	if false {
		return err(e)
	}
	if false {
		u := alHead(p)
		hi := protou64Hi(u)
		lo := protou64Lo(u)
		if (!(hi == 0)) {
			return err("tag: field number exceeds 32-bit tag range")
		} else {
			fnum := alShr(lo, 3)
			wtype := (lo & 7)
			if ((fnum < 1) || (fnum > 536870911)) {
				return err("tag: field number out of valid range 1..536870911")
			} else if ((wtype == 3) || (wtype == 4)) {
				return err("tag: deprecated group wire types 3 and 4 are unsupported")
			} else if ((!(wtype == 0)) && (!(wtype == 1)) && (!(wtype == 2)) && (!(wtype == 5))) {
				return err("tag: invalid wire type")
			} else {
				return ok(alCons(alCons(fnum, wtype), alTail(p)))
			}
		}
	}
	panic("non-exhaustive")
}

// Encode a varint field (int32/int64/uint32/uint64/enum) with field number num, packing
// 1-byte tag + 1..3-byte positive varints into a single bytes-u32 write.
func protoFieldVarint(num int64, n int64) Result[string, string] {
	if ((num < 1) || (num > 536870911)) {
		return err("tag: field number out of valid range 1..536870911")
	} else if ((num <= 15) && (n >= 0) && (n < 2097152)) {
		tag := alWrap(alShl(num, 3))
		if (n < 128) {
			return ok(alSub(bytesU32((tag | alWrap(alShl(n, 8)))), 0, 2))
		} else if (n < 16384) {
			return ok(alSub(bytesU32((tag | (alWrap(alShl(((n & 127) | 128), 8)) | alWrap(alShl(alShr(n, 7), 16))))), 0, 3))
		} else {
			return ok(bytesU32((tag | (alWrap(alShl(((n & 127) | 128), 8)) | (alWrap(alShl(((alShr(n, 7) & 127) | 128), 16)) | alWrap(alShl(alShr(n, 14), 24)))))))
		}
	} else {
		return ok(alCat(encodeTagRaw(num, 0), protoEncodeVarint(n)))
	}
}

// Encode a full 64-bit unsigned varint field with field number num.
func protoFieldVarintU64(num int64, v ProtoU64) Result[string, string] {
	return tagged(num, 0, protoEncodeVarintU64(v))
}

// Encode a ZigZag sint64 field with field number num.
func protoFieldSint64(num int64, n int64) Result[string, string] {
	return tagged(num, 0, protoEncodeSint64(n))
}

// Encode a boolean field with field number num.
func protoFieldBool(num int64, b bool) Result[string, string] {
	return tagged(num, 0, bytesByte(func() any { if alTruthy(b) { return 1 }; return 0 }()))
}

// Encode a fixed32/sfixed32 field with field number num.
func protoFieldFixed32(num int64, n int64) Result[string, string] {
	return tagged(num, 5, bytesU32(u32(n)))
}

// Encode a fixed64/sfixed64 field from a 61-bit i64 with field number num.
func protoFieldFixed64(num int64, n int64) Result[string, string] {
	return tagged(num, 1, bytesU64(n))
}

// Encode a full 64-bit fixed64 field from ProtoU64 with field number num.
func protoFieldFixed64U64(num int64, v ProtoU64) Result[string, string] {
	return tagged(num, 1, protoEncodeFixed64U64(v))
}

// Encode a length-delimited bytes field, failing closed above the 16 MiB PB-MAX-LEN decode bound.
func protoFieldBytes(num int64, data string) Result[string, string] {
	n := alLen(data)
	if (n > 16777216) {
		return err("proto: length-delimited field exceeds 16 MiB bound")
	} else if ((num < 1) || (num > 536870911)) {
		return err("tag: field number out of valid range 1..536870911")
	} else {
		return ok(alCat(encodeTagRaw(num, 2), encodeVarintPos(n), data))
	}
}

// Return t iff b is a UTF-8 continuation byte (0x80..0xBF).
// local
func utf8ContP(b int64) bool {
	return ((b >= 128) && (b <= 191))
}

// Validate RFC 3629 UTF-8 bytes in s starting at pos (rejecting overlongs, surrogates, and > U+10FFFF).
// local
func validUtf8Loop(s string, pos int64, n int64) bool {
	if (pos >= n) {
		return true
	} else {
		b0 := alAt(s, pos)
		if (b0 < 128) {
			return validUtf8Loop(s, alWrap((pos + 1)), n)
		} else if ((b0 >= 194) && (b0 <= 223)) {
			if ((alWrap((pos + 1)) < n) && alTruthy(utf8ContP(alAt(s, alWrap((pos + 1)))))) {
				return validUtf8Loop(s, alWrap((pos + 2)), n)
			} else {
				panic("non-exhaustive")
			}
		} else if ((b0 >= 224) && (b0 <= 239)) {
			if (alWrap((pos + 2)) >= n) {
				return nil
			} else {
				b1 := alAt(s, alWrap((pos + 1)))
				b2 := alAt(s, alWrap((pos + 2)))
				if (!alTruthy(utf8ContP(b2))) {
					return nil
				} else if (b0 == 224) {
					if ((b1 >= 160) && (b1 <= 191)) {
						return validUtf8Loop(s, alWrap((pos + 3)), n)
					} else {
						panic("non-exhaustive")
					}
				} else if (b0 == 237) {
					if ((b1 >= 128) && (b1 <= 159)) {
						return validUtf8Loop(s, alWrap((pos + 3)), n)
					} else {
						panic("non-exhaustive")
					}
				} else if alTruthy(utf8ContP(b1)) {
					return validUtf8Loop(s, alWrap((pos + 3)), n)
				} else {
					return nil
				}
			}
		} else if ((b0 >= 240) && (b0 <= 244)) {
			if (alWrap((pos + 3)) >= n) {
				return nil
			} else {
				b1 := alAt(s, alWrap((pos + 1)))
				b2 := alAt(s, alWrap((pos + 2)))
				b3 := alAt(s, alWrap((pos + 3)))
				if (!(alTruthy(utf8ContP(b2)) && alTruthy(utf8ContP(b3)))) {
					return nil
				} else if (b0 == 240) {
					if ((b1 >= 144) && (b1 <= 191)) {
						return validUtf8Loop(s, alWrap((pos + 4)), n)
					} else {
						panic("non-exhaustive")
					}
				} else if (b0 == 244) {
					if ((b1 >= 128) && (b1 <= 143)) {
						return validUtf8Loop(s, alWrap((pos + 4)), n)
					} else {
						panic("non-exhaustive")
					}
				} else if alTruthy(utf8ContP(b1)) {
					return validUtf8Loop(s, alWrap((pos + 4)), n)
				} else {
					return nil
				}
			}
		} else {
			return nil
		}
	}
}

// Return t iff s is valid RFC 3629 UTF-8.
// local
func validUtf8P(s string) bool {
	return validUtf8Loop(s, 0, alLen(s))
}

// Encode a length-delimited UTF-8 string field with field number num, rejecting invalid UTF-8.
func protoFieldString(num int64, s string) Result[string, string] {
	if (!alTruthy(validUtf8P(s))) {
		return err("proto: string field contains invalid UTF-8")
	} else {
		return protoFieldBytes(num, s)
	}
}

// Encode an embedded length-delimited submessage with field number num.
func protoFieldSubmsg(num int64, msgBytes string) Result[string, string] {
	return protoFieldBytes(num, msgBytes)
}

// Encode a list of ProtoField records into a flat chunk list for single-pass bytes-concat,
// verifying each field number and that wire-type matches the ProtoVal variant.
// local
func encodeFieldsLoop(fs []ProtoField, acc []string) Result[string, string] {
	if (fs == nil) {
		return ok(bytesConcat(reverse(acc)))
	} else {
		f := alHead(fs)
		num := protofieldNum(f)
		wt := protofieldWireType(f)
		if ((num < 1) || (num > 536870911)) {
			return err("tag: field number out of valid range 1..536870911")
		} else {
			__xar_m := protofieldVal(f)
			if __xar_v, ok := __xar_m.(PbVarint); ok {
				u := __xar_v.Val
				_ = u
				if (wt == 0) {
					return encodeFieldsLoop(alTail(fs), alCons(protoEncodeVarintU64(u), alCons(encodeTagRaw(num, 0), acc)))
				} else {
					return err("proto: ProtoField wire-type does not match PbVarint")
				}
			}
			if __xar_v, ok := __xar_m.(PbFixed64); ok {
				u := __xar_v.Val
				_ = u
				if (wt == 1) {
					return encodeFieldsLoop(
						alTail(fs),
						alCons(protoEncodeFixed64U64(u), alCons(encodeTagRaw(num, 1), acc)),
					)
				} else {
					return err("proto: ProtoField wire-type does not match PbFixed64")
				}
			}
			if __xar_v, ok := __xar_m.(PbBytes); ok {
				bs := __xar_v.Val
				_ = bs
				blen := alLen(bs)
				if (!(wt == 2)) {
					return err("proto: ProtoField wire-type does not match PbBytes")
				} else if (blen > 16777216) {
					return err("proto: length-delimited field exceeds 16 MiB bound")
				} else {
					return encodeFieldsLoop(
						alTail(fs),
						alCons(bs, alCons(encodeVarintPos(blen), alCons(encodeTagRaw(num, 2), acc))),
					)
				}
			}
			if __xar_v, ok := __xar_m.(PbFixed32); ok {
				v := __xar_v.Val
				_ = v
				if (wt == 5) {
					return encodeFieldsLoop(alTail(fs), alCons(bytesU32(u32(v)), alCons(encodeTagRaw(num, 5), acc)))
				} else {
					return err("proto: ProtoField wire-type does not match PbFixed32")
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Encode a list of ProtoField records into Protobuf binary wire format, failing on an invalid tag.
func protoEncodeFields(fields []ProtoField) Result[string, string] {
	return encodeFieldsLoop(fields, nil)
}

// Encode a list of varints into packed payload bytes, failing fast on count or 16 MiB bounds.
// local
func packVarints(xs []int64, cnt int64, nbytes int64, acc []string) Result[string, string] {
	if (xs == nil) {
		return ok(bytesConcat(reverse(acc)))
	} else if (cnt >= 1048576) {
		return err("packed: exceeds maximum element count")
	} else {
		chunk := protoEncodeVarint(alHead(xs))
		nextBytes := alWrap((nbytes + alLen(chunk)))
		if (nextBytes > 16777216) {
			return err("proto: length-delimited field exceeds 16 MiB bound")
		} else {
			return packVarints(alTail(xs), alWrap((cnt + 1)), nextBytes, alCons(chunk, acc))
		}
	}
}

// Emit a packed field encoder body, validating the field number before eliding an empty payload.
// macro
func packedField(num any, xs any, payloadExpr any) any {
	return alQuasiquote(alList(alSym("match"), alList(alSym("proto-encode-tag"), alUnquote(num), 2), alList(alList(alSym("err"), alSym("e")), alList(alSym("err"), alSym("e"))), alList(alList(alSym("ok"), alSym("tag")), alList(alSym("if"), alList(alSym("null"), alUnquote(xs)), alList(alSym("ok"), ""), alList(alSym("match"), alUnquote(payloadExpr), alList(alList(alSym("err"), alSym("e")), alList(alSym("err"), alSym("e"))), alList(alList(alSym("ok"), alSym("payload")), alList(alSym("ok"), alList(alSym("cat"), alSym("tag"), alList(alSym("encode-varint-pos"), alList(alSym("len"), alSym("payload"))), alSym("payload")))))))))
}

// Encode a packed repeated varint field with field number num (always validating num).
func protoEncodePackedVarint(num int64, xs []int64) Result[string, string] {
	return packedField(num, xs, packVarints(xs, 0, 0, nil))
}

// Decode packed repeated varints from a length-delimited byte slice with 1-2 byte fast path.
// local
func unpackVarints(data string, n int64, pos int64, count int64, acc []int64) Result[[]int64, string] {
	if (pos == n) {
		return ok(reverse(acc))
	} else if (count >= 1048576) {
		return err("packed: exceeds maximum element count")
	} else {
		b0 := alAt(data, pos)
		if (b0 < 128) {
			return unpackVarints(data, n, alWrap((pos + 1)), alWrap((count + 1)), alCons(b0, acc))
		} else {
			p1 := alWrap((pos + 1))
			if (p1 >= n) {
				return err("varint: truncated input")
			} else {
				b1 := alAt(data, p1)
				if (b1 < 128) {
					return unpackVarints(
						data,
						n,
						alWrap((pos + 2)),
						alWrap((count + 1)),
						alCons(((b0 & 127) | alWrap(alShl(b1, 7))), acc),
					)
				} else {
					_ = protoDecodeVarint(data, pos)
					if false {
						return err(e)
					}
					if false {
						return unpackVarints(data, n, alTail(p), alWrap((count + 1)), alCons(alHead(p), acc))
					}
					panic("non-exhaustive")
				}
			}
		}
	}
}

// Decode a packed repeated varint payload into a list of i64 values.
func protoDecodePackedVarint(data string) Result[[]int64, string] {
	if (alLen(data) > 16777216) {
		return err("proto: length-delimited field exceeds 16 MiB bound")
	} else {
		return unpackVarints(data, alLen(data), 0, 0, nil)
	}
}

// Encode a list of sint64 values into packed ZigZag varint bytes, failing fast on bounds.
// local
func packSint64s(xs []int64, cnt int64, nbytes int64, acc []string) Result[string, string] {
	if (xs == nil) {
		return ok(bytesConcat(reverse(acc)))
	} else if (cnt >= 1048576) {
		return err("packed: exceeds maximum element count")
	} else {
		chunk := protoEncodeSint64(alHead(xs))
		nextBytes := alWrap((nbytes + alLen(chunk)))
		if (nextBytes > 16777216) {
			return err("proto: length-delimited field exceeds 16 MiB bound")
		} else {
			return packSint64s(alTail(xs), alWrap((cnt + 1)), nextBytes, alCons(chunk, acc))
		}
	}
}

// Encode a packed repeated sint64 field with field number num (always validating num).
func protoEncodePackedSint64(num int64, xs []int64) Result[string, string] {
	return packedField(num, xs, packSint64s(xs, 0, 0, nil))
}

// Decode packed repeated sint64 values from a length-delimited byte slice.
// local
func unpackSint64s(data string, n int64, pos int64, count int64, acc []int64) Result[[]int64, string] {
	if (pos == n) {
		return ok(reverse(acc))
	} else if (count >= 1048576) {
		return err("packed: exceeds maximum element count")
	} else {
		_ = protoDecodeSint64(data, pos)
		if false {
			return err(e)
		}
		if false {
			return unpackSint64s(data, n, alTail(p), alWrap((count + 1)), alCons(alHead(p), acc))
		}
		panic("non-exhaustive")
	}
}

// Decode a packed repeated sint64 payload into a list of i64 values.
func protoDecodePackedSint64(data string) Result[[]int64, string] {
	if (alLen(data) > 16777216) {
		return err("proto: length-delimited field exceeds 16 MiB bound")
	} else {
		return unpackSint64s(data, alLen(data), 0, 0, nil)
	}
}

// Encode a list of fixed32 values into packed 4-byte LE chunks, failing fast on bounds.
// local
func packFixed32s(xs []int64, cnt int64, acc []string) Result[string, string] {
	if (xs == nil) {
		return ok(bytesConcat(reverse(acc)))
	} else if (cnt >= 1048576) {
		return err("packed: exceeds maximum element count")
	} else {
		return packFixed32s(alTail(xs), alWrap((cnt + 1)), alCons(protoEncodeFixed32(alHead(xs)), acc))
	}
}

// Encode a packed repeated fixed32 field with field number num (always validating num).
func protoEncodePackedFixed32(num int64, xs []int64) Result[string, string] {
	return packedField(num, xs, packFixed32s(xs, 0, nil))
}

// Decode packed repeated fixed32 values from a length-delimited byte slice.
// local
func unpackFixed32s(data string, n int64, pos int64, count int64, acc []int64) Result[[]int64, string] {
	if (pos == n) {
		return ok(reverse(acc))
	} else if (count >= 1048576) {
		return err("packed: exceeds maximum element count")
	} else {
		_ = protoDecodeFixed32(data, pos)
		if false {
			return err(e)
		}
		if false {
			return unpackFixed32s(data, n, alTail(p), alWrap((count + 1)), alCons(alHead(p), acc))
		}
		panic("non-exhaustive")
	}
}

// Decode a packed repeated fixed32 payload into a list of unsigned 32-bit i64 values.
func protoDecodePackedFixed32(data string) Result[[]int64, string] {
	if (alLen(data) > 16777216) {
		return err("proto: length-delimited field exceeds 16 MiB bound")
	} else if (!(alMod(alLen(data), 4) == 0)) {
		return err("packed fixed32: byte length is not a multiple of 4")
	} else {
		return unpackFixed32s(data, alLen(data), 0, 0, nil)
	}
}

// Encode a list of fixed64 values into packed 8-byte LE chunks, failing fast on bounds.
// local
func packFixed64s(xs []int64, cnt int64, acc []string) Result[string, string] {
	if (xs == nil) {
		return ok(bytesConcat(reverse(acc)))
	} else if (cnt >= 1048576) {
		return err("packed: exceeds maximum element count")
	} else {
		return packFixed64s(alTail(xs), alWrap((cnt + 1)), alCons(protoEncodeFixed64(alHead(xs)), acc))
	}
}

// Encode a packed repeated fixed64 field with field number num (always validating num).
func protoEncodePackedFixed64(num int64, xs []int64) Result[string, string] {
	return packedField(num, xs, packFixed64s(xs, 0, nil))
}

// Decode packed repeated fixed64 values from a length-delimited byte slice.
// local
func unpackFixed64s(data string, n int64, pos int64, count int64, acc []int64) Result[[]int64, string] {
	if (pos == n) {
		return ok(reverse(acc))
	} else if (count >= 1048576) {
		return err("packed: exceeds maximum element count")
	} else {
		_ = protoDecodeFixed64(data, pos)
		if false {
			return err(e)
		}
		if false {
			return unpackFixed64s(data, n, alTail(p), alWrap((count + 1)), alCons(alHead(p), acc))
		}
		panic("non-exhaustive")
	}
}

// Decode a packed repeated fixed64 payload into a list of i64 values.
func protoDecodePackedFixed64(data string) Result[[]int64, string] {
	if (alLen(data) > 16777216) {
		return err("proto: length-delimited field exceeds 16 MiB bound")
	} else if (!(alMod(alLen(data), 8) == 0)) {
		return err("packed fixed64: byte length is not a multiple of 8")
	} else {
		return unpackFixed64s(data, alLen(data), 0, 0, nil)
	}
}

// Skip a single field value starting at pos given its decoded wire-type, returning next offset.
// Rejects negative or out-of-range offsets for every wire type before any arithmetic.
func protoSkipField(buf string, pos int64, wireType int64) Result[int64, string] {
	n := alLen(buf)
	if ((pos < 0) || (pos > n)) {
		return err("skip: offset out of range")
	} else if (wireType == 0) {
		_ = protoDecodeVarintU64(buf, pos)
		if false {
			return err(e)
		}
		if false {
			return ok(alTail(p))
		}
		panic("non-exhaustive")
	} else if (wireType == 1) {
		if alTruthy(spanOk(pos, 8, n)) {
			return ok(alWrap((pos + 8)))
		} else {
			return err("skip: truncated fixed64")
		}
	} else if (wireType == 2) {
		_ = protoDecodeVarintU64(buf, pos)
		if false {
			return err(e)
		}
		if false {
			u := alHead(p)
			start := alTail(p)
			if ((!(protou64Hi(u) == 0)) || (protou64Lo(u) > 16777216)) {
				return err("skip: length-delimited size exceeds 16 MiB bound")
			} else {
				end := alWrap((start + protou64Lo(u)))
				if (end > n) {
					return err("skip: truncated length-delimited field")
				} else {
					return ok(end)
				}
			}
		}
		panic("non-exhaustive")
	} else if (wireType == 5) {
		if alTruthy(spanOk(pos, 4, n)) {
			return ok(alWrap((pos + 4)))
		} else {
			return err("skip: truncated fixed32")
		}
	} else {
		return err("skip: unsupported wire type")
	}
}

// Single decoded Protobuf field result returned to decode-msg-loop so the message decoder loop
// stays strictly self-tail-recursive (O(1) stack on Wasm32 --wasm-no-tail-call).
type PbFieldRes interface {
	isPbFieldRes()
}

type PbFieldOk struct {
	Field ProtoField
	Next int64
}

func (PbFieldOk) isPbFieldRes() {}

type PbFieldErr struct {
	Err string
}

func (PbFieldErr) isPbFieldRes() {}

// Decode one field value given validated field number and wire type, returning PbFieldRes.
// local
func decodeFieldValue(buf string, n int64, pos int64, fnum int64, wtype int64) PbFieldRes {
	if (wtype == 0) {
		if (pos >= n) {
			return PbFieldErr{Err: "varint: truncated input"}
		} else {
			b0 := alAt(buf, pos)
			if (b0 < 128) {
				return PbFieldOk{Field: makeProtofield(fnum, 0, PbVarint{Val: makeProtou64(0, b0)}), Next: alWrap((pos + 1))}
			} else {
				p1 := alWrap((pos + 1))
				if (p1 >= n) {
					return PbFieldErr{Err: "varint: truncated input"}
				} else {
					b1 := alAt(buf, p1)
					if (b1 < 128) {
						return PbFieldOk{Field: makeProtofield(fnum, 0, PbVarint{Val: makeProtou64(0, ((b0 & 127) | alWrap(alShl(b1, 7))))}), Next: alWrap((pos + 2))}
					} else {
						_ = protoDecodeVarintU64(buf, pos)
						if false {
							return PbFieldErr{Err: e}
						}
						if false {
							return PbFieldOk{Field: makeProtofield(fnum, 0, PbVarint{Val: alHead(p)}), Next: alTail(p)}
						}
						panic("non-exhaustive")
					}
				}
			}
		}
	} else if (wtype == 1) {
		if (!(alTruthy(spanOk(pos, 8, n)))) {
			return PbFieldErr{Err: "fixed64: truncated input"}
		} else {
			lo := bytesU32At(buf, pos)
			hi := bytesU32At(buf, alWrap((pos + 4)))
			return PbFieldOk{Field: makeProtofield(fnum, 1, PbFixed64{Val: makeProtou64(hi, lo)}), Next: alWrap((pos + 8))}
		}
	} else if (wtype == 2) {
		if (pos >= n) {
			return PbFieldErr{Err: "varint: truncated input"}
		} else {
			b0 := alAt(buf, pos)
			if (b0 < 128) {
				start := alWrap((pos + 1))
				end := alWrap((start + b0))
				if (end > n) {
					return PbFieldErr{Err: "proto: truncated length-delimited field"}
				} else {
					return PbFieldOk{Field: makeProtofield(fnum, 2, PbBytes{Val: alSub(buf, start, end)}), Next: end}
				}
			} else {
				_ = protoDecodeVarintU64(buf, pos)
				if false {
					return PbFieldErr{Err: e}
				}
				if false {
					u := alHead(p)
					start := alTail(p)
					if ((!(protou64Hi(u) == 0)) || (protou64Lo(u) > 16777216)) {
						return PbFieldErr{Err: "proto: length-delimited field exceeds 16 MiB bound"}
					} else {
						end := alWrap((start + protou64Lo(u)))
						if (end > n) {
							return PbFieldErr{Err: "proto: truncated length-delimited field"}
						} else {
							return PbFieldOk{Field: makeProtofield(fnum, 2, PbBytes{Val: alSub(buf, start, end)}), Next: end}
						}
					}
				}
				panic("non-exhaustive")
			}
		}
	} else if (wtype == 5) {
		if (!(alTruthy(spanOk(pos, 4, n)))) {
			return PbFieldErr{Err: "fixed32: truncated input"}
		} else {
			return PbFieldOk{Field: makeProtofield(fnum, 5, PbFixed32{Val: bytesU32At(buf, pos)}), Next: alWrap((pos + 4))}
		}
	} else {
		return PbFieldErr{Err: "proto: unsupported wire type"}
	}
}

// Iteratively decode all fields in a Protobuf message buffer up to PB-MAX-FIELDS, fast-pathing
// single-byte tags (field numbers 1..15) while staying strictly self-tail-recursive
// (O(1) stack on Wasm32 --wasm-no-tail-call).
// local
func decodeMsgLoop(buf string, n int64, pos int64, count int64, acc []ProtoField) Result[[]ProtoField, string] {
	if (pos == n) {
		return ok(reverse(acc))
	} else if (count >= 1048576) {
		return err("proto: exceeds maximum field count")
	} else {
		tb := alAt(buf, pos)
		if (tb < 128) {
			fnum := alShr(tb, 3)
			wtype := (tb & 7)
			if (fnum < 1) {
				return err("tag: field number out of valid range 1..536870911")
			} else if ((wtype == 3) || (wtype == 4)) {
				return err("tag: deprecated group wire types 3 and 4 are unsupported")
			} else if ((!(wtype == 0)) && (!(wtype == 1)) && (!(wtype == 2)) && (!(wtype == 5))) {
				return err("tag: invalid wire type")
			} else {
				__xar_m := decodeFieldValue(buf, n, alWrap((pos + 1)), fnum, wtype)
				if __xar_v, ok := __xar_m.(PbFieldErr); ok {
					e := __xar_v.Err
					_ = e
					return err(e)
				}
				if __xar_v, ok := __xar_m.(PbFieldOk); ok {
					fld := __xar_v.Field
					_ = fld
					nxt := __xar_v.Next
					_ = nxt
					return decodeMsgLoop(buf, n, nxt, alWrap((count + 1)), alCons(fld, acc))
				}
				panic("non-exhaustive")
			}
		} else {
			__xar_m := protoDecodeTag(buf, pos)
			if false {
				return err(e)
			}
			if false {
				__xar_m_2 := decodeFieldValue(buf, n, alTail(tp), alHead(alHead(tp)), alTail(alHead(tp)))
				if __xar_v, ok := __xar_m_2.(PbFieldErr); ok {
					e := __xar_v.Err
					_ = e
					return err(e)
				}
				if __xar_v, ok := __xar_m_2.(PbFieldOk); ok {
					fld := __xar_v.Field
					_ = fld
					nxt := __xar_v.Next
					_ = nxt
					return decodeMsgLoop(buf, n, nxt, alWrap((count + 1)), alCons(fld, acc))
				}
				panic("non-exhaustive")
			}
			panic("non-exhaustive")
		}
	}
}

// Decode an embedded Protobuf submessage while enforcing the maximum recursion depth.
func protoDecodeSubmessage(buf string, depth int64) Result[[]ProtoField, string] {
	if (depth < 0) {
		return err("proto: negative recursion depth")
	} else if (depth > 64) {
		return err("proto: exceeds maximum nesting depth (64)")
	} else if (alLen(buf) > 16777216) {
		return err("proto: message exceeds 16 MiB bound")
	} else {
		return decodeMsgLoop(buf, alLen(buf), 0, 0, nil)
	}
}

// Decode a top-level Protobuf binary message into an ordered list of ProtoField records.
func protoDecodeMessage(buf string) Result[[]ProtoField, string] {
	return protoDecodeSubmessage(buf, 0)
}

// Return the last field matching field number num (Proto3 singular last-wins semantics), or nil.
// local
func findFieldLoop(fields []ProtoField, num int64, found *ProtoField) *ProtoField {
	if (fields == nil) {
		return found
	} else {
		f := alHead(fields)
		return findFieldLoop(
			alTail(fields),
			num,
			func() any { if (protofieldNum(f) == num) { return f }; return found }(),
		)
	}
}

// Find the last ProtoField with field number num, or nil if absent.
func protoFindField(fields []ProtoField, num int64) *ProtoField {
	return findFieldLoop(fields, num, nil)
}

// Collect all ProtoFields matching field number num in wire order.
// local
func findAllLoop(fields []ProtoField, num int64, acc []ProtoField) []ProtoField {
	if (fields == nil) {
		return reverse(acc)
	} else {
		f := alHead(fields)
		return findAllLoop(
			alTail(fields),
			num,
			func() any { if (protofieldNum(f) == num) { return alCons(f, acc) }; return acc }(),
		)
	}
}

// Return all ProtoFields with field number num in wire order.
func protoFindAllFields(fields []ProtoField, num int64) []ProtoField {
	return findAllLoop(fields, num, nil)
}

// Encode a gRPC 5-byte length-prefixed frame: compressed(1) + big-endian len(4) + payload.
func grpcEncodeFrame(compressed bool, payload string) Result[string, string] {
	n := alLen(payload)
	if (n > 16777216) {
		return err("grpc: payload exceeds 16 MiB bound")
	} else {
		return ok(alCat(bytesByte(func() any { if alTruthy(compressed) { return 1 }; return 0 }()), encodeU32Be(n), payload))
	}
}

// Decode one gRPC 5-byte frame starting at pos, returning (Ok (cons GrpcFrame next-pos)).
func grpcDecodeFrameAt(buf string, pos int64) Result[struct{ Head GrpcFrame; Tail int64 }, string] {
	n := alLen(buf)
	if (pos < 0) {
		return err("grpc: negative offset")
	} else if (!(alTruthy(spanOk(pos, 5, n)))) {
		return err("incomplete: gRPC 5-byte header truncated")
	} else {
		cflag := alAt(buf, pos)
		plen := decodeU32Be(buf, alWrap((pos + 1)))
		if ((!(cflag == 0)) && (!(cflag == 1))) {
			return err("grpc: invalid compressed flag (must be 0 or 1)")
		} else if (plen > 16777216) {
			return err("grpc: frame length exceeds 16 MiB bound")
		} else if (plen > alWrap((n - alWrap((pos + 5))))) {
			return err("incomplete: gRPC payload truncated")
		} else {
			start := alWrap((pos + 5))
			end := alWrap((start + plen))
			return ok(alCons(makeGrpcframe((cflag == 1), alSub(buf, start, end)), end))
		}
	}
}

// Decode a single complete gRPC frame from buf, failing if trailing bytes remain.
func grpcDecodeFrame(buf string) Result[GrpcFrame, string] {
	_ = grpcDecodeFrameAt(buf, 0)
	if false {
		return err(e)
	}
	if false {
		if (!(alTail(p) == alLen(buf))) {
			return err("grpc: trailing bytes after frame")
		} else {
			return ok(alHead(p))
		}
	}
	panic("non-exhaustive")
}

// Decode a sequence of concatenated gRPC frames from a stream buffer.
// local
func grpcDecodeStreamLoop(buf string, n int64, pos int64, count int64, acc []GrpcFrame) Result[[]GrpcFrame, string] {
	if (pos == n) {
		return ok(reverse(acc))
	} else if (count >= 1048576) {
		return err("grpc: exceeds maximum frame count")
	} else {
		_ = grpcDecodeFrameAt(buf, pos)
		if false {
			return err(e)
		}
		if false {
			return grpcDecodeStreamLoop(buf, n, alTail(p), alWrap((count + 1)), alCons(alHead(p), acc))
		}
		panic("non-exhaustive")
	}
}

// Decode all gRPC 5-byte length-prefixed frames from buf, failing closed on any truncation.
func grpcDecodeStream(buf string) Result[[]GrpcFrame, string] {
	return grpcDecodeStreamLoop(buf, alLen(buf), 0, 0, nil)
}

