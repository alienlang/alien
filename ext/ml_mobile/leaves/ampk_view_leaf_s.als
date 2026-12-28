;;; AMPK v1 prefix, tensor, PLAN, MEMPLAN and META tail validation, plus tokenizer piece selection.
;;; Buffer rows must have 0 < width <= stride. Operand checks pin one stride per buffer and validate
;;; each end before testing aliasing or initialization.

;; Tensor storage and view geometry share the same dtype and layout rules.
;; One block geometry for Appendix A.3 tensor records and Section 6.2 views. No tensor means a buffer;
;; no view means validate storage. Return the first failing format check, or zero for success.
(def ampk_view_check ((e (slice u8)) (v (slice u8))) -> i64
  (if (< (len e) 64)
    (return (cond
              ((!= (len e) 0) 62)
              ((< (len v) 32) 87)
              ((or (= (load-u32 v 20) 0) (> (load-u32 v 20) (load-u32 v 16))
                   (u>= (load-u64 v 8) 281474976710656)) 87)
              (t 0))))
  ;; Bytes per block indexed by dtype, packed in two immediates for relocation-free native objects.
  ;; 0..7: F32=4, F16=2, Q4_0=18. 8..15: Q8_0=34, Q4_K=144, Q6_K=210. Holes are invalid.
  (let* ((dt i64 (load-u16 e 4)) (layout i64 (load-u16 e 6)) (d0 i64 (load-u32 e 16))
         (sizes i64 (if (< dt 8) 0x120204 0x00d2009000000022))
         (bytes i64 (bit-and (shr sizes (* 8 (bit-and dt 7))) 255))
         (shift i64 (if (< dt 2) 0 (if (< dt 12) 5 8))) (nb i64 (shr d0 shift))
         (rows i64 1) (k i64 0) (scale i64 0))
    (if (or (>= dt 16) (= bytes 0)
            (and (= (len v) 0) (!= layout 0)
                 (if (= shift 5) (> layout 2) (or (!= shift 8) (!= layout 3))))) (return 62))
    ;; Views follow tensor validation. Interleaved and split layouts require the entire tensor.
    (if (!= (len v) 0)
      (progn
        (if (< (len v) 32) (return 87))
        (let ((total i64 (* (* (load-u32 e 20) (load-u32 e 24)) (load-u32 e 28))) (size i64 (* nb bytes))
              (off i64 (load-u64 v 8)) (st i64 (load-u32 v 16)) (w i64 (load-u32 v 20)) (n i64 (load-u32 v 24)))
          (if (!= layout 0)
            (return (if (or (!= (bit-or off (bit-or st w)) 0) (!= n total)) 87 0)))
          (if (or (= size 0) (!= st size) (!= w size)) (return 87))
          (let ((first i64 (udiv off size)))
            (return (if (or (!= (* first size) off) (u> first total) (u> n (- total first))) 87 0))))))
    (let ((rank i64 (load-u32 e 8)))
      (while (< k 4)
        (let ((dim i64 (load-u32 e (+ 16 (* 4 k)))))
          (if (or (u>= (- dim 1) 2147483647) (and (>= k rank) (!= dim 1))) (break)))
        (set! k (+ k 1)))
      ;; Each pair of positive dimensions fits 62 bits. Only divide after validating all four.
      (if (or (!= k 4) (u>= (- rank 1) 4) (!= (shl nb shift) d0)
              (> (* d0 (load-u32 e 20)) (udiv 281474976710655 (* (load-u32 e 24) (load-u32 e 28))))) (return 63)))
    (set! rows (* (load-u32 e 20) (* (load-u32 e 24) (load-u32 e 28))))
    ;; Split out scale bytes from the GGUF block. Only I4 and I8 pad rows to a tile boundary.
    (if (!= layout 0)
      (if (= layout 3)
        (set! scale (if (= dt 12) 16 18))
        (let ((mask i64 (if (= layout 1) 3 7)))
          (set! rows (bit-and (+ rows mask) (bit-not mask)))
          (set! scale 2))))
    ;; Fewer than 2^48 elements: even F32 or seven extra padded rows fit u64 before the final cap.
    (let* ((blocks i64 (* rows nb)) (q i64 (* blocks (- bytes scale))) (sc i64 (* blocks scale)))
      (if (or (>= q 281474976710656) (!= q (load-u64 e 40)) (!= sc (load-u64 e 56))
              (and (= sc 0) (!= (load-u64 e 48) 0))) (return 64)))
    (return 0)))

;; TENSORS: validate the span partition once before resolving tensor storage by index.
;; Contiguous weight intervals in the trailer of the TENSORS section.
(struct-layout Span (offset u64) (size u64))

