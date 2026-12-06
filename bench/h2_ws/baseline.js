// bench/h2_ws/baseline.js -- Node (no npm packages) arm of the HPACK / HTTP/2 frame / WebSocket benchmark.
// Usage: node baseline.js hpack - [OUT] | node baseline.js h2frames FILE [OUT] | node baseline.js ws FILE [OUT]
// Same canonical algorithms as driver.aln and baseline.c (see README.md); prints "<signature> ns=<codec ns>" or
// writes the full output to OUT. Header strings are latin1 JS strings; lookups use Maps holding the newest id.
'use strict';
const fs = require('fs');

const HC = new Uint32Array([
  0x1ff8, 0x7fffd8, 0xfffffe2, 0xfffffe3, 0xfffffe4, 0xfffffe5, 0xfffffe6, 0xfffffe7, 0xfffffe8, 0xffffea, 0x3ffffffc, 0xfffffe9,
  0xfffffea, 0x3ffffffd, 0xfffffeb, 0xfffffec, 0xfffffed, 0xfffffee, 0xfffffef, 0xffffff0, 0xffffff1, 0xffffff2, 0x3ffffffe, 0xffffff3,
  0xffffff4, 0xffffff5, 0xffffff6, 0xffffff7, 0xffffff8, 0xffffff9, 0xffffffa, 0xffffffb, 0x14, 0x3f8, 0x3f9, 0xffa,
  0x1ff9, 0x15, 0xf8, 0x7fa, 0x3fa, 0x3fb, 0xf9, 0x7fb, 0xfa, 0x16, 0x17, 0x18,
  0x0, 0x1, 0x2, 0x19, 0x1a, 0x1b, 0x1c, 0x1d, 0x1e, 0x1f, 0x5c, 0xfb,
  0x7ffc, 0x20, 0xffb, 0x3fc, 0x1ffa, 0x21, 0x5d, 0x5e, 0x5f, 0x60, 0x61, 0x62,
  0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a, 0x6b, 0x6c, 0x6d, 0x6e,
  0x6f, 0x70, 0x71, 0x72, 0xfc, 0x73, 0xfd, 0x1ffb, 0x7fff0, 0x1ffc, 0x3ffc, 0x22,
  0x7ffd, 0x3, 0x23, 0x4, 0x24, 0x5, 0x25, 0x26, 0x27, 0x6, 0x74, 0x75,
  0x28, 0x29, 0x2a, 0x7, 0x2b, 0x76, 0x2c, 0x8, 0x9, 0x2d, 0x77, 0x78,
  0x79, 0x7a, 0x7b, 0x7ffe, 0x7fc, 0x3ffd, 0x1ffd, 0xffffffc, 0xfffe6, 0x3fffd2, 0xfffe7, 0xfffe8,
  0x3fffd3, 0x3fffd4, 0x3fffd5, 0x7fffd9, 0x3fffd6, 0x7fffda, 0x7fffdb, 0x7fffdc, 0x7fffdd, 0x7fffde, 0xffffeb, 0x7fffdf,
  0xffffec, 0xffffed, 0x3fffd7, 0x7fffe0, 0xffffee, 0x7fffe1, 0x7fffe2, 0x7fffe3, 0x7fffe4, 0x1fffdc, 0x3fffd8, 0x7fffe5,
  0x3fffd9, 0x7fffe6, 0x7fffe7, 0xffffef, 0x3fffda, 0x1fffdd, 0xfffe9, 0x3fffdb, 0x3fffdc, 0x7fffe8, 0x7fffe9, 0x1fffde,
  0x7fffea, 0x3fffdd, 0x3fffde, 0xfffff0, 0x1fffdf, 0x3fffdf, 0x7fffeb, 0x7fffec, 0x1fffe0, 0x1fffe1, 0x3fffe0, 0x1fffe2,
  0x7fffed, 0x3fffe1, 0x7fffee, 0x7fffef, 0xfffea, 0x3fffe2, 0x3fffe3, 0x3fffe4, 0x7ffff0, 0x3fffe5, 0x3fffe6, 0x7ffff1,
  0x3ffffe0, 0x3ffffe1, 0xfffeb, 0x7fff1, 0x3fffe7, 0x7ffff2, 0x3fffe8, 0x1ffffec, 0x3ffffe2, 0x3ffffe3, 0x3ffffe4, 0x7ffffde,
  0x7ffffdf, 0x3ffffe5, 0xfffff1, 0x1ffffed, 0x7fff2, 0x1fffe3, 0x3ffffe6, 0x7ffffe0, 0x7ffffe1, 0x3ffffe7, 0x7ffffe2, 0xfffff2,
  0x1fffe4, 0x1fffe5, 0x3ffffe8, 0x3ffffe9, 0xffffffd, 0x7ffffe3, 0x7ffffe4, 0x7ffffe5, 0xfffec, 0xfffff3, 0xfffed, 0x1fffe6,
  0x3fffe9, 0x1fffe7, 0x1fffe8, 0x7ffff3, 0x3fffea, 0x3fffeb, 0x1ffffee, 0x1ffffef, 0xfffff4, 0xfffff5, 0x3ffffea, 0x7ffff4,
  0x3ffffeb, 0x7ffffe6, 0x3ffffec, 0x3ffffed, 0x7ffffe7, 0x7ffffe8, 0x7ffffe9, 0x7ffffea, 0x7ffffeb, 0xffffffe, 0x7ffffec, 0x7ffffed,
  0x7ffffee, 0x7ffffef, 0x7fffff0, 0x3ffffee, 0x3fffffff]);
