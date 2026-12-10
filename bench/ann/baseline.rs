// bench/ann/baseline.rs -- Rust (-O -C target-cpu=native) ANN benchmark baseline (HNSW, PQ-16 ADC, Exact 1c/8c).
use std::env;
use std::fs;
use std::thread;
use std::time::Instant;

fn rd_u32(b: &[u8], o: usize) -> u32 {
    u32::from_le_bytes([b[o], b[o + 1], b[o + 2], b[o + 3]])
}

fn rd_f32s(b: &[u8], o: usize, n: usize) -> Vec<f32> {
    let mut out = Vec::with_capacity(n);
    for i in 0..n {
        let p = o + i * 4;
        out.push(f32::from_le_bytes([b[p], b[p + 1], b[p + 2], b[p + 3]]));
    }
    out
}

fn rd_f64s(b: &[u8], o: usize, n: usize) -> Vec<f64> {
    let mut out = Vec::with_capacity(n);
    for i in 0..n {
        let p = o + i * 8;
        out.push(f64::from_le_bytes([
            b[p], b[p + 1], b[p + 2], b[p + 3], b[p + 4], b[p + 5], b[p + 6], b[p + 7],
        ]));
    }
    out
}

fn mix32(h: u32, x: u32) -> u32 {
    (h ^ x).wrapping_mul(16777619)
}

#[inline(always)]
fn dot_f32(a: &[f32], b: &[f32]) -> f32 {
    #[cfg(all(target_arch = "x86_64", target_feature = "avx2", target_feature = "fma"))]
    unsafe {
        use std::arch::x86_64::*;
        let n = a.len().min(b.len());
        let ap = a.as_ptr();
        let bp = b.as_ptr();
        let mut acc0 = _mm256_setzero_ps();
        let mut acc1 = _mm256_setzero_ps();
        let mut j = 0usize;
        while j + 16 <= n {
            acc0 = _mm256_fmadd_ps(_mm256_loadu_ps(ap.add(j)), _mm256_loadu_ps(bp.add(j)), acc0);
            acc1 = _mm256_fmadd_ps(_mm256_loadu_ps(ap.add(j + 8)), _mm256_loadu_ps(bp.add(j + 8)), acc1);
            j += 16;
        }
        while j + 8 <= n {
            acc0 = _mm256_fmadd_ps(_mm256_loadu_ps(ap.add(j)), _mm256_loadu_ps(bp.add(j)), acc0);
            j += 8;
        }
        let sum8 = _mm256_add_ps(acc0, acc1);
        let hi = _mm256_extractf128_ps(sum8, 1);
        let lo = _mm256_castps256_ps128(sum8);
        let sum4 = _mm_add_ps(lo, hi);
        let shuf = _mm_movehdup_ps(sum4);
        let sum2 = _mm_add_ps(sum4, shuf);
        let mut s = _mm_cvtss_f32(_mm_add_ss(sum2, _mm_movehl_ps(shuf, sum2)));
        while j < n {
            s += *ap.add(j) * *bp.add(j);
            j += 1;
        }
        return s;
    }
    #[cfg(not(all(target_arch = "x86_64", target_feature = "avx2", target_feature = "fma")))]
    {
        let n = a.len().min(b.len());
        let (mut s0, mut s1, mut s2, mut s3) = (0.0f32, 0.0f32, 0.0f32, 0.0f32);
        let mut j = 0usize;
        while j + 4 <= n {
            s0 += a[j] * b[j];
            s1 += a[j + 1] * b[j + 1];
            s2 += a[j + 2] * b[j + 2];
            s3 += a[j + 3] * b[j + 3];
            j += 4;
        }
        let mut s = (s0 + s1) + (s2 + s3);
        while j < n {
            s += a[j] * b[j];
            j += 1;
        }
        s
    }
}

#[inline(always)]
fn l2_exact_f64(a: &[f32], b: &[f32]) -> f64 {
    let mut s = 0.0f64;
    for (x, y) in a.iter().zip(b.iter()) {
        let d = (*x as f64) - (*y as f64);
        s += d * d;
    }
    s
}

#[derive(Copy, Clone)]
struct Pair {
    key: f64,
    id: usize,
}

#[inline(always)]
fn better(a: Pair, b: Pair) -> bool {
    a.key < b.key || (a.key == b.key && a.id < b.id)
}