;; Appendix A.3. As in PLAN, return the first failing check and its record index shifted by eight.
(def ampk_view_tensors ((ts (slice u8)) (weights i64)) -> i64
  (if (< (len ts) 16) (return 60))
  (let* ((nt i64 (load-u32 ts 0)) (ns i64 (load-u32 ts 4)) (base i64 (+ 16 (* 64 nt)))
         (i i64 0) (end i64 0))
    (if (or (u>= (- nt 1) 16384) (u>= (- ns 1) 1024) (!= (len ts) (+ base (* 16 ns)))) (return 60))
    (if (!= (load-u64 ts 8) 0) (return 68))
    ;; At most 1024 spans of 1 GiB. Advance from the trusted end, not the supplied offset.
    (while (< i ns)
      (let* ((p i64 (+ base (* 16 i))) (size i64 (field-get Span size ts p)))
        (if (or (!= (field-get Span offset ts p) end) (!= (bit-and size 16383) 0)
                (u>= (- size 1) 1073741824) (u> (+ end size) weights)) (return (+ 67 (* 256 i))))
        (set! end (+ end size)))
      (set! i (+ i 1)))
    (if (u>= (- weights end) 65536) (return (+ 67 (* 256 ns))))
    (set! i 0)
    (slice-sub empty ts 0 0)
    (while (< i nt)
      (slice-sub e ts (+ 16 (* 64 i)) 64)
      (let* ((pos i64 (* 256 i)) (id i64 (load-u32 e 12)) (q i64 (load-u64 e 32)) (s i64 (load-u64 e 48))
             (bad i64 (if (!= (load-u32 e 0) i) 61 (call-leaf ampk_view_check e empty))))
        (if (!= bad 0) (return (+ pos bad)))
        (if (!= (bit-and (bit-or q s) 63) 0) (return (+ pos 65)))
        (if (>= id ns) (return (+ pos 66)))
        ;; Unsigned relative offsets reject underflow. Only add lengths after containment is proven.
        (let* ((p i64 (+ base (* 16 id))) (size i64 (field-get Span size ts p))
               (lo i64 (field-get Span offset ts p)) (nq i64 (load-u64 e 40)) (sc i64 (load-u64 e 56)))
          (if (or (u> nq size) (u> (- q lo) (- size nq))
                  (and (!= sc 0) (or (u> sc size) (u> (- s lo) (- size sc))))) (return (+ pos 66)))
          (if (and (!= sc 0) (< q (+ s sc)) (< s (+ q nq))) (return (+ pos 69)))))
      (set! i (+ i 1)))
    (return 0)))

;; MEMPLAN binds each required role to one buffer with an exact byte size.
;; One 32-byte buffer descriptor; checking its last field bounds all the preceding fields.
(struct-layout Buffer (id_flags u64) (offset u64) (size u64) (align_reserved u64))

