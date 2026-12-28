;;; Cases for the turn and event leaves of lib/touch/am_core_leaf_s.aln. test_runtime_leaf_s.aln appends this file to
;;; that source, so the host, QEMU and Wasm32 objects run the same cases. The pins are the digests of the C code the
;;; leaves replaced (am_runtime.c of 8c59a84a) over these cases. Every other expected value is spelled out.
;;;
;;; g holds the generator state and the digest. app is the committed part of AmApp from code_active on, turn is AmTurn,
;;; x and y are scratch, and none is a slice at address 0. Turn offsets are those of a 64-bit target; `tp` maps them.

(const-table Words (array u32 8) (0 1 2 0xffffffff 0x7fffffff 0x80000000 0xfffffeff 0xffffff00))
(const-table Fasts (array u32 5) (0 1 2 3 200))
(const-table BadSizes (array u32 5) (0x20000000 0xffffffff 0x80000000 0x40000000 0x20000001))
(const-table ViewKinds (array u32 8) (0 4 4 8 8 9 10 0x18))
(const-table FrameSeqs (array u32 4) (0xfffffefe 0xfffffeff 0xffffff00 0xffffffff))
(const-table Speeds (array u32 15)
  (0 0xffffffff 255 256 511 512 513 767 768 0x7fffffff 0x80000000 0xffffff00 0xfffffe00 0xfffffe01 0xfffffd00))
(const-table NewSpeeds (array u32 6) (0 0xffffffff 256 512 0x80000000 0xffffff01))
(const-table Heights (array u32 5) (0 1 15 20 0xffffffff))
(const-table RowHeights (array u32 9) (0 1 7 10 10 10 0xfffffff6 0xffffffff 0x80000000))
(const-table Epochs (array u32 4) (17 23 0 0x80000017))
;; Entry count, then its capacity at a minimum of 8 and of 16. A 32-bit doubling loop wraps on the later rows.
(const-table Capacities (array i64 72)
  (0 8 16 1 8 16 4 8 16 5 16 16 8 16 16 9 32 32 512 1024 1024 513 2048 2048
   0x20000000 0x40000000 0x40000000 0x20000001 0x80000000 0x80000000 0x3fffffff 0x80000000 0x80000000
   0x40000000 0x80000000 0x80000000 0x40000001 0 0 0x7fffffff 0 0 0x80000000 0 0 0x80000001 0 0 0xc0000000 0 0
   0xffffffff 0 0 0x100000000 0 0 0x100000001 0 0 9223372036854775807 0 0 -9223372036854775808 0 0
   -9223372036854775807 0 0 -1 0 0))
;; Directed scroll windows with rows of 10 in a viewport of 15: offset before, offset asked for, rows, row height,
;; velocity before and after, and the result.
(const-table Windows (array i64 126)
  ;; First and last visible row, and the end clamped to the number of rows.
  (42 44 20 10 0 0 1 39 41 20 10 0 0 0 44 46 20 10 0 0 0
   44 46 6 10 0 0 1 44 46 5 10 0 0 1 44 46 7 10 0 0 0 39 40 5 10 0 0 0
   ;; Row heights that are not positive, then velocity bands of 256.
   42 42 20 -10 0 0 0 42 42 20 0 0 0 0 42 42 20 -2147483648 0 0 0
   42 44 20 10 255 256 0 42 44 20 10 512 767 1 42 44 20 10 512 768 0 42 44 20 10 -300 300 1
   ;; A negative offset clamps to zero without a new generation.
   3 -1 20 10 0 0 1 3 -9223372036854775808 20 10 0 0 1
   ;; A row that leaves at the top, and a viewport that ends exactly on a row.
   9 10 20 10 0 0 0 45 46 20 10 0 0 0))
(const-table Pins (array u64 11)
  (0xba97e827c258c03f 0x00e2db87f9262143 0x2f6bcc816eb88f68 0x1121997ee8f373dc
   0x9873b200e908b386 0x3df07e1e3542d615 0xea1b272892085f16 0x3a0554c3fcbbf1ce
   0x2ad4b9006469a711 0x979c864ccef09daa 0xfbb2f2598e13919e))

;; Next xorshift64 value, cut to 32 bits.
(def- rnd ((g (slice u8 mut))) -> i64
  (let ((x i64 (load-u64 g 0)))
    (set! x (bit-xor x (shl x 13)))
    (set! x (bit-xor x (shr x 7)))
    (set! x (bit-xor x (shl x 17)))
    (put-u64! g 0 x)
    (return (bit-and (shr x 20) 4294967295))))

;; A value below n, and 1 in one of n cases.
(def- below ((g (slice u8 mut)) (n i64)) -> i64 (return (urem (call-leaf rnd g) n)))
(def- one-in ((g (slice u8 mut)) (n i64)) -> i64 (return (if (= (call-leaf below g n) 0) 1 0)))

;; A 32-bit word, often on a limit.
(def- word ((g (slice u8 mut))) -> i64
  (if (= (call-leaf below g 3) 0) (return (table-ref Words (call-leaf below g 8))))
  (return (call-leaf rnd g)))

;; Two random words as one.
(def- wide ((g (slice u8 mut))) -> i64
  (let ((high i64 (shl (call-leaf rnd g) 32))) (return (bit-or high (call-leaf rnd g)))))

;; Fold v into the digest h.
(def- fold ((h i64) (v i64)) -> i64
  (let ((x i64 (* (bit-xor h v) 0x100000001b3))) (return (bit-xor x (shr x 29)))))
(def- mix ((g (slice u8 mut)) (v i64)) -> i64
  (put-u64! g 8 (call-leaf fold (load-u64 g 8) v))
  (return 0))

;; Digest of a slice whose length is a multiple of 4.
(def- hash ((s (slice u8))) -> i64
  (let ((h i64 0) (i i64 0))
    (while (<= (+ i 4) (len s))
      (set! h (call-leaf fold h (load-u32 s i)))
      (set! i (+ i 4)))
    (return h)))

;; Store the low 32 bits of v.
(def- p32 ((s (slice u8 mut)) (i i64) (v i64)) -> i64
  (put-u32! s i (bit-and v 4294967295))
  (return 0))

