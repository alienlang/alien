;;; Wire admission shared by the TouchKit controller, services and controls.

(struct-layout TkFlat (values0 (array u8 6171)) (n0 i64) (n1 i64) (n2 i64) (mask i64))
(extern-c tk_ws ((b (ptr u8)) (n i64) (i i64)) -> i64 "am_nsv_ws")
(extern-c tk_string ((b (ptr u8)) (n i64) (out (ptr u8 mut)) (cap i64) (io (ptr i64 mut))) -> i64 "am_nsv_string")

;; The high register bits of a narrow argument or result are not part of its value.
(def- tk-u32 ((x i64)) -> i64 (return (bit-and x 4294967295)))
(def- tk-i32 ((x i64)) -> i64 (return (sar (shl x 32) 32)))
(def- tk-bool ((x i64)) -> i64 (return (if (= (bit-and x 255) 0) 0 1)))

;; Interpret bytes only after the caller has checked the length of the input span.
(def- tk-byte ((p c-ptr) (i i64)) -> i64 (return (ptr-load-u8 (ptr-cast p (ptr u8)) i)))
(def- tk-bytes ((p c-ptr)) -> (ptr u8) (return (ptr-cast p (ptr u8))))
(def- tk-write-bytes ((p c-ptr)) -> (ptr u8 mut) (return (ptr-cast p (ptr u8 mut))))
(def- tk-flat-data ((p c-ptr)) -> (ptr TkFlat mut) (return (ptr-cast p (ptr TkFlat mut))))
(def- tk-flat-value ((r (ptr TkFlat)) (i i64)) -> i64 (return (+ (ptr-addr r) (* i 2057))))

;; Compare a length-delimited decoded field, including embedded NUL if there is one.
(def- tk-eq ((p i64) (n i64) (lit (slice u8))) -> i64
  (if (or (= p 0) (!= n (len lit))) (return 0))
  (let ((i i64 0))
    (while (< i n)
      (if (!= (call-leaf tk-byte p i) (at lit i)) (return 0))
      (set! i (+ i 1))))
  (return 1))

;; A vault caller wipes the entire destination on every exit. Keep the temporary key local
;; and wipe it even when a malformed request placed secret bytes in a key position.
(def- tk-flat-parse ((base i64) (n i64) (mode i64) (r (ptr TkFlat mut))) -> i64
  (if (or (= base 0) (<= n 0) (> n 8192) (ptr-null? r)) (return 0))
  (field-put! TkFlat mask r 0)
  (let* ((b (ptr u8) (call-leaf tk-bytes base)) (i i64 (tk_ws b n 0)) (mask i64 0) (ok i64 0))
    (if (or (>= i n) (!= (ptr-load-u8 b i) 123)) (return 0))
    (set! i (tk_ws b n (+ i 1)))
    (if (and (< i n) (= (ptr-load-u8 b i) 125)) (return (if (= (tk_ws b n (+ i 1)) n) 1 0)))
    (local-buf key 32)
    (alloca-fixed io (array i64 2)
      (while (< i n)
        (ptr-put-i64! io 0 i)
        (if (= (tk_string b n key 32 io) 0) (break))
        ;; A local stack address cannot escape as an integer. Identify the key in place.
        (let* ((kn i64 (ptr-load-i64 io 1))
               (slot i64 (cond
                 ((= mode 0) (cond ((and (= kn 2) (= (slice-memcmp key 0 (bytes "op") 0 2) 0)) 0)
                                   ((and (= kn 3) (= (slice-memcmp key 0 (bytes "key") 0 3) 0)) 1)
                                   ((and (= kn 3) (= (slice-memcmp key 0 (bytes "val") 0 3) 0)) 2) (t -1)))
                 ((and (= kn 5) (= (slice-memcmp key 0 (bytes "title") 0 5) 0)) 0)
                 ((and (= kn 4) (= (slice-memcmp key 0 (bytes "body") 0 4) 0)) 1)
                 ((and (= kn 7) (= (slice-memcmp key 0 (bytes "delay_s") 0 7) 0)) 2) (t -1))))
          (if (or (< slot 0) (!= (bit-and mask (shl 1 slot)) 0)) (break))
          (set! mask (bit-or mask (shl 1 slot)))
          (set! i (tk_ws b n (ptr-load-i64 io 0)))
          (if (or (>= i n) (!= (ptr-load-u8 b i) 58)) (break))
          (ptr-put-i64! io 0 (tk_ws b n (+ i 1)))
          (let ((dst (ptr u8 mut) (call-leaf tk-write-bytes (call-leaf tk-flat-value r slot))))
            (if (= (tk_string b n dst 2056 io) 0) (break))
            (let ((m i64 (ptr-load-i64 io 1)))
              (ptr-put-u8! dst m 0)
              (cond ((= slot 0) (field-put! TkFlat n0 r m))
                    ((= slot 1) (field-put! TkFlat n1 r m))
                    (t (field-put! TkFlat n2 r m)))))
          (set! i (tk_ws b n (ptr-load-i64 io 0)))
          (if (>= i n) (break))
          (let ((ch i64 (ptr-load-u8 b i)))
            (set! i (tk_ws b n (+ i 1)))
            (if (and (= ch 125) (= i n)) (progn (field-put! TkFlat mask r mask) (set! ok 1) (break)))
            (if (!= ch 44) (break))))))
    (secure-wipe! key)
    (return ok)))

