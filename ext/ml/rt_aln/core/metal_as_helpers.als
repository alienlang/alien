;;; Freestanding C-ABI helpers for rt_metal_ops.m (mtl_as_*) and rt_metal_ops.h (w5a_md_metal_*).
;;; The slice ABI is (pointer, signed byte length); size and generation words are unsigned bit patterns.

;; Finds the first unused complete slot among the 4096 representable indices.
(def mtl_as_alloc_slot ((slots (slice u8)) (stride i64) (off_in_use i64)) -> i64
  (if (or (<= stride 0) (< off_in_use 0) (>= off_in_use stride) (> stride (len slots)))
    (return -1))
  (let ((i i64 0) (base i64 0) (last i64 (- (len slots) stride)))
    (while (and (< i 4096) (<= base last))
      (if (= (at slots (+ base off_in_use)) 0) (return i))
      (set! i (+ i 1))
      (set! base (+ base stride)))
    (return -1)))

;; Advances the 48-bit generation, skipping zero, and packs the low 12 bits of idx.
(def mtl_as_make_handle ((idx i64) (old_gen i64)) -> i64
  (let ((gen i64 (bit-and (+ old_gen 1) 0xffffffffffff)))
    (return (bit-or (shl (if (= gen 0) 1 gen) 12) (bit-and idx 4095)))))

;; Rounds to a size class (16-byte minimum), preserving sizes that cannot round up in u64.
(def mtl_as_round_alloc ((nbytes i64)) -> i64
  (if (u<= nbytes 16) (return 16))
  (if (u<= nbytes 4096)
    (let ((p i64 16))
      (while (< p nbytes) (set! p (shl p 1)))
      (return p)))
  (if (u> nbytes -4096) (return nbytes))
  (return (bit-and (+ nbytes 4095) -4096)))

;; Rejects forged/stale handles even when their index points to a live slot.
;; layout_pk = stride | (off_in_use << 16) | (off_gen << 24) | (off_buf << 32).
(def mtl_as_resolve_slot ((handle i64) (slots (slice u8)) (layout_pk i64)) -> i64
  (if (or (= handle 0) (!= (shr handle 60) 0)) (return -1))
  (let* ((stride i64 (bit-and layout_pk 65535))
         (off_in_use i64 (bit-and (shr layout_pk 16) 255))
         (off_gen i64 (bit-and (shr layout_pk 24) 255))
         (off_buf i64 (bit-and (shr layout_pk 32) 255))
         (idx i64 (bit-and handle 4095))
         (gen i64 (shr handle 12))
         (base i64 (* idx stride)))
    (if (or (>= off_in_use stride) (> (+ off_gen 8) stride) (> (+ off_buf 8) stride)
            (> (+ base stride) (len slots)))
      (return -1))
    (if (or (= (at slots (+ base off_in_use)) 0)
            (!= (load-u64 slots (+ base off_gen)) gen)
            (= (load-u64 slots (+ base off_buf)) 0))
      (return -1))
    (return idx)))

;; Scans only complete entries within the live prefix, returning the first exact size match.
;; layout_pk = stride | (off_alloc << 16).
(def mtl_as_pool_find ((pool (slice u8)) (cnt i64) (layout_pk i64) (alloc_bytes i64)) -> i64
  (let ((stride i64 (bit-and layout_pk 65535))
        (off_alloc i64 (bit-and (shr layout_pk 16) 255)))
    (if (or (<= cnt 0) (> (+ off_alloc 8) stride) (> stride (len pool)))
      (return -1))
    (let ((i i64 0) (base i64 0) (last i64 (- (len pool) stride)))
      (while (and (< i cnt) (<= base last))
        (if (= (load-u64 pool (+ base off_alloc)) alloc_bytes) (return i))
        (set! i (+ i 1))
        (set! base (+ base stride)))
      (return -1))))

;; Limits the pool to 128 entries, 64 MiB per entry and 256 MiB total without overflow.
(def mtl_as_pool_can_admit ((alloc_bytes i64) (pool_len i64) (cached_bytes i64)) -> i64
  (if (or (u> alloc_bytes 67108864) (< pool_len 0) (>= pool_len 128)) (return 0))
  (let ((sum i64 (+ cached_bytes alloc_bytes)))
    (return (if (or (u< sum cached_bytes) (u> sum 268435456)) 0 1))))

