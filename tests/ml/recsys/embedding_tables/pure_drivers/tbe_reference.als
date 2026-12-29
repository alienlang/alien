;;; tests/ml/recsys/embedding_tables/pure_drivers/tbe_reference.als
;;; Scalar references for the parallel TBE operators: one IEEE-754 rounding per operation, never fused, in the order that the
;;; operators document, so that every output has to agree in each bit.

;; Bounds of bag b of table i: its first id and the position after its last.
(def- bag_start ((p i64) (i i64) (b i64)) -> i64
  (return (call-leaf ld64 (call-leaf get p (offsetof Problem bag_offs)) (+ (* i (call-leaf get p (offsetof Problem nb))) b))))
;; Row of the table that id k of table i names.
(def- row_of ((p i64) (i i64) (k i64)) -> i64
  (return (+ (call-leaf ld64 (call-leaf get p (offsetof Problem row_offs)) i)
             (call-leaf ld64 (call-leaf get p (offsetof Problem ids)) k))))
;; Output or gradient of bag b of table i in the array a.
(def- cell ((p i64) (a i64) (i i64) (b i64)) -> i64
  (return (+ a (* (* (+ (* b (call-leaf get p (offsetof Problem nt))) i) (call-leaf get p (offsetof Problem nd))) 4))))
;; 1 when x is infinite or a NaN.
(def- wild ((x f32)) -> i64 (return (if (= (bit-and (f32->bits x) 0x7f800000) 0x7f800000) 1 0)))

;; y += x * scale over n floats; a scale of exactly 1 leaves the product out.
(def- add_scaled ((y i64) (x i64) (n i64) (scale f32)) -> void
  (let ((j i64 0))
    (if (= (f32-eq scale 1.0) 1)
      (while (< j n) (call-leaf stf y j (f32+ (call-leaf ldf y j) (call-leaf ldf x j))) (set! j (+ j 1)))
      (while (< j n) (call-leaf stf y j (f32+ (call-leaf ldf y j) (f32* (call-leaf ldf x j) scale))) (set! j (+ j 1))))))

;; Sum (mean 0) or mean of the rows of w that each bag names, times the weights psw unless it is 0, into out.
(def- ref_forward ((p i64) (w i64) (psw i64) (mean i64) (out i64)) -> void
  (let ((nd i64 (call-leaf get p (offsetof Problem nd))) (i i64 0) (b i64 0) (k i64 0) (j i64 0) (end i64 0) (n i64 0) (y i64 0)
        (inv f32 0.0))
    (call-leaf c_memset out 0 (* (* (call-leaf get p (offsetof Problem nb)) (call-leaf get p (offsetof Problem nt))) (* nd 4)))
    (while (< i (call-leaf get p (offsetof Problem nt)))
      (set! b 0)
      (while (< b (call-leaf get p (offsetof Problem nb)))
        (set! y (call-leaf cell p out i b))
        (set! k (call-leaf bag_start p i b))
        (set! end (call-leaf bag_start p i (+ b 1)))
        (set! n (- end k))
        (while (< k end)
          (call-leaf add_scaled y (+ w (* (* (call-leaf row_of p i k) nd) 4)) nd (if (= psw 0) 1.0 (call-leaf ldf psw k)))
          (set! k (+ k 1)))
        (if (and (= mean 1) (> n 1))
          (progn
            (set! inv (f32/ 1.0 (i64->f32 n)))
            (set! j 0)
            (while (< j nd) (call-leaf stf y j (f32* (call-leaf ldf y j) inv)) (set! j (+ j 1)))))
        (set! b (+ b 1)))
      (set! i (+ i 1)))))

;; Element j of the gradient g with the weight decay of the row w.
(def- decayed ((w i64) (g i64) (j i64) (wd f32)) -> f32
  (if (= (f32-eq wd 0.0) 1) (return (call-leaf ldf g j)))
  (return (f32+ (call-leaf ldf g j) (f32* wd (call-leaf ldf w j)))))

