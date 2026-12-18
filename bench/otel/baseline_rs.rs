// bench/otel/baseline_rs.rs -- Optional Rust OpenTelemetry benchmark baseline (compiled when rustc is installed)
// Auto-skipped with `[SKIP] rust: rustc not found` by bench/otel/run_bench.aln when rustc is absent.

use std::env;
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::Instant;

static PROVIDER_STATE: AtomicU64 = AtomicU64::new(0);

fn cmd_w1(iters: i64) {
    let t0 = Instant::now();
    let mut acc: i64 = 17;
    for i in 0..iters {
        acc = ((acc.wrapping_mul(1103515245).wrapping_add(12345)) ^ i) & 536870911;
    }
    let dt = t0.elapsed().as_nanos().max(1);
    println!("RESULT workload=w1_disabled iters={} elapsed_ns={} checksum={}", iters, dt, acc);
}

fn cmd_w2a(iters: i64) {
    PROVIDER_STATE.store(0, Ordering::Release);
    let mut acc: i64 = 0;
    let t0 = Instant::now();
    for _ in 0..iters {
        if PROVIDER_STATE.load(Ordering::Acquire) == 0 {
            acc += 1;
        }
    }
    let dt = t0.elapsed().as_nanos().max(1);
    println!("RESULT workload=w2a iters={} elapsed_ns={} checksum={}", iters, dt, acc);
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let cmd = args.get(1).map(|s| s.as_str()).unwrap_or("w1");
    let iters: i64 = args.get(2).and_then(|s| s.parse().ok()).unwrap_or(50_000_000);
    match cmd {
        "w1" => cmd_w1(iters),
        "w2a" => cmd_w2a(iters),
        _ => {
            eprintln!("baseline_rs: unsupported subcommand {}", cmd);
            std::process::exit(2);
        }
    }
}
