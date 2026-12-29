;;; tests/ml/cpu/pure_drivers/istft_checks.als
;;; For istft_driver.als: the sums that define what the iSTFT kernels and the operator compute, exact or close comparisons with
;;; them, and the text of requests. This is a module of its own behind base.als, because the IR verifier follows each call of a
;;; module from each state that reaches it, and one module would have too many of them on AArch64.

;; Ends the program with status rc after "WHAT at I: GOT, not WANT", with the bits of both doubles.
(def- fail ((what (slice u8)) (i i64) (got f64) (want f64) (rc i64)) -> void
  (let ((p i64 (call-leaf raw 200)) (e i64 0))
    (set! e (call-leaf int (call-leaf txt (call-leaf txt p what) (bytes " at ")) i))
    (set! e (call-leaf hex (call-leaf txt e (bytes ": ")) (f64->bits got)))
    (set! e (call-leaf hex (call-leaf txt e (bytes ", not ")) (f64->bits want)))
    (call-leaf line 2 p e)
    (call-leaf c_exit rc)))

;; Fails unless got has exactly the bits of want.
(def- exact ((what (slice u8)) (i i64) (got f64) (want f64)) -> void
  (if (!= (f64->bits got) (f64->bits want)) (call-leaf fail what i got want 1)))
;; Fails unless got is within tol of want; a NaN never is.
(def- near ((what (slice u8)) (i i64) (got f64) (want f64) (tol f64)) -> void
  (if (= (f64-lt (f64-abs (f64- got want)) tol) 0) (call-leaf fail what i got want 1)))

;; Ends the program with status kernel after that kernel (2 energy, 3 seam, 4 inverse) returned rc.
(def istft_bad_status ((rc i64) (kernel i64)) -> void
  (if (= kernel 2) (call-leaf fail (bytes "energy status") rc 0.0 0.0 kernel))
  (if (= kernel 3) (call-leaf fail (bytes "seam status") rc 0.0 0.0 kernel))
  (call-leaf fail (bytes "inverse status") rc 0.0 0.0 kernel))

;; Energy tables of the n window taps at w: the sum of squares up to each tap in steps of hop, and the sum from its last such
;; tap down to it.
(def istft_check_energy ((w i64) (tab i64) (n i64) (hop i64)) -> void
  (let ((i i64 0) (k i64 0) (up f64 0.0) (down f64 0.0))
    (while (< i n)
      (set! up 0.0)
      (set! down 0.0)
      (set! k (urem i hop))
      (while (<= k i) (set! up (f64+ up (f64* (call-leaf ldd w k) (call-leaf ldd w k)))) (set! k (+ k hop)))
      (set! k (+ i (* (udiv (- (- n 1) i) hop) hop)))
      (while (>= k i) (set! down (f64+ down (f64* (call-leaf ldd w k) (call-leaf ldd w k)))) (set! k (- k hop)))
      (call-leaf exact (bytes "prefix") i (call-leaf ldd tab i) up)
      (call-leaf exact (bytes "suffix") i (call-leaf ldd tab (+ n i)) down)
      (set! i (+ i 1)))))

;; Sum over the frames f that cover sample pos: squares of the window tap for b 0, else the tap of frame nf - 1 - f in b.
(def- covering ((w i64) (b i64) (n i64) (hop i64) (nf i64) (pos i64)) -> f64
  (let ((f i64 0) (k i64 pos) (sum f64 0.0) (x f64 0.0))
    (while (< f nf)
      (if (and (>= k 0) (< k n))
        (if (= b 0)
          (progn (set! x (call-leaf ldd w k)) (set! sum (f64+ sum (f64* x x))))
          (set! sum (f64+ sum (call-leaf ldd b (+ (* (- (- nf 1) f) n) k))))))
      (set! k (- k hop))
      (set! f (+ f 1)))
    (return sum)))

;; Compares the len samples at d from sample pos on with the sums of the frames in b.
(def istft_check_seam ((d i64) (len i64) (b i64) (n i64) (hop i64) (nf i64) (pos i64)) -> void
  (let ((i i64 0))
    (while (< i len)
      (call-leaf exact (bytes "seam") i (call-leaf ldd d i) (call-leaf covering 0 b n hop nf (+ pos i)))
      (set! i (+ i 1)))))

