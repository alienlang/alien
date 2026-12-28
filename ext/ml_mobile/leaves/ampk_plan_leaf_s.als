;;; AMPK PLAN operation validation, after the structural checks in ampk_view_leaf_s.als.
;;; The C boundary passes the shared META scratch result and the exact workspace requested below.

;; Code and arity rules. Bit i of an opcode mask selects Appendix A.9 operation i.
;; Check the program and model first, even if the signature is malformed.
(def- plan_header ((a (slice u8)) (o (slice u8)) (prog i64)) -> i64
  (let* ((f1 i64 (load-u32 o 60)) (op i64 (load-u16 o 0)) (fl i64 (load-u16 o 2)) (n i64 (at o 4))
         (kind i64 (load-u32 a 0))
         (mask i64 (shl 1 op)) (x i64 (load-u32 o 32)) (y i64 (load-u32 o 36))
         (allowed i64 (cond ((= prog 1) 0x107e0ffe) ((= prog 2) 0xb9308e8)
                            ((= prog 3) 0x2601f000) (t 0x7c01208e8))))
    (if (or (= (bit-and allowed mask) 0) (and (!= kind 2) (!= (bit-and mask 0x18400000) 0))
            (and (!= kind 1) (or (= op 18) (and (= op 19) (!= (bit-and fl 8) 0))))
            (and (= op 20) (= y (if (= prog 1) 1 0)))) (return 120))
    ;; Eight little-endian bytes per immediate: arity[2:0], integer count[5:3], f0 mode[7:6]
    ;; (zero, norm epsilon or positive finite). Bias, fused RoPE, STFT, attention and pool extend arity.
    (let* ((rules i64 (cond ((< op 8) 0x0b030a4a4b4b0300) ((< op 16) 0x130a0a0a120a0a0b)
                            ((< op 24) 0x0b0002920a13031a) ((< op 32) 0x0b02158a0a0a330b) (t 0x0a0a0b)))
           (rule i64 (bit-and (shr rules (* 8 (bit-and op 7))) 255)) (want i64 (bit-and rule 7))
           (k i64 (bit-and (shr rule 3) 7)) (mode i64 (shr rule 6)) (f i64 (load-u32 o 56))
           (flags i64 (if (!= (bit-and mask 0x42c) 0) 3 0)))
      (if (!= (bit-and mask 0xa2000048) 0) (set! flags (+ flags 4)))
      (if (!= (bit-and mask 0x2010000) 0) (set! flags (+ flags 16)))
      (if (= op 19) (set! flags 8))
      (if (or (!= (bit-and fl (bit-not flags)) 0) (!= f1 0)) (return 121))
      (cond
        ((!= (bit-and fl 4) 0) (set! want (+ want 1)))
        ((!= (bit-and fl 8) 0) (set! want 4))
        ((and (= op 23) (= n 4)) (set! want 4))
        ((= op 20) (if (> y 1) (return 121)) (set! want (+ 2 (* 2 y))))
        ((= op 33) (if (> x 2) (return 121)) (if (= x 2) (progn (set! want 4) (set! mode 2)))))
      (if (or (!= n want) (cond ((= mode 0) (!= f 0)) ((= mode 1) (!= f (load-u32 a 176)))
                                (t (u>= (- f 1) 0x7f7fffff)))) (return 121))
      (while (< k 6)
        (if (!= (load-u32 o (+ 32 (* 4 k))) 0) (return 121))
        (set! k (+ k 1)))
      (return 0))))

;; Each operand selects a structurally validated 32-byte view in v.
(def- plan_view ((o (slice u8)) (k i64)) -> i64
  (return (* 32 (load-u32 o (+ 8 (* 4 k))))))

;; ROWS_N is the only variable mode. Encode the two endpoints (min in the upper half).
(def- plan_rows ((v (slice u8)) (b i64) (p i64)) -> i64
  (let ((mode i64 (load-u32 v (+ b 4))))
    (return (if (= mode 0) (* 0x100000001 (load-u32 v (+ b 24))) (+ 0x100000000 (if (= mode 1) p 1))))))

;; A slot holds the expected row endpoints and byte width. Low tag bits: access, rep, in-place
;; with slot 0, required role. Zero tags are tensors. Only reads may exceed the requested width.
(def- plan_slot ((d (slice u8 mut)) (k i64) (tag i64) (rows i64) (width i64)) -> i64
  (put-u64! d (* 16 k) rows)
  (put-u64! d (+ 8 (* 16 k)) (+ (shl width 16) tag))
  (return 0))

;; F32 vector/matrix shapes are exact except positional tables and STFT, which may have extra rows.
;; A negative height specifies the minimum. All tensors here must be full views.
(def- plan_f32 ((v (slice u8)) (ts (slice u8)) (b i64) (w i64) (h i64)) -> i64
  (let ((id i64 (- (load-u32 v b) 0x80000000)) (n i64 (load-u32 v (+ b 24))))
    (if (or (< id 0) (if (< h 0) (< n (- 0 h)) (!= n h))) (return 0))
    (slice-sub e ts (+ 16 (* 64 id)) 64)
    (return (if (and (= (load-u16 e 4) 0) (= (load-u32 e 16) w)
                     (= n (* (load-u32 e 20) (* (load-u32 e 24) (load-u32 e 28))))) 1 0))))

;; META limits the projection widths even for layout-zero slices.
(def- plan_width ((a (slice u8)) (out i64)) -> i64
  (let ((heads i64 (* (load-u32 a 52) (load-u32 a 60))) (ffn i64 (load-u32 a 48))
        (extra i64 (load-u32 a (if (= out 0) 148 100))) (w i64 (load-u32 a 44)))
    (if (!= out 0) (progn (set! heads (* 3 heads)) (set! ffn (* 2 ffn))))
    (if (> heads w) (set! w heads))
    (if (> ffn w) (set! w ffn))
    (return (if (> extra w) extra w))))

;; F32 or a complete number of A8 blocks, never a rounded-up partial block.
(def- plan_bytes ((k i64) (rep i64)) -> i64
  (return (cond ((= rep 1) (* 4 k)) ((= rep 5) (* 36 (shr k 5))) (t (* 276 (shr k 8))))))

