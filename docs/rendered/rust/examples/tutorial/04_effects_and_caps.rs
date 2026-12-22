// [Alien pure view (rust) | 3 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored

/// Pure core module: declares zero effects, so the whole file compiles under --caps none.
pub mod ledger {
    pub mod core {
        // export: apply-tax, net-budget

        /// Applies an integer percentage tax rate (e.g. 8 for 8%) purely without any I/O.
        pub fn apply_tax(cents: i64, rate_pct: i64) -> i64 {
            (cents + al_div((cents * rate_pct), 100))
        }

        /// Computes remaining budget after taxed spend.
        pub fn net_budget(budget_cents: i64, spend_cents: i64, rate_pct: i64) -> i64 {
            (budget_cents - apply_tax(spend_cents, rate_pct))
        }

    }
}

use crate::ledger::core as core;

/// Pure entry point: compiles and runs under --caps none (zero filesystem, network, or stdout authority).
pub fn main() -> i64 {
    core::net_budget(50000, 12000, 8)
}

