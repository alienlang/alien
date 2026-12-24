//! examples/tutorial/01_hello_ledger.aln -- Lesson 1: First program, pure functions & --render
//! Script: build/alien-run examples/tutorial/01_hello_ledger.aln
//! Native: build/alien --strict-types --file examples/tutorial/01_hello_ledger.aln --run xa-cli-main
//! Render: build/alien-render --lang py examples/tutorial/01_hello_ledger.aln

/// Formats an integer amount in cents as a readable dollar string (e.g. 1250 -> "$12.50").
pub fn `format-cents`(cents: i64) -> str {
  let dollars = cents / 100;
  let rem = cents % 100;
  let pad = if rem < 10 { "0" } else { "" };
  cat("$", str(dollars), ".", pad, str(rem))
}

/// Pure helper computing the total of three expense amounts in cents.
pub fn `total-three`(a: i64, b: i64, c: i64) -> i64 { a + (b + c) }

/// Script and native CLI entry point printing our first formatted ledger total.
pub fn `xa-cli-main`() -> i64 !io {
  let_par { total = `total-three`(1250, 480, 2305) } {
    print(cat("Ledger total: ", `format-cents`(total)));
    0
  }
}