;; Strict UTF-8, as NSString accepts it: no overlong form, no surrogate, nothing above U+10FFFF.
(def- tk-utf8-ok ((p i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((a i64 (call-leaf tk-byte p i)) (w i64 (cond ((< a 128) 0) ((u<= (- a 194) 29) 1) ((u<= (- a 224) 15) 2) ((u<= (- a 240) 4) 3) (t 9))))
        ;; 9 is a byte that starts no character, whatever comes behind it.
        (if (or (= w 9) (>= w (- n i))) (return 0))
        (if (> w 0)
          (let ((b i64 (call-leaf tk-byte p (+ i 1))) (j i64 1))
            (if (or (and (= a 224) (< b 160)) (and (= a 237) (> b 159)) (and (= a 240) (< b 144)) (and (= a 244) (> b 143))) (return 0))
            (while (<= j w)
              (if (!= (bit-and (call-leaf tk-byte p (+ i j)) 192) 128) (return 0))
              (set! j (+ j 1)))))
        (set! i (+ (+ i w) 1)))))
  (return 1))

;; Vault identifiers are intentionally narrower than general Objective-C strings.
(def- tk-key-byte ((c i64)) -> i64
  (return (if (or (u<= (- (bit-or c 32) 97) 25) (u<= (- c 48) 9) (= c 46) (= c 95) (= c 45)) 1 0)))

;; Return set / exists / delete as 1 / 2 / 3, or zero for invalid input.
(def- tk-vault-args ((p i64) (n i64) (r (ptr TkFlat mut))) -> i64
  (if (= (call-leaf tk-flat-parse p n 0 r) 0) (return 0))
  (let* ((mask i64 (field-get TkFlat mask r)) (len1 i64 (field-get TkFlat n1 r)) (i i64 0)
         (op i64 (call-leaf tk-flat-value r 0)) (key i64 (call-leaf tk-flat-value r 1)) (oplen i64 (field-get TkFlat n0 r)))
    (if (or (!= (bit-and mask 3) 3) (u> (- len1 1) 63)) (return 0))
    (while (< i len1)
      (if (= (call-leaf tk-key-byte (call-leaf tk-byte key i)) 0) (return 0))
      (set! i (+ i 1)))
    (if (= (bit-and mask 4) 0)
      (return (cond ((= (call-leaf tk-eq op oplen (bytes "exists")) 1) 2) ((= (call-leaf tk-eq op oplen (bytes "delete")) 1) 3) (t 0))))
    (return (if (and (u<= (- (field-get TkFlat n2 r) 1) 2047) (= (call-leaf tk-eq op oplen (bytes "set")) 1)) 1 0))))

;; Printable text, optionally with JSON-decoded multiline controls.
(def- tk-text-ok ((p i64) (n i64) (multi i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((c i64 (call-leaf tk-byte p i)))
        (if (or (= c 127) (and (< c 32) (not (and (= multi 1) (or (= c 9) (= c 10) (= c 13)))))) (return 0)))
      (set! i (+ i 1))))
  (return 1))