;; Decode weights and the shared scalar, normalization and quantization signatures.
;; EMBED, LOGITS and MATMUL accept all weight dtypes. Only a plain MATMUL may use a row slice.
(def- plan_weight ((a (slice u8)) (o (slice u8)) (v (slice u8)) (ts (slice u8)) (d (slice u8 mut))
                   (prog i64) (p i64)) -> i64
  (let* ((op i64 (load-u16 o 0)) (b i64 (call-leaf plan_view o (if (= op 21) 1 0)))
         (id i64 (- (load-u32 v b) 0x80000000)) (nr i64 (load-u32 v (+ b 24)))
         (rows i64 (+ 0x100000000 p)))
    (if (< id 0) (return -1))
    (slice-sub e ts (+ 16 (* 64 id)) 64)
    (let* ((dt i64 (load-u16 e 4)) (k i64 (load-u32 e 16)) (rep i64 (if (< dt 2) 1 (if (<= dt 8) 5 6)))
           (bytes i64 (call-leaf plan_bytes k rep)))
      (if (and (not (and (= op 6) (<= dt 1)))
               (!= nr (* (load-u32 e 20) (* (load-u32 e 24) (load-u32 e 28))))) (return -1))
      (if (= op 6)
        (progn
          (if (or (> k (call-leaf plan_width a 0)) (> nr (call-leaf plan_width a 1))
                  (and (= (at o 4) 4) (= (call-leaf plan_f32 v ts (call-leaf plan_view o 3) nr 1) 0)))
            (return -1))
          (set! rows (call-leaf plan_rows v (call-leaf plan_view o 1) p))
          (if (and (!= prog 1) (!= rows 0x100000001) (!= rows (* 0x100000001 (load-u32 a 88)))) (return -1))
          (call-leaf plan_slot d 1 (+ 1 (* 4 rep)) rows bytes)
          (return (call-leaf plan_slot d 2 6 rows (* 4 nr)))))
      (if (or (!= k (load-u32 a 44)) (!= nr (load-u32 a 64))) (return -1))
      (if (= op 1)
        (progn
          (if (!= (load-u64 v (+ 8 (call-leaf plan_view o 1))) 0) (return -1))
          (call-leaf plan_slot d 1 77 rows 4)
          (return (call-leaf plan_slot d 2 6 rows (* 4 k)))))
      (call-leaf plan_slot d 0 5 rows (* 4 k))
      (return (if (< dt 2) 0 bytes)))))

;; Elementwise, normalization and quantization. ADD and MUL allow either input in place.
(def- plan_element ((a (slice u8)) (o (slice u8)) (v (slice u8)) (ts (slice u8)) (d (slice u8 mut))
                    (p i64)) -> i64
  (let* ((x i64 (load-u32 o 32)) (op i64 (load-u16 o 0)) (fl i64 (load-u16 o 2)) (q i64 (bit-and fl 3))
         (hi i64 (cond ((= op 10) (load-u32 a 48)) ((= op 14) 262144) ((or (= op 12) (= op 13)) 65536)
                       ((= op 26) 1024) ((= op 34) (load-u32 a 100))
                       (t (call-leaf plan_width a (if (= op 5) 0 1)))))
         (rows i64 (cond ((= op 10) (+ 0x100000000 p)) ((= op 34) 0x100000001)
                         (t (call-leaf plan_rows v (call-leaf plan_view o 0) p))))
         (rep i64 (if (= q 0) 1 (+ 4 q))) (out i64 1) (tag i64 (+ 2 (* 4 rep)))
         (w i64 (if (= op 14) x (* 4 x))))
    (if (or (u>= (- x 1) hi) (= q 3) (and (= op 5) (= q 0))
            (and (!= q 0) (!= (bit-and x (if (= q 1) 31 255)) 0))
            (and (= op 11) (> (load-u32 o 36) 2)) (and (= op 14) (!= (bit-and x 3) 0))
            (and (= op 34) (!= x hi))) (return -1))
    (if (and (= q 0) (!= (bit-and (shl 1 op) 0x400003b8c) 0)) (set! tag 38))
    (cond
      ((<= op 3)
       (if (or (= (call-leaf plan_f32 v ts (call-leaf plan_view o 1) x 1) 0)
               (and (>= fl 4) (= (call-leaf plan_f32 v ts (call-leaf plan_view o 3) x 1) 0))) (return -1))
       (set! out 2))
      ((or (= op 7) (= op 8)) (call-leaf plan_slot d 1 5 rows w) (set! out 2)))
    (call-leaf plan_slot d 0 5 rows (if (or (= op 10) (= op 26)) (* 2 w) w))
    (return (call-leaf plan_slot d out tag rows (if (= q 0) w (call-leaf plan_bytes x rep))))))

;; Remaining signatures. A negative result means OP_SIG; otherwise return the per-thread scratch demand.
;; Attention checks include optional cosine and sine tables and full-mode source rows.
(def- plan_attention ((a (slice u8)) (o (slice u8)) (v (slice u8)) (ts (slice u8)) (d (slice u8 mut))
                      (p i64)) -> i64
  (let* ((y i64 (load-u32 o 36)) (x i64 (load-u32 o 32)) (op i64 (load-u16 o 0))
         (hd i64 (load-u32 a 60)) (heads i64 (load-u32 a 52)) (kv i64 (load-u32 a 56))
         (w i64 (* 4 (* hd heads))) (kw i64 (* 4 (* hd kv))) (src i64 (load-u32 a 88))
         (rows i64 (+ 0x100000000 p)) (all i64 (* 0x100000001 src)) (scratch i64 0))
    (if (or (= op 18) (and (= op 19) (= (at o 4) 4)))
      (let ((k i64 (- op 17)) (h i64 (- 0 (load-u32 a 68))))
        (if (or (= (call-leaf plan_f32 v ts (call-leaf plan_view o k) (shr hd 1) h) 0)
                (= (call-leaf plan_f32 v ts (call-leaf plan_view o (+ k 1)) (shr hd 1) h) 0)) (return -1))))
    (if (or (= op 4) (= op 18))
      (progn
        (if (or (and (!= x heads) (!= x kv))
                (if (= op 4) (= (call-leaf plan_f32 v ts (call-leaf plan_view o 1) hd 1) 0)
                  (!= y (load-u32 a 80)))) (return -1))
        (return (call-leaf plan_slot d 0 7 rows (* 4 (* x hd))))))
    (if (or (= op 20) (= op 28)) (set! scratch (* (udiv heads kv) (+ 264 (* 4 hd)))))
    (if (and (= op 20) (!= y 0))
      (progn
        (if (or (!= x 0) (= src 0)) (return -1))
        (call-leaf plan_slot d 0 5 all w)
        (call-leaf plan_slot d 1 5 all kw)
        (call-leaf plan_slot d 2 5 all kw)
        (call-leaf plan_slot d 3 6 all w))
      (progn
        (if (or (>= x (load-u32 a 36)) (and (>= op 27) (= src 0))) (return -1))
        (if (= op 27) (set! rows all))
        (if (= scratch 0) (set! w kw))
        (call-leaf plan_slot d 0 5 rows w)
        (call-leaf plan_slot d 1 (if (= scratch 0) 5 38) rows w)))
    (return scratch)))