const HL = new Uint8Array([
  13, 23, 28, 28, 28, 28, 28, 28, 28, 24, 30, 28, 28, 30, 28, 28, 28, 28, 28, 28, 28, 28, 30, 28, 28, 28, 28, 28, 28, 28, 28, 28,
  6, 10, 10, 12, 13, 6, 8, 11, 10, 10, 8, 11, 8, 6, 6, 6, 5, 5, 5, 6, 6, 6, 6, 6, 6, 6, 7, 8, 15, 6, 12, 10,
  13, 6, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 8, 7, 8, 13, 19, 13, 14, 6,
  15, 5, 6, 5, 6, 5, 6, 6, 6, 5, 7, 7, 6, 6, 6, 5, 6, 7, 6, 5, 5, 6, 7, 7, 7, 7, 7, 15, 11, 14, 13, 28,
  20, 22, 20, 20, 22, 22, 22, 23, 22, 23, 23, 23, 23, 23, 24, 23, 24, 24, 22, 23, 24, 23, 23, 23, 23, 21, 22, 23, 22, 23, 23, 24,
  22, 21, 20, 22, 22, 23, 23, 21, 23, 22, 22, 24, 21, 22, 23, 23, 21, 21, 22, 21, 23, 22, 23, 23, 20, 22, 22, 22, 23, 22, 22, 23,
  26, 26, 20, 19, 22, 23, 22, 25, 26, 26, 26, 27, 27, 26, 24, 25, 19, 21, 26, 27, 27, 26, 27, 24, 21, 21, 26, 26, 28, 27, 27, 27,
  20, 24, 20, 21, 22, 21, 21, 23, 22, 22, 25, 25, 24, 24, 26, 23, 26, 27, 26, 26, 27, 27, 27, 27, 27, 28, 27, 27, 27, 27, 27, 26,
  30]);

function die(m) { process.stderr.write('baseline.js: ' + m + '\n'); process.exit(1); }
const now = () => process.hrtime.bigint();
const POW2 = []; for (let i = 0; i <= 40; i++) POW2.push(2 ** i);

