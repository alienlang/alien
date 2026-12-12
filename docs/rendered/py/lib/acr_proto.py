# [Alien pure view (python) | 90 fns, 5 structs | 0 effectful]
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_proto

# export: pb-wire-varint, pb-wire-i64, pb-wire-len, pb-wire-i32, pb-max-varint-bytes, pb-max-depth, pb-max-len, pb-max-fields, pb-max-field-num, protou64, make-protou64, protou64-p, protou64-hi, protou64-lo, protoval, pbvarint, pbfixed64, pbbytes, pbfixed32, protofield, make-protofield, protofield-p, protofield-num, protofield-wire-type, protofield-val, grpcframe, make-grpcframe, grpcframe-p, grpcframe-compressed, grpcframe-payload, proto-i64-to-u64, proto-u64-to-i64, proto-encode-varint-u64, proto-decode-varint-u64, proto-encode-varint, proto-decode-varint, proto-zigzag-encode-u64, proto-zigzag-decode-u64, proto-encode-sint64, proto-decode-sint64, proto-encode-fixed32, proto-decode-fixed32, proto-encode-sfixed32, proto-decode-sfixed32, proto-encode-fixed64-u64, proto-decode-fixed64-u64, proto-encode-fixed64, proto-decode-fixed64, proto-encode-tag, proto-decode-tag, proto-field-varint, proto-field-varint-u64, proto-field-sint64, proto-field-bool, proto-field-fixed32, proto-field-fixed64, proto-field-fixed64-u64, proto-field-bytes, proto-field-string, proto-field-submsg, proto-concat, proto-encode-fields, proto-encode-packed-varint, proto-decode-packed-varint, proto-encode-packed-sint64, proto-decode-packed-sint64, proto-encode-packed-fixed32, proto-decode-packed-fixed32, proto-encode-packed-fixed64, proto-decode-packed-fixed64, proto-skip-field, proto-decode-message, proto-decode-submessage, proto-find-field, proto-find-all-fields, grpc-encode-frame, grpc-decode-frame-at, grpc-decode-frame, grpc-decode-stream

import result

# Protobuf wire type 0: varint (int32, int64, uint32, uint64, sint32, sint64, bool, enum).
def acr_proto__pb_wire_varint() -> int:
    return 0

# Protobuf wire type 1: 64-bit little-endian (fixed64, sfixed64, double).
def acr_proto__pb_wire_i64() -> int:
    return 1

# Protobuf wire type 2: length-delimited (string, bytes, embedded messages, packed repeated).
def acr_proto__pb_wire_len() -> int:
    return 2

# Protobuf wire type 5: 32-bit little-endian (fixed32, sfixed32, float).
def acr_proto__pb_wire_i32() -> int:
    return 5

# Maximum encoded bytes for a 64-bit unsigned varint (ceil(64/7) = 10).
def acr_proto__pb_max_varint_bytes() -> int:
    return 10

# Maximum nested submessage recursion depth permitted during decoding.
def acr_proto__pb_max_depth() -> int:
    return 64

# Maximum length-delimited payload or gRPC frame payload size (16 MiB).
def acr_proto__pb_max_len() -> int:
    return 16777216

# Maximum fields per decoded message, elements per packed field, and frames per gRPC stream.
def acr_proto__pb_max_fields() -> int:
    return 1048576

# Maximum valid Protobuf field number (2^29 - 1).
def acr_proto__pb_max_field_num() -> int:
    return 536870911

# Full 64-bit unsigned integer represented as two unsigned 32-bit fixnum halves.
@dataclass(frozen=True)
class AcrProto__ProtoU64:
    hi: int
    lo: int

# Decoded Protobuf wire value tagged by wire representation.
@dataclass(frozen=True)
class AcrProto__PbVarint:
    val: AcrProto__ProtoU64

@dataclass(frozen=True)
class AcrProto__PbFixed64:
    val: AcrProto__ProtoU64

@dataclass(frozen=True)
class AcrProto__PbBytes:
    val: str

@dataclass(frozen=True)
class AcrProto__PbFixed32:
    val: int

AcrProto__ProtoVal = AcrProto__PbVarint | AcrProto__PbFixed64 | AcrProto__PbBytes | AcrProto__PbFixed32

# Single decoded Protobuf field pairing field number, wire type, and wire value.
@dataclass(frozen=True)
class AcrProto__ProtoField:
    num: int
    wire_type: int
    val: AcrProto__ProtoVal

# Decoded gRPC 5-byte length-prefixed frame with compression flag and raw payload.
@dataclass(frozen=True)
class AcrProto__GrpcFrame:
    compressed: bool
    payload: str

# Encode byte value b (0..255) as a 1-byte string.
# local
def acr_proto__byte_str(b: int) -> str:
    return bytes_byte(b)

# Mask an integer to its unsigned 32-bit representation (0 .. 4294967295).
# local
def acr_proto__u32(x: int) -> int:
    return (x & 4294967295)

# Encode an unsigned 32-bit integer as 4 big-endian bytes in one allocation via bytes-u32.
# local
def acr_proto__encode_u32_be(v: int) -> str:
    return bytes_u32((((v >> 24) & 255) | (al_wrap((((v >> 16) & 255) << 8)) | (al_wrap((((v >> 8) & 255) << 16)) | al_wrap(((v & 255) << 24))))))

# Decode an unsigned 32-bit big-endian integer starting at pos (caller ensures pos+4 <= len).
# local
def acr_proto__decode_u32_be(s: str, pos: int) -> int:
    return (al_wrap((al_at(s, pos) << 24)) | (al_wrap((al_at(s, al_wrap((pos + 1))) << 16)) | (al_wrap((al_at(s, al_wrap((pos + 2))) << 8)) | al_at(s, al_wrap((pos + 3))))))

# Decode an unsigned 32-bit little-endian integer starting at pos (caller ensures pos+4 <= len).
# local
def acr_proto__decode_u32_le(s: str, pos: int) -> int:
    return bytes_u32_at(s, pos)

# Convert a signed 61-bit Alien i64 into a full 64-bit two's-complement ProtoU64.
def acr_proto__proto_i64_to_u64(n: int) -> AcrProto__ProtoU64:
    return acr_proto__make_protou64(acr_proto__u32((n >> 32)), acr_proto__u32(n))

# Convert a 64-bit two's-complement ProtoU64 into a signed 61-bit Alien i64, failing if out of range.
def acr_proto__proto_u64_to_i64(v: AcrProto__ProtoU64) -> Result[int, str]:
    hi = acr_proto__u32(acr_proto__protou64_hi(v))
    lo = acr_proto__u32(acr_proto__protou64_lo(v))
    if (hi < 268435456):
        return ok((al_wrap((hi << 32)) | lo))
    elif (hi >= 4026531840):
        signed_hi = al_wrap((hi - 4294967296))
        return ok(al_wrap((al_wrap((signed_hi << 32)) + lo)))
    else:
        return err("varint: value outside signed 61-bit i64 range")

# Encode a non-negative 61-bit integer (> 34359738367) into base-128 varint bytes.
# local
def acr_proto__encode_varint_pos_loop(n: int, acc: list[str]) -> str:
    if (n < 128):
        return bytes_concat(reverse(cons(acr_proto__byte_str(n), acc)))
    else:
        return acr_proto__encode_varint_pos_loop((n >> 7), cons(acr_proto__byte_str(((n & 127) | 128)), acc))

