// Standalone Node.js (V8) benchmark baseline for GIF89a, VP8L lossless WebP, and BMP24/32.
'use strict';
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const REV8 = new Uint8Array(256);
for (let i = 0; i < 256; i++) {
  let r = 0, v = i;
  for (let k = 0; k < 8; k++) { r = (r << 1) | (v & 1); v >>>= 1; }
  REV8[i] = r;
}
function rev9(sym) { const c = sym + 232; return ((c & 1) << 8) | REV8[c >>> 1]; }

function decodeGifAll(s, verify) {
  const n = s.length;
  const sw = s[6] | (s[7] << 8), sh = s[8] | (s[9] << 8);
  const flags = s[10], bgIdx = s[11];
  const gctN = (flags & 0x80) ? (2 << (flags & 7)) : 0;
  let p = 13;
  const gct = new Uint32Array(256);
  for (let i = 0; i < gctN; i++, p += 3) {
    gct[i] = (0xff000000 | s[p] | (s[p + 1] << 8) | (s[p + 2] << 16)) >>> 0;
  }
  const bg = bgIdx < gctN ? gct[bgIdx] : 0;
  const canvasPx = sw * sh;
  const canvasBuf = Buffer.allocUnsafe(canvasPx * 4);
  const canvas = new Uint32Array(canvasBuf.buffer, canvasBuf.byteOffset, canvasPx);
  const prev = new Uint32Array(canvasPx);
  const indices = new Uint8Array(canvasPx);
  canvas.fill(bg);

  const hashes = verify ? [] : null;
  let sink = 0, disposal = 0, trans = -1;
  const pref = new Uint16Array(4096), plen = new Uint16Array(4096);
  const suff = new Uint8Array(4096), first = new Uint8Array(4096);

  while (p < n) {
    const tag = s[p++];
    if (tag === 0x3b) break;
    if (tag === 0x21) {
      const label = s[p++];
      if (label === 0xf9 && s[p] === 4) {
        const gf = s[p + 1];
        disposal = (gf >> 2) & 7;
        trans = (gf & 1) ? s[p + 4] : -1;
        p += 6;
      } else {
        while (p < n && s[p] !== 0) p += 1 + s[p];
        if (p < n) p++;
        if (label === 1) { disposal = 0; trans = -1; }
      }
      continue;
    }
    const left = s[p] | (s[p + 1] << 8), top = s[p + 2] | (s[p + 3] << 8);
    const tw = s[p + 4] | (s[p + 5] << 8), th = s[p + 6] | (s[p + 7] << 8);
    const iflags = s[p + 8];
    p += 9;
    let pal = gct;
    if (iflags & 0x80) {
      const lctN = 2 << (iflags & 7);
      const lct = new Uint32Array(256);
      for (let i = 0; i < lctN; i++, p += 3) {
        lct[i] = (0xff000000 | s[p] | (s[p + 1] << 8) | (s[p + 2] << 16)) >>> 0;
      }
      pal = lct;
    }
    const minBits = s[p++];
    const clear = 1 << minBits, eoi = clear + 1;
    let width = minBits + 1, nextCode = eoi + 1, prevCode = -1;
    let bb = 0, bits = 0, edge = p, outPos = 0;
    for (;;) {
      while (bits < width) {
        if (p === edge) {
          const k = s[p++];
          if (k === 0) { edge = p; break; }
          edge = p + k;
        }
        bb |= s[p++] << bits;
        bits += 8;
      }
      if (bits < width) break;
      const code = bb & ((1 << width) - 1);
      bb >>>= width;
      bits -= width;
      if (code === clear) { width = minBits + 1; nextCode = eoi + 1; prevCode = -1; continue; }
      if (code === eoi) break;
      const special = code === nextCode ? 1 : 0;
      const actual = special ? prevCode : code;
      const k = actual < clear ? 1 : plen[actual];
      const fch = actual < clear ? actual : first[actual];
      const to = outPos + k + special;
      if (special) indices[to - 1] = fch;
      let off = outPos + k - 1, cur = actual;
      while (cur >= clear) { indices[off--] = suff[cur]; cur = pref[cur]; }
      indices[off] = cur;
      if (prevCode >= 0 && nextCode < 4096) {
        pref[nextCode] = prevCode; suff[nextCode] = fch;
        plen[nextCode] = (prevCode < clear ? 1 : plen[prevCode]) + 1;
        first[nextCode] = prevCode < clear ? prevCode : first[prevCode];
        nextCode++;
        if (width < 12 && nextCode === (1 << width)) width++;
      }
      prevCode = code;
      outPos = to;
    }
    p = edge;
    while (p < n && s[p] !== 0) p += 1 + s[p];
    if (p < n) p++;

    if (disposal === 3) prev.set(canvas);
    let idx = 0;
    if ((iflags & 0x40) === 0) {
      for (let y = 0; y < th; y++) {
        const row = (top + y) * sw + left;
        for (let x = 0; x < tw; x++) {
          const c = indices[idx++];
          if (c !== trans) canvas[row + x] = pal[c];
        }
      }
    } else {
      const starts = [0, 4, 2, 1], steps = [8, 8, 4, 2];
      for (let pass = 0; pass < 4; pass++) {
        for (let y = starts[pass]; y < th; y += steps[pass]) {
          const row = (top + y) * sw + left;
          for (let x = 0; x < tw; x++) {
            const c = indices[idx++];
            if (c !== trans) canvas[row + x] = pal[c];
          }
        }
      }
    }
    if (verify) hashes.push(crypto.createHash('sha256').update(canvasBuf).digest());
    else sink += canvasBuf[0] + canvasBuf[canvasBuf.length - 1];
    if (disposal === 3) canvas.set(prev);
    else if (disposal === 2) {
      for (let y = 0; y < th; y++) {
        const row = (top + y) * sw + left;
        for (let x = 0; x < tw; x++) canvas[row + x] = bg;
      }
    }
    disposal = 0; trans = -1;
  }
  return verify ? Buffer.concat(hashes) : sink;
}