;; Appendix A.6. Return the check in the low byte and its first failing location above it.
;; Caller supplies validated META and a zeroed ownership bitmap. Check lengths before walking either array.
(def ampk_view_memory ((m (slice u8)) (a (slice u8)) (bound (slice u8 mut)) (tok i64)) -> i64
  (if (or (< (len m) 16) (< (len a) 148) (< (len bound) 128)) (return (+ 100 (* 256 16))))
  (let ((region i64 (load-u64 m 0)) (nb i64 (load-u16 m 8)) (nr i64 (load-u16 m 10))
        (b i64 16) (i i64 0))
    (let ((bad i64 (cond
                     ((!= region (load-u64 a 8)) 0)
                     ((or (!= nb (load-u32 a 16)) (> nb 1024)) 8)
                     ((!= nr (load-u32 a 20)) 10)
                     ((!= (load-u32 m 12) 0) 12)
                     ((!= (len m) (+ 16 (+ (* 32 nb) (* 8 nr)))) 16)
                     (t -1))))
      (if (>= bad 0) (return (+ 100 (* 256 bad)))))
    (while (< i nb)
      (let* ((al i64 (field-get Buffer align_reserved m b)) (tag i64 (field-get Buffer id_flags m b))
             (off i64 (field-get Buffer offset m b)) (sz i64 (field-get Buffer size m b))
             (check i64 (cond
                          ((!= (bit-and tag 0xffffffff) i) 101)
                          ((or (> (shr tag 32) 1) (!= (shr al 32) 0)) 102)
                          ((u> (- al 6) 8) 103)
                          ((or (u> sz region) (u> off (- region sz)) (!= (bit-and off (- (shl 1 al) 1)) 0)) 104)
                          (t 0))))
        (if (!= check 0) (return (+ check (* 256 i)))))
      (set! b (+ b (sizeof Buffer)))
      (set! i (+ i 1)))
    ;; Bit r names role r: text 1,4,7,11 (+12 with tokenizer), Whisper adds 2,8,13 to base text;
    ;; VAD 2,6,9,10; vision 3,5. The 1024-bit set tracks buffer ownership independently of roles.
    (let* ((kind i64 (load-u32 a 0))
           (want i64 (if (= kind 1) (if (= tok 0) 0x892 0x1892)
                       (if (= kind 2) 0x2996 (if (= kind 3) 0x644 0x28))))
           (seen i64 0) (j i64 0))
      (while (< j nr)
        (let* ((pos i64 (* 256 j)) (pair i64 (load-u64 m b))
               (role i64 (bit-and pair 0xffffffff)) (buf i64 (shr pair 32))
               (idx i64 (shr buf 3)) (mask i64 (shl 1 (bit-and buf 7))))
          ;; Include the reserved u16 in the role load: any set bit puts it outside 1..13.
          (if (or (u>= (- role 1) 13) (>= buf nb)) (return (+ pos 105)))
          (let* ((owners i64 (at bound idx))
                 (failure i64 (cond
                                ((= (bit-and want (shl 1 role)) 0) (+ 110 (* 256 role)))
                                ((!= (bit-and seen (shl 1 role)) 0) (+ pos 106))
                                ((!= (bit-and owners mask) 0) (+ pos 107))
                                (t 0))))
            (if (!= failure 0) (return failure))
            (put! bound idx (bit-or owners mask)))
          (set! seen (bit-or seen (shl 1 role)))
          (let ((size i64 0) (vocab i64 (load-u32 a 64)) (image i64 (load-u32 a 96)))
            (cond
              ((= role 3) (set! size (* 3 (* image image))))
              ((= role 6) (set! size 4))
              ;; Remaining roles below 8 use four bytes per element. Index META byte offsets by role:
              ;; 1 P (72), 2 audio window (92), 4 vocab (64), 5 embedding out (100), 7 T_MAX (68).
              ((< role 8)
               (let ((field i64 (bit-and (shr 0x44006440005c4800 (* 8 role)) 127)))
                 (set! size (* 4 (load-u32 a field)))))
              ((= role 8)
               (let* ((hd i64 (load-u32 a 60)) (row i64 (if (= (load-u32 a 76) 8) (shr (* 34 hd) 5) (* 2 hd))))
                 (set! size (* (* 2 row) (* (load-u32 a 36) (* (load-u32 a 56) (load-u32 a 88)))))))
              ((<= role 10) (set! size (* 4 (load-u32 a 144))))
              ((= role 12) (set! size 1572864))
              ;; Sampler scratch includes the same vocabulary bitmap as the logit mask.
              (t (set! size (+ (if (= role 11) (* 12 vocab) 0) (shr (+ vocab 7) 3)))))
            (if (!= size (load-u64 m (+ 32 (* 32 buf)))) (return (+ pos 109)))))
        (set! b (+ b 8))
        (set! j (+ j 1)))
      (set! i 0)
      (while (< i nb)
        (let ((flag i64 (bit-and (shr (at bound (shr i 3)) (bit-and i 7)) 1)))
          (if (!= flag (at m (+ 20 (* 32 i)))) (return (+ 108 (* 256 i)))))
        (set! i (+ i 1)))
      (return (if (= want seen) 0 (+ 110 (* 256 (ctz (bit-xor want seen)))))))))

;; PLAN records follow the validated META counts. Preserve wire order, including for out-of-order programs.
;; The high half of the count word is reserved.
(struct-layout Program (kind u32) (first u32) (count u64))

