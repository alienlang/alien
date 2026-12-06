// Rust baseline for bench/tsdb (port of tsdb_c.c): the exp.tsdb_gorilla chunk format (LSB-first Gorilla
// delta-of-delta timestamps and XOR values), decode + range aggregate, and the multi-series label query + rate +
// 1-minute rollup. Usage: tsdb_rs <compress|decompress|query> <dir> <reps> [verify-out]
use std::fs;
use std::io::Write;
use std::time::Instant;

fn rd64(b: &[u8], i: usize) -> u64 {
    u64::from_le_bytes(b[i..i + 8].try_into().unwrap())
}
fn rd32(b: &[u8], i: usize) -> u32 {
    u32::from_le_bytes(b[i..i + 4].try_into().unwrap())
}

struct Bw {
    buf: Vec<u8>,
    acc: u64,
    n: u32,
}

impl Bw {
    #[inline(always)]
    fn put(&mut self, bits: u64, width: u32) {
        if width == 0 {
            return;
        }
        self.acc |= bits << self.n;
        let total = self.n + width;
        if total >= 64 {
            self.buf.extend_from_slice(&self.acc.to_le_bytes());
            let used = 64 - self.n;
            self.acc = if used == 64 { 0 } else { bits >> used };
            self.n = total - 64;
        } else {
            self.n = total;
        }
    }
    fn finish(&mut self) {
        while self.n > 0 {
            self.buf.push((self.acc & 255) as u8);
            self.acc >>= 8;
            self.n = self.n.saturating_sub(8);
        }
    }
}

#[inline(always)]
fn put_dod(w: &mut Bw, d: i64) {
    if d == 0 {
        w.put(0, 1)
    } else if (-63..=64).contains(&d) {
        w.put(1 | ((d as u64) & 127) << 2, 9)
    } else if (-255..=256).contains(&d) {
        w.put(3 | ((d as u64) & 511) << 3, 12)
    } else if (-2047..=2048).contains(&d) {
        w.put(7 | ((d as u64) & 4095) << 4, 16)
    } else if (-2147483647..=2147483648).contains(&d) {
        w.put(15 | ((d as u64) & 0xffff_ffff) << 4, 36)
    } else {
        w.put(15, 36);
        w.put((d as u64) & 0xffff_ffff, 32);
        w.put((d as u64) >> 32, 32);
    }
}

#[inline(always)]
fn put_xor(w: &mut Bw, x: u64, pl: &mut i32, pt: &mut i32) {
    if x == 0 {
        w.put(0, 1);
        return;
    }
    let mut lead = x.leading_zeros() as i32;
    let trail = x.trailing_zeros() as i32;
    if *pl >= 0 && lead >= *pl && trail >= *pt {
        let m = (64 - *pl - *pt) as u32;
        w.put(1, 2);
        let v = x >> *pt;
        if m > 32 {
            w.put(v & 0xffff_ffff, 32);
            w.put(v >> 32, m - 32);
        } else {
            w.put(v, m);
        }
        return;
    }
    if lead > 31 {
        lead = 31;
    }
    let sig = (64 - lead - trail) as u32;
    w.put(3 | (lead as u64) << 2 | ((sig & 63) as u64) << 7, 13);
    let v = x >> trail;
    if sig > 32 {
        w.put(v & 0xffff_ffff, 32);
        w.put(v >> 32, sig - 32);
    } else {
        w.put(v, sig);
    }
    *pl = lead;
    *pt = trail;
}

fn gorilla_encode(ts: &[i64], vb: &[u64]) -> Vec<u8> {
    let n = ts.len();
    let mut w = Bw { buf: Vec::with_capacity(64 + n * 2), acc: 0, n: 0 };
    w.buf.extend_from_slice(b"TSG1");
    w.buf.extend_from_slice(&(n as u32).to_le_bytes());
    if n > 0 {
        w.buf.extend_from_slice(&ts[0].to_le_bytes());
        w.buf.extend_from_slice(&vb[0].to_le_bytes());
        let (mut pt, mut pd, mut pv) = (ts[0] as u64, 0u64, vb[0]);
        let (mut pl, mut ptz) = (-1i32, 0i32);
        for i in 1..n {
            let d = (ts[i] as u64).wrapping_sub(pt);
            put_dod(&mut w, d.wrapping_sub(pd) as i64);
            put_xor(&mut w, vb[i] ^ pv, &mut pl, &mut ptz);
            pt = ts[i] as u64;
            pd = d;
            pv = vb[i];
        }
        w.finish();
    }
    w.buf
}