;; Tensor pipelines share a read in slot 0, an F32 weight in slot 1 and a write in slot 2.
(def- plan_pipe ((a (slice u8)) (o (slice u8)) (v (slice u8)) (ts (slice u8)) (d (slice u8 mut))
                 (prog i64) (p i64)) -> i64
  (let* ((y i64 (load-u32 o 36)) (x i64 (load-u32 o 32)) (op i64 (load-u16 o 0))
         (src i64 (load-u32 a 88)) (emb i64 (load-u32 a 44)) (r i64 1) (s i64 x)
         (w i64 emb) (h i64 emb) (in i64 emb) (out i64 emb) (scratch i64 0))
    (cond
      ((= op 17)
       (set! r (if (= prog 1) 1 src)) (set! s r)
       (set! h (- 0 (if (= prog 1) (load-u32 a 68) src))))
      ((= op 23)
       (if (u>= (- x 1) 4096) (return -1))
       (set! in (+ 400 (* 160 (- x 1)))) (set! w 400) (set! h -1)
       (set! out (load-u32 a 152)) (set! scratch 1600))
      ((= op 24)
       (if (u>= (- x 1) 4096) (return -1))
       (set! r x) (set! w (load-u32 a 152)) (set! in w) (set! h (load-u32 a 148)) (set! out h))
      ((= op 25)
       (let ((k i64 (load-u32 o 40)) (stride i64 (load-u32 o 44)) (pad i64 (if (>= (at o 2) 16) 2 0)))
         (set! r (load-u32 o 48)) (set! s (load-u32 o 52))
         (if (or (u>= (- x 1) 2048) (u>= (- y 1) 2048) (u>= (- k 1) 1024) (= stride 0)
                 (u>= (- r 1) 4096) (< (+ r pad) k) (!= s (+ 1 (udiv (- (+ r pad) k) stride)))) (return -1))
         (set! w (* k x)) (set! h y) (set! in x) (set! out y) (set! scratch (* 4 w))))
      ((= op 31)
       (let* ((im i64 (load-u32 a 96)) (ps i64 (load-u32 a 156)) (side i64 (udiv im ps)))
         (if (or (u>= (- x 1) (* side side)) (u> (- src x) 1)) (return -1))
         (set! in (* 3 (* im im))) (set! w (* 3 (* ps ps))) (set! scratch (* 4 w))))
      (t (if (or (= x 0) (!= (+ x 1) src)) (return -1)) (set! r x) (set! s src) (set! h 1)))
    (if (= (call-leaf plan_f32 v ts (call-leaf plan_view o 1) w h) 0) (return -1))
    (if (= (at o 4) 4)
      (if (= (call-leaf plan_f32 v ts (call-leaf plan_view o 3) (if (= op 23) 400 h)
                     (if (= op 23) -2 1)) 0) (return -1)))
    (call-leaf plan_slot d 0 5 (if (= prog 1) (+ 0x100000000 p) (* 0x100000001 r)) (* 4 in))
    (call-leaf plan_slot d 2 (if (= op 17) 38 6) (if (= prog 1) (+ 0x100000000 p) (* 0x100000001 s)) (* 4 out))
    (return scratch)))

;; The allowlist and arity have already been checked. The other scalar paths use fixed one-row shapes.
(def- plan_decode ((d (slice u8 mut)) (a (slice u8)) (o (slice u8)) (v (slice u8)) (ts (slice u8))
                   (prog i64) (p i64)) -> i64
  (let* ((y i64 (load-u32 o 36)) (x i64 (load-u32 o 32)) (op i64 (load-u16 o 0)) (one i64 0x100000001))
    (cond
      ((or (= op 1) (= op 6) (= op 21)) (return (call-leaf plan_weight a o v ts d prog p)))
      ((or (= op 4) (and (>= op 18) (<= op 20)) (= op 27) (= op 28))
       (return (call-leaf plan_attention a o v ts d p)))
      ((or (<= op 14) (= op 26) (= op 34)) (return (call-leaf plan_element a o v ts d p)))
      ((= op 22) (return 0))
      ((<= op 16)
       (let ((rows i64 (call-leaf plan_rows v (call-leaf plan_view o 0) 1)))
         (if (= op 15)
           (progn
             (if (or (u> (- x 4) 262140) (u> (- y 4) 262140) (!= (bit-and (bit-or x y) 3) 0)) (return -1))
             (call-leaf plan_slot d 0 5 rows x)
             (call-leaf plan_slot d 1 5 rows y)
             (return (call-leaf plan_slot d 2 6 rows (+ x y)))))
         (let ((z i64 (load-u32 o 40)))
           (if (or (u>= (- x 1) 480000) (>= y x) (>= z (if (= (at o 2) 0) x 480001))) (return -1))
           (call-leaf plan_slot d 0 5 rows (* 4 x))
           (return (call-leaf plan_slot d 1 6 rows (* 4 (+ x (+ y z))))))))
      ((= op 29)
       (let ((h i64 (load-u32 a 140)))
         (if (or (u>= (- x 1) 1024) (!= y h)
                 (= (call-leaf plan_f32 v ts (call-leaf plan_view o 2) (+ x h) (* 4 h)) 0)
                 (and (= (at o 4) 6) (= (call-leaf plan_f32 v ts (call-leaf plan_view o 5) (* 4 h) 1) 0)))
           (return -1))
         (call-leaf plan_slot d 0 5 one (* 4 x))
         (call-leaf plan_slot d 1 581 one (* 8 h))
         (call-leaf plan_slot d 3 6 one (* 4 h))
         (return (call-leaf plan_slot d 4 646 one (* 8 h)))))
      ((= op 30)
       (let* ((im i64 (load-u32 a 96)) (rgb i64 (* 3 (* im im))))
         (call-leaf plan_slot d 0 209 one rgb)
         (return (call-leaf plan_slot d 1 6 one (* 4 rgb)))))
      ((= op 33)
       (let* ((rows i64 (* one (load-u32 a 88))) (hd i64 (load-u32 a 60))
              (w i64 (if (= x 2) (* hd (load-u32 a 52)) (load-u32 a 44))))
         (if (= x 2)
           (progn
             (if (= (call-leaf plan_f32 v ts (call-leaf plan_view o 0) w 1) 0) (return -1))
             (call-leaf plan_slot d 1 5 rows (* 4 w))
             (call-leaf plan_slot d 2 5 rows (* 4 w))
             (call-leaf plan_slot d 3 6 one (* 4 w))
             (return (+ 264 (* 4 hd)))))
         (call-leaf plan_slot d 0 5 rows (* 4 w))
         (return (call-leaf plan_slot d 1 6 one (* 4 w)))))
      (t (return (call-leaf plan_pipe a o v ts d prog p))))))