;;; Planner request: u64 words for kind (byte 0), handles (8..39), logical byte
;;; lengths (40..71) and op-specific args (96..167), in a 192-byte buffer.
;;; Output: MSL u32 parameter words (0..63) and two u64 metadata words (64..79).
;;; The adapter owns output initialization; the planner writes only the fields it needs.

;; Valid dimensions leave 512 values of headroom below UINT32_MAX for dispatch arithmetic.
(def- dim_ok ((n i64)) -> i64
  (return (if (u<= n 4294966783) 1 0)))

;; Checks and packs M/N/K and transpose flags for either GEMM element width.
(def- plan_gemm ((req (slice u8)) (out (slice u8 mut)) (elem i64)) -> i64
  (let ((m i64 (load-u64 req 96)) (n i64 (load-u64 req 104)) (k i64 (load-u64 req 112))
        (ta i64 (load-u64 req 120)) (tb i64 (load-u64 req 128))
        (al i64 (load-u64 req 40)) (bl i64 (load-u64 req 48)) (cl i64 (load-u64 req 56)))
    (if (or (= m 0) (= n 0)) (return 1))
    (if (or (= (call-leaf dim_ok m) 0) (= (call-leaf dim_ok n) 0) (= (call-leaf dim_ok k) 0))
      (return -7))
    (let ((mk i64 (* m k)) (kn i64 (* k n)) (mn i64 (* m n)))
      (if (or (!= (umulh mk elem) 0) (!= (umulh kn elem) 0) (!= (umulh mn elem) 0)) (return -7))
      (let ((cb i64 (* mn elem)))
        (if (or (u< al (* mk elem)) (u< bl (* kn elem)) (u< cl cb)) (return -2))
        (if (= k 0) (progn (put-u64! out 64 cb) (return 2)))
        (put-u32! out 0 m)
        (put-u32! out 4 n)
        (put-u32! out 8 k)
        (put-u32! out 12 (if (!= ta 0) 1 0))
        (put-u32! out 16 (if (!= tb 0) 1 0))
        (return 0)))))

;; Checks vector and matrix spans; K=0 zeros Y instead of dispatching.
(def- plan_gemv ((req (slice u8)) (out (slice u8 mut)) (elem i64)) -> i64
  (let ((n i64 (load-u64 req 96)) (k i64 (load-u64 req 104)) (tb i64 (load-u64 req 112))
        (al i64 (load-u64 req 40)) (bl i64 (load-u64 req 48)) (yl i64 (load-u64 req 56)))
    (if (= n 0) (return 1))
    (if (or (= (call-leaf dim_ok n) 0) (= (call-leaf dim_ok k) 0)) (return -7))
    (let ((nk i64 (* n k)) (yb i64 (* n elem)))
      (if (!= (umulh nk elem) 0) (return -7))
      (if (or (u< al (* k elem)) (u< bl (* nk elem)) (u< yl yb)) (return -2))
      (if (= k 0) (progn (put-u64! out 64 yb) (return 2)))
      (put-u32! out 0 n)
      (put-u32! out 4 k)
      (put-u32! out 8 (if (!= tb 0) 1 0))
      (put-u32! out 12 0)
      (return 0))))

;; Q8_0 uses one byte per weight and one f32 scale per output row.
(def- plan_q8 ((req (slice u8)) (out (slice u8 mut))) -> i64
  (let ((n i64 (load-u64 req 96)) (k i64 (load-u64 req 104))
        (al i64 (load-u64 req 40)) (wl i64 (load-u64 req 48))
        (sl i64 (load-u64 req 56)) (yl i64 (load-u64 req 64)))
    (if (= n 0) (return 1))
    (if (or (= (call-leaf dim_ok n) 0) (= (call-leaf dim_ok k) 0)) (return -7))
    (let ((yb i64 (* n 4)))
      (if (or (u< al (* k 4)) (u< wl (* n k)) (u< sl yb) (u< yl yb)) (return -2))
      (if (= k 0) (progn (put-u64! out 64 yb) (return 2)))
      (put-u32! out 0 n)
      (put-u32! out 4 k)
      (put-u32! out 8 1)
      (put-u32! out 12 0)
      (return 0))))

