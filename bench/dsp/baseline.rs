// bench/dsp/baseline.rs -- Rust (rustc -O) baseline arm for bench/dsp: SOS IIR, direct FIR, FFT overlap-add
// convolution, and polyphase resampling + mel spectrogram (1 thread, or 8 scoped threads for resmel8).
// Usage: baseline_rs <iir|fir|fftconv|resmel|resmel8> <data-dir> <reps>
// Same algorithms and inputs as bench/dsp/baseline.c; prints "RESULT <workload> <median-ms> <checksum>" and writes
// out_rust_<workload>.bin.
use std::time::Instant;

fn read_f64(dir: &str, name: &str) -> Vec<f64> {
    let b = std::fs::read(format!("{}/{}", dir, name)).expect("read input");
    b.chunks_exact(8).map(|c| f64::from_le_bytes([c[0], c[1], c[2], c[3], c[4], c[5], c[6], c[7]])).collect()
}

fn write_f64(dir: &str, name: &str, v: &[f64]) {
    let mut b = Vec::with_capacity(v.len() * 8);
    for x in v { b.extend_from_slice(&x.to_le_bytes()); }
    std::fs::write(format!("{}/{}", dir, name), b).expect("write output");
}

fn sosfilt(sos: &[f64], x: &[f64]) -> Vec<f64> {
    let mut y = x.to_vec();
    for s in sos.chunks_exact(6) {
        let (b0, b1, b2, a1, a2) = (s[0], s[1], s[2], s[4], s[5]);
        let (mut z1, mut z2) = (0.0f64, 0.0f64);
        for v in y.iter_mut() {
            let xi = *v;
            let yi = b0 * xi + z1;
            z1 = b1 * xi - a1 * yi + z2;
            z2 = b2 * xi - a2 * yi;
            *v = yi;
        }
    }
    y
}

// sum h[k] * x[j - k] for k in [k0, k1) with four accumulators (exp.dsp's summation order).
#[inline]
fn dot4(h: &[f64], x: &[f64], j: i64, k0: i64, k1: i64) -> f64 {
    let cnt = k1 - k0;
    if cnt <= 0 { return 0.0; }
    let k4 = k0 + (cnt - (cnt & 3));
    let (mut s0, mut s1, mut s2, mut s3) = (0.0f64, 0.0f64, 0.0f64, 0.0f64);
    let mut k = k0;
    while k < k4 {
        let (ku, jk) = (k as usize, (j - k) as usize);
        s0 += h[ku] * x[jk];
        s1 += h[ku + 1] * x[jk - 1];
        s2 += h[ku + 2] * x[jk - 2];
        s3 += h[ku + 3] * x[jk - 3];
        k += 4;
    }
    while k < k1 { s0 += h[k as usize] * x[(j - k) as usize]; k += 1; }
    (s0 + s1) + (s2 + s3)
}

fn fir_filter(h: &[f64], x: &[f64]) -> Vec<f64> {
    let nt = h.len();
    (0..x.len()).map(|j| dot4(h, x, j as i64, 0, if j + 1 < nt { (j + 1) as i64 } else { nt as i64 })).collect()
}

struct Fft { n: usize, wr: Vec<f64>, wi: Vec<f64>, rev: Vec<usize> }

impl Fft {
    fn new(n: usize) -> Fft {
        let pi = std::f64::consts::PI;
        let wr = (0..n / 2).map(|k| (-2.0 * pi * k as f64 / n as f64).cos()).collect();
        let wi = (0..n / 2).map(|k| (-2.0 * pi * k as f64 / n as f64).sin()).collect();
        let bits = n.trailing_zeros();
        let rev = (0..n).map(|i| if bits == 0 { 0 } else { i.reverse_bits() >> (usize::BITS - bits) }).collect();
        Fft { n, wr, wi, rev }
    }
    fn exec(&self, re: &mut [f64], im: &mut [f64]) {
        let n = self.n;
        for i in 0..n {
            let r = self.rev[i];
            if r > i { re.swap(i, r); im.swap(i, r); }
        }
        let mut len = 2;
        while len <= n {
            let half = len >> 1;
            let step = n / len;
            let mut i = 0;
            while i < n {
                for k in 0..half {
                    let (wr, wi) = (self.wr[k * step], self.wi[k * step]);
                    let (a, b) = (i + k, i + k + half);
                    let tr = re[b] * wr - im[b] * wi;
                    let ti = re[b] * wi + im[b] * wr;
                    re[b] = re[a] - tr; im[b] = im[a] - ti;
                    re[a] += tr; im[a] += ti;
                }
                i += len;
            }
            len <<= 1;
        }
    }
}

struct Rfft { n: usize, half: Fft, cr: Vec<f64>, ci: Vec<f64>, zr: Vec<f64>, zi: Vec<f64> }