fn maxheap_push(h: &mut Vec<Pair>, cap: usize, v: Pair) {
    if h.len() < cap {
        h.push(v);
        let mut i = h.len() - 1;
        while i > 0 {
            let p = (i - 1) >> 1;
            if better(h[p], v) {
                h[i] = h[p];
                i = p;
            } else {
                break;
            }
        }
        h[i] = v;
    } else if better(v, h[0]) {
        let mut i = 0;
        loop {
            let l = (i << 1) + 1;
            if l >= cap {
                break;
            }
            let c = if l + 1 < cap && better(h[l], h[l + 1]) { l + 1 } else { l };
            if better(v, h[c]) {
                h[i] = h[c];
                i = c;
            } else {
                break;
            }
        }
        h[i] = v;
    }
}

fn minheap_push(h: &mut Vec<Pair>, cap: usize, v: Pair) {
    if h.len() >= cap {
        return;
    }
    h.push(v);
    let mut i = h.len() - 1;
    while i > 0 {
        let p = (i - 1) >> 1;
        if better(v, h[p]) {
            h[i] = h[p];
            i = p;
        } else {
            break;
        }
    }
    h[i] = v;
}

fn minheap_pop(h: &mut Vec<Pair>) -> Pair {
    let top = h[0];
    let last = h.pop().unwrap();
    let n = h.len();
    if n > 0 {
        let mut i = 0;
        loop {
            let l = (i << 1) + 1;
            if l >= n {
                break;
            }
            let c = if l + 1 < n && better(h[l + 1], h[l]) { l + 1 } else { l };
            if better(h[c], last) {
                h[i] = h[c];
                i = c;
            } else {
                break;
            }
        }
        h[i] = last;
    }
    top
}

fn sort_pairs(v: &mut [Pair]) {
    v.sort_unstable_by(|a, b| a.key.total_cmp(&b.key).then_with(|| a.id.cmp(&b.id)));
}

fn rng_next(st: &mut u64) -> u64 {
    *st = (*st + 704602925438635313) & 1152921504606846975;
    let z1 = ((*st ^ (*st >> 30)).wrapping_mul(692096980949156205)) & 1152921504606846975;
    let z2 = ((z1 ^ (z1 >> 27)).wrapping_mul(965449036638838211)) & 1152921504606846975;
    (z2 ^ (z2 >> 31)) & 1152921504606846975
}

struct Hnsw<'a> {
    n: usize,
    dim: usize,
    b0: usize,
    bu: usize,
    vecs: &'a [f32],
    norms: Vec<f32>,
    levels: Vec<usize>,
    up_off: Vec<i32>,
    graph: Vec<i32>,
    ep: usize,
    maxl: usize,
}

impl<'a> Hnsw<'a> {
    #[inline(always)]
    fn blk_off(&self, u: usize, layer: usize) -> usize {
        if layer == 0 {
            u * self.b0
        } else {
            self.n * self.b0 + (self.up_off[u] as usize + layer - 1) * self.bu
        }
    }

    #[inline(always)]
    fn dist(&self, q: &[f32], qn2: f32, id: usize) -> f64 {
        let v = &self.vecs[id * self.dim..(id + 1) * self.dim];
        let d = (qn2 as f64) + (self.norms[id] as f64) - 2.0 * (dot_f32(q, v) as f64);
        if d < 0.0 { 0.0 } else { d }
    }

    fn search_layer(&self, q: &[f32], qn2: f32, ep: usize, ef: usize, layer: usize,
                    vis: &mut [u32], gen: u32, cand: &mut Vec<Pair>, res: &mut Vec<Pair>) {
        cand.clear();
        res.clear();
        let ccap = ef * 4;
        vis[ep] = gen;
        let st = Pair { key: self.dist(q, qn2, ep), id: ep };
        minheap_push(cand, ccap, st);
        maxheap_push(res, ef, st);
        while !cand.is_empty() {
            let cur = minheap_pop(cand);
            if res.len() >= ef && cur.key > res[0].key {
                break;
            }
            let bo = self.blk_off(cur.id, layer);
            let cnt = self.graph[bo] as usize;
            for i in 0..cnt {
                let nb = self.graph[bo + 1 + i] as usize;
                if vis[nb] == gen {
                    continue;
                }
                vis[nb] = gen;
                let d = self.dist(q, qn2, nb);
                if res.len() < ef || d < res[0].key {
                    let np = Pair { key: d, id: nb };
                    minheap_push(cand, ccap, np);
                    maxheap_push(res, ef, np);
                }
            }
        }
        sort_pairs(res);
    }

