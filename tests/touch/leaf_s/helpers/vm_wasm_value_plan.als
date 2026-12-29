;;; Random programs over the am_rt_* C ABI that need no app, for Wasm32: strings, pairs, vectors, structs, effects, equality,
;;; freezing, budgets and VNodes under all three profiles, with values at their limits and full arenas. wasm_values.aln links
;;; this once with am_rt_leaf_s.als and once with the last am_vm.c. The digests of every status, trap, budget, result and arena
;;; byte must agree. vm_value_cases.aln goes deeper on 64-bit targets, whose struct offsets its helpers know.
;;; A leaf cannot call C on Wasm32, so this only plans. The host asks for a call (plan_next), takes its arguments (plan_arg),
;;; makes it and hands back the result (plan_done).
;;;
;;; Bytes of m: 0 generator, 8 *err, 16 successes, 24 address of m, 32 digest, 40 programs left, 48 calls left, 56 mode,
;;; 64 part, 72 kind, 80 items, 88 item, 96 stage, 128 arguments of the call, 256 the context, 384 and 416 two arenas, 512 a
;;; pool of 24 values, 768 the arguments of a node, 1024 text, 3072 elements, 8192 an app of which only the profile is read, and
;;; from 262144 on the memory of the arenas.

;; Word k of the state, and a store of one.
(def- st ((m (slice u8)) (k i64)) -> i64 (return (load-u64 m (* k 8))))
(def- st-put ((m (slice u8 mut)) (k i64) (v i64)) -> i64 (put-u64! m (* k 8) v) (return 0))

;; Unsigned remainder.
(def- rem ((x i64) (n i64)) -> i64 (return (- x (* (udiv x n) n))))

;; Next draw below n, one of n numbers of `bits` bits packed in xs, and 1 once in n draws.
(def- draw ((m (slice u8 mut)) (n i64)) -> i64
  (let ((x i64 (bit-and (+ (* (load-u64 m 0) 1103515245) 12345) 2147483647)))
    (put-u64! m 0 x)
    (return (call-leaf rem (shr x 10) n))))
(def- one-of ((m (slice u8 mut)) (n i64) (bits i64) (xs i64)) -> i64
  (return (bit-and (shr xs (* bits (call-leaf draw m n))) (- (shl 1 bits) 1))))
(def- rare ((m (slice u8 mut)) (n i64)) -> i64 (return (if (= (call-leaf draw m n) 0) 1 0)))

;; Fold a word into the digest, which stays below 2^31 - 1.
(def- fold ((m (slice u8 mut)) (v i64)) -> i64
  (let* ((h i64 (call-leaf rem (+ (* (load-u64 m 32) 65599) (bit-and v 4294967295)) 2147483647)))
    (put-u64! m 32 (call-leaf rem (+ (* h 65599) (shr v 32)) 2147483647))
    (return 0)))

;; A tagged integer at a limit, one past it, or between, and rarely some other word.
(def- edge ((m (slice u8 mut)) (lo i64) (hi i64)) -> i64
  (let ((k i64 (call-leaf draw m 240)))
    (if (= k 0) (return (shl (+ hi 1) 3)))
    (if (= k 1) (return (shl (- lo 1) 3)))
    (if (= k 2) (return (bit-or (call-leaf one-of m 7 7 0x640e11c481) (shl (call-leaf draw m 4) 61))))
    (if (< k 72) (return (shl hi 3)))
    (if (< k 144) (return (shl lo 3)))
    (return (shl (+ lo (call-leaf rem (+ (shl (call-leaf draw m 65536) 32) (+ (shl (call-leaf draw m 65536) 16) (call-leaf draw m 65536))) (+ (- hi lo) 1))) 3))))

;; A value of the pool.
(def- pooled ((m (slice u8 mut))) -> i64 (return (load-u64 m (+ 512 (* 8 (call-leaf draw m 24))))))

;; The same, but mostly one with this tag if there is any.
(def- typed ((m (slice u8 mut)) (tag i64)) -> i64
  (let ((i i64 (call-leaf draw m 24)) (left i64 (if (= (call-leaf rare m 8) 1) 0 24)))
    (while (> left 0)
      (if (= (bit-and (load-u64 m (+ 512 (* 8 i))) 7) tag) (return (load-u64 m (+ 512 (* 8 i)))))
      (set! i (if (= i 23) 0 (+ i 1)))
      (set! left (- left 1)))
    (return (call-leaf pooled m))))

