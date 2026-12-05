// [Alien pure view (js) | 83 fns, 4 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_proto

// export: pb-wire-varint, pb-wire-i64, pb-wire-len, pb-wire-i32, pb-max-varint-bytes, pb-max-depth, pb-max-len, pb-max-fields, pb-max-field-num, protou64, make-protou64, protou64-p, protou64-hi, protou64-lo, protoval, pbvarint, pbfixed64, pbbytes, pbfixed32, protofield, make-protofield, protofield-p, protofield-num, protofield-wire-type, protofield-val, grpcframe, make-grpcframe, grpcframe-p, grpcframe-compressed, grpcframe-payload, proto-i64-to-u64, proto-u64-to-i64, proto-encode-varint-u64, proto-decode-varint-u64, proto-encode-varint, proto-decode-varint, proto-zigzag-encode-u64, proto-zigzag-decode-u64, proto-encode-sint64, proto-decode-sint64, proto-encode-fixed32, proto-decode-fixed32, proto-encode-sfixed32, proto-decode-sfixed32, proto-encode-fixed64-u64, proto-decode-fixed64-u64, proto-encode-fixed64, proto-decode-fixed64, proto-encode-tag, proto-decode-tag, proto-field-varint, proto-field-varint-u64, proto-field-sint64, proto-field-bool, proto-field-fixed32, proto-field-fixed64, proto-field-fixed64-u64, proto-field-bytes, proto-field-string, proto-field-submsg, proto-concat, proto-encode-fields, proto-encode-packed-varint, proto-decode-packed-varint, proto-encode-packed-sint64, proto-decode-packed-sint64, proto-encode-packed-fixed32, proto-decode-packed-fixed32, proto-encode-packed-fixed64, proto-decode-packed-fixed64, proto-skip-field, proto-decode-message, proto-decode-submessage, proto-find-field, proto-find-all-fields, grpc-encode-frame, grpc-decode-frame-at, grpc-decode-frame, grpc-decode-stream

// import result

/** Protobuf wire type 0: varint (int32, int64, uint32, uint64, sint32, sint64, bool, enum). */
/** @returns {bigint} */
function acr_proto__pbWireVarint() {
  return 0n;
}

/** Protobuf wire type 1: 64-bit little-endian (fixed64, sfixed64, double). */
/** @returns {bigint} */
function acr_proto__pbWireI64() {
  return 1n;
}

/** Protobuf wire type 2: length-delimited (string, bytes, embedded messages, packed repeated). */
/** @returns {bigint} */
function acr_proto__pbWireLen() {
  return 2n;
}

/** Protobuf wire type 5: 32-bit little-endian (fixed32, sfixed32, float). */
/** @returns {bigint} */
function acr_proto__pbWireI32() {
  return 5n;
}

/** Maximum encoded bytes for a 64-bit unsigned varint (ceil(64/7) = 10). */
/** @returns {bigint} */
function acr_proto__pbMaxVarintBytes() {
  return 10n;
}

/** Maximum nested submessage recursion depth permitted during decoding. */
/** @returns {bigint} */
function acr_proto__pbMaxDepth() {
  return 64n;
}

/** Maximum length-delimited payload or gRPC frame payload size (16 MiB). */
/** @returns {bigint} */
function acr_proto__pbMaxLen() {
  return 16777216n;
}

/** Maximum fields per decoded message, elements per packed field, and frames per gRPC stream. */
/** @returns {bigint} */
function acr_proto__pbMaxFields() {
  return 1048576n;
}

/** Maximum valid Protobuf field number (2^29 - 1). */
/** @returns {bigint} */
function acr_proto__pbMaxFieldNum() {
  return 536870911n;
}

/** Full 64-bit unsigned integer represented as two unsigned 32-bit fixnum halves. */
class AcrProto__ProtoU64 {
  constructor(hi, lo) {
    this.hi = hi;
    this.lo = lo;
    Object.freeze(this);
  }
}

/** Decoded Protobuf wire value tagged by wire representation. */
/** @typedef {{ tag: "AcrProto__PbVarint", val: AcrProto__ProtoU64 } | { tag: "AcrProto__PbFixed64", val: AcrProto__ProtoU64 } | { tag: "AcrProto__PbBytes", val: string } | { tag: "AcrProto__PbFixed32", val: bigint }} AcrProto__ProtoVal */
/** @param {AcrProto__ProtoU64} val @returns {AcrProto__ProtoVal} */
function AcrProto__PbVarint(val) { return { tag: "AcrProto__PbVarint", val }; }
/** @param {AcrProto__ProtoU64} val @returns {AcrProto__ProtoVal} */
function AcrProto__PbFixed64(val) { return { tag: "AcrProto__PbFixed64", val }; }
/** @param {string} val @returns {AcrProto__ProtoVal} */
function AcrProto__PbBytes(val) { return { tag: "AcrProto__PbBytes", val }; }
/** @param {bigint} val @returns {AcrProto__ProtoVal} */
function AcrProto__PbFixed32(val) { return { tag: "AcrProto__PbFixed32", val }; }

/** Single decoded Protobuf field pairing field number, wire type, and wire value. */
class AcrProto__ProtoField {
  constructor(num, wireType, val) {
    this.num = num;
    this.wireType = wireType;
    this.val = val;
    Object.freeze(this);
  }
}

/** Decoded gRPC 5-byte length-prefixed frame with compression flag and raw payload. */
class AcrProto__GrpcFrame {
  constructor(compressed, payload) {
    this.compressed = compressed;
    this.payload = payload;
    Object.freeze(this);
  }
}

/** Mask an integer to its unsigned 32-bit representation (0 .. 4294967295). */
// local
/** @param {bigint} x @returns {bigint} */
function acr_proto__u32(x) {
  return (x & 4294967295n);
}