    fn select_heur(&self, cands: &[Pair], max_m: usize, out: &mut [i32]) -> usize {
        let mut nsel = 0;
        for c in cands {
            if nsel >= max_m {
                break;
            }
            let e = c.id;
            let dq = c.key;
            let ve = &self.vecs[e * self.dim..(e + 1) * self.dim];
            let ne = self.norms[e];
            let mut ok = true;
            for j in 0..nsel {
                if self.dist(ve, ne, out[j] as usize) < dq {
                    ok = false;
                    break;
                }
            }
            if ok {
                out[nsel] = e as i32;
                nsel += 1;
            }
        }
        nsel
    }
}

fn run_hnsw(dir: &str) {
    let braw = fs::read(format!("{}/base10k.bin", dir)).unwrap();
    let qraw = fs::read(format!("{}/q1k.bin", dir)).unwrap();
    let traw = fs::read(format!("{}/truth1k.bin", dir)).unwrap();
    let n = rd_u32(&braw, 0) as usize;
    let dim = rd_u32(&braw, 4) as usize;
    let nq = rd_u32(&qraw, 0) as usize;
    let k = rd_u32(&traw, 4) as usize;
    let vecs = rd_f32s(&braw, 8, n * dim);
    let qs = rd_f32s(&qraw, 8, nq * dim);
    let mut truth = Vec::with_capacity(nq * k);
    for i in 0..nq * k {
        truth.push(rd_u32(&traw, 8 + i * 4) as usize);
    }

    let m = 16usize;
    let m0 = 32usize;
    let efc = 128usize;
    let efs = 64usize;
    let t0 = Instant::now();
    let mut norms = vec![0.0f32; n];
    for i in 0..n {
        let v = &vecs[i * dim..(i + 1) * dim];
        norms[i] = dot_f32(v, v);
    }
    let mut rng = 42u64;
    let ml = 1.0 / (m as f64).ln();
    let mut levels = vec![0usize; n];
    let mut up_off = vec![-1i32; n];
    let mut up_tot = 0usize;
    for i in 0..n {
        let u = ((rng_next(&mut rng) & 4503599627370495) as f64 + 1.0) / 4503599627370496.0;
        let lv = ((-u.ln() * ml) as usize).min(64);
        levels[i] = lv;
        if lv > 0 {
            up_off[i] = up_tot as i32;
            up_tot += lv;
        }
    }
    let b0 = m0 + 1;
    let bu = m + 1;
    let mut h = Hnsw {
        n, dim, b0, bu,
        vecs: &vecs,
        norms,
        levels,
        up_off,
        graph: vec![0i32; n * b0 + up_tot * bu],
        ep: 0,
        maxl: 0,
    };
    h.maxl = h.levels[0];
    let mut vis = vec![0u32; n];
    let mut gen = 0u32;
    let mut cand = Vec::with_capacity(efc * 4);
    let mut res = Vec::with_capacity(efc);
    let mut pbuf = Vec::with_capacity(m0 + 2);
    let mut sel_buf = vec![0i32; m0 + 1];

    for u in 1..n {
        let vu = &vecs[u * dim..(u + 1) * dim];
        let nu = h.norms[u];
        let mut cur = h.ep;
        let mut cd = h.dist(vu, nu, cur);
        let ul = h.levels[u];
        for l in (ul + 1..=h.maxl).rev() {
            loop {
                let mut moved = false;
                let bo = h.blk_off(cur, l);
                let cnt = h.graph[bo] as usize;
                for i in 0..cnt {
                    let nb = h.graph[bo + 1 + i] as usize;
                    let d = h.dist(vu, nu, nb);
                    if d < cd { cd = d; cur = nb; moved = true; }
                }
                if !moved { break; }
            }
        }
        let top = ul.min(h.maxl);
        for l in (0..=top).rev() {
            gen += 1;
            h.search_layer(vu, nu, cur, efc, l, &mut vis, gen, &mut cand, &mut res);
            if !res.is_empty() { cur = res[0].id; }
            let nsel = h.select_heur(&res, m, &mut sel_buf);
            let ubo = h.blk_off(u, l);
            h.graph[ubo] = nsel as i32;
            for j in 0..nsel { h.graph[ubo + 1 + j] = sel_buf[j]; }
            let mm = if l == 0 { m0 } else { m };
            for j in 0..nsel {
                let e = h.graph[ubo + 1 + j] as usize;
                let ebo = h.blk_off(e, l);
                let ce = h.graph[ebo] as usize;
                if ce < mm {
                    h.graph[ebo + 1 + ce] = u as i32;
                    h.graph[ebo] = (ce + 1) as i32;
                } else {
                    let ve = &vecs[e * dim..(e + 1) * dim];
                    let ne = h.norms[e];
                    pbuf.clear();
                    pbuf.push(Pair { key: h.dist(ve, ne, u), id: u });
                    for t in 0..ce {
                        let nb = h.graph[ebo + 1 + t] as usize;
                        pbuf.push(Pair { key: h.dist(ve, ne, nb), id: nb });
                    }
                    sort_pairs(&mut pbuf);
                    let ke = h.select_heur(&pbuf, mm, &mut sel_buf);
                    h.graph[ebo] = ke as i32;
                    for t in 0..ke { h.graph[ebo + 1 + t] = sel_buf[t]; }
                }
            }
        }
        if ul > h.maxl { h.maxl = ul; h.ep = u; }
    }
    let build_ns = t0.elapsed().as_nanos();

    let t1 = Instant::now();
    let mut hits_ok = 0usize;
    let mut chk = 2166136261u32;
    for qi in 0..nq {
        let q = &qs[qi * dim..(qi + 1) * dim];
        let qn2 = dot_f32(q, q);
        let mut cur = h.ep;
        let mut cd = h.dist(q, qn2, cur);
        for l in (1..=h.maxl).rev() {
            loop {
                let mut moved = false;
                let bo = h.blk_off(cur, l);
                let cnt = h.graph[bo] as usize;
                for i in 0..cnt {
                    let nb = h.graph[bo + 1 + i] as usize;
                    let d = h.dist(q, qn2, nb);
                    if d < cd { cd = d; cur = nb; moved = true; }
                }
                if !moved { break; }
            }
        }
        gen += 1;
        h.search_layer(q, qn2, cur, efs, 0, &mut vis, gen, &mut cand, &mut res);
        let topk = res.len().min(k);
        let tr = &truth[qi * k..(qi + 1) * k];
        for j in 0..topk {
            let id = res[j].id;
            chk = mix32(chk, id as u32);
            if tr.contains(&id) { hits_ok += 1; }
        }
    }
    let query_ns = t1.elapsed().as_nanos();
    let rec = (hits_ok as f64) / ((nq * k) as f64);
    assert!(rec >= 0.96, "Rust HNSW recall below 0.96: {:.4}", rec);
    println!("hnsw {} {} {:.4} {}", build_ns, query_ns, rec, chk);
}

