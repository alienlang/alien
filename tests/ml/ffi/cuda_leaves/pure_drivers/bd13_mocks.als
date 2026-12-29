;;; tests/ml/ffi/cuda_leaves/pure_drivers/bd13_mocks.als
;;; CUDA, cuBLAS and NCCL entry points that the BD13 driver puts into the runtime's function tables. Each one records its
;;; arguments, counts the call and returns the fault that the driver asked for. bd13_kit.aln names the tables, counters and faults.
;;;
;;; Every handle and device address has the top byte that setting 22 holds in place: 0 in one pass of the driver, and 0xb4, like a
;;; tagged ARM64 address, in the other. A mock that gets one back with another top byte adds 1 to the count of bad calls, which must
;;; stay 0.
;;;
;;; Build: --alien-s --allow-static-mut --allow-fp-simd --verify-ir --allow-extern-leaf memcpy:3,strcmp:2,getcontext:2:b1.

(extern-leaf c-memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c-strcmp "strcmp" ((a i64) (b i64)) -> i64)
(extern-leaf c-getcontext "getcontext" ((uc (slice u8 mut) :borrowed)) -> i64)

;; Five tables of 64 rows of 32 words, counters, faults, the first 512 bytes of the last upload, and the registers of a GEMM call.
(static-buf rows 81920 :align 8)
(static-buf counts 256 :align 8)
(static-buf faults 256 :align 8)
(static-buf snap 512 :align 8)
(static-buf uc 4608 :align 16)
(static-data bases (array u64 2) ((static-addr rows) (static-addr snap)) :ro)
(static-i64 next-dev 0x10000000)

;; Parameters of the pack kernel, of the 9 LoRA kernels from 0x200 and of the 19 DCN kernels from 0x400.
(const-table lora-params (array u8 9) (9 19 14 10 9 6 3 10 12))
(const-table dcn-params (array u8 19) (8 8 15 15 15 15 7 7 7 10 10 10 10 10 10 15 15 24 24))

