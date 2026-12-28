;;; Live layout leaf cases. Test storage is supplied by the target entry, not the production leaf.
;;; The fixed hashes of rows and seeded corpora are from the independent C oracle at 9f90a56d90.

;; Byte ranges: slab [0,3040), input [3104,4192), output [4200,4992), cursor/data [5000,5024).
;; Stage is written immediately before a leaf call that may trap in a planted fault.
(def- l_stage ((m (slice u8 mut)) (code i64)) -> i64 (put-u32! m 5020 code) (return 0))
(def- l_pi ((x i64)) -> (values (ptr i64 mut) i64) (return (values x 0)))
(def- l_p32 ((x i64)) -> (values (ptr u32 mut) i64) (return (values x 0)))
(def- l_p8 ((x i64)) -> (values (ptr u8 mut) i64) (return (values x 0)))

;; Keep null, wild and out-of-range arguments on the raw pointer ABI.
(def- l_flex ((src i64) (n i64) (inner i64) (gap i64) (justify i64) (dst i64)) -> i64
  (let-mv ((a (ptr i64 mut)) (_ i64)) (call-leaf l_pi src)
    (let-mv ((b (ptr i64 mut)) (_ i64)) (call-leaf l_pi dst)
      (return (call-leaf am_layout_s_flex_positions a n inner gap justify b)))))
(def- l_place ((align i64) (wrap i64) (avail i64) (gap i64) (dst i64) (n i64)) -> i64
  (let-mv ((b (ptr i64 mut)) (_ i64)) (call-leaf l_pi dst)
    (return (call-leaf am_layout_s_place_lines align wrap avail gap b n))))
(def- l_resolve ((src i64) (n i64) (inner i64) (gap i64) (sizes i64) (flags i64) (indices i64) (work i64)) -> i64
  (let-mv ((a (ptr i64 mut)) (_ i64)) (call-leaf l_pi src)
    (let-mv ((b (ptr i64 mut)) (_ i64)) (call-leaf l_pi sizes)
      (let-mv ((f (ptr u8 mut)) (_ i64)) (call-leaf l_p8 flags)
        (let-mv ((i (ptr u32 mut)) (_ i64)) (call-leaf l_p32 indices)
          (let-mv ((w (ptr i64 mut)) (_ i64)) (call-leaf l_pi work)
            (return (call-leaf am_layout_s_flex_resolve a n inner gap b f i w))))))))

;; Original xorshift64 stream. Keep draws and stage order stable to retain the seeded witnesses.
(def- l_draw ((m (slice u8 mut))) -> i64
  (let ((x i64 (load-u64 m 5000)))
    (set! x (bit-xor x (shl x 13))) (set! x (bit-xor x (shr x 7))) (set! x (bit-xor x (shl x 17)))
    (put-u64! m 5000 x) (return x)))
(def- l_rnd ((m (slice u8 mut)) (n i64)) -> i64 (return (urem (call-leaf l_draw m) n)))
(def- l_dim ((m (slice u8 mut)) (wide i64)) -> i64
  (let* ((v i64 (call-leaf l_draw m)) (k i64 (bit-and v 7)))
    (return (cond ((= wide 0) (- (urem v 511) 255)) ((= k 0) -9223372036854775808)
                  ((= k 1) 9223372036854775807) ((= k 2) 0) (t v)))))
(def- l_factor ((m (slice u8 mut))) -> i64
  (let* ((v i64 (call-leaf l_draw m)) (k i64 (bit-and v 7)))
    (return (cond ((= k 0) 0x80000000) ((= k 1) 0x7fffffff) (t (bit-and (- (urem (shr v 3) 33) 5) 0xffffffff))))))

;; A 64-bit digest of the expected return value, array slots, and untouched canaries.
(def- l_h ((m (slice u8 mut)) (v i64)) -> i64
  (let ((x i64 (* (bit-xor (load-u64 m 5008) v) 1099511628211)))
    (put-u64! m 5008 (bit-xor x (shr x 29))) (return 0)))
