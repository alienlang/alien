// Independent Node.js references for the benchmark fixture grammar.
'use strict';
const fs = require('node:fs');
const net = require('node:net');
const os = require('node:os');
const NIL = 0xffffffff;

function bytes(a) {
  if (os.endianness() === 'LE') return Buffer.from(a.buffer, a.byteOffset, a.byteLength);
  const b = Buffer.allocUnsafe(4 * a.length);
  for (let i = 0; i < a.length; i++) b.writeUInt32LE(a[i], 4 * i);
  return b;
}
function words(...a) { return bytes(Uint32Array.from(a)); }

class Heap {
  constructor(a = []) { this.a = a; }
  push(x) {
    const a = this.a; let i = a.length;
    while (i > 0) { const p = (i - 1) >>> 1; if (a[p] <= x) break; a[i] = a[p]; i = p; }
    a[i] = x;
  }
  pop() {
    const a = this.a, v = a[0], x = a.pop();
    if (a.length) {
      let i = 0;
      while (2 * i + 1 < a.length) {
        let j = 2 * i + 1;
        if (j + 1 < a.length && a[j + 1] < a[j]) j++;
        if (x <= a[j]) break;
        a[i] = a[j]; i = j;
      }
      a[i] = x;
    }
    return v;
  }
}

function csr(n, es, dag, residual) {
  const off = new Uint32Array(n + 1);
  for (let i = 0; i < es.length; i += 3) {
    const u = es[i], v = es[i + 1];
    if (!dag || u < v) off[u + 1]++;
    if (residual) off[v + 1]++;
  }
  for (let i = 1; i <= n; i++) off[i] += off[i - 1];
  const pos = off.slice(), idx = new Uint32Array(off[n]), to = new Uint32Array(off[n]), cap = new Uint32Array(off[n]);
  for (let i = 0, j = 0; i < es.length; i += 3) {
    const u = es[i], v = es[i + 1];
    if (dag && u >= v) continue;
    let p = pos[u]++;
    idx[p] = j; to[j] = v; cap[j++] = es[i + 2];
    if (residual) { p = pos[v]++; idx[p] = j; to[j++] = u; }
  }
  return {off, idx, to, cap};
}

function paths(n, g, weighted) {
  const out = new Uint32Array(2 * n).fill(NIL);
  const d = out.subarray(0, n), p = out.subarray(n);
  const {off, to, cap} = g;
  d[0] = 0;
  if (weighted) {
    const h = new Heap([0]);
    while (h.a.length) {
      const x = h.pop(), u = x % 65536, dist = Math.floor(x / 65536);
      if (d[u] !== dist) continue;
      for (let i = off[u]; i < off[u + 1]; i++) {
        const v = to[i], next = dist + cap[i];
        if (next < d[v]) { d[v] = next; p[v] = u; h.push(next * 65536 + v); }
      }
    }
  } else {
    const q = new Uint32Array(n);
    for (let lo = 0, hi = 1; lo < hi;) {
      const u = q[lo++];
      for (let i = off[u]; i < off[u + 1]; i++) {
        const v = to[i];
        if (d[v] === NIL) { d[v] = d[u] + 1; p[v] = u; q[hi++] = v; }
      }
    }
  }
  return bytes(out);
}
function tarjan(n, g) {
  const seen = new Int32Array(n).fill(-1), low = new Int32Array(n), id = new Int32Array(n).fill(-1);
  const active = new Int32Array(n), vert = new Int32Array(n), cursor = new Int32Array(n);
  const {off, to} = g;
  let time = 0, a = 0, sp = 0;
  function enter(u) { seen[u] = low[u] = time++; active[a++] = u; vert[sp] = u; cursor[sp++] = off[u]; }
  for (let start = 0; start < n; start++) {
    if (seen[start] >= 0) continue;
    enter(start);
    while (sp) {
      const u = vert[sp - 1], i = cursor[sp - 1];
      if (i < off[u + 1]) {
        cursor[sp - 1]++;
        const v = to[i];
        if (seen[v] < 0) enter(v);
        else if (id[v] < 0) low[u] = Math.min(low[u], seen[v]);
      } else {
        if (--sp) { const p = vert[sp - 1]; low[p] = Math.min(low[p], low[u]); }
        if (low[u] === seen[u]) {
          let j = a - 1, lo = active[j];
          while (active[j] !== u) lo = Math.min(lo, active[--j]);
          while (a > j) id[active[--a]] = lo;
        }
      }
    }
  }
  return bytes(id);
}
function topo(n, g) {
  const {off, to} = g, inDeg = new Int32Array(n), order = new Uint32Array(n), h = new Heap();
  for (const v of to) inDeg[v]++;
  for (let u = 0; u < n; u++) if (!inDeg[u]) h.a.push(u);
  for (let j = 0; j < n; j++) {
    if (!h.a.length) throw new Error('cycle in DAG');
    const u = h.pop(); order[j] = u;
    for (let i = off[u]; i < off[u + 1]; i++) if (--inDeg[to[i]] === 0) h.push(to[i]);
  }
  return bytes(order);
}
function mst(n, es) {
  const p = new Int32Array(n).fill(-1), ei = new Uint32Array(es.length / 3);
  for (let i = 0; i < ei.length; i++) ei[i] = 3 * i;
  ei.sort((a, b) => es[a + 2] - es[b + 2]);
  function root(u) { while (p[u] >= 0) { if (p[p[u]] >= 0) p[u] = p[p[u]]; u = p[u]; } return u; }
  let count = n, total = 0;
  for (const i of ei) {
    let a = root(es[i]), b = root(es[i + 1]);
    if (a === b) continue;
    if (p[a] > p[b]) [a, b] = [b, a];
    p[a] += p[b]; p[b] = a; total += es[i + 2];
    if (--count === 1) break;
  }
  return words(total, count);
}
function flow(n, g) {
  const {off, idx, to, cap} = g;
  const q = new Uint32Array(n), level = new Int32Array(n), cur = new Uint32Array(n), path = new Uint32Array(n);
  let total = 0;
  for (;;) {
    level.fill(-1); level[0] = 0; q[0] = 0;
    for (let h = 0, t = 1; h < t;) {
      const u = q[h++];
      for (let i = off[u]; i < off[u + 1]; i++) {
        const e = idx[i], v = to[e];
        if (cap[e] && level[v] < 0) { level[v] = level[u] + 1; q[t++] = v; }
      }
    }
    if (level[n - 1] < 0) return words(total);
    cur.set(off.subarray(0, n));
    for (let d = 0, u = 0;;) {
      if (u === n - 1) {
        let f = NIL;
        for (let j = 0; j < d; j++) f = Math.min(f, cap[path[j]]);
        for (let j = 0; j < d; j++) { const e = path[j]; cap[e] -= f; cap[e ^ 1] += f; }
        total += f; d = 0; u = 0;
      } else if (cur[u] === off[u + 1]) {
        level[u] = -1;
        if (!d) break;
        u = to[path[--d] ^ 1]; cur[u]++;
      } else {
        const e = idx[cur[u]], v = to[e];
        if (cap[e] && level[v] === level[u] + 1) { path[d++] = e; u = v; }
        else cur[u]++;
      }
    }
  }
}
function graph(work, raw) {
  const n = raw.readUInt32LE(0), es = new Uint32Array((raw.length - 4) / 4);
  for (let i = 0; i < es.length; i++) es[i] = raw.readUInt32LE(4 + 4 * i);
  if (work === 'mst') return mst(n, es);
  const g = csr(n, es, work === 'topo', work === 'flow');
  if (work === 'flow') return flow(n, g);
  if (work === 'scc') return tarjan(n, g);
  if (work === 'topo') return topo(n, g);
  return paths(n, g, work === 'dijkstra');
}

