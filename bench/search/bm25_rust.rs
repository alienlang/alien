// bench/search/bm25_rust.rs -- Rust -O3 BM25 inverted index + Block-Max WAND benchmark arm.
use std::collections::HashMap;
use std::env;
use std::fs;
use std::time::Instant;

const K1: f64 = 1.2;
const B: f64 = 0.75;
const BLK: usize = 64;
const SENT: u32 = u32::MAX;

struct Bm25Index {
    nd: usize,
    dnorms: Vec<f64>,
    vocab: HashMap<String, usize>,
    ik1: Vec<f64>,
    tmax: Vec<f64>,
    post_off: Vec<usize>,
    pdocs: Vec<u32>,
    ptfs: Vec<u32>,
    blk_off: Vec<usize>,
    bdoc: Vec<u32>,
    bsc: Vec<f64>,
}

fn build_index(docs: &[String]) -> Bm25Index {
    let nd = docs.len();
    let mut vocab: HashMap<String, usize> = HashMap::with_capacity(8192);
    let mut post_lists: Vec<Vec<(u32, u32)>> = Vec::with_capacity(8192);
    let mut dl: Vec<u32> = vec![0; nd];
    let mut tot_tok: u64 = 0;
    let mut seen_gen: Vec<u32> = Vec::with_capacity(8192);
    let mut seen_pos: Vec<usize> = Vec::with_capacity(8192);
    let mut local: Vec<(usize, u32)> = Vec::with_capacity(128);

    for (d, doc) in docs.iter().enumerate() {
        let gen = (d + 1) as u32;
        local.clear();
        let mut cnt: u32 = 0;
        for tok in doc.split_ascii_whitespace() {
            cnt += 1;
            let tid = if let Some(&id) = vocab.get(tok) {
                id
            } else {
                let id = post_lists.len();
                vocab.insert(tok.to_string(), id);
                post_lists.push(Vec::new());
                seen_gen.push(0);
                seen_pos.push(0);
                id
            };
            if seen_gen[tid] == gen {
                local[seen_pos[tid]].1 += 1;
            } else {
                seen_gen[tid] = gen;
                seen_pos[tid] = local.len();
                local.push((tid, 1));
            }
        }
        dl[d] = cnt;
        tot_tok += cnt as u64;
        for &(tid, tf) in &local {
            post_lists[tid].push((d as u32, tf));
        }
    }

    let nt = post_lists.len();
    let avg_dl = if nd > 0 { tot_tok as f64 / nd as f64 } else { 0.0 };
    let base = K1 * (1.0 - B);
    let scale = if avg_dl > 0.0 { K1 * B / avg_dl } else { 0.0 };
    let dnorms: Vec<f64> = dl.iter().map(|&l| base + scale * l as f64).collect();

    let mut post_off = Vec::with_capacity(nt + 1);
    let mut total_p = 0usize;
    for pl in &post_lists {
        post_off.push(total_p);
        total_p += pl.len();
    }
    post_off.push(total_p);

    let mut pdocs = Vec::with_capacity(total_p);
    let mut ptfs = Vec::with_capacity(total_p);
    let mut ik1 = Vec::with_capacity(nt);
    let mut tmax = Vec::with_capacity(nt);
    let mut blk_off = Vec::with_capacity(nt + 1);
    let mut bdoc = Vec::new();
    let mut bsc = Vec::new();

    for pl in &post_lists {
        let df = pl.len() as f64;
        let idf = (1.0 + (nd as f64 - df + 0.5) / (df + 0.5)).ln();
        let term_ik1 = idf * (K1 + 1.0);
        ik1.push(term_ik1);
        blk_off.push(bdoc.len());
        let mut tm = 0.0f64;
        for chunk in pl.chunks(BLK) {
            let mut bm = 0.0f64;
            for &(d, tf) in chunk {
                pdocs.push(d);
                ptfs.push(tf);
                let sc = term_ik1 * tf as f64 / (tf as f64 + dnorms[d as usize]);
                if sc > bm { bm = sc; }
            }
            bdoc.push(chunk.last().unwrap().0);
            bsc.push(bm);
            if bm > tm { tm = bm; }
        }
        tmax.push(tm);
    }
    blk_off.push(bdoc.len());

    Bm25Index { nd, dnorms, vocab, ik1, tmax, post_off, pdocs, ptfs, blk_off, bdoc, bsc }
}

#[inline]
fn worse(sa: f64, ia: u32, sb: f64, ib: u32) -> bool {
    sa < sb || (sa == sb && ia > ib)
}