function encodeGifSingle(rgba, w, h) {
  const n = w * h;
  const counts = new Int32Array(4096), repr = new Int32Array(4096);
  for (let i = 0; i < n; i++) {
    const o = i << 2, r = rgba[o], g = rgba[o + 1], b = rgba[o + 2];
    const k = (r >> 4) | (g & 0xf0) | ((b & 0xf0) << 4);
    if (counts[k] === 0) repr[k] = r | (g << 8) | (b << 16);
    counts[k]++;
  }
  const pal = new Int32Array(256);
  let cnt = 0;
  for (; cnt < 256; cnt++) {
    let best = -1, bv = 0;
    for (let i = 0; i < 4096; i++) {
      if (counts[i] > bv) { bv = counts[i]; best = i; }
    }
    if (best < 0) break;
    pal[cnt] = repr[best];
    counts[best] = 0;
  }
  if (cnt === 0) { pal[0] = 0; cnt = 1; }
  for (let i = cnt; i < 256; i++) pal[i] = pal[cnt - 1];
  const lut = new Uint8Array(4096);
  for (let i = 0; i < 4096; i++) {
    const cr = ((i & 15) << 4) + 8, cg = ((i >> 4) & 15) * 16 + 8, cb = ((i >> 8) & 15) * 16 + 8;
    let best = 0, bd = 1e9;
    for (let j = 0; j < 256; j++) {
      const dr = cr - (pal[j] & 255), dg = cg - ((pal[j] >> 8) & 255), db = cb - ((pal[j] >> 16) & 255);
      const d = dr * dr + dg * dg + db * db;
      if (d < bd) { bd = d; best = j; if (d === 0) break; }
    }
    lut[i] = best;
  }
  for (let i = 255; i >= 0; i--) {
    const rgb = pal[i];
    lut[((rgb >> 4) & 15) | ((rgb >> 8) & 0xf0) | ((rgb >> 12) & 0xf00)] = i;
  }
  const idx = new Uint8Array(n);
  for (let i = 0; i < n; i++) {
    const o = i << 2;
    idx[i] = lut[(rgba[o] >> 4) | (rgba[o + 1] & 0xf0) | ((rgba[o + 2] & 0xf0) << 4)];
  }
  const lzw = Buffer.allocUnsafe(n * 2 + 64);
  let lzwN = 0;
  const tabKey = new Int32Array(8192), tabVal = new Uint16Array(8192), tabGen = new Int32Array(8192);
  let gen = 1, bb = 256, bits = 9, width = 9, next = 258, pref = idx[0];
  if (bits >= 8) { lzw[lzwN++] = bb & 255; bb >>>= 8; bits -= 8; }
  for (let i = 1; i < n; i++) {
    const lit = idx[i], key = (pref << 8) | lit;
    let slot = (Math.imul(key, 2654435761) >>> 17) & 8191, hit = -1;
    for (;;) {
      if (tabGen[slot] !== gen) break;
      if (tabKey[slot] === key) { hit = tabVal[slot]; break; }
      slot = (slot + 1) & 8191;
    }
    if (hit >= 0) { pref = hit; }
    else {
      bb |= pref << bits; bits += width;
      while (bits >= 8) { lzw[lzwN++] = bb & 255; bb >>>= 8; bits -= 8; }
      if (next === 4096) {
        bb |= 256 << bits; bits += width;
        while (bits >= 8) { lzw[lzwN++] = bb & 255; bb >>>= 8; bits -= 8; }
        width = 9; next = 258; gen++;
      } else {
        tabGen[slot] = gen; tabKey[slot] = key; tabVal[slot] = next;
        if (width < 12 && next === (1 << width)) width++;
        next++;
      }
      pref = lit;
    }
  }
  bb |= pref << bits; bits += width;
  while (bits >= 8) { lzw[lzwN++] = bb & 255; bb >>>= 8; bits -= 8; }
  if (width < 12 && next === (1 << width)) width++;
  bb |= 257 << bits; bits += width;
  while (bits > 0) { lzw[lzwN++] = bb & 255; bb >>>= 8; bits -= 8; }
  const nb = Math.ceil(lzwN / 255);
  const out = Buffer.allocUnsafe(13 + 10 + 768 + 1 + lzwN + nb + 2);
  let o = 0;
  out.write('GIF89a', 0); o = 6;
  out.writeUInt16LE(w, o); o += 2; out.writeUInt16LE(h, o); o += 2;
  out[o++] = 112; out[o++] = 0; out[o++] = 0;
  out[o++] = 44; out.writeUInt16LE(0, o); o += 2; out.writeUInt16LE(0, o); o += 2;
  out.writeUInt16LE(w, o); o += 2; out.writeUInt16LE(h, o); o += 2;
  out[o++] = 135;
  for (let i = 0; i < 256; i++) {
    out[o++] = pal[i] & 255; out[o++] = (pal[i] >> 8) & 255; out[o++] = (pal[i] >> 16) & 255;
  }
  out[o++] = 8;
  for (let p = 0; p < lzwN; ) {
    const k = Math.min(255, lzwN - p);
    out[o++] = k; lzw.copy(out, o, p, p + k); o += k; p += k;
  }
  out[o++] = 0; out[o++] = 59;
  return out.subarray(0, o);
}

