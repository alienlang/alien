;;; Replay cases for the gesture and resize leaves of lib/touch/am_core_leaf_s.aln. test_core_leaf_s.aln
;;; appends this file to that source, so the host, QEMU and Wasm32 objects run the same cases. The pins are the digests
;;; of the C functions the leaves replaced (am_primitives.c and am_runtime.c of 2b87c48d31) over these cases.

;; Next pseudorandom number below n. The generator state is the first word of b.
(def- rnd ((b (slice u8 mut)) (n i64)) -> i64
  (let ((x i64 (load-u64 b 0)))
    (set! x (bit-xor x (shl x 13)))
    (set! x (bit-xor x (shr x 7)))
    (set! x (bit-xor x (shl x 17)))
    (put-u64! b 0 x)
    (return (urem (shr x 20) n))))

;; Mix v into the digest at b[8].
(def- mix ((b (slice u8 mut)) (v i64)) -> i64
  (let ((h i64 (* (bit-xor (load-u64 b 8) v) 0x100000001b3)))
    (put-u64! b 8 (bit-xor h (shr h 29)))
    (return 0)))

;; A length: mostly below n, else around a power of two of either sign.
(def- length ((b (slice u8 mut)) (n i64)) -> i64
  (if (!= (call-leaf rnd b 8) 0) (return (call-leaf rnd b n)))
  (let ((v i64 (+ (shl 1 (call-leaf rnd b 64)) (- (call-leaf rnd b 3) 1))))
    (return (if (= (call-leaf rnd b 2) 0) v (- 0 v)))))

;; One register of the target.
(struct-layout Word (p c-ptr))

;; Pull, anchor, sheet and swipe steps from any phase. Small ranges make ties and thresholds common.
(def- gestures ((b (slice u8 mut))) -> i64
  (let* ((s i64 (+ (shl (call-leaf rnd b 4096) 3) (call-leaf rnd b 8))) (e i64 (+ (call-leaf rnd b 8) (if (= (call-leaf rnd b 16) 0) 64 0)))
         (range i64 (shl 16 (call-leaf rnd b 9))) (y i64 (call-leaf length b range)) (view i64 (call-leaf length b range))
         (kb i64 (if (= (call-leaf rnd b 2) 0) 0 (call-leaf length b range))) (peek i64 (call-leaf length b range))
         (top i64 (call-leaf length b range)) (speed i64 (- (call-leaf length b (shl range 4)) (shl range 3)))
         (hide i64 (call-leaf rnd b 2)) (near i64 (call-leaf rnd b 8))
         ;; A C caller leaves garbage above an enum argument in a 64-bit register.
         (junk i64 (if (= (sizeof Word) 8) (shl s 32) 0)))
    (call-leaf mix b (call-leaf am_prim_pull_step s (bit-or e junk) (call-leaf length b 4096)))
    ;; A pull arms at 2,048 and disarms below 1,593.
    (call-leaf mix b (call-leaf am_prim_pull_step s 0 (+ near 1589)))
    (call-leaf mix b (call-leaf am_prim_pull_step s 0 (+ near 2044)))
    (call-leaf mix b (call-leaf am_prim_sheet_anchor (- (call-leaf rnd b 20) 8) view kb peek top))
    (call-leaf mix b (call-leaf am_prim_sheet_step s 2 y speed view kb peek top hide))
    (call-leaf mix b (call-leaf am_prim_sheet_step s (bit-or e junk) y speed view kb peek top (bit-or hide (shl s 8))))
    (call-leaf mix b (call-leaf am_prim_sheet_step (bit-and s -4) 1 y 0 view kb peek top hide))
    ;; A release whose 180 ms of travel ends within a unit or two of the tie at 2,700 between two detents.
    (set! y (call-leaf rnd b 2300))
    (call-leaf mix b (call-leaf am_prim_sheet_step 1 1 (+ 2700 y) (- (- near 4) (udiv (* y 50) 9)) 10000 0 1600 400 0))
    (call-leaf mix b (call-leaf am_prim_swipe_step 1 1 (call-leaf rnd b 24) (call-leaf rnd b 40) (call-leaf rnd b 24)))
    (return (call-leaf mix b (call-leaf am_prim_swipe_step s (bit-or e junk) y view peek)))))

