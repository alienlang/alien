;;; Differential AMBC verifier cases. The runner compiles these against the live leaves;
;;; register VM execution cases live in vm_run_cases.als.

;; Decode independent little-endian instruction fields for the oracle and the generators.
(def- abc ((op i64) (a i64) (b i64) (c i64)) -> i64
  (return (+ op (+ (shl a 8) (+ (shl b 16) (shl c 24))))))

;; The immediate is signed for jumps and traps, unsigned for constant indices.
(def- ad ((op i64) (a i64) (imm i64)) -> i64
  (return (+ op (+ (shl a 8) (shl (bit-and imm 65535) 16)))))

;; Calls use two six-bit registers and a twelve-bit function index.
(def- call_word ((op i64) (d i64) (b i64) (fn i64)) -> i64
  (return (+ op (+ (shl d 8) (+ (shl b 14) (shl fn 20))))))

(const-table entry_arities (array u8 5) (0 2 1 2 3))
(const-table string_arities (array u8 8) (1 1 2 2 3 1 2 3))
(const-table primitive_arities (array u8 17) (2 1 1 1 2 3 2 3 2 2 1 1 1 1 1 1 1))

;; Check one instruction in the reference frame, using the wire operand classes, not the leaf's masks.
(def- word_ok ((body (slice u8)) (nf i64) (nc i64) (frame i64) (pc i64) (w i64)) -> i64
  (let* ((op i64 (bit-and w 255)) (a i64 (bit-and (shr w 8) 255)) (b i64 (bit-and (shr w 16) 255))
         (c i64 (shr w 24)) (locals i64 (load-u16 body (+ frame 10))) (imm i64 (shr w 16))
         (target i64 (+ (+ pc 1) (if (< imm 32768) imm (- imm 65536))))
         (fn i64 (shr w 20)) (base i64 (bit-and (shr w 14) 63)))
    (return (if
      (cond
        ((= op 0) (= op 0))
        ((or (= op 1) (= op 20) (= op 30) (= op 33)) (and (< a locals) (< b locals)))
        ((= op 2) (and (< a locals) (< imm nc)))
        ((or (= op 3) (= op 4) (= op 5) (= op 25)) (< a locals))
        ((or (and (>= op 6) (<= op 19)) (= op 29)) (and (< a locals) (< b locals) (< c locals)))
        ((or (= op 21) (= op 22))
         (and (or (= op 21) (< a locals)) (>= target (load-u32 body frame)) (< target (load-u32 body (+ frame 4)))))
        ((or (= op 23) (= op 24))
         (and (< fn nf) (< (bit-and a 63) locals) (<= (+ base (load-u16 body (+ (* 12 fn) 8))) locals)))
        ((= op 26) (>= imm 32768))
        ((= op 27) (and (< c 8) (< a locals) (<= (+ b (table-ref string_arities c)) locals)))
        ((= op 28) (and (< a locals) (<= (+ b c) locals)))
        ((= op 31) (and (< a locals) (< b locals) (< (+ c 1) locals)))
        ((= op 32) (and (< a locals) (<= (+ b (+ c 1)) locals)))
        ((= op 34) (and (< a locals) (>= c 2) (<= c 7) (<= (+ b c) locals)))
        ((= op 35) (and (< c 17) (< a locals) (<= (+ b (table-ref primitive_arities c)) locals)))
        (t (= op -1))) 1 0))))

