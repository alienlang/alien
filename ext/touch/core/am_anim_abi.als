;;; ext/touch/core/am_anim_abi.als -- Native 120 Hz spring, fling and hero animation engine for AlienTouch.
;;; Freestanding and hidden, over one engine record that the caller owns. am_anim.h declares the entry points and the
;;; records that hosts share.
;;; Speeds are in units per second, decay rates are per millisecond, and a tick advances by microseconds.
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

;; f64 bits of the constants below, each polynomial from its highest power down:
;;   0 to 1: ln 2 in two parts, so that a whole number times the first is exact
;;   2 to 15: 1/13! down to 1/0!
;;   16 to 24: 1/17 down to 1/1, odd denominators
;;   25 to 31: -1/15! up to -1/3!, odd factorials
;;   32 to 39: 1/16! up to -1/2!, even factorials
;; build_wasm.aln pins linked code that holds data addresses, so another size of this table changes its digests.
(const-table CONSTANTS (array u64 40)
  (0x3fe62e42fee00000 0x3dea39ef35793c76
   0x3de6124613a86d09 0x3e21eed8eff8d898 0x3e5ae64567f544e4 0x3e927e4fb7789f5c 0x3ec71de3a556c734
   0x3efa01a01a01a01a 0x3f2a01a01a01a01a 0x3f56c16c16c16c17 0x3f81111111111111 0x3fa5555555555555
   0x3fc5555555555555 0x3fe0000000000000 0x3ff0000000000000 0x3ff0000000000000
   0x3fae1e1e1e1e1e1e 0x3fb1111111111111 0x3fb3b13b13b13b14 0x3fb745d1745d1746 0x3fbc71c71c71c71c
   0x3fc2492492492492 0x3fc999999999999a 0x3fd5555555555555 0x3ff0000000000000
   0xbd6ae7f3e733b81f 0x3de6124613a86d09 0xbe5ae64567f544e4 0x3ec71de3a556c734 0xbf2a01a01a01a01a
   0x3f81111111111111 0xbfc5555555555555
   0x3d2ae7f3e733b81f 0xbda93974a8c07c9d 0x3e21eed8eff8d898 0xbe927e4fb7789f5c 0x3efa01a01a01a01a
   0xbf56c16c16c16c17 0x3fa5555555555555 0xbfe0000000000000))

;; The polynomial in x whose coefficients are constants `first` up to `end`.
(def- polynomial ((first i64) (end i64) (x f64)) -> f64
  (let ((i i64 first) (sum f64 0.0))
    (while (< i end)
      (set! sum (f64+ (bits->f64 (at CONSTANTS i)) (f64* x sum)))
      (set! i (+ i 1)))
    (return sum)))

;; 1 unless x is a NaN or an infinity. An integer test, so that it raises no floating-point exception.
(def- finite ((x f64)) -> i64
  (return (if (u< (shl (f64->bits x) 1) 0xffe0000000000000) 1 0)))

;; The integer nearest to x, with ties away from zero.
(def- nearest ((x f64)) -> i64
  (return (f64->i64 (f64+ x (if (= (f64-ge x 0.0) 1) 0.5 -0.5)))))

;; e^x for x <= 0, which is all that decaying motion needs: reduce by k ln 2, then a polynomial.
(def- exp-neg ((x f64)) -> f64
  (if (= (f64-ge x -745.0) 0) (return 0.0))
  (let* ((k i64 (call-leaf nearest (f64* x 1.4426950408889634)))
         (n f64 (i64->f64 k))
         (r f64 (f64- (f64- x (f64* n (bits->f64 (at CONSTANTS 0)))) (f64* n (bits->f64 (at CONSTANTS 1)))))
         (e f64 (call-leaf polynomial 2 16 r)))
    ;; A subnormal result needs its power of two in two steps.
    (if (< k -1022)
      (return (f64* (f64* e 2.2250738585072014e-308) (bits->f64 (shl (+ k 2045) 52)))))
    (return (f64* e (bits->f64 (shl (+ k 1023) 52))))))