;; Set argument k of the next call.
(def- arg-put ((m (slice u8 mut)) (k i64) (v i64)) -> i64 (put-u64! m (+ 128 (* k 8)) v) (return 0))
(def plan_arg ((m (slice u8)) (k i64)) -> i64 (return (load-u64 m (+ 128 (* k 8)))))

;; Letters, and once in `odd` bytes a part of a longer character. Returns n.
(def- letters ((m (slice u8 mut)) (from i64) (n i64) (odd i64)) -> i64
  (let ((i i64 from))
    (while (< i n)
      (put! m (+ 1024 i)
        (if (= (call-leaf rare m odd) 1)
          (bit-and (shr (if (= (call-leaf draw m 2) 0) 0xaca09f90908f8000 0xf4f0ede2e0c3c2bf) (* 8 (call-leaf draw m 8))) 255)
          (+ 97 (call-leaf draw m 26))))
      (set! i (+ i 1)))
    (return n)))

;; Plan a string (call 1): letters with odd bytes, or with one character of two to four bytes for slices to cut.
(def- plan-string ((m (slice u8 mut))) -> i64
  (let ((n i64 0))
    (if (= (call-leaf rare m 3) 1)
      (let ((k i64 (call-leaf draw m 3)))
        (set! n (call-leaf letters m 0 (call-leaf draw m 19) 1000))
        (put-u32! m (+ 1024 n) (cond ((= k 0) 0xa9c3) ((= k 1) 0xac82e2) (t 0x80989ff0)))
        (set! n (call-leaf letters m (+ n (+ k 2)) (+ n 7) 1000)))
      (set! n (call-leaf letters m 0 (call-leaf draw m 40) (call-leaf one-of m 4 10 0x809fa3e8))))
    ;; A line break, which the payload of a native effect needs.
    (if (and (> n 0) (= (call-leaf rare m 4) 1)) (put! m (+ 1024 (call-leaf draw m n)) 10))
    (call-leaf arg-put m 0 (if (= (call-leaf rare m 30) 1) 0 (+ (load-u64 m 24) 1024)))
    (call-leaf arg-put m 1 n)
    (return 1)))

;; Properties: the lowest and the highest value that id admits.
(def- limit ((id i64) (high i64)) -> i64
  (if (= high 0)
    (return (cond ((or (= id 1) (= id 9)) -2147483648) ((or (= id 3) (= id 23)) 16) ((= id 4) 100) ((= id 16) 1) ((= id 24) -536870912)
                  ((= id 26) -5760) (t 0))))
  (return (cond ((or (= id 1) (= id 16)) 4294967295) ((or (= id 3) (= id 23)) 4096) ((= id 4) 900) ((or (= id 5) (= id 24)) 536870911)
                ((= id 8) 255) ((= id 9) 2147483647) ((= id 14) 65535) ((= id 19) 256) ((= id 26) 5760) ((= id 27) 10000)
                ((or (= id 15) (= id 29)) 2) ((= id 22) 7) ((= id 28) 3) ((= id 30) 4) (t 1))))

;; Integer i of a style, and of the state of a list, whose last two describe a jump.
(def- style-item ((m (slice u8 mut)) (i i64)) -> i64
  (if (and (or (< i 2) (= i 13) (= i 16)) (= (call-leaf rare m 2) 1)) (return (if (= i 16) 2040 -8)))
  (return (call-leaf edge m 0 (cond ((or (= i 11) (= i 12)) 4096) ((or (= i 14) (= i 16)) 3) ((= i 15) 5) ((= i 17) 63)
                                    ((= (call-leaf rare m 2) 1) 900) (t 536870911)))))
(def- extra-item ((m (slice u8 mut)) (i i64)) -> i64
  (return (call-leaf edge m (cond ((= i 0) 1) ((= i 2) 16) (t 0))
            (cond ((= i 1) 16777216) ((= i 2) 65536) ((or (= i 3) (= i 4)) 32) ((= i 5) 288230376151711743) (t 4294967295)))))

;; Plan a pair (call 2) of a and b.
(def- plan-pair ((m (slice u8 mut)) (a i64) (b i64)) -> i64
  (call-leaf arg-put m 0 a) (call-leaf arg-put m 1 b) (return 2))