;; Sum of the squares of a row's gradient: sixteen lanes over the whole blocks of sixteen, their sum, then the rest in order.
(def- sum_squares ((w i64) (g i64) (nd i64) (wd f32)) -> f32
  (let ((sum f32 0.0) (lane i64 0) (j i64 0) (whole i64 (bit-and nd -16)) (part f32 0.0) (x f32 0.0))
    (while (and (< lane 16) (> whole 0))
      (set! part 0.0)
      (set! j lane)
      (while (< j whole) (set! x (call-leaf decayed w g j wd)) (set! part (f32+ part (f32* x x))) (set! j (+ j 16)))
      (set! sum (f32+ sum part))
      (set! lane (+ lane 1)))
    (set! j whole)
    (while (< j nd) (set! x (call-leaf decayed w g j wd)) (set! sum (f32+ sum (f32* x x))) (set! j (+ j 1)))
    (return sum)))

;; Rowwise Adagrad on the row w with its accumulator at acc and the gradient g.
(def- ref_adagrad ((w i64) (acc i64) (g i64) (nd i64) (lr f32) (eps f32) (wd f32)) -> void
  (let ((sum f32 (call-leaf sum_squares w g nd wd)) (inv f32 (f32/ 1.0 (i64->f32 nd))) (total f32 (call-leaf ldf acc 0))
        (denom f32 0.0) (step f32 0.0)
        (x f32 0.0) (j i64 0) (update i64 0) (wide i64 0))
    (if (= (f32-eq sum 0.0) 0) (progn (set! total (f32+ total (f32* sum inv))) (set! update 1)))
    (call-leaf stf acc 0 total)
    ;; A row whose gradients are not zero but whose squares are still changes.
    (if (= (f32-eq wd 0.0) 0) (set! update 1))
    (while (and (= update 0) (< j nd)) (if (= (f32-eq (call-leaf ldf g j) 0.0) 0) (set! update 1)) (set! j (+ j 1)))
    (if (= update 0) (return))
    (set! denom (f32+ (f32-sqrt total) eps))
    (set! step (f32/ lr denom))
    ;; When lr / denom overflows or underflows, each element divides first.
    (if (or (= (call-leaf wild step) 1) (and (= (f32-eq step 0.0) 1) (= (f32-eq lr 0.0) 0))) (set! wide 1))
    (set! j 0)
    (while (< j nd)
      (set! x (call-leaf decayed w g j wd))
      (if (= wide 1) (set! x (f32* lr (f32/ x denom))) (set! x (f32* x step)))
      (call-leaf stf w j (f32- (call-leaf ldf w j) x))
      (set! j (+ j 1)))))

;; Backward pass: adds the gradients of the bags to the rows they name, in the order of the ids, then updates each such row of w
;; and acc once. psw holds the weights as they were before, or is 0. Returns the number of rows.
(def- ref_backward ((p i64) (psw i64) (mean i64) (lr f32) (eps f32) (wd f32) (w i64) (acc i64)) -> i64
  (let* ((nd i64 (call-leaf get p (offsetof Problem nd))) (rows i64 (call-leaf get p (offsetof Problem rows)))
         (max i64 (+ (call-leaf get p (offsetof Problem n)) 1))
         (slots i64 (call-leaf raw (* (+ rows 1) 8))) (seen i64 (call-leaf raw (* max 8)))
           (g i64 (call-leaf zeros (* (* max nd) 4))) (n i64 0) (i i64 0)
         (b i64 0) (k i64 0) (end i64 0) (row i64 0) (inv f32 1.0) (scale f32 1.0))
    (call-leaf c_memset slots 255 (* rows 8))
    (while (< i (call-leaf get p (offsetof Problem nt)))
      (set! b 0)
      (while (< b (call-leaf get p (offsetof Problem nb)))
        (set! k (call-leaf bag_start p i b))
        (set! end (call-leaf bag_start p i (+ b 1)))
        (set! inv (if (and (= mean 1) (< k end)) (f32/ 1.0 (i64->f32 (- end k))) 1.0))
        (while (< k end)
          (set! row (call-leaf row_of p i k))
          (if (< (call-leaf ld64 slots row) 0) (progn (call-leaf st64 slots row n) (call-leaf st64 seen n row) (set! n (+ n 1))))
          (set! scale (if (= psw 0) inv (f32* (call-leaf ldf psw k) inv)))
          (call-leaf add_scaled (+ g (* (* (call-leaf ld64 slots row) nd) 4))
                                (call-leaf cell p (call-leaf get p (offsetof Problem dout)) i b) nd scale)
          (set! k (+ k 1)))
        (set! b (+ b 1)))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i n)
      (set! row (call-leaf ld64 seen i))
      (call-leaf ref_adagrad (+ w (* (* row nd) 4)) (+ acc (* row 4)) (+ g (* (* i nd) 4)) nd lr eps wd)
      (set! i (+ i 1)))
    (call-leaf c_free slots) (call-leaf c_free seen) (call-leaf c_free g)
    (return n)))