;; Appendix A.5. As in MEMPLAN the low byte identifies the check and the high bits its location.
(def ampk_view_plan ((p (slice u8)) (ts (slice u8)) (a (slice u8))) -> i64
  (if (or (< (len p) 16) (< (len a) 36) (< (len ts) 16)) (return (+ 80 (* 256 16))))
  (let* ((np i64 (load-u32 p 0)) (no i64 (load-u32 p 4)) (nv i64 (load-u32 p 8))
         (v0 i64 (+ 16 (* 16 np))) (o0 i64 (+ v0 (* 32 nv))) (nt i64 (load-u32 ts 0))
         (i i64 0) (seen i64 0) (total i64 0) (start i64 0) (steps i64 0))
    (let ((bad i64 (cond
                     ((!= np (load-u32 a 24)) 0)
                     ((!= no (load-u32 a 28)) 4)
                     ((!= nv (load-u32 a 32)) 8)
                     ((!= (load-u32 p 12) 0) 12)
                     ((or (!= (len p) (+ o0 (* 64 no))) (> (+ 16 (* 64 nt)) (len ts))) 16)
                     (t -1))))
      (if (>= bad 0) (return (+ 80 (* 256 bad)))))
    (while (< i np)
      (let* ((b i64 (+ 16 (* 16 i))) (count i64 (field-get Program count p b))
             (kind i64 (field-get Program kind p b)) (first i64 (field-get Program first p b))
             (j i64 16) (end i64 (+ first count)))
        ;; At most four previous records: only distinct kinds 1..4 can reach the next iteration.
        (while (< j b)
          (let ((lo i64 (load-u32 p (+ j 4))) (n i64 (load-u32 p (+ j 8))))
            (if (and (< first (+ lo n)) (< lo end)) (break)))
          (set! j (+ j 16)))
        (let ((bad i64 (cond
                         ((or (u>= (- kind 1) 4) (u>= (- count 1) 0xffffffff)) (+ 81 (* 256 i)))
                         ((or (> end no) (< j b)) (+ 82 (* 256 i)))
                         ((!= (bit-and seen (shl 1 kind)) 0) (+ 83 (* 256 kind)))
                         (t 0))))
          (if (!= bad 0) (return bad)))
        (if (= kind 1) (progn (set! start first) (set! steps count)))
        (set! seen (bit-or seen (shl 1 kind)))
        (set! total (+ total count)))
      (set! i (+ i 1)))
    (if (!= total no) (return (+ 82 (* 256 np))))
    ;; Text, VAD and vision need their own program; Whisper additionally requires STEP.
    (let* ((model i64 (load-u32 a 0)) (want i64 (if (= model 2) 6 (shl 1 model))))
      (if (!= seen want) (return (+ 83 (* 256 (ctz (bit-xor seen want)))))))
    (set! i 0)
    (while (< i nv)
      (slice-sub v p (+ v0 (* 32 i)) 32)
      (let* ((target i64 (load-u32 v 0)) (id i64 (bit-and target 0x7fffffff))
             (tensor i64 (shr target 31)) (mode i64 (load-u32 v 4)) (rows i64 (load-u32 v 24))
             (bad i64 (cond
                        ((or (!= (load-u32 v 28) 0) (> mode 2)) 84)
                        ((>= id (if (= tensor 0) (load-u32 a 16) nt)) 85)
                        ((or (if (= mode 0) (= rows 0) (!= rows 0)) (and (= mode 1) (= steps 0))
                             (and (!= tensor 0) (!= mode 0))) 86)
                        (t 0))))
        (if (!= bad 0) (return (+ bad (* 256 i))))
        ;; A zero-length tensor slice selects buffer geometry.
        (slice-sub e ts (if (= tensor 0) 0 (+ 16 (* 64 id))) (* 64 tensor))
        (if (!= (call-leaf ampk_view_check e v) 0) (return (+ 87 (* 256 i)))))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i no)
      ;; The operand count and all three reserved bytes form a single little-endian word.
      (let* ((o i64 (+ o0 (* 64 i))) (op i64 (load-u16 p o)) (n i64 (load-u32 p (+ o 4)))
             (s i64 0) (fail i64 (+ 88 (* 256 i))))
        (if (or (u>= (- op 1) 34) (> n 6)) (return fail))
        (while (< s n)
          (let ((vid i64 (load-u32 p (+ (+ o 8) (* 4 s)))))
            (if (>= vid nv) (return fail))
            (if (and (u>= (- i start) steps) (= (load-u32 p (+ (+ v0 4) (* 32 vid))) 1))
              (return (+ 86 (* 256 vid)))))
          (set! s (+ s 1))))
      (set! i (+ i 1)))
    (return 0)))

;; META words 0..44 in wire order. Use immediates so the freestanding leaf needs no data relocations.
;; Nonuniform bounds: heads divide exactly, only Q8_0 excludes dimension 80, and positive f32
;; bit patterns sort as unsigned words (epsilon in [2^-40, 1]). All other dimensions start at one.
(def- ampk_meta_valid ((a (slice u8)) (i i64) (v i64) (kind i64) (tok i64)) -> i64
  (if (= i 5)
    (let ((heads i64 (load-u32 a 52)))
      (return (if (and (!= v 0) (= (urem heads v) 0) (or (!= kind 4) (= heads v))) 1 0))))
  (if (= i 6)
    (progn
      (if (= v 80) (return (if (or (= kind 4) (!= (load-u32 a 76) 8)) 1 0)))
      (return (if (and (<= v 256) (= (bit-and v 31) 0) (!= (bit-and 0x11e (shl 1 (shr v 5))) 0)) 1 0))))
  (if (= i 10) (return (if (or (= v 1) (= v 8)) 1 0)))
  (if (= i 12) (return (if (u< (- v 1) 0x7f7fffff) 1 0)))
  (if (= i 14) (return (if (if (= kind 3) (= v 512) (u< (- v 1) 480000)) 1 0)))
  (if (= i 29) (return (if (= v 201) 1 0)))
  (if (= i 31) (return (if (= v 3) 1 0)))
  (if (= i 32) (return (if (<= v (if (and (!= tok 0) (= kind 1)) 1000000 0)) 1 0)))
  (if (= i 33) (return (if (<= v (if (= tok 0) 0 262144)) 1 0)))
  (if (= i 35) (return (if (u<= (- v 0x2b800000) 0x14000000) 1 0)))
  ;; Twelve 5-bit log2 maxima per word, low first. Exceptions above ignore their slots.
  ;; 8 8 14 16 8 0 0 18 17 9 0 1 / 0 12 0 10 12 10 10 10 10 10 10 10 / 10 10 10 16 7 0 5 0 0 18 6 0.
  (let* ((limits i64 (if (< i 12) 0x081319000883908 (if (< i 24) 0x5294a5294c50180 0x01a40014078294a)))
         (hi i64 (shl 1 (bit-and (shr limits (* 5 (urem i 12))) 31))))
    (return (if (and (<= v hi) (>= v (if (= i 7) 256 1))) 1 0))))