;; Plan the property pair of item i, whose text takes a call of its own first (stage 1).
(def- plan-property ((m (slice u8 mut)) (kind i64) (i i64)) -> i64
  (call-leaf st-put m 12 2)
  (if (and (= i 0) (= (call-leaf rare m 9) 0))
    (progn
      (if (= kind 6) (return (call-leaf plan-pair m 128 (call-leaf edge m 1 4294967295))))
      (if (= kind 12)
        (progn (put-u32! m 1024 0x70616d) (call-leaf st-put m 12 1) (call-leaf st-put m 13 864)
               (call-leaf arg-put m 0 (+ (load-u64 m 24) 1024)) (call-leaf arg-put m 1 3) (return 1)))))
  (if (= (call-leaf rare m 3) 1)
    (progn (call-leaf st-put m 12 1) (call-leaf st-put m 13 (* 8 (+ 100 (call-leaf draw m 11)))) (return (call-leaf plan-string m))))
  (let ((id i64 (+ 1 (call-leaf draw m 33))))
    (return (call-leaf plan-pair m (if (= (call-leaf rare m 40) 1) (call-leaf pooled m) (shl id 3))
              (if (= (call-leaf rare m 12) 1) (call-leaf one-of m 3 5 0x629)
                (call-leaf edge m (call-leaf limit id 0) (call-leaf limit id 1)))))))

;; Start part p of a node: how many items it has, or -1 for a value of its own.
(def- start-part ((m (slice u8 mut)) (p i64)) -> i64
  (let ((kind i64 (call-leaf st m 9)) (n i64 -1))
    (cond
      ((= p 2) (if (not (and (= (call-leaf rare m 3) 1) (!= kind 6) (!= kind 12)))
                 (set! n (if (= (call-leaf rare m 50) 1) 65 (+ (call-leaf draw m 4) (if (or (= kind 6) (= kind 12)) 1 0))))))
      ((= p 3) (if (= (call-leaf rare m 2) 1) (set! n (if (= (call-leaf rare m 50) 1) 17 (call-leaf draw m 4)))))
      ((= p 4) (if (and (or (< kind 4) (= kind 8) (= (call-leaf rare m 20) 1)) (= (call-leaf rare m 2) 1)) (set! n (call-leaf draw m 4))))
      ((= p 5) (if (= (call-leaf rare m 2) 1) (set! n (call-leaf one-of m 7 5 0x26849251))))
      (t (set! n (cond ((= kind 9) (if (= (call-leaf rare m 20) 1) 6 7)) ((and (= kind 8) (= (call-leaf rare m 2) 1)) 2) (t -1)))))
    (call-leaf st-put m 8 p) (call-leaf st-put m 10 n) (call-leaf st-put m 11 0) (call-leaf st-put m 12 0)
    (return 0)))

;; Plan the next call that the node needs: its parts one by one, each a vector, then the node (call 28).
(def- plan-node ((m (slice u8 mut))) -> i64
  (while (< (call-leaf st m 8) 7)
    (let ((p i64 (call-leaf st m 8)) (n i64 (call-leaf st m 10)) (i i64 (call-leaf st m 11)))
      (if (< n 0)
        (progn (put-u64! m (+ 768 (* p 8)) (if (= (call-leaf rare m 40) 1) (call-leaf pooled m) 1)) (call-leaf start-part m (+ p 1)))
        (progn
          (if (= i n)
            (progn (call-leaf st-put m 12 3) (call-leaf arg-put m 0 (+ (load-u64 m 24) 3072)) (call-leaf arg-put m 1 n) (return 3)))
          (if (= p 2) (return (call-leaf plan-property m (call-leaf st m 9) i)))
          (if (= p 3)
            (progn (call-leaf st-put m 12 2)
              (return (call-leaf plan-pair m (if (= (call-leaf rare m 9) 1) (call-leaf edge m 0 255) (shl (+ 2 (call-leaf draw m 17)) 3))
                                         (if (= (call-leaf rare m 5) 1) 0 (call-leaf edge m 1 4294967295))))))
          (put-u64! m (+ 3072 (* i 8))
            (cond ((= p 5) (call-leaf style-item m i)) ((= p 6) (call-leaf extra-item m (if (= n 2) (+ i 5) i)))
                  ((= (call-leaf rare m 20) 1) (call-leaf pooled m)) (t (load-u64 m 696))))
          (call-leaf st-put m 11 (+ i 1))))))
  ;; Now and then with few bytes, little work or no arena.
  (if (= (call-leaf rare m 6) 1) (put-u32! m 388 (+ (load-u32 m 392) (* 8 (call-leaf draw m 60)))))
  (put-u64! m 312 (if (= (call-leaf rare m 25) 1) (call-leaf draw m 9) 5000))
  (if (= (call-leaf rare m 40) 1) (put-u32! m 260 0))
  (call-leaf st-put m 7 2)
  (call-leaf arg-put m 0 (if (= (call-leaf rare m 90) 1) 0 (+ (load-u64 m 24) 768)))
  (call-leaf arg-put m 1 (if (= (call-leaf rare m 12) 1) (call-leaf draw m 9) 7))
  (return 28))