// ---------------- Huffman ----------------
function huffLen(s) { let bits = 0; for (let i = 0; i < s.length; i++) bits += HL[s.charCodeAt(i)]; return (bits + 7) >> 3; }
function huffEnc(out, o, s) {
  let acc = 0, nb = 0;
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i), l = HL[c];
    acc = acc * POW2[l] + HC[c]; nb += l;
    while (nb >= 8) { nb -= 8; const d = POW2[nb], q = Math.floor(acc / d); out[o++] = q & 255; acc -= q * d; }
  }
  if (nb > 0) out[o++] = ((acc << (8 - nb)) | (0xff >> nb)) & 255;
  return o;
}
let HN, HS, HF; // nibble FSM: next state, symbol, flags (1 emit, 2 accept, 4 fail)
function huffBuild() {
  const tree = [], sym = [];
  for (let i = 0; i < 1024; i++) { tree.push([-1, -1]); sym.push(-1); }
  let nodes = 1;
  for (let s = 0; s < 257; s++) {
    let node = 0;
    for (let k = HL[s] - 1; k >= 0; k--) {
      const bit = Math.floor(HC[s] / POW2[k]) & 1;
      if (tree[node][bit] < 0) tree[node][bit] = nodes++;
      node = tree[node][bit];
    }
    sym[node] = s;
  }
  const id = new Int32Array(1024).fill(-1); let n = 0;
  for (let i = 0; i < nodes; i++) if (sym[i] < 0) id[i] = n++;
  const depth = new Int32Array(1024), ones = new Uint8Array(1024); ones[0] = 1;
  for (let i = 0; i < nodes; i++) for (let b = 0; b < 2; b++) {
    const c = tree[i][b]; if (c >= 0) { depth[c] = depth[i] + 1; ones[c] = ones[i] && b === 1 ? 1 : 0; }
  }
  HN = new Uint16Array(n * 16); HS = new Uint8Array(n * 16); HF = new Uint8Array(n * 16);
  for (let i = 0; i < nodes; i++) {
    if (sym[i] >= 0) continue;
    for (let nib = 0; nib < 16; nib++) {
      let node = i, flags = 0, sy = 0, fail = false;
      for (let k = 3; k >= 0; k--) {
        const c = tree[node][(nib >> k) & 1];
        if (c < 0) { fail = true; break; }
        node = c;
        if (sym[node] >= 0) { if (sym[node] === 256) { fail = true; break; } sy = sym[node]; flags |= 1; node = 0; }
      }
      const x = id[i] * 16 + nib;
      if (fail) { HF[x] = 4; continue; }
      HN[x] = id[node]; HS[x] = sy; HF[x] = flags | (ones[node] && depth[node] < 8 ? 2 : 0);
    }
  }
}
const DEC = Buffer.alloc(1 << 16);
function huffDec(s, start, end) {
  let state = 0, accept = true, o = 0;
  for (let i = start; i < end; i++) {
    const c = s[i], a = state * 16 + (c >> 4);
    if (HF[a] & 4) return null;
    if (HF[a] & 1) DEC[o++] = HS[a];
    const b = HN[a] * 16 + (c & 15);
    if (HF[b] & 4) return null;
    if (HF[b] & 1) DEC[o++] = HS[b];
    state = HN[b]; accept = (HF[b] & 2) !== 0;
  }
  return accept ? DEC.latin1Slice(0, o) : null;
}

// ---------------- HPACK tables ----------------
const SN = [':authority', ':method', ':method', ':path', ':path', ':scheme', ':scheme', ':status', ':status', ':status',
  ':status', ':status', ':status', ':status', 'accept-charset', 'accept-encoding', 'accept-language', 'accept-ranges',
  'accept', 'access-control-allow-origin', 'age', 'allow', 'authorization', 'cache-control', 'content-disposition',
  'content-encoding', 'content-language', 'content-length', 'content-location', 'content-range', 'content-type', 'cookie',
  'date', 'etag', 'expect', 'expires', 'from', 'host', 'if-match', 'if-modified-since', 'if-none-match', 'if-range',
  'if-unmodified-since', 'last-modified', 'link', 'location', 'max-forwards', 'proxy-authenticate', 'proxy-authorization',
  'range', 'referer', 'refresh', 'retry-after', 'server', 'set-cookie', 'strict-transport-security', 'transfer-encoding',
  'user-agent', 'vary', 'via', 'www-authenticate'];
const SV = ['', 'GET', 'POST', '/', '/index.html', 'http', 'https', '200', '204', '206', '304', '400', '404', '500', '',
  'gzip, deflate'];
const sval = (i) => (i < 16 ? SV[i] : '');
const SNAME = new Map(), SPAIR = new Map();
for (let i = 60; i >= 0; i--) { SNAME.set(SN[i], i + 1); SPAIR.set(SN[i] + '\0' + sval(i), i + 1); }