# Emit a little-endian word of at most five varint bytes. Fold from the top byte down
# to keep the existing hot path's XOR association and register use.
# macro
def acr_proto__varint_word(value, first, width, terminal):
    last = (width - 1)
    fold = (lambda self, i, acc: (
        acc
        if (i < 0)
        else (
            lambda shift:
                (
                    lambda bits:
                        (
                            lambda group:
                                (
                                    lambda part:
                                        self(self, (i - 1), (part if al_num_eq(i, last) else [sym("fxor"), part, acc]))
                                )((group if al_num_eq(i, 0) else [sym("fxshl"), group, (8 * i)]))
                        )((
                                bits
                                if (al_truthy(terminal) and al_num_eq(i, last))
                                else [sym("fxor"), [sym("fxand"), bits, 127], 128]
                            ))
                )((value if al_num_eq(shift, 0) else [sym("fxshr"), value, shift]))
        )((7 * (first + i)))
    ))
    return fold(fold, last, None)

# Fast-path base-128 varint encoder for non-negative 61-bit integers (1-2 allocations for 1..5 bytes).
# local
def acr_proto__encode_varint_pos(n: int) -> str:
    if (n < 128):
        return bytes_byte(n)
    elif (n < 16384):
        return al_sub((bytes_u32(acr_proto__varint_word(n, 0, 2, True))), 0, 2)
    elif (n < 2097152):
        return al_sub((bytes_u32(acr_proto__varint_word(n, 0, 3, True))), 0, 3)
    elif (n < 268435456):
        return bytes_u32(acr_proto__varint_word(n, 0, 4, True))
    elif (n < 34359738368):
        return al_sub((bytes_u64(acr_proto__varint_word(n, 0, 5, True))), 0, 5)
    else:
        return acr_proto__encode_varint_pos_loop(n, None)

# Encode a negative 61-bit signed integer as a canonical 10-byte 64-bit two's-complement varint.
# local
def acr_proto__encode_varint_neg(n: int) -> str:
    w0 = acr_proto__varint_word(n, 0, 4, None)
    w1 = acr_proto__varint_word(n, 4, 4, None)
    return (bytes_u32(w0) + bytes_u32(w1) + bytes_byte(acr_proto__varint_word(n, 8, 1, None)) + bytes_byte(1))

# Encode a 64-bit unsigned (hi, lo) with hi > 0 into base-128 varint bytes without ProtoU64 allocs.
# local
def acr_proto__encode_varint_u64_loop(hi: int, lo: int, acc: list[str]) -> str:
    chunk = (lo & 127)
    nlo = acr_proto__u32(((lo >> 7) | al_wrap(((hi & 127) << 25))))
    nhi = (hi >> 7)
    if (al_num_eq(nhi, 0) and al_num_eq(nlo, 0)):
        return bytes_concat(reverse(cons(acr_proto__byte_str(chunk), acc)))
    else:
        return acr_proto__encode_varint_u64_loop(nhi, nlo, cons(acr_proto__byte_str((chunk | 128)), acc))

# Encode a full 64-bit ProtoU64 as a canonical Protobuf base-128 varint (1 to 10 bytes).
def acr_proto__proto_encode_varint_u64(v: AcrProto__ProtoU64) -> str:
    hi = acr_proto__u32(acr_proto__protou64_hi(v))
    lo = acr_proto__u32(acr_proto__protou64_lo(v))
    if al_num_eq(hi, 0):
        return acr_proto__encode_varint_pos(lo)
    else:
        return acr_proto__encode_varint_u64_loop(hi, lo, None)

# Decode a base-128 varint into ProtoU64, enforcing the 10-byte and 64-bit overflow bounds.
# local
def acr_proto__decode_varint_u64_loop(buf: str, n: int, pos: int, idx: int, hi: int, lo: int) -> Result[tuple[AcrProto__ProtoU64, int], str]:
    if (pos >= n):
        return err("varint: truncated input")
    elif (idx >= 10):
        return err("varint: exceeds 10-byte 64-bit limit")
    else:
        b = al_at(buf, pos)
        payload = (b & 127)
        cont = al_bool((b >= 128))
        if (al_num_eq(idx, 9) and (payload > 1)):
            return err("varint: 10th byte overflows 64-bit unsigned range")
        else:
            shift = al_wrap((idx * 7))
            new_lo = (acr_proto__u32((lo | al_wrap((payload << (shift & 63))))) if (shift < 32) else lo)
            new_hi = (acr_proto__u32((hi | al_wrap((payload << (al_wrap((shift - 32)) & 63))))) if (shift >= 32) else (acr_proto__u32((hi | (payload >> (al_wrap((32 - shift)) & 63)))) if (al_wrap((shift + 7)) > 32) else hi))
            if al_truthy(cont):
                return acr_proto__decode_varint_u64_loop(buf, n, al_wrap((pos + 1)), al_wrap((idx + 1)), new_hi, new_lo)
            else:
                return ok(cons(acr_proto__make_protou64(new_hi, new_lo), al_wrap((pos + 1))))

# Decode a Protobuf base-128 varint starting at pos into (Ok (cons ProtoU64 next-pos)).
def acr_proto__proto_decode_varint_u64(buf: str, pos: int) -> Result[tuple[AcrProto__ProtoU64, int], str]:
    n = al_len(buf)
    if (pos < 0):
        return err("varint: negative offset")
    elif (pos >= n):
        return err("varint: truncated input")
    else:
        b0 = al_at(buf, pos)
        if (b0 < 128):
            return ok(cons(acr_proto__make_protou64(0, b0), al_wrap((pos + 1))))
        else:
            p1 = al_wrap((pos + 1))
            if (p1 >= n):
                return err("varint: truncated input")
            else:
                b1 = al_at(buf, p1)
                if (b1 < 128):
                    return ok(cons(acr_proto__make_protou64(0, ((b0 & 127) | al_wrap((b1 << 7)))), al_wrap((pos + 2))))
                else:
                    return acr_proto__decode_varint_u64_loop(buf, n, pos, 0, 0, 0)

# Encode a signed 61-bit i64 as a Protobuf varint (negative values use 10-byte two's complement).
def acr_proto__proto_encode_varint(n: int) -> str:
    if (n >= 0):
        return acr_proto__encode_varint_pos(n)
    else:
        return acr_proto__encode_varint_neg(n)

# Fast-path varint decoder for 3..8-byte non-negative values (up to 56 bits), falling back to
# proto-decode-varint-u64 on 9..10-byte varints.
# local
def acr_proto__decode_varint_i64_loop(buf: str, n: int, pos: int, shift: int, acc: int, start: int) -> Result[tuple[int, int], str]:
    if (pos >= n):
        return err("varint: truncated input")
    elif (shift >= 56):
        __xar_m = acr_proto__proto_decode_varint_u64(buf, start)
        if False:
            return err(e)
        elif False:
            __xar_m_2 = acr_proto__proto_u64_to_i64(head(p))
            if False:
                return err(e)
            elif False:
                return ok(cons(v, tail(p)))
            else:
                return None
        else:
            return None
    else:
        b = al_at(buf, pos)
        val = (acc | al_wrap(((b & 127) << (shift & 63))))
        if (b < 128):
            return ok(cons(val, al_wrap((pos + 1))))
        else:
            return acr_proto__decode_varint_i64_loop(buf, n, al_wrap((pos + 1)), al_wrap((shift + 7)), val, start)