/** Encode an unsigned 32-bit integer as 4 big-endian bytes. */
// local
/** @param {bigint} v @returns {string} */
function acr_proto__encodeU32Be(v) {
  return bytesConcat(
    [
      bytesByte(((v >> 24n) & 255n)),
      bytesByte(((v >> 16n) & 255n)),
      bytesByte(((v >> 8n) & 255n)),
      bytesByte((v & 255n))
    ]
  );
}

/** Decode an unsigned 32-bit big-endian integer starting at pos (caller ensures pos+4 <= len). */
// local
/** @param {string} s @param {bigint} pos @returns {bigint} */
function acr_proto__decodeU32Be(s, pos) {
  return (al_wrap((al_at(s, pos) << 24n)) | (al_wrap((al_at(s, al_wrap((pos + 1n))) << 16n)) | (al_wrap((al_at(s, al_wrap((pos + 2n))) << 8n)) | al_at(s, al_wrap((pos + 3n))))));
}

/** Decode an unsigned 32-bit little-endian integer starting at pos (caller ensures pos+4 <= len). */
// local
/** @param {string} s @param {bigint} pos @returns {bigint} */
function acr_proto__decodeU32Le(s, pos) {
  return (al_at(s, pos) | (al_wrap((al_at(s, al_wrap((pos + 1n))) << 8n)) | (al_wrap((al_at(s, al_wrap((pos + 2n))) << 16n)) | al_wrap((al_at(s, al_wrap((pos + 3n))) << 24n)))));
}

/** Convert a signed 61-bit Alien i64 into a full 64-bit two's-complement ProtoU64. */
/** @param {bigint} n @returns {AcrProto__ProtoU64} */
function acr_proto__protoI64ToU64(n) {
  return acr_proto__makeProtou64(acr_proto__u32((n >> 32n)), acr_proto__u32(n));
}

/** Convert a 64-bit two's-complement ProtoU64 into a signed 61-bit Alien i64, failing if out of range. */
/** @param {AcrProto__ProtoU64} v @returns {Result<bigint, string>} */
function acr_proto__protoU64ToI64(v) {
  const hi = acr_proto__u32(acr_proto__protou64Hi(v));
  const lo = acr_proto__u32(acr_proto__protou64Lo(v));
  if ((hi < 268435456n)) {
    return ok((al_wrap((hi << 32n)) | lo));
  } else if ((hi >= 4026531840n)) {
    const signedHi = al_wrap((hi - 4294967296n));
    return ok(al_wrap((al_wrap((signedHi << 32n)) + lo)));
  } else {
    return err("varint: value outside signed 61-bit i64 range");
  }
}

/** Shift a 64-bit unsigned (hi, lo) right logically by 7 bits. */
// local
/** @param {bigint} hi @param {bigint} lo @returns {AcrProto__ProtoU64} */
function acr_proto__u64Shr7(hi, lo) {
  const newLo = acr_proto__u32(((lo >> 7n) | al_wrap(((hi & 127n) << 25n))));
  const newHi = (hi >> 7n);
  return acr_proto__makeProtou64(newHi, newLo);
}

/** Encode a 64-bit unsigned (hi, lo) into reversed base-128 varint byte chunks. */
// local
/** @param {bigint} hi @param {bigint} lo @param {readonly string[]} acc @returns {string} */
function acr_proto__encodeVarintU64Loop(hi, lo, acc) {
  const chunk = (lo & 127n);
  const next = acr_proto__u64Shr7(hi, lo);
  const nhi = acr_proto__protou64Hi(next);
  const nlo = acr_proto__protou64Lo(next);
  if (((nhi === 0n) && (nlo === 0n))) {
    return bytesConcat(reverse(cons(bytesByte(chunk), acc)));
  } else {
    return acr_proto__encodeVarintU64Loop(nhi, nlo, cons(bytesByte((chunk | 128n)), acc));
  }
}

/** Encode a full 64-bit ProtoU64 as a canonical Protobuf base-128 varint (1 to 10 bytes). */
/** @param {AcrProto__ProtoU64} v @returns {string} */
function acr_proto__protoEncodeVarintU64(v) {
  return acr_proto__encodeVarintU64Loop(acr_proto__u32(acr_proto__protou64Hi(v)), acr_proto__u32(acr_proto__protou64Lo(v)), null);
}

/** Decode a base-128 varint into ProtoU64, enforcing the 10-byte and 64-bit overflow bounds. */
// local
/** @param {string} buf @param {bigint} n @param {bigint} pos @param {bigint} idx @param {bigint} hi @param {bigint} lo @returns {Result<[AcrProto__ProtoU64, bigint], string>} */
function acr_proto__decodeVarintU64Loop(buf, n, pos, idx, hi, lo) {
  if ((pos >= n)) {
    return err("varint: truncated input");
  } else if ((idx >= 10n)) {
    return err("varint: exceeds 10-byte 64-bit limit");
  } else {
    const b = al_at(buf, pos);
    const payload = (b & 127n);
    const cont = al_bool((!((b & 128n) === 0n)));
    if (((idx === 9n) && (payload > 1n))) {
      return err("varint: 10th byte overflows 64-bit unsigned range");
    } else {
      const shift = al_wrap((idx * 7n));
      const newLo = ((shift < 32n) ? acr_proto__u32((lo | al_wrap((payload << (shift & 63n))))) : lo);
      const newHi = ((shift >= 32n) ? acr_proto__u32((hi | al_wrap((payload << (al_wrap((shift - 32n)) & 63n))))) : ((al_wrap((shift + 7n)) > 32n) ? acr_proto__u32((hi | (payload >> (al_wrap((32n - shift)) & 63n)))) : hi));
      if (al_truthy(cont)) {
        return acr_proto__decodeVarintU64Loop(buf, n, al_wrap((pos + 1n)), al_wrap((idx + 1n)), newHi, newLo);
      } else {
        return ok(cons(acr_proto__makeProtou64(newHi, newLo), al_wrap((pos + 1n))));
      }
    }
  }
}

