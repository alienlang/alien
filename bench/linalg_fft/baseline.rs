// Clean Rust -O benchmark baseline (std only) for FFT, RFFT, 2D-FFT, GEMM (1c & 8c), LU, Cholesky, QR.
use std::env;
use std::f64::consts::PI;
use std::thread;
use std::time::Instant;

fn gen_vec(n: usize, seed: u32) -> Vec<f64> {
    let mut out = vec![0.0; n];
    let mut s = seed;
    for v in out.iter_mut() {
        s = s.wrapping_mul(1103515245).wrapping_add(12345) & 0x7fffffff;
        *v = (s % 20000) as f64 / 10000.0 - 1.0;
    }
    out
}

struct FftPlan {
    n: usize,
    tw_re: Vec<f64>,
    tw_im: Vec<f64>,
    bitrev: Vec<usize>,
}

impl FftPlan {
    fn new(n: usize) -> Self {
        let bits = n.trailing_zeros();
        let mut tw_re = vec![0.0; n];
        let mut tw_im = vec![0.0; n];
        let mut bitrev = vec![0usize; n];
        let step = 2.0 * PI / (n as f64);
        for i in 0..n {
            let mut r = 0usize;
            let mut x = i;
            for _ in 0..bits {
                r = (r << 1) | (x & 1);
                x >>= 1;
            }
            bitrev[i] = r;
            let ang = step * (i as f64);
            tw_re[i] = ang.cos();
            tw_im[i] = -ang.sin();
        }
        Self { n, tw_re, tw_im, bitrev }
    }
}

fn fft_exec(in_re: &[f64], in_im: &[f64], re: &mut [f64], im: &mut [f64], p: &FftPlan) {
    let n = p.n;
    for i in 0..n {
        let bi = p.bitrev[i];
        re[i] = in_re[bi];
        im[i] = in_im[bi];
    }
    let mut len = 2usize;
    while len <= n {
        let half = len >> 1;
        let step = n / len;
        let mut i = 0usize;
        while i < n {
            for j in 0..half {
                let ti = j * step;
                let wr = p.tw_re[ti];
                let wi = p.tw_im[ti];
                let u = i + j;
                let v = u + half;
                let vr = re[v];
                let vi = im[v];
                let tr = vr * wr - vi * wi;
                let ti2 = vr * wi + vi * wr;
                let ur = re[u];
                let ui = im[u];
                re[u] = ur + tr;
                im[u] = ui + ti2;
                re[v] = ur - tr;
                im[v] = ui - ti2;
            }
            i += len;
        }
        len <<= 1;
    }
}

fn rfft_exec(
    x: &[f64], ore: &mut [f64], oim: &mut [f64], half_plan: &FftPlan,
    rw_re: &[f64], rw_im: &[f64], zre: &mut [f64], zim: &mut [f64], fre: &mut [f64], fim: &mut [f64],
) {
    let n = x.len();
    let m = n >> 1;
    for k in 0..m {
        zre[k] = x[2 * k];
        zim[k] = x[2 * k + 1];
    }
    fft_exec(zre, zim, fre, fim, half_plan);
    ore[0] = fre[0] + fim[0]; oim[0] = 0.0;
    ore[m] = fre[0] - fim[0]; oim[m] = 0.0;
    for k in 1..=(m >> 1) {
        let mk = m - k;
        let (zr1, zi1, zr2, zi2) = (fre[k], fim[k], fre[mk], fim[mk]);
        let (er, ei) = (0.5 * (zr1 + zr2), 0.5 * (zi1 - zi2));
        let (or0, oi0) = (0.5 * (zi1 + zi2), 0.5 * (zr2 - zr1));
        let (wr, wi) = (rw_re[k], rw_im[k]);
        let tr = wr * or0 - wi * oi0;
        let ti = wr * oi0 + wi * or0;
        ore[k] = er + tr; oim[k] = ei + ti;
        ore[mk] = er - tr; oim[mk] = ti - ei;
    }
}