# Decode a Protobuf varint starting at pos into a signed 61-bit i64.
def acr_proto__proto_decode_varint(buf: str, pos: int) -> Result[tuple[int, int], str]:
    n = al_len(buf)
    if (pos < 0):
        return err("varint: negative offset")
    elif (pos >= n):
        return err("varint: truncated input")
    else:
        b0 = al_at(buf, pos)
        if (b0 < 128):
            return ok(cons(b0, al_wrap((pos + 1))))
        else:
            p1 = al_wrap((pos + 1))
            if (p1 >= n):
                return err("varint: truncated input")
            else:
                b1 = al_at(buf, p1)
                if (b1 < 128):
                    return ok(cons(((b0 & 127) | al_wrap((b1 << 7))), al_wrap((pos + 2))))
                else:
                    return acr_proto__decode_varint_i64_loop(buf, n, al_wrap((pos + 2)), 14, ((b0 & 127) | al_wrap(((b1 & 127) << 7))), pos)

# Apply Protobuf 64-bit ZigZag encoding to a two's-complement signed ProtoU64.
def acr_proto__proto_zigzag_encode_u64(v: AcrProto__ProtoU64) -> AcrProto__ProtoU64:
    hi = acr_proto__u32(acr_proto__protou64_hi(v))
    lo = acr_proto__u32(acr_proto__protou64_lo(v))
    sign = (4294967295 if (hi >= 2147483648) else 0)
    sh_hi = acr_proto__u32((al_wrap((hi << 1)) | (lo >> 31)))
    sh_lo = acr_proto__u32(al_wrap((lo << 1)))
    return acr_proto__make_protou64((sh_hi ^ sign), (sh_lo ^ sign))

# Reverse Protobuf 64-bit ZigZag encoding back to a two's-complement signed ProtoU64.
def acr_proto__proto_zigzag_decode_u64(v: AcrProto__ProtoU64) -> AcrProto__ProtoU64:
    hi = acr_proto__u32(acr_proto__protou64_hi(v))
    lo = acr_proto__u32(acr_proto__protou64_lo(v))
    mask = (4294967295 if al_num_eq((lo & 1), 1) else 0)
    ur_hi = (hi >> 1)
    ur_lo = acr_proto__u32(((lo >> 1) | al_wrap(((hi & 1) << 31))))
    return acr_proto__make_protou64((ur_hi ^ mask), (ur_lo ^ mask))

# Encode a signed 61-bit integer using Protobuf sint64 ZigZag varint encoding.
def acr_proto__proto_encode_sint64(n: int) -> str:
    if ((n >= -288230376151711744) and (n < 288230376151711744)):
        return acr_proto__encode_varint_pos((al_wrap((al_wrap((-2 * n)) - 1)) if (n < 0) else al_wrap((n << 1))))
    else:
        return acr_proto__proto_encode_varint_u64(acr_proto__proto_zigzag_encode_u64(acr_proto__proto_i64_to_u64(n)))

# Decode a Protobuf sint64 ZigZag varint starting at pos into a signed 61-bit i64.
def acr_proto__proto_decode_sint64(buf: str, pos: int) -> Result[tuple[int, int], str]:
    n = al_len(buf)
    if (pos < 0):
        return err("varint: negative offset")
    elif (pos >= n):
        return err("varint: truncated input")
    else:
        b0 = al_at(buf, pos)
        if (b0 < 128):
            return ok(
                cons(
                    (al_wrap((0 - al_wrap(((b0 >> 1) + 1)))) if al_num_eq((b0 & 1), 1) else (b0 >> 1)),
                    al_wrap((pos + 1))
                )
            )
        else:
            __xar_m = acr_proto__proto_decode_varint_u64(buf, pos)
            if False:
                return err(e)
            elif False:
                __xar_m_2 = acr_proto__proto_u64_to_i64(acr_proto__proto_zigzag_decode_u64(head(p)))
                if False:
                    return err(e)
                elif False:
                    return ok(cons(v, tail(p)))
                else:
                    return None
            else:
                return None

# Encode the low 32 bits of v as 4 little-endian bytes (Protobuf fixed32).
def acr_proto__proto_encode_fixed32(v: int) -> str:
    return bytes_u32(acr_proto__u32(v))

# Return t iff [pos, pos+width) lies inside a buffer of n bytes, written as `pos > n - width`
# so an extreme pos can never wrap the 61-bit fixnum sum past the bound.
# local
def acr_proto__span_ok(pos: int, width: int, n: int) -> bool:
    return (al_bool((pos >= 0)) and (al_bool((n >= width)) and al_bool((pos <= al_wrap((n - width))))))

# Decode an unsigned 32-bit little-endian integer starting at pos.
def acr_proto__proto_decode_fixed32(buf: str, pos: int) -> Result[tuple[int, int], str]:
    if (not al_truthy(acr_proto__span_ok(pos, 4, al_len(buf)))):
        return err("fixed32: truncated input")
    else:
        return ok(cons(acr_proto__decode_u32_le(buf, pos), al_wrap((pos + 4))))

# Encode a signed 32-bit integer as 4 little-endian bytes (Protobuf sfixed32).
def acr_proto__proto_encode_sfixed32(v: int) -> str:
    return bytes_u32(acr_proto__u32(v))

# Decode a signed 32-bit little-endian integer starting at pos.
def acr_proto__proto_decode_sfixed32(buf: str, pos: int) -> Result[tuple[int, int], str]:
    __xar_m = acr_proto__proto_decode_fixed32(buf, pos)
    if False:
        return err(e)
    elif False:
        u = head(p)
        return ok(cons((al_wrap((u - 4294967296)) if (u >= 2147483648) else u), tail(p)))
    else:
        return None

# Encode a full 64-bit ProtoU64 as 8 little-endian bytes (Protobuf fixed64).
def acr_proto__proto_encode_fixed64_u64(v: AcrProto__ProtoU64) -> str:
    return (bytes_u32(acr_proto__u32(acr_proto__protou64_lo(v))) + bytes_u32(acr_proto__u32(acr_proto__protou64_hi(v))))

# Decode 8 little-endian bytes starting at pos into a full 64-bit ProtoU64.
def acr_proto__proto_decode_fixed64_u64(buf: str, pos: int) -> Result[tuple[AcrProto__ProtoU64, int], str]:
    if (not al_truthy(acr_proto__span_ok(pos, 8, al_len(buf)))):
        return err("fixed64: truncated input")
    else:
        lo = acr_proto__decode_u32_le(buf, pos)
        hi = acr_proto__decode_u32_le(buf, al_wrap((pos + 4)))
        return ok(cons(acr_proto__make_protou64(hi, lo), al_wrap((pos + 8))))

# Encode a signed 61-bit i64 as 8 little-endian bytes (Protobuf fixed64/sfixed64).
def acr_proto__proto_encode_fixed64(v: int) -> str:
    return bytes_u64(v)

