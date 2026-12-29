;;; Input bytes for the wire codec suites. Typed Alien-S lets the host, QEMU and Wasm32 runs share one generator. The
;;; expected results come from each suite's C11 oracle or its own checks, never from here.

;; Write a one-record AMEV packet for `kind` that meets the UI profile's rules, and return its length.
(def am_codec_t_seed ((b (slice u8 mut)) (kind i64)) -> i64
  (let ((mask i64 (if (u<= kind 19) (shl 1 kind) 0)))
    (slice-memset! b 0 0 132)
    (put-u32! b 0 1447382337)
    (put-u16! b 4 1)
    (put-u32! b 16 1)
    (put! b 20 kind)
    ;; arg0 is a scale for VIEWPORT and PINCH, and a distance for REFRESH and SWIPE.
    (if (!= (bit-and mask 0x8002) 0) (put-u32! b 36 16))
    (if (= kind 12) (put-u32! b 36 1024))
    (if (= kind 11)
      (progn
        (put-u32! b 36 768)
        (put-u32! b 44 2)
        (put-u32! b 56 1)))
    ;; LONG_PRESS, SWIPE, REFRESH, PINCH, PAN, DOUBLE_TAP and NATIVE_EVENT need a node and a handler.
    (if (!= (bit-and mask 0x79808) 0) (put-u64! b 24 0x100000001))
    (if (!= (bit-and mask 0x2002) 0) (put-u32! b 60 1))
    (if (!= kind 14) (return 64))
    (put-u16! b 22 2)
    (put-u16! b 64 0x612f)
    (return 66)))

;; A short text as a little-endian word: "", "a\0b", "/a", "/a/b", "a\xff", "\0\xff", "\xc3", "\xc3(", "\xd0\x96" and
;; "/\xe4\xb8". Its length is the number of bytes up to the last nonzero one.
(def- text ((i i64)) -> i64
  (if (< i 5)
    (return (cond ((= i 0) 0) ((= i 1) 0x620061) ((= i 2) 0x612f) ((= i 3) 0x622f612f) (t 0xff61))))
  (return (cond ((= i 5) 0xff00) ((= i 6) 0xc3) ((= i 7) 0x28c3) ((= i 8) 0x96d0) (t 0xb8e42f))))

;; Write packet `k` and return its length. The first 3,000 pair 20 kinds, 3 profiles (k / 20 % 3), 10 texts and 5
;; faults with a second record of the same kind. The last 12 hold a 65,535-byte text.
(def am_codec_t_packet ((b (slice u8 mut)) (k i64)) -> i64
  (if (>= k 3000)
    (progn
      (call-leaf am_codec_t_seed b 4)
      (slice-memset! b 64 120 65536)
      (put-u16! b 22 65535)
      (put! b 60 (bit-and k 1))
      (if (!= (bit-and k 2) 0) (put! b 65598 128))
      ;; One byte too many, exact, then cut short.
      (return (- 65600 (sar (- k 3000) 2)))))
  (let* ((n i64 (- (call-leaf am_codec_t_seed b (urem k 20)) 20)) (word i64 (call-leaf text (urem (udiv k 60) 10)))
         (size i64 (sar (- 71 (clz word)) 3)) (fault i64 (udiv k 600)) (i i64 0))
    (slice-memmove! b (+ size 64) b 20 n)
    (while (< i size)
      (put! b (+ i 64) (bit-and (shr word (shl i 3)) 255))
      (set! i (+ i 1)))
    (put-u16! b 22 size)
    (put-u32! b 16 2)
    ;; A reserved byte, aux_seq, an arg0 beyond 59 bits, or the second record's aux_seq.
    (if (= fault 1) (put! b 21 1))
    (if (= fault 2) (put! b 60 (bit-xor (at b 60) 1)))
    (if (= fault 3) (put! b 43 4))
    (if (= fault 4) (put! b (+ size 104) (bit-xor (at b (+ size 104)) 1)))
    (return (+ n (+ size 64)))))

;; Write State descriptor `k` and return its length: 0 is struct S with one i59 field f and root S, 1 to 7 each break
;; it in one way, and 8 puts a 200-field struct before S, which then starts 13 bytes from the end.
(def am_codec_t_desc ((b (slice u8 mut)) (k i64)) -> i64
  (put-u64! b 0 0x0001530001060001)
  (put-u64! b 8 0x0000000802660001)
  (cond
    ;; An empty name.
    ((= k 1)
     (put-u64! b 0 0x0100010000060001)
     (put-u64! b 8 0x0000000008026600)
     (return 14))
    ;; A name that is not UTF-8, a reference to a missing type, a trailing byte and an unknown type tag.
    ((= k 2) (put! b 5 255))
    ((= k 3) (put! b 13 1))
    ((= k 4) (return 16))
    ((= k 5) (put! b 2 5))
    ;; An ADT without constructors.
    ((= k 6)
     (put! b 2 7)
     (put-u32! b 6 0x80000)
     (put! b 10 0)
     (return 11))
    ;; More named types than there are bytes.
    ((= k 7)
     (put! b 1 0x70)
     (put! b 2 0)
     (return 3))
    ((= k 8)
     (put-u64! b 0 0x00c8410001060002)
     (slice-memset! b 8 102 38600)
     (let ((p i64 8))
       (while (< p 38608)
         (put-u16! b p 190)
         (put! b (+ p 192) 1)
         (set! p (+ p 193))))
     (put-u64! b 38608 0x0001000153000106)
     (put-u32! b 38616 0x01080266)
     (put! b 38620 0)
     (return 38621)))
  (return 15))