;; Bytes of a quantized row of nd columns.
(def- code_bytes ((nd i64) (bits i64)) -> i64 (return (if (= bits 8) nd (shr (+ nd 1) 1))))

;; The code of v in a row with least element mn: (v - mn) / sd rounded half up and kept from 0 to top. No code is above 0 before
;; the rounded value reaches 1.
(def- ref_code ((v f32) (mn f32) (sd f64) (top f64)) -> i64
  (let ((x f64 (f64+ (f64/ (f64- (f32->f64 v) (f32->f64 mn)) sd) 0.5)))
    (if (= (f64-ge x 1.0) 0) (return 0))
    (if (= (f64-ge x top) 1) (return (f64->i64 top)))
    (return (f64->i64 x))))

;; Quantizes rows rows of w to 8 or 4 bits: codes into q, then a scale and the least element of each row into prm.
(def- ref_pack ((w i64) (rows i64) (nd i64) (bits i64) (q i64) (prm i64)) -> void
  (let ((r i64 0) (j i64 0) (row i64 0) (qr i64 0) (mn f32 0.0) (mx f32 0.0) (x f32 0.0) (span f64 0.0) (sd f64 0.0)
        (top f64 (if (= bits 8) 255.0 15.0))
        (width i64 (call-leaf code_bytes nd bits)) (c i64 0))
    (while (< r rows)
      (set! row (+ w (* (* r nd) 4)))
      (set! qr (+ q (* r width)))
      (set! mn (call-leaf ldf row 0))
      (set! mx mn)
      (set! j 1)
      (while (< j nd)
        (set! x (call-leaf ldf row j))
        (if (= (f32-lt x mn) 1) (set! mn x))
        (if (= (f32-gt x mx) 1) (set! mx x))
        (set! j (+ j 1)))
      (set! span (f64- (f32->f64 mx) (f32->f64 mn)))
      (set! sd (if (= (f64-gt span 0.0) 1) (f64/ span top) 0.0))
      (call-leaf stf prm (* 2 r) (f64->f32 sd))
      (call-leaf stf prm (+ (* 2 r) 1) mn)
      (call-leaf c_memset qr 0 width)
      (set! j 0)
      (while (and (< j nd) (= (f32-eq (f64->f32 sd) 0.0) 0))
        (set! c (call-leaf ref_code (call-leaf ldf row j) mn sd top))
        (if (= bits 8) (call-leaf st8 qr j c)
          (call-leaf st8 qr (shr j 1) (bit-or (call-leaf ld8 qr (shr j 1)) (shl c (* 4 (bit-and j 1))))))
        (set! j (+ j 1)))
      (set! r (+ r 1)))))

;; The rows that codes q and parameters prm stand for, in a new array: code * scale + least. A row whose largest product is not
;; finite is computed in doubles.
(def- ref_unpack ((q i64) (prm i64) (rows i64) (nd i64) (bits i64)) -> i64
  (let ((w i64 (call-leaf zeros (+ (* (* rows nd) 4) 1))) (r i64 0) (j i64 0) (c i64 0) (sc f32 0.0) (mn f32 0.0) (wide i64 0)
        (width i64 (call-leaf code_bytes nd bits)))
    (while (< r rows)
      (set! sc (call-leaf ldf prm (* 2 r)))
      (set! mn (call-leaf ldf prm (+ (* 2 r) 1)))
      (set! wide (call-leaf wild (f32* (if (= bits 8) 255.0 15.0) sc)))
      (set! j 0)
      (while (< j nd)
        (if (= bits 8) (set! c (call-leaf ld8 (+ q (* r width)) j))
          (set! c (bit-and (shr (call-leaf ld8 (+ q (* r width)) (shr j 1)) (* 4 (bit-and j 1))) 15)))
        (call-leaf stf w (+ (* r nd) j)
          (if (= wide 1)
            (f64->f32 (f64+ (f64* (i64->f64 c) (f32->f64 sc)) (f32->f64 mn)))
            (f32+ (f32* (i64->f32 c) sc) mn)))
        (set! j (+ j 1)))
      (set! r (+ r 1)))
    (return w)))
