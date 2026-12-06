// bench/search/hnsw_rust.rs -- Rust -O3 HNSW (Cosine, M=16, efC=128, efS=64, Algorithm 4 heuristic).
use std::convert::TryInto;
use std::env;
use std::fs;
use std::time::Instant;

fn splitmix64(st: &mut u64) -> u64 {
    *st = st.wrapping_add(0x9e3779b97f4a7c15);
    let mut z = *st;
    z = (z ^ (z >> 30)).wrapping_mul(0xbf58476d1ce4e5b9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94d049bb133111eb);
    z ^ (z >> 31)
}

// Fair 4-accumulator f64 dot product (matches Alien's 4-lane AVX2 f32-vec-dot without fast-math).
#[inline]
fn dot_f32(a: &[f32], b: &[f32]) -> f64 {
    let mut s0 = 0.0f64;
    let mut s1 = 0.0f64;
    let mut s2 = 0.0f64;
    let mut s3 = 0.0f64;
    let ac = a.chunks_exact(4);
    let bc = b.chunks_exact(4);
    let ar = ac.remainder();
    let br = bc.remainder();
    for (ax, bx) in ac.zip(bc) {
        s0 += (ax[0] as f64) * (bx[0] as f64);
        s1 += (ax[1] as f64) * (bx[1] as f64);
        s2 += (ax[2] as f64) * (bx[2] as f64);
        s3 += (ax[3] as f64) * (bx[3] as f64);
    }
    let mut s = (s0 + s1) + (s2 + s3);
    for (&x, &y) in ar.iter().zip(br.iter()) {
        s += (x as f64) * (y as f64);
    }
    s
}

#[inline]
fn better(da: f64, ia: usize, db: f64, ib: usize) -> bool {
    da < db || (da == db && ia < ib)
}
#[inline]
fn worse(da: f64, ia: usize, db: f64, ib: usize) -> bool {
    da > db || (da == db && ia > ib)
}

struct Hnsw {
    n: usize,
    dim: usize,
    m: usize,
    m0: usize,
    max_layer: usize,
    ep: usize,
    vecs: Vec<f32>,
    invs: Vec<f64>,
    node_level: Vec<usize>,
    up_off: Vec<i32>,
    l0: Vec<i32>,
    up: Vec<i32>,
}

impl Hnsw {
    #[inline]
    fn vec_at(&self, id: usize) -> &[f32] {
        let s = id * self.dim;
        &self.vecs[s..s + self.dim]
    }
    #[inline]
    fn dist_q(&self, q: &[f32], qinv: f64, id: usize) -> f64 {
        let vinv = self.invs[id];
        if qinv == 0.0 || vinv == 0.0 { return 1.0; }
        1.0 - dot_f32(q, self.vec_at(id)) * (qinv * vinv)
    }
    #[inline]
    fn dist_nodes(&self, a: usize, b: usize) -> f64 {
        self.dist_q(self.vec_at(a), self.invs[a], b)
    }
    #[inline]
    fn adj_slice(&self, u: usize, lvl: usize) -> &[i32] {
        if lvl == 0 {
            let b = u * (self.m0 + 1);
            let deg = self.l0[b] as usize;
            &self.l0[b + 1..b + 1 + deg]
        } else {
            let b = (self.up_off[u] as usize + lvl - 1) * (self.m + 1);
            let deg = self.up[b] as usize;
            &self.up[b + 1..b + 1 + deg]
        }
    }
    fn select_heur(&self, cands: &[(usize, f64)], max_m: usize, out: &mut Vec<usize>) {
        out.clear();
        let mut disc: Vec<usize> = Vec::with_capacity(max_m);
        for &(e, de) in cands {
            if out.len() >= max_m { break; }
            let mut good = true;
            for &r in out.iter() {
                if !(self.dist_nodes(e, r) > de) { good = false; break; }
            }
            if good { out.push(e); } else if disc.len() < max_m { disc.push(e); }
        }
        for d in disc {
            if out.len() >= max_m { break; }
            out.push(d);
        }
    }
}