;; Q4_G32 uses packed nibble weights and one f32 scale per group per row.
(def- plan_q4 ((req (slice u8)) (out (slice u8 mut))) -> i64
  (let ((n i64 (load-u64 req 96)) (k i64 (load-u64 req 104)) (group i64 (load-u64 req 112))
        (al i64 (load-u64 req 40)) (wl i64 (load-u64 req 48))
        (sl i64 (load-u64 req 56)) (yl i64 (load-u64 req 64)))
    (if (= n 0) (return 1))
    ;; Shape errors precede the dimension cap once K and group fit u32.
    (if (or (= group 0) (!= (bit-and group 1) 0)) (return -2))
    (if (u> (bit-or k group) 4294967295) (return -7))
    (if (!= (mod k group) 0) (return -2))
    (if (or (= (call-leaf dim_ok n) 0) (= (call-leaf dim_ok k) 0) (= (call-leaf dim_ok group) 0))
      (return -7))
    (let ((scales i64 (* n (/ k group))) (yb i64 (* n 4)))
      (if (!= (umulh scales 4) 0) (return -7))
      (if (or (u< al (* k 4)) (u< wl (* n (shr k 1))) (u< sl (* scales 4)) (u< yl yb))
        (return -2))
      (if (= k 0) (progn (put-u64! out 64 yb) (return 2)))
      (put-u32! out 0 n)
      (put-u32! out 4 k)
      (put-u32! out 8 1)
      (put-u32! out 12 group)
      (return 0))))

;; RMSNorm can omit its weight buffer; epsilon is an opaque IEEE f32 payload.
(def- plan_rmsnorm ((req (slice u8)) (out (slice u8 mut))) -> i64
  (let ((rows i64 (load-u64 req 96)) (d i64 (load-u64 req 104)) (eps i64 (load-u64 req 112))
        (w i64 (load-u64 req 16)) (xl i64 (load-u64 req 40))
        (wl i64 (load-u64 req 48)) (yl i64 (load-u64 req 56)))
    (if (u> eps 4294967295) (return -2))
    (if (or (= rows 0) (= d 0)) (return 1))
    (if (or (= (call-leaf dim_ok rows) 0) (= (call-leaf dim_ok d) 0)) (return -7))
    (let ((rd i64 (* rows d)))
      (if (!= (umulh rd 4) 0) (return -7))
      (let ((xyb i64 (* rd 4)))
        (if (or (u< xl xyb) (u< yl xyb) (and (!= w 0) (u< wl (* d 4)))) (return -2))
        (put-u32! out 0 rows)
        (put-u32! out 4 d)
        (put-u32! out 8 eps)
        (put-u32! out 12 (if (!= w 0) 1 0))
        (return 0)))))

;; RoPE covers rows of pairs and indexes the cosine/sine tables through pos+seq.
(def- plan_rope ((req (slice u8)) (out (slice u8 mut))) -> i64
  (let ((rows i64 (load-u64 req 96)) (seq i64 (load-u64 req 104)) (d i64 (load-u64 req 112))
        (pos i64 (load-u64 req 120)) (bwd i64 (load-u64 req 128))
        (xl i64 (load-u64 req 40)) (cl i64 (load-u64 req 48))
        (sl i64 (load-u64 req 56)) (yl i64 (load-u64 req 64)))
    (if (or (= rows 0) (u< d 2)) (return 1))
    (if (or (= seq 0) (!= (bit-and d 1) 0)) (return -2))
    (if (or (= (call-leaf dim_ok rows) 0) (= (call-leaf dim_ok seq) 0)
            (= (call-leaf dim_ok d) 0) (= (call-leaf dim_ok pos) 0))
      (return -7))
    (let ((end i64 (+ pos seq)))
      (if (= (call-leaf dim_ok end) 0) (return -7))
      (let ((rd i64 (* rows d)) (sh i64 (* end (shr d 1))) (pairs i64 (* rows (shr d 1))))
        (if (or (!= (umulh rd 4) 0) (!= (umulh sh 4) 0) (= (call-leaf dim_ok pairs) 0))
          (return -7))
        (let ((xyb i64 (* rd 4)) (csb i64 (* sh 4)))
          (if (or (u< xl xyb) (u< yl xyb) (u< cl csb) (u< sl csb)) (return -2))
          (put-u32! out 0 rows)
          (put-u32! out 4 seq)
          (put-u32! out 8 d)
          (put-u32! out 12 (if (!= bwd 0) 1 0))
          (put-u32! out 16 pos)
          (put-u64! out 72 pairs)
          (return 0))))))

