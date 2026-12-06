// bench/scicomp/baseline.rs -- Rust -O baseline for the exp.sparse / exp.ode / exp.interp benchmark.
// Build: rustc --edition=2021 -O -C target-cpu=native baseline.rs -o baseline_rs
// Usage: ./baseline_rs <workload> <reps>
// Mirrors bench/scicomp/baseline.c and bench_scicomp.aln (same inputs, algorithms and checksums).
use std::time::Instant;

struct Csr { n: usize, p: Vec<usize>, ind: Vec<usize>, dat: Vec<f64> }

fn poisson(nx: usize, ny: usize) -> Csr {
    let n = nx * ny;
    let mut p = Vec::with_capacity(n + 1);
    let mut ind = Vec::new();
    let mut dat = Vec::new();
    for k in 0..n {
        let (i, j) = (k / ny, k % ny);
        p.push(ind.len());
        if i > 0 { ind.push(k - ny); dat.push(-1.0); }
        if j > 0 { ind.push(k - 1); dat.push(-1.0); }
        ind.push(k); dat.push(4.0);
        if j < ny - 1 { ind.push(k + 1); dat.push(-1.0); }
        if i < nx - 1 { ind.push(k + ny); dat.push(-1.0); }
    }
    p.push(ind.len());
    Csr { n, p, ind, dat }
}

fn spmv_rows(a: &Csr, x: &[f64], y: &mut [f64], r0: usize) {
    for (o, yi) in y.iter_mut().enumerate() {
        let i = r0 + o;
        let mut s = 0.0;
        for k in a.p[i]..a.p[i + 1] { s += a.dat[k] * x[a.ind[k]]; }
        *yi = s;
    }
}

fn spmv(a: &Csr, x: &[f64], y: &mut [f64]) { spmv_rows(a, x, y, 0); }

fn spmv_par(a: &Csr, x: &[f64], y: &mut [f64]) {
    let chunk = (a.n + 7) / 8;
    std::thread::scope(|sc| {
        for (c, part) in y.chunks_mut(chunk).enumerate() {
            sc.spawn(move || spmv_rows(a, x, part, c * chunk));
        }
    });
}

fn dot(a: &[f64], b: &[f64]) -> f64 { a.iter().zip(b).map(|(x, y)| x * y).fold(0.0, |s, v| s + v) }

fn pcg(a: &Csr, b: &[f64], x: &mut [f64], rtol: f64, maxit: usize) -> usize {
    let n = a.n;
    let mut dinv = vec![0.0; n];
    for i in 0..n { for k in a.p[i]..a.p[i + 1] { if a.ind[k] == i { dinv[i] = 1.0 / a.dat[k]; } } }
    let mut r = b.to_vec();
    let (mut z, mut p, mut q) = (vec![0.0; n], vec![0.0; n], vec![0.0; n]);
    let thresh = rtol * dot(b, b).sqrt();
    let mut it = 0;
    if dot(&r, &r).sqrt() > thresh {
        for i in 0..n { z[i] = dinv[i] * r[i]; }
        let mut rz = dot(&r, &z);
        p.copy_from_slice(&z);
        while it < maxit {
            spmv(a, &p, &mut q);
            let alpha = rz / dot(&p, &q);
            for i in 0..n { x[i] += alpha * p[i]; }
            for i in 0..n { r[i] -= alpha * q[i]; }
            let rn = dot(&r, &r).sqrt();
            it += 1;
            if !(rn > thresh) { break; }
            for i in 0..n { z[i] = dinv[i] * r[i]; }
            let rz1 = dot(&r, &z);
            let beta = rz1 / rz;
            for i in 0..n { p[i] = z[i] + beta * p[i]; }
            rz = rz1;
        }
    }
    it
}

fn emit(name: &str, ns: f64, reps: usize, ck: f64, res: f64) {
    println!("WORKLOAD {} MS {:.6} CHECKSUM {:e} RESIDUAL {:e}", name, ns / (reps as f64 * 1e6), ck, res);
}