;; Write a name of `n` bytes at `p` and return the position after it.
(def- name ((b (slice u8 mut)) (p i64) (n i64)) -> i64
  (put-u16! b p n)
  (slice-memset! b (+ p 2) 97 n)
  (return (+ p (+ n 2))))

;; Write one struct with a `size`-byte name and `count` nil fields, whose names have `each` bytes and the last `last`.
(def- one-struct ((b (slice u8 mut)) (size i64) (count i64) (each i64) (last i64)) -> i64
  (put-u32! b 0 0x60001)
  (let ((p i64 (call-leaf name b 3 size)) (i i64 0))
    (put-u16! b p count)
    (set! p (+ p 2))
    (while (< i count)
      (set! i (+ i 1))
      (set! p (call-leaf name b p (if (= i count) last each)))
      (put! b p 0)
      (set! p (+ p 1)))
    (put! b p 0)
    (return (+ p 1))))

;; Write descriptor `k` and return its length. An even `k` sits on a limit and the odd one after it is just past.
(def am_codec_t_limit ((b (slice u8 mut)) (k i64)) -> i64
  (let* ((past i64 (bit-and k 1)) (n i64 (+ past 255)) (i i64 0))
    (cond
      ;; Type name, field name, field count, total size (65,536 bytes) and the shortest field name.
      ((< k 2) (return (call-leaf one-struct b n 0 0 0)))
      ((< k 4) (return (call-leaf one-struct b 1 1 0 n)))
      ((< k 6) (return (call-leaf one-struct b 1 n 1 1)))
      ((< k 8) (return (call-leaf one-struct b 1 255 254 (+ past 246))))
      ((< k 10) (return (call-leaf one-struct b 1 1 0 (- 1 past))))
      ;; An ADT constructor's field count.
      ((< k 12)
       (put-u64! b 0 0x0001410001070001)
       (put-u32! b 8 0x430001)
       (put-u16! b 11 n)
       (slice-memset! b 13 0 (+ n 1))
       (return (+ n 14))))
    ;; 300 empty structs and a reference whose index needs both bytes.
    (put-u16! b 0 300)
    (while (< i 300)
      (put-u32! b (+ (* i 6) 2) 0x61000106)
      (put-u16! b (+ (* i 6) 6) 0)
      (set! i (+ i 1)))
    (put! b 1802 8)
    (put-u16! b 1803 (+ past 299))
    (return 1805)))

;; Write the 13-byte payload the patch cases carry at p. It holds a NUL and a high byte on purpose.
(def- pw-payload ((b (slice u8 mut)) (p i64)) -> i64
  (put-u64! b p 0x6f77006f6c6c6568)
  (put-u64! b (+ p 5) 0xff2d646c726f7700)
  (return 0))

;; Write patch record k (1 to 15 are opcodes, 16 is a presentation entry) with the fixture's arguments, and
;; return its length. This is the expected wire form, field by field, not a copy of the writer's packing.
(def am_codec_t_pw ((b (slice u8 mut)) (k i64)) -> i64
  (if (< k 16) (put! b 0 k))
  (cond
    ((= k 1) (put-u32! b 1 0x11223344) (put! b 5 0xab) (return 6))
    ((= k 2) (put-u32! b 1 0xdeadbeef) (return 5))
    ((= k 3) (put! b 1 7) (return 2))
    ((= k 4) (put-u32! b 1 1) (put-u32! b 5 4294967295) (return 9))
    ((= k 5) (put-u32! b 1 42) (return 5))
    ((= k 6) (put-u32! b 1 3) (put-u32! b 5 4) (put-u32! b 9 0x80000000) (return 13))
    ((= k 7) (put-u32! b 1 5) (put-u32! b 5 6) (put-u32! b 9 7) (return 13))
    ((= k 8) (put-u32! b 1 9) (put-u16! b 5 0xbeef) (put-u32! b 7 0x80000000) (return 11))
    ((= k 9)
     (put-u32! b 1 10) (put-u16! b 5 0x1234) (put-u16! b 7 13) (call-leaf pw-payload b 9) (return 22))
    ((= k 10) (put-u32! b 1 11) (put-u16! b 5 65535) (return 7))
    ((= k 11) (put-u32! b 1 12) (put! b 5 0x7f) (put-u32! b 6 0x89abcdef) (return 10))
    ((= k 12)
     (put-u32! b 1 13) (put-u32! b 5 4294967295) (put-u32! b 9 0x80000000)
     (put-u32! b 13 0x7fffffff) (put-u32! b 17 0x1234567) (return 21))
    ((= k 13)
     (put-u32! b 1 14) (put-u32! b 5 15) (put-u32! b 9 16) (put-u32! b 13 17) (put-u32! b 17 18)
     (put-u32! b 21 4294967277) (put-u64! b 25 -9223372036854775808) (put-u64! b 33 -1)
     (put-u64! b 41 9223372036854775807) (put-u32! b 49 20) (put-u32! b 53 21) (return 57))
    ((= k 14) (put-u32! b 1 22) (put-u64! b 5 -9223372036854775808) (put-u32! b 13 23) (return 17))
    ((= k 15) (put-u32! b 1 24) (put-u64! b 5 -1234567890123) (put-u32! b 13 25) (return 17)))
  (put-u32! b 0 26)
  (put-u32! b 4 27)
  (put! b 8 3)
  (put-u16! b 9 13)
  (call-leaf pw-payload b 11)
  (return 24))