;; Workspace lifetime: persistent role and global end survive programs. All other fields reset per program.
;; Checked exclusive end. The span of u32 rows fits u64 even at maximum stride; reject before adding off.
(def ampk_view_end ((off i64) (st i64) (w i64) (n i64)) -> i64
  (let ((span i64 (+ (* (- n 1) st) w)))
    (if (or (u>= off 281474976710656) (u>= span (- 281474976710656 off))) (return -1))
    (return (+ off span))))

;; Only the row containing d or its successor can intersect the later view's first row. Later pairs
;; repeat that phase with fewer rows left. Compare unsigned even before validating the 48-bit end.
(def ampk_view_hit ((d i64) (st i64) (w i64) (n i64) (other i64)) -> i64
  (if (u< d w) (return 1))
  (if (or (<= n 1) (u>= d (+ (* (- n 1) st) w))) (return 0))
  (let ((r i64 (urem d st)))
    (if (< r w) (return 1))
    (return (if (< (- st r) other) 1 0))))

;; First and last are one-based, so zero means unused. The head is a one-based view ID.
(struct-layout State (role u8) (subrow u8) (rep u8) (pad u8) (refs u16) (writes u16) (global u64)
                     (first u32) (last u32) (stride u32) (head u32) (row u64) (peak u64))

;; Keep the public workspace byte count, including seven bytes of alignment headroom. Reuse the
;; 16-write rings for sweeps. One bucket contains at most 256 ops times six operands.
(def ampk_plan_need ((nb i64) (nv i64)) -> i64
  (if (= nb 0) (return 8))
  (let ((sweep i64 (+ 32 (* 24 (if (< nv 1536) nv 1536)))) (log i64 (* 64 nb)))
    (return (+ 7 (+ (* nb (sizeof State)) (+ (if (> sweep log) sweep log) (* 4 nv)))))))

;; All workspace runs consist of whole words. Share the fill loop for slots, links, states and trees.
(def- plan_fill ((w (slice u8 mut)) (base i64) (size i64) (word i64)) -> i64
  (let ((end i64 (+ base size)))
    (while (< base end)
      (put-u32! w base word)
      (set! base (+ base 4))))
  (return 0))

;; Check a role's representation before its write and read permissions. Roles with no rep reject all.
(def- plan_role ((role i64) (op i64) (tag i64) (rep i64)) -> i64
  (let ((req i64 (shr tag 6)) (acc i64 (bit-and tag 3)))
    (if (and (!= req 0) (!= req role)) (return 125))
    (if (= role 0) (return 0))
    (if (!= rep (bit-and (shr 0x40011031114130 (* 4 role)) 15)) (return 123))
    (if (and (!= acc 1) (= (bit-and 0x460 (shl 1 role)) 0)) (return 125))
    (let ((reads i64 (cond ((= role 1) 2) ((= role 3) 0x40000000) ((= role 2) 0x818000)
                           ((= role 9) 0x20008000) (t 0))))
      (return (if (and (!= acc 2) (= (bit-and reads (shl 1 op)) 0)) 125 0)))))

;; Validate one buffer slot. Do not publish views into an output bucket for reads.
(def- plan_operand ((v (slice u8)) (m (slice u8)) (w (slice u8 mut)) (i i64) (op i64) (prog i64) (p i64)
                    (want i64) (tag i64)) -> i64
  (let* ((id i64 (load-u32 v i)) (b i64 (* (sizeof State) id)) (off i64 (load-u64 v (+ i 8)))
         (st i64 (load-u32 v (+ i 16))) (rb i64 (load-u32 v (+ i 20))) (rows i64 (call-leaf plan_rows v i p))
         (n i64 (bit-and rows 0xffffffff)) (end i64 (call-leaf ampk_view_end off st rb n))
         (width i64 (shr tag 16)) (acc i64 (bit-and tag 3)) (rep i64 (bit-and (shr tag 2) 7))
         (unit i64 (if (= rep 6) 276 (bit-and (shr 0x240104020400 (* 8 rep)) 255))))
    (if (and (= prog 1) (or (!= (load-u32 v (+ i 4)) 1) (> (+ off rb) st))) (return 131))
    (if (or (!= rows want) (if (= acc 1) (< rb width) (!= rb width))) (return 122))
    (if (u> end (load-u64 m (+ 32 (* 32 id)))) (return 122))
    (if (or (= unit 0) (!= (urem off unit) 0) (!= (urem st unit) 0) (!= (urem rb unit) 0)) (return 123))
    (slice-sub bs w b (sizeof State))
    (let* ((role i64 (at bs 0)) (bad i64 (call-leaf plan_role role op (bit-and tag 65535) rep))
           (old i64 (field-get State rep bs 0)) (stride i64 (field-get State stride bs 0))
           (row i64 (+ rb (if (= prog 1) off (if (= n 1) 0 (urem off st)))))
           (link i64 (+ (- (len w) (shr (len v) 3)) (shr i 3))))
      (if (!= bad 0) (return bad))
      (if (and (!= old 0) (!= old rep)) (return 123))
      (if (and (!= stride 0) (!= stride st)) (return (if (= prog 1) 131 132)))
      (field-put! State rep bs 0 rep)
      (field-put! State stride bs 0 st)
      (if (and (!= prog 1) (> n 1) (< rb st)) (field-put! State subrow bs 0 1))
      (if (> row (field-get State row bs 0)) (field-put! State row bs 0 row))
      (if (> end (field-get State peak bs 0)) (field-put! State peak bs 0 end))
      (if (> end (field-get State global bs 0)) (field-put! State global bs 0 end))
      (if (and (or (= role 0) (!= acc 1)) (= (load-u32 w link) 0xffffffff))
        (progn
          (put-u32! w link (field-get State head bs 0))
          (field-put! State head bs 0 (+ 1 (shr i 5)))))
      (return 0))))

;; Equal stride, ordered by first byte. The maximal row count subsumes all shorter executions.
(def- plan_overlap ((v (slice u8)) (i i64) (j i64) (p i64)) -> i64
  (let ((delta i64 (- (load-u64 v (+ j 8)) (load-u64 v (+ i 8)))) (tmp i64 i))
    (if (< delta 0) (progn (set! i j) (set! j tmp) (set! delta (- 0 delta))))
    (return (call-leaf ampk_view_hit delta (load-u32 v (+ i 16)) (load-u32 v (+ i 20))
                       (bit-and (call-leaf plan_rows v i p) 0xffffffff) (load-u32 v (+ j 20))))))

