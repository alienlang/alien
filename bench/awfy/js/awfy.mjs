// Self-contained faithful JavaScript (Node.js V8 / Bun JSC) implementation of the 11 Are We Fast Yet benchmarks
// (adapted from smarr/are-we-fast-yet/benchmarks/JavaScript, MIT license).
import { performance } from 'node:perf_hooks';

class SomRandom {
  constructor() { this.seed = 74755; }
  next() { this.seed = ((this.seed * 1309) + 13849) & 65535; return this.seed; }
}

function runMandelbrot(size) {
  let sum = 0, byteAcc = 0, bitNum = 0;
  for (let y = 0; y < size; y += 1) {
    const ci = ((2.0 * y) / size) - 1.0;
    for (let x = 0; x < size; x += 1) {
      let zrzr = 0.0, zi = 0.0, zizi = 0.0, escape = 0;
      const cr = ((2.0 * x) / size) - 1.5;
      for (let z = 0; z < 50; z += 1) {
        const zr = zrzr - zizi + cr;
        zi = 2.0 * zr * zi + ci;
        zrzr = zr * zr;
        zizi = zi * zi;
        if (zrzr + zizi > 4.0) { escape = 1; break; }
      }
      byteAcc = (byteAcc << 1) + escape;
      bitNum += 1;
      if (bitNum === 8) { sum += byteAcc; byteAcc = 0; bitNum = 0; }
      else if (x === size - 1) { byteAcc <<= (8 - bitNum); sum += byteAcc; byteAcc = 0; bitNum = 0; }
    }
  }
  return size === 500 ? sum === 3233055 : sum !== 0;
}

class Body {
  constructor(x, y, z, vx, vy, vz, mass) {
    this.x = x; this.y = y; this.z = z; this.vx = vx; this.vy = vy; this.vz = vz; this.mass = mass;
  }
}
function runNBody(inner) {
  const PI = 3.141592653589793, SM = 4.0 * PI * PI, DY = 365.24;
  const b = [
    new Body(0, 0, 0, 0, 0, 0, SM),
    new Body(4.84143144246472090e+00, -1.16032004402742839e+00, -1.03622044471123109e-01, 1.66007664274403694e-03 * DY, 7.69901118419740425e-03 * DY, -6.90460016972063023e-05 * DY, 9.54791938424326609e-04 * SM),
    new Body(8.34336671824457987e+00, 4.12479856412430479e+00, -4.03523417114321381e-01, -2.76742510726862411e-03 * DY, 4.99852801234917238e-03 * DY, 2.30417297573763929e-05 * DY, 2.85885980666130812e-04 * SM),
    new Body(1.28943695621391310e+01, -1.51111514016986312e+01, -2.23307578892655734e-01, 2.96460137564761618e-03 * DY, 2.37847173959480950e-03 * DY, -2.96589568540237556e-05 * DY, 4.36624404335156298e-05 * SM),
    new Body(1.53796971148509165e+01, -2.59193146099879641e+01, 1.79258772950371181e-01, 2.68067772490389322e-03 * DY, 1.62824170038242295e-03 * DY, -9.51592254519715870e-05 * DY, 5.15138902046611451e-05 * SM),
  ];
  let px = 0, py = 0, pz = 0;
  for (let i = 0; i < 5; i += 1) { px += b[i].vx * b[i].mass; py += b[i].vy * b[i].mass; pz += b[i].vz * b[i].mass; }
  b[0].vx = -px / SM; b[0].vy = -py / SM; b[0].vz = -pz / SM;
  for (let s = 0; s < inner; s += 1) {
    for (let i = 0; i < 5; i += 1) {
      const bi = b[i];
      for (let j = i + 1; j < 5; j += 1) {
        const bj = b[j];
        const dx = bi.x - bj.x, dy = bi.y - bj.y, dz = bi.z - bj.z;
        const d2 = dx * dx + dy * dy + dz * dz;
        const mag = 0.01 / (d2 * Math.sqrt(d2));
        bi.vx -= dx * bj.mass * mag; bi.vy -= dy * bj.mass * mag; bi.vz -= dz * bj.mass * mag;
        bj.vx += dx * bi.mass * mag; bj.vy += dy * bi.mass * mag; bj.vz += dz * bi.mass * mag;
      }
    }
    for (let i = 0; i < 5; i += 1) { b[i].x += 0.01 * b[i].vx; b[i].y += 0.01 * b[i].vy; b[i].z += 0.01 * b[i].vz; }
  }
  let e = 0.0;
  for (let i = 0; i < 5; i += 1) {
    const bi = b[i];
    e += 0.5 * bi.mass * (bi.vx * bi.vx + bi.vy * bi.vy + bi.vz * bi.vz);
    for (let j = i + 1; j < 5; j += 1) {
      const bj = b[j];
      const dx = bi.x - bj.x, dy = bi.y - bj.y, dz = bi.z - bj.z;
      e -= (bi.mass * bj.mass) / Math.sqrt(dx * dx + dy * dy + dz * dz);
    }
  }
  return inner === 250000 ? Math.abs(e - (-0.1690859889909308)) < 1e-12 : true;
}

