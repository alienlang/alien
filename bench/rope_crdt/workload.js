// bench/rope_crdt/workload.js -- Node.js arm of the exp.rope / exp.crdt_rga benchmark (same algorithms as Alien).
// Usage: node workload.js rope | rga   (prints "ms=<kernel ms> sha256=<digest> ..." like the Alien arm)
"use strict";
const crypto = require("crypto");

const xs = (x) => { x = (x ^ (x << 13)) >>> 0; x = (x ^ (x >>> 17)) >>> 0; x = (x ^ (x << 5)) >>> 0; return x; };
const enc = (s) => Buffer.from(s, "utf8");
const WORDS = ["the ", "quick ", "brown ", "fox ", "jumps\n", "é", "€", "😀", "over ", "lazy ", "dog\n", "\r\n", "λ ",
  "data ", "rope ", "ok\n"].map(enc);
const SNIPS = ["a", "hello ", "\n", "é", "€x", "😀\n", "line\r\n", "zz"].map(enc);
const RSNIPS = ["a", "bc", "é", "😀z", "\n", "xyz"].map((s) => Array.from(s));

// ---------------------------------------------------------------- persistent AVL rope (leaves are Buffers)
const MAXL = 1024, MINL = 256, TGT = 768;
function charsIn(s) { let c = 0; for (let i = 0; i < s.length; i++) if ((s[i] & 0xc0) !== 0x80) c++; return c; }
function nlsIn(s) { let c = 0, p = -1; while ((p = s.indexOf(10, p + 1)) >= 0) c++; return c; }
class Leaf { constructor(s, c = -1, l = -1) { this.s = s; this.c = c < 0 ? charsIn(s) : c; this.l = l < 0 ? nlsIn(s) : l; } }
class Node {
  constructor(a, b) {
    this.a = a; this.b = b; this.h = 1 + Math.max(ht(a), ht(b));
    this.n = nb(a) + nb(b); this.c = a.c + b.c; this.l = a.l + b.l;
  }
}
const EMPTY = new Leaf(Buffer.alloc(0));
const isLeaf = (r) => r instanceof Leaf;
const ht = (r) => (isLeaf(r) ? 1 : r.h);
const nb = (r) => (isLeaf(r) ? r.s.length : r.n);
function bal(a, b) {
  const ha = ht(a), hb = ht(b);
  if (ha > hb + 1) {
    const x = a.a, y = a.b;
    return ht(x) >= ht(y) ? new Node(x, new Node(y, b)) : new Node(new Node(x, y.a), new Node(y.b, b));
  }
  if (hb > ha + 1) {
    const x = b.a, y = b.b;
    return ht(y) >= ht(x) ? new Node(new Node(a, x), y) : new Node(new Node(a, x.a), new Node(x.b, y));
  }
  return new Node(a, b);
}
function join(a, b) {
  if (nb(a) === 0) return b;
  if (nb(b) === 0) return a;
  if (ht(a) > ht(b) + 1) return bal(a.a, join(a.b, b));
  if (ht(b) > ht(a) + 1) return bal(join(a, b.a), b.b);
  return new Node(a, b);
}
function lastText(r) { while (!isLeaf(r)) r = r.b; return r.s; }
function firstText(r) { while (!isLeaf(r)) r = r.a; return r.s; }
function dropLast(r) { return isLeaf(r) ? EMPTY : join(r.a, dropLast(r.b)); }
function dropFirst(r) { return isLeaf(r) ? EMPTY : join(dropFirst(r.a), r.b); }
function backToBoundary(s, i) { while (i > 0 && i < s.length && (s[i] & 0xc0) === 0x80) i--; return i; }
function build(v, lo, hi) { if (hi - lo === 1) return v[lo]; const m = (lo + hi) >> 1; return new Node(build(v, lo, m), build(v, m, hi)); }
function ofStr(s) {
  if (s.length === 0) return EMPTY;
  const out = []; let i = 0; const n = s.length;
  while (i < n) {
    const want = i + TGT;
    const e = want + MINL >= n ? n : backToBoundary(s, want);
    out.push(new Leaf(s.subarray(i, e))); i = e;
  }
  return build(out, 0, out.length);
}
const leavesOf = (s) => (s.length <= MAXL ? new Leaf(s) : ofStr(s));
function concat(a, b) {
  if (nb(a) === 0) return b;
  if (nb(b) === 0) return a;
  const x = lastText(a), y = firstText(b);
  if (x.length >= MINL && y.length >= MINL) return join(a, b);
  return seam(dropLast(a), Buffer.concat([x, y]), dropFirst(b));
}
function seam(a, c, b) {
  if (c.length >= MINL || nb(a) === 0 || nb(b) === 0) return join(join(a, leavesOf(c)), b);
  return join(join(dropLast(a), leavesOf(Buffer.concat([lastText(a), c]))), b);
}
function splitAt(r, i) {
  if (isLeaf(r)) {
    if (i <= 0) return [EMPTY, r];
    if (i >= r.s.length) return [r, EMPTY];
    return [new Leaf(r.s.subarray(0, i)), new Leaf(r.s.subarray(i))];
  }
  const na = nb(r.a);
  if (i === na) return [r.a, r.b];
  if (i < na) { const [p, q] = splitAt(r.a, i); return [p, join(q, r.b)]; }
  const [p, q] = splitAt(r.b, i - na); return [join(r.a, p), q];
}
function insLeaf(r, i, s, cs, ls) {
  if (isLeaf(r)) {
    const t = Buffer.concat([r.s.subarray(0, i), s, r.s.subarray(i)]);
    return t.length <= MAXL ? new Leaf(t, r.c + cs, r.l + ls) : ofStr(t);
  }
  const na = nb(r.a);
  if (i < na) { const x = insLeaf(r.a, i, s, cs, ls); return ht(x) === ht(r.a) ? new Node(x, r.b) : join(x, r.b); }
  const x = insLeaf(r.b, i - na, s, cs, ls); return ht(x) === ht(r.b) ? new Node(r.a, x) : join(r.a, x);
}
function insert(r, i, s) {
  if (s.length === 0) return r;
  if (nb(r) === 0) return ofStr(s);
  if (s.length <= MAXL) return insLeaf(r, i, s, charsIn(s), nlsIn(s));
  const [p, q] = splitAt(r, i); return concat(concat(p, ofStr(s)), q);
}
function delLeaf(r, i, j, fst, lst) {
  if (isLeaf(r)) {
    const m = r.s.length - (j - i);
    if (!(m > 0 && (fst || lst || m >= MINL))) return null;
    const cut = r.s.subarray(i, j);
    return new Leaf(Buffer.concat([r.s.subarray(0, i), r.s.subarray(j)]), r.c - charsIn(cut), r.l - nlsIn(cut));
  }
  const na = nb(r.a);
  if (j <= na) { const x = delLeaf(r.a, i, j, fst, false); return x === null ? null : new Node(x, r.b); }
  if (i >= na) { const x = delLeaf(r.b, i - na, j - na, false, lst); return x === null ? null : new Node(r.a, x); }
  return null;
}
function del(r, i, j) {
  if (i === j) return r;
  const f = delLeaf(r, i, j, true, true);
  if (f !== null) return f;
  const [p, q] = splitAt(r, i); return concat(p, splitAt(q, j - i)[1]);
}
function c2b(r, ci) {
  let acc = 0;
  while (!isLeaf(r)) { if (ci < r.a.c) r = r.a; else { ci -= r.a.c; acc += nb(r.a); r = r.b; } }
  const s = r.s; let i = 0;
  for (;;) { if (i >= s.length) return acc + s.length; if ((s[i] & 0xc0) === 0x80) { i++; continue; } if (ci === 0) return acc + i; ci--; i++; }
}
function l2b(r, k) {
  let acc = 0;
  while (!isLeaf(r)) { if (k <= r.a.l) r = r.a; else { k -= r.a.l; acc += nb(r.a); r = r.b; } }
  let p = -1; for (let t = 0; t < k; t++) p = r.s.indexOf(10, p + 1);
  return acc + p + 1;
}
function substr(r, i, j, out) {
  if (i >= j || i >= nb(r) || j <= 0) return;
  if (isLeaf(r)) { out.push(r.s.subarray(Math.max(i, 0), Math.min(j, r.s.length))); return; }
  const na = nb(r.a); substr(r.a, i, j, out); substr(r.b, i - na, j - na, out);
}
function line(r, k) {
  const st = k === 0 ? 0 : l2b(r, k), en = k === r.l ? nb(r) : l2b(r, k + 1);
  const out = []; substr(r, st, en, out); return Buffer.concat(out);
}
function ropeMain() {
  let x = 2463534242 >>> 0; const parts = []; let n = 0;
  for (;;) { x = xs(x); const w = WORDS[x % 16]; if (n + w.length > 1048576) break; parts.push(w); n += w.length; }
  const doc = Buffer.concat(parts);
  const t0 = process.hrtime.bigint();
  let r = ofStr(doc); x = 88172645; let csum = 0; const snaps = [];
  for (let i = 0; i < 100000; i++) {
    if (i % 10000 === 0) snaps.push(r);
    const x1 = xs(x), x2 = xs(x1), x3 = xs(x2); x = x3;
    const op = x1 % 100, nc = r.c;
    if (op < 45) r = insert(r, c2b(r, x2 % (nc + 1)), SNIPS[x3 % 8]);
    else if (op < 90) {
      if (nc > 0) { const ci = x2 % nc, cj = Math.min(nc, ci + 1 + (x3 % 8)); r = del(r, c2b(r, ci), c2b(r, cj)); }
    } else {
      const ln = line(r, x2 % (r.l + 1));
      csum = Number((BigInt(csum) * 31n + BigInt(ln.length + (ln.length > 0 ? ln[0] : 0))) & 0xffffffffn);
    }
  }
  const ms = Number(process.hrtime.bigint() - t0) / 1e6;
  const out = []; substr(r, 0, nb(r), out); const txt = Buffer.concat(out);
  const snapsum = snaps.reduce((s, q) => s + nb(q), 0);
  console.log(`ms=${ms.toFixed(3)} sha256=${crypto.createHash("sha256").update(txt).digest("hex")} checksum=${csum} snapsum=${snapsum} len=${txt.length}`);
}