;; At most six slots. Only an exact, explicitly permitted read may alias a write.
(def- plan_alias ((v (slice u8)) (o (slice u8)) (d (slice u8)) (p i64)) -> i64
  (let ((n i64 (at o 4)) (op i64 (load-u16 o 0)) (a i64 0))
    (while (< a n)
      (let ((tag i64 (load-u16 d (+ 8 (* 16 a)))) (b i64 0) (i i64 (call-leaf plan_view o a)))
        (if (!= (bit-and tag 2) 0)
          (while (< b n)
            (let ((j i64 (call-leaf plan_view o b)))
              (if (and (!= a b) (= (load-u32 v i) (load-u32 v j)) (!= (call-leaf plan_overlap v i j p) 0))
                (if (or (!= (bit-and (at d (+ 8 (* 16 b))) 3) 1)
                        (not (or (and (= b 0) (!= (bit-and tag 32) 0)) (and (<= b 1) (u< (- op 7) 2))))
                        (!= (slice-memcmp v i v j 32) 0)) (return 124))))
            (set! b (+ b 1)))))
      (set! a (+ a 1)))
    (return 0)))

;; The newest intersecting write must contain the read at both row endpoints, not just in byte extent.
(def- plan_init ((v (slice u8)) (w (slice u8)) (base i64) (count i64) (i i64) (p i64)) -> i64
  (let ((k i64 0))
    (while (and (< k count) (< k 16))
      (let* ((index i64 (bit-and (- (- count 1) k) 15)) (j i64 (load-u32 w (+ base (* 4 index)))))
        (if (!= (call-leaf plan_overlap v i j p) 0)
          (let ((lo i64 (load-u64 v (+ i 8))) (start i64 (load-u64 v (+ j 8)))
                (r i64 (call-leaf plan_rows v i p)) (s i64 (call-leaf plan_rows v j p)))
            (return (if (and (<= start lo) (<= (+ lo (load-u32 v (+ i 20))) (+ start (load-u32 v (+ j 20))))
                             (>= (shr s 32) (shr r 32)) (>= (bit-and s 0xffffffff) (bit-and r 0xffffffff)))
                      0 128)))))
      (set! k (+ k 1)))
    (return 128)))

;; Program-local diagnostics are packed as in the structural pass: check + 256 * where.
;; Count one reference per distinct buffer, check every read, then publish the writes atomically per op.
(def- plan_refs ((v (slice u8)) (o (slice u8)) (d (slice u8)) (w (slice u8 mut))
                 (log i64) (index i64) (p i64)) -> i64
  (let ((pass i64 0) (n i64 (at o 4)) (time i64 (+ index 1)))
    (while (< pass 3)
      (let ((k i64 0))
        (while (< k n)
          (let ((acc i64 (bit-and (at d (+ 8 (* k 16))) 3)))
            (if (!= acc 0)
              (let* ((i i64 (call-leaf plan_view o k)) (id i64 (load-u32 v i)) (base i64 (+ log (* 64 id))))
                (slice-sub bs w (* (sizeof State) id) (sizeof State))
                (if (= pass 0)
                  (if (!= (field-get State last bs 0) time)
                    (let ((refs i64 (+ 1 (field-get State refs bs 0))))
                      (if (> refs 256) (return (+ 127 (* 256 id))))
                      (field-put! State refs bs 0 refs)
                      (if (= refs 1) (field-put! State first bs 0 time))
                      (field-put! State last bs 0 time)))
                  (if (and (= (at bs 0) 0) (!= (bit-and acc pass) 0))
                    (let ((count i64 (field-get State writes bs 0)))
                      (if (= pass 1)
                        (if (!= (call-leaf plan_init v w base count i p) 0) (return (+ 128 (* 256 index))))
                        (progn
                          (put-u32! w (+ base (* 4 (bit-and count 15))) i)
                          (field-put! State writes bs 0 (+ count 1))))))))))
          (set! k (+ k 1))))
      (set! pass (+ pass 1)))
    (return 0)))

;; Tensor-vs-buffer checks precede scratch, then all footprints precede alias and initialization checks.
(def- plan_op ((df (slice u8 mut)) (a (slice u8)) (o (slice u8)) (v (slice u8)) (ts (slice u8))
               (w (slice u8 mut)) (m (slice u8)) (index i64) (scratch i64)) -> i64
  (slice-sub d df 264 96)
  (call-leaf plan_fill d 0 96 0)
  (let* ((prog i64 (at df 257)) (p i64 (if (= prog 1) (load-u32 a 72) 1)) (pos i64 (* 256 index))
         (op i64 (load-u16 o 0)) (n i64 (at o 4)) (k i64 0) (bad i64 (call-leaf plan_header a o prog)))
    (if (!= bad 0) (return (+ pos bad)))
    (let ((need i64 (call-leaf plan_decode d a o v ts prog p)))
      (if (< need 0) (return (+ pos 121)))
      (while (< k n)
        (let ((tensor i64 (shr (load-u32 v (call-leaf plan_view o k)) 31)))
          (if (!= tensor (if (= (load-u16 d (+ 8 (* 16 k))) 0) 1 0)) (return (+ pos 121))))
        (set! k (+ k 1)))
      (if (> need scratch) (return (+ pos 126))))
    (set! k 0)
    (while (< k n)
      (let ((tag i64 (load-u64 d (+ 8 (* 16 k)))))
        (if (!= tag 0)
          (progn
            (set! bad (call-leaf plan_operand v m w (call-leaf plan_view o k) op prog p (load-u64 d (* 16 k)) tag))
            (if (!= bad 0) (return (+ pos bad))))))
      (set! k (+ k 1)))
    (set! bad (call-leaf plan_alias v o d p))
    (if (!= bad 0) (return (+ pos bad)))
    (set! bad (call-leaf plan_refs v o d w (* (sizeof State) (load-u16 m 8)) index p))
    (if (!= bad 0) (return bad))
    ;; STEP orders logits then optional rules. Each layer must be written once before attention.
    (if (= prog 1)
      (let ((logits i64 (at df 256)))
        (if (!= logits (if (= op 22) 1 0)) (return (+ pos 131)))
        (if (or (= op 21) (= op 22)) (put! df 256 (+ logits 1)))
        (if (and (!= op 19) (!= op 20)) (return 0)))
      (if (!= op 27) (return 0)))
    (let* ((layer i64 (load-u32 o 32)) (state i64 (at df layer)))
      (if (!= state (if (= op 20) 1 0)) (return (+ pos 131)))
      (put! df layer (+ state 1)))
    (return 0)))

