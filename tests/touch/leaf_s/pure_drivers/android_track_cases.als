;;; Independent verdicts and full-width differential oracles for Android tracking and staging.
(extern-leaf am_and_s_scalar ((op i64) (a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64)) -> i64)
(extern-leaf am_and_s_track ((k i64) (f i64) (x i64) (y i64)) -> i64)
(extern-leaf am_and_s_scroll_ok ((k i64) (c i64) (h i64) (tgt i64) (seq i64) (jump i64) (restore i64)) -> i64)
(extern-leaf am_and_s_stage ((m i64) (p i64) (k i64) (i i64) (v i64) (b i64) (n i64)) -> i64)

(static-i64 rng 0x9e3779b97f4a7c15)
(const-table edges (array i64 16) (0 1 2 3 -1 -2 -7 -15 0xffffff00 0x100000001 0x100000002 0xffffffff 0x7fffffffffffffff 0x8000000000000000 -2147483648 16))

;; Xorshift uses logical shifts and wraps at 64 bits, independently of hosted fixnums.
(def- next () -> i64
  (let ((x i64 (static-get rng)))
    (set! x (bit-xor x (shl x 13)))
    (set! x (bit-xor x (shr x 7)))
    (set! x (bit-xor x (shl x 17)))
    (static-set! rng x)
    (return x)))

;; Mix hostile signed endpoints with small values using unsigned remainder, as the C oracle did.
(def- pick () -> i64
  (return (if (!= (bit-and (call-leaf next) 3) 0)
            (table-ref edges (urem (call-leaf next) 16))
            (- (urem (call-leaf next) 7) 2))))

;; Java int narrowing is sign extension of the low word.
(def- w32 ((x i64)) -> i64 (return (sar (shl x 32) 32)))

;; Both published scalar dispatch and the raw leaf must agree with an independent expected value.
(def- track-is ((k i64) (f i64) (x i64) (y i64) (want i64)) -> i64
  (return (if (and (= (call-leaf am_and_s_scalar 28 k f x y 0 0 0) want)
                  (= (call-leaf am_and_s_track k f x y) want)) 0 1)))

;; Keep the first failing vector's original numeric verdict, including decreasing and wide generations.
(def android_track_cases () -> i64
  (if (or (!= (call-leaf track-is 0 0 0 0 1024) 0) (!= (call-leaf am_and_s_scalar 32 9 1 2 3 0 0 0) 0)) (return 560))
  (if (!= (call-leaf track-is 9 0 7 7 1024) 0) (return 561))
  (if (!= (call-leaf track-is 9 0 7 8 1025) 0) (return 562))
  (if (!= (call-leaf track-is 9 1 7 7 1026) 0) (return 563))
  (if (or (!= (call-leaf track-is 9 2 8 7 1027) 0) (!= (call-leaf track-is 9 3 0 0 1026) 0)) (return 564))
  (if (or (!= (call-leaf track-is 9 4 1 2 1024) 0) (!= (call-leaf track-is 9 0x8000000000000000 2 3 1024) 0)) (return 565))
  (if (!= (call-leaf track-is 6 0 0 0 1028) 0) (return 566))
  (if (or (!= (call-leaf track-is 6 0 -1 0 1024) 0) (!= (call-leaf track-is 6 0 0x8000000000000000 0x8000000000000000 1028) 0)) (return 567))
  (if (!= (call-leaf track-is 6 4 3 3 1024) 0) (return 568))
  (if (!= (call-leaf track-is 6 4 4294967295 4 1028) 0) (return 569))
  (if (or (!= (call-leaf track-is 6 5 2 1 1024) 0) (!= (call-leaf track-is 6 1 2 1 1024) 0) (!= (call-leaf track-is 8 0 1 2 1024) 0)) (return 570))
  (let ((i i64 0))
    (while (< i 1000000)
      (let* ((k i64 (if (!= (mod i 3) 0) (if (= (mod i 3) 1) 9 6) (call-leaf pick)))
             (f i64 (if (!= (mod i 11) 0) (urem (call-leaf next) 8) (call-leaf pick)))
             (x i64 (call-leaf pick)) (y i64 (if (!= (mod i 5) 0) (call-leaf pick) x)) (want i64 1024))
        (if (and (= k 9) (>= f 0) (<= f 3))
          (progn (if (!= x y) (set! want (bit-or want 1))) (if (!= f 0) (set! want (bit-or want 2)))))
        (if (and (= k 6) (or (= f 0) (= f 4)) (or (> x y) (and (= f 0) (= x y)))) (set! want (bit-or want 4)))
        (if (!= (call-leaf track-is k f x y want) 0) (return 571)))
      (set! i (+ i 1))))
  (return 0))