fn run_pcg(reps: usize) {
    let a = poisson(200, 200);
    let n = a.n;
    let b = vec![1.0; n];
    let mut x = vec![0.0; n];
    let mut it = pcg(&a, &b, &mut x, 1e-10, 10000);
    let t0 = Instant::now();
    for _ in 0..reps { x.iter_mut().for_each(|v| *v = 0.0); it = pcg(&a, &b, &mut x, 1e-10, 10000); }
    let ns = t0.elapsed().as_nanos() as f64;
    let mut res = vec![0.0; n];
    spmv(&a, &x, &mut res);
    let rr: f64 = (0..n).map(|i| (b[i] - res[i]) * (b[i] - res[i])).fold(0.0, |s, v| s + v);
    let sx: f64 = x.iter().fold(0.0, |s, v| s + v);
    emit("pcg_poisson200", ns, reps, sx + it as f64, rr.sqrt() / 200.0);
}

fn run_spmv(name: &str, par: bool, reps: usize) {
    let a = poisson(200, 200);
    let n = a.n;
    let x: Vec<f64> = (0..n).map(|k| 1.0 + 0.1 * (k % 7) as f64).collect();
    let mut y = vec![0.0; n];
    for _ in 0..10 { if par { spmv_par(&a, &x, &mut y) } else { spmv(&a, &x, &mut y) } }
    let mut acc = 0.0;
    let t0 = Instant::now();
    let mut k = 100 * reps;
    while k > 0 {
        if par { spmv_par(&a, &x, &mut y) } else { spmv(&a, &x, &mut y) }
        acc += y[(k * 7919) % 40000];
        k -= 1;
    }
    let ns = t0.elapsed().as_nanos() as f64;
    spmv(&a, &x, &mut y);
    let s: f64 = y.iter().fold(0.0, |s, v| s + v);
    emit(name, ns, reps, acc + s, 0.0);
}

type Rhs = fn(f64, &[f64], &mut [f64]);

fn rms_scaled(v: &[f64], s: &[f64]) -> f64 {
    let acc: f64 = v.iter().zip(s).map(|(a, b)| { let q = a / b; q * q }).fold(0.0, |x, y| x + y);
    acc.sqrt() / (v.len() as f64).sqrt()
}

fn select_initial_step(f: Rhs, t0: f64, y0: &[f64], t1: f64, f0: &[f64], order: f64, rtol: f64, atol: f64) -> f64 {
    let n = y0.len();
    let span = (t1 - t0).abs();
    let scale: Vec<f64> = y0.iter().map(|y| atol + y.abs().max(y.abs()) * rtol).collect();
    let (d0, d1) = (rms_scaled(y0, &scale), rms_scaled(f0, &scale));
    let mut h0 = if d0 < 1e-5 || d1 < 1e-5 { 1e-6 } else { 0.01 * (d0 / d1) };
    h0 = h0.min(span);
    let y1: Vec<f64> = (0..n).map(|i| h0 * f0[i] + y0[i]).collect();
    let mut f1 = vec![0.0; n];
    f(t0 + h0, &y1, &mut f1);
    let df: Vec<f64> = (0..n).map(|i| f1[i] - f0[i]).collect();
    let d2 = rms_scaled(&df, &scale) / h0;
    let h1 = if !(d1 > 1e-15) && !(d2 > 1e-15) { (1e-6f64).max(h0 * 0.001) } else { (0.01 / d1.max(d2)).powf(1.0 / (order + 1.0)) };
    (100.0 * h0).min(h1).min(span)
}

fn err_norm(e: &[f64], y: &[f64], y1: &[f64], rtol: f64, atol: f64) -> f64 {
    let s: Vec<f64> = (0..y.len()).map(|i| atol + y[i].abs().max(y1[i].abs()) * rtol).collect();
    rms_scaled(e, &s)
}

fn min_step(t: f64) -> f64 { let u = t.abs() * 2.220446049250313e-16; 10.0 * u.max(4.9406564584124654e-324) }