/** Decode a Protobuf base-128 varint starting at pos into (Ok (cons ProtoU64 next-pos)). */
/** @param {string} buf @param {bigint} pos @returns {Result<[AcrProto__ProtoU64, bigint], string>} */
function acr_proto__protoDecodeVarintU64(buf, pos) {
  if ((pos < 0n)) {
    return err("varint: negative offset");
  } else {
    return acr_proto__decodeVarintU64Loop(buf, al_len(buf), pos, 0n, 0n, 0n);
  }
}

/** Encode a signed 61-bit i64 as a Protobuf varint (negative values use 10-byte two's complement). */
/** @param {bigint} n @returns {string} */
function acr_proto__protoEncodeVarint(n) {
  return acr_proto__protoEncodeVarintU64(acr_proto__protoI64ToU64(n));
}

/** Decode a Protobuf varint starting at pos into a signed 61-bit i64. */
/** @param {string} buf @param {bigint} pos @returns {Result<[bigint, bigint], string>} */
function acr_proto__protoDecodeVarint(buf, pos) {
  const __xar_m = acr_proto__protoDecodeVarintU64(buf, pos);
  if (false) {
    return err(e);
  }
  if (false) {
    const __xar_m_2 = acr_proto__protoU64ToI64(head(p));
    if (false) {
      return err(e);
    }
    if (false) {
      return ok(cons(v, tail(p)));
    }
    return null;
  }
  return null;
}

/** Apply Protobuf 64-bit ZigZag encoding to a two's-complement signed ProtoU64. */
/** @param {AcrProto__ProtoU64} v @returns {AcrProto__ProtoU64} */
function acr_proto__protoZigzagEncodeU64(v) {
  const hi = acr_proto__u32(acr_proto__protou64Hi(v));
  const lo = acr_proto__u32(acr_proto__protou64Lo(v));
  const sign = ((hi >= 2147483648n) ? 4294967295n : 0n);
  const shHi = acr_proto__u32((al_wrap((hi << 1n)) | (lo >> 31n)));
  const shLo = acr_proto__u32(al_wrap((lo << 1n)));
  return acr_proto__makeProtou64((shHi ^ sign), (shLo ^ sign));
}

/** Reverse Protobuf 64-bit ZigZag encoding back to a two's-complement signed ProtoU64. */
/** @param {AcrProto__ProtoU64} v @returns {AcrProto__ProtoU64} */
function acr_proto__protoZigzagDecodeU64(v) {
  const hi = acr_proto__u32(acr_proto__protou64Hi(v));
  const lo = acr_proto__u32(acr_proto__protou64Lo(v));
  const mask = (((lo & 1n) === 1n) ? 4294967295n : 0n);
  const urHi = (hi >> 1n);
  const urLo = acr_proto__u32(((lo >> 1n) | al_wrap(((hi & 1n) << 31n))));
  return acr_proto__makeProtou64((urHi ^ mask), (urLo ^ mask));
}

/** Encode a signed 61-bit integer using Protobuf sint64 ZigZag varint encoding. */
/** @param {bigint} n @returns {string} */
function acr_proto__protoEncodeSint64(n) {
  return acr_proto__protoEncodeVarintU64(acr_proto__protoZigzagEncodeU64(acr_proto__protoI64ToU64(n)));
}

/** Decode a Protobuf sint64 ZigZag varint starting at pos into a signed 61-bit i64. */
/** @param {string} buf @param {bigint} pos @returns {Result<[bigint, bigint], string>} */
function acr_proto__protoDecodeSint64(buf, pos) {
  const __xar_m = acr_proto__protoDecodeVarintU64(buf, pos);
  if (false) {
    return err(e);
  }
  if (false) {
    const __xar_m_2 = acr_proto__protoU64ToI64(acr_proto__protoZigzagDecodeU64(head(p)));
    if (false) {
      return err(e);
    }
    if (false) {
      return ok(cons(v, tail(p)));
    }
    return null;
  }
  return null;
}

/** Encode the low 32 bits of v as 4 little-endian bytes (Protobuf fixed32). */
/** @param {bigint} v @returns {string} */
function acr_proto__protoEncodeFixed32(v) {
  return bytesU32(acr_proto__u32(v));
}

/**
 * Return t iff [pos, pos+width) lies inside a buffer of n bytes, written as `pos > n - width`
 * so an extreme pos can never wrap the 61-bit fixnum sum past the bound.
 */
// local
/** @param {bigint} pos @param {bigint} width @param {bigint} n @returns {boolean} */
function acr_proto__spanOk(pos, width, n) {
  return (al_bool((pos >= 0n)) && (al_bool((n >= width)) && al_bool((pos <= al_wrap((n - width))))));
}

/** Decode an unsigned 32-bit little-endian integer starting at pos. */
/** @param {string} buf @param {bigint} pos @returns {Result<[bigint, bigint], string>} */
function acr_proto__protoDecodeFixed32(buf, pos) {
  if ((!(al_truthy(acr_proto__spanOk(pos, 4n, al_len(buf)))))) {
    return err("fixed32: truncated input");
  } else {
    return ok(cons(acr_proto__decodeU32Le(buf, pos), al_wrap((pos + 4n))));
  }
}

/** Encode a signed 32-bit integer as 4 little-endian bytes (Protobuf sfixed32). */
/** @param {bigint} v @returns {string} */
function acr_proto__protoEncodeSfixed32(v) {
  return bytesU32(acr_proto__u32(v));
}

