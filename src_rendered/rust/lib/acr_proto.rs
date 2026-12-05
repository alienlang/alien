// [Alien pure view (rust) | 83 fns, 4 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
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

    /// Mask an integer to its unsigned 32-bit representation (0 .. 4294967295).
    // local
    fn u32(x: i64) -> i64 {
        (x & 4294967295)
    }

    /// Encode an unsigned 32-bit integer as 4 big-endian bytes.
    // local
    fn encode_u32_be(v: i64) -> String {
        bytes_concat(
            vec![
                bytes_byte(((v >> 24) & 255)),
                bytes_byte(((v >> 16) & 255)),
                bytes_byte(((v >> 8) & 255)),
                bytes_byte((v & 255))
            ]
        )
    }

    /// Decode an unsigned 32-bit big-endian integer starting at pos (caller ensures pos+4 <= len).
    // local
    fn decode_u32_be(s: String, pos: i64) -> i64 {
        (al_wrap((al_at(s, pos) << 24)) | (al_wrap((al_at(s, al_wrap((pos + 1))) << 16)) | (al_wrap((al_at(s, al_wrap((pos + 2))) << 8)) | al_at(s, al_wrap((pos + 3))))))
    }

    /// Decode an unsigned 32-bit little-endian integer starting at pos (caller ensures pos+4 <= len).
    // local
    fn decode_u32_le(s: String, pos: i64) -> i64 {
        (al_at(s, pos) | (al_wrap((al_at(s, al_wrap((pos + 1))) << 8)) | (al_wrap((al_at(s, al_wrap((pos + 2))) << 16)) | al_wrap((al_at(s, al_wrap((pos + 3))) << 24)))))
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

    /// Shift a 64-bit unsigned (hi, lo) right logically by 7 bits.
    // local
    fn u64_shr7(hi: i64, lo: i64) -> ProtoU64 {
        let new_lo = u32(((lo >> 7) | al_wrap(((hi & 127) << 25))));
        let new_hi = (hi >> 7);
        make_protou64(new_hi, new_lo)
    }

    /// Encode a 64-bit unsigned (hi, lo) into reversed base-128 varint byte chunks.
    // local
    fn encode_varint_u64_loop(hi: i64, lo: i64, acc: Vec<String>) -> String {
        let chunk = (lo & 127);
        let next = u64_shr7(hi, lo);
        let nhi = protou64_hi(next);
        let nlo = protou64_lo(next);
        if ((nhi == 0) && (nlo == 0)) {
            bytes_concat(reverse(cons(bytes_byte(chunk), acc)))
        } else {
            encode_varint_u64_loop(nhi, nlo, cons(bytes_byte((chunk | 128)), acc))
        }
    }

    /// Encode a full 64-bit ProtoU64 as a canonical Protobuf base-128 varint (1 to 10 bytes).
    pub fn proto_encode_varint_u64(v: ProtoU64) -> String {
        encode_varint_u64_loop(u32(protou64_hi(v)), u32(protou64_lo(v)), None)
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
            let cont = (!((b & 128) == 0));
            if ((idx == 9) && (payload > 1)) {
                err("varint: 10th byte overflows 64-bit unsigned range")
            } else {
                let shift = al_wrap((idx * 7));
                let new_lo = (if (shift < 32) { u32((lo | al_wrap((payload << (shift & 63))))) } else { lo });
                let new_hi = (if (shift >= 32) { u32((hi | al_wrap((payload << (al_wrap((shift - 32)) & 63))))) } else { (if (al_wrap((shift + 7)) > 32) { u32((hi | (payload >> (al_wrap((32 - shift)) & 63)))) } else { hi }) });
                if al_truthy(cont) {
                    decode_varint_u64_loop(buf, n, al_wrap((pos + 1)), al_wrap((idx + 1)), new_hi, new_lo)
                } else {
                    ok(cons(make_protou64(new_hi, new_lo), al_wrap((pos + 1))))
                }
            }
        }
    }

    /// Decode a Protobuf base-128 varint starting at pos into (Ok (cons ProtoU64 next-pos)).
    pub fn proto_decode_varint_u64(buf: String, pos: i64) -> Result<(ProtoU64, i64), String> {
        if (pos < 0) {
            err("varint: negative offset")
        } else {
            decode_varint_u64_loop(buf, buf.len(), pos, 0, 0, 0)
        }
    }

    /// Encode a signed 61-bit i64 as a Protobuf varint (negative values use 10-byte two's complement).
    pub fn proto_encode_varint(n: i64) -> String {
        proto_encode_varint_u64(proto_i64_to_u64(n))
    }

    /// Decode a Protobuf varint starting at pos into a signed 61-bit i64.
    pub fn proto_decode_varint(buf: String, pos: i64) -> Result<(i64, i64), String> {
        let __xar_m = proto_decode_varint_u64(buf, pos);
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
        proto_encode_varint_u64(proto_zigzag_encode_u64(proto_i64_to_u64(n)))
    }

    /// Decode a Protobuf sint64 ZigZag varint starting at pos into a signed 61-bit i64.
    pub fn proto_decode_sint64(buf: String, pos: i64) -> Result<(i64, i64), String> {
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
        if (!(al_truthy(span_ok(pos, 4, buf.len())))) {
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
        if (!(al_truthy(span_ok(pos, 8, buf.len())))) {
            err("fixed64: truncated input")
        } else {
            let lo = decode_u32_le(buf, pos);
            let hi = decode_u32_le(buf, al_wrap((pos + 4)));
            ok(cons(make_protou64(hi, lo), al_wrap((pos + 8))))
        }
    }

    /// Encode a signed 61-bit i64 as 8 little-endian bytes (Protobuf fixed64/sfixed64).
    pub fn proto_encode_fixed64(v: i64) -> String {
        proto_encode_fixed64_u64(proto_i64_to_u64(v))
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

    /// Encode a Protobuf field tag `(field-num << 3) | wire-type` as a varint, failing closed on a field
    /// number outside 1..PB-MAX-FIELD-NUM or a wire type other than 0, 1, 2, or 5 (groups are unsupported).
    pub fn proto_encode_tag(field_num: i64, wire_type: i64) -> Result<String, String> {
        if ((field_num < 1) || (field_num > 536870911)) {
            err("tag: field number out of valid range 1..536870911")
        } else if (!((wire_type == 0) || (wire_type == 1) || (wire_type == 2) || (wire_type == 5))) {
            err("tag: wire type must be 0, 1, 2, or 5")
        } else {
            ok(proto_encode_varint((al_wrap((field_num << 3)) | wire_type)))
        }
    }

    /// Prefix an encoded field value with a validated tag, propagating any tag error.
    // local
    fn tagged(num: i64, wire_type: i64, payload: String) -> Result<String, String> {
        let __xar_m = proto_encode_tag(num, wire_type);
        if false {
            err(e)
        } else if false {
            ok(concat(tag, payload))
        } else {
            None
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

    /// Encode a varint field (int32/int64/uint32/uint64/enum) with field number num.
    pub fn proto_field_varint(num: i64, n: i64) -> Result<String, String> {
        tagged(num, 0, proto_encode_varint(n))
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
        tagged(num, 0, proto_encode_varint((if al_truthy(b) { 1 } else { 0 })))
    }

    /// Encode a fixed32/sfixed32 field with field number num.
    pub fn proto_field_fixed32(num: i64, n: i64) -> Result<String, String> {
        tagged(num, 5, proto_encode_fixed32(n))
    }

    /// Encode a fixed64/sfixed64 field from a 61-bit i64 with field number num.
    pub fn proto_field_fixed64(num: i64, n: i64) -> Result<String, String> {
        tagged(num, 1, proto_encode_fixed64(n))
    }

    /// Encode a full 64-bit fixed64 field from ProtoU64 with field number num.
    pub fn proto_field_fixed64_u64(num: i64, v: ProtoU64) -> Result<String, String> {
        tagged(num, 1, proto_encode_fixed64_u64(v))
    }

    /// Encode a length-delimited bytes field, failing closed above the 16 MiB PB-MAX-LEN decode bound.
    pub fn proto_field_bytes(num: i64, data: String) -> Result<String, String> {
        if (data.len() > 16777216) {
            err("proto: length-delimited field exceeds 16 MiB bound")
        } else {
            tagged(num, 2, concat(proto_encode_varint(data.len()), data))
        }
    }

    /// Encode a length-delimited UTF-8 string field with field number num.
    pub fn proto_field_string(num: i64, s: String) -> Result<String, String> {
        proto_field_bytes(num, s)
    }

    /// Encode an embedded length-delimited submessage with field number num.
    pub fn proto_field_submsg(num: i64, msg_bytes: String) -> Result<String, String> {
        proto_field_bytes(num, msg_bytes)
    }

    /// Encode a single ProtoField record back to Protobuf wire bytes.
    // local
    fn encode_one_field(f: ProtoField) -> Result<String, String> {
        let num = protofield_num(f);
        match protofield_val(f) {
            acr_proto::ProtoVal::PbVarint(u) => {
                proto_field_varint_u64(num, u)
            }
            acr_proto::ProtoVal::PbFixed64(u) => {
                proto_field_fixed64_u64(num, u)
            }
            acr_proto::ProtoVal::PbBytes(bs) => {
                proto_field_bytes(num, bs)
            }
            acr_proto::ProtoVal::PbFixed32(v) => {
                proto_field_fixed32(num, v)
            }
        }
    }

    /// Encode a list of ProtoField records into a concatenated Protobuf message byte string.
    // local
    fn encode_fields_loop(fs: Vec<ProtoField>, acc: Vec<String>) -> Result<String, String> {
        if fs.is_none() {
            ok(bytes_concat(reverse(acc)))
        } else {
            let __xar_m = encode_one_field(head(fs));
            if false {
                err(e)
            } else if false {
                encode_fields_loop(tail(fs), cons(s, acc))
            } else {
                None
            }
        }
    }

    /// Encode a list of ProtoField records into Protobuf binary wire format, failing on an invalid tag.
    pub fn proto_encode_fields(fields: Vec<ProtoField>) -> Result<String, String> {
        encode_fields_loop(fields, None)
    }

    /// Encode a list of varints into packed payload bytes.
    // local
    fn pack_varints(xs: Vec<i64>, acc: Vec<String>) -> String {
        if xs.is_none() {
            bytes_concat(reverse(acc))
        } else {
            pack_varints(tail(xs), cons(proto_encode_varint(head(xs)), acc))
        }
    }

    /// Encode a packed repeated varint field with field number num.
    pub fn proto_encode_packed_varint(num: i64, xs: Vec<i64>) -> Result<String, String> {
        if xs.is_none() {
            ok("")
        } else {
            proto_field_bytes(num, pack_varints(xs, None))
        }
    }

    /// Decode packed repeated varints from a length-delimited byte slice.
    // local
    fn unpack_varints(data: String, n: i64, pos: i64, count: i64, acc: Vec<i64>) -> Result<Vec<i64>, String> {
        if (pos == n) {
            ok(reverse(acc))
        } else if (count >= 1048576) {
            err("packed: exceeds maximum element count")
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

    /// Decode a packed repeated varint payload into a list of i64 values.
    pub fn proto_decode_packed_varint(data: String) -> Result<Vec<i64>, String> {
        unpack_varints(data, data.len(), 0, 0, None)
    }

    /// Encode a list of sint64 values into packed ZigZag varint bytes.
    // local
    fn pack_sint64s(xs: Vec<i64>, acc: Vec<String>) -> String {
        if xs.is_none() {
            bytes_concat(reverse(acc))
        } else {
            pack_sint64s(tail(xs), cons(proto_encode_sint64(head(xs)), acc))
        }
    }

    /// Encode a packed repeated sint64 field with field number num.
    pub fn proto_encode_packed_sint64(num: i64, xs: Vec<i64>) -> Result<String, String> {
        if xs.is_none() {
            ok("")
        } else {
            proto_field_bytes(num, pack_sint64s(xs, None))
        }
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
        unpack_sint64s(data, data.len(), 0, 0, None)
    }

    /// Encode a list of fixed32 values into packed 4-byte LE chunks.
    // local
    fn pack_fixed32s(xs: Vec<i64>, acc: Vec<String>) -> String {
        if xs.is_none() {
            bytes_concat(reverse(acc))
        } else {
            pack_fixed32s(tail(xs), cons(proto_encode_fixed32(head(xs)), acc))
        }
    }

    /// Encode a packed repeated fixed32 field with field number num.
    pub fn proto_encode_packed_fixed32(num: i64, xs: Vec<i64>) -> Result<String, String> {
        if xs.is_none() {
            ok("")
        } else {
            proto_field_bytes(num, pack_fixed32s(xs, None))
        }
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
        if (!(al_mod(data.len(), 4) == 0)) {
            err("packed fixed32: byte length is not a multiple of 4")
        } else {
            unpack_fixed32s(data, data.len(), 0, 0, None)
        }
    }

    /// Encode a list of fixed64 values into packed 8-byte LE chunks.
    // local
    fn pack_fixed64s(xs: Vec<i64>, acc: Vec<String>) -> String {
        if xs.is_none() {
            bytes_concat(reverse(acc))
        } else {
            pack_fixed64s(tail(xs), cons(proto_encode_fixed64(head(xs)), acc))
        }
    }

    /// Encode a packed repeated fixed64 field with field number num.
    pub fn proto_encode_packed_fixed64(num: i64, xs: Vec<i64>) -> Result<String, String> {
        if xs.is_none() {
            ok("")
        } else {
            proto_field_bytes(num, pack_fixed64s(xs, None))
        }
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
        if (!(al_mod(data.len(), 8) == 0)) {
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
            if al_truthy(span_ok(pos, 8, n)) {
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
            if al_truthy(span_ok(pos, 4, n)) {
                ok(al_wrap((pos + 4)))
            } else {
                err("skip: truncated fixed32")
            }
        } else {
            err("skip: unsupported wire type")
        }
    }

    /// Decode one field value given field number and wire type starting at pos.
    // local
    fn decode_field_val(buf: String, n: i64, pos: i64, fnum: i64, wtype: i64) -> Result<(ProtoField, i64), String> {
        if (wtype == 0) {
            let __xar_m = proto_decode_varint_u64(buf, pos);
            if false {
                err(e)
            } else if false {
                ok(cons(make_protofield(fnum, 0, acr_proto::ProtoVal::PbVarint(head(p))), tail(p)))
            } else {
                None
            }
        } else if (wtype == 1) {
            let __xar_m = proto_decode_fixed64_u64(buf, pos);
            if false {
                err(e)
            } else if false {
                ok(cons(make_protofield(fnum, 1, acr_proto::ProtoVal::PbFixed64(head(p))), tail(p)))
            } else {
                None
            }
        } else if (wtype == 2) {
            let __xar_m = proto_decode_varint_u64(buf, pos);
            if false {
                err(e)
            } else if false {
                let u = head(p);
                let start = tail(p);
                if ((!(protou64_hi(u) == 0)) || (protou64_lo(u) > 16777216)) {
                    err("proto: length-delimited field exceeds 16 MiB bound")
                } else {
                    let end = al_wrap((start + protou64_lo(u)));
                    if (end > n) {
                        err("proto: truncated length-delimited field")
                    } else {
                        ok(
                            cons(
                                make_protofield(
                                    fnum,
                                    2,
                                    acr_proto::ProtoVal::PbBytes((&buf[start..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                                ),
                                end
                            )
                        )
                    }
                }
            } else {
                None
            }
        } else if (wtype == 5) {
            let __xar_m = proto_decode_fixed32(buf, pos);
            if false {
                err(e)
            } else if false {
                ok(cons(make_protofield(fnum, 5, acr_proto::ProtoVal::PbFixed32(head(p))), tail(p)))
            } else {
                None
            }
        } else {
            err("proto: unsupported wire type")
        }
    }

    /// Iteratively decode all fields in a Protobuf message buffer up to PB-MAX-FIELDS.
    // local
    fn decode_msg_loop(buf: String, n: i64, pos: i64, count: i64, acc: Vec<ProtoField>) -> Result<Vec<ProtoField>, String> {
        if (pos == n) {
            ok(reverse(acc))
        } else if (count >= 1048576) {
            err("proto: exceeds maximum field count")
        } else {
            let __xar_m = proto_decode_tag(buf, pos);
            if false {
                err(e)
            } else if false {
                let fnum = head(head(tp));
                let wtype = tail(head(tp));
                let vpos = tail(tp);
                let __xar_m_2 = decode_field_val(buf, n, vpos, fnum, wtype);
                if false {
                    err(e)
                } else if false {
                    decode_msg_loop(buf, n, tail(fp), al_wrap((count + 1)), cons(head(fp), acc))
                } else {
                    None
                }
            } else {
                None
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
            ok(bytes_concat(vec![bytes_byte((if al_truthy(compressed) { 1 } else { 0 })), encode_u32_be(n), payload]))
        }
    }

    /// Decode one gRPC 5-byte frame starting at pos, returning (Ok (cons GrpcFrame next-pos)).
    pub fn grpc_decode_frame_at(buf: String, pos: i64) -> Result<(GrpcFrame, i64), String> {
        let n = buf.len();
        if (pos < 0) {
            err("grpc: negative offset")
        } else if (!(al_truthy(span_ok(pos, 5, n)))) {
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

