;;; A stand-in for the nine libalien_ml_rt entry points that dcn_driver.aln calls, on hosts without a GPU. The suite joins it
;;; to multi_task/w55_pure_drivers/mock_cuda.als, whose helpers and call trace it shares, and links the one module under
;;; both library names.
;;;
;;; Unlike the launches of mock_cuda.als, these compute: a plan runs line by line, and each kernel does the arithmetic of its
;;; name with one rounding per element. Session and tensor handles carry the tag 0xb4 in their top byte. A launch that breaks
;;; a kernel guard leaves the session poisoned, as a trap does.

(static-i64 session 0) ; 1 while the session lives
(static-i64 poisoned 0)
(static-i64 stamp 0) ; generation of the newest tensor
(static-i64 nkernel 0)
(static-i64 cur 0) ; cursor in texts, and the end of the text it reads
(static-i64 stop 0)
(static-buf heap 67108864)
(static-buf tensors 10240) ; 256 rows: generation or 0, type, elements, heap offset, bytes
(static-buf kernels 10240) ; 128 rows: a name of up to 71 bytes, then its block
(static-buf texts 589824) ; 8 plans of 64 KiB, then the current command
(static-buf regs 2048) ; tensor row of each plan register
(static-buf ops 256) ; operands of the current line: tensor rows, then scalars
(static-buf job 128) ; what multiply computes
(static-buf acc 65536) ; one row of f64 sums
(static-buf right 33554432) ; op(B) as f64

;; Field f of tensor row r, 0 for a bad row.
(def- field ((r i64) (f i64)) -> i64
  (return
    (if (and (u< r 256) (u< f 5))
      (load-u64 tensors (+ (* r 40) (shl f 3)))
      0)))
(def- field_put ((r i64) (f i64) (v i64)) -> i64
  (if (u< r 256) (if (u< f 5) (put-u64! tensors (+ (* r 40) (shl f 3)) v)))
  (return 0))
;; Handle of row r, and row of handle h or -1.
(def- handle ((r i64)) -> i64 (return (+ 0xb400000000000000 (+ (shl (call-leaf field r 0) 16) r))))
(def- row ((h i64)) -> i64
  (let ((r i64 (bit-and h 0xffff)))
    (return
      (if (and (!= (call-leaf field r 0) 0) (= (call-leaf handle r) h))
        r
        -1))))
;; Bytes per element of runtime type dt.
(def- width ((dt i64)) -> i64 (return (if (or (= dt 7) (= dt 8)) 2 4)))

;; A new tensor of n elements in the first gap of the heap that fits, or -1.
(def- tensor ((dt i64) (n i64)) -> i64
  (let ((nb i64 (* n (call-leaf width dt)))
        (off i64 0)
        (r i64 0)
        (free i64 -1))
    (while (< r 256)
      (cond
        ((= (call-leaf field r 0) 0)
         (progn (if (< free 0) (set! free r)) (set! r (+ r 1))))
        ((and (< off (+ (call-leaf field r 3) (call-leaf field r 4))) (< (call-leaf field r 3) (+ off nb)))
         (progn (set! off (bit-and (+ (+ (call-leaf field r 3) (call-leaf field r 4)) 63) -64)) (set! r 0)))
        (t (set! r (+ r 1)))))
    (if (or (< free 0) (<= n 0) (> (+ off nb) 67108864)) (return -1))
    (static-set! stamp (+ (static-get stamp) 1))
    (call-leaf field_put free 0 (static-get stamp))
    (call-leaf field_put free 1 dt)
    (call-leaf field_put free 2 n)
    (call-leaf field_put free 3 off)
    (call-leaf field_put free 4 nb)
    (return free)))

;; Element i of tensor row r as f64. An index past the end poisons the session and reads 0.
(def- get ((r i64) (i i64)) -> f64
  (let ((dt i64 (call-leaf field r 1)) (at i64 (+ (call-leaf field r 3) (* i (call-leaf width (call-leaf field r 1))))))
    (if (or (u>= i (call-leaf field r 2)) (u> at 67108860)) (progn (static-set! poisoned 1) (return 0.0)))
    (if (= dt 8) (return (f32->f64 (bf16-bits->f32 (load-u16 heap at)))))
    (if (= dt 7) (return (f32->f64 (f16-bits->f32 (load-u16 heap at)))))
    (return (f32->f64 (bits->f32 (load-u32 heap at))))))