/** Decode a signed 32-bit little-endian integer starting at pos. */
/** @param {string} buf @param {bigint} pos @returns {Result<[bigint, bigint], string>} */
function acr_proto__protoDecodeSfixed32(buf, pos) {
  const __xar_m = acr_proto__protoDecodeFixed32(buf, pos);
  if (false) {
    return err(e);
  }
  if (false) {
    const u = head(p);
    return ok(cons(((u >= 2147483648n) ? al_wrap((u - 4294967296n)) : u), tail(p)));
  }
  return null;
}

/** Encode a full 64-bit ProtoU64 as 8 little-endian bytes (Protobuf fixed64). */
/** @param {AcrProto__ProtoU64} v @returns {string} */
function acr_proto__protoEncodeFixed64U64(v) {
  return (bytesU32(acr_proto__u32(acr_proto__protou64Lo(v))) + bytesU32(acr_proto__u32(acr_proto__protou64Hi(v))));
}

/** Decode 8 little-endian bytes starting at pos into a full 64-bit ProtoU64. */
/** @param {string} buf @param {bigint} pos @returns {Result<[AcrProto__ProtoU64, bigint], string>} */
function acr_proto__protoDecodeFixed64U64(buf, pos) {
  if ((!(al_truthy(acr_proto__spanOk(pos, 8n, al_len(buf)))))) {
    return err("fixed64: truncated input");
  } else {
    const lo = acr_proto__decodeU32Le(buf, pos);
    const hi = acr_proto__decodeU32Le(buf, al_wrap((pos + 4n)));
    return ok(cons(acr_proto__makeProtou64(hi, lo), al_wrap((pos + 8n))));
  }
}

/** Encode a signed 61-bit i64 as 8 little-endian bytes (Protobuf fixed64/sfixed64). */
/** @param {bigint} v @returns {string} */
function acr_proto__protoEncodeFixed64(v) {
  return acr_proto__protoEncodeFixed64U64(acr_proto__protoI64ToU64(v));
}

/** Decode 8 little-endian bytes starting at pos into a signed 61-bit i64. */
/** @param {string} buf @param {bigint} pos @returns {Result<[bigint, bigint], string>} */
function acr_proto__protoDecodeFixed64(buf, pos) {
  const __xar_m = acr_proto__protoDecodeFixed64U64(buf, pos);
  if (false) {
    return err(e);
  }
  if (false) {
    const __xar_m_2 = acr_proto__protoU64ToI64(head(p));
    if (false) {
      return err(e);
    }
    if (false) {
      return ok(cons(v, tail(p)));
    }
    return null;
  }
  return null;
}

/**
 * Encode a Protobuf field tag `(field-num << 3) | wire-type` as a varint, failing closed on a field
 * number outside 1..PB-MAX-FIELD-NUM or a wire type other than 0, 1, 2, or 5 (groups are unsupported).
 */
/** @param {bigint} fieldNum @param {bigint} wireType @returns {Result<string, string>} */
function acr_proto__protoEncodeTag(fieldNum, wireType) {
  if (((fieldNum < 1n) || (fieldNum > 536870911n))) {
    return err("tag: field number out of valid range 1..536870911");
  } else if ((!((wireType === 0n) || (wireType === 1n) || (wireType === 2n) || (wireType === 5n)))) {
    return err("tag: wire type must be 0, 1, 2, or 5");
  } else {
    return ok(acr_proto__protoEncodeVarint((al_wrap((fieldNum << 3n)) | wireType)));
  }
}

/** Prefix an encoded field value with a validated tag, propagating any tag error. */
// local
/** @param {bigint} num @param {bigint} wireType @param {string} payload @returns {Result<string, string>} */
function acr_proto__tagged(num, wireType, payload) {
  const __xar_m = acr_proto__protoEncodeTag(num, wireType);
  if (false) {
    return err(e);
  }
  if (false) {
    return ok((tag + payload));
  }
  return null;
}

/** Concatenate encoded field parts in order, returning the first error if any part failed. */
// local
/** @param {readonly Result<string, string>[]} parts @param {readonly string[]} acc @returns {Result<string, string>} */
function acr_proto__concatLoop(parts, acc) {
  if ((parts === null)) {
    return ok(bytesConcat(reverse(acc)));
  } else {
    const __xar_m = head(parts);
    if (false) {
      return err(e);
    }
    if (false) {
      return acr_proto__concatLoop(tail(parts), cons(s, acc));
    }
    return null;
  }
}

/** Join a list of fallible field encodings into one message, failing closed on the first error. */
/** @param {readonly Result<string, string>[]} parts @returns {Result<string, string>} */
function acr_proto__protoConcat(parts) {
  return acr_proto__concatLoop(parts, null);
}

/** Decode a Protobuf field tag starting at pos, validating field number and wire type. */
/** @param {string} buf @param {bigint} pos @returns {Result<[[bigint, bigint], bigint], string>} */
function acr_proto__protoDecodeTag(buf, pos) {
  const __xar_m = acr_proto__protoDecodeVarintU64(buf, pos);
  if (false) {
    return err(e);
  }
  if (false) {
    const u = head(p);
    const hi = acr_proto__protou64Hi(u);
    const lo = acr_proto__protou64Lo(u);
    if ((!(hi === 0n))) {
      return err("tag: field number exceeds 32-bit tag range");
    } else {
      const fnum = (lo >> 3n);
      const wtype = (lo & 7n);
      if (((fnum < 1n) || (fnum > 536870911n))) {
        return err("tag: field number out of valid range 1..536870911");
      } else if (((wtype === 3n) || (wtype === 4n))) {
        return err("tag: deprecated group wire types 3 and 4 are unsupported");
      } else if (((!(wtype === 0n)) && (!(wtype === 1n)) && (!(wtype === 2n)) && (!(wtype === 5n)))) {
        return err("tag: invalid wire type");
      } else {
        return ok(cons(cons(fnum, wtype), tail(p)));
      }
    }
  }
  return null;
}