fn transpose_blocked_rs(src: &[f64], dst: &mut [f64], n: usize) {
    let bs = 16usize;
    let mut i0 = 0;
    while i0 < n {
        let i1 = (i0 + bs).min(n);
        let mut j0 = 0;
        while j0 < n {
            let j1 = (j0 + bs).min(n);
            for i in i0..i1 {
                let si = &src[i * n..];
                for j in j0..j1 { dst[j * n + i] = si[j]; }
            }
            j0 += bs;
        }
        i0 += bs;
    }
}

fn fft2_exec(
    in_re: &[f64], in_im: &[f64], re: &mut [f64], im: &mut [f64], n: usize, p: &FftPlan,
    tre: &mut [f64], tim: &mut [f64], _cr: &mut [f64], _ci: &mut [f64], _dr: &mut [f64], _di: &mut [f64],
) {
    for r in 0..n {
        let off = r * n;
        fft_exec(&in_re[off..off + n], &in_im[off..off + n], &mut tre[off..off + n], &mut tim[off..off + n], p);
    }
    transpose_blocked_rs(tre, re, n);
    transpose_blocked_rs(tim, im, n);
    for r in 0..n {
        let off = r * n;
        fft_exec(&re[off..off + n], &im[off..off + n], &mut tre[off..off + n], &mut tim[off..off + n], p);
    }
    transpose_blocked_rs(tre, re, n);
    transpose_blocked_rs(tim, im, n);
}

fn gemm_strip(a: &[f64], b: &[f64], c_strip: &mut [f64], n: usize, r0: usize, r1: usize) {
    c_strip.fill(0.0);
    let bs = 32usize;
    let mut ii = r0;
    while ii < r1 {
        let i1 = (ii + bs).min(r1);
        let mut kk = 0;
        while kk < n {
            let k1 = (kk + bs).min(n);
            let mut jj = 0;
            while jj < n {
                let j1 = (jj + bs).min(n);
                for i in ii..i1 {
                    let ci = &mut c_strip[(i - r0) * n..];
                    let ai = &a[i * n..];
                    for k in kk..k1 {
                        let aik = ai[k];
                        let bk = &b[k * n..];
                        for j in jj..j1 {
                            ci[j] += aik * bk[j];
                        }
                    }
                }
                jj += bs;
            }
            kk += bs;
        }
        ii += bs;
    }
}

fn gemm_par(a: &[f64], b: &[f64], c: &mut [f64], n: usize) {
    let rows_per = n / 8;
    thread::scope(|s| {
        for (t, chunk) in c.chunks_mut(rows_per * n).enumerate() {
            let r0 = t * rows_per;
            let r1 = r0 + chunk.len() / n;
            s.spawn(move || gemm_strip(a, b, chunk, n, r0, r1));
        }
    });
}

fn lu_solve(a_in: &[f64], b_in: &[f64], x: &mut [f64], n: usize, lu: &mut [f64], piv: &mut [usize]) {
    lu.copy_from_slice(a_in);
    for i in 0..n { piv[i] = i; }
    for k in 0..n {
        let mut p = k;
        let mut mx = lu[k * n + k].abs();
        for i in (k + 1)..n {
            let v = lu[i * n + k].abs();
            if v > mx { mx = v; p = i; }
        }
        if p != k {
            piv.swap(k, p);
            for j in 0..n { lu.swap(k * n + j, p * n + j); }
        }
        let inv_pv = 1.0 / lu[k * n + k];
        for i in (k + 1)..n {
            let mult = lu[i * n + k] * inv_pv;
            lu[i * n + k] = mult;
            for j in (k + 1)..n {
                lu[i * n + j] -= mult * lu[k * n + j];
            }
        }
    }
    for i in 0..n { x[i] = b_in[piv[i]]; }
    for i in 0..n {
        let mut s = x[i];
        let li = &lu[i * n..];
        for j in 0..i { s -= li[j] * x[j]; }
        x[i] = s;
    }
    for i in (0..n).rev() {
        let mut s = x[i];
        let li = &lu[i * n..];
        for j in (i + 1)..n { s -= li[j] * x[j]; }
        x[i] = s / li[i];
    }
}

