// bench/datalog/datalog_js.js -- Node V8 typed-array indexed semi-naive Datalog baseline.
'use strict';
const fs = require('fs');

function hash1(a) {
  const h = Math.imul((a + 1) | 0, 2654435761 | 0) >>> 0;
  return (h ^ (h >>> 16)) & 0x3fffffff;
}

function hash2(a, b) {
  const h0 = Math.imul((a + 1) | 0, 2654435761 | 0) >>> 0;
  const h1 = Math.imul((b + 1) | 0, 2246822519 | 0) >>> 0;
  const h = (h0 ^ h1 ^ (h0 >>> 15)) >>> 0;
  return (h ^ (h >>> 16)) & 0x3fffffff;
}

function nextPow2(n) {
  let p = 64;
  while (p < n) p <<= 1;
  return p;
}

class Rel2 {
  constructor(cap) {
    const c = cap < 64 ? 64 : cap;
    this.len = 0;
    this.cap = c;
    this.a = new Int32Array(c);
    this.b = new Int32Array(c);
    const hc = nextPow2(c * 2);
    this.ht = new Uint32Array(hc);
    this.mask = hc - 1;
  }
  rehash(nc) {
    const nht = new Uint32Array(nc);
    const mask = nc - 1;
    const a = this.a, b = this.b, len = this.len;
    for (let i = 0; i < len; i++) {
      let slot = hash2(a[i], b[i]) & mask;
      while (nht[slot] !== 0) slot = (slot + 1) & mask;
      nht[slot] = i + 1;
    }
    this.ht = nht;
    this.mask = mask;
  }
  contains(x, y) {
    if (this.len === 0) return false;
    const mask = this.mask, ht = this.ht, a = this.a, b = this.b;
    let slot = hash2(x, y) & mask;
    for (;;) {
      const ent = ht[slot];
      if (ent === 0) return false;
      const i = ent - 1;
      if (a[i] === x && b[i] === y) return true;
      slot = (slot + 1) & mask;
    }
  }
  insert(x, y) {
    const mask = this.mask, ht = this.ht;
    let a = this.a, b = this.b;
    let slot = hash2(x, y) & mask;
    for (;;) {
      const ent = ht[slot];
      if (ent === 0) break;
      const i = ent - 1;
      if (a[i] === x && b[i] === y) return false;
      slot = (slot + 1) & mask;
    }
    if (this.len === this.cap) {
      const nc = this.cap * 2;
      const na = new Int32Array(nc), nb = new Int32Array(nc);
      na.set(a); nb.set(b);
      this.a = a = na; this.b = b = nb; this.cap = nc;
    }
    a[this.len] = x;
    b[this.len] = y;
    this.len++;
    if (this.len * 10 >= (this.mask + 1) * 6) {
      this.rehash((this.mask + 1) * 2);
    } else {
      ht[slot] = this.len;
    }
    return true;
  }
}

class Rel1 {
  constructor(cap) {
    const c = cap < 64 ? 64 : cap;
    this.len = 0;
    this.cap = c;
    this.a = new Int32Array(c);
    const hc = nextPow2(c * 2);
    this.ht = new Uint32Array(hc);
    this.mask = hc - 1;
  }
  rehash(nc) {
    const nht = new Uint32Array(nc);
    const mask = nc - 1;
    const a = this.a, len = this.len;
    for (let i = 0; i < len; i++) {
      let slot = hash1(a[i]) & mask;
      while (nht[slot] !== 0) slot = (slot + 1) & mask;
      nht[slot] = i + 1;
    }
    this.ht = nht;
    this.mask = mask;
  }
  contains(x) {
    if (this.len === 0) return false;
    const mask = this.mask, ht = this.ht, a = this.a;
    let slot = hash1(x) & mask;
    for (;;) {
      const ent = ht[slot];
      if (ent === 0) return false;
      if (a[ent - 1] === x) return true;
      slot = (slot + 1) & mask;
    }
  }
  insert(x) {
    const mask = this.mask, ht = this.ht;
    let a = this.a;
    let slot = hash1(x) & mask;
    for (;;) {
      const ent = ht[slot];
      if (ent === 0) break;
      if (a[ent - 1] === x) return false;
      slot = (slot + 1) & mask;
    }
    if (this.len === this.cap) {
      const nc = this.cap * 2;
      const na = new Int32Array(nc);
      na.set(a);
      this.a = a = na; this.cap = nc;
    }
    a[this.len++] = x;
    if (this.len * 10 >= (this.mask + 1) * 6) {
      this.rehash((this.mask + 1) * 2);
    } else {
      ht[slot] = this.len;
    }
    return true;
  }
}