function encodeVP8L(rgba, w, h) {
  const n = w * h;
  const px = new Uint32Array(n);
  for (let i = 0; i < n; i++) {
    const o = i << 2, r = rgba[o], g = rgba[o + 1], b = rgba[o + 2], a = rgba[o + 3];
    px[i] = ((a << 24) | (((r - g) & 255) << 16) | (g << 8) | ((b - g) & 255)) >>> 0;
  }
  const first = px[0];
  let diff = 0;
  for (let i = 1; i < n; i++) diff |= (px[i] ^ first);
  const sr = ((diff >>> 16) & 255) ? -1 : ((first >>> 16) & 255);
  const sb = (diff & 255) ? -1 : (first & 255);
  const sa = ((diff >>> 24) & 255) ? -1 : ((first >>> 24) & 255);

  const out = Buffer.allocUnsafe(n * 5 + 256);
  let pos = 20, bb = 0, nb = 0;
  function put(val, k) {
    bb |= (val & ((1 << k) - 1)) << nb;
    nb += k;
    while (nb >= 8) { out[pos++] = bb & 255; bb >>>= 8; nb -= 8; }
  }
  put(0x2f, 8);
  const hdr = ((w - 1) | ((h - 1) << 14) | ((sa !== 255 ? 1 : 0) << 28)) >>> 0;
  put(hdr & 0xffff, 16); put(hdr >>> 16, 16);
  put(5, 4); put(0, 2);
  put(18, 5); put(0, 16); put(0, 17); put(9, 6); put(0, 1);
  for (let i = 0; i < 232; i++) put(0, 1);
  for (let i = 0; i < 48; i++) put(1, 1);
  for (const ch of [sr, sb, sa]) {
    if (ch >= 0) {
      if (ch < 2) put(1 | (ch << 3), 4);
      else put(5 | (ch << 3), 11);
    } else {
      put(16, 5); put(0, 16); put(0, 17); put(1, 3); put(0, 1);
    }
  }
  put(19, 12);
  for (let i = 0; i < n; ) {
    const left = n - i, maxr = left > 4096 ? 4096 : left;
    let a = 0, b = 0;
    if (i > 0) { while (a < maxr && px[i + a] === px[i - 1 + a]) a++; }
    if (i >= w && a < maxr) { while (b < maxr && px[i + b] === px[i - w + b]) b++; }
    if (a >= 3 || b >= 3) {
      const run = a >= b ? a : b;
      const v = run - 1;
      let lg = 0; for (let t = v; t >= 2; t >>= 1) lg++;
      const extra = run < 5 ? 0 : lg - 1;
      const sym = run < 5 ? v : ((lg << 1) | ((v >> extra) & 1));
      put(rev9(256 + sym), 9);
      if (extra) put(v, extra);
      put(a >= b ? 1 : 0, 1);
      i += run;
    } else {
      const p = px[i++];
      const g = (p >>> 8) & 255;
      if (g < 232) put(REV8[g], 8); else put(rev9(g), 9);
      if (sr < 0) put(REV8[(p >>> 16) & 255], 8);
      if (sb < 0) put(REV8[p & 255], 8);
      if (sa < 0) put(REV8[(p >>> 24) & 255], 8);
    }
  }
  while (nb > 0) { out[pos++] = bb & 255; bb >>>= 8; nb -= 8; }
  const plen = pos - 20, pad = plen & 1;
  if (pad) out[pos++] = 0;
  out.write('RIFF', 0); out.writeUInt32LE(plen + pad + 12, 4);
  out.write('WEBPVP8L', 8); out.writeUInt32LE(plen, 16);
  return out.subarray(0, 20 + plen + pad);
}