#[inline(always)]
fn peek(s: &[u8], p: u64) -> u64 {
    rd64(s, (p >> 3) as usize) >> (p & 7)
}
#[inline(always)]
fn getbits(s: &[u8], p: u64, w: u32) -> u64 {
    if w == 0 {
        0
    } else {
        peek(s, p) & ((1u64 << w) - 1)
    }
}
#[inline(always)]
fn sfield(f: u64, w: u32) -> i64 {
    if f > (1u64 << (w - 1)) {
        f as i64 - (1i64 << w)
    } else {
        f as i64
    }
}

/// Decodes a well-formed chunk (the benchmark input comes from the encoder); c carries 16 bytes of zero padding
/// after the chunk so the 64-bit reader never leaves the slice.
fn gorilla_decode(c: &[u8]) -> Option<(Vec<i64>, Vec<u64>)> {
    if c.len() < 8 || &c[0..4] != b"TSG1" {
        return None;
    }
    let n = rd32(c, 4) as usize;
    let mut ts = Vec::with_capacity(n);
    let mut vb = Vec::with_capacity(n);
    if n == 0 {
        return Some((ts, vb));
    }
    ts.push(rd64(c, 8) as i64);
    vb.push(rd64(c, 16));
    let s = &c[24..];
    let (mut p, mut t, mut d, mut v) = (0u64, ts[0] as u64, 0u64, vb[0]);
    let (mut pl, mut pt) = (-1i32, 0i32);
    for _ in 1..n {
        let wd = peek(s, p);
        let dd: i64;
        if wd & 1 == 0 {
            dd = 0;
            p += 1;
        } else if wd & 2 == 0 {
            dd = sfield((wd >> 2) & 127, 7);
            p += 9;
        } else if wd & 4 == 0 {
            dd = sfield((wd >> 3) & 511, 9);
            p += 12;
        } else if wd & 8 == 0 {
            dd = sfield((wd >> 4) & 4095, 12);
            p += 16;
        } else {
            let f = (wd >> 4) & 0xffff_ffff;
            if f == 0 {
                let lo = getbits(s, p + 36, 32);
                let hi = getbits(s, p + 68, 32);
                dd = (hi << 32 | lo) as i64;
                p += 100;
            } else {
                dd = sfield(f, 32);
                p += 36;
            }
        }
        d = d.wrapping_add(dd as u64);
        t = t.wrapping_add(d);
        let wv = peek(s, p);
        if wv & 1 == 0 {
            p += 1;
        } else {
            let (l, tz);
            if wv & 2 == 0 {
                if pl < 0 {
                    return None;
                }
                l = pl;
                tz = pt;
                p += 2;
            } else {
                l = ((wv >> 2) & 31) as i32;
                let s6 = ((wv >> 7) & 63) as i32;
                let sig = if s6 == 0 { 64 } else { s6 };
                tz = 64 - l - sig;
                if tz < 0 {
                    return None;
                }
                pl = l;
                pt = tz;
                p += 13;
            }
            let m = (64 - l - tz) as u32;
            let x = if m > 32 {
                let lo = getbits(s, p, 32);
                let hi = getbits(s, p + 32, m - 32);
                (hi << 32 | lo) << tz
            } else {
                getbits(s, p, m) << tz
            };
            p += m as u64;
            v ^= x;
        }
        ts.push(t as i64);
        vb.push(v);
    }
    Some((ts, vb))
}

fn put_f(x: f64) -> String {
    if x.is_nan() {
        "nan".to_string()
    } else {
        format!("{:016x}", x.to_bits())
    }
}

fn run_compress(dir: &str, verify: Option<&str>, reps: usize) {
    let raw = fs::read(format!("{}/samples.bin", dir)).expect("samples.bin");
    let n = raw.len() / 16;
    let ts: Vec<i64> = (0..n).map(|i| rd64(&raw, 16 * i) as i64).collect();
    let vb: Vec<u64> = (0..n).map(|i| rd64(&raw, 16 * i + 8)).collect();
    let mut best = u128::MAX;
    let mut chunk = Vec::new();
    for _ in 0..reps {
        let t0 = Instant::now();
        chunk = gorilla_encode(&ts, &vb);
        let dt = t0.elapsed().as_nanos();
        if dt < best {
            best = dt;
        }
    }
    match verify {
        Some(p) => fs::write(p, &chunk).unwrap(),
        None => println!("n={} bytes={} kernel_ns={}", n, chunk.len(), best),
    }
}

