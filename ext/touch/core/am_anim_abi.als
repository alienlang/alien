;;; ext/touch/core/am_anim_abi.als -- Native 120 Hz spring, fling and hero animation engine for AlienTouch.
;;; Freestanding and hidden, over one engine record that the caller owns. am_anim.h keeps six native-host declarations;
;;; use --emit-header for all 20 functions.
;;; Speeds are in units per second, decay rates are per millisecond, and a tick advances by microseconds.
;;; Bit-exact results hold in the default IEEE-754 environment (round to nearest even, exceptions masked), for valid
;;; start inputs and outputs that do not overlap the engine, and for slots as a start or a tick can have written them.
;;; Build: build/alien --alien-s --hidden --allow-fp-simd -O2 --verify-ir --file ext/touch/core/am_anim_abi.als

;; Records are byte slices, read and written at these offsets.
;;   Engine, 7192 bytes: u64 mask of running slots 0, u64 ticks 8, u32 next_gen 16, u32 running count 20, then 64
;;   slots of 112 bytes from 24.
;;   Slot: f64 position 0, speed 8 and target 16, u32 node 24, u16 generation 28, then a byte each for kind 30,
;;   property 31, value format 32 and flags 33. Kind is 0 for a free slot, then 1 spring, 2 fling and 3 hero. Flags are
;;   1 for a bounded fling, 2 for one that bounces back and 4 once it does. From 40 the slot keeps, by kind:
;;     spring: AmSpringConfig, so f64 stiffness 40, damping 48, mass 56, position limit 64 and speed limit 72
;;     fling: the f64 fields of AmDecayConfig, so rate 40, speed limit 48, bounds 56 and 64, rubber length 72 and
;;     coefficient 80
;;     hero: AmHeroRect from 40 and to 64, then f32 stiffness 88, damping 92, mass 96 and limits 100 and 104

;; ---- Math ----

;; f64 bits of 1/n! for n from 0 to 16.
(const-table SERIES (array u64 17)
  (0x3ff0000000000000 0x3ff0000000000000 0x3fe0000000000000 0x3fc5555555555555 0x3fa5555555555555 0x3f81111111111111
   0x3f56c16c16c16c17 0x3f2a01a01a01a01a 0x3efa01a01a01a01a 0x3ec71de3a556c734 0x3e927e4fb7789f5c 0x3e5ae64567f544e4
   0x3e21eed8eff8d898 0x3de6124613a86d09 0x3da93974a8c07c9d 0x3d6ae7f3e733b81f 0x3d2ae7f3e733b81f))

;; The polynomial in x whose coefficients, from the highest power down, start at `first` and go down the table by
;; `step`. They end where the next one falls below it.
(def- polynomial ((first i64) (step i64) (x f64)) -> f64
  (let ((i i64 (- first step)) (sum f64 (bits->f64 (at SERIES first))))
    (while (u< i 17)
      (set! sum (f64+ (f64* sum x) (bits->f64 (at SERIES i))))
      (set! i (- i step)))
    (return sum)))

;; Shifting a number's sign out and its mantissa down leaves its exponent, and only a NaN or an infinity has that
;; at 2047. The leaves test it as an integer where they need it, so none of them raises a floating-point
;; exception or spills around a call. A finite number above 0 has bits from 1 to the largest finite pattern, and
;; a valid decay rate's are positive and below 1.0.

;; The integer nearest to x, with ties away from zero.
(def- nearest ((x f64)) -> i64
  (return (f64->i64 (f64+ x (if (= (f64-ge x 0.0) 1) 0.5 -0.5)))))

;; e^-u for u >= 0, which is all that decaying motion needs: reduce by k ln 2, then a polynomial in r = k ln 2 - u. The
;; first of the two parts of ln 2 is short, so that k times it is exact. Bit patterns of positive numbers sort as the
;; numbers do, and integer tests of them are shorter on x86-64.
(def- decay ((u f64)) -> f64
  (if (> (f64->bits u) (f64->bits 745.0)) (return 0.0))
  (let ((k i64 (call-leaf nearest (f64* u 1.4426950408889634)))
        (r f64 (f64- 0.0 u))
        (e f64 0.0))
    ;; A step at 120 Hz rarely decays by a third, so k is mostly 0 and r is ready at once.
    (if (!= k 0)
      (let ((n f64 (i64->f64 k)))
        (set! r (f64+ (f64+ (f64* n (bits->f64 0x3fe62e42fee00000)) r) (f64* n (bits->f64 0x3dea39ef35793c76))))))
    (set! e (call-leaf polynomial 13 1 r))
    ;; A subnormal result needs its power of two in two steps.
    (if (> k 1022)
      (progn (set! e (f64* e 2.2250738585072014e-308)) (set! k (- k 1022))))
    (return (f64* e (bits->f64 (shl (- 1023 k) 52))))))