;; ln x for a finite x > 0: split off the exponent, then the atanh series on [sqrt 1/2, sqrt 2].
(def- log-pos ((x f64)) -> f64
  (let* ((tiny i64 (f64-lt x 2.2250738585072014e-308))
         (u i64 (f64->bits (if (= tiny 1) (f64* x 18014398509481984.0) x)))
         (e i64 (- (bit-and (shr u 52) 2047) (if (= tiny 1) 1077 1023)))
         (m f64 (bits->f64 (bit-or (bit-and u 0x000fffffffffffff) 0x3ff0000000000000))))
    (if (= (f64-gt m 1.4142135623730951) 1)
      (progn (set! m (f64* m 0.5)) (set! e (+ e 1))))
    (let ((q f64 (f64/ (f64- m 1.0) (f64+ m 1.0))))
      (return (f64+ (f64* (i64->f64 e) 0.6931471805599453)
                    (f64* (f64* 2.0 q) (call-leaf polynomial 16 25 (f64* q q))))))))

;; sin x and cos x for x >= 0. Past 1e15 the angle carries no phase, so the oscillation reads as unshifted.
(def- sincos ((x f64)) -> (values f64 f64)
  (if (= (f64-lt x 1.0e15) 0) (return (values 0.0 1.0)))
  (let ((a f64 x))
    (if (= (f64-gt a 1.0e8) 1)
      (set! a (f64- a (f64* (i64->f64 (f64->i64 (f64/ a 6.283185307179586))) 6.283185307179586))))
    (let* ((q i64 (call-leaf nearest (f64* a 0.6366197723675814)))
           (n f64 (i64->f64 q))
           (r f64 (f64- (f64- a (f64* n 1.5707963267341256)) (f64* n 6.077100506506192e-11)))
           (r2 f64 (f64* r r))
           (s f64 (f64* r (f64+ 1.0 (f64* r2 (call-leaf polynomial 25 32 r2)))))
           (c f64 (f64+ 1.0 (f64* r2 (call-leaf polynomial 32 40 r2)))))
      ;; Each quarter turn maps (sin, cos) to (cos, -sin).
      (if (!= (bit-and q 2) 0)
        (progn (set! s (f64-neg s)) (set! c (f64-neg c))))
      (if (!= (bit-and q 1) 0) (return (values c (f64-neg s))))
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

;; Give a slot its next generation and return it. Handles use 0 for "no animation", so it wraps from 65535 to 1.
(def- renew ((s (slice u8 mut))) -> i64
  (slice-sub fixed s 0 112)
  (let* ((g i64 (load-u16 fixed 28))
         (next i64 (if (= g 65535) 1 (+ g 1))))
    (put-u16! fixed 28 (bit-and next 0xffff))
    (return next)))

;; Free running slot i. Its new generation makes every handle to it stale.
(def- release ((eng (slice u8 mut)) (i i64)) -> i64
  (slice-sub fixed eng 0 7192)
  (let ((n i64 (load-u32 fixed 20)))
    (if (> n 0) (put-u32! fixed 20 (bit-and (- n 1) 0xffffffff))))
  (put-u64! fixed 0 (bit-and (load-u64 fixed 0) (bit-not (shl 1 i))))
  (slice-sub s fixed (+ 24 (* (bit-and i 63) 112)) 112)
  (put! s 30 0)
  (return (call-leaf renew s)))

;; Claim the lowest free slot for a motion from pos to target. Returns its handle, or 65535 when all 64 run.
(def- claim ((eng (slice u8 mut)) (node_id i64) (kind i64) (prop_kind i64) (value_format i64) (flags i64)
             (pos f64) (vel f64) (target f64)) -> i64
  (slice-sub fixed eng 0 7192)
  (let* ((mask i64 (load-u64 fixed 0))
         (i i64 (ctz (bit-not mask))))
    (if (>= i 64) (return 65535))
    (put-u64! fixed 0 (bit-or mask (shl 1 i)))
    (put-u32! fixed 20 (bit-and (+ (load-u32 fixed 20) 1) 0xffffffff))
    (slice-sub s fixed (+ 24 (* (bit-and i 63) 112)) 112)
    (put-f64! s 0 pos)
    (put-f64! s 8 vel)
    (put-f64! s 16 target)
    (put-u32! s 24 (bit-and node_id 0xffffffff))
    (put-u32! s 30 (bit-or kind (bit-or (shl (bit-and prop_kind 255) 8)
                         (bit-or (shl (bit-and value_format 255) 16) (shl (bit-and flags 255) 24)))))
    (return (bit-or i (shl (call-leaf renew s) 16)))))

;; Store src at byte `at` of what the slot of handle h keeps for its kind; n is a multiple of 8 up to 48 - at.
(def- keep ((eng (slice u8 mut)) (h i64) (at i64) (src (slice u8)) (n i64)) -> i64
  (slice-sub fixed eng 0 7192)
  (slice-sub s fixed (+ 64 (* (bit-and h 63) 112)) 48)
  (let ((i i64 0))
    (while (< i n)
      (put-u64! s (+ at i) (load-u64 src i))
      (set! i (+ i 8))))
  (return h))

;; ---- Motion. Narrow each validated slot to its fixed span once for all of its field accesses. ----

;; Put a slot at rest on `target` and return 1.
(def- settle ((s (slice u8 mut)) (target f64)) -> i64
  (slice-sub fixed s 0 112)
  (put-f64! fixed 0 target)
  (put-f64! fixed 8 0.0)
  (return 1))

;; 1 when a spring at distance x from its target with speed v is close enough to rest.
(def- at-rest ((x f64) (v f64) (pos_eps f64) (vel_eps f64)) -> i64
  (return (bit-and (f64-le (f64-abs x) pos_eps) (f64-le (f64-abs v) vel_eps))))

;; Distance and speed after dt seconds of m x'' + c x' + k x = 0 from (x0, v0), in closed form, where w0 is the natural
;; frequency and gamma = c / 2m.
(def- spring-solve ((x0 f64) (v0 f64) (w0 f64) (gamma f64) (k f64) (c f64) (dt f64)) -> (values f64 f64)
  (let ((zeta f64 (f64/ gamma w0)))
    ;; Underdamped: a decaying oscillation.
    (if (= (f64-lt zeta 0.999999) 1)
      (let* ((wd f64 (f64* w0 (f64-sqrt (f64- 1.0 (f64* zeta zeta)))))
             (decay f64 (call-leaf exp-neg (f64* (f64-neg gamma) dt)))
             (b f64 (f64/ (f64+ v0 (f64* gamma x0)) wd)))
        (let-mv ((s f64) (co f64)) (call-leaf sincos (f64* wd dt))
          (return (values (f64* decay (f64+ (f64* x0 co) (f64* b s)))
                          (f64* decay (f64- (f64* (f64- (f64* b wd) (f64* gamma x0)) co)
                                            (f64* (f64+ (f64* x0 wd) (f64* gamma b)) s))))))))
    ;; Critically damped.
    (if (= (f64-le zeta 1.000001) 1)
      (let* ((decay f64 (call-leaf exp-neg (f64* (f64-neg w0) dt)))
             (b f64 (f64+ v0 (f64* w0 x0)))
             (line f64 (f64+ x0 (f64* b dt))))
        (return (values (f64* decay line) (f64* decay (f64- b (f64* w0 line)))))))
    ;; Overdamped: two decaying exponentials. Past 1e8, sqrt(zeta^2 - 1) rounds to zeta, and zeta^2 could overflow.
    (let* ((root f64 (if (= (f64-gt zeta 1.0e8) 1) zeta (f64-sqrt (f64- (f64* zeta zeta) 1.0))))
           (r2 f64 (f64* (f64-neg w0) (f64+ zeta root)))
           (r1 f64 (f64/ (f64-neg w0) (f64+ zeta root)))
           (gap f64 (f64- r1 r2)))
      (if (and (= (call-leaf finite gap) 1) (= (f64-gt gap 0.0) 1))
        (let* ((c1 f64 (f64/ (f64- v0 (f64* r2 x0)) gap))
               (c2 f64 (f64/ (f64- (f64* r1 x0) v0) gap))
               (e1 f64 (call-leaf exp-neg (f64* r1 dt)))
               (e2 f64 (call-leaf exp-neg (f64* r2 dt))))
          (return (values (f64+ (f64* c1 e1) (f64* c2 e2))
                          (f64+ (f64* (f64* c1 r1) e1) (f64* (f64* c2 r2) e2)))))))
    ;; The fast root is out of range and dies at once, which leaves the slow one.
    (let* ((r f64 (f64/ (f64-neg k) c))
           (e f64 (call-leaf exp-neg (f64* r dt))))
      (return (values (f64* x0 e) (f64* (f64* x0 r) e))))))

;; Advance a slot by dt seconds as a spring toward its target. Returns 1 once it rests there.
(def- spring-step ((s (slice u8 mut)) (k f64) (c f64) (m f64) (pos_eps f64) (vel_eps f64) (dt f64)) -> i64
  (slice-sub fixed s 0 112)
  (let* ((target f64 (load-f64 fixed 16))
         (x0 f64 (f64- (load-f64 fixed 0) target))
         (v0 f64 (load-f64 fixed 8))
         (w0 f64 (f64-sqrt (f64/ k m)))
         (gamma f64 (f64/ (f64* 0.5 c) m)))
    (if (= (f64-gt dt 0.0) 0)
      (if (= (call-leaf at-rest x0 v0 pos_eps vel_eps) 0) (return 0))
      (if (and (= (call-leaf finite w0) 1) (= (f64-gt w0 0.0) 1) (= (call-leaf finite gamma) 1))
        (let-mv ((x f64) (v f64)) (call-leaf spring-solve x0 v0 w0 gamma k c dt)
          (let ((pos f64 (f64+ target x)))
            (if (and (= (call-leaf at-rest x v pos_eps vel_eps) 0)
                     (= (call-leaf finite pos) 1) (= (call-leaf finite v) 1))
              (progn
                (put-f64! fixed 0 pos)
                (put-f64! fixed 8 v)
                (return 0)))))))
    (return (call-leaf settle fixed target))))

;; Rubber-band displacement for a drag of `offset` past an edge: odd, increasing, and always short of dim.
(def am_anim_rubber_band ((offset f64) (dim f64) (coeff f64)) -> f64
  (if (or (= (call-leaf finite offset) 0) (= (call-leaf finite dim) 0) (= (call-leaf finite coeff) 0)) (return 0.0))
  (if (or (= (f64-gt dim 0.0) 0) (= (f64-gt coeff 0.0) 0) (= (f64-eq offset 0.0) 1)) (return 0.0))
  (let* ((a f64 (f64-abs offset))
         (ratio f64 (f64/ (f64* a coeff) dim)))
    (if (= (call-leaf finite ratio) 0) (set! ratio (f64* (f64/ a dim) coeff)))
    (let ((d f64 (f64* (f64- 1.0 (f64/ 1.0 (f64+ ratio 1.0))) dim)))
      (return (if (= (f64-lt offset 0.0) 1) (f64-neg d) d)))))

;; The position of a fling, held to its bounds.
(def- within-bounds ((s (slice u8))) -> f64
  (slice-sub fixed s 0 112)
  (return (f64-max (f64-min (load-f64 fixed 0) (load-f64 fixed 64)) (load-f64 fixed 56))))

;; Where a slot is drawn: its position, except that a bouncing fling stretches past its bounds.
(def- display-pos ((s (slice u8))) -> f64
  (slice-sub fixed s 0 112)
  (let ((pos f64 (load-f64 fixed 0)) (edge f64 0.0))
    (if (!= (bit-and (at fixed 33) 3) 3) (return pos))
    (set! edge (call-leaf within-bounds fixed))
    (if (= (f64-eq edge pos) 1) (return pos))
    (return (f64+ edge (call-leaf am_anim_rubber_band (f64- pos edge) (load-f64 fixed 72) (load-f64 fixed 80))))))

;; Hold a fling to its bounds. Returns 0 inside them, 1 when it stops on a hard bound and 2 when it starts to bounce.
(def- fling-bound ((s (slice u8 mut))) -> i64
  (slice-sub fixed s 0 112)
  (let ((flags i64 (at fixed 33)) (edge f64 0.0))
    (if (= (bit-and flags 1) 0) (return 0))
    (set! edge (call-leaf within-bounds fixed))
    (if (= (f64-eq edge (load-f64 fixed 0)) 1) (return 0))
    (if (= (bit-and flags 2) 0) (return (call-leaf settle fixed edge)))
    (put-f64! fixed 16 edge)
    (put! fixed 33 (bit-or flags 4))
    (return 2)))

;; Decay rate per second for a speed that keeps `decel` of itself each millisecond.
(def- decay-rate ((decel f64)) -> f64
  (return (f64* -1000.0 (call-leaf log-pos decel))))

;; Advance a fling by dt seconds of free decay, or as the spring that brings it back. Returns 1 once it rests.
(def- fling-step ((s (slice u8 mut)) (dt f64)) -> i64
  (slice-sub fixed s 0 112)
  (let ((vel_eps f64 (load-f64 fixed 48))
        (k f64 (call-leaf decay-rate (load-f64 fixed 40)))
        (v f64 (load-f64 fixed 8))
        (hold i64 (bit-and (at fixed 33) 4)))
    (if (= hold 0) (set! hold (call-leaf fling-bound fixed)))
    (if (= hold 1) (return 1))
    (if (!= hold 0) (return (call-leaf spring-step fixed 220.0 28.0 1.0 0.01 vel_eps dt)))
    (if (= (f64-gt dt 0.0) 1)
      (let* ((u f64 (f64* k dt))
             (v1 f64 (f64* v (call-leaf exp-neg (f64-neg u))))
             ;; The difference of speeds cancels for a small u, so use the series there.
             (dx f64 (if (= (f64-lt u 1.0e-4) 1)
                       (f64* (f64* v dt)
                             (f64- 1.0 (f64* u (f64- 0.5 (f64* u (f64- 0.16666666666666666
                                                                       (f64* u 4.1666666666666664e-2)))))))
                       (f64/ (f64- v v1) k)))
             (next f64 (f64+ (load-f64 fixed 0) dx)))
        (if (or (= (call-leaf finite next) 0) (= (call-leaf finite v1) 0))
          (return (call-leaf settle fixed (load-f64 fixed 0))))
        (put-f64! fixed 0 next)
        (put-f64! fixed 8 v1)
        (set! v v1)))
    (set! hold (call-leaf fling-bound fixed))
    (if (!= hold 0) (return (bit-and hold 1)))
    (if (= (f64-le (f64-abs v) vel_eps) 0) (return 0))
    (put-f64! fixed 8 0.0)
    (return 1)))

;; ---- Lifecycle and queries ----

;; Clear an engine. A nonzero next_gen tells a host that it has done this.
(def am_anim_s_init ((eng (slice u8 mut))) -> i64
  (if (or (slice-null? eng) (< (len eng) 7192)) (return -1))
  (slice-sub fixed eng 0 7192)
  (let ((i i64 0))
    (while (< i 7192)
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
    (put-f64! fixed 16 1.0)
    (put-f64! fixed 24 0.01)
    (put-f64! fixed 32 0.01)
    (return 0)))

;; Positive f64 bit patterns below 1.0 are exactly the valid rates. Do not compare a signaling NaN as a float.
(def- rate-ok ((decel f64)) -> i64
  (return (if (u< (- (f64->bits decel) 1) 0x3fefffffffffffff) 1 0)))

;; Store an unbounded fling with this decay rate, or the iOS normal rate if it's invalid.
(def am_anim_s_decay_default ((decel f64) (cfg (slice u8 mut))) -> i64
  (if (or (slice-null? cfg) (< (len cfg) 56)) (return -1))
  (slice-sub fixed cfg 0 56)
  (put-f64! fixed 0 (if (= (call-leaf rate-ok decel) 1) decel 0.998))
  (put-f64! fixed 8 1.0)
  (put-f64! fixed 16 0.0)
  (put-f64! fixed 24 0.0)
  (put-f64! fixed 32 400.0)
  (put-f64! fixed 40 0.55)
  (put-u16! fixed 48 256)
  (return 0))

;; Where a free fling comes to rest.
(def am_anim_project_resting ((pos f64) (vel f64) (decel f64)) -> f64
  (if (= (call-leaf finite pos) 0) (return 0.0))
  (if (or (= (call-leaf finite vel) 0) (= (call-leaf rate-ok decel) 0)) (return pos))
  (let ((rest f64 (f64+ pos (f64/ vel (call-leaf decay-rate decel)))))
    (return (if (= (call-leaf finite rest) 1) rest pos))))

;; Index of the finite detent nearest to where a fling would rest, the first one on a tie, or 0 without any.
(def am_anim_s_pick_detent ((pos f64) (vel f64) (decel f64) (detents (slice u8))) -> i64
  (if (or (slice-null? detents) (< (len detents) 8)) (return 0))
  (let ((i i64 0) (best i64 0) (dist f64 (bits->f64 0x7ff0000000000000))
        (half f64 (f64* (call-leaf am_anim_project_resting pos vel decel) 0.5))
        (end i64 (- (len detents) 8)))
    (while (<= i end)
      ;; Skip nonfinite inputs before any FP work. Halves of finite values cannot overflow when subtracted.
      (let ((x f64 (load-f64 detents i)))
        (if (= (call-leaf finite x) 1)
          (let ((d f64 (f64-abs (f64- (f64* x 0.5) half))))
            (if (= (f64-lt d dist) 1) (progn (set! best i) (set! dist d))))))
      (set! i (+ i 8)))
    (return (udiv best 8))))

;; Round to Q4, or to Q8 when value_format is 1, with ties away from zero, clamped just inside i32. A NaN or an
;; infinity gives 0.
(def am_anim_s_to_fixed ((value f64) (value_format i64)) -> i64
  (if (= (call-leaf finite value) 0) (return 0))
  (let ((scaled f64 (f64* value (if (= value_format 1) 256.0 16.0))))
    (return (call-leaf nearest (f64-max (f64-min scaled 2147483520.0) -2147483520.0)))))

;; ---- Hero transitions ----

;; 1 when a rect is present and all six fields are finite.
(def- rect-ok ((r (slice u8))) -> i64
  (if (or (slice-null? r) (< (len r) 24)) (return 0))
  (slice-sub fixed r 0 24)
  (let ((i i64 0))
    (while (< i 24)
      (if (= (bit-and (load-u32 fixed i) 0x7f800000) 0x7f800000) (return 0))
      (set! i (+ i 4)))
    (return 1)))

;; Interpolate one validated field. The offset chooses the coordinate, size or opacity clamp.
(def- hero-field ((from (slice u8)) (to (slice u8)) (i i64) (frac f64)) -> f32
  (slice-sub a from 0 24)
  (slice-sub b to 0 24)
  (let* ((x f64 (f32->f64 (load-f32 a (bit-and i 31))))
         (y f64 (f64+ x (f64* (f64- (f32->f64 (load-f32 b (bit-and i 31))) x) frac))))
    (return (f64->f32 (f64-min (f64-max y (if (< i 8) -3.4e38 0.0)) (if (= i 20) 1.0 3.4e38))))))

;; Store the rect at `progress` from one rect to another, which a spring may overshoot by up to half. Sizes stay at or
;; above 0 and opacity within 0..1. Invalid inputs store zeros; invalid output views are left untouched.
(def am_anim_s_hero_eval ((from (slice u8)) (to (slice u8)) (progress f64) (out (slice u8 mut))) -> i64
  (if (or (slice-null? out) (< (len out) 24)) (return 0))
  (slice-sub fixed out 0 24)
  (if (or (= (call-leaf rect-ok from) 0) (= (call-leaf rect-ok to) 0) (= (call-leaf finite progress) 0))
    (progn (put-u64! fixed 0 0) (put-u64! fixed 8 0) (put-u64! fixed 16 0) (return 0)))
  ;; Read every field before storing anything in `out`, which may overlap either input.
  (let* ((frac f64 (f64-min (f64-max progress -0.5) 1.5))
         (x f32 (call-leaf hero-field from to 0 frac)) (y f32 (call-leaf hero-field from to 4 frac))
         (w f32 (call-leaf hero-field from to 8 frac)) (h f32 (call-leaf hero-field from to 12 frac))
         (r f32 (call-leaf hero-field from to 16 frac)) (o f32 (call-leaf hero-field from to 20 frac)))
    (put-f32! fixed 0 x) (put-f32! fixed 4 y) (put-f32! fixed 8 w) (put-f32! fixed 12 h)
    (put-f32! fixed 16 r) (put-f32! fixed 20 o)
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

;; 1 when a spring is finite, with positive stiffness and mass and nothing negative, and stays so per unit of mass.
(def- spring-ok ((cfg (slice u8))) -> i64
  (if (or (slice-null? cfg) (< (len cfg) 40)) (return 0))
  (slice-sub fixed cfg 0 40)
  (let ((i i64 0))
    (while (< i 40)
      (let ((v f64 (load-f64 fixed i)))
        (if (or (= (call-leaf finite v) 0) (= (f64-ge v 0.0) 0)) (return 0)))
      (set! i (+ i 8))))
  (let ((k f64 (load-f64 fixed 0)) (m f64 (load-f64 fixed 16)))
    (if (or (= (f64-gt k 0.0) 0) (= (f64-gt m 0.0) 0)) (return 0))
    ;; Halve c first: c / m can overflow where c / 2m does not.
    (let ((km f64 (f64/ k m)))
      (return (if (and (= (f64-gt km 0.0) 1) (= (call-leaf finite km) 1)
                       (= (call-leaf finite (f64/ (f64* 0.5 (load-f64 fixed 8)) m)) 1)) 1 0)))))

;; 1 when an engine is present and the three numbers are finite.
(def- start-ok ((eng (slice u8)) (a f64) (b f64) (c f64)) -> i64
  (if (or (slice-null? eng) (< (len eng) 7192)) (return 0))
  (return (bit-and (call-leaf finite a) (bit-and (call-leaf finite b) (call-leaf finite c)))))

;; Start a spring from pos, moving at vel, toward target.
(def am_anim_s_spring_start ((eng (slice u8 mut)) (node_id i64) (prop_kind i64) (value_format i64)
                           (pos f64) (vel f64) (target f64) (cfg (slice u8))) -> i64
  (if (or (= (call-leaf start-ok eng pos vel target) 0) (= (call-leaf spring-ok cfg) 0)) (return 65535))
  (let ((h i64 (call-leaf claim eng node_id 1 prop_kind value_format 0 pos vel target)))
    (return (if (= h 65535) h (call-leaf keep eng h 0 cfg 40)))))

;; Give a running spring a new target. Its position and speed carry over. Returns 0 if it wasn't running.
(def am_anim_s_spring_retarget ((eng (slice u8 mut)) (h i64) (target f64)) -> i64
  (let ((off i64 (call-leaf slot-at eng h 1)))
    (if (or (< off 0) (= (call-leaf finite target) 0)) (return 0))
    (slice-sub fixed eng 0 7192)
    (slice-sub s fixed (+ 24 (* (bit-and h 63) 112)) 112)
    (put-f64! s 16 target)
    (return 1)))

;; 1 when a fling's rate, speed limit and, if it has them, bounds and rubber band are valid.
(def- decay-ok ((cfg (slice u8))) -> i64
  (if (or (slice-null? cfg) (< (len cfg) 56)) (return 0))
  (slice-sub fixed cfg 0 56)
  (let ((ve f64 (load-f64 fixed 8))
        (lo f64 (load-f64 fixed 16))
        (hi f64 (load-f64 fixed 24))
        (dim f64 (load-f64 fixed 32))
        (coeff f64 (load-f64 fixed 40)))
    (if (or (= (call-leaf rate-ok (load-f64 fixed 0)) 0)
            (= (call-leaf finite ve) 0) (= (f64-ge ve 0.0) 0)) (return 0))
    (if (= (at fixed 48) 0) (return 1))
    (if (or (= (call-leaf finite lo) 0) (= (call-leaf finite hi) 0) (= (f64-le lo hi) 0)) (return 0))
    (if (= (at fixed 49) 0) (return 1))
    (return (if (and (= (call-leaf finite dim) 1) (= (f64-gt dim 0.0) 1)
                     (= (call-leaf finite coeff) 1) (= (f64-gt coeff 0.0) 1)) 1 0))))

;; Start a fling from pos at speed vel.
(def am_anim_s_decay_start ((eng (slice u8 mut)) (node_id i64) (prop_kind i64) (value_format i64)
                          (pos f64) (vel f64) (cfg (slice u8))) -> i64
  (if (or (= (call-leaf start-ok eng pos vel pos) 0) (= (call-leaf decay-ok cfg) 0)) (return 65535))
  (let* ((bounce i64 (if (= (at cfg 49) 0) 0 2))
         (flags i64 (if (= (at cfg 48) 0) 0 (+ bounce 1)))
         (h i64 (call-leaf claim eng node_id 2 prop_kind value_format flags pos vel pos)))
    ;; The slot keeps the six f64 fields, which lead AmDecayConfig.
    (return (if (= h 65535) h (call-leaf keep eng h 0 cfg 48)))))

;; Start a spring at speed vel toward the detent nearest to where a fling would rest, and store its index unless
;; `index` is NULL.
(def am_anim_s_snap_detent ((eng (slice u8 mut)) (node_id i64) (prop_kind i64) (value_format i64)
                          (pos f64) (vel f64) (decel f64) (detents (slice u8)) (cfg (slice u8))
                          (index (ptr u32 mut))) -> i64
  (if (or (= (call-leaf start-ok eng pos vel decel) 0) (= (call-leaf rate-ok decel) 0)) (return 65535))
  (if (or (slice-null? detents) (< (len detents) 8)) (return 65535))
  (let* ((i i64 (call-leaf am_anim_s_pick_detent pos vel decel detents))
         (target f64 (load-f64 detents (* i 8))))
    (if (= (call-leaf finite target) 0) (return 65535))
    (if (not (ptr-null? index)) (ptr-put-u32! index 0 (bit-and i 0xffffffff)))
    (return (call-leaf am_anim_s_spring_start eng node_id prop_kind value_format pos vel target cfg))))

;; A hero tolerance as f32, or 0.001 when it's zero there.
(def- hero-eps ((eps f64)) -> f32
  (let ((e f32 (f64->f32 eps)))
    (return (if (= (f32-gt e (f32 0.0)) 1) e (f32 0.001)))))

;; 1 when x is within 1e-18..1e18, where its square and its quotients fit f32 and f64.
(def- moderate ((x f64)) -> i64
  (return (if (and (= (f64-ge x 1.0e-18) 1) (= (f64-le x 1.0e18) 1)) 1 0)))

;; Start a transition between two rects, driven by one spring on its progress.
(def am_anim_s_hero_start ((eng (slice u8 mut)) (node_id i64) (from (slice u8)) (to (slice u8))
                         (progress f64) (vel f64) (target f64) (cfg (slice u8))) -> i64
  (if (or (= (call-leaf start-ok eng progress vel target) 0) (= (call-leaf spring-ok cfg) 0)
          (= (call-leaf rect-ok from) 0) (= (call-leaf rect-ok to) 0)) (return 65535))
  (slice-sub c0 cfg 0 40)
  (let ((k f64 (load-f64 c0 0))
        (c f64 (load-f64 c0 8))
        (m f64 (load-f64 c0 16))
        (pe f64 (load-f64 c0 24))
        (ve f64 (load-f64 c0 32)))
    (if (or (= (call-leaf moderate k) 0) (= (call-leaf moderate m) 0) (= (f64-le c 1.0e18) 0)
            (= (f64-le pe 1.0e18) 0) (= (f64-le ve 1.0e18) 0)) (return 65535))
    ;; AM_ANIM_PROP_HERO_PROGRESS_Q8 is 32, and progress is always Q8.
    (let ((h i64 (call-leaf claim eng node_id 3 32 1 0 progress vel target)))
      (if (= h 65535) (return h))
      (call-leaf keep eng h 0 from 24)
      (call-leaf keep eng h 24 to 24)
      (slice-sub fixed eng 0 7192)
      (slice-sub s fixed (+ 24 (* (bit-and h 63) 112)) 112)
      (put-f32! s 88 (f64->f32 k))
      (put-f32! s 92 (f64->f32 c))
      (put-f32! s 96 (f64->f32 m))
      (put-f32! s 100 (call-leaf hero-eps pe))
      (put-f32! s 104 (call-leaf hero-eps ve))
      (return h))))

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
            ((or (< (len out) 12) (u> o (- (len out) 12))) (set! rest 0))
            (t
             (progn
               (slice-sub r out o 12)
               (put-u32! r 0 (load-u32 s 24))
               (put-u32! r 4 (bit-and (bit-or (load-u16 s 31) (bit-or (shl rest 16) (shl i 24))) 0xffffffff))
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
            ((or (< (len out) 12) (u> o (- (len out) 12))) (set! rest 0))
            (t
             (progn
               (slice-sub r out o 12)
               (put-u32! r 0 (load-u32 s 24))
               (put-u32! r 4 (bit-and (bit-or (load-u16 s 31) (bit-or (shl rest 16) (shl i 24))) 0xffffffff))
               (put-u32! r 8 (bit-and (call-leaf am_anim_s_to_fixed (load-f64 s 0) (at s 32)) 0xffffffff))
               (set! n (+ n 1))))))
        (if (!= rest 0) (call-leaf release fixed i))))
    (put-u64! fixed 8 (+ (load-u64 fixed 8) 1))
    (return n)))