;; Rounds v into element i of tensor row r.
(def- put ((r i64) (i i64) (v f64)) -> i64
  (let ((dt i64 (call-leaf field r 1)) (at i64 (+ (call-leaf field r 3) (* i (call-leaf width (call-leaf field r 1)))))
        (x f32 (f64->f32 v)))
    (if (or (u>= i (call-leaf field r 2)) (u> at 67108860)) (progn (static-set! poisoned 1) (return 0)))
    (cond
      ((= dt 8) (put-u16! heap at (bit-and (f32->bf16-bits x) 65535)))
      ((= dt 7) (put-u16! heap at (bit-and (f32->f16-bits x) 65535)))
      (else (put-u32! heap at (bit-and (f32->bits x) 0xffffffff))))
    (return 0)))
;; Fills tensor row r with byte v.
(def- wipe ((r i64) (v i64)) -> i64 (slice-memset! heap (call-leaf field r 3) v (call-leaf field r 4)) (return 0))

;; ---- Text ----

;; Copies n bytes at address a to row k of texts and starts to read there.
(def- text ((k i64) (a i64) (n i64)) -> i64
  (let ((at i64 (shl k 16)) (h i64 0))
    (if (or (u>= n 65536) (u> k 8)) (return -1))
    (static-set! cur at)
    (static-set! stop (+ at n))
    (set! n (+ a n))
    (while (u< a n)
      (if (u< at 589824) (put! texts at (call-leaf ld8 a)))
      (set! h (call-leaf mix h (call-leaf ld8 a)))
      (set! at (+ at 1))
      (set! a (+ a 1)))
    (return h)))
;; Character at offset i of texts, or ; past the end.
(def- ch ((i i64)) -> i64
  (return
    (if (and (< i (static-get stop)) (u< i 589824))
      (at texts i)
      59)))
;; Whether the text at the cursor starts with pat, which is then skipped with the blanks after it.
(def- eat ((pat (slice u8))) -> i64
  (let ((i i64 0) (c i64 (static-get cur)))
    (while (< i (len pat))
      (if (!= (call-leaf ch (+ c i)) (at pat i)) (return 0))
      (set! i (+ i 1)))
    (set! c (+ c i))
    (while (= (call-leaf ch c) 32) (set! c (+ c 1)))
    (static-set! cur c)
    (return 1)))
;; Reads a word. Returns the number after its last colon, or at its start, or -1 if there is none.
(def- word () -> i64
  (let ((c i64 (static-get cur)) (v i64 -1) (b i64 0))
    (set! b (call-leaf ch c))
    (while (and (!= b 32) (!= b 59))
      (cond
        ((= b 58) (set! v -1))
        ((and (>= b 48) (<= b 57)) (set! v (+ (* (if (< v 0) 0 v) 10) (- b 48))))
        (else (set! v -1)))
      (set! c (+ c 1))
      (set! b (call-leaf ch c)))
    (static-set! cur c)
    (call-leaf eat (bytes ""))
    (return v)))
;; Type code of the name at the cursor.
(def- type_code () -> i64
  (return (cond ((= (call-leaf eat (bytes "bf16")) 1) 8) ((= (call-leaf eat (bytes "f16")) 1) 7)
                ((= (call-leaf eat (bytes "f32")) 1) 0) (else -1))))
;; Reads a tensor operand, [r|w:type:]p:n, [r|w:type:]r:n or r|w:type:handle, and returns its row or -1.
;; The plan inputs are the first 16 registers.
(def- operand () -> i64
  (let ((dt i64 -1) (r i64 -1) (k i64 0))
    (if (= (call-leaf eat (bytes "none")) 1) (return -1))
    (if (or (= (call-leaf ch (+ (static-get cur) 2)) 98) (= (call-leaf ch (+ (static-get cur) 2)) 102)) ; b or f
      (progn
        (static-set! cur (+ (static-get cur) 2))
        (set! dt (call-leaf type_code))
        (static-set! cur (+ (static-get cur) 1))))
    (set! k (call-leaf ch (static-get cur)))
    (cond
      ((= k 112) (set! r (call-leaf word)) (set! r (if (u< r 16) (load-u64 regs (shl r 3)) -1)))
      ((= k 114) (set! r (+ (call-leaf word) 16)) (set! r (if (u< r 256) (load-u64 regs (shl r 3)) -1)))
      (else (set! r (call-leaf row (call-leaf word)))))
    (if (or (< r 0) (and (>= dt 0) (!= dt (call-leaf field r 1)))) (static-set! poisoned 1))
    (return r)))

