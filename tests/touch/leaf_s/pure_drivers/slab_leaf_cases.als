;;; Cases for ext/touch/core/am_runtime_leaf_s.als. test_runtime_leaf_s.aln appends this file to that source, so the host,
;;; QEMU and Wasm32 objects run the same cases. The plan pins are the digests of the C planner that the leaf replaced
;;; (am_rt_slab.h of 2c9a2987), apart from the arena_id of the second code slot, which an AOT-only build no longer names.
;;; Every other expected value is spelled out.
;;;
;;; s is a cleared slab of 393,216 bytes that pretends to start at address base: 4096, or one with its top bit set, as every
;;; heap address has on Android 11 and later. An arena is named by the offset of its AmArena: `arena` maps an arena_id, and
;;; `code-arena` a code slot.

;; Least size, AM_SLAB_MAX, AM_SLAB_WIDGET and a layout of small odd sizes.
(const-table Low (array u32 17) (1 1 1 1 20 16 208 44 1 1 1 1 80 1 1 1 1))
(const-table High (array u32 17)
  (4194304 4194304 16777216 8388608 4194304 262144 6291456 1048576 16384 8192 2097152 4194304 4194304 65536 65536 3145728 262144))
(const-table Widget (array u32 17)
  (32768 16384 32768 32768 32768 12288 24576 16384 128 64 16384 32768 32768 512 512 32768 4096))
(const-table Odd (array u32 17) (1021 253 509 65 77 33 216 45 4 3 63 91 81 3 5 131 7))
(const-table Skips (array u32 4) (0 0x20000 0x1e718000 0x1e738000))
;; The slab size and the digest of its AmApp for each layout and skip mask, with 64-bit and with 32-bit pointers.
(const-table Sizes (array u32 16)
  (940864 908096 661824 629056 336128 336000 203712 203584 940544 907776 661504 628736 335808 335680 203392 203264))
(const-table Digests (array u64 16)
  (0xe8fe8236de7adcec 0x9754b3138eca07ad 0xb07a428ad575659a 0x1a71e99bbefc1226
   0xbab6650990434db1 0x15f2b93ab91c18ce 0xa2dcdcaef5cb3e5d 0xa5725dfa1e3396a2
   0x08a4e32e657bbd86 0x50176fc3fe26c914 0x8c4ba66c904813b9 0x1a3e0a76c138eb0d
   0x3bc8a47c2d189cbf 0x2015fb13542a2557 0xcaf36d4534412b01 0x9f1e1d0528bc4c1e))
(const-table Tiny (array u32 17) (1024 256 512 64 64 64 216 64 4 3 64 64 80 4 4 128 64))

;; Bytes of a pointer.
(def- width () -> i64
  (let ((ones usize 0xffffffffffffffff)) (return (if (= (shr ones 32) 0) 4 8))))
(def- arena ((id i64)) -> i64 (return (+ 96 (* (* (call-leaf width) 4) (+ id 1)))))
(def- code-arena ((slot i64)) -> i64
  (let ((w i64 (call-leaf width))) (return (+ (+ 192720 (* w 52)) (* slot (+ 64 (* w 14)))))))

;; Fill a config from one of the tables.
(def- config ((cfg (ptr u32 mut)) (which i64)) -> i64
  (let ((i i64 0))
    (while (< i 17)
      (ptr-put-u32! cfg i
        (cond ((= which 0) (table-ref Low i)) ((= which 1) (table-ref High i)) ((= which 2) (table-ref Widget i))
              ((= which 3) (table-ref Odd i)) (t (table-ref Tiny i))))
      (set! i (+ i 1)))
    (return 0)))

;; Whether the config is valid with field i set to v. Then restore the field.
(def- with ((cfg (ptr u32 mut)) (limit (ptr u32)) (i i64) (v i64) (dev i64)) -> i64
  (let ((old i64 (ptr-load-u32 cfg i)) (ok i64 0))
    (ptr-put-u32! cfg i v)
    (set! ok (call-leaf am_rt_s_slab_valid cfg limit dev))
    (ptr-put-u32! cfg i old)
    (return ok)))

