// [Alien pure view (ts) | 90 fns, 5 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as result from "./result";

export namespace acr_proto {
  // export: pb-wire-varint, pb-wire-i64, pb-wire-len, pb-wire-i32, pb-max-varint-bytes, pb-max-depth, pb-max-len, pb-max-fields, pb-max-field-num, protou64, make-protou64, protou64-p, protou64-hi, protou64-lo, protoval, pbvarint, pbfixed64, pbbytes, pbfixed32, protofield, make-protofield, protofield-p, protofield-num, protofield-wire-type, protofield-val, grpcframe, make-grpcframe, grpcframe-p, grpcframe-compressed, grpcframe-payload, proto-i64-to-u64, proto-u64-to-i64, proto-encode-varint-u64, proto-decode-varint-u64, proto-encode-varint, proto-decode-varint, proto-zigzag-encode-u64, proto-zigzag-decode-u64, proto-encode-sint64, proto-decode-sint64, proto-encode-fixed32, proto-decode-fixed32, proto-encode-sfixed32, proto-decode-sfixed32, proto-encode-fixed64-u64, proto-decode-fixed64-u64, proto-encode-fixed64, proto-decode-fixed64, proto-encode-tag, proto-decode-tag, proto-field-varint, proto-field-varint-u64, proto-field-sint64, proto-field-bool, proto-field-fixed32, proto-field-fixed64, proto-field-fixed64-u64, proto-field-bytes, proto-field-string, proto-field-submsg, proto-concat, proto-encode-fields, proto-encode-packed-varint, proto-decode-packed-varint, proto-encode-packed-sint64, proto-decode-packed-sint64, proto-encode-packed-fixed32, proto-decode-packed-fixed32, proto-encode-packed-fixed64, proto-decode-packed-fixed64, proto-skip-field, proto-decode-message, proto-decode-submessage, proto-find-field, proto-find-all-fields, grpc-encode-frame, grpc-decode-frame-at, grpc-decode-frame, grpc-decode-stream

  /** Protobuf wire type 0: varint (int32, int64, uint32, uint64, sint32, sint64, bool, enum). */
  export function pbWireVarint(): bigint {
    return 0n;
  }

  /** Protobuf wire type 1: 64-bit little-endian (fixed64, sfixed64, double). */
  export function pbWireI64(): bigint {
    return 1n;
  }

  /** Protobuf wire type 2: length-delimited (string, bytes, embedded messages, packed repeated). */
  export function pbWireLen(): bigint {
    return 2n;
  }

  /** Protobuf wire type 5: 32-bit little-endian (fixed32, sfixed32, float). */
  export function pbWireI32(): bigint {
    return 5n;
  }

  /** Maximum encoded bytes for a 64-bit unsigned varint (ceil(64/7) = 10). */
  export function pbMaxVarintBytes(): bigint {
    return 10n;
  }

  /** Maximum nested submessage recursion depth permitted during decoding. */
  export function pbMaxDepth(): bigint {
    return 64n;
  }

  /** Maximum length-delimited payload or gRPC frame payload size (16 MiB). */
  export function pbMaxLen(): bigint {
    return 16777216n;
  }

  /** Maximum fields per decoded message, elements per packed field, and frames per gRPC stream. */
  export function pbMaxFields(): bigint {
    return 1048576n;
  }

  /** Maximum valid Protobuf field number (2^29 - 1). */
  export function pbMaxFieldNum(): bigint {
    return 536870911n;
  }

  /** Full 64-bit unsigned integer represented as two unsigned 32-bit fixnum halves. */
  export interface ProtoU64 {
    readonly hi: bigint;
    readonly lo: bigint;
  }

  /** Decoded Protobuf wire value tagged by wire representation. */
  export type ProtoVal = { tag: "PbVarint"; val: ProtoU64 } | { tag: "PbFixed64"; val: ProtoU64 } | { tag: "PbBytes"; val: string } | { tag: "PbFixed32"; val: bigint };
  export function PbVarint(val: ProtoU64): ProtoVal { return { tag: "PbVarint", val }; }
  export function PbFixed64(val: ProtoU64): ProtoVal { return { tag: "PbFixed64", val }; }
  export function PbBytes(val: string): ProtoVal { return { tag: "PbBytes", val }; }
  export function PbFixed32(val: bigint): ProtoVal { return { tag: "PbFixed32", val }; }

  /** Single decoded Protobuf field pairing field number, wire type, and wire value. */
  export interface ProtoField {
    readonly num: bigint;
    readonly wireType: bigint;
    readonly val: ProtoVal;
  }

  /** Decoded gRPC 5-byte length-prefixed frame with compression flag and raw payload. */
  export interface GrpcFrame {
    readonly compressed: boolean;
    readonly payload: string;
  }

  /** Encode byte value b (0..255) as a 1-byte string. */
  // local
  function byteStr(b: bigint): string {
    return bytesByte(b);
  }

  /** Mask an integer to its unsigned 32-bit representation (0 .. 4294967295). */
  // local
  function u32(x: bigint): bigint {
    return (x & 4294967295n);
  }

  /** Encode an unsigned 32-bit integer as 4 big-endian bytes in one allocation via bytes-u32. */
  // local
  function encodeU32Be(v: bigint): string {
    return bytesU32((((v >> 24n) & 255n) | (al_wrap((((v >> 16n) & 255n) << 8n)) | (al_wrap((((v >> 8n) & 255n) << 16n)) | al_wrap(((v & 255n) << 24n))))));
  }

  /** Decode an unsigned 32-bit big-endian integer starting at pos (caller ensures pos+4 <= len). */
  // local
  function decodeU32Be(s: string, pos: bigint): bigint {
    return (al_wrap((al_at(s, pos) << 24n)) | (al_wrap((al_at(s, al_wrap((pos + 1n))) << 16n)) | (al_wrap((al_at(s, al_wrap((pos + 2n))) << 8n)) | al_at(s, al_wrap((pos + 3n))))));
  }

  /** Decode an unsigned 32-bit little-endian integer starting at pos (caller ensures pos+4 <= len). */
  // local
  function decodeU32Le(s: string, pos: bigint): bigint {
    return bytesU32At(s, pos);
  }

  /** Convert a signed 61-bit Alien i64 into a full 64-bit two's-complement ProtoU64. */
  export function protoI64ToU64(n: bigint): ProtoU64 {
    return makeProtou64(u32((n >> 32n)), u32(n));
  }

  /** Convert a 64-bit two's-complement ProtoU64 into a signed 61-bit Alien i64, failing if out of range. */
  export function protoU64ToI64(v: ProtoU64): Result<bigint, string> {
    const hi = u32(protou64Hi(v));
    const lo = u32(protou64Lo(v));
    if ((hi < 268435456n)) {
      return ok((al_wrap((hi << 32n)) | lo));
    } else if ((hi >= 4026531840n)) {
      const signedHi = al_wrap((hi - 4294967296n));
      return ok(al_wrap((al_wrap((signedHi << 32n)) + lo)));
    } else {
      return err("varint: value outside signed 61-bit i64 range");
    }
  }