;; Softmax needs exactly rows*D f32 elements in both input and output.
(def- plan_softmax ((req (slice u8)) (out (slice u8 mut))) -> i64
  (let ((rows i64 (load-u64 req 96)) (d i64 (load-u64 req 104))
        (xl i64 (load-u64 req 40)) (yl i64 (load-u64 req 48)))
    (if (or (= rows 0) (= d 0)) (return 1))
    (if (or (= (call-leaf dim_ok rows) 0) (= (call-leaf dim_ok d) 0)) (return -7))
    (let ((rd i64 (* rows d)))
      (if (!= (umulh rd 4) 0) (return -7))
      (let ((xyb i64 (* rd 4)))
        (if (or (u< xl xyb) (u< yl xyb)) (return -2))
        (put-u32! out 0 rows)
        (put-u32! out 4 d)
        (return 0)))))

;; SDPA sizes K/V by capacity, but uses active Sk for dispatch (or a zero fill).
(def- plan_sdpa ((req (slice u8)) (out (slice u8 mut))) -> i64
  (let ((b i64 (load-u64 req 96)) (h i64 (load-u64 req 104)) (hkv i64 (load-u64 req 112))
        (sq i64 (load-u64 req 120)) (sk i64 (load-u64 req 128)) (cap i64 (load-u64 req 136))
        (d i64 (load-u64 req 144)) (scale i64 (load-u64 req 152)) (causal i64 (load-u64 req 160))
        (ql i64 (load-u64 req 40)) (kl i64 (load-u64 req 48))
        (vl i64 (load-u64 req 56)) (ol i64 (load-u64 req 64)))
    (if (u> scale 4294967295) (return -2))
    (if (or (= b 0) (= h 0) (= sq 0) (= d 0)) (return 1))
    (if (= hkv 0) (return -2))
    ;; Grouping and capacity errors precede the dimension cap for u32 head counts.
    (if (u> (bit-or h hkv) 4294967295) (return -7))
    (if (or (!= (mod h hkv) 0) (u> sk cap)) (return -2))
    (if (or (= (call-leaf dim_ok b) 0) (= (call-leaf dim_ok h) 0) (= (call-leaf dim_ok hkv) 0)
            (= (call-leaf dim_ok sq) 0) (= (call-leaf dim_ok sk) 0) (= (call-leaf dim_ok cap) 0)
            (= (call-leaf dim_ok d) 0))
      (return -7))
    (let ((bh i64 (* b h)) (bhkv i64 (* b hkv)))
      (if (= (call-leaf dim_ok bh) 0) (return -7))
      (if (or (!= (umulh bh sq) 0) (!= (umulh bhkv cap) 0)) (return -7))
      (let ((bhs i64 (* bh sq)) (kvs i64 (* bhkv cap)))
        (if (or (!= (umulh bhs d) 0) (!= (umulh kvs d) 0)) (return -7))
        (let ((qe i64 (* bhs d)) (kve i64 (* kvs d)))
          (if (or (!= (umulh qe 4) 0) (!= (umulh kve 4) 0)) (return -7))
          (let ((qb i64 (* qe 4)) (kvb i64 (* kve 4)) (nrows i64 (* (/ h hkv) sq)))
            (if (= (call-leaf dim_ok nrows) 0) (return -7))
            (if (or (u< ql qb) (u< ol qb) (u< kl kvb) (u< vl kvb)) (return -2))
            (if (= sk 0) (progn (put-u64! out 64 qb) (return 2)))
            (put-u32! out 0 b)
            (put-u32! out 4 h)
            (put-u32! out 8 hkv)
            (put-u32! out 12 sq)
            (put-u32! out 16 sk)
            (put-u32! out 20 d)
            (put-u32! out 24 scale)
            (put-u32! out 28 (if (!= causal 0) 1 0))
            (put-u32! out 32 cap)
            (put-u64! out 64 bhkv)
            (put-u64! out 72 nrows)
            (return 0)))))))