class Idx2 {
  constructor(col) {
    this.col = col;
    this.heads = null;
    this.mask = 0;
    this.next = null;
    this.indexed = 0;
  }
  sync(r) {
    const n = r.len;
    if (n === 0 || this.indexed >= n) return;
    const rehash = this.heads === null || n > this.heads.length;
    if (this.next === null || n > this.next.length) {
      const nn = new Int32Array(nextPow2(n));
      if (this.next !== null) nn.set(this.next.subarray(0, this.indexed));
      this.next = nn;
    }
    if (rehash) {
      const hc = nextPow2(n * 2);
      this.heads = new Int32Array(hc);
      this.heads.fill(-1);
      this.mask = hc - 1;
      this.indexed = 0;
    }
    const heads = this.heads, next = this.next, mask = this.mask;
    const colArr = this.col === 0 ? r.a : r.b;
    for (let row = this.indexed; row < n; row++) {
      const b = hash1(colArr[row]) & mask;
      next[row] = heads[b];
      heads[b] = row;
    }
    this.indexed = n;
  }
}

function loadFixture(path) {
  const lines = fs.readFileSync(path, 'utf8').split('\n');
  const rows = [];
  for (let i = 0; i < lines.length; i++) {
    const ln = lines[i].trim();
    if (!ln) continue;
    const ps = ln.split(' ');
    rows.push({ pred: ps[0], a: ps[1] | 0, b: ps.length > 2 ? (ps[2] | 0) : 0 });
  }
  return rows;
}

function fmtRel2(name, r) {
  const arr = new Array(r.len);
  for (let i = 0; i < r.len; i++) arr[i] = [r.a[i], r.b[i]];
  arr.sort((x, y) => (x[0] !== y[0] ? x[0] - y[0] : x[1] - y[1]));
  const out = new Array(r.len);
  for (let i = 0; i < r.len; i++) out[i] = `${name} ${arr[i][0]} ${arr[i][1]}\n`;
  return out.join('');
}

function fmtRel1(name, r) {
  const arr = Array.from(r.a.subarray(0, r.len)).sort((x, y) => x - y);
  return arr.map((v) => `${name} ${v}\n`).join('');
}

function runTC(rows, vout) {
  const edge = new Rel2(2048), tc = new Rel2(16384), edgeC0 = new Idx2(0);
  for (let i = 0; i < rows.length; i++) {
    if (rows[i].pred === 'edge') {
      edge.insert(rows[i].a, rows[i].b);
      tc.insert(rows[i].a, rows[i].b);
    }
  }
  edgeC0.sync(edge);
  let dstart = 0;
  while (dstart < tc.len) {
    const nd = new Rel2(1024);
    const dend = tc.len;
    const heads = edgeC0.heads, next = edgeC0.next, mask = edgeC0.mask;
    const ea = edge.a, eb = edge.b, tca = tc.a, tcb = tc.b;
    for (let r0 = dstart; r0 < dend; r0++) {
      const x = tca[r0], z = tcb[r0];
      for (let er = heads[hash1(z) & mask]; er >= 0; er = next[er]) {
        if (ea[er] === z) {
          const y = eb[er];
          if (!tc.contains(x, y)) nd.insert(x, y);
        }
      }
    }
    dstart = dend;
    for (let i = 0; i < nd.len; i++) tc.insert(nd.a[i], nd.b[i]);
  }
  if (vout) fs.writeFileSync(vout, fmtRel2('tc', tc));
  return tc.len;
}

