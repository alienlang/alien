;;; AMBC v1 bytecode: the load-time checks of a whole module (am_vm_s_load, with am_vm_s_consts and am_vm_s_verify), the values
;;; of its constants (am_vm_s_fill) and the register VM (am_vm_s_run). am_runtime.c checks the digest, the schema and UTF-8, and
;;; lets am_rt_s_data of am_rt_leaf_s.als run the instructions that allocate or follow a pointer. AOT-only builds leave this
;;; leaf out. am_runtime.h pins the constants that it repeats (AM_VM_PINS).
;;;
;;; Instruction words are little-endian u32, with the opcode in bits 0..7:
;;;   ABC   a = 8..15, b = 16..23, c = 24..31
;;;   AD    a = 8..15, u16 or s16 = 16..31. A jump target is the next pc plus s16, inside the function.
;;;   CALL  dst = 8..13, base = 14..19, fn = 20..31. Arguments are r[base .. base + arity - 1].
;;; Opcodes: 0 NOP, 1 MOV, 2 LOAD_CONST (AD u16), 3 LOAD_IMM (AD s16), 4 LOAD_NIL, 5 LOAD_BOOL (b), 6 ADD, 7 SUB,
;;;   8 MUL, 9 DIV, 10 MOD, 11 SHL, 12 SHR_A, 13 SHR_L, 14 AND, 15 OR, 16 XOR, 17 CMP_EQ, 18 CMP_LT, 19 CMP_LE,
;;;   20 NOT, 21 JMP, 22 JMP_IF_FALSE, 23 CALL, 24 TAIL_CALL, 25 RET, 26 TRAP (AD s16), 27 STR_OP, 28 MAKE_VEC,
;;;   29 VEC_GET, 30 VEC_LEN, 31 VEC_SET, 32 MAKE_STRUCT, 33 STRUCT_GET, 34 MAKE_VNODE, 35 PRIM.
;;; Values are tagged u64 words: x << 3 for an i59, 1 nil, 9 false, 17 true, and pointers tagged 2 str, 3 vec,
;;; 4 struct, 5 vnode, 6 pair.

;; Read the tag with its three reserved zero bytes. Compare indices and immediates unsigned
;; so negative payloads cannot alias valid ones. An i59 is its own sign extension from 59 bits.
(def am_vm_s_consts ((pool (slice u8)) (strings i64)) -> i64
  (if (or (slice-null? pool) (u> (len pool) 786432) (u> strings 65536)) (return -22))
  (let ((i i64 0))
    (while (<= i (- (len pool) 12))
      (let ((kind i64 (load-u32 pool i)) (v i64 (load-u64 pool (+ i 4))))
        (if (= kind 1)
          (if (!= (sar (shl v 5) 5) v) (return -22))
          (progn
            (if (and (!= kind 2) (!= kind 3)) (return -22))
            (if (u>= v (if (= kind 2) strings 3)) (return -22)))))
      (set! i (+ i 12)))
    (return (if (= i (len pool)) 0 -22))))