fn push_min(h: &mut Vec<(usize, f64)>, id: usize, d: f64) {
    h.push((id, d));
    let mut p = h.len() - 1;
    while p > 0 {
        let par = (p - 1) >> 1;
        if better(h[p].1, h[p].0, h[par].1, h[par].0) { h.swap(p, par); p = par; } else { break; }
    }
}
fn pop_min(h: &mut Vec<(usize, f64)>) -> (usize, f64) {
    let top = h[0];
    let last = h.pop().unwrap();
    if !h.is_empty() {
        h[0] = last;
        let mut p = 0;
        loop {
            let l = (p << 1) + 1;
            if l >= h.len() { break; }
            let r = l + 1;
            let ch = if r < h.len() && better(h[r].1, h[r].0, h[l].1, h[l].0) { r } else { l };
            if better(h[ch].1, h[ch].0, h[p].1, h[p].0) { h.swap(p, ch); p = ch; } else { break; }
        }
    }
    top
}
fn push_max(h: &mut Vec<(usize, f64)>, id: usize, d: f64, ef: usize) {
    if h.len() < ef {
        h.push((id, d));
        let mut p = h.len() - 1;
        while p > 0 {
            let par = (p - 1) >> 1;
            if worse(h[p].1, h[p].0, h[par].1, h[par].0) { h.swap(p, par); p = par; } else { break; }
        }
    } else if better(d, id, h[0].1, h[0].0) {
        h[0] = (id, d);
        let mut p = 0;
        loop {
            let l = (p << 1) + 1;
            if l >= h.len() { break; }
            let r = l + 1;
            let ch = if r < h.len() && worse(h[r].1, h[r].0, h[l].1, h[l].0) { r } else { l };
            if worse(h[ch].1, h[ch].0, h[p].1, h[p].0) { h.swap(p, ch); p = ch; } else { break; }
        }
    }
}
fn pop_max(h: &mut Vec<(usize, f64)>) -> (usize, f64) {
    let top = h[0];
    let last = h.pop().unwrap();
    if !h.is_empty() {
        h[0] = last;
        let mut p = 0;
        loop {
            let l = (p << 1) + 1;
            if l >= h.len() { break; }
            let r = l + 1;
            let ch = if r < h.len() && worse(h[r].1, h[r].0, h[l].1, h[l].0) { r } else { l };
            if worse(h[ch].1, h[ch].0, h[p].1, h[p].0) { h.swap(p, ch); p = ch; } else { break; }
        }
    }
    top
}

fn search_layer(h: &Hnsw, q: &[f32], qinv: f64, ep: usize, epd: f64, lvl: usize, ef: usize,
                vis: &mut [i32], gen: &mut i32, cand: &mut Vec<(usize, f64)>, res: &mut Vec<(usize, f64)>) {
    *gen += 1;
    let g = *gen;
    vis[ep] = g;
    cand.clear();
    res.clear();
    push_min(cand, ep, epd);
    push_max(res, ep, epd, ef);
    while !cand.is_empty() {
        let (cid, cd) = pop_min(cand);
        if res.len() >= ef && cd > res[0].1 { break; }
        for &nb_i in h.adj_slice(cid, lvl) {
            let nb = nb_i as usize;
            if vis[nb] == g { continue; }
            vis[nb] = g;
            let nd = h.dist_q(q, qinv, nb);
            if res.len() < ef || better(nd, nb, res[0].1, res[0].0) {
                push_min(cand, nb, nd);
                push_max(res, nb, nd, ef);
            }
        }
    }
}

