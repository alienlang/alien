;;; Physical iOS device services of ampk_open_host_s.als.
(extern-data lock "os_unfair_lock_lock")
(extern-data unlock "os_unfair_lock_unlock")
(extern-data self "mach_host_self")
(extern-data page "host_page_size")
(extern-data stats "host_statistics64")
(extern-data on-mac "ampk_apple_is_ios_on_mac")
(extern-data available "os_proc_available_memory")

;; 0 and 1 lock and unlock a zeroed word. 3 to 5 are O_CLOEXEC | O_NONBLOCK, F_DUPFD_CLOEXEC and MAP_PRIVATE | MAP_ANON.
;; 9 to 11 give the Mach memory statistics. An iOS app on a Mac (7) does not have the process allowance (8).
(def ampk_open_os ((i i64)) -> i64
  (return
    (cond ((= i 0) (extern-addr lock)) ((= i 1) (extern-addr unlock)) ((= i 3) 16777220) ((= i 4) 67) ((= i 5) 4098)
          ((= i 7) (extern-addr on-mac)) ((= i 8) (extern-addr available))
          ((= i 9) (extern-addr self)) ((= i 10) (extern-addr page))
          ((= i 11) (extern-addr stats)) (t 0))))

;; The size of a regular file from its struct stat, or -1 for any other file.
(def ampk_open_file_size ((st (slice u8))) -> i64
  (if (< (len st) 160) (return -1))
  (return (if (= (bit-and (load-u16 st 4) 61440) 32768) (load-u64 st 96) -1)))