# Decode 8 little-endian bytes starting at pos into a signed 61-bit i64.
def acr_proto__proto_decode_fixed64(buf: str, pos: int) -> Result[tuple[int, int], str]:
    __xar_m = acr_proto__proto_decode_fixed64_u64(buf, pos)
    if False:
        return err(e)
    elif False:
        __xar_m_2 = acr_proto__proto_u64_to_i64(head(p))
        if False:
            return err(e)
        elif False:
            return ok(cons(v, tail(p)))
        else:
            return None
    else:
        return None

# Encode a validated field tag `(field-num << 3) | wire-type` directly without Result wrapping.
# local
def acr_proto__encode_tag_raw(field_num: int, wire_type: int) -> str:
    return acr_proto__encode_varint_pos((al_wrap((field_num << 3)) | wire_type))

# Encode a Protobuf field tag `(field-num << 3) | wire-type` as a varint, failing closed on a field
# number outside 1..PB-MAX-FIELD-NUM or a wire type other than 0, 1, 2, or 5 (groups are unsupported).
def acr_proto__proto_encode_tag(field_num: int, wire_type: int) -> Result[str, str]:
    if ((field_num < 1) or (field_num > 536870911)):
        return err("tag: field number out of valid range 1..536870911")
    elif (not (al_num_eq(wire_type, 0) or
        al_num_eq(wire_type, 1) or
        al_num_eq(wire_type, 2) or
        al_num_eq(wire_type, 5))):
        return err("tag: wire type must be 0, 1, 2, or 5")
    else:
        return ok(acr_proto__encode_tag_raw(field_num, wire_type))

# Prefix an encoded field value with a validated tag without intermediate Result allocation.
# local
def acr_proto__tagged(num: int, wire_type: int, payload: str) -> Result[str, str]:
    if ((num < 1) or (num > 536870911)):
        return err("tag: field number out of valid range 1..536870911")
    else:
        return ok((acr_proto__encode_tag_raw(num, wire_type) + payload))

# Concatenate encoded field parts in order, returning the first error if any part failed.
# local
def acr_proto__concat_loop(parts: list[Result[str, str]], acc: list[str]) -> Result[str, str]:
    if (parts is None):
        return ok(bytes_concat(reverse(acc)))
    else:
        __xar_m = head(parts)
        if False:
            return err(e)
        elif False:
            return acr_proto__concat_loop(tail(parts), cons(s, acc))
        else:
            return None

# Join a list of fallible field encodings into one message, failing closed on the first error.
def acr_proto__proto_concat(parts: list[Result[str, str]]) -> Result[str, str]:
    return acr_proto__concat_loop(parts, None)

# Decode a Protobuf field tag starting at pos, validating field number and wire type.
def acr_proto__proto_decode_tag(buf: str, pos: int) -> Result[tuple[tuple[int, int], int], str]:
    __xar_m = acr_proto__proto_decode_varint_u64(buf, pos)
    if False:
        return err(e)
    elif False:
        u = head(p)
        hi = acr_proto__protou64_hi(u)
        lo = acr_proto__protou64_lo(u)
        if (not al_num_eq(hi, 0)):
            return err("tag: field number exceeds 32-bit tag range")
        else:
            fnum = (lo >> 3)
            wtype = (lo & 7)
            if ((fnum < 1) or (fnum > 536870911)):
                return err("tag: field number out of valid range 1..536870911")
            elif (al_num_eq(wtype, 3) or al_num_eq(wtype, 4)):
                return err("tag: deprecated group wire types 3 and 4 are unsupported")
            elif ((not al_num_eq(wtype, 0)) and
                (not al_num_eq(wtype, 1)) and
                (not al_num_eq(wtype, 2)) and
                (not al_num_eq(wtype, 5))):
                return err("tag: invalid wire type")
            else:
                return ok(cons(cons(fnum, wtype), tail(p)))
    else:
        return None

# Encode a varint field (int32/int64/uint32/uint64/enum) with field number num, packing
# 1-byte tag + 1..3-byte positive varints into a single bytes-u32 write.
def acr_proto__proto_field_varint(num: int, n: int) -> Result[str, str]:
    if ((num < 1) or (num > 536870911)):
        return err("tag: field number out of valid range 1..536870911")
    elif ((num <= 15) and (n >= 0) and (n < 2097152)):
        tag = al_wrap((num << 3))
        if (n < 128):
            return ok(al_sub((bytes_u32((tag | al_wrap((n << 8))))), 0, 2))
        elif (n < 16384):
            return ok(al_sub((bytes_u32((tag | (al_wrap((((n & 127) | 128) << 8)) | al_wrap(((n >> 7) << 16)))))), 0, 3))
        else:
            return ok(bytes_u32((tag | (al_wrap((((n & 127) | 128) << 8)) | (al_wrap(((((n >> 7) & 127) | 128) << 16)) | al_wrap(((n >> 14) << 24)))))))
    else:
        return ok((acr_proto__encode_tag_raw(num, 0) + acr_proto__proto_encode_varint(n)))

# Encode a full 64-bit unsigned varint field with field number num.
def acr_proto__proto_field_varint_u64(num: int, v: AcrProto__ProtoU64) -> Result[str, str]:
    return acr_proto__tagged(num, 0, acr_proto__proto_encode_varint_u64(v))

# Encode a ZigZag sint64 field with field number num.
def acr_proto__proto_field_sint64(num: int, n: int) -> Result[str, str]:
    return acr_proto__tagged(num, 0, acr_proto__proto_encode_sint64(n))

# Encode a boolean field with field number num.
def acr_proto__proto_field_bool(num: int, b: bool) -> Result[str, str]:
    return acr_proto__tagged(num, 0, bytes_byte((1 if al_truthy(b) else 0)))

# Encode a fixed32/sfixed32 field with field number num.
def acr_proto__proto_field_fixed32(num: int, n: int) -> Result[str, str]:
    return acr_proto__tagged(num, 5, bytes_u32(acr_proto__u32(n)))

# Encode a fixed64/sfixed64 field from a 61-bit i64 with field number num.
def acr_proto__proto_field_fixed64(num: int, n: int) -> Result[str, str]:
    return acr_proto__tagged(num, 1, bytes_u64(n))

# Encode a full 64-bit fixed64 field from ProtoU64 with field number num.
def acr_proto__proto_field_fixed64_u64(num: int, v: AcrProto__ProtoU64) -> Result[str, str]:
    return acr_proto__tagged(num, 1, acr_proto__proto_encode_fixed64_u64(v))

# Encode a length-delimited bytes field, failing closed above the 16 MiB PB-MAX-LEN decode bound.
def acr_proto__proto_field_bytes(num: int, data: str) -> Result[str, str]:
    n = al_len(data)
    if (n > 16777216):
        return err("proto: length-delimited field exceeds 16 MiB bound")
    elif ((num < 1) or (num > 536870911)):
        return err("tag: field number out of valid range 1..536870911")
    else:
        return ok((acr_proto__encode_tag_raw(num, 2) + acr_proto__encode_varint_pos(n) + data))

# Return t iff b is a UTF-8 continuation byte (0x80..0xBF).
# local
def acr_proto__utf8_cont_p(b: int) -> bool:
    return (al_bool((b >= 128)) and al_bool((b <= 191)))