;; Typed views of an address.
(def- p64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- p32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- pf32 ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))
;; Loads and stores one 64-bit word.
(def- get64 ((a i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf p64 a) (return (ptr-load-u64 p z))))
(def- put64 ((a i64) (v i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf p64 a) (ptr-put-u64! p z v) (return 0)))
;; Loads and stores one 32-bit word.
(def- get32 ((a i64)) -> i64 (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf p32 a) (return (ptr-load-u32 p z))))
(def- put32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf p32 a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
;; A C int or unsigned argument without the upper half of its register.
(def- low ((v i64)) -> i64 (return (bit-and v 0xffffffff)))

;; ---- State that the driver reads and sets ----

;; Counter i, below 32.
(def bd13_count ((i i64)) -> i64 (return (load-u64 counts (shl (bit-and i 31) 3))))
;; Adds 1 to counter i and returns its old value.
(def- tick ((i i64)) -> i64
  (let ((at i64 (shl (bit-and i 31) 3)))
    (put-u64! counts at (+ (load-u64 counts at) 1))
    (return (- (load-u64 counts at) 1))))
;; Fault i, below 32, and its setter.
(def- fault ((i i64)) -> i64 (return (load-u64 faults (shl (bit-and i 31) 3))))
(def bd13_fault ((i i64) (v i64)) -> i64 (put-u64! faults (shl (bit-and i 31) 3) v) (return 0))
;; Word j of row i of table tab.
(def- cell ((tab i64) (i i64) (j i64)) -> i64 (return (+ (table-ref bases 0)
                                                         (+ (* tab 16384) (+ (shl (bit-and i 63) 8) (shl (bit-and j 31) 3))))))
(def bd13_word ((tab i64) (i i64) (j i64)) -> i64
  (if (u>= tab 5) (return 0))
  (return (call-leaf get64 (call-leaf cell tab i j))))
;; Word i of the last upload.
(def bd13_snap ((i i64)) -> i64 (return (load-u64 snap (shl (bit-and i 63) 3))))
;; Zeroes buffer b.
(def- clear ((b (slice u8 mut))) -> i64
  (let ((i i64 0)) (while (< i (len b)) (put! b i 0) (set! i (+ i 1))) (return 0)))
;; Forgets every call. The first 16 faults go back to 0; the others are settings, and allocation goes on after the last block.
(def bd13_reset () -> i64
  (call-leaf clear rows)
  (call-leaf clear counts)
  (call-leaf clear snap)
  (let ((once (slice u8 mut) (slice-sub faults 0 128)))
    (call-leaf clear once))
  (put-u64! faults 0 -1)
  (return 0))

;; The top byte of every address and handle, in place.
(def bd13_top () -> i64 (return (call-leaf fault 22)))
;; Counts a bad call unless v is 0 or has that top byte. Returns v.
(def- tagged ((v i64)) -> i64
  (if (and (!= v 0) (!= (shr v 56) (shr (call-leaf bd13_top) 56))) (call-leaf tick 5))
  (return v))
;; Adds a row of seven words to table tab, whose counter is tab too, while the table has room.
(def- note ((tab i64) (a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64)) -> i64
  (let ((i i64 (call-leaf tick tab)))
    (if (>= i 64) (return -1))
    (call-leaf put64 (call-leaf cell tab i 0) a) (call-leaf put64 (call-leaf cell tab i 1) b) (call-leaf put64
                                                                                                         (call-leaf cell tab i
                                                                                                                    2) c)
    (call-leaf put64 (call-leaf cell tab i 3) d) (call-leaf put64 (call-leaf cell tab i 4) e) (call-leaf put64
                                                                                                         (call-leaf cell tab i
                                                                                                                    5) f)
    (call-leaf put64 (call-leaf cell tab i 6) g)
    (return i)))

;; ---- CUDA ----

;; How many parameters kernel fn takes, or -1 for a handle that names none.
(def- params-of ((fn i64)) -> i64
  (let ((v i64 (- fn (call-leaf bd13_top))))
    (if (= v 0xf1) (return 1))
    (if (u< (- v 0x200) 9) (return (table-ref lora-params (- v 0x200))))
    (if (u< (- v 0x400) 19) (return (table-ref dcn-params (- v 0x400))))
    (return -1)))
;; Records the launch and the value behind each parameter. It fails when its number is fault 0.
(def bd13_launch ((fn i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (s i64) (params i64) (extra i64))
  -> i64
  (let* ((n i64 (call-leaf params-of fn)) (j i64 0)
        (i i64 (call-leaf note 0 fn (call-leaf low gx) (call-leaf low gy) (call-leaf low bx) (call-leaf low by)
                          (call-leaf tagged s) 0)))
   (if (or (< n 0) (= params 0)) (call-leaf tick 5))
   (while (and (< j n) (>= i 0) (!= params 0))
     (let ((cell-of i64 (call-leaf get64 (+ params (shl j 3)))))
       (if (= cell-of 0) (progn (call-leaf tick 5) (break)))
       (call-leaf put64 (call-leaf cell 0 i (+ j 8)) (call-leaf get64 cell-of)))
     (set! j (+ j 1)))
   (return (if (= i (call-leaf fault 0)) 1 0))))
;; A memset or a copy that fails is not recorded.
(def bd13_memset32 ((p i64) (v i64) (n i64) (s i64)) -> i64
  (if (!= (call-leaf fault 3) 0) (return (call-leaf fault 3)))
  (call-leaf note 2 (call-leaf tagged p) (call-leaf low v) n (call-leaf tagged s) 0 0 0)
  (return 0))
(def bd13_copy_d2d ((d i64) (from i64) (n i64) (s i64)) -> i64
  (if (!= (call-leaf fault 4) 0) (return (call-leaf fault 4)))
  (call-leaf note 4 (call-leaf tagged d) (call-leaf tagged from) n (call-leaf tagged s) 0 0 0)
  (return 0))
;; An upload keeps its destination, its stream and its first bytes.
(def bd13_copy_h2d ((d i64) (from i64) (n i64) (s i64)) -> i64
  (call-leaf tick 6)
  (put-u64! counts 128 (call-leaf tagged d))
  (put-u64! counts 136 (call-leaf tagged s))
  (call-leaf c-memcpy (table-ref bases 1) from (if (u< n 512) n 512))
  (return 0))
;; Blocks are 256-byte aligned, with an unused page after each.
(def bd13_alloc ((out i64) (n i64)) -> i64
  (let ((p i64 (bit-and (+ (static-get next-dev) 255) -256)))
   (call-leaf put64 out (+ (call-leaf bd13_top) p))
   (static-set! next-dev (+ p (+ (bit-and (+ n 4095) -4096) 4096)))
   (call-leaf tick 7)
   (return 0)))
(def bd13_free ((p i64)) -> i64
  (if (!= (call-leaf tagged p) 0) (call-leaf tick 8))
  (return 0))

(def bd13_event_create ((e i64) (flags i64)) -> i64 (return (call-leaf put64 e (+ (call-leaf bd13_top) 0xe100))))
(def bd13_event_record ((e i64) (s i64)) -> i64
  (call-leaf tagged e) (call-leaf tagged s) (call-leaf tick 9)
  (return (call-leaf fault 1)))
(def bd13_event_mark ((e i64) (s i64) (flags i64)) -> i64
  (call-leaf tagged e) (call-leaf tagged s) (return 0))
(def bd13_event_query ((e i64)) -> i64 (call-leaf tagged e) (return (call-leaf fault 2)))
(def bd13_event_sync ((e i64)) -> i64 (call-leaf tagged e) (return 0))
(def bd13_event_destroy ((e i64)) -> i64 (call-leaf tagged e) (return 0))
(def bd13_stream_create ((s i64) (flags i64)) -> i64 (return (call-leaf put64 s (+ (call-leaf bd13_top) 0x52))))
(def bd13_stream_destroy ((s i64)) -> i64 (call-leaf tagged s) (call-leaf tick 10) (return 0))
(def bd13_stream_query ((s i64)) -> i64 (call-leaf tagged s) (return (call-leaf fault 5)))
(def bd13_stream_sync ((s i64)) -> i64 (call-leaf tagged s) (return 0))
(def bd13_stream_wait ((s i64) (e i64) (flags i64)) -> i64
  (call-leaf tagged s) (call-leaf tagged e) (call-leaf tick 11) (return 0))
(def bd13_capture_mode ((m i64)) -> i64 (return 0))

;; Fault 6 fails the load. A loaded module is always 0xd0.
(def bd13_module_load ((m i64) (ptx i64) (n i64) (opts i64) (vals i64)) -> i64
  (call-leaf tick 12)
  (if (!= (call-leaf fault 6) 0) (return (call-leaf fault 6)))
  (return (call-leaf put64 m (+ (call-leaf bd13_top) 0xd0))))
(def bd13_module_unload ((m i64)) -> i64 (call-leaf tagged m) (call-leaf tick 13) (return 0))
;; Kernel i of the 19 names that setting 16 points to is 0x400 + i. Any other name gives a null handle.
(def bd13_module_function ((f i64) (m i64) (name i64)) -> i64
  (let ((i i64 0))
   (call-leaf tagged m)
   (call-leaf put64 f 0)
   (while (< i 19)
     (if (= (call-leaf low (call-leaf c-strcmp (call-leaf get64 (+ (call-leaf fault 16) (shl i 3))) name)) 0)
       (call-leaf put64 f (+ (call-leaf bd13_top) (+ 0x400 i))))
     (set! i (+ i 1)))
   (return 0)))

;; ---- cuBLAS ----

;; Completes row i of the GEMM table and returns 0.
(def- gemm-rest ((i i64) (at-t i64) (lda i64) (b i64) (bt i64) (ldb i64) (be i64) (c i64) (ct i64) (ldc i64)) -> i64
  (if (< i 0) (return 0))
  (call-leaf put64 (call-leaf cell 1 i 7) (call-leaf low at-t)) (call-leaf put64 (call-leaf cell 1 i 8) (call-leaf low lda))
  (call-leaf put64 (call-leaf cell 1 i 9) (call-leaf tagged b)) (call-leaf put64 (call-leaf cell 1 i 10) (call-leaf low bt))
  (call-leaf put64 (call-leaf cell 1 i 11) (call-leaf low ldb)) (call-leaf put64 (call-leaf cell 1 i 12) (call-leaf get32 be))
  (call-leaf put64 (call-leaf cell 1 i 13) (call-leaf tagged c)) (call-leaf put64 (call-leaf cell 1 i 14) (call-leaf low ct))
  (call-leaf put64 (call-leaf cell 1 i 15) (call-leaf low ldc))
  (return 0))
;; Starts a row with the arguments that every ABI passes alike. Returns its number.
(def- gemm-row ((h i64) (ta i64) (tb i64) (m i64) (n i64) (k i64) (al i64) (a i64)) -> i64
  (call-leaf tagged h)
  (return (call-leaf note 1 (call-leaf low ta) (call-leaf low tb) (call-leaf low m) (call-leaf low n) (call-leaf low k)
                     (call-leaf get32 al)
                     (call-leaf tagged a))))
;; cublasGemmEx has 19 arguments and a leaf at most 16. The 17th, ldc, is on the stack of the caller at the distance from the frame
;; pointer that the calling convention of the leaves fixes. Setting 17 is where getcontext stores the frame pointer, and setting 18
;; is that distance. The arguments c and ct lie just before it, and the call is bad unless they are found there.
(def bd13_gemm ((h i64) (ta i64) (tb i64) (m i64) (n i64) (k i64) (al i64) (a i64) (at-t i64) (lda i64) (b i64) (bt i64)
                (ldb i64) (be i64)
                (c i64) (ct i64)) -> i64
  (call-leaf c-getcontext uc)
  (let ((at i64 (+ (load-u64 uc (bit-and (call-leaf fault 17) 4095)) (call-leaf fault 18))))
    (if (or (!= (call-leaf get64 (- at 16)) c) (!= (call-leaf get32 (- at 8)) (call-leaf low ct))) (call-leaf tick 5))
    (return (call-leaf gemm-rest (call-leaf gemm-row h ta tb m n k al a) at-t lda b bt ldb be c ct (call-leaf get32 at)))))
;; The same on Darwin, where two ints next to each other on the stack share a word.
(def bd13_gemm_packed ((h i64) (ta i64) (tb i64) (m i64) (n i64) (k i64) (al i64) (a i64) (at-lda i64) (b i64) (bt-ldb i64)
                       (be i64) (c i64)
                       (ct-ldc i64)) -> i64
  (return (call-leaf gemm-rest (call-leaf gemm-row h ta tb m n k al a) at-lda (shr at-lda 32) b bt-ldb (shr bt-ldb 32) be c
                     ct-ldc
                     (shr ct-ldc 32))))
;; Fault 7 fails the call that restores the pedantic mode, which setting 19 holds.
(def bd13_math_mode ((h i64) (mode i64)) -> i64
  (call-leaf tagged h)
  (return (if (= (call-leaf low mode) (call-leaf fault 19)) (call-leaf fault 7) 0)))
(def bd13_workspace ((h i64) (p i64) (n i64)) -> i64 (call-leaf tagged h) (call-leaf tagged p) (return 0))

;; ---- NCCL ----

;; With fault 8 the reduction adds 100 to each element of the host buffer. ncclFloat32 is 7.
(def bd13_all_reduce ((from i64) (to i64) (n i64) (dt i64) (op i64) (comm i64) (s i64)) -> i64
  (call-leaf note 3 from to n (call-leaf low dt) (call-leaf low op) (call-leaf tagged s) (call-leaf tagged comm))
  (if (or (= (call-leaf fault 8) 0) (!= (call-leaf low dt) 7) (= to 0)) (return 0))
  (let ((i i64 0))
    (while (< i n)
      (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf pf32 (+ to (shl i 2)))
        (ptr-put-f32! p z (f32+ (ptr-load-f32 p z) 100.0)))
      (set! i (+ i 1)))
    (return 0)))
;; Gathers one preflight record of setting 20 bytes from two ranks. The peer's record is a copy of this one, which goes to snap,
;; and fault 9 clears its member at setting 21.
(def bd13_all_gather ((from i64) (to i64) (n i64) (dt i64) (comm i64) (s i64)) -> i64
  (call-leaf tagged comm)
  (if (!= n (call-leaf fault 20)) (return 0))
  (call-leaf c-memcpy (table-ref bases 1) from n)
  (call-leaf c-memcpy to from n)
  (call-leaf c-memcpy (+ to n) from n)
  (if (!= (call-leaf fault 9) 0) (call-leaf put32 (+ (+ to n) (call-leaf fault 21)) 0))
  (return 0))