;; Bytes of a pointer, and the offset of a turn field: from 128 on, only the size_t before it moves.
(def- wordsize () -> i64 (return (sizeof AmRuntimeWord)))
(def- tp ((at i64)) -> i64 (return (if (< at 128) at (+ (- at 8) (sizeof AmRuntimeWord)))))
(def- tput ((turn (slice u8 mut)) (at i64) (v i64)) -> i64 (return (call-leaf p32 turn (call-leaf tp at) v)))
(def- tput8 ((turn (slice u8 mut)) (at i64) (v i64)) -> i64
  (put-u8! turn (call-leaf tp at) v)
  (return 0))

;; Digest of the committed fields and the turn. A 64-bit turn has a high half of the watermark at 124, which stays 0.
(def- snap ((app (slice u8)) (turn (slice u8))) -> i64
  (let ((h i64 (call-leaf hash app)) (i i64 0))
    (while (< i 2236)
      (if (!= i 124) (set! h (call-leaf fold h (load-u32 turn (call-leaf tp i))))
        (if (= (call-leaf wordsize) 8) (set! h (bit-xor h (load-u32 turn 124)))))
      (set! i (+ i 4)))
    (return h)))

;; Address 0 is readable on Wasm32, where the link leaves the unused end of the stack. With valid input there, a leaf
;; without its null check succeeds.
(def- mirror ((none (slice u8 mut)) (s (slice u8))) -> i64
  (if (= (call-leaf wordsize) 4) (slice-memcpy! none 0 s 0 (len s)))
  (return 0))

;; Random committed fields and turn.
(def- fill ((g (slice u8 mut)) (app (slice u8 mut)) (turn (slice u8 mut))) -> i64
  (let ((i i64 0) (w i64 0))
    (while (< i 2172)
      (put-u32! app i (call-leaf word g))
      (set! i (+ i 4)))
    (set! i 0)
    (while (< i 2236)
      (set! w (call-leaf word g))
      (if (!= i 124) (call-leaf tput turn i w) (if (= (call-leaf wordsize) 8) (put-u32! turn 124 0)))
      (set! i (+ i 4)))
    ;; Flags hold 0 or 1.
    (set! i 16)
    (while (< i 19)
      (put-u8! app i (call-leaf below g 2))
      (set! i (+ i 1)))
    (put-u8! app 2144 (call-leaf below g 2))
    (put-u8! app 19 (call-leaf below g 4))
    (put-u32! app 2168 (call-leaf below g 4))
    (set! i 16)
    (while (< i 22)
      (put-u8! turn i (call-leaf below g 2))
      (set! i (+ i 1)))
    (call-leaf tput8 turn 2232 (call-leaf below g 2))
    (return (call-leaf tput8 turn 2235 (table-ref Fasts (call-leaf below g 5))))))

;; Write one event record.
(def- event ((y (slice u8 mut)) (at i64) (kind i64) (when i64) (aux i64) (epoch i64)) -> i64
  (slice-memset! y at 0 64)
  (put-u8! y at kind)
  (put-u32! y (+ at 12) when)
  (put-u32! y (+ at 44) epoch)
  (put-u32! y (+ at 52) aux)
  (return 0))

;; A random batch for committed epochs 17, 12 and 23: header at x, records at y.
(def- batch ((g (slice u8 mut)) (app (slice u8 mut)) (x (slice u8 mut)) (y (slice u8 mut))) -> i64
  (let ((pair i64 (call-leaf below g 2)) (count i64 0) (k i64 0) (kind i64 0) (when i64 0) (aux i64 0))
    (put-u8! app 19 (call-leaf below g 4))
    (put-u8! app 16 (- 1 (call-leaf one-in g 3)))
    (put-u8! app 2144 (call-leaf below g 2))
    (put-u32! app 20 17)
    (put-u32! app 32 12)
    (put-u32! app 28 23)
    (put-u32! app 2136 (+ 17 (call-leaf below g 2)))
    (put-u32! app 2140 (+ 12 (call-leaf below g 2)))
    (set! k (call-leaf below g 4))
    (put-u32! x 0 (if (= (call-leaf one-in g 20) 1) (+ k 4) k))
    (put-u32! x 4 (+ 17 (call-leaf one-in g 3)))
    (put-u32! x 8 (+ 12 (call-leaf one-in g 3)))
    (set! count (if (= (call-leaf one-in g 200) 1) (+ 1000 (call-leaf below g 26)) (call-leaf below g 4)))
    (if (= pair 1) (set! count 2))
    (put-u32! x 12 count)
    (set! k 0)
    (while (and (< k count) (< k 1024))
      (set! kind (call-leaf below g 24))
      (if (= (call-leaf one-in g 12) 1) (set! kind (+ kind 64)))
      (if (and (> count 4) (!= (call-leaf below g 700) 0)) (set! kind 2))
      (if (and (= pair 1) (!= (call-leaf below g 12) 0)) (set! kind (if (= k 0) 1 13)))
      (set! when (+ 4 (call-leaf one-in g 8)))
      (set! aux (+ 7 (call-leaf one-in g 8)))
      (call-leaf event y (shl k 6) kind when aux (+ 23 (call-leaf one-in g 8)))
      (set! k (+ k 1)))
    (return 0)))

;; 1: batch classification.
(def- batches ((g (slice u8 mut)) (app (slice u8 mut)) (x (slice u8 mut)) (y (slice u8 mut)) (none (slice u8 mut)))
  -> i64
  (let ((i i64 0))
    (slice-sub hdr x 0 16)
    (slice-sub recs y 0 65536)
    (while (< i 40000)
      (call-leaf batch g app x y)
      (call-leaf mix g (call-leaf am_core_s_batch_route app hdr recs))
      (set! i (+ i 1)))
    ;; One tap in sync with the committed tree may reach the UI.
    (put-u8! app 19 2)
    (put-u32! x 0 0)
    (put-u32! x 4 17)
    (put-u32! x 8 12)
    (put-u32! x 12 1)
    (call-leaf event y 0 2 0 0 0)
    (slice-sub app-min app 0 2148)
    (slice-sub app-short app 0 2147)
    (slice-sub hdr-short x 0 15)
    (slice-sub recs-short y 0 65535)
    (slice-sub rec y 0 64)
    (slice-sub none-app none 0 2172)
    (slice-sub none-hdr none 0 16)
    (slice-sub none-recs none 0 65536)
    (if (!= (call-leaf am_core_s_batch_route app hdr recs) 8) (return 1))
    (if (!= (call-leaf am_core_s_batch_route app-min hdr recs) 8) (return 1))
    (if (!= (call-leaf am_core_s_batch_route app-short hdr recs) -1) (return 1))
    (if (!= (call-leaf am_core_s_batch_route app hdr-short recs) -1) (return 1))
    (if (!= (call-leaf am_core_s_batch_route app hdr recs-short) -1) (return 1))
    (call-leaf mirror none app)
    (if (!= (call-leaf am_core_s_batch_route none-app hdr recs) -1) (return 1))
    (call-leaf mirror none hdr)
    (if (!= (call-leaf am_core_s_batch_route app none-hdr recs) -1) (return 1))
    (call-leaf mirror none rec)
    (if (!= (call-leaf am_core_s_batch_route app hdr none-recs) -1) (return 1))
    (put-u32! x 12 1025)
    (return (if (= (call-leaf am_core_s_batch_route app hdr recs) -1) 0 1))))