;; Appendix A.7. Check kind, architecture, counts and section lengths before model-specific fields.
(def- ampk_meta_fields ((a (slice u8)) (plan i64) (mem i64) (tok i64)) -> i64
  (if (< (len a) 512) (return (+ 45 (* 256 180))))
  (let ((kind i64 (load-u32 a 0)) (arch i64 (load-u32 a 4))
        (nb i64 (load-u32 a 16)) (nr i64 (load-u32 a 20)) (np i64 (load-u32 a 24))
        (no i64 (load-u32 a 28)) (nv i64 (load-u32 a 32)))
    (if (u>= (- kind 1) 4) (return 40))
    ;; Nibble per architecture: invalid, four text variants, Whisper, VAD, two vision variants.
    (if (or (> arch 8) (!= (bit-and (shr 0x443211110 (* arch 4)) 15) kind)) (return (+ 41 (* 256 4))))
    (if (or (u> (load-u64 a 8) 4294967296) (> nb 1024) (> nr 32) (u>= (- np 1) 8)
            (u>= (- no 1) 65536) (u>= (- nv 1) 65536)) (return (+ 42 (* 256 8))))
    (if (!= plan (+ 16 (+ (* 16 np) (+ (* 32 nv) (* 64 no))))) (return (+ 34 (* 256 4))))
    (if (!= mem (+ 16 (+ (* 32 nb) (* 8 nr)))) (return (+ 35 (* 256 5)))))
  ;; Bit i selects field 36+4*i for text, Whisper, VAD or vision respectively.
  (let* ((kind i64 (load-u32 a 0)) (i i64 0)
         (used i64 (if (= kind 1) 0xf00001ffd (if (= kind 2) 0xf300067ff
                                                (if (= kind 3) 0x40ffe4000 0xcc001a07d)))))
    (if (and (!= tok 0) (> kind 2)) (return (+ 43 (* 256 164))))
    (while (< i 36)
      (let* ((off i64 (+ 36 (* 4 i))) (v i64 (load-u32 a off)) (mask i64 (bit-and used (shl 1 i))))
        (if (if (= mask 0) (!= v 0) (= (call-leaf ampk_meta_valid a i v kind tok) 0))
          (return (+ (if (= mask 0) 44 43) (* 256 off)))))
      (set! i (+ i 1)))
    (let ((off i64 180))
      (while (< off 512)
        (if (!= (load-u32 a off) 0) (return (+ 45 (* 256 180))))
        (set! off (+ off 4))))
    (return 0)))

;; Appendix A.1-A.2. Validate the header and index the section table before using it to check META.
;; A slot's last word includes the reserved high half.
(struct-layout Section (kind u32) (flags u32) (offset u64) (size u64) (alignment u64))

;; The unused slots and both header padding ranges must be zero. Return the first nonzero byte position.
(def- ampk_skip_zero ((p (slice u8)) (i i64) (end i64)) -> i64
  (while (and (< i end) (= (at p i) 0)) (set! i (+ i 1)))
  (return i))