;; Numeric keys keep division and view decoding out of heap comparisons in all three sweeps.
;; Heap sort unsigned 64-bit keys. Optionally compact their low halves in place afterwards.
(def- plan_sort ((w (slice u8 mut)) (base i64) (count i64) (narrow i64)) -> i64
  (let ((start i64 (shr count 1)) (n i64 count) (i i64 0))
    (while (> n 1)
      (let* ((from i64 (+ base (* 8 (- (if (= start 0) n start) 1))))
             (value i64 (load-u64 w from)) (root i64 0))
        (if (> start 0)
          (progn (set! start (- start 1)) (set! root start))
          (progn (set! n (- n 1)) (put-u64! w from (load-u64 w base))))
        (while (< (+ 1 (* 2 root)) n)
          (let* ((child i64 (+ 1 (* 2 root))) (off i64 (+ base (* 8 child))) (key i64 (load-u64 w off)))
            (if (and (< (+ child 1) n) (u> (load-u64 w (+ off 8)) key))
              (progn (set! child (+ child 1)) (set! key (load-u64 w (+ off 8)))))
            (if (u<= key value) (break))
            (put-u64! w (+ base (* 8 root)) key)
            (set! root child)))
        (put-u64! w (+ base (* 8 root)) value)))
    (if (!= narrow 0)
      (while (< i count)
        (put-u32! w (+ base (* 4 i)) (load-u32 w (+ base (* 8 i))))
        (set! i (+ i 1))))
    (return 0)))

;; First coordinate not less than x, including when time coordinates repeat.
(def- plan_bound ((w (slice u8)) (base i64) (n i64) (x i64)) -> i64
  (let ((lo i64 0))
    (while (< lo n)
      (let ((mid i64 (shr (+ lo n) 1)))
        (if (< (load-u32 w (+ base (* 4 mid))) x) (set! lo (+ mid 1)) (set! n mid))))
    (return lo)))

;; Add a signed delta to a relative tree node. Even with both pieces per view the sum fits i16.
(def- plan_add16 ((w (slice u8 mut)) (b i64) (d i64)) -> i64
  (put-u16! w b (bit-and (+ (load-u16 w b) d) 65535))
  (return 0))

;; A 2*m relative tree over compressed columns. Normalize both boundary paths so that each pair
;; of siblings has minimum zero, leaving the global coverage minimum in node 1.
(def- plan_columns ((w (slice u8 mut)) (tr i64) (nc i64) (x i64) (y i64) (delta i64)) -> i64
  (let* ((m i64 (- nc 1)) (lo i64 (+ m (call-leaf plan_bound w 0 nc x)))
         (hi i64 (+ m (call-leaf plan_bound w 0 nc y))) (l i64 lo) (r i64 hi) (q i64 0))
    (if (>= l r) (return 0))
    (while (< l r)
      (if (!= (bit-and l 1) 0) (call-leaf plan_add16 w (+ tr (* 2 l)) delta))
      (if (!= (bit-and r 1) 0) (call-leaf plan_add16 w (+ tr (* 2 (- r 1))) delta))
      (set! l (shr (+ l 1) 1)) (set! r (shr r 1)))
    (while (< q 2)
      (let ((p i64 (shr (if (= q 0) lo (- hi 1)) 1)))
        (while (> p 0)
          (let* ((c i64 (+ tr (* 4 p))) (a i64 (sar (shl (load-u16 w c) 48) 48))
                 (b i64 (sar (shl (load-u16 w (+ c 2)) 48) 48)) (mn i64 (if (< a b) a b)))
            (put-u16! w c (- a mn))
            (put-u16! w (+ c 2) (- b mn))
            (call-leaf plan_add16 w (+ tr (* 2 p)) mn))
          (set! p (shr p 1))))
      (set! q (+ q 1)))
    (return 0)))

;; Cover the requested prefix in O(V log V), never expanding a strided view into individual rows.
;; Width zero sorts by opening byte, stride by closing row. A link is the view ID plus one.
(def- plan_order ((v (slice u8)) (w (slice u8 mut)) (head i64) (base i64) (width i64) (p i64)) -> i64
  (let ((n i64 0) (links i64 (- (len w) (shr (len v) 3))))
    (while (!= head 0)
      (let* ((id i64 (- head 1)) (i i64 (* 32 id)) (off i64 (load-u64 v (+ 8 i)))
             (rows i64 (bit-and (call-leaf plan_rows v i p) 0xffffffff)))
        (put-u64! w (+ base (* 8 n)) (+ (shl (+ off (* rows width)) 16) id))
        (set! head (load-u32 w (+ links (* 4 id)))))
      (set! n (+ n 1)))
    (return (call-leaf plan_sort w base n 1))))

;; Narrowed columns (8n+12 bytes), two order vectors (4n each, rounded to 8), then the i16 tree
;; (8n+8 bytes at most). The peak fits 24n+32, including temporary wide keys while sorting.
(def- covers_buffer ((v (slice u8)) (w (slice u8 mut)) (cursor (slice u8 mut)) (st i64) (head i64)
                     (target i64) (p i64)) -> i64
  (if (= target 0) (return 1))
  (if (= head 0) (return 0))
  (let* ((full i64 (udiv target st)) (tail i64 (urem target st)) (end i64 (+ full (if (= tail 0) 0 1)))
         (links i64 (- (len w) (shr (len v) 3))) (link i64 head) (nx i64 3) (nc i64 1) (k i64 1))
    (put-u64! w 0 0) (put-u64! w 8 st) (put-u64! w 16 tail)
    (while (!= link 0)
      (let* ((id i64 (- link 1)) (i i64 (* 32 id)) (off i64 (load-u64 v (+ i 8)))
             (x i64 (urem off st)) (rb i64 (load-u32 v (+ i 20))) (y i64 (+ x rb)))
        (if (and (= off 0) (= rb st) (>= (bit-and (call-leaf plan_rows v i p) 0xffffffff) end)) (return 1))
        (put-u64! w (* 8 nx) x)
        (put-u64! w (+ 8 (* 8 nx)) (if (> y st) (- y st) y))
        (set! nx (+ nx 2))
        (set! link (load-u32 w (+ links (* 4 id))))))
    (call-leaf plan_sort w 0 nx 1)
    (while (< k nx)
      (let ((x i64 (load-u32 w (* 4 k))))
        (if (!= x (load-u32 w (* 4 (- nc 1)))) (progn (put-u32! w (* 4 nc) x) (set! nc (+ nc 1)))))
      (set! k (+ k 1)))
    (let* ((n i64 (shr (- nx 3) 1)) (base i64 (* 8 (+ n 2))) (step i64 (* 8 (shr (+ n 1) 1)))
           (tr i64 (+ base (* 2 step))) (cur i64 0))
      (call-leaf plan_order v w head base 0 p)
      (call-leaf plan_order v w head (+ base step) st p)
      (call-leaf plan_fill w tr (* 4 (- nc 1)) 0)
      (put-u64! cursor 0 0) (put-u64! cursor 8 0)
      ;; Four monotone cursors: opens, closes and the same pair shifted down one row for wraps.
      (while (< cur end)
        (if (= cur full) (call-leaf plan_columns w tr nc tail st 1))
        (let ((next i64 (if (< cur full) full end)) (c i64 0))
          (while (< c 4)
            (let* ((close i64 (bit-and c 1)) (order i64 (+ base (* close step)))
                   (idx i64 (load-u32 cursor (* 4 c))))
              (while (< idx n)
                (let* ((i i64 (* 32 (load-u16 w (+ order (* 4 idx))))) (off i64 (load-u64 v (+ i 8)))
                       (row i64 (udiv off st)) (x i64 (urem off st)) (y i64 (+ x (load-u32 v (+ i 20)))))
                  (if (>= c 2)
                    (progn
                      (if (<= y st) (progn (set! idx (+ idx 1)) (continue)))
                      (set! y (- y st)) (set! x 0) (set! row (+ row 1))))
                  (if (= close 1) (set! row (+ row (bit-and (call-leaf plan_rows v i p) 0xffffffff))))
                  (if (!= row cur) (progn (if (< row next) (set! next row)) (break)))
                  (call-leaf plan_columns w tr nc x (if (> y st) st y) (if (= close 0) 1 -1)))
                (set! idx (+ idx 1)))
              (put-u32! cursor (* 4 c) idx))
            (set! c (+ c 1)))
          (if (= (load-u16 w (+ tr 2)) 0) (return 0))
          (set! cur next)))
      (return 1))))

