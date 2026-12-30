;;; Pure kernels of the AlienTouch runtime (am_runtime.c): the slab plan, the copying GC and the index tables.
;;;
;;; The planner and the GC see one slab. s is that slab, AmApp first and every buffer behind it, and base is its address,
;;; so a pointer is an offset into s once base is taken off, and every access is checked against the slab. am_runtime.c
;;; pins the layout. An offset is k + n*w for a pointer of w bytes. All ones in a usize, shifted right by 32, are 0 only on
;;; Wasm32, which makes w a constant to the compiler.

;; Read the size_t or pointer at off.
(def- word ((s (slice u8)) (off i64)) -> i64
  (let ((ones usize 0xffffffffffffffff))
    (return (if (= (shr ones 32) 0) (load-u32 s off) (load-u64 s off)))))

;; Write the size_t or pointer at off. No leaf here calls it, because the call costs more code than a store in place. The
;; cases of slab_leaf_cases.als build their arenas with it, and --gc-sections drops it from the Wasm modules.
(def- word-put ((s (slice u8 mut)) (off i64) (v i64)) -> i64
  (let ((ones usize 0xffffffffffffffff))
    (if (= (shr ones 32) 0) (put-u32! s off v) (put-u64! s off v))
    (return 0)))

;; Copy the object behind the pointer v into its destination space, once, and return the pointer to the copy. nur and
;; old are the AmArena offsets of the destinations. from has a bit per source arena_id, and bit 6 for a referrer in
;; the old space. Return -1 for a pointer without provenance and -7 when the destination is full. No pointer has the low
;; bits of either. Its sign says nothing, because a tagged heap sets the top byte of an address.
(def- gc-evac ((s (slice u8 mut)) (base i64) (v i64) (nur i64) (old i64) (from i64)) -> i64
  (let ((ones usize 0xffffffffffffffff) (tag i64 (bit-and v 7)) (p i64 0) (w i64 4))
    (if (!= (shr ones 32) 0) (set! w 8))
    (set! p (- (- v tag) base))
    (if (u> p (- (len s) 8)) (return -1))
    ;; An empty string is only a header, which may end the slab, so a struct proves its payload before its count is read.
    ;; The header names its arena, so there is nothing to search. A test of w folds away. Every load and store is in
    ;; place, because calls slow a Wasm32 turn that rebuilds its State by 7% to 8%.
    (let* ((h i64 (load-u64 s p)) (n i64 (shr h 32)) (id i64 (bit-and (shr h 8) 255)) (table i64 (shr (+ id 1) 1))
           (a i64 (+ (+ 96 (* w 4)) (* id (* w 4)))) (off i64 0) (used i64 0) (to i64 0))
      (if (or (!= (bit-and h 255) tag) (= (bit-and (shr from id) 1) 0) (> id 5)) (return -1))
      (set! h (bit-and (shr h 16) 0xf1))
      (if (= id 5)
        (progn
          ;; Code strings have no age. The second slot's lie above the first's. An AOT-only host has no second slot.
          (set! h 0)
          (set! a (+ 192784 (* w 66)))
          (set! table 4)
          (if (u> (- (if (= w 8) (load-u64 s a) (load-u32 s a)) base) p)
            (progn (set! a (+ 192720 (* w 52))) (set! table 3)))))
      (set! off (- p (- (if (= w 8) (load-u64 s a) (load-u32 s a)) base)))
      (set! used (if (= a old) (+ 195080 (* w 70)) (+ a (* w 2))))
      (set! used (if (= w 8) (load-u64 s used) (load-u32 s used)))
      (if (or (u>= off used) (> (+ (+ off 8) n) used)
              (!= n (cond ((= tag 2) n) ((= tag 6) 16) ((= tag 3) (bit-and n -8))
                          ((= tag 4) (if (u< n 8) -1 (+ 8 (shl (load-u32 s (+ p 12)) 3)))) (t -1))))
        (return -1))
      ;; Committed old objects stay in place in a minor step.
      (if (= a old) (return v))
      ;; An old object, a frozen or aged one and one that the old space refers to go to the old space for good.
      (set! a (+ (+ 96 (* w 33)) (* w table)))
      (set! a (+ (- (if (= w 8) (load-u64 s a) (load-u32 s a)) base) off))
      (if (or (= table 2) (!= (bit-or (bit-and h 0xc1) (bit-and from 64)) 0))
        (progn
          (set! a (if (= table 2) (- a (shr off 1)) (+ a 4)))
          (set! nur old)
          (set! h (bit-or (bit-and h 1) 0xe0))))
      (set! used (load-u32 s a))
      ;; d is the AmArena of the destination, checked once. It has 16 bytes on Wasm32, with more of the AmApp behind it.
      (slice-sub d s nur 32)
      (set! to (if (= w 8) (load-u64 d 0) (load-u32 d 0)))
      (if (= used 0)
        (let ((end i64 (bit-and (+ n 15) -8)) (i i64 8))
          (set! h (bit-or (bit-or tag (shl (load-u8 d (* w 3)) 8)) (bit-or (shl (+ h 16) 16) (shl n 32))))
          (set! off (if (= w 8) (load-u64 d 16) (load-u32 d 8)))
          (if (> end (- (if (= w 8) (load-u64 d 8) (load-u32 d 4)) off)) (return -7))
          ;; The sum is at most cap, so 32 bits hold it on Wasm32. A forwarding word counts from 1 in units of 8 bytes, and
          ;; only a slab of 32 GiB could overflow it.
          (if (= w 8) (put-u64! d 16 (+ off end)) (put-u32! d 8 (bit-and (+ off end) 0xffffffff)))
          (set! used (+ (shr off 3) 1))
          (if (= w 8) (put-u32! s a (bit-and used 0xffffffff)) (put-u32! s a used))
          (set! off (+ off (- to base)))
          (put-u64! s off h)
          ;; Every allocator clears the bytes that pad a string.
          (while (< i end)
            (put-u64! s (+ off i) (load-u64 s (+ p i)))
            (set! i (+ i 8)))))
      (return (+ (- (+ to (shl used 3)) 8) tag)))))

