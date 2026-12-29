;;; Freestanding checks of am_vm_s_run. test_vm_leaf_s.aln appends this file to the shipped am_vm_leaf_s.als source.
;;; Every failure returns its own ID, so a source mutant has to fail at the check that covers it.

;; Operand edges: small integers, shift counts, powers of two, the i59 limits, immediates and words outside i59.
(const-table edges (array i64 26)
  (0 8 -8 16 -16 56 -56 456 464 472 512 4294967296 -4294967296 34359738368 34359738376 1152921504606846976
   -1152921504606846976 2305843009213693944 -2305843009213693952 1 9 17 2305843009213693952 -2305843009213693960
   -9223372036854775808 4))

;; Write one function record.
(def- put-fn ((body (slice u8 mut)) (i i64) (start i64) (end i64) (arity i64) (locals i64)) -> i64
  (put-u32! body (* i 12) start)
  (put-u32! body (+ (* i 12) 4) end)
  (put-u16! body (+ (* i 12) 8) arity)
  (put-u16! body (+ (* i 12) 10) locals)
  (return 0))

;; Enter function 0 as am_vm_invoke does, with room for `limit` calls and `locals` registers.
(def- reset ((st (slice u8 mut)) (fuel i64) (limit i64) (locals i64)) -> i64
  (put-u64! st 0 fuel)
  (put-u64! st 8 0)
  (put-u64! st 16 (+ 32 (* limit 16)))
  (put-u64! st 24 (bit-or (* locals 8) (shl 32 32)))
  (return 0))

;; Run without a unit of work, which only comparisons need.
(def- run ((body (slice u8)) (nf i64) (consts (slice u8)) (regs (slice u8 mut)) (st (slice u8 mut))) -> i64
  (local-buf work 8)
  (put-u64! work 0 0)
  (return (call-leaf am_vm_s_run body nf consts regs st work)))

;; Run word on registers -77, x, y, z followed by RET r0. The results are the return code and r0; `bad` becomes 1 if any
;; other register, the fuel, the work or the saved pc is wrong, and 0 if not. A word that stops leaves the pc after it.
(def- run1 ((word i64) (x i64) (y i64) (z i64) (bad (slice u8 mut))) -> (values i64 i64)
  (local-buf body 20)
  (local-buf regs 64)
  (local-buf st 48)
  (local-buf work 8)
  (call-leaf put-fn body 0 0 2 0 4)
  (put-u32! body 12 word)
  (put-u32! body 16 25)
  (put-u64! regs 0 -77)
  (put-u64! regs 8 x)
  (put-u64! regs 16 y)
  (put-u64! regs 24 z)
  (put-u64! work 0 3)
  (call-leaf reset st 9 1 4)
  (slice-sub none body 0 0)
  (let ((rc i64 (call-leaf am_vm_s_run body 1 none regs st work)))
    (if (or (!= (load-u64 regs 8) x) (!= (load-u64 regs 16) y) (!= (load-u64 regs 24) z)
            (!= (load-u64 st 0) (if (= rc 0) 7 8)) (!= (load-u64 st 8) (if (= rc 0) 2 1))
            (!= (load-u64 work 0) (if (and (= rc 0) (= (bit-and word 255) 17)) 2 3)))
      (put-u64! bad 0 1)
      (put-u64! bad 0 0))
    (return (values rc (load-u64 regs 0)))))

;; 1 for a tagged integer in -2^58 .. 2^58 - 1.
(def- ref-int ((v i64)) -> i64
  (return (if (and (= (mod v 8) 0) (>= v -2305843009213693952) (< v 2305843009213693952)) 1 0)))

