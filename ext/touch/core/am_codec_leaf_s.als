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

;; SHA-256, FIPS 180-4. Alien-S has no 32-bit rotate, so a word to rotate is doubled: both halves of an i64 hold it.
;; Shifted right by r, the low half is the word rotated by r; shifted by 32 + r, it is the word shifted by r. All other
;; values only need a correct low half, since sums and bitwise operations never carry downwards. Memory holds the words
;; in pairs, the first one in the high half, as bswap64 delivers them.
;;
;; sha-msg and sha-block also run on a buffer in the frame of am_codec_s_digest, where --verify-ir must prove every
;; access. So each offset into work is a constant, or has a mask or an unsigned loop test to bound it.

;; Round constants of section 4.2.2, in pairs.
(const-table sha256-k (array u64 32)
  (0x428a2f9871374491 0xb5c0fbcfe9b5dba5 0x3956c25b59f111f1 0x923f82a4ab1c5ed5
   0xd807aa9812835b01 0x243185be550c7dc3 0x72be5d7480deb1fe 0x9bdc06a7c19bf174
   0xe49b69c1efbe4786 0x0fc19dc6240ca1cc 0x2de92c6f4a7484aa 0x5cb0a9dc76f988da
   0x983e5152a831c66d 0xb00327c8bf597fc7 0xc6e00bf3d5a79147 0x06ca635114292967
   0x27b70a852e1b2138 0x4d2c6dfc53380d13 0x650a7354766a0abb 0x81c2c92e92722c85
   0xa2bfe8a1a81a664b 0xc24b8b70c76c51a3 0xd192e819d6990624 0xf40e3585106aa070
   0x19a4c1161e376c08 0x2748774c34b0bcb5 0x391c0cb34ed8aa4a 0x5b9cca4f682e6ff3
   0x748f82ee78a5636f 0x84c878148cc70208 0x90befffaa4506ceb 0xbef9a3f7c67178f2))

;; The target's pointer width tells Wasm from the native targets.
(struct-layout ShaWord (word usize))

;; Typed pointers to an address, for the message and for a digest.
(def- sha-from ((addr i64)) -> (values (ptr u64) (ptr u8)) (return (values addr addr)))
(def- sha-to ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))