;; sin x and cos x for x >= 0. Past 1e15 the angle carries no phase, so the oscillation reads as unshifted.
(def- sincos ((x f64)) -> (values f64 f64)
  ;; Twice the bits of 1e15, so that a NaN of either sign leaves here too.
  (if (u>= (shl (f64->bits x) 1) 0x8618d7ea4c680000) (return (values 0.0 1.0)))
  (let ((r f64 x) (s f64 0.0) (c f64 0.0))
    (if (> (f64->bits r) (f64->bits 1.0e8))
      (set! r (f64- r (f64* (i64->f64 (call-leaf nearest (f64- (f64/ r 6.283185307179586) 0.5))) 6.283185307179586))))
    (let ((q i64 (call-leaf nearest (f64* r 0.6366197723675814))))
      (if (!= q 0)
        (let ((n f64 (i64->f64 q)))
          (set! r (f64- (f64- r (f64* n 1.5707963267341256)) (f64* n 6.077100506506192e-11)))))
      ;; Taking -r^2 as x gives the terms their alternating signs.
      (let ((x2 f64 (f64- 0.0 (f64* r r))))
        (set! s (f64* (call-leaf polynomial 15 2 x2) r))
        (set! c (call-leaf polynomial 16 2 x2)))
      ;; Each quarter turn maps (sin, cos) to (cos, -sin).
      (if (!= (bit-and q 1) 0)
        (let ((flip f64 (f64-neg s))) (set! s c) (set! c flip)))
      (if (!= (bit-and q 2) 0)
        (progn (set! s (f64-neg s)) (set! c (f64-neg c))))
      (return (values s c)))))

;; ---- Slots ----

;; Byte offset of the running slot that handle h names, or -1. A kind other than 0 must match as well.
(def- slot-at ((eng (slice u8)) (h i64) (kind i64)) -> i64
  (if (or (slice-null? eng) (< (len eng) 7192) (>= (bit-and h 0xffff) 64)) (return -1))
  (slice-sub fixed eng 0 7192)
  (if (= (bit-and (shr (load-u64 fixed 0) h) 1) 0) (return -1))
  (let ((off i64 (+ 24 (* (bit-and h 63) 112))) (generation i64 (bit-and (shr h 16) 0xffff)))
    (slice-sub s fixed off 112)
    (if (or (= generation 0) (!= (load-u16 s 28) generation)
            (and (!= kind 0) (!= (at s 30) kind))) (return -1))
    (return off)))

;; Free running slot i. Its new generation makes every handle to it stale. Handles use 0 for "no animation", so a
;; generation wraps from 65535 to 1, here and in claim.
(def- release ((eng (slice u8 mut)) (i i64)) -> i64
  (slice-sub fixed eng 0 7192)
  (let ((n i64 (load-u32 fixed 20)))
    (if (> n 0) (put-u32! fixed 20 (bit-and (- n 1) 0xffffffff))))
  (put-u64! fixed 0 (bit-and (load-u64 fixed 0) (bit-not (shl 1 i))))
  (slice-sub s fixed (+ 24 (* (bit-and i 63) 112)) 112)
  (put! s 30 0)
  (let ((g i64 (+ (load-u16 s 28) 1)))
    (put-u16! s 28 (bit-and (+ g (shr g 16)) 0xffff)))
  (return 0))

;; Claim the lowest free slot for a motion from pos to target, and keep all of cfg, 48 bytes at most, in it. Bits 24 and
;; up of `kind` hold the flags. Returns its handle, or 65535 when all 64 run.
(def- claim ((eng (slice u8 mut)) (node_id i64) (prop_kind i64) (value_format i64) (kind i64) (cfg (slice u8))
             (pos f64) (vel f64) (target f64)) -> i64
  (slice-sub fixed eng 0 7192)
  (let* ((mask i64 (load-u64 fixed 0))
         (i i64 (ctz (bit-not mask)))
         (at i64 0) (h i64 0))
    (if (>= i 64) (return 65535))
    (put-u64! fixed 0 (bit-or mask (shl 1 i)))
    (put-u32! fixed 20 (bit-and (+ (load-u32 fixed 20) 1) 0xffffffff))
    (slice-sub s fixed (+ 24 (* (bit-and i 63) 112)) 112)
    (put-f64! s 0 pos)
    (put-f64! s 8 vel)
    (put-f64! s 16 target)
    (put-u32! s 24 (bit-and node_id 0xffffffff))
    (put-u32! s 30 (bit-and (bit-or kind (bit-or (shl (bit-and prop_kind 255) 8) (shl (bit-and value_format 255) 16)))
                            0xffffffff))
    (let* ((g i64 (+ (load-u16 s 28) 1)) (next i64 (bit-and (+ g (shr g 16)) 0xffff)))
      (put-u16! s 28 next)
      (set! h (bit-or i (shl next 16))))
    (while (<= at 40)
      (put-u64! s (+ at 40) (load-u64 cfg at))
      (set! at (+ at 8))
      (if (>= at (len cfg)) (return h)))
    (return h)))

;; ---- Motion. Narrow each validated slot to its fixed span once for all of its field accesses. ----