;; The scroll oracle deliberately wraps subtraction before signed clamping.
(def- scroll-is ((k i64) (c i64) (h i64) (tgt i64) (seq i64) (jump i64) (r i64) (want i64)) -> i64
  (return (if (and (= (call-leaf am_and_s_scalar 29 k c h tgt seq jump r) want)
                  (= (call-leaf am_and_s_scroll_ok k c h tgt seq jump r) want)) 0 1)))

;; Boundary vectors precede a million independent Java widening and wraparound comparisons.
(def android_scroll_cases () -> i64
  (if (!= (call-leaf scroll-is 0 0 0 0 0 0 0 1024) 0) (return 572))
  (if (!= (call-leaf scroll-is 8 67108864 16 0 0 0 0 1025) 0) (return 573))
  (if (!= (call-leaf scroll-is 8 67108865 16 0 0 0 0 1024) 0) (return 574))
  (if (!= (call-leaf scroll-is 8 536870911 128 0 0 0 0 1024) 0) (return 575))
  (if (!= (call-leaf scroll-is 9 71 16 0x7fffffffffffffff 7 7 55 1025) 0) (return 576))
  (if (!= (call-leaf scroll-is 9 71 16 55 7 8 55 1024) 0) (return 577))
  (if (!= (call-leaf scroll-is 9 71 16 54 7 7 55 1024) 0) (return 578))
  (if (!= (call-leaf scroll-is 9 16 20 5 0 0 0 1025) 0) (return 579))
  (if (!= (call-leaf scroll-is 9 71 16 0x8000000000000000 0 0 0 1025) 0) (return 580))
  (if (!= (call-leaf scroll-is 9 0x8000000000000000 1 22 0 0 22 1025) 0) (return 581))
  (if (!= (call-leaf scroll-is 9 1099511627776 16 34359738368 0 0 34359738368 1025) 0) (return 582))
  (let ((i i64 0))
    (while (< i 1000000)
      (let* ((k i64 (if (!= (mod i 7) 0) (+ 8 (bit-and i 1)) (call-leaf pick)))
             (c i64 (if (= k 8) (call-leaf w32 (call-leaf next)) (call-leaf pick)))
             (h i64 (call-leaf w32 (call-leaf next)))
             (tgt i64 (call-leaf pick))
             (seq i64 (call-leaf pick))
             (jump i64 (if (!= (mod i 3) 0) seq (call-leaf pick)))
             (hi i64 (- c h))
             (y i64 0)
             (r i64 0)
             (want i64 1024))
        (if (< hi 0) (set! hi 0))
        (set! y
          (cond
            ((< tgt 0) 0)
            ((> tgt hi) hi)
            (t tgt)))
        (set! r (if (!= (mod i 5) 0) y (call-leaf pick)))
        (if (if (= k 8) (<= (* c h) 1073741824) (and (= k 9) (= seq jump) (= y r))) (set! want 1025))
        (if (!= (call-leaf scroll-is k c h tgt seq jump r want) 0) (return 583)))
      (set! i (+ i 1))))
  (return 0))

;; Pack a validity/decision word with the unsigned low Java int.
(def- plan ((f i64) (v i64)) -> i64 (return (bit-or (shl (+ 1024 f) 32) (bit-and v 0xffffffff))))

;; Prior Wave 3 property rules are independent of the production staging branch.
(def- wave ((m i64) (i i64) (k i64) (v i64)) -> i64
  (let ((ints i64 (if (or (= i 18) (= i 19) (= i 20) (= i 21) (= i 22) (= i 11)) 1 0))
        (strs i64 (if (or (= i 102) (= i 106) (= i 107) (= i 103) (= i 104)) 1 0))
        (img i64 (if (or (= i 18) (= i 19) (= i 102) (= i 106) (= i 107)) 1 0)))
    (if (or (< m 0) (> m 2) (and (= m 0) (= ints 0)) (and (= m 1) (= strs 0)) (and (= ints 0) (= strs 0))) (return 0))
    (if (and (< m 2) (!= img 0) (!= k 7)) (return (bit-or (shl 1 40) 1)))
    (if (and (= m 0) (= i 20) (!= k 8) (!= k 9)) (return (bit-or (shl 1 40) 2)))
    (return
      (bit-or (shl 1 32)
        (bit-and
          (cond
            ((= m 0) v)
            ((and (= m 2) (= i 11)) 1)
            (t 0))
          0xffffffff)))))