;; Compress the block in the first 64 bytes of work. The schedule fills 256 bytes, and the chaining state follows it.
;; The rounds start at the one for byte `from` of the schedule: 0, or 248 if sha-msg only clears registers.
(def- sha-block ((work (slice u8 mut)) (from i64)) -> i64
  ;; Reading the end of work first proves the bounds of every other access. m is the mask for the verifier. Wasm has no
  ;; such check, and there the mask folds away, so that the offsets share their address checks.
  (let* ((end i64 (load-u64 work 280)) (j i64 0) (m i64 (if (= (sizeof ShaWord) 8) 255 -1))
         ;; The two newest words, doubled.
         (w14 i64 (load-u32 work 60)) (y0 i64 (bit-or w14 (shl w14 32)))
         (w15 i64 (load-u32 work 56)) (y1 i64 (bit-or w15 (shl w15 32))))
    (while (u<= j 184)
      ;; Two more words from the 16 before them, which start at j.
      (let* ((w1 i64 (load-u32 work (bit-and (+ j 0) m))) (x1 i64 (bit-or w1 (shl w1 32)))
             (w2 i64 (load-u32 work (bit-and (+ j 12) m))) (x2 i64 (bit-or w2 (shl w2 32)))
             (s0 i64 (+ (+ (+ (load-u32 work (bit-and (+ j 4) m)) (load-u32 work (bit-and (+ j 32) m)))
                           (shr (bit-xor (shr (bit-xor (shr x1 17) x1) 11) x1) 7))
                        (bit-xor (bit-xor (shr y0 17) (shr y0 19)) (shr y0 42))))
             (s1 i64 (+ (+ (+ w1 (load-u32 work (bit-and (+ j 44) m)))
                           (shr (bit-xor (shr (bit-xor (shr x2 17) x2) 11) x2) 7))
                        (bit-xor (bit-xor (shr y1 17) (shr y1 19)) (shr y1 42))))
             (hi i64 (shl s0 32)) (lo i64 (bit-and s1 4294967295)))
        (put-u64! work (bit-and (+ j 64) m) (bit-or hi lo))
        (set! y0 (bit-or hi (shr hi 32)))
        (set! y1 (bit-or lo (shl lo 32))))
      (set! j (+ j 8))))
  ;; Of the state, only a and e get rotated. Each turn does two rounds. A sum starts with what is known early, because
  ;; the next round waits for e. k + w is added up at once to free a register: if work were spilled to the stack, the
  ;; verifier would lose track of it.
  (let* ((p3 i64 (load-u64 work 280)) (p2 i64 (load-u64 work 272)) (p1 i64 (load-u64 work 264))
         (p0 i64 (load-u64 work 256))
         (a0 i64 (shr p0 32)) (a i64 (bit-or a0 (shl a0 32))) (b i64 p0) (c i64 (shr p1 32)) (d i64 p1)
         (e0 i64 (shr p2 32)) (e i64 (bit-or e0 (shl e0 32))) (f i64 p2) (g i64 (shr p3 32)) (h i64 p3) (i i64 from))
    (while (u< i 256)
      (let* ((k i64 (table-ref sha256-k (shr i 3))) (w i64 (load-u64 work i))
             (h1 i64 (+ (+ h (shr w 32)) (shr k 32))) (kw i64 (+ k w))
             (t1 i64 (+ (+ h1 (bit-xor g (bit-and e (bit-xor f g))))
                        (bit-xor (bit-xor (shr e 6) (shr e 11)) (shr e 25))))
             (e1 i64 (+ d t1)) (e2 i64 (bit-or (bit-and e1 4294967295) (shl e1 32)))
             (a1 i64 (+ (+ t1 (bit-xor (bit-and a b) (bit-and c (bit-xor a b))))
                        (bit-xor (bit-xor (shr a 2) (shr a 13)) (shr a 22))))
             (a2 i64 (bit-or (bit-and a1 4294967295) (shl a1 32)))
             (t2 i64 (+ (+ (+ g kw) (bit-xor f (bit-and e2 (bit-xor e f))))
                        (bit-xor (bit-xor (shr e2 6) (shr e2 11)) (shr e2 25))))
             (e3 i64 (+ c t2)) (e4 i64 (bit-or (bit-and e3 4294967295) (shl e3 32)))
             (a3 i64 (+ (+ t2 (bit-xor (bit-and a2 a) (bit-and b (bit-xor a2 a))))
                        (bit-xor (bit-xor (shr a2 2) (shr a2 13)) (shr a2 22))))
             (a4 i64 (bit-or (bit-and a3 4294967295) (shl a3 32))))
        (set! d b) (set! c a) (set! b a2) (set! a a4)
        (set! h f) (set! g e) (set! f e2) (set! e e4))
      (set! i (+ i 8)))
    ;; Read the old state again. Kept through the rounds, it would be spilled to the stack, where nothing wipes it, and
    ;; for an HMAC it is as good as the key.
    (let* ((q0 i64 (load-u64 work 256)) (q1 i64 (load-u64 work 264)) (q2 i64 (load-u64 work 272))
           (q3 i64 (load-u64 work 280)))
      (put-u64! work 256 (bit-or (shl (+ (shr q0 32) a) 32) (shr (shl (+ q0 b) 32) 32)))
      (put-u64! work 264 (bit-or (shl (+ (shr q1 32) c) 32) (shr (shl (+ q1 d) 32) 32)))
      (put-u64! work 272 (bit-or (shl (+ (shr q2 32) e) 32) (shr (shl (+ q2 f) 32) 32)))
      (put-u64! work 280 (bit-or (shl (+ (shr q3 32) g) 32) (shr (shl (+ q3 h) 32) 32)))))
  (return 0))

;; Hash `total` bytes and leave the digest in the chaining state. The first block is at a and the others follow from
;; `next` on, so that a prefix block can come from another place.
;;
;; A hash leaves its last words in registers, and for a keyed one they are secret. If total is -8, there is no message:
;; the same code runs once more on public values, which replace them in registers and in work. Wasm has no registers.
(def- sha-msg ((work (slice u8 mut)) (a i64) (next i64) (total i64)) -> i64
  (put-u64! work 280 0x1f83d9ab5be0cd19)
  (put-u64! work 272 0x510e527f9b05688c)
  (put-u64! work 264 0x3c6ef372a54ff53a)
  (put-u64! work 256 0x6a09e667bb67ae85)
  (let ((left i64 total))
    ;; 9 bytes follow the message, at least: 0x80 and, at the end of a block, the length in bits.
    (while (>= left -8)
      (let-mv ((q (ptr u64)) (b (ptr u8))) (call-leaf sha-from a)
        (let ((i i64 0))
          (while (u< i 64)
            ;; k bytes of the message remain. Load 8 of them, or the last few from the back, starting with 0x80.
            (let* ((k i64 (- left i)) (x i64 (if (>= k 0) 128 0)))
              (while (and (> k 0) (< k 8))
                (set! k (- k 1))
                (set! x (bit-or (shl x 8) (ptr-load-u8 b (+ i k)))))
              (if (>= k 8) (set! x (ptr-load-u64 q (shr i 3))))
              (put-u64! work (bit-and i 63) (bswap64 x)))
            (set! i (+ i 8)))))
      (if (< left 56) (put-u64! work 56 (shl total 3)))
      (call-leaf sha-block work (if (and (= (sizeof ShaWord) 8) (< total 0)) 248 0))
      (set! left (- left 64))
      (set! a next)
      (set! next (+ next 64))))
  (return 0))