;; Advance a slot by dt seconds as a spring toward its target: m x'' + c x' + k x = 0 in closed form, where w0 is the
;; natural frequency and gamma = c / 2m. Returns 1 once it rests there.
(def- spring-step ((s (slice u8 mut)) (k f64) (c f64) (m f64) (pos_eps f64) (vel_eps f64) (dt f64)) -> i64
  (slice-sub fixed s 0 112)
  (let ((pos f64 (load-f64 fixed 0)) (x f64 (f64- (load-f64 fixed 0) (load-f64 fixed 16))) (v f64 (load-f64 fixed 8))
        (rest i64 0))
    (if (= (f64-gt dt 0.0) 1)
      (let* ((w0 f64 (f64-sqrt (f64/ k m))) (gamma f64 (f64/ (f64* c 0.5) m)) (zeta f64 (f64/ gamma w0))
             ;; What is left to multiply x and v by after each case.
             (e f64 1.0))
        (cond
          ;; Underdamped: a decaying oscillation.
          ((< (f64->bits zeta) (f64->bits 0.999999))
           (let ((wd f64 (f64* (f64-sqrt (f64- 1.0 (f64* zeta zeta))) w0)))
             (set! e (call-leaf decay (f64* gamma dt)))
             (let-mv ((si f64) (co f64)) (call-leaf sincos (f64* wd dt))
               (let* ((gx f64 (f64* gamma x)) (b f64 (f64/ (f64+ gx v) wd)))
                 (set! v (f64- (f64* (f64- (f64* b wd) gx) co) (f64* (f64+ (f64* wd x) (f64* gamma b)) si)))
                 (set! x (f64+ (f64* co x) (f64* si b)))))))
          ;; Critically damped.
          ((<= (f64->bits zeta) (f64->bits 1.000001))
           (let ((b f64 (f64+ (f64* w0 x) v)))
             (set! e (call-leaf decay (f64* w0 dt)))
             (set! x (f64+ (f64* b dt) x))
             (set! v (f64- b (f64* w0 x)))))
          ;; Overdamped: two decaying exponentials. Past 1e8, sqrt(zeta^2 - 1) rounds to zeta, and zeta^2 could
          ;; overflow.
          ((and (u< (- (f64->bits w0) 1) 0x7fefffffffffffff) (< (shr (shl (f64->bits gamma) 1) 53) 2047))
           (let* ((root f64 (if (> (f64->bits zeta) (f64->bits 1.0e8)) zeta (f64-sqrt (f64- (f64* zeta zeta) 1.0))))
                  (sum f64 (f64+ root zeta))
                  (r2 f64 (f64* sum w0))
                  (r1 f64 (f64/ w0 sum))
                  (gap f64 (f64- r2 r1)))
             (if (u< (- (f64->bits gap) 1) 0x7fefffffffffffff)
               (let* ((e1 f64 (call-leaf decay (f64* r1 dt)))
                      (e2 f64 (call-leaf decay (f64* r2 dt)))
                      (n1 f64 (f64-neg r1))
                      (c1 f64 (f64/ (f64+ (f64* r2 x) v) gap))
                      (c2 f64 (f64/ (f64- (f64* n1 x) v) gap)))
                 (set! x (f64+ (f64* c1 e1) (f64* c2 e2)))
                 (set! v (f64- (f64* (f64* c1 n1) e1) (f64* (f64* c2 r2) e2))))
               ;; The fast root is out of range and dies at once, which leaves the slow one.
               (let ((r f64 (f64/ k c)))
                 (set! e (call-leaf decay (f64* r dt)))
                 (set! v (f64* (f64-neg r) x))))))
          ;; Only a record that no start wrote gets here. A NaN speed brings it to rest below.
          (t (set! v (bits->f64 0x7ff8000000000000))))
        (set! x (f64* x e))
        (set! v (f64* v e))
        (set! pos (f64+ (load-f64 fixed 16) x))
        (if (or (= (shr (shl (f64->bits pos) 1) 53) 2047) (= (shr (shl (f64->bits v) 1) 53) 2047))
          (set! rest 1))))
    (if (and (= (f64-le (f64-abs x) pos_eps) 1) (= (f64-le (f64-abs v) vel_eps) 1)) (set! rest 1))
    (if (!= rest 0)
      (progn (set! pos (load-f64 fixed 16)) (set! v 0.0)))
    (put-f64! fixed 0 pos)
    (put-f64! fixed 8 v)
    (return rest)))

;; Rubber-band displacement for a drag of `offset` past an edge: odd, increasing, and always short of dim.
(def am_anim_rubber_band ((offset f64) (dim f64) (coeff f64)) -> f64
  (if (or (= (shr (shl (f64->bits offset) 1) 53) 2047) (u>= (- (f64->bits dim) 1) 0x7fefffffffffffff)
          (u>= (- (f64->bits coeff) 1) 0x7fefffffffffffff)) (return 0.0))
  (let* ((a f64 (f64-abs offset))
         (ratio f64 (f64/ (f64* a coeff) dim)))
    (if (= (shr (shl (f64->bits ratio) 1) 53) 2047) (set! ratio (f64* (f64/ a dim) coeff)))
    (let ((d f64 (f64* (f64- 1.0 (f64/ 1.0 (f64+ ratio 1.0))) dim)))
      (return (if (= (f64-lt offset 0.0) 1) (f64-neg d) d)))))

;; Where a slot is drawn: its position, except that a bouncing fling stretches past its bounds.
(def- display-pos ((s (slice u8))) -> f64
  (slice-sub fixed s 0 112)
  (let ((pos f64 (load-f64 fixed 0)))
    (if (!= (bit-and (at fixed 33) 3) 3) (return pos))
    (let ((edge f64 (f64-max (f64-min pos (load-f64 fixed 64)) (load-f64 fixed 56))))
      (if (= (f64-eq edge pos) 1) (return pos))
      (return (f64+ (call-leaf am_anim_rubber_band (f64- pos edge) (load-f64 fixed 72) (load-f64 fixed 80)) edge)))))