function runAndersen(rows, vout) {
  const loadR = new Rel2(256), storeR = new Rel2(256);
  const pts = new Rel2(16384), assign = new Rel2(8192);
  const loadC1 = new Idx2(1), storeC0 = new Idx2(0), ptsC0 = new Idx2(0), assignC1 = new Idx2(1);
  for (let i = 0; i < rows.length; i++) {
    const r = rows[i];
    if (r.pred === 'alloc') pts.insert(r.a, r.b);
    else if (r.pred === 'base_assign') assign.insert(r.a, r.b);
    else if (r.pred === 'load') loadR.insert(r.a, r.b);
    else if (r.pred === 'store') storeR.insert(r.a, r.b);
  }
  loadC1.sync(loadR);
  storeC0.sync(storeR);
  let dPts = 0, dAsg = 0;
  while (dPts < pts.len || dAsg < assign.len) {
    ptsC0.sync(pts);
    assignC1.sync(assign);
    const ndPts = new Rel2(1024), ndAsg = new Rel2(1024);
    const ePts = pts.len, eAsg = assign.len;
    if (dAsg < eAsg && pts.len > 0) {
      const heads = ptsC0.heads, next = ptsC0.next, m = ptsC0.mask;
      const pa = pts.a, pb = pts.b, aa = assign.a, ab = assign.b;
      for (let r0 = dAsg; r0 < eAsg; r0++) {
        const x = aa[r0], y = ab[r0];
        for (let r1 = heads[hash1(y) & m]; r1 >= 0; r1 = next[r1]) {
          if (pa[r1] === y) {
            const h = pb[r1];
            if (!pts.contains(x, h)) ndPts.insert(x, h);
          }
        }
      }
    }
    if (dPts < ePts && dAsg > 0) {
      const heads = assignC1.heads, next = assignC1.next, m = assignC1.mask;
      const pa = pts.a, pb = pts.b, aa = assign.a, ab = assign.b;
      for (let r0 = dPts; r0 < ePts; r0++) {
        const y = pa[r0], h = pb[r0];
        for (let r1 = heads[hash1(y) & m]; r1 >= 0; r1 = next[r1]) {
          if (r1 < dAsg && ab[r1] === y) {
            const x = aa[r1];
            if (!pts.contains(x, h)) ndPts.insert(x, h);
          }
        }
      }
    }
    if (dPts < ePts && loadR.len > 0) {
      const heads = loadC1.heads, next = loadC1.next, m = loadC1.mask;
      const pa = pts.a, pb = pts.b, la = loadR.a, lb = loadR.b;
      for (let r0 = dPts; r0 < ePts; r0++) {
        const y = pa[r0], z = pb[r0];
        for (let r1 = heads[hash1(y) & m]; r1 >= 0; r1 = next[r1]) {
          if (lb[r1] === y) {
            const x = la[r1];
            if (!assign.contains(x, z)) ndAsg.insert(x, z);
          }
        }
      }
    }
    if (dPts < ePts && storeR.len > 0) {
      const heads = storeC0.heads, next = storeC0.next, m = storeC0.mask;
      const pa = pts.a, pb = pts.b, sa = storeR.a, sb = storeR.b;
      for (let r0 = dPts; r0 < ePts; r0++) {
        const x = pa[r0], z = pb[r0];
        for (let r1 = heads[hash1(x) & m]; r1 >= 0; r1 = next[r1]) {
          if (sa[r1] === x) {
            const y = sb[r1];
            if (!assign.contains(z, y)) ndAsg.insert(z, y);
          }
        }
      }
    }
    dPts = ePts; dAsg = eAsg;
    for (let i = 0; i < ndPts.len; i++) pts.insert(ndPts.a[i], ndPts.b[i]);
    for (let i = 0; i < ndAsg.len; i++) assign.insert(ndAsg.a[i], ndAsg.b[i]);
  }
  if (vout) fs.writeFileSync(vout, fmtRel2('assign', assign) + fmtRel2('pts', pts));
  return pts.len + assign.len;
}