fn run_pq(dir: &str) {
    let craw = fs::read(format!("{}/pq50k_cents.bin", dir)).unwrap();
    let kraw = fs::read(format!("{}/pq50k_codes.bin", dir)).unwrap();
    let qraw = fs::read(format!("{}/pq50k_q200.bin", dir)).unwrap();
    let m = rd_u32(&craw, 0) as usize;
    let ksub = rd_u32(&craw, 4) as usize;
    let dsub = rd_u32(&craw, 8) as usize;
    let n = rd_u32(&kraw, 0) as usize;
    let nq = rd_u32(&qraw, 0) as usize;
    let dim = rd_u32(&qraw, 4) as usize;
    let cents = rd_f64s(&craw, 12, m * ksub * dsub);
    let codes = &kraw[8..8 + n * m];
    let qs = rd_f32s(&qraw, 8, nq * dim);

    let mut lut = vec![0.0f64; m * 256];
    let mut top: Vec<Pair> = Vec::with_capacity(10);
    let mut chk = 2166136261u32;
    let t0 = Instant::now();
    for qi in 0..nq {
        let q = &qs[qi * dim..(qi + 1) * dim];
        for s in 0..m {
            let qs_s = &q[s * dsub..(s + 1) * dsub];
            for c in 0..ksub {
                let cc = &cents[(s * ksub + c) * dsub..(s * ksub + c + 1) * dsub];
                let mut acc = 0.0f64;
                for t in 0..dsub {
                    let df = (qs_s[t] as f64) - cc[t];
                    acc += df * df;
                }
                lut[s * 256 + c] = acc;
            }
        }
        top.clear();
        for i in 0..n {
            let row = &codes[i * m..(i + 1) * m];
            let s0 = lut[row[0] as usize] + lut[4 * 256 + row[4] as usize]
                + lut[8 * 256 + row[8] as usize] + lut[12 * 256 + row[12] as usize];
            let s1 = lut[256 + row[1] as usize] + lut[5 * 256 + row[5] as usize]
                + lut[9 * 256 + row[9] as usize] + lut[13 * 256 + row[13] as usize];
            let s2 = lut[2 * 256 + row[2] as usize] + lut[6 * 256 + row[6] as usize]
                + lut[10 * 256 + row[10] as usize] + lut[14 * 256 + row[14] as usize];
            let s3 = lut[3 * 256 + row[3] as usize] + lut[7 * 256 + row[7] as usize]
                + lut[11 * 256 + row[11] as usize] + lut[15 * 256 + row[15] as usize];
            let d = (s0 + s1) + (s2 + s3);
            if top.len() < 10 || d < top[0].key {
                maxheap_push(&mut top, 10, Pair { key: d, id: i });
            }
        }
        sort_pairs(&mut top);
        for p in &top { chk = mix32(chk, p.id as u32); }
    }
    let ns = t0.elapsed().as_nanos();
    println!("pq {} {}", ns, chk);
}