  /** Encode a non-negative 61-bit integer (> 34359738367) into base-128 varint bytes. */
  // local
  function encodeVarintPosLoop(n: bigint, acc: readonly string[]): string {
    if ((n < 128n)) {
      return bytesConcat(reverse(cons(byteStr(n), acc)));
    } else {
      return encodeVarintPosLoop((n >> 7n), cons(byteStr(((n & 127n) | 128n)), acc));
    }
  }

  /**
   * Emit a little-endian word of at most five varint bytes. Fold from the top byte down
   * to keep the existing hot path's XOR association and register use.
   */
  // macro
  export function varintWord(value: unknown, first: unknown, width: unknown, terminal: unknown): unknown {
    const last = (width - 1n);
    const fold = ((self, i, acc) => {
      if ((i < 0n)) {
        return acc;
      } else {
        const shift = (7n * (first + i));
        const bits = ((shift === 0n) ? value : [sym("fxshr"), value, shift]);
        const group = ((al_truthy(terminal) && (i === last)) ? bits : [sym("fxor"), [sym("fxand"), bits, 127n], 128n]);
        const part = ((i === 0n) ? group : [sym("fxshl"), group, (8n * i)]);
        return self(self, (i - 1n), ((i === last) ? part : [sym("fxor"), part, acc]));
      }
    });
    return fold(fold, last, null);
  }

  /** Fast-path base-128 varint encoder for non-negative 61-bit integers (1-2 allocations for 1..5 bytes). */
  // local
  function encodeVarintPos(n: bigint): string {
    if ((n < 128n)) {
      return bytesByte(n);
    } else if ((n < 16384n)) {
      return al_sub((bytesU32(varintWord(n, 0n, 2n, true))), 0n, 2n);
    } else if ((n < 2097152n)) {
      return al_sub((bytesU32(varintWord(n, 0n, 3n, true))), 0n, 3n);
    } else if ((n < 268435456n)) {
      return bytesU32(varintWord(n, 0n, 4n, true));
    } else if ((n < 34359738368n)) {
      return al_sub((bytesU64(varintWord(n, 0n, 5n, true))), 0n, 5n);
    } else {
      return encodeVarintPosLoop(n, null);
    }
  }

  /** Encode a negative 61-bit signed integer as a canonical 10-byte 64-bit two's-complement varint. */
  // local
  function encodeVarintNeg(n: bigint): string {
    const w0 = varintWord(n, 0n, 4n, null);
    const w1 = varintWord(n, 4n, 4n, null);
    return (bytesU32(w0) + bytesU32(w1) + bytesByte(varintWord(n, 8n, 1n, null)) + bytesByte(1n));
  }

  /** Encode a 64-bit unsigned (hi, lo) with hi > 0 into base-128 varint bytes without ProtoU64 allocs. */
  // local
  function encodeVarintU64Loop(hi: bigint, lo: bigint, acc: readonly string[]): string {
    const chunk = (lo & 127n);
    const nlo = u32(((lo >> 7n) | al_wrap(((hi & 127n) << 25n))));
    const nhi = (hi >> 7n);
    if (((nhi === 0n) && (nlo === 0n))) {
      return bytesConcat(reverse(cons(byteStr(chunk), acc)));
    } else {
      return encodeVarintU64Loop(nhi, nlo, cons(byteStr((chunk | 128n)), acc));
    }
  }

  /** Encode a full 64-bit ProtoU64 as a canonical Protobuf base-128 varint (1 to 10 bytes). */
  export function protoEncodeVarintU64(v: ProtoU64): string {
    const hi = u32(protou64Hi(v));
    const lo = u32(protou64Lo(v));
    if ((hi === 0n)) {
      return encodeVarintPos(lo);
    } else {
      return encodeVarintU64Loop(hi, lo, null);
    }
  }

  /** Decode a base-128 varint into ProtoU64, enforcing the 10-byte and 64-bit overflow bounds. */
  // local
  function decodeVarintU64Loop(buf: string, n: bigint, pos: bigint, idx: bigint, hi: bigint, lo: bigint): Result<[ProtoU64, bigint], string> {
    if ((pos >= n)) {
      return err("varint: truncated input");
    } else if ((idx >= 10n)) {
      return err("varint: exceeds 10-byte 64-bit limit");
    } else {
      const b = al_at(buf, pos);
      const payload = (b & 127n);
      const cont = al_bool((b >= 128n));
      if (((idx === 9n) && (payload > 1n))) {
        return err("varint: 10th byte overflows 64-bit unsigned range");
      } else {
        const shift = al_wrap((idx * 7n));
        const newLo = ((shift < 32n) ? u32((lo | al_wrap((payload << (shift & 63n))))) : lo);
        const newHi = ((shift >= 32n) ? u32((hi | al_wrap((payload << (al_wrap((shift - 32n)) & 63n))))) : ((al_wrap((shift + 7n)) > 32n) ? u32((hi | (payload >> (al_wrap((32n - shift)) & 63n)))) : hi));
        if (al_truthy(cont)) {
          return decodeVarintU64Loop(buf, n, al_wrap((pos + 1n)), al_wrap((idx + 1n)), newHi, newLo);
        } else {
          return ok(cons(makeProtou64(newHi, newLo), al_wrap((pos + 1n))));
        }
      }
    }
  }

  /** Decode a Protobuf base-128 varint starting at pos into (Ok (cons ProtoU64 next-pos)). */
  export function protoDecodeVarintU64(buf: string, pos: bigint): Result<[ProtoU64, bigint], string> {
    const n = al_len(buf);
    if ((pos < 0n)) {
      return err("varint: negative offset");
    } else if ((pos >= n)) {
      return err("varint: truncated input");
    } else {
      const b0 = al_at(buf, pos);
      if ((b0 < 128n)) {
        return ok(cons(makeProtou64(0n, b0), al_wrap((pos + 1n))));
      } else {
        const p1 = al_wrap((pos + 1n));
        if ((p1 >= n)) {
          return err("varint: truncated input");
        } else {
          const b1 = al_at(buf, p1);
          if ((b1 < 128n)) {
            return ok(cons(makeProtou64(0n, ((b0 & 127n) | al_wrap((b1 << 7n)))), al_wrap((pos + 2n))));
          } else {
            return decodeVarintU64Loop(buf, n, pos, 0n, 0n, 0n);
          }
        }
      }
    }
  }

  /** Encode a signed 61-bit i64 as a Protobuf varint (negative values use 10-byte two's complement). */
  export function protoEncodeVarint(n: bigint): string {
    if ((n >= 0n)) {
      return encodeVarintPos(n);
    } else {
      return encodeVarintNeg(n);
    }
  }

