;;; Wasm32-only linker storage and freestanding C ABI memory routines.

;; Stage and ingress are validated linear-memory addresses, never borrowed stack destinations.
(extern-c read-exact "ampk_read_exact" ((r u32) (off u64) (dst u32) (n u32)) -> i32)
(def ampk_wasm_read_into ((r u32) (off u64) (dst u32) (n u32)) -> i32
  (return (read-exact r off dst n)))

;; Keep the full host staging span below the reusable slab, without an extra grow.
(static-buf stage 8388608 :align 64)

;; The staging address is stable for the lifetime of the instance.
(def ampk_wasm_stage () -> c-ptr
  (return (static-addr stage)))

;; The reusable slab starts on the first page after the linker-owned footprint. The heap-base read stays in
;; this Wasm-only unit, because the portable read planner also compiles for the native Metal host oracle.
(def ampk_wasm_initial_extent () -> u64
  (return (bit-and (+ (wasm-heap-base) 65535) -65536)))

;; Wasm loads and stores accept any byte alignment, so a word view may start one byte into a request.
(def- as-u64 ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))

;; Copy forward in checked 32-byte u64 strides, then finish the byte tail. A stride runs only while all
;; 32 bytes remain, so no load or store crosses the end of either span. All four words load before any
;; store, because an overlapping destination can reach the next word of the source. The word bound restates
;; what a 32-bit length already implies, which lets the compiler drop the per-word index guards.
(def- copy-fwd ((dst (ptr u8 mut)) (src (ptr u8)) (n usize)) -> i64
  (let ((i i64 0))
    (if (>= n 32)
      (let-mv ((d (ptr u64 mut)) (_0 i64)) (call-leaf as-u64 (ptr-addr dst))
        (let-mv ((s (ptr u64 mut)) (_1 i64)) (call-leaf as-u64 (ptr-addr src))
          (let ((k i64 0) (words i64 (shr n 3)))
            (while (and (<= (+ k 4) words) (<= k 536870908))
              (let ((a i64 (ptr-load-u64 s k)) (b i64 (ptr-load-u64 s (+ k 1)))
                    (c i64 (ptr-load-u64 s (+ k 2))) (e i64 (ptr-load-u64 s (+ k 3))))
                (ptr-put-u64! d k a)
                (ptr-put-u64! d (+ k 1) b)
                (ptr-put-u64! d (+ k 2) c)
                (ptr-put-u64! d (+ k 3) e))
              (set! k (+ k 4)))
            (set! i (shl k 3))))))
    (while (< i n)
      (ptr-put-u8! dst i (ptr-load-u8 src i))
      (set! i (+ i 1))))
  (return 0))

;; Older compilers lower bulk memory operations to these calls when they lack bulk-memory, so the routines
;; themselves use no bulk-memory instruction. Empty calls do not inspect either pointer. All four stay weak,
;; as they were in C, so an embedder that brings its own libc wins the link instead of colliding with it.
(def memcpy ((dst (ptr u8 mut)) (src (ptr u8)) (n usize)) -> c-ptr (attrs weak)
  (call-leaf copy-fwd dst src n)
  (return (ptr-addr dst)))

;; Overlap where the destination starts inside the source needs the backward direction. That case is
;; cold (a META prefix on reopen), so it goes byte by byte rather than carrying a second stride loop.
(def memmove ((dst (ptr u8 mut)) (src (ptr u8)) (n usize)) -> c-ptr (attrs weak)
  (let ((d i64 (ptr-addr dst)) (s i64 (ptr-addr src)))
    (if (or (u<= d s) (u>= d (+ s n)))
      (call-leaf copy-fwd dst src n)
      (let ((i i64 n))
        (while (> i 0)
          (set! i (- i 1))
          (ptr-put-u8! dst i (ptr-load-u8 src i))))))
  (return (ptr-addr dst)))

;; The fill byte is the low eight bits of the C int, including for negative values.
(def memset ((dst (ptr u8 mut)) (v i32) (n usize)) -> c-ptr (attrs weak)
  (let ((i i64 0) (b i64 (bit-and v 255)))
    (if (>= n 32)
      (let-mv ((d (ptr u64 mut)) (_0 i64)) (call-leaf as-u64 (ptr-addr dst))
        (let ((k i64 0) (words i64 (shr n 3)) (w i64 (* b 72340172838076673)))
          (while (and (<= (+ k 4) words) (<= k 536870908))
            (ptr-put-u64! d k w)
            (ptr-put-u64! d (+ k 1) w)
            (ptr-put-u64! d (+ k 2) w)
            (ptr-put-u64! d (+ k 3) w)
            (set! k (+ k 4)))
          (set! i (shl k 3)))))
    (while (< i n)
      (ptr-put-u8! dst i b)
      (set! i (+ i 1))))
  (return (ptr-addr dst)))

;; Compare as unsigned bytes, stopping at the first difference.
(def memcmp ((a (ptr u8)) (b (ptr u8)) (n usize)) -> i32 (attrs weak)
  (let ((i i64 0))
    (while (< i n)
      (let ((d i64 (- (ptr-load-u8 a i) (ptr-load-u8 b i))))
        (if (!= d 0) (return d)))
      (set! i (+ i 1))))
  (return 0))