# Validate RFC 3629 UTF-8 bytes in s starting at pos (rejecting overlongs, surrogates, and > U+10FFFF).
# local
def acr_proto__valid_utf8_loop(s: str, pos: int, n: int) -> bool:
    if (pos >= n):
        return True
    else:
        b0 = al_at(s, pos)
        if (b0 < 128):
            return acr_proto__valid_utf8_loop(s, al_wrap((pos + 1)), n)
        elif ((b0 >= 194) and (b0 <= 223)):
            if ((al_wrap((pos + 1)) < n) and al_truthy(acr_proto__utf8_cont_p(al_at(s, al_wrap((pos + 1)))))):
                return acr_proto__valid_utf8_loop(s, al_wrap((pos + 2)), n)
            else:
                return None
        elif ((b0 >= 224) and (b0 <= 239)):
            if (al_wrap((pos + 2)) >= n):
                return None
            else:
                b1 = al_at(s, al_wrap((pos + 1)))
                b2 = al_at(s, al_wrap((pos + 2)))
                if (not al_truthy(acr_proto__utf8_cont_p(b2))):
                    return None
                elif al_num_eq(b0, 224):
                    if ((b1 >= 160) and (b1 <= 191)):
                        return acr_proto__valid_utf8_loop(s, al_wrap((pos + 3)), n)
                    else:
                        return None
                elif al_num_eq(b0, 237):
                    if ((b1 >= 128) and (b1 <= 159)):
                        return acr_proto__valid_utf8_loop(s, al_wrap((pos + 3)), n)
                    else:
                        return None
                elif al_truthy(acr_proto__utf8_cont_p(b1)):
                    return acr_proto__valid_utf8_loop(s, al_wrap((pos + 3)), n)
                else:
                    return None
        elif ((b0 >= 240) and (b0 <= 244)):
            if (al_wrap((pos + 3)) >= n):
                return None
            else:
                b1 = al_at(s, al_wrap((pos + 1)))
                b2 = al_at(s, al_wrap((pos + 2)))
                b3 = al_at(s, al_wrap((pos + 3)))
                if (not (al_truthy(acr_proto__utf8_cont_p(b2)) and al_truthy(acr_proto__utf8_cont_p(b3)))):
                    return None
                elif al_num_eq(b0, 240):
                    if ((b1 >= 144) and (b1 <= 191)):
                        return acr_proto__valid_utf8_loop(s, al_wrap((pos + 4)), n)
                    else:
                        return None
                elif al_num_eq(b0, 244):
                    if ((b1 >= 128) and (b1 <= 143)):
                        return acr_proto__valid_utf8_loop(s, al_wrap((pos + 4)), n)
                    else:
                        return None
                elif al_truthy(acr_proto__utf8_cont_p(b1)):
                    return acr_proto__valid_utf8_loop(s, al_wrap((pos + 4)), n)
                else:
                    return None
        else:
            return None

# Return t iff s is valid RFC 3629 UTF-8.
# local
def acr_proto__valid_utf8_p(s: str) -> bool:
    return acr_proto__valid_utf8_loop(s, 0, al_len(s))

# Encode a length-delimited UTF-8 string field with field number num, rejecting invalid UTF-8.
def acr_proto__proto_field_string(num: int, s: str) -> Result[str, str]:
    if (not al_truthy(acr_proto__valid_utf8_p(s))):
        return err("proto: string field contains invalid UTF-8")
    else:
        return acr_proto__proto_field_bytes(num, s)

# Encode an embedded length-delimited submessage with field number num.
def acr_proto__proto_field_submsg(num: int, msg_bytes: str) -> Result[str, str]:
    return acr_proto__proto_field_bytes(num, msg_bytes)

# Encode a list of ProtoField records into a flat chunk list for single-pass bytes-concat,
# verifying each field number and that wire-type matches the ProtoVal variant.
# local
def acr_proto__encode_fields_loop(fs: list[AcrProto__ProtoField], acc: list[str]) -> Result[str, str]:
    if (fs is None):
        return ok(bytes_concat(reverse(acc)))
    else:
        f = head(fs)
        num = acr_proto__protofield_num(f)
        wt = acr_proto__protofield_wire_type(f)
        if ((num < 1) or (num > 536870911)):
            return err("tag: field number out of valid range 1..536870911")
        else:
            match acr_proto__protofield_val(f):
                case AcrProto__PbVarint(u):
                    if al_num_eq(wt, 0):
                        return acr_proto__encode_fields_loop(tail(fs), cons(acr_proto__proto_encode_varint_u64(u), cons(acr_proto__encode_tag_raw(num, 0), acc)))
                    else:
                        return err("proto: ProtoField wire-type does not match PbVarint")
                case AcrProto__PbFixed64(u):
                    if al_num_eq(wt, 1):
                        return acr_proto__encode_fields_loop(tail(fs), cons(acr_proto__proto_encode_fixed64_u64(u), cons(acr_proto__encode_tag_raw(num, 1), acc)))
                    else:
                        return err("proto: ProtoField wire-type does not match PbFixed64")
                case AcrProto__PbBytes(bs):
                    blen = al_len(bs)
                    if (not al_num_eq(wt, 2)):
                        return err("proto: ProtoField wire-type does not match PbBytes")
                    elif (blen > 16777216):
                        return err("proto: length-delimited field exceeds 16 MiB bound")
                    else:
                        return acr_proto__encode_fields_loop(tail(fs), cons(bs, cons(acr_proto__encode_varint_pos(blen), cons(acr_proto__encode_tag_raw(num, 2), acc))))
                case AcrProto__PbFixed32(v):
                    if al_num_eq(wt, 5):
                        return acr_proto__encode_fields_loop(tail(fs), cons(bytes_u32(acr_proto__u32(v)), cons(acr_proto__encode_tag_raw(num, 5), acc)))
                    else:
                        return err("proto: ProtoField wire-type does not match PbFixed32")

# Encode a list of ProtoField records into Protobuf binary wire format, failing on an invalid tag.
def acr_proto__proto_encode_fields(fields: list[AcrProto__ProtoField]) -> Result[str, str]:
    return acr_proto__encode_fields_loop(fields, None)

# Encode a list of varints into packed payload bytes, failing fast on count or 16 MiB bounds.
# local
def acr_proto__pack_varints(xs: list[int], cnt: int, nbytes: int, acc: list[str]) -> Result[str, str]:
    if (xs is None):
        return ok(bytes_concat(reverse(acc)))
    elif (cnt >= 1048576):
        return err("packed: exceeds maximum element count")
    else:
        chunk = acr_proto__proto_encode_varint(head(xs))
        next_bytes = al_wrap((nbytes + al_len(chunk)))
        if (next_bytes > 16777216):
            return err("proto: length-delimited field exceeds 16 MiB bound")
        else:
            return acr_proto__pack_varints(tail(xs), al_wrap((cnt + 1)), next_bytes, cons(chunk, acc))

# Emit a packed field encoder body, validating the field number before eliding an empty payload.
# macro
def acr_proto__packed_field(num, xs, payload_expr):
    return [sym("match"), [sym("proto-encode-tag"), num, 2], [[sym("err"), sym("e")], [sym("err"), sym("e")]], [[sym("ok"), sym("tag")], [sym("if"), [sym("null"), xs], [sym("ok"), ""], [sym("match"), payload_expr, [[sym("err"), sym("e")], [sym("err"), sym("e")]], [[sym("ok"), sym("payload")], [sym("ok"), [sym("cat"), sym("tag"), [sym("encode-varint-pos"), [sym("len"), sym("payload")]], sym("payload")]]]]]]]

