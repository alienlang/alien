;;; ext/game/native/ag_apple_host_s.als -- Freestanding Typed Alien-S logic of the iOS demo app
;;; (ext/game/ios/DemoApp/AlienGamesMetalApp.swift): AGDL v1 display list to Metal vertices, the synth voice
;;; and the scripted input frames. Swift keeps UIKit, Metal, AVFoundation and the touch events.
;;; The app target links this object, ag_agdl_s.o for the shared header and record checks, and ag_bridge_s.o:
;;;   build/alien --alien-s --target aarch64-apple-ios -O2 --verify-ir --hidden --emit-leaf-sigs \
;;;     --file ext/game/native/ag_agdl_s.aln --out-obj ag_agdl_s.o
;;;   build/alien --target aarch64-apple-ios -O2 --verify-ir --hidden --allow-fp-simd \
;;;     --allow-extern-leaf ag_agdl_validate_hdr:4:gpr,ag_agdl_cmd_bytes:1:gpr \
;;;     --file ext/game/native/ag_apple_host_s.als --out-obj ag_apple_host_s.o

(extern-leaf ag_agdl_validate_hdr ((dl (slice u8)) (out_meta (slice u8 mut))) -> i64)
(extern-leaf ag_agdl_cmd_bytes ((hdr i64)) -> i64)

;; One parsed frame. Swift reads the first 60 bytes: the light uniform of the opaque pass, the clear color, the
;; vertex count of each stream in draw order (backdrop, opaque depth, alpha, additive), the number of triangle
;; commands and the last sound. It also reads dark, the light uniform of the other passes, which stays zero. The
;; rest is scratch: the largest light, the viewport and the current color, whose 16 bytes also receive the checked
;; header.
(struct-layout ag_apple_frame
  (lx f32) (ly f32) (lr f32) (lg f32) (lb f32) (lit f32)
  (clear_r f32) (clear_g f32) (clear_b f32)
  (counts (array u32 4)) (tris u32) (sfx u32)
  (best_r f32) (fw f32) (fh f32) (r f32) (g f32) (b f32) (a f32) (dark (array f32 6)))

;; Sine of x for quarter 0 or cosine for quarter 1. The error stays below 1e-7 for |x| below 2^28.
(def- ag_sin ((x f32) (quarter i64)) -> f32
  (let* ((y f64 (f32->f64 x))
         (n i64 (f64->i64 (f64+ (f64* y 0.6366197723675814) (if (= (f64-lt y 0.0) 1) -0.5 0.5))))
         (r f64 (f64- y (f64* (i64->f64 n) 1.5707963267948966)))
         (s f64 (f64* r r))
         (q i64 (+ n quarter))
         (sin f64 (f64+ -0.0001984126984126984 (f64* s 2.7557319223985893e-06)))
         (cos f64 (f64+ 2.48015873015873e-05 (f64* s -2.755731922398589e-07))))
    (set! sin (f64+ -0.16666666666666666 (f64* s (f64+ 0.008333333333333333 (f64* s sin)))))
    (set! cos (f64+ 0.041666666666666664 (f64* s (f64+ -0.001388888888888889 (f64* s cos)))))
    (let ((v f64 (if (= (bit-and q 1) 1)
                   (f64+ 1.0 (f64* s (f64+ -0.5 (f64* s cos))))
                   (f64+ r (f64* (f64* r s) sin)))))
      (return (f64->f32 (if (= (bit-and q 2) 2) (f64-neg v) v))))))

;; Exact remainder of finite x by a whole h in [1, 8192], with the sign of x. Each quotient is below 2^53.
(def- ag_fmod ((x f32) (h f32)) -> f32
  (let* ((r f64 (f32->f64 x))
         (d f64 (f32->f64 h))
         (s f64 (if (= (f64-ge (f64-abs r) 1099511627776.0) 1) (f64* d 79228162514264337593543950336.0) d)))
    (while (= (f64-ge s d) 1)
      (set! r (f64- r (f64* (i64->f64 (f64->i64 (f64/ r s))) s)))
      (set! s (f64/ s 4294967296.0)))
    (return (f64->f32 r))))