;; Bounded decimal digits only, -1 for an invalid number.
(def- tk-decimal ((p i64) (n i64)) -> i64
  (let ((i i64 0) (d i64 0))
    (while (< i n)
      (let ((b i64 (- (call-leaf tk-byte p i) 48)))
        (if (u> b 9) (return -1))
        (set! d (+ (* d 10) b)))
      (set! i (+ i 1)))
    (return d)))

;; Return a validated notification delay in seconds (including zero), or -1.
(def- tk-notify-args ((p i64) (n i64) (r (ptr TkFlat mut))) -> i64
  (if (= (call-leaf tk-flat-parse p n 1 r) 0) (return -1))
  (let ((m i64 (field-get TkFlat mask r)) (a i64 (field-get TkFlat n0 r)) (b i64 (field-get TkFlat n1 r)))
    (if (or (!= (bit-and m 3) 3) (u> (- a 1) 95) (u> (- b 1) 255)
            (= (call-leaf tk-text-ok (call-leaf tk-flat-value r 0) a 0) 0)
            (= (call-leaf tk-text-ok (call-leaf tk-flat-value r 1) b 1) 0)) (return -1))
    (if (= (bit-and m 4) 0) (return 0))
    (let ((k i64 (field-get TkFlat n2 r)) (d i64 (call-leaf tk-flat-value r 2)))
      (if (or (u> (- k 1) 4) (and (> k 1) (= (call-leaf tk-byte d 0) 48))) (return -1))
      (let ((x i64 (call-leaf tk-decimal d k))) (return (if (> x 86400) -1 x))))))

;; Split the envelope at the first LF, or answer 0. An empty name is 0 too. Names have a lowercase ASCII wire grammar.
(def- tk-native-split ((p i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (and (< i n) (<= i 64))
      (let ((c i64 (call-leaf tk-byte p i)))
        (if (= c 10) (break))
        (if (not (or (u<= (- c 97) 25) (u<= (- c 48) 9) (= c 46) (= c 95) (= c 45))) (return 0)))
      (set! i (+ i 1)))
    (if (or (> i 64) (>= i n) (> (- (- n i) 1) 8192)) (return 0))
    (let ((j i64 (+ i 1)))
      (while (< j n)
        (if (= (call-leaf tk-byte p j) 0) (return 0))
        (set! j (+ j 1))))
    (return i)))

;; Match the old timer wire: decimal milliseconds, ASCII space around it, at most a day.
(def- tk-timer-ms ((p i64) (n i64)) -> i64
  (let ((a i64 (tk_ws (call-leaf tk-bytes p) n 0)) (b i64 n))
    (while (> b a)
      (let ((c i64 (call-leaf tk-byte p (- b 1))))
        (if (not (or (= c 32) (= c 9) (= c 10) (= c 13))) (break)))
      (set! b (- b 1)))
    (if (u> (- (- b a) 1) 7) (return 0))
    (let ((v i64 (call-leaf tk-decimal (+ p a) (- b a))))
      (return (cond ((< v 0) 0) ((> v 86400000) 86400000) (t v))))))

;; Clamp at a UTF-8 code-point boundary rather than truncating continuation bytes.
(def- tk-detail-length ((p i64) (n i64)) -> i64
  (if (<= n 4096) (return n))
  (let ((i i64 4096))
    (while (and (> i 0) (= (bit-and (call-leaf tk-byte p i) 192) 128)) (set! i (- i 1)))
    (return i)))

;; Round to the nearest grid point, using the actual high endpoint as a candidate. Ties go up.
(def- tk-slider-snap ((v i64) (lo i64) (hi i64) (step i64)) -> i64
  (if (> lo hi) (return lo))
  (let ((c i64 (cond ((< v lo) lo) ((> v hi) hi) (t v))))
    (if (<= step 1) (return c))
    (let ((last i64 (- hi (urem (- hi lo) step))))
      (if (> c last) (return (if (u>= (- c last) (- hi c)) hi last)))
      (let ((r i64 (urem (- c lo) step)))
        (return (if (>= r (- step r)) (+ (- c r) step) (- c r)))))))