(def- l_done ((m (slice u8 mut)) (want i64)) -> i64
  (let ((got i64 (load-u64 m 5008)))
    (put-u64! m 5008 0) (return (if (= got want) 0 (load-u32 m 5020)))))

;; Golden vectors are stored as words and compared without consulting the live leaf.
(def- l_golden ((m (slice u8 mut)) (base i64)) -> i64
  (let* ((src i64 (+ base 3104)) (dst i64 (+ base 4200)) (j i64 0))
    (put-u64! m 3104 0) (put-u64! m 4200 -87)
    (call-leaf l_stage m 1) (if (!= (call-leaf l_flex 0 0 0 0 0 0) 0) (return 1))
    (call-leaf l_stage m 2) (if (!= (call-leaf l_flex 0 1 0 0 0 dst) -1) (return 2))
    (call-leaf l_stage m 3) (if (!= (call-leaf l_flex src 1 0 0 0 0) -1) (return 3))
    (call-leaf l_stage m 4) (if (!= (call-leaf l_flex src -1 0 0 0 dst) -1) (return 4))
    (call-leaf l_stage m 5) (if (!= (call-leaf l_flex 8 0x100000000 0 0 0 8) -1) (return 5))
    (call-leaf l_stage m 6) (if (or (!= (call-leaf l_flex src -9223372036854775808 0 0 0 dst) -1) (!= (load-u64 m 4200) -87)) (return 6))
    (call-leaf l_stage m 7) (if (!= (call-leaf l_place 3 2 100 0 0 3) 0) (return 7))
    (call-leaf l_stage m 8) (if (or (!= (call-leaf l_place 3 2 100 0 dst -1) 0) (!= (load-u64 m 4200) -87)) (return 8))
    (call-leaf l_stage m 9) (if (!= (call-leaf l_place 3 2 100 0 8 0x100000000) 0) (return 9))
    (call-leaf l_stage m 10) (if (or (!= (call-leaf l_place 3 1 100 0 dst 0) 0) (!= (load-u64 m 4200) -87)) (return 10))
    (put-u64! m 3104 4) (put-u64! m 3112 7) (put-u64! m 3120 2)
    (while (< j 6)
      (call-leaf l_stage m (+ 20 j))
      (let ((want i64 (cond ((= j 0) 0x000711) ((= j 1) 0x050c16) ((= j 2) 0x0b121c)
                            ((= j 3) 0x000d1c) ((= j 4) 0x020d1a) (t 0x030d1a))))
        (if (or (!= (call-leaf l_flex src 3 30 3 j dst) 0) (!= (load-u64 m 4200) (shr want 16))
                (!= (load-u64 m 4208) (bit-and (shr want 8) 255)) (!= (load-u64 m 4216) (bit-and want 255)))
          (return (+ 20 j))))
      (set! j (+ j 1)))
    (put-u64! m 3104 9223372036854775807) (put-u64! m 3112 1) (put-u64! m 3120 -1)
    (call-leaf l_stage m 27)
    (if (or (!= (call-leaf l_flex src 3 0 9223372036854775807 5 dst) 0) (!= (load-u64 m 4200) 0)
            (!= (load-u64 m 4208) 9223372036854775807) (!= (load-u64 m 4216) 9223372036854775807)) (return 27))
    (put-u64! m 4200 4) (put-u64! m 4208 7) (put-u64! m 4216 2)
    (call-leaf l_stage m 28)
    (if (or (!= (call-leaf l_place 5 2 30 3 dst 3) 0) (!= (load-u64 m 4224) 22)
            (!= (load-u64 m 4232) 8) (!= (load-u64 m 4240) 0) (!= (load-u64 m 4248) 8)
            (!= (load-u64 m 4256) 11) (!= (load-u64 m 4264) 5)) (return 28))
    (return 0)))

