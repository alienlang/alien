;;; What the dual-arch hosts ask of their platform, for x86-64 with glibc. a64_host_rt.als has the freestanding AArch64 half.

(static-i64 ticks 0 :atomic)

;; Not the freestanding runtime, and TLS lookups are not counted here.
(def cabi_is_fs () -> i64 (return 0))
(def cabi_tls_reads () -> i64 (return 0))

;; Count one finished iteration of a worker thread (cabi_mt.aln): the new total.
(def cabi_mt_tick () -> i64 (return (+ (static-atomic-xadd! ticks 1) 1)))

;; Turn a C function pointer into a plain word, so that a host can pass an (ffi-callback ...) on.
(def cabi_fn_word ((fn i64)) -> i64 (return fn))

;; Fill 4 KiB of dead stack with v, so that a library cannot pass by reading what an earlier call left there. Returning one
;; of the words keeps the stores.
(def cabi_scrub ((v i64)) -> i64
  (let ((i i64 0))
    (local-buf b 4096)
    (while (< i 4096) (put-u64! b i v) (set! i (+ i 8)))
    (return (load-u64 b (bit-and v 4088)))))
