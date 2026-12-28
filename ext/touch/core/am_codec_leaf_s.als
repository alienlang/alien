;;; AlienTouch AMEV v1 record decoding and admission, and the byte grammars shared by native widgets.

;; Share one byte loop for IDs (0), routes (1) and finding a byte (2, as its index plus one); mode values are pinned in C.
(def am_codec_s_scan ((s (slice u8)) (limit i64) (mode i64)) -> i64
  (if (or (slice-null? s) (u> mode 2)) (return 0))
  (let ((i i64 0) (prev i64 0) (c i64 0))
    (if (!= mode 2)
      (progn
        (if (or (<= (len s) 0) (> (len s) limit)) (return 0))
        (if (= mode 1)
          (progn
            (if (!= (at s 0) 47) (return 0))
            ;; The first slash cannot be followed by another slash.
            (set! c 47)
            (set! i 1)))))
    (while (< i (len s))
      (set! prev c)
      (set! c (at s i))
      (if (= mode 2)
        (if (= c limit) (return (+ i 1)))
        (if (not (or (u<= (- c 97) 25) (u<= (- c 48) 9) (= c 95) (= c 45)
                     (if (= mode 0) (= c 46)
                       (or (u<= (- c 65) 25) (and (= c 47) (!= prev 47)))))) (return 0)))
      (set! i (+ i 1)))
    ;; Only the root route may end in a slash.
    (return (if (or (= mode 2) (and (= c 47) (!= i 1))) 0 1))))