;; Checks that the len samples at d from sample pos on are the inverses of the energies of window w.
(def istft_check_inverse ((d i64) (len i64) (w i64) (n i64) (hop i64) (nf i64) (pos i64)) -> void
  (let ((i i64 0))
    (while (< i len)
      (call-leaf near (bytes "inverse") i (f64* (call-leaf ldd d i) (call-leaf covering w 0 n hop nf (+ pos i))) 1.0 1.0e-13)
      (set! i (+ i 1)))))

;; Adds frame f to the numerator y and the energy e: the window times the inverse transform of the frame's n / 2 + 1 bins.
(def istft_add_frame ((re i64) (im i64) (w i64) (ws i64) (tw i64) (n i64) (at0 i64) (y i64) (e i64)) -> void
  (let ((i i64 0) (k i64 0) (tab i64 0) (pad i64 (udiv (- n ws) 2)) (v f64 0.0) (x f64 0.0) (to i64 0))
    (while (< i ws)
      (set! v 0.0)
      (set! k 0)
      (while (<= k (shr n 1))
        (set! tab (* 2 (urem (* k (+ pad i)) n)))
        (set! x (f64- (f64* (call-leaf ldd re k) (call-leaf ldd tw tab)) (f64* (call-leaf ldd im k) (call-leaf ldd tw (+ tab 1)))))
        (set! v (f64+ v (f64* (if (= (urem k (shr n 1)) 0) 1.0 2.0) x)))
        (set! k (+ k 1)))
      (set! x (call-leaf ldd w i))
      (set! to (+ at0 (+ pad i)))
      (call-leaf std y to (f64+ (call-leaf ldd y to) (f64* (f64/ v (i64->f64 n)) x)))
      (call-leaf std e to (f64+ (call-leaf ldd e to) (f64* x x)))
      (set! i (+ i 1)))))

;; Multiplies the n doubles at p by x.
(def istft_scale ((p i64) (n i64) (x f64)) -> void
  (let ((i i64 0)) (while (< i n) (call-leaf std p i (f64* (call-leaf ldd p i) x)) (set! i (+ i 1)))))

;; Compares the output d with sum(w * irfft(frame)) / sum(w^2) from sample trim on, after taking the scales out of it.
(def istft_check_output ((d i64) (len i64) (y i64) (e i64) (trim i64) (ks f64) (kw f64)) -> void
  (let ((i i64 0) (want f64 0.0))
    (while (< i len)
      (set! want (f64/ (call-leaf ldd y (+ trim i)) (call-leaf ldd e (+ trim i))))
      (call-leaf near (bytes "iSTFT") i (f64* (f64/ (call-leaf ldd d i) ks) kw) want 1.0e-11)
      (set! i (+ i 1)))))

;; ---- Requests ----

;; Adds v as decimal text to the token block at toks, whose text ends at e, as token i. Returns the new end.
(def- token ((toks i64) (i i64) (e i64) (v i64)) -> i64
  (call-leaf st64 toks i e)
  (set! e (call-leaf num e v))
  (call-leaf st8 e 0 0)
  (return (+ e 1)))

;; Writes the eight tokens of a request to toks: their addresses, and the text behind those. Tokens 1 to 3 name the tensors, which
;; istft_ref finds by position.
(def istft_request ((toks i64) (n i64) (hop i64) (center i64) (req i64)) -> void
  (let ((i i64 0) (e i64 (call-leaf txt (+ toks 64) (bytes "CPU_ISTFT_F64"))))
    (call-leaf st8 e 0 0)
    (while (< i 4) (call-leaf st64 toks i (+ toks 64)) (set! i (+ i 1)))
    (set! e (call-leaf token toks 4 (+ e 1) n))
    (set! e (call-leaf token toks 5 e hop))
    (set! e (call-leaf token toks 6 e center))
    (call-leaf token toks 7 e req)))

;; Ends the program with status 5 after the operator failed with msg.
(def istft_operator_failed ((msg i64)) -> void
  (let ((p i64 (call-leaf raw 300)))
    (call-leaf line 2 p (call-leaf str (call-leaf txt p (bytes "operator failed: ")) msg))
    (call-leaf c_exit 5)))