;; Old Java staging policy, including special text, toggle, scroll and native-identity precedence.
(def- ref-stage ((m i64) (p i64) (k i64) (i i64) (v i64) (b i64) (n i64)) -> i64
  (if (and (= k 6) (or (= i 100) (= i 16) (= i 13))) (return (call-leaf plan (if (= m 2) 256 1) (if (= m 2) 3 v))))
  (if (and (= k 10) (= i 10) (!= b (if (!= v 0) 1 0))) (return (call-leaf plan 1 v)))
  (if (and (= k 8) (= i 17) (!= b v)) (return (call-leaf plan 1 v)))
  (if (= p 1)
    (let ((w i64 (call-leaf wave m i k v)))
      (if (!= (shr w 40) 0) (return (call-leaf plan 256 w)))
      (if (!= w 0) (return (call-leaf plan 3 w)))))
  (if (and (= p 2) (= i 21)) (return (call-leaf plan 1 v)))
  (if (and (= m 1) (= i 108))
    (progn (if (or (!= k 12) (= n 2)) (return (call-leaf plan 256 4)))
           (if (= n 0) (return (call-leaf plan 1 0)))))
  (if (and (= m 1) (= i 109) (!= k 12)) (return (call-leaf plan 256 5)))
  (return (call-leaf plan 0 0)))

;; Direct leaf and scalar JNI staging agree on every matrix point and fixed mutant verdict.
(def- stage-is ((m i64) (p i64) (k i64) (i i64) (v i64) (b i64) (n i64) (f i64) (val i64)) -> i64
  (let ((want i64 (call-leaf plan f val)))
    (return (if (and (= (call-leaf am_and_s_scalar 30 m p k i v b n) want)
                    (= (call-leaf am_and_s_stage m p k i v b n) want)) 0 1))))

;; All profiles, kinds, modes, valid property ranges and 96 value/prior/native combinations stay executable.
(def android_stage_cases () -> i64
  (if (!= (call-leaf stage-is 0 0 0 0 0 0 0 0 0) 0) (return 584))
  (if (!= (call-leaf stage-is 2 0 6 100 0 0 0 256 3) 0) (return 585))
  (if (!= (call-leaf stage-is 0 1 6 13 -1 0 0 1 -1) 0) (return 586))
  (if (!= (call-leaf stage-is 0 0 8 17 99 99 0 0 0) 0) (return 587))
  (if (!= (call-leaf stage-is 2 1 10 10 0 1 0 1 0) 0) (return 588))
  (if (!= (call-leaf stage-is 2 1 0 11 0 0 0 3 1) 0) (return 589))
  (if (!= (call-leaf stage-is 1 1 0 102 0 0 0 256 1) 0) (return 590))
  (if (!= (call-leaf stage-is 0 2 0 21 2 0 0 1 2) 0) (return 591))
  (if (!= (call-leaf stage-is 1 2 12 108 0 0 2 256 4) 0) (return 592))
  (if (!= (call-leaf stage-is 1 2 12 108 0 0 1 0 0) 0) (return 593))
  (if (!= (call-leaf stage-is 1 2 0 109 0 0 0 256 5) 0) (return 594))
  (let ((p i64 0))
    (while (<= p 2)
      (let ((k i64 0))
        (while (< k (if (= p 2) 13 12))
          (let ((i i64 1))
            (while (<= i 109)
              (let ((m i64 0))
                (while (<= m 2)
                  (if (and (or (= m 2) (= m (if (>= i 100) 1 0)))
                        (not (and (= i 108) (= m 2)))
                        (not
                          (and (< i 100)
                            (> i
                              (cond
                                ((= p 0) 17)
                                ((= p 1) 22)
                                (t 32)))))
                        (<= i
                          (cond
                            ((= p 0) 105)
                            ((= p 1) 107)
                            (t 109))))
                    (let ((j i64 0))
                      (while (< j 96)
                        (let* ((v i64 (if (!= m 0) 0 (if (= i 10) (mod j 2) (call-leaf w32 (call-leaf next)))))
                               (b i64 (if (< (mod j 4) 2) v (if (= k 10) (- 1 (mod j 2)) (call-leaf w32 (call-leaf next)))))
                               (n i64 (mod j 3)) (want i64 (call-leaf ref-stage m p k i v b n)))
                          (if (or (!= (call-leaf am_and_s_scalar 30 m p k i v b n) want)
                                  (!= (call-leaf am_and_s_stage m p k i v b n) want)) (return 595)))
                        (set! j (+ j 1)))))
                  (set! m (+ m 1))))
              (set! i (+ i 1))))
          (set! k (+ k 1))))
      (set! p (+ p 1))))
  (return 0))