;; Check the 0,2,1,2,3 entry arities, then walk each nonempty span once, in order. Function records and code occupy
;; one contiguous slice. The opcode masks hold 2..5+25, 28+32+34, 27+35, 1+20+30+33 and the terminators 21+24..26.
(def am_vm_s_verify ((hdr (slice u8)) (body (slice u8))) -> i64
  (if (or (slice-null? hdr) (slice-null? body) (!= (len hdr) 48)) (return -22))
  (let* ((nf i64 (load-u16 hdr 32))
         (nc i64 (load-u32 hdr 24))
         (words i64 (load-u32 hdr 44))
         (code i64 (* nf 12))
         (i i64 0)
         (pc i64 0))
    (if (or (> nf 4096) (> nc 65536) (> words 524288) (!= (len body) (+ code (* words 4)))) (return -22))
    ;; Five consecutive u16 entry indices. Only migrate and render-row may be absent.
    (while (< i 10)
      (let ((idx i64 (load-u16 hdr (+ 34 i))))
        (if (or (< i 6) (!= idx 65535))
          (progn
            (if (>= idx nf) (return -22))
            (if (!= (load-u16 body (+ (* idx 12) 8)) (bit-and (shr 0x398 i) 3)) (return -22)))))
      (set! i (+ i 2)))
    (set! i 0)
    (while (< i code)
      (let* ((start i64 pc)
             (end i64 (load-u32 body (+ i 4)))
             (arity i64 (load-u16 body (+ i 8)))
             (limit i64 (load-u16 body (+ i 10)))
             (op i64 0))
        (if (or (!= (load-u32 body i) start) (<= end start) (> end words)
                (> arity 16) (> arity limit) (> limit 64)) (return -22))
        (while (< pc end)
          (let* ((w i64 (load-u32 body (+ code (* pc 4))))
                 (a i64 (bit-and (shr w 8) 255))
                 (b i64 (bit-and (shr w 16) 255))
                 (c i64 (shr w 24)))
            (set! pc (+ pc 1))
            (set! op (bit-and w 255))
            (if (> op 35) (return -22)) (if (= op 0) (continue))
            (if (= op 26)
              (progn
                (if (< c 128) (return -22))
                (continue)))
            (if (or (= op 23) (= op 24))
              (let ((fn i64 (shr w 20)) (base i64 (bit-and (shr w 14) 63)))
                (if (or (>= fn nf) (>= (bit-and a 63) limit)) (return -22))
                (if (> (+ base (load-u16 body (+ (* fn 12) 8))) limit) (return -22))
                (continue)))
            (if (and (!= op 21) (>= a limit)) (return -22))
            (if (or (= op 21) (= op 22))
              (let ((target i64 (+ pc (sar (shl w 32) 48))))
                (if (or (< target start) (>= target end)) (return -22))
                (continue)))
            (if (!= (bit-and (shr 0x200003c op) 1) 0)
              (progn
                (if (and (= op 2) (>= (shr w 16) nc)) (return -22))
                (continue)))
            (if (!= (bit-and (shr 0x510000000 op) 1) 0)
              (progn
                (if (and (= op 34) (or (< c 2) (> c 7))) (return -22))
                (if (> (+ b (+ c (if (= op 32) 1 0))) limit) (return -22))
                (continue)))
            (if (>= b limit) (return -22))
            ;; String and primitive arities, two bits per ID, least significant first.
            (if (!= (bit-and (shr 0x808000000 op) 1) 0)
              (progn
                (if (>= c (if (= op 27) 8 17)) (return -22))
                (if (> (+ b (bit-and (shr (if (= op 27) 0xe7a5 0x1555aee56) (* c 2)) 3)) limit) (return -22))
                (continue)))
            (if (!= (bit-and (shr 0x240100002 op) 1) 0) (continue))
            ;; Remaining known opcodes use three registers; VEC_SET also reads r[c+1].
            (if (>= (+ c (if (= op 31) 1 0)) limit) (return -22))))
        (if (= (bit-and (shr 0x7200000 op) 1) 0) (return -22)))
      (set! i (+ i 12)))
    (return (if (= pc words) 0 -22))))

;; Load a word. A call is smaller than a checked access, so the loader uses one.
(def- get ((m (slice u8)) (p i64)) -> i64 (return (load-u32 m p)))

