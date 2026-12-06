//! Native Rust references for the Wasm32 benchmark kernels. The fixture is only used by the Wasm arms.
use std::{env, hint::black_box, time::Instant};

fn mix(mut n: u32) -> u32 {
    let mut x = 17u32;
    while n != 0 {
        x = x.wrapping_add(n).rotate_left(5) ^ n;
        n -= 1;
    }
    x
}

fn memory(words: &mut [u32; 16384], n: u32) -> u32 {
    let n = n as usize;
    assert!(n <= 8192);
    for (i, w) in words[..n].iter_mut().enumerate() {
        let i = i as u32;
        *w = 3 * i ^ (i >> 2);
    }
    words.copy_within(..n, 8192);
    words[8192..8192 + n].iter().copied().fold(0, u32::wrapping_add)
}

fn fib(n: u32) -> u32 {
    if n < 2 {
        n
    } else {
        // Preserve the direct/indirect split measured by the C and Wasm arms.
        let indirect = black_box(fib as fn(u32) -> u32);
        fib(n - 1).wrapping_add(indirect(n - 2))
    }
}

fn decay(mut n: u32) -> u32 {
    let mut x = 0.0f64;
    let mut y = 0.0f32;
    while n != 0 {
        x = (x + f64::from(n)) * 0.5;
        y = (y + (n & 255) as f32) * 0.75;
        n -= 1;
    }
    x.to_bits() as u32 ^ y.to_bits()
}

fn tail(mut n: u32) -> u32 {
    let mut sum = 0u32;
    while n != 0 {
        sum = sum.wrapping_add(n);
        n -= 1;
    }
    sum
}

fn main() {
    let args: Vec<_> = env::args().collect();
    assert_eq!(args.len(), 5);
    let n = args[3].parse::<u32>().unwrap();
    let reps = args[4].parse::<u32>().unwrap();
    assert!(n > 0);
    let mut words = [0; 16384];
    let mut sum = 0u32;
    let start = Instant::now();
    for _ in 0..reps {
        let n = black_box(n);
        let v = match args[1].as_str() {
            "mix" => mix(n),
            "memory" => memory(&mut words, n),
            "fib" => fib(n),
            "float" => decay(n),
            "tail" => tail(n),
            "triple" => n.wrapping_mul(3),
            _ => panic!("unknown kernel"),
        };
        sum = sum.wrapping_add(v);
    }
    println!("{} {}", sum, start.elapsed().as_nanos());
}