;; Check tables before decoding code, then require a terminator at each frame boundary.
(def- verify_ref ((h (slice u8)) (body (slice u8))) -> i64
  (let* ((nf i64 (load-u16 h 32)) (nc i64 (load-u32 h 24)) (words i64 (load-u32 h 44))
         (code i64 (* nf 12)) (i i64 0) (pc i64 0))
    (if (or (< nf 1) (> nf 4096) (> nc 65536) (< words 1) (> words 524288) (!= (len body) (+ code (* 4 words))))
      (return -22))
    (while (< i code)
      (let ((end i64 (load-u32 body (+ i 4))) (arity i64 (load-u16 body (+ i 8))) (locals i64 (load-u16 body (+ i 10))))
        (if (or (!= (load-u32 body i) pc) (<= end pc) (> end words) (> arity 16) (< locals arity) (> locals 64)) (return -22))
        (set! pc end))
      (set! i (+ i 12)))
    (if (!= pc words) (return -22))
    (set! i 0)
    (while (< i 5)
      (let ((idx i64 (load-u16 h (+ 34 (* 2 i)))))
        (if (not (and (>= i 3) (= idx 65535)))
          (if (or (>= idx nf) (!= (load-u16 body (+ 8 (* idx 12))) (table-ref entry_arities i))) (return -22))))
      (set! i (+ i 1)))
    (set! i 0)
    (set! pc 0)
    (while (< i code)
      (let ((end i64 (load-u32 body (+ i 4))))
        (while (< pc end)
          (if (= 0 (call-leaf word_ok body nf nc i pc (load-u32 body (+ code (* pc 4))))) (return -22))
          (set! pc (+ pc 1)))
        (let ((op i64 (at body (+ code (* (- end 1) 4)))))
          (if (and (!= op 21) (!= op 24) (!= op 25) (!= op 26)) (return -22))))
      (set! i (+ i 12)))
    (return 0)))

;; Reference constant validator: read the kind and reserved bytes separately from the signed payload.
(def- consts_ref ((p (slice u8)) (strings i64)) -> i64
  (let ((i i64 0))
    (if (or (> (len p) 786432) (!= (urem (len p) 12) 0) (< strings 0) (> strings 65536)) (return -22))
    (while (< i (len p))
      (let ((kind i64 (at p i)) (v i64 (load-u64 p (+ i 4))))
        (if (or (!= (at p (+ i 1)) 0) (!= (load-u16 p (+ i 2)) 0)
                (not (cond ((= kind 1) (and (>= v -288230376151711744) (< v 288230376151711744)))
                           ((= kind 2) (and (>= v 0) (< v strings))) ((= kind 3) (and (>= v 0) (<= v 2))) (t (= kind -1)))))
          (return -22)))
      (set! i (+ i 12)))
    (return 0)))

;; Deterministic xorshift64 with the same seed and output window as the former C harness.
(def- rnd ((rng (slice u8 mut)) (n i64)) -> i64
  (let ((x i64 (load-u64 rng 0)))
    (set! x (bit-xor x (shl x 13))) (set! x (bit-xor x (shr x 7))) (set! x (bit-xor x (shl x 17)))
    (put-u64! rng 0 x)
    (return (urem (bit-and (shr x 16) 0xffffffff) n))))

;; Copy the exact logical spans to the front, back, or one byte short of the back of the native guard regions.
(def- verify_case ((img (slice u8)) (head (slice u8 mut)) (data (slice u8 mut)) (rng (slice u8 mut)) (n i64)) -> i64
  (let* ((side i64 (call-leaf rnd rng 3)) (bias i64 (if (= side 2) 1 0))
         (h0 i64 (if (= side 1) 0 (- (len head) (+ 48 bias)))) (d0 i64 (if (= side 1) 0 (- (len data) (+ n bias)))))
    (slice-memcpy! head h0 img 0 48)
    (slice-memcpy! data d0 img 48 n)
    (slice-sub h head h0 48)
    (slice-sub b data d0 n)
    (return (call-leaf am_vm_s_verify h b))))

;; A constant pool has only one input span but uses the same three placements.
(def- const_case ((img (slice u8)) (data (slice u8 mut)) (rng (slice u8 mut)) (n i64) (strings i64)) -> i64
  (let* ((side i64 (call-leaf rnd rng 3)) (off i64 (if (= side 1) 0 (- (len data) (+ n (if (= side 2) 1 0))))))
    (slice-memcpy! data off img 0 n)
    (slice-sub b data off n)
    (return (call-leaf am_vm_s_consts b strings))))

;; Write one function record in the image whose first 48 bytes are the AMBC header.
(def- put_fn ((img (slice u8 mut)) (i i64) (start i64) (end i64) (arity i64) (locals i64)) -> i64
  (let ((p i64 (+ 48 (* i 12))))
    (put-u32! img p start) (put-u32! img (+ p 4) end) (put-u16! img (+ p 8) arity) (put-u16! img (+ p 10) locals)
    (return 0)))