;; Reference arithmetic, by comparison, high products and repeated doubling or halving. A status is -4..-1.
(def- ref-arith ((op i64) (x i64) (y i64)) -> i64
  (if (= (bit-and (call-leaf ref-int x) (call-leaf ref-int y)) 0) (return -1))
  (let ((a i64 (/ x 8)) (b i64 (/ y 8)) (r i64 0) (n i64 0))
    (if (and (>= op 11) (<= op 13) (or (< b 0) (> b 58))) (return -4))
    (if (and (or (= op 9) (= op 10)) (= b 0)) (return -3))
    (set! r a)
    (cond
      ((= op 6) (set! r (- a (neg b))))
      ((= op 7) (set! r (+ a (neg b))))
      ((= op 8)
       (set! r (* a b))
       (if (!= (mulh a b) (if (< r 0) -1 0)) (return -2)))
      ((= op 9) (set! r (/ a b)))
      ((= op 10) (set! r (mod a b)))
      ((= op 11)
       (while (< n b)
         (set! r (+ r r))
         (if (or (< r -288230376151711744) (> r 288230376151711743)) (return -2))
         (set! n (+ n 1))))
      ((or (= op 12) (= op 13))
       (if (and (= op 13) (> b 0) (< a 0)) (set! r (+ a 576460752303423488)))
       (while (< n b)
         (set! r (/ (- r (bit-and r 1)) 2))
         (set! n (+ n 1))))
      ((= op 14) (set! r (- (+ a b) (bit-or a b))))
      ((= op 15) (set! r (- (+ a b) (bit-and a b))))
      ((= op 16) (set! r (- (bit-or a b) (bit-and a b))))
      ((= op 18) (return (if (> b a) 17 9)))
      (t (return (if (> a b) 9 17))))
    (return (if (or (< r -288230376151711744) (> r 288230376151711743)) -2 (* r 8)))))

;; Reference primitives on decoded integers. 4 marks one that am_rt_s_data runs.
(def- ref-prim ((id i64) (x i64) (y i64) (z i64)) -> i64
  (let ((tag i64 (bit-and x 7)) (a i64 (/ x 8)) (b i64 (/ y 8)) (c i64 (/ z 8)))
    (cond
      ((= id 3) (return (if (= x 1) 17 9)))
      ((= id 12) (return (if (= tag 6) 17 9)))
      ((= id 13) (return (if (= tag 3) 17 9)))
      ((= id 14) (return (if (= tag 2) 17 9)))
      ((= id 15) (return (if (= tag 0) 17 9)))
      ((= id 16) (return (if (= tag 4) 17 9)))
      ((or (< id 7) (= id 11)) (return 4))
      ((= (call-leaf ref-int x) 0) (return -1))
      ((= id 10) (return (if (= a -288230376151711744) -2 (* (if (< a 0) (neg a) a) 8))))
      ((= (call-leaf ref-int y) 0) (return -1))
      ((= id 8) (return (* (if (< a b) a b) 8)))
      ((= id 9) (return (* (if (> a b) a b) 8)))
      ((or (= (call-leaf ref-int z) 0) (> b c)) (return -1))
      ((< a b) (return y))
      (t (return (if (> a c) z x))))))

;; Reference equality of integers and immediates. 4 marks a pointer operand, which am_rt_s_data compares.
(def- ref-eq ((x i64) (y i64)) -> i64
  (if (or (> (bit-and x 7) 1) (> (bit-and y 7) 1)) (return 4))
  (return (if (= (bit-xor x y) 0) 17 9)))

;; Compare one word with its reference value v: a stop returns the word or a status and leaves r0.
(def- agrees ((word i64) (x i64) (y i64) (z i64) (v i64)) -> i64
  (local-buf bad 8)
  (let-mv ((rc i64) (r0 i64)) (call-leaf run1 word x y z bad)
    (if (!= (load-u64 bad 0) 0) (return 0))
    (if (= v 4) (return (if (and (= rc word) (= r0 -77)) 1 0)))
    (if (and (>= v -4) (< v 0)) (return (if (and (= rc v) (= r0 -77)) 1 0)))
    (return (if (and (= rc 0) (= r0 v)) 1 0))))

;; The operand checks, IDs 1..4, then every arithmetic opcode on every edge pair, ID op + 4.
(def- case-arith () -> i64
  (let ((i i64 0) (j i64 0) (op i64 6))
    (if (= (call-leaf agrees 0x02010006 1 0 0 -1) 0) (return 1))
    (if (= (call-leaf agrees 0x02010006 0 9 0 -1) 0) (return 2))
    (if (= (call-leaf agrees 0x02010006 2305843009213693952 0 0 -1) 0) (return 3))
    (if (= (call-leaf agrees 0x02010006 0 2305843009213693952 0 -1) 0) (return 4))
    (while (< op 20)
      (if (!= op 17)
        (progn
          (set! i 0)
          (while (< i 26)
            (set! j 0)
            (while (< j 26)
              (let ((x i64 (table-ref edges i)) (y i64 (table-ref edges j)))
                (if (= (call-leaf agrees (+ op 0x02010000) x y 0 (call-leaf ref-arith op x y)) 0) (return (+ op 4))))
              (set! j (+ j 1)))
            (set! i (+ i 1)))))
      (set! op (+ op 1)))
    (return 0)))