;; Static-region byte intervals are half-open; time intervals are closed. Use two Fenwick trees.
;; Low half counts active buffers, high half counts all openings. Both are bounded by 1024.
(def- plan_bit ((w (slice u8 mut)) (base i64) (i i64) (n i64) (delta i64)) -> i64
  (let ((sum i64 0))
    (while (and (> i 0) (<= i n))
      (let* ((off i64 (+ base (* 4 i))) (x i64 (load-u32 w off)))
        (if (= delta 0)
          (progn (set! sum (+ sum x)) (set! i (bit-and i (- i 1))))
          (progn (put-u32! w off (+ x delta)) (set! i (+ i (bit-and i (- 0 i))))))))
    (return sum)))

;; Sweep closes before opens at equal addresses. Snapshot starts on entry so an earlier opening
;; also sees later collisions. Report the lowest buffer ID, not the first address-order collision.
(def- plan_live ((w (slice u8 mut)) (m (slice u8)) (nb i64)) -> i64
  (let* ((log i64 (* nb (sizeof State))) (events i64 (+ log (* 16 nb))) (snap i64 (+ log (* 32 nb)))
         (starts i64 (+ snap (* 4 nb))) (first i64 nb) (n i64 0) (b i64 0))
    (while (< b nb)
      (slice-sub bs w (* b (sizeof State)) (sizeof State))
      (let* ((be i64 (+ 16 (* 32 b))) (size i64 (load-u64 m (+ be 16))) (off i64 (load-u64 m (+ be 8))))
        (if (!= (at bs 0) 0)
          (progn (field-put! State first bs 0 1) (field-put! State last bs 0 65537)))
        (if (and (!= size 0) (!= (field-get State first bs 0) 0))
          (let ((idx i64 (* 8 n)))
            (put-u64! w (+ events idx) (+ (shl off 17) (+ 65536 b)))
            (put-u64! w (+ (+ events idx) 8) (+ (shl (+ off size) 17) b))
            (put-u64! w (+ log idx) (field-get State first bs 0))
            (put-u64! w (+ (+ log idx) 8) (field-get State last bs 0))
            (set! n (+ n 2)))))
      (set! b (+ b 1)))
    (if (< n 4) (return 0))
    (call-leaf plan_sort w log n 1)
    (call-leaf plan_sort w events n 0)
    (call-leaf plan_fill w starts (* 8 (+ n 1)) 0)
    (let ((i i64 0) (ends i64 (+ starts (* 4 (+ n 1)))))
      (while (< i n)
        (let* ((key i64 (load-u64 w (+ events (* 8 i)))) (id i64 (bit-and key 65535))
               (s i64 (+ snap (* 4 id))) (pos i64 (* (sizeof State) id)) (open i64 (bit-and key 65536))
               (delta i64 (if (= open 0) -1 65537))
               (l i64 (call-leaf plan_bound w log n (field-get State first w pos)))
               (r i64 (call-leaf plan_bound w log n (field-get State last w pos)))
               (hits i64 (- (call-leaf plan_bit w starts (+ r 1) n 0) (call-leaf plan_bit w ends l n 0)))
               (total i64 (shr hits 16)))
          (if (!= open 0) (put-u32! w s (+ total 1)))
          (if (and (< id first) (if (!= open 0) (!= (bit-and hits 65535) 0) (!= total (load-u32 w s))))
            (set! first id))
          (call-leaf plan_bit w starts (+ l 1) n delta)
          (call-leaf plan_bit w ends (+ r 1) n delta))
        (set! i (+ i 1))))
    (if (= first nb) (return 0))
    ;; One linear scan recovers the second ID of the lexicographically first pair.
    (let* ((i i64 (* (sizeof State) first)) (a i64 (+ 24 (* 32 first)))
           (lo i64 (load-u64 m a)) (hi i64 (+ lo (load-u64 m (+ a 8)))))
      (set! b (+ first 1))
      (while (< b nb)
        (let* ((j i64 (* (sizeof State) b)) (be i64 (+ 24 (* 32 b)))
               (off i64 (load-u64 m be)) (size i64 (load-u64 m (+ be 8))))
          (if (and (<= (field-get State first w i) (field-get State last w j))
                   (<= (field-get State first w j) (field-get State last w i))
                   (!= size 0) (< lo (+ off size)) (< off hi)) (return (+ 129 (* 256 b)))))
        (set! b (+ b 1))))
    (return 0)))

