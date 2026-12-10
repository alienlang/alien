'use strict';
// No packages: the benchmark subset is decoded into values before re-encoding.
const fs = require('node:fs');
const { isUtf8 } = require('node:buffer');
const [U, N, B, S, A, M, T, FALSE, TRUE, NIL, F] = Array.from({length: 11}, (_, i) => i);

class Reader {
  constructor(buf) { this.buf = buf; this.p = 0; }
  byte() { return this.buf.readUInt8(this.p++); }
  take(n) {
    if (n > this.buf.length - this.p) throw Error('truncated input');
    const s = this.buf.subarray(this.p, this.p + n);
    this.p += n;
    return s;
  }
  word(n, le = false) {
    const p = this.p;
    this.p += n;
    if (n === 8) return le ? this.buf.readBigUInt64LE(p) : this.buf.readBigUInt64BE(p);
    return le ? this.buf.readUIntLE(p, n) : this.buf.readUIntBE(p, n);
  }
  varint() {
    // All schema varints are at most 2^36 in this workload (fixed64 uses BigInt).
    let v = 0;
    for (let power = 1; power < 2 ** 49; power *= 128) {
      const b = this.byte();
      v += (b & 127) * power;
      if (b < 128) return v;
    }
    throw Error('outside benchmark varint range');
  }
  text(n) {
    const s = this.take(n);
    if (!isUtf8(s)) throw Error('invalid UTF-8');
    return s;
  }
}

class Writer {
  constructor(cap) { this.buf = Buffer.allocUnsafe(cap); this.p = 0; }
  byte(x) { this.buf.writeUInt8(x, this.p++); }
  word(v, n, le = false) {
    if (n === 8) {
      if (le) this.buf.writeBigUInt64LE(BigInt(v), this.p);
      else this.buf.writeBigUInt64BE(BigInt(v), this.p);
    } else if (le) this.buf.writeUIntLE(v, this.p, n);
    else this.buf.writeUIntBE(v, this.p, n);
    this.p += n;
  }
  varint(v) {
    while (v >= 128) { this.byte((v % 128) + 128); v = Math.floor(v / 128); }
    this.byte(v);
  }
  append(s) {
    if (s.copy(this.buf, this.p) !== s.length) throw Error('output overflow');
    this.p += s.length;
  }
}

const vlen = v => { let n = 1; while (v >= 128) { v = Math.floor(v / 128); n++; } return n; };
const nested = (level, tag) => (level === 0 && tag === 10) || (level === 1 && tag === 74);
const packed = (level, tag) => level === 1 && tag === 50;
const zigzag = (level, tag) => level === 1 && tag === 16;
const zz = v => v < 0 ? -v * 2 - 1 : v * 2;

function pbDecode(r, end, level) {
  const fields = [];
  let size = 0;
  while (r.p < end) {
    const tag = r.varint();
    const wire = tag & 7;
    let value, n;
    if (wire === 0) {
      const raw = r.varint();
      value = zigzag(level, tag) ? (raw % 2 ? -(raw + 1) / 2 : raw / 2) : raw;
      n = vlen(raw);
    } else if (wire === 1 || wire === 5) {
      n = wire === 1 ? 8 : 4;
      value = r.word(n, true);
    } else if (wire === 2) {
      const len = r.varint();
      const stop = r.p + len;
      if (stop > end) throw Error('truncated nested field');
      if (nested(level, tag)) {
        value = pbDecode(r, stop, level + 1);
        n = value.size;
      } else if (packed(level, tag)) {
        value = [];
        n = 0;
        while (r.p < stop) { const x = r.varint(); value.push(x); n += vlen(x); }
        if (r.p !== stop) throw Error('truncated packed value');
      } else {
        value = (level === 1 && tag === 58) || (level === 2 && tag === 10) ? r.text(len) : r.take(len);
        n = value.length;
      }
    } else throw Error('unsupported protobuf wire type');
    size += vlen(tag) + n + (wire === 2 ? vlen(n) : 0);
    fields.push({ tag, n, value });
  }
  if (r.p !== end) throw Error('protobuf message overruns boundary');
  return { fields, size };
}

function pbEncode(w, { fields }, level) {
  for (const { tag, n, value } of fields) {
    w.varint(tag);
    switch (tag & 7) {
      case 0: w.varint(zigzag(level, tag) ? zz(value) : value); break;
      case 1: case 5: w.word(value, n, true); break;
      case 2:
        w.varint(n);
        if (nested(level, tag)) pbEncode(w, value, level + 1);
        else if (packed(level, tag)) for (const x of value) w.varint(x);
        else w.append(value);
        break;
    }
  }
}

function children(r, n, map, cb) {
  const read = cb ? cbDecode : mpDecode;
  const items = [];
  let prior;
  while (n < 0 ? r.buf[r.p] !== 255 : items.length < n) {
    const item = read(r);
    if (map) {
      const [kind, key] = item;
      if (kind !== S || (prior && (cb ? (prior.length - key.length || prior.compare(key)) : prior.compare(key)) >= 0)) {
        throw Error('expected ordered unique text keys');
      }
      prior = key;
      items.push([item, read(r)]);
    } else items.push(item);
  }
  if (n < 0) r.p++;
  return items;
}