;; ---- Arithmetic ----

;; Word i of the job: 0 output, 1 A, 2 B, 3 M, 4 N, 5 K, 6 and 7 whether A and B are transposed, 8 bias, 9 factor,
;; 10 and 11 addends, 12 a copy of the sum before the factor, 13 a factor for the output whose product goes to 14 and, added
;; up by column, to 15. A missing tensor is -1.
(def- jw ((i i64)) -> i64 (return (if (u< i 16) (load-u64 job (shl i 3)) 0)))
(def- jput ((i i64) (v i64)) -> i64 (if (u< i 16) (put-u64! job (shl i 3) v)) (return 0))
;; Operand i of the line.
(def- op ((i i64)) -> i64 (return (if (u< i 32) (load-u64 ops (shl i 3)) -1)))

;; Stores v at offset at of right.
(def- right_put ((at i64) (v f64)) -> i64 (if (u< at 33554425) (put-f64! right at v)) (return 0))
;; Widens op(B) into right, row by row.
(def- widen_b () -> i64
  (let ((p i64 0) (j i64 0) (at i64 0) (e i64 0) (n i64 (call-leaf jw 4)) (k i64 (call-leaf jw 5)) (flip i64 (call-leaf jw 7)))
    (while (< p k)
      (set! j 0)
      (if (= flip 1) (set! e p))
      (while (< j n)
        (call-leaf right_put at (call-leaf get (call-leaf jw 2) e))
        (set! e (+ e (if (= flip 1) k 1)))
        (set! at (+ at 8))
        (set! j (+ j 1)))
      (set! p (+ p 1)))
    (return 0)))
;; acc = row i of op(A) times right.
(def- gather ((i i64)) -> i64
  (let ((p i64 0) (j i64 0) (at i64 0) (n i64 (* 8 (call-leaf jw 4))) (k i64 (call-leaf jw 5)) (a f64 0.0))
    (slice-memset! acc 0 0 65536)
    (while (< p k)
      (set! a (call-leaf get (call-leaf jw 1) (if (= (call-leaf jw 6) 1) (+ (* p (call-leaf jw 3)) i) (+ (* i k) p))))
      (set! j 0)
      (while (and (< j n) (< j 65529) (>= at 0) (< at 33554425))
        (put-f64! acc j (f64+ (load-f64 acc j) (f64* a (load-f64 right at))))
        (set! at (+ at 8))
        (set! j (+ j 8)))
      (set! p (+ p 1)))
    (return 0)))
;; out = (op(A) op(B) + bias) * factor + addends.
(def- multiply () -> i64
  (let ((i i64 0) (j i64 0) (n i64 (call-leaf jw 4)) (v f64 0.0))
    (call-leaf widen_b)
    (while (< i (call-leaf jw 3))
      (call-leaf gather i)
      (set! j 0)
      (while (and (< j n) (< j 8192))
        (set! v (load-f64 acc (shl j 3)))
        (if (>= (call-leaf jw 8) 0) (set! v (f64+ v (call-leaf get (call-leaf jw 8) j))))
        (if (>= (call-leaf jw 12) 0) (call-leaf put (call-leaf jw 12) (+ (* i n) j) v))
        (if (>= (call-leaf jw 9) 0) (set! v (f64* v (call-leaf get (call-leaf jw 9) (+ (* i n) j)))))
        (if (>= (call-leaf jw 10) 0) (set! v (f64+ v (call-leaf get (call-leaf jw 10) (+ (* i n) j)))))
        (if (>= (call-leaf jw 11) 0) (set! v (f64+ v (call-leaf get (call-leaf jw 11) (+ (* i n) j)))))
        (if (>= (call-leaf jw 0) 0) (call-leaf put (call-leaf jw 0) (+ (* i n) j) v))
        (if (>= (call-leaf jw 13) 0)
          (progn
            (set! v (f64* v (call-leaf get (call-leaf jw 13) (+ (* i n) j))))
            (call-leaf put (call-leaf jw 14) (+ (* i n) j) v)
            (call-leaf put (call-leaf jw 15) j (f64+ v (call-leaf get (call-leaf jw 15) j)))))
        (set! j (+ j 1)))
      (set! i (+ i 1)))
    (return 0)))