  /**
   * Fast-path varint decoder for 3..8-byte non-negative values (up to 56 bits), falling back to
   * proto-decode-varint-u64 on 9..10-byte varints.
   */
  // local
  function decodeVarintI64Loop(buf: string, n: bigint, pos: bigint, shift: bigint, acc: bigint, start: bigint): Result<[bigint, bigint], string> {
    if ((pos >= n)) {
      return err("varint: truncated input");
    } else if ((shift >= 56n)) {
      const __xar_m = protoDecodeVarintU64(buf, start);
      if (false) {
        return err(e);
      }
      if (false) {
        const __xar_m_2 = protoU64ToI64(head(p));
        if (false) {
          return err(e);
        }
        if (false) {
          return ok(cons(v, tail(p)));
        }
        return null;
      }
      return null;
    } else {
      const b = al_at(buf, pos);
      const val = (acc | al_wrap(((b & 127n) << (shift & 63n))));
      if ((b < 128n)) {
        return ok(cons(val, al_wrap((pos + 1n))));
      } else {
        return decodeVarintI64Loop(buf, n, al_wrap((pos + 1n)), al_wrap((shift + 7n)), val, start);
      }
    }
  }

  /** Decode a Protobuf varint starting at pos into a signed 61-bit i64. */
  export function protoDecodeVarint(buf: string, pos: bigint): Result<[bigint, bigint], string> {
    const n = al_len(buf);
    if ((pos < 0n)) {
      return err("varint: negative offset");
    } else if ((pos >= n)) {
      return err("varint: truncated input");
    } else {
      const b0 = al_at(buf, pos);
      if ((b0 < 128n)) {
        return ok(cons(b0, al_wrap((pos + 1n))));
      } else {
        const p1 = al_wrap((pos + 1n));
        if ((p1 >= n)) {
          return err("varint: truncated input");
        } else {
          const b1 = al_at(buf, p1);
          if ((b1 < 128n)) {
            return ok(cons(((b0 & 127n) | al_wrap((b1 << 7n))), al_wrap((pos + 2n))));
          } else {
            return decodeVarintI64Loop(buf, n, al_wrap((pos + 2n)), 14n, ((b0 & 127n) | al_wrap(((b1 & 127n) << 7n))), pos);
          }
        }
      }
    }
  }

  /** Apply Protobuf 64-bit ZigZag encoding to a two's-complement signed ProtoU64. */
  export function protoZigzagEncodeU64(v: ProtoU64): ProtoU64 {
    const hi = u32(protou64Hi(v));
    const lo = u32(protou64Lo(v));
    const sign = ((hi >= 2147483648n) ? 4294967295n : 0n);
    const shHi = u32((al_wrap((hi << 1n)) | (lo >> 31n)));
    const shLo = u32(al_wrap((lo << 1n)));
    return makeProtou64((shHi ^ sign), (shLo ^ sign));
  }

  /** Reverse Protobuf 64-bit ZigZag encoding back to a two's-complement signed ProtoU64. */
  export function protoZigzagDecodeU64(v: ProtoU64): ProtoU64 {
    const hi = u32(protou64Hi(v));
    const lo = u32(protou64Lo(v));
    const mask = (((lo & 1n) === 1n) ? 4294967295n : 0n);
    const urHi = (hi >> 1n);
    const urLo = u32(((lo >> 1n) | al_wrap(((hi & 1n) << 31n))));
    return makeProtou64((urHi ^ mask), (urLo ^ mask));
  }

  /** Encode a signed 61-bit integer using Protobuf sint64 ZigZag varint encoding. */
  export function protoEncodeSint64(n: bigint): string {
    if (((n >= -288230376151711744n) && (n < 288230376151711744n))) {
      return encodeVarintPos(((n < 0n) ? al_wrap((al_wrap((-2n * n)) - 1n)) : al_wrap((n << 1n))));
    } else {
      return protoEncodeVarintU64(protoZigzagEncodeU64(protoI64ToU64(n)));
    }
  }