;; Decode the scalar fields of one AMEV v1 record. Return -1 if the text
;; span was not read, or its length plus 65536 if later admission fails. C
;; publishes the native text pointer after the span check and checks UTF-8 first.
(def am_codec_s_event ((w (slice u8)) (r (slice u8 mut)) (profile i64)) -> i64
  (if (or (slice-null? w) (slice-null? r) (< (len w) 44) (< (len r) 64)) (return -1))
  (let* ((kind i64 (at w 0)) (n i64 (load-u16 w 2)) (node i64 (load-u32 w 4)) (a i64 (load-u64 w 16))
         (bc i64 (load-u64 w 24)) (de i64 (load-u64 w 32)) (aux i64 (load-u32 w 40)) (mask i64 (shl 1 kind)))
    (put! r 0 kind)
    (if (!= (at w 1) 0) (return -1))
    (put-u16! r 2 n)
    (put-u32! r 4 node)
    ;; The wire and AmEvRec agree from handler_id to arg4. The unsigned copies of arg3 and arg4 are adjacent too.
    (put-u64! r 8 (load-u64 w 8))
    (put-u64! r 16 a)
    (put-u64! r 24 bc)
    (put-u64! r 32 de)
    (put-u32! r 40 (bit-and bc 4294967295))
    (put-u64! r 44 de)
    (put-u32! r 52 aux)
    (if (< (- (len w) n) 44) (return -1))
    ;; Legacy admits kinds 1 to 9, Wave 3 adds 11 to 14 and UI adds 15 to 19. Four of them carry text.
    (if (or (u> (- kind 1) (+ (* profile 5) 8)) (= kind 10) (!= (sar (shl a 5) 5) a)
            (and (= (bit-and mask 0x44210) 0) (!= n 0))) (return 65536))
    (let ((handler i64 (load-u32 w 8)) (b i64 (sar (shl bc 32) 32)) (c i64 (sar bc 32)) (e i64 (shr de 32)))
      ;; Legacy permits arbitrary targets and arguments for LONG_PRESS, NAV_POP, TIMER and EFFECT_RESULT.
      (if (and (= profile 0) (!= (bit-and mask 0x388) 0)) (set! mask 0))
      (if (or
          ;; Only VIEWPORT, SCROLL and INSETS use aux_seq.
          (and (= (bit-and mask 0x2042) 0) (!= aux 0))
          ;; VIEWPORT, NAV_POP, TIMER, EFFECT_RESULT, INSETS, DEEP_LINK and LIFECYCLE are global.
          (and (!= (bit-and mask 0x86382) 0) (!= (bit-or node handler) 0))
          ;; LONG_PRESS, SWIPE, REFRESH, PINCH, PAN, DOUBLE_TAP and NATIVE_EVENT are bound.
          (and (!= (bit-and mask 0x79808) 0) (or (= node 0) (= handler 0)))
          ;; SWIPE, PAN and DOUBLE_TAP use a signed 30-bit q4 horizontal coordinate.
          (and (!= (bit-and mask 0x30800) 0) (!= (shr (+ a 536870912) 30) 0))
          ;; SCROLL, SWIPE, PINCH, PAN and DOUBLE_TAP use a signed q4 vertical coordinate.
          (and (!= (bit-and mask 0x38840) 0) (!= (shr (+ c 536870912) 30) 0))
          (and (!= (bit-and mask 0x2002) 0)
               (or (u> (- aux 1) 4294967038)
                   (!= (shr (bit-or (bit-or b c) (bit-or (load-u32 w 32) e)) 29) 0)))
          ;; LONG_PRESS, NAV_POP, REFRESH, INSETS, DEEP_LINK and DOUBLE_TAP to LIFECYCLE reserve arg4.
          (and (!= (bit-and mask 0xe7088) 0) (!= e 0))
          (and (!= (bit-and mask 0x18000) 0) (u> e 3))
          ;; LONG_PRESS, NAV_POP, INSETS and DEEP_LINK reserve arg0.
          (and (!= (bit-and mask 0x6088) 0) (!= a 0))
          ;; LONG_PRESS, REFRESH, DEEP_LINK, DOUBLE_TAP and LIFECYCLE reserve arg1.
          (and (!= (bit-and mask 0xa5008) 0) (!= b 0))
          ;; LONG_PRESS, NAV_POP, REFRESH, DEEP_LINK and LIFECYCLE reserve arg2.
          (and (!= (bit-and mask 0x85088) 0) (!= c 0))
          (and (= kind 1) (u> (- a 16) 112))
          (and (= kind 6) (or (u> a 1099511627776) (< b 0)))
          ;; TOGGLE, NAV_POP, REFRESH, PINCH, NATIVE_EVENT and LIFECYCLE have rules of their own.
          (and (!= (bit-and mask 0xc90a0) 0)
               (or (and (= kind 5) (u> b 1))
                   (and (= kind 15) (or (u> (- a 16) 4080) (!= (shr (+ b 536870912) 30) 0)))
                   (and (= kind 7) (u> b 7))
                   (and (= kind 12) (u> (- a 1024) 536869887))
                   (and (= kind 19) (u> a 4))
                   (and (= kind 18) (or (!= (shr (+ a 2147483648) 32) 0) (> n 4096))))))
        (return (+ n 65536)))
      (if (= kind 11)
        ;; The requested axis must have the right sign and dominate the other by 2:1.
        (let* ((axis i64 (if (<= b 2) a c)) (twice i64 (shl (- (+ a c) axis) 1)))
          (if (= (bit-and b 1) 1) (set! axis (- 0 axis)))
          (if (or (u> (- b 1) 3) (u> (- e 1) 499) (< axis 768) (< axis twice) (< (+ axis twice) 0))
            (return (+ n 65536)))))
      (return n))))

;; Validate one complete RFC 3629 scalar at a time, including embedded NUL.
;; The caller checks the range. Boundary overrides apply only to the first continuation byte.
(def- utf8-range ((s (slice u8)) (start i64) (n i64)) -> i64
  (let ((i i64 start) (extra i64 0) (lower i64 128) (upper i64 192))
    (while (< i n)
      ;; Skip full ASCII words only between scalars, and never past n (which can be less than len).
      (if (= extra 0)
        (while (and (<= i (- n 8)) (= (bit-and (load-u64 s i) 0x8080808080808080) 0))
          (set! i (+ i 8))))
      (if (= i n) (break))
      (let ((c i64 (at-unchecked s i)))
        (set! i (+ i 1))
        (if (!= extra 0)
          (progn
            (if (or (< c lower) (>= c upper)) (return 0))
            (set! extra (- extra 1))
            (set! lower 128)
            (set! upper 192))
          (if (>= c 128)
            (progn
              (if (u> (- c 194) 50) (return 0))
              (set! extra (+ 1 (+ (if (>= c 224) 1 0) (if (>= c 240) 1 0))))
              (set! lower (+ 128 (+ (if (= c 224) 32 0) (if (= c 240) 16 0))))
              (set! upper (- 192 (+ (if (= c 237) 32 0) (if (= c 244) 48 0)))))))))
    (return (if (= extra 0) 1 0))))