;; Whether the name in kernel row k contains pat.
(def- is ((k i64) (pat (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i 60)
      (if (u< k 128)
        (if (<= (+ (+ (* k 80) i) (len pat)) 10240)
          (if (= (slice-memcmp kernels (+ (* k 80) i) pat 0 (len pat)) 0) (return 1))))
      (set! i (+ i 1)))
    (return 0)))
;; Backward preparation: dy = g * x0, db += the columns of dy and, with dx0, dx0 = or += g * yb.
(def- prepare ((k i64) (full i64) (gx i64)) -> i64
  (let ((e i64 0) (g i64 (call-leaf op 0)) (dx i64 (call-leaf op 4)) (v f64 0.0) (old f64 0.0)
        (dy i64 (call-leaf op (if (= full 1) 3 2))) (db i64 (call-leaf op (if (= full 1) 5 3)))
        (m i64 (call-leaf op (if (= full 1) 6 4))) (n i64 (call-leaf op (if (= full 1) 7 5))))
    (if (or (= m 0) (= n 0) (< (call-leaf field g 2) (* m n)) (< (call-leaf field db 2) n)
          (and (= (call-leaf is k (bytes "prep8w")) 1) (< (shl gx 8) n)))
      (progn (static-set! poisoned 1) (return 0)))
    (while (< e (* m n))
      (set! v (f64* (call-leaf get g e) (call-leaf get (call-leaf op 1) e)))
      (call-leaf put dy e v)
      (call-leaf put db (urem e n) (f64+ (call-leaf get db (urem e n)) v))
      (if (= full 1)
        (progn
          (set! old (if (= (call-leaf is k (bytes "_acc")) 1) (call-leaf get dx e) 0.0))
          (call-leaf put dx e (f64+ old (f64* (call-leaf get g e) (call-leaf get (call-leaf op 2) e))))))
      (set! e (+ e 1)))
    (return 0)))

;; ---- Plan lines ----

;; KERNEL_LAUNCH id gx gy gz bx by bz smem count operands... scalars...
(def- launch () -> i64
  (let ((k i64 (- (call-leaf word) 7)) (gx i64 (call-leaf word)) (i i64 0) (n i64 0) (bx i64 0) (add2 i64 0))
    (call-leaf word) (call-leaf word)
    (set! bx (call-leaf word))
    (call-leaf word) (call-leaf word) (call-leaf word)
    (set! n (call-leaf word))
    (if (or (u>= k (static-get nkernel)) (u>= k 128)) (return -1))
    (if (or (!= bx (load-u64 kernels (+ (* k 80) 72))) (< n 2) (> n 16)) (return -1))
    (while (and (< i n) (< i 32))
      (put-u64! ops (shl i 3) (if (= (call-leaf ch (static-get cur)) 115) (call-leaf word) (call-leaf operand)))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i 16) (call-leaf jput i -1) (set! i (+ i 1)))
    (call-leaf jput 1 (call-leaf op 0)) (call-leaf jput 2 (call-leaf op 1))
    (call-leaf jput 3 (call-leaf op (- n 3))) (call-leaf jput 4 (call-leaf op (- n 2)))
    (call-leaf jput 5 (call-leaf op (- n 1)))
    (call-leaf jput 7 (call-leaf is k (bytes "_nk")))
    (cond
      ((= (call-leaf is k (bytes "dx_prep")) 1)
        (set! i (- (- n 3) 2)) ; dy, with db behind it and the optional gradient before it
        (call-leaf jput 10 (call-leaf op 2)) (call-leaf jput 13 (call-leaf op 3))
        (if (= i 5) (call-leaf jput 0 (call-leaf op 4)))
        (call-leaf jput 14 (call-leaf op i)) (call-leaf jput 15 (call-leaf op (+ i 1))))
      ((= (call-leaf is k (bytes "bwd_prep")) 1)
        (return (call-leaf prepare k (if (= (call-leaf is k (bytes "nodx0")) 1) 0 1) gx)))
      ((= (call-leaf is k (bytes "zero_db")) 1)
        (set! i 0)
        (while (< i (- n 1)) (call-leaf wipe (call-leaf op i) 0) (set! i (+ i 1)))
        (return 0))
      ((= (call-leaf is k (bytes "bwd_dx")) 1)
        (set! add2 (call-leaf is k (bytes "add2")))
        (call-leaf jput 10 (call-leaf op 2))
        (if (= add2 1) (call-leaf jput 11 (call-leaf op 3)))
        (call-leaf jput 0 (call-leaf op (+ 3 add2))))
      ((= (call-leaf is k (bytes "fwd")) 1)
        (call-leaf jput 8 (call-leaf op 2)) (call-leaf jput 9 (call-leaf op 3)) (call-leaf jput 10 (call-leaf op 4))
        (call-leaf jput 0 (call-leaf op 5))
        (if (= (call-leaf is k (bytes "fwd_train")) 1) (call-leaf jput 12 (call-leaf op 6))))
      (else (return -1)))
    (return (call-leaf multiply))))