;; 2: completion lookup and retirement. A slot is a kind, three bytes of padding that must survive, and an ID.
(def- completions ((g (slice u8 mut)) (y (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((i i64 0) (k i64 0) (count i64 0) (base i64 0) (kind i64 0) (id i64 0) (retire i64 0))
    (slice-sub slots y 0 2048)
    (while (< i 20000)
      (set! count (if (= (call-leaf one-in g 16) 1) (- 256 (call-leaf below g 2)) (call-leaf below g 9)))
      (set! base (call-leaf word g))
      (set! k 0)
      (while (and (< k 256) (< k (+ count 2)))
        (set! kind (+ 8 (call-leaf below g 2)))
        (put-u32! slots (shl k 3) (bit-or kind (bit-and (call-leaf rnd g) 0xffffff00)))
        (call-leaf p32 slots (+ (shl k 3) 4) (+ base (call-leaf below g (+ count 2))))
        (set! k (+ k 1)))
      (set! kind (+ 7 (call-leaf below g 3)))
      (set! id (bit-and (+ base (call-leaf below g (+ count 3))) 4294967295))
      (set! retire (call-leaf below g 2))
      (call-leaf mix g (call-leaf am_core_s_async slots count kind id retire))
      (call-leaf mix g (call-leaf hash slots))
      (set! i (+ i 1)))
    (slice-sub short y 0 2047)
    (slice-sub none-slots none 0 2048)
    (put-u64! slots 0 0x100000008)
    (call-leaf mirror none slots)
    (if (!= (call-leaf am_core_s_async none-slots 1 8 1 1) -1) (return 1))
    (if (!= (call-leaf am_core_s_async short 1 8 1 1) -1) (return 1))
    (if (!= (call-leaf am_core_s_async slots 257 8 1 1) -1) (return 1))
    (if (!= (call-leaf am_core_s_async slots -1 8 1 1) -1) (return 1))
    (return (call-leaf am_core_s_async slots 1 8 1 0))))

;; 3: table capacities, against the table above and a doubling loop.
(def- capacities ((g (slice u8 mut))) -> i64
  (let ((i i64 0) (n i64 0) (low i64 0) (cap i64 0))
    (while (< i 72)
      (set! n (table-ref Capacities i))
      (if (!= (call-leaf am_core_s_table_cap n 8) (table-ref Capacities (+ i 1))) (return 1))
      (if (!= (call-leaf am_core_s_table_cap n 16) (table-ref Capacities (+ i 2))) (return 1))
      (set! i (+ i 3)))
    (set! i 0)
    (while (< i 40000)
      (set! low (call-leaf below g 32))
      (set! n (if (< i 5000) i (bit-and (shr (call-leaf rnd g) low) 0x3fffffff)))
      (set! low (shl 8 (call-leaf below g 2)))
      (set! cap low)
      (while (< cap (shl n 1)) (set! cap (shl cap 1)))
      (if (!= (call-leaf am_core_s_table_cap n low) cap) (return 1))
      (call-leaf mix g cap)
      (set! i (+ i 1)))
    (return 0)))

;; Write one measurement reply at x, and one 40-byte request at y.
(def- reply ((x (slice u8 mut)) (k i64) (id i64) (w i64) (h i64)) -> i64
  (let ((p i64 (+ 24 (* k 12))))
    (call-leaf p32 x p id)
    (put-u32! x (+ p 4) w)
    (put-u32! x (+ p 8) h)
    (return 0)))
(def- request ((y (slice u8 mut)) (k i64) (id i64) (answered i64)) -> i64
  (let ((p i64 (* k 40)))
    (slice-memset! y p 0 40)
    (call-leaf p32 y p id)
    (put-u32! y (+ p 32) answered)
    (return 0)))

;; A Q4 length, one time in six the largest.
(def- q4 ((g (slice u8 mut))) -> i64
  (if (= (call-leaf below g 6) 0) (return 0x1fffffff))
  (return (bit-and (call-leaf rnd g) 0x1fffffff)))

;; A batch of requests with rotated replies, half of them with one fault. Return the number of requests.
(def- reply-batch ((g (slice u8 mut)) (x (slice u8 mut)) (y (slice u8 mut))) -> i64
  (let ((count i64 (if (= (call-leaf one-in g 400) 1) 512 (call-leaf below g 9))) (first i64 (call-leaf rnd g))
        (turn i64 (call-leaf rnd g)) (k i64 0) (p i64 0) (w i64 0) (bad i64 0) (kind i64 0))
    (if (= (call-leaf one-in g 3) 1) (set! first (- 4294967295 (call-leaf below g 6))))
    (put-u32! x 20 count)
    (while (< k count)
      (call-leaf request y k (+ first k) (call-leaf word g))
      (put-u16! y (+ (* k 40) 4) 3)
      (put-u32! y (+ (* k 40) 20) (call-leaf rnd g))
      (put-u64! y (+ (* k 40) 24) (call-leaf wide g))
      (set! w (call-leaf q4 g))
      (call-leaf reply x k (+ first (urem (+ k (urem turn count)) count)) w (call-leaf q4 g))
      (set! k (+ k 1)))
    (if (or (= count 0) (= (call-leaf below g 2) 0)) (return count))
    (set! k (call-leaf below g count))
    (set! p (+ 24 (* k 12)))
    (set! bad (table-ref BadSizes (call-leaf below g 5)))
    (set! kind (call-leaf below g 5))
    (cond
      ((= kind 0) (put-u32! x (+ p 4) bad))
      ((= kind 1) (put-u32! x (+ p 8) bad))
      ((= kind 2) (call-leaf p32 x p (+ first (call-leaf below g count))))
      ((= kind 3) (call-leaf p32 x p (+ first (if (= (call-leaf below g 2) 0) count -1))))
      (t (call-leaf p32 y (* k 40) (+ (load-u32 y (* k 40)) (+ 1 (call-leaf below g 2))))))
    (return count)))

;; 4: measurement replies.
(def- replies ((g (slice u8 mut)) (x (slice u8 mut)) (y (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((i i64 0) (n i64 0))
    (while (< i 20000)
      (set! n (call-leaf reply-batch g x y))
      (slice-sub reqs y 0 (* n 40))
      (slice-sub answers x 0 (+ 24 (* n 12)))
      (call-leaf mix g (call-leaf am_core_s_measure_replies reqs answers))
      (call-leaf mix g (call-leaf hash reqs))
      (set! i (+ i 1)))
    (slice-sub req y 0 40)
    (slice-sub one x 0 36)
    (put-u32! x 20 1)
    ;; The largest width and height are valid, and one more is not.
    (set! i 0)
    (while (< i 4)
      (call-leaf request y 0 9 5)
      (call-leaf reply x 0 9 (+ 536870911 (bit-and i 1)) (+ 536870911 (shr i 1)))
      (if (!= (call-leaf am_core_s_measure_replies req one) (if (= i 0) 0 -1)) (return 1))
      (if (!= (load-u32 y 32) 0) (return 1))
      (set! i (+ i 1)))
    ;; A refused shape leaves the answer mark alone.
    (call-leaf reply x 0 9 1 1)
    (put-u32! y 32 5)
    (slice-sub none-req none 0 40)
    (slice-sub none-one none 0 36)
    (slice-sub req-short y 0 39)
    (slice-sub req-two y 0 80)
    (slice-sub one-short x 0 35)
    (slice-sub one-tiny x 0 23)
    (call-leaf mirror none req)
    (if (!= (call-leaf am_core_s_measure_replies none-req one) -1) (return 1))
    (call-leaf mirror none one)
    (if (!= (call-leaf am_core_s_measure_replies req none-one) -1) (return 1))
    (if (!= (call-leaf am_core_s_measure_replies req-short one) -1) (return 1))
    (if (!= (call-leaf am_core_s_measure_replies req-two one) -1) (return 1))
    (if (!= (call-leaf am_core_s_measure_replies req one-short) -1) (return 1))
    (if (!= (call-leaf am_core_s_measure_replies req one-tiny) -1) (return 1))
    (if (!= (load-u32 y 32) 5) (return 1))
    ;; Every ID and size of a batch past the limit is right, so only the count can refuse it.
    (put-u32! x 20 513)
    (set! i 0)
    (while (< i 513)
      (call-leaf request y i (+ 9 i) 0)
      (call-leaf reply x i (+ 9 i) 1 1)
      (set! i (+ i 1)))
    (slice-sub many y 0 20520)
    (slice-sub too-many x 0 6180)
    (return (if (= (call-leaf am_core_s_measure_replies many too-many) -1) 0 1))))

;; 5: turn staging.
(def- begins ((g (slice u8 mut)) (app (slice u8 mut)) (turn (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((i i64 0) (kind i64 0) (before i64 0) (word i64 (call-leaf wordsize)))
    (while (< i 6000)
      (call-leaf fill g app turn)
      (put-u32! app 84 (if (= (call-leaf one-in g 8) 1) 256 (call-leaf below g 257)))
      (if (= (call-leaf one-in g 3) 1) (put-u64! app 2160 (- -1 (call-leaf below g 2))))
      ;; The kind keeps its low 32 bits.
      (set! kind (call-leaf below g 4))
      (if (= (call-leaf one-in g 8) 1) (set! kind (- (* (call-leaf below g 2) 7) 1)))
      (if (= (call-leaf one-in g 8) 1) (set! kind (bit-or kind 0x10000000000)))
      (if (!= (call-leaf am_core_s_turn_begin app turn kind) 0) (return 1))
      (call-leaf mix g (call-leaf snap app turn))
      (set! i (+ i 1)))
    (call-leaf fill g app turn)
    (put-u32! app 84 0)
    (slice-sub app-min app 0 2168)
    (slice-sub turn-min turn 0 (+ 2216 word))
    (if (!= (call-leaf am_core_s_turn_begin app-min turn-min 0) 0) (return 1))
    (call-leaf mix g (call-leaf snap app turn))
    (set! before (call-leaf snap app turn))
    (slice-sub app-short app 0 2167)
    (slice-sub turn-short turn 0 (+ 2215 word))
    (slice-sub none-app none 0 2172)
    (slice-sub none-turn none 0 (len turn))
    (call-leaf mirror none app)
    (if (!= (call-leaf am_core_s_turn_begin none-app turn 0) -1) (return 1))
    (call-leaf mirror none turn)
    (if (!= (call-leaf am_core_s_turn_begin app none-turn 0) -1) (return 1))
    (if (!= (call-leaf am_core_s_turn_begin app-short turn 0) -1) (return 1))
    (if (!= (call-leaf am_core_s_turn_begin app turn-short 0) -1) (return 1))
    (if (!= (call-leaf snap app turn) before) (return 1))
    ;; The queue holds 256 completions.
    (put-u32! app 84 257)
    (set! before (call-leaf snap app turn))
    (if (!= (call-leaf am_core_s_turn_begin app turn 0) -1) (return 1))
    (return (if (= (call-leaf snap app turn) before) 0 1))))

;; A token: 0, 5 or 5 with bit 32 set.
(def- token ((g (slice u8 mut))) -> i64
  (if (= (call-leaf below g 8) 0) (return 0))
  (return (+ 5 (shl (call-leaf below g 2) 32))))

;; 6: transition guards.
(def- guards ((g (slice u8 mut)) (app (slice u8 mut)) (turn (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((i i64 0) (tok i64 0) (op i64 0) (mode i64 0))
    (while (< i 40000)
      (put-u32! app 2168 (call-leaf below g 4))
      (put-u8! app 18 (call-leaf below g 2))
      (put-u32! app 0 (call-leaf below g 2))
      (put-u32! turn 36 (call-leaf below g 2))
      (put-u64! turn 8 (call-leaf token g))
      (set! tok (call-leaf token g))
      (if (= (call-leaf below g 9) 0) (set! tok (+ tok 1)))
      (set! op (call-leaf below g 5))
      (set! mode (- (call-leaf below g 5) 1))
      (if (= op 1) (set! mode 0))
      (call-leaf mix g (call-leaf am_core_s_turn_guard app turn op tok mode))
      (set! i (+ i 1)))
    ;; A commit that changes the code slot passes, unless the build is AOT-only.
    (put-u32! app 2168 2)
    (put-u64! turn 8 5)
    (put-u32! app 0 0)
    (put-u32! turn 36 1)
    (slice-sub turn-min turn 0 40)
    (slice-sub turn-short turn 0 39)
    (slice-sub app-short app 0 2171)
    (slice-sub none-app none 0 2172)
    (slice-sub none-turn none 0 (len turn))
    (if (!= (call-leaf am_core_s_turn_guard app turn 2 5 0) 0) (return 1))
    (if (!= (call-leaf am_core_s_turn_guard app turn 2 5 1) -1) (return 1))
    (if (!= (call-leaf am_core_s_turn_guard app turn-min 2 5 0) 0) (return 1))
    (if (!= (call-leaf am_core_s_turn_guard app turn-short 2 5 0) -1) (return 1))
    (if (!= (call-leaf am_core_s_turn_guard app-short turn 2 5 0) -1) (return 1))
    (call-leaf mirror none app)
    (if (!= (call-leaf am_core_s_turn_guard none-app turn 2 5 0) -1) (return 1))
    (call-leaf mirror none turn)
    (return (if (= (call-leaf am_core_s_turn_guard app none-turn 2 5 0) -1) 0 1))))

;; Commit an in-place scroll with one unusable argument, numbered by k, and return the status.
(def- commit-bad ((k i64) (app (slice u8 mut)) (turn (slice u8 mut)) (node (slice u8 mut)) (scroll (slice u8))
                  (none (slice u8 mut))) -> i64
  (let ((whole i64 (len turn)) (word i64 (call-leaf wordsize)))
    (slice-sub none-node none 0 144)
    (slice-sub none-scroll none 0 32)
    (slice-sub none-app none 0 2172)
    (slice-sub none-turn none 0 whole)
    (slice-sub empty none 0 0)
    (slice-sub node-short node 0 111)
    (slice-sub scroll-short scroll 0 27)
    (slice-sub app-short app 0 2171)
    (slice-sub turn-short turn 0 (+ 2227 word))
    (cond
      ((= k 0) (return (call-leaf am_core_s_turn_commit app turn empty scroll)))
      ((= k 1)
       (call-leaf mirror none node)
       (return (call-leaf am_core_s_turn_commit app turn none-node scroll)))
      ((= k 2) (return (call-leaf am_core_s_turn_commit app turn node-short scroll)))
      ((= k 3)
       (call-leaf mirror none scroll)
       (return (call-leaf am_core_s_turn_commit app turn node none-scroll)))
      ((= k 4) (return (call-leaf am_core_s_turn_commit app turn node empty)))
      ((= k 5) (return (call-leaf am_core_s_turn_commit app turn node scroll-short)))
      ((= k 6)
       (call-leaf mirror none app)
       (return (call-leaf am_core_s_turn_commit none-app turn node scroll)))
      ((= k 7)
       (call-leaf mirror none turn)
       (return (call-leaf am_core_s_turn_commit app none-turn node scroll)))
      ((= k 8) (return (call-leaf am_core_s_turn_commit app-short turn node scroll))))
    (return (call-leaf am_core_s_turn_commit app turn-short node scroll))))

;; A random tree node at x and staged scroll at y.
(def- scrolled ((g (slice u8 mut)) (x (slice u8 mut)) (y (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (< i 144)
      (put-u32! x i (call-leaf rnd g))
      (set! i (+ i 4)))
    (put-u64! y 0 (call-leaf rnd g))
    (put-u64! y 8 (call-leaf wide g))
    (put-u32! y 16 (shr (call-leaf rnd g) 1))
    (put-u32! y 20 (call-leaf rnd g))
    (put-u64! y 24 (call-leaf rnd g))
    (return 0)))

;; 7: turn commits. A refused one must change nothing.
(def- commits ((g (slice u8 mut)) (app (slice u8 mut)) (turn (slice u8 mut)) (x (slice u8 mut)) (y (slice u8 mut))
               (none (slice u8 mut))) -> i64
  (let ((i i64 0) (k i64 0) (rc i64 0) (before i64 0) (at-node i64 0) (word i64 (call-leaf wordsize)))
    (slice-sub node x 0 144)
    (slice-sub scroll y 0 32)
    (slice-sub empty none 0 0)
    (while (< i 12000)
      (call-leaf fill g app turn)
      (if (= (call-leaf below g 2) 0) (call-leaf tput turn 2208 0))
      (call-leaf scrolled g x y)
      ;; The runtime passes no node unless the scroll is applied in place.
      (if (and (= (load-u8 turn 20) 1) (>= (load-u8 turn (call-leaf tp 2235)) 2))
        (set! rc (call-leaf am_core_s_turn_commit app turn node scroll))
        (set! rc (call-leaf am_core_s_turn_commit app turn empty scroll)))
      (if (!= rc 0) (return 1))
      (call-leaf mix g (call-leaf snap app turn))
      (call-leaf mix g (call-leaf hash node))
      (set! i (+ i 1)))
    (set! i 2)
    (while (< i 4)
      (call-leaf fill g app turn)
      (put-u8! turn 20 1)
      (call-leaf tput8 turn 2235 i)
      (call-leaf p32 turn 40 (+ (load-u32 app 36) 1))
      (set! before (call-leaf snap app turn))
      (set! at-node (call-leaf hash node))
      (set! k 0)
      (while (< k 10)
        (if (!= (call-leaf commit-bad k app turn node scroll none) -1) (return 1))
        (if (or (!= (call-leaf snap app turn) before) (!= (call-leaf hash node) at-node)) (return 1))
        (set! k (+ k 1)))
      (slice-sub turn-min turn 0 (+ 2228 word))
      (slice-sub node-min x 0 112)
      (slice-sub scroll-min y 0 28)
      (if (!= (call-leaf am_core_s_turn_commit app turn-min node-min scroll-min) 0) (return 1))
      (if (or (!= (load-u32 app 20) (load-u32 turn 24)) (!= (load-u64 x 104) (load-u64 y 8))) (return 1))
      (set! i (+ i 1)))
    (return 0)))

;; A negative node length, which no slice here can have, goes through the C ABI. runtime_leaf_driver.aln stages an
;; in-place scroll with the first function, asks for the commit, and checks with the second that nothing changed.
(def am_core_t_in_place ((g (slice u8 mut)) (app (slice u8 mut)) (turn (slice u8 mut)) (x (slice u8 mut))
                         (y (slice u8 mut)) (fast i64)) -> i64
  (slice-sub node x 0 144)
  (call-leaf fill g app turn)
  (call-leaf scrolled g x y)
  (put-u8! turn 20 1)
  (call-leaf tput8 turn 2235 fast)
  (put-u64! g 8 (call-leaf fold (call-leaf snap app turn) (call-leaf hash node)))
  (return 0))
(def am_core_t_untouched ((g (slice u8)) (app (slice u8)) (turn (slice u8)) (x (slice u8))) -> i64
  (slice-sub node x 0 144)
  (return (if (= (call-leaf fold (call-leaf snap app turn) (call-leaf hash node)) (load-u64 g 8)) 1 0)))

;; 8: rollback.
(def- finishes ((g (slice u8 mut)) (app (slice u8 mut)) (turn (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((i i64 0) (before i64 0))
    (while (< i 4000)
      (call-leaf fill g app turn)
      (if (!= (call-leaf am_core_s_turn_finish app turn) 0) (return 1))
      (call-leaf mix g (call-leaf snap app turn))
      (set! i (+ i 1)))
    (call-leaf fill g app turn)
    (put-u32! app 2168 2)
    (put-u64! turn 8 9)
    (set! before (call-leaf snap app turn))
    (slice-sub none-app none 0 2172)
    (slice-sub none-turn none 0 (len turn))
    (slice-sub app-short app 0 2171)
    (slice-sub turn-short turn 0 19)
    (slice-sub turn-min turn 0 20)
    (call-leaf mirror none app)
    (if (!= (call-leaf am_core_s_turn_finish none-app turn) -1) (return 1))
    (call-leaf mirror none turn)
    (if (!= (call-leaf am_core_s_turn_finish app none-turn) -1) (return 1))
    (if (!= (call-leaf am_core_s_turn_finish app-short turn) -1) (return 1))
    (if (!= (call-leaf am_core_s_turn_finish app turn-short) -1) (return 1))
    (if (!= (call-leaf snap app turn) before) (return 1))
    (if (!= (call-leaf am_core_s_turn_finish app turn-min) 0) (return 1))
    (return (load-u32 app 2168))))

;; Write one tree node: kind, node ID and list ID.
(def- view ((x (slice u8 mut)) (k i64) (kind i64) (id i64) (list i64)) -> i64
  (let ((p i64 (+ 64 (* k 144))))
    (slice-memset! x p 0 144)
    (put-u8! x (+ p 32) kind)
    (put-u32! x (+ p 8) id)
    (put-u32! x (+ p 40) list)
    (return 0)))

;; A rare nonzero word.
(def- rarely ((g (slice u8 mut))) -> i64
  (if (= (call-leaf below g 24) 0) (return (call-leaf word g)))
  (return 0))

;; Random staged counts and a tree of up to six nodes at x. Return the committed frame number.
(def- scroll-tree ((g (slice u8 mut)) (turn (slice u8 mut)) (x (slice u8 mut))) -> i64
  (let ((lists i64 (call-leaf below g 2)) (n i64 (call-leaf below g 7)) (k i64 0) (p i64 0) (id i64 0) (w i64 0))
    (put-u8! turn 17 (call-leaf one-in g 24))
    (call-leaf tput turn 2200 (- 1 lists))
    (if (= (call-leaf one-in g 16) 1)
      (progn (set! w (call-leaf below g 4)) (set! lists (if (= w 3) 256 w))))
    (call-leaf tput turn 2196 lists)
    ;; Counts whose sum wraps to one.
    (if (= (call-leaf one-in g 24) 1)
      (progn (call-leaf tput turn 2200 4294967295) (call-leaf tput turn 2196 2)))
    (call-leaf tput turn 2204 (call-leaf rarely g))
    (call-leaf tput turn 2208 (call-leaf rarely g))
    (call-leaf tput turn 2184 (call-leaf rarely g))
    (put-u32! turn 40 7)
    (put-u32! x 4 n)
    (while (< k n)
      (set! p (+ 64 (* k 144)))
      (set! w (table-ref ViewKinds (call-leaf below g 8)))
      (set! id (+ 50 (call-leaf below g 3)))
      (call-leaf view x k w id (+ 70 k))
      (put-u32! x (+ p 96) 5)
      (set! w (call-leaf below g 2))
      (put-u32! x (+ p 136) (+ w (if (= (call-leaf one-in g 12) 1) 6 4)))
      (set! w (call-leaf below g 4))
      (put-u8! x (+ p 33) (if (= (call-leaf one-in g 16) 1) (+ w 4) w))
      (if (= (call-leaf one-in g 6) 1)
        (progn
          (set! w (call-leaf below g 3))
          (put-u32! x (+ p 100) (cond ((= w 0) 1) ((= w 1) 0x1000000) (t 0xffffffff)))))
      (set! k (+ k 1)))
    (if (= (call-leaf one-in g 8) 1) (return (table-ref FrameSeqs (call-leaf below g 4))))
    (return (call-leaf below g 99))))

;; 9: choice of the in-place scroll target.
(def- candidates ((g (slice u8 mut)) (turn (slice u8 mut)) (x (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((i i64 0) (seq i64 0) (id i64 0) (gen i64 0) (word i64 (call-leaf wordsize)))
    (while (< i 60000)
      (set! seq (call-leaf scroll-tree g turn x))
      (set! id (+ 50 (call-leaf below g 3)))
      (set! gen (+ 7 (call-leaf one-in g 24)))
      (slice-sub tree x 0 (+ 64 (* (load-u32 x 4) 144)))
      (call-leaf mix g (call-leaf am_core_s_scroll_candidate turn tree id gen seq))
      (set! i (+ i 1)))
    ;; With one lazy list it is the target. With two that have their own IDs, neither is.
    (slice-memset! x 0 0 928)
    (put-u8! turn 17 0)
    (call-leaf tput turn 2196 1)
    (call-leaf tput turn 2200 0)
    (call-leaf tput turn 2204 0)
    (call-leaf tput turn 2208 0)
    (call-leaf tput turn 2184 0)
    (put-u32! x 4 3)
    (call-leaf view x 0 1 50 0)
    (call-leaf view x 1 9 51 70)
    (call-leaf view x 2 0 52 71)
    (slice-sub three x 0 496)
    (slice-sub three-short x 0 495)
    (slice-sub header x 0 64)
    (slice-sub header-short x 0 63)
    (slice-sub tiny x 0 7)
    (slice-sub six x 0 928)
    (slice-sub turn-min turn 0 (+ 2204 word))
    (slice-sub turn-short turn 0 (+ 2203 word))
    (slice-sub none-turn none 0 (len turn))
    (slice-sub none-three none 0 496)
    (if (!= (call-leaf am_core_s_scroll_candidate turn three 0 7 3) 1) (return 1))
    (put-u8! x 384 9)
    (if (!= (call-leaf am_core_s_scroll_candidate turn three 0 7 3) -1) (return 1))
    (put-u8! x 384 0)
    (if (!= (call-leaf am_core_s_scroll_candidate turn-min three 0 7 3) 1) (return 1))
    (if (!= (call-leaf am_core_s_scroll_candidate turn-short three 0 7 3) -1) (return 1))
    (call-leaf mirror none turn)
    (if (!= (call-leaf am_core_s_scroll_candidate none-turn three 0 7 3) -1) (return 1))
    (call-leaf mirror none three)
    (if (!= (call-leaf am_core_s_scroll_candidate turn none-three 0 7 3) -1) (return 1))
    (if (!= (call-leaf am_core_s_scroll_candidate turn header-short 0 7 3) -1) (return 1))
    (if (!= (call-leaf am_core_s_scroll_candidate turn three-short 0 7 3) -1) (return 1))
    (put-u32! x 4 0)
    (call-leaf tput turn 2196 0)
    (call-leaf tput turn 2200 1)
    (if (!= (call-leaf am_core_s_scroll_candidate turn header 0 7 3) -1) (return 1))
    (if (!= (call-leaf am_core_s_scroll_candidate turn tiny 0 7 3) -1) (return 1))
    (put-u32! x 4 4294967295)
    (return (if (= (call-leaf am_core_s_scroll_candidate turn six 0 7 3) -1) 0 1))))

;; An address as a pointer to three result words.
(def- as-out ((addr i64)) -> (values (ptr i64 mut) i64) (return (values addr 0)))

;; Reset the three result words, or check them.
(def- unset ((out (ptr i64 mut))) -> i64
  (ptr-put-i64! out 0 -9)
  (ptr-put-i64! out 1 -9)
  (ptr-put-i64! out 2 -9)
  (return 0))
(def- holds ((out (ptr i64)) (a i64) (b i64) (c i64)) -> i64
  (return (if (and (= (ptr-load-i64 out 0) a) (= (ptr-load-i64 out 1) b) (= (ptr-load-i64 out 2) c)) 1 0)))

;; A committed list node at x and a staged sample at y, then the window call; its status joins the digest with the
;; three results when it accepts.
(def- window ((g (slice u8 mut)) (x (slice u8 mut)) (y (slice u8 mut)) (out (ptr i64 mut))) -> i64
  (let ((v i64 (table-ref Speeds (call-leaf below g 15))) (eff i64 (call-leaf below g 100)) (max i64 (call-leaf below g 100))
        (raw i64 0) (sv i64 0) (rc i64 0))
    (slice-memset! x 0 0 144)
    (slice-memset! y 0 0 32)
    (put-u32! x 40 11)
    (put-u32! x 56 (table-ref Heights (call-leaf below g 5)))
    (put-u32! x 68 (call-leaf below g 12))
    (put-u32! x 72 (table-ref RowHeights (call-leaf below g 9)))
    (put-u32! x 88 (if (= (call-leaf one-in g 6) 1) (- 0xffffff00 (call-leaf below g 3)) 4))
    (put-u32! x 100 v)
    (put-u32! y 0 (+ 11 (call-leaf one-in g 16)))
    (put-u32! y 16 (if (= (call-leaf one-in g 4) 1) (table-ref NewSpeeds (call-leaf below g 6)) v))
    (put-u32! y 20 (if (= (call-leaf one-in g 6) 1) (+ 0xfffffeff (call-leaf below g 3)) (call-leaf below g 400)))
    (if (= (call-leaf one-in g 12) 1) (set! max (- 0 (call-leaf below g 30))))
    (if (= (call-leaf one-in g 12) 1) (set! eff (- 0 (call-leaf below g 30))))
    (if (= (call-leaf one-in g 30) 1)
      (progn (set! eff (- 9223372036854775807 (call-leaf below g 30))) (set! max 9223372036854775807)))
    (put-u64! x 104 eff)
    (put-u64! x 112 max)
    (set! raw (if (= (call-leaf one-in g 3) 1) (+ eff (call-leaf below g 5)) (- (call-leaf below g 140) 20)))
    (if (= (call-leaf one-in g 40) 1)
      (set! raw (if (= (call-leaf below g 2) 0) 9223372036854775807 -9223372036854775808)))
    (set! sv (call-leaf one-in g 6))
    (call-leaf unset out)
    (slice-sub node x 0 144)
    (slice-sub scroll y 0 32)
    (set! rc (call-leaf am_core_s_scroll_window node scroll raw sv out))
    (call-leaf mix g rc)
    (if (!= rc 0)
      (progn
        (call-leaf mix g (ptr-load-i64 out 0))
        (call-leaf mix g (ptr-load-i64 out 1))
        (call-leaf mix g (ptr-load-i64 out 2))))
    (return 0)))

;; Row i of the directed windows: the status, and on acceptance the clamped offset, generation 4 and sample 6.
(def- shows ((x (slice u8 mut)) (y (slice u8 mut)) (out (ptr i64 mut)) (i i64)) -> i64
  (let ((to i64 (table-ref Windows (+ i 1))) (want i64 (table-ref Windows (+ i 6))))
    (slice-memset! x 0 0 144)
    (slice-memset! y 0 0 32)
    (put-u32! x 40 11)
    (put-u32! x 56 15)
    (put-u32! x 68 (table-ref Windows (+ i 2)))
    (call-leaf p32 x 72 (table-ref Windows (+ i 3)))
    (put-u32! x 88 4)
    (call-leaf p32 x 100 (table-ref Windows (+ i 4)))
    (put-u64! x 104 (table-ref Windows i))
    (put-u64! x 112 90)
    (put-u32! y 0 11)
    (call-leaf p32 y 16 (table-ref Windows (+ i 5)))
    (put-u32! y 20 6)
    (call-leaf unset out)
    (slice-sub node x 0 144)
    (slice-sub scroll y 0 32)
    (if (!= (call-leaf am_core_s_scroll_window node scroll to 0 out) want) (return 0))
    (if (= want 0) (return 1))
    (return (call-leaf holds out (if (< to 0) 0 to) 4 6))))

;; 10: in-place scroll windows.
(def- windows ((g (slice u8 mut)) (x (slice u8 mut)) (y (slice u8 mut)) (none (slice u8 mut)) (out (ptr i64 mut))) -> i64
  (let ((i i64 0))
    (while (< i 120000)
      (call-leaf window g x y out)
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i 126)
      (if (= (call-leaf shows x y out i) 0) (return 1))
      (set! i (+ i 7)))
    ;; The node of the last row scrolls to at most 90. A scroll view only clamps.
    (slice-sub node x 0 144)
    (slice-sub scroll y 0 32)
    (slice-sub node-min x 0 120)
    (slice-sub node-short x 0 119)
    (slice-sub scroll-min y 0 24)
    (slice-sub scroll-short y 0 23)
    (slice-sub none-node none 0 144)
    (slice-sub none-scroll none 0 32)
    (call-leaf unset out)
    (if (or (!= (call-leaf am_core_s_scroll_window node scroll -7 1 out) 1) (= (call-leaf holds out 0 -9 -9) 0)) (return 1))
    (if (or (!= (call-leaf am_core_s_scroll_window node scroll 91 1 out) 1) (= (call-leaf holds out 90 -9 -9) 0)) (return 1))
    (call-leaf unset out)
    (let-mv ((null (ptr i64 mut)) (pad i64)) (call-leaf as-out 0)
      (if (!= (call-leaf am_core_s_scroll_window node scroll 1 1 null) pad) (return 1)))
    (call-leaf mirror none node)
    (if (!= (call-leaf am_core_s_scroll_window none-node scroll 1 1 out) 0) (return 1))
    (call-leaf mirror none scroll)
    (if (!= (call-leaf am_core_s_scroll_window node none-scroll 1 1 out) 0) (return 1))
    (if (!= (call-leaf am_core_s_scroll_window node-short scroll 1 1 out) 0) (return 1))
    (if (!= (call-leaf am_core_s_scroll_window node scroll-short 1 1 out) 0) (return 1))
    (if (= (call-leaf holds out -9 -9 -9) 0) (return 1))
    (if (!= (call-leaf am_core_s_scroll_window node-min scroll-min 1 1 out) 1) (return 1))
    (return (if (= (call-leaf holds out 1 -9 -9) 1) 0 1))))

;; 11: event dispatch, over every kind, profile, tree state, UI admission and epoch.
(def- events ((g (slice u8 mut)) (app (slice u8 mut)) (y (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((kind i64 0) (k i64 0))
    (slice-sub rec y 0 56)
    (put-u32! app 28 23)
    (put-u32! app 20 17)
    (while (< kind 256)
      (set! k 0)
      (while (< k 48)
        (put-u8! app 16 (bit-and k 1))
        (put-u8! app 19 (shr k 4))
        (call-leaf event y 0 kind 0 0 (table-ref Epochs (bit-and (shr k 2) 3)))
        (call-leaf mix g (call-leaf am_core_s_event_route app rec (bit-and (shr k 1) 1)))
        (set! k (+ k 1)))
      (set! kind (+ kind 1)))
    ;; Deep links and lifecycle events need UI admission.
    (put-u8! app 16 1)
    (set! kind 14)
    (while (< kind 20)
      (call-leaf event y 0 kind 0 0 23)
      (if (!= (call-leaf am_core_s_event_route app rec 0) -1) (return 1))
      (if (!= (call-leaf am_core_s_event_route app rec 1) 2) (return 1))
      (set! kind (+ kind 5)))
    (slice-sub none-app none 0 2172)
    (slice-sub none-rec none 0 56)
    (slice-sub app-min app 0 32)
    (slice-sub app-short app 0 31)
    (slice-sub rec-min y 0 48)
    (slice-sub rec-short y 0 47)
    (call-leaf mirror none app)
    (if (!= (call-leaf am_core_s_event_route none-app rec 1) -1) (return 1))
    (call-leaf mirror none rec)
    (if (!= (call-leaf am_core_s_event_route app none-rec 1) -1) (return 1))
    (if (!= (call-leaf am_core_s_event_route app-min rec-min 1) 2) (return 1))
    (if (!= (call-leaf am_core_s_event_route app-short rec 1) -1) (return 1))
    (return (if (= (call-leaf am_core_s_event_route app rec-short 1) -1) 0 1))))

;; Run family k, 1 to 11, on zeroed input: 0 when its digest matches the pin and every spelled-out value is right, 1
;; for a wrong value and 2 for a wrong digest, which g keeps at 8. g has 16 bytes, app 2,172, turn 2,232 plus a
;; pointer, x 6,180, y and none 65,536, and out 24.
(def am_core_t_runtime ((k i64) (g (slice u8 mut)) (app (slice u8 mut)) (turn (slice u8 mut)) (x (slice u8 mut))
                        (y (slice u8 mut)) (none (slice u8 mut)) (out (ptr i64 mut))) -> i64
  (let ((bad i64 1))
    (put-u64! g 0 (+ 88172645463325251 k))
    (put-u64! g 8 0)
    (slice-memset! app 0 0 (len app))
    (slice-memset! turn 0 0 (len turn))
    (slice-memset! x 0 0 (len x))
    (slice-memset! y 0 0 (len y))
    (cond
      ((= k 1) (set! bad (call-leaf batches g app x y none)))
      ((= k 2) (set! bad (call-leaf completions g y none)))
      ((= k 3) (set! bad (call-leaf capacities g)))
      ((= k 4) (set! bad (call-leaf replies g x y none)))
      ((= k 5) (set! bad (call-leaf begins g app turn none)))
      ((= k 6) (set! bad (call-leaf guards g app turn none)))
      ((= k 7) (set! bad (call-leaf commits g app turn x y none)))
      ((= k 8) (set! bad (call-leaf finishes g app turn none)))
      ((= k 9) (set! bad (call-leaf candidates g turn x none)))
      ((= k 10) (set! bad (call-leaf windows g x y none out)))
      ((= k 11) (set! bad (call-leaf events g app y none))))
    (if (!= bad 0) (return 1))
    (return (if (= (load-u64 g 8) (table-ref Pins (- k 1))) 0 2))))