;; Store a Q4 length that is usually small, sometimes the largest valid one and rarely out of range.
(def- put-q4 ((b (slice u8 mut)) (at-byte i64)) -> i64
  (let ((k i64 (call-leaf rnd b 40)))
    (put-u32! b
      at-byte
      (cond
        ((= k 0) 0x1fffffff)
        ((= k 1)
         (if (= (call-leaf rnd b 2) 0) 0x20000000 0xffffffff))
        (t (call-leaf rnd b 3))))
    (return 0)))

;; Admit a VIEWPORT at b[128], alone (none is a null slice) or with INSETS at b[192], into the environment at b[64].
(def- resize ((b (slice u8 mut)) (none (slice u8))) -> i64
  (let ((i i64 0) (pair i64 (call-leaf rnd b 4)) (gen i64 (+ 1 (call-leaf rnd b 3))) (tree i64 (call-leaf rnd b 2)) (rc i64 0))
    (if (= (call-leaf rnd b 40) 0) (set! gen (+ 0xfffffeff (call-leaf rnd b 2))))
    (while (< i 36)
      ;; Now and then the turn already holds values that no event could have set.
      (call-leaf put-q4 b (+ 64 i))
      (set! i (+ i 4)))
    (put-u32! b 64 (+ gen (- 1 (call-leaf rnd b 3))))
    (put-u32! b 84 (+ 16 (call-leaf rnd b 2)))
    ;; Start from the values in force, then change a few.
    (slice-memset! b 128 0 128)
    (put-u32! b 144 (load-u32 b 84))
    (put-u64! b 152 (load-u64 b 68))
    (put-u64! b 160 (load-u64 b 76))
    (put-u64! b 216 (load-u64 b 88))
    (put-u32! b 224 (load-u32 b 96))
    (put-u32! b 180 gen)
    (put-u32! b 244 (if (= (call-leaf rnd b 20) 0) 0 gen))
    (put-u32! b 140 (call-leaf rnd b 20))
    (put-u32! b 204 (if (= (call-leaf rnd b 20) 0) 7 (load-u32 b 140)))
    (if (= (call-leaf rnd b 40) 0) (progn (put-u32! b 180 0) (put-u32! b 244 0) (put-u32! b 64 0)))
    (set! i (call-leaf rnd b 4))
    (while (> i 0)
      (call-leaf put-q4 b (+ (+ 152 (shl (call-leaf rnd b 4) 2)) (if (= (call-leaf rnd b 2) 0) 0 64)))
      (set! i (- i 1)))
    (set! i (call-leaf rnd b 12))
    (if (= i 0) (put-u32! b 144 (+ 15 (shl (call-leaf rnd b 2) 1))))
    (if (= i 1) (put-u32! b 144 (+ 128 (call-leaf rnd b 2))))
    (if (= i 2) (put-u32! b 148 (call-leaf rnd b 2)))
    ;; The leaf writes this record, so it cannot share b with the ones it reads.
    (local-buf env 40)
    (slice-memcpy! env 0 b 64 36)
    (slice-sub v b 128 64)
    (slice-sub r b 192 64)
    (if (= pair 0) (set! rc (call-leaf am_core_s_vp_admit env v none tree))
      (set! rc (call-leaf am_core_s_vp_admit env v r tree)))
    (call-leaf mix b rc)
    (set! i 0)
    (while (< i 40)
      (call-leaf mix b (load-u64 env i))
      (set! i (+ i 8)))
    (return 0)))

;; Digest of 20,000 cases of one family: 1 gestures or 2 resizes. b needs 256 bytes.
(def am_core_t_digest ((b (slice u8 mut)) (none (slice u8)) (family i64)) -> i64
  (let ((i i64 0))
    (put-u64! b 0 (+ 88172645463325252 family))
    (put-u64! b 8 0)
    (while (< i 20000)
      (if (= family 1) (call-leaf gestures b) (call-leaf resize b none))
      (set! i (+ i 1)))
    (return (load-u64 b 8))))

;; 0 when every family matches its pin, else the first one that does not.
(def am_core_t_turns ((b (slice u8 mut)) (none (slice u8))) -> i64
  (if (!= (call-leaf am_core_t_digest b none 1) 0xac31deb103d601c6) (return 1))
  (return (if (= (call-leaf am_core_t_digest b none 2) 0xb41f6c94b3dbd88d) 0 2)))