/** Encode a varint field (int32/int64/uint32/uint64/enum) with field number num. */
/** @param {bigint} num @param {bigint} n @returns {Result<string, string>} */
function acr_proto__protoFieldVarint(num, n) {
  return acr_proto__tagged(num, 0n, acr_proto__protoEncodeVarint(n));
}

/** Encode a full 64-bit unsigned varint field with field number num. */
/** @param {bigint} num @param {AcrProto__ProtoU64} v @returns {Result<string, string>} */
function acr_proto__protoFieldVarintU64(num, v) {
  return acr_proto__tagged(num, 0n, acr_proto__protoEncodeVarintU64(v));
}

/** Encode a ZigZag sint64 field with field number num. */
/** @param {bigint} num @param {bigint} n @returns {Result<string, string>} */
function acr_proto__protoFieldSint64(num, n) {
  return acr_proto__tagged(num, 0n, acr_proto__protoEncodeSint64(n));
}

/** Encode a boolean field with field number num. */
/** @param {bigint} num @param {boolean} b @returns {Result<string, string>} */
function acr_proto__protoFieldBool(num, b) {
  return acr_proto__tagged(num, 0n, acr_proto__protoEncodeVarint((al_truthy(b) ? 1n : 0n)));
}

/** Encode a fixed32/sfixed32 field with field number num. */
/** @param {bigint} num @param {bigint} n @returns {Result<string, string>} */
function acr_proto__protoFieldFixed32(num, n) {
  return acr_proto__tagged(num, 5n, acr_proto__protoEncodeFixed32(n));
}

/** Encode a fixed64/sfixed64 field from a 61-bit i64 with field number num. */
/** @param {bigint} num @param {bigint} n @returns {Result<string, string>} */
function acr_proto__protoFieldFixed64(num, n) {
  return acr_proto__tagged(num, 1n, acr_proto__protoEncodeFixed64(n));
}

/** Encode a full 64-bit fixed64 field from ProtoU64 with field number num. */
/** @param {bigint} num @param {AcrProto__ProtoU64} v @returns {Result<string, string>} */
function acr_proto__protoFieldFixed64U64(num, v) {
  return acr_proto__tagged(num, 1n, acr_proto__protoEncodeFixed64U64(v));
}

/** Encode a length-delimited bytes field, failing closed above the 16 MiB PB-MAX-LEN decode bound. */
/** @param {bigint} num @param {string} data @returns {Result<string, string>} */
function acr_proto__protoFieldBytes(num, data) {
  if ((al_len(data) > 16777216n)) {
    return err("proto: length-delimited field exceeds 16 MiB bound");
  } else {
    return acr_proto__tagged(num, 2n, (acr_proto__protoEncodeVarint(al_len(data)) + data));
  }
}

/** Encode a length-delimited UTF-8 string field with field number num. */
/** @param {bigint} num @param {string} s @returns {Result<string, string>} */
function acr_proto__protoFieldString(num, s) {
  return acr_proto__protoFieldBytes(num, s);
}

/** Encode an embedded length-delimited submessage with field number num. */
/** @param {bigint} num @param {string} msgBytes @returns {Result<string, string>} */
function acr_proto__protoFieldSubmsg(num, msgBytes) {
  return acr_proto__protoFieldBytes(num, msgBytes);
}

/** Encode a single ProtoField record back to Protobuf wire bytes. */
// local
/** @param {AcrProto__ProtoField} f @returns {Result<string, string>} */
function acr_proto__encodeOneField(f) {
  const num = acr_proto__protofieldNum(f);
  const __xar_m = acr_proto__protofieldVal(f);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrProto__PbVarint")) {
    const u = __xar_m.val;
    return acr_proto__protoFieldVarintU64(num, u);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrProto__PbFixed64")) {
    const u = __xar_m.val;
    return acr_proto__protoFieldFixed64U64(num, u);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrProto__PbBytes")) {
    const bs = __xar_m.val;
    return acr_proto__protoFieldBytes(num, bs);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrProto__PbFixed32")) {
    const v = __xar_m.val;
    return acr_proto__protoFieldFixed32(num, v);
  }
  return null;
}

/** Encode a list of ProtoField records into a concatenated Protobuf message byte string. */
// local
/** @param {readonly AcrProto__ProtoField[]} fs @param {readonly string[]} acc @returns {Result<string, string>} */
function acr_proto__encodeFieldsLoop(fs, acc) {
  if ((fs === null)) {
    return ok(bytesConcat(reverse(acc)));
  } else {
    const __xar_m = acr_proto__encodeOneField(head(fs));
    if (false) {
      return err(e);
    }
    if (false) {
      return acr_proto__encodeFieldsLoop(tail(fs), cons(s, acc));
    }
    return null;
  }
}

/** Encode a list of ProtoField records into Protobuf binary wire format, failing on an invalid tag. */
/** @param {readonly AcrProto__ProtoField[]} fields @returns {Result<string, string>} */
function acr_proto__protoEncodeFields(fields) {
  return acr_proto__encodeFieldsLoop(fields, null);
}

/** Encode a list of varints into packed payload bytes. */
// local
/** @param {readonly bigint[]} xs @param {readonly string[]} acc @returns {string} */
function acr_proto__packVarints(xs, acc) {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return acr_proto__packVarints(tail(xs), cons(acr_proto__protoEncodeVarint(head(xs)), acc));
  }
}

/** Encode a packed repeated varint field with field number num. */
/** @param {bigint} num @param {readonly bigint[]} xs @returns {Result<string, string>} */
function acr_proto__protoEncodePackedVarint(num, xs) {
  if ((xs === null)) {
    return ok("");
  } else {
    return acr_proto__protoFieldBytes(num, acr_proto__packVarints(xs, null));
  }
}

