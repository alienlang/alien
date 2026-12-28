;;; Seed-zero streaming XXH64 over the 80-byte AMPK hash state.

;; Reset every field, including the pending bytes, for reuse with a new stream.
(def ampk_xxh64_e11_init ((s (slice u8 mut))) -> i64
  (if (< (len s) 80) (return 0))
  (let ((p1 i64 0x9E3779B185EBCA87) (p2 i64 0xC2B2AE3D27D4EB4F) (i i64 32))
    (put-u64! s 0 (+ p1 p2))
    (put-u64! s 8 p2)
    (put-u64! s 16 0)
    (put-u64! s 24 (- 0 p1))
    (while (<= i 72)
      (put-u64! s i 0)
      (set! i (+ i 8))))
  (return 0))

;; Keep the four accumulators live across all complete input stripes.
(def- xxh-stripes ((s (slice u8 mut)) (data (slice u8)) (i i64)) -> i64
  (if (or (< (len s) 32) (< i 0) (< (len data) 32)) (return i))
  (let ((a i64 (load-u64 s 0)) (b i64 (load-u64 s 8))
        (c i64 (load-u64 s 16)) (d i64 (load-u64 s 24))
        (p1 i64 0x9E3779B185EBCA87) (p2 i64 0xC2B2AE3D27D4EB4F))
    (while (<= i (- (len data) 32))
      (set! a (+ a (* (load-u64 data i) p2)))
      (set! b (+ b (* (load-u64 data (+ i 8)) p2)))
      (set! c (+ c (* (load-u64 data (+ i 16)) p2)))
      (set! d (+ d (* (load-u64 data (+ i 24)) p2)))
      (set! a (* (bit-or (shl a 31) (shr a 33)) p1))
      (set! b (* (bit-or (shl b 31) (shr b 33)) p1))
      (set! c (* (bit-or (shl c 31) (shr c 33)) p1))
      (set! d (* (bit-or (shl d 31) (shr d 33)) p1))
      (set! i (+ i 32)))
    (put-u64! s 0 a) (put-u64! s 8 b) (put-u64! s 16 c) (put-u64! s 24 d))
  (return i))

;; Split lanes from the state suffix so a filled buffer can use the same stripe loop without aliasing.
(def ampk_xxh64_e11_update ((lanes (slice u8 mut)) (body (slice u8 mut)) (data (slice u8))) -> i64
  (if (or (< (len lanes) 32) (!= (len body) 44) (<= (len data) 0)) (return 0))
  (let ((m i64 (load-u32 body 8)) (i i64 0))
    (if (> m 31) (return 0))
    (put-u64! body 0 (+ (load-u64 body 0) (len data)))
    (put-u32! body 8 (bit-and (+ m (len data)) 31))
    (while (< i (len data))
      (if (= m 0) (set! i (call-leaf xxh-stripes lanes data i)))
      (if (u>= i (len data)) (return 0))
      ;; One bounded slice copy for either a split block or the final tail.
      (while (and (< m 32) (< i (len data)))
        (put! body (+ 12 m) (at data i))
        (set! m (+ m 1))
        (set! i (+ i 1)))
      (if (= m 32)
        (progn (call-leaf xxh-stripes lanes body 12) (set! m 0)))))
  (return 0))

;; A tail word differs from a lane merge only by a rotation after the XOR.
(def- xxh-mix ((h i64) (word i64) (tail i64)) -> i64
  (let* ((p1 i64 0x9E3779B185EBCA87) (v i64 (* word 0xC2B2AE3D27D4EB4F))
         (x i64 (bit-xor h (* (bit-or (shl v 31) (shr v 33)) p1))))
    (if (!= tail 0) (set! x (bit-or (shl x 27) (shr x 37))))
    (return (+ (* x p1) 0x85EBCA77C2B2AE63))))

;; Merge the lanes and mix the 8/4/1-byte tail without changing the stream.
(def ampk_xxh64_e11_final ((s (slice u8))) -> i64
  (if (< (len s) 80) (return 0))
  (let* ((p1 i64 0x9E3779B185EBCA87) (p2 i64 0xC2B2AE3D27D4EB4F)
         (p3 i64 0x165667B19E3779F9) (p5 i64 0x27D4EB2F165667C5)
         (total i64 (load-u64 s 32)) (end i64 (+ 44 (load-u32 s 40))) (h i64 p5) (i i64 44))
    (if (> end 75) (return 0))
    (if (u>= total 32)
      (let ((a i64 (load-u64 s 0)) (b i64 (load-u64 s 8))
            (c i64 (load-u64 s 16)) (d i64 (load-u64 s 24)))
        (set! h (+ (+ (bit-or (shl a 1) (shr a 63)) (bit-or (shl b 7) (shr b 57)))
                   (+ (bit-or (shl c 12) (shr c 52)) (bit-or (shl d 18) (shr d 46)))))
        (set! h (call-leaf xxh-mix h a 0))
        (set! h (call-leaf xxh-mix h b 0))
        (set! h (call-leaf xxh-mix h c 0))
        (set! h (call-leaf xxh-mix h d 0))))
    (set! h (+ h total))
    (while (<= (+ i 8) end)
      (set! h (call-leaf xxh-mix h (load-u64 s i) 1))
      (set! i (+ i 8)))
    (if (<= (+ i 4) end)
      (progn
        (set! h (bit-xor h (* (load-u32 s i) p1)))
        (set! h (+ (* (bit-or (shl h 23) (shr h 41)) p2) p3))
        (set! i (+ i 4))))
    (while (< i end)
      (set! h (bit-xor h (* (at s i) p5)))
      (set! h (* (bit-or (shl h 11) (shr h 53)) p1))
      (set! i (+ i 1)))
    (set! h (* (bit-xor h (shr h 33)) p2))
    (set! h (* (bit-xor h (shr h 29)) p3))
    (return (bit-xor h (shr h 32)))))