;; Initial samples and canary padding must retain the original C buffer sizes.
(def- l_sample ((m (slice u8 mut)) (base i64) (n i64) (inner i64) (gap i64) (mode i64) (wrap i64)) -> i64
  (let ((i i64 0) (words i64 (if (< wrap 0) 34 98)) (rc i64 0))
    (while (< i words)
      (put-u64! m (+ 4200 (* 8 i)) (if (and (>= wrap 0) (> i 0) (<= i n)) (load-u64 m (+ 3096 (* 8 i))) -87))
      (set! i (+ i 1)))
    (set! rc (if (< wrap 0) (call-leaf l_flex (+ base 3104) n inner gap mode (+ base 4208))
               (call-leaf l_place mode wrap inner gap (+ base 4208) n)))
    (call-leaf l_h m rc) (set! i 0)
    (while (< i words) (call-leaf l_h m (load-u64 m (+ 4200 (* 8 i)))) (set! i (+ i 1)))
    (return 0)))

;; Compare return, fuel, both ends of every array, and every flags/indices scratch slot.
(def- l_resolve_sample ((m (slice u8 mut)) (base i64) (n i64) (inner i64) (gap i64) (fuel i64) (unmetered i64)) -> i64
  (let ((i i64 0))
    (while (< i 34)
      (put-u64! m (+ 4200 (* 8 i)) -372) (put-u8! m (+ 4472 i) 175) (put-u32! m (+ 4512 (* 4 i)) 8213)
      (set! i (+ i 1)))
    (put-u64! m 4656 fuel)
    (call-leaf l_h m (call-leaf l_resolve (+ base 3104) n inner gap (+ base 4208) (+ base 4473) (+ base 4516)
                                     (if (= unmetered 0) (+ base 4656) 0)))
    (call-leaf l_h m (load-u64 m 4656)) (set! i 0)
    (while (< i 34)
      (call-leaf l_h m (load-u64 m (+ 4200 (* 8 i)))) (call-leaf l_h m (at m (+ 4472 i)))
      (call-leaf l_h m (load-u32 m (+ 4512 (* 4 i)))) (set! i (+ i 1)))
    (return 0)))

;; Preserve the exact expected failure of each resolver guard, including fuel writes.
(def- l_resolve_guards ((m (slice u8 mut)) (base i64)) -> i64
  (let ((it i64 (+ base 3104)) (w i64 (+ base 4656)) (z i64 (+ base 4208)) (f i64 (+ base 4473)) (u i64 (+ base 4516)) (rc i64 0))
    (put-u64! m 3104 2) (put-u64! m 3112 0) (put-u64! m 3120 10) (put-u64! m 3128 0x100000001)
    (put-u64! m 4656 10) (put-u64! m 4208 54) (put-u8! m 4473 91) (put-u32! m 4516 73)
    (call-leaf l_stage m 91) (if (or (!= (call-leaf l_resolve 0 0 1 0 0 0 0 w) 0) (!= (load-u64 m 4656) 10)) (return 91))
    (call-leaf l_stage m 92) (if (or (!= (call-leaf l_resolve it -1 1 0 z f u w) -1) (!= (load-u64 m 4656) 10)) (return 92))
    (call-leaf l_stage m 93) (if (or (!= (call-leaf l_resolve it 0x100000000 1 0 z f u w) -1) (!= (load-u64 m 4656) 10)) (return 93))
    (call-leaf l_stage m 94) (if (or (!= (call-leaf l_resolve 0 1 1 0 z f u w) -1) (!= (load-u64 m 4208) 54)) (return 94))
    (call-leaf l_stage m 95) (if (or (!= (call-leaf l_resolve it 1 1 0 0 f u w) -1) (!= (load-u64 m 4656) 10)) (return 95))
    (call-leaf l_stage m 96) (if (or (!= (call-leaf l_resolve it 1 1 0 z 0 u w) -1) (!= (load-u64 m 4656) 10)) (return 96))
    (call-leaf l_stage m 97) (if (or (!= (call-leaf l_resolve it 1 1 0 z f 0 w) -1) (!= (load-u64 m 4656) 10)) (return 97))
    (call-leaf l_stage m 98) (call-leaf l_resolve_sample m base 1 6 0 -1 0)
    (set! rc (call-leaf l_done m 0x7d245009952517e5)) (if (!= rc 0) (return rc))
    (call-leaf l_stage m 99) (call-leaf l_resolve_sample m base 1 6 0 1 0)
    (return (call-leaf l_done m 0x1acc95d8a2977ce1))))

