// [Alien pure view (rust) | 90 fns, 5 structs | 0 effectful]
// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and
// panics past the i128 range, and an integer literal outside it is a compile error.
pub type AlienInt = i128;
pub fn al_int_add(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_add(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_sub(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_sub(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_mul(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_mul(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
// Alien `num` is any number: an exact integer or an f64; mixing the two in arithmetic or a comparison panics,
// as Alien raises a type error.
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum AlienNum {
    Int(AlienInt),
    F64(f64),
}
impl From<i32> for AlienNum {
    fn from(x: i32) -> Self {
        AlienNum::Int(x as AlienInt)
    }
}
impl From<i64> for AlienNum {
    fn from(x: i64) -> Self {
        AlienNum::Int(x as AlienInt)
    }
}
impl From<i128> for AlienNum {
    fn from(x: i128) -> Self {
        AlienNum::Int(x)
    }
}
impl From<f64> for AlienNum {
    fn from(x: f64) -> Self {
        AlienNum::F64(x)
    }
}
impl PartialOrd for AlienNum {
    fn partial_cmp(&self, o: &Self) -> Option<std::cmp::Ordering> {
        match (self, o) {
            (AlienNum::Int(a), AlienNum::Int(b)) => a.partial_cmp(b),
            (AlienNum::F64(a), AlienNum::F64(b)) => a.partial_cmp(b),
            _ => panic!("Alien num comparison: cannot mix int and f64"),
        }
    }
}
impl std::fmt::Display for AlienNum {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            AlienNum::Int(v) => write!(f, "{}", v),
            AlienNum::F64(v) => write!(f, "{:?}", v),
        }
    }
}
pub fn al_num_from<T: Into<AlienNum>>(x: T) -> AlienNum {
    x.into()
}
pub fn al_num_arith(a: AlienNum, b: AlienNum, op: char) -> AlienNum {
    match (a, b) {
        (AlienNum::Int(x), AlienNum::Int(y)) => AlienNum::Int(match op { '+' => al_int_add(x, y), '-' => al_int_sub(x, y), _ => al_int_mul(x, y) }),
        (AlienNum::F64(x), AlienNum::F64(y)) => AlienNum::F64(match op { '+' => x + y, '-' => x - y, _ => x * y }),
        _ => panic!("Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)"),
    }
}
pub fn al_num_add(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '+')
}
impl std::ops::Add for AlienNum {
    type Output = AlienNum;
    fn add(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '+')
    }
}
pub fn al_num_sub(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '-')
}
impl std::ops::Sub for AlienNum {
    type Output = AlienNum;
    fn sub(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '-')
    }
}
pub fn al_num_mul(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '*')
}
impl std::ops::Mul for AlienNum {
    type Output = AlienNum;
    fn mul(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '*')
    }
}

// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_proto {
    // export: pb-wire-varint, pb-wire-i64, pb-wire-len, pb-wire-i32, pb-max-varint-bytes, pb-max-depth, pb-max-len, pb-max-fields, pb-max-field-num, protou64, make-protou64, protou64-p, protou64-hi, protou64-lo, protoval, pbvarint, pbfixed64, pbbytes, pbfixed32, protofield, make-protofield, protofield-p, protofield-num, protofield-wire-type, protofield-val, grpcframe, make-grpcframe, grpcframe-p, grpcframe-compressed, grpcframe-payload, proto-i64-to-u64, proto-u64-to-i64, proto-encode-varint-u64, proto-decode-varint-u64, proto-encode-varint, proto-decode-varint, proto-zigzag-encode-u64, proto-zigzag-decode-u64, proto-encode-sint64, proto-decode-sint64, proto-encode-fixed32, proto-decode-fixed32, proto-encode-sfixed32, proto-decode-sfixed32, proto-encode-fixed64-u64, proto-decode-fixed64-u64, proto-encode-fixed64, proto-decode-fixed64, proto-encode-tag, proto-decode-tag, proto-field-varint, proto-field-varint-u64, proto-field-sint64, proto-field-bool, proto-field-fixed32, proto-field-fixed64, proto-field-fixed64-u64, proto-field-bytes, proto-field-string, proto-field-submsg, proto-concat, proto-encode-fields, proto-encode-packed-varint, proto-decode-packed-varint, proto-encode-packed-sint64, proto-decode-packed-sint64, proto-encode-packed-fixed32, proto-decode-packed-fixed32, proto-encode-packed-fixed64, proto-decode-packed-fixed64, proto-skip-field, proto-decode-message, proto-decode-submessage, proto-find-field, proto-find-all-fields, grpc-encode-frame, grpc-decode-frame-at, grpc-decode-frame, grpc-decode-stream

    use result::*;

    /// Protobuf wire type 0: varint (int32, int64, uint32, uint64, sint32, sint64, bool, enum).
    pub fn pb_wire_varint() -> i64 {
        0
    }

    /// Protobuf wire type 1: 64-bit little-endian (fixed64, sfixed64, double).
    pub fn pb_wire_i64() -> i64 {
        1
    }

    /// Protobuf wire type 2: length-delimited (string, bytes, embedded messages, packed repeated).
    pub fn pb_wire_len() -> i64 {
        2
    }

    /// Protobuf wire type 5: 32-bit little-endian (fixed32, sfixed32, float).
    pub fn pb_wire_i32() -> i64 {
        5
    }

    /// Maximum encoded bytes for a 64-bit unsigned varint (ceil(64/7) = 10).
    pub fn pb_max_varint_bytes() -> i64 {
        10
    }

    /// Maximum nested submessage recursion depth permitted during decoding.
    pub fn pb_max_depth() -> i64 {
        64
    }

    /// Maximum length-delimited payload or gRPC frame payload size (16 MiB).
    pub fn pb_max_len() -> i64 {
        16777216
    }

    /// Maximum fields per decoded message, elements per packed field, and frames per gRPC stream.
    pub fn pb_max_fields() -> i64 {
        1048576
    }

    /// Maximum valid Protobuf field number (2^29 - 1).
    pub fn pb_max_field_num() -> i64 {
        536870911
    }

    /// Full 64-bit unsigned integer represented as two unsigned 32-bit fixnum halves.
    pub struct ProtoU64 {
        pub hi: i64,
        pub lo: i64,
    }

    pub fn make_protou64(hi: i64, lo: i64) -> ProtoU64 {
        ProtoU64 { hi, lo }
    }

    /// Decoded Protobuf wire value tagged by wire representation.
    #[derive(Debug, Clone, PartialEq)]
    pub enum ProtoVal {
        PbVarint(ProtoU64),
        PbFixed64(ProtoU64),
        PbBytes(String),
        PbFixed32(i64),
    }

    /// Single decoded Protobuf field pairing field number, wire type, and wire value.
    pub struct ProtoField {
        pub num: i64,
        pub wire_type: i64,
        pub val: ProtoVal,
    }

    pub fn make_protofield(num: i64, wire_type: i64, val: ProtoVal) -> ProtoField {
        ProtoField { num, wire_type, val }
    }

    /// Decoded gRPC 5-byte length-prefixed frame with compression flag and raw payload.
    pub struct GrpcFrame {
        pub compressed: bool,
        pub payload: String,
    }

    pub fn make_grpcframe(compressed: bool, payload: String) -> GrpcFrame {
        GrpcFrame { compressed, payload }
    }

    /// Encode byte value b (0..255) as a 1-byte string.
    // local
    fn byte_str(b: i64) -> String {
        bytes_byte(b)
    }

    /// Mask an integer to its unsigned 32-bit representation (0 .. 4294967295).
    // local
    fn u32(x: i64) -> i64 {
        (x & 4294967295)
    }

    /// Encode an unsigned 32-bit integer as 4 big-endian bytes in one allocation via bytes-u32.
    // local
    fn encode_u32_be(v: i64) -> String {
        bytes_u32((((v >> 24) & 255) | (al_wrap((((v >> 16) & 255) << 8)) | (al_wrap((((v >> 8) & 255) << 16)) | al_wrap(((v & 255) << 24))))))
    }

    /// Decode an unsigned 32-bit big-endian integer starting at pos (caller ensures pos+4 <= len).
    // local
    fn decode_u32_be(s: String, pos: i64) -> i64 {
        (al_wrap((al_at(s, pos) << 24)) | (al_wrap((al_at(s, al_wrap((pos + 1))) << 16)) | (al_wrap((al_at(s, al_wrap((pos + 2))) << 8)) | al_at(s, al_wrap((pos + 3))))))
    }

    /// Decode an unsigned 32-bit little-endian integer starting at pos (caller ensures pos+4 <= len).
    // local
    fn decode_u32_le(s: String, pos: i64) -> i64 {
        bytes_u32_at(s, pos)
    }

    /// Convert a signed 61-bit Alien i64 into a full 64-bit two's-complement ProtoU64.
    pub fn proto_i64_to_u64(n: i64) -> ProtoU64 {
        make_protou64(u32((n >> 32)), u32(n))
    }

    /// Convert a 64-bit two's-complement ProtoU64 into a signed 61-bit Alien i64, failing if out of range.
    pub fn proto_u64_to_i64(v: ProtoU64) -> Result<i64, String> {
        let hi = u32(protou64_hi(v));
        let lo = u32(protou64_lo(v));
        if (hi < 268435456) {
            ok((al_wrap((hi << 32)) | lo))
        } else if (hi >= 4026531840) {
            let signed_hi = al_wrap((hi - 4294967296));
            ok(al_wrap((al_wrap((signed_hi << 32)) + lo)))
        } else {
            err("varint: value outside signed 61-bit i64 range")
        }
    }

    /// Encode a non-negative 61-bit integer (> 34359738367) into base-128 varint bytes.
    // local
    fn encode_varint_pos_loop(n: i64, acc: Vec<String>) -> String {
        if (n < 128) {
            bytes_concat(reverse(cons(byte_str(n), acc)))
        } else {
            encode_varint_pos_loop((n >> 7), cons(byte_str(((n & 127) | 128)), acc))
        }
    }

    /// Emit a little-endian word of at most five varint bytes. Fold from the top byte down
    /// to keep the existing hot path's XOR association and register use.
    // macro
    pub fn varint_word(value: Val, first: Val, width: Val, terminal: Val) -> Val {
        let last = (width - 1);
        let fold = (|self_, i, acc| {
            if (i < 0) {
                acc
            } else {
                let shift = (7 * (first + i));
                let bits = (if (shift == 0) { value } else { vec![sym("fxshr"), value, shift] });
                let group = if (al_truthy(&(terminal)) && (i == last)) {
                    bits
                } else {
                    vec![sym("fxor"), vec![sym("fxand"), bits, 127], 128]
                };
                let part = (if (i == 0) { group } else { vec![sym("fxshl"), group, (8 * i)] });
                self_(self_, (i - 1), (if (i == last) { part } else { vec![sym("fxor"), part, acc] }))
            }
        });
        fold(fold, last, None)
    }

    /// Fast-path base-128 varint encoder for non-negative 61-bit integers (1-2 allocations for 1..5 bytes).
    // local
    fn encode_varint_pos(n: i64) -> String {
        if (n < 128) {
            bytes_byte(n)
        } else if (n < 16384) {
            (&(bytes_u32(varint_word(n, 0, 2, true)))[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else if (n < 2097152) {
            (&(bytes_u32(varint_word(n, 0, 3, true)))[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else if (n < 268435456) {
            bytes_u32(varint_word(n, 0, 4, true))
        } else if (n < 34359738368) {
            (&(bytes_u64(varint_word(n, 0, 5, true)))[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            encode_varint_pos_loop(n, None)
        }
    }

    /// Encode a negative 61-bit signed integer as a canonical 10-byte 64-bit two's-complement varint.
    // local
    fn encode_varint_neg(n: i64) -> String {
        let w0 = varint_word(n, 0, 4, None);
        let w1 = varint_word(n, 4, 4, None);
        concat(bytes_u32(w0), bytes_u32(w1), bytes_byte(varint_word(n, 8, 1, None)), bytes_byte(1))
    }

    /// Encode a 64-bit unsigned (hi, lo) with hi > 0 into base-128 varint bytes without ProtoU64 allocs.
    // local
    fn encode_varint_u64_loop(hi: i64, lo: i64, acc: Vec<String>) -> String {
        let chunk = (lo & 127);
        let nlo = u32(((lo >> 7) | al_wrap(((hi & 127) << 25))));
        let nhi = (hi >> 7);
        if ((nhi == 0) && (nlo == 0)) {
            bytes_concat(reverse(cons(byte_str(chunk), acc)))
        } else {
            encode_varint_u64_loop(nhi, nlo, cons(byte_str((chunk | 128)), acc))
        }
    }

    /// Encode a full 64-bit ProtoU64 as a canonical Protobuf base-128 varint (1 to 10 bytes).
    pub fn proto_encode_varint_u64(v: ProtoU64) -> String {
        let hi = u32(protou64_hi(v));
        let lo = u32(protou64_lo(v));
        if (hi == 0) {
            encode_varint_pos(lo)
        } else {
            encode_varint_u64_loop(hi, lo, None)
        }
    }

    /// Decode a base-128 varint into ProtoU64, enforcing the 10-byte and 64-bit overflow bounds.
    // local
    fn decode_varint_u64_loop(buf: String, n: i64, pos: i64, idx: i64, hi: i64, lo: i64) -> Result<(ProtoU64, i64), String> {
        if (pos >= n) {
            err("varint: truncated input")
        } else if (idx >= 10) {
            err("varint: exceeds 10-byte 64-bit limit")
        } else {
            let b = al_at(buf, pos);
            let payload = (b & 127);
            let cont = (b >= 128);
            if ((idx == 9) && (payload > 1)) {
                err("varint: 10th byte overflows 64-bit unsigned range")
            } else {
                let shift = al_wrap((idx * 7));
                let new_lo = (if (shift < 32) { u32((lo | al_wrap((payload << (shift & 63))))) } else { lo });
                let new_hi = (if (shift >= 32) { u32((hi | al_wrap((payload << (al_wrap((shift - 32)) & 63))))) } else { (if (al_wrap((shift + 7)) > 32) { u32((hi | (payload >> (al_wrap((32 - shift)) & 63)))) } else { hi }) });
                if al_truthy(&(cont)) {
                    decode_varint_u64_loop(buf, n, al_wrap((pos + 1)), al_wrap((idx + 1)), new_hi, new_lo)
                } else {
                    ok(cons(make_protou64(new_hi, new_lo), al_wrap((pos + 1))))
                }
            }
        }
    }

    /// Decode a Protobuf base-128 varint starting at pos into (Ok (cons ProtoU64 next-pos)).
    pub fn proto_decode_varint_u64(buf: String, pos: i64) -> Result<(ProtoU64, i64), String> {
        let n = buf.len();
        if (pos < 0) {
            err("varint: negative offset")
        } else if (pos >= n) {
            err("varint: truncated input")
        } else {
            let b0 = al_at(buf, pos);
            if (b0 < 128) {
                ok(cons(make_protou64(0, b0), al_wrap((pos + 1))))
            } else {
                let p1 = al_wrap((pos + 1));
                if (p1 >= n) {
                    err("varint: truncated input")
                } else {
                    let b1 = al_at(buf, p1);
                    if (b1 < 128) {
                        ok(cons(make_protou64(0, ((b0 & 127) | al_wrap((b1 << 7)))), al_wrap((pos + 2))))
                    } else {
                        decode_varint_u64_loop(buf, n, pos, 0, 0, 0)
                    }
                }
            }
        }
    }

    /// Encode a signed 61-bit i64 as a Protobuf varint (negative values use 10-byte two's complement).
    pub fn proto_encode_varint(n: i64) -> String {
        if (n >= 0) {
            encode_varint_pos(n)
        } else {
            encode_varint_neg(n)
        }
    }

    /// Fast-path varint decoder for 3..8-byte non-negative values (up to 56 bits), falling back to
    /// proto-decode-varint-u64 on 9..10-byte varints.
    // local
    fn decode_varint_i64_loop(buf: String, n: i64, pos: i64, shift: i64, acc: i64, start: i64) -> Result<(i64, i64), String> {
        if (pos >= n) {
            err("varint: truncated input")
        } else if (shift >= 56) {
            let __xar_m = proto_decode_varint_u64(buf, start);
            if false {
                err(e)
            } else if false {
                let __xar_m_2 = proto_u64_to_i64(head(p));
                if false {
                    err(e)
                } else if false {
                    ok(cons(v, tail(p)))
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            let b = al_at(buf, pos);
            let val = (acc | al_wrap(((b & 127) << (shift & 63))));
            if (b < 128) {
                ok(cons(val, al_wrap((pos + 1))))
            } else {
                decode_varint_i64_loop(buf, n, al_wrap((pos + 1)), al_wrap((shift + 7)), val, start)
            }
        }
    }

    /// Decode a Protobuf varint starting at pos into a signed 61-bit i64.
    pub fn proto_decode_varint(buf: String, pos: i64) -> Result<(i64, i64), String> {
        let n = buf.len();
        if (pos < 0) {
            err("varint: negative offset")
        } else if (pos >= n) {
            err("varint: truncated input")
        } else {
            let b0 = al_at(buf, pos);
            if (b0 < 128) {
                ok(cons(b0, al_wrap((pos + 1))))
            } else {
                let p1 = al_wrap((pos + 1));
                if (p1 >= n) {
                    err("varint: truncated input")
                } else {
                    let b1 = al_at(buf, p1);
                    if (b1 < 128) {
                        ok(cons(((b0 & 127) | al_wrap((b1 << 7))), al_wrap((pos + 2))))
                    } else {
                        decode_varint_i64_loop(buf, n, al_wrap((pos + 2)), 14, ((b0 & 127) | al_wrap(((b1 & 127) << 7))), pos)
                    }
                }
            }
        }
    }

    /// Apply Protobuf 64-bit ZigZag encoding to a two's-complement signed ProtoU64.
    pub fn proto_zigzag_encode_u64(v: ProtoU64) -> ProtoU64 {
        let hi = u32(protou64_hi(v));
        let lo = u32(protou64_lo(v));
        let sign = (if (hi >= 2147483648) { 4294967295 } else { 0 });
        let sh_hi = u32((al_wrap((hi << 1)) | (lo >> 31)));
        let sh_lo = u32(al_wrap((lo << 1)));
        make_protou64((sh_hi ^ sign), (sh_lo ^ sign))
    }

    /// Reverse Protobuf 64-bit ZigZag encoding back to a two's-complement signed ProtoU64.
    pub fn proto_zigzag_decode_u64(v: ProtoU64) -> ProtoU64 {
        let hi = u32(protou64_hi(v));
        let lo = u32(protou64_lo(v));
        let mask = (if ((lo & 1) == 1) { 4294967295 } else { 0 });
        let ur_hi = (hi >> 1);
        let ur_lo = u32(((lo >> 1) | al_wrap(((hi & 1) << 31))));
        make_protou64((ur_hi ^ mask), (ur_lo ^ mask))
    }

    /// Encode a signed 61-bit integer using Protobuf sint64 ZigZag varint encoding.
    pub fn proto_encode_sint64(n: i64) -> String {
        if ((n >= -288230376151711744) && (n < 288230376151711744)) {
            encode_varint_pos((if (n < 0) { al_wrap((al_wrap((-2 * n)) - 1)) } else { al_wrap((n << 1)) }))
        } else {
            proto_encode_varint_u64(proto_zigzag_encode_u64(proto_i64_to_u64(n)))
        }
    }

    /// Decode a Protobuf sint64 ZigZag varint starting at pos into a signed 61-bit i64.
    pub fn proto_decode_sint64(buf: String, pos: i64) -> Result<(i64, i64), String> {
        let n = buf.len();
        if (pos < 0) {
            err("varint: negative offset")
        } else if (pos >= n) {
            err("varint: truncated input")
        } else {
            let b0 = al_at(buf, pos);
            if (b0 < 128) {
                ok(
                    cons(
                        (if ((b0 & 1) == 1) { al_wrap((0 - al_wrap(((b0 >> 1) + 1)))) } else { (b0 >> 1) }),
                        al_wrap((pos + 1))
                    )
                )
            } else {
                let __xar_m = proto_decode_varint_u64(buf, pos);
                if false {
                    err(e)
                } else if false {
                    let __xar_m_2 = proto_u64_to_i64(proto_zigzag_decode_u64(head(p)));
                    if false {
                        err(e)
                    } else if false {
                        ok(cons(v, tail(p)))
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        }
    }

    /// Encode the low 32 bits of v as 4 little-endian bytes (Protobuf fixed32).
    pub fn proto_encode_fixed32(v: i64) -> String {
        bytes_u32(u32(v))
    }

    /// Return t iff [pos, pos+width) lies inside a buffer of n bytes, written as `pos > n - width`
    /// so an extreme pos can never wrap the 61-bit fixnum sum past the bound.
    // local
    fn span_ok(pos: i64, width: i64, n: i64) -> bool {
        ((pos >= 0) && ((n >= width) && (pos <= al_wrap((n - width)))))
    }

    /// Decode an unsigned 32-bit little-endian integer starting at pos.
    pub fn proto_decode_fixed32(buf: String, pos: i64) -> Result<(i64, i64), String> {
        if (!(al_truthy(&(span_ok(pos, 4, buf.len()))))) {
            err("fixed32: truncated input")
        } else {
            ok(cons(decode_u32_le(buf, pos), al_wrap((pos + 4))))
        }
    }

    /// Encode a signed 32-bit integer as 4 little-endian bytes (Protobuf sfixed32).
    pub fn proto_encode_sfixed32(v: i64) -> String {
        bytes_u32(u32(v))
    }

    /// Decode a signed 32-bit little-endian integer starting at pos.
    pub fn proto_decode_sfixed32(buf: String, pos: i64) -> Result<(i64, i64), String> {
        let __xar_m = proto_decode_fixed32(buf, pos);
        if false {
            err(e)
        } else if false {
            let u = head(p);
            ok(cons((if (u >= 2147483648) { al_wrap((u - 4294967296)) } else { u }), tail(p)))
        } else {
            None
        }
    }

    /// Encode a full 64-bit ProtoU64 as 8 little-endian bytes (Protobuf fixed64).
    pub fn proto_encode_fixed64_u64(v: ProtoU64) -> String {
        concat(bytes_u32(u32(protou64_lo(v))), bytes_u32(u32(protou64_hi(v))))
    }

    /// Decode 8 little-endian bytes starting at pos into a full 64-bit ProtoU64.
    pub fn proto_decode_fixed64_u64(buf: String, pos: i64) -> Result<(ProtoU64, i64), String> {
        if (!(al_truthy(&(span_ok(pos, 8, buf.len()))))) {
            err("fixed64: truncated input")
        } else {
            let lo = decode_u32_le(buf, pos);
            let hi = decode_u32_le(buf, al_wrap((pos + 4)));
            ok(cons(make_protou64(hi, lo), al_wrap((pos + 8))))
        }
    }

    /// Encode a signed 61-bit i64 as 8 little-endian bytes (Protobuf fixed64/sfixed64).
    pub fn proto_encode_fixed64(v: i64) -> String {
        bytes_u64(v)
    }

    /// Decode 8 little-endian bytes starting at pos into a signed 61-bit i64.
    pub fn proto_decode_fixed64(buf: String, pos: i64) -> Result<(i64, i64), String> {
        let __xar_m = proto_decode_fixed64_u64(buf, pos);
        if false {
            err(e)
        } else if false {
            let __xar_m_2 = proto_u64_to_i64(head(p));
            if false {
                err(e)
            } else if false {
                ok(cons(v, tail(p)))
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Encode a validated field tag `(field-num << 3) | wire-type` directly without Result wrapping.
    // local
    fn encode_tag_raw(field_num: i64, wire_type: i64) -> String {
        encode_varint_pos((al_wrap((field_num << 3)) | wire_type))
    }

    /// Encode a Protobuf field tag `(field-num << 3) | wire-type` as a varint, failing closed on a field
    /// number outside 1..PB-MAX-FIELD-NUM or a wire type other than 0, 1, 2, or 5 (groups are unsupported).
    pub fn proto_encode_tag(field_num: i64, wire_type: i64) -> Result<String, String> {
        if ((field_num < 1) || (field_num > 536870911)) {
            err("tag: field number out of valid range 1..536870911")
        } else if (!((wire_type == 0) || (wire_type == 1) || (wire_type == 2) || (wire_type == 5))) {
            err("tag: wire type must be 0, 1, 2, or 5")
        } else {
            ok(encode_tag_raw(field_num, wire_type))
        }
    }

    /// Prefix an encoded field value with a validated tag without intermediate Result allocation.
    // local
    fn tagged(num: i64, wire_type: i64, payload: String) -> Result<String, String> {
        if ((num < 1) || (num > 536870911)) {
            err("tag: field number out of valid range 1..536870911")
        } else {
            ok(concat(encode_tag_raw(num, wire_type), payload))
        }
    }

    /// Concatenate encoded field parts in order, returning the first error if any part failed.
    // local
    fn concat_loop(parts: Vec<Result<String, String>>, acc: Vec<String>) -> Result<String, String> {
        if parts.is_none() {
            ok(bytes_concat(reverse(acc)))
        } else {
            let __xar_m = head(parts);
            if false {
                err(e)
            } else if false {
                concat_loop(tail(parts), cons(s, acc))
            } else {
                None
            }
        }
    }

    /// Join a list of fallible field encodings into one message, failing closed on the first error.
    pub fn proto_concat(parts: Vec<Result<String, String>>) -> Result<String, String> {
        concat_loop(parts, None)
    }

    /// Decode a Protobuf field tag starting at pos, validating field number and wire type.
    pub fn proto_decode_tag(buf: String, pos: i64) -> Result<((i64, i64), i64), String> {
        let __xar_m = proto_decode_varint_u64(buf, pos);
        if false {
            err(e)
        } else if false {
            let u = head(p);
            let hi = protou64_hi(u);
            let lo = protou64_lo(u);
            if (!(hi == 0)) {
                err("tag: field number exceeds 32-bit tag range")
            } else {
                let fnum = (lo >> 3);
                let wtype = (lo & 7);
                if ((fnum < 1) || (fnum > 536870911)) {
                    err("tag: field number out of valid range 1..536870911")
                } else if ((wtype == 3) || (wtype == 4)) {
                    err("tag: deprecated group wire types 3 and 4 are unsupported")
                } else if ((!(wtype == 0)) && (!(wtype == 1)) && (!(wtype == 2)) && (!(wtype == 5))) {
                    err("tag: invalid wire type")
                } else {
                    ok(cons(cons(fnum, wtype), tail(p)))
                }
            }
        } else {
            None
        }
    }

    /// Encode a varint field (int32/int64/uint32/uint64/enum) with field number num, packing
    /// 1-byte tag + 1..3-byte positive varints into a single bytes-u32 write.
    pub fn proto_field_varint(num: i64, n: i64) -> Result<String, String> {
        if ((num < 1) || (num > 536870911)) {
            err("tag: field number out of valid range 1..536870911")
        } else if ((num <= 15) && (n >= 0) && (n < 2097152)) {
            let tag = al_wrap((num << 3));
            if (n < 128) {
                ok((&(bytes_u32((tag | al_wrap((n << 8)))))[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            } else if (n < 16384) {
                ok((&(bytes_u32((tag | (al_wrap((((n & 127) | 128) << 8)) | al_wrap(((n >> 7) << 16))))))[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            } else {
                ok(bytes_u32((tag | (al_wrap((((n & 127) | 128) << 8)) | (al_wrap(((((n >> 7) & 127) | 128) << 16)) | al_wrap(((n >> 14) << 24)))))))
            }
        } else {
            ok(concat(encode_tag_raw(num, 0), proto_encode_varint(n)))
        }
    }

    /// Encode a full 64-bit unsigned varint field with field number num.
    pub fn proto_field_varint_u64(num: i64, v: ProtoU64) -> Result<String, String> {
        tagged(num, 0, proto_encode_varint_u64(v))
    }

    /// Encode a ZigZag sint64 field with field number num.
    pub fn proto_field_sint64(num: i64, n: i64) -> Result<String, String> {
        tagged(num, 0, proto_encode_sint64(n))
    }

    /// Encode a boolean field with field number num.
    pub fn proto_field_bool(num: i64, b: bool) -> Result<String, String> {
        tagged(num, 0, bytes_byte((if al_truthy(&(b)) { 1 } else { 0 })))
    }

    /// Encode a fixed32/sfixed32 field with field number num.
    pub fn proto_field_fixed32(num: i64, n: i64) -> Result<String, String> {
        tagged(num, 5, bytes_u32(u32(n)))
    }

    /// Encode a fixed64/sfixed64 field from a 61-bit i64 with field number num.
    pub fn proto_field_fixed64(num: i64, n: i64) -> Result<String, String> {
        tagged(num, 1, bytes_u64(n))
    }

    /// Encode a full 64-bit fixed64 field from ProtoU64 with field number num.
    pub fn proto_field_fixed64_u64(num: i64, v: ProtoU64) -> Result<String, String> {
        tagged(num, 1, proto_encode_fixed64_u64(v))
    }

    /// Encode a length-delimited bytes field, failing closed above the 16 MiB PB-MAX-LEN decode bound.
    pub fn proto_field_bytes(num: i64, data: String) -> Result<String, String> {
        let n = data.len();
        if (n > 16777216) {
            err("proto: length-delimited field exceeds 16 MiB bound")
        } else if ((num < 1) || (num > 536870911)) {
            err("tag: field number out of valid range 1..536870911")
        } else {
            ok(concat(encode_tag_raw(num, 2), encode_varint_pos(n), data))
        }
    }

    /// Return t iff b is a UTF-8 continuation byte (0x80..0xBF).
    // local
    fn utf8_cont_p(b: i64) -> bool {
        ((b >= 128) && (b <= 191))
    }

    /// Validate RFC 3629 UTF-8 bytes in s starting at pos (rejecting overlongs, surrogates, and > U+10FFFF).
    // local
    fn valid_utf8_loop(s: String, pos: i64, n: i64) -> bool {
        if (pos >= n) {
            true
        } else {
            let b0 = al_at(s, pos);
            if (b0 < 128) {
                valid_utf8_loop(s, al_wrap((pos + 1)), n)
            } else if ((b0 >= 194) && (b0 <= 223)) {
                if ((al_wrap((pos + 1)) < n) && al_truthy(&(utf8_cont_p(al_at(s, al_wrap((pos + 1))))))) {
                    valid_utf8_loop(s, al_wrap((pos + 2)), n)
                } else {
                    None
                }
            } else if ((b0 >= 224) && (b0 <= 239)) {
                if (al_wrap((pos + 2)) >= n) {
                    None
                } else {
                    let b1 = al_at(s, al_wrap((pos + 1)));
                    let b2 = al_at(s, al_wrap((pos + 2)));
                    if (!al_truthy(&(utf8_cont_p(b2)))) {
                        None
                    } else if (b0 == 224) {
                        if ((b1 >= 160) && (b1 <= 191)) {
                            valid_utf8_loop(s, al_wrap((pos + 3)), n)
                        } else {
                            None
                        }
                    } else if (b0 == 237) {
                        if ((b1 >= 128) && (b1 <= 159)) {
                            valid_utf8_loop(s, al_wrap((pos + 3)), n)
                        } else {
                            None
                        }
                    } else if al_truthy(&(utf8_cont_p(b1))) {
                        valid_utf8_loop(s, al_wrap((pos + 3)), n)
                    } else {
                        None
                    }
                }
            } else if ((b0 >= 240) && (b0 <= 244)) {
                if (al_wrap((pos + 3)) >= n) {
                    None
                } else {
                    let b1 = al_at(s, al_wrap((pos + 1)));
                    let b2 = al_at(s, al_wrap((pos + 2)));
                    let b3 = al_at(s, al_wrap((pos + 3)));
                    if (!(al_truthy(&(utf8_cont_p(b2))) && al_truthy(&(utf8_cont_p(b3))))) {
                        None
                    } else if (b0 == 240) {
                        if ((b1 >= 144) && (b1 <= 191)) {
                            valid_utf8_loop(s, al_wrap((pos + 4)), n)
                        } else {
                            None
                        }
                    } else if (b0 == 244) {
                        if ((b1 >= 128) && (b1 <= 143)) {
                            valid_utf8_loop(s, al_wrap((pos + 4)), n)
                        } else {
                            None
                        }
                    } else if al_truthy(&(utf8_cont_p(b1))) {
                        valid_utf8_loop(s, al_wrap((pos + 4)), n)
                    } else {
                        None
                    }
                }
            } else {
                None
            }
        }
    }

    /// Return t iff s is valid RFC 3629 UTF-8.
    // local
    fn valid_utf8_p(s: String) -> bool {
        valid_utf8_loop(s, 0, s.len())
    }

    /// Encode a length-delimited UTF-8 string field with field number num, rejecting invalid UTF-8.
    pub fn proto_field_string(num: i64, s: String) -> Result<String, String> {
        if (!al_truthy(&(valid_utf8_p(s)))) {
            err("proto: string field contains invalid UTF-8")
        } else {
            proto_field_bytes(num, s)
        }
    }

    /// Encode an embedded length-delimited submessage with field number num.
    pub fn proto_field_submsg(num: i64, msg_bytes: String) -> Result<String, String> {
        proto_field_bytes(num, msg_bytes)
    }

    /// Encode a list of ProtoField records into a flat chunk list for single-pass bytes-concat,
    /// verifying each field number and that wire-type matches the ProtoVal variant.
    // local
    fn encode_fields_loop(fs: Vec<ProtoField>, acc: Vec<String>) -> Result<String, String> {
        if fs.is_none() {
            ok(bytes_concat(reverse(acc)))
        } else {
            let f = head(fs);
            let num = protofield_num(f);
            let wt = protofield_wire_type(f);
            if ((num < 1) || (num > 536870911)) {
                err("tag: field number out of valid range 1..536870911")
            } else {
                match protofield_val(f) {
                    acr_proto::ProtoVal::PbVarint(u) => {
                        if (wt == 0) {
                            encode_fields_loop(tail(fs), cons(proto_encode_varint_u64(u), cons(encode_tag_raw(num, 0), acc)))
                        } else {
                            err("proto: ProtoField wire-type does not match PbVarint")
                        }
                    }
                    acr_proto::ProtoVal::PbFixed64(u) => {
                        if (wt == 1) {
                            encode_fields_loop(tail(fs), cons(proto_encode_fixed64_u64(u), cons(encode_tag_raw(num, 1), acc)))
                        } else {
                            err("proto: ProtoField wire-type does not match PbFixed64")
                        }
                    }
                    acr_proto::ProtoVal::PbBytes(bs) => {
                        let blen = bs.len();
                        if (!(wt == 2)) {
                            err("proto: ProtoField wire-type does not match PbBytes")
                        } else if (blen > 16777216) {
                            err("proto: length-delimited field exceeds 16 MiB bound")
                        } else {
                            encode_fields_loop(tail(fs), cons(bs, cons(encode_varint_pos(blen), cons(encode_tag_raw(num, 2), acc))))
                        }
                    }
                    acr_proto::ProtoVal::PbFixed32(v) => {
                        if (wt == 5) {
                            encode_fields_loop(tail(fs), cons(bytes_u32(u32(v)), cons(encode_tag_raw(num, 5), acc)))
                        } else {
                            err("proto: ProtoField wire-type does not match PbFixed32")
                        }
                    }
                }
            }
        }
    }

    /// Encode a list of ProtoField records into Protobuf binary wire format, failing on an invalid tag.
    pub fn proto_encode_fields(fields: Vec<ProtoField>) -> Result<String, String> {
        encode_fields_loop(fields, None)
    }

    /// Encode a list of varints into packed payload bytes, failing fast on count or 16 MiB bounds.
    // local
    fn pack_varints(xs: Vec<i64>, cnt: i64, nbytes: i64, acc: Vec<String>) -> Result<String, String> {
        if xs.is_none() {
            ok(bytes_concat(reverse(acc)))
        } else if (cnt >= 1048576) {
            err("packed: exceeds maximum element count")
        } else {
            let chunk = proto_encode_varint(head(xs));
            let next_bytes = al_wrap((nbytes + chunk.len()));
            if (next_bytes > 16777216) {
                err("proto: length-delimited field exceeds 16 MiB bound")
            } else {
                pack_varints(tail(xs), al_wrap((cnt + 1)), next_bytes, cons(chunk, acc))
            }
        }
    }

    /// Emit a packed field encoder body, validating the field number before eliding an empty payload.
    // macro
    pub fn packed_field(num: Val, xs: Val, payload_expr: Val) -> Val {
        vec![sym("match"), vec![sym("proto-encode-tag"), num, 2], vec![vec![sym("err"), sym("e")], vec![sym("err"), sym("e")]], vec![vec![sym("ok"), sym("tag")], vec![sym("if"), vec![sym("null"), xs], vec![sym("ok"), ""], vec![sym("match"), payload_expr, vec![vec![sym("err"), sym("e")], vec![sym("err"), sym("e")]], vec![vec![sym("ok"), sym("payload")], vec![sym("ok"), vec![sym("cat"), sym("tag"), vec![sym("encode-varint-pos"), vec![sym("len"), sym("payload")]], sym("payload")]]]]]]]
    }

    /// Encode a packed repeated varint field with field number num (always validating num).
    pub fn proto_encode_packed_varint(num: i64, xs: Vec<i64>) -> Result<String, String> {
        packed_field(num, xs, pack_varints(xs, 0, 0, None))
    }

    /// Decode packed repeated varints from a length-delimited byte slice with 1-2 byte fast path.
    // local
    fn unpack_varints(data: String, n: i64, pos: i64, count: i64, acc: Vec<i64>) -> Result<Vec<i64>, String> {
        if (pos == n) {
            ok(reverse(acc))
        } else if (count >= 1048576) {
            err("packed: exceeds maximum element count")
        } else {
            let b0 = al_at(data, pos);
            if (b0 < 128) {
                unpack_varints(data, n, al_wrap((pos + 1)), al_wrap((count + 1)), cons(b0, acc))
            } else {
                let p1 = al_wrap((pos + 1));
                if (p1 >= n) {
                    err("varint: truncated input")
                } else {
                    let b1 = al_at(data, p1);
                    if (b1 < 128) {
                        unpack_varints(data, n, al_wrap((pos + 2)), al_wrap((count + 1)), cons(((b0 & 127) | al_wrap((b1 << 7))), acc))
                    } else {
                        let __xar_m = proto_decode_varint(data, pos);
                        if false {
                            err(e)
                        } else if false {
                            unpack_varints(data, n, tail(p), al_wrap((count + 1)), cons(head(p), acc))
                        } else {
                            None
                        }
                    }
                }
            }
        }
    }

    /// Decode a packed repeated varint payload into a list of i64 values.
    pub fn proto_decode_packed_varint(data: String) -> Result<Vec<i64>, String> {
        if (data.len() > 16777216) {
            err("proto: length-delimited field exceeds 16 MiB bound")
        } else {
            unpack_varints(data, data.len(), 0, 0, None)
        }
    }

    /// Encode a list of sint64 values into packed ZigZag varint bytes, failing fast on bounds.
    // local
    fn pack_sint64s(xs: Vec<i64>, cnt: i64, nbytes: i64, acc: Vec<String>) -> Result<String, String> {
        if xs.is_none() {
            ok(bytes_concat(reverse(acc)))
        } else if (cnt >= 1048576) {
            err("packed: exceeds maximum element count")
        } else {
            let chunk = proto_encode_sint64(head(xs));
            let next_bytes = al_wrap((nbytes + chunk.len()));
            if (next_bytes > 16777216) {
                err("proto: length-delimited field exceeds 16 MiB bound")
            } else {
                pack_sint64s(tail(xs), al_wrap((cnt + 1)), next_bytes, cons(chunk, acc))
            }
        }
    }

    /// Encode a packed repeated sint64 field with field number num (always validating num).
    pub fn proto_encode_packed_sint64(num: i64, xs: Vec<i64>) -> Result<String, String> {
        packed_field(num, xs, pack_sint64s(xs, 0, 0, None))
    }

    /// Decode packed repeated sint64 values from a length-delimited byte slice.
    // local
    fn unpack_sint64s(data: String, n: i64, pos: i64, count: i64, acc: Vec<i64>) -> Result<Vec<i64>, String> {
        if (pos == n) {
            ok(reverse(acc))
        } else if (count >= 1048576) {
            err("packed: exceeds maximum element count")
        } else {
            let __xar_m = proto_decode_sint64(data, pos);
            if false {
                err(e)
            } else if false {
                unpack_sint64s(data, n, tail(p), al_wrap((count + 1)), cons(head(p), acc))
            } else {
                None
            }
        }
    }

    /// Decode a packed repeated sint64 payload into a list of i64 values.
    pub fn proto_decode_packed_sint64(data: String) -> Result<Vec<i64>, String> {
        if (data.len() > 16777216) {
            err("proto: length-delimited field exceeds 16 MiB bound")
        } else {
            unpack_sint64s(data, data.len(), 0, 0, None)
        }
    }

    /// Encode a list of fixed32 values into packed 4-byte LE chunks, failing fast on bounds.
    // local
    fn pack_fixed32s(xs: Vec<i64>, cnt: i64, acc: Vec<String>) -> Result<String, String> {
        if xs.is_none() {
            ok(bytes_concat(reverse(acc)))
        } else if (cnt >= 1048576) {
            err("packed: exceeds maximum element count")
        } else {
            pack_fixed32s(tail(xs), al_wrap((cnt + 1)), cons(proto_encode_fixed32(head(xs)), acc))
        }
    }

    /// Encode a packed repeated fixed32 field with field number num (always validating num).
    pub fn proto_encode_packed_fixed32(num: i64, xs: Vec<i64>) -> Result<String, String> {
        packed_field(num, xs, pack_fixed32s(xs, 0, None))
    }

    /// Decode packed repeated fixed32 values from a length-delimited byte slice.
    // local
    fn unpack_fixed32s(data: String, n: i64, pos: i64, count: i64, acc: Vec<i64>) -> Result<Vec<i64>, String> {
        if (pos == n) {
            ok(reverse(acc))
        } else if (count >= 1048576) {
            err("packed: exceeds maximum element count")
        } else {
            let __xar_m = proto_decode_fixed32(data, pos);
            if false {
                err(e)
            } else if false {
                unpack_fixed32s(data, n, tail(p), al_wrap((count + 1)), cons(head(p), acc))
            } else {
                None
            }
        }
    }

    /// Decode a packed repeated fixed32 payload into a list of unsigned 32-bit i64 values.
    pub fn proto_decode_packed_fixed32(data: String) -> Result<Vec<i64>, String> {
        if (data.len() > 16777216) {
            err("proto: length-delimited field exceeds 16 MiB bound")
        } else if (!(al_mod(data.len(), 4) == 0)) {
            err("packed fixed32: byte length is not a multiple of 4")
        } else {
            unpack_fixed32s(data, data.len(), 0, 0, None)
        }
    }

    /// Encode a list of fixed64 values into packed 8-byte LE chunks, failing fast on bounds.
    // local
    fn pack_fixed64s(xs: Vec<i64>, cnt: i64, acc: Vec<String>) -> Result<String, String> {
        if xs.is_none() {
            ok(bytes_concat(reverse(acc)))
        } else if (cnt >= 1048576) {
            err("packed: exceeds maximum element count")
        } else {
            pack_fixed64s(tail(xs), al_wrap((cnt + 1)), cons(proto_encode_fixed64(head(xs)), acc))
        }
    }

    /// Encode a packed repeated fixed64 field with field number num (always validating num).
    pub fn proto_encode_packed_fixed64(num: i64, xs: Vec<i64>) -> Result<String, String> {
        packed_field(num, xs, pack_fixed64s(xs, 0, None))
    }

    /// Decode packed repeated fixed64 values from a length-delimited byte slice.
    // local
    fn unpack_fixed64s(data: String, n: i64, pos: i64, count: i64, acc: Vec<i64>) -> Result<Vec<i64>, String> {
        if (pos == n) {
            ok(reverse(acc))
        } else if (count >= 1048576) {
            err("packed: exceeds maximum element count")
        } else {
            let __xar_m = proto_decode_fixed64(data, pos);
            if false {
                err(e)
            } else if false {
                unpack_fixed64s(data, n, tail(p), al_wrap((count + 1)), cons(head(p), acc))
            } else {
                None
            }
        }
    }

    /// Decode a packed repeated fixed64 payload into a list of i64 values.
    pub fn proto_decode_packed_fixed64(data: String) -> Result<Vec<i64>, String> {
        if (data.len() > 16777216) {
            err("proto: length-delimited field exceeds 16 MiB bound")
        } else if (!(al_mod(data.len(), 8) == 0)) {
            err("packed fixed64: byte length is not a multiple of 8")
        } else {
            unpack_fixed64s(data, data.len(), 0, 0, None)
        }
    }

    /// Skip a single field value starting at pos given its decoded wire-type, returning next offset.
    /// Rejects negative or out-of-range offsets for every wire type before any arithmetic.
    pub fn proto_skip_field(buf: String, pos: i64, wire_type: i64) -> Result<i64, String> {
        let n = buf.len();
        if ((pos < 0) || (pos > n)) {
            err("skip: offset out of range")
        } else if (wire_type == 0) {
            let __xar_m = proto_decode_varint_u64(buf, pos);
            if false {
                err(e)
            } else if false {
                ok(tail(p))
            } else {
                None
            }
        } else if (wire_type == 1) {
            if al_truthy(&(span_ok(pos, 8, n))) {
                ok(al_wrap((pos + 8)))
            } else {
                err("skip: truncated fixed64")
            }
        } else if (wire_type == 2) {
            let __xar_m = proto_decode_varint_u64(buf, pos);
            if false {
                err(e)
            } else if false {
                let u = head(p);
                let start = tail(p);
                if ((!(protou64_hi(u) == 0)) || (protou64_lo(u) > 16777216)) {
                    err("skip: length-delimited size exceeds 16 MiB bound")
                } else {
                    let end = al_wrap((start + protou64_lo(u)));
                    if (end > n) {
                        err("skip: truncated length-delimited field")
                    } else {
                        ok(end)
                    }
                }
            } else {
                None
            }
        } else if (wire_type == 5) {
            if al_truthy(&(span_ok(pos, 4, n))) {
                ok(al_wrap((pos + 4)))
            } else {
                err("skip: truncated fixed32")
            }
        } else {
            err("skip: unsupported wire type")
        }
    }

    /// Single decoded Protobuf field result returned to decode-msg-loop so the message decoder loop
    /// stays strictly self-tail-recursive (O(1) stack on Wasm32 --wasm-no-tail-call).
    #[derive(Debug, Clone, PartialEq)]
    pub enum PbFieldRes {
        PbFieldOk(ProtoField, i64),
        PbFieldErr(String),
    }

    /// Decode one field value given validated field number and wire type, returning PbFieldRes.
    // local
    fn decode_field_value(buf: String, n: i64, pos: i64, fnum: i64, wtype: i64) -> PbFieldRes {
        if (wtype == 0) {
            if (pos >= n) {
                acr_proto::PbFieldRes::PbFieldErr("varint: truncated input")
            } else {
                let b0 = al_at(buf, pos);
                if (b0 < 128) {
                    acr_proto::PbFieldRes::PbFieldOk(
                        make_protofield(fnum, 0, acr_proto::ProtoVal::PbVarint(make_protou64(0, b0))),
                        al_wrap((pos + 1))
                    )
                } else {
                    let p1 = al_wrap((pos + 1));
                    if (p1 >= n) {
                        acr_proto::PbFieldRes::PbFieldErr("varint: truncated input")
                    } else {
                        let b1 = al_at(buf, p1);
                        if (b1 < 128) {
                            acr_proto::PbFieldRes::PbFieldOk(
                                make_protofield(
                                    fnum,
                                    0,
                                    acr_proto::ProtoVal::PbVarint(make_protou64(0, ((b0 & 127) | al_wrap((b1 << 7)))))
                                ),
                                al_wrap((pos + 2))
                            )
                        } else {
                            let __xar_m = proto_decode_varint_u64(buf, pos);
                            if false {
                                acr_proto::PbFieldRes::PbFieldErr(e)
                            } else if false {
                                acr_proto::PbFieldRes::PbFieldOk(
                                    make_protofield(fnum, 0, acr_proto::ProtoVal::PbVarint(head(p))),
                                    tail(p)
                                )
                            } else {
                                None
                            }
                        }
                    }
                }
            }
        } else if (wtype == 1) {
            if (!(al_truthy(&(span_ok(pos, 8, n))))) {
                acr_proto::PbFieldRes::PbFieldErr("fixed64: truncated input")
            } else {
                let lo = bytes_u32_at(buf, pos);
                let hi = bytes_u32_at(buf, al_wrap((pos + 4)));
                acr_proto::PbFieldRes::PbFieldOk(
                    make_protofield(fnum, 1, acr_proto::ProtoVal::PbFixed64(make_protou64(hi, lo))),
                    al_wrap((pos + 8))
                )
            }
        } else if (wtype == 2) {
            if (pos >= n) {
                acr_proto::PbFieldRes::PbFieldErr("varint: truncated input")
            } else {
                let b0 = al_at(buf, pos);
                if (b0 < 128) {
                    let start = al_wrap((pos + 1));
                    let end = al_wrap((start + b0));
                    if (end > n) {
                        acr_proto::PbFieldRes::PbFieldErr("proto: truncated length-delimited field")
                    } else {
                        acr_proto::PbFieldRes::PbFieldOk(
                            make_protofield(
                                fnum,
                                2,
                                acr_proto::ProtoVal::PbBytes((&buf[start..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                            ),
                            end
                        )
                    }
                } else {
                    let __xar_m = proto_decode_varint_u64(buf, pos);
                    if false {
                        acr_proto::PbFieldRes::PbFieldErr(e)
                    } else if false {
                        let u = head(p);
                        let start = tail(p);
                        if ((!(protou64_hi(u) == 0)) || (protou64_lo(u) > 16777216)) {
                            acr_proto::PbFieldRes::PbFieldErr("proto: length-delimited field exceeds 16 MiB bound")
                        } else {
                            let end = al_wrap((start + protou64_lo(u)));
                            if (end > n) {
                                acr_proto::PbFieldRes::PbFieldErr("proto: truncated length-delimited field")
                            } else {
                                acr_proto::PbFieldRes::PbFieldOk(
                                    make_protofield(
                                        fnum,
                                        2,
                                        acr_proto::ProtoVal::PbBytes((&buf[start..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                                    ),
                                    end
                                )
                            }
                        }
                    } else {
                        None
                    }
                }
            }
        } else if (wtype == 5) {
            if (!(al_truthy(&(span_ok(pos, 4, n))))) {
                acr_proto::PbFieldRes::PbFieldErr("fixed32: truncated input")
            } else {
                acr_proto::PbFieldRes::PbFieldOk(
                    make_protofield(fnum, 5, acr_proto::ProtoVal::PbFixed32(bytes_u32_at(buf, pos))),
                    al_wrap((pos + 4))
                )
            }
        } else {
            acr_proto::PbFieldRes::PbFieldErr("proto: unsupported wire type")
        }
    }

    /// Iteratively decode all fields in a Protobuf message buffer up to PB-MAX-FIELDS, fast-pathing
    /// single-byte tags (field numbers 1..15) while staying strictly self-tail-recursive
    /// (O(1) stack on Wasm32 --wasm-no-tail-call).
    // local
    fn decode_msg_loop(buf: String, n: i64, pos: i64, count: i64, acc: Vec<ProtoField>) -> Result<Vec<ProtoField>, String> {
        if (pos == n) {
            ok(reverse(acc))
        } else if (count >= 1048576) {
            err("proto: exceeds maximum field count")
        } else {
            let tb = al_at(buf, pos);
            if (tb < 128) {
                let fnum = (tb >> 3);
                let wtype = (tb & 7);
                if (fnum < 1) {
                    err("tag: field number out of valid range 1..536870911")
                } else if ((wtype == 3) || (wtype == 4)) {
                    err("tag: deprecated group wire types 3 and 4 are unsupported")
                } else if ((!(wtype == 0)) && (!(wtype == 1)) && (!(wtype == 2)) && (!(wtype == 5))) {
                    err("tag: invalid wire type")
                } else {
                    match decode_field_value(buf, n, al_wrap((pos + 1)), fnum, wtype) {
                        acr_proto::PbFieldRes::PbFieldErr(e) => {
                            err(e)
                        }
                        acr_proto::PbFieldRes::PbFieldOk(fld, nxt) => {
                            decode_msg_loop(buf, n, nxt, al_wrap((count + 1)), cons(fld, acc))
                        }
                    }
                }
            } else {
                let __xar_m = proto_decode_tag(buf, pos);
                if false {
                    err(e)
                } else if false {
                    match decode_field_value(buf, n, tail(tp), head(head(tp)), tail(head(tp))) {
                        acr_proto::PbFieldRes::PbFieldErr(e) => {
                            err(e)
                        }
                        acr_proto::PbFieldRes::PbFieldOk(fld, nxt) => {
                            decode_msg_loop(buf, n, nxt, al_wrap((count + 1)), cons(fld, acc))
                        }
                    }
                } else {
                    None
                }
            }
        }
    }

    /// Decode an embedded Protobuf submessage while enforcing the maximum recursion depth.
    pub fn proto_decode_submessage(buf: String, depth: i64) -> Result<Vec<ProtoField>, String> {
        if (depth < 0) {
            err("proto: negative recursion depth")
        } else if (depth > 64) {
            err("proto: exceeds maximum nesting depth (64)")
        } else if (buf.len() > 16777216) {
            err("proto: message exceeds 16 MiB bound")
        } else {
            decode_msg_loop(buf, buf.len(), 0, 0, None)
        }
    }

    /// Decode a top-level Protobuf binary message into an ordered list of ProtoField records.
    pub fn proto_decode_message(buf: String) -> Result<Vec<ProtoField>, String> {
        proto_decode_submessage(buf, 0)
    }

    /// Return the last field matching field number num (Proto3 singular last-wins semantics), or nil.
    // local
    fn find_field_loop(fields: Vec<ProtoField>, num: i64, found: Option<ProtoField>) -> Option<ProtoField> {
        if fields.is_none() {
            found
        } else {
            let f = head(fields);
            find_field_loop(tail(fields), num, (if (protofield_num(f) == num) { f } else { found }))
        }
    }

    /// Find the last ProtoField with field number num, or nil if absent.
    pub fn proto_find_field(fields: Vec<ProtoField>, num: i64) -> Option<ProtoField> {
        find_field_loop(fields, num, None)
    }

    /// Collect all ProtoFields matching field number num in wire order.
    // local
    fn find_all_loop(fields: Vec<ProtoField>, num: i64, acc: Vec<ProtoField>) -> Vec<ProtoField> {
        if fields.is_none() {
            reverse(acc)
        } else {
            let f = head(fields);
            find_all_loop(tail(fields), num, (if (protofield_num(f) == num) { cons(f, acc) } else { acc }))
        }
    }

    /// Return all ProtoFields with field number num in wire order.
    pub fn proto_find_all_fields(fields: Vec<ProtoField>, num: i64) -> Vec<ProtoField> {
        find_all_loop(fields, num, None)
    }

    /// Encode a gRPC 5-byte length-prefixed frame: compressed(1) + big-endian len(4) + payload.
    pub fn grpc_encode_frame(compressed: bool, payload: String) -> Result<String, String> {
        let n = payload.len();
        if (n > 16777216) {
            err("grpc: payload exceeds 16 MiB bound")
        } else {
            ok(concat(bytes_byte((if al_truthy(&(compressed)) { 1 } else { 0 })), encode_u32_be(n), payload))
        }
    }

    /// Decode one gRPC 5-byte frame starting at pos, returning (Ok (cons GrpcFrame next-pos)).
    pub fn grpc_decode_frame_at(buf: String, pos: i64) -> Result<(GrpcFrame, i64), String> {
        let n = buf.len();
        if (pos < 0) {
            err("grpc: negative offset")
        } else if (!(al_truthy(&(span_ok(pos, 5, n))))) {
            err("incomplete: gRPC 5-byte header truncated")
        } else {
            let cflag = al_at(buf, pos);
            let plen = decode_u32_be(buf, al_wrap((pos + 1)));
            if ((!(cflag == 0)) && (!(cflag == 1))) {
                err("grpc: invalid compressed flag (must be 0 or 1)")
            } else if (plen > 16777216) {
                err("grpc: frame length exceeds 16 MiB bound")
            } else if (plen > al_wrap((n - al_wrap((pos + 5))))) {
                err("incomplete: gRPC payload truncated")
            } else {
                let start = al_wrap((pos + 5));
                let end = al_wrap((start + plen));
                ok(
                    cons(
                        make_grpcframe(
                            (cflag == 1),
                            (&buf[start..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        ),
                        end
                    )
                )
            }
        }
    }

    /// Decode a single complete gRPC frame from buf, failing if trailing bytes remain.
    pub fn grpc_decode_frame(buf: String) -> Result<GrpcFrame, String> {
        let __xar_m = grpc_decode_frame_at(buf, 0);
        if false {
            err(e)
        } else if false {
            if (!(tail(p) == buf.len())) {
                err("grpc: trailing bytes after frame")
            } else {
                ok(head(p))
            }
        } else {
            None
        }
    }

    /// Decode a sequence of concatenated gRPC frames from a stream buffer.
    // local
    fn grpc_decode_stream_loop(buf: String, n: i64, pos: i64, count: i64, acc: Vec<GrpcFrame>) -> Result<Vec<GrpcFrame>, String> {
        if (pos == n) {
            ok(reverse(acc))
        } else if (count >= 1048576) {
            err("grpc: exceeds maximum frame count")
        } else {
            let __xar_m = grpc_decode_frame_at(buf, pos);
            if false {
                err(e)
            } else if false {
                grpc_decode_stream_loop(buf, n, tail(p), al_wrap((count + 1)), cons(head(p), acc))
            } else {
                None
            }
        }
    }

    /// Decode all gRPC 5-byte length-prefixed frames from buf, failing closed on any truncation.
    pub fn grpc_decode_stream(buf: String) -> Result<Vec<GrpcFrame>, String> {
        grpc_decode_stream_loop(buf, buf.len(), 0, 0, None)
    }

}