  /** Decode a Protobuf sint64 ZigZag varint starting at pos into a signed 61-bit i64. */
  export function protoDecodeSint64(buf: string, pos: bigint): Result<[bigint, bigint], string> {
    const n = al_len(buf);
    if ((pos < 0n)) {
      return err("varint: negative offset");
    } else if ((pos >= n)) {
      return err("varint: truncated input");
    } else {
      const b0 = al_at(buf, pos);
      if ((b0 < 128n)) {
        return ok(
          cons(
            (((b0 & 1n) === 1n) ? al_wrap((0n - al_wrap(((b0 >> 1n) + 1n)))) : (b0 >> 1n)),
            al_wrap((pos + 1n))
          )
        );
      } else {
        const __xar_m = protoDecodeVarintU64(buf, pos);
        if (false) {
          return err(e);
        }
        if (false) {
          const __xar_m_2 = protoU64ToI64(protoZigzagDecodeU64(head(p)));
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
    }
  }

  /** Encode the low 32 bits of v as 4 little-endian bytes (Protobuf fixed32). */
  export function protoEncodeFixed32(v: bigint): string {
    return bytesU32(u32(v));
  }

  /**
   * Return t iff [pos, pos+width) lies inside a buffer of n bytes, written as `pos > n - width`
   * so an extreme pos can never wrap the 61-bit fixnum sum past the bound.
   */
  // local
  function spanOk(pos: bigint, width: bigint, n: bigint): boolean {
    return (al_bool((pos >= 0n)) && (al_bool((n >= width)) && al_bool((pos <= al_wrap((n - width))))));
  }

  /** Decode an unsigned 32-bit little-endian integer starting at pos. */
  export function protoDecodeFixed32(buf: string, pos: bigint): Result<[bigint, bigint], string> {
    if ((!(al_truthy(spanOk(pos, 4n, al_len(buf)))))) {
      return err("fixed32: truncated input");
    } else {
      return ok(cons(decodeU32Le(buf, pos), al_wrap((pos + 4n))));
    }
  }

  /** Encode a signed 32-bit integer as 4 little-endian bytes (Protobuf sfixed32). */
  export function protoEncodeSfixed32(v: bigint): string {
    return bytesU32(u32(v));
  }

  /** Decode a signed 32-bit little-endian integer starting at pos. */
  export function protoDecodeSfixed32(buf: string, pos: bigint): Result<[bigint, bigint], string> {
    const __xar_m = protoDecodeFixed32(buf, pos);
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
  export function protoEncodeFixed64U64(v: ProtoU64): string {
    return (bytesU32(u32(protou64Lo(v))) + bytesU32(u32(protou64Hi(v))));
  }

  /** Decode 8 little-endian bytes starting at pos into a full 64-bit ProtoU64. */
  export function protoDecodeFixed64U64(buf: string, pos: bigint): Result<[ProtoU64, bigint], string> {
    if ((!(al_truthy(spanOk(pos, 8n, al_len(buf)))))) {
      return err("fixed64: truncated input");
    } else {
      const lo = decodeU32Le(buf, pos);
      const hi = decodeU32Le(buf, al_wrap((pos + 4n)));
      return ok(cons(makeProtou64(hi, lo), al_wrap((pos + 8n))));
    }
  }

  /** Encode a signed 61-bit i64 as 8 little-endian bytes (Protobuf fixed64/sfixed64). */
  export function protoEncodeFixed64(v: bigint): string {
    return bytesU64(v);
  }

  /** Decode 8 little-endian bytes starting at pos into a signed 61-bit i64. */
  export function protoDecodeFixed64(buf: string, pos: bigint): Result<[bigint, bigint], string> {
    const __xar_m = protoDecodeFixed64U64(buf, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      const __xar_m_2 = protoU64ToI64(head(p));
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

  /** Encode a validated field tag `(field-num << 3) | wire-type` directly without Result wrapping. */
  // local
  function encodeTagRaw(fieldNum: bigint, wireType: bigint): string {
    return encodeVarintPos((al_wrap((fieldNum << 3n)) | wireType));
  }

  /**
   * Encode a Protobuf field tag `(field-num << 3) | wire-type` as a varint, failing closed on a field
   * number outside 1..PB-MAX-FIELD-NUM or a wire type other than 0, 1, 2, or 5 (groups are unsupported).
   */
  export function protoEncodeTag(fieldNum: bigint, wireType: bigint): Result<string, string> {
    if (((fieldNum < 1n) || (fieldNum > 536870911n))) {
      return err("tag: field number out of valid range 1..536870911");
    } else if ((!((wireType === 0n) || (wireType === 1n) || (wireType === 2n) || (wireType === 5n)))) {
      return err("tag: wire type must be 0, 1, 2, or 5");
    } else {
      return ok(encodeTagRaw(fieldNum, wireType));
    }
  }

  /** Prefix an encoded field value with a validated tag without intermediate Result allocation. */
  // local
  function tagged(num: bigint, wireType: bigint, payload: string): Result<string, string> {
    if (((num < 1n) || (num > 536870911n))) {
      return err("tag: field number out of valid range 1..536870911");
    } else {
      return ok((encodeTagRaw(num, wireType) + payload));
    }
  }

  /** Concatenate encoded field parts in order, returning the first error if any part failed. */
  // local
  function concatLoop(parts: readonly Result<string, string>[], acc: readonly string[]): Result<string, string> {
    if ((parts === null)) {
      return ok(bytesConcat(reverse(acc)));
    } else {
      const __xar_m = head(parts);
      if (false) {
        return err(e);
      }
      if (false) {
        return concatLoop(tail(parts), cons(s, acc));
      }
      return null;
    }
  }

  /** Join a list of fallible field encodings into one message, failing closed on the first error. */
  export function protoConcat(parts: readonly Result<string, string>[]): Result<string, string> {
    return concatLoop(parts, null);
  }

  /** Decode a Protobuf field tag starting at pos, validating field number and wire type. */
  export function protoDecodeTag(buf: string, pos: bigint): Result<[[bigint, bigint], bigint], string> {
    const __xar_m = protoDecodeVarintU64(buf, pos);
    if (false) {
      return err(e);
    }
    if (false) {
      const u = head(p);
      const hi = protou64Hi(u);
      const lo = protou64Lo(u);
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

  /**
   * Encode a varint field (int32/int64/uint32/uint64/enum) with field number num, packing
   * 1-byte tag + 1..3-byte positive varints into a single bytes-u32 write.
   */
  export function protoFieldVarint(num: bigint, n: bigint): Result<string, string> {
    if (((num < 1n) || (num > 536870911n))) {
      return err("tag: field number out of valid range 1..536870911");
    } else if (((num <= 15n) && (n >= 0n) && (n < 2097152n))) {
      const tag = al_wrap((num << 3n));
      if ((n < 128n)) {
        return ok(al_sub((bytesU32((tag | al_wrap((n << 8n))))), 0n, 2n));
      } else if ((n < 16384n)) {
        return ok(al_sub((bytesU32((tag | (al_wrap((((n & 127n) | 128n) << 8n)) | al_wrap(((n >> 7n) << 16n)))))), 0n, 3n));
      } else {
        return ok(bytesU32((tag | (al_wrap((((n & 127n) | 128n) << 8n)) | (al_wrap(((((n >> 7n) & 127n) | 128n) << 16n)) | al_wrap(((n >> 14n) << 24n)))))));
      }
    } else {
      return ok((encodeTagRaw(num, 0n) + protoEncodeVarint(n)));
    }
  }

  /** Encode a full 64-bit unsigned varint field with field number num. */
  export function protoFieldVarintU64(num: bigint, v: ProtoU64): Result<string, string> {
    return tagged(num, 0n, protoEncodeVarintU64(v));
  }

  /** Encode a ZigZag sint64 field with field number num. */
  export function protoFieldSint64(num: bigint, n: bigint): Result<string, string> {
    return tagged(num, 0n, protoEncodeSint64(n));
  }

  /** Encode a boolean field with field number num. */
  export function protoFieldBool(num: bigint, b: boolean): Result<string, string> {
    return tagged(num, 0n, bytesByte((al_truthy(b) ? 1n : 0n)));
  }

  /** Encode a fixed32/sfixed32 field with field number num. */
  export function protoFieldFixed32(num: bigint, n: bigint): Result<string, string> {
    return tagged(num, 5n, bytesU32(u32(n)));
  }

  /** Encode a fixed64/sfixed64 field from a 61-bit i64 with field number num. */
  export function protoFieldFixed64(num: bigint, n: bigint): Result<string, string> {
    return tagged(num, 1n, bytesU64(n));
  }

  /** Encode a full 64-bit fixed64 field from ProtoU64 with field number num. */
  export function protoFieldFixed64U64(num: bigint, v: ProtoU64): Result<string, string> {
    return tagged(num, 1n, protoEncodeFixed64U64(v));
  }

  /** Encode a length-delimited bytes field, failing closed above the 16 MiB PB-MAX-LEN decode bound. */
  export function protoFieldBytes(num: bigint, data: string): Result<string, string> {
    const n = al_len(data);
    if ((n > 16777216n)) {
      return err("proto: length-delimited field exceeds 16 MiB bound");
    } else if (((num < 1n) || (num > 536870911n))) {
      return err("tag: field number out of valid range 1..536870911");
    } else {
      return ok((encodeTagRaw(num, 2n) + encodeVarintPos(n) + data));
    }
  }

  /** Return t iff b is a UTF-8 continuation byte (0x80..0xBF). */
  // local
  function utf8ContP(b: bigint): boolean {
    return (al_bool((b >= 128n)) && al_bool((b <= 191n)));
  }

  /** Validate RFC 3629 UTF-8 bytes in s starting at pos (rejecting overlongs, surrogates, and > U+10FFFF). */
  // local
  function validUtf8Loop(s: string, pos: bigint, n: bigint): boolean {
    if ((pos >= n)) {
      return true;
    } else {
      const b0 = al_at(s, pos);
      if ((b0 < 128n)) {
        return validUtf8Loop(s, al_wrap((pos + 1n)), n);
      } else if (((b0 >= 194n) && (b0 <= 223n))) {
        if (((al_wrap((pos + 1n)) < n) && al_truthy(utf8ContP(al_at(s, al_wrap((pos + 1n))))))) {
          return validUtf8Loop(s, al_wrap((pos + 2n)), n);
        } else {
          return null;
        }
      } else if (((b0 >= 224n) && (b0 <= 239n))) {
        if ((al_wrap((pos + 2n)) >= n)) {
          return null;
        } else {
          const b1 = al_at(s, al_wrap((pos + 1n)));
          const b2 = al_at(s, al_wrap((pos + 2n)));
          if ((!al_truthy(utf8ContP(b2)))) {
            return null;
          } else if ((b0 === 224n)) {
            if (((b1 >= 160n) && (b1 <= 191n))) {
              return validUtf8Loop(s, al_wrap((pos + 3n)), n);
            } else {
              return null;
            }
          } else if ((b0 === 237n)) {
            if (((b1 >= 128n) && (b1 <= 159n))) {
              return validUtf8Loop(s, al_wrap((pos + 3n)), n);
            } else {
              return null;
            }
          } else if (al_truthy(utf8ContP(b1))) {
            return validUtf8Loop(s, al_wrap((pos + 3n)), n);
          } else {
            return null;
          }
        }
      } else if (((b0 >= 240n) && (b0 <= 244n))) {
        if ((al_wrap((pos + 3n)) >= n)) {
          return null;
        } else {
          const b1 = al_at(s, al_wrap((pos + 1n)));
          const b2 = al_at(s, al_wrap((pos + 2n)));
          const b3 = al_at(s, al_wrap((pos + 3n)));
          if ((!(al_truthy(utf8ContP(b2)) && al_truthy(utf8ContP(b3))))) {
            return null;
          } else if ((b0 === 240n)) {
            if (((b1 >= 144n) && (b1 <= 191n))) {
              return validUtf8Loop(s, al_wrap((pos + 4n)), n);
            } else {
              return null;
            }
          } else if ((b0 === 244n)) {
            if (((b1 >= 128n) && (b1 <= 143n))) {
              return validUtf8Loop(s, al_wrap((pos + 4n)), n);
            } else {
              return null;
            }
          } else if (al_truthy(utf8ContP(b1))) {
            return validUtf8Loop(s, al_wrap((pos + 4n)), n);
          } else {
            return null;
          }
        }
      } else {
        return null;
      }
    }
  }

  /** Return t iff s is valid RFC 3629 UTF-8. */
  // local
  function validUtf8P(s: string): boolean {
    return validUtf8Loop(s, 0n, al_len(s));
  }

  /** Encode a length-delimited UTF-8 string field with field number num, rejecting invalid UTF-8. */
  export function protoFieldString(num: bigint, s: string): Result<string, string> {
    if ((!al_truthy(validUtf8P(s)))) {
      return err("proto: string field contains invalid UTF-8");
    } else {
      return protoFieldBytes(num, s);
    }
  }

  /** Encode an embedded length-delimited submessage with field number num. */
  export function protoFieldSubmsg(num: bigint, msgBytes: string): Result<string, string> {
    return protoFieldBytes(num, msgBytes);
  }

  /**
   * Encode a list of ProtoField records into a flat chunk list for single-pass bytes-concat,
   * verifying each field number and that wire-type matches the ProtoVal variant.
   */
  // local
  function encodeFieldsLoop(fs: readonly ProtoField[], acc: readonly string[]): Result<string, string> {
    if ((fs === null)) {
      return ok(bytesConcat(reverse(acc)));
    } else {
      const f = head(fs);
      const num = protofieldNum(f);
      const wt = protofieldWireType(f);
      if (((num < 1n) || (num > 536870911n))) {
        return err("tag: field number out of valid range 1..536870911");
      } else {
        const __xar_m = protofieldVal(f);
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "PbVarint")) {
          const u = __xar_m.val;
          if ((wt === 0n)) {
            return encodeFieldsLoop(tail(fs), cons(protoEncodeVarintU64(u), cons(encodeTagRaw(num, 0n), acc)));
          } else {
            return err("proto: ProtoField wire-type does not match PbVarint");
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "PbFixed64")) {
          const u = __xar_m.val;
          if ((wt === 1n)) {
            return encodeFieldsLoop(tail(fs), cons(protoEncodeFixed64U64(u), cons(encodeTagRaw(num, 1n), acc)));
          } else {
            return err("proto: ProtoField wire-type does not match PbFixed64");
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "PbBytes")) {
          const bs = __xar_m.val;
          const blen = al_len(bs);
          if ((!(wt === 2n))) {
            return err("proto: ProtoField wire-type does not match PbBytes");
          } else if ((blen > 16777216n)) {
            return err("proto: length-delimited field exceeds 16 MiB bound");
          } else {
            return encodeFieldsLoop(tail(fs), cons(bs, cons(encodeVarintPos(blen), cons(encodeTagRaw(num, 2n), acc))));
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "PbFixed32")) {
          const v = __xar_m.val;
          if ((wt === 5n)) {
            return encodeFieldsLoop(tail(fs), cons(bytesU32(u32(v)), cons(encodeTagRaw(num, 5n), acc)));
          } else {
            return err("proto: ProtoField wire-type does not match PbFixed32");
          }
        }
        return null;
      }
    }
  }

  /** Encode a list of ProtoField records into Protobuf binary wire format, failing on an invalid tag. */
  export function protoEncodeFields(fields: readonly ProtoField[]): Result<string, string> {
    return encodeFieldsLoop(fields, null);
  }

  /** Encode a list of varints into packed payload bytes, failing fast on count or 16 MiB bounds. */
  // local
  function packVarints(xs: readonly bigint[], cnt: bigint, nbytes: bigint, acc: readonly string[]): Result<string, string> {
    if ((xs === null)) {
      return ok(bytesConcat(reverse(acc)));
    } else if ((cnt >= 1048576n)) {
      return err("packed: exceeds maximum element count");
    } else {
      const chunk = protoEncodeVarint(head(xs));
      const nextBytes = al_wrap((nbytes + al_len(chunk)));
      if ((nextBytes > 16777216n)) {
        return err("proto: length-delimited field exceeds 16 MiB bound");
      } else {
        return packVarints(tail(xs), al_wrap((cnt + 1n)), nextBytes, cons(chunk, acc));
      }
    }
  }

  /** Emit a packed field encoder body, validating the field number before eliding an empty payload. */
  // macro
  export function packedField(num: unknown, xs: unknown, payloadExpr: unknown): unknown {
    return [sym("match"), [sym("proto-encode-tag"), num, 2n], [[sym("err"), sym("e")], [sym("err"), sym("e")]], [[sym("ok"), sym("tag")], [sym("if"), [sym("null"), xs], [sym("ok"), ""], [sym("match"), payloadExpr, [[sym("err"), sym("e")], [sym("err"), sym("e")]], [[sym("ok"), sym("payload")], [sym("ok"), [sym("cat"), sym("tag"), [sym("encode-varint-pos"), [sym("len"), sym("payload")]], sym("payload")]]]]]]];
  }

  /** Encode a packed repeated varint field with field number num (always validating num). */
  export function protoEncodePackedVarint(num: bigint, xs: readonly bigint[]): Result<string, string> {
    return packedField(num, xs, packVarints(xs, 0n, 0n, null));
  }

  /** Decode packed repeated varints from a length-delimited byte slice with 1-2 byte fast path. */
  // local
  function unpackVarints(data: string, n: bigint, pos: bigint, count: bigint, acc: readonly bigint[]): Result<readonly bigint[], string> {
    if ((pos === n)) {
      return ok(reverse(acc));
    } else if ((count >= 1048576n)) {
      return err("packed: exceeds maximum element count");
    } else {
      const b0 = al_at(data, pos);
      if ((b0 < 128n)) {
        return unpackVarints(data, n, al_wrap((pos + 1n)), al_wrap((count + 1n)), cons(b0, acc));
      } else {
        const p1 = al_wrap((pos + 1n));
        if ((p1 >= n)) {
          return err("varint: truncated input");
        } else {
          const b1 = al_at(data, p1);
          if ((b1 < 128n)) {
            return unpackVarints(data, n, al_wrap((pos + 2n)), al_wrap((count + 1n)), cons(((b0 & 127n) | al_wrap((b1 << 7n))), acc));
          } else {
            const __xar_m = protoDecodeVarint(data, pos);
            if (false) {
              return err(e);
            }
            if (false) {
              return unpackVarints(data, n, tail(p), al_wrap((count + 1n)), cons(head(p), acc));
            }
            return null;
          }
        }
      }
    }
  }

  /** Decode a packed repeated varint payload into a list of i64 values. */
  export function protoDecodePackedVarint(data: string): Result<readonly bigint[], string> {
    if ((al_len(data) > 16777216n)) {
      return err("proto: length-delimited field exceeds 16 MiB bound");
    } else {
      return unpackVarints(data, al_len(data), 0n, 0n, null);
    }
  }

  /** Encode a list of sint64 values into packed ZigZag varint bytes, failing fast on bounds. */
  // local
  function packSint64s(xs: readonly bigint[], cnt: bigint, nbytes: bigint, acc: readonly string[]): Result<string, string> {
    if ((xs === null)) {
      return ok(bytesConcat(reverse(acc)));
    } else if ((cnt >= 1048576n)) {
      return err("packed: exceeds maximum element count");
    } else {
      const chunk = protoEncodeSint64(head(xs));
      const nextBytes = al_wrap((nbytes + al_len(chunk)));
      if ((nextBytes > 16777216n)) {
        return err("proto: length-delimited field exceeds 16 MiB bound");
      } else {
        return packSint64s(tail(xs), al_wrap((cnt + 1n)), nextBytes, cons(chunk, acc));
      }
    }
  }

  /** Encode a packed repeated sint64 field with field number num (always validating num). */
  export function protoEncodePackedSint64(num: bigint, xs: readonly bigint[]): Result<string, string> {
    return packedField(num, xs, packSint64s(xs, 0n, 0n, null));
  }

  /** Decode packed repeated sint64 values from a length-delimited byte slice. */
  // local
  function unpackSint64s(data: string, n: bigint, pos: bigint, count: bigint, acc: readonly bigint[]): Result<readonly bigint[], string> {
    if ((pos === n)) {
      return ok(reverse(acc));
    } else if ((count >= 1048576n)) {
      return err("packed: exceeds maximum element count");
    } else {
      const __xar_m = protoDecodeSint64(data, pos);
      if (false) {
        return err(e);
      }
      if (false) {
        return unpackSint64s(data, n, tail(p), al_wrap((count + 1n)), cons(head(p), acc));
      }
      return null;
    }
  }

  /** Decode a packed repeated sint64 payload into a list of i64 values. */
  export function protoDecodePackedSint64(data: string): Result<readonly bigint[], string> {
    if ((al_len(data) > 16777216n)) {
      return err("proto: length-delimited field exceeds 16 MiB bound");
    } else {
      return unpackSint64s(data, al_len(data), 0n, 0n, null);
    }
  }

  /** Encode a list of fixed32 values into packed 4-byte LE chunks, failing fast on bounds. */
  // local
  function packFixed32s(xs: readonly bigint[], cnt: bigint, acc: readonly string[]): Result<string, string> {
    if ((xs === null)) {
      return ok(bytesConcat(reverse(acc)));
    } else if ((cnt >= 1048576n)) {
      return err("packed: exceeds maximum element count");
    } else {
      return packFixed32s(tail(xs), al_wrap((cnt + 1n)), cons(protoEncodeFixed32(head(xs)), acc));
    }
  }

  /** Encode a packed repeated fixed32 field with field number num (always validating num). */
  export function protoEncodePackedFixed32(num: bigint, xs: readonly bigint[]): Result<string, string> {
    return packedField(num, xs, packFixed32s(xs, 0n, null));
  }

  /** Decode packed repeated fixed32 values from a length-delimited byte slice. */
  // local
  function unpackFixed32s(data: string, n: bigint, pos: bigint, count: bigint, acc: readonly bigint[]): Result<readonly bigint[], string> {
    if ((pos === n)) {
      return ok(reverse(acc));
    } else if ((count >= 1048576n)) {
      return err("packed: exceeds maximum element count");
    } else {
      const __xar_m = protoDecodeFixed32(data, pos);
      if (false) {
        return err(e);
      }
      if (false) {
        return unpackFixed32s(data, n, tail(p), al_wrap((count + 1n)), cons(head(p), acc));
      }
      return null;
    }
  }

  /** Decode a packed repeated fixed32 payload into a list of unsigned 32-bit i64 values. */
  export function protoDecodePackedFixed32(data: string): Result<readonly bigint[], string> {
    if ((al_len(data) > 16777216n)) {
      return err("proto: length-delimited field exceeds 16 MiB bound");
    } else if ((!(al_mod(al_len(data), 4n) === 0n))) {
      return err("packed fixed32: byte length is not a multiple of 4");
    } else {
      return unpackFixed32s(data, al_len(data), 0n, 0n, null);
    }
  }

  /** Encode a list of fixed64 values into packed 8-byte LE chunks, failing fast on bounds. */
  // local
  function packFixed64s(xs: readonly bigint[], cnt: bigint, acc: readonly string[]): Result<string, string> {
    if ((xs === null)) {
      return ok(bytesConcat(reverse(acc)));
    } else if ((cnt >= 1048576n)) {
      return err("packed: exceeds maximum element count");
    } else {
      return packFixed64s(tail(xs), al_wrap((cnt + 1n)), cons(protoEncodeFixed64(head(xs)), acc));
    }
  }

  /** Encode a packed repeated fixed64 field with field number num (always validating num). */
  export function protoEncodePackedFixed64(num: bigint, xs: readonly bigint[]): Result<string, string> {
    return packedField(num, xs, packFixed64s(xs, 0n, null));
  }

  /** Decode packed repeated fixed64 values from a length-delimited byte slice. */
  // local
  function unpackFixed64s(data: string, n: bigint, pos: bigint, count: bigint, acc: readonly bigint[]): Result<readonly bigint[], string> {
    if ((pos === n)) {
      return ok(reverse(acc));
    } else if ((count >= 1048576n)) {
      return err("packed: exceeds maximum element count");
    } else {
      const __xar_m = protoDecodeFixed64(data, pos);
      if (false) {
        return err(e);
      }
      if (false) {
        return unpackFixed64s(data, n, tail(p), al_wrap((count + 1n)), cons(head(p), acc));
      }
      return null;
    }
  }

  /** Decode a packed repeated fixed64 payload into a list of i64 values. */
  export function protoDecodePackedFixed64(data: string): Result<readonly bigint[], string> {
    if ((al_len(data) > 16777216n)) {
      return err("proto: length-delimited field exceeds 16 MiB bound");
    } else if ((!(al_mod(al_len(data), 8n) === 0n))) {
      return err("packed fixed64: byte length is not a multiple of 8");
    } else {
      return unpackFixed64s(data, al_len(data), 0n, 0n, null);
    }
  }

  /**
   * Skip a single field value starting at pos given its decoded wire-type, returning next offset.
   * Rejects negative or out-of-range offsets for every wire type before any arithmetic.
   */
  export function protoSkipField(buf: string, pos: bigint, wireType: bigint): Result<bigint, string> {
    const n = al_len(buf);
    if (((pos < 0n) || (pos > n))) {
      return err("skip: offset out of range");
    } else if ((wireType === 0n)) {
      const __xar_m = protoDecodeVarintU64(buf, pos);
      if (false) {
        return err(e);
      }
      if (false) {
        return ok(tail(p));
      }
      return null;
    } else if ((wireType === 1n)) {
      if (al_truthy(spanOk(pos, 8n, n))) {
        return ok(al_wrap((pos + 8n)));
      } else {
        return err("skip: truncated fixed64");
      }
    } else if ((wireType === 2n)) {
      const __xar_m = protoDecodeVarintU64(buf, pos);
      if (false) {
        return err(e);
      }
      if (false) {
        const u = head(p);
        const start = tail(p);
        if (((!(protou64Hi(u) === 0n)) || (protou64Lo(u) > 16777216n))) {
          return err("skip: length-delimited size exceeds 16 MiB bound");
        } else {
          const end = al_wrap((start + protou64Lo(u)));
          if ((end > n)) {
            return err("skip: truncated length-delimited field");
          } else {
            return ok(end);
          }
        }
      }
      return null;
    } else if ((wireType === 5n)) {
      if (al_truthy(spanOk(pos, 4n, n))) {
        return ok(al_wrap((pos + 4n)));
      } else {
        return err("skip: truncated fixed32");
      }
    } else {
      return err("skip: unsupported wire type");
    }
  }

  /**
   * Single decoded Protobuf field result returned to decode-msg-loop so the message decoder loop
   * stays strictly self-tail-recursive (O(1) stack on Wasm32 --wasm-no-tail-call).
   */
  export type PbFieldRes = { tag: "PbFieldOk"; field: ProtoField; next: bigint } | { tag: "PbFieldErr"; err: string };
  export function PbFieldOk(field: ProtoField, next: bigint): PbFieldRes { return { tag: "PbFieldOk", field, next }; }
  export function PbFieldErr(err: string): PbFieldRes { return { tag: "PbFieldErr", err }; }

  /** Decode one field value given validated field number and wire type, returning PbFieldRes. */
  // local
  function decodeFieldValue(buf: string, n: bigint, pos: bigint, fnum: bigint, wtype: bigint): PbFieldRes {
    if ((wtype === 0n)) {
      if ((pos >= n)) {
        return PbFieldErr("varint: truncated input");
      } else {
        const b0 = al_at(buf, pos);
        if ((b0 < 128n)) {
          return PbFieldOk(makeProtofield(fnum, 0n, PbVarint(makeProtou64(0n, b0))), al_wrap((pos + 1n)));
        } else {
          const p1 = al_wrap((pos + 1n));
          if ((p1 >= n)) {
            return PbFieldErr("varint: truncated input");
          } else {
            const b1 = al_at(buf, p1);
            if ((b1 < 128n)) {
              return PbFieldOk(
                makeProtofield(fnum, 0n, PbVarint(makeProtou64(0n, ((b0 & 127n) | al_wrap((b1 << 7n)))))),
                al_wrap((pos + 2n))
              );
            } else {
              const __xar_m = protoDecodeVarintU64(buf, pos);
              if (false) {
                return PbFieldErr(e);
              }
              if (false) {
                return PbFieldOk(makeProtofield(fnum, 0n, PbVarint(head(p))), tail(p));
              }
              return null;
            }
          }
        }
      }
    } else if ((wtype === 1n)) {
      if ((!(al_truthy(spanOk(pos, 8n, n))))) {
        return PbFieldErr("fixed64: truncated input");
      } else {
        const lo = bytesU32At(buf, pos);
        const hi = bytesU32At(buf, al_wrap((pos + 4n)));
        return PbFieldOk(makeProtofield(fnum, 1n, PbFixed64(makeProtou64(hi, lo))), al_wrap((pos + 8n)));
      }
    } else if ((wtype === 2n)) {
      if ((pos >= n)) {
        return PbFieldErr("varint: truncated input");
      } else {
        const b0 = al_at(buf, pos);
        if ((b0 < 128n)) {
          const start = al_wrap((pos + 1n));
          const end = al_wrap((start + b0));
          if ((end > n)) {
            return PbFieldErr("proto: truncated length-delimited field");
          } else {
            return PbFieldOk(makeProtofield(fnum, 2n, PbBytes(al_sub(buf, start, end))), end);
          }
        } else {
          const __xar_m = protoDecodeVarintU64(buf, pos);
          if (false) {
            return PbFieldErr(e);
          }
          if (false) {
            const u = head(p);
            const start = tail(p);
            if (((!(protou64Hi(u) === 0n)) || (protou64Lo(u) > 16777216n))) {
              return PbFieldErr("proto: length-delimited field exceeds 16 MiB bound");
            } else {
              const end = al_wrap((start + protou64Lo(u)));
              if ((end > n)) {
                return PbFieldErr("proto: truncated length-delimited field");
              } else {
                return PbFieldOk(makeProtofield(fnum, 2n, PbBytes(al_sub(buf, start, end))), end);
              }
            }
          }
          return null;
        }
      }
    } else if ((wtype === 5n)) {
      if ((!(al_truthy(spanOk(pos, 4n, n))))) {
        return PbFieldErr("fixed32: truncated input");
      } else {
        return PbFieldOk(makeProtofield(fnum, 5n, PbFixed32(bytesU32At(buf, pos))), al_wrap((pos + 4n)));
      }
    } else {
      return PbFieldErr("proto: unsupported wire type");
    }
  }

  /**
   * Iteratively decode all fields in a Protobuf message buffer up to PB-MAX-FIELDS, fast-pathing
   * single-byte tags (field numbers 1..15) while staying strictly self-tail-recursive
   * (O(1) stack on Wasm32 --wasm-no-tail-call).
   */
  // local
  function decodeMsgLoop(buf: string, n: bigint, pos: bigint, count: bigint, acc: readonly ProtoField[]): Result<readonly ProtoField[], string> {
    if ((pos === n)) {
      return ok(reverse(acc));
    } else if ((count >= 1048576n)) {
      return err("proto: exceeds maximum field count");
    } else {
      const tb = al_at(buf, pos);
      if ((tb < 128n)) {
        const fnum = (tb >> 3n);
        const wtype = (tb & 7n);
        if ((fnum < 1n)) {
          return err("tag: field number out of valid range 1..536870911");
        } else if (((wtype === 3n) || (wtype === 4n))) {
          return err("tag: deprecated group wire types 3 and 4 are unsupported");
        } else if (((!(wtype === 0n)) && (!(wtype === 1n)) && (!(wtype === 2n)) && (!(wtype === 5n)))) {
          return err("tag: invalid wire type");
        } else {
          const __xar_m = decodeFieldValue(buf, n, al_wrap((pos + 1n)), fnum, wtype);
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "PbFieldErr")) {
            const e = __xar_m.err;
            return err(e);
          }
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "PbFieldOk")) {
            const fld = __xar_m.field;
            const nxt = __xar_m.next;
            return decodeMsgLoop(buf, n, nxt, al_wrap((count + 1n)), cons(fld, acc));
          }
          return null;
        }
      } else {
        const __xar_m = protoDecodeTag(buf, pos);
        if (false) {
          return err(e);
        }
        if (false) {
          const __xar_m_2 = decodeFieldValue(buf, n, tail(tp), head(head(tp)), tail(head(tp)));
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "PbFieldErr")) {
            const e = __xar_m_2.err;
            return err(e);
          }
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "PbFieldOk")) {
            const fld = __xar_m_2.field;
            const nxt = __xar_m_2.next;
            return decodeMsgLoop(buf, n, nxt, al_wrap((count + 1n)), cons(fld, acc));
          }
          return null;
        }
        return null;
      }
    }
  }

  /** Decode an embedded Protobuf submessage while enforcing the maximum recursion depth. */
  export function protoDecodeSubmessage(buf: string, depth: bigint): Result<readonly ProtoField[], string> {
    if ((depth < 0n)) {
      return err("proto: negative recursion depth");
    } else if ((depth > 64n)) {
      return err("proto: exceeds maximum nesting depth (64)");
    } else if ((al_len(buf) > 16777216n)) {
      return err("proto: message exceeds 16 MiB bound");
    } else {
      return decodeMsgLoop(buf, al_len(buf), 0n, 0n, null);
    }
  }

  /** Decode a top-level Protobuf binary message into an ordered list of ProtoField records. */
  export function protoDecodeMessage(buf: string): Result<readonly ProtoField[], string> {
    return protoDecodeSubmessage(buf, 0n);
  }

  /** Return the last field matching field number num (Proto3 singular last-wins semantics), or nil. */
  // local
  function findFieldLoop(fields: readonly ProtoField[], num: bigint, found: ProtoField | null): ProtoField | null {
    if ((fields === null)) {
      return found;
    } else {
      const f = head(fields);
      return findFieldLoop(tail(fields), num, ((protofieldNum(f) === num) ? f : found));
    }
  }

  /** Find the last ProtoField with field number num, or nil if absent. */
  export function protoFindField(fields: readonly ProtoField[], num: bigint): ProtoField | null {
    return findFieldLoop(fields, num, null);
  }

  /** Collect all ProtoFields matching field number num in wire order. */
  // local
  function findAllLoop(fields: readonly ProtoField[], num: bigint, acc: readonly ProtoField[]): readonly ProtoField[] {
    if ((fields === null)) {
      return reverse(acc);
    } else {
      const f = head(fields);
      return findAllLoop(tail(fields), num, ((protofieldNum(f) === num) ? cons(f, acc) : acc));
    }
  }

  /** Return all ProtoFields with field number num in wire order. */
  export function protoFindAllFields(fields: readonly ProtoField[], num: bigint): readonly ProtoField[] {
    return findAllLoop(fields, num, null);
  }

  /** Encode a gRPC 5-byte length-prefixed frame: compressed(1) + big-endian len(4) + payload. */
  export function grpcEncodeFrame(compressed: boolean, payload: string): Result<string, string> {
    const n = al_len(payload);
    if ((n > 16777216n)) {
      return err("grpc: payload exceeds 16 MiB bound");
    } else {
      return ok((bytesByte((al_truthy(compressed) ? 1n : 0n)) + encodeU32Be(n) + payload));
    }
  }

  /** Decode one gRPC 5-byte frame starting at pos, returning (Ok (cons GrpcFrame next-pos)). */
  export function grpcDecodeFrameAt(buf: string, pos: bigint): Result<[GrpcFrame, bigint], string> {
    const n = al_len(buf);
    if ((pos < 0n)) {
      return err("grpc: negative offset");
    } else if ((!(al_truthy(spanOk(pos, 5n, n))))) {
      return err("incomplete: gRPC 5-byte header truncated");
    } else {
      const cflag = al_at(buf, pos);
      const plen = decodeU32Be(buf, al_wrap((pos + 1n)));
      if (((!(cflag === 0n)) && (!(cflag === 1n)))) {
        return err("grpc: invalid compressed flag (must be 0 or 1)");
      } else if ((plen > 16777216n)) {
        return err("grpc: frame length exceeds 16 MiB bound");
      } else if ((plen > al_wrap((n - al_wrap((pos + 5n)))))) {
        return err("incomplete: gRPC payload truncated");
      } else {
        const start = al_wrap((pos + 5n));
        const end = al_wrap((start + plen));
        return ok(cons(makeGrpcframe(al_bool((cflag === 1n)), al_sub(buf, start, end)), end));
      }
    }
  }

  /** Decode a single complete gRPC frame from buf, failing if trailing bytes remain. */
  export function grpcDecodeFrame(buf: string): Result<GrpcFrame, string> {
    const __xar_m = grpcDecodeFrameAt(buf, 0n);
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
  function grpcDecodeStreamLoop(buf: string, n: bigint, pos: bigint, count: bigint, acc: readonly GrpcFrame[]): Result<readonly GrpcFrame[], string> {
    if ((pos === n)) {
      return ok(reverse(acc));
    } else if ((count >= 1048576n)) {
      return err("grpc: exceeds maximum frame count");
    } else {
      const __xar_m = grpcDecodeFrameAt(buf, pos);
      if (false) {
        return err(e);
      }
      if (false) {
        return grpcDecodeStreamLoop(buf, n, tail(p), al_wrap((count + 1n)), cons(head(p), acc));
      }
      return null;
    }
  }

  /** Decode all gRPC 5-byte length-prefixed frames from buf, failing closed on any truncation. */
  export function grpcDecodeStream(buf: string): Result<readonly GrpcFrame[], string> {
    return grpcDecodeStreamLoop(buf, al_len(buf), 0n, 0n, null);
  }

}