;; Reject a negative C ABI length before validating an entire slice.
(def am_codec_s_utf8 ((s (slice u8))) -> i64
  (if (or (< (len s) 0) (and (> (len s) 0) (slice-null? s))) (return 0))
  (return (call-leaf utf8-range s 0 (len s))))

;; Validate the AMST wire prefix, publishing its claimed hash before the length check.
(def am_codec_s_snapshot ((s (slice u8)) (hash (ptr u64 mut))) -> i64
  (if (or (slice-null? s) (u> (- (len s) 20) 4194284) (!= (load-u64 s 0) 0x0000000154534d41)) (return -1))
  (ptr-put-u64! hash 0 (load-u64 s 8))
  (let ((n i64 (load-u32 s 16)))
    (return (if (> n (- (len s) 20)) -1 n))))

;; Scan one AMST value prefix. `expected` is a direct schema tag (including REF=8),
;; or -1 for generic decoding. The caller owns names/children and materializes values.
;; Commit the cursor only on success; a wrong tag or short fixed prefix in a direct
;; decode is a schema mismatch, whereas a malformed payload is not.
(def am_codec_s_value ((s (slice u8)) (pos i64) (expected i64) (result (ptr i64 mut))) -> i64
  (if (or (slice-null? s) (< (len s) 0) (u>= pos (len s))) (return -1))
  (let* ((tag i64 (at s pos)) (p i64 (+ pos 1)) (v i64 0)
         (mismatch i64 (if (< expected 0) -1 -10))
         (need i64 (cond ((= tag 1) 1) ((= tag 2) 8) ((u<= (- tag 3) 2) 4) (t 0))))
    (if (> tag 7) (return mismatch))
    (if (and (>= expected 0) (!= tag expected) (not (and (= expected 8) (>= tag 6)))) (return -10))
    (if (> need (- (len s) p)) (return mismatch))
    (cond
      ((= tag 1)
       (set! v (at s p))
       (if (> v 1) (return -1)))
      ((= tag 2)
       (set! v (load-u64 s p))
       (if (!= (sar (shl v 5) 5) v) (return -1)))
      ((!= need 0) (set! v (load-u32 s p))))
    (set! p (+ p need))
    (cond
      ((= tag 3)
       (if (> v (- (len s) p)) (return -1))
       (if (= (call-leaf utf8-range s p (+ p v)) 0) (return -24)))
      ((or (= tag 4) (= tag 5))
       (if (> v 100000) (return -9))
       (if (> v (- (len s) p)) (return -1))))
    (ptr-put-i64! result 0 (if (= tag 3) (+ p v) p))
    (ptr-put-i64! result 1 v)
    (return tag)))

;; SHA-256 round constants, FIPS 180-4 section 4.2.2.
(const-table sha256-k (array u32 64)
  (0x428a2f98 0x71374491 0xb5c0fbcf 0xe9b5dba5 0x3956c25b 0x59f111f1 0x923f82a4 0xab1c5ed5
   0xd807aa98 0x12835b01 0x243185be 0x550c7dc3 0x72be5d74 0x80deb1fe 0x9bdc06a7 0xc19bf174
   0xe49b69c1 0xefbe4786 0x0fc19dc6 0x240ca1cc 0x2de92c6f 0x4a7484aa 0x5cb0a9dc 0x76f988da
   0x983e5152 0xa831c66d 0xb00327c8 0xbf597fc7 0xc6e00bf3 0xd5a79147 0x06ca6351 0x14292967
   0x27b70a85 0x2e1b2138 0x4d2c6dfc 0x53380d13 0x650a7354 0x766a0abb 0x81c2c92e 0x92722c85
   0xa2bfe8a1 0xa81a664b 0xc24b8b70 0xc76c51a3 0xd192e819 0xd6990624 0xf40e3585 0x106aa070
   0x19a4c116 0x1e376c08 0x2748774c 0x34b0bcb5 0x391c0cb3 0x4ed8aa4a 0x5b9cca4f 0x682e6ff3
   0x748f82ee 0x78a5636f 0x84c87814 0x8cc70208 0x90befffa 0xa4506ceb 0xbef9a3f7 0xc67178f2))