# Encode a packed repeated varint field with field number num (always validating num).
def acr_proto__proto_encode_packed_varint(num: int, xs: list[int]) -> Result[str, str]:
    return acr_proto__packed_field(num, xs, acr_proto__pack_varints(xs, 0, 0, None))

# Decode packed repeated varints from a length-delimited byte slice with 1-2 byte fast path.
# local
def acr_proto__unpack_varints(data: str, n: int, pos: int, count: int, acc: list[int]) -> Result[list[int], str]:
    if al_num_eq(pos, n):
        return ok(reverse(acc))
    elif (count >= 1048576):
        return err("packed: exceeds maximum element count")
    else:
        b0 = al_at(data, pos)
        if (b0 < 128):
            return acr_proto__unpack_varints(data, n, al_wrap((pos + 1)), al_wrap((count + 1)), cons(b0, acc))
        else:
            p1 = al_wrap((pos + 1))
            if (p1 >= n):
                return err("varint: truncated input")
            else:
                b1 = al_at(data, p1)
                if (b1 < 128):
                    return acr_proto__unpack_varints(data, n, al_wrap((pos + 2)), al_wrap((count + 1)), cons(((b0 & 127) | al_wrap((b1 << 7))), acc))
                else:
                    __xar_m = acr_proto__proto_decode_varint(data, pos)
                    if False:
                        return err(e)
                    elif False:
                        return acr_proto__unpack_varints(data, n, tail(p), al_wrap((count + 1)), cons(head(p), acc))
                    else:
                        return None

# Decode a packed repeated varint payload into a list of i64 values.
def acr_proto__proto_decode_packed_varint(data: str) -> Result[list[int], str]:
    if (al_len(data) > 16777216):
        return err("proto: length-delimited field exceeds 16 MiB bound")
    else:
        return acr_proto__unpack_varints(data, al_len(data), 0, 0, None)

# Encode a list of sint64 values into packed ZigZag varint bytes, failing fast on bounds.
# local
def acr_proto__pack_sint64s(xs: list[int], cnt: int, nbytes: int, acc: list[str]) -> Result[str, str]:
    if (xs is None):
        return ok(bytes_concat(reverse(acc)))
    elif (cnt >= 1048576):
        return err("packed: exceeds maximum element count")
    else:
        chunk = acr_proto__proto_encode_sint64(head(xs))
        next_bytes = al_wrap((nbytes + al_len(chunk)))
        if (next_bytes > 16777216):
            return err("proto: length-delimited field exceeds 16 MiB bound")
        else:
            return acr_proto__pack_sint64s(tail(xs), al_wrap((cnt + 1)), next_bytes, cons(chunk, acc))

# Encode a packed repeated sint64 field with field number num (always validating num).
def acr_proto__proto_encode_packed_sint64(num: int, xs: list[int]) -> Result[str, str]:
    return acr_proto__packed_field(num, xs, acr_proto__pack_sint64s(xs, 0, 0, None))

# Decode packed repeated sint64 values from a length-delimited byte slice.
# local
def acr_proto__unpack_sint64s(data: str, n: int, pos: int, count: int, acc: list[int]) -> Result[list[int], str]:
    if al_num_eq(pos, n):
        return ok(reverse(acc))
    elif (count >= 1048576):
        return err("packed: exceeds maximum element count")
    else:
        __xar_m = acr_proto__proto_decode_sint64(data, pos)
        if False:
            return err(e)
        elif False:
            return acr_proto__unpack_sint64s(data, n, tail(p), al_wrap((count + 1)), cons(head(p), acc))
        else:
            return None

# Decode a packed repeated sint64 payload into a list of i64 values.
def acr_proto__proto_decode_packed_sint64(data: str) -> Result[list[int], str]:
    if (al_len(data) > 16777216):
        return err("proto: length-delimited field exceeds 16 MiB bound")
    else:
        return acr_proto__unpack_sint64s(data, al_len(data), 0, 0, None)

# Encode a list of fixed32 values into packed 4-byte LE chunks, failing fast on bounds.
# local
def acr_proto__pack_fixed32s(xs: list[int], cnt: int, acc: list[str]) -> Result[str, str]:
    if (xs is None):
        return ok(bytes_concat(reverse(acc)))
    elif (cnt >= 1048576):
        return err("packed: exceeds maximum element count")
    else:
        return acr_proto__pack_fixed32s(tail(xs), al_wrap((cnt + 1)), cons(acr_proto__proto_encode_fixed32(head(xs)), acc))

# Encode a packed repeated fixed32 field with field number num (always validating num).
def acr_proto__proto_encode_packed_fixed32(num: int, xs: list[int]) -> Result[str, str]:
    return acr_proto__packed_field(num, xs, acr_proto__pack_fixed32s(xs, 0, None))

# Decode packed repeated fixed32 values from a length-delimited byte slice.
# local
def acr_proto__unpack_fixed32s(data: str, n: int, pos: int, count: int, acc: list[int]) -> Result[list[int], str]:
    if al_num_eq(pos, n):
        return ok(reverse(acc))
    elif (count >= 1048576):
        return err("packed: exceeds maximum element count")
    else:
        __xar_m = acr_proto__proto_decode_fixed32(data, pos)
        if False:
            return err(e)
        elif False:
            return acr_proto__unpack_fixed32s(data, n, tail(p), al_wrap((count + 1)), cons(head(p), acc))
        else:
            return None

# Decode a packed repeated fixed32 payload into a list of unsigned 32-bit i64 values.
def acr_proto__proto_decode_packed_fixed32(data: str) -> Result[list[int], str]:
    if (al_len(data) > 16777216):
        return err("proto: length-delimited field exceeds 16 MiB bound")
    elif (not al_num_eq((al_len(data) % 4), 0)):
        return err("packed fixed32: byte length is not a multiple of 4")
    else:
        return acr_proto__unpack_fixed32s(data, al_len(data), 0, 0, None)

# Encode a list of fixed64 values into packed 8-byte LE chunks, failing fast on bounds.
# local
def acr_proto__pack_fixed64s(xs: list[int], cnt: int, acc: list[str]) -> Result[str, str]:
    if (xs is None):
        return ok(bytes_concat(reverse(acc)))
    elif (cnt >= 1048576):
        return err("packed: exceeds maximum element count")
    else:
        return acr_proto__pack_fixed64s(tail(xs), al_wrap((cnt + 1)), cons(acr_proto__proto_encode_fixed64(head(xs)), acc))

# Encode a packed repeated fixed64 field with field number num (always validating num).
def acr_proto__proto_encode_packed_fixed64(num: int, xs: list[int]) -> Result[str, str]:
    return acr_proto__packed_field(num, xs, acr_proto__pack_fixed64s(xs, 0, None))