;; LT_GEMM none A B none M N K ta tb type and LT_GEMM_ACC none A B none C M N K ta tb type. Returns the new tensor.
(def- lt_gemm ((acc_in i64)) -> i64
  (let ((i i64 0) (out i64 0))
    (while (< i 16) (call-leaf jput i -1) (set! i (+ i 1)))
    (call-leaf operand)
    (call-leaf jput 1 (call-leaf operand)) (call-leaf jput 2 (call-leaf operand))
    (call-leaf operand)
    (if (= acc_in 1) (call-leaf jput 10 (call-leaf operand)))
    (set! i 3)
    (while (< i 8) (call-leaf jput i (call-leaf word)) (set! i (+ i 1)))
    (set! out (call-leaf tensor (call-leaf type_code) (* (call-leaf jw 3) (call-leaf jw 4))))
    (call-leaf jput 0 out)
    (call-leaf multiply)
    (return out)))
;; Runs one line and returns its tensor row, or -1 when it has none, or -2 when it is malformed.
(def- line () -> i64
  (let ((r i64 0) (dt i64 0))
    (cond
      ((= (call-leaf eat (bytes "ALLOC ")) 1)
        (set! dt (call-leaf type_code))
        (set! r (call-leaf tensor dt (call-leaf word)))
        (call-leaf wipe r (if (= (call-leaf eat (bytes "UNINIT")) 1) 127 0)) ; 0x7f7f is a NaN or a huge value
        (return r))
      ((= (call-leaf eat (bytes "KERNEL_LAUNCH ")) 1) (return (if (< (call-leaf launch) 0) -2 -1)))
      ((= (call-leaf eat (bytes "LT_GEMM ")) 1) (return (call-leaf lt_gemm 0)))
      ((= (call-leaf eat (bytes "LT_GEMM_ACC ")) 1) (return (call-leaf lt_gemm 1))))
    (return -2)))

;; ---- Entry points ----

;; 0 if st is the live session, -3 if not, -10 once poisoned.
(def- enter ((st i64)) -> i64
  (return
    (cond
      ((or (!= st 0xb400005e00000001) (= (static-get session) 0)) -3)
      ((= (static-get poisoned) 0) 0)
      (t -10))))
(def mock_ffi_last_error () -> i64 (return 0))
(def mock_ffi_create ((backend i64) (threads i64)) -> i64
  (call-leaf log4 32 (call-leaf ld32 backend) (call-leaf lo32 threads) 0)
  (static-set! session 1)
  (return 0xb400005e00000001))
(def mock_ffi_destroy ((st i64)) -> i64
  (call-leaf log4 33 0 0 0)
  (if (= (call-leaf enter st) -3) (return -3))
  (static-set! session 0)
  (return 0))
