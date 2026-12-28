;;; Tokenizer request checks and piece scanner for isolated component links.

;; Section 7.8. The tokenizer and META reader share one strict scalar decoder.
;; Caller has off < end <= len. Return scalar * 8 + width, or zero on malformed UTF-8.
(def- ampk_utf8 ((s (slice u8)) (off i64) (end i64)) -> i64
  (let ((lead i64 (at s off)))
    (if (< lead 128) (return (+ (* 8 lead) 1)))
    (if (or (< lead 194) (> lead 244)) (return 0))
    (let* ((n i64 (clz (shl (bit-not lead) 56))) (next i64 (+ off n))
           (cp i64 (bit-and lead (shr 127 n))))
      (if (> next end) (return 0))
      (set! off (+ off 1))
      ;; Reject overlong encodings, surrogates and values above U+10FFFF.
      (let ((first i64 (+ (shl lead 8) (at s off))))
        (if (or (u< (- first 0xe080) 32) (u< (- first 0xeda0) 32)
                (u< (- first 0xf080) 16) (u< (- first 0xf490) 48)) (return 0)))
      (while (< off next)
        (if (!= (shr (at s off) 6) 2) (return 0))
        (set! cp (+ (* cp 64) (bit-and (at s off) 63)))
        (set! off (+ off 1)))
      (return (+ (* cp 8) n)))))

;; Return the first literal piece length. Each scalar gets one binary search in the sorted range table.
(def ampk_view_piece ((s (slice u8)) (r (slice u8)) (family i64)) -> i64
  (let ((f3 i64 (if (= family 3) 1 0)) (p i64 0) (prev i64 0) (nl i64 0) (want i64 -1)
        (first i64 0) (digits i64 (if (= family 1) 3 1)))
    ;; Apostrophe contractions. Fold ASCII letters only for families 1/2, which also accept long s.
    (if (and (>= (len s) 2) (= (at s 0) 39))
      (let ((b i64 (bit-or (at s 1) (if (= f3 0) 32 0))))
        (if (or (= b 115) (= b 116) (= b 109) (= b 100)) (return 2))
        (if (>= (len s) 3)
          (let ((pair i64 (load-u16 s 1)))
            (if (= f3 0)
              (progn
                (if (= pair 0xbfc5) (return 3))
                (set! pair (bit-or pair 0x2020))))
            (if (or (= pair 0x6572) (= pair 0x6576) (= pair 0x6c6c)) (return 3))))))
    (while (< p (len s))
      (let* ((u i64 (call-leaf ampk_utf8 s p (len s))) (cp i64 (if (= u 0) 65533 (shr u 3)))
             (next i64 (+ p (if (= u 0) 1 (bit-and u 7)))) (cat i64 0)
             (lo i64 0) (hi i64 (udiv (len r) 12)))
        (while (< lo hi)
          (let* ((mid i64 (shr (+ lo hi) 1)) (b i64 (* 12 mid)))
            (cond
              ((< cp (load-u32 r b)) (set! hi mid))
              ((> cp (load-u32 r (+ b 4))) (set! lo (+ mid 1)))
              (t
               (set! cat (load-u32 r (+ b 8)))
               (break)))))
        ;; A single prefix may join a letter run; a space may also prefix punctuation.
        (if (!= cat want)
          (cond
            ((= p 0)
             (set! want cat)
             (set! first cp))
            ((and (= prev 0)
                  (or (and (= cat 1) (if (= f3 1) (= first 32) (and (!= want 2) (= nl 0))))
                      (and (= cat 0) (= first 32) (= want 3)))) (set! want cat))
            ((= want 3)
             (if (and (> prev 0) (or (= f3 0) (!= cat 2))) (set! p prev))
             (break))
            (t (break))))
        (if (= want 2)
          (progn
            (if (= digits 0) (return p))
            (set! digits (- digits 1))))
        (if (or (= cp 10) (= cp 13)) (set! nl next))
        (set! prev p)
        (set! p next)))
    (if (= f3 0)
      (progn
        (if (and (= want 3) (> nl 0)) (return nl))
        (if (= want 0)
          (while (and (< p (len s)) (or (= (at s p) 10) (= (at s p) 13))) (set! p (+ p 1))))))
    (return p)))

;; Check the tokenizer request before entering the piece scanner or writing caller output.
;; Return zero or the public adapter's error index. The caller supplies its uintptr_t ceiling.
(def ampk_view_tokenize_args ((text u64) (size u64) (flags i64) (out u64) (cap i64)
                              (family i64) (ranges i64) (address_max u64)) -> i64
  (if (u> flags 1) (return 1))
  (if (and (!= size 0) (= text 0)) (return 2))
  (if (or (< cap 0) (and (> cap 0) (= out 0))) (return 3))
  (if (or (= family 0) (> family 3) (= ranges 0)) (return 4))
  (if (u> size 65536) (return 5))
  (if (and (!= size 0) (> cap 0))
    (progn
      (if (u> cap (shr address_max 2)) (return 6))
      (let ((out-bytes i64 (shl cap 2)))
        (if (or (u> size (- address_max text)) (u> out-bytes (- address_max out))
                (and (u< text (+ out out-bytes)) (u< out (+ text size))))
          (return 7)))))
  (return 0))