fn cbrt_newton(x: f64) -> f64 {
    let mut g = 1.0f64;
    loop {
        if x > 8.0 * (g * (g * g)) { g *= 2.0 } else if x < 0.125 * (g * (g * g)) { g *= 0.5 } else { break }
    }
    for _ in 0..8 { g = (2.0 * g + x / (g * g)) / 3.0; }
    g
}

fn vdp(_t: f64, y: &[f64], f: &mut [f64]) { f[0] = y[1]; f[1] = 1000.0 * ((1.0 - y[0] * y[0]) * y[1]) - y[0]; }

fn rodas3_vdp() -> (f64, u64) {
    let (mut t, t1, rtol, atol) = (0.0f64, 3000.0f64, 1e-6, 1e-9);
    let mut y = [2.0f64, 0.0];
    let mut f0 = [0.0f64; 2];
    vdp(t, &y, &mut f0);
    let mut h = select_initial_step(vdp, t, &y, t1, &f0, 2.0, rtol, atol);
    let (mut rej_last, mut rej_more, mut has_j) = (false, false, false);
    let (mut jm, mut dfdt) = ([0.0f64; 4], [0.0f64; 2]);
    let mut nacc = 0u64;
    while t < t1 {
        let mins = min_step(t);
        let habs0 = h;
        if !(habs0 > mins) { break; }
        if !has_j {
            jm = [0.0, 1.0, -2000.0 * (y[0] * y[1]) - 1.0, 1000.0 * (1.0 - y[0] * y[0])];
            let dt = 1.4901161193847656e-08 * (1e-5f64).max(t.abs());
            let dte = (t + dt) - t;
            let mut ft = [0.0f64; 2];
            vdp(t + dte, &y, &mut ft);
            for i in 0..2 { dfdt[i] = (ft[i] - f0[i]) * (1.0 / dte); }
            has_j = true;
        }
        let mut tn = t + habs0;
        if tn > t1 { tn = t1; }
        let hh = tn - t;
        h = hh.abs();
        let mut m = [0.0f64; 4];
        for i in 0..4 { m[i] = jm[i] * -1.0; }
        m[0] += 1.0 / (hh * 0.5);
        m[3] += 1.0 / (hh * 0.5);
        let (mut a00, mut a01, mut a10, mut a11) = (m[0], m[1], m[2], m[3]);
        let piv = if a10.abs() > a00.abs() { std::mem::swap(&mut a00, &mut a10); std::mem::swap(&mut a01, &mut a11); [1usize, 0] } else { [0usize, 1] };
        if a00 == 0.0 || a11 - (a10 / a00) * a01 == 0.0 { h *= if rej_more { 0.1 } else { 0.5 }; rej_more = rej_last; rej_last = true; continue; }
        let l = a10 / a00;
        let u11 = a11 - l * a01;
        let solve = |b: &[f64; 2]| -> [f64; 2] {
            let z0 = b[piv[0]];
            let z1 = b[piv[1]] - l * z0;
            let x1 = z1 / u11;
            [(z0 - a01 * x1) / a00, x1]
        };
        let hi = 1.0 / hh;
        let mut rhs = [0.0f64; 2];
        for i in 0..2 { rhs[i] = (hh * 0.5) * dfdt[i] + f0[i]; }
        let k1 = solve(&rhs);
        for i in 0..2 { rhs[i] = (hh * 1.5) * dfdt[i] + ((4.0 * hi) * k1[i] + f0[i]); }
        let k2 = solve(&rhs);
        let y3 = [2.0 * k1[0] + y[0], 2.0 * k1[1] + y[1]];
        let mut f3 = [0.0f64; 2];
        vdp(t + hh, &y3, &mut f3);
        for i in 0..2 { rhs[i] = (-hi) * k2[i] + (hi * k1[i] + f3[i]); }
        let k3 = solve(&rhs);
        let y4 = [1.0 * k3[0] + (2.0 * k1[0] + y[0]), 1.0 * k3[1] + (2.0 * k1[1] + y[1])];
        let mut f4 = [0.0f64; 2];
        vdp(t + hh, &y4, &mut f4);
        for i in 0..2 { rhs[i] = ((-8.0 / 3.0) * hi) * k3[i] + ((-hi) * k2[i] + (hi * k1[i] + f4[i])); }
        let k4 = solve(&rhs);
        let yn = [1.0 * k4[0] + y4[0], 1.0 * k4[1] + y4[1]];
        let err = (1e-10f64).max(err_norm(&k4, &y, &yn, rtol, atol));
        if err.is_finite() && !(err > 1.0) {
            let mut fnew = [0.0f64; 2];
            vdp(tn, &yn, &mut fnew);
            let fac = (6.0f64).min((0.2f64).max(0.9 / cbrt_newton(err)));
            let hn0 = h * fac;
            let hn = if rej_last { hn0.min(h) } else { hn0 };
            t = tn; y = yn; f0 = fnew; h = hn; rej_last = false; rej_more = false; has_j = false; nacc += 1;
        } else {
            let fac = if err.is_finite() { (0.2f64).max(0.9 / cbrt_newton(err)) } else { 0.2 };
            h *= if rej_more { 0.1 } else { fac };
            rej_more = rej_last; rej_last = true;
        }
    }
    (y[0], nacc)
}

