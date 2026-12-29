;; Abort unelided Rust no_std bounds checks without a C host or runtime.
;; Checked division by zero always traps: `ud2` (SIGILL) on x86-64 and `brk` (SIGTRAP) on AArch64.
(def panic_abort () -> i64
  (return (sdiv 1 0)))
