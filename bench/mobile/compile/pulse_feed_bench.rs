// bench/mobile/compile/pulse_feed_bench.rs -- Matched Rust `pulse_feed`
// implementation for docs/EXP-MOBILE.md section 7.2 compile suite.
// Semantically identical to the C11/C++/ObjC/Java/Go/Alien matched baselines.
//
// Build:
//   rustc -O --edition 2021 --crate-type bin \
//       -o pf_rust bench/mobile/compile/pulse_feed_bench.rs

use std::env;
use std::fmt::Write;

struct State {
    bumped: i64,
    filter_on: i32,
    query: String,
}

impl State {
    fn new() -> Self { Self { bumped: 0, filter_on: 1, query: String::new() } }
    fn bump(&mut self) { self.bumped += 1; }
    fn toggle(&mut self, v: bool) { self.filter_on = if v { 1 } else { 0 }; }
    fn set_query(&mut self, q: &str) {
        self.query = if q.len() > 63 { q[..63].to_string() } else { q.to_string() };
    }
    fn row_text(&self, idx: i64) -> String {
        if idx == 0 { format!("Likes: {}", self.bumped) }
        else        { format!("Pulse {}", idx) }
    }
    fn visible_hash(&self) -> u64 {
        let mut h: u64 = 0xcbf29ce484222325;
        let header = format!("Pulse Feed ({} likes)", self.bumped);
        for b in header.as_bytes() { h = (h ^ (*b as u64)).wrapping_mul(0x100000001b3); }
        h = (h ^ (self.filter_on as u64)).wrapping_mul(0x100000001b3);
        for b in self.query.as_bytes() { h = (h ^ (*b as u64)).wrapping_mul(0x100000001b3); }
        for row in 0..16i64 {
            let s = self.row_text(row);
            for b in s.as_bytes() { h = (h ^ (*b as u64)).wrapping_mul(0x100000001b3); }
        }
        h
    }
}

fn main() {
    let frames: i32 = env::args().nth(1).and_then(|s| s.parse().ok()).unwrap_or(200);
    let mut s = State::new();
    let mut q = String::new();
    for t in 0..frames {
        if t % 3 == 0 { s.bump(); }
        else if t % 5 == 0 { s.toggle((t & 1) == 1); }
        else {
            q.clear();
            write!(q, "q{:03}", t).unwrap();
            s.set_query(&q);
        }
    }
    let h = s.visible_hash();
    println!("{{\"impl\":\"rust\",\"frames\":{},\"bumped\":{},\"filter_on\":{},\"visible_hash\":\"{:016x}\"}}",
             frames, s.bumped, s.filter_on, h);
}