;; Per-program coverage and final canonical MEMPLAN placement.
;; For roles, only writes entered the linked list. For temporaries, check row ends before
;; contiguous coverage, then strided coverage. Preserve this priority across buffers.
(def- plan_cover ((v (slice u8)) (w (slice u8 mut)) (m (slice u8)) (df (slice u8 mut))
                  (prog i64) (p i64) (role i64)) -> i64
  (let* ((nb i64 (load-u16 m 8)) (log i64 (* (sizeof State) nb)) (pass i64 -1))
    (slice-sub space w log (- (len w) log))
    (while (< pass 2)
      (let ((b i64 0))
        (while (< b nb)
          (slice-sub bs w (* (sizeof State) b) (sizeof State))
          (if (= (at bs 0) role)
            (let ((st i64 (field-get State stride bs 0)) (head i64 (field-get State head bs 0)))
              (if (!= role 0)
                (let ((size i64 (load-u64 m (+ 32 (* 32 b)))))
                  (return (if (= (call-leaf covers_buffer v space df st head size p) 0) (+ 125 (* 256 role)) 0))))
              (if (!= (field-get State first bs 0) 0)
                (let ((target i64 (if (= prog 1) st (field-get State peak bs 0))))
                  (if (or (and (< pass 0) (!= st (field-get State row bs 0)))
                          (and (= pass (field-get State subrow bs 0))
                               (= (call-leaf covers_buffer v space df st head target p) 0)))
                    (return (+ 132 (* 256 b))))))))
          (set! b (+ b 1))))
      (if (!= role 0) (return (+ 125 (* 256 role))))
      (set! pass (+ pass 1)))
    (return 0)))

;; Order equal starts by decreasing alignment. Every gap must be smaller than the next alignment.
(def- plan_tight ((w (slice u8 mut)) (m (slice u8)) (nb i64)) -> i64
  (let ((base i64 (* nb (sizeof State))) (maxend i64 0) (reach i64 0) (n i64 0) (b i64 0)
        (fail i64 (+ 132 (* 256 nb))))
    (while (< b nb)
      (let* ((be i64 (+ 16 (* 32 b))) (off i64 (load-u64 m (+ be 8))) (size i64 (load-u64 m (+ be 16)))
             (exp i64 (load-u32 m (+ be 24))) (mask i64 (- (shl 1 exp) 1)) (bs i64 (* (sizeof State) b))
             (end i64 (field-get State global w bs)) (hi i64 (bit-and (+ (+ off size) mask) (bit-not mask))))
        (if (and (= (at w bs) 0) (or (= end 0) (!= size (bit-and (+ end mask) (bit-not mask)))))
          (return (+ 132 (* 256 b))))
        (if (> hi maxend) (set! maxend hi))
        (if (!= size 0)
          (progn
            (put-u64! w (+ base (* 8 n)) (+ (shl off 24) (+ (shl (- 31 exp) 16) b)))
            (set! n (+ n 1)))))
      (set! b (+ b 1)))
    (if (!= (load-u64 m 0) maxend) (return fail))
    (call-leaf plan_sort w base n 0)
    (set! b 0)
    (while (< b n)
      (let* ((key i64 (load-u64 w (+ base (* 8 b)))) (lo i64 (shr key 24))
             (be i64 (+ 16 (* 32 (bit-and key 65535)))) (hi i64 (+ lo (load-u64 m (+ be 16)))))
        (if (>= (- lo reach) (shl 1 (load-u32 m (+ be 24)))) (return fail))
        (if (> hi reach) (set! reach hi)))
      (set! b (+ b 1)))
    (return 0)))

;; Entry receives the validated PLAN, MEMPLAN, TENSORS and META spans and two disjoint scratch slices.
;; The first 257 bytes of df track layer transitions and logits. Its tail holds six decoded slots.
(def- plan_program ((a (slice u8)) (ops (slice u8)) (v (slice u8)) (ts (slice u8)) (m (slice u8))
                    (w (slice u8 mut)) (df (slice u8 mut)) (record i64) (scratch i64)) -> i64
  (let* ((prog i64 (load-u32 ops record)) (i i64 (load-u32 ops (+ record 4)))
         (end i64 (+ i (load-u32 ops (+ record 8)))) (nb i64 (load-u16 m 8))
         (p i64 (if (= prog 1) (load-u32 a 72) 1)) (b i64 0) (bad i64 0)
         (links i64 (shr (len v) 3)) (base i64 (+ 16 (+ (* 16 (load-u32 ops 0)) (len v)))))
    (while (< b nb)
      (slice-sub bs w (* b (sizeof State)) (sizeof State))
      (put-u64! bs 0 (at bs 0))
      (put-u64! bs 16 0) (put-u64! bs 24 0) (put-u64! bs 32 0) (put-u64! bs 40 0)
      (set! b (+ b 1)))
    (call-leaf plan_fill w (- (len w) links) links 0xffffffff)
    (call-leaf plan_fill df 0 256 0)
    (put-u16! df 256 (shl prog 8))
    (while (< i end)
      (slice-sub o ops (+ base (* 64 i)) 64)
      (set! bad (call-leaf plan_op df a o v ts w m i scratch))
      (if (!= bad 0) (return bad))
      (set! i (+ i 1)))
    (if (<= prog 2)
      (let ((l i64 0))
        (while (< l (load-u32 a 36))
          (if (!= (at df l) (- 3 prog)) (return (if (= prog 1) (+ 131 (* 256 l)) (+ 125 (* 256 8)))))
          (set! l (+ l 1)))
        (if (= prog 1)
          (progn
            (if (= (at df 256) 0) (return (+ 125 (* 256 4))))
            (if (and (= (load-u32 a 0) 2) (!= (at df 256) 2)) (return (+ 125 (* 256 13)))))))
      (progn
        (set! bad (call-leaf plan_cover v w m df prog p (if (= prog 4) 5 6)))
        (if (and (= bad 0) (= prog 3)) (set! bad (call-leaf plan_cover v w m df prog p 10)))
        (if (!= bad 0) (return bad))))
    (set! bad (call-leaf plan_live w m nb))
    (if (!= bad 0) (return bad))
    (return (call-leaf plan_cover v w m df prog p 0))))

;; Initialize role ownership once; preserve the global maximum over every program in wire order.
(def ampk_plan_ops ((plan (slice u8)) (m (slice u8)) (ts (slice u8)) (a (slice u8))
                    (w (slice u8 mut)) (df (slice u8 mut)) (scratch i64)) -> i64
  (let* ((nb i64 (load-u16 m 8))
         (roles i64 (+ 16 (* 32 nb))) (start i64 (+ 16 (* 16 (load-u32 plan 0)))) (i i64 16))
    (if (< scratch 0) (return (- 130 (* 256 scratch))))
    (slice-sub v plan start (* 32 (load-u32 plan 8)))
    (call-leaf plan_fill w 0 (* nb (sizeof State)) 0)
    (while (< roles (len m))
      (put! w (* (sizeof State) (load-u32 m (+ roles 4))) (at m roles))
      (set! roles (+ roles 8)))
    (while (< i start)
      (let ((bad i64 (call-leaf plan_program a plan v ts m w df i scratch)))
        (if (!= bad 0) (return bad)))
      (set! i (+ i 16)))
    (return (call-leaf plan_tight w m nb))))