;; Five functions: init, update (test slot at pc 3), view, render_row and a 16-argument, 64-local helper.
(def vm_base_module ((img (slice u8 mut))) -> i64
  (slice-memset! img 0 0 148)
  (put-u32! img 24 3) (put-u32! img 28 2) (put-u16! img 32 5) (put-u32! img 44 10)
  (put-u64! img 34 0x0001000200010000) (put-u16! img 42 3)
  (call-leaf put_fn img 0 0 1 0 1) (call-leaf put_fn img 1 1 6 2 8) (call-leaf put_fn img 2 6 7 1 1)
  (call-leaf put_fn img 3 7 8 3 3) (call-leaf put_fn img 4 8 10 16 64)
  (put-u32! img 108 25) (put-u32! img 128 25) (put-u32! img 132 25) (put-u32! img 136 25) (put-u32! img 144 16153)
  (return 0))

;; Apply one of the little-endian fixture edits. Width zero means no second edit.
(def- edit_image ((img (slice u8 mut)) (off i64) (width i64) (value i64)) -> i64
  (if (= width 2) (put-u16! img off value) (if (= width 4) (put-u32! img off value)))
  (return 0))

;; Both oracle and live leaf must agree with each explicit expected verdict.
(def- fixtures ((img (slice u8 mut)) (head (slice u8 mut)) (data (slice u8 mut)) (rng (slice u8 mut))) -> i64
  (let ((i i64 0))
    (call-leaf vm_base_module img)
    (if (!= (call-leaf verify_case img head data rng 100) 0) (return 1))
    (while (< i (len vm_verify_fixtures))
      (call-leaf vm_base_module img)
      (call-leaf edit_image img (table-ref vm_verify_fixtures (+ i 2)) (table-ref vm_verify_fixtures (+ i 3)) (table-ref vm_verify_fixtures (+ i 4)))
      (call-leaf edit_image img (table-ref vm_verify_fixtures (+ i 5)) (table-ref vm_verify_fixtures (+ i 6)) (table-ref vm_verify_fixtures (+ i 7)))
      (slice-sub h img 0 48)
      (slice-sub b img 48 100)
      (let ((want i64 (if (= (table-ref vm_verify_fixtures (+ i 1)) 1) 0 -22)))
        (if (!= (call-leaf verify_case img head data rng 100) want) (return (table-ref vm_verify_fixtures i)))
        (if (!= (call-leaf verify_ref h b) want) (return 250)))
      (set! i (+ i 8)))
    (set! i 0)
    (while (< i (len vm_const_fixtures))
      (put-u32! img 0 1) (put-u64! img 4 0)
      (put-u32! img 12 (table-ref vm_const_fixtures (+ i 2))) (put-u64! img 16 (table-ref vm_const_fixtures (+ i 3)))
      (slice-sub b img 0 24)
      (let ((want i64 (if (= (table-ref vm_const_fixtures (+ i 1)) 1) 0 -22)))
        (if (!= (call-leaf const_case img data rng 24 2) want) (return (table-ref vm_const_fixtures i)))
        (if (!= (call-leaf consts_ref b 2) want) (return 250)))
      (set! i (+ i 4)))
    (put-u32! img 12 1) (put-u64! img 16 0)
    (if (!= (call-leaf const_case img data rng 24 65537) -22) (return 9))
    (if (!= (call-leaf const_case img data rng 24 -1) -22) (return 105))
    (if (!= (call-leaf const_case img data rng 23 0) -22) (return 121))
    (if (!= (call-leaf const_case img data rng 0 0) 0) (return 122))
    (return 0)))

;; Build a ceiling-sized image with the highest addressable constant, function, and local in each frame.
(def- big_module ((img (slice u8 mut)) (nf i64) (per i64) (words i64)) -> i64
  (let ((code i64 (+ 48 (* nf 12))) (i i64 0))
    (call-leaf vm_base_module img)
    (put-u32! img 24 65536) (put-u16! img 32 nf) (put-u32! img 44 words)
    (slice-memset! img code 0 (* 4 words))
    (while (< i nf)
      (let* ((start i64 (* i per)) (end i64 (if (= (+ i 1) nf) words (+ start per)))
             (arity i64 (if (< i 3) (table-ref entry_arities i) (if (= i 3) 3 16))))
        (call-leaf put_fn img i start end arity 64)
        (put-u32! img (+ code (* start 4)) (call-leaf ad 2 63 65535))
        (put-u32! img (+ code (* (+ start 1) 4)) (call-leaf call_word 23 63 48 4095))
        (put-u32! img (+ code (* (- end 1) 4)) (call-leaf abc 25 63 0 0)))
      (set! i (+ i 1)))
    (return (- (+ code (* 4 words)) 48))))