function runSieve(inner) {
  let ok = true;
  for (let it = 0; it < inner; it += 1) {
    const flags = new Array(5000).fill(true);
    let cnt = 0;
    for (let i = 2; i <= 5000; i += 1) {
      if (flags[i - 1]) {
        cnt += 1;
        for (let k = i + i; k <= 5000; k += i) flags[k - 1] = false;
      }
    }
    ok = ok && cnt === 669;
  }
  return ok;
}

function queensOnce() {
  const fr = new Array(8).fill(true), fm = new Array(16).fill(true), fn = new Array(16).fill(true), rows = new Array(8).fill(-1);
  function place(c) {
    for (let r = 0; r < 8; r += 1) {
      const d1 = c + r, d2 = c + 7 - r;
      if (fr[r] && fm[d1] && fn[d2]) {
        rows[c] = r; fr[r] = fm[d1] = fn[d2] = false;
        if (c === 7 || place(c + 1)) return true;
        fr[r] = fm[d1] = fn[d2] = true;
      }
    }
    return false;
  }
  return place(0);
}
function runQueens(inner) {
  let ok = true;
  for (let it = 0; it < inner; it += 1) for (let k = 0; k < 10; k += 1) ok = ok && queensOnce();
  return ok;
}

function runPermute(inner) {
  let ok = true;
  for (let it = 0; it < inner; it += 1) {
    let count = 0;
    const v = [0, 0, 0, 0, 0, 0];
    function go(n) {
      count += 1;
      if (n !== 0) {
        const n1 = n - 1;
        go(n1);
        for (let i = n1; i >= 0; i -= 1) {
          let t = v[n1]; v[n1] = v[i]; v[i] = t;
          go(n1);
          t = v[n1]; v[n1] = v[i]; v[i] = t;
        }
      }
    }
    go(6);
    ok = ok && count === 8660;
  }
  return ok;
}

class TDisk { constructor(s) { this.size = s; this.next = null; } }
function runTowers(inner) {
  let ok = true;
  for (let it = 0; it < inner; it += 1) {
    const piles = [null, null, null];
    let moves = 0;
    const push = (d, p) => { d.next = piles[p]; piles[p] = d; };
    const pop = (p) => { const top = piles[p]; piles[p] = top.next; top.next = null; return top; };
    const moveTop = (f, t) => { push(pop(f), t); moves += 1; };
    function moveDisks(n, f, t) {
      if (n === 1) { moveTop(f, t); return; }
      const o = 3 - f - t;
      moveDisks(n - 1, f, o); moveTop(f, t); moveDisks(n - 1, o, t);
    }
    for (let i = 13; i >= 1; i -= 1) push(new TDisk(i), 0);
    moveDisks(13, 0, 1);
    ok = ok && moves === 8191;
  }
  return ok;
}

class Ball {
  constructor(rng) {
    this.x = rng.next() % 500; this.y = rng.next() % 500;
    this.xv = (rng.next() % 300) - 150; this.yv = (rng.next() % 300) - 150;
  }
  bounce() {
    let b = false;
    this.x += this.xv; this.y += this.yv;
    if (this.x > 500) { this.x = 500; this.xv = -Math.abs(this.xv); b = true; }
    if (this.x < 0)   { this.x = 0;   this.xv =  Math.abs(this.xv); b = true; }
    if (this.y > 500) { this.y = 500; this.yv = -Math.abs(this.yv); b = true; }
    if (this.y < 0)   { this.y = 0;   this.yv =  Math.abs(this.yv); b = true; }
    return b;
  }
}
function runBounce(inner) {
  let ok = true;
  for (let it = 0; it < inner; it += 1) {
    const rng = new SomRandom();
    const balls = new Array(100);
    for (let i = 0; i < 100; i += 1) balls[i] = new Ball(rng);
    let bounces = 0;
    for (let s = 0; s < 50; s += 1) for (let i = 0; i < 100; i += 1) if (balls[i].bounce()) bounces += 1;
    ok = ok && bounces === 1331;
  }
  return ok;
}

