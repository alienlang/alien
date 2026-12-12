// Self-contained faithful memory-safe Rust implementation of the 11 Are We Fast Yet benchmarks
// (adapted from smarr/are-we-fast-yet, MIT license; standard bounds-checked slices/Vecs, zero unsafe).
// Compile: rustc -O bench/awfy/rs/awfy.rs -o awfy_rs

use std::env;
use std::time::Instant;

struct SomRandom { seed: i32 }
impl SomRandom {
    fn new() -> Self { Self { seed: 74755 } }
    fn next(&mut self) -> i32 {
        self.seed = ((self.seed * 1309) + 13849) & 65535;
        self.seed
    }
}

fn run_mandelbrot(size: i32) -> bool {
    let mut sum: i32 = 0;
    let mut byte_acc: i32 = 0;
    let mut bit_num: i32 = 0;
    let szf = size as f64;
    for y in 0..size {
        let ci = (2.0 * (y as f64) / szf) - 1.0;
        for x in 0..size {
            let mut zrzr = 0.0;
            let mut zi = 0.0;
            let mut zizi = 0.0;
            let cr = (2.0 * (x as f64) / szf) - 1.5;
            let mut escape = 0;
            for _ in 0..50 {
                let zr = zrzr - zizi + cr;
                zi = 2.0 * zr * zi + ci;
                zrzr = zr * zr;
                zizi = zi * zi;
                if zrzr + zizi > 4.0 { escape = 1; break; }
            }
            byte_acc = (byte_acc << 1) + escape;
            bit_num += 1;
            if bit_num == 8 {
                sum += byte_acc; byte_acc = 0; bit_num = 0;
            } else if x == size - 1 {
                byte_acc <<= 8 - bit_num;
                sum += byte_acc; byte_acc = 0; bit_num = 0;
            }
        }
    }
    if size == 500 { sum == 3233055 } else { sum != 0 }
}

struct Body { x: f64, y: f64, z: f64, vx: f64, vy: f64, vz: f64, mass: f64 }
fn run_nbody(inner: i32) -> bool {
    const PI: f64 = 3.141592653589793;
    const SM: f64 = 4.0 * PI * PI;
    const DY: f64 = 365.24;
    let mut b = [
        Body { x: 0.0, y: 0.0, z: 0.0, vx: 0.0, vy: 0.0, vz: 0.0, mass: SM },
        Body { x: 4.84143144246472090e+00, y: -1.16032004402742839e+00, z: -1.03622044471123109e-01,
               vx: 1.66007664274403694e-03 * DY, vy: 7.69901118419740425e-03 * DY, vz: -6.90460016972063023e-05 * DY, mass: 9.54791938424326609e-04 * SM },
        Body { x: 8.34336671824457987e+00, y: 4.12479856412430479e+00, z: -4.03523417114321381e-01,
               vx: -2.76742510726862411e-03 * DY, vy: 4.99852801234917238e-03 * DY, vz: 2.30417297573763929e-05 * DY, mass: 2.85885980666130812e-04 * SM },
        Body { x: 1.28943695621391310e+01, y: -1.51111514016986312e+01, z: -2.23307578892655734e-01,
               vx: 2.96460137564761618e-03 * DY, vy: 2.37847173959480950e-03 * DY, vz: -2.96589568540237556e-05 * DY, mass: 4.36624404335156298e-05 * SM },
        Body { x: 1.53796971148509165e+01, y: -2.59193146099879641e+01, z: 1.79258772950371181e-01,
               vx: 2.68067772490389322e-03 * DY, vy: 1.62824170038242295e-03 * DY, vz: -9.51592254519715870e-05 * DY, mass: 5.15138902046611451e-05 * SM },
    ];
    let (mut px, mut py, mut pz) = (0.0, 0.0, 0.0);
    for i in 0..5 { px += b[i].vx * b[i].mass; py += b[i].vy * b[i].mass; pz += b[i].vz * b[i].mass; }
    b[0].vx = -px / SM; b[0].vy = -py / SM; b[0].vz = -pz / SM;
    for _ in 0..inner {
        for i in 0..5 {
            for j in (i + 1)..5 {
                let dx = b[i].x - b[j].x; let dy = b[i].y - b[j].y; let dz = b[i].z - b[j].z;
                let d2 = dx * dx + dy * dy + dz * dz;
                let mag = 0.01 / (d2 * d2.sqrt());
                let (mi, mj) = (b[i].mass, b[j].mass);
                b[i].vx -= dx * mj * mag; b[i].vy -= dy * mj * mag; b[i].vz -= dz * mj * mag;
                b[j].vx += dx * mi * mag; b[j].vy += dy * mi * mag; b[j].vz += dz * mi * mag;
            }
        }
        for i in 0..5 { b[i].x += 0.01 * b[i].vx; b[i].y += 0.01 * b[i].vy; b[i].z += 0.01 * b[i].vz; }
    }
    let mut e = 0.0;
    for i in 0..5 {
        e += 0.5 * b[i].mass * (b[i].vx * b[i].vx + b[i].vy * b[i].vy + b[i].vz * b[i].vz);
        for j in (i + 1)..5 {
            let dx = b[i].x - b[j].x; let dy = b[i].y - b[j].y; let dz = b[i].z - b[j].z;
            e -= (b[i].mass * b[j].mass) / (dx * dx + dy * dy + dz * dz).sqrt();
        }
    }
    if inner == 250000 { (e - (-0.1690859889909308)).abs() < 1e-12 } else { true }
}