;; An address as a config.
(def- as-config ((addr i64)) -> (values (ptr u32) i64) (return (values addr 0)))

;; 1: every size at and beyond both of its bounds. A slot count is also a power of two above the entry limit, and a tree
;; size a multiple of 8.
(def- configs ((cfg (ptr u32 mut)) (limit (ptr u32 mut))) -> i64
  (let ((i i64 0))
    (call-leaf config limit 1)
    (let-mv ((null (ptr u32)) (pad i64)) (call-leaf as-config 0)
      (if (!= (call-leaf am_rt_s_slab_valid null limit 1) pad) (return 1)))
    (call-leaf config cfg 1)
    (if (!= (call-leaf am_rt_s_slab_valid cfg limit 1) 1) (return 1))
    (call-leaf config cfg 2)
    (while (< i 17)
      (let ((low i64 (table-ref Low i)) (high i64 (table-ref High i)))
        (if (!= (call-leaf with cfg limit i (- low 1) 1) 0) (return 1))
        (if (!= (call-leaf with cfg limit i low 1) (if (= i 8) 0 1)) (return 1))
        (if (!= (call-leaf with cfg limit i high 1) (if (= i 9) 0 1)) (return 1))
        (if (!= (call-leaf with cfg limit i (+ high (if (= i 6) 8 1)) 1) 0) (return 1))
        (if (!= (call-leaf with cfg limit i 0xffffffff 1) 0) (return 1)))
      (set! i (+ i 1)))
    ;; Only a release build ignores the reload buffer.
    (if (or (!= (call-leaf with cfg limit 11 0 0) 1) (!= (call-leaf with cfg limit 11 0xffffffff 0) 1)) (return 1))
    (if (or (!= (call-leaf with cfg limit 10 0 0) 0) (!= (call-leaf with cfg limit 12 0 0) 0)) (return 1))
    (if (or (!= (call-leaf with cfg limit 6 24580 1) 0) (!= (call-leaf with cfg limit 8 192 1) 0)) (return 1))
    (if (or (!= (call-leaf with cfg limit 9 127 1) 1) (!= (call-leaf with cfg limit 9 128 1) 0)) (return 1))
    ;; The entry limit may pass the old worst-case entries when there are more slots.
    (ptr-put-u32! cfg 8 16384)
    (return (if (= (call-leaf with cfg limit 9 16383 1) 1) 0 1))))

;; Fold the AmApp into a digest. Its pointers are absolute, so the address belongs to it.
(def- digest ((s (slice u8))) -> i64
  (let ((h i64 0) (i i64 0))
    (while (< i 197936)
      (set! h (* (bit-xor h (load-u32 s i)) 0x100000001b3))
      (set! h (bit-xor h (shr h 29)))
      (set! i (+ i 4)))
    (return h)))

;; 2: the size and every pointer of two layouts in four builds, where a null slab only adds up.
(def- plans ((s (slice u8 mut)) (none (slice u8 mut)) (cfg (ptr u32 mut)) (out (ptr i64 mut))) -> i64
  (let ((k i64 0) (row i64 0) (size i64 (if (= (call-leaf width) 8) 197936 197600)) (n i64 0))
    (while (< k 8)
      (slice-memset! s 0 0 197936)
      (call-leaf config cfg (+ 2 (shr k 2)))
      (set! n (call-leaf am_rt_s_slab_plan none 4096 cfg size (table-ref Skips (bit-and k 3))))
      (if (!= n (call-leaf am_rt_s_slab_plan s 4096 cfg size (table-ref Skips (bit-and k 3)))) (return 1))
      (set! row (+ k (if (= (call-leaf width) 8) 0 8)))
      (ptr-put-i64! out 0 n)
      (ptr-put-i64! out 1 (call-leaf digest s))
      (ptr-put-i64! out 2 row)
      (if (or (!= n (table-ref Sizes row)) (!= (ptr-load-i64 out 1) (table-ref Digests row))) (return 1))
      (set! k (+ k 1)))
    (return 0)))