;; Swap pairs of 32-bit words without reversing their order. Shared by the
;; block loader and digest writer to keep the Wasm byte-swap sequence small.
(def- sha-swap-words ((dst (slice u8 mut)) (src (slice u8)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((v i64 (bswap64 (load-u64 src i))))
        (put-u64! dst i (bit-or (shl v 32) (shr v 32))))
      (set! i (+ i 8))))
  (return 0))

;; Compress a block. Replicating each word lets a constant right shift compute
;; a 32-bit rotate in its low half. The stores and state updates discard the high half.
(def- sha-block ((work (slice u8 mut)) (blk (slice u8))) -> i64
  (slice-sub w work 0 256)
  (slice-sub st work 256 32)
  (call-leaf sha-swap-words w blk 64)
  (let ((i i64 64) (y i64 (load-u32 w 56)) (prev i64 (load-u32 w 60)))
    (while (< i 256)
      ;; The oldest two words are adjacent; retain the newest two in registers.
      (let* ((pair i64 (load-u64 w (- i 64))) (x i64 (shr pair 32))
             (xx i64 (bit-or x (shl x 32))) (yy i64 (bit-or y (shl y 32)))
             (s0 i64 (bit-xor (bit-xor (shr xx 7) (shr xx 18)) (shr x 3)))
             (s1 i64 (bit-xor (bit-xor (shr yy 17) (shr yy 19)) (shr y 10)))
             (v i64 (bit-and (+ (+ pair s0) (+ (load-u32 w (- i 28)) s1)) 4294967295)))
        (put-u32! w i v)
        (set! y prev)
        (set! prev v))
      (set! i (+ i 4)))
    (set! i 0)
    (let ((a i64 (load-u32 st 0)) (b i64 (load-u32 st 4)) (c i64 (load-u32 st 8)) (d i64 (load-u32 st 12))
          (e i64 (load-u32 st 16)) (f i64 (load-u32 st 20)) (g i64 (load-u32 st 24)) (h i64 (load-u32 st 28)))
      (while (< i 64)
        (let* ((ee i64 (bit-or e (shl e 32)))
               (s1 i64 (bit-xor (bit-xor (shr ee 6) (shr ee 11)) (shr ee 25)))
               (ch i64 (bit-xor g (bit-and e (bit-xor f g))))
               (t1 i64 (+ (+ (+ h s1) ch) (+ (table-ref sha256-k i) (load-u32 w (* i 4)))))
               (aa i64 (bit-or a (shl a 32)))
               (s0 i64 (bit-xor (bit-xor (shr aa 2) (shr aa 13)) (shr aa 22)))
               (maj i64 (bit-or (bit-and a b) (bit-and c (bit-or a b)))))
          (set! h g) (set! g f) (set! f e) (set! e (bit-and (+ d t1) 4294967295))
          (set! d c) (set! c b) (set! b a) (set! a (bit-and (+ (+ t1 s0) maj) 4294967295)))
        (set! i (+ i 1)))
      (put-u32! st 0 (bit-and (+ (load-u32 st 0) a) 4294967295))
      (put-u32! st 4 (bit-and (+ (load-u32 st 4) b) 4294967295))
      (put-u32! st 8 (bit-and (+ (load-u32 st 8) c) 4294967295))
      (put-u32! st 12 (bit-and (+ (load-u32 st 12) d) 4294967295))
      (put-u32! st 16 (bit-and (+ (load-u32 st 16) e) 4294967295))
      (put-u32! st 20 (bit-and (+ (load-u32 st 20) f) 4294967295))
      (put-u32! st 24 (bit-and (+ (load-u32 st 24) g) 4294967295))
      (put-u32! st 28 (bit-and (+ (load-u32 st 28) h) 4294967295))))
  (return 0))