;; Hold a fling to its bounds. Returns 0 inside them, 1 when it stops on a hard bound and 2 when it starts to bounce.
(def- fling-bound ((s (slice u8 mut))) -> i64
  (slice-sub fixed s 0 112)
  (let ((flags i64 (at fixed 33)) (pos f64 (load-f64 fixed 0)) (edge f64 0.0))
    (if (= (bit-and flags 1) 0) (return 0))
    (set! edge (f64-max (f64-min pos (load-f64 fixed 64)) (load-f64 fixed 56)))
    (if (= (f64-eq edge pos) 1) (return 0))
    (if (= (bit-and flags 2) 0)
      (progn (put-f64! fixed 0 edge) (put-u64! fixed 8 0) (return 1)))
    (put-f64! fixed 16 edge)
    (put! fixed 33 (bit-or flags 4))
    (return 2)))

;; f64 bits of 1/n for odd n from 17 down to 1, the atanh coefficients below. They have their own table, so a
;; link that reaches no fling code drops them with it.
(const-table RECIPROCALS (array u64 9)
  (0x3fae1e1e1e1e1e1e 0x3fb1111111111111 0x3fb3b13b13b13b14 0x3fb745d1745d1746 0x3fbc71c71c71c71c
   0x3fc2492492492492 0x3fc999999999999a 0x3fd5555555555555 0x3ff0000000000000))

;; The atanh series in x, without its outer factor.
(def- atanh-series ((i i64) (x f64)) -> f64
  (let ((sum f64 (bits->f64 (at RECIPROCALS i))))
    (set! i (+ i 1))
    (while (u< i 9)
      (set! sum (f64+ (f64* sum x) (bits->f64 (at RECIPROCALS i))))
      (set! i (+ i 1)))
    (return sum)))

;; Decay rate per second for a speed that keeps `decel` of itself each millisecond: -1000 ln decel, for a finite
;; decel > 0. Split off the exponent for a mantissa in [sqrt 1/2, sqrt 2], where the atanh series gives its ln.
(def- decay-rate ((decel f64)) -> f64
  (let ((x f64 decel) (e i64 0))
    (if (= (f64-lt x 2.2250738585072014e-308) 1)
      (progn (set! x (f64* x 18014398509481984.0)) (set! e -54)))
    ;; The bits of x less those just above sqrt 1/2 count whole powers of two from bit 52 up.
    ;; Only a slot that no start wrote has a sign to mask.
    (let* ((u i64 (bit-and (f64->bits x) 0x7fffffffffffffff))
           (k i64 (sar (- u 0x3fe6a09e667f3bce) 52))
           (m f64 (bits->f64 (- u (shl k 52))))
           (q f64 (f64/ (f64- m 1.0) (f64+ m 1.0)))
           (sum f64 (call-leaf atanh-series 0 (f64* q q))))
      (return (f64* (f64+ (f64* sum (f64+ q q)) (f64* (i64->f64 (+ e k)) 0.6931471805599453)) -1000.0)))))

;; Advance a fling by dt seconds of free decay, or as the spring that brings it back. Returns 1 once it rests.
(def- fling-step ((s (slice u8 mut)) (dt f64)) -> i64
  (slice-sub fixed s 0 112)
  (let ((hold i64 (bit-and (at fixed 33) 4)))
    (if (= hold 0) (set! hold (call-leaf fling-bound fixed)))
    (if (= hold 1) (return 1))
    (if (!= hold 0) (return (call-leaf spring-step fixed 220.0 28.0 1.0 0.01 (load-f64 fixed 48) dt)))
    (if (= (f64-gt dt 0.0) 1)
      (let* ((k f64 (call-leaf decay-rate (load-f64 fixed 40)))
             ;; Forming u again after the call is cheaper than keeping it across.
             (e f64 (call-leaf decay (f64* k dt)))
             (u f64 (f64* k dt))
             (v f64 (load-f64 fixed 8))
             (v1 f64 (f64* e v))
             ;; The difference of speeds cancels for a small u, so use the series there.
             (dx f64 (if (= (f64-lt u 1.0e-4) 1)
                       (f64* (f64- 1.0 (f64* (f64- 0.5 (f64* (f64- 0.16666666666666666 (f64* u 4.1666666666666664e-2))
                                                             u)) u))
                             (f64* v dt))
                       (f64/ (f64- v v1) k)))
             (next f64 (f64+ dx (load-f64 fixed 0))))
        (if (or (= (shr (shl (f64->bits next) 1) 53) 2047) (= (shr (shl (f64->bits v1) 1) 53) 2047))
          (progn (put-f64! fixed 8 0.0) (return 1)))
        (put-f64! fixed 0 next)
        (put-f64! fixed 8 v1)))
    (set! hold (call-leaf fling-bound fixed))
    (if (!= hold 0) (return (bit-and hold 1)))
    (if (= (f64-le (f64-abs (load-f64 fixed 8)) (load-f64 fixed 48)) 0) (return 0))
    (put-f64! fixed 8 0.0)
    (return 1)))

;; ---- Lifecycle and queries ----

;; Clear an engine. A nonzero next_gen tells a host that it has done this.
(def am_anim_s_init ((eng (slice u8 mut))) -> i64
  (if (or (slice-null? eng) (< (len eng) 7192)) (return -1))
  (slice-sub fixed eng 0 7192)
  (let ((i i64 0))
    (while (<= i 7184)
      (put-u64! fixed i 0)
      (set! i (+ i 8))))
  (put-u32! fixed 16 1)
  (return 0))

;; Number of running animations.
(def am_anim_s_active_count ((eng (slice u8))) -> i64
  (if (or (slice-null? eng) (< (len eng) 7192)) (return 0))
  (return (load-u32 eng 20)))

