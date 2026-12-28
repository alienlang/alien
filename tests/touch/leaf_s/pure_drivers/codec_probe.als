;;; Byte work of codec_driver.aln: filled buffers, comparisons, wire edges, packet mutations and digests. g is 16 bytes,
;;; the generator state and the digest. Pins 1 to 11 are the digests of the C decoder and byte grammars that
;;; am_codec_leaf_s.als replaced, over the same cases. Pins 12 to 14 fold SHA-256 digests from Python's hashlib.

;; 64-bit field values around every limit of the wire format.
(const-table Edges (array i64 63)
  (-9223372036854775808 9223372036854775807 -288230376151711745 -288230376151711744 288230376151711743
   288230376151711744 -2147483649 -2147483648 -2147483647 2147483646 2147483647 2147483648
   -536870913 -536870912 -536870911 536870910 536870911 536870912 -769 -768 -767 -385 -384 -383 -1 0 1 2 3 4 5 7 8 9
   15 16 17 127 128 129 383 384 385 499 500 501 767 768 769 1023 1024 1025 4095 4096 4097
   1099511627775 1099511627776 1099511627777 4294967038 4294967039 4294967040 4294967041 4294967295))
(const-table Travel (array i64 13) (-769 -768 -767 -385 -384 -383 0 383 384 385 767 768 769))
(const-table Magics (array u32 3) (1380797761 1346522433 1414745409))
(const-table Pins (array u64 14)
  (0x0b9ae49b7b500e1c 0xa4cee23907a32d03 0xc630b5f12870bcdd 0xd724557c697afb9c
   0xe12f6a73bb45da52 0xe6121d395177fcf4 0x4fc883a0352d60a0 0x08bb775f6298230b
   0x8f82244959e36a60 0xf43a88b33fba3fcc 0x29e429a0ec0b1990 0xf6f523aa23f7223a
   0x636f75e77caff6d6 0xc1631c5d951041ec))

;; Fold v into the digest.
(def am_probe_mix ((g (slice u8 mut)) (v i64)) -> i64
  (let ((h i64 (* (bit-xor (load-u64 g 8) v) 0x100000001b3)))
    (put-u64! g 8 (bit-xor h (shr h 29)))
    (return 0)))

;; Fold every 8-byte word of s into the digest, or compare the first one with v.
(def am_probe_fold ((g (slice u8 mut)) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (call-leaf am_probe_mix g (load-u64 s i))
      (set! i (+ i 8)))
    (return 0)))
(def am_probe_word ((s (slice u8)) (v i64)) -> i64 (return (if (= (load-u64 s 0) v) 1 0)))

;; Whether a 64-bit result, which may not fit an Alien fixnum, is -1.
(def am_probe_refused ((v i64)) -> i64 (return (if (= v -1) 1 0)))

;; Zero the first word of s and every copy of it.
(def am_probe_forget ((s (slice u8 mut))) -> i64
  (let ((v i64 (load-u64 s 0)) (i i64 0))
    (while (< i (len s))
      (if (= (load-u64 s i) v) (put-u64! s i 0))
      (set! i (+ i 8)))
    (return 0)))

;; Seed the generator, or start family k and later compare its digest with the pin.
(def am_probe_seed ((g (slice u8 mut)) (v i64)) -> i64
  (put-u64! g 0 v)
  (return 0))
(def am_probe_start ((g (slice u8 mut))) -> i64
  (put-u64! g 8 0)
  (return 0))
(def am_probe_pinned ((g (slice u8)) (k i64)) -> i64 (return (if (= (load-u64 g 8) (table-ref Pins (- k 1))) 1 0)))

;; Fill s with one byte, copy from b, or compare: 1 when both hold the same bytes.
(def am_probe_fill ((s (slice u8 mut)) (v i64)) -> i64
  (slice-memset! s 0 v (len s))
  (return 0))
(def am_probe_copy ((s (slice u8 mut)) (b (slice u8))) -> i64
  (slice-memcpy! s 0 b 0 (len s))
  (return 0))
(def am_probe_same ((s (slice u8)) (b (slice u8))) -> i64
  (return (if (= (slice-memcmp s 0 b 0 (len s)) 0) 1 0)))