;; Return a packed diagnostic on failure, or the complemented section indexes on success.
;; Header checks precede unused slots, active records, required kinds, placement, then caps and META.
(def ampk_view_prefix ((p (slice u8)) (observed i64) (wasm i64)) -> i64
  (if (< (len p) 1152) (return (+ 5 (* 256 16))))
  (let ((count i64 (load-u32 p 12)) (size i64 (load-u64 p 16)))
    (if (!= (load-u32 p 0) 0x4b504d41) (return 1))
    (if (!= (load-u16 p 4) 1) (return (+ 2 (* 256 4))))
    (if (!= (load-u32 p 8) 128) (return (+ 3 (* 256 8))))
    (if (u> (- count 5) 11) (return (+ 4 (* 256 12))))
    (if (or (!= size observed) (u< size 1152)) (return (+ 5 (* 256 16))))
    (if (u>= size (if (= wasm 0) 1099511627776 4294967296)) (return (+ 6 (* 256 16)))))
  (let* ((count i64 (load-u32 p 12)) (limit i64 (+ 128 (* 32 count))) (file i64 observed)
         (i i64 32) (b i64 128) (seen i64 0) (indexes i64 0) (prev i64 0) (unknown i64 0)
         (ten i64 0) (weights i64 0) (tok i64 32) (after i64 0) (over i64 0))
    (if (!= (load-u32 p 24) 0) (return (+ 7 (* 256 24))))
    (while (and (< i 56) (u< (- (at p i) 1) 127)) (set! i (+ i 1)))
    (if (!= (call-leaf ampk_skip_zero p i 56) 56) (return (+ 8 (* 256 i))))
    (if (!= (load-u32 p 28) 0) (return (+ 9 (* 256 28))))
    (if (!= (call-leaf ampk_skip_zero p 64 128) 128) (return (+ 9 (* 256 64))))
    (let ((unused i64 (call-leaf ampk_skip_zero p limit 640)))
      (if (< unused 640) (return (+ 20 (* 256 (- (shr unused 5) 4))))))
    (while (< b limit)
      (let* ((exp i64 (field-get Section alignment p b)) (k i64 (field-get Section kind p b))
             (flags i64 (field-get Section flags p b)) (j i64 128) (pos i64 (* 8 (- b 128)))
             (bad i64 (cond
                        ((!= (shr exp 32) 0) 21)
                        ((or (> flags 1) (and (u< (- k 1) 5) (!= flags 0))) 22)
                        ((or (u> (- exp 6) 10) (and (= k 1) (> exp 7)) (and (= k 3) (!= exp 16))) 23)
                        ((or (= k 0) (and (> k 6) (= flags 0))) 24)
                        (t 0))))
        (while (and (< j b) (!= (load-u32 p j) k)) (set! j (+ j 32)))
        (if (or (!= bad 0) (< j b)) (return (+ pos (if (= bad 0) 25 bad))))
        ;; Remember the first known section after WEIGHTS even when its size is zero.
        (if (<= k 6)
          (progn
            (if (and (!= (bit-and seen 8) 0) (= after 0)) (set! after (+ pos 29)))
            (set! seen (bit-or seen (shl 1 k)))
            (set! indexes (bit-or indexes (shl (- (shr b 5) 3) (* 5 k)))))))
      (set! b (+ b 32)))
    (let ((missing i64 (bit-and 62 (bit-not seen))))
      (if (or (!= missing 0) (!= (load-u32 p 128) 1) (!= (load-u64 p 136) 640))
        (return (if (= missing 0) 27 (+ 26 (* 256 (ctz missing)))))))
    (set! b 128)
    (while (< b limit)
      (let* ((exp i64 (field-get Section alignment p b)) (k i64 (field-get Section kind p b))
             (off i64 (field-get Section offset p b)) (size i64 (field-get Section size p b))
             (align i64 (shl 1 exp)) (pos i64 (* 8 (- b 128))))
        (let ((bad i64 (cond
                         ((or (u> size file) (u> off (- file size))) 30)
                         ((and (> b 128) (!= off (bit-and (+ prev (- align 1)) (- 0 align)))) 28)
                         (t 0))))
          (if (!= bad 0) (return (+ bad pos))))
        (set! prev (+ off size))
        (cond
          ((= k 2) (set! ten size))
          ((= k 3) (set! weights size))
          ((= k 6) (set! tok size))
          ((> k 6)
           (set! unknown (+ unknown size))
           (if (and (u> unknown 16777216) (= over 0)) (set! over (+ pos 32))))))
      (set! b (+ b 32)))
    (if (!= after 0) (return after))
    (if (!= prev file) (return (+ 31 (* 256 (- count 1)))))
    (if (!= over 0) (return over))
    (let ((meta-size i64 (load-u64 p 144)))
      (if (u> (- meta-size 512) (- 65536 512)) (return (+ 33 256))))
    (if (u> (- ten 96) (- 1064976 96)) (return (+ 33 512)))
    (if (u> (- tok 32) (- 50331648 32)) (return (+ 33 1536)))
    (if (or (= weights 0) (!= (bit-and weights 65535) 0)) (return (+ 36 768)))
    ;; Five bits per known kind hold slot+1 (0 means absent); the high bits hold optional byte count.
    (slice-sub meta p 640 512)
    (let* ((plan i64 (load-u64 p (+ 112 (* 32 (bit-and (shr indexes 20) 31)))))
           (mem i64 (load-u64 p (+ 112 (* 32 (bit-and (shr indexes 25) 31)))))
           (tok-present i64 (bit-and (shr indexes 30) 31))
           (bad i64 (call-leaf ampk_meta_fields meta plan mem tok-present)))
      (return (if (!= bad 0) bad (bit-not (bit-or indexes (shl unknown 35))))))))