;; Clear the table and index records.
(def- index ((ht (slice u8 mut)) (keys (slice u8)) (stride i64) (n i64) (step i64) (found (slice u8))) -> i64
  (slice-memset! ht 0 0 (len ht))
  (return (call-leaf am_rt_s_index ht keys stride n step found)))

;; The record that a probe finds for key, or 0.
(def- find ((ht (slice u8)) (keys (slice u8)) (stride i64) (key i64)) -> i64
  (let ((mask i64 (- (shr (len ht) 2) 1)) (slot i64 0) (v i64 0))
    (set! slot (bit-and (* key 2654435761) mask))
    (set! v (load-u32 ht (* slot 4)))
    (while (and (!= v 0) (!= (load-u32 keys (* (- v 1) stride)) key))
      (set! slot (bit-and (+ slot 1) mask))
      (set! v (load-u32 ht (* slot 4))))
    (return v)))

;; 3: tables of 100 records with keys that collide and repeat, against a linear search. A record is 20 bytes.
(def- lookups ((keys (slice u8 mut)) (ht (slice u8 mut)) (none (slice u8))) -> i64
  (let ((i i64 0) (step i64 1) (key i64 0) (want i64 0))
    (while (< i 100)
      (put-u32! keys (* i 20) (+ 1 (* 256 (urem (* i 37) 60))))
      (set! i (+ i 1)))
    (while (>= step -1)
      (if (!= (call-leaf index ht keys 20 100 step none) 0) (return 1))
      (set! key 1)
      (while (< key 20000)
        (set! want 0)
        (set! i 0)
        (while (< i 100)
          (if (and (= (load-u32 keys (* i 20)) key) (or (= step -1) (= want 0))) (set! want (+ i 1)))
          (set! i (+ i 1)))
        (if (!= (call-leaf find ht keys 20 key) want) (return 1))
        (set! key (+ key 128)))
      (set! step (- step 2)))
    ;; Five records do not fit four slots, and a table that is already full takes none.
    (slice-sub few ht 0 16)
    (if (or (!= (call-leaf index few keys 20 4 1 none) 0) (!= (call-leaf index few keys 20 5 1 none) -7)) (return 1))
    (return (if (= (call-leaf am_rt_s_index few keys 20 1 -1 none) -7) 0 1))))

;; 4: the lists among 300 nodes, every third one, by an ID that repeats. Only the first 64 fit found, or none at all.
(def- lists ((nodes (slice u8 mut)) (found (slice u8 mut)) (ht (slice u8 mut))) -> i64
  (let ((i i64 0) (key i64 0) (want i64 0) (named i64 256))
    (slice-memset! nodes 0 0 (len nodes))
    (while (< i 300)
      (put-u8! nodes (+ (* i 144) 32) (if (= (urem i 3) 0) 9 (urem i 9)))
      (put-u32! nodes (+ (* i 144) 40) (+ 1 (* 256 (urem (* i 37) 60))))
      (set! i (+ i 1)))
    (slice-sub ids nodes 40 (- (len nodes) 40))
    (slice-sub kinds nodes 32 (- (len nodes) 32))
    (while (>= named 0)
      (slice-sub names found 0 named)
      (slice-memset! names 0 0 named)
      (if (!= (call-leaf am_rt_s_lists nodes names) 100) (return 1))
      (if (!= (call-leaf index ht kinds 144 100 1 names) 0) (return 1))
      (set! key 1)
      (while (< key 20000)
        (set! want 0)
        (set! i 0)
        (while (< i 300)
          (if (and (= (load-u32 ids (* i 144)) key) (= want 0)) (set! want (+ i 1)))
          (set! i (+ i 3)))
        (if (!= (call-leaf find ht ids 144 key) want) (return 1))
        (set! key (+ key 128)))
      (set! named (- named 256)))
    ;; No node, no list.
    (slice-sub empty nodes 0 0)
    (return (call-leaf am_rt_s_lists empty found))))