/** Decode packed repeated varints from a length-delimited byte slice. */
// local
/** @param {string} data @param {bigint} n @param {bigint} pos @param {bigint} count @param {readonly bigint[]} acc @returns {Result<readonly bigint[], string>} */
function acr_proto__unpackVarints(data, n, pos, count, acc) {
  if ((pos === n)) {
    return ok(reverse(acc));
  } else if ((count >= 1048576n)) {
    return err("packed: exceeds maximum element count");
  } else {
    const __xar_m = acr_proto__protoDecodeVarint(data, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      return acr_proto__unpackVarints(data, n, tail(p), al_wrap((count + 1n)), cons(head(p), acc));
    }
    return null;
  }
}

/** Decode a packed repeated varint payload into a list of i64 values. */
/** @param {string} data @returns {Result<readonly bigint[], string>} */
function acr_proto__protoDecodePackedVarint(data) {
  return acr_proto__unpackVarints(data, al_len(data), 0n, 0n, null);
}

/** Encode a list of sint64 values into packed ZigZag varint bytes. */
// local
/** @param {readonly bigint[]} xs @param {readonly string[]} acc @returns {string} */
function acr_proto__packSint64s(xs, acc) {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return acr_proto__packSint64s(tail(xs), cons(acr_proto__protoEncodeSint64(head(xs)), acc));
  }
}

/** Encode a packed repeated sint64 field with field number num. */
/** @param {bigint} num @param {readonly bigint[]} xs @returns {Result<string, string>} */
function acr_proto__protoEncodePackedSint64(num, xs) {
  if ((xs === null)) {
    return ok("");
  } else {
    return acr_proto__protoFieldBytes(num, acr_proto__packSint64s(xs, null));
  }
}

/** Decode packed repeated sint64 values from a length-delimited byte slice. */
// local
/** @param {string} data @param {bigint} n @param {bigint} pos @param {bigint} count @param {readonly bigint[]} acc @returns {Result<readonly bigint[], string>} */
function acr_proto__unpackSint64s(data, n, pos, count, acc) {
  if ((pos === n)) {
    return ok(reverse(acc));
  } else if ((count >= 1048576n)) {
    return err("packed: exceeds maximum element count");
  } else {
    const __xar_m = acr_proto__protoDecodeSint64(data, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      return acr_proto__unpackSint64s(data, n, tail(p), al_wrap((count + 1n)), cons(head(p), acc));
    }
    return null;
  }
}

/** Decode a packed repeated sint64 payload into a list of i64 values. */
/** @param {string} data @returns {Result<readonly bigint[], string>} */
function acr_proto__protoDecodePackedSint64(data) {
  return acr_proto__unpackSint64s(data, al_len(data), 0n, 0n, null);
}

/** Encode a list of fixed32 values into packed 4-byte LE chunks. */
// local
/** @param {readonly bigint[]} xs @param {readonly string[]} acc @returns {string} */
function acr_proto__packFixed32s(xs, acc) {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return acr_proto__packFixed32s(tail(xs), cons(acr_proto__protoEncodeFixed32(head(xs)), acc));
  }
}

/** Encode a packed repeated fixed32 field with field number num. */
/** @param {bigint} num @param {readonly bigint[]} xs @returns {Result<string, string>} */
function acr_proto__protoEncodePackedFixed32(num, xs) {
  if ((xs === null)) {
    return ok("");
  } else {
    return acr_proto__protoFieldBytes(num, acr_proto__packFixed32s(xs, null));
  }
}

/** Decode packed repeated fixed32 values from a length-delimited byte slice. */
// local
/** @param {string} data @param {bigint} n @param {bigint} pos @param {bigint} count @param {readonly bigint[]} acc @returns {Result<readonly bigint[], string>} */
function acr_proto__unpackFixed32s(data, n, pos, count, acc) {
  if ((pos === n)) {
    return ok(reverse(acc));
  } else if ((count >= 1048576n)) {
    return err("packed: exceeds maximum element count");
  } else {
    const __xar_m = acr_proto__protoDecodeFixed32(data, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      return acr_proto__unpackFixed32s(data, n, tail(p), al_wrap((count + 1n)), cons(head(p), acc));
    }
    return null;
  }
}

/** Decode a packed repeated fixed32 payload into a list of unsigned 32-bit i64 values. */
/** @param {string} data @returns {Result<readonly bigint[], string>} */
function acr_proto__protoDecodePackedFixed32(data) {
  if ((!(al_mod(al_len(data), 4n) === 0n))) {
    return err("packed fixed32: byte length is not a multiple of 4");
  } else {
    return acr_proto__unpackFixed32s(data, al_len(data), 0n, 0n, null);
  }
}

/** Encode a list of fixed64 values into packed 8-byte LE chunks. */
// local
/** @param {readonly bigint[]} xs @param {readonly string[]} acc @returns {string} */
function acr_proto__packFixed64s(xs, acc) {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return acr_proto__packFixed64s(tail(xs), cons(acr_proto__protoEncodeFixed64(head(xs)), acc));
  }
}

/** Encode a packed repeated fixed64 field with field number num. */
/** @param {bigint} num @param {readonly bigint[]} xs @returns {Result<string, string>} */
function acr_proto__protoEncodePackedFixed64(num, xs) {
  if ((xs === null)) {
    return ok("");
  } else {
    return acr_proto__protoFieldBytes(num, acr_proto__packFixed64s(xs, null));
  }
}

/** Decode packed repeated fixed64 values from a length-delimited byte slice. */
// local
/** @param {string} data @param {bigint} n @param {bigint} pos @param {bigint} count @param {readonly bigint[]} acc @returns {Result<readonly bigint[], string>} */
function acr_proto__unpackFixed64s(data, n, pos, count, acc) {
  if ((pos === n)) {
    return ok(reverse(acc));
  } else if ((count >= 1048576n)) {
    return err("packed: exceeds maximum element count");
  } else {
    const __xar_m = acr_proto__protoDecodeFixed64(data, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      return acr_proto__unpackFixed64s(data, n, tail(p), al_wrap((count + 1n)), cons(head(p), acc));
    }
    return null;
  }
}