;; The layout builder and op validator use the same aligned per-thread workspace.
;; Validated META bounds all products. On validation also check the 48-bit KV and scratch regions;
;; negative results identify the first failed region, not a byte count.
(def ampk_view_scratch ((a (slice u8)) (validate i64)) -> i64
  (if (< (len a) 176) (return -3))
  (let ((kind i64 (load-u32 a 0)) (need i64 64))
    (if (= kind 3)
      (let ((j i64 108) (peak i64 (load-u32 a 104)))
        (if (u> 256 peak) (set! peak 256))
        (while (< j 124)
          (let ((conv i64 (* (load-u32 a j) (load-u32 a (+ j 16)))))
            (if (u> conv peak) (set! peak conv)))
          (set! j (+ j 4)))
        (set! need (* 4 peak)))
      (let* ((heads i64 (load-u32 a 56)) (dim i64 (load-u32 a 60)) (emb i64 (load-u32 a 44))
             (logits i64 (* 36 (shr (+ emb 31) 5))))
        (if (= heads 0) (return -3))
        (let ((attn i64 (* (udiv (load-u32 a 52) heads) (+ 264 (* 4 dim)))))
          (if (u> attn need) (set! need attn)))
        (if (u> logits need) (set! need logits))
        (if (= kind 2)
          (let* ((mel i64 (load-u32 a 148)) (fft i64 (load-u32 a 152))
                 (audio i64 (* 12 (if (u> mel emb) mel emb))) (window i64 (* 4 (if (u> fft 400) fft 400))))
            (if (u> audio need) (set! need audio))
            (if (u> window need) (set! need window))))
        (if (= kind 4)
          (let* ((ps i64 (load-u32 a 156)) (patch i64 (* 12 (* ps ps))))
            (if (u> patch need) (set! need patch))))
        (if (!= validate 0)
          (progn
            (if (and (!= kind 1) (= (load-u32 a 88) 0)) (return -3))
            (if (<= kind 2)
              ;; Divide the limit before combining the two u32 products, even for oversized META.
              (let* ((row i64 (if (= (load-u32 a 76) 8) (shr (* 34 dim) 5) (* 2 dim)))
                     (pairs i64 (* heads (load-u32 a 36))) (tokens i64 (load-u32 a 68)))
                (if (or (u>= pairs 140737488355328) (= row 0) (= tokens 0)
                        (> pairs (udiv (udiv 140737488355327 row) tokens))) (return -3))))))))
    (set! need (bit-and (+ need 63) -64))
    (if (and (!= validate 0) (or (u>= (- need 1) 281474976710655)
                                 (u> (load-u32 a 172) (udiv 281474976710655 need)))) (return -4))
    (return need)))

;; Section 7.8. The tokenizer and META reader share one strict scalar decoder.
;; Caller has off < end <= len. Return scalar * 8 + width, or zero on malformed UTF-8.
(def- ampk_utf8 ((s (slice u8)) (off i64) (end i64)) -> i64
  (let ((lead i64 (at s off)))
    (if (< lead 128) (return (+ (* 8 lead) 1)))
    (if (or (< lead 194) (> lead 244)) (return 0))
    (let* ((n i64 (clz (shl (bit-not lead) 56))) (next i64 (+ off n))
           (cp i64 (bit-and lead (shr 127 n))))
      (if (> next end) (return 0))
      (set! off (+ off 1))
      ;; Reject overlong encodings, surrogates and values above U+10FFFF.
      (let ((first i64 (+ (shl lead 8) (at s off))))
        (if (or (u< (- first 0xe080) 32) (u< (- first 0xeda0) 32)
                (u< (- first 0xf080) 16) (u< (- first 0xf490) 48)) (return 0)))
      (while (< off next)
        (if (!= (shr (at s off) 6) 2) (return 0))
        (set! cp (+ (* cp 64) (bit-and (at s off) 63)))
        (set! off (+ off 1)))
      (return (+ (* cp 8) n)))))