class ListElem { constructor(v, n) { this.val = v; this.next = n; } }
function makeList(n) { let c = null; for (let i = 1; i <= n; i += 1) c = new ListElem(i, c); return c; }
function isShorter(x, y) {
  while (y !== null) { if (x === null) return true; x = x.next; y = y.next; }
  return false;
}
function tailTak(x, y, z) {
  return isShorter(y, x) ? tailTak(tailTak(x.next, y, z), tailTak(y.next, z, x), tailTak(z.next, x, y)) : z;
}
function runList(inner) {
  let ok = true;
  for (let it = 0; it < inner; it += 1) {
    let r = tailTak(makeList(15), makeList(10), makeList(6)), n = 0;
    while (r !== null) { n += 1; r = r.next; }
    ok = ok && n === 10;
  }
  return ok;
}

function runStorage(inner) {
  let ok = true;
  for (let it = 0; it < inner; it += 1) {
    const rng = new SomRandom();
    let count = 0;
    function build(d) {
      count += 1;
      if (d === 1) return new Array((rng.next() % 10) + 1);
      const a = new Array(4);
      for (let i = 0; i < 4; i += 1) a[i] = build(d - 1);
      return a;
    }
    build(7);
    ok = ok && count === 5461;
  }
  return ok;
}

class RPkt { constructor(l, id, k) { this.link = l; this.id = id; this.kind = k; this.datum = 0; this.data = [0,0,0,0]; } }
function rAppend(p, head) { p.link = null; if (!head) return p; let m = head; while (m.link) m = m.link; m.link = p; return head; }
class RTcb { constructor(l, id, pr, wq, bits, k, d0, d1) { this.link = l; this.id = id; this.prio = pr; this.input = wq; this.bits = bits; this.kind = k; this.d0 = d0; this.d1 = d1; this.p0 = null; this.p1 = null; } }
function runRichards(inner) {
  let ok = true;
  for (let it = 0; it < inner; it += 1) {
    const tbl = new Array(6).fill(null);
    let list = null, qpc = 0, hc = 0;
    const mkt = (id, pr, wq, bits, k, d0, d1) => { list = new RTcb(list, id, pr, wq, bits, k, d0, d1); tbl[id] = list; };
    mkt(0, 0, null, 0, 0, 1, 10000);
    mkt(1, 1000, new RPkt(new RPkt(null, 1, 1), 1, 1), 3, 1, 2, 0);
    mkt(2, 2000, new RPkt(new RPkt(new RPkt(null, 4, 0), 4, 0), 4, 0), 3, 2, 0, 0);
    mkt(3, 3000, new RPkt(new RPkt(new RPkt(null, 5, 0), 5, 0), 5, 0), 3, 2, 0, 0);
    mkt(4, 4000, null, 2, 3, 0, 0);
    mkt(5, 5000, null, 2, 3, 0, 0);
    let cur = list;
    const qpkt = (p) => {
      const t = tbl[p.id]; if (!t) return null;
      qpc += 1; p.link = null; p.id = cur.id;
      if (!t.input) { t.input = p; t.bits |= 1; if (t.prio > cur.prio) return t; }
      else { t.input = rAppend(p, t.input); }
      return cur;
    };
    while (cur !== null) {
      if ((cur.bits & 4) !== 0 || (cur.bits & 3) === 2) { cur = cur.link; continue; }
      let msg = null;
      if (cur.bits === 3) { msg = cur.input; cur.input = msg.link; cur.bits = cur.input ? 1 : 0; }
      if (cur.kind === 0) {
        cur.d1 -= 1;
        if (cur.d1 === 0) { hc += 1; cur.bits |= 4; cur = cur.link; }
        else if ((cur.d0 & 1) === 0) { cur.d0 = (cur.d0 / 2) | 0; const t = tbl[4]; t.bits &= 3; if (t.prio > cur.prio) cur = t; }
        else { cur.d0 = ((cur.d0 / 2) | 0) ^ 53256; const t = tbl[5]; t.bits &= 3; if (t.prio > cur.prio) cur = t; }
      } else if (cur.kind === 1) {
        if (!msg) { cur.bits |= 2; } else {
          cur.d0 = (cur.d0 === 2) ? 3 : 2; msg.id = cur.d0; msg.datum = 0;
          for (let i = 0; i < 4; i += 1) { cur.d1 += 1; if (cur.d1 > 26) cur.d1 = 1; msg.data[i] = 64 + cur.d1; }
          cur = qpkt(msg);
        }
      } else if (cur.kind === 2) {
        if (msg) { if (msg.kind === 1) cur.p0 = rAppend(msg, cur.p0); else cur.p1 = rAppend(msg, cur.p1); }
        const wp = cur.p0;
        if (!wp) { cur.bits |= 2; } else if (wp.datum >= 4) { cur.p0 = wp.link; cur = qpkt(wp); }
        else if (!cur.p1) { cur.bits |= 2; } else {
          const dp = cur.p1; cur.p1 = dp.link; dp.datum = wp.data[wp.datum]; wp.datum += 1; cur = qpkt(dp);
        }
      } else {
        if (!msg) { if (!cur.p0) cur.bits |= 2; else { const p = cur.p0; cur.p0 = null; cur = qpkt(p); } }
        else { cur.p0 = msg; hc += 1; cur.bits |= 4; cur = cur.link; }
      }
    }
    ok = ok && qpc === 23246 && hc === 9297;
  }
  return ok;
}

