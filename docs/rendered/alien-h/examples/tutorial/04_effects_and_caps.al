//! examples/tutorial/04_effects_and_caps.aln -- Lesson 4: Explicit effects & zero ambient authority
//! Pure run:    build/alien --strict-types --caps none --file examples/tutorial/04_effects_and_caps.aln --run main
//! Contrast:    build/alien --strict-types --caps none --file examples/tutorial/01_hello_ledger.aln --run xa-cli-main
//!              (rejected at compile time because Lesson 1's xa-cli-main declares !io)

/// Pure core module: declares zero effects, so the whole file compiles under --caps none.
module ledger.core {
  export { `apply-tax`, `net-budget` };


  /// Applies an integer percentage tax rate (e.g. 8 for 8%) purely without any I/O.
  pub fn `apply-tax`(cents: i64, `rate-pct`: i64) -> i64 { cents + cents * `rate-pct` / 100 }


  /// Computes remaining budget after taxed spend.
  pub fn `net-budget`(`budget-cents`: i64, `spend-cents`: i64, `rate-pct`: i64) -> i64 { `budget-cents` - `apply-tax`(`spend-cents`, `rate-pct`) }
}

import ledger.core as core;

/// Pure entry point: compiles and runs under --caps none (zero filesystem, network, or stdout authority).
pub fn main() -> i64 { `core/net-budget`(50000, 12000, 8) }
