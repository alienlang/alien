//! examples/tutorial/03_types_and_result.aln -- Lesson 3: --strict-types & pure Result error handling
//! Run: build/alien --strict-types --lib-dir lib --file examples/tutorial/03_types_and_result.aln --run main

import result as res;

/// Parsed expense entry validated from raw input fields.
struct entry { tag: str, cents: i64 }

/// Validates a non-empty tag, returning Ok or a descriptive Err without throwing exceptions.
pub fn `validate-tag`(tag: str) -> res::result<str, str> {
  if `=`(len(tag), 0) { res::err("empty category tag") } else { res::ok(tag) }
}

/// Validates that an expense amount is strictly positive and within the $10,000 single-item cap.
pub fn `validate-cents`(cents: i64) -> res::result<i64, str> {
  cond {
    cents <= 0 => res::err("amount must be positive"),
    cents > 1000000 => res::err("amount exceeds single-item cap"),
    t => res::ok(cents),
  }
}

/// Chains both pure checks via result-and-then, short-circuiting on the first Err.
pub fn `build-entry`(tag: str, cents: i64) -> res::result<entry, str> {
  `res/result-and-then`(`validate-tag`(tag), |`clean-tag`: str| -> res::result<entry, str> {
    `res/result-map`(`validate-cents`(cents), |`clean-cents`: i64| -> entry { `make-entry`(`clean-tag`, `clean-cents`) })
  })
}

/// Formats a Result into a human-readable status line using explicit Ok/Err accessors.
pub fn `describe-outcome`(r: res::result<entry, str>) -> str {
  if `res/ok-p`(r) {
    let_par { e = `res/ok-val`(r) } { cat("OK: ", `entry-tag`(e), " = ", str(`entry-cents`(e)), "c") }
  } else { cat("ERR: ", `res/err-err`(r)) }
}

/// Exercises valid and invalid inputs under --strict-types with zero exceptions.
pub fn main() -> i64 !io {
  print(`describe-outcome`(`build-entry`("travel", 8900)));
  print(`describe-outcome`(`build-entry`("", 500)));
  print(`describe-outcome`(`build-entry`("food", -50)));
  0
}