;; Bound every AMBC section and check the constants, string table, functions and code. am_vm_s_consts and
;; am_vm_s_verify also hold the count ceilings, which this needs only after the sections fit. Return the offset of the
;; function table, from which the caller derives the other sections, or a negative status. `seen` is scratch for one
;; bit per string byte, because entries may not overlap. The caller has checked the digest, so -23 (a capability that
;; the host denies) means an authentic module. The bytes that pad the strings end the last word before the functions.
(def am_vm_s_load ((buf (slice u8)) (profile_caps i64) (host_caps i64) (seen (slice u8 mut))) -> i64
  (if (or (slice-null? buf) (< (len buf) 80) (> (len buf) 4194304) (!= (load-u64 buf 0) 0x143424d41)
          (!= (load-u32 buf 8) (len buf))) (return -22))
  (let* ((caps i64 (load-u32 buf 12)) (nc i64 (load-u64 buf 24)) (ns i64 (shr nc 32)) (nc i64 (bit-and nc 0xffffffff))
         (nf i64 (load-u16 buf 32)) (words i64 (load-u32 buf 44)))
    (if (!= (bit-and caps (bit-not profile_caps)) 0) (return -22))
    (if (!= (bit-and caps (bit-not host_caps)) 0) (return -23))
    (let* ((entries i64 (+ (* nc 12) 52)) (pool i64 (+ entries (* ns 8))) (body i64 (+ (* nf 12) (* words 4)))
           (room i64 (- (- (len buf) 36) (+ pool body))))
      (if (< room 0) (return -22))
      (let* ((bytes i64 (call-leaf get buf (- entries 4))) (padded i64 (bit-and (+ bytes 3) -4)) (fns i64 (+ pool padded)) (i i64 0))
        (if (or (> bytes 2097152) (> padded room) (> (shr (+ bytes 7) 3) (len seen))) (return -22))
        (if (or (!= (shr (call-leaf get buf (- fns 4)) (- 32 (* (- padded bytes) 8))) 0)
                (!= (call-leaf get buf (+ fns body)) (- room padded))) (return -22))
        (while (< i (shr (+ bytes 7) 3))
          (put! seen i 0)
          (set! i (+ i 1)))
        (set! i entries)
        (while (< i pool)
          (let* ((b i64 (call-leaf get buf i)) (stop i64 (+ b (call-leaf get buf (+ i 4)))))
            (if (> stop bytes) (return -22))
            (while (< b stop)
              (let* ((old i64 (at seen (shr b 3))) (next i64 (+ (bit-or b 7) 1))
                     (bits i64 (bit-and (shl 255 (bit-and b 7)) (if (< stop next) (- (shl 1 (bit-and stop 7)) 1) 255))))
                (if (!= (bit-and old bits) 0) (return -22))
                (put! seen (shr b 3) (bit-or old bits))
                (set! b next))))
          (set! i (+ i 8)))
        (slice-sub consts buf 48 (* nc 12))
        (slice-sub hdr buf 0 48)
        (slice-sub code buf fns body)
        (return (if (= (bit-or (call-leaf am_vm_s_consts consts ns) (call-leaf am_vm_s_verify hdr code)) 0) fns -22))))))

;; Write the values of the constants in a pool that am_vm_s_consts accepted: an i59 or an immediate above its tag, or an
;; entry of the string table strs. out is checked for one value up front, or the compiler splits the loop on that check.
(def am_vm_s_fill ((pool (slice u8)) (strs (slice u8)) (out (slice u8 mut))) -> i64
  (if (or (slice-null? out) (slice-null? strs) (slice-null? pool)) (return -1))
  (if (< (len pool) 12) (return 0))
  (slice-sub first out 0 8)
  (let ((i i64 0) (o i64 0))
    (while (<= i (- (len pool) 12))
      (let ((kind i64 (at pool i)) (v i64 (shl (load-u64 pool (+ i 4)) 3)))
        (put-u64! out o (if (= kind 2) (load-u64 strs v) (+ v (if (= kind 3) 1 0)))))
      (set! i (+ i 12))
      (set! o (+ o 8)))
    (return 0)))

;; Evaluate one pure i59 arithmetic, shift, bitwise or ordered-comparison opcode (6..16, 18..19) on tagged words.
;; The result is a tagged integer or boolean, whose bit 2 is clear, or a status -4..-1, whose bit 2 is set.
(def- vm-arith ((op i64) (x i64) (y i64)) -> i64
  (let ((a i64 (sar (shl x 2) 5))
        (b i64 (sar (shl y 2) 5)) (r i64 0))
    (if (or (!= (shl a 3) x) (!= (shl b 3) y)) (return -1))
    (cond
      ((<= op 7) (set! r (if (= op 6) (+ a b) (- a b))))
      ((>= op 18) (return (if (< a (+ b (- op 18))) 17 9)))
      ((u<= (- op 8) 2)
       (if (= op 8)
         (progn
           (if (= a 0) (return 0))
           (set! r (* a b))
           (if (!= (/ r a) b) (return -2)))
         (progn
           (if (= b 0) (return -3))
           (set! r (if (= op 9) (/ a b) (mod a b))))))
      ((u<= (- op 11) 2)
       (if (u> b 58) (return -4))
       (let ((k i64 (+ b 5)))
         (if (and (= op 11) (!= (sar (shl a k) k) a)) (return -2))
         (set! r
           (cond
             ((= op 11) (shl a b))
             ((= op 12) (sar a b))
             ((= b 0) a)
             (t (shr (shl a 5) k))))))
      ((= op 14) (set! r (bit-and a b)))
      ((= op 15) (set! r (bit-or a b)))
      (t (set! r (bit-xor a b))))
    (return (if (= (sar (shl r 5) 5) r) (shl r 3) -2))))