;; Every primitive on every edge triple. ID 30 + id.
(def- case-prim () -> i64
  (let ((id i64 0) (i i64 0))
    (while (< id 17)
      (set! i 0)
      (while (< i 17576)
        (let ((x i64 (table-ref edges (mod i 26))) (y i64 (table-ref edges (mod (/ i 26) 26)))
              (z i64 (table-ref edges (/ i 676))))
          (if (= (call-leaf agrees (+ 0x010023 (shl id 24)) x y z (call-leaf ref-prim id x y z)) 0)
            (return (+ 30 id))))
        (set! i (+ i 1)))
      (set! id (+ id 1)))
    ;; Pointer tags.
    (set! i 2)
    (while (< i 7)
      (set! id 12)
      (while (< id 17)
        (if (= (call-leaf agrees (+ 0x010023 (shl id 24)) (+ 4096 i) 0 0 (call-leaf ref-prim id (+ 4096 i) 0 0)) 0)
          (return (+ 30 id)))
        (set! id (+ id 1)))
      (set! i (+ i 1)))
    (return 0)))

;; Random operands of every magnitude, with some shift counts, bad tags and out-of-range words.
(def- case-fuzz ((n i64)) -> i64
  (let ((s i64 0x1e3779b97f4a7c15) (x i64 0) (y i64 0) (op i64 0))
    (while (> n 0)
      (set! s (bit-xor s (shl s 13)))
      (set! s (bit-xor s (shr s 7)))
      (set! s (bit-xor s (shl s 17)))
      (set! x (shl (sar s (+ 6 (bit-and (shr s 20) 55))) 3))
      (set! y (shl (sar (* s 0x2545f4914f6cdd1d) (+ 6 (bit-and (shr s 30) 55))) 3))
      (if (= (bit-and s 48) 0) (set! y (* (- (bit-and (shr s 40) 63) 2) 8)))
      (if (= (bit-and s 1984) 0) (set! x (+ x (bit-and (shr s 50) 7))))
      (set! op (+ 6 (bit-and (shr s 45) 15)))
      (if (> op 19) (set! op 8))
      (if (!= op 17)
        (if (= (call-leaf agrees (+ op 0x02010000) x y 0 (call-leaf ref-arith op x y)) 0) (return 50)))
      (set! n (- n 1)))
    (return 0)))

;; Moves, loads, NOT and the instructions that stop. IDs 51..58.
(def- case-moves () -> i64
  (local-buf body 24)
  (local-buf consts 32)
  (local-buf regs 64)
  (local-buf st 48)
  (let ((i i64 0))
    (if (= (call-leaf agrees 0x010001 -4242 0 0 -4242) 0) (return 51))
    (if (= (call-leaf agrees 0xffff0003 0 0 0 -8) 0) (return 52))
    (if (= (call-leaf agrees 0x7fff0003 0 0 0 262136) 0) (return 52))
    (if (= (call-leaf agrees 0xffff0004 0 0 0 1) 0) (return 53))
    (if (= (call-leaf agrees 0xff000005 0 0 0 9) 0) (return 54))
    (if (= (call-leaf agrees 0x00800005 0 0 0 17) 0) (return 54))
    ;; Only nil and false are false.
    (while (< i 26)
      (let ((x i64 (table-ref edges i)))
        (if (= (call-leaf agrees 0x010014 x 0 0 (if (or (= x 1) (= x 9)) 17 9)) 0) (return 55)))
      (set! i (+ i 1)))
    ;; 27..34 stop with their word whatever the operands hold.
    (set! i 27)
    (while (< i 35)
      (if (= (call-leaf agrees (+ i 0x02010000) 8 8 8 4) 0) (return 56))
      (set! i (+ i 1)))
    ;; TRAP takes its status from the signed immediate, and NOP does nothing.
    (if (= (call-leaf agrees 0xffff001a 0 0 0 -1) 0) (return 57))
    (call-leaf put-fn body 0 0 3 0 2)
    (put-u32! body 12 0xffffff00)
    (put-u32! body 16 0x00030002)
    (put-u32! body 20 25)
    (put-u64! consts 24 -12345)
    (call-leaf reset st 3 1 2)
    (if (or (!= (call-leaf run body 1 consts regs st) 0) (!= (load-u64 regs 0) -12345)
            (!= (load-u64 st 0) 0)) (return 58))
    (put-u32! body 12 0x8000001a)
    (call-leaf reset st 3 1 2)
    (if (!= (call-leaf run body 1 consts regs st) -32768) (return 57))
    (return 0)))

