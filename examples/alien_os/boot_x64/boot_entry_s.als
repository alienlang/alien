;; Enter the fixed RX probe with a one-past-page RSP, IF and IOPL clear, and all GPRs scrubbed.
;; Fault retirement restores the shell stack saved by enter_probe, never this IRETQ frame.
(def boot_probe_enter () -> i64
  (x64-iretq-enter! 0x40000000 0x33 2 0x40001000 0x2b))

;; Both entry paths have already cleared DF and AC. CLAC is legal only on SMAP CPUs.
(def boot_entry_clac () -> i64
  (if (!= (bit-and (x64-rdcr4) 0x200000) 0) (x64-clac))
  (return 0))