;; SwiGLU and add have the same element-count parameter and three f32 spans.
(def- plan_elem ((req (slice u8)) (out (slice u8 mut))) -> i64
  (let ((n i64 (load-u64 req 96)))
    (if (= n 0) (return 1))
    (if (= (call-leaf dim_ok n) 0) (return -7))
    (let ((bytes i64 (* n 4)))
      (if (or (u< (load-u64 req 40) bytes) (u< (load-u64 req 48) bytes)
              (u< (load-u64 req 56) bytes))
        (return -2))
      (put-u32! out 0 n)
      (return 0))))

;; Embedding accepts 32- or 64-bit IDs and disallows aliasing the output with either input.
(def- plan_embed ((req (slice u8)) (out (slice u8 mut))) -> i64
  (let ((tokens i64 (load-u64 req 96)) (d i64 (load-u64 req 104))
        (vocab i64 (load-u64 req 112)) (id_kind i64 (load-u64 req 120)))
    (if (u> id_kind 2) (return -2))
    (if (or (= tokens 0) (= d 0)) (return 1))
    (if (or (= (call-leaf dim_ok tokens) 0) (= (call-leaf dim_ok d) 0) (= (call-leaf dim_ok vocab) 0))
      (return -7))
    (let ((td i64 (* tokens d)) (vd i64 (* vocab d)) (id_width i64 (if (= id_kind 2) 8 4)))
      (if (or (!= (umulh vd 4) 0) (= (call-leaf dim_ok td) 0)) (return -7))
      (let ((h_out i64 (load-u64 req 24)))
        (if (or (u< (load-u64 req 48) (* tokens id_width)) (u< (load-u64 req 56) (* td 4))
                (u< (load-u64 req 40) (* vd 4)) (= h_out (load-u64 req 8)) (= h_out (load-u64 req 16)))
          (return -2))
        (put-u32! out 0 tokens)
        (put-u32! out 4 d)
        (put-u32! out 8 vocab)
        (put-u32! out 12 id_kind)
        (put-u64! out 72 td)
        (return 0)))))

;; Casts change element width and cannot run in place.
(def- plan_cast ((req (slice u8)) (out (slice u8 mut)) (src_width i64) (dst_width i64)) -> i64
  (let ((n i64 (load-u64 req 96)))
    (if (= n 0) (return 1))
    (if (= (call-leaf dim_ok n) 0) (return -7))
    (if (or (u< (load-u64 req 40) (* n src_width)) (u< (load-u64 req 48) (* n dst_width))
            (= (load-u64 req 8) (load-u64 req 16)))
      (return -2))
    (put-u32! out 0 n)
    (return 0)))

;; Returns 0 for dispatch, 1 for a no-op, 2 for a zero fill, -2 for invalid args or -7 for overflow.
(def mtl_as_plan_op ((req (slice u8)) (out (slice u8 mut))) -> i64
  (if (or (< (len req) 192) (< (len out) 80)) (return -2))
  (let ((kind i64 (load-u64 req 0)))
    (return (cond
      ((= kind 0) (call-leaf plan_gemm req out 4))
      ((= kind 1) (call-leaf plan_gemm req out 2))
      ((= kind 2) (call-leaf plan_gemv req out 4))
      ((= kind 3) (call-leaf plan_gemv req out 2))
      ((= kind 4) (call-leaf plan_q8 req out))
      ((= kind 5) (call-leaf plan_q4 req out))
      ((= kind 6) (call-leaf plan_rmsnorm req out))
      ((= kind 7) (call-leaf plan_rope req out))
      ((= kind 8) (call-leaf plan_softmax req out))
      ((= kind 9) (call-leaf plan_sdpa req out))
      ((or (= kind 10) (= kind 11)) (call-leaf plan_elem req out))
      ((= kind 12) (call-leaf plan_embed req out))
      ((= kind 13) (call-leaf plan_cast req out 4 2))
      ((= kind 14) (call-leaf plan_cast req out 2 4))
      (else -2)))))

;;; Helpers behind the inline functions of rt_metal_ops.h. The w5a_md_ names are the ABI that header already
;;; declares, so a build picks its provider at link time and must link exactly one.

