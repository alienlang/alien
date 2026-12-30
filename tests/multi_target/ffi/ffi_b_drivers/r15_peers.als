;;; tests/multi_target/ffi/ffi_b_drivers/r15_peers.als -- Zero-GC C-ABI callbacks, foreign pthread workers,
;;; clock/procfs helpers, and pthread_key_t exhaustion for e2e_mt_harden_r15_test (--verify-ir clean on x86-64 & AArch64).
;;; Calls into the library go through the guard_* entries of asm_guards.aln, which check the callee-saved registers.

(extern-leaf pthread_create "pthread_create" ((th (ptr u64 mut)) (attr c-ptr) (fn u64) (arg i64)) -> i64)
(extern-leaf pthread_key_create "pthread_key_create" ((key c-ptr) (dtor c-ptr)) -> i64)
(extern-leaf pthread_key_delete "pthread_key_delete" ((key i64)) -> i64)
(extern-leaf clock_gettime "clock_gettime" ((clk i64) (ts c-ptr)) -> i64)
(extern-leaf open "open" ((path c-ptr) (flags i64)) -> i64)
(extern-leaf read "read" ((fd i64) (buf c-ptr) (n u64)) -> i64)
(extern-leaf close "close" ((fd i64)) -> i64)
(extern-leaf strlen "strlen" ((s c-ptr)) -> u64)
(extern-leaf strstr "strstr" ((hay c-ptr) (needle c-ptr)) -> u64)
(extern-leaf sut_detach "sut_lib_thread_detach" () -> i64)
(extern-leaf sut_last_error "sut_last_error" () -> c-ptr)
(extern-leaf al_inner "guard_al_inner" ((n i64)) -> i64)
(extern-leaf al_rec "guard_al_rec" ((n i64)) -> i64)
(extern-leaf al_k "guard_al_k" () -> i64)
(extern-leaf al_len_of "guard_al_len_of" ((n i64)) -> i64)
(extern-leaf al_cmp2 "guard_al_cmp2" ((k i64)) -> i64)
(extern-leaf host_round "guard_host_round" ((k i64)) -> i64)
(extern-leaf fire_late "guard_fire_late" () -> i64)

(static-i64 g_m4_calls 0)
(static-i64 g_m4_reent -1)
(static-i64 g_m4_msg 0)
(static-i64 g_mh_fail 0 :atomic)
(static-i64 g_ib_nk 0)
(static-buf g_ib_keys 4400 :align 8)
(static-buf g_reent_lit 16 :align 8)
(static-buf g_status_path 32 :align 8)
(static-buf g_rss_buf 4096 :align 8)

(static-data g_r15_ptrs (array u64 4)
  ((static-addr g_ib_keys) (static-addr g_reent_lit) (static-addr g_status_path) (static-addr g_rss_buf)) :ro)

;; M3 nested C->Alien callbacks.
(def c_cb ((n i64)) -> i64 (return (call-leaf al_inner n)))
(def c_rec ((n i64)) -> i64 (return (call-leaf al_rec n)))

;; M4 reentrant init callback invoked during alien_lib_init(): check "re-entrant" while error buffer is live.
(def c_init_cb () -> i64
  (static-set! g_m4_calls (+ (static-get g_m4_calls) 1))
  (static-set! g_m4_reent (call-leaf al_k))
  ;; "re-entrant\0" = 114 101 45 101 110 116 114 97 110 116 0
  (put-u8! g_reent_lit 0 114)
  (put-u8! g_reent_lit 1 101)
  (put-u8! g_reent_lit 2 45)
  (put-u8! g_reent_lit 3 101)
  (put-u8! g_reent_lit 4 110)
  (put-u8! g_reent_lit 5 116)
  (put-u8! g_reent_lit 6 114)
  (put-u8! g_reent_lit 7 97)
  (put-u8! g_reent_lit 8 110)
  (put-u8! g_reent_lit 9 116)
  (put-u8! g_reent_lit 10 0)
  (let ((ep u64 (call-leaf sut_last_error)))
    (if (and (!= ep 0) (!= (call-leaf strstr ep (at g_r15_ptrs 1)) 0))
      (static-set! g_m4_msg 1)
      (static-set! g_m4_msg 0)))
  (return 7))

(def r15_m4_calls () -> i64 (return (static-get g_m4_calls)))
(def r15_m4_reent () -> i64 (return (static-get g_m4_reent)))
(def r15_m4_msg () -> i64 (return (static-get g_m4_msg)))

;; M7 nested c-str callback while outer c-str scratch buffer is live.
(def c_cstr_cb ((s c-ptr)) -> i64
  (let ((n u64 (call-leaf strlen s)))
    (if (!= (call-leaf al_len_of 16) 16) (return -1000000))
    (if (!= (call-leaf al_cmp2 700) 11) (return -2000000))
    (return n)))

;; Linux CLOCK_THREAD_CPUTIME_ID (3) nanoseconds on the calling host or actor thread.
(static-buf g_ts_main 16 :align 8)
(static-buf g_ts_act 16 :align 8)
(static-data g_ts_ptrs (array u64 2) ((static-addr g_ts_main) (static-addr g_ts_act)) :ro)
(static-i64 g_ts_lock 0 :atomic)

(def c_now_ns () -> i64
  (while (!= (static-atomic-xchg! g_ts_lock 1 :acq-rel) 0)
    (let ((_z i64 0)) (set! _z 0)))
  (put-u64! g_ts_main 0 0)
  (put-u64! g_ts_main 8 0)
  (let ((r i64 (call-leaf clock_gettime 3 (at g_ts_ptrs 0)))
        (sec i64 (load-i64 g_ts_main 0))
        (ns i64 (load-i64 g_ts_main 8))
        (_u i64 (static-atomic-xchg! g_ts_lock 0 :release)))
    (return (if (= r 0) (+ (* sec 1000000000) ns) -1))))

