;;; tests/touch/aot/r80_m4_mods/native_leaf.als -- What native_cases.aln needs from Typed Alien-S on AArch64.

;; native_run.aln joins ext/touch/core/am_layouts.als to this file, so AmArena here is the shared record.

;; Typed pointers to one address, as words and as bytes.
(def- view ((a i64)) -> (values (ptr u64 mut) (ptr u8 mut)) (return (values a a)))

;; Make an empty arena over [base, base + cap). The identifier is a byte, and the padding behind it stays as it was,
;; which is what the C initializer that the cases used to link also did.
(def r80_arena_init ((a c-ptr) (base c-ptr) (cap u64) (id u32)) -> void
  (let-mv ((q (ptr u64 mut)) (b (ptr u8 mut))) (call-leaf view a)
    (ptr-put-u64! q (/ (offsetof AmArena base) 8) base)
    (ptr-put-u64! q (/ (offsetof AmArena cap) 8) cap)
    (ptr-put-u64! q (/ (offsetof AmArena used) 8) 0)
    (ptr-put-u8! b (offsetof AmArena arena_id) (bit-and id 255))))

;; Reserve an 8-byte aligned block of bytes, or 0 when there is no arena, no base or no room. Sizes compare unsigned,
;; so an arena in use past its end is full and a size whose alignment would wrap doesn't fit either.
(def- alloc-raw ((a i64) (bytes i64)) -> i64
  (if (= a 0) (return 0))
  (let-mv ((q (ptr u64 mut)) (b (ptr u8 mut))) (call-leaf view a)
    (let* ((base i64 (ptr-load-u64 q (/ (offsetof AmArena base) 8))) (cap i64 (ptr-load-u64 q (/ (offsetof AmArena cap) 8)))
           (used i64 (ptr-load-u64 q (/ (offsetof AmArena used) 8))) (need i64 (bit-and (+ bytes 7) -8)))
      (if (or (= base 0) (u> used cap) (u< need bytes) (u> need (- cap used))) (return 0))
      (ptr-put-u64! q (/ (offsetof AmArena used) 8) (+ used need))
      (return (+ base used)))))

;; Zero n bytes at p.
(def- clear ((p i64) (n i64)) -> i64
  (let ((i i64 0))
    (let-mv ((q (ptr u64 mut)) (b (ptr u8 mut))) (call-leaf view p)
      (while (< i n)
        (ptr-put-u8! b i 0)
        (set! i (+ i 1))))
    (return 0)))

;; Reserve a header and its aligned payload without touching the payload. The header is one word: kind, arena
;; identifier, no flags, and n up top, which is how am_rt_leaf_s.als writes one too.
(def- alloc-header ((a i64) (tag i64) (n i64)) -> i64
  (let ((h i64 (call-leaf alloc-raw a (+ n 8))))
    (if (!= h 0)
      (let-mv ((q (ptr u64 mut)) (b (ptr u8 mut))) (call-leaf view a)
        (let ((id i64 (ptr-load-u8 b (offsetof AmArena arena_id))))
          (let-mv ((o (ptr u64 mut)) (raw (ptr u8 mut))) (call-leaf view h)
            (ptr-put-u64! o 0 (bit-or (bit-or (bit-and tag 255) (shl id 8)) (shl n 32)))))))
    (return h)))

;; An object of n payload bytes, with the payload and its padding zeroed, or 0 when it doesn't fit.
(def r80_arena_alloc_obj ((a c-ptr) (tag u32) (n u32)) -> i64
  (let* ((size i64 (bit-and n 4294967295)) (h i64 (call-leaf alloc-header a tag size)))
    (if (!= h 0) (call-leaf clear (+ h 8) (bit-and (+ size 7) -8)))
    (return h)))

;; The same for a caller that fills the payload itself: only the padding behind it is zeroed, so the arena stays
;; deterministic without paying to clear bytes that are about to be written.
(def r80_arena_alloc_obj_uninit ((a c-ptr) (tag u32) (n u32)) -> i64
  (let* ((size i64 (bit-and n 4294967295)) (h i64 (call-leaf alloc-header a tag size)))
    (if (!= h 0) (call-leaf clear (+ (+ h 8) size) (- (bit-and (+ size 7) -8) size)))
    (return h)))

;; Make a page that holds instructions executable (mprotect with PROT_READ | PROT_EXEC).
(def r80_seal_code ((page i64) (n i64)) -> i64 (return (linux-syscall 226 page n 5)))

;; Next xorshift64 word of the seed at s, cut to a signed 59-bit integer.
(def r80_random_i59 ((s (slice u8 mut))) -> i64
  (let ((x i64 (load-u64 s 0)))
    (set! x (bit-xor x (shl x 13)))
    (set! x (bit-xor x (shr x 7)))
    (set! x (bit-xor x (shl x 17)))
    (put-u64! s 0 x)
    (return (- (bit-and x 0x7ffffffffffffff) 0x400000000000000))))