fn run_vdp(reps: usize) {
    let mut o = rodas3_vdp();
    let t0 = Instant::now();
    for _ in 0..reps { o = rodas3_vdp(); }
    let ns = t0.elapsed().as_nanos() as f64;
    emit("vdp_rodas3", ns, reps, o.0 + 1e-6 * o.1 as f64, 0.0);
}

fn lorenz(_t: f64, y: &[f64], f: &mut [f64]) {
    f[0] = 10.0 * (y[1] - y[0]);
    f[1] = y[0] * (28.0 - y[2]) - y[1];
    f[2] = y[0] * y[1] - (8.0 / 3.0) * y[2];
}

const RA: [[f64; 5]; 5] = [
    [1.0 / 5.0, 0.0, 0.0, 0.0, 0.0],
    [3.0 / 40.0, 9.0 / 40.0, 0.0, 0.0, 0.0],
    [44.0 / 45.0, -56.0 / 15.0, 32.0 / 9.0, 0.0, 0.0],
    [19372.0 / 6561.0, -25360.0 / 2187.0, 64448.0 / 6561.0, -212.0 / 729.0, 0.0],
    [9017.0 / 3168.0, -355.0 / 33.0, 46732.0 / 5247.0, 49.0 / 176.0, -5103.0 / 18656.0]];
const RB: [f64; 6] = [35.0 / 384.0, 0.0, 500.0 / 1113.0, 125.0 / 192.0, -2187.0 / 6784.0, 11.0 / 84.0];
const RC: [f64; 6] = [0.0, 1.0 / 5.0, 3.0 / 10.0, 4.0 / 5.0, 8.0 / 9.0, 1.0];
const RE: [f64; 7] = [-71.0 / 57600.0, 0.0, 71.0 / 16695.0, -71.0 / 1920.0, 17253.0 / 339200.0, -22.0 / 525.0, 1.0 / 40.0];