class Table {
  constructor() { this.names = new Array(256); this.values = new Array(256); this.inserted = 0; this.count = 0; this.size = 0; this.cap = 4096; this.byName = new Map(); this.byPair = new Map(); }
  evict(target, indexed) {
    while (this.size > target && this.count > 0) {
      const id = this.inserted - this.count + 1, slot = id & 255, n = this.names[slot], v = this.values[slot];
      this.size -= n.length + v.length + 32; this.count--;
      if (indexed) {
        if (this.byName.get(n) === id) this.byName.delete(n);
        const pk = n + '\0' + v; if (this.byPair.get(pk) === id) this.byPair.delete(pk);
      }
      this.names[slot] = this.values[slot] = undefined;
    }
  }
  insert(n, v, indexed) {
    const sz = n.length + v.length + 32;
    if (sz > this.cap) { this.evict(0, indexed); return; }
    this.evict(this.cap - sz, indexed);
    const id = ++this.inserted, slot = id & 255;
    this.names[slot] = n; this.values[slot] = v; this.count++; this.size += sz;
    if (indexed) { this.byName.set(n, id); this.byPair.set(n + '\0' + v, id); }
  }
}
function pushInt(b, o, flags, n, v) {
  const mx = (1 << n) - 1;
  if (v < mx) { b[o++] = flags | v; return o; }
  b[o++] = flags | mx; v -= mx;
  while (v >= 128) { b[o++] = (v & 127) | 128; v >>>= 7; }
  b[o++] = v; return o;
}
function pushStr(b, o, s) {
  const h = huffLen(s);
  if (h < s.length) return huffEnc(b, pushInt(b, o, 128, 7, h), s);
  o = pushInt(b, o, 0, 7, s.length); b.latin1Write(s, o); return o + s.length;
}
function encode(t, b, fs) {
  let o = 0;
  for (const [n, v, never] of fs) {
    const pk = n + '\0' + v;
    let ex = SPAIR.get(pk) || 0, nx = SNAME.get(n) || 0;
    if (!ex) { const id = t.byPair.get(pk); if (id !== undefined) ex = 62 + t.inserted - id; }
    if (!nx) { const id = t.byName.get(n); if (id !== undefined) nx = 62 + t.inserted - id; }
    if (never) { o = pushInt(b, o, 16, 4, nx); if (!nx) o = pushStr(b, o, n); o = pushStr(b, o, v); }
    else if (ex) o = pushInt(b, o, 128, 7, ex);
    else if (n.length + v.length + 32 > t.cap) { o = pushInt(b, o, 0, 4, nx); if (!nx) o = pushStr(b, o, n); o = pushStr(b, o, v); }
    else { o = pushInt(b, o, 64, 6, nx); if (!nx) o = pushStr(b, o, n); o = pushStr(b, o, v); t.insert(n, v, true); }
  }
  return o;
}
let P = 0;
function readInt(s, end, n) {
  const mx = (1 << n) - 1; let v = s[P++] & mx;
  if (v < mx) return v;
  for (let k = 0, sh = 1; k < 5; k++, sh *= 128) {
    if (P >= end) return -1;
    const c = s[P++]; v += (c & 127) * sh;
    if (v > 0x7fffffff) return -1;
    if (c < 128) return v;
  }
  return -1;
}
function readStr(s, end) {
  if (P >= end) return null;
  const huff = s[P] >= 128, n = readInt(s, end, 7);
  if (n < 0 || n > end - P) return null;
  const start = P; P += n;
  return huff ? huffDec(s, start, start + n) : s.latin1Slice(start, start + n);
}
const ST = { fields: 0, bytes: 0 };
function decode(t, s, end) {
  P = 0;
  while (P < end) {
    const c = s[P];
    if (c >= 128) {
      const ix = readInt(s, end, 7); let nl, vl;
      if (ix <= 0) return false;
      if (ix <= 61) { nl = SN[ix - 1].length; vl = sval(ix - 1).length; }
      else { if (ix - 62 >= t.count) return false; const slot = (t.inserted - (ix - 62)) & 255; nl = t.names[slot].length; vl = t.values[slot].length; }
      ST.fields++; ST.bytes += nl + vl;
    } else if (c >= 32 && c < 64) {
      const v = readInt(s, end, 5); if (v < 0 || v > 4096) return false;
      t.cap = v; t.evict(v, false);
    } else {
      const ix = readInt(s, end, c >= 64 ? 6 : 4); let name;
      if (ix < 0) return false;
      if (ix === 0) { name = readStr(s, end); if (name === null) return false; }
      else if (ix <= 61) name = SN[ix - 1];
      else { if (ix - 62 >= t.count) return false; name = t.names[(t.inserted - (ix - 62)) & 255]; }
      const value = readStr(s, end); if (value === null) return false;
      ST.fields++; ST.bytes += name.length + value.length;
      if (c >= 64) t.insert(name, value, false);
    }
  }
  return true;
}
const hex8 = (v) => (v >>> 0).toString(16).padStart(8, '0');
function runHpack(out) {
  huffBuild();
  const enc = new Table(), dec = new Table(), blk = Buffer.alloc(1 << 16), parts = [];
  let encb = 0;
  const t0 = now();
  for (let i = 0; i < 50000; i++) {
    const post = (i & 3) === 0, h = Math.floor(i / 100), k = Math.floor(i / 1000);
    const fs = [[':method', post ? 'POST' : 'GET', false], [':scheme', 'https', false], [':authority', 'api.example.com', false],
      [':path', '/v1/users/' + (i % 1000) + '/orders?page=' + (i % 7), false], ['user-agent', 'example-client/2.4.1 (linux; x86_64)', false],
      ['accept', 'application/json', false], ['accept-encoding', 'gzip, deflate, br', false], ['accept-language', 'en-US,en;q=0.9', false],
      ['authorization', 'Bearer ' + hex8(Math.imul(h, 2654435761)) + hex8(Math.imul(h, 40503)), true],
      ['x-request-id', hex8(Math.imul(i, 2246822519)) + hex8(Math.imul(i, 3266489917)), false],
      ['cookie', 'session=' + hex8(Math.imul(k, 668265263)) + '; theme=dark', false]];
    if (post) fs.push(['content-type', 'application/json', false], ['content-length', String(100 + (i % 900)), false]);
    const n = encode(enc, blk, fs);
    encb += n;
    if (out) parts.push(Buffer.from(blk.subarray(0, n)));
    if (!decode(dec, blk, n)) die('hpack decode failed');
  }
  const dt = now() - t0;
  if (out) fs.writeFileSync(out, Buffer.concat(parts));
  else console.log(`hpack 50000 ${encb} ${ST.fields} ${ST.bytes} ns=${dt}`);
}