fn search_bmw(idx: &Bm25Index, q: &str, k: usize) -> Vec<(u32, f64)> {
    let mut raw: Vec<(usize, u32)> = Vec::new();
    for tok in q.split_ascii_whitespace() {
        if let Some(&tid) = idx.vocab.get(tok) {
            if let Some(p) = raw.iter_mut().find(|x| x.0 == tid) {
                p.1 += 1;
            } else {
                raw.push((tid, 1));
            }
        }
    }
    raw.sort_unstable_by_key(|x| x.0);
    let qn = raw.len();
    let keff = k.min(idx.nd);
    if qn == 0 || keff == 0 { return Vec::new(); }

    let mut cur_doc = vec![SENT; qn];
    let mut pos = vec![0usize; qn];
    let mut pstart = vec![0usize; qn];
    let mut pend = vec![0usize; qn];
    let mut blk = vec![0usize; qn];
    let mut bstart = vec![0usize; qn];
    let mut bend = vec![0usize; qn];
    let mut qtf = vec![0.0f64; qn];
    let mut eff_ik1 = vec![0.0f64; qn];
    let mut eff_tmax = vec![0.0f64; qn];
    let mut ord: Vec<usize> = (0..qn).collect();

    for i in 0..qn {
        let (tid, cnt) = raw[i];
        pstart[i] = idx.post_off[tid];
        pend[i] = idx.post_off[tid + 1];
        pos[i] = pstart[i];
        bstart[i] = idx.blk_off[tid];
        bend[i] = idx.blk_off[tid + 1];
        blk[i] = bstart[i];
        cur_doc[i] = if pos[i] < pend[i] { idx.pdocs[pos[i]] } else { SENT };
        qtf[i] = cnt as f64;
        eff_ik1[i] = qtf[i] * idx.ik1[tid];
        eff_tmax[i] = qtf[i] * idx.tmax[tid];
    }

    let mut heap: Vec<(u32, f64)> = Vec::with_capacity(keff);
    let push_heap = |heap: &mut Vec<(u32, f64)>, id: u32, sc: f64| {
        if heap.len() < keff {
            heap.push((id, sc));
            let mut p = heap.len() - 1;
            while p > 0 {
                let par = (p - 1) >> 1;
                if worse(heap[p].1, heap[p].0, heap[par].1, heap[par].0) {
                    heap.swap(p, par);
                    p = par;
                } else { break; }
            }
        } else if worse(heap[0].1, heap[0].0, sc, id) {
            heap[0] = (id, sc);
            let mut p = 0;
            loop {
                let l = (p << 1) + 1;
                if l >= heap.len() { break; }
                let r = l + 1;
                let ch = if r < heap.len() && worse(heap[r].1, heap[r].0, heap[l].1, heap[l].0) { r } else { l };
                if worse(heap[ch].1, heap[ch].0, heap[p].1, heap[p].0) {
                    heap.swap(p, ch);
                    p = ch;
                } else { break; }
            }
        }
    };

    let seek_blk = |b0: usize, be: usize, target: u32| -> usize {
        if b0 >= be || idx.bdoc[b0] >= target { return b0; }
        let slice = &idx.bdoc[b0..be];
        b0 + slice.partition_point(|&d| d < target)
    };

    loop {
        for i in 1..qn {
            let key = ord[i];
            let kd = cur_doc[key];
            let mut j = i;
            while j > 0 && (cur_doc[ord[j - 1]] > kd || (cur_doc[ord[j - 1]] == kd && ord[j - 1] > key)) {
                ord[j] = ord[j - 1];
                j -= 1;
            }
            ord[j] = key;
        }
        let full = heap.len() == keff;
        let thr = if full { heap[0].1 } else { -1.0 };
        let guard = if full { thr - 1e-11 * (1.0 + thr) } else { -1.0 };

        let mut acc = 0.0;
        let mut piv = qn;
        for r in 0..qn {
            let ti = ord[r];
            if cur_doc[ti] == SENT { break; }
            acc += eff_tmax[ti];
            if acc >= guard { piv = r; break; }
        }
        if piv == qn { break; }
        let pdoc = cur_doc[ord[piv]];
        while piv + 1 < qn && cur_doc[ord[piv + 1]] == pdoc { piv += 1; }

        let mut bmsum = 0.0;
        let mut safe_end = if piv + 1 < qn { cur_doc[ord[piv + 1]] - 1 } else { SENT - 1 };
        let mut pick_ti = ord[0];
        let mut pick_rem = usize::MAX;
        for r in 0..=piv {
            let ti = ord[r];
            let rem = pend[ti] - pos[ti];
            if rem < pick_rem { pick_rem = rem; pick_ti = ti; }
            let nb = seek_blk(blk[ti], bend[ti], pdoc);
            if nb < bend[ti] {
                bmsum += qtf[ti] * idx.bsc[nb];
                if idx.bdoc[nb] < safe_end { safe_end = idx.bdoc[nb]; }
            }
        }

        if full && bmsum < guard {
            let target = if safe_end < SENT { safe_end + 1 } else { SENT };
            let ti = pick_ti;
            let nb = seek_blk(blk[ti], bend[ti], target);
            if nb >= bend[ti] {
                pos[ti] = pend[ti]; blk[ti] = bend[ti]; cur_doc[ti] = SENT;
            } else {
                let blo = pstart[ti] + ((nb - bstart[ti]) << 6);
                let lo = blo.max(pos[ti] + 1);
                let hi = (blo + BLK).min(pend[ti]);
                let np = lo + idx.pdocs[lo..hi].partition_point(|&d| d < target);
                pos[ti] = np; blk[ti] = nb;
                cur_doc[ti] = if np < pend[ti] { idx.pdocs[np] } else { SENT };
            }
        } else if cur_doc[ord[0]] == pdoc {
            let dnorm = idx.dnorms[pdoc as usize];
            let mut sc = 0.0;
            for ti in 0..qn {
                if cur_doc[ti] == pdoc {
                    let tf = idx.ptfs[pos[ti]] as f64;
                    sc += eff_ik1[ti] * tf / (tf + dnorm);
                }
            }
            push_heap(&mut heap, pdoc, sc);
            for r in 0..=piv {
                let ti = ord[r];
                pos[ti] += 1;
                if pos[ti] >= pend[ti] {
                    cur_doc[ti] = SENT; blk[ti] = bend[ti];
                } else {
                    cur_doc[ti] = idx.pdocs[pos[ti]];
                    blk[ti] = bstart[ti] + ((pos[ti] - pstart[ti]) >> 6);
                }
            }
        } else {
            let mut best_ti = ord[0];
            let mut best_rem = usize::MAX;
            for r in 0..piv {
                let ti = ord[r];
                if cur_doc[ti] < pdoc {
                    let rem = pend[ti] - pos[ti];
                    if rem < best_rem { best_rem = rem; best_ti = ti; }
                }
            }
            let ti = best_ti;
            let nb = seek_blk(blk[ti], bend[ti], pdoc);
            if nb >= bend[ti] {
                pos[ti] = pend[ti]; blk[ti] = bend[ti]; cur_doc[ti] = SENT;
            } else {
                let blo = pstart[ti] + ((nb - bstart[ti]) << 6);
                let lo = blo.max(pos[ti] + 1);
                let hi = (blo + BLK).min(pend[ti]);
                let np = lo + idx.pdocs[lo..hi].partition_point(|&d| d < pdoc);
                pos[ti] = np; blk[ti] = nb;
                cur_doc[ti] = if np < pend[ti] { idx.pdocs[np] } else { SENT };
            }
        }
    }

    heap.sort_by(|a, b| b.1.partial_cmp(&a.1).unwrap().then(a.0.cmp(&b.0)));
    heap
}

