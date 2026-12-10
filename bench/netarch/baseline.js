// Node buffer/zlib-style byte handling for DNS, DER/PEM and HTTP fixture framing.
'use strict';
const fs = require('node:fs');

function frame(buf) {
  const size = Buffer.allocUnsafe(4);
  size.writeUInt32LE(buf.length);
  return [size, buf];
}
function name(buf, i) {
  const parts = [];
  let next = -1;
  while (true) {
    const n = buf.readUInt8(i);
    if (n >= 192) {
      const to = buf.readUInt16BE(i) & 16383;
      if (to >= i) throw new Error('nonbackward pointer');
      if (next < 0) next = i + 2;
      i = to;
    } else {
      if (n > 63 || i + n + 1 > buf.length) throw new Error('bad label');
      parts.push(buf.subarray(i, i + n + 1));
      i += n + 1;
      if (n === 0) return [Buffer.concat(parts), next < 0 ? i : next];
    }
    if (parts.length > 128) throw new Error('long name');
  }
}
function dns(buf) {
  const q = buf.readUInt16BE(4);
  const count = q + buf.readUInt16BE(6) + buf.readUInt16BE(8) + buf.readUInt16BE(10);
  const out = [buf.subarray(0, 12)];
  let p = 12;
  for (let i = 0; i < count; i++) {
    const [owner, after] = name(buf, p);
    out.push(owner);
    p = after;
    if (i < q) { out.push(buf.subarray(p, p + 4)); p += 4; continue; }
    const kind = buf.readUInt16BE(p);
    const end = p + 10 + buf.readUInt16BE(p + 8);
    if (end > buf.length) throw new Error('truncated RDATA');
    const head = Buffer.from(buf.subarray(p, p + 10));
    p += 10;
    let payload;
    if ([5, 6, 15, 33].includes(kind)) {
      const prefix = kind === 15 ? 2 : kind === 33 ? 6 : 0;
      const [domain, pos] = name(buf, p + prefix);
      let stop = pos;
      const tail = [buf.subarray(p, p + prefix), domain];
      if (kind === 6) {
        const [rname, afterRname] = name(buf, pos);
        stop = afterRname + 20;
        tail.push(rname, buf.subarray(afterRname, stop));
      }
      if (stop !== end) throw new Error('bad typed RDATA');
      payload = Buffer.concat(tail);
    } else payload = buf.subarray(p, end);
    head.writeUInt16BE(payload.length, 8);
    out.push(head, payload);
    p = end;
  }
  if (p !== buf.length) throw new Error('trailing DNS data');
  return Buffer.concat(out);
}
function der(buf, p, end) {
  const start = p;
  const id = buf.readUInt8(p++);
  if ((id & 31) === 31) {
    while (p < end && buf.readUInt8(p++) >= 128) { /* miss */ }
  }
  const head = buf.subarray(start, p);
  let count = buf.readUInt8(p++);
  if (count & 128) {
    const w = count & 127;
    if (!w || w > 4 || p + w > end) throw new Error('bad DER length');
    count = buf.readUIntBE(p, w);
    p += w;
  }
  const stop = p + count;
  if (stop > end) throw new Error('truncated DER');
  const children = [];
  if (id & 32) {
    while (p < stop) {
      const [child, next] = der(buf, p, stop);
      children.push(child);
      p = next;
    }
  } else children.push(buf.subarray(p, stop));
  const len = children.reduce((sum, b) => sum + b.length, 0);
  const w = len < 128 ? 0 : Math.ceil(Math.log2(len + 1) / 8);
  const length = Buffer.allocUnsafe(w + 1);
  if (w) { length[0] = 128 | w; length.writeUIntBE(len, 1, w); }
  else length[0] = len;
  return [Buffer.concat([head, length, ...children]), stop];
}
function asn1(raw) {
  const s = raw.toString('ascii');
  let p = 0;
  const out = [];
  const begin = '-----BEGIN CERTIFICATE-----\n', end = '-----END CERTIFICATE-----\n';
  while (p < s.length) {
    if (!s.startsWith(begin, p)) throw new Error('bad PEM header');
    const start = p + begin.length;
    const q = s.indexOf(end, start);
    if (q < 0) throw new Error('bad PEM trailer');
    const binary = Buffer.from(s.slice(start, q), 'base64');
    const [wire, stop] = der(binary, 0, binary.length);
    if (stop !== binary.length) throw new Error('extra DER bytes');
    out.push(begin, ...wire.toString('base64').match(/.{1,64}/g).map(line => line + '\n'), end);
    p = q + end.length;
  }
  return Buffer.from(out.join(''), 'ascii');
}
function http1(raw) {
  const s = raw.toString('latin1');
  const e = s.indexOf('\r\n\r\n');
  if (e < 0) throw new Error('incomplete HTTP head');
  const [line, ...lines] = s.slice(0, e).split('\r\n');
  const match = /^(HTTP\/1\.[01]) ([1-5][0-9]{2}) ([^\r\n]*)$|^([A-Z]+) ([^ ]+) (HTTP\/1\.[01])$/.exec(line);
  if (!match) throw new Error('bad start line');
  const start = (match[1] ? match.slice(1, 4) : match.slice(4, 7)).join(' ');
  const heads = lines.map(value => {
    const colon = value.indexOf(':');
    if (colon < 1) throw new Error('invalid header');
    return [value.slice(0, colon), value.slice(colon + 1).trim()];
  });
  let end = e + 4;
  let tail = '';
  if (heads.some(([k, v]) => k.toLowerCase() === 'transfer-encoding' && v === 'chunked')) {
    const chunks = [];
    while (true) {
      const next = s.indexOf('\r\n', end);
      if (next < 0) throw new Error('no chunk length');
      const n = Number.parseInt(s.slice(end, next), 16);
      end = next + 2;
      if (s.slice(end + n, end + n + 2) !== '\r\n') throw new Error('bad chunk end');
      if (!n) { end += 2; break; }
      chunks.push(s.slice(end, end + n));
      end += n + 2;
    }
    const body = chunks.join('');
    tail = `${body.length.toString(16)}\r\n${body}\r\n0\r\n\r\n`;
  }
  if (end !== s.length) throw new Error('trailing HTTP bytes');
  return Buffer.from(`${start}\r\n${heads.map(([k, v]) => `${k}: ${v}\r\n`).join('')}\r\n${tail}`, 'latin1');
}
const [mode, path, target] = process.argv.slice(2);
const work = {dns, asn1, http1}[mode];
if (!work) throw new Error(`unsupported workload ${mode}`);
const buf = fs.readFileSync(path), out = [];
for (let p = 0; p < buf.length;) {
  const n = buf.readUInt32LE(p);
  p += 4;
  if (n > buf.length - p) throw new Error('short frame');
  out.push(...frame(work(buf.subarray(p, p + n))));
  p += n;
}
const canonical = Buffer.concat(out);
if (target) fs.writeFileSync(target, canonical);
console.log(`${canonical.length} ${canonical[canonical.length >>> 1]}`);