;; Channel byte at shift sh of an RRGGBBAA color, as 0..1.
(def- ag_channel ((rgba i64) (sh i64)) -> f32
  (return (f32/ (i64->f32 (bit-and (shr rgba sh) 255)) 255.0)))

;; Set the current color, with its alpha scaled.
(def- ag_set_color ((st (slice u8 mut)) (rgba i64) (scale f32)) -> i64
  (put-f32! st (offsetof ag_apple_frame r) (call-leaf ag_channel rgba 24))
  (put-f32! st (offsetof ag_apple_frame g) (call-leaf ag_channel rgba 16))
  (put-f32! st (offsetof ag_apple_frame b) (call-leaf ag_channel rgba 8))
  (put-f32! st (offsetof ag_apple_frame a) (f32* (call-leaf ag_channel rgba 0) scale))
  (return 0))

;; Horizontal and vertical pixel positions as normalized device coordinates.
(def- ag_ndc_x ((st (slice u8)) (x f32)) -> f32
  (return (f32- (f32* (f32/ x (load-f32 st (offsetof ag_apple_frame fw))) 2.0) 1.0)))
(def- ag_ndc_y ((st (slice u8)) (y f32)) -> f32
  (return (f32- 1.0 (f32* (f32/ y (load-f32 st (offsetof ag_apple_frame fh))) 2.0))))

;; 1 when both values are finite.
(def- ag_finite2 ((a f32) (b f32)) -> i64
  (return (f32-eq (f32+ (f32- a a) (f32- b b)) 0.0)))

;; Append one triangle in pixels. Kind 0 is the backdrop, 1 the normal geometry and 2 the additive glow. Normal
;; opaque triangles with a depth go to the depth stream. Faint, non-finite and excess triangles are dropped.
(def- ag_push_tri ((st (slice u8 mut)) (verts (slice u8 mut)) (kind i64) (z16 i64)
                   (x0 f32) (y0 f32) (x1 f32) (y1 f32) (x2 f32) (y2 f32)) -> i64
  (let* ((alpha f32 (load-f32 st (offsetof ag_apple_frame a)))
         (deep i64 (if (and (= kind 1) (> z16 0) (= (f32-ge alpha 0.985) 1)) 1 0))
         (stream i64 (cond ((= kind 0) 0) ((= kind 2) 3) ((= deep 1) 1) (t 2)))
         (slot i64 (+ (offsetof ag_apple_frame counts) (* stream 4)))
         (cnt i64 (load-u32 st slot))
         (fw f32 (load-f32 st (offsetof ag_apple_frame fw))) (fh f32 (load-f32 st (offsetof ag_apple_frame fh)))
         (px0 f32 (f32- (f32* (f32/ x0 fw) 2.0) 1.0)) (py0 f32 (f32- 1.0 (f32* (f32/ y0 fh) 2.0)))
         (px1 f32 (f32- (f32* (f32/ x1 fw) 2.0) 1.0)) (py1 f32 (f32- 1.0 (f32* (f32/ y1 fh) 2.0)))
         (px2 f32 (f32- (f32* (f32/ x2 fw) 2.0) 1.0)) (py2 f32 (f32- 1.0 (f32* (f32/ y2 fh) 2.0)))
         ;; Zero unless a coordinate is infinite or not a number.
         (nan f32 (f32+ (f32+ (f32+ (f32- px0 px0) (f32- py0 py0)) (f32+ (f32- px1 px1) (f32- py1 py1)))
                        (f32+ (f32- px2 px2) (f32- py2 py2)))))
    (if (or (= (f32-le alpha 0.004) 1) (> (+ cnt 3) 49152) (= (f32-eq nan 0.0) 0)) (return 0))
    (slice-sub out verts (* (+ (* stream 49152) cnt) 28) 84)
    (let ((color v128 (load-v128 st (offsetof ag_apple_frame r)))
          (z f32 (if (= deep 1) (f32+ (f32* (f32/ (i64->f32 z16) 65535.0) 0.96) 0.02) 0.0)))
      (put-f32! out 0 px0) (put-f32! out 4 py0) (put-f32! out 8 z) (put-v128! out 12 color)
      (put-f32! out 28 px1) (put-f32! out 32 py1) (put-f32! out 36 z) (put-v128! out 40 color)
      (put-f32! out 56 px2) (put-f32! out 60 py2) (put-f32! out 64 z) (put-v128! out 68 color)
      (put-u32! st slot (+ cnt 3))
      (return 0))))