fn rk45(f: Rhs, y0: &[f64; 3], t1: f64, rtol: f64, atol: f64) -> ([f64; 3], u64) {
    let mut t = 0.0f64;
    let mut y = *y0;
    let mut fy = [0.0f64; 3];
    f(t, &y, &mut fy);
    let mut habs = select_initial_step(f, t, &y, t1, &fy, 4.0, rtol, atol);
    let mut k = [[0.0f64; 3]; 7];
    let mut rejected = false;
    let mut nacc = 0u64;
    while t < t1 {
        let mins = min_step(t);
        if !rejected && habs < mins { habs = mins; }
        if habs < mins { break; }
        let mut tn = t + habs;
        if tn > t1 { tn = t1; }
        let h = tn - t;
        k[0] = fy;
        for s in 1..=5 {
            let mut ys = [0.0f64; 3];
            for i in 0..3 {
                let mut acc = 0.0;
                for j in 0..s { acc += RA[s - 1][j] * k[j][i]; }
                ys[i] = y[i] + acc * h;
            }
            let mut ks = [0.0f64; 3];
            f(t + RC[s] * h, &ys, &mut ks);
            k[s] = ks;
        }
        let mut yn = [0.0f64; 3];
        for i in 0..3 {
            let mut acc = 0.0;
            for j in 0..6 { if RB[j] != 0.0 { acc += RB[j] * k[j][i]; } }
            yn[i] = y[i] + h * acc;
        }
        let mut k6 = [0.0f64; 3];
        f(t + h, &yn, &mut k6);
        k[6] = k6;
        let mut e = [0.0f64; 3];
        for i in 0..3 {
            let mut acc = 0.0;
            for j in 0..7 { if RE[j] != 0.0 { acc += RE[j] * k[j][i]; } }
            e[i] = acc * h;
        }
        let err = err_norm(&e, &y, &yn, rtol, atol);
        let ah = h.abs();
        if err < 1.0 {
            let mut fac = if err == 0.0 { 10.0 } else { (10.0f64).min(0.9 * err.powf(-0.2)) };
            if rejected { fac = fac.min(1.0); }
            t = tn; y = yn; fy = k6; habs = ah * fac; rejected = false; nacc += 1;
        } else {
            habs = ah * if err.is_finite() { (0.2f64).max(0.9 * err.powf(-0.2)) } else { 0.2 };
            rejected = true;
        }
    }
    (y, nacc)
}

fn lorenz_batch() -> (f64, u64) {
    let (mut acc, mut steps) = (0.0, 0u64);
    for k in 0..20 {
        let (y, n) = rk45(lorenz, &[1.0 + 0.01 * k as f64, 1.0, 1.0], 20.0, 1e-9, 1e-12);
        acc += (y[0] + y[1]) + y[2];
        steps += n;
    }
    (acc, steps)
}

fn run_lorenz(reps: usize) {
    let mut o = lorenz_batch();
    let t0 = Instant::now();
    for _ in 0..reps { o = lorenz_batch(); }
    let ns = t0.elapsed().as_nanos() as f64;
    emit("lorenz_rk45", ns, reps, o.0 + 1e-6 * o.1 as f64, 0.0);
}

fn spline_build(x: &[f64], y: &[f64], c: &mut [f64]) {
    let n = x.len();
    let m = n - 1;
    let dx: Vec<f64> = (0..m).map(|i| x[i + 1] - x[i]).collect();
    let sl: Vec<f64> = (0..m).map(|i| (y[i + 1] - y[i]) / dx[i]).collect();
    let (mut sub, mut dg, mut sup, mut rhs) = (vec![0.0; n], vec![0.0; n], vec![0.0; n], vec![0.0; n]);
    for i in 1..n - 1 {
        let (h0, h1) = (dx[i - 1], dx[i]);
        sub[i] = h1; dg[i] = 2.0 * (h0 + h1); sup[i] = h0; rhs[i] = 3.0 * (h1 * sl[i - 1] + h0 * sl[i]);
    }
    let (h0, h1, dd) = (dx[0], dx[1], x[2] - x[0]);
    dg[0] = h1; sup[0] = dd; rhs[0] = (((h0 + 2.0 * dd) * h1) * sl[0] + (h0 * h0) * sl[1]) / dd;
    let (hl, hp, de) = (dx[n - 2], dx[n - 3], x[n - 1] - x[n - 3]);
    dg[n - 1] = hp; sub[n - 1] = de; rhs[n - 1] = ((hl * hl) * sl[n - 3] + ((2.0 * de + hl) * hp) * sl[n - 2]) / de;
    for i in 1..n { let w = sub[i] / dg[i - 1]; dg[i] -= w * sup[i - 1]; rhs[i] -= w * rhs[i - 1]; }
    let mut d = vec![0.0; n];
    d[n - 1] = rhs[n - 1] / dg[n - 1];
    for i in (0..n - 1).rev() { d[i] = (rhs[i] - sup[i] * d[i + 1]) / dg[i]; }
    for i in 0..m {
        let (h, s, di) = (dx[i], sl[i], d[i]);
        let tt = ((di + d[i + 1]) - 2.0 * s) / h;
        c[4 * i] = tt / h; c[4 * i + 1] = (s - di) / h - tt; c[4 * i + 2] = di; c[4 * i + 3] = y[i];
    }
}