# Decode packed repeated fixed64 values from a length-delimited byte slice.
# local
def acr_proto__unpack_fixed64s(data: str, n: int, pos: int, count: int, acc: list[int]) -> Result[list[int], str]:
    if al_num_eq(pos, n):
        return ok(reverse(acc))
    elif (count >= 1048576):
        return err("packed: exceeds maximum element count")
    else:
        __xar_m = acr_proto__proto_decode_fixed64(data, pos)
        if False:
            return err(e)
        elif False:
            return acr_proto__unpack_fixed64s(data, n, tail(p), al_wrap((count + 1)), cons(head(p), acc))
        else:
            return None

# Decode a packed repeated fixed64 payload into a list of i64 values.
def acr_proto__proto_decode_packed_fixed64(data: str) -> Result[list[int], str]:
    if (al_len(data) > 16777216):
        return err("proto: length-delimited field exceeds 16 MiB bound")
    elif (not al_num_eq((al_len(data) % 8), 0)):
        return err("packed fixed64: byte length is not a multiple of 8")
    else:
        return acr_proto__unpack_fixed64s(data, al_len(data), 0, 0, None)

# Skip a single field value starting at pos given its decoded wire-type, returning next offset.
# Rejects negative or out-of-range offsets for every wire type before any arithmetic.
def acr_proto__proto_skip_field(buf: str, pos: int, wire_type: int) -> Result[int, str]:
    n = al_len(buf)
    if ((pos < 0) or (pos > n)):
        return err("skip: offset out of range")
    elif al_num_eq(wire_type, 0):
        __xar_m = acr_proto__proto_decode_varint_u64(buf, pos)
        if False:
            return err(e)
        elif False:
            return ok(tail(p))
        else:
            return None
    elif al_num_eq(wire_type, 1):
        if al_truthy(acr_proto__span_ok(pos, 8, n)):
            return ok(al_wrap((pos + 8)))
        else:
            return err("skip: truncated fixed64")
    elif al_num_eq(wire_type, 2):
        __xar_m = acr_proto__proto_decode_varint_u64(buf, pos)
        if False:
            return err(e)
        elif False:
            u = head(p)
            start = tail(p)
            if ((not al_num_eq(acr_proto__protou64_hi(u), 0)) or (acr_proto__protou64_lo(u) > 16777216)):
                return err("skip: length-delimited size exceeds 16 MiB bound")
            else:
                end = al_wrap((start + acr_proto__protou64_lo(u)))
                if (end > n):
                    return err("skip: truncated length-delimited field")
                else:
                    return ok(end)
        else:
            return None
    elif al_num_eq(wire_type, 5):
        if al_truthy(acr_proto__span_ok(pos, 4, n)):
            return ok(al_wrap((pos + 4)))
        else:
            return err("skip: truncated fixed32")
    else:
        return err("skip: unsupported wire type")

# Single decoded Protobuf field result returned to decode-msg-loop so the message decoder loop
# stays strictly self-tail-recursive (O(1) stack on Wasm32 --wasm-no-tail-call).
@dataclass(frozen=True)
class AcrProto__PbFieldOk:
    field: AcrProto__ProtoField
    next: int

@dataclass(frozen=True)
class AcrProto__PbFieldErr:
    err: str

AcrProto__PbFieldRes = AcrProto__PbFieldOk | AcrProto__PbFieldErr

# Decode one field value given validated field number and wire type, returning PbFieldRes.
# local
def acr_proto__decode_field_value(buf: str, n: int, pos: int, fnum: int, wtype: int) -> AcrProto__PbFieldRes:
    if al_num_eq(wtype, 0):
        if (pos >= n):
            return AcrProto__PbFieldErr("varint: truncated input")
        else:
            b0 = al_at(buf, pos)
            if (b0 < 128):
                return AcrProto__PbFieldOk(
                    acr_proto__make_protofield(fnum, 0, AcrProto__PbVarint(acr_proto__make_protou64(0, b0))),
                    al_wrap((pos + 1))
                )
            else:
                p1 = al_wrap((pos + 1))
                if (p1 >= n):
                    return AcrProto__PbFieldErr("varint: truncated input")
                else:
                    b1 = al_at(buf, p1)
                    if (b1 < 128):
                        return AcrProto__PbFieldOk(
                            acr_proto__make_protofield(
                                fnum,
                                0,
                                AcrProto__PbVarint(acr_proto__make_protou64(0, ((b0 & 127) | al_wrap((b1 << 7)))))
                            ),
                            al_wrap((pos + 2))
                        )
                    else:
                        __xar_m = acr_proto__proto_decode_varint_u64(buf, pos)
                        if False:
                            return AcrProto__PbFieldErr(e)
                        elif False:
                            return AcrProto__PbFieldOk(acr_proto__make_protofield(fnum, 0, AcrProto__PbVarint(head(p))), tail(p))
                        else:
                            return None
    elif al_num_eq(wtype, 1):
        if (not al_truthy(acr_proto__span_ok(pos, 8, n))):
            return AcrProto__PbFieldErr("fixed64: truncated input")
        else:
            lo = bytes_u32_at(buf, pos)
            hi = bytes_u32_at(buf, al_wrap((pos + 4)))
            return AcrProto__PbFieldOk(
                acr_proto__make_protofield(fnum, 1, AcrProto__PbFixed64(acr_proto__make_protou64(hi, lo))),
                al_wrap((pos + 8))
            )
    elif al_num_eq(wtype, 2):
        if (pos >= n):
            return AcrProto__PbFieldErr("varint: truncated input")
        else:
            b0 = al_at(buf, pos)
            if (b0 < 128):
                start = al_wrap((pos + 1))
                end = al_wrap((start + b0))
                if (end > n):
                    return AcrProto__PbFieldErr("proto: truncated length-delimited field")
                else:
                    return AcrProto__PbFieldOk(
                        acr_proto__make_protofield(fnum, 2, AcrProto__PbBytes(al_sub(buf, start, end))),
                        end
                    )
            else:
                __xar_m = acr_proto__proto_decode_varint_u64(buf, pos)
                if False:
                    return AcrProto__PbFieldErr(e)
                elif False:
                    u = head(p)
                    start = tail(p)
                    if ((not al_num_eq(acr_proto__protou64_hi(u), 0)) or (acr_proto__protou64_lo(u) > 16777216)):
                        return AcrProto__PbFieldErr("proto: length-delimited field exceeds 16 MiB bound")
                    else:
                        end = al_wrap((start + acr_proto__protou64_lo(u)))
                        if (end > n):
                            return AcrProto__PbFieldErr("proto: truncated length-delimited field")
                        else:
                            return AcrProto__PbFieldOk(
                                acr_proto__make_protofield(fnum, 2, AcrProto__PbBytes(al_sub(buf, start, end))),
                                end
                            )
                else:
                    return None
    elif al_num_eq(wtype, 5):
        if (not al_truthy(acr_proto__span_ok(pos, 4, n))):
            return AcrProto__PbFieldErr("fixed32: truncated input")
        else:
            return AcrProto__PbFieldOk(
                acr_proto__make_protofield(fnum, 5, AcrProto__PbFixed32(bytes_u32_at(buf, pos))),
                al_wrap((pos + 4))
            )
    else:
        return AcrProto__PbFieldErr("proto: unsupported wire type")

