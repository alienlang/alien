;;; Standalone cases for the 11 runtime leaves of lib/touch/am_core_leaf_s.aln. test_runtime_leaf_s.aln appends this
;;; file to that source (or to a copy with one planted fault), so the host, QEMU and Wasm32 objects run the same
;;; cases. Each randomized family digests the status and every byte its leaf may write, and the directed checks
;;; that follow stay exact: lengths on both sides, limits, null slices and calls that must store nothing. Before
;;; the pins were recorded, a transcription of the C references this file replaced matched the leaves on every
;;; case here, on all three targets. Capacities still run the C doubling loop directly. The field offsets, record
;;; sizes and constants are the ones am_runtime.c pins with _Static_assert against the C structs, so a layout
;;; change fails that build instead of silently agreeing with these cases.
;;;
;;; x holds the committed view, copies at 4096 and 8192, records at 16384, and the generator at 81920.
;;; y holds the turn and its copies; z holds a node, its copy at 4096, and a tree at 16384.
;;; w holds the batch header or scroll sample, replies at 4096, and the digest at 32760.
;;; none starts at address zero, neg has length -1, and out takes the three words of a scroll window.

(const-table Words (array i64 8) (0 1 2 4294967295 2147483647 2147483648 4294967039 4294967040))
(const-table Fasts (array i64 5) (0 1 2 3 200)) (const-table BadQ4 (array i64 5) (536870912 4294967295 2147483648 1073741824 536870913))
(const-table ScrollCounts (array i64 4) (0 1 2 256)) (const-table FrameSeqs (array i64 4) (4294967038 4294967039 4294967040 4294967295))
(const-table NodeKinds (array i64 8) (0 4 4 8 8 9 10 24)) (const-table NodeVels (array i64 3) (1 16777216 4294967295))
;; Include the committed code epoch 23 with its high bit set.
(const-table Reqs (array i64 4) (17 23 0 2147483671))

;; The low 32 bits of v, which is how the C code stored into a uint32_t.
(def- m32 ((v i64)) -> i64 (return (bit-and v 4294967295)))

;; Length of the turn view. Only the fields after a size_t move with the word size.
(def- tlen () -> i64 (return (+ 2224 (* (sizeof AmRuntimeWord) 2))))

;; Next pseudorandom word. The generator state sits at x[81920], past every record.
(def- raw ((x (slice u8 mut))) -> i64
  (let ((s i64 (load-u64 x 81920)))
    (set! s (bit-xor s (shl s 13))) (set! s (bit-xor s (shr s 7))) (set! s (bit-xor s (shl s 17))) (put-u64! x 81920 s)
    (return (call-leaf m32 (shr s 20)))))

;; A pseudorandom number below n.
(def- rnd ((x (slice u8 mut)) (n i64)) -> i64 (return (urem (call-leaf raw x) n)))

;; 1 one time in n, else 0.
(def- one ((x (slice u8 mut)) (n i64)) -> i64 (return (if (= (call-leaf rnd x n) 0) 1 0)))

;; A word that is often a boundary: zero, the sign bit, the rollover limit or the largest value.
(def- rword ((x (slice u8 mut))) -> i64
  (return (if (= (call-leaf one x 3) 1) (table-ref Words (call-leaf rnd x 8)) (call-leaf raw x))))

;; Copy valid input to address zero before passing a null slice for it. Address zero is readable on Wasm32, where
;; the link puts the unused deep end of the stack there, so a leaf without its null check goes on and succeeds
;; instead of trapping. The native targets do not need the copy, and their word size tells them apart here.
(def- mirror ((none (slice u8 mut)) (src (slice u8)) (off i64) (n i64)) -> i64
  (if (= (sizeof AmRuntimeWord) 4) (slice-memcpy! none 0 src off n))
  (return 0))

;; Random committed fields and turn. Every word is random, and the booleans and small fields take legal values, so
;; a leaf that stores into a field it does not own shows up in the comparison that follows.
(def- fill ((x (slice u8 mut)) (y (slice u8 mut))) -> i64
  (let ((i i64 0) (wd i64 (sizeof AmRuntimeWord)))
    (while (< i 2172) (put-u32! x i (call-leaf rword x)) (set! i (+ i 4))) (set! i 0)
    (while (< i (call-leaf tlen)) (put-u32! y i (call-leaf rword x)) (set! i (+ i 4)))
    (put! x 16 (call-leaf rnd x 2)) (put! x 17 (call-leaf rnd x 2)) (put! x 18 (call-leaf rnd x 2))
    (put! x 2144 (call-leaf rnd x 2)) (put! x 19 (call-leaf rnd x 4)) (put-u32! x 2168 (call-leaf rnd x 4)) (set! i 16)
    (while (< i 22) (put! y i (call-leaf rnd x 2)) (set! i (+ i 1))) (put! y (+ 2224 wd) (call-leaf rnd x 2))
    (put! y (+ 2227 wd) (table-ref Fasts (call-leaf rnd x 5)))
    (return 0)))

;; Copy the committed view and the turn into both spare slots.
(def- settle ((x (slice u8 mut)) (y (slice u8 mut))) -> i64
  (slice-memcpy! x 4096 x 0 2172) (slice-memcpy! x 8192 x 0 2172)
  (slice-memcpy! y 4096 y 0 (call-leaf tlen)) (slice-memcpy! y 8192 y 0 (call-leaf tlen))
  (return 0))

;; 1 when the view and the turn still match the copies at off, byte for byte.
(def- agrees ((x (slice u8)) (y (slice u8)) (off i64)) -> i64
  (return (if (and (= (slice-memcmp x 0 x off 2172) 0) (= (slice-memcmp y 0 y off (call-leaf tlen)) 0)) 1 0)))

;; Digests of the randomized families, in the order batches, completions, replies, begins, guards, commits,
;; finishes, candidates, windows and events. Begins, commits and finishes have a second pin for a 32-bit word, because
;; the turn is shorter there and the cases after the first one therefore differ.
(const-table Pins (array i64 13)
  (0x940b37e1cdc06514 0x94be19a9d9b62769 0xad202a0c6868248b 0x927f9ba134177e11 0x51c3f1faafb3d4dd 0x2bcbfa73cf47d0e7
   0x34d5e14c1e78f82e 0x726c93e8cfaa04a9 0x9c646ac2d422035c 0x2415750ef18b558e 0x0033f5d89cf120d8 0x7a0d8c2c9bf2be64 0xfbb2f2598e13919e))

;; Mix v into the digest at w[32760], where no family keeps a record.
(def- mix ((w (slice u8 mut)) (v i64)) -> i64
  (let ((h i64 (* (bit-xor (load-u64 w 32760) v) 0x100000001b3)))
    (put-u64! w 32760 (bit-xor h (shr h 29)))
    (return 0)))