fn build_hnsw(vecs: Vec<f32>, n: usize, dim: usize, m: usize, efc: usize, seed: u64) -> Hnsw {
    let m0 = 2 * m;
    let mut invs = vec![0.0f64; n];
    let mut node_level = vec![0usize; n];
    let mut up_off = vec![-1i32; n];
    let ml = 1.0 / (m as f64).ln();
    let mut rng = seed;
    let mut up_slots = 0usize;
    for i in 0..n {
        let s = &vecs[i * dim..(i + 1) * dim];
        let n2 = dot_f32(s, s);
        invs[i] = if n2 > 0.0 { 1.0 / n2.sqrt() } else { 0.0 };
        let r = splitmix64(&mut rng);
        let u = ((r >> 11) + 1) as f64 / 9007199254740992.0;
        let lv = ((-u.ln() * ml) as usize).min(32);
        node_level[i] = lv;
        if lv > 0 { up_off[i] = up_slots as i32; up_slots += lv; }
    }
    let mut h = Hnsw {
        n, dim, m, m0, max_layer: node_level[0], ep: 0, vecs, invs, node_level, up_off,
        l0: vec![0i32; n * (m0 + 1)],
        up: vec![0i32; up_slots.max(1) * (m + 1)],
    };
    let mut vis = vec![0i32; n];
    let mut gen = 0i32;
    let mut cand = Vec::with_capacity(efc * 8);
    let mut res = Vec::with_capacity(efc);
    let mut sorted = Vec::with_capacity(efc);
    let mut sel = Vec::with_capacity(m0);
    let mut rsel = Vec::with_capacity(m0);
    let mut rc = Vec::with_capacity(m0 + 2);

    for cur in 1..n {
        let qv = h.vecs[cur * dim..(cur + 1) * dim].to_vec();
        let qinv = h.invs[cur];
        let cur_lv = h.node_level[cur];
        let mut ep = h.ep;
        let mut epd = h.dist_q(&qv, qinv, ep);
        for lvl in (cur_lv + 1..=h.max_layer).rev() {
            loop {
                let mut changed = false;
                for &nb_i in h.adj_slice(ep, lvl) {
                    let nb = nb_i as usize;
                    let nd = h.dist_q(&qv, qinv, nb);
                    if better(nd, nb, epd, ep) { ep = nb; epd = nd; changed = true; }
                }
                if !changed { break; }
            }
        }
        let top_l = cur_lv.min(h.max_layer);
        for lvl in (0..=top_l).rev() {
            search_layer(&h, &qv, qinv, ep, epd, lvl, efc, &mut vis, &mut gen, &mut cand, &mut res);
            let nc = res.len();
            sorted.resize(nc, (0, 0.0));
            for i in (0..nc).rev() { sorted[i] = pop_max(&mut res); }
            ep = sorted[0].0;
            epd = sorted[0].1;
            let max_m = if lvl == 0 { h.m0 } else { h.m };
            h.select_heur(&sorted, h.m, &mut sel);
            let cb = if lvl == 0 { cur * (h.m0 + 1) } else { (h.up_off[cur] as usize + lvl - 1) * (h.m + 1) };
            let adj_mut = if lvl == 0 { &mut h.l0 } else { &mut h.up };
            adj_mut[cb] = sel.len() as i32;
            for (i, &nb) in sel.iter().enumerate() { adj_mut[cb + 1 + i] = nb as i32; }
            for &nb in &sel {
                let nbase = if lvl == 0 { nb * (h.m0 + 1) } else { (h.up_off[nb] as usize + lvl - 1) * (h.m + 1) };
                let deg = (if lvl == 0 { h.l0[nbase] } else { h.up[nbase] }) as usize;
                if deg < max_m {
                    let am = if lvl == 0 { &mut h.l0 } else { &mut h.up };
                    am[nbase + deg + 1] = cur as i32;
                    am[nbase] = (deg + 1) as i32;
                } else {
                    rc.clear();
                    for j in 0..deg {
                        let x = (if lvl == 0 { h.l0[nbase + 1 + j] } else { h.up[nbase + 1 + j] }) as usize;
                        rc.push((x, h.dist_nodes(nb, x)));
                    }
                    rc.push((cur, h.dist_nodes(nb, cur)));
                    rc.sort_by(|a, b| a.1.partial_cmp(&b.1).unwrap().then(a.0.cmp(&b.0)));
                    h.select_heur(&rc, max_m, &mut rsel);
                    let am = if lvl == 0 { &mut h.l0 } else { &mut h.up };
                    am[nbase] = rsel.len() as i32;
                    for (j, &x) in rsel.iter().enumerate() { am[nbase + 1 + j] = x as i32; }
                }
            }
        }
        if cur_lv > h.max_layer { h.ep = cur; h.max_layer = cur_lv; }
    }
    h
}

