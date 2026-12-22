// [Alien pure view (rust) | 3 fns, 0 structs | 1 effectful]
// Alien semantics helpers used below
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored

/// Formats an integer amount in cents as a readable dollar string (e.g. 1250 -> "$12.50").
pub fn format_cents(cents: i64) -> String {
    let dollars = al_div(cents, 100);
    let rem = al_mod(cents, 100);
    let pad = (if (rem < 10) { "0" } else { "" });
    concat("$", dollars.to_string(), ".", pad, rem.to_string())
}

/// Pure helper computing the total of three expense amounts in cents.
pub fn total_three(a: i64, b: i64, c: i64) -> i64 {
    (a + (b + c))
}

/// Script and native CLI entry point printing our first formatted ledger total.
// !caps: !io
pub fn xa_cli_main() -> i64 {
    let total = total_three(1250, 480, 2305);
    print(concat("Ledger total: ", format_cents(total)));
    0
}