;; Hash a message with an optional full-block prefix. The schedule and chaining
;; words share a 288-byte workspace; the final block occupies a separate slice.
(def am_codec_s_sha256 ((msg (slice u8)) (prefix (slice u8)) (out (slice u8 mut))
                        (work (slice u8 mut)) (tail (slice u8 mut))) -> i64
  (slice-sub st work 256 32)
  (put-u64! st 0 0xbb67ae856a09e667)
  (put-u64! st 8 0xa54ff53a3c6ef372)
  (put-u64! st 16 0x9b05688c510e527f)
  (put-u64! st 24 0x5be0cd191f83d9ab)
  (if (!= (len prefix) 0) (call-leaf sha-block work prefix))
  (let ((p i64 0) (n i64 (len msg)))
    (while (<= p (- n 64))
      (slice-sub block msg p 64)
      (call-leaf sha-block work block)
      (set! p (+ p 64)))
    (let ((rem i64 (- n p)) (i i64 0))
      (while (< i rem)
        (put! tail i (at msg (+ p i)))
        (set! i (+ i 1)))
      (put! tail i 128)
      (set! i (+ i 1))
      (if (>= rem 56)
        (progn
          (while (< i 64) (put! tail i 0) (set! i (+ i 1)))
          (call-leaf sha-block work tail)
          (set! i 0)))
      (while (< i 56) (put! tail i 0) (set! i (+ i 1)))
      (put-u64! tail 56 (bswap64 (shl (+ n (len prefix)) 3)))
      (call-leaf sha-block work tail)))
  (return (call-leaf sha-swap-words out st 32)))

;; An AMSD expression has at most 63 sequence prefixes and one primitive or named reference.
;; Return the next byte offset or AM_ERR_VERIFY. Every read follows a span check.
(def am_codec_s_sd_expr ((d (slice u8)) (start i64) (tc i64)) -> i64
  (let ((n i64 (len d)) (p i64 start))
    (if (or (slice-null? d) (u> n 65536) (u>= start n)) (return -22))
    (while (< p n)
      (let ((tag i64 (at-unchecked d p)))
        (set! p (+ p 1))
        (if (!= (bit-and tag 254) 4)
          (progn
            (if (<= tag 3) (return p))
            (if (and (= tag 8) (>= (- n p) 2)
                     (u< (bit-or (at-unchecked d p) (shl (at-unchecked d (+ p 1)) 8)) tc))
              (return (+ p 2)))
            (return -22))))
      (if (= (- p start) 64) (break)))
    (return -22)))

;; A little-endian u16 at an offset whose two-byte span the caller has checked.
(def- sd-u16 ((d (slice u8)) (pos i64)) -> i64
  (return (bit-or (at-unchecked d pos) (shl (at-unchecked d (+ pos 1)) 8))))

;; A wire name is a bounded u16 count and, in strict mode, valid nonempty UTF-8.
(def am_codec_s_name ((s (slice u8)) (pos i64) (strict i64)) -> i64
  (if (or (< (len s) 2) (u> pos (- (len s) 2))) (return -22))
  (let* ((p i64 (+ pos 2)) (n i64 (call-leaf sd-u16 s pos)))
    (if (> n (- (len s) p)) (return -22))
    (if (!= strict 0)
      (progn
        (if (u> (- n 1) 254) (return -22))
        (if (= (call-leaf utf8-range s p (+ p n)) 0) (return -22))))
    (return (+ p n))))