;;; Garbage collection. The committed spaces are nursery 0 and old space 0, so copies go to nursery 1 (arena_id 2) and,
;;; in a major step, to old space 1 (arena_id 4).

;; An empty slab.
(def- fresh ((s (slice u8 mut)) (base i64) (cfg (ptr u32 mut))) -> i64
  (slice-memset! s 0 0 (len s))
  (call-leaf config cfg 4)
  (return (call-leaf am_rt_s_slab_plan s base cfg (if (= (call-leaf width) 8) 197936 197600) 0x100000)))

;; Bytes used in an arena, and the offset of its space.
(def- used ((s (slice u8)) (a i64)) -> i64 (return (call-leaf word s (+ a (* 2 (call-leaf width))))))
(def- space ((s (slice u8)) (base i64) (a i64)) -> i64 (return (- (call-leaf word s a) base)))

;; Add an object of n payload bytes, the first two words of which are x and y, and return its value.
(def- object ((s (slice u8 mut)) (base i64) (a i64) (tag i64) (flags i64) (n i64) (x i64) (y i64)) -> i64
  (let ((p i64 (+ (call-leaf space s base a) (call-leaf used s a))) (id i64 (load-u8 s (+ a (* 3 (call-leaf width))))))
    (put-u64! s p (bit-or (bit-or tag (shl id 8)) (bit-or (shl flags 16) (shl n 32))))
    (if (> n 0) (put-u64! s (+ p 8) x))
    (if (> n 8) (put-u64! s (+ p 16) y))
    (call-leaf word-put s (+ a (* 2 (call-leaf width))) (+ (call-leaf used s a) (bit-and (+ n 15) -8)))
    (return (bit-or (+ p base) tag))))

;; Collect root from the watermark `mark` of the old space, after clearing the forwarding tables.
(def- collect ((s (slice u8 mut)) (base i64) (root i64) (mark i64) (major i64) (out (ptr i64 mut))) -> i64
  (let ((w i64 (call-leaf width)) (i i64 0))
    (while (< i 5)
      (slice-memset! s (- (call-leaf word s (+ 96 (* w (+ 33 i)))) base) 0 (cond ((= i 0) 1024) ((> i 2) 128) (t 256)))
      (set! i (+ i 1)))
    (call-leaf word-put s (+ 195080 (* w 70)) mark)
    (ptr-put-i64! out 0 99)
    (return (call-leaf am_rt_s_gc s base root (call-leaf arena 2) (call-leaf arena (if (= major 0) 3 4)) 43 out))))

;; The word at i of the object a value points at, 0 being its header.
(def- field ((s (slice u8)) (base i64) (v i64) (i i64)) -> i64
  (return (load-u64 s (+ (- (bit-and v -8) base) (* i 8)))))

;; Whether v is a value with this tag and header fields in the space with this arena_id.
(def- has-header ((s (slice u8)) (base i64) (v i64) (tag i64) (id i64) (flags i64) (n i64)) -> i64
  (return (if (and (= (bit-and v 7) tag)
                   (= (call-leaf field s base v 0) (bit-or (bit-or tag (shl id 8)) (bit-or (shl flags 16) (shl n 32))))) 1 0)))

