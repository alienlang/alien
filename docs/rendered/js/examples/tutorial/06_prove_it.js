// [Alien pure view (js) | 4 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.

/** Clamps an expense spend into [0, cap] with a machine-checked postcondition. */
/** @param {bigint} spend @param {bigint} cap @requires (cap >= 0n) @ensures ((result >= 0n) && (result <= cap)) @returns {bigint} */
function clampSpend(spend, cap) {
  if ((spend < 0n)) {
    return 0n;
  } else if ((spend > cap)) {
    return cap;
  } else {
    return spend;
  }
}

/** Computes remaining non-negative budget after a clamped spend (proven never to underflow below 0). */
/** @param {bigint} budget @param {bigint} spend @requires (budget >= 0n) @ensures ((result >= 0n) && (result <= budget)) @returns {bigint} */
function safeRemaining(budget, spend) {
  return (budget - clampSpend(spend, budget));
}

/** Verified terminating recursive sum of 1..n (proven non-negative and overflow-free in 61-bit i64). */
/** @param {bigint} n @requires ((n >= 0n) && (n <= 1000n)) @ensures ((result >= 0n) && (result <= (n * 1000n))) @returns {bigint} */
function sumTiers(n) {
  // decreases: n
  if ((n <= 0n)) {
    return 0n;
  } else {
    return (n + sumTiers((n - 1n)));
  }
}

/** Pure verified entry point combining all three proven invariants. */
/** @returns {[bigint, bigint, bigint]} */
function demo() {
  return [clampSpend(4200n, 2500n), safeRemaining(10000n, 14000n), sumTiers(10n)];
}