;; Plan one call on values of the pool. The numbers are those of `calls` in wasm_values.aln.
(def- plan-value ((m (slice u8 mut))) -> i64
  (let ((k i64 (call-leaf draw m 38)) (elems i64 (+ (load-u64 m 24) (+ 512 (* 8 (call-leaf draw m 16))))))
    (if (> k 31)
      (progn
        (call-leaf st-put m 7 1)
        (call-leaf st-put m 9 (call-leaf one-of m 15 4 0xdccc99886654311))
        (put-u64! m 768 (if (= (call-leaf rare m 60) 1) (call-leaf pooled m) (shl (call-leaf st m 9) 3)))
        (put-u64! m 776 (call-leaf edge m -288230376151711744 288230376151711743))
        (put-u64! m 312 5000)
        (call-leaf start-part m 2)
        (return (call-leaf plan-node m))))
    (if (or (< k 2) (= k 30)) (return (call-leaf plan-string m)))
    ;; The tag of the first operand of calls 4 to 22, one digit each.
    (call-leaf arg-put m 0 (if (and (> k 3) (< k 23)) (call-leaf typed m (bit-and (shr (if (< k 14) 0x6622220222 0x144033333) (* 4 (- k (if (< k 14) 4 14)))) 7))
                             (call-leaf pooled m)))
    (call-leaf arg-put m 1 (if (or (= k 4) (= k 10) (= k 11) (= k 22)) (call-leaf typed m 2) (call-leaf pooled m)))
    (call-leaf arg-put m 2 (- (call-leaf draw m 14) 2))
    (if (or (= k 3) (= k 31))
      (progn (call-leaf arg-put m 0 (if (= (call-leaf rare m 25) 1) 0 elems)) (call-leaf arg-put m 1 (call-leaf draw m 9)) (return 3)))
    ;; Slices, accesses and copies take an offset second.
    (if (or (= k 5) (= k 6) (= k 14) (= k 16) (= k 18)) (call-leaf arg-put m 1 (- (call-leaf draw m 12) 2)))
    (if (= k 16) (call-leaf arg-put m 2 (call-leaf pooled m)))
    (if (= k 7) (call-leaf arg-put m 0 (sar (call-leaf edge m -288230376151711744 288230376151711743) (call-leaf one-of m 4 6 0xa090c3))))
    (if (= k 19)
      (progn (call-leaf arg-put m 0 (if (= (call-leaf rare m 3) 1) 4294967295 (+ 65536 (call-leaf draw m 2))))
             (call-leaf arg-put m 1 (if (= (call-leaf rare m 25) 1) 0 elems)) (call-leaf arg-put m 2 (if (= (call-leaf rare m 30) 1) 65536 (call-leaf draw m 6)))))
    (if (= k 20) (call-leaf arg-put m 1 (if (= (call-leaf rare m 9) 1) 4294967295 (call-leaf draw m 7))))
    (if (= k 22) (call-leaf arg-put m 0 (- (call-leaf draw m 9) 1)))
    (if (= k 25) (call-leaf arg-put m 0 (- (call-leaf draw m 9) 2)))
    (return k)))

;; Start an empty context over both arenas for a program of 44 calls. The first ones fill the nursery.
(def- start-program ((m (slice u8 mut))) -> i64
  (let ((base i64 (load-u64 m 24)) (i i64 0))
    (put-u32! m 384 (+ base 262144)) (put-u32! m 388 1048576) (put-u32! m 392 0) (put-u32! m 396 5)
    (put-u32! m 416 (+ base 1310720)) (put-u32! m 420 65536) (put-u32! m 424 0) (put-u32! m 428 1)
    (put-u32! m 256 (if (= (call-leaf rare m 6) 1) 0 (+ base 8192))) (put-u32! m 260 (+ base 416))
    (put-u32! m 264 (+ base 384)) (put-u32! m 268 (+ base 416)) (put-u32! m 296 2)
    (put-u32! m 300 (if (= (call-leaf rare m 9) 1) 255 0)) (put-u64! m 304 100) (put-u64! m 312 5000)
    (put-u32! m 320 (if (= (call-leaf rare m 6) 1) 0 63)) (put-u32! m 324 0)
    ;; The profile is byte 193083 of an app on Wasm32.
    (put! m 201275 (call-leaf draw m 3))
    (while (< i 24)
      (put-u64! m (+ 512 (* i 8)) (cond ((= i 1) 9) ((= i 2) 17) ((= i 3) 8) ((= i 4) 0) ((= i 5) -8) (t 1)))
      (set! i (+ i 1)))
    (call-leaf st-put m 6 44)
    (return 0)))