;; Append a quad as two triangles that share its first and third corners.
(def- ag_push_quad ((st (slice u8 mut)) (verts (slice u8 mut)) (kind i64)
                    (x0 f32) (y0 f32) (x1 f32) (y1 f32) (x2 f32) (y2 f32) (x3 f32) (y3 f32)) -> i64
  (call-leaf ag_push_tri st verts kind 0 x0 y0 x1 y1 x2 y2)
  (return (call-leaf ag_push_tri st verts kind 0 x0 y0 x2 y2 x3 y3)))

;; Append a line of the given width as a quad. Lines shorter than 0.001 pixels are dropped.
(def- ag_push_line ((st (slice u8 mut)) (verts (slice u8 mut)) (kind i64)
                    (x0 f32) (y0 f32) (x1 f32) (y1 f32) (width f32)) -> i64
  (let* ((dx f32 (f32- x1 x0)) (dy f32 (f32- y1 y0))
         (ex f64 (f32->f64 dx)) (ey f64 (f32->f64 dy))
         (len f32 (f64->f32 (f64-sqrt (f64+ (f64* ex ex) (f64* ey ey)))))
         (half f32 (f32* width 0.5)))
    (if (or (= (call-leaf ag_finite2 len width) 0) (= (f32-lt len 0.001) 1)) (return 0))
    (let ((nx f32 (f32* (f32/ (f32-neg dy) len) half)) (ny f32 (f32* (f32/ dx len) half)))
      (return (call-leaf ag_push_quad st verts kind (f32- x0 nx) (f32- y0 ny) (f32- x1 nx) (f32- y1 ny)
                         (f32+ x1 nx) (f32+ y1 ny) (f32+ x0 nx) (f32+ y0 ny))))))

;; Append a disc as a fan of segs triangles. The step uses the f32 pi below the true one.
(def- ag_push_disc ((st (slice u8 mut)) (verts (slice u8 mut)) (kind i64) (segs i64)
                    (cx f32) (cy f32) (r f32)) -> i64
  (let ((step f32 (f32/ 6.283185005187988 (i64->f32 segs)))
        (px f32 (f32+ cx r)) (py f32 cy) (k i64 1))
    (while (<= k segs)
      (let* ((a f32 (f32* (i64->f32 k) step))
             (qx f32 (f32+ cx (f32* (call-leaf ag_sin a 1) r)))
             (qy f32 (f32+ cy (f32* (call-leaf ag_sin a 0) r))))
        (call-leaf ag_push_tri st verts kind 0 cx cy px py qx qy)
        (set! px qx) (set! py qy)
        (set! k (+ k 1))))
    (return 0)))

;; Fill the backdrop with eight bands between two colors.
(def- ag_push_backdrop ((st (slice u8 mut)) (verts (slice u8 mut)) (top i64) (bottom i64)) -> i64
  (let ((fw f32 (load-f32 st (offsetof ag_apple_frame fw))) (fh f32 (load-f32 st (offsetof ag_apple_frame fh))) (k i64 0))
    (put-f32! st (offsetof ag_apple_frame a) 1.0)
    (while (< k 8)
      (let* ((f0 f32 (f32/ (i64->f32 k) 8.0)) (f1 f32 (f32/ (i64->f32 (+ k 1)) 8.0))
             (mid f32 (f32* (f32+ f0 f1) 0.5)) (y0 f32 (f32* f0 fh)) (y1 f32 (f32* f1 fh)) (c i64 0))
        (while (< c 3)
          (let* ((sh i64 (- 24 (* c 8))) (from f32 (call-leaf ag_channel top sh)))
            (put-f32! st (+ (offsetof ag_apple_frame r) (* c 4))
                      (f32+ from (f32* (f32- (call-leaf ag_channel bottom sh) from) mid)))
            (set! c (+ c 1))))
        (call-leaf ag_push_quad st verts 0 0.0 y0 fw y0 fw y1 0.0 y1)
        (set! k (+ k 1))))
    (return 0)))