;; Thread-agnostic VmRSS (kB) reader over /proc/self/status for TR host + actor threads.
(static-i64 g_rss_lock 0 :atomic)

(def- parse_vmrss ((n i64)) -> i64
  (let ((i i64 0))
    (while (<= (+ i 6) n)
      ;; "VmRSS:" = 86 109 82 83 83 58
      (if (and (= (load-u8 g_rss_buf i) 86) (= (load-u8 g_rss_buf (+ i 1)) 109)
               (= (load-u8 g_rss_buf (+ i 2)) 82) (= (load-u8 g_rss_buf (+ i 3)) 83)
               (= (load-u8 g_rss_buf (+ i 4)) 83) (= (load-u8 g_rss_buf (+ i 5)) 58))
        (let ((j i64 (+ i 6)) (acc i64 0))
          (while (and (< j n) (or (= (load-u8 g_rss_buf j) 32) (= (load-u8 g_rss_buf j) 9)))
            (set! j (+ j 1)))
          (while (and (< j n) (>= (load-u8 g_rss_buf j) 48) (<= (load-u8 g_rss_buf j) 57))
            (set! acc (+ (* acc 10) (- (load-u8 g_rss_buf j) 48)))
            (set! j (+ j 1)))
          (return acc)))
      (set! i (+ i 1)))
    (return -1)))

(def c_rss_kb () -> i64
  (while (!= (static-atomic-xchg! g_rss_lock 1 :acq-rel) 0)
    (let ((_z i64 0)) (set! _z 0)))
  ;; "/proc/self/status\0" = 47 112 114 111 99 47 115 101 108 102 47 115 116 97 116 117 115 0
  (put-u8! g_status_path 0 47)
  (put-u8! g_status_path 1 112)
  (put-u8! g_status_path 2 114)
  (put-u8! g_status_path 3 111)
  (put-u8! g_status_path 4 99)
  (put-u8! g_status_path 5 47)
  (put-u8! g_status_path 6 115)
  (put-u8! g_status_path 7 101)
  (put-u8! g_status_path 8 108)
  (put-u8! g_status_path 9 102)
  (put-u8! g_status_path 10 47)
  (put-u8! g_status_path 11 115)
  (put-u8! g_status_path 12 116)
  (put-u8! g_status_path 13 97)
  (put-u8! g_status_path 14 116)
  (put-u8! g_status_path 15 117)
  (put-u8! g_status_path 16 115)
  (put-u8! g_status_path 17 0)
  (let ((fd i64 (bit-and (call-leaf open (at g_r15_ptrs 2) 0) 0xffffffff)))
    (if (>= fd 2147483648)
      (let ((_u i64 (static-atomic-xchg! g_rss_lock 0 :release))) (return -1)))
    (let* ((nr i64 (call-leaf read fd (at g_r15_ptrs 3) 4095))
           (_c i64 (call-leaf close fd))
           (lim i64 (if (< nr 0) 0 (if (> nr 4095) 4095 nr)))
           (res i64 (call-leaf parse_vmrss lim))
           (_u i64 (static-atomic-xchg! g_rss_lock 0 :release)))
      (return res))))

;; C1 multi-host foreign pthread worker: 150 rounds of host_round(k), fire_late(), and thread_detach().
(def mh_host_worker ((k i64)) -> c-ptr
  (let ((i i64 0) (want i64 (+ (* 4000 k) 89446)))
    (while (< i 150)
      (if (!= (call-leaf host_round k) want)
        (let ((_f i64 (static-atomic-xadd! g_mh_fail 1)))
          (set! i 150))
        (set! i (+ i 1))))
    (if (!= (call-leaf fire_late) 0)
      (let ((_f i64 (static-atomic-xadd! g_mh_fail 1))) (set! i 0)))
    (if (!= (bit-and (call-leaf sut_detach) 0xffffffff) 0)
      (let ((_f i64 (static-atomic-xadd! g_mh_fail 1))) (set! i 0)))
    (return 0)))

(static-data MhWorkerFn (array u64 1) ((leaf-addr mh_host_worker)) :ro)

;; Spawn one foreign mh_host_worker(k) pthread storing handle at th_out[0].
(def r15_mh_spawn ((th_out (ptr u64 mut)) (k i64)) -> i64
  (return (call-leaf pthread_create th_out 0 (at MhWorkerFn 0) k)))

(def r15_mh_fails () -> i64 (return (static-atomic-load g_mh_fail)))

;; Exhaust up to 1,100 pthread TLS keys before dlopen/init of libib_key.so.
(def r15_exhaust_keys () -> i64
  (let ((nk i64 0) (base u64 (at g_r15_ptrs 0)) (go i64 1))
    (while (and (< nk 1100) (= go 1))
      (if (= (bit-and (call-leaf pthread_key_create (+ base (shl nk 2)) 0) 0xffffffff) 0)
        (set! nk (+ nk 1))
        (set! go 0)))
    (static-set! g_ib_nk nk)
    (return nk)))

;; Release all pthread TLS keys acquired by r15_exhaust_keys.
(def r15_release_keys () -> i64
  (let ((nk i64 (static-get g_ib_nk)) (i i64 0))
    (while (< i nk)
      (let ((_d i64 (call-leaf pthread_key_delete (load-u32 g_ib_keys (shl i 2)))))
        (set! i (+ i 1))))
    (static-set! g_ib_nk 0)
    (return 0)))