fn find_interval(x: &[f64], v: f64, hint: usize) -> usize {
    let n = x.len();
    if !(v < x[n - 1]) { return n - 2; }
    if v < x[0] { return 0; }
    if hint < n - 1 && !(v < x[hint]) {
        if v < x[hint + 1] { return hint; }
        if hint + 1 < n - 1 && v < x[hint + 2] { return hint + 1; }
    }
    let (mut lo, mut hi) = (0usize, n - 2);
    while lo < hi { let mid = lo + (hi - lo + 1) / 2; if x[mid] > v { hi = mid - 1 } else { lo = mid } }
    lo
}

fn run_spline(reps: usize) {
    let (n, mq) = (100000usize, 500000usize);
    let x: Vec<f64> = (0..n).map(|i| i as f64 + (0.25 * ((7919 * i) % 13) as f64) / 13.0).collect();
    let y: Vec<f64> = (0..n).map(|i| 0.01 * (i % 97) as f64 + 0.003 * ((31 * i) % 89) as f64).collect();
    let q: Vec<f64> = (0..mq).map(|j| x[0] + ((x[n - 1] - x[0]) * j as f64) / mq as f64).collect();
    let mut c = vec![0.0; 4 * (n - 1)];
    let mut out = vec![0.0; mq];
    let mut ck = 0.0;
    let mut t0 = Instant::now();
    for r in 0..=reps {
        if r == 1 { t0 = Instant::now(); }
        spline_build(&x, &y, &mut c);
        let mut hint = 0;
        for j in 0..mq {
            let i = find_interval(&x, q[j], hint);
            hint = i;
            let s = q[j] - x[i];
            out[j] = ((c[4 * i] * s + c[4 * i + 1]) * s + c[4 * i + 2]) * s + c[4 * i + 3];
        }
        ck = out.iter().fold(0.0, |s, v| s + v);
    }
    let ns = t0.elapsed().as_nanos() as f64;
    emit("spline_100k", ns, reps, ck, 0.0);
}

const XGK: [f64; 8] = [0.991455371120812639206854697526329, 0.949107912342758524526189684047851, 0.864864423359769072789712788640926,
    0.741531185599394439863864773280788, 0.586087235467691130294144845693013, 0.405845151377397166906606412076961,
    0.207784955007898467600689403773245, 0.0];
const WGK: [f64; 8] = [0.022935322010529224963732008058970, 0.063092092629978553290700663189204, 0.104790010322250183839876322541518,
    0.140653259715525918745189590510238, 0.169004726639267902826583426598550, 0.190350578064785409913256402421014,
    0.204432940075298892414161999234649, 0.209482141084727828012999174891714];
const WG: [f64; 4] = [0.129484966168869693270611432679082, 0.279705391489276667901467771423780, 0.381830050505118944950369775488975,
    0.417959183673469387755102040816327];