(def mock_ffi_upload ((st i64) (dt i64) (src i64) (n i64) (out i64)) -> i64
  (let ((r i64 (call-leaf enter st)) (i i64 0) (h i64 0) (nb i64 0))
    (if (!= r 0) (return r))
    (set! r (call-leaf tensor (call-leaf lo32 dt) n))
    (if (< r 0) (return -6))
    (set! nb (call-leaf field r 4))
    (set! i (call-leaf field r 3))
    (set! nb (+ nb i))
    (while (and (< i nb) (u< i 67108864))
      (put! heap i (call-leaf ld8 (+ src (- i (call-leaf field r 3)))))
      (set! h (call-leaf mix h (at heap i)))
      (set! i (+ i 1)))
    (call-leaf log4 34 (call-leaf lo32 dt) n h)
    (return (call-leaf st64 out (call-leaf handle r)))))
(def mock_ffi_download ((st i64) (h i64) (dst i64) (cap i64) (out_n i64)) -> i64
  (let ((r i64 (call-leaf enter st)) (at i64 0) (nb i64 0))
    (call-leaf log4 35 h cap 0)
    (if (!= r 0) (return r))
    (set! r (call-leaf row h))
    (if (< r 0) (return -7))
    (set! nb (call-leaf field r 4))
    (call-leaf st64 out_n nb)
    (if (u< cap nb) (return -4))
    (set! at (call-leaf field r 3))
    (set! nb (+ at nb))
    (while (and (< at nb) (u< at 67108864))
      (call-leaf st8 dst (at heap at))
      (set! dst (+ dst 1))
      (set! at (+ at 1)))
    (return 0)))
(def mock_ffi_free ((st i64) (h i64)) -> i64
  (let ((r i64 (call-leaf row h)))
    (call-leaf log4 36 h 0 0)
    (if (= (call-leaf enter st) -3) (return -3))
    (if (< r 0) (return -7))
    (return (call-leaf field_put r 0 0))))
(def mock_dlpack_load_ptx ((st i64) (name i64) (bx i64) (by i64) (bz i64) (smem i64) (ptx i64) (n i64) (out i64)) -> i64
  (let ((k i64 (static-get nkernel)) (i i64 0) (h i64 0) (c i64 (call-leaf ld8 name)))
    (if (!= (call-leaf enter st) 0) (return (call-leaf enter st)))
    (if (or (u>= k 128) (u>= n 262144) (!= (call-leaf ld8 (+ ptx n)) 0)) (return -1))
    (set! i (* k 80))
    (while (and (!= c 0) (< i (+ (* k 80) 71)))
      (if (u< i 10240) (put! kernels i c))
      (set! h (call-leaf mix h c))
      (set! i (+ i 1))
      (set! name (+ name 1))
      (set! c (call-leaf ld8 name)))
    (put-u64! kernels (+ (* k 80) 72) (call-leaf lo32 bx))
    (call-leaf log4 37 h (call-leaf lo32 bx) (+ (call-leaf lo32 by) (+ (call-leaf lo32 bz) (shl (call-leaf lo32 smem) 8))))
    (static-set! nkernel (+ k 1))
    (return (call-leaf st32 out (+ k 7)))))
;; Writes "OK 1 n\n" and returns its length.
(def- reply ((resp i64) (n i64)) -> i64
  (let ((at i64 5) (d i64 1))
    (call-leaf st8 resp 79) (call-leaf st8 (+ resp 1) 75) (call-leaf st8 (+ resp 2) 32)
    (call-leaf st8 (+ resp 3) 49) (call-leaf st8 (+ resp 4) 32)
    (while (<= (* d 10) n) (set! d (* d 10)))
    (while (> d 0)
      (call-leaf st8 (+ resp at) (+ 48 (urem (udiv n d) 10)))
      (set! at (+ at 1))
      (set! d (udiv d 10)))
    (call-leaf st8 (+ resp at) 10)
    (return (+ at 1))))