;; Accept all three format ceilings and reject single-step violations.
(def- ceilings ((img (slice u8 mut)) (head (slice u8 mut)) (data (slice u8 mut)) (rng (slice u8 mut))) -> i64
  (let ((n i64 (call-leaf big_module img 4096 128 524288)) (i i64 0))
    (slice-sub h img 0 48)
    (slice-sub b img 48 n)
    (if (!= (call-leaf verify_ref h b) 0) (return 250))
    (if (!= (call-leaf verify_case img head data rng n) 0) (return 130))
    (put-u32! img (+ 44 n) (call-leaf abc 25 64 0 0))
    (if (!= (call-leaf verify_case img head data rng n) -22) (return 131))
    (set! n (call-leaf big_module img 4097 127 524288))
    (if (!= (call-leaf verify_case img head data rng n) -22) (return 132))
    (set! n (call-leaf big_module img 4096 128 524289))
    (if (!= (call-leaf verify_case img head data rng n) -22) (return 133))
    (while (<= i 65536)
      (put-u32! img (* i 12) 2) (put-u64! img (+ (* i 12) 4) (bit-and i 65535)) (set! i (+ i 1)))
    (slice-sub p img 0 786432)
    (if (!= (call-leaf consts_ref p 65536) 0) (return 250))
    (if (!= (call-leaf const_case img data rng 786432 65536) 0) (return 134))
    (if (!= (call-leaf const_case img data rng 786432 65535) -22) (return 135))
    (return (if (= (call-leaf const_case img data rng 786444 65536) -22) 0 136))))

;; Compare a body against the reference; -1 is disagreement, 1 is acceptance, 0 is rejection.
(def- agree ((img (slice u8)) (head (slice u8 mut)) (data (slice u8 mut)) (rng (slice u8 mut)) (n i64)) -> i64
  (slice-sub h img 0 48)
  (slice-sub b img 48 n)
  (let* ((want i64 (call-leaf verify_ref h b)) (got i64 (call-leaf verify_case img head data rng n)))
    (if (!= got want) (return -1))
    (return (if (= want 0) 1 0))))

(const-table operands (array i64 14) (0 1 2 3 6 7 -1 0 1 16 17 127 128 255))
(const-table immediates (array u8 4) (2 21 22 26))
(const-table terminators (array u8 4) (21 24 25 26))

;; Operand positions 6..8 straddle the current register count.
(def- operand ((i i64) (locals i64)) -> i64
  (return (+ (table-ref operands i) (if (and (>= i 6) (<= i 8)) locals 0))))

;; Exhaustive opcode/boundary operands, all 16-bit immediates and all call registers, in three frame sizes.
(def- sweeps ((img (slice u8 mut)) (head (slice u8 mut)) (data (slice u8 mut)) (rng (slice u8 mut)) (step i64)) -> i64
  (local-buf seen 256)
  (let ((locals i64 2) (op i64 0) (i i64 0))
    (while (<= locals 64)
      (progn
        (call-leaf vm_base_module img)
        (put-u16! img 70 locals)
        (set! op 0)
        (while (< op 256)
          (set! i 0)
          (while (< i 2744)
            (put-u32! img 120 (call-leaf abc op (call-leaf operand (urem i 14) locals)
                                        (call-leaf operand (urem (udiv i 14) 14) locals) (call-leaf operand (udiv i 196) locals)))
            (let ((r i64 (call-leaf agree img head data rng 100)))
              (if (< r 0) (return 200))
              (put! seen op (bit-or (at seen op) (shl 1 r))))
            (set! i (+ i step)))
          (set! op (+ op (if (< op 40) 1 step))))
        (set! i 0)
        (while (< i 262144)
          (put-u32! img 120 (call-leaf ad (table-ref immediates (bit-and i 3)) (- locals 1) (shr i 2)))
          (if (< (call-leaf agree img head data rng 100) 0) (return 201))
          (set! i (+ i step)))
        (set! i 0)
        (while (< i 65536)
          (put-u32! img 120 (call-leaf call_word (+ 23 (bit-and i 1)) (bit-and (shr i 1) 63) (bit-and (shr i 7) 63) (shr i 13)))
          (if (< (call-leaf agree img head data rng 100) 0) (return 202))
          (set! i (+ i step))))
      (set! locals (if (= locals 2) 8 (* locals 8))))
    (set! op 0)
    (while (< op 40)
      (let ((want i64 (+ (if (< op 36) 2 0) (if (= op 0) 0 1))))
        (if (!= (at seen op) want) (return 203)))
      (set! op (+ op 1)))
    (return 0)))