function buildHuff(lens, n) {
  const counts = new Int32Array(16);
  let nz = 0, sole = -1;
  for (let i = 0; i < n; i++) { counts[lens[i]]++; if (lens[i]) { nz++; sole = i; } }
  if (nz === 1) return { single: sole };
  const first = new Int32Array(16), off = new Int32Array(16), lut = new Int32Array(512);
  let f = 0, o = 0, maxl = 0;
  for (let l = 1; l <= 15; l++) {
    first[l] = f; off[l] = o; if (counts[l]) maxl = l;
    f = (f + counts[l]) << 1; o += counts[l];
  }
  const syms = new Uint16Array(o), used = new Int32Array(16);
  for (let i = 0; i < n; i++) {
    const l = lens[i];
    if (l) {
      const code = first[l] + used[l];
      syms[off[l] + used[l]] = i; used[l]++;
      if (l <= 9) {
        let rv = 0, c = code;
        for (let k = 0; k < l; k++) { rv = (rv << 1) | (c & 1); c >>>= 1; }
        const val = (i << 4) | l;
        for (let j = rv; j < 512; j += (1 << l)) lut[j] = val;
      }
    }
  }
  return { single: -1, lut, first, counts, off, syms, maxl };
}

function decodeVP8L(s) {
  const hdr = s.readUInt32LE(21);
  const w = (hdr & 16383) + 1, h = ((hdr >>> 14) & 16383) + 1;
  const buf = Buffer.concat([s, Buffer.alloc(8)]);
  let bp = 25 * 8;
  function peek() { return buf.readUInt32LE(bp >>> 3) >>> (bp & 7); }
  function rbits(k) { const v = peek() & ((1 << k) - 1); bp += k; return v; }
  function rsym(tr) {
    if (tr.single >= 0) return tr.single;
    let wd = peek();
    const e = tr.lut[wd & 511];
    if (e) { bp += e & 15; return e >>> 4; }
    let code = 0;
    for (let d = 1; d <= tr.maxl; d++) {
      code = (code << 1) | (wd & 1); wd >>>= 1;
      const diff = code - tr.first[d];
      if (diff >= 0 && diff < tr.counts[d]) { bp += d; return tr.syms[tr.off[d] + diff]; }
    }
    throw new Error('bad huff');
  }
  function rtree(n) {
    if (rbits(1)) {
      const two = rbits(1), is8 = rbits(1), a = rbits(is8 ? 8 : 1), b = two ? rbits(8) : a;
      const lens = new Uint8Array(n); lens[a] = 1; lens[b] = 1;
      return buildHuff(lens, n);
    }
    const ord = [17,18,0,1,2,3,4,5,16,6,7,8,9,10,11,12,13,14,15];
    const cnt = rbits(4) + 4, cl = new Uint8Array(19);
    for (let i = 0; i < cnt; i++) cl[ord[i]] = rbits(3);
    const clh = buildHuff(cl, 19);
    let maxs = n;
    if (rbits(1)) maxs = 2 + rbits(2 + 2 * rbits(3));
    const lens = new Uint8Array(n);
    let prev = 8;
    for (let i = 0, t = 0; i < n && t < maxs; t++) {
      const sy = rsym(clh);
      if (sy < 16) { lens[i++] = sy; if (sy) prev = sy; }
      else {
        const rep = sy === 16 ? 3 + rbits(2) : sy === 17 ? 3 + rbits(3) : 11 + rbits(7);
        const fill = sy === 16 ? prev : 0;
        for (let k = 0; k < rep && i < n; k++) lens[i++] = fill;
      }
    }
    return buildHuff(lens, n);
  }
  function pref(sy) {
    if (sy < 4) return sy + 1;
    const b = (sy - 2) >> 1;
    return ((2 + (sy & 1)) << b) + rbits(b) + 1;
  }
  let hasSG = false;
  while (rbits(1)) { if (rbits(2) === 2) hasSG = true; else throw new Error('unsupported tr'); }
  rbits(1); rbits(1);
  const gT = rtree(280), rT = rtree(256), bT = rtree(256), aT = rtree(256), dT = rtree(40);
  const np = w * h, argb = new Uint32Array(np);
  for (let i = 0; i < np; ) {
    const gs = rsym(gT);
    if (gs < 256) {
      const rv = rsym(rT), bv = rsym(bT), av = rsym(aT);
      argb[i++] = ((av << 24) | (rv << 16) | (gs << 8) | bv) >>> 0;
    } else {
      const ln = pref(gs - 256), ds = rsym(dT), code = pref(ds);
      const dist = code === 1 ? w : code === 2 ? 1 : code > 120 ? code - 120 : 1;
      for (let k = 0; k < ln; k++) { argb[i] = argb[i - dist]; i++; }
    }
  }
  const out = Buffer.allocUnsafe(np * 4);
  for (let i = 0; i < np; i++) {
    const v = argb[i], gv = (v >>> 8) & 255, o = i << 2;
    out[o] = ((v >>> 16) + (hasSG ? gv : 0)) & 255;
    out[o + 1] = gv;
    out[o + 2] = (v + (hasSG ? gv : 0)) & 255;
    out[o + 3] = (v >>> 24) & 255;
  }
  return out;
}