;; Use the former C loop order and mix exactly the same arrays for all 40,000 seeded calls.
(def- l_corpus ((m (slice u8 mut)) (base i64) (phase i64)) -> i64
  (let ((k i64 0) (max i64 (if (= phase 202) 16000 12000)))
    (call-leaf l_stage m phase)
    (while (< k max)
      (let ((i i64 0) (n i64 0) (inner i64 0) (gap i64 0) (wide i64 (if (= (bit-and k 3) 0) 1 0)))
        (cond ((= phase 200)
               (set! n (call-leaf l_rnd m 32)) (set! inner (call-leaf l_dim m (bit-and k 1))) (set! gap (call-leaf l_dim m (bit-and k 2)))
               (while (< i 32) (put-u64! m (+ 3104 (* 8 i)) (call-leaf l_dim m (bit-and k 4))) (set! i (+ i 1)))
               (call-leaf l_sample m base n inner gap (urem k 7) -1))
              ((= phase 201)
               (set! n (call-leaf l_rnd m 32)) (set! inner (- (bit-and (call-leaf l_draw m) 0x3fffffff) 0x10000000)) (set! gap (- (call-leaf l_rnd m 61) 8))
               (while (< i 32)
                 (put-u64! m (+ 3104 (* 8 i)) (bit-and (call-leaf l_draw m) (if (= (bit-and k 1) 1) 0x1fffffff 0x1ffff)))
                 (set! i (+ i 1)))
               (call-leaf l_sample m base n inner gap (urem k 7) (urem (udiv k 7) 3)))
              (t
               (set! n (+ 1 (call-leaf l_rnd m 31))) (set! inner (call-leaf l_dim m wide)) (set! gap (call-leaf l_dim m wide))
               (while (< i n)
                 (let ((off i64 (+ 3104 (* 32 i))))
                   (put-u64! m off (call-leaf l_dim m wide)) (put-u64! m (+ off 8) (call-leaf l_dim m wide))
                   (put-u64! m (+ off 16) (call-leaf l_dim m wide)) (put-u32! m (+ off 24) (call-leaf l_factor m))
                   (put-u32! m (+ off 28) (if (= (bit-and k 1) 1) 0x7fffffff (call-leaf l_factor m))))
                 (set! i (+ i 1)))
               (call-leaf l_resolve_sample m base n inner gap (call-leaf l_rnd m 120) (if (and (= wide 0) (= (urem k 11) 0)) 1 0)))))
      (set! k (+ k 1)))
    (return (call-leaf l_done m (cond ((= phase 200) 0xa0841ea1d04d62a9) ((= phase 201) 0xffbceb8232e57bc5) (t 0x81fff0e97970e1ae))))))

;; A row has its own pin so failures keep their exact status rather than falling into a later corpus.
(def- l_row ((m (slice u8 mut)) (base i64) (code i64) (a i64) (b i64) (c i64)
             (n i64) (inner i64) (gap i64) (mode i64) (wrap i64) (want i64)) -> i64
  (call-leaf l_stage m code)
  (put-u64! m 3104 a) (put-u64! m 3112 b) (put-u64! m 3120 c)
  (call-leaf l_sample m base n inner gap mode wrap) (return (call-leaf l_done m want)))

