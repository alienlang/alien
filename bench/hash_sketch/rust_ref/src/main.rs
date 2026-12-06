use sha2::{Digest, Sha256};
use std::{env, fs, time::Instant};
use twox_hash::{XxHash32, XxHash64};

const HALF: u64 = 500_000;

#[derive(Clone, Copy)]
enum Kind {
    Bloom,
    Cms,
    Hll,
}

fn murmur(key: u64) -> u64 {
    const M: u64 = 0xc6a4a7935bd1e995;
    let k = key.wrapping_mul(M);
    let k = (k ^ (k >> 47)).wrapping_mul(M);
    let h = (2026 ^ 8u64.wrapping_mul(M) ^ k).wrapping_mul(M);
    let h = (h ^ (h >> 47)).wrapping_mul(M);
    h ^ (h >> 47)
}

fn visit(kind: Kind, v: &mut [u32], hash: u64, add: bool) -> u32 {
    let (mut lo, step) = (hash as u32, ((hash >> 32) as u32) | 1);
    match kind {
        Kind::Bloom => {
            const M: u32 = 9_585_088;
            let (mut i, step) = (lo % M, step % M);
            for _ in 0..7 {
                let cell = &mut v[(i >> 5) as usize];
                let mask = 1 << (i & 31);
                if add { *cell |= mask; } else if *cell & mask == 0 { return 0; }
                i += step;
                if i >= M { i -= M; }
            }
            1
        }
        Kind::Cms => {
            let mut least = u32::MAX;
            for r in 0..3 {
                let x = (lo ^ (lo >> 16)).wrapping_mul(2246822507);
                let x = (x ^ (x >> 13)).wrapping_mul(3266489909);
                let j = ((u64::from(x ^ (x >> 16)) * 272) >> 32) as usize;
                if add { v[r * 272 + j] += 1; } else { least = least.min(v[r * 272 + j]); }
                lo = lo.wrapping_add(step);
            }
            least
        }
        Kind::Hll => {
            let j = (hash >> 50) as usize;
            let rank = ((hash << 14) | (1 << 13)).leading_zeros() + 1;
            v[j] = v[j].max(rank);
            0
        }
    }
}

fn sketch(kind: Kind) -> (Vec<u8>, u128) {
    let (cells, width) = match kind { Kind::Bloom => (299534, 4), Kind::Cms => (816, 8), Kind::Hll => (1 << 14, 1) };
    let start = Instant::now();
    let (mut a, mut b) = (vec![0; cells], vec![0; cells]);
    for key in 0..2 * HALF { visit(kind, if key < HALF { &mut a } else { &mut b }, murmur(key), true); }
    for (x, y) in a.iter_mut().zip(b) {
        *x = match kind { Kind::Bloom => *x | y, Kind::Cms => *x + y, Kind::Hll => (*x).max(y) };
    }
    let total = if let Kind::Hll = kind {
        let sum: f64 = a.iter().map(|&r| 1.0 / ((1u64 << r) as f64)).sum();
        let m = cells as f64;
        ((0.7213 / (1.0 + 1.079 / m)) * (m * m) / sum) as u64
    } else {
        (HALF..3 * HALF).map(|key| u64::from(visit(kind, &mut a, murmur(key), false))).sum()
    };
    let ns = start.elapsed().as_nanos();
    let mut out = Vec::with_capacity(cells * width + 8);
    for x in a { out.extend_from_slice(&u64::from(x).to_le_bytes()[..width]); }
    out.extend_from_slice(&total.to_le_bytes());
    (out, ns)
}

fn main() {
    let args: Vec<_> = env::args().collect();
    let (out, ns) = match args[1].as_str() {
        "bloom" => sketch(Kind::Bloom),
        "cms" => sketch(Kind::Cms),
        "hll" => sketch(Kind::Hll),
        work => {
            let s = fs::read(&args[2]).unwrap();
            let start = Instant::now();
            let h = match work {
                "xxh32" => XxHash32::oneshot(0, &s).to_le_bytes().to_vec(),
                "xxh64" => XxHash64::oneshot(0, &s).to_le_bytes().to_vec(),
                "sha256" => Sha256::digest(s).to_vec(),
                _ => panic!("unknown hash workload"),
            };
            (h, start.elapsed().as_nanos())
        }
    };
    fs::write(&args[3], out).unwrap();
    println!("{ns}");
}