;; CMP_EQ on every edge pair and on two pointers, and what it leaves when work runs out. IDs 47..49.
(def- case-equal () -> i64
  (local-buf body 20)
  (local-buf regs 32)
  (local-buf st 48)
  (local-buf work 8)
  (slice-sub none body 0 0)
  (let ((i i64 0))
    (while (< i 676)
      (let ((x i64 (table-ref edges (mod i 26))) (y i64 (table-ref edges (/ i 26))))
        (if (= (call-leaf agrees 0x02010011 x y 0 (call-leaf ref-eq x y)) 0) (return 47)))
      (set! i (+ i 1)))
    ;; A pointer on either side stops, also when both words are equal.
    (set! i 2)
    (while (< i 8)
      (if (or (= (call-leaf agrees 0x02010011 (+ 4096 i) 8 0 4) 0) (= (call-leaf agrees 0x02010011 1 (+ 4096 i) 0 4) 0)
              (= (call-leaf agrees 0x02010011 (+ 4096 i) (+ 4096 i) 0 4) 0)) (return 48))
      (set! i (+ i 1)))
    ;; Two comparisons on one unit of work: the second is out of fuel, leaves r2 alone and takes the work to 0.
    (call-leaf put-fn body 0 0 2 0 4)
    (put-u32! body 12 0x00000111)
    (put-u32! body 16 0x00000211)
    (set! i -1)
    (while (< i 2)
      (put-u64! regs 0 9)
      (put-u64! regs 8 -77)
      (put-u64! regs 16 -77)
      (call-leaf reset st 9 1 4)
      (put-u64! work 0 i)
      (if (or (!= (call-leaf am_vm_s_run body 1 none regs st work) -5) (!= (load-u64 regs 8) (if (= i 1) 17 -77))
              (!= (load-u64 regs 16) -77) (!= (load-u64 work 0) 0) (!= (load-u64 st 0) (if (= i 1) 7 8))) (return 49))
      (set! i (+ i 1))))
  (return 0))

;; Primitive id reads exactly n registers, the last n of a span that ends with them. IDs 84..86 for n = 1..3.
(def- tight ((id i64) (n i64) (want i64)) -> i64
  (local-buf body 20)
  (local-buf store 24)
  (local-buf st 48)
  (slice-sub none body 0 0)
  (slice-sub regs store 0 (* n 8))
  (let ((i i64 0))
    (while (< i n)
      (put-u64! regs (* i 8) (* i 8))
      (set! i (+ i 1))))
  (call-leaf put-fn body 0 0 2 0 n)
  (put-u32! body 12 (+ 35 (shl id 24)))
  (put-u32! body 16 25)
  (call-leaf reset st 9 1 n)
  (if (or (!= (call-leaf run body 1 none regs st) 0) (!= (load-u64 regs 0) want)) (return (+ 83 n)))
  (return 0))

;; Every primitive that am_vm_s_run evaluates, on registers 0, 1 and 2 with none after its window.
(def- case-tight () -> i64
  (let ((id i64 12) (r i64 (call-leaf tight 3 1 9)))
    (while (and (= r 0) (< id 17))
      (set! r (call-leaf tight id 1 (if (= id 15) 17 9)))
      (set! id (+ id 1)))
    (if (= r 0) (set! r (call-leaf tight 10 1 0)))
    (if (= r 0) (set! r (call-leaf tight 8 2 0)))
    (if (= r 0) (set! r (call-leaf tight 9 2 8)))
    (if (= r 0) (set! r (call-leaf tight 7 3 8)))
    (return r)))

