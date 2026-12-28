;;; The heap of Android 11 and later on arm64: every pointer that malloc and calloc return has the top byte 0xb4, so it is
;;; negative as a signed number. The linker sends the calls of the engine and of the driver here (--wrap). Blocks come
;;; from a zeroed pool that the driver supplies. A tag of 0 gives the same heap without the top byte, for comparison.
;;; tests/game/android_tagged_heap.aln wraps libc for hosted programs; this heap needs no libc and no Alien runtime.

(static-i64 pool 0)      ; address of the pool, or 0 before the first tagged_heap_open
(static-i64 room 0)      ; its size
(static-i64 used 0)      ; bytes given out
(static-i64 tag 0)       ; the top byte of every block address, in place
(static-i64 live 0)      ; blocks given out and not freed
(static-i64 bad_frees 0) ; frees of anything but a live block, null excepted

;; 16-byte block header layout: word 0 holds the requested size, word 1 holds the state magic.
;; Start an empty heap on n zeroed bytes at base, which is 16-byte aligned. The first 256 bytes are the test counters.
(def tagged_heap_open ((base i64) (n i64) (top i64)) -> i64
  (static-set! pool base) (static-set! room n) (static-set! used 256) (static-set! live 0) (static-set! bad_frees 0)
  (static-set! tag (shl top 56))
  (return 0))

;; Blocks that were not freed through the pointer the heap gave out.
(def tagged_heap_live () -> i64 (return (static-get live)))

;; Frees that tagged_free refused.
(def tagged_heap_bad_frees () -> i64 (return (static-get bad_frees)))

;; Typed pointers to two addresses.
(def- bytes-at ((a i64) (b i64)) -> (values (ptr u8 mut) (ptr u8)) (return (values a b)))
(def- word-at ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))

;; malloc. The pool never reuses a block, so this one is zeroed too. The 16 bytes before it hold its size and live magic.
;; A full pool gives null.
(def tagged_malloc ((n i64)) -> i64
  (let ((at i64 (static-get used)) (size i64 (bit-and (+ n 31) -16)))
    (if (or (u> n (static-get room)) (u> size (- (static-get room) at))) (return 0))
    (static-set! used (+ at size))
    (static-set! live (+ (static-get live) 1))
    (let-mv ((head (ptr u64 mut)) (none i64)) (call-leaf word-at (+ (static-get pool) at))
      (ptr-put-u64! head 0 n)
      (ptr-put-u64! head 1 0x414c495645424c4b))
    (return (bit-or (+ (+ (static-get pool) at) 16) (static-get tag)))))

;; calloc.
(def tagged_calloc ((n i64) (size i64)) -> i64
  (if (!= (umulh n size) 0) (return 0))
  (return (call-leaf tagged_malloc (* n size))))

;; free. The start of a block that is live, tag included, ends the block. A newest block of 0 bytes starts at the end of the
;; used pool. Null is ignored. Any other address (freed, unaligned, without its tag, inside a block, or from the stack or
;; another heap) leaves live as it was, counts in bad_frees and returns -1, so it cannot hide a leak.
(def tagged_free ((p i64)) -> i64
  (if (= p 0) (return 0))
  (let* ((raw i64 (bit-xor p (static-get tag))) (off i64 (- raw (static-get pool))))
    (if (and (u>= off 272) (u<= off (static-get used)) (= (bit-and off 15) 0))
      (let-mv ((head (ptr u64 mut)) (none i64)) (call-leaf word-at (- raw 16))
        (if (= (ptr-load-u64 head 1) 0x414c495645424c4b)
          (progn
            (ptr-put-u64! head 1 0x4652454544424c4b)
            (static-set! live (- (static-get live) 1))
            (return 0))))))
  (static-set! bad_frees (+ (static-get bad_frees) 1))
  (return -1))

;; realloc, which always moves the block.
(def tagged_realloc ((p i64) (n i64)) -> i64
  (let ((q i64 (call-leaf tagged_malloc n)))
    (if (or (= p 0) (= q 0)) (return q))
    (let-mv ((head (ptr u64 mut)) (none i64)) (call-leaf word-at (- (bit-xor p (static-get tag)) 16))
      (let-mv ((d (ptr u8 mut)) (s (ptr u8))) (call-leaf bytes-at q p)
        (let ((i i64 0) (old i64 (ptr-load-u64 head 0)))
          (while (and (< i old) (< i n)) (ptr-put-u8! d i (ptr-load-u8 s i)) (set! i (+ i 1))))))
    (call-leaf tagged_free p)
    (return q)))

;; am_t_slots of ../../touch_test_abi.c, which needs a C library: the counters of the shared test modules.
(def am_t_slots () -> i64 (return (bit-or (static-get pool) (static-get tag))))