/** Decode a packed repeated fixed64 payload into a list of i64 values. */
/** @param {string} data @returns {Result<readonly bigint[], string>} */
function acr_proto__protoDecodePackedFixed64(data) {
  if ((!(al_mod(al_len(data), 8n) === 0n))) {
    return err("packed fixed64: byte length is not a multiple of 8");
  } else {
    return acr_proto__unpackFixed64s(data, al_len(data), 0n, 0n, null);
  }
}

/**
 * Skip a single field value starting at pos given its decoded wire-type, returning next offset.
 * Rejects negative or out-of-range offsets for every wire type before any arithmetic.
 */
/** @param {string} buf @param {bigint} pos @param {bigint} wireType @returns {Result<bigint, string>} */
function acr_proto__protoSkipField(buf, pos, wireType) {
  const n = al_len(buf);
  if (((pos < 0n) || (pos > n))) {
    return err("skip: offset out of range");
  } else if ((wireType === 0n)) {
    const __xar_m = acr_proto__protoDecodeVarintU64(buf, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      return ok(tail(p));
    }
    return null;
  } else if ((wireType === 1n)) {
    if (al_truthy(acr_proto__spanOk(pos, 8n, n))) {
      return ok(al_wrap((pos + 8n)));
    } else {
      return err("skip: truncated fixed64");
    }
  } else if ((wireType === 2n)) {
    const __xar_m = acr_proto__protoDecodeVarintU64(buf, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      const u = head(p);
      const start = tail(p);
      if (((!(acr_proto__protou64Hi(u) === 0n)) || (acr_proto__protou64Lo(u) > 16777216n))) {
        return err("skip: length-delimited size exceeds 16 MiB bound");
      } else {
        const end = al_wrap((start + acr_proto__protou64Lo(u)));
        if ((end > n)) {
          return err("skip: truncated length-delimited field");
        } else {
          return ok(end);
        }
      }
    }
    return null;
  } else if ((wireType === 5n)) {
    if (al_truthy(acr_proto__spanOk(pos, 4n, n))) {
      return ok(al_wrap((pos + 4n)));
    } else {
      return err("skip: truncated fixed32");
    }
  } else {
    return err("skip: unsupported wire type");
  }
}

/** Decode one field value given field number and wire type starting at pos. */
// local
/** @param {string} buf @param {bigint} n @param {bigint} pos @param {bigint} fnum @param {bigint} wtype @returns {Result<[AcrProto__ProtoField, bigint], string>} */
function acr_proto__decodeFieldVal(buf, n, pos, fnum, wtype) {
  if ((wtype === 0n)) {
    const __xar_m = acr_proto__protoDecodeVarintU64(buf, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      return ok(cons(acr_proto__makeProtofield(fnum, 0n, AcrProto__PbVarint(head(p))), tail(p)));
    }
    return null;
  } else if ((wtype === 1n)) {
    const __xar_m = acr_proto__protoDecodeFixed64U64(buf, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      return ok(cons(acr_proto__makeProtofield(fnum, 1n, AcrProto__PbFixed64(head(p))), tail(p)));
    }
    return null;
  } else if ((wtype === 2n)) {
    const __xar_m = acr_proto__protoDecodeVarintU64(buf, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      const u = head(p);
      const start = tail(p);
      if (((!(acr_proto__protou64Hi(u) === 0n)) || (acr_proto__protou64Lo(u) > 16777216n))) {
        return err("proto: length-delimited field exceeds 16 MiB bound");
      } else {
        const end = al_wrap((start + acr_proto__protou64Lo(u)));
        if ((end > n)) {
          return err("proto: truncated length-delimited field");
        } else {
          return ok(cons(acr_proto__makeProtofield(fnum, 2n, AcrProto__PbBytes(al_sub(buf, start, end))), end));
        }
      }
    }
    return null;
  } else if ((wtype === 5n)) {
    const __xar_m = acr_proto__protoDecodeFixed32(buf, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      return ok(cons(acr_proto__makeProtofield(fnum, 5n, AcrProto__PbFixed32(head(p))), tail(p)));
    }
    return null;
  } else {
    return err("proto: unsupported wire type");
  }
}

/** Iteratively decode all fields in a Protobuf message buffer up to PB-MAX-FIELDS. */
// local
/** @param {string} buf @param {bigint} n @param {bigint} pos @param {bigint} count @param {readonly AcrProto__ProtoField[]} acc @returns {Result<readonly AcrProto__ProtoField[], string>} */
function acr_proto__decodeMsgLoop(buf, n, pos, count, acc) {
  if ((pos === n)) {
    return ok(reverse(acc));
  } else if ((count >= 1048576n)) {
    return err("proto: exceeds maximum field count");
  } else {
    const __xar_m = acr_proto__protoDecodeTag(buf, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      const fnum = head(head(tp));
      const wtype = tail(head(tp));
      const vpos = tail(tp);
      const __xar_m_2 = acr_proto__decodeFieldVal(buf, n, vpos, fnum, wtype);
      if (false) {
        return err(e);
      }
      if (false) {
        return acr_proto__decodeMsgLoop(buf, n, tail(fp), al_wrap((count + 1n)), cons(head(fp), acc));
      }
      return null;
    }
    return null;
  }
}

/** Decode an embedded Protobuf submessage while enforcing the maximum recursion depth. */
/** @param {string} buf @param {bigint} depth @returns {Result<readonly AcrProto__ProtoField[], string>} */
function acr_proto__protoDecodeSubmessage(buf, depth) {
  if ((depth < 0n)) {
    return err("proto: negative recursion depth");
  } else if ((depth > 64n)) {
    return err("proto: exceeds maximum nesting depth (64)");
  } else if ((al_len(buf) > 16777216n)) {
    return err("proto: message exceeds 16 MiB bound");
  } else {
    return acr_proto__decodeMsgLoop(buf, al_len(buf), 0n, 0n, null);
  }
}