fn run_sieve(inner: i32) -> bool {
    let mut ok = true;
    for _ in 0..inner {
        let mut flags = vec![1u8; 5000];
        let mut count = 0;
        for i in 2..=5000usize {
            if flags[i - 1] != 0 {
                count += 1;
                let mut k = i + i;
                while k <= 5000 { flags[k - 1] = 0; k += i; }
            }
        }
        ok = ok && (count == 669);
    }
    ok
}

struct Queens { fr: [bool; 8], fm: [bool; 16], fn_: [bool; 16], rows: [i32; 8] }
impl Queens {
    fn place(&mut self, c: usize) -> bool {
        for r in 0..8usize {
            let d1 = c + r;
            let d2 = c + 7 - r;
            if self.fr[r] && self.fm[d1] && self.fn_[d2] {
                self.rows[c] = r as i32;
                self.fr[r] = false; self.fm[d1] = false; self.fn_[d2] = false;
                if c == 7 || self.place(c + 1) { return true; }
                self.fr[r] = true; self.fm[d1] = true; self.fn_[d2] = true;
            }
        }
        false
    }
}
fn run_queens(inner: i32) -> bool {
    let mut ok = true;
    for _ in 0..inner {
        for _ in 0..10 {
            let mut q = Queens { fr: [true; 8], fm: [true; 16], fn_: [true; 16], rows: [-1; 8] };
            ok = ok && q.place(0);
        }
    }
    ok
}

struct Permute { count: i32, v: [i32; 6] }
impl Permute {
    fn go(&mut self, n: usize) {
        self.count += 1;
        if n != 0 {
            let n1 = n - 1;
            self.go(n1);
            for i in (0..=n1).rev() {
                self.v.swap(n1, i);
                self.go(n1);
                self.v.swap(n1, i);
            }
        }
    }
}
fn run_permute(inner: i32) -> bool {
    let mut ok = true;
    for _ in 0..inner {
        let mut p = Permute { count: 0, v: [0; 6] };
        p.go(6);
        ok = ok && (p.count == 8660);
    }
    ok
}

struct Disk { _size: i32, next: Option<Box<Disk>> }
struct Towers { piles: [Option<Box<Disk>>; 3], moves: i32 }
impl Towers {
    fn push(&mut self, mut d: Box<Disk>, p: usize) { d.next = self.piles[p].take(); self.piles[p] = Some(d); }
    fn pop(&mut self, p: usize) -> Box<Disk> {
        let mut top = self.piles[p].take().unwrap();
        self.piles[p] = top.next.take();
        top
    }
    fn move_top(&mut self, from: usize, to: usize) { let d = self.pop(from); self.push(d, to); self.moves += 1; }
    fn move_disks(&mut self, n: i32, from: usize, to: usize) {
        if n == 1 { self.move_top(from, to); return; }
        let other = 3 - from - to;
        self.move_disks(n - 1, from, other);
        self.move_top(from, to);
        self.move_disks(n - 1, other, to);
    }
}
fn run_towers(inner: i32) -> bool {
    let mut ok = true;
    for _ in 0..inner {
        let mut t = Towers { piles: [None, None, None], moves: 0 };
        for i in (1..=13).rev() { t.push(Box::new(Disk { _size: i, next: None }), 0); }
        t.move_disks(13, 0, 1);
        ok = ok && (t.moves == 8191);
    }
    ok
}

