;;; iOS (including the simulator) uses only Mach counters.
(def- rusage-v4 ((info (slice u8 mut))) -> i32 (return -1))