function decodeBMP(s) {
  const off = s.readUInt32LE(10), w = s.readInt32LE(18), rh = s.readInt32LE(22);
  const top = rh < 0, h = top ? -rh : rh, bpp = s.readUInt16LE(28);
  const stride = ((bpp * w + 31) >>> 5) << 2;
  const out = Buffer.allocUnsafe(w * h * 4);
  for (let y = 0; y < h; y++) {
    const sp = off + (top ? y : h - 1 - y) * stride, dp = y * w * 4;
    if (bpp === 24) {
      for (let x = 0; x < w; x++) {
        out[dp + x * 4] = s[sp + x * 3 + 2]; out[dp + x * 4 + 1] = s[sp + x * 3 + 1];
        out[dp + x * 4 + 2] = s[sp + x * 3]; out[dp + x * 4 + 3] = 255;
      }
    } else {
      for (let x = 0; x < w; x++) {
        out[dp + x * 4] = s[sp + x * 4 + 2]; out[dp + x * 4 + 1] = s[sp + x * 4 + 1];
        out[dp + x * 4 + 2] = s[sp + x * 4]; out[dp + x * 4 + 3] = s[sp + x * 4 + 3];
      }
    }
  }
  return out;
}

const [, , dir, wl, mode] = process.argv;
const verify = mode === 'verify';
const outPath = path.join(dir, `node-${wl}.out`);