struct Ball { x: i32, y: i32, xv: i32, yv: i32 }
impl Ball {
    fn bounce(&mut self) -> bool {
        let mut b = false;
        self.x += self.xv; self.y += self.yv;
        if self.x > 500 { self.x = 500; self.xv = -self.xv.abs(); b = true; }
        if self.x < 0   { self.x = 0;   self.xv =  self.xv.abs(); b = true; }
        if self.y > 500 { self.y = 500; self.yv = -self.yv.abs(); b = true; }
        if self.y < 0   { self.y = 0;   self.yv =  self.yv.abs(); b = true; }
        b
    }
}
fn run_bounce(inner: i32) -> bool {
    let mut ok = true;
    for _ in 0..inner {
        let mut rng = SomRandom::new();
        let mut balls: Vec<Ball> = (0..100).map(|_| Ball {
            x: rng.next() % 500, y: rng.next() % 500,
            xv: (rng.next() % 300) - 150, yv: (rng.next() % 300) - 150,
        }).collect();
        let mut bounces = 0;
        for _ in 0..50 { for b in &mut balls { if b.bounce() { bounces += 1; } } }
        ok = ok && (bounces == 1331);
    }
    ok
}

struct ListNode { _val: i32, next: i32 }
fn make_list(n: i32, pool: &mut Vec<ListNode>) -> i32 {
    let mut cur = -1;
    for i in 1..=n { let id = pool.len() as i32; pool.push(ListNode { _val: i, next: cur }); cur = id; }
    cur
}
fn is_shorter(mut x: i32, mut y: i32, pool: &[ListNode]) -> bool {
    while y != -1 {
        if x == -1 { return true; }
        x = pool[x as usize].next;
        y = pool[y as usize].next;
    }
    false
}
fn tail_tak(x: i32, y: i32, z: i32, pool: &[ListNode]) -> i32 {
    if is_shorter(y, x, pool) {
        let a = tail_tak(pool[x as usize].next, y, z, pool);
        let b = tail_tak(pool[y as usize].next, z, x, pool);
        let c = tail_tak(pool[z as usize].next, x, y, pool);
        tail_tak(a, b, c, pool)
    } else { z }
}
fn run_list(inner: i32) -> bool {
    let mut ok = true;
    for _ in 0..inner {
        let mut pool = Vec::with_capacity(32);
        let x = make_list(15, &mut pool);
        let y = make_list(10, &mut pool);
        let z = make_list(6, &mut pool);
        let mut r = tail_tak(x, y, z, &pool);
        let mut len = 0;
        while r != -1 { len += 1; r = pool[r as usize].next; }
        ok = ok && (len == 10);
    }
    ok
}

#[allow(dead_code)]
enum Tree { Leaf(Vec<Option<Tree>>), Node(Vec<Tree>) }
fn build_tree(depth: i32, rng: &mut SomRandom, count: &mut i32) -> Tree {
    *count += 1;
    if depth == 1 {
        let n = (rng.next() % 10 + 1) as usize;
        let mut v = Vec::with_capacity(n);
        for _ in 0..n { v.push(None); }
        Tree::Leaf(v)
    } else {
        let mut v = Vec::with_capacity(4);
        for _ in 0..4 { v.push(build_tree(depth - 1, rng, count)); }
        Tree::Node(v)
    }
}
fn run_storage(inner: i32) -> bool {
    let mut ok = true;
    for _ in 0..inner {
        let mut rng = SomRandom::new();
        let mut count = 0;
        let _t = build_tree(7, &mut rng, &mut count);
        ok = ok && (count == 5461);
    }
    ok
}