;; Exact rows from the former oracle: exit, a, b, c, count, inner size, gap, mode, wrap, digest.
(const-table l_rows (array i64 360)
  (30 4 7 2 3 30 3 0 -1 0xda2635c1733cc2b2
   31 4 7 2 3 30 3 1 -1 0xf3d7861d85577233
   32 4 7 2 3 30 3 2 -1 0x08eb655d5285583c
   33 4 7 2 3 30 3 3 -1 0xb275e275074e3ca1
   34 4 7 2 3 30 3 4 -1 0x85fc9e7c20ad4e8d
   35 4 7 2 3 30 3 5 -1 0xfb699c285dce5a3f
   36 4 7 2 1 30 3 3 -1 0x8dca23c904916bf6
   37 0 0 0 3 11 0 4 -1 0xb1ddda2ad9e27b67
   38 0 0 0 3 8 0 4 -1 0x61790a13797d0bba
   39 0 0 0 3 11 0 5 -1 0x186911226526a0a6
   40 4 7 2 3 30 -3 2 -1 0xb423ad82781874f3
   41 0 0 0 3 9223372036854775807 4611686018427387904 2 -1 0xe6d279814a30540d
   42 9223372036854775807 0 0 3 10 -9223372036854775808 2 -1 0xe517dc07d9946e00
   43 9223372036854775807 9223372036854775807 0 3 9223372036854775807 0 0 -1 0xb47f432751b41470
   44 -9223372036854775808 -9223372036854775808 5 3 0 0 2 -1 0x62fe62f05b16f9a7
   45 -10 0 0 3 9223372036854775807 0 2 -1 0x476840db4ae299dd
   46 4 7 2 3 19 3 2 -1 0xda2635c1733cc2b2
   47 4 7 2 3 24 3 3 -1 0x18ad2e90a42f7ae6
   48 4 7 2 3 30 3 6 -1 0xda2635c1733cc2b2
   49 5 6 7 2 40 2 4 -1 0xe7532198fc69cff5
   50 5 6 7 3 29 1 5 -1 0xfab7e71a43f129da
   70 4 7 2 3 30 3 0 1 0xd065aa6e85878ed4
   71 4 7 2 3 30 3 1 1 0xd08a9a5ea1f84c88
   72 4 7 2 3 30 3 2 1 0xf43388aec88b8e88
   73 4 7 2 3 30 3 3 1 0xbc198594554febe7
   74 4 7 2 3 30 3 4 1 0x44ba8f972949ec8b
   75 4 7 2 3 30 3 5 1 0xce3c7d7a01ae45e7
   76 4 7 2 3 30 3 0 2 0x56be3b13532d99ab
   77 4 7 2 3 30 3 3 2 0xd84cb7f19bd15e39
   78 4 7 2 3 30 3 5 2 0x6f647bce74e8347b
   79 4 7 2 1 30 3 3 1 0x45ecd6d50556f812
   80 4 7 2 3 10 3 2 1 0xd065aa6e85878ed4
   81 4 7 2 3 10 3 5 2 0x56be3b13532d99ab
   82 4 7 2 3 30 3 6 1 0xd065aa6e85878ed4
   83 4 7 2 3 30 3 2 0 0xf43388aec88b8e88
   84 5 6 7 2 40 2 4 2 0x4676399a6c41b980))

;; Replay whole rows in [from, end), given as offsets into l_rows.
(def- l_check_rows ((m (slice u8 mut)) (base i64) (from i64) (end i64)) -> i64
  (let ((i i64 from))
    (while (< i end)
      (let ((rc i64 (call-leaf l_row m base (table-ref l_rows i) (table-ref l_rows (+ i 1)) (table-ref l_rows (+ i 2))
                              (table-ref l_rows (+ i 3)) (table-ref l_rows (+ i 4)) (table-ref l_rows (+ i 5))
                              (table-ref l_rows (+ i 6)) (table-ref l_rows (+ i 7)) (table-ref l_rows (+ i 8))
                              (table-ref l_rows (+ i 9)))))
        (if (!= rc 0) (return rc)))
      (set! i (+ i 10)))
    (return 0)))