fn run_decompress(dir: &str, verify: Option<&str>, reps: usize) {
    let mut c = fs::read(format!("{}/chunk.bin", dir)).expect("chunk.bin");
    c.extend_from_slice(&[0u8; 16]);
    let rg = fs::read_to_string(format!("{}/range.txt", dir)).expect("range.txt");
    let f: Vec<i64> = rg.split_whitespace().map(|x| x.parse().unwrap()).collect();
    let (lo, hi) = (f[0], f[1]);
    let mut best = u128::MAX;
    let mut out = String::new();
    for _ in 0..reps {
        let t0 = Instant::now();
        let (ts, vb) = gorilla_decode(&c).expect("decode");
        let (mut cnt, mut sum, mut mn, mut mx, mut have) = (0i64, 0.0f64, 0.0f64, 0.0f64, false);
        for i in 0..ts.len() {
            let t = ts[i];
            if t < lo || t > hi {
                continue;
            }
            let x = f64::from_bits(vb[i]);
            cnt += 1;
            sum += x;
            if x == x {
                if !have || x < mn {
                    mn = x;
                }
                if !have || x > mx {
                    mx = x;
                }
                have = true;
            }
        }
        let dt = t0.elapsed().as_nanos();
        if dt < best {
            best = dt;
        }
        out = format!(
            "n={} count={} sum={} min={} max={}\n",
            ts.len(),
            cnt,
            put_f(sum),
            put_f(if have { mn } else { f64::NAN }),
            put_f(if have { mx } else { f64::NAN })
        );
    }
    match verify {
        Some(p) => fs::write(p, out.as_bytes()).unwrap(),
        None => print!("{}kernel_ns={}\n", out, best),
    }
}

struct Series {
    metric: String,
    labels: Vec<(String, String)>,
    chunk: Vec<u8>,
}

fn rd_str(b: &[u8], p: &mut usize) -> String {
    let n = rd32(b, *p) as usize;
    let s = String::from_utf8_lossy(&b[*p + 4..*p + 4 + n]).into_owned();
    *p += 4 + n;
    s
}

/// Prometheus extrapolatedRate over the samples with ts in (end - win, end], divided by the window in seconds.
fn prom_rate(ts: &[i64], v: &[f64], a: usize, b: usize, end: i64, win: i64) -> Option<f64> {
    if b < a + 2 {
        return None;
    }
    let rs = (end - win) as f64;
    let re = end as f64;
    let mut result = v[b - 1] - v[a];
    let mut last = 0.0f64;
    for &x in &v[a..b] {
        if x < last {
            result += last;
        }
        last = x;
    }
    let first_t = ts[a] as f64;
    let last_t = ts[b - 1] as f64;
    let mut dstart = (first_t - rs) / 1000.0;
    let dend = (re - last_t) / 1000.0;
    let sampled = (last_t - first_t) / 1000.0;
    let avg = sampled / ((b - a - 1) as f64);
    if result > 0.0 && v[a] >= 0.0 {
        let dzero = sampled * (v[a] / result);
        if dzero < dstart {
            dstart = dzero;
        }
    }
    let thr = avg * 1.1;
    let mut ext = sampled;
    ext += if dstart < thr { dstart } else { avg / 2.0 };
    ext += if dend < thr { dend } else { avg / 2.0 };
    result = result * (ext / sampled);
    Some(result / ((win as f64) / 1000.0))
}

#[inline(always)]
fn fnv(h: u32, w: u32) -> u32 {
    (h ^ w).wrapping_mul(16777619)
}
#[inline(always)]
fn fnv_f(h: u32, x: f64) -> u32 {
    let b = if x.is_nan() { 0x7ff8000000000000u64 } else { x.to_bits() };
    fnv(fnv(h, b as u32), (b >> 32) as u32)
}