impl Rfft {
    fn new(n: usize) -> Rfft {
        let pi = std::f64::consts::PI;
        Rfft {
            n,
            half: Fft::new(n / 2),
            cr: (0..=n / 2).map(|k| (-2.0 * pi * k as f64 / n as f64).cos()).collect(),
            ci: (0..=n / 2).map(|k| (-2.0 * pi * k as f64 / n as f64).sin()).collect(),
            zr: vec![0.0; n / 2],
            zi: vec![0.0; n / 2],
        }
    }
    fn forward(&mut self, x: &[f64], or: &mut [f64], oi: &mut [f64]) {
        let m = self.n / 2;
        for k in 0..m { self.zr[k] = x[2 * k]; self.zi[k] = x[2 * k + 1]; }
        self.half.exec(&mut self.zr, &mut self.zi);
        or[0] = self.zr[0] + self.zi[0]; oi[0] = 0.0;
        or[m] = self.zr[0] - self.zi[0]; oi[m] = 0.0;
        for k in 1..m {
            let (ar, ai, br, bi) = (self.zr[k], self.zi[k], self.zr[m - k], -self.zi[m - k]);
            let (er, ei) = (0.5 * (ar + br), 0.5 * (ai + bi));
            let (odr, odi) = (0.5 * (ai - bi), -0.5 * (ar - br));
            let (wr, wi) = (self.cr[k], self.ci[k]);
            or[k] = er + wr * odr - wi * odi;
            oi[k] = ei + wr * odi + wi * odr;
        }
    }
    fn inverse(&mut self, sr: &[f64], si: &[f64], x: &mut [f64]) {
        let m = self.n / 2;
        for k in 0..m {
            let (ar, ai, br, bi) = (sr[k], si[k], sr[m - k], -si[m - k]);
            let (er, ei) = (0.5 * (ar + br), 0.5 * (ai + bi));
            let (dr, di) = (0.5 * (ar - br), 0.5 * (ai - bi));
            let (wr, wi) = (self.cr[k], -self.ci[k]);
            let (odr, odi) = (dr * wr - di * wi, dr * wi + di * wr);
            self.zr[k] = er - odi;
            self.zi[k] = -(ei + odr);
        }
        self.half.exec(&mut self.zr, &mut self.zi);
        let s = 1.0 / m as f64;
        for k in 0..m { x[2 * k] = self.zr[k] * s; x[2 * k + 1] = -self.zi[k] * s; }
    }
}

fn fft_convolve(x: &[f64], h: &[f64]) -> Vec<f64> {
    let (n, k) = (x.len(), h.len());
    let mut m = 1;
    while m < 4 * k { m <<= 1; }
    let (l, total) = (m - k + 1, n + k - 1);
    let mut p = Rfft::new(m);
    let mut buf = vec![0.0; m];
    let (mut hr, mut hi) = (vec![0.0; m / 2 + 1], vec![0.0; m / 2 + 1]);
    let (mut xr, mut xi) = (vec![0.0; m / 2 + 1], vec![0.0; m / 2 + 1]);
    let mut yb = vec![0.0; m];
    buf[..k].copy_from_slice(h);
    p.forward(&buf, &mut hr, &mut hi);
    let mut y = vec![0.0; total];
    let mut start = 0;
    while start < n {
        let cnt = if start + l < n { l } else { n - start };
        buf.iter_mut().for_each(|v| *v = 0.0);
        buf[..cnt].copy_from_slice(&x[start..start + cnt]);
        p.forward(&buf, &mut xr, &mut xi);
        for b in 0..=m / 2 {
            let r = xr[b] * hr[b] - xi[b] * hi[b];
            let i = xr[b] * hi[b] + xi[b] * hr[b];
            xr[b] = r; xi[b] = i;
        }
        p.inverse(&xr, &xi, &mut yb);
        let keep = if start + m < total { m } else { total - start };
        for i in 0..keep { y[start + i] += yb[i]; }
        start += l;
    }
    y
}

struct ResMel { up: usize, down: usize, pre: usize, n_out: usize, nm: usize }

fn resample(x: &[f64], ph: &[Vec<f64>], r: &ResMel, k0: usize, out: &mut [f64]) {
    for (o, v) in out.iter_mut().enumerate() {
        let q = (k0 + o + r.pre) * r.down;
        let ip = (q / r.up) as i64;
        let p = &ph[q % r.up];
        let n_in = x.len() as i64;
        let t0 = if ip >= n_in { ip - n_in + 1 } else { 0 };
        let tn = std::cmp::min(ip + 1, p.len() as i64);
        *v = dot4(p, x, ip, t0, tn);
    }
}