;; One step of the 32-bit xorshift generator that places the stars.
(def- ag_xorshift ((s0 i64)) -> i64
  (let* ((s1 i64 (bit-xor s0 (bit-and (shl s0 13) 4294967295)))
         (s2 i64 (bit-xor s1 (shr s1 17))))
    (return (bit-xor s2 (bit-and (shl s2 5) 4294967295)))))

;; Scatter n small additive squares. They scroll by drift, faster for the near ones, and wrap at the bottom.
(def- ag_push_stars ((st (slice u8 mut)) (verts (slice u8 mut)) (seed i64) (n i64) (drift f32) (parallax f32)) -> i64
  (let ((fw f32 (load-f32 st (offsetof ag_apple_frame fw))) (fh f32 (load-f32 st (offsetof ag_apple_frame fh)))
        (s i64 (if (= seed 0) 324508639 seed)) (k i64 0))
    (put-f32! st (offsetof ag_apple_frame r) 0.75)
    (put-f32! st (offsetof ag_apple_frame g) 0.95)
    (put-f32! st (offsetof ag_apple_frame b) 1.0)
    (put-f32! st (offsetof ag_apple_frame a) 0.55)
    (while (< k n)
      (set! s (call-leaf ag_xorshift s))
      (let ((x f32 (f32* (f32/ (i64->f32 (bit-and s 65535)) 65536.0) fw)))
        (set! s (call-leaf ag_xorshift s))
        (let* ((depth f32 (f32+ 0.35 (f32* (f32/ (i64->f32 (bit-and s 255)) 255.0) 0.95)))
               (y0 f32 (f32+ (f32* (f32/ (i64->f32 (bit-and (shr s 8) 65535)) 65536.0) fh)
                             (f32* (f32* drift depth) parallax))))
          (if (= (call-leaf ag_finite2 y0 0.0) 1)
            (let* ((y1 f32 (call-leaf ag_fmod y0 fh)) (y f32 (if (= (f32-lt y1 0.0) 1) (f32+ y1 fh) y1)))
              (call-leaf ag_push_quad st verts 2 x y (f32+ x 1.8) y (f32+ x 1.8) (f32+ y 1.8) x (f32+ y 1.8))))))
      (set! k (+ k 1)))
    (return 0)))

;; Append a point light as two soft discs. The largest light of the frame also lights the opaque pass.
(def- ag_push_light ((st (slice u8 mut)) (verts (slice u8 mut)) (rgba i64) (cx f32) (cy f32) (radius f32)) -> i64
  (if (or (= (call-leaf ag_finite2 cx cy) 0) (= (call-leaf ag_finite2 radius radius) 0)) (return 0))
  (let ((r f32 (f32-max radius 2.0)) (lx f32 (call-leaf ag_ndc_x st cx)) (ly f32 (call-leaf ag_ndc_y st cy)))
    (call-leaf ag_set_color st rgba 0.28)
    (if (and (= (f32-gt r (load-f32 st (offsetof ag_apple_frame best_r))) 1) (= (call-leaf ag_finite2 lx ly) 1))
      (progn
        (put-f32! st (offsetof ag_apple_frame best_r) r)
        (put-f32! st (offsetof ag_apple_frame lx) lx)
        (put-f32! st (offsetof ag_apple_frame ly) ly)
        (slice-memmove! st (offsetof ag_apple_frame lr) st (offsetof ag_apple_frame r) 12)
        (put-f32! st (offsetof ag_apple_frame lit) 1.0)))
    (call-leaf ag_push_disc st verts 2 18 cx cy r)
    (call-leaf ag_set_color st rgba 0.45)
    (return (call-leaf ag_push_disc st verts 2 16 cx cy (f32* r 0.52)))))

