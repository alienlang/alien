;;; tests/ml/cpu/trace_alloc/trace_alloc.als -- Allocator functions that a test preloads into the ML daemon. They fill every
;;; block that posix_memalign aligns to 64 bytes with 'Z', and write it to the file $M18_TRACE when it is freed. The BF16 fast
;;; path frees exactly one such block per call, its workspace, so the file then holds the worker's own logits.
;;;
;;; Build with build_trace_alloc.aln, which binds libc_free to glibc's own free and errno_location to __errno_location. glibc's
;;; memalign is not replaced.

(extern-leaf libc_free ((p i64)) -> void)
(extern-leaf errno_location () -> i64)
(extern-leaf c_memalign "memalign" ((align i64) (n i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_lock "pthread_mutex_lock" ((m i64)) -> i64)
(extern-leaf c_unlock "pthread_mutex_unlock" ((m i64)) -> i64)
(extern-leaf c_getenv "getenv" ((name i64)) -> i64)
(extern-leaf c_creat "creat" ((path i64) (mode i64)) -> i32)
(extern-leaf c_write "write" ((fd i32) (p i64) (n i64)) -> i64)
(extern-leaf c_close "close" ((fd i32)) -> i64)

;; 4096 rows of an address and a size; address 0 marks a free row. The lock has room for a pthread_mutex_t of glibc, which is
;; at most 48 bytes and unlocked when it is all zeros.
(static-buf blocks 65536 :align 16)
(static-buf lock 64 :align 16)
(const-cstr trace-name "M18_TRACE")
(const-ptr-table addrs ((static-addr lock) (const-addr trace-name)))

;; The int at address p.
(def- int_at ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))

;; Moves the first row of address from to address to and size n. Returns the size it had, or 0 when there is no such row.
(def- swap_block ((from i64) (to i64) (n i64)) -> i64
  (let ((i i64 0) (old i64 0))
    (call-leaf c_lock (table-ref addrs 0))
    (while (and (< i 4096) (!= (load-u64 blocks (* 16 (bit-and i 4095))) from))
      (set! i (+ i 1)))
    (if (< i 4096)
      (let ((row i64 (* 16 (bit-and i 4095))))
        (set! old (load-u64 blocks (+ row 8)))
        (put-u64! blocks row to)
        (put-u64! blocks (+ row 8) n)))
    (call-leaf c_unlock (table-ref addrs 0))
    (return old)))

;; As in POSIX: 0, EINVAL for an alignment that is not a power of two or not a multiple of a pointer, or ENOMEM.
(def posix_memalign ((out (ptr u64 mut)) (align i64) (n i64)) -> i32
  (if (or (u< align 8) (!= (bit-and align (- align 1)) 0)) (return 22))
  (let ((p i64 (call-leaf c_memalign align n)))
    (if (= p 0) (return 12))
    (if (= align 64)
      (progn (call-leaf c_memset p 90 n) (call-leaf swap_block 0 p n)))
    (ptr-put-u64! out 0 p)
    (return 0)))

;; Writes the n bytes at p to the trace file, which is replaced. Without $M18_TRACE nothing is written.
(def- write_trace ((p i64) (n i64)) -> void
  (let ((path i64 (call-leaf c_getenv (table-ref addrs 1))) (at i64 0) (w i64 1))
    (if (= path 0) (return))
    (let ((fd i64 (call-leaf c_creat path 0x180)))
      (if (< fd 0) (return))
      (while (and (u< at n) (> w 0))
        (set! w (call-leaf c_write fd (+ p at) (- n at)))
        (set! at (+ at w)))
      (call-leaf c_close fd))))

;; Frees p, after writing it out if it is one of the blocks above. As in glibc, errno stays as it was, also when the file cannot
;; be written.
(def free ((p i64)) -> void
  (if (!= p 0)
    (let ((n i64 (call-leaf swap_block p 0 0)))
      (if (!= n 0)
        (let-mv ((errno (ptr u32 mut)) (z i64)) (call-leaf int_at (call-leaf errno_location))
          (let ((old i64 (ptr-load-u32 errno z)))
            (call-leaf write_trace p n)
            (ptr-put-u32! errno z old))))))
  (call-leaf libc_free p))