function uri(raw) {
  const rows = [];
  for (const line of raw.toString('ascii').trimEnd().split('\n')) {
    const [base, ref] = line.split('\t'), u = new URL(base);
    const encoded = u.searchParams.toString();
    u.pathname = u.pathname.replaceAll('%7e', '~');
    u.search = u.search.replaceAll('%2f', '%2F');
    rows.push(`${u.href}\t${new URL(ref, u).href}\t${encoded}\n`);
  }
  return Buffer.from(rows.join(''));
}
function ip(s) {
  const v = net.isIP(s);
  if (v === 4) return [32, BigInt(s.split('.').reduce((a, x) => a * 256 + Number(x), 0))];
  if (v !== 6 || s.includes('.')) throw new Error('unsupported address in fixture');
  const [lo, hi] = s.split('::'), l = lo ? lo.split(':') : [], r = hi ? hi.split(':') : [];
  const lval = l.reduce((a, x) => (a << 16n) | BigInt(`0x${x}`), 0n);
  const rval = r.reduce((a, x) => (a << 16n) | BigInt(`0x${x}`), 0n);
  return [128, (lval << BigInt((8 - l.length) * 16)) | rval];
}
function mask(v, w, k) {const shift = BigInt(w - k); return (v >> shift) << shift;}
function cidr(raw) {
  const [prefixText, queries] = raw.toString('ascii').trimEnd().split('\n\n');
  const route = {32: new Map(), 128: new Map()};
  const nets = prefixText.split('\n').map((s, i) => {
    const [a, b] = s.split('/'), [w, v] = ip(a), k = Number(b), p = mask(v, w, k);
    if (!route[w].has(k)) route[w].set(k, new Map());
    route[w].get(k).set(p, i + 1);
    return [w, p, k];
  });
  const levels = [32, 128].map(w => Array.from(route[w]).sort(([a], [b]) => b - a));
  nets.sort(([w, x, k], [z, y, h]) => w - z || (x < y ? -1 : x > y ? 1 : k - h));
  const compact = [];
  for (let [w, x, k] of nets) {
    let keep = true;
    while (compact.length) {
      const [v, y, h] = compact[compact.length - 1];
      if (v !== w) break;
      if (h <= k && mask(x, w, h) === y) { keep = false; break; }
      if (!k || h !== k || mask(x, w, k - 1) !== mask(y, w, k - 1)) break;
      compact.pop(); x = mask(x, w, --k);
    }
    if (keep) compact.push([w, x, k]);
  }
  const lines = queries.split('\n');
  const out = new Uint32Array(1 + 6 * compact.length + 13 * lines.length);
  let i = 0;
  const address = (w, x) => {
    out[i++] = w;
    if (w === 32) { out[i] = Number(x); i += 4; }
    else for (let j = 96n; j >= 0n; j -= 32n) out[i++] = Number((x >> j) & 0xffffffffn);
  };
  out[i++] = compact.length;
  for (const [w, x, k] of compact) { address(w, x); out[i++] = k; }
  const [p4, p6] = [ip('10.32.0.0')[1], ip('2001:db8::')[1]];
  for (const line of lines) {
    const [a, b] = line.split('/'), [w, v] = ip(a), k = Number(b), p = mask(v, w, k), f = w === 128 ? 1 : 0;
    let hit = 0;
    for (const [n, table] of levels[f]) if ((hit = table.get(mask(v, w, n)) || 0)) break;
    const len = Math.min(k, f ? 40 : 16);
    address(w, v); address(w, p); out[i++] = k; out[i++] = hit;
    out[i++] = Number(mask(p, w, len) === mask(f ? p6 : p4, w, len));
  }
  return bytes(out);
}
function params(s) {
  const [head, ...rest] = s.split(/;\s*/);
  return [head.toLowerCase(), Object.fromEntries(rest.map(s => s.split('=')))];
}
function subject(s) {
  return s.replace(/=\?UTF-8\?([QB])\?([^?]*)\?=/gi, (_, kind, text) => {
    if (kind.toUpperCase() === 'B') return Buffer.from(text, 'base64').toString('utf8');
    const escaped = text.replaceAll('_', ' ').replace(/=([0-9a-f]{2})/gi, (_, h) => String.fromCharCode(parseInt(h, 16)));
    return Buffer.from(escaped, 'latin1').toString('utf8');
  });
}
function mime(raw) {
  const out = Buffer.allocUnsafe(raw.length);
  let n = 0;
  const u32 = x => { out.writeUInt32LE(x, n); n += 4; };
  const frame = s => { const k = Buffer.byteLength(s); u32(k); n += out.write(s, n, k); };
  for (let i = 0; i < raw.length;) {
    const len = raw.readUInt32LE(i); i += 4;
    const text = raw.toString('ascii', i, i + len); i += len;
    const delims = Array.from(text.matchAll(/(?:^|\r\n)--mix-boundary(--)?[ \t]*\r\n/g));
    if (delims.length < 2 || !delims.at(-1)[1]) throw new Error('missing close delimiter');
    u32(delims.length - 1);
    for (let j = 0; j + 1 < delims.length; j++) {
      const start = delims[j].index + delims[j][0].length, hEnd = text.indexOf('\r\n\r\n', start);
      const hdr = {};
      for (const line of text.slice(start, hEnd).split('\r\n')) {
        const k = line.indexOf(':'); hdr[line.slice(0, k).toLowerCase()] = line.slice(k + 1).trim();
      }
      const [ct, {charset = ''}] = params(hdr['content-type']);
      const [, {name, filename = ''}] = params(hdr['content-disposition']);
      for (const field of [name, filename, ct, charset, subject(hdr.subject || ''), text.slice(hEnd + 4, delims[j + 1].index)]) frame(field);
    }
  }
  return out.subarray(0, n);
}
function cronField(s, n) {
  if (s[0] !== '*') return s.split(',').map(Number).sort((a, b) => a - b);
  const step = n && s.length > 1 ? Number(s.slice(2)) : 1;
  return Array.from({length: Math.ceil(n / step)}, (_, i) => i * step);
}
function cron(raw) {
  const out = new Uint32Array(500000); let i = 0;
  for (const line of raw.toString('ascii').trimEnd().split('\n')) {
    const [m, h, dom, mon, w] = line.split(' ');
    if (dom !== '*' || mon !== '*') throw new Error('unsupported cron fixture fields');
    const mins = cronField(m, 60), hours = cronField(h, 24), days = cronField(w, 7);
    const times = hours.flatMap(h => mins.map(m => 60 * h + m));
    const start = 1704067200 / 60;
    let day = Math.floor(start / 1440), k = 0, remain = 1000;
    while (k < times.length && times[k] <= start % 1440) k++;
    while (remain) {
      if (days.includes((day + 4) % 7)) {
        while (k < times.length && remain) { out[i++] = (day * 1440 + times[k++]) * 60; remain--; }
      }
      day++; k = 0;
    }
  }
  return bytes(out);
}

const [work, path, target] = process.argv.slice(2), raw = fs.readFileSync(path);
const fn = {uri, cidr, mime, cron}[work], out = fn ? fn(raw) : graph(work, raw);
if (target) fs.writeFileSync(target, out);
console.log(out.length, out[out.length >>> 1]);