;; Evaluate primitive id, one of 3, 7..10 and 12..16, on x and the registers after it, which start at byte `rest` and are
;; read only when id takes them: a result or status as in vm-arith. Tagged integers order and negate like the integers
;; they hold.
(def- vm-prim ((id i64) (x i64) (regs (slice u8)) (rest i64)) -> i64
  (cond
    ((= id 3) (return (if (= x 1) 17 9)))
    ;; IS_PAIR, IS_VEC, IS_STR, IS_INT, IS_STRUCT: one expected tag per nibble.
    ((>= id 12) (return (if (= (bit-and x 7) (bit-and (shr 0x40236 (* (- id 12) 4)) 7)) 17 9))))
  (if (!= (shl (sar (shl x 2) 5) 3) x) (return -1))
  (if (= id 10)
    (return
      (cond
        ((>= x 0) x)
        ((= x -0x2000000000000000) -2)
        (t (- 0 x)))))
  ;; MIN and MAX have no third word, so y stands in for it.
  (let* ((y i64 (load-u64 regs rest)) (hi i64 y))
    (if (= id 7) (set! hi (load-u64 regs (+ rest 8))))
    (if (or (!= (shl (sar (shl y 2) 5) 3) y) (!= (shl (sar (shl hi 2) 5) 3) hi) (> y hi)) (return -1))
    (if (and (!= id 8) (< x y)) (return y))
    (return (if (and (!= id 9) (> x hi)) hi x))))