# Iteratively decode all fields in a Protobuf message buffer up to PB-MAX-FIELDS, fast-pathing
# single-byte tags (field numbers 1..15) while staying strictly self-tail-recursive
# (O(1) stack on Wasm32 --wasm-no-tail-call).
# local
def acr_proto__decode_msg_loop(buf: str, n: int, pos: int, count: int, acc: list[AcrProto__ProtoField]) -> Result[list[AcrProto__ProtoField], str]:
    if al_num_eq(pos, n):
        return ok(reverse(acc))
    elif (count >= 1048576):
        return err("proto: exceeds maximum field count")
    else:
        tb = al_at(buf, pos)
        if (tb < 128):
            fnum = (tb >> 3)
            wtype = (tb & 7)
            if (fnum < 1):
                return err("tag: field number out of valid range 1..536870911")
            elif (al_num_eq(wtype, 3) or al_num_eq(wtype, 4)):
                return err("tag: deprecated group wire types 3 and 4 are unsupported")
            elif ((not al_num_eq(wtype, 0)) and
                (not al_num_eq(wtype, 1)) and
                (not al_num_eq(wtype, 2)) and
                (not al_num_eq(wtype, 5))):
                return err("tag: invalid wire type")
            else:
                match acr_proto__decode_field_value(buf, n, al_wrap((pos + 1)), fnum, wtype):
                    case AcrProto__PbFieldErr(e):
                        return err(e)
                    case AcrProto__PbFieldOk(fld, nxt):
                        return acr_proto__decode_msg_loop(buf, n, nxt, al_wrap((count + 1)), cons(fld, acc))
        else:
            __xar_m = acr_proto__proto_decode_tag(buf, pos)
            if False:
                return err(e)
            elif False:
                match acr_proto__decode_field_value(buf, n, tail(tp), head(head(tp)), tail(head(tp))):
                    case AcrProto__PbFieldErr(e):
                        return err(e)
                    case AcrProto__PbFieldOk(fld, nxt):
                        return acr_proto__decode_msg_loop(buf, n, nxt, al_wrap((count + 1)), cons(fld, acc))
            else:
                return None

# Decode an embedded Protobuf submessage while enforcing the maximum recursion depth.
def acr_proto__proto_decode_submessage(buf: str, depth: int) -> Result[list[AcrProto__ProtoField], str]:
    if (depth < 0):
        return err("proto: negative recursion depth")
    elif (depth > 64):
        return err("proto: exceeds maximum nesting depth (64)")
    elif (al_len(buf) > 16777216):
        return err("proto: message exceeds 16 MiB bound")
    else:
        return acr_proto__decode_msg_loop(buf, al_len(buf), 0, 0, None)

# Decode a top-level Protobuf binary message into an ordered list of ProtoField records.
def acr_proto__proto_decode_message(buf: str) -> Result[list[AcrProto__ProtoField], str]:
    return acr_proto__proto_decode_submessage(buf, 0)

# Return the last field matching field number num (Proto3 singular last-wins semantics), or nil.
# local
def acr_proto__find_field_loop(fields: list[AcrProto__ProtoField], num: int, found: AcrProto__ProtoField | None) -> AcrProto__ProtoField | None:
    if (fields is None):
        return found
    else:
        f = head(fields)
        return acr_proto__find_field_loop(tail(fields), num, (f if al_num_eq(acr_proto__protofield_num(f), num) else found))

# Find the last ProtoField with field number num, or nil if absent.
def acr_proto__proto_find_field(fields: list[AcrProto__ProtoField], num: int) -> AcrProto__ProtoField | None:
    return acr_proto__find_field_loop(fields, num, None)

# Collect all ProtoFields matching field number num in wire order.
# local
def acr_proto__find_all_loop(fields: list[AcrProto__ProtoField], num: int, acc: list[AcrProto__ProtoField]) -> list[AcrProto__ProtoField]:
    if (fields is None):
        return reverse(acc)
    else:
        f = head(fields)
        return acr_proto__find_all_loop(tail(fields), num, (cons(f, acc) if al_num_eq(acr_proto__protofield_num(f), num) else acc))

# Return all ProtoFields with field number num in wire order.
def acr_proto__proto_find_all_fields(fields: list[AcrProto__ProtoField], num: int) -> list[AcrProto__ProtoField]:
    return acr_proto__find_all_loop(fields, num, None)

# Encode a gRPC 5-byte length-prefixed frame: compressed(1) + big-endian len(4) + payload.
def acr_proto__grpc_encode_frame(compressed: bool, payload: str) -> Result[str, str]:
    n = al_len(payload)
    if (n > 16777216):
        return err("grpc: payload exceeds 16 MiB bound")
    else:
        return ok((bytes_byte((1 if al_truthy(compressed) else 0)) + acr_proto__encode_u32_be(n) + payload))

# Decode one gRPC 5-byte frame starting at pos, returning (Ok (cons GrpcFrame next-pos)).
def acr_proto__grpc_decode_frame_at(buf: str, pos: int) -> Result[tuple[AcrProto__GrpcFrame, int], str]:
    n = al_len(buf)
    if (pos < 0):
        return err("grpc: negative offset")
    elif (not al_truthy(acr_proto__span_ok(pos, 5, n))):
        return err("incomplete: gRPC 5-byte header truncated")
    else:
        cflag = al_at(buf, pos)
        plen = acr_proto__decode_u32_be(buf, al_wrap((pos + 1)))
        if ((not al_num_eq(cflag, 0)) and (not al_num_eq(cflag, 1))):
            return err("grpc: invalid compressed flag (must be 0 or 1)")
        elif (plen > 16777216):
            return err("grpc: frame length exceeds 16 MiB bound")
        elif (plen > al_wrap((n - al_wrap((pos + 5))))):
            return err("incomplete: gRPC payload truncated")
        else:
            start = al_wrap((pos + 5))
            end = al_wrap((start + plen))
            return ok(cons(acr_proto__make_grpcframe(al_bool(al_num_eq(cflag, 1)), al_sub(buf, start, end)), end))

# Decode a single complete gRPC frame from buf, failing if trailing bytes remain.
def acr_proto__grpc_decode_frame(buf: str) -> Result[AcrProto__GrpcFrame, str]:
    __xar_m = acr_proto__grpc_decode_frame_at(buf, 0)
    if False:
        return err(e)
    elif False:
        if (not al_num_eq(tail(p), al_len(buf))):
            return err("grpc: trailing bytes after frame")
        else:
            return ok(head(p))
    else:
        return None

# Decode a sequence of concatenated gRPC frames from a stream buffer.
# local
def acr_proto__grpc_decode_stream_loop(buf: str, n: int, pos: int, count: int, acc: list[AcrProto__GrpcFrame]) -> Result[list[AcrProto__GrpcFrame], str]:
    if al_num_eq(pos, n):
        return ok(reverse(acc))
    elif (count >= 1048576):
        return err("grpc: exceeds maximum frame count")
    else:
        __xar_m = acr_proto__grpc_decode_frame_at(buf, pos)
        if False:
            return err(e)
        elif False:
            return acr_proto__grpc_decode_stream_loop(buf, n, tail(p), al_wrap((count + 1)), cons(head(p), acc))
        else:
            return None

# Decode all gRPC 5-byte length-prefixed frames from buf, failing closed on any truncation.
def acr_proto__grpc_decode_stream(buf: str) -> Result[list[AcrProto__GrpcFrame], str]:
    return acr_proto__grpc_decode_stream_loop(buf, al_len(buf), 0, 0, None)