;; 1 while handle h names a running animation.
(def am_anim_s_is_active ((eng (slice u8)) (h i64)) -> i64
  (return (if (>= (call-leaf slot-at eng h 0) 0) 1 0)))

;; Stop an animation where it is. Returns 0 if it wasn't running.
(def am_anim_s_cancel ((eng (slice u8 mut)) (h i64)) -> i64
  (if (< (call-leaf slot-at eng h 0) 0) (return 0))
  (call-leaf release eng (bit-and h 63))
  (return 1))

;; Store the drawn position and the speed of a running animation, each where its pointer isn't NULL.
(def am_anim_s_get_state ((eng (slice u8)) (h i64) (pos (ptr f64 mut)) (vel (ptr f64 mut))) -> i64
  (let ((off i64 (call-leaf slot-at eng h 0)))
    (if (< off 0) (return 0))
    (slice-sub s eng off 112)
    (if (not (ptr-null? pos)) (ptr-put-f64! pos 0 (call-leaf display-pos s)))
    (if (not (ptr-null? vel)) (ptr-put-f64! vel 0 (load-f64 s 8)))
    (return 1)))

;; ---- Presets and stateless physics ----

;; Stiffness and damping of the snappy, bouncy, gentle and stiff presets.
(const-table PRESETS (array u16 8) (400 36 300 16 120 20 600 48))

;; Store preset 0 to 3 in the order of the table, and the first one for any other number.
(def am_anim_s_spring_preset ((preset i64) (cfg (slice u8 mut))) -> i64
  (if (or (slice-null? cfg) (< (len cfg) 40)) (return -1))
  (slice-sub fixed cfg 0 40)
  (let ((i i64 (if (u< preset 4) (* preset 2) 0)))
    (put-f64! fixed 0 (i64->f64 (at PRESETS i)))
    (put-f64! fixed 8 (i64->f64 (at PRESETS (+ i 1))))
    (put-u64! fixed 16 (f64->bits 1.0))
    (put-u64! fixed 24 (f64->bits 0.01))
    (put-u64! fixed 32 (f64->bits 0.01))
    (return 0)))

;; Store an unbounded fling with this decay rate, or the iOS normal rate if it's invalid.
(def am_anim_s_decay_default ((decel f64) (cfg (slice u8 mut))) -> i64
  (if (or (slice-null? cfg) (< (len cfg) 56)) (return -1))
  (slice-sub fixed cfg 0 56)
  (put-f64! fixed 0 (if (u< (- (f64->bits decel) 1) 0x3fefffffffffffff) decel 0.998))
  (put-u64! fixed 8 (f64->bits 1.0))
  (put-u64! fixed 16 (f64->bits 0.0))
  (put-u64! fixed 24 (f64->bits 0.0))
  (put-u64! fixed 32 (f64->bits 400.0))
  (put-u64! fixed 40 (f64->bits 0.55))
  (put-u16! fixed 48 256)
  (return 0))

;; Where a free fling comes to rest.
(def am_anim_project_resting ((pos f64) (vel f64) (decel f64)) -> f64
  (if (= (shr (shl (f64->bits pos) 1) 53) 2047) (return 0.0))
  (if (or (= (shr (shl (f64->bits vel) 1) 53) 2047) (u>= (- (f64->bits decel) 1) 0x3fefffffffffffff)) (return pos))
  (let ((rest f64 (f64+ (f64/ vel (call-leaf decay-rate decel)) pos)))
    (return (if (< (shr (shl (f64->bits rest) 1) 53) 2047) rest pos))))

;; Index of the finite detent nearest to where a fling would rest, the first one on a tie, or 0 without any.
(def am_anim_s_pick_detent ((pos f64) (vel f64) (decel f64) (detents (slice u8))) -> i64
  (if (or (slice-null? detents) (< (len detents) 8)) (return 0))
  (let* ((half f64 (f64* (call-leaf am_anim_project_resting pos vel decel) 0.5))
         (i i64 0) (best i64 0) (dist f64 (bits->f64 0x7ff0000000000000)) (end i64 (- (len detents) 8)))
    (while (<= i end)
      ;; Skip nonfinite inputs before any FP work. Halves of finite values cannot overflow when subtracted.
      (let ((x f64 (load-f64 detents i)))
        (if (< (shr (shl (f64->bits x) 1) 53) 2047)
          (let ((d f64 (f64-abs (f64- (f64* x 0.5) half))))
            (if (= (f64-lt d dist) 1) (progn (set! best i) (set! dist d))))))
      (set! i (+ i 8)))
    (return (udiv best 8))))

;; Round to Q4, or to Q8 when value_format is 1, with ties away from zero, clamped just inside i32. A NaN or an
;; infinity gives 0.
(def am_anim_s_to_fixed ((value f64) (value_format i64)) -> i64
  (if (= (shr (shl (f64->bits value) 1) 53) 2047) (return 0))
  (let ((scaled f64 (f64* value 16.0)))
    (if (= value_format 1) (set! scaled (f64* scaled 16.0)))
    (return (call-leaf nearest (f64-max (f64-min scaled 2147483520.0) -2147483520.0)))))

;; ---- Hero transitions ----

;; 1 when a rect is present and all six fields are finite. Adding 1 to an exponent carries into its sign bit only if all
;; of its bits are set, so each step tests two fields.
(def- rect-ok ((r (slice u8))) -> i64
  (if (or (slice-null? r) (< (len r) 24)) (return 0))
  (slice-sub fixed r 0 24)
  (let ((i i64 0) (sum i64 0))
    (while (<= i 16)
      (set! sum (bit-or sum (+ (bit-and (load-u64 fixed i) 0x7f8000007f800000) 0x0080000000800000)))
      (set! i (+ i 8)))
    (return (if (= (bit-and sum 0x8000000080000000) 0) 1 0))))