fn chol_exec(a: &[f64], l: &mut [f64], n: usize) {
    l.fill(0.0);
    for i in 0..n {
        for j in 0..i {
            let mut s = 0.0;
            for k in 0..j { s += l[i * n + k] * l[j * n + k]; }
            l[i * n + j] = (a[i * n + j] - s) / l[j * n + j];
        }
        let mut s = 0.0;
        for k in 0..i { s += l[i * n + k] * l[i * n + k]; }
        l[i * n + i] = (a[i * n + i] - s).sqrt();
    }
}

fn qr_exec(a_in: &[f64], q: &mut [f64], r: &mut [f64], n: usize, v: &mut [f64]) {
    r.copy_from_slice(a_in);
    q.fill(0.0);
    for i in 0..n { q[i * n + i] = 1.0; }
    let mut w = vec![0.0; n];
    for k in 0..n {
        let mut ss = 0.0;
        for i in k..n { let val = r[i * n + k]; v[i] = val; ss += val * val; }
        let norm = ss.sqrt();
        let x0 = v[k];
        let rkk = if x0 < 0.0 { norm } else { -norm };
        v[k] = x0 - rkk;
        let mut vss = 0.0;
        for i in k..n { vss += v[i] * v[i]; }
        let beta = if vss > 0.0 { 2.0 / vss } else { 0.0 };
        for j in k..n { w[j] = 0.0; }
        for i in k..n {
            let vi = v[i];
            let ri = &r[i * n..];
            for j in k..n { w[j] += vi * ri[j]; }
        }
        for i in k..n {
            let sc = beta * v[i];
            let ri = &mut r[i * n..];
            for j in k..n { ri[j] -= sc * w[j]; }
        }
        for j in 0..n {
            let qj = &mut q[j * n..];
            let mut dot = 0.0;
            for i in k..n { dot += qj[i] * v[i]; }
            let sc = beta * dot;
            for i in k..n { qj[i] -= sc * v[i]; }
        }
    }
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let wl = args.get(1).map(|s| s.as_str()).unwrap_or("fft_64k");
    let reps: usize = args.get(2).and_then(|s| s.parse().ok()).unwrap_or(3).max(1);

    match wl {
        "fft_64k" | "fft_1m" => {
            let n = if wl == "fft_64k" { 65536 } else { 1048576 };
            let (s1, s2) = if n == 65536 { (101, 102) } else { (103, 104) };
            let (ire, iim) = (gen_vec(n, s1), gen_vec(n, s2));
            let (mut ore, mut oim) = (vec![0.0; n], vec![0.0; n]);
            let p = FftPlan::new(n);
            fft_exec(&ire, &iim, &mut ore, &mut oim, &p);
            let t0 = Instant::now();
            for _ in 0..reps { fft_exec(&ire, &iim, &mut ore, &mut oim, &p); }
            let ms = t0.elapsed().as_secs_f64() * 1000.0 / (reps as f64);
            let ck = ore[0] + oim[0] + (ore[17] - oim[17]) + ore[n / 2] + ore[n - 1];
            let et: f64 = ire.iter().zip(&iim).map(|(a, b)| a * a + b * b).sum();
            let ef: f64 = ore.iter().zip(&oim).map(|(a, b)| a * a + b * b).sum();
            println!("WORKLOAD {} MS {:.6} CHECKSUM {:.15} RESIDUAL {:.6e}", wl, ms, ck, (et - ef / n as f64).abs() / et);
        }
        "rfft_1m" => {
            let n = 1048576usize;
            let m = n >> 1;
            let x = gen_vec(n, 105);
            let (mut ore, mut oim) = (vec![0.0; m + 1], vec![0.0; m + 1]);
            let (mut zre, mut zim, mut fre, mut fim) = (vec![0.0; m], vec![0.0; m], vec![0.0; m], vec![0.0; m]);
            let (mut rw_re, mut rw_im) = (vec![0.0; m + 1], vec![0.0; m + 1]);
            for k in 0..=m { let a = 2.0 * PI * (k as f64) / (n as f64); rw_re[k] = a.cos(); rw_im[k] = -a.sin(); }
            let p = FftPlan::new(m);
            rfft_exec(&x, &mut ore, &mut oim, &p, &rw_re, &rw_im, &mut zre, &mut zim, &mut fre, &mut fim);
            let t0 = Instant::now();
            for _ in 0..reps { rfft_exec(&x, &mut ore, &mut oim, &p, &rw_re, &rw_im, &mut zre, &mut zim, &mut fre, &mut fim); }
            let ms = t0.elapsed().as_secs_f64() * 1000.0 / (reps as f64);
            let ck = ore[0] + (ore[17] - oim[17]) + ore[m];
            let et: f64 = x.iter().map(|v| v * v).sum();
            let ef0: f64 = ore.iter().zip(&oim).map(|(a, b)| a * a + b * b).sum();
            let ef = (2.0 * ef0 - ore[0] * ore[0] - ore[m] * ore[m]) / (n as f64);
            println!("WORKLOAD {} MS {:.6} CHECKSUM {:.15} RESIDUAL {:.6e}", wl, ms, ck, (et - ef).abs() / et);
        }
        "fft2_512" => {
            let m = 512usize;
            let tot = m * m;
            let (ire, iim) = (gen_vec(tot, 106), gen_vec(tot, 107));
            let (mut ore, mut oim, mut tre, mut tim) = (vec![0.0; tot], vec![0.0; tot], vec![0.0; tot], vec![0.0; tot]);
            let (mut cr, mut ci, mut dr, mut di) = (vec![0.0; m], vec![0.0; m], vec![0.0; m], vec![0.0; m]);
            let p = FftPlan::new(m);
            fft2_exec(&ire, &iim, &mut ore, &mut oim, m, &p, &mut tre, &mut tim, &mut cr, &mut ci, &mut dr, &mut di);
            let t0 = Instant::now();
            for _ in 0..reps { fft2_exec(&ire, &iim, &mut ore, &mut oim, m, &p, &mut tre, &mut tim, &mut cr, &mut ci, &mut dr, &mut di); }
            let ms = t0.elapsed().as_secs_f64() * 1000.0 / (reps as f64);
            let ck = ore[0] + oim[0] + (ore[513] - oim[513]) + ore[tot - 1];
            let et: f64 = ire.iter().zip(&iim).map(|(a, b)| a * a + b * b).sum();
            let ef: f64 = ore.iter().zip(&oim).map(|(a, b)| a * a + b * b).sum();
            println!("WORKLOAD {} MS {:.6} CHECKSUM {:.15} RESIDUAL {:.6e}", wl, ms, ck, (et - ef / tot as f64).abs() / et);
        }
        "gemm_256_1c" | "gemm_256_8c" | "gemm_512_1c" | "gemm_512_8c" => {
            let n = if wl.contains("256") { 256 } else { 512 };
            let par = wl.contains("8c");
            let (s1, s2) = if n == 256 { (201, 202) } else { (203, 204) };
            let (a, b) = (gen_vec(n * n, s1), gen_vec(n * n, s2));
            let mut c = vec![0.0; n * n];
            if par { gemm_par(&a, &b, &mut c, n); } else { gemm_strip(&a, &b, &mut c, n, 0, n); }
            let t0 = Instant::now();
            for _ in 0..reps { if par { gemm_par(&a, &b, &mut c, n); } else { gemm_strip(&a, &b, &mut c, n, 0, n); } }
            let ms = t0.elapsed().as_secs_f64() * 1000.0 / (reps as f64);
            let sum: f64 = c.iter().sum();
            println!("WORKLOAD {} MS {:.6} CHECKSUM {:.15} RESIDUAL 0.0", wl, ms, sum + (c[0] - c[n * n - 1]));
        }
        "lu_solve_256" => {
            let n = 256usize;
            let (a, b) = (gen_vec(n * n, 301), gen_vec(n, 302));
            let (mut x, mut lu, mut piv) = (vec![0.0; n], vec![0.0; n * n], vec![0usize; n]);
            lu_solve(&a, &b, &mut x, n, &mut lu, &mut piv);
            let t0 = Instant::now();
            for _ in 0..reps { lu_solve(&a, &b, &mut x, n, &mut lu, &mut piv); }
            let ms = t0.elapsed().as_secs_f64() * 1000.0 / (reps as f64);
            let sum: f64 = x.iter().sum();
            let (mut rn, mut bn) = (0.0, 0.0);
            for i in 0..n {
                bn += b[i] * b[i];
                let ax: f64 = (0..n).map(|j| a[i * n + j] * x[j]).sum();
                rn += (ax - b[i]).powi(2);
            }
            println!("WORKLOAD {} MS {:.6} CHECKSUM {:.15} RESIDUAL {:.6e}", wl, ms, sum + x[0] - x[n - 1], (rn / bn).sqrt());
        }
        "chol_256" => {
            let n = 256usize;
            let m = gen_vec(n * n, 401);
            let mut mt = vec![0.0; n * n];
            for i in 0..n { for j in 0..n { mt[j * n + i] = m[i * n + j]; } }
            let mut spd = vec![0.0; n * n];
            gemm_strip(&mt, &m, &mut spd, n, 0, n);
            for i in 0..n { spd[i * n + i] += n as f64; }
            let mut l = vec![0.0; n * n];
            chol_exec(&spd, &mut l, n);
            let t0 = Instant::now();
            for _ in 0..reps { chol_exec(&spd, &mut l, n); }
            let ms = t0.elapsed().as_secs_f64() * 1000.0 / (reps as f64);
            let sum: f64 = l.iter().sum();
            let an: f64 = spd.iter().map(|v| v * v).sum();
            let mut rn = 0.0;
            for i in 0..n { for j in 0..n {
                let lim = i.min(j);
                let s: f64 = (0..=lim).map(|k| l[i * n + k] * l[j * n + k]).sum();
                rn += (spd[i * n + j] - s).powi(2);
            }}
            println!("WORKLOAD {} MS {:.6} CHECKSUM {:.15} RESIDUAL {:.6e}", wl, ms, sum + l[0] + l[n * n - 1], (rn / an).sqrt());
        }
        "qr_256" => {
            let n = 256usize;
            let a = gen_vec(n * n, 501);
            let (mut q, mut rm, mut v) = (vec![0.0; n * n], vec![0.0; n * n], vec![0.0; n]);
            qr_exec(&a, &mut q, &mut rm, n, &mut v);
            let t0 = Instant::now();
            for _ in 0..reps { qr_exec(&a, &mut q, &mut rm, n, &mut v); }
            let ms = t0.elapsed().as_secs_f64() * 1000.0 / (reps as f64);
            let ck: f64 = (0..n).map(|i| rm[i * n + i].abs()).sum();
            let mut qrp = vec![0.0; n * n];
            gemm_strip(&q, &rm, &mut qrp, n, 0, n);
            let an: f64 = a.iter().map(|x| x * x).sum();
            let rn: f64 = a.iter().zip(&qrp).map(|(x, y)| (x - y).powi(2)).sum();
            println!("WORKLOAD {} MS {:.6} CHECKSUM {:.15} RESIDUAL {:.6e}", wl, ms, ck, (rn / an).sqrt());
        }
        _ => panic!("unknown workload"),
    }
}