function mpDecode(r) {
  const t = r.byte();
  if (t < 128) return [U, t];
  if (t >= 224) return [N, 255 - t];
  if (t < 160) return [t < 144 ? M : A, children(r, t & 15, t < 144, false)];
  if (t < 192) return [S, r.text(t & 31)];
  if (t === 192) return [NIL, 0];
  if (t === 194 || t === 195) return [FALSE + (t - 194), 0];
  if (t >= 196 && t <= 198) return [B, r.take(r.word(1 << (t - 196)))];
  if (t === 203) return [F, r.word(8)];
  if (t >= 204 && t <= 207) return [U, r.word(1 << (t - 204))];
  if (t >= 208 && t <= 211) {
    const w = 1 << (t - 208), x = r.word(w);
    return w === 8 ? (x >= 2n ** 63n ? [N, 2n ** 64n - 1n - x] : [U, x])
      : (x >= 2 ** (8 * w - 1) ? [N, 2 ** (8 * w) - 1 - x] : [U, x]);
  }
  if (t >= 217 && t <= 219) return [S, r.text(r.word(1 << (t - 217)))];
  if (t >= 220 && t <= 223) return [t < 222 ? A : M, children(r, r.word(2 << (t & 1)), t >= 222, false)];
  throw Error('unsupported MessagePack tag');
}

function cbDecode(r) {
  const t = r.byte(), kind = t >> 5, ai = t & 31;
  if (t >= 244 && t <= 246) return [FALSE + (t - 244), 0];
  if (t === 251) return [F, r.word(8)];
  if (ai === 31 && (kind === A || kind === M)) return [kind, children(r, -1, kind === M, true)];
  if (ai >= 28 || kind > T) throw Error('unsupported CBOR head');
  const n = ai < 24 ? ai : r.word(1 << (ai - 24));
  if (kind <= N) return [kind, n];
  if (kind === T) return [T, [n, cbDecode(r)]];
  if (typeof n !== 'number') throw Error('length outside benchmark range');
  if (kind === A || kind === M) return [kind, children(r, n, kind === M, true)];
  return [kind, kind === S ? r.text(n) : r.take(n)];
}

function cbHead(w, k, n) {
  const b = k << 5;
  if (n < 24) w.byte(b | Number(n));
  else if (n < 256) { w.byte(b | 24); w.word(Number(n), 1); }
  else if (n < 65536) { w.byte(b | 25); w.word(Number(n), 2); }
  else if (n < 2 ** 32) { w.byte(b | 26); w.word(Number(n), 4); }
  else { w.byte(b | 27); w.word(n, 8); }
}

function mpHead(w, k, n) {
  if (k === U && n < 128) { w.byte(Number(n)); return; }
  if (k === N && n < 32) { w.byte(255 - Number(n)); return; }
  if (k === S && n < 32) { w.byte(160 + n); return; }
  if ((k === A || k === M) && n < 16) { w.byte((k === A ? 144 : 128) + n); return; }
  let p = n < 256 ? 0 : n < 65536 ? 1 : n < 2 ** 32 ? 2 : 3;
  if (k === N) {
    p = n < 128 ? 0 : n < 32768 ? 1 : n < 2 ** 31 ? 2 : 3;
    n = p === 3 ? 2n ** 64n - 1n - BigInt(n) : 2 ** (8 << p) - 1 - Number(n);
  }
  if (k === A || k === M) {
    p = Math.max(1, p);
    w.byte((k === A ? 220 : 222) + p - 1);
  } else w.byte([204, 208, 196, 217][k] + p);
  w.word(p === 3 ? n : Number(n), 1 << p);
}

function encode(w, [kind, value], cb) {
  const head = cb ? cbHead : mpHead;
  if (kind <= N) head(w, kind, value);
  else if (kind <= S) { head(w, kind, value.length); w.append(value); }
  else if (kind === A) {
    head(w, kind, value.length);
    for (const item of value) encode(w, item, cb);
  } else if (kind === M) {
    head(w, kind, value.length);
    for (const [k, v] of value) { encode(w, k, cb); encode(w, v, cb); }
  } else if (kind === T) { head(w, kind, value[0]); encode(w, value[1], cb); }
  else if (kind === F) { w.byte(cb ? 251 : 203); w.word(value, 8); }
  else w.byte((cb ? [244, 245, 246] : [194, 195, 192])[kind - FALSE]);
}

const [codec, source, verify] = process.argv.slice(2);
const r = new Reader(fs.readFileSync(source));
const w = new Writer(r.buf.length);
if (codec === 'protobuf') pbEncode(w, pbDecode(r, r.buf.length, 0), 0);
else if (codec === 'msgpack') encode(w, mpDecode(r), false);
else if (codec === 'cbor' || codec === 'cbor-det') encode(w, cbDecode(r), true);
else throw Error('unknown wire workload');
if (r.p !== r.buf.length) throw Error('trailing input');
const result = w.buf.subarray(0, w.p);
if (verify) fs.writeFileSync(verify, result);
else {
  let digest = 0;
  for (let i = 0; i < 64; i++) digest = (digest * 33 + result[Math.floor(i * (w.p - 1) / 63)]) & 0x7fffffff;
  console.log(`${w.p} ${digest}`);
}