;; Store the rect at `progress` from one rect to another, which a spring may overshoot by up to half. Sizes stay at or
;; above 0 and opacity within 0..1. Invalid inputs store zeros; invalid output views are left untouched.
(def am_anim_s_hero_eval ((from (slice u8)) (to (slice u8)) (progress f64) (out (slice u8 mut))) -> i64
  (if (or (slice-null? out) (< (len out) 24)) (return 0))
  (slice-sub fixed out 0 24)
  ;; Integer tests come first, so that a field that isn't finite reaches no floating-point operation.
  (if (or (= (call-leaf rect-ok from) 0) (= (call-leaf rect-ok to) 0) (= (shr (shl (f64->bits progress) 1) 53) 2047)
          (< (len from) 24) (< (len to) 24))
    (progn (put-u64! fixed 0 0) (put-u64! fixed 8 0) (put-u64! fixed 16 0) (return 0)))
  (slice-sub a from 0 24) (slice-sub b to 0 24)
  ;; Read every field before storing anything in `out`, which may overlap either input.
  (let ((frac f64 (f64-min (f64-max progress -0.5) 1.5)) (i i64 0) (xy i64 0) (wh i64 0) (ro i64 0))
    (while (<= i 20)
      (let* ((x f64 (f32->f64 (load-f32 a i))) (r f64 (f64+ (f64* (f64- (f32->f64 (load-f32 b i)) x) frac) x)))
        ;; Six fields shift through the three words.
        (set! xy (bit-or (shr xy 32) (shl wh 32)))
        (set! wh (bit-or (shr wh 32) (shl ro 32)))
        ;; Its place chooses the coordinate, size or opacity clamp.
        (set! r (f64-min (f64-max r (if (< i 8) -3.4e38 0.0)) (if (= i 20) 1.0 3.4e38)))
        (set! ro (bit-or (shr ro 32) (shl (f32->bits (f64->f32 r)) 32))))
      (set! i (+ i 4)))
    (put-u64! fixed 0 xy) (put-u64! fixed 8 wh) (put-u64! fixed 16 ro)
    (return 1)))

;; Store the current rect of a running hero transition. Returns 0, storing nothing, for any other handle.
(def am_anim_s_hero_get_rect ((eng (slice u8)) (h i64) (out (slice u8 mut))) -> i64
  (let ((off i64 (call-leaf slot-at eng h 3)))
    ;; hero_eval checks the output view before storing anything.
    (if (< off 0) (return 0))
    (slice-sub s eng off 112)
    (slice-sub from s 40 24)
    (slice-sub to s 64 24)
    (return (call-leaf am_anim_s_hero_eval from to (load-f64 s 0) out))))

;; ---- Starting and steering. A start returns a handle, or 65535 if an argument is invalid or all slots run. ----

;; 1 when a spring has positive stiffness and mass, nothing negative or above a limit, and a finite k / m and c / 2m.
;; `limit` is that limit's bits shifted left by one, which drops the sign.
;; The sign test of the mass bits comes first, so that no start divides by zero.
(def- spring-ok ((cfg (slice u8)) (limit i64)) -> i64
  (if (or (slice-null? cfg) (< (len cfg) 40) (<= (load-u64 cfg 16) 0)) (return 0))
  (slice-sub fixed cfg 0 40)
  (let ((i i64 0) (m f64 (load-f64 fixed 16)))
    (while (<= i 32)
      (let ((v f64 (load-f64 fixed i)))
        (if (or (u> (shl (f64->bits v) 1) limit) (= (f64-ge v 0.0) 0)) (return 0)))
      (set! i (+ i 8)))
    ;; With nothing negative, only a positive k and m have a finite quotient above 0. Halve c first: c / m can overflow
    ;; where c / 2m does not.
    (return (if (and (u< (- (f64->bits (f64/ (load-f64 fixed 0) m)) 1) 0x7fefffffffffffff)
                     (< (shr (shl (f64->bits (f64/ (f64* (load-f64 fixed 8) 0.5) m)) 1) 53) 2047)) 1 0))))

;; Start a spring from pos, moving at vel, toward target.
(def am_anim_s_spring_start ((eng (slice u8 mut)) (node_id i64) (prop_kind i64) (value_format i64)
                           (pos f64) (vel f64) (target f64) (cfg (slice u8))) -> i64
  ;; The limit is the largest finite number.
  (if (or (slice-null? eng) (< (len eng) 7192) (= (shr (shl (f64->bits pos) 1) 53) 2047) (= (shr (shl (f64->bits vel) 1) 53) 2047) (= (shr (shl (f64->bits target) 1) 53) 2047)
          (= (call-leaf spring-ok cfg 0xffdfffffffffffff) 0) (< (len cfg) 40)) (return 65535))
  (slice-sub fixed cfg 0 40)
  (return (call-leaf claim eng node_id prop_kind value_format 1 fixed pos vel target)))

;; Give a running spring a new target. Its position and speed carry over. Returns 0 if it wasn't running.
(def am_anim_s_spring_retarget ((eng (slice u8 mut)) (h i64) (target f64)) -> i64
  (let ((off i64 (call-leaf slot-at eng h 1)))
    (if (or (< off 0) (= (shr (shl (f64->bits target) 1) 53) 2047)) (return 0))
    (slice-sub s eng off 112)
    (put-f64! s 16 target)
    (return 1)))