;; 5: values that are no pointers, a shared pair, and strings of every length modulo 8, copied breadth first.
(def- copies ((s (slice u8 mut)) (base i64) (cfg (ptr u32 mut)) (out (ptr i64 mut))) -> i64
  (let ((frame i64 (call-leaf arena 0)) (nur i64 (call-leaf arena 2)) (n i64 0) (v i64 0) (pair i64 0) (root i64 0))
    (call-leaf fresh s base cfg)
    (if (or (!= (call-leaf collect s base -40 0 0 out) 0) (!= (ptr-load-i64 out 0) -40) (!= (call-leaf used s nur) 0)) (return 1))
    (if (or (!= (call-leaf collect s base 1 0 0 out) 0) (!= (ptr-load-i64 out 0) 1)) (return 1))
    (while (< n 17)
      (call-leaf fresh s base cfg)
      (set! v (call-leaf object s base frame 2 0 n (shr 0x6867666564636261 (if (< n 8) (- 64 (* n 8)) 0)) (if (< n 16) 0 0x7877767574737271)))
      (if (= n 0) (set! pair v))
      (set! pair (call-leaf object s base frame 6 0 16 v -8))
      (set! root (call-leaf object s base frame 3 0 16 pair pair))
      (if (!= (call-leaf collect s base root 0 0 out) 0) (return 1))
      (set! root (ptr-load-i64 out 0))
      (if (or (!= root (+ (call-leaf word s nur) 3)) (= (call-leaf has-header s base root 3 2 16 16) 0)) (return 1))
      (set! pair (call-leaf field s base root 1))
      (if (or (!= pair (call-leaf field s base root 2)) (!= pair (+ root 27)) (= (call-leaf has-header s base pair 6 2 16 16) 0)) (return 1))
      (if (or (!= (call-leaf field s base pair 2) -8) (!= (call-leaf field s base pair 1) (+ root 47))) (return 1))
      (if (= (call-leaf has-header s base (call-leaf field s base pair 1) 2 2 16 n) 0) (return 1))
      (if (and (> n 0) (!= (call-leaf field s base (call-leaf field s base pair 1) 1) (call-leaf field s base v 1))) (return 1))
      (if (!= (call-leaf used s nur) (+ 48 (bit-and (+ n 15) -8))) (return 1))
      (set! n (+ n 1)))
    (return 0)))