;; Return the first literal piece length. Each scalar gets one binary search in the sorted range table.
(def ampk_view_piece ((s (slice u8)) (r (slice u8)) (family i64)) -> i64
  (let ((f3 i64 (if (= family 3) 1 0)) (p i64 0) (prev i64 0) (nl i64 0) (want i64 -1)
        (first i64 0) (digits i64 (if (= family 1) 3 1)))
    ;; Apostrophe contractions. Fold ASCII letters only for families 1/2, which also accept long s.
    (if (and (>= (len s) 2) (= (at s 0) 39))
      (let ((b i64 (bit-or (at s 1) (if (= f3 0) 32 0))))
        (if (or (= b 115) (= b 116) (= b 109) (= b 100)) (return 2))
        (if (>= (len s) 3)
          (let ((pair i64 (load-u16 s 1)))
            (if (= f3 0)
              (progn
                (if (= pair 0xbfc5) (return 3))
                (set! pair (bit-or pair 0x2020))))
            (if (or (= pair 0x6572) (= pair 0x6576) (= pair 0x6c6c)) (return 3))))))
    (while (< p (len s))
      (let* ((u i64 (call-leaf ampk_utf8 s p (len s))) (cp i64 (if (= u 0) 65533 (shr u 3)))
             (next i64 (+ p (if (= u 0) 1 (bit-and u 7)))) (cat i64 0)
             (lo i64 0) (hi i64 (udiv (len r) 12)))
        (while (< lo hi)
          (let* ((mid i64 (shr (+ lo hi) 1)) (b i64 (* 12 mid)))
            (cond
              ((< cp (load-u32 r b)) (set! hi mid))
              ((> cp (load-u32 r (+ b 4))) (set! lo (+ mid 1)))
              (t
               (set! cat (load-u32 r (+ b 8)))
               (break)))))
        ;; A single prefix may join a letter run; a space may also prefix punctuation.
        (if (!= cat want)
          (cond
            ((= p 0)
             (set! want cat)
             (set! first cp))
            ((and (= prev 0)
                  (or (and (= cat 1) (if (= f3 1) (= first 32) (and (!= want 2) (= nl 0))))
                      (and (= cat 0) (= first 32) (= want 3)))) (set! want cat))
            ((= want 3)
             (if (and (> prev 0) (or (= f3 0) (!= cat 2))) (set! p prev))
             (break))
            (t (break))))
        (if (= want 2)
          (progn
            (if (= digits 0) (return p))
            (set! digits (- digits 1))))
        (if (or (= cp 10) (= cp 13)) (set! nl next))
        (set! prev p)
        (set! p next)))
    (if (= f3 0)
      (progn
        (if (and (= want 3) (> nl 0)) (return nl))
        (if (= want 0)
          (while (and (< p (len s)) (or (= (at s p) 10) (= (at s p) 13))) (set! p (+ p 1))))))
    (return p)))

;; Check the tokenizer request before entering the piece scanner or writing caller output.
;; Return zero or the public adapter's error index. The caller supplies its uintptr_t ceiling.
(def ampk_view_tokenize_args ((text u64) (size u64) (flags i64) (out u64) (cap i64)
                              (family i64) (ranges i64) (address_max u64)) -> i64
  (if (u> flags 1) (return 1))
  (if (and (!= size 0) (= text 0)) (return 2))
  (if (or (< cap 0) (and (> cap 0) (= out 0))) (return 3))
  (if (or (= family 0) (> family 3) (= ranges 0)) (return 4))
  (if (u> size 65536) (return 5))
  (if (and (!= size 0) (> cap 0))
    (progn
      (if (u> cap (shr address_max 2)) (return 6))
      (let ((out-bytes i64 (shl cap 2)))
        (if (or (u> size (- address_max text)) (u> out-bytes (- address_max out))
                (and (u< text (+ out out-bytes)) (u< out (+ text size))))
          (return 7)))))
  (return 0))

;; BEGIN AMPK META tail
;; Appendix A.7 variable META tail, shared by native and staged WebAssembly open.
;; Return the first applicable C-boundary error index, or zero. Only read inside the checked payload span.
(def ampk_view_tail ((s (slice u8)) (vocab i64) (kind i64)) -> i64
  (if (= (len s) 0) (return 0))
  (if (< (len s) 4) (return 1))
  (let* ((cnt i64 (load-u32 s 0)) (blob i64 (+ 4 (* 12 cnt))) (rec i64 4) (seen i64 0))
    (if (or (> cnt 64) (> blob (len s))) (return 2))
    (while (< rec blob)
      (let* ((key i64 (load-u32 s rec)) (mask i64 (shl 1 key))
             (off i64 (load-u32 s (+ rec 4))) (size i64 (load-u32 s (+ rec 8))) (end i64 (+ off size)))
        (if (u>= (- key 1) 16) (return 3))
        (if (and (>= key 5) (!= kind 2)) (return 4))
        (if (!= (bit-and seen mask) 0) (return 5))
        (if (or (< off blob) (> end (len s))) (return 6))
        (set! seen (bit-or seen mask))
        (if (<= key 2)
          (while (< off end)
            (let ((u i64 (call-leaf ampk_utf8 s off end)))
              (if (= u 0) (return 7))
              (set! off (+ off (bit-and u 7)))))
          (progn
            (if (or (!= (bit-and size 3) 0) (= vocab 0)) (return 8))
            (while (< off end)
              (if (>= (load-u32 s off) vocab) (return 9))
              (set! off (+ off 4))))))
      (set! rec (+ rec 12))))
  (return 0))