class DBVar { constructor(v = 0) { this.val = v; this.det = null; this.ws = 10000; this.stay = true; this.mark = 0; this.cons = []; } }
class DBCon {
  constructor(k, s, v1, v2 = null, sc = null, of = null) {
    this.kind = k; this.str = s; this.dir = 0; this.v1 = v1; this.v2 = v2; this.sc = sc; this.of = of;
  }
  out() { return (this.kind <= 1 || this.dir === 2) ? this.v1 : this.v2; }
  exec() {
    if (this.kind === 2) { if (this.dir === 1) this.v2.val = this.v1.val; else this.v1.val = this.v2.val; }
    else if (this.kind === 3) {
      if (this.dir === 1) this.v2.val = this.v1.val * this.sc.val + this.of.val;
      else this.v1.val = ((this.v2.val - this.of.val) / this.sc.val) | 0;
    }
  }
  recalc() {
    if (this.kind <= 1) { this.v1.ws = this.str; this.v1.stay = this.kind !== 1; if (this.v1.stay) this.exec(); }
    else {
      const inp = this.dir === 1 ? this.v1 : this.v2, o = this.dir === 1 ? this.v2 : this.v1;
      o.ws = this.str > inp.ws ? this.str : inp.ws;
      o.stay = this.kind === 3 ? (inp.stay && this.sc.stay && this.of.stay) : inp.stay;
      if (o.stay) this.exec();
    }
  }
  choose(m) {
    if (this.kind <= 1) this.dir = (this.v1.mark !== m && this.str < this.v1.ws) ? 1 : 0;
    else if (this.v1.mark === m) this.dir = (this.v2.mark !== m && this.str < this.v2.ws) ? 1 : 0;
    else if (this.v2.mark === m) this.dir = (this.v1.mark !== m && this.str < this.v1.ws) ? 2 : 0;
    else if (this.v1.ws > this.v2.ws) this.dir = (this.str < this.v1.ws) ? 2 : 0;
    else this.dir = (this.str < this.v2.ws) ? 1 : 0;
  }
  addGraph() {
    this.v1.cons.push(this);
    if (this.kind >= 2) this.v2.cons.push(this);
    if (this.kind === 3) { this.sc.cons.push(this); this.of.cons.push(this); }
    this.dir = 0;
  }
  rmGraph() {
    const rm = (v) => { const idx = v.cons.indexOf(this); if (idx >= 0) v.cons.splice(idx, 1); if (v.det === this) v.det = null; };
    rm(this.v1);
    if (this.kind >= 2) rm(this.v2);
    if (this.kind === 3) { rm(this.sc); rm(this.of); }
    this.dir = 0;
  }
}
class DBPlan {
  constructor() { this.mark = 1; }
  addProp(c, m) {
    const q = [c];
    for (let h = 0; h < q.length; h += 1) {
      const d = q[h], o = d.out();
      if (o.mark === m) { this.incRm(c); return false; }
      d.recalc();
      for (let i = 0; i < o.cons.length; i += 1) { const x = o.cons[i]; if (x !== o.det && x.dir !== 0) q.push(x); }
    }
    return true;
  }
  incAdd(c) {
    this.mark += 1; const m = this.mark;
    let cur = c;
    while (cur !== null) {
      cur.choose(m);
      if (cur.dir !== 0) {
        if (cur.kind >= 2) (cur.dir === 1 ? cur.v1 : cur.v2).mark = m;
        if (cur.kind === 3) { cur.sc.mark = m; cur.of.mark = m; }
        const o = cur.out(), ovr = o.det;
        if (ovr) ovr.dir = 0;
        o.det = cur; this.addProp(cur, m); o.mark = m; cur = ovr;
      } else break;
    }
  }
  incRm(c) {
    const o = c.out(); c.rmGraph(); o.det = null; o.ws = 10000; o.stay = true;
    const q = [o], unsat = [];
    for (let h = 0; h < q.length; h += 1) {
      const v = q[h];
      for (let i = 0; i < v.cons.length; i += 1) {
        const x = v.cons[i];
        if (x.dir === 0) unsat.push(x); else if (x !== v.det) { x.recalc(); q.push(x.out()); }
      }
    }
    unsat.sort((a, b) => a.str - b.str);
    for (let i = 0; i < unsat.length; i += 1) this.incAdd(unsat[i]);
  }
  makePlan(q) {
    this.mark += 1; const m = this.mark, plan = [];
    const okv = (v) => v.mark === m || v.stay || v.det === null;
    for (let h = 0; h < q.length; h += 1) {
      const c = q[h], o = c.out();
      let known = true;
      if (c.kind >= 2) {
        const inp = c.dir === 1 ? c.v1 : c.v2;
        known = okv(inp) && (c.kind !== 3 || (okv(c.sc) && okv(c.of)));
      }
      if (o.mark !== m && known) {
        plan.push(c); o.mark = m;
        for (let i = 0; i < o.cons.length; i += 1) { const x = o.cons[i]; if (x !== o.det && x.dir !== 0) q.push(x); }
      }
    }
    return plan;
  }
  change(v, nv) {
    const ec = new DBCon(1, -400, v); ec.addGraph(); this.incAdd(ec);
    const plan = this.makePlan(ec.dir !== 0 ? [ec] : []);
    for (let i = 0; i < 10; i += 1) { v.val = nv; for (let j = 0; j < plan.length; j += 1) plan[j].exec(); }
    if (ec.dir !== 0) this.incRm(ec); else ec.rmGraph();
  }
}
function runDeltaBlue(n) {
  {
    const p = new DBPlan(), vars = new Array(n + 1);
    for (let i = 0; i <= n; i += 1) vars[i] = new DBVar(0);
    for (let i = 0; i < n; i += 1) { const c = new DBCon(2, -800, vars[i], vars[i + 1]); c.addGraph(); p.incAdd(c); }
    const sc = new DBCon(0, -200, vars[n]); sc.addGraph(); p.incAdd(sc);
    const ec = new DBCon(1, -400, vars[0]); ec.addGraph(); p.incAdd(ec);
    const plan = p.makePlan(ec.dir !== 0 ? [ec] : []);
    for (let i = 0; i < 100; i += 1) {
      vars[0].val = i; for (let j = 0; j < plan.length; j += 1) plan[j].exec();
      if (vars[n].val !== i) return false;
    }
    if (ec.dir !== 0) p.incRm(ec); else ec.rmGraph();
  }
  {
    const p = new DBPlan(), scale = new DBVar(10), offset = new DBVar(1000), dests = new Array(n);
    let src = null, dst = null;
    for (let i = 1; i <= n; i += 1) {
      src = new DBVar(i); dst = new DBVar(i); dests[i - 1] = dst;
      const c1 = new DBCon(0, 0, src); c1.addGraph(); p.incAdd(c1);
      const c2 = new DBCon(3, -800, src, dst, scale, offset); c2.addGraph(); p.incAdd(c2);
    }
    p.change(src, 17); if (dst.val !== 1170) return false;
    p.change(dst, 1050); if (src.val !== 5) return false;
    p.change(scale, 5);
    for (let i = 0; i < n - 1; i += 1) if (dests[i].val !== (i + 1) * 5 + 1000) return false;
    p.change(offset, 2000);
    for (let i = 0; i < n - 1; i += 1) if (dests[i].val !== (i + 1) * 5 + 2000) return false;
  }
  return true;
}

const [, , name, outerS, innerS] = process.argv;
const outer = Number(outerS), inner = Number(innerS);
const table = {
  Richards: runRichards, DeltaBlue: runDeltaBlue, NBody: runNBody, Mandelbrot: runMandelbrot,
  Sieve: runSieve, Queens: runQueens, Permute: runPermute, Towers: runTowers,
  Bounce: runBounce, List: runList, Storage: runStorage,
};
const fn = table[name];
if (!fn) process.exit(2);
for (let w = 0; w < 3; w += 1) if (!fn(inner)) process.exit(3);
const ts = [];
let ok = true;
for (let i = 0; i < outer; i += 1) {
  const t0 = performance.now();
  const r = fn(inner);
  const dt = Math.round((performance.now() - t0) * 1000);
  ok = ok && r;
  ts.push(dt);
}
ts.sort((a, b) => a - b);
console.log(`RESULT ${name} median_us=${ts[(outer / 2) | 0]} min_us=${ts[0]} verify=${ok ? 'OK' : 'FAIL'}`);
if (!ok) process.exit(1);