;; A word with the address of the arenas taken out.
(def- home ((m (slice u8)) (v i64)) -> i64
  (let ((d i64 (- v (+ (load-u64 m 24) 262144)))) (return (if (u< d 1114112) (+ 4294967296 d) v))))

;; Prepare n programs. The bytes of m start at address base.
(def plan_init ((m (slice u8 mut)) (base i64) (n i64)) -> i64
  (put-u64! m 0 20261228) (put-u64! m 16 0) (put-u64! m 24 base) (put-u64! m 32 7) (put-u64! m 40 n) (put-u64! m 56 0)
  (return (call-leaf start-program m)))

;; The next call to make, or 0 at the end.
(def plan_next ((m (slice u8 mut))) -> i64
  (put-u32! m 8 0)
  (if (= (call-leaf st m 7) 1) (return (call-leaf plan-node m)))
  (if (= (call-leaf st m 6) 0)
    (let ((i i64 0))
      (while (< i (load-u32 m 392)) (call-leaf fold m (call-leaf home m (load-u64 m (+ 262144 i)))) (set! i (+ i 8)))
      (set! i 0)
      (while (< i (load-u32 m 424)) (call-leaf fold m (call-leaf home m (load-u64 m (+ 1310720 i)))) (set! i (+ i 8)))
      (call-leaf st-put m 5 (- (call-leaf st m 5) 1))
      (if (= (call-leaf st m 5) 0) (return 0))
      (call-leaf start-program m)))
  (call-leaf st-put m 6 (- (call-leaf st m 6) 1))
  (if (= (call-leaf st m 6) 28) (put-u32! m 260 (+ (load-u64 m 24) 384)))
  (if (= (call-leaf rare m 3) 1)
    (progn (put-u64! m 304 (if (= (call-leaf rare m 6) 1) (call-leaf draw m 4) 100))
           (put-u64! m 312 (if (= (call-leaf rare m 6) 1) (call-leaf draw m 9) 5000))))
  ;; Now and then few bytes are left for the call.
  (if (= (call-leaf rare m 16) 1) (put-u32! m 388 (+ (load-u32 m 392) (* 8 (call-leaf draw m 6)))))
  (return (call-leaf plan-value m)))

;; Take the result of the call: fold what it did, and keep the value where the plan needs it.
(def plan_done ((m (slice u8 mut)) (v i64)) -> i64
  (let ((rc i64 (load-u32 m 8)) (mode i64 (call-leaf st m 7)) (stage i64 (call-leaf st m 12)))
    (call-leaf fold m rc) (call-leaf fold m (load-u32 m 324)) (call-leaf fold m (load-u64 m 304)) (call-leaf fold m (load-u64 m 312))
    (call-leaf fold m (call-leaf home m v))
    (if (= rc 0) (put-u64! m 16 (+ (load-u64 m 16) 1)))
    (put-u32! m 388 1048576)
    (if (= (call-leaf rare m 2) 1) (put-u32! m 324 0))
    (if (= mode 1)
      (cond
        ((= stage 1) (call-leaf st-put m 12 2) (call-leaf arg-put m 0 (call-leaf st m 13)) (call-leaf arg-put m 1 v) (return 2))
        ((= stage 2) (put-u64! m (+ 3072 (* 8 (call-leaf st m 11))) v) (call-leaf st-put m 11 (+ (call-leaf st m 11) 1)))
        (t (put-u64! m (+ 768 (* 8 (call-leaf st m 8))) v) (call-leaf start-part m (+ (call-leaf st m 8) 1))))
      (progn
        (if (= mode 2)
          (progn (call-leaf st-put m 7 0) (put-u32! m 260 (+ (load-u64 m 24) 384))
                 (if (= rc 0) (put-u64! m 696 v))))
        (if (= rc 0) (put-u64! m (+ 512 (* 8 (call-leaf draw m 23))) (if (u< v 4096) (shl v 3) v)))))
    (return 0)))

;; The number of calls that succeeded, above the digest in the low 31 bits.
(def plan_result ((m (slice u8))) -> i64 (return (bit-or (shl (load-u64 m 16) 31) (load-u64 m 32))))