fn read_vecs(path: &str) -> (Vec<f32>, usize, usize) {
    let raw = fs::read(path).unwrap();
    let n = u32::from_le_bytes(raw[0..4].try_into().unwrap()) as usize;
    let dim = u32::from_le_bytes(raw[4..8].try_into().unwrap()) as usize;
    let mut v = Vec::with_capacity(n * dim);
    for c in raw[8..].chunks_exact(4) {
        v.push(f32::from_le_bytes(c.try_into().unwrap()));
    }
    (v, n, dim)
}

fn read_truth(path: &str) -> (Vec<u32>, usize, usize) {
    let raw = fs::read(path).unwrap();
    let nq = u32::from_le_bytes(raw[0..4].try_into().unwrap()) as usize;
    let k = u32::from_le_bytes(raw[4..8].try_into().unwrap()) as usize;
    let mut t = Vec::with_capacity(nq * k);
    for c in raw[8..].chunks_exact(4) {
        t.push(u32::from_le_bytes(c.try_into().unwrap()));
    }
    (t, nq, k)
}

fn mix60(h: u64, x: u64) -> u64 {
    ((h ^ (x & 0xffffffff)).wrapping_mul(1099511628211)) & 0x0fffffffffffffff
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let dir = if args.len() > 1 { &args[1] } else { "/tmp/alien_search_bench" };
    let (base, n, dim) = read_vecs(&format!("{}/hnsw_base.bin", dir));
    let (qs, nq, _) = read_vecs(&format!("{}/hnsw_queries.bin", dir));
    let (truth, _, k) = read_truth(&format!("{}/hnsw_truth.bin", dir));

    let t0 = Instant::now();
    let h = build_hnsw(base, n, dim, 16, 128, 42);
    let t1 = Instant::now();

    let ef = 64usize;
    let mut vis = vec![0i32; n];
    let mut gen = 0i32;
    let mut cand = Vec::with_capacity(ef * 8);
    let mut res = Vec::with_capacity(ef);
    let mut tmp = Vec::with_capacity(ef);
    let mut all_out = vec![0usize; nq * k];

    for qi in 0..nq {
        let qv = &qs[qi * dim..(qi + 1) * dim];
        let n2 = dot_f32(qv, qv);
        let qinv = if n2 > 0.0 { 1.0 / n2.sqrt() } else { 0.0 };
        let mut ep = h.ep;
        let mut epd = h.dist_q(qv, qinv, ep);
        for lvl in (1..=h.max_layer).rev() {
            loop {
                let mut changed = false;
                for &nb_i in h.adj_slice(ep, lvl) {
                    let nb = nb_i as usize;
                    let nd = h.dist_q(qv, qinv, nb);
                    if better(nd, nb, epd, ep) { ep = nb; epd = nd; changed = true; }
                }
                if !changed { break; }
            }
        }
        search_layer(&h, qv, qinv, ep, epd, 0, ef, &mut vis, &mut gen, &mut cand, &mut res);
        let rlen = res.len();
        tmp.resize(rlen, (0, 0.0));
        for i in (0..rlen).rev() { tmp[i] = pop_max(&mut res); }
        for j in 0..k { all_out[qi * k + j] = tmp[j].0; }
    }
    let t2 = Instant::now();

    let mut rec_sum = 0.0;
    let mut chk: u64 = 146959810393466560;
    for qi in 0..nq {
        let mut hit = 0usize;
        let tr = &truth[qi * k..(qi + 1) * k];
        for j in 0..k {
            let id = all_out[qi * k + j];
            chk = mix60(chk, id as u64);
            if tr.contains(&(id as u32)) { hit += 1; }
        }
        rec_sum += hit as f64 / k as f64;
    }
    let bms = (t1 - t0).as_secs_f64() * 1000.0;
    let qms = (t2 - t1).as_secs_f64() * 1000.0;
    let qps = if qms > 0.0 { nq as f64 * 1000.0 / qms } else { 0.0 };
    println!("RESULT arm=rust_hnsw build_ms={:.2} query_ms={:.2} qps={:.1} recall10={:.4} checksum={}",
             bms, qms, qps, rec_sum / nq as f64, chk);
}