;; Count down from 5 with a backward jump, taking JMP_IF_FALSE on false, nil and (never) 0. IDs 60..63.
(def- case-jumps () -> i64
  (local-buf body 48)
  (local-buf regs 64)
  (local-buf st 48)
  (call-leaf put-fn body 0 0 9 1 4)
  ;; 0: r1 = 1; 1: r2 = r1 <= r0; 2: if !r2 goto 6; 3: r0 = r0 - r1; 4: r3 = r3 + r1; 5: goto 1; 6: r0 = r3; 7: goto 8; 8: ret
  (put-u32! body 12 0x00010103)
  (put-u32! body 16 0x00010213)
  (put-u32! body 20 0x00030216)
  (put-u32! body 24 0x01000007)
  (put-u32! body 28 0x01030306)
  (put-u32! body 32 0xfffb0015)
  (put-u32! body 36 0x00030001)
  (put-u32! body 40 0x00000015)
  (put-u32! body 44 0x00000019)
  (slice-sub none body 0 0)
  (put-u64! regs 0 40)
  (call-leaf reset st 100 1 4)
  (if (or (!= (call-leaf run body 1 none regs st) 0) (!= (load-u64 regs 0) 40)
          (!= (load-u64 st 0) 69)) (return 60))
  ;; r0 is the condition: nil and false jump over the NOP, so one more unit of fuel is left.
  (call-leaf put-fn body 0 0 3 1 4)
  (put-u32! body 12 0x00010016)
  (put-u32! body 16 0)
  (put-u32! body 20 25)
  (let ((i i64 0))
    (while (< i 26)
      (let ((x i64 (table-ref edges i)))
        (put-u64! regs 0 x)
        (call-leaf reset st 9 1 4)
        (if (or (!= (call-leaf run body 1 none regs st) 0)
                (!= (load-u64 st 0) (if (or (= x 1) (= x 9)) 7 6))) (return 61)))
      (set! i (+ i 1))))
  ;; Fuel runs out before the third instruction, and the state still names it.
  (put-u64! regs 0 0)
  (call-leaf reset st 2 1 4)
  (if (or (!= (call-leaf run body 1 none regs st) -5) (!= (load-u64 st 0) 0) (!= (load-u64 st 8) 2))
    (return 62))
  (return 0))

;; f0(a) = [r1 = 7; r3 = f1(r1, r2) with a window at r1; ret r3], f1(x, y) leaves r2 nil and returns whether it is.
;; Then the same window as a tail call, a stop and resume inside the callee, and the fuel and depth limits. IDs 70..79.
(def- case-calls () -> i64
  (local-buf body 64)
  (local-buf regs 256)
  (local-buf st 64)
  (slice-sub none body 0 0)
  (call-leaf put-fn body 0 0 4 1 4)
  (call-leaf put-fn body 1 4 8 2 3)
  (put-u32! body 24 0x00070103)
  (put-u32! body 28 0x00000204)
  ;; CALL dst 3, base 1, fn 1
  (put-u32! body 32 (+ (+ 23 (shl 3 8)) (+ (shl 1 14) (shl 1 20))))
  (put-u32! body 36 0x00000319)
  ;; f1: r2 = IS_NIL r2; if !r2 goto ret r2; ret r0; ret r2
  (put-u32! body 40 0x03020223)
  (put-u32! body 44 0x00010216)
  (put-u32! body 48 0x00000019)
  (put-u32! body 52 0x00000219)
  (slice-memset! regs 0 165 256)
  (call-leaf reset st 50 2 4)
  (if (!= (call-leaf run body 2 none regs st) 0) (return 70))
  (if (or (!= (load-u64 regs 0) 56) (!= (load-u64 regs 24) 56) (!= (shr (load-u64 st 24) 32) 32) (!= (shr (load-u64 st 8) 32) 0)
          (!= (bit-and (load-u64 st 24) 4294967295) 32)) (return 71))
  ;; Four instructions, the call's extra unit and three in f1.
  (if (!= (load-u64 st 0) 42) (return 72))
  (if (or (!= (load-u64 regs 56) 0xa5a5a5a5a5a5a5a5) (!= (load-u64 regs 40) 1)) (return 73))
  ;; Fuel 4 pays for the first two instructions; the call needs two more units and one to spare.
  (call-leaf reset st 4 2 4)
  (if (or (!= (call-leaf run body 2 none regs st) -5) (!= (load-u64 st 0) 0)) (return 74))
  (call-leaf reset st 3 2 4)
  (if (or (!= (call-leaf run body 2 none regs st) -5) (!= (load-u64 st 0) 0)) (return 74))
  (call-leaf reset st 50 0 4)
  (if (or (!= (call-leaf run body 2 none regs st) -6) (!= (load-u64 st 0) 46)) (return 75))
  ;; f1 stops at MAKE_VEC in its own frame. The caller stores a result and resumes.
  (put-u32! body 40 0x0200021c)
  (call-leaf reset st 50 2 4)
  (if (or (!= (call-leaf run body 2 none regs st) 0x0200021c) (!= (load-u64 st 8) 0x2000000005)
          (!= (load-u64 st 24) 0x3000000018)) (return 76))
  (put-u64! regs 48 9)
  (if (or (!= (call-leaf run body 2 none regs st) 0) (!= (load-u64 regs 0) 9)) (return 77))
  ;; A tail call slides its window down over itself and returns to f0's caller.
  (put-u32! body 32 (+ (+ 24 (shl 3 8)) (+ (shl 1 14) (shl 1 20))))
  (put-u32! body 40 0x03020223)
  (call-leaf reset st 50 0 4)
  (if (or (!= (call-leaf run body 2 none regs st) 0) (!= (load-u64 regs 0) 56)
          (!= (load-u64 regs 8) 1) (!= (load-u64 st 0) 44) (!= (load-u64 st 24) 0x2000000018)) (return 78))
  (return 0))