;; 6: where an object goes. Age 4 and a frozen object move to the old space with all that they refer to, code strings do
;; not, and a minor step leaves the committed old space alone. A struct's first word is not a value.
(def- places ((s (slice u8 mut)) (base i64) (cfg (ptr u32 mut)) (out (ptr i64 mut))) -> i64
  (let ((frame i64 (call-leaf arena 0)) (nur i64 (call-leaf arena 1)) (old i64 (call-leaf arena 3)) (v i64 0) (x i64 0) (r i64 0))
    (call-leaf fresh s base cfg)
    (set! v (call-leaf object s base nur 6 0x30 16 8 16))
    (set! x (call-leaf object s base nur 6 0x40 16 v 24))
    (set! r (call-leaf object s base frame 3 0 16 v x))
    (if (!= (call-leaf collect s base r 0 0 out) 0) (return 1))
    ;; The nursery drains first, so v has a young copy at age 4 and an old one for x.
    (set! r (ptr-load-i64 out 0))
    (if (or (= (call-leaf has-header s base (call-leaf field s base r 1) 6 2 0x40 16) 0) (= (call-leaf has-header s base (call-leaf field s base r 2) 6 3 0xf0 16) 0))
      (return 1))
    (if (= (call-leaf has-header s base (call-leaf field s base (call-leaf field s base r 2) 1) 6 3 0xf0 16) 0) (return 1))
    (if (or (!= (call-leaf used s old) 48) (!= (call-leaf used s (call-leaf arena 2)) 48)) (return 1))
    ;; Frozen, and a struct with an odd type tag.
    (call-leaf fresh s base cfg)
    (set! v (call-leaf object s base frame 4 1 16 0x100000003 (call-leaf object s base frame 2 0 3 0x636261 0)))
    (if (!= (call-leaf collect s base v 0 0 out) 0) (return 1))
    (set! r (ptr-load-i64 out 0))
    (if (or (= (call-leaf has-header s base r 4 3 0xf1 16) 0) (!= (call-leaf field s base r 1) 0x100000003)
            (= (call-leaf has-header s base (call-leaf field s base r 2) 2 3 0xf0 3) 0))
      (return 1))
    ;; Both code slots, with the frozen flag that am_rt_const_str sets.
    (call-leaf fresh s base cfg)
    (set! v (call-leaf object s base (call-leaf code-arena 0) 2 1 1 0x61 0))
    (set! x (call-leaf object s base (call-leaf code-arena 1) 2 1 1 0x62 0))
    (if (!= (call-leaf collect s base (call-leaf object s base frame 6 0 16 v x) 0 0 out) 0) (return 1))
    (set! r (ptr-load-i64 out 0))
    (if (or (= (call-leaf has-header s base (call-leaf field s base r 1) 2 2 16 1) 0) (!= (call-leaf field s base (call-leaf field s base r 1) 1) 0x61)
            (= (call-leaf has-header s base (call-leaf field s base r 2) 2 2 16 1) 0) (!= (call-leaf field s base (call-leaf field s base r 2) 1) 0x62))
      (return 1))
    ;; The old space, in a minor and in a major step.
    (call-leaf fresh s base cfg)
    (set! x (call-leaf object s base old 2 0xf0 2 0x6261 0))
    (set! v (call-leaf object s base old 6 0xf1 16 x 1))
    (set! r (call-leaf object s base frame 3 0 16 v x))
    (if (!= (call-leaf collect s base r 40 0 out) 0) (return 1))
    (if (or (!= (call-leaf field s base (ptr-load-i64 out 0) 1) v) (!= (call-leaf field s base (ptr-load-i64 out 0) 2) x)) (return 1))
    (if (!= (call-leaf used s old) 40) (return 1))
    (if (!= (call-leaf collect s base r 16 0 out) -1) (return 1))
    (call-leaf word-put s (+ (call-leaf arena 2) (* 2 (call-leaf width))) 0)
    (if (!= (call-leaf collect s base r 40 1 out) 0) (return 1))
    (set! r (ptr-load-i64 out 0))
    (if (or (= (call-leaf has-header s base (call-leaf field s base r 1) 6 4 0xf1 16) 0) (= (call-leaf has-header s base (call-leaf field s base r 2) 2 4 0xf0 2) 0)
            (!= (call-leaf field s base (call-leaf field s base r 1) 1) (call-leaf field s base r 2)) (!= (call-leaf used s (call-leaf arena 4)) 40))
      (return 1))
    (return 0)))

;; Collect v, which must fail with rc both as the root and inside a vector.
(def- refused ((s (slice u8 mut)) (base i64) (v i64) (out (ptr i64 mut))) -> i64
  (let ((nur i64 (+ (call-leaf arena 2) (* 2 (call-leaf width)))))
    (if (!= (call-leaf collect s base v 0 0 out) -1) (return 0))
    (call-leaf word-put s nur 0)
    (if (!= (call-leaf collect s base (call-leaf object s base (call-leaf arena 0) 3 0 8 v 0) 0 0 out) -1) (return 0))
    (call-leaf word-put s nur 0)
    (return 1)))