;; Run verified code from the saved pc until it returns (0, value in the first register), traps (a negative status) or
;; reaches an instruction for am_rt_s_data (its word). body is the function table of nf entries, then the code. consts and
;; regs hold u64 values. work holds the i64 units of work left, of which a comparison takes one. st holds i64 words, and its
;; offsets and the registers' are in bytes:
;;   0 fuel   8 pc and the frame's first register << 32   16 end of the saved frames
;;   24 bytes of locals and the next saved frame << 32   32 saved frames, each words 8 and 24 of its caller with the
;;   offset of the call's result in place of the next frame
;; Moves and loads are two thirds of what apps run, so they are decoded first.
(def am_vm_s_run ((body (slice u8)) (nf i64) (consts (slice u8)) (regs (slice u8 mut)) (st (slice u8 mut)) (work (slice u8 mut)))
  -> i64
  (if (or (slice-null? body) (slice-null? consts) (slice-null? regs) (slice-null? st) (slice-null? work)) (return -1))
  ;; One size check here removes one from every fixed offset below.
  (if (or (< (len body) 16) (< (len regs) 8) (< (len st) 48) (< (len work) 8)) (return -1))
  (let* ((fuel i64 (load-u64 st 0)) (rc i64 (load-u64 st 8)) (pc i64 (shr (shl rc 32) 32)) (base i64 (shr rc 32)))
    (set! rc -5)
    (while (> fuel 0)
      (let* ((w i64 (load-u32 body (+ (* nf 12) (* pc 4))))
             (op i64 (bit-and w 255))
             (dst i64 (+ base (bit-and (shr w 5) 2040)))
             (v i64 1))
        (set! fuel (- fuel 1))
        (set! pc (+ pc 1))
        (cond
          ((= op 3) (put-u64! regs dst (shl (sar (shl w 32) 48) 3)))
          ((= op 1) (put-u64! regs dst (load-u64 regs (+ base (bit-and (shr w 13) 2040)))))
          ;; 2, 4..20 and 35 compute one value.
          ((!= (bit-and (shr 0x8001ffffe op) 1) 0)
           (cond
             ((= op 2) (set! v (load-u64 consts (* (shr w 16) 8))))
             ((= op 5) (set! v (if (= (bit-and w 0xff0000) 0) 9 17)))
             ((!= op 4)
              (let ((b i64 (+ base (bit-and (shr w 13) 2040))))
                ;; Primitives 0..2, 4..6 and 11 allocate or follow a pointer.
                (if (and (= op 35) (!= (bit-and (shr 0x877 (shr w 24)) 1) 0)) (progn (set! rc w) (break)))
                (set! v (load-u64 regs b))
                (cond
                  ((= op 20) (set! v (if (= (bit-or v 8) 9) 17 9)))
                  ((= op 17)
                   (let ((y i64 (load-u64 regs (+ base (* (shr w 24) 8)))) (units i64 (load-u64 work 0)))
                     ;; Only am_rt_s_data follows pointers. Comparing integers and immediates costs one unit of work there too.
                     (if (!= (bit-and (bit-or v y) 6) 0) (progn (set! rc w) (break)))
                     (if (< units 1) (progn (put-u64! work 0 0) (break)))
                     (put-u64! work 0 (- units 1))
                     (set! v (if (= v y) 17 9))))
                  (t
                   (set! v (if (< op 20) (call-leaf vm-arith op v (load-u64 regs (+ base (* (shr w 24) 8))))
                             (call-leaf vm-prim (shr w 24) v regs (+ b 8))))
                   (if (!= (bit-and v 4) 0) (progn (set! rc v) (break))))))))
           (put-u64! regs dst v))
          ((>= op 27) (set! rc w) (break))
          ((or (= op 21) (= op 22))
           (if (or (= op 21) (= (bit-or (load-u64 regs dst) 8) 9)) (set! pc (+ pc (sar (shl w 32) 48)))))
          ((or (= op 23) (= op 24))
           (let* ((args i64 (+ base (bit-and (shr w 11) 504))) (f i64 (* (shr w 20) 12)) (i i64 0)
                  (top i64 (load-u64 st 24)) (locals i64 (shr (shl top 32) 32)))
             (set! top (shr top 32))
             (if (= op 23)
               (progn
                 (set! fuel (- fuel 1))
                 (if (<= fuel 0) (progn (set! fuel 0) (break)))
                 (if (>= top (load-u64 st 16)) (progn (set! rc -6) (break)))
                 (put-u64! st top (bit-or pc (shl base 32)))
                 (put-u64! st (+ top 8) (bit-or locals (shl (+ base (bit-and (shr w 5) 504)) 32)))
                 (set! top (+ top 16))
                 (set! base (+ base locals))))
             ;; Copy the arguments down and make the other locals nil. A tail call has args >= base, so the forward
             ;; copy is overlap-safe.
             (set! pc (load-u32 body f))
             (set! locals (* (load-u16 body (+ f 10)) 8))
             (put-u64! st 24 (bit-or locals (shl top 32)))
             (let ((arity i64 (* (load-u16 body (+ f 8)) 8)))
               (while (< i arity)
                 (put-u64! regs (+ base i) (load-u64 regs (+ args i)))
                 (set! i (+ i 8))))
             (while (< i locals)
               (put-u64! regs (+ base i) 1)
               (set! i (+ i 8)))))
          ((= op 25)
           (let ((top i64 (- (shr (load-u64 st 24) 32) 16)))
             (set! v (load-u64 regs dst))
             (if (< top 32) (progn (put-u64! regs 0 v) (set! rc 0) (break)))
             (let ((lo i64 (load-u64 st top)) (hi i64 (load-u64 st (+ top 8))))
               (set! pc (shr (shl lo 32) 32))
               (set! base (shr lo 32))
               (put-u64! st 24 (bit-or (shr (shl hi 32) 32) (shl top 32)))
               (put-u64! regs (shr hi 32) v))))
          ((!= op 0) (set! rc (if (= op 26) (sar (shl w 32) 48) w)) (break)))))
    (put-u64! st 0 fuel)
    (put-u64! st 8 (bit-or pc (shl base 32)))
    (return rc)))