;; Hash a message after an optional prefix of one 64-byte block. work needs 288 bytes, and the caller wipes it if the
;; prefix or the message is secret. With a prefix, no secret stays in registers. Without one, words of the message do.
;; tail is no longer used.
;;
;; Return 0, or -1 if a length is not possible, out or work is too small, or an address that is needed is null. Then
;; nothing was read or written, so the caller must not go on with out. A message of 2^59 bytes has too many bits, and on
;; Wasm it has to end within 4 GiB.
(def am_codec_s_sha256 ((msg_base (ptr u8)) (msg_len i64) (prefix_base (ptr u8)) (prefix_len i64) (out (slice u8 mut))
                        (work (slice u8 mut)) (tail (slice u8 mut))) -> i64
  ;; On Wasm, the negated address in 32 bits is the room up to 4 GiB, or 0 for a null one.
  (if (or (u> msg_len (if (= (sizeof ShaWord) 8) (if (ptr-null? msg_base) 0 0x7ffffffffffffff)
                        (bit-and (- 0 (ptr-addr msg_base)) 4294967295)))
          (slice-null? out) (slice-null? work) (< (len work) 288) (< (len out) 32)
          ;; A null prefix is below 1.
          (u< (ptr-addr prefix_base) (shr prefix_len 6)) (!= (bit-and prefix_len -65) 0))
    (return -1))
  (call-leaf sha-msg work (if (= prefix_len 0) (ptr-addr msg_base) (ptr-addr prefix_base))
             (+ (- (ptr-addr msg_base) prefix_len) 64) (+ msg_len prefix_len))
  ;; In a pair of words, byte i of the digest is byte i ^ 7 of the chaining state, which starts at 256 in work.
  (let ((i i64 0))
    (while (< i 32)
      (put! out i (at-unchecked work (bit-xor i 263)))
      (set! i (+ i 1))))
  (if (and (= (sizeof ShaWord) 8) (!= prefix_len 0)) (call-leaf sha-msg work 0 0 -8))
  (return 0))

;; Return a negative number if n bytes can't be at addr, which may be 0 if n is. On Wasm, also load the last one, which
;; traps if the range is not in memory.
(def- sha-span ((addr i64) (n i64)) -> i64
  (if (= n 0) (return 0))
  (if (u>= (- addr 1) (- (if (= (sizeof ShaWord) 8) 0 4294967296) n)) (return -1))
  (if (= (sizeof ShaWord) 8) (return 0))
  (let-mv ((q (ptr u64)) (b (ptr u8))) (call-leaf sha-from (- (+ addr n) 1)) (return (ptr-load-u8 b 0))))

;; The same for callers in Alien-S, which can't lend a stack buffer to the leaf above: this one has its own. prefix is 0
;; or the address of a 64-byte block. Store the 8-byte words of the digest that fit into out_len bytes at out, and
;; return the first word. If wipe is not 0, no other secret stays in memory or registers.
;;
;; Return -1 if a length is not possible, or if a range would wrap around or start at 0. Then nothing was stored. One
;; digest in 2^64 starts with the same word, so a caller has to check any length that it doesn't know to be good.
;;
;; On Wasm, a range that is not in memory traps, before there is a secret to wipe. The trap does not give the leaf's
;; stack frame back, nor its caller's. So, as after any trap, that instance must not be used again.
;;
;; The parameters are addresses because the Wasm build sets up a frame before it widens pointers.
(def am_codec_s_digest ((msg i64) (n i64) (prefix i64) (out i64) (out_len i64) (wipe i64)) -> i64
  ;; 288 bytes, and 8 more for the verifier, which only sees that a masked offset is below 32.
  (local-buf work 296)
  (slice-sub state work 256 40)
  (if (or (!= (shr (bit-or n out_len) (if (= (sizeof ShaWord) 8) 59 32)) 0)
          (< (call-leaf sha-span out out_len) 0)
          (< (call-leaf sha-span msg n) 0)
          (< (call-leaf sha-span prefix (if (= prefix 0) 0 64)) 0))
    (return -1))
  (if (= prefix 0) (call-leaf sha-msg work msg (+ msg 64) n) (call-leaf sha-msg work prefix msg (+ n 64)))
  (let ((x i64 0) (i i64 24))
    (while (>= i 0)
      (set! x (bswap64 (load-u64 state (bit-and i 31))))
      (if (<= i (- out_len 8))
        (let-mv ((o (ptr u64 mut)) (z i64)) (call-leaf sha-to (+ out i)) (ptr-put-u64! o 0 x)))
      (set! i (- i 8)))
    (if (!= wipe 0)
      (progn
        (if (= (sizeof ShaWord) 8) (call-leaf sha-msg work 0 0 -8))
        (secure-wipe! work)))
    (return x)))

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