;; Mix a byte range into the digest, words first and the tail byte by byte.
(def- mix-buf ((w (slice u8 mut)) (b (slice u8)) (off i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (<= (+ i 8) n) (call-leaf mix w (load-u64 b (+ off i))) (set! i (+ i 8)))
    (while (< i n) (call-leaf mix w (load-u8 b (+ off i))) (set! i (+ i 1)))
    (return 0)))

;; 1 when the digest is the pin at i.
(def- pinned ((w (slice u8)) (i i64)) -> i64 (return (if (= (load-u64 w 32760) (table-ref Pins i)) 1 0)))

;; Classify the batch with the given lengths, replacing the view, header or records with a null slice when bad says so.
(def- batch-at ((x (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut)) (bad i64) (a i64) (h i64) (r i64)) -> i64
  (cond ((= bad 1) (call-leaf mirror none x 0 2172)) ((= bad 2) (call-leaf mirror none w 0 16)) ((= bad 3) (call-leaf mirror none x 16384 64)))
  (slice-sub app x 0 a) (slice-sub hdr w 0 h) (slice-sub recs x 16384 r)
  (slice-sub na none 0 a) (slice-sub nh none 0 h) (slice-sub nr none 0 r)
  (return (cond ((= bad 1) (call-leaf am_core_s_batch_route na hdr recs)) ((= bad 2) (call-leaf am_core_s_batch_route app nh recs))
                ((= bad 3) (call-leaf am_core_s_batch_route app hdr nr))
                (t (call-leaf am_core_s_batch_route app hdr recs)))))

;; Rows: null argument selector (0 is none), app/header/records lengths, expected route for a valid tap.
(const-table BatchBounds (array i64 40)
  (0 2172 16 65536 8   0 2148 16 65536 8   0 2147 16 65536 -1   0 2172 15 65536 -1
   0 2172 16 65535 -1  1 2172 16 65536 -1  2 2172 16 65536 -1   3 2172 16 65536 -1))