;; Copy everything that root reaches, breadth first, to the empty nursery at nur and above the end of the old space at
;; old. The nursery drains before the old space, whose objects only refer to the old space. The caller has cleared the
;; forwarding words. Return 0 and write the new root, or return a status that leaves partial copies behind.
(def am_rt_s_gc ((s (slice u8 mut)) (base i64) (root i64) (nur i64) (old i64) (from i64) (out (ptr i64 mut))) -> i64
  (let* ((ones usize 0xffffffffffffffff) (a i64 nur) (used i64 (if (= (shr ones 32) 0) 8 16))
         (mark i64 (call-leaf word s (+ old used))) (to i64 0) (at i64 0))
    (if (u<= (- (bit-and root 7) 2) 4)
      (progn
        (set! root (call-leaf gc-evac s base root nur old from))
        (if (or (= root -1) (= root -7)) (return root))))
    (set! to (- (call-leaf word s nur) base))
    (set! at to)
    ;; Evacuate what the copies in the destination at a refer to, from the offset at to its moving end.
    (while (= 0 0)
      (if (>= at (+ to (call-leaf word s (+ a used))))
        (progn
          (if (= a old)
            (progn
              (ptr-put-i64! out 0 root)
              (return 0)))
          (set! a old)
          (set! to (- (call-leaf word s a) base))
          (set! at (+ to mark))
          (set! from (+ from 64))
          (continue)))
      (let* ((h i64 (load-u64 s at)) (i i64 (+ at (if (= (bit-and h 7) 4) 16 8))))
        (set! at (+ at (bit-and (+ (shr h 32) 15) -8)))
        (if (!= (bit-and h 7) 2)
          (while (< i at)
            (let ((v i64 (load-u64 s i)))
              (if (u<= (- (bit-and v 7) 2) 4)
                (progn
                  (set! v (call-leaf gc-evac s base v nur old from))
                  (if (or (= v -1) (= v -7)) (return v))
                  (put-u64! s i v))))
            (set! i (+ i 8))))))
    (return 0)))

;; Check that every size of an AmSlabConfig lies between its least useful value and its limit. A release build skips the
;; reload buffer. The entry limit is free, because it must stay below the slot count. The first constant has the least
;; values of the first eight sizes, a byte for each.
(def am_rt_s_slab_valid ((cfg (ptr u32)) (limit (ptr u32)) (dev i64)) -> i64
  (if (ptr-null? cfg) (return 0))
  (let ((i i64 0))
    (while (< i 17)
      (let ((v i64 (ptr-load-u32 cfg i))
            (low i64 (cond ((< i 8) (bit-and (shr 0x2cd0101401010101 (shl i 3)) 255)) ((= i 12) 80) (t 1))))
        (if (and (or (!= i 11) (!= dev 0)) (or (< v low) (and (!= i 9) (> v (ptr-load-u32 limit i)))))
          (return 0)))
      (set! i (+ i 1)))
    (let ((slots i64 (ptr-load-u32 cfg 8)))
      (return (if (and (= (bit-and (ptr-load-u32 cfg 6) 7) 0) (= (bit-and slots (- slots 1)) 0) (< (ptr-load-u32 cfg 9) slots))
                1 0)))))