// ---------------------------------------------------------------- RGA (blocks of <= 64 elements, chunks of <= 64 blocks)
const BMAX = 64, BHALF = 32, CMAX = 64;
// Packed ids (replica * 2^36 + seq) and keys (Lamport * 2^24 + replica) as in Alien; with 3 replicas and under 2^17
// seqs and stamps they stay far below 2^53, so plain numbers are exact.
const P36 = 68719476736, P24 = 16777216;
class Rga {
  constructor(r) { this.r = r; this.clock = 0; this.vc = new Map(); this.chunks = []; this.bpos = []; this.where = new Map();
    this.pending = new Map(); this.prep = new Map(); this.nvis = 0; }
  find(id) {
    const ser = this.where.get(id); if (ser === undefined) return null;
    const [ci, bi] = this.bpos[ser], els = this.chunks[ci].blks[bi].els;
    for (let o = 0; o < els.length; o++) if (els[o].id === id) return [ci, bi, o];
    return null;
  }
  nextBlk(ci, bi) {
    if (bi + 1 < this.chunks[ci].blks.length) return [ci, bi + 1];
    if (ci + 1 < this.chunks.length) return [ci + 1, 0];
    return null;
  }
  skip(ci, bi, off, key) {
    const cs = this.chunks;
    for (;;) {
      const els = cs[ci].blks[bi].els;
      if (off < els.length) { if (els[off].key > key) { off++; continue; } return [ci, bi, off]; }
      const nx = this.nextBlk(ci, bi);
      if (nx !== null && cs[nx[0]].blks[nx[1]].els[0].key > key) { ci = nx[0]; bi = nx[1]; off = 1; continue; }
      return [ci, bi, off];
    }
  }
  cut(els, ser, nxt) {
    const n = els.length, k = Math.floor((n + BHALF - 1) / BHALF), sz = Math.floor((n + k - 1) / k), pieces = [];
    for (let i = 0; i < n; i += sz) {
      const piece = els.slice(i, i + sz); let vis = 0;
      for (const e of piece) if (!e.dead) vis++;
      pieces.push({ ser, els: piece, vis }); ser = nxt; nxt++;
    }
    return [pieces, ser];
  }
  regroup(blks) {
    const half = CMAX / 2, out = [];
    for (let i = 0; i < blks.length; i += half) { const b = blks.slice(i, i + half); out.push({ blks: b, vis: b.reduce((s, x) => s + x.vis, 0) }); }
    return out;
  }
  relayout(pieces, nser) {
    for (const b of pieces) for (const e of b.els) this.where.set(e.id, b.ser);
    this.bpos = new Array(nser);
    this.chunks.forEach((c, ci) => c.blks.forEach((b, bi) => { this.bpos[b.ser] = [ci, bi]; }));
  }
  insertAt(ci, bi, off, nw) {
    this.nvis += nw.length;
    if (this.chunks.length === 0) { const [pieces, nser] = this.cut(nw.slice(), 0, 1); this.chunks = this.regroup(pieces); this.relayout(pieces, nser); return; }
    const c = this.chunks[ci], blk = c.blks[bi], els = blk.els.slice(0, off).concat(nw, blk.els.slice(off));
    if (els.length <= BMAX) {
      c.blks[bi] = { ser: blk.ser, els, vis: blk.vis + nw.length }; c.vis += nw.length;
      for (const e of nw) this.where.set(e.id, blk.ser);
      return;
    }
    const [pieces, nser] = this.cut(els, blk.ser, this.bpos.length);
    const blks = c.blks.slice(0, bi).concat(pieces, c.blks.slice(bi + 1));
    const mid = blks.length <= CMAX ? [{ blks, vis: c.vis + nw.length }] : this.regroup(blks);
    this.chunks = this.chunks.slice(0, ci).concat(mid, this.chunks.slice(ci + 1));
    this.relayout(pieces, nser);
  }
  integrate(op, q) {
    let last, top;
    if (op.t === 1) {
      const nw = []; let prev = op.o;
      op.text.forEach((ch, j) => { const id = op.r * P36 + op.s + j; nw.push({ id, key: (op.l + j) * P24 + op.r, origin: prev, dead: false, ch }); prev = id; });
      let pos;
      if (this.chunks.length === 0) pos = [0, 0, 0];
      else if (q === null) pos = this.skip(0, 0, 0, nw[0].key);
      else pos = this.skip(q[0], q[1], q[2] + 1, nw[0].key);
      this.insertAt(pos[0], pos[1], pos[2], nw);
      last = op.s + op.text.length - 1; top = op.l + op.text.length - 1;
    } else {
      const c = this.chunks[q[0]], blk = c.blks[q[1]], e = blk.els[q[2]];
      if (!e.dead) {
        const els = blk.els.slice(); els[q[2]] = { id: e.id, key: e.key, origin: e.origin, dead: true, ch: e.ch };
        c.blks[q[1]] = { ser: blk.ser, els, vis: blk.vis - 1 }; c.vis--; this.nvis--;
      }
      last = op.s; top = op.l;
    }
    this.vc.set(op.r, last); if (top > this.clock) this.clock = top;
  }
  // returns "dup" | "bad" | "wait" | { q } (ready; q is the dependency position or null)
  readiness(op) {
    const k = op.t === 1 ? op.text.length : 1, have = this.vc.get(op.r) || 0;
    if (op.s + k - 1 <= have) return "dup";
    if (op.s <= have) return "bad";
    if (op.s > have + 1) return "wait";
    const dep = op.t === 1 ? op.o : op.x;
    if (dep === 0) return { q: null };
    const q = this.find(dep); if (q === null) return "wait";
    return op.l > Math.floor(this.chunks[q[0]].blks[q[1]].els[q[2]].key / P24) ? { q } : "bad";
  }
  trim(op) {
    if (op.t !== 1) return op;
    const have = this.vc.get(op.r) || 0;
    if (op.s <= have && have < op.s + op.text.length - 1) {
      const n = have - op.s + 1;
      return { t: 1, r: op.r, s: op.s + n, l: op.l + n, o: op.r * P36 + op.s + n - 1, text: op.text.slice(n) };
    }
    return op;
  }
  enqueue(op) {
    const units = op.t === 2 ? [op] : op.text.map((ch, j) => ({ t: 1, r: op.r, s: op.s + j, l: op.l + j, o: j === 0 ? op.o : op.r * P36 + op.s + j - 1, text: [ch] }));
    for (const u of units) { const key = u.r * P36 + u.s; if (!this.pending.has(key)) { this.pending.set(key, u); this.prep.set(u.r, (this.prep.get(u.r) || 0) + 1); } }
  }
  drain() {
    let moved = true;
    while (moved) {
      moved = false;
      for (const r of Array.from(this.prep.keys())) {
        for (;;) {
          const s = (this.vc.get(r) || 0) + 1, key = r * P36 + s, op = this.pending.get(key);
          if (op === undefined) break;
          const rd = this.readiness(op); if (rd === "wait") break;
          this.pending.delete(key); const c = this.prep.get(r) - 1; if (c === 0) this.prep.delete(r); else this.prep.set(r, c);
          if (rd !== "dup" && rd !== "bad") { this.integrate(op, rd.q); moved = true; }
          if (!this.prep.has(r)) break;
        }
      }
    }
  }
  apply(op0) {
    const op = this.trim(op0), rd = this.readiness(op);
    if (rd === "wait") this.enqueue(op); else if (rd !== "dup" && rd !== "bad") { this.integrate(op, rd.q); this.drain(); }
  }
  visPos(i) {
    const cs = this.chunks;
    for (let ci = 0; ci < cs.length; ci++) {
      const c = cs[ci]; if (i >= c.vis) { i -= c.vis; continue; }
      for (let bi = 0; bi < c.blks.length; bi++) {
        const b = c.blks[bi]; if (i >= b.vis) { i -= b.vis; continue; }
        for (let o = 0; o < b.els.length; o++) if (!b.els[o].dead) { if (i === 0) return [ci, bi, o]; i--; }
      }
    }
    throw new Error("visPos");
  }
  localInsert(pos, text) {
    let o = 0; if (pos > 0) { const p = this.visPos(pos - 1); o = this.chunks[p[0]].blks[p[1]].els[p[2]].id; }
    const op = { t: 1, r: this.r, s: (this.vc.get(this.r) || 0) + 1, l: this.clock + 1, o, text };
    this.apply(op); return op;
  }
  localDelete(pos, n) {
    const ids = []; let [ci, bi, off] = this.visPos(pos);
    while (ids.length < n) {
      const els = this.chunks[ci].blks[bi].els;
      if (off >= els.length) { [ci, bi] = this.nextBlk(ci, bi); off = 0; continue; }
      if (!els[off].dead) ids.push(els[off].id); off++;
    }
    return ids.map((x) => { const op = { t: 2, r: this.r, s: (this.vc.get(this.r) || 0) + 1, l: this.clock + 1, x }; this.apply(op); return op; });
  }
  text() { let s = ""; for (const c of this.chunks) for (const b of c.blks) for (const e of b.els) if (!e.dead) s += e.ch; return s; }
  elems() { let n = 0; for (const c of this.chunks) for (const b of c.blks) n += b.els.length; return n; }
}
function rgaMain() {
  const t0 = process.hrtime.bigint();
  const reps = [new Rga(1), new Rga(2), new Rga(3)];
  let x = 2463534242 >>> 0, cur = [[], [], []], prev = [[], [], []], edits = 0;
  const deliver = (i) => {
    const v = prev[(i + 1) % 3].concat(prev[(i + 2) % 3]);
    for (let k = v.length - 1; k > 0; k--) { x = xs(x); const j = x % (k + 1); const tmp = v[k]; v[k] = v[j]; v[j] = tmp; }
    for (const op of v) reps[i].apply(op);
  };
  while (edits < 50000) {
    for (let i = 0; i < 3; i++) {
      for (let e = 0; e < 25; e++) {
        const d = reps[i]; const x1 = xs(x), x2 = xs(x1), x3 = xs(x2); x = x3; const n = d.nvis;
        if (n === 0 || x1 % 100 < 60) cur[i].push(d.localInsert(x2 % (n + 1), RSNIPS[x3 % 6]));
        else { const p = x2 % n; const k = p + 2 > n ? 1 : 1 + (x3 % 2); cur[i].push(...d.localDelete(p, k)); }
        edits++;
      }
    }
    for (let i = 0; i < 3; i++) deliver(i);
    prev = cur; cur = [[], [], []];
  }
  for (let i = 0; i < 3; i++) deliver(i);
  const ms = Number(process.hrtime.bigint() - t0) / 1e6;
  const ta = reps[0].text(), conv = ta === reps[1].text() && ta === reps[2].text();
  const elems = reps[0].elems();
  console.log(`ms=${ms.toFixed(3)} sha256=${crypto.createHash("sha256").update(Buffer.from(ta, "utf8")).digest("hex")} converged=${conv ? 1 : 0} chars=${reps[0].nvis} elems=${elems} edits=${edits}`);
}
(process.argv[2] === "rga" ? rgaMain : ropeMain)();