fn gk15<F: Fn(f64) -> f64>(f: &F, a: f64, b: f64) -> (f64, f64) {
    let (c, h) = (0.5 * (a + b), 0.5 * (b - a));
    let dh = h.abs();
    let fc = f(c);
    let (mut resk, mut resg, mut resabs) = (fc * WGK[7], fc * WG[3], (fc * WGK[7]).abs());
    let (mut fm, mut fp) = ([0.0f64; 7], [0.0f64; 7]);
    for k in 0..7 {
        let absc = h * XGK[k];
        let (f1, f2) = (f(c - absc), f(c + absc));
        let fs = f1 + f2;
        resk += WGK[k] * fs;
        if k % 2 == 1 { resg += WG[k / 2] * fs; }
        resabs += WGK[k] * (f1.abs() + f2.abs());
        fm[k] = f1; fp[k] = f2;
    }
    let mean = resk * 0.5;
    let mut asc = WGK[7] * (fc - mean).abs();
    for k in 0..7 { asc += WGK[k] * ((fm[k] - mean).abs() + (fp[k] - mean).abs()); }
    let (resasc, resabs) = (dh * asc, dh * resabs);
    let e0 = ((resk - resg) * h).abs();
    let mut e1 = e0;
    if resasc != 0.0 && e0 != 0.0 { let q = (200.0 * e0) / resasc; e1 = resasc * if q < 1.0 { q * q.sqrt() } else { 1.0 }; }
    if resabs > 2.2250738585072014e-308 / (50.0 * 2.220446049250313e-16) { e1 = e1.max((50.0 * 2.220446049250313e-16) * resabs); }
    (resk * h, e1)
}

// Max-error heap of [a, b, value, error] records with running totals (mirrors lib/exp/interp_quad.aln).
fn quad<F: Fn(f64) -> f64>(f: &F, a: f64, b: f64, eps: f64, limit: usize) -> f64 {
    let mut h: Vec<[f64; 4]> = Vec::with_capacity(limit + 1);
    let (v0, e0) = gk15(f, a, b);
    h.push([a, b, v0, e0]);
    let (mut val, mut err) = (v0, e0);
    loop {
        let tol = if eps * val.abs() > eps { eps * val.abs() } else { eps };
        if !(err > tol) || h.len() >= limit { break; }
        let [lo, hi, wv, we] = h[0];
        let mid = 0.5 * (lo + hi);
        if !(mid > lo) || !(mid < hi) || we == 0.0 { break; }
        let (lv, le) = gk15(f, lo, mid);
        let (rv, re) = gk15(f, mid, hi);
        h[0] = [lo, mid, lv, le];
        let n = h.len();
        let mut i = 0;
        loop {
            let l = 2 * i + 1;
            let r = l + 1;
            let c = if r < n && h[r][3] > h[l][3] { r } else { l };
            if c < n && h[c][3] > h[i][3] { h.swap(i, c); i = c; } else { break; }
        }
        h.push([mid, hi, rv, re]);
        let mut i = n;
        while i > 0 { let p = (i - 1) / 2; if h[p][3] < h[i][3] { h.swap(i, p); i = p; } else { break; } }
        val = (val - wv) + (lv + rv);
        err = (err - we) + (le + re);
    }
    h.iter().fold(0.0, |s, r| s + r[2])
}

fn quad_batch() -> f64 {
    let mut acc = 0.0;
    for k in 0..1000 {
        let c = 1.0 + 0.01 * k as f64;
        acc += quad(&|x: f64| 1.0 / (1.0 + c * (x * x)) + x.sqrt(), 0.0, 1.0 + k as f64 / 100.0, 1e-10, 200);
    }
    acc
}

fn run_quad(reps: usize) {
    let mut ck = quad_batch();
    let t0 = Instant::now();
    for _ in 0..reps { ck = quad_batch(); }
    let ns = t0.elapsed().as_nanos() as f64;
    emit("quad_1000", ns, reps, ck, 0.0);
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let wl = args.get(1).map(|s| s.as_str()).unwrap_or("pcg_poisson200");
    let reps: usize = args.get(2).and_then(|s| s.parse().ok()).filter(|&r| r > 0).unwrap_or(3);
    match wl {
        "pcg_poisson200" => run_pcg(reps),
        "spmv_1c" => run_spmv("spmv_1c", false, reps),
        "spmv_8c" => run_spmv("spmv_8c", true, reps),
        "vdp_rodas3" => run_vdp(reps),
        "lorenz_rk45" => run_lorenz(reps),
        "spline_100k" => run_spline(reps),
        "quad_1000" => run_quad(reps),
        _ => { eprintln!("unknown workload {}", wl); std::process::exit(2); }
    }
}
