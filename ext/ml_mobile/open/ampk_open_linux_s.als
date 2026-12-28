;;; Linux and Android services of ampk_open_host_s.als.
(extern-data lock "pthread_mutex_lock")
(extern-data unlock "pthread_mutex_unlock")
(extern-data conf "sysconf")

;; 0 and 1 lock and unlock a zeroed 64-byte mutex, and 2 is sysconf, whose name 75 is the smallest thread stack. On
;; Android it is another, smaller limit. That is harmless: every worker has at least 64 KiB, more than the 16384 bytes
;; that Bionic requires of a thread stack. 3 to 5 are O_CLOEXEC | O_NONBLOCK, F_DUPFD_CLOEXEC and
;; MAP_PRIVATE | MAP_ANONYMOUS.
(def ampk_open_os ((i i64)) -> i64
  (return
    (cond ((= i 0) (extern-addr lock)) ((= i 1) (extern-addr unlock)) ((= i 2) (extern-addr conf))
          ((= i 3) 526336) ((= i 4) 1030) ((= i 5) 34) (t 0))))

;; The size of a regular file from its struct stat, or -1 for any other file. st_mode is at 16 in the 128 bytes that the
;; kernel writes on AArch64 and at 24 in the 144 bytes of x86-64, which overwrite the -1 that the caller left at 136.
(def ampk_open_file_size ((st (slice u8))) -> i64
  (if (< (len st) 160) (return -1))
  (let ((mode i64 (load-u32 st (if (= (load-u64 st 136) -1) 16 24))))
    (return (if (= (bit-and mode 61440) 32768) (load-u64 st 48) -1))))