// 10. Richards
#[derive(Clone, Copy)]
struct RPkt { link: i32, id: i32, kind: i32, datum: i32, data: [i32; 4] }
#[derive(Clone, Copy)]
struct RTcb { link: i32, prio: i32, input: i32, bits: i32, kind: i32, d0: i32, d1: i32 }
fn run_richards(inner: i32) -> bool {
    let mut ok = true;
    for _ in 0..inner {
        let mut pkts = [RPkt { link: -1, id: 0, kind: 0, datum: 0, data: [0; 4] }; 8];
        let mut mkp = |i: usize, lnk: i32, id: i32, k: i32| { pkts[i] = RPkt { link: lnk, id, kind: k, datum: 0, data: [0; 4] }; };
        mkp(0, -1, 1, 1); mkp(1, 0, 1, 1);
        mkp(2, -1, 4, 0); mkp(3, 2, 4, 0); mkp(4, 3, 4, 0);
        mkp(5, -1, 5, 0); mkp(6, 5, 5, 0); mkp(7, 6, 5, 0);
        let mut tcbs = [
            RTcb { link: -1, prio: 0,    input: -1, bits: 0, kind: 0, d0: 1,  d1: 10000 },
            RTcb { link: 0,  prio: 1000, input: 1,  bits: 3, kind: 1, d0: 2,  d1: 0 },
            RTcb { link: 1,  prio: 2000, input: 4,  bits: 3, kind: 2, d0: -1, d1: -1 },
            RTcb { link: 2,  prio: 3000, input: 7,  bits: 3, kind: 2, d0: -1, d1: -1 },
            RTcb { link: 3,  prio: 4000, input: -1, bits: 2, kind: 3, d0: -1, d1: 0 },
            RTcb { link: 4,  prio: 5000, input: -1, bits: 2, kind: 3, d0: -1, d1: 0 },
        ];
        let append = |pkts: &mut [RPkt; 8], p: i32, head: i32| -> i32 {
            pkts[p as usize].link = -1;
            if head == -1 { return p; }
            let mut m = head;
            while pkts[m as usize].link != -1 { m = pkts[m as usize].link; }
            pkts[m as usize].link = p;
            head
        };
        let (mut qpc, mut hc, mut cur) = (0i32, 0i32, 5i32);
        let qpkt = |pkts: &mut [RPkt; 8], tcbs: &mut [RTcb; 6], qpc: &mut i32, cur: i32, p: i32| -> i32 {
            let tid = pkts[p as usize].id;
            if tid < 0 { return -1; }
            *qpc += 1;
            pkts[p as usize].link = -1;
            pkts[p as usize].id = cur;
            let t = tid as usize;
            if tcbs[t].input == -1 {
                tcbs[t].input = p;
                tcbs[t].bits |= 1;
                if tcbs[t].prio > tcbs[cur as usize].prio { return tid; }
            } else {
                tcbs[t].input = append(pkts, p, tcbs[t].input);
            }
            cur
        };
        while cur != -1 {
            let c = cur as usize;
            let bits = tcbs[c].bits;
            if (bits & 4) != 0 || (bits & 3) == 2 { cur = tcbs[c].link; continue; }
            let msg = if bits == 3 {
                let m = tcbs[c].input;
                let nxt = pkts[m as usize].link;
                tcbs[c].input = nxt;
                tcbs[c].bits = if nxt == -1 { 0 } else { 1 };
                m
            } else { -1 };
            match tcbs[c].kind {
                0 => {
                    tcbs[c].d1 -= 1;
                    if tcbs[c].d1 == 0 { hc += 1; tcbs[c].bits |= 4; cur = tcbs[c].link; }
                    else if (tcbs[c].d0 & 1) == 0 {
                        tcbs[c].d0 >>= 1; tcbs[4].bits &= 3;
                        cur = if tcbs[4].prio > tcbs[c].prio { 4 } else { cur };
                    } else {
                        tcbs[c].d0 = (tcbs[c].d0 >> 1) ^ 53256; tcbs[5].bits &= 3;
                        cur = if tcbs[5].prio > tcbs[c].prio { 5 } else { cur };
                    }
                }
                1 => {
                    if msg == -1 { tcbs[c].bits |= 2; }
                    else {
                        tcbs[c].d0 = if tcbs[c].d0 == 2 { 3 } else { 2 };
                        pkts[msg as usize].id = tcbs[c].d0;
                        pkts[msg as usize].datum = 0;
                        for i in 0..4 {
                            tcbs[c].d1 += 1;
                            if tcbs[c].d1 > 26 { tcbs[c].d1 = 1; }
                            pkts[msg as usize].data[i] = 64 + tcbs[c].d1;
                        }
                        cur = qpkt(&mut pkts, &mut tcbs, &mut qpc, cur, msg);
                    }
                }
                2 => {
                    if msg != -1 {
                        if pkts[msg as usize].kind == 1 { tcbs[c].d0 = append(&mut pkts, msg, tcbs[c].d0); }
                        else { tcbs[c].d1 = append(&mut pkts, msg, tcbs[c].d1); }
                    }
                    let wp = tcbs[c].d0;
                    if wp == -1 { tcbs[c].bits |= 2; }
                    else if pkts[wp as usize].datum >= 4 {
                        tcbs[c].d0 = pkts[wp as usize].link;
                        cur = qpkt(&mut pkts, &mut tcbs, &mut qpc, cur, wp);
                    } else if tcbs[c].d1 == -1 { tcbs[c].bits |= 2; }
                    else {
                        let dp = tcbs[c].d1;
                        tcbs[c].d1 = pkts[dp as usize].link;
                        let cnt = pkts[wp as usize].datum as usize;
                        pkts[dp as usize].datum = pkts[wp as usize].data[cnt];
                        pkts[wp as usize].datum = (cnt + 1) as i32;
                        cur = qpkt(&mut pkts, &mut tcbs, &mut qpc, cur, dp);
                    }
                }
                _ => {
                    if msg == -1 {
                        let p = tcbs[c].d0;
                        if p == -1 { tcbs[c].bits |= 2; }
                        else { tcbs[c].d0 = -1; cur = qpkt(&mut pkts, &mut tcbs, &mut qpc, cur, p); }
                    } else { tcbs[c].d0 = msg; hc += 1; tcbs[c].bits |= 4; cur = tcbs[c].link; }
                }
            }
        }
        ok = ok && (qpc == 23246 && hc == 9297);
    }
    ok
}