;; 7: pointers without provenance, then a full nursery and a full old space.
(def- refusals ((s (slice u8 mut)) (base i64) (cfg (ptr u32 mut)) (out (ptr i64 mut))) -> i64
  (let ((frame i64 (call-leaf arena 0)) (w i64 (call-leaf width)) (v i64 0) (p i64 0) (i i64 0) (n i64 (call-leaf fresh s base cfg)))
    (set! v (call-leaf object s base frame 6 0 16 8 8))
    (set! p (- (bit-and v -8) base))
    ;; Another tag, below and beyond the slab, no object, and the free part of the frame.
    (while (< i 10)
      (if (= (call-leaf refused s base
               (cond ((= i 0) (- v 3)) ((= i 1) (- base 6)) ((= i 2) 6) ((= i 3) (+ (+ base (len s)) 6)) ((= i 4) (+ (+ base (- (len s) 8)) 6))
                     ((= i 5) 0x7ffffffffffffffe) ((= i 6) (+ v 8)) ((= i 7) (+ v 512)) ((= i 8) -2) (t (- (+ v 4294967296) 0))) out) 0)
        (return 1))
      (set! i (+ i 1)))
    ;; Headers that belong elsewhere: the inactive spaces, unknown ones and sizes that do not fit the tag.
    (set! i 0)
    (while (< i 11)
      (put-u64! s p (table-ref Forged i))
      (if (= (call-leaf refused s base (bit-or (+ p base) (bit-and (table-ref Forged i) 7)) out) 0) (return 1))
      (set! i (+ i 1)))
    ;; A copy in a space that is not a source.
    (if (= (call-leaf refused s base (call-leaf object s base (call-leaf arena 4) 6 0 16 8 8) out) 0) (return 1))
    ;; The nursery holds 256 bytes and the old space 512.
    (call-leaf fresh s base cfg)
    (if (!= (call-leaf collect s base (call-leaf object s base frame 2 0 248 1 1) 0 0 out) 0) (return 1))
    (if (!= (call-leaf used s (call-leaf arena 2)) 256) (return 1))
    (call-leaf word-put s (+ (call-leaf arena 2) (* 2 w)) 0)
    (if (!= (call-leaf collect s base (call-leaf object s base frame 2 0 249 1 1) 0 0 out) -7) (return 1))
    (call-leaf fresh s base cfg)
    (if (!= (call-leaf collect s base (call-leaf object s base frame 2 1 504 1 1) 0 0 out) 0) (return 1))
    (call-leaf fresh s base cfg)
    (if (!= (call-leaf collect s base (call-leaf object s base frame 2 1 505 1 1) 0 0 out) -7) (return 1))
    (return (if (> n 197936) 0 1))))

;; Headers of a pair at the start of the frame: arena_id 1, 2, 4, 6 and 255, a vector of 12 and of 24 bytes, a pair of 8,
;; a struct without fields and one with the wrong count, and a view node.
(const-table Forged (array u64 11)
  (0x1000000106 0x1000000206 0x1000000406 0x1000000606 0x100000ff06 0xc00000003 0x40000000003 0x800000006 0x4 0x1000000004 0x1000000005))

;; 8: an empty string in the last 8 bytes of a slab, behind 48 bytes in a code arena of 64. A header there with a payload
;; and a struct without one are no objects, and nothing may read past them.
(def- tail ((s (slice u8 mut)) (base i64) (cfg (ptr u32 mut)) (out (ptr i64 mut))) -> i64
  (let ((code i64 (call-leaf code-arena 1)) (size i64 (if (= (call-leaf width) 8) 197936 197600)) (n i64 0) (v i64 0))
    (call-leaf config cfg 4)
    (ptr-put-u32! cfg 15 64)
    (slice-memset! s 0 0 (len s))
    (set! n (call-leaf am_rt_s_slab_plan s base cfg size 0x100000))
    (slice-sub slab s 0 n)
    (call-leaf object slab base code 2 1 48 0x61 0x62)
    (set! v (call-leaf object slab base code 2 1 0 0 0))
    (if (!= v (+ (+ base (- n 8)) 2)) (return 1))
    (if (!= (call-leaf collect slab base v 0 0 out) 0) (return 1))
    (if (= (call-leaf has-header slab base (ptr-load-i64 out 0) 2 2 16 0) 0) (return 1))
    (if (!= (call-leaf used slab (call-leaf arena 2)) 8) (return 1))
    (put-u64! slab (- n 8) 0x100000502)
    (if (!= (call-leaf collect slab base v 0 0 out) -1) (return 1))
    (put-u64! slab (- n 8) 0x504)
    (return (if (= (call-leaf collect slab base (+ v 2) 0 0 out) -1) 0 1))))