;; A payload of n bytes with no obvious period.
(def am_probe_ramp ((s (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (put! s i (bit-and (+ (* i 17) 5) 255))
      (set! i (+ i 1)))
    (return 0)))

;; Fold the outcome of one decode: the status, every byte of the 16-byte header and of both 64-byte records, which
;; held 0xa5 before, and the text pointers as offsets into the packet. A pointer that is still 0xa5... reads as 1.
(def am_probe_decoded ((g (slice u8 mut)) (hdr (slice u8)) (recs (slice u8)) (packet i64) (rc i64) (word i64)) -> i64
  (let ((i i64 0) (text i64 0))
    (call-leaf am_probe_mix g rc)
    (call-leaf am_probe_mix g (load-u64 hdr 0))
    (call-leaf am_probe_mix g (load-u64 hdr 8))
    (while (< i 128)
      (if (!= (bit-and i 63) 56) (call-leaf am_probe_mix g (load-u64 recs i))
        (progn
          (set! text (load-u64 recs i))
          (if (= word 4)
            (progn
              ;; Four bytes of padding follow the pointer.
              (if (!= (shr text 32) 0xa5a5a5a5) (call-leaf am_probe_mix g -1))
              (set! text (bit-and text 4294967295))))
          (call-leaf am_probe_mix g
            (if (= text (if (= word 4) 0xa5a5a5a5 0xa5a5a5a5a5a5a5a5)) 1 (+ (- text packet) 2)))))
      (set! i (+ i 8)))
    (return 0)))

;; Store edge j in the record field at byte `at`; arg0 at 16 is the one 64-bit field. There are 63 edges.
(def am_probe_edge ((rec (slice u8 mut)) (at i64) (j i64)) -> i64
  (let ((v i64 (table-ref Edges j)))
    (if (= at 16) (put-u64! rec at v) (put-u32! rec at (bit-and v 4294967295)))
    (return 0)))

;; Give a swipe record travel i % 13 and i / 13 % 13 and direction i / 169. Case 1014 goes down by one past the largest
;; coordinate.
(def am_probe_swipe ((rec (slice u8 mut)) (i i64)) -> i64
  (if (= i 1014)
    (progn
      (put-u64! rec 16 0)
      (put-u32! rec 24 4)
      (put-u32! rec 28 536870912)
      (return 0)))
  (put-u64! rec 16 (table-ref Travel (urem i 13)))
  (put-u32! rec 24 (udiv i 169))
  (put-u32! rec 28 (bit-and (table-ref Travel (urem (udiv i 13) 13)) 4294967295))
  (return 0))

;; Next xorshift32 value.
(def am_probe_next ((g (slice u8 mut))) -> i64
  (let ((x i64 (load-u64 g 0)))
    (set! x (bit-and (bit-xor x (shl x 13)) 4294967295))
    (set! x (bit-xor x (shr x 17)))
    (set! x (bit-and (bit-xor x (shl x 5)) 4294967295))
    (put-u64! g 0 x)
    (return x)))

;; Mutate the n-byte packet of fuzz case i: twice the record for odd i, up to seven changed bytes, then a cut for half
;; of the cases. Return the new length, with the profile above bit 32.
(def am_probe_fuzz ((g (slice u8 mut)) (packet (slice u8 mut)) (n i64) (i i64)) -> i64
  (let ((size i64 n) (j i64 0) (at-byte i64 0) (profile i64 0))
    (if (= (bit-and i 1) 1)
      (progn
        (put-u32! packet 16 2)
        (slice-memmove! packet n packet 20 (- n 20))
        (set! size (+ n (- n 20)))))
    (set! profile (urem (call-leaf am_probe_next g) 3))
    (while (< j (bit-and i 7))
      (set! at-byte (urem (call-leaf am_probe_next g) size))
      (put! packet at-byte (bit-xor (at packet at-byte) (bit-and (call-leaf am_probe_next g) 255)))
      (set! j (+ j 1)))
    (if (!= (bit-and i 4) 0) (set! size (urem (call-leaf am_probe_next g) (+ size 1))))
    (return (bit-or size (shl profile 32)))))

;; Write a header at b, followed by 0x33: 0 AMMR for three replies, 1 AMBP with four operations, 2 AMST with the
;; three-byte schema 0 0 0 and its hash. Return the smallest valid length.
(def am_probe_header ((b (slice u8 mut)) (kind i64)) -> i64
  (slice-memset! b 0 0x33 (len b))
  (put-u32! b 0 (table-ref Magics kind))
  (put-u16! b 4 1)
  (cond
    ((= kind 0)
     (put-u16! b 6 0x1234)
     (put-u64! b 8 99)
     (put-u32! b 16 7)
     (put-u32! b 20 3)
     (return 60))
    ((= kind 1)
     (put-u16! b 6 1)
     (put-u32! b 8 9)
     (put-u32! b 12 10)
     (put-u32! b 16 4)
     (return 28)))
  (put-u16! b 6 0)
  (put-u64! b 8 0x41a28784c8809e70)
  (put-u32! b 16 3)
  (slice-memset! b 20 0 3)
  (return 23))