;; CALL carries its widest operands: result register 63, window 12 and function 4095. Then recursion to the depth
;; limit checks that every frame restores its own caller. IDs 80..83.
(def- case-wide () -> i64
  (local-buf work 8)
  (local-buf body 49184)
  (local-buf regs 4608)
  (local-buf st 144)
  (slice-sub none body 0 0)
  (call-leaf put-fn body 0 0 3 0 64)
  (call-leaf put-fn body 4095 3 4 1 1)
  (put-u32! body 49152 0x00210c03)
  (put-u32! body 49156 (+ (+ 23 (shl 63 8)) (+ (shl 12 14) (shl 4095 20))))
  (put-u32! body 49160 0x00003f19)
  (put-u32! body 49164 25)
  (call-leaf reset st 50 1 64)
  (if (or (!= (call-leaf run body 4096 none regs st) 0) (!= (load-u64 regs 0) 264)
          (!= (load-u64 regs 504) 264)) (return 80))
  ;; sum(n) = if n <= 0 then 0 else n + sum(n - 1), one function of 11 words over 5 registers.
  (slice-sub sum body 0 56)
  (call-leaf put-fn sum 0 0 11 1 5)
  (put-u32! sum 12 0x00000103)
  (put-u32! sum 16 0x01000213)
  (put-u32! sum 20 0x00010216)
  (put-u32! sum 24 0x00000119)
  (put-u32! sum 28 0x00010103)
  (put-u32! sum 32 0x01000307)
  (put-u32! sum 36 (+ (+ 23 (shl 4 8)) (shl 3 14)))
  (put-u32! sum 40 0x04000006)
  (put-u32! sum 44 0x00000019)
  (put-u64! regs 0 56)
  (call-leaf reset st 200 7 5)
  (if (or (!= (call-leaf run sum 1 none regs st) 0) (!= (load-u64 regs 0) 224)
          (!= (load-u64 st 24) 0x2000000028) (!= (shr (load-u64 st 8) 32) 0)) (return 81))
  (put-u64! regs 0 64)
  (call-leaf reset st 200 7 5)
  (if (or (!= (call-leaf run sum 1 none regs st) -6) (!= (shr (load-u64 st 24) 32) 144)) (return 82))
  ;; A short span is refused before anything is read.
  (slice-sub body15 body 0 15)
  (slice-sub regs7 regs 0 7)
  (slice-sub st47 st 0 47)
  (slice-sub work7 work 0 7)
  (if (or (!= (call-leaf run body15 1 none regs st) -1)
          (!= (call-leaf run sum 1 none regs7 st) -1)
          (!= (call-leaf run sum 1 none regs st47) -1)
          (!= (call-leaf am_vm_s_run sum 1 none regs st work7) -1)) (return 83))
  (return 0))

;; Run every case, with n random operand pairs, and return the first failing ID or 0.
(def vm_run_cases ((n i64)) -> i64
  (let ((r i64 (call-leaf case-arith)))
    (if (= r 0) (set! r (call-leaf case-prim)))
    (if (= r 0) (set! r (call-leaf case-moves)))
    (if (= r 0) (set! r (call-leaf case-equal)))
    (if (= r 0) (set! r (call-leaf case-tight)))
    (if (= r 0) (set! r (call-leaf case-jumps)))
    (if (= r 0) (set! r (call-leaf case-calls)))
    (if (= r 0) (set! r (call-leaf case-wide)))
    (if (= r 0) (set! r (call-leaf case-fuzz n)))
    (return r)))