;; Length of the text of plan k, 0 for a free slot.
(def- plan_len ((k i64)) -> i64 (return (if (u< k 8) (load-u64 regs (+ 1984 (shl k 3))) 0)))
(def- plan_len_put ((k i64) (n i64)) -> i64 (if (u< k 8) (put-u64! regs (+ 1984 (shl k 3)) n)) (return 0))
;; Runs PLAN_CREATE_INLINE, PLAN_FREE or KERNEL_LAUNCH. The trace holds the text of a plan as an operation count only.
(def mock_ffi_exec_cmd ((st i64) (cmd i64) (n i64) (resp i64) (cap i64)) -> i64
  (let ((r i64 (call-leaf enter st)) (h i64 0) (k i64 0))
    (if (or (!= r 0) (u< cap 32)) (return (if (= r 0) -4 r)))
    (set! h (call-leaf text 8 cmd n))
    (if (= (call-leaf eat (bytes "PLAN_CREATE_INLINE INPUTS ")) 1)
      (progn
        (set! h (call-leaf word))
        (call-leaf log4 38 h 0 0)
        (while (!= (call-leaf plan_len k) 0) (set! k (+ k 1)))
        (if (u>= k 8) (return -6))
        (call-leaf text k cmd n)
        (call-leaf plan_len_put k n)
        (return (call-leaf reply resp (+ k 40)))))
    (call-leaf log4 39 n h 0)
    (if (= (call-leaf eat (bytes "PLAN_FREE ")) 1)
      (progn
        (set! k (- (call-leaf word) 40))
        (if (= (call-leaf plan_len k) 0) (return -1))
        (call-leaf plan_len_put k 0)
        (return (call-leaf reply resp 0))))
    (if (= (call-leaf line) -2) (return -5))
    (return (call-leaf reply resp 0))))
;; Runs plan id: binds the inputs, runs each line, hands out the outputs and frees the other registers.
(def mock_ffi_plan_run_handles ((st i64) (id i64) (ins i64) (n_in i64) (outs i64) (max_out i64) (out_n i64) (flags i64)) -> i64
  (let ((k i64 (- (call-leaf lo32 id) 40)) (i i64 0) (r i64 (call-leaf enter st)) (nout i64 0) (at i64 0) (nreg i64 0))
    (call-leaf log4 40 (call-leaf lo32 id) (call-leaf lo32 n_in) (call-leaf lo32 max_out))
    (if (!= r 0) (return r))
    (if (or (= (call-leaf plan_len k) 0) (u> (call-leaf lo32 n_in) 16)) (return -1))
    (while (and (< i (call-leaf lo32 n_in)) (u< i 16))
      (call-leaf log1 (call-leaf ld64 (+ ins (shl i 3))))
      (set! r (call-leaf row (call-leaf ld64 (+ ins (shl i 3)))))
      (if (< r 0) (return -7))
      (put-u64! regs (shl i 3) r)
      (set! i (+ i 1)))
    (static-set! cur (shl k 16))
    (static-set! stop (+ (shl k 16) (call-leaf plan_len k)))
    (call-leaf eat (bytes "PLAN_CREATE_INLINE INPUTS "))
    (if (!= (call-leaf word) (call-leaf lo32 n_in)) (return -1))
    (call-leaf eat (bytes ";OUTPUTS "))
    (set! nout (call-leaf word))
    (set! at (static-get cur))
    (if (> nout (call-leaf lo32 max_out)) (return -4))
    (while (!= (call-leaf ch (static-get cur)) 59) (call-leaf word))
    (call-leaf eat (bytes ";NOPS "))
    (call-leaf word)
    (while (and (= (call-leaf eat (bytes ";")) 1) (< (static-get cur) (static-get stop)) (< nreg 224))
      (set! r (call-leaf line))
      (while (!= (call-leaf ch (static-get cur)) 59) (call-leaf word)) ; smem=... and the like
      (if (or (= r -2) (>= nreg 224)) (return -5))
      (put-u64! regs (+ 128 (shl nreg 3)) r)
      (set! nreg (+ nreg 1)))
    (static-set! cur at)
    (set! i 0)
    (while (< i nout)
      (set! r (call-leaf word))
      (if (u>= r 224) (return -5))
      (call-leaf st64 (+ outs (shl i 3)) (call-leaf handle (load-u64 regs (+ 128 (shl r 3)))))
      (put-u64! regs (+ 128 (shl r 3)) -1)
      (set! i (+ i 1)))
    (set! i 0)
    (while (and (< i nreg) (< i 224))
      (set! r (load-u64 regs (+ 128 (shl i 3))))
      (if (>= r 0) (call-leaf field_put r 0 0))
      (set! i (+ i 1)))
    (call-leaf st32 out_n nout)
    (return (if (= (static-get poisoned) 0) 0 -10))))