fn run_query(dir: &str, verify: Option<&str>, reps: usize) {
    let raw = fs::read(format!("{}/series.bin", dir)).expect("series.bin");
    let qt = fs::read_to_string(format!("{}/query.txt", dir)).expect("query.txt");
    let q: Vec<&str> = qt.split_whitespace().collect();
    let num = |i: usize| -> i64 { q[i].parse().unwrap() };
    let (start, end, step, win, bucket) = (num(0), num(1), num(2), num(3), num(4));
    let (env, hostp) = (q[5], q[6]);
    let mut p = 0usize;
    let ns = rd32(&raw, 0) as usize;
    p += 4;
    let mut ss = Vec::with_capacity(ns);
    for _ in 0..ns {
        let metric = rd_str(&raw, &mut p);
        let nl = rd32(&raw, p) as usize;
        p += 4;
        let mut labels = Vec::with_capacity(nl);
        for _ in 0..nl {
            let k = rd_str(&raw, &mut p);
            let v = rd_str(&raw, &mut p);
            labels.push((k, v));
        }
        let clen = rd32(&raw, p) as usize;
        let mut chunk = raw[p + 4..p + 4 + clen].to_vec();
        chunk.extend_from_slice(&[0u8; 16]);
        p += 4 + clen;
        ss.push(Series { metric, labels, chunk });
    }
    let label_of = |s: &Series, name: &str| -> Option<String> { s.labels.iter().find(|(k, _)| k == name).map(|(_, v)| v.clone()) };
    let mut best = u128::MAX;
    let mut out = Vec::new();
    for _ in 0..reps {
        out.clear();
        let (mut nsel, mut nrate_all, mut nbuck_all) = (0i64, 0i64, 0i64);
        let t0 = Instant::now();
        for s in &ss {
            if s.metric != "http_requests_total" {
                continue;
            }
            let e = label_of(s, "env");
            let h = label_of(s, "host");
            let (e, h) = match (e, h) {
                (Some(e), Some(h)) => (e, h),
                _ => continue,
            };
            if e != env || !h.starts_with(hostp) {
                continue;
            }
            let (ts, vb) = gorilla_decode(&s.chunk).expect("decode");
            let n = ts.len();
            let mut lo = 0;
            let mut hi = n;
            while lo < n && ts[lo] < start - win {
                lo += 1;
            }
            while hi > lo && ts[hi - 1] > end {
                hi -= 1;
            }
            let v: Vec<f64> = vb.iter().map(|&b| f64::from_bits(b)).collect();
            let mut hash = 2166136261u32;
            let (mut nrate, mut nbuck) = (0i64, 0i64);
            let (mut a, mut b) = (lo, lo);
            let mut t = start;
            while t <= end {
                while b < hi && ts[b] <= t {
                    b += 1;
                }
                while a < b && ts[a] <= t - win {
                    a += 1;
                }
                if let Some(rv) = prom_rate(&ts, &v, a, b, t, win) {
                    hash = fnv_f(fnv(hash, t as u32), rv);
                    nrate += 1;
                }
                t += step;
            }
            let mut k = lo;
            while k < hi {
                let bt = ts[k] - (((ts[k] % bucket) + bucket) % bucket);
                let (mut sum, mut mx, mut cnt) = (0.0f64, v[k], 0i64);
                while k < hi && ts[k] < bt + bucket {
                    sum += v[k];
                    if v[k] > mx {
                        mx = v[k];
                    }
                    cnt += 1;
                    k += 1;
                }
                hash = fnv_f(fnv_f(fnv(fnv(hash, bt as u32), cnt as u32), sum / (cnt as f64)), mx);
                nbuck += 1;
            }
            write!(out, "S {} {} {} {:08x}\n", h, nrate, nbuck, hash).unwrap();
            nsel += 1;
            nrate_all += nrate;
            nbuck_all += nbuck;
        }
        write!(out, "T {} {} {}\n", nsel, nrate_all, nbuck_all).unwrap();
        let dt = t0.elapsed().as_nanos();
        if dt < best {
            best = dt;
        }
    }
    match verify {
        Some(p) => fs::write(p, &out).unwrap(),
        None => println!("bytes={} kernel_ns={}", out.len(), best),
    }
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    if args.len() < 4 {
        eprintln!("usage: tsdb_rs compress|decompress|query <dir> <reps> [verify-out]");
        std::process::exit(2);
    }
    let reps = args[3].parse::<usize>().unwrap_or(1).max(1);
    let verify = args.get(4).map(|s| s.as_str());
    match args[1].as_str() {
        "compress" => run_compress(&args[2], verify, reps),
        "decompress" => run_decompress(&args[2], verify, reps),
        "query" => run_query(&args[2], verify, reps),
        _ => {
            eprintln!("unknown workload");
            std::process::exit(2);
        }
    }
}