;; Simdgroups per SDPA query row: 1 when ceil(rows/4)*bh_kv reaches 160 threadgroups, 2 when ceil(rows/2)*bh_kv
;; does, else 4. A product above u64 counts as reaching it.
(def w5a_md_metal_sdpa_auto_split ((rows_per_kv i64) (bh_kv i64)) -> i64
  (let ((q4 i64 (+ (shr rows_per_kv 2) (if (!= (bit-and rows_per_kv 3) 0) 1 0)))
        (q2 i64 (+ (shr rows_per_kv 1) (bit-and rows_per_kv 1))))
    (if (or (!= (umulh q4 bh_kv) 0) (u>= (* q4 bh_kv) 160)) (return 1))
    (if (or (!= (umulh q2 bh_kv) 0) (u>= (* q2 bh_kv) 160)) (return 2))
    (return 4)))

;; Checks that off + m0*s0 + m1*s1 + m2, the last index a copy touches, fits u64 (-7) and is below elems (-2).
(def- copy_last_ok ((off i64) (m0 i64) (s0 i64) (m1 i64) (s1 i64) (m2 i64) (elems i64)) -> i64
  (if (or (!= (umulh m0 s0) 0) (!= (umulh m1 s1) 0)) (return -7))
  (let* ((a i64 (+ off (* m0 s0))) (b i64 (+ a (* m1 s1))) (last i64 (+ b m2)))
    (if (or (u< a off) (u< b a) (u< last b)) (return -7))
    (return (if (u>= last elems) -2 0))))

;; Validates RtMetalCopy3D: u32 n0/n1/n2 at 0/4/8, u64 src off/s0/s1 at 16/24/32 and dst off/s0/s1 at 40/48/56.
;; Source errors precede destination errors, and rows or planes that overlap in the destination are invalid.
(def w5a_md_metal_copy3d_check ((c (slice u8)) (src_elems i64) (dst_elems i64)) -> i64
  (if (< (len c) 64) (return -2))
  (let ((n0 i64 (load-u32 c 0)) (n1 i64 (load-u32 c 4)) (n2 i64 (load-u32 c 8))
        (ds0 i64 (load-u64 c 48)) (ds1 i64 (load-u64 c 56)))
    (if (or (= n0 0) (= n1 0) (= n2 0)) (return 0))
    (if (or (= (call-leaf dim_ok n0) 0) (= (call-leaf dim_ok n1) 0) (= (call-leaf dim_ok n2) 0)) (return -7))
    (let* ((m0 i64 (- n0 1)) (m1 i64 (- n1 1)) (m2 i64 (- n2 1))
           (src i64 (call-leaf copy_last_ok (load-u64 c 16) m0 (load-u64 c 24) m1 (load-u64 c 32) m2 src_elems)))
      (if (!= src 0) (return src))
      (let ((dst i64 (call-leaf copy_last_ok (load-u64 c 40) m0 ds0 m1 ds1 m2 dst_elems)))
        (if (!= dst 0) (return dst)))
      (if (and (u> n1 1) (u< ds1 n2)) (return -2))
      (if (and (u> n0 1) (u< ds0 (+ (* m1 ds1) n2))) (return -2))
      (return 0))))

;; Returns 1 when all t_cnt little-endian IDs (kind 0 u32, 1 i32, 2 i64) are in [0, vocab), else 0.
;; One unsigned compare also rejects negatives: vocab fits u32, and the i32 limit is capped at 2^31.
(def w5a_md_metal_embed_ids_ok ((ids (slice u8)) (t_cnt i64) (vocab i64) (kind i64)) -> i64
  (if (or (< t_cnt 0) (< kind 0) (> kind 2)) (return 0))
  (if (= t_cnt 0) (return 1))
  (if (or (u> vocab 4294967295) (< (len ids) 0)) (return 0))
  (let ((n i64 (len ids)) (i i64 0))
    (if (= kind 2)
      (let ()
        (if (> t_cnt (shr n 3)) (return 0))
        (while (< i t_cnt)
          (if (u>= (load-u64 ids (shl i 3)) vocab) (return 0))
          (set! i (+ i 1)))
        (return 1)))
    (if (> t_cnt (shr n 2)) (return 0))
    (let ((lim i64 (if (and (= kind 1) (> vocab 2147483648)) 2147483648 vocab)))
      (while (< i t_cnt)
        (if (>= (load-u32 ids (shl i 2)) lim) (return 0))
        (set! i (+ i 1))))
    (return 1)))
