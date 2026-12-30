;;; Only macOS uses libproc's RUSAGE_INFO_V4 (flavor 4; fits in the Mach scratch buffer).
(extern-c pid () -> i32 "getpid")
(extern-c pid-rusage ((pid i32) (flavor i32) (info c-ptr)) -> i32 "proc_pid_rusage")

;; Replace the Mach current charge and merge the lifetime peak if libproc can sample this process.
(def- rusage-v4 ((info (slice u8 mut))) -> i32
  (return (pid-rusage (pid) 4 info)))

;; Native macOS never reports itself as an iOS app running on a Mac.
(def ampk_apple_is_ios_on_mac () -> i32 (return 0))