fn exact_chunk(base: &[f32], norms: &[f32], qs: &[f32], n: usize, dim: usize, k: usize, qlo: usize, qhi: usize) -> Vec<u32> {
    let mut out = Vec::with_capacity((qhi - qlo) * k);
    let mut top: Vec<Pair> = Vec::with_capacity(k);
    for qi in qlo..qhi {
        let q = &qs[qi * dim..(qi + 1) * dim];
        top.clear();
        for i in 0..n {
            let v = &base[i * dim..(i + 1) * dim];
            let key = (norms[i] as f64) - 2.0 * (dot_f32(q, v) as f64);
            if top.len() < k || key < top[0].key {
                maxheap_push(&mut top, k, Pair { key, id: i });
            }
        }
        for p in &mut top {
            p.key = l2_exact_f64(q, &base[p.id * dim..(p.id + 1) * dim]);
        }
        sort_pairs(&mut top);
        for p in &top { out.push(p.id as u32); }
    }
    out
}

fn run_exact(dir: &str, threads: usize, label: &str) {
    let braw = fs::read(format!("{}/base10k.bin", dir)).unwrap();
    let qraw = fs::read(format!("{}/pq50k_q200.bin", dir)).unwrap();
    let n = rd_u32(&braw, 0) as usize;
    let dim = rd_u32(&braw, 4) as usize;
    let nq = rd_u32(&qraw, 0) as usize;
    let base = rd_f32s(&braw, 8, n * dim);
    let qs = rd_f32s(&qraw, 8, nq * dim);
    let k = 10usize;

    let t0 = Instant::now();
    let mut norms = vec![0.0f32; n];
    for i in 0..n {
        let v = &base[i * dim..(i + 1) * dim];
        norms[i] = dot_f32(v, v);
    }
    let ids = if threads <= 1 {
        exact_chunk(&base, &norms, &qs, n, dim, k, 0, nq)
    } else {
        let nt = threads.min(8);
        thread::scope(|s| {
            let mut handles = Vec::with_capacity(nt);
            for t in 0..nt {
                let qlo = (t * nq) / nt;
                let qhi = ((t + 1) * nq) / nt;
                let b = &base;
                let nm = &norms;
                let qv = &qs;
                handles.push(s.spawn(move || exact_chunk(b, nm, qv, n, dim, k, qlo, qhi)));
            }
            let mut all = Vec::with_capacity(nq * k);
            for h in handles { all.extend(h.join().unwrap()); }
            all
        })
    };
    let ns = t0.elapsed().as_nanos();
    let mut chk = 2166136261u32;
    for id in ids { chk = mix32(chk, id); }
    println!("{} {} {}", label, ns, chk);
}

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.len() < 3 {
        eprintln!("usage: baseline <hnsw|pq|exact1c|exact8c> <dir>");
        std::process::exit(2);
    }
    match args[1].as_str() {
        "hnsw" => run_hnsw(&args[2]),
        "pq" => run_pq(&args[2]),
        "exact1c" => run_exact(&args[2], 1, "exact1c"),
        "exact8c" => run_exact(&args[2], 8, "exact8c"),
        _ => std::process::exit(2),
    }
}