// ---------------- HTTP/2 frames ----------------
function runH2(input, out) {
  const s = fs.readFileSync(input), n = s.length;
  const recv = new Float64Array(256).fill(65535), pend = new Float64Array(256), send = new Float64Array(256).fill(65535);
  let crecv = 65535, cpend = 0, csend = 65535, frames = 0, emitted = 0, data = 0;
  let o = Buffer.alloc(1 << 20), on = 0;
  const hdr = (len, ty, fl, sid) => {
    if (on + 64 > o.length) { const b = Buffer.alloc(o.length * 2); o.copy(b, 0, 0, on); o = b; }
    o[on] = len >> 16; o[on + 1] = (len >> 8) & 255; o[on + 2] = len & 255; o[on + 3] = ty; o[on + 4] = fl;
    o.writeUInt32BE(sid & 0x7fffffff, on + 5); on += 9;
  };
  const wu = (sid, inc) => { hdr(4, 8, 0, sid); o.writeUInt32BE(inc & 0x7fffffff, on); on += 4; };
  const RESP = Buffer.from([136, 15, 13, 1, 48]);
  const t0 = now();
  let p = 0;
  while (p < n) {
    if (n - p < 9) die('truncated');
    const len = (s[p] << 16) | (s[p + 1] << 8) | s[p + 2], ty = s[p + 3], fl = s[p + 4], sid = s.readUInt32BE(p + 5) & 0x7fffffff;
    if (len > 16384) die('frame too large');
    if (n - p - 9 < len) die('truncated');
    const q = p + 9;
    switch (ty) {
      case 0: {
        if (sid === 0) die('DATA on stream 0');
        let dl = len;
        if (fl & 8) { if (len === 0 || s[q] >= len) die('bad padding'); dl = len - 1 - s[q]; }
        const k = sid >> 1;
        crecv -= len; recv[k] -= len;
        if (crecv < 0 || recv[k] < 0) die('flow control');
        cpend += len; pend[k] += len;
        if (cpend >= 32768) { wu(0, cpend); crecv += cpend; cpend = 0; emitted++; }
        if (pend[k] >= 32768) { wu(sid, pend[k]); recv[k] += pend[k]; pend[k] = 0; emitted++; }
        data += dl; break;
      }
      case 1: {
        if (sid === 0) die('HEADERS on stream 0');
        const h = (fl & 8 ? 1 : 0) + (fl & 32 ? 5 : 0);
        if (len < h) die('short HEADERS');
        if (h + (fl & 8 ? s[q] : 0) > len) die('bad padding');
        hdr(5, 1, 4, sid); RESP.copy(o, on); on += 5; emitted++; break;
      }
      case 2: if (sid === 0 || len !== 5 || (s.readUInt32BE(q) & 0x7fffffff) === sid) die('bad PRIORITY'); break;
      case 3: if (sid === 0 || len !== 4) die('bad RST_STREAM'); break;
      case 4:
        if (sid !== 0) die('SETTINGS on a stream');
        if (fl & 1) { if (len) die('SETTINGS ACK with payload'); break; }
        if (len % 6) die('SETTINGS length');
        for (let x = 0; x < len; x += 6) {
          const id = s.readUInt16BE(q + x), v = s.readUInt32BE(q + x + 2);
          if ((id === 2 && v > 1) || (id === 4 && v > 0x7fffffff) || (id === 5 && (v < 16384 || v > 16777215))) die('bad setting');
        }
        hdr(0, 4, 1, 0); emitted++; break;
      case 6:
        if (sid !== 0 || len !== 8) die('bad PING');
        if (!(fl & 1)) { hdr(8, 6, 1, 0); s.copy(o, on, q, q + 8); on += 8; emitted++; }
        break;
      case 7: if (sid !== 0 || len < 8) die('bad GOAWAY'); break;
      case 8: {
        if (len !== 4) die('bad WINDOW_UPDATE');
        const inc = s.readUInt32BE(q) & 0x7fffffff;
        if (inc === 0) die('zero increment');
        if (sid === 0) { csend += inc; if (csend > 0x7fffffff) die('overflow'); }
        else { const k = sid >> 1; send[k] += inc; if (send[k] > 0x7fffffff) die('overflow'); }
        break;
      }
      case 9: if (sid === 0) die('CONTINUATION on stream 0'); break;
      default: break;
    }
    frames++; p = q + len;
  }
  const dt = now() - t0;
  if (out) fs.writeFileSync(out, o.subarray(0, on));
  else console.log(`h2 ${frames} ${emitted} ${on} ${data} ns=${dt}`);
}