;; 13: a source arena with used = 65,536 bytes (above the u16 ceiling), evacuating live strings from offset 0 and from
;; the top 16 bytes at offset 65,520. Narrowing the Wasm32 used load from load-u32 to load-u16 wraps 65,536 to 0.
(def- large-used ((s (slice u8 mut)) (base i64) (cfg (ptr u32 mut)) (out (ptr i64 mut))) -> i64
  (let* ((frame i64 (call-leaf arena 0)) (w i64 (call-leaf width)) (size i64 (if (= w 8) 197936 197600)) (v i64 0))
    (slice-memset! s 0 0 (len s))
    (call-leaf config cfg 4)
    (ptr-put-u32! cfg 0 65536)
    (if (> (call-leaf am_rt_s_slab_plan s base cfg size 0x100000) (len s)) (return 1))
    (set! v (call-leaf object s base frame 2 0 5 0x6f6c6c6568 0))
    (call-leaf word-put s (+ frame (* 2 w)) 65536)
    (if (!= (call-leaf collect s base v 0 0 out) 0) (return 1))
    (if (or (= (call-leaf has-header s base (ptr-load-i64 out 0) 2 2 16 5) 0)
            (!= (call-leaf field s base (ptr-load-i64 out 0) 1) 0x6f6c6c6568)
            (!= (call-leaf used s (call-leaf arena 2)) 16))
      (return 1))
    (slice-memset! s 0 0 (len s))
    (if (> (call-leaf am_rt_s_slab_plan s base cfg size 0x100000) (len s)) (return 1))
    (call-leaf word-put s (+ frame (* 2 w)) 65520)
    (set! v (call-leaf object s base frame 2 0 5 0x646c726f77 0))
    (if (!= (call-leaf used s frame) 65536) (return 1))
    (if (!= (call-leaf collect s base v 0 0 out) 0) (return 1))
    (if (or (= (call-leaf has-header s base (ptr-load-i64 out 0) 2 2 16 5) 0)
            (!= (call-leaf field s base (ptr-load-i64 out 0) 1) 0x646c726f77)
            (!= (call-leaf used s (call-leaf arena 2)) 16))
      (return 1))
    (return 0)))

;; Run family k, 1 to 13: 0 when every value is right. 9 to 12 are 5 to 8 at an address that is negative in 64 bits.
;; Family 13 covers a source arena with 65,536 used bytes. s has 393,216 bytes and is clear, cfg and limit 68, out 24,
;; keys 2,000 and table 1,024.
(def am_rt_t_slab ((k i64) (s (slice u8 mut)) (none (slice u8 mut)) (cfg (ptr u32 mut)) (limit (ptr u32 mut)) (out (ptr i64 mut))
                   (keys (slice u8 mut)) (table (slice u8 mut))) -> i64
  (let ((base i64 (cond ((<= k 8) 4096) ((= (call-leaf width) 8) 0xb400007a00000000) (t 0xb4000000))))
    (if (= k 13) (return (call-leaf large-used s 4096 cfg out)))
    (if (> k 8) (set! k (- k 4)))
    (cond
      ((= k 1) (return (call-leaf configs cfg limit)))
      ((= k 2) (return (call-leaf plans s none cfg out)))
      ((= k 3) (return (call-leaf lookups keys table none)))
      ((= k 4)
        (slice-sub nodes s 0 43200)
        (return (call-leaf lists nodes keys table)))
      ((= k 5) (return (call-leaf copies s base cfg out)))
      ((= k 6) (return (call-leaf places s base cfg out)))
      ((= k 7) (return (call-leaf refusals s base cfg out))))
    (return (call-leaf tail s base cfg out))))