;; Start a fling from pos at speed vel.
(def am_anim_s_decay_start ((eng (slice u8 mut)) (node_id i64) (prop_kind i64) (value_format i64)
                          (pos f64) (vel f64) (cfg (slice u8))) -> i64
  (if (or (slice-null? eng) (< (len eng) 7192) (= (shr (shl (f64->bits pos) 1) 53) 2047) (= (shr (shl (f64->bits vel) 1) 53) 2047)) (return 65535))
  (if (or (slice-null? cfg) (< (len cfg) 56)) (return 65535))
  (slice-sub fixed cfg 0 56)
  ;; Kind 2 with the flags of a bounded fling, which may also bounce back.
  (let ((kind i64 2))
    (if (or (u>= (- (f64->bits (load-f64 fixed 0)) 1) 0x3fefffffffffffff)
            (= (shr (shl (load-u64 fixed 8) 1) 53) 2047) (= (f64-ge (load-f64 fixed 8) 0.0) 0)) (return 65535))
    (if (!= (at fixed 48) 0)
      (progn
        (if (or (= (shr (shl (load-u64 fixed 16) 1) 53) 2047) (= (shr (shl (load-u64 fixed 24) 1) 53) 2047)
                (= (f64-le (load-f64 fixed 16) (load-f64 fixed 24)) 0)) (return 65535))
        (set! kind 0x1000002)
        (if (!= (at fixed 49) 0)
          (progn
            (if (or (u>= (- (load-u64 fixed 32) 1) 0x7fefffffffffffff)
                    (u>= (- (load-u64 fixed 40) 1) 0x7fefffffffffffff)) (return 65535))
            (set! kind 0x3000002)))))
    ;; The slot keeps the six f64 fields, which lead AmDecayConfig.
    (slice-sub six fixed 0 48)
    (return (call-leaf claim eng node_id prop_kind value_format kind six pos vel pos))))

;; Start a spring at speed vel toward the detent nearest to where a fling would rest, and store its index unless
;; `index` is NULL.
(def am_anim_s_snap_detent ((eng (slice u8 mut)) (node_id i64) (prop_kind i64) (value_format i64)
                          (pos f64) (vel f64) (decel f64) (detents (slice u8)) (cfg (slice u8))
                          (index (ptr u32 mut))) -> i64
  ;; Refuse a bad engine or start before the scan, which takes time for each detent.
  (if (or (slice-null? eng) (< (len eng) 7192) (= (shr (shl (f64->bits pos) 1) 53) 2047) (= (shr (shl (f64->bits vel) 1) 53) 2047) (u>= (- (f64->bits decel) 1) 0x3fefffffffffffff)
          (slice-null? detents) (< (len detents) 8)) (return 65535))
  (let* ((i i64 (call-leaf am_anim_s_pick_detent pos vel decel detents))
         (target f64 (load-f64 detents (* i 8))))
    ;; Without a finite detent the target isn't finite either, which spring_start refuses.
    (let ((h i64 (call-leaf am_anim_s_spring_start eng node_id prop_kind value_format pos vel target cfg)))
      (if (= h 65535) (return 65535))
      (if (not (ptr-null? index)) (ptr-put-u32! index 0 (bit-and i 0xffffffff)))
      (return h))))

;; A hero tolerance as f32, or 0.001 when it's zero there.
(def- hero-eps ((eps f64)) -> f32
  (let ((e f32 (f64->f32 eps)))
    (return (if (= (f32-gt e (f32 0.0)) 1) e (f32 0.001)))))

;; Start a transition between two rects, driven by one spring on its progress.
(def am_anim_s_hero_start ((eng (slice u8 mut)) (node_id i64) (from (slice u8)) (to (slice u8))
                         (progress f64) (vel f64) (target f64) (cfg (slice u8))) -> i64
  ;; The limit is 1e18. With k and m from 1e-18 as well, all squares and quotients fit f32 and f64.
  (if (or (slice-null? eng) (< (len eng) 7192) (= (shr (shl (f64->bits progress) 1) 53) 2047) (= (shr (shl (f64->bits vel) 1) 53) 2047) (= (shr (shl (f64->bits target) 1) 53) 2047)
          (= (call-leaf spring-ok cfg 0x875782dace9d9000) 0)
          (= (call-leaf rect-ok from) 0) (= (call-leaf rect-ok to) 0)
          (< (len cfg) 40) (< (len from) 24) (< (len to) 24)) (return 65535))
  (slice-sub c0 cfg 0 40) (slice-sub a from 0 24) (slice-sub b to 0 24)
  ;; Hold the checked config in locals, since a claim writes to the slot, which the caller's config may overlap.
  (let ((k f64 (load-f64 c0 0)) (c f64 (load-f64 c0 8)) (m f64 (load-f64 c0 16)) (pe f64 (load-f64 c0 24))
        (ve f64 (load-f64 c0 32)) (h i64 65535))
    ;; Animation-only property 32 (hero progress, always Q8; not in am_protocol.h).
    (if (and (= (f64-ge k 1.0e-18) 1) (= (f64-ge m 1.0e-18) 1))
      (set! h (call-leaf claim eng node_id 32 1 3 a progress vel target)))
    (if (= h 65535) (return h))
    (slice-sub fixed eng 0 7192)
    (slice-sub s fixed (+ 24 (* (bit-and h 63) 112)) 112)
    (put-u64! s 64 (load-u64 b 0))
    (put-u64! s 72 (load-u64 b 8))
    (put-u64! s 80 (load-u64 b 16))
    (put-f32! s 88 (f64->f32 k))
    (put-f32! s 92 (f64->f32 c))
    (put-f32! s 96 (f64->f32 m))
    (put-f32! s 100 (call-leaf hero-eps pe))
    (put-f32! s 104 (call-leaf hero-eps ve))
    (return h)))