;; Append the geometry of one checked command record at off. Commands without geometry do nothing.
(def- ag_push_cmd ((dl (slice u8)) (st (slice u8 mut)) (verts (slice u8 mut)) (off i64)) -> i64
  (let* ((hdr i64 (load-u32 dl off)) (op i64 (bit-and hdr 255)) (b i64 (shr hdr 16))
         (glow i64 (bit-and (shr hdr 8) 1)) (kind i64 (+ 1 glow))
         (p1 f32 (load-f32 dl (+ off 4))) (p2 f32 (load-f32 dl (+ off 8)))
         (p3 f32 (load-f32 dl (+ off 12))) (p4 f32 (load-f32 dl (+ off 16))))
    (cond
      ((= op 2)
       (call-leaf ag_set_color st (load-u32 dl (+ off 20)) 1.0)
       (call-leaf ag_push_quad st verts kind p1 p2 (f32+ p1 p3) p2 (f32+ p1 p3) (f32+ p2 p4) p1 (f32+ p2 p4)))
      ((= op 3)
       (let ((r f32 (f32-max p3 1.0)) (rgba i64 (load-u32 dl (+ off 16))))
         (if (= glow 1)
           (progn (call-leaf ag_set_color st rgba 0.24) (call-leaf ag_push_disc st verts 2 14 p1 p2 (f32* r 2.2))))
         (call-leaf ag_set_color st rgba 1.0)
         (call-leaf ag_push_disc st verts kind 14 p1 p2 r)))
      ((= op 4)
       (let ((width f32 (f32-max (load-f32 dl (+ off 20)) 1.0)) (rgba i64 (load-u32 dl (+ off 24))))
         (if (= glow 1)
           (progn (call-leaf ag_set_color st rgba 0.26) (call-leaf ag_push_line st verts 2 p1 p2 p3 p4 (f32* width 2.6))))
         (call-leaf ag_set_color st rgba 1.0)
         (call-leaf ag_push_line st verts kind p1 p2 p3 p4 width)))
      ((= op 5)
       (call-leaf ag_set_color st (load-u32 dl (+ off 28)) 1.0)
       (call-leaf ag_push_tri st verts kind b p1 p2 p3 p4 (load-f32 dl (+ off 20)) (load-f32 dl (+ off 24)))
       (field-put! ag_apple_frame tris st 0 (+ (field-get ag_apple_frame tris st 0) 1)))
      ((= op 7)
       (if (= (call-leaf ag_finite2 p2 p3) 1)
         (call-leaf ag_push_stars st verts (load-u32 dl (+ off 4)) (if (> b 120) 120 b) p2 p3)))
      ((= op 8)
       (call-leaf ag_push_light st verts (load-u32 dl (+ off 20)) p1 p2 p4)))
    (return 0)))

;; Parse a display list into the frame record and the four vertex streams of 49152 vertices each. Returns 0, or a
;; negative code of the shared header check. A malformed or cut command ends the frame, and what came before it stays.
(def ag_apple_parse ((dl (slice u8)) (st (slice u8 mut)) (verts (slice u8 mut))) -> i64
  (if (or (< (len st) (sizeof ag_apple_frame)) (< (len verts) 5505024)) (return -1))
  (slice-memset! st 0 0 (sizeof ag_apple_frame))
  (slice-sub meta st (offsetof ag_apple_frame r) 16)
  (let ((rc i64 (call-leaf ag_agdl_validate_hdr dl meta)))
    (if (< rc 0) (return rc)))
  (let ((cmds i64 (load-u32 meta 0)) (total i64 (load-u32 meta 4)) (off i64 40) (i i64 0)
        (top i64 0) (bottom i64 0) (sky i64 0))
    (put-f32! st (offsetof ag_apple_frame fw) (i64->f32 (load-u32 meta 8)))
    (put-f32! st (offsetof ag_apple_frame fh) (i64->f32 (load-u32 meta 12)))
    (put-f32! st (offsetof ag_apple_frame clear_r) 0.03)
    (put-f32! st (offsetof ag_apple_frame clear_g) 0.05)
    (put-f32! st (offsetof ag_apple_frame clear_b) 0.12)
    (while (and (< i cmds) (<= (+ off 4) total))
      (let* ((hdr i64 (load-u32 dl off)) (op i64 (bit-and hdr 255)) (cue i64 (bit-and (shr hdr 8) 255))
             (size i64 (call-leaf ag_agdl_cmd_bytes hdr)))
        (if (or (= size 0) (> (+ off size) total)) (break))
        (cond
          ((= op 12)
           (set! top (load-u32 dl (+ off 4)))
           (set! bottom (load-u32 dl (+ off 8)))
           (set! sky 1))
          ((= op 1)
           (let ((rgba i64 (load-u32 dl (+ off 4))))
             (put-f32! st (offsetof ag_apple_frame clear_r) (call-leaf ag_channel rgba 24))
             (put-f32! st (offsetof ag_apple_frame clear_g) (call-leaf ag_channel rgba 16))
             (put-f32! st (offsetof ag_apple_frame clear_b) (call-leaf ag_channel rgba 8))
             (if (= sky 1) (call-leaf ag_push_backdrop st verts top bottom))))
          ((= op 10) (if (> cue 0) (field-put! ag_apple_frame sfx st 0 cue)))
          ((>= size 20) (call-leaf ag_push_cmd dl st verts off)))
        (set! off (+ off size))
        (set! i (+ i 1))))
    (return 0)))

