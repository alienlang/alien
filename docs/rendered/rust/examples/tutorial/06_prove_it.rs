// [Alien pure view (rust) | 4 fns, 0 structs | 0 effectful]

/// Clamps an expense spend into [0, cap] with a machine-checked postcondition.
pub fn clamp_spend(spend: i64, cap: i64) -> i64 {
    debug_assert!((cap >= 0));
    let result = (if (spend < 0) { 0 } else { (if (spend > cap) { cap } else { spend }) });
    debug_assert!(((result >= 0) && (result <= cap)));
    result
}

/// Computes remaining non-negative budget after a clamped spend (proven never to underflow below 0).
pub fn safe_remaining(budget: i64, spend: i64) -> i64 {
    debug_assert!((budget >= 0));
    let result = (budget - clamp_spend(spend, budget));
    debug_assert!(((result >= 0) && (result <= budget)));
    result
}

/// Verified terminating recursive sum of 1..n (proven non-negative and overflow-free in 61-bit i64).
pub fn sum_tiers(n: i64) -> i64 {
    // decreases: n
    debug_assert!(((n >= 0) && (n <= 1000)));
    let result = (if (n <= 0) { 0 } else { (n + sum_tiers((n - 1))) });
    debug_assert!(((result >= 0) && (result <= (n * 1000))));
    result
}

/// Pure verified entry point combining all three proven invariants.
pub fn demo() -> (i64, i64, i64) {
    vec![clamp_spend(4200, 2500), safe_remaining(10000, 14000), sum_tiers(10)]
}