;; Walk an AMSD descriptor body after C checks the header and named type count.
;; A null index validates without recording offsets.
(def am_codec_s_schema ((d (slice u8)) (tc i64) (types (ptr u32 mut)) (strict i64)) -> i64
  (let ((n i64 (len d)) (p i64 2))
    (let ((i i64 0))
      (while (< i tc)
        (if (>= p n) (return -22))
        (if (not (ptr-null? types)) (ptr-put-u32! types i (bit-and p 65535)))
        (let ((kind i64 (at-unchecked d p)))
          (set! p (call-leaf am_codec_s_name d (+ p 1) strict))
          (if (or (< p 0) (> (+ p 2) n) (u> (- kind 6) 1)) (return -22))
          (let ((count i64 (call-leaf sd-u16 d p)) (j i64 0))
            (set! p (+ p 2))
            (if (and (!= strict 0) (or (> count 255) (and (= kind 7) (= count 0)))) (return -22))
            (while (< j count)
              (set! p (call-leaf am_codec_s_name d p strict))
              (if (< p 0) (return -22))
              (let ((fields i64 1))
                (if (= kind 7)
                  (progn
                    (if (> (+ p 2) n) (return -22))
                    (set! fields (call-leaf sd-u16 d p))
                    (set! p (+ p 2))
                    (if (and (!= strict 0) (> fields 255)) (return -22))))
                (while (> fields 0)
                  (set! p (call-leaf am_codec_s_sd_expr d p tc))
                  (if (< p 0) (return p))
                  (set! fields (- fields 1))))
              (set! j (+ j 1)))))
        (set! i (+ i 1)))
      (if (if (!= strict 0) (!= (call-leaf am_codec_s_sd_expr d p tc) n) (>= p n)) (return -22))
      (return p))))

;; Fields are delimited by complete type expressions in a validated descriptor.
(def- next-ctor ((d (slice u8)) (tc i64) (p i64) (fields i64)) -> i64
  (let ((i i64 fields) (q i64 p))
    (while (> i 0)
      (set! q (call-leaf am_codec_s_sd_expr d q tc))
      (if (< q 0) (return q))
      (set! i (- i 1)))
    (return q)))

;; Look up an ordinal in a validated descriptor without retaining the name matcher in AOT core.
;; Pack the field count above the name and field offsets.
(def am_codec_s_ctor_at ((d (slice u8)) (tc i64) (type_off i64) (index i64)) -> i64
  (let* ((p i64 (+ (+ type_off 3) (call-leaf sd-u16 d (+ type_off 1))))
         (count i64 (call-leaf sd-u16 d p)) (i i64 index))
    (if (u>= index count) (return -1))
    (set! p (+ p 2))
    (while (>= i 0)
      (let* ((noff i64 p) (end i64 (+ (+ p 2) (call-leaf sd-u16 d p)))
             (fields i64 (call-leaf sd-u16 d end)))
        (set! p (+ end 2))
        (if (= i 0) (return (bit-or p (bit-or (shl noff 16) (shl fields 40)))))
        (set! p (call-leaf next-ctor d tc p fields))
        (if (< p 0) (return -1))
        (set! i (- i 1))))
    (return -1)))

;; Find a wire name in a validated descriptor. Pack count and ordinal above the field offset.
(def am_codec_s_ctor ((d (slice u8)) (tc i64) (type_off i64) (name (slice u8))) -> i64
  (let* ((p i64 (+ (+ type_off 3) (call-leaf sd-u16 d (+ type_off 1))))
         (count i64 (call-leaf sd-u16 d p)) (i i64 0))
    (set! p (+ p 2))
    (while (< i count)
      (let* ((str-off i64 (+ p 2)) (n i64 (call-leaf sd-u16 d p)) (end i64 (+ str-off n))
             (fields i64 (call-leaf sd-u16 d end)))
        (set! p (+ end 2))
        (if (= n (len name))
          (let ((j i64 0))
            (while (< j n)
              (if (!= (at-unchecked d (+ str-off j)) (at-unchecked name j)) (break))
              (set! j (+ j 1)))
            (if (= j n) (return (bit-or p (bit-or (shl i 32) (shl fields 40)))))))
        (set! p (call-leaf next-ctor d tc p fields))
        (if (< p 0) (return -1)))
      (set! i (+ i 1)))
    (return -1)))