(const-table Rows (array u8 29) (0 1 1 2 2 3 4 5 6 6 7 32 33 66 47 47 16 11 136 10 160 12 109 110 15 12 109 110 15))
;; Lay out the buffers behind an AmApp of size bytes, each on a 64-byte boundary, and return the size of the slab. When
;; s is not null, it is the cleared AmApp, and its arenas and pointers are set. skip has a bit for each row to leave out:
;; 0 to 5 arenas, 6 to 19 pointers from patch_buf to mcache_pool, 20 vm_regs, and per code slot 21 and 25 bc, 22 and 26
;; consts, 23 and 27 strs, 24 and 28 str_arena. A row is a byte: 5 bits of config field and 3 of unit, where 1 rounds
;; down to a multiple of 8, 2 also halves that, 3 counts AmVals, 4 cache entries, and 5 is the register file.
;; The constant of n has the bytes per unit. An arena is 4 words, a pointer 1, and the second code slot is 64 bytes and 14
;; words behind the first.
(def am_rt_s_slab_plan ((s (slice u8 mut)) (base i64) (cfg (ptr u32)) (size i64) (skip i64)) -> i64
  (let ((ones usize 0xffffffffffffffff) (w i64 4) (i i64 0) (off i64 (bit-and (+ size 63) -64)))
    (if (!= (shr ones 32) 0) (set! w 8))
    (while (< i 29)
      (let* ((row i64 (table-ref Rows i))
             (unit i64 (shr row 5))
             (n i64 (ptr-load-u32 cfg (bit-and row 31))))
        (if (u<= (- unit 1) 1) (set! n (shl (shr n 3) (- 4 unit))))
        (if (= unit 5) (set! n 131584))
        (set! n (* n (bit-and (shr 0x12808010101 (shl unit 3)) 255)))
        (if (= (bit-and (shr skip i) 1) 0)
          (progn
            (if (not (slice-null? s))
              (let ((at i64 (+ (* w (if (< i 6) (* i 4) (+ i 18)))
                             (cond ((< i 20) (+ 96 (* w 4))) ((= i 20) (+ 20600 (* w 4)))
                                   (t (+ (+ (+ 192672 (* w 7)) (if (< i 25) 0 (+ 64 (* w 10)))) (if (= (bit-and i 3) 1) 0 (+ 48 (* w 3)))))))))
                (slice-sub d s at 32)
                (if (= w 8) (put-u64! d 0 (+ base off)) (put-u32! d 0 (bit-and (+ base off) 0xffffffff)))
                (if (!= (bit-and (shr 0x1100003f i) 1) 0)
                  (progn
                    (if (= w 8) (put-u64! d 8 n) (put-u32! d 4 (bit-and n 0xffffffff)))
                    (put-u8! d (* w 3) (if (< i 5) i (+ 5 (if (= i 5) 1 0))))))))
            (set! off (bit-and (+ (+ off n) 63) -64)))))
      (set! i (+ i 1)))
    (return off)))

;;; Index tables. ht has a power of two of u32 slots, each 0 or the number of a record, counted from 1. Offsets into it are
;;; bytes, so its mask is its last slot. One call indexes every record, so none costs a call.

;; Count the lazy lists among the nodes of a tree, and write the numbers of the first ones to found while they fit. Most
;; of the time goes into reading the nodes, so the index should not have to do it again. No slab reaches 2 GiB, and the
;; limit proves every offset once for the whole loop. Wasm32 trades the second pass for smaller code and leaves found alone.
(def am_rt_s_lists ((nodes (slice u8)) (found (slice u8 mut))) -> i64
  (let ((ones usize 0xffffffffffffffff) (i i64 0) (at i64 0) (to i64 0))
    (if (or (u> (len nodes) 0x7fffffff) (u> (len found) 0x7fffffff)) (return 0))
    (while (<= at (- (len nodes) 144))
      (while (and (<= at (- (len nodes) 144)) (!= (load-u8 nodes (+ at 32)) 9))
        (set! i (+ i 1))
        (set! at (+ at 144)))
      (if (<= at (- (len nodes) 144))
        (progn
          (set! i (+ i 1))
          (set! at (+ at 144))
          (if (and (!= (shr ones 32) 0) (<= to (- (len found) 4))) (put-u32! found to (bit-and i 0xffffffff)))
          (set! to (+ to 4)))))
    (return (shr to 2))))

;; Index n records by a u32 key. keys starts at the first key and has one every stride bytes. A repeated key keeps all of
;; its records, and a probe finds the one indexed first: the first record if step is 1, and the last if it is -1. found is
;; null, or has the numbers of the records to index: the lazy lists of a tree. Where it ends the search goes on, so keys
;; then starts at a kind, 8 bytes before list_id. At least half of a table stays empty, but no probe looks at a slot twice, so a full table
;; ends it with -7. Otherwise return 0.
(def am_rt_s_index ((ht (slice u8 mut)) (keys (slice u8)) (stride i64) (n i64) (step i64) (found (slice u8))) -> i64
  (let ((ones usize 0xffffffffffffffff) (i i64 (if (< step 0) (+ n 1) 0)) (k i64 0) (mask i64 (- (len ht) 4))
        (at i64 (if (slice-null? found) 0 8)))
    (while (< k n)
      (set! i (+ i step))
      (if (not (slice-null? found))
        (if (and (!= (shr ones 32) 0) (<= (shl k 2) (- (len found) 4)))
          (set! i (load-u32 found (shl k 2)))
          (while (!= (load-u8 keys (- (* i 144) 144)) 9)
            (set! i (+ i 1)))))
      (set! k (+ k 1))
      (let ((slot i64 (bit-and (* (load-u32 keys (+ (* (- i 1) stride) at)) 10617743044) mask)) (left i64 mask))
        (while (!= (load-u32 ht slot) 0)
          (if (<= left 0) (return -7))
          (set! left (- left 4))
          (set! slot (bit-and (+ slot 4) mask)))
        (put-u32! ht slot (bit-and i 0xffffffff))))
    (return 0)))