;; The synth voice. The main thread posts the pitch of a sound to cue as f32 bits, and 0 means none. Only the
;; audio thread touches the rest, so neither side takes a lock.
(struct-layout ag_apple_voice (cue u32) (freq f32) (env f32) (phase f32))

;; Post a sound to the voice. A sound that the audio thread has not yet taken is replaced. Returns 1, 0 for sound 0,
;; or -1 for a short voice.
(def ag_apple_voice_trigger ((voice (slice u8 mut)) (sfx i64)) -> i64
  (if (< (len voice) (sizeof ag_apple_voice)) (return -1))
  (if (<= sfx 0) (return 0))
  (atomic-store-u32! voice 0 (f32->bits (i64->f32 (+ 220 (* (if (> sfx 32) 32 sfx) 95)))) :release)
  (return 1))

;; Byte size of the AudioBufferList abl, or 0 when its buffers don't fit or one of them interleaves channels. The list
;; is a u32 count and 4 bytes of padding, then 16 for each AudioBuffer: the number of its channels, its byte size at 4
;; and its address at 8. Only as many buffers as the count says are valid, however long abl is.
(def- ag_abl_bytes ((abl (slice u8))) -> i64
  (if (< (len abl) 8) (return 0))
  (let ((need i64 (+ 8 (* (load-u32 abl 0) 16))) (b i64 8))
    (if (< (len abl) need) (return 0))
    (while (< b need)
      (if (!= (load-u32 abl b) 1) (return 0))
      (set! b (+ b 16)))
    (return need)))

;; Sample memory and length in samples of the AudioBuffer at b. A channel without memory has length 0.
(def- ag_samples ((abl (slice u8)) (b i64)) -> (values (ptr f32 mut) i64)
  (let ((addr i64 (load-u64 abl (+ b 8))))
    (return (values addr (if (= addr 0) 0 (shr (load-u32 abl (+ b 4)) 2))))))

;; Write sample i to each channel that is long enough.
(def- ag_put_sample ((abl (slice u8)) (i i64) (s f32)) -> i64
  (let ((b i64 8))
    (while (<= (+ b 16) (len abl))
      (let-mv ((p (ptr f32 mut)) (n i64)) (call-leaf ag_samples abl b)
        (if (< i n) (ptr-put-f32! p i s)))
      (set! b (+ b 16)))
    (return 0)))

;; Write frames zero samples to each channel, or as many as it holds.
(def- ag_put_silence ((abl (slice u8)) (frames i64)) -> i64
  (let ((b i64 8))
    (while (<= (+ b 16) (len abl))
      (let-mv ((p (ptr f32 mut)) (n i64)) (call-leaf ag_samples abl b)
        (let ((end i64 (if (< n frames) n frames)) (i i64 0))
          (while (< i end) (ptr-put-f32! p i 0.0) (set! i (+ i 1)))))
      (set! b (+ b 16)))
    (return 0)))