;; ---- Tick ----

;; Advance one slot by dt seconds. Returns 1 once it rests, 0 while it moves, and -1 for an unknown kind.
(def- slot-step ((s (slice u8 mut)) (dt f64)) -> i64
  (slice-sub fixed s 0 112)
  (let ((kind i64 (at fixed 30)))
    (if (= kind 1)
      (return (call-leaf spring-step fixed (load-f64 fixed 40) (load-f64 fixed 48) (load-f64 fixed 56) (load-f64 fixed 64)
                         (load-f64 fixed 72) dt)))
    (if (= kind 2) (return (call-leaf fling-step fixed dt)))
    (if (= kind 3)
      (return (call-leaf spring-step fixed (f32->f64 (load-f32 fixed 88)) (f32->f64 (load-f32 fixed 92))
                         (f32->f64 (load-f32 fixed 96)) (f32->f64 (load-f32 fixed 100)) (f32->f64 (load-f32 fixed 104)) dt)))
    (return -1)))

;; Advance every animation by dt_us microseconds, at most a minute, and append an AmAnimOut record for each to `out`
;; in slot order. Returns the number of records, or of animations when `out` is NULL. An animation at rest is freed
;; once its last record is out, so one that didn't fit reports its rest on a later tick.
(def am_anim_s_tick ((eng (slice u8 mut)) (dt_us i64) (out (slice u8 mut))) -> i64
  (if (or (slice-null? eng) (< (len eng) 7192)) (return 0))
  (slice-sub fixed eng 0 7192)
  (let ((mask i64 (load-u64 fixed 0))
        (dt f64 (f64-min (f64* (i64->f64 (bit-and dt_us 0xffffffff)) 1.0e-6) 60.0))
        (n i64 0))
    (if (= mask 0) (return 0))
    (while (!= mask 0)
      (let ((i i64 (ctz mask))
            (o i64 (* n 12))
            (rest i64 0))
        (slice-sub s fixed (+ 24 (* (bit-and i 63) 112)) 112)
        (set! rest (call-leaf slot-step s dt))
        (set! mask (bit-and mask (- mask 1)))
        (if (>= rest 0)
          (cond
            ((slice-null? out) (set! n (+ n 1)))
            ((or (< (len out) 12) (> o (- (len out) 12))) (set! rest 0))
            (t
             (progn
               (slice-sub r out o 12)
               (put-u64! r 0 (bit-or (load-u32 s 24)
                                     (shl (bit-or (load-u16 s 31) (bit-or (shl rest 16) (shl i 24))) 32)))
               ;; put-u32! traps on a negative number.
               (put-u32! r 8 (bit-and (call-leaf am_anim_s_to_fixed (call-leaf display-pos s) (at s 32)) 0xffffffff))
               (set! n (+ n 1))))))
        (if (!= rest 0) (call-leaf release fixed i))))
    (put-u64! fixed 8 (+ (load-u64 fixed 8) 1))
    (return n)))

;; am_anim_s_tick for a host that only starts springs, with the same records and result. It reaches no fling or hero
;; code, so the browser link drops that code. A slot of any other kind is freed without a record, as an unknown one is.
(def am_anim_s_tick_spring ((eng (slice u8 mut)) (dt_us i64) (out (slice u8 mut))) -> i64
  (if (or (slice-null? eng) (< (len eng) 7192)) (return 0))
  (slice-sub fixed eng 0 7192)
  (let ((mask i64 (load-u64 fixed 0))
        (dt f64 (f64-min (f64* (i64->f64 (bit-and dt_us 0xffffffff)) 1.0e-6) 60.0))
        (n i64 0))
    (if (= mask 0) (return 0))
    (while (!= mask 0)
      (let ((i i64 (ctz mask))
            (o i64 (* n 12))
            (rest i64 -1))
        (slice-sub s fixed (+ 24 (* (bit-and i 63) 112)) 112)
        (if (= (at s 30) 1)
          (set! rest (call-leaf spring-step s (load-f64 s 40) (load-f64 s 48) (load-f64 s 56) (load-f64 s 64)
                                (load-f64 s 72) dt)))
        (set! mask (bit-and mask (- mask 1)))
        (if (>= rest 0)
          (cond
            ((slice-null? out) (set! n (+ n 1)))
            ((or (< (len out) 12) (> o (- (len out) 12))) (set! rest 0))
            (t
             (progn
               (slice-sub r out o 12)
               (put-u64! r 0 (bit-or (load-u32 s 24)
                                     (shl (bit-or (load-u16 s 31) (bit-or (shl rest 16) (shl i 24))) 32)))
               (put-u32! r 8 (bit-and (call-leaf am_anim_s_to_fixed (load-f64 s 0) (at s 32)) 0xffffffff))
               (set! n (+ n 1))))))
        (if (!= rest 0) (call-leaf release fixed i))))
    (put-u64! fixed 8 (+ (load-u64 fixed 8) 1))
    (return n)))