function runSG(rows, vout) {
  const up = new Rel2(2048), down = new Rel2(2048), sg = new Rel2(16384), sgU = new Rel2(8192);
  const node = new Rel1(1024), reach = new Rel1(512), unreach = new Rel1(512);
  const upC1 = new Idx2(1), upC0 = new Idx2(0), downC0 = new Idx2(0);
  for (let i = 0; i < rows.length; i++) {
    const r = rows[i];
    if (r.pred === 'up') up.insert(r.a, r.b);
    else if (r.pred === 'down') down.insert(r.a, r.b);
    else if (r.pred === 'flat') sg.insert(r.a, r.b);
    else if (r.pred === 'node') node.insert(r.a);
    else if (r.pred === 'root') reach.insert(r.a);
  }
  upC1.sync(up); upC0.sync(up); downC0.sync(down);
  let dSG = 0;
  while (dSG < sg.len) {
    const nd = new Rel2(1024);
    const eSG = sg.len;
    const uh = upC1.heads, un = upC1.next, um = upC1.mask;
    const dh = downC0.heads, dn = downC0.next, dm = downC0.mask;
    const ua = up.a, ub = up.b, da = down.a, db = down.b, sga = sg.a, sgb = sg.b;
    for (let r0 = dSG; r0 < eSG; r0++) {
      const a = sga[r0], b = sgb[r0];
      for (let ru = uh[hash1(a) & um]; ru >= 0; ru = un[ru]) {
        if (ub[ru] === a) {
          const x = ua[ru];
          for (let rd = dh[hash1(b) & dm]; rd >= 0; rd = dn[rd]) {
            if (da[rd] === b) {
              const y = db[rd];
              if (!sg.contains(x, y)) nd.insert(x, y);
            }
          }
        }
      }
    }
    dSG = eSG;
    for (let i = 0; i < nd.len; i++) sg.insert(nd.a[i], nd.b[i]);
  }
  let dR = 0;
  while (dR < reach.len) {
    const nd = new Rel1(128);
    const eR = reach.len;
    const uh = upC0.heads, un = upC0.next, um = upC0.mask;
    const ua = up.a, ub = up.b, ra = reach.a;
    for (let i = dR; i < eR; i++) {
      const x = ra[i];
      for (let ru = uh[hash1(x) & um]; ru >= 0; ru = un[ru]) {
        if (ua[ru] === x) {
          const y = ub[ru];
          if (!reach.contains(y)) nd.insert(y);
        }
      }
    }
    dR = eR;
    for (let i = 0; i < nd.len; i++) reach.insert(nd.a[i]);
  }
  for (let i = 0; i < node.len; i++) {
    if (!reach.contains(node.a[i])) unreach.insert(node.a[i]);
  }
  for (let i = 0; i < sg.len; i++) {
    const x = sg.a[i], y = sg.b[i];
    if (x !== y && !reach.contains(x) && !reach.contains(y)) sgU.insert(x, y);
  }
  if (vout) fs.writeFileSync(vout, fmtRel2('sg', sg) + fmtRel2('sg_unreach', sgU) + fmtRel1('unreachable', unreach));
  return sg.len + sgU.len + unreach.len;
}

const args = process.argv.slice(2);
if (args.length < 3) {
  console.error('usage: datalog_js.js <tc|andersen|sg> <dir> <reps> [vout]');
  process.exit(1);
}
const wl = args[0], dir = args[1], reps = Math.max(1, parseInt(args[2], 10) || 1), vout = args[3] || '';
const rows = loadFixture(`${dir}/${wl}.dat`);
const t0 = process.hrtime.bigint();
let tups = 0;
for (let r = 0; r < reps; r++) {
  const vo = r === reps - 1 ? vout : '';
  if (wl === 'tc') tups = runTC(rows, vo);
  else if (wl === 'andersen') tups = runAndersen(rows, vo);
  else tups = runSG(rows, vo);
}
const dtNs = Number((process.hrtime.bigint() - t0) / BigInt(reps));
console.log(`RESULT workload=${wl} tuples=${tups} kernel_ns=${dtNs}`);