;; Generate an accepted instruction or use NOP (TRAP at a frame terminator) after 24 tries.
(def- gen_word ((body (slice u8)) (rng (slice u8 mut)) (nf i64) (frame i64) (pc i64)) -> i64
  (let* ((start i64 (load-u32 body frame)) (end i64 (load-u32 body (+ frame 4)))
         (last i64 (if (= (+ pc 1) end) 1 0)) (m i64 (+ 1 (load-u16 body (+ frame 10)))) (i i64 0))
    (while (< i 24)
      (let* ((op i64 (if (= last 1) (table-ref terminators (call-leaf rnd rng 4)) (call-leaf rnd rng 36)))
             (a i64 (call-leaf rnd rng m)) (b i64 (call-leaf rnd rng m))
             (w i64 (cond
                      ((or (= op 21) (= op 22)) (call-leaf ad op a (- (+ start (call-leaf rnd rng (- end start))) (+ pc 1))))
                      ((or (= op 23) (= op 24)) (call-leaf call_word op (bit-and a 63) (bit-and b 63) (call-leaf rnd rng nf)))
                      ((= op 26) (call-leaf ad op (call-leaf rnd rng 256) (+ 32768 (call-leaf rnd rng 32768))))
                      (t (call-leaf abc op a b (call-leaf rnd rng (if (= op 27) 8 (if (= op 35) 17 m))))))))
        (if (= (call-leaf word_ok body nf 3 frame pc w) 1) (return w)))
      (set! i (+ i 1)))
    (return (if (= last 1) (call-leaf ad 26 0 65535) 0))))

;; Generate nonempty adjacent functions and choose each word within the resulting frame.
(def- gen_module ((img (slice u8 mut)) (rng (slice u8 mut))) -> i64
  (let* ((nf i64 (+ 4 (call-leaf rnd rng 8))) (code i64 (+ 48 (* 12 nf))) (pc i64 0) (i i64 0))
    (call-leaf vm_base_module img)
    (put-u16! img 32 nf)
    (put-u16! img 40 (if (= (call-leaf rnd rng 2) 1) 1 65535))
    (put-u16! img 42 (if (= (call-leaf rnd rng 2) 1) 3 65535))
    (while (< i nf)
      (let* ((n i64 (+ 1 (call-leaf rnd rng 12))) (a i64 (if (< i 3) (table-ref entry_arities i) (if (= i 3) 3 (call-leaf rnd rng 17))))
             (room i64 (- 65 a)) (l i64 (if (= (call-leaf rnd rng 2) 1) (call-leaf rnd rng room) (urem (call-leaf rnd rng 9) room))))
        (call-leaf put_fn img i pc (+ pc n) a (+ a l)) (set! pc (+ pc n)))
      (set! i (+ i 1)))
    (put-u32! img 44 pc)
    (slice-sub b img 48 (- (+ code (* 4 pc)) 48))
    (set! i 0) (set! pc 0)
    (while (< i (* nf 12))
      (let ((end i64 (load-u32 b (+ i 4))))
        (while (< pc end)
          (let ((w i64 (call-leaf gen_word b rng nf i pc))) (put-u32! img (+ code (* 4 pc)) w))
          (set! pc (+ pc 1))))
      (set! i (+ i 12)))
    (return (- (+ code (* 4 pc)) 48))))