fn mel_frames(sig: &[f64], win: &[f64], fb: &[f64], spans: &[(usize, usize)], nm: usize, f0: usize, out: &mut [f64]) {
    let nfft = win.len();
    let nb = nfft / 2 + 1;
    let mut p = Rfft::new(nfft);
    let (mut seg, mut sr, mut si, mut pw) = (vec![0.0; nfft], vec![0.0; nb], vec![0.0; nb], vec![0.0; nb]);
    for (fi, row) in out.chunks_exact_mut(nm).enumerate() {
        let s = &sig[(f0 + fi) * 512..];
        for i in 0..nfft { seg[i] = s[i] * win[i]; }
        p.forward(&seg, &mut sr, &mut si);
        for b in 0..nb { pw[b] = sr[b] * sr[b] + si[b] * si[b]; }
        for (m, v) in row.iter_mut().enumerate() {
            let w = &fb[m * nb..];
            let (lo, hi) = spans[m];
            let mut acc = 0.0;
            for b in lo..hi { acc += w[b] * pw[b]; }
            *v = acc;
        }
    }
}

fn resmel(x: &[f64], hp: &[f64], win: &[f64], fb: &[f64], r: &ResMel, threads: usize) -> Vec<f64> {
    let ph: Vec<Vec<f64>> = (0..r.up).map(|p| (p..hp.len()).step_by(r.up).map(|i| hp[i]).collect()).collect();
    let mut y = vec![0.0; r.n_out];
    std::thread::scope(|sc| {
        let mut rest: &mut [f64] = &mut y;
        let mut k0 = 0;
        for t in 0..threads {
            let k1 = r.n_out * (t + 1) / threads;
            let (chunk, tail) = rest.split_at_mut(k1 - k0);
            rest = tail;
            let ph = &ph;
            let start = k0;
            sc.spawn(move || resample(x, ph, r, start, chunk));
            k0 = k1;
        }
    });
    let nfft = win.len();
    let (pad, nb) = (nfft / 2, nfft / 2 + 1);
    let mut sig = vec![0.0; r.n_out + 2 * pad];
    sig[pad..pad + r.n_out].copy_from_slice(&y);
    let frames = 1 + (sig.len() - nfft) / 512;
    let spans: Vec<(usize, usize)> = (0..r.nm).map(|m| {
        let row = &fb[m * nb..(m + 1) * nb];
        let lo = row.iter().position(|&v| v != 0.0).unwrap_or(nb);
        let hi = row.iter().rposition(|&v| v != 0.0).map(|z| z + 1).unwrap_or(lo).max(lo);
        (lo, hi)
    }).collect();
    let mut out = vec![0.0; frames * r.nm];
    std::thread::scope(|sc| {
        let mut rest: &mut [f64] = &mut out;
        let mut f0 = 0;
        for t in 0..threads {
            let f1 = frames * (t + 1) / threads;
            let (chunk, tail) = rest.split_at_mut((f1 - f0) * r.nm);
            rest = tail;
            let (sig, spans) = (&sig, &spans);
            let start = f0;
            sc.spawn(move || mel_frames(sig, win, fb, spans, r.nm, start, chunk));
            f0 = f1;
        }
    });
    out
}

fn main() {
    let a: Vec<String> = std::env::args().collect();
    if a.len() < 4 { eprintln!("usage: baseline_rs <workload> <dir> <reps>"); std::process::exit(2); }
    let (wl, dir) = (a[1].as_str(), a[2].as_str());
    let reps: usize = a[3].parse().unwrap_or(1).max(1);
    let (x, sos, fir, ir) = (read_f64(dir, "x.bin"), read_f64(dir, "sos.bin"), read_f64(dir, "fir.bin"), read_f64(dir, "ir.bin"));
    let (hp, win, fb, par) = (read_f64(dir, "hq.bin"), read_f64(dir, "win.bin"), read_f64(dir, "melfb.bin"), read_f64(dir, "params.bin"));
    let r = ResMel { up: par[0] as usize, down: par[1] as usize, pre: par[2] as usize, n_out: par[3] as usize, nm: par[4] as usize };
    let mut times = Vec::new();
    let mut out = Vec::new();
    for rep in 0..=reps {
        let t0 = Instant::now();
        out = match wl {
            "iir" => sosfilt(&sos, &x),
            "fir" => fir_filter(&fir, &x),
            "fftconv" => fft_convolve(&x, &ir),
            "resmel" => resmel(&x, &hp, &win, &fb, &r, 1),
            "resmel8" => resmel(&x, &hp, &win, &fb, &r, 8),
            _ => { eprintln!("unknown workload {}", wl); std::process::exit(2); }
        };
        if rep > 0 { times.push(t0.elapsed().as_secs_f64() * 1e3); }
    }
    times.sort_by(|p, q| p.partial_cmp(q).unwrap());
    let sum: f64 = out.iter().sum();
    write_f64(dir, &format!("out_rust_{}.bin", wl), &out);
    println!("RESULT {} {:.3} {:e}", wl, times[times.len() / 2], sum);
}