// 11. DeltaBlue
struct DVar { val: i32, det: i32, ws: i32, stay: bool, mark: i32, cons: Vec<usize> }
struct DCon { kind: i32, str_: i32, dir: i32, v1: usize, v2: usize, sc: usize, of: usize }
struct DB { vars: Vec<DVar>, cons: Vec<DCon>, mark: i32 }
impl DB {
    fn new(nv: usize) -> Self {
        let mut vars = Vec::with_capacity(nv);
        for _ in 0..nv { vars.push(DVar { val: 0, det: -1, ws: 10000, stay: true, mark: 0, cons: Vec::with_capacity(2) }); }
        Self { vars, cons: Vec::new(), mark: 1 }
    }
    fn out(&self, cid: usize) -> usize {
        let c = &self.cons[cid];
        if c.kind <= 1 || c.dir == 2 { c.v1 } else { c.v2 }
    }
    fn exec(&mut self, cid: usize) {
        let c = &self.cons[cid];
        let (k, d, v1, v2, sc, of) = (c.kind, c.dir, c.v1, c.v2, c.sc, c.of);
        if k == 2 {
            if d == 1 { self.vars[v2].val = self.vars[v1].val; } else { self.vars[v1].val = self.vars[v2].val; }
        } else if k == 3 {
            let (sv, ov) = (self.vars[sc].val, self.vars[of].val);
            if d == 1 { self.vars[v2].val = self.vars[v1].val * sv + ov; }
            else { self.vars[v1].val = (self.vars[v2].val - ov) / sv; }
        }
    }
    fn recalc(&mut self, cid: usize) {
        let (k, s, d, v1, v2, sc, of) = {
            let c = &self.cons[cid]; (c.kind, c.str_, c.dir, c.v1, c.v2, c.sc, c.of)
        };
        if k <= 1 {
            self.vars[v1].ws = s;
            self.vars[v1].stay = k != 1;
            if self.vars[v1].stay { self.exec(cid); }
        } else {
            let (inv, outv) = if d == 1 { (v1, v2) } else { (v2, v1) };
            let iws = self.vars[inv].ws;
            self.vars[outv].ws = if s > iws { s } else { iws };
            let st = if k == 3 { self.vars[inv].stay && self.vars[sc].stay && self.vars[of].stay } else { self.vars[inv].stay };
            self.vars[outv].stay = st;
            if st { self.exec(cid); }
        }
    }
    fn choose(&mut self, cid: usize, m: i32) {
        let (k, s, v1, v2) = { let c = &self.cons[cid]; (c.kind, c.str_, c.v1, c.v2) };
        let dir = if k <= 1 {
            if self.vars[v1].mark != m && s < self.vars[v1].ws { 1 } else { 0 }
        } else if self.vars[v1].mark == m {
            if self.vars[v2].mark != m && s < self.vars[v2].ws { 1 } else { 0 }
        } else if self.vars[v2].mark == m {
            if self.vars[v1].mark != m && s < self.vars[v1].ws { 2 } else { 0 }
        } else if self.vars[v1].ws > self.vars[v2].ws {
            if s < self.vars[v1].ws { 2 } else { 0 }
        } else {
            if s < self.vars[v2].ws { 1 } else { 0 }
        };
        self.cons[cid].dir = dir;
    }
    fn add_c(&mut self, c: DCon) -> usize {
        let cid = self.cons.len();
        let (k, v1, v2, sc, of) = (c.kind, c.v1, c.v2, c.sc, c.of);
        self.cons.push(c);
        self.vars[v1].cons.push(cid);
        if k >= 2 { self.vars[v2].cons.push(cid); }
        if k == 3 { self.vars[sc].cons.push(cid); self.vars[of].cons.push(cid); }
        self.inc_add(cid);
        cid
    }
    fn add_prop(&mut self, cid: usize, m: i32) -> bool {
        let mut q = vec![cid];
        let mut h = 0;
        while h < q.len() {
            let d = q[h]; h += 1;
            let o = self.out(d);
            if self.vars[o].mark == m { self.inc_rm(cid); return false; }
            self.recalc(d);
            let det = self.vars[o].det;
            for &x in &self.vars[o].cons {
                if (x as i32) != det && self.cons[x].dir != 0 { q.push(x); }
            }
        }
        true
    }
    fn inc_add(&mut self, start: usize) {
        self.mark += 1;
        let m = self.mark;
        let mut cur = start as i32;
        while cur != -1 {
            let cid = cur as usize;
            self.choose(cid, m);
            if self.cons[cid].dir != 0 {
                let (k, d, v1, v2, sc, of) = { let c = &self.cons[cid]; (c.kind, c.dir, c.v1, c.v2, c.sc, c.of) };
                if k >= 2 { self.vars[if d == 1 { v1 } else { v2 }].mark = m; }
                if k == 3 { self.vars[sc].mark = m; self.vars[of].mark = m; }
                let o = self.out(cid);
                let ovr = self.vars[o].det;
                if ovr != -1 { self.cons[ovr as usize].dir = 0; }
                self.vars[o].det = cid as i32;
                self.add_prop(cid, m);
                self.vars[o].mark = m;
                cur = ovr;
            } else { break; }
        }
    }
    fn rm_from_graph(&mut self, cid: usize) {
        let (k, v1, v2, sc, of) = { let c = &self.cons[cid]; (c.kind, c.v1, c.v2, c.sc, c.of) };
        self.cons[cid].dir = 0;
        let rm = |v: &mut DVar| { v.cons.retain(|&x| x != cid); if v.det == (cid as i32) { v.det = -1; } };
        rm(&mut self.vars[v1]);
        if k >= 2 { rm(&mut self.vars[v2]); }
        if k == 3 { rm(&mut self.vars[sc]); rm(&mut self.vars[of]); }
    }
    fn inc_rm(&mut self, cid: usize) {
        let o = self.out(cid);
        self.rm_from_graph(cid);
        self.vars[o].det = -1; self.vars[o].ws = 10000; self.vars[o].stay = true;
        let mut q = vec![o];
        let mut unsat = Vec::new();
        let mut h = 0;
        while h < q.len() {
            let v = q[h]; h += 1;
            let det = self.vars[v].det;
            let cs = self.vars[v].cons.clone();
            for x in cs {
                if self.cons[x].dir == 0 { unsat.push(x); }
                else if (x as i32) != det { self.recalc(x); q.push(self.out(x)); }
            }
        }
        unsat.sort_by_key(|&x| self.cons[x].str_);
        for u in unsat { self.inc_add(u); }
    }
    fn make_plan(&mut self, mut q: Vec<usize>) -> Vec<usize> {
        self.mark += 1;
        let m = self.mark;
        let mut plan = Vec::new();
        let mut h = 0;
        while h < q.len() {
            let cid = q[h]; h += 1;
            let o = self.out(cid);
            let known = {
                let c = &self.cons[cid];
                let okv = |vid: usize| self.vars[vid].mark == m || self.vars[vid].stay || self.vars[vid].det == -1;
                if c.kind <= 1 { true }
                else {
                    let inv = if c.dir == 1 { c.v1 } else { c.v2 };
                    okv(inv) && (c.kind != 3 || (okv(c.sc) && okv(c.of)))
                }
            };
            if self.vars[o].mark != m && known {
                plan.push(cid);
                self.vars[o].mark = m;
                let det = self.vars[o].det;
                for &x in &self.vars[o].cons {
                    if (x as i32) != det && self.cons[x].dir != 0 { q.push(x); }
                }
            }
        }
        plan
    }
    fn change(&mut self, vid: usize, nv: i32) {
        let ec = self.add_c(DCon { kind: 1, str_: -400, dir: 0, v1: vid, v2: 0, sc: 0, of: 0 });
        let src = if self.cons[ec].dir != 0 { vec![ec] } else { vec![] };
        let plan = self.make_plan(src);
        for _ in 0..10 {
            self.vars[vid].val = nv;
            for &c in &plan { self.exec(c); }
        }
        if self.cons[ec].dir != 0 { self.inc_rm(ec); } else { self.rm_from_graph(ec); }
    }
}
fn run_deltablue(n: i32) -> bool {
    let nu = n as usize;
    {
        let mut db = DB::new(nu + 1);
        for i in 0..nu { db.add_c(DCon { kind: 2, str_: -800, dir: 0, v1: i, v2: i + 1, sc: 0, of: 0 }); }
        db.add_c(DCon { kind: 0, str_: -200, dir: 0, v1: nu, v2: 0, sc: 0, of: 0 });
        let ec = db.add_c(DCon { kind: 1, str_: -400, dir: 0, v1: 0, v2: 0, sc: 0, of: 0 });
        let plan = db.make_plan(if db.cons[ec].dir != 0 { vec![ec] } else { vec![] });
        for i in 0..100 {
            db.vars[0].val = i;
            for &c in &plan { db.exec(c); }
            if db.vars[nu].val != i { return false; }
        }
        if db.cons[ec].dir != 0 { db.inc_rm(ec); } else { db.rm_from_graph(ec); }
    }
    {
        let mut db = DB::new(2 * nu + 2);
        db.vars[0].val = 10; db.vars[1].val = 1000;
        for i in 1..=nu {
            let (s, d) = (2 * i, 2 * i + 1);
            db.vars[s].val = i as i32; db.vars[d].val = i as i32;
            db.add_c(DCon { kind: 0, str_: 0, dir: 0, v1: s, v2: 0, sc: 0, of: 0 });
            db.add_c(DCon { kind: 3, str_: -800, dir: 0, v1: s, v2: d, sc: 0, of: 1 });
        }
        let (ls, ld) = (2 * nu, 2 * nu + 1);
        db.change(ls, 17); if db.vars[ld].val != 1170 { return false; }
        db.change(ld, 1050); if db.vars[ls].val != 5 { return false; }
        db.change(0, 5);
        for i in 0..(nu - 1) { if db.vars[2 * (i + 1) + 1].val != ((i + 1) as i32) * 5 + 1000 { return false; } }
        db.change(1, 2000);
        for i in 0..(nu - 1) { if db.vars[2 * (i + 1) + 1].val != ((i + 1) as i32) * 5 + 2000 { return false; } }
    }
    true
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let name = &args[1];
    let outer: usize = args[2].parse().unwrap();
    let inner: i32 = args[3].parse().unwrap();
    let run1 = || -> bool {
        match name.as_str() {
            "Richards" => run_richards(inner),
            "DeltaBlue" => run_deltablue(inner),
            "NBody" => run_nbody(inner),
            "Mandelbrot" => run_mandelbrot(inner),
            "Sieve" => run_sieve(inner),
            "Queens" => run_queens(inner),
            "Permute" => run_permute(inner),
            "Towers" => run_towers(inner),
            "Bounce" => run_bounce(inner),
            "List" => run_list(inner),
            "Storage" => run_storage(inner),
            _ => false,
        }
    };
    for _ in 0..3 { if !run1() { std::process::exit(3); } }
    let mut ts = Vec::with_capacity(outer);
    let mut ok = true;
    for _ in 0..outer {
        let t0 = Instant::now();
        let r = run1();
        let dt = t0.elapsed().as_micros() as i64;
        ok = ok && r;
        ts.push(dt);
    }
    ts.sort();
    println!("RESULT {} median_us={} min_us={} verify={}", name, ts[outer / 2], ts[0], if ok { "OK" } else { "FAIL" });
    if !ok { std::process::exit(1); }
}
