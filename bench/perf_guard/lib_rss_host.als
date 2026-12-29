;;; bench/perf_guard/lib_rss_host.als -- Host of the rss_jpeg_12mp perf-guard scenario, in Typed Alien-S (Linux). Appended
;;; to lib_trim_host.als, whose /proc readers and lib_trim mode it shares, and linked with lib_rss_mod.aln (same flags).
;;; That module is a frozen workload, so its header still names the C host that this driver replaced.
;;;
;;;   lib_rss_host [jpeg_12mp|lib_trim]
;;;
;;; Decodes a 12 MP JPEG and resizes it to 1000x750 in a persistent library process, and prints
;;; "RESULT rss_jpeg_12mp peak_hwm_kb=<n> mid_rss_kb=<n> idle_rss_kb=<n> private_dirty_kb=<n> check=<n> verify=OK|FAIL".

(extern-leaf make_jpeg "pg_make_12mp_jpeg" ((out i64) (cap i64)) -> i64)
(extern-leaf decode_resize "pg_decode_resize_12mp" ((jpeg i64) (n i64) (w i64) (h i64)) -> i64)
(extern-leaf c_mmap "mmap" ((addr i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64)
(extern-leaf c_fork "fork" () -> i32)
(extern-leaf c_waitpid "waitpid" ((pid i64) (status i64) (options i64)) -> i32)
(extern-leaf c_exit_now "quick_exit" ((status i64)) -> void)

(static-i64 mid_kb -1 :atomic)

;; Called by pg_decode_resize_12mp right after the resize, while its buffers are still live.
(def pg_sample_mid_rss () -> i64
  (let ((kb i64 (call-leaf rss_kb)))
    (static-atomic-store! mid_kb kb)
    (return kb)))

;; Generates the JPEG in a child, so the encoder's own memory never counts, and returns its length or -1. The child and
;; the parent share the block: words 0 and 1 hold the length and the wait status, and the JPEG starts at byte 16.
(def- make_in_child ((block i64)) -> i64
  (let-mv ((words (ptr i64 mut)) (z i64)) (call-leaf as_rec block)
    (let ((pid i64 (call-leaf c_fork)) (cap i64 4194304))
      (if (< pid 0) (return -1))
      (if (= pid 0)
        (progn
          (if (!= (call-leaf lib_init) 0) (call-leaf c_exit_now 10))
          (let ((n i64 (call-leaf make_jpeg (+ block 16) cap)))
            (ptr-put-i64! words 0 n)
            (call-leaf c_exit_now (if (and (> n 0) (<= n cap)) 0 12)))))
      (if (!= (call-leaf c_waitpid pid (+ block 8) 0) pid) (return -1))
      (return (if (= (bit-and (ptr-load-i64 words 1) 0xffffffff) 0) (ptr-load-i64 words 0) -1)))))

;; Decodes the n-byte JPEG at address jpeg, trims, and prints what the process holds. Returns the exit code.
(def- measure ((jpeg i64) (n i64)) -> i64
  (let* ((chk i64 (call-leaf decode_resize jpeg n 1000 750)) (tr i64 (call-leaf lib_thread_trim))
         (hwm i64 (call-leaf peak_kb)) (idle i64 (call-leaf rss_kb)) (dirty i64 (call-leaf dirty_kb))
         (mid i64 (static-atomic-load mid_kb)) (dt i64 (call-leaf lib_thread_detach)) (sd i64 (call-leaf lib_shutdown))
         (ok i64 (if (and (= chk 1695311132) (>= tr 0) (> hwm 0) (> mid 0) (> idle 0) (>= dirty 0)) 1 0))
         (p i64 (call-leaf put_field 0 (bytes "RESULT rss_jpeg_12mp peak_hwm_kb=") hwm))
         (q i64 (call-leaf put_field p (bytes " mid_rss_kb=") mid))
         (r i64 (call-leaf put_field q (bytes " idle_rss_kb=") idle))
         (s i64 (call-leaf put_field r (bytes " private_dirty_kb=") dirty)))
    (return (call-leaf finish s chk ok))))

;; The scenario. The mapping is shared and anonymous, and only the pages that the JPEG fills are ever resident.
(def- run_jpeg_12mp () -> i64
  (let* ((block i64 (call-leaf c_mmap 0 4194320 3 33 -1 0)) (n i64 (if (= block -1) -1 (call-leaf make_in_child block))))
    (if (<= n 0)
      (progn (call-leaf emit 2 (call-leaf put_text 0 (bytes "lib_rss_host: failed to generate 12MP JPEG in child\n"))) (return 1)))
    (if (!= (call-leaf lib_init) 0) (return 1))
    (return (call-leaf measure (+ block 16) n))))

;; The driver.
(def lib_rss_main ((argc i32) (argv (ptr i64))) -> i64
  (if (>= argc 2)
    (if (= (call-leaf mode_is argv (bytes "jpeg_12mp")) 1) (return (call-leaf run_jpeg_12mp))))
  (return (call-leaf lib_trim_main argc argv)))