/** Decode a top-level Protobuf binary message into an ordered list of ProtoField records. */
/** @param {string} buf @returns {Result<readonly AcrProto__ProtoField[], string>} */
function acr_proto__protoDecodeMessage(buf) {
  return acr_proto__protoDecodeSubmessage(buf, 0n);
}

/** Return the last field matching field number num (Proto3 singular last-wins semantics), or nil. */
// local
/** @param {readonly AcrProto__ProtoField[]} fields @param {bigint} num @param {(AcrProto__ProtoField | null)} found @returns {(AcrProto__ProtoField | null)} */
function acr_proto__findFieldLoop(fields, num, found) {
  if ((fields === null)) {
    return found;
  } else {
    const f = head(fields);
    return acr_proto__findFieldLoop(tail(fields), num, ((acr_proto__protofieldNum(f) === num) ? f : found));
  }
}

/** Find the last ProtoField with field number num, or nil if absent. */
/** @param {readonly AcrProto__ProtoField[]} fields @param {bigint} num @returns {(AcrProto__ProtoField | null)} */
function acr_proto__protoFindField(fields, num) {
  return acr_proto__findFieldLoop(fields, num, null);
}

/** Collect all ProtoFields matching field number num in wire order. */
// local
/** @param {readonly AcrProto__ProtoField[]} fields @param {bigint} num @param {readonly AcrProto__ProtoField[]} acc @returns {readonly AcrProto__ProtoField[]} */
function acr_proto__findAllLoop(fields, num, acc) {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const f = head(fields);
    return acr_proto__findAllLoop(tail(fields), num, ((acr_proto__protofieldNum(f) === num) ? cons(f, acc) : acc));
  }
}

/** Return all ProtoFields with field number num in wire order. */
/** @param {readonly AcrProto__ProtoField[]} fields @param {bigint} num @returns {readonly AcrProto__ProtoField[]} */
function acr_proto__protoFindAllFields(fields, num) {
  return acr_proto__findAllLoop(fields, num, null);
}

/** Encode a gRPC 5-byte length-prefixed frame: compressed(1) + big-endian len(4) + payload. */
/** @param {boolean} compressed @param {string} payload @returns {Result<string, string>} */
function acr_proto__grpcEncodeFrame(compressed, payload) {
  const n = al_len(payload);
  if ((n > 16777216n)) {
    return err("grpc: payload exceeds 16 MiB bound");
  } else {
    return ok(bytesConcat([bytesByte((al_truthy(compressed) ? 1n : 0n)), acr_proto__encodeU32Be(n), payload]));
  }
}

/** Decode one gRPC 5-byte frame starting at pos, returning (Ok (cons GrpcFrame next-pos)). */
/** @param {string} buf @param {bigint} pos @returns {Result<[AcrProto__GrpcFrame, bigint], string>} */
function acr_proto__grpcDecodeFrameAt(buf, pos) {
  const n = al_len(buf);
  if ((pos < 0n)) {
    return err("grpc: negative offset");
  } else if ((!(al_truthy(acr_proto__spanOk(pos, 5n, n))))) {
    return err("incomplete: gRPC 5-byte header truncated");
  } else {
    const cflag = al_at(buf, pos);
    const plen = acr_proto__decodeU32Be(buf, al_wrap((pos + 1n)));
    if (((!(cflag === 0n)) && (!(cflag === 1n)))) {
      return err("grpc: invalid compressed flag (must be 0 or 1)");
    } else if ((plen > 16777216n)) {
      return err("grpc: frame length exceeds 16 MiB bound");
    } else if ((plen > al_wrap((n - al_wrap((pos + 5n)))))) {
      return err("incomplete: gRPC payload truncated");
    } else {
      const start = al_wrap((pos + 5n));
      const end = al_wrap((start + plen));
      return ok(cons(acr_proto__makeGrpcframe(al_bool((cflag === 1n)), al_sub(buf, start, end)), end));
    }
  }
}

/** Decode a single complete gRPC frame from buf, failing if trailing bytes remain. */
/** @param {string} buf @returns {Result<AcrProto__GrpcFrame, string>} */
function acr_proto__grpcDecodeFrame(buf) {
  const __xar_m = acr_proto__grpcDecodeFrameAt(buf, 0n);
  if (false) {
    return err(e);
  }
  if (false) {
    if ((!(tail(p) === al_len(buf)))) {
      return err("grpc: trailing bytes after frame");
    } else {
      return ok(head(p));
    }
  }
  return null;
}

/** Decode a sequence of concatenated gRPC frames from a stream buffer. */
// local
/** @param {string} buf @param {bigint} n @param {bigint} pos @param {bigint} count @param {readonly AcrProto__GrpcFrame[]} acc @returns {Result<readonly AcrProto__GrpcFrame[], string>} */
function acr_proto__grpcDecodeStreamLoop(buf, n, pos, count, acc) {
  if ((pos === n)) {
    return ok(reverse(acc));
  } else if ((count >= 1048576n)) {
    return err("grpc: exceeds maximum frame count");
  } else {
    const __xar_m = acr_proto__grpcDecodeFrameAt(buf, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      return acr_proto__grpcDecodeStreamLoop(buf, n, tail(p), al_wrap((count + 1n)), cons(head(p), acc));
    }
    return null;
  }
}

/** Decode all gRPC 5-byte length-prefixed frames from buf, failing closed on any truncation. */
/** @param {string} buf @returns {Result<readonly AcrProto__GrpcFrame[], string>} */
function acr_proto__grpcDecodeStream(buf) {
  return acr_proto__grpcDecodeStreamLoop(buf, al_len(buf), 0n, 0n, null);
}