fn mix60(h: u64, x: u64) -> u64 {
    ((h ^ (x & 0xffffffff)) .wrapping_mul(1099511628211)) & 0x0fffffffffffffff
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let dir = if args.len() > 1 { &args[1] } else { "/tmp/alien_search_bench" };
    let docs: Vec<String> = fs::read_to_string(format!("{}/bm25_docs.txt", dir))
        .unwrap().lines().filter(|l| !l.is_empty()).map(|s| s.to_string()).collect();
    let qs: Vec<String> = fs::read_to_string(format!("{}/bm25_queries.txt", dir))
        .unwrap().lines().filter(|l| !l.is_empty()).map(|s| s.to_string()).collect();

    let t0 = Instant::now();
    let idx = build_index(&docs);
    let t1 = Instant::now();
    let mut hits: u64 = 0;
    let mut chk: u64 = 146959810393466560;
    for q in &qs {
        let res = search_bmw(&idx, q, 10);
        for (id, _) in res {
            chk = mix60(chk, id as u64);
            hits += 1;
        }
    }
    let t2 = Instant::now();
    let bms = (t1 - t0).as_secs_f64() * 1000.0;
    let qms = (t2 - t1).as_secs_f64() * 1000.0;
    let qps = if qms > 0.0 { qs.len() as f64 * 1000.0 / qms } else { 0.0 };
    println!("RESULT arm=rust_bm25 build_ms={:.2} query_ms={:.2} qps={:.1} hits={} checksum={}",
             bms, qms, qps, hits, chk);
}