// ---------------- WebSocket ----------------
// 32-bit word masking (the payload of each frame buffer starts 16 octets in, so both sides are 4-aligned).
function maskCopy(dst, doff, src, soff, n, key32, key) {
  const w = n >> 2, d = new Uint32Array(dst.buffer, dst.byteOffset + doff, w), s = new Uint32Array(src.buffer, src.byteOffset + soff, w);
  for (let i = 0; i < w; i++) d[i] = s[i] ^ key32;
  for (let i = w << 2; i < n; i++) dst[doff + i] = src[soff + i] ^ key[i & 3];
}
function runWs(input, out) {
  const inp = fs.readFileSync(input);
  if (inp.length !== 67108864) die('ws.bin must be 64 MiB');
  const F = 1048576, FL = F + 14, bufs = [], plain = Buffer.allocUnsafe(inp.length);
  for (let k = 0; k < 64; k++) bufs.push(Buffer.allocUnsafe(FL + 2));
  const t0 = now();
  for (let k = 0; k < 64; k++) {
    const b = bufs[k], kv = (Math.imul(k, 2654435761) + 12345) >>> 0;
    b[2] = 0x82; b[3] = 0xff; b.fill(0, 4, 12); b[9] = (F >> 16) & 255; b[10] = (F >> 8) & 255; b[11] = F & 255;
    b.writeUInt32LE(kv, 12);
    maskCopy(b, 16, inp, k * F, F, kv | 0, b.subarray(12, 16));
  }
  let off = 0;
  for (let k = 0; k < 64; k++) {
    const b = bufs[k], b0 = b[2], b1 = b[3];
    if ((b0 & 0x70) || (b0 & 0x0f) !== 2 || !(b0 & 0x80) || !(b1 & 0x80)) die('bad frame header');
    const l7 = b1 & 127; let len, hl;
    if (l7 < 126) { len = l7; hl = 2; }
    else if (l7 === 126) { len = b.readUInt16BE(4); if (len < 126) die('non-minimal'); hl = 4; }
    else { const hi = b.readUInt32BE(4), lo = b.readUInt32BE(8); if (hi & 0x80000000) die('msb'); len = hi * 4294967296 + lo; if (len < 65536 || len > F) die('bad 64-bit length'); hl = 10; }
    const ko = 2 + hl, key32 = b.readUInt32LE(ko);
    maskCopy(plain, off, b, ko + 4, len, key32 | 0, b.subarray(ko, ko + 4));
    off += len;
  }
  const ok = off === inp.length && plain.equals(inp) ? 1 : 0;
  const dt = now() - t0;
  if (out) { const fd = fs.openSync(out, 'w'); for (const b of bufs) fs.writeSync(fd, b, 2, FL); fs.closeSync(fd); }
  else console.log(`ws 64 ${64 * FL} ${off} ${ok} ns=${dt}`);
}

const [wk, input, outp] = process.argv.slice(2);
if (wk === 'hpack') runHpack(outp);
else if (wk === 'h2frames') runH2(input, outp);
else if (wk === 'ws') runWs(input, outp);
else die('usage: node baseline.js hpack|h2frames|ws FILE|- [OUT]');