;; Render frames f32 samples of the decaying FM tone, or silence, to every channel of the AudioBufferList abl. The
;; voice advances by all frames even when the channels are shorter. Returns 1 for sound, 0 for silence, or -1 for a
;; short voice or a list that ag_abl_bytes refuses. Then nothing changes, and a posted sound stays for the next block.
(def ag_apple_voice_render ((voice (slice u8 mut)) (abl (slice u8)) (frames i64) (rate f32)) -> i64
  (let ((need i64 (call-leaf ag_abl_bytes abl)))
    (if (or (< (len voice) (sizeof ag_apple_voice)) (= need 0)) (return -1))
    (slice-sub bufs abl 0 need)
    (let* ((cue i64 (atomic-xchg-u32! voice 0 0 :acquire)) (i i64 0))
      (if (!= cue 0)
        (progn
          (put-u32! voice (offsetof ag_apple_voice freq) cue)
          (put-f32! voice (offsetof ag_apple_voice env) 0.7)))
      (let ((env f32 (load-f32 voice (offsetof ag_apple_voice env)))
            (phase f32 (load-f32 voice (offsetof ag_apple_voice phase)))
            (step f32 (f32* (load-f32 voice (offsetof ag_apple_voice freq)) (f32/ 6.283185005187988 (f32-max rate 8000.0)))))
        (if (= (f32-le env 0.001) 1)
          (return (call-leaf ag_put_silence bufs frames)))
        (while (< i frames)
          (set! phase (f32+ phase step))
          (if (= (f32-ge phase 6.283185005187988) 1) (set! phase (f32- phase 6.283185005187988)))
          (let ((mod f32 (f32* 0.45 (call-leaf ag_sin (f32* phase 2.0) 0))))
            (call-leaf ag_put_sample bufs i (f32* (f32* (call-leaf ag_sin (f32+ phase mod) 0) env) 0.18)))
          (set! env (f32* env 0.9992))
          (set! i (+ i 1)))
        (put-f32! voice (offsetof ag_apple_voice env) env)
        (put-f32! voice (offsetof ag_apple_voice phase) phase)
        (return 1)))))

;; Write the 64-byte AGIN input of one tick. A finger steers and fires; without one the demo sweeps by itself.
(def ag_apple_input ((agin (slice u8 mut)) (tick i64) (down i64) (vw i64) (vh i64) (x f32) (y f32)) -> i64
  (if (< (len agin) 64) (return -1))
  (slice-memset! agin 0 0 64)
  (put-u32! agin 0 1313425217)
  (put-u32! agin 4 1)
  (put-u32! agin
    8
    (cond
      ((!= down 0) 16)
      ((< (urem tick 90) 45) 8)
      (t 4)))
  (put-u32! agin 12 (if (= (urem tick 18) 0) 16 0))
  (put-f32! agin 16 (if (!= down 0) x (f32+ 195.0 (f32* (call-leaf ag_sin (f32* (i64->f32 tick) 0.05) 0) 90.0))))
  (put-f32! agin 20 y)
  (put-u32! agin 24 (if (!= down 0) 1 0))
  (put-u32! agin 28 vw)
  (put-u32! agin 32 vh)
  (put-u32! agin 36 65536)
  (return 64))

;; Tuning values of the live override, in hundredths.
(const-table ag_apple_tuning (array u16 16)
  (3000 54 21500 115 380 500 110 160 210 200 120 180 420 220 135 150))

;; Write the 528-byte AGOV override frame with the tuning values.
(def ag_apple_override ((agov (slice u8 mut)) (gen i64)) -> i64
  (if (< (len agov) 528) (return -1))
  (slice-memset! agov 0 0 528)
  (put-u32! agov 0 1448036161)
  (put-u32! agov 4 65537)
  (put-u32! agov 8 gen)
  (let ((i i64 0))
    (while (< i 16)
      (put-f64! agov (+ 16 (* i 8)) (f64/ (i64->f64 (table-ref ag_apple_tuning i)) 100.0))
      (set! i (+ i 1))))
  (return 528))
