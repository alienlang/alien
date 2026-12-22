//! examples/tutorial/06_prove_it.aln -- Lesson 6: Zero-install formal verification (--verify-native)
//! Run:    build/alien --strict-types --caps none --file examples/tutorial/06_prove_it.aln --run demo
//! Verify: build/alien --verify-native --caps none --file examples/tutorial/06_prove_it.aln

/// Clamps an expense spend into [0, cap] with a machine-checked postcondition.
pub fn `clamp-spend`(spend: i64, cap: i64) -> i64 {
  requires(cap >= 0);
  ensures(result >= 0 && result <= cap);
  cond {
    spend < 0 => 0,
    spend > cap => cap,
    t => spend,
  }
}

/// Computes remaining non-negative budget after a clamped spend (proven never to underflow below 0).
pub fn `safe-remaining`(budget: i64, spend: i64) -> i64 {
  requires(budget >= 0);
  ensures(result >= 0 && result <= budget);
  budget - `clamp-spend`(spend, budget)
}

/// Verified terminating recursive sum of 1..n (proven non-negative and overflow-free in 61-bit i64).
pub fn `sum-tiers`(n: i64) -> i64 {
  requires(n >= 0 && n <= 1000);
  ensures(result >= 0 && result <= n * 1000);
  decreases(n);
  if n <= 0 { 0 } else { n + `sum-tiers`(n - 1) }
}

/// Pure verified entry point combining all three proven invariants.
pub fn demo() -> (i64, i64, i64) {
  [`clamp-spend`(4200, 2500), `safe-remaining`(10000, 14000), `sum-tiers`(10)]
}