;; Randomized batches, half of them pairs or near pairs, with stale epochs, resets, quarantines and oversized counts.
(def- batches ((x (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (< i 40000)
      (let* ((pair i64 (call-leaf one x 2)) (k i64 0) (count i64 0))
        (put! x 19 (call-leaf rnd x 4)) (put! x 16 (bit-xor (call-leaf one x 3) 1)) (put! x 2144 (call-leaf rnd x 2))
        (put-u32! x 20 17) (put-u32! x 32 12) (put-u32! x 28 23)
        (put-u32! x 2136 (+ 17 (call-leaf rnd x 2))) (put-u32! x 2140 (+ 12 (call-leaf rnd x 2))) (slice-memset! w 0 0 16)
        (put-u16! w 0 (if (= (call-leaf one x 20) 1) (+ 4 (call-leaf rnd x 4)) (call-leaf rnd x 4)))
        (put-u32! w 4 (+ 17 (call-leaf one x 3))) (put-u32! w 8 (+ 12 (call-leaf one x 3)))
        (set! count (cond ((= pair 1) 2) ((= (call-leaf one x 200) 1) (+ 1000 (call-leaf rnd x 26))) (t (call-leaf rnd x 4))))
        (put-u32! w 12 count)
        (while (and (< k count) (< k 1024))
          (let ((kind i64 (cond ((and (> count 4) (= (call-leaf one x 700) 0)) 2)
                                ((= (call-leaf one x 12) 1) (+ 64 (call-leaf rnd x 24)))
                                (t (call-leaf rnd x 24))))
                (p i64 (+ 16384 (shl k 6))))
            (if (and (= pair 1) (= (call-leaf one x 12) 0)) (set! kind (if (= k 0) 1 13))) (slice-memset! x p 0 64) (put! x p kind)
            (put-u32! x (+ p 12) (+ 4 (call-leaf one x 8))) (put-u32! x (+ p 52) (+ 7 (call-leaf one x 8)))
            (put-u32! x (+ p 44) (+ 23 (call-leaf one x 8))))
          (set! k (+ k 1)))
        (call-leaf mix w (call-leaf batch-at x w none 0 2172 16 65536)))
      (set! i (+ i 1)))
    (if (= (call-leaf pinned w 0) 0) (return 1))
    ;; One valid tap, so only the length or the null slice can refuse the calls below.
    (slice-memset! w 0 0 16) (put-u32! w 4 17) (put-u32! w 8 12) (put-u32! w 12 1)
    (slice-memset! x 16384 0 192) (put! x 16384 2) (put! x 19 2)
    (set! i 0)
    (while (< i 40)
      (if (!= (call-leaf batch-at x w none (table-ref BatchBounds i) (table-ref BatchBounds (+ i 1))
                 (table-ref BatchBounds (+ i 2)) (table-ref BatchBounds (+ i 3))) (table-ref BatchBounds (+ i 4))) (return 1))
      (set! i (+ i 5)))
    ;; A valid viewport/insets pair must still be refused if a third record follows.
    (put! x 16384 1) (put! x 16448 13) (put! x 16512 2) (put-u32! w 12 2)
    (if (!= (call-leaf batch-at x w none 0 2172 16 65536) 9) (return 1))
    (put-u32! w 12 3)
    (if (!= (call-leaf batch-at x w none 0 2172 16 65536) -1) (return 1))
    (put! x 16384 2) (put! x 16448 0) (put-u32! w 12 1025)
    (return (if (= (call-leaf batch-at x w none 0 2172 16 65536) -1) 0 1))))

;; Queues with duplicate IDs and random padding, sometimes full. The
;; slots past the count stay from earlier rounds, so retiring one slot too many also shows.
(def- completions ((x (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (< i 20000)
      (let* ((count i64 (if (= (call-leaf one x 16) 1) (- 256 (call-leaf rnd x 2)) (call-leaf rnd x 9)))
             (base i64 (call-leaf rword x)) (k i64 0))
        (while (and (< k 256) (< k (+ count 2)))
          (let ((p i64 (+ 16384 (shl k 3))))
            (put! x p (+ 8 (call-leaf rnd x 2))) (put! x (+ p 1) (bit-and (call-leaf raw x) 255))
            (put! x (+ p 2) 2) (put! x (+ p 3) (bit-and (call-leaf raw x) 255))
            (put-u32! x (+ p 4) (call-leaf m32 (+ base (call-leaf rnd x (+ count 2))))))
          (set! k (+ k 1)))
        (let ((kind i64 (+ 7 (call-leaf rnd x 3))) (id i64 (call-leaf m32 (+ base (call-leaf rnd x (+ count 3)))))
              (retire i64 (call-leaf rnd x 2)))
          (slice-sub slots x 16384 2048) (call-leaf mix w (call-leaf am_core_s_async slots count kind id retire))
          (call-leaf mix-buf w x 16384 2048)))
      (set! i (+ i 1)))
    (if (= (call-leaf pinned w 1) 0) (return 1)) (put-u64! x 16384 0x100000008) (call-leaf mirror none x 16384 2048)
    (slice-sub none-slots none 0 2048) (if (!= (call-leaf am_core_s_async none-slots 1 8 1 1) -1) (return 1))
    (slice-sub short x 16384 2047) (slice-sub slots x 16384 2048) (if (!= (call-leaf am_core_s_async short 1 8 1 1) -1) (return 1))
    (if (or (!= (call-leaf am_core_s_async slots 257 8 1 1) -1) (!= (call-leaf am_core_s_async slots -1 8 1 1) -1))
      (return 1))
    (return (if (= (call-leaf am_core_s_async slots 1 8 1 0) 0) 0 1))))

;; Exact capacities for both minima, also where the C doubling loop wrapped at 32 bits, then the doubling loop
;; itself over counts it could handle. Each row is count, capacity from 8 and capacity from 16.
(const-table Caps (array i64 72)
  (0 8 16 1 8 16 4 8 16 5 16 16 8 16 16 9 32 32 512 1024 1024 513 2048 2048
   536870912 1073741824 1073741824 536870913 2147483648 2147483648 1073741823 2147483648 2147483648
   1073741824 2147483648 2147483648 1073741825 0 0 2147483647 0 0 2147483648 0 0 2147483649 0 0
   3221225472 0 0 4294967295 0 0 4294967296 0 0 4294967297 0 0 9223372036854775807 0 0
   -9223372036854775808 0 0 -9223372036854775807 0 0 -1 0 0))

;; Check the pinned rows and 40,000 counts against the doubling loop.
(def- capacities ((x (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (< i 24)
      (if (or (!= (call-leaf am_core_s_table_cap (table-ref Caps (* i 3)) 8) (table-ref Caps (+ (* i 3) 1)))
              (!= (call-leaf am_core_s_table_cap (table-ref Caps (* i 3)) 16) (table-ref Caps (+ (* i 3) 2))))
        (return 1))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i 40000)
      (let* ((n i64 (if (< i 5000) i (bit-and (shr (call-leaf raw x) (call-leaf rnd x 32)) 1073741823)))
             (lo i64 (if (= (call-leaf rnd x 2) 1) 8 16)) (cap i64 lo))
        (while (< cap (* n 2)) (set! cap (shl cap 1)))
        (if (!= (call-leaf am_core_s_table_cap n lo) cap) (return 1)))
      (set! i (+ i 1)))
    (return 0)))

;; Validate the replies with the given lengths, replacing the requests or the replies with a null slice when bad says so.
(def- replies-at ((x (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut)) (bad i64) (a i64) (r i64)) -> i64
  (cond ((= bad 1) (call-leaf mirror none x 16384 40)) ((= bad 2) (call-leaf mirror none w 4096 36)))
  (slice-sub reqs x 16384 a) (slice-sub reps w 4096 r) (slice-sub na none 0 a) (slice-sub nr none 0 r)
  (return (cond ((= bad 1) (call-leaf am_core_s_measure_replies na reps)) ((= bad 2) (call-leaf am_core_s_measure_replies reqs nr))
                (t (call-leaf am_core_s_measure_replies reqs reps)))))

;; Rows: null argument selector and lengths of the requests and replies. Every shape must be refused as-is.
(const-table ReplyBounds (array i64 18) (1 40 36  2 40 36  0 39 36  0 80 36  0 40 35  0 40 23))

;; Batches in rotated order with wrapping IDs, half of them carrying one fault, plus the largest batch and one past it.
(def- replies ((x (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (< i 20000)
      (let* ((count i64 (if (= (call-leaf one x 400) 1) 512 (call-leaf rnd x 9)))
             (first i64 (if (= (call-leaf one x 3) 1) (- 4294967295 (call-leaf rnd x 6)) (call-leaf raw x)))
             (turn i64 (call-leaf raw x)) (k i64 0))
        (put-u32! w 4116 count)
        (while (< k count)
          (let ((q i64 (+ 16384 (* k 40))) (p i64 (+ 4120 (* k 12))))
            (slice-memset! x q 0 40)
            (put-u32! x q (call-leaf m32 (+ first k))) (put-u16! x (+ q 4) 3) (put-u32! x (+ q 20) (call-leaf raw x))
            (put-u64! x (+ q 24) (bit-or (shl (call-leaf raw x) 32) (call-leaf raw x))) (put-u32! x (+ q 32) (call-leaf rword x))
            (put-u32! w p (call-leaf m32 (+ first (urem (+ k (urem turn count)) count))))
            (put-u32! w (+ p 4) (if (= (call-leaf one x 6) 1) 536870911 (bit-and (call-leaf raw x) 536870911)))
            (put-u32! w (+ p 8) (if (= (call-leaf one x 6) 1) 536870911 (bit-and (call-leaf raw x) 536870911))))
          (set! k (+ k 1)))
        (if (and (> count 0) (= (call-leaf one x 2) 1))
          (let* ((k i64 (call-leaf rnd x count)) (p i64 (+ 4120 (* k 12)))
                 (bad i64 (table-ref BadQ4 (call-leaf rnd x 5))) (which i64 (call-leaf rnd x 5)))
            (cond
              ((= which 0) (put-u32! w (+ p 4) bad)) ((= which 1) (put-u32! w (+ p 8) bad))
              ((= which 2) (put-u32! w p (call-leaf m32 (+ first (call-leaf rnd x count)))))
              ((= which 3)
               (put-u32! w p (call-leaf m32 (+ first (if (= (call-leaf one x 2) 1) count 4294967295)))))
              (t (put-u32! x (+ 16384 (* k 40))
                   (call-leaf m32 (+ (load-u32 x (+ 16384 (* k 40))) (+ 1 (call-leaf rnd x 2)))))))))
        (call-leaf mix w (call-leaf replies-at x w none 0 (* count 40) (+ 24 (* count 12))))
        (call-leaf mix-buf w x 16384 (* count 40)))
      (set! i (+ i 1)))
    (if (= (call-leaf pinned w 2) 0) (return 1))
    ;; The largest width and height are valid, and one more is not.
    (set! i 0)
    (while (< i 4)
      (slice-memset! x 16384 0 40) (put-u32! x 16384 9) (put-u32! x 16416 5) (put-u32! w 4116 1) (put-u32! w 4120 9)
      (put-u32! w 4124 (+ 536870911 (bit-and i 1))) (put-u32! w 4128 (+ 536870911 (shr i 1)))
      (if (or (!= (call-leaf replies-at x w none 0 40 36) (if (= i 0) 0 -1)) (!= (load-u32 x 16416) 0)) (return 1))
      (set! i (+ i 1)))
    (put-u32! w 4124 1) (put-u32! w 4128 1) (put-u32! x 16416 5)
    (set! i 0)
    (while (< i 18)
      (if (or (!= (call-leaf replies-at x w none (table-ref ReplyBounds i) (table-ref ReplyBounds (+ i 1))
                    (table-ref ReplyBounds (+ i 2))) -1) (!= (load-u32 x 16416) 5)) (return 1))
      (set! i (+ i 3)))
    ;; Every ID and size of a batch past the limit is right, so only the count can refuse it.
    (put-u32! w 4116 513) (set! i 0)
    (while (<= i 512)
      (slice-memset! x (+ 16384 (* i 40)) 0 40) (put-u32! x (+ 16384 (* i 40)) (+ 9 i))
      (put-u32! w (+ 4120 (* i 12)) (+ 9 i)) (put-u32! w (+ 4124 (* i 12)) 1) (put-u32! w (+ 4128 (* i 12)) 1)
      (set! i (+ i 1)))
    (return (if (= (call-leaf replies-at x w none 0 20520 6180) -1) 0 1))))

;; Begin a turn, replacing the view or the turn with a null slice when bad says so.
(def- begin-at ((x (slice u8 mut)) (y (slice u8 mut)) (none (slice u8 mut)) (bad i64) (a i64) (tn i64) (kind i64)) -> i64
  (cond ((= bad 1) (call-leaf mirror none x 0 2172)) ((= bad 2) (call-leaf mirror none y 0 (call-leaf tlen))))
  (slice-sub app x 0 a) (slice-sub turn y 0 tn) (slice-sub na none 0 a) (slice-sub nt none 0 tn)
  (return (cond ((= bad 1) (call-leaf am_core_s_turn_begin na turn kind)) ((= bad 2) (call-leaf am_core_s_turn_begin app nt kind))
                (t (call-leaf am_core_s_turn_begin app turn kind)))))

;; Turns begun from random committed state, with tokens that wrap and kinds outside the enum. A refused call
;; must leave every byte alone, which the untouched copies show.
(def- begins ((x (slice u8 mut)) (y (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((i i64 0) (wd i64 (sizeof AmRuntimeWord)) (tn i64 (call-leaf tlen)))
    (while (< i 6000)
      (call-leaf fill x y) (put-u32! x 84 (if (= (call-leaf one x 8) 1) 256 (call-leaf rnd x 257)))
      (put-u64! x 2160 (if (= (call-leaf one x 3) 1) (- -1 (call-leaf rnd x 2))
                         (bit-or (shl (call-leaf rword x) 32) (call-leaf rword x))))
      ;; Like the C enum store, a kind of -1 keeps its low 32 bits.
      (let ((kind i64 (if (= (call-leaf one x 8) 1) (- (* (call-leaf rnd x 2) 7) 1) (call-leaf rnd x 4))))
        (if (= (call-leaf one x 8) 1) (set! kind (bit-or kind 1099511627776)))
        (call-leaf mix w (call-leaf begin-at x y none 0 2172 tn kind))
        (call-leaf mix-buf w x 0 2172) (call-leaf mix-buf w y 0 tn))
      (set! i (+ i 1)))
    (if (= (call-leaf pinned w (+ 3 (if (= wd 4) 1 0))) 0) (return 1))
    ;; The exact lengths must do exactly what the full ones do, byte for byte.
    (call-leaf fill x y) (put-u32! x 84 0) (call-leaf settle x y) (if (!= (call-leaf begin-at x y none 0 2172 tn 0) 0) (return 1))
    (slice-memcpy! x 4096 x 0 2172) (slice-memcpy! y 4096 y 0 tn) (slice-memcpy! x 0 x 8192 2172) (slice-memcpy! y 0 y 8192 tn)
    (if (or (!= (call-leaf begin-at x y none 0 2168 (+ 2216 wd) 0) 0) (= (call-leaf agrees x y 4096) 0)) (return 1)) (call-leaf settle x y)
    (if (or (!= (call-leaf begin-at x y none 1 2172 tn 0) -1) (!= (call-leaf begin-at x y none 2 2172 tn 0) -1)
            (!= (call-leaf begin-at x y none 0 2167 tn 0) -1) (!= (call-leaf begin-at x y none 0 2172 (+ 2215 wd) 0) -1)
            (= (call-leaf agrees x y 8192) 0)) (return 1))
    (put-u32! x 84 257) (call-leaf settle x y)
    (return (if (and (= (call-leaf begin-at x y none 0 2172 tn 0) -1) (= (call-leaf agrees x y 8192) 1)) 0 1))))

;; Guard a transition, replacing the view or the turn with a null slice when bad says so.
(def- guard-at ((x (slice u8 mut)) (y (slice u8 mut)) (none (slice u8 mut)) (bad i64) (a i64) (tn i64)
                (op i64) (token u64) (mode i64)) -> i64
  (cond ((= bad 1) (call-leaf mirror none x 0 2172)) ((= bad 2) (call-leaf mirror none y 0 (call-leaf tlen))))
  (slice-sub app x 0 a) (slice-sub turn y 0 tn) (slice-sub na none 0 a) (slice-sub nt none 0 tn)
  (return (cond ((= bad 1) (call-leaf am_core_s_turn_guard na turn op token mode))
                ((= bad 2) (call-leaf am_core_s_turn_guard app nt op token mode))
                (t (call-leaf am_core_s_turn_guard app turn op token mode)))))

;; Every state, operation and mode against tokens that match, miss by one, differ above 32 bits or are zero.
(def- guards ((x (slice u8 mut)) (y (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((i i64 0) (tn i64 (call-leaf tlen)))
    (while (< i 40000)
      (put-u32! x 2168 (call-leaf rnd x 4)) (put! x 18 (call-leaf rnd x 2))
      (put-u32! x 0 (call-leaf rnd x 2)) (put-u32! y 36 (call-leaf rnd x 2))
      (put-u64! y 8 (if (= (call-leaf one x 8) 1) 0 (+ 5 (shl (call-leaf rnd x 2) 32))))
      (let* ((token i64 (if (= (call-leaf one x 8) 1) 0 (+ (+ 5 (shl (call-leaf rnd x 2) 32)) (call-leaf one x 9))))
             (op i64 (call-leaf rnd x 5)) (mode i64 (if (= op 1) 0 (- (call-leaf rnd x 5) 1))))
        (call-leaf mix w (call-leaf guard-at x y none 0 2172 tn op token mode)))
      (set! i (+ i 1)))
    (if (= (call-leaf pinned w 5) 0) (return 1))
    ;; A commit that changes the code slot passes, unless the build is AOT-only.
    (put-u32! x 2168 2) (put-u64! y 8 5) (put-u32! x 0 0) (put-u32! y 36 1)
    (return (if (or (!= (call-leaf guard-at x y none 0 2172 tn 2 5 0) 0) (!= (call-leaf guard-at x y none 0 2172 tn 2 5 1) -1)
                    (!= (call-leaf guard-at x y none 0 2172 40 2 5 0) 0) (!= (call-leaf guard-at x y none 1 2172 tn 2 5 0) -1)
                    (!= (call-leaf guard-at x y none 2 2172 tn 2 5 0) -1) (!= (call-leaf guard-at x y none 0 2171 tn 2 5 0) -1)
                    (!= (call-leaf guard-at x y none 0 2172 39 2 5 0) -1)) 1 0))))

;; Commit with the given lengths, replacing one slice with a null slice when bad says so.
(def- commit-at ((x (slice u8 mut)) (y (slice u8 mut)) (z (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut))
                 (bad i64) (a i64) (tn i64) (n i64) (s i64)) -> i64
  (slice-sub app x 0 a) (slice-sub turn y 0 tn) (slice-sub node z 0 n) (slice-sub scroll w 0 s)
  (slice-sub na none 0 a) (slice-sub nt none 0 tn) (slice-sub nn none 0 n) (slice-sub ns none 0 s)
  (return (cond ((= bad 1) (call-leaf am_core_s_turn_commit na turn node scroll))
                ((= bad 2) (call-leaf am_core_s_turn_commit app nt node scroll))
                ((= bad 3) (call-leaf am_core_s_turn_commit app turn nn scroll))
                ((= bad 4) (call-leaf am_core_s_turn_commit app turn node ns))
                (t (call-leaf am_core_s_turn_commit app turn node scroll)))))

;; An in-place scroll without a usable node or sample must fail before it stores anything, the environment
;; generation included. A null slice gets the valid input mirrored to address zero first.
(def- refuses ((x (slice u8 mut)) (y (slice u8 mut)) (z (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut))
               (bad i64) (a i64) (tn i64) (n i64) (s i64)) -> i64
  (let ((gen i64 (load-u32 x 36)))
    (cond
      ((= bad 1) (call-leaf mirror none x 0 2172)) ((= bad 2) (call-leaf mirror none y 0 (call-leaf tlen)))
      ((= bad 3) (call-leaf mirror none z 0 144))
      ((= bad 4) (call-leaf mirror none w 0 32)))
    (return (if (and (= (call-leaf commit-at x y z w none bad a tn n s) -1) (= (load-u32 x 36) gen)
                     (= (call-leaf agrees x y 8192) 1) (= (slice-memcmp z 0 z 4096 144) 0)) 1 0))))

;; Rows: null argument selector, app length, node length and scroll length. Turn length varies by word size.
(const-table CommitBounds (array i64 36)
  (3 2172 0 32  3 2172 144 32  0 2172 111 32  4 2172 144 32  4 2172 144 0
   0 2172 144 27  1 2172 144 32  2 2172 144 32  0 2171 144 32))

;; Random commits, in place and as tree swaps, then every way an in-place commit can
;; be refused, for both in-place states.
(def- commits ((x (slice u8 mut)) (y (slice u8 mut)) (z (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut))
               (neg (slice u8 mut))) -> i64
  (let ((i i64 0) (wd i64 (sizeof AmRuntimeWord)) (tn i64 (call-leaf tlen)))
    (while (< i 12000)
      (call-leaf fill x y) (if (= (call-leaf one x 2) 1) (put-u32! y (+ 2200 wd) 0))
      (let ((k i64 0))
        (while (< k 144) (put-u32! z k (call-leaf raw x)) (set! k (+ k 4))))
      (slice-memset! w 0 0 32) (put-u32! w 0 (call-leaf raw x)) (put-u64! w 8 (bit-or (shl (call-leaf raw x) 32) (call-leaf raw x)))
      (put-u32! w 16 (shr (call-leaf raw x) 1)) (put-u32! w 20 (call-leaf raw x)) (put-u32! w 24 (call-leaf raw x))
      (let ((in-place i64 (if (and (!= (load-u8 y 20) 0) (>= (load-u8 y (+ 2227 wd)) 2)) 1 0)))
        ;; The runtime passes no node unless the scroll is applied in place.
        (call-leaf mix w (call-leaf commit-at x y z w none (if (= in-place 1) 0 3) 2172 tn
                           (if (= in-place 1) 144 0) 32))
        (call-leaf mix-buf w x 0 2172) (call-leaf mix-buf w y 0 tn) (call-leaf mix-buf w z 0 144))
      (set! i (+ i 1)))
    (if (= (call-leaf pinned w (+ 6 (if (= wd 4) 1 0))) 0) (return 1)) (set! i 2)
    (while (< i 4)
      (call-leaf fill x y) (put! y 20 1) (put! y (+ 2227 wd) i) (put-u32! y 40 (call-leaf m32 (+ (load-u32 x 36) 1)))
      (call-leaf settle x y) (slice-memcpy! z 4096 z 0 144)
      (let ((j i64 0))
        (while (< j 36)
          (if (= (call-leaf refuses x y z w none (table-ref CommitBounds j) (table-ref CommitBounds (+ j 1)) tn
                   (table-ref CommitBounds (+ j 2)) (table-ref CommitBounds (+ j 3))) 0) (return 1))
          (set! j (+ j 4))))
      (if (= (call-leaf refuses x y z w none 0 2172 (+ 2227 wd) 144 32) 0) (return 1))
      ;; The node slice of length -1 that only the caller can build.
      (slice-sub app x 0 2172) (slice-sub turn y 0 tn) (slice-sub scroll w 0 32)
      (if (or (!= (call-leaf am_core_s_turn_commit app turn neg scroll) -1) (= (call-leaf agrees x y 8192) 0)
              (!= (slice-memcmp z 0 z 4096 144) 0)) (return 1))
      (if (or (!= (call-leaf commit-at x y z w none 0 2172 (+ 2228 wd) 112 28) 0)
              (!= (load-u32 x 20) (load-u32 y 24)) (!= (load-u64 z 104) (load-u64 w 8))) (return 1))
      (set! i (+ i 1)))
    (return 0)))

;; Rollbacks from random state, with the null and length boundaries.
(def- finishes ((x (slice u8 mut)) (y (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((i i64 0) (wd i64 (sizeof AmRuntimeWord)) (tn i64 (call-leaf tlen)))
    (while (< i 4000)
      (call-leaf fill x y) (slice-sub app x 0 2172) (slice-sub turn y 0 tn) (call-leaf mix w (call-leaf am_core_s_turn_finish app turn))
      (call-leaf mix-buf w x 0 2172) (call-leaf mix-buf w y 0 tn)
      (set! i (+ i 1)))
    (if (= (call-leaf pinned w (+ 8 (if (= wd 4) 1 0))) 0) (return 1))
    (call-leaf fill x y) (put-u32! x 2168 2) (put-u64! y 8 9) (call-leaf settle x y) (slice-sub app x 0 2172) (slice-sub turn y 0 tn)
    (slice-sub na none 0 2172) (slice-sub nt none 0 tn) (call-leaf mirror none x 0 2172)
    (if (!= (call-leaf am_core_s_turn_finish na turn) -1) (return 1)) (call-leaf mirror none y 0 tn)
    (if (!= (call-leaf am_core_s_turn_finish app nt) -1) (return 1))
    (slice-sub short-a x 0 2171) (slice-sub short-t y 0 19) (slice-sub exact-t y 0 20)
    (if (or (!= (call-leaf am_core_s_turn_finish short-a turn) -1)
            (!= (call-leaf am_core_s_turn_finish app short-t) -1) (= (call-leaf agrees x y 8192) 0)) (return 1))
    (return (if (and (= (call-leaf am_core_s_turn_finish app exact-t) 0) (= (load-u32 x 2168) 0)) 0 1))))

;; Choose a scroll target, replacing the turn or the tree with a null slice when bad says so.
(def- candidate-at ((y (slice u8 mut)) (z (slice u8 mut)) (none (slice u8 mut)) (bad i64) (tn i64) (tr i64)
                    (id i64) (gen i64) (seq i64)) -> i64
  (cond ((= bad 1) (call-leaf mirror none y 0 (call-leaf tlen))) ((= bad 2) (call-leaf mirror none z 16384 496)))
  (slice-sub turn y 0 tn) (slice-sub tree z 16384 tr) (slice-sub nt none 0 tn) (slice-sub nr none 0 tr)
  (return (cond ((= bad 1) (call-leaf am_core_s_scroll_candidate nt tree id gen seq))
                ((= bad 2) (call-leaf am_core_s_scroll_candidate turn nr id gen seq))
                (t (call-leaf am_core_s_scroll_candidate turn tree id gen seq)))))

;; Trees of up to six nodes with jumps, velocities and competing lists, and turns that usually admit the fast
;; path but sometimes carry other work or a count that wraps.
(def- candidates ((x (slice u8 mut)) (y (slice u8 mut)) (z (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut))) -> i64
  (let ((i i64 0) (wd i64 (sizeof AmRuntimeWord)) (tn i64 (call-leaf tlen)))
    (while (< i 60000)
      (put! y 17 (call-leaf one x 24)) (put-u32! y (+ 2188 wd) (call-leaf rnd x 2)) (put-u32! y (+ 2192 wd) (- 1 (load-u32 y (+ 2188 wd))))
      (if (= (call-leaf one x 16) 1) (put-u32! y (+ 2188 wd) (table-ref ScrollCounts (call-leaf rnd x 4))))
      (if (= (call-leaf one x 24) 1) (progn (put-u32! y (+ 2192 wd) 4294967295) (put-u32! y (+ 2188 wd) 2)))
      (put-u32! y (+ 2196 wd) (if (= (call-leaf one x 24) 1) (call-leaf rword x) 0))
      (put-u32! y (+ 2200 wd) (if (= (call-leaf one x 24) 1) (call-leaf rword x) 0))
      (put-u32! y (+ 2176 wd) (if (= (call-leaf one x 24) 1) (call-leaf rword x) 0)) (put-u32! y 40 7)
      (put-u32! x 32 (if (= (call-leaf one x 8) 1) (table-ref FrameSeqs (call-leaf rnd x 4)) (call-leaf rnd x 99)))
      (put-u32! z 16388 (call-leaf rnd x 7))
      (let ((k i64 0))
        (while (< k (load-u32 z 16388))
          (let ((n i64 (+ 16448 (* k 144))))
            (slice-memset! z n 0 144) (put! z (+ n 32) (table-ref NodeKinds (call-leaf rnd x 8)))
            (put-u32! z (+ n 8) (+ 50 (call-leaf rnd x 3))) (put-u32! z (+ n 40) (+ 70 k)) (put-u32! z (+ n 96) 5)
            (put-u32! z (+ n 136) (if (= (call-leaf one x 12) 1) (+ 6 (call-leaf rnd x 2)) (+ 4 (call-leaf rnd x 2))))
            (put! z (+ n 33) (if (= (call-leaf one x 16) 1) (+ 4 (call-leaf rnd x 4)) (call-leaf rnd x 4)))
            (put-u32! z (+ n 100) (if (= (call-leaf one x 6) 1) (table-ref NodeVels (call-leaf rnd x 3)) 0)))
          (set! k (+ k 1))))
      (let ((id i64 (+ 50 (call-leaf rnd x 3))) (gen i64 (+ 7 (call-leaf one x 24)))
            (tr i64 (+ 64 (* (load-u32 z 16388) 144))))
        (call-leaf mix w (call-leaf candidate-at y z none 0 tn tr id gen (load-u32 x 32))))
      (set! i (+ i 1)))
    (if (= (call-leaf pinned w 10) 0) (return 1))
    ;; With one lazy list it is the target. With two that have their own IDs, neither is.
    (slice-memset! z 16384 0 928) (put! y 17 0) (put-u32! y (+ 2188 wd) 1) (put-u32! y (+ 2192 wd) 0)
    (put-u32! y (+ 2196 wd) 0) (put-u32! y (+ 2200 wd) 0) (put-u32! y (+ 2176 wd) 0) (put-u32! z 16388 3)
    (put! z 16480 4) (put-u32! z 16456 50) (put! z 16624 9) (put-u32! z 16600 51) (put-u32! z 16632 70)
    (put! z 16768 0) (put-u32! z 16744 52) (put-u32! z 16776 71) (if (!= (call-leaf candidate-at y z none 0 tn 496 0 7 3) 1) (return 1))
    (put! z 16768 9) (if (!= (call-leaf candidate-at y z none 0 tn 496 0 7 3) -1) (return 1)) (put! z 16768 0)
    (if (or (!= (call-leaf candidate-at y z none 0 (+ 2204 wd) 496 0 7 3) 1) (!= (call-leaf candidate-at y z none 1 tn 496 0 7 3) -1)
            (!= (call-leaf candidate-at y z none 2 tn 496 0 7 3) -1) (!= (call-leaf candidate-at y z none 0 (+ 2203 wd) 496 0 7 3) -1)
            (!= (call-leaf candidate-at y z none 0 tn 63 0 7 3) -1) (!= (call-leaf candidate-at y z none 0 tn 495 0 7 3) -1)) (return 1))
    (put-u32! z 16388 0) (put-u32! y (+ 2188 wd) 0) (put-u32! y (+ 2192 wd) 1)
    (if (or (!= (call-leaf candidate-at y z none 0 tn 64 0 7 3) -1) (!= (call-leaf candidate-at y z none 0 tn 7 0 7 3) -1)) (return 1))
    (put-u32! z 16388 4294967295)
    (return (if (= (call-leaf candidate-at y z none 0 tn 928 0 7 3) -1) 0 1))))

;; The null output pointer, which a two-word return is the language's one way to build.
(def- no-out ((a i64)) -> (values (ptr i64 mut) i64) (return (values a 0)))

;; Fit a scroll window, replacing the node, the sample or the output with null when bad says so.
(def- window-at ((z (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut)) (out (ptr i64 mut))
                 (bad i64) (n i64) (s i64) (raw i64) (sv i64)) -> i64
  (cond ((= bad 1) (call-leaf mirror none z 0 144)) ((= bad 2) (call-leaf mirror none w 0 32)))
  (slice-sub node z 0 n) (slice-sub scroll w 0 s) (slice-sub nn none 0 n) (slice-sub ns none 0 s)
  (if (= bad 3)
    (let-mv ((p (ptr i64 mut)) (zero i64)) (call-leaf no-out 0)
      (return (call-leaf am_core_s_scroll_window node scroll raw sv p))))
  (return (cond ((= bad 1) (call-leaf am_core_s_scroll_window nn scroll raw sv out))
                ((= bad 2) (call-leaf am_core_s_scroll_window node ns raw sv out))
                (t (call-leaf am_core_s_scroll_window node scroll raw sv out)))))

;; One directed window case with rows of 10 in a viewport of 15.
(def- shows ((z (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut)) (out (ptr i64 mut))
             (from i64) (to i64) (total i64) (ih i64) (v0 i64) (v1 i64) (rc i64)) -> i64
  (ptr-put-i64! out 0 -9) (ptr-put-i64! out 1 -9) (ptr-put-i64! out 2 -9) (slice-memset! z 0 0 144) (slice-memset! w 0 0 32)
  (put-u32! z 40 11) (put-u32! z 56 15) (put-u32! z 68 total) (put-u32! z 72 (call-leaf m32 ih))
  (put-u32! z 88 4) (put-u32! z 100 (call-leaf m32 v0)) (put-u64! z 104 from) (put-u64! z 112 90)
  (put-u32! w 0 11) (put-u32! w 16 (call-leaf m32 v1)) (put-u32! w 20 6)
  (return (if (and (= (call-leaf window-at z w none out 0 144 32 to 0) rc)
                   (or (= rc 0) (and (= (ptr-load-i64 out 0) (if (< to 0) 0 to))
                                     (= (ptr-load-i64 out 1) 4) (= (ptr-load-i64 out 2) 6)))) 1 0)))

(const-table Vels (array i64 15)
  (0 -1 255 256 511 512 513 767 768 2147483647 -2147483648 -256 -512 -511 -768))
(const-table Heights (array i64 5) (0 1 15 20 -1)) (const-table Items (array i64 9) (0 1 7 10 10 10 -10 -1 -2147483648))
(const-table SampleVels (array i64 6) (0 -1 256 512 -2147483648 -255))

;; Directed windows: from, to, items, item height, old and new velocity, and whether the window fits.
(const-table Shows (array i64 126)
  ;; First and last visible row, and the end clamped to the number of rows.
  (42 44 20 10 0 0 1   39 41 20 10 0 0 0   44 46 20 10 0 0 0
   44 46 6 10 0 0 1    44 46 5 10 0 0 1    44 46 7 10 0 0 0    39 40 5 10 0 0 0
   ;; Row heights that are not positive, then velocity bands of 256.
   42 42 20 -10 0 0 0  42 42 20 0 0 0 0    42 42 20 -2147483648 0 0 0
   42 44 20 10 255 256 0   42 44 20 10 512 767 1   42 44 20 10 512 768 0   42 44 20 10 -300 300 1
   ;; Clamp negatives; a row leaves at the top; a viewport ends exactly on a row.
   3 -1 20 10 0 0 1    3 -9223372036854775808 20 10 0 0 1
   9 10 20 10 0 0 0    45 46 20 10 0 0 0))

;; Offsets, heights and velocities on their boundaries, including negative and largest values, then the
;; directed rows and bands that pin each comparison on both sides.
(def- windows ((x (slice u8 mut)) (z (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut)) (out (ptr i64 mut))) -> i64
  (let ((i i64 0))
    (while (< i 120000)
      (let* ((v i64 (table-ref Vels (call-leaf rnd x 15))) (raw i64 0) (sv i64 (call-leaf one x 6)))
        (slice-memset! z 0 0 144) (slice-memset! w 0 0 32)
        (put-u32! z 40 11) (put-u32! z 56 (call-leaf m32 (table-ref Heights (call-leaf rnd x 5))))
        (put-u32! z 68 (call-leaf rnd x 12)) (put-u32! z 72 (call-leaf m32 (table-ref Items (call-leaf rnd x 9))))
        (put-u32! z 88 (if (= (call-leaf one x 6) 1) (- 4294967040 (call-leaf rnd x 3)) 4))
        (put-u32! z 100 (call-leaf m32 v)) (put-u64! z 104 (call-leaf rnd x 100)) (put-u64! z 112 (call-leaf rnd x 100))
        (put-u32! w 0 (+ 11 (call-leaf one x 16)))
        (put-u32! w 16 (call-leaf m32 (if (= (call-leaf one x 4) 1) (table-ref SampleVels (call-leaf rnd x 6)) v)))
        (put-u32! w 20 (if (= (call-leaf one x 6) 1) (+ 4294967039 (call-leaf rnd x 3)) (call-leaf rnd x 400)))
        (if (= (call-leaf one x 12) 1) (put-u64! z 112 (- 0 (call-leaf rnd x 30))))
        (if (= (call-leaf one x 12) 1) (put-u64! z 104 (- 0 (call-leaf rnd x 30))))
        (if (= (call-leaf one x 30) 1)
          (progn (put-u64! z 104 (- 9223372036854775807 (call-leaf rnd x 30))) (put-u64! z 112 9223372036854775807)))
        (set! raw (if (= (call-leaf one x 3) 1) (+ (load-u64 z 104) (call-leaf rnd x 5)) (- (call-leaf rnd x 140) 20)))
        (if (= (call-leaf one x 40) 1) (set! raw (if (= (call-leaf one x 2) 1) -9223372036854775808 9223372036854775807)))
        (ptr-put-i64! out 0 -9) (ptr-put-i64! out 1 -9) (ptr-put-i64! out 2 -9)
        (let ((rc i64 (call-leaf window-at z w none out 0 144 32 raw sv)))
          (call-leaf mix w rc)
          ;; A refusal promises no output, so only a fitted window joins the digest.
          (if (!= rc 0)
            (progn (call-leaf mix w (ptr-load-i64 out 0)) (call-leaf mix w (ptr-load-i64 out 1))
                   (call-leaf mix w (ptr-load-i64 out 2))))))
      (set! i (+ i 1)))
    (if (= (call-leaf pinned w 11) 0) (return 1))
    ;; First and last visible rows, the end clamped to the total, item heights, velocity bands, and a negative
    ;; offset that clamps to zero without a new generation.
    (set! i 0)
    (while (< i 126)
      (if (= (call-leaf shows z w none out (table-ref Shows i) (table-ref Shows (+ i 1)) (table-ref Shows (+ i 2))
               (table-ref Shows (+ i 3)) (table-ref Shows (+ i 4)) (table-ref Shows (+ i 5))
               (table-ref Shows (+ i 6))) 0) (return 1))
      (set! i (+ i 7)))
    (ptr-put-i64! out 0 -9) (ptr-put-i64! out 1 -9) (ptr-put-i64! out 2 -9)
    (if (or (!= (call-leaf window-at z w none out 0 144 32 -7 1) 1) (!= (ptr-load-i64 out 0) 0)
            (!= (call-leaf window-at z w none out 0 144 32 91 1) 1) (!= (ptr-load-i64 out 0) 90)
            (!= (ptr-load-i64 out 1) -9) (!= (ptr-load-i64 out 2) -9)) (return 1))
    (ptr-put-i64! out 0 -9)
    (if (or (!= (call-leaf window-at z w none out 3 144 32 1 1) 0) (!= (call-leaf window-at z w none out 1 144 32 1 1) 0)
            (!= (call-leaf window-at z w none out 2 144 32 1 1) 0) (!= (call-leaf window-at z w none out 0 119 32 1 1) 0)
            (!= (call-leaf window-at z w none out 0 144 23 1 1) 0) (!= (ptr-load-i64 out 0) -9)
            (!= (ptr-load-i64 out 1) -9) (!= (ptr-load-i64 out 2) -9)) (return 1))
    (return (if (and (= (call-leaf window-at z w none out 0 120 24 1 1) 1) (= (ptr-load-i64 out 0) 1)
                     (= (ptr-load-i64 out 1) -9) (= (ptr-load-i64 out 2) -9)) 0 1))))

;; Every event kind against every profile, tree, admission and epoch, which is the whole input of this leaf.
(def- events ((x (slice u8 mut)) (w (slice u8 mut)) (none (slice u8 mut))) -> i64
  (put-u32! x 28 23) (put-u32! x 20 17)
  (let ((kind i64 0))
    (while (< kind 256)
      (let ((k i64 0))
        (while (< k 48)
          (put! x 16 (bit-and k 1)) (put! x 19 (shr k 4)) (slice-memset! x 16384 0 64) (put! x 16384 kind)
          (put-u32! x 16428 (table-ref Reqs (bit-and (shr k 2) 3))) (slice-sub app x 0 2172) (slice-sub rec x 16384 56)
          (call-leaf mix w (call-leaf am_core_s_event_route app rec (bit-and (shr k 1) 1)))
          (set! k (+ k 1))))
      (set! kind (+ kind 1)))
    (if (= (call-leaf pinned w 12) 0) (return 1))
    ;; Deep links and lifecycle events need UI admission.
    (put! x 16 1) (slice-sub app x 0 2172) (slice-sub rec x 16384 56) (set! kind 0)
    (while (< kind 2)
      (slice-memset! x 16384 0 64) (put! x 16384 (if (= kind 1) 19 14)) (put-u32! x 16428 23)
      (if (or (!= (call-leaf am_core_s_event_route app rec 0) -1) (!= (call-leaf am_core_s_event_route app rec 1) 2))
        (return 1))
      (set! kind (+ kind 1)))
    (slice-sub na none 0 2172) (slice-sub nr none 0 56) (call-leaf mirror none x 0 2172)
    (if (!= (call-leaf am_core_s_event_route na rec 1) -1) (return 1)) (call-leaf mirror none x 16384 56)
    (if (!= (call-leaf am_core_s_event_route app nr 1) -1) (return 1))
    (slice-sub exact-a x 0 32) (slice-sub short-a x 0 31) (slice-sub exact-r x 16384 48) (slice-sub short-r x 16384 47)
    (return (if (and (= (call-leaf am_core_s_event_route exact-a exact-r 1) 2)
                     (= (call-leaf am_core_s_event_route short-a rec 1) -1)
                     (= (call-leaf am_core_s_event_route app short-r 1) -1)) 0 1))))

;; Start one family from zeroed buffers and its own seed, as the C statics did.
(def- reset ((x (slice u8 mut)) (y (slice u8 mut)) (z (slice u8 mut)) (w (slice u8 mut)) (i i64)) -> i64
  (slice-memset! x 0 0 (len x)) (slice-memset! y 0 0 (len y)) (slice-memset! z 0 0 (len z)) (slice-memset! w 0 0 (len w))
  (put-u64! x 81920 (+ 88172645463325252 i))
  (return 0))

;; 0, or the number of the first leaf whose family fails. The harness reads that number as the exit code, so a
;; planted fault has to fail in its own family and no earlier one.
(def am_runtime_t_cases ((x (slice u8 mut)) (y (slice u8 mut)) (z (slice u8 mut)) (w (slice u8 mut))
                         (none (slice u8 mut)) (neg (slice u8 mut)) (out (ptr i64 mut))) -> i64
  (call-leaf reset x y z w 0) (if (!= (call-leaf batches x w none) 0) (return 1))
  (call-leaf reset x y z w 1) (if (!= (call-leaf completions x w none) 0) (return 2))
  (call-leaf reset x y z w 2) (if (!= (call-leaf capacities x) 0) (return 3))
  (call-leaf reset x y z w 3) (if (!= (call-leaf replies x w none) 0) (return 4))
  (call-leaf reset x y z w 4) (if (!= (call-leaf begins x y w none) 0) (return 5))
  (call-leaf reset x y z w 5) (if (!= (call-leaf guards x y w none) 0) (return 6))
  (call-leaf reset x y z w 6) (if (!= (call-leaf commits x y z w none neg) 0) (return 7))
  (call-leaf reset x y z w 7) (if (!= (call-leaf finishes x y w none) 0) (return 8))
  (call-leaf reset x y z w 8) (if (!= (call-leaf candidates x y z w none) 0) (return 9))
  (call-leaf reset x y z w 9) (if (!= (call-leaf windows x z w none out) 0) (return 10))
  (call-leaf reset x y z w 10) (if (!= (call-leaf events x w none) 0) (return 11))
  (return 0))