(const-table const_edges (array i64 8) (0 1 2 3 -1 288230376151711743 288230376151711744 -288230376151711744))

;; Generate a pool with biased boundary payloads, occasional reserved-bit edits and a short tail.
(def- gen_consts ((img (slice u8 mut)) (rng (slice u8 mut))) -> i64
  (let ((n i64 (* 12 (call-leaf rnd rng 6))) (i i64 0))
    (while (< i n)
      (let* ((k i64 (+ 1 (call-leaf rnd rng 3))) (v i64 (if (= k 1) (table-ref const_edges (call-leaf rnd rng 8)) (call-leaf rnd rng k))))
        (if (= (call-leaf rnd rng 16) 0) (set! v (- (table-ref const_edges (call-leaf rnd rng 8)) (call-leaf rnd rng 2))))
        (if (= (call-leaf rnd rng 32) 0)
          (set! k (if (= (call-leaf rnd rng 2) 1) (call-leaf rnd rng 6) (bit-or k (shl 1 (+ 8 (call-leaf rnd rng 24)))))))
        (put-u32! img i k) (put-u64! img (+ i 4) v))
      (set! i (+ i 12)))
    (if (= (call-leaf rnd rng 16) 0)
      (progn (slice-memset! img n 0 12) (set! n (+ n (+ 1 (call-leaf rnd rng 11))))))
    (return n)))

;; Compare valid modules, up to three count/entry/code edits, and independent pool fuzz. Require verdict diversity.
(def- fuzz ((img (slice u8 mut)) (head (slice u8 mut)) (data (slice u8 mut)) (rng (slice u8 mut)) (iters i64)) -> i64
  (let ((i i64 0) (yes i64 0) (no i64 0) (r i64 0))
    (while (< i iters)
      (let ((n i64 (call-leaf gen_module img rng)) (k i64 0))
        (if (!= (call-leaf agree img head data rng n) 1) (return 210))
        (set! yes (+ yes 1)) (set! k (call-leaf rnd rng 4))
        (while (> k 0)
          (let ((off i64 (if (= (call-leaf rnd rng 8) 0) (+ 24 (call-leaf rnd rng 24)) (+ 48 (call-leaf rnd rng n)))))
            (put! img off (if (= (call-leaf rnd rng 2) 1) (bit-xor (at img off) (shl 1 (call-leaf rnd rng 8))) (call-leaf rnd rng 70))))
          (set! r (call-leaf agree img head data rng n))
          (if (< r 0) (return 211))
          (if (= r 0) (set! no (+ no 1)) (set! yes (+ yes 1)))
          (set! k (- k 1))))
      (set! i (+ i 1)))
    (if (or (<= yes iters) (<= no (udiv iters 2))) (return 212))
    (set! i 0) (set! yes 0)
    (while (< i iters)
      (let* ((n i64 (call-leaf gen_consts img rng)) (raw i64 (call-leaf rnd rng 4)) (strs i64 (if (= raw 3) 65536 raw)))
        (slice-sub b img 0 n)
        (set! r (call-leaf consts_ref b strs))
        (if (!= (call-leaf const_case img data rng n strs) r) (return 213))
        (if (= r 0) (set! yes (+ yes 1))))
      (set! i (+ i 1)))
    (return (if (or (<= yes (udiv iters 8)) (<= (- iters yes) (udiv iters 8))) 214 0))))

;; Shared ABI entry. Step zero runs only the directed fixtures for exact-exit mutation replay.
(def vm_cases ((img (slice u8 mut)) (head (slice u8 mut)) (data (slice u8 mut)) (iters i64) (step i64)) -> i64
  (local-buf rng 8)
  (put-u64! rng 0 0x9e3779b97f4a7c15)
  (let ((r i64 (call-leaf fixtures img head data rng)))
    (if (!= r 0) (return r))
    (set! r (call-leaf ceilings img head data rng))
    (if (or (!= r 0) (= step 0)) (return r))
    (set! r (call-leaf sweeps img head data rng step))
    (if (!= r 0) (return r))
    (return (call-leaf fuzz img head data rng iters))))