if (wl === 'gif-dec-ios' || wl === 'gif-dec-60') {
  const raw = fs.readFileSync(path.join(dir, wl === 'gif-dec-ios' ? 'ios.gif' : 'anim60_512.gif'));
  if (verify) fs.writeFileSync(outPath, decodeGifAll(raw, true));
  else {
    const reps = wl === 'gif-dec-ios' ? 1 : 3;
    if (reps > 1) decodeGifAll(raw, false);
    const t0 = process.hrtime.bigint();
    let sink = 0;
    for (let r = 0; r < reps; r++) sink += decodeGifAll(raw, false);
    const dt = Number(process.hrtime.bigint() - t0);
    if (sink < 0) console.error('0');
    console.log((dt / (reps * 1e6)).toFixed(3));
  }
} else if (wl === 'gif-enc-512') {
  const raw = fs.readFileSync(path.join(dir, 'raw_512.rgba'));
  if (verify) fs.writeFileSync(outPath, encodeGifSingle(raw, 512, 512));
  else {
    encodeGifSingle(raw, 512, 512);
    const t0 = process.hrtime.bigint();
    let sink = 0;
    for (let r = 0; r < 5; r++) sink += encodeGifSingle(raw, 512, 512).length;
    const dt = Number(process.hrtime.bigint() - t0);
    if (sink === 0) console.error('0');
    console.log((dt / (5 * 1e6)).toFixed(3));
  }
} else if (wl === 'vp8l-enc-512') {
  const raw = fs.readFileSync(path.join(dir, 'raw_512.rgba'));
  if (verify) fs.writeFileSync(outPath, encodeVP8L(raw, 512, 512));
  else {
    encodeVP8L(raw, 512, 512);
    const t0 = process.hrtime.bigint();
    let sink = 0;
    for (let r = 0; r < 5; r++) sink += encodeVP8L(raw, 512, 512).length;
    const dt = Number(process.hrtime.bigint() - t0);
    if (sink === 0) console.error('0');
    console.log((dt / (5 * 1e6)).toFixed(3));
  }
} else if (wl === 'vp8l-dec-1024') {
  const raw = fs.readFileSync(path.join(dir, 'img_1024.webp'));
  if (verify) fs.writeFileSync(outPath, decodeVP8L(raw));
  else {
    decodeVP8L(raw);
    const t0 = process.hrtime.bigint();
    let sink = 0;
    for (let r = 0; r < 5; r++) { const b = decodeVP8L(raw); sink += b[0] + b[b.length - 1]; }
    const dt = Number(process.hrtime.bigint() - t0);
    if (sink < 0) console.error('0');
    console.log((dt / (5 * 1e6)).toFixed(3));
  }
} else if (wl === 'bmp-dec-1024') {
  const b24 = fs.readFileSync(path.join(dir, 'img_1024.bmp24'));
  const b32 = fs.readFileSync(path.join(dir, 'img_1024.bmp32'));
  if (verify) fs.writeFileSync(outPath, Buffer.concat([decodeBMP(b24), decodeBMP(b32)]));
  else {
    decodeBMP(b24); decodeBMP(b32);
    const t0 = process.hrtime.bigint();
    let sink = 0;
    for (let r = 0; r < 10; r++) sink += decodeBMP(b24)[0] + decodeBMP(b32)[0];
    const dt = Number(process.hrtime.bigint() - t0);
    if (sink < 0) console.error('0');
    console.log((dt / (10 * 1e6)).toFixed(3));
  }
} else {
  process.exit(2);
}
