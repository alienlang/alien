;;; tests/touch/a64_parity_kernel.als -- Freestanding AArch64 kernel for the Pure-Alien
;;; parity drivers (c11/test_arm64_struct_vec_parity.aln and str_prefix/str_prefix_a64.aln,
;;; under qemu-aarch64). The drivers hold every case and comparison. This module holds the
;;; static storage, the addresses of the generated vtables, the memory functions the compiler
;;; expects, and the thread entry points the Alien runtime asks for. a64_parity_entry.aln
;;; emits _start, and c11/touch_abi_check.aln checks the touch_abi.aln rows against the headers
;;; with the freestanding flags. An int argument leaves the upper register half undefined, so
;;; every leaf that uses one masks it first.

;; Two 64 KiB arenas, then spaces[0..3] storage and a forged one. The buffer extents and the
;; strides in the tables below are the literals the drivers compare with touch_abi.aln, so a
;; larger record in the headers with an updated table still fails in the driver rather than
;; overrunning the next buffer.
(static-buf mem-a 65536)
(static-buf mem-b 65536)
(static-buf space-1 512)
(static-buf space-2 512)
(static-buf space-3 512)
(static-buf bad-space 512)
(static-buf ctxs 240)
(static-buf arenas 192)
(static-buf words 64)

;; Address tables, because a leaf can't name the address of its own static buffer. A table
;; read traps outside the table, where the C kernel read or wrote out of bounds.
(const-ptr-table mem-tab ((static-addr mem-a) (static-addr mem-b) (static-addr space-1)
                          (static-addr space-2) (static-addr space-3) (static-addr bad-space)))
(const-ptr-table ctx-tab ((static-addr ctxs) (static-addr ctxs 120)))
(const-ptr-table arena-tab ((static-addr arenas) (static-addr arenas 32) (static-addr arenas 64)
                            (static-addr arenas 96) (static-addr arenas 128) (static-addr arenas 160)))
(const-ptr-table word-tab ((static-addr words)))

(extern-data vt-a64 "adv_a64_vtable")
(extern-data vt-c11 "adv_c11_vtable")

;; Storage the drivers ask for by index: memory areas, contexts, arenas (the two working ones,
;; then spaces[0..3]) and the out-parameter words.
(def am_parity_mem ((i i64)) -> c-ptr (return (table-ref mem-tab (bit-and i 0xffffffff))))
(def am_parity_ctx ((i i64)) -> c-ptr (return (table-ref ctx-tab (bit-and i 0xffffffff))))
(def am_parity_arena ((i i64)) -> c-ptr (return (table-ref arena-tab (bit-and i 0xffffffff))))
(def am_parity_words () -> c-ptr (return (table-ref word-tab 0)))

;; The two vtables under test: 0 is the direct ARM64 module, anything else the C11 module.
(def am_parity_vtable ((i i64)) -> c-ptr
  (return (if (= (bit-and i 0xffffffff) 0) (extern-addr vt-a64) (extern-addr vt-c11))))

;; Buffer extents for the two record arrays, read from the declarations themselves. The
;; drivers compare them with 2 and 6 times the touch_abi sizes, so a record that grows with
;; an updated table fails there too, even when the table strides below are updated with it.
(def am_parity_ctx_bytes () -> i64 (return (len ctxs)))
(def am_parity_arena_bytes () -> i64 (return (len arenas)))

;; void *memcpy(void *, const void *, size_t): forward, for disjoint ranges.
(def memcpy ((dst (ptr u8 mut)) (src (ptr u8)) (n usize)) -> c-ptr
  (let ((i i64 0))
    (while (u< i n)
      (ptr-put-u8! dst i (ptr-load-u8 src i))
      (set! i (+ i 1))))
  (return (ptr-addr dst)))

;; void *memmove(void *, const void *, size_t): the direction follows the addresses, so
;; overlapping ranges keep their bytes either way.
(def memmove ((dst (ptr u8 mut)) (src (ptr u8)) (n usize)) -> c-ptr
  (if (u< (ptr-addr dst) (ptr-addr src)) (return (call-leaf memcpy dst src n)))
  (let ((i i64 n))
    (while (!= i 0)
      (set! i (- i 1))
      (ptr-put-u8! dst i (ptr-load-u8 src i))))
  (return (ptr-addr dst)))

;; void *memset(void *, int, size_t): repeat the low byte, negative inputs included.
(def memset ((dst (ptr u8 mut)) (v i64) (n usize)) -> c-ptr
  (let ((i i64 0) (b i64 (bit-and v 255)))
    (while (u< i n)
      (ptr-put-u8! dst i b)
      (set! i (+ i 1))))
  (return (ptr-addr dst)))

;; One thread and no libc. ENOSYS (38) makes the Alien runtime derive the stack limit itself
;; rather than trust an invented stack base, as the ml_mobile harness found.
(def pthread_self () -> i64 (return 1))
(def pthread_getattr_np ((t0 i64) (attr c-ptr)) -> i64 (return 38))
(def pthread_attr_getstack ((attr c-ptr) (addr c-ptr) (size c-ptr)) -> i64
  (return (if (or (= addr 0) (= size 0)) 22 38)))
(def pthread_attr_destroy ((attr c-ptr)) -> i64 (return 0))
