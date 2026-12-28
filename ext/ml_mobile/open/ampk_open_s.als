;;; Sequence hosted AMPK opens. The C adapter performs the requested OS and runtime operations.

;; Validate ampk_open_opts (LP64 64 B: backend@12, memory_ceiling@16, disable_avail@32, policy@56).
;; flags: bit0=policy, bit1=backend, bit2=disable_avail_check.
;; Fails closed (-1) on short slice; otherwise 0=OK, 1=backend, 2=policy, 3=ios, 4=ceil.
(def ampk_open_e4_validate_opts ((opts (slice u8)) (flags i64) (is-phys-ios i64)) -> i64
  (if (< (len opts) 64) (return -1))
  (if (and (!= (bit-and flags 2) 0) (> (load-u32 opts 12) 3)) (return 1))
  (if (and (!= (bit-and flags 1) 0) (> (load-u32 opts 56) 1)) (return 2))
  (if (and (!= (bit-and flags 4) 0) (!= (load-u32 opts 32) 0))
    (progn
      (if (!= is-phys-ios 0) (return 3))
      (if (= (load-u64 opts 16) 0) (return 4))))
  (return 0))

;; Return 1 iff every byte in buf[0..len) is 0 (used by forward-order cursor zero-gap verifier).
(def ampk_open_e4_mem_is_zero ((buf (slice u8))) -> i64
  (let ((n i64 (len buf)) (i i64 0))
    (while (and (>= n 8) (<= i (- n 8)))
      (if (!= (load-u64 buf i) 0) (return 0))
      (set! i (+ i 8)))
    (while (< i n)
      (if (!= (at buf i) 0) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; Compute 64 KiB aligned static slab bounds: out24 = { aligned@0, lead@8, trail@16 }.
(def ampk_open_e4_slab_align ((raw-p i64) (slab-sz i64) (out24 (slice u8 mut))) -> i64
  (if (< (len out24) 24) (return 0))
  (let ((al i64 (bit-and (+ raw-p 65535) -65536)))
    (let ((lead i64 (- al raw-p)) (trail i64 (- (+ raw-p (+ slab-sz 65536)) (+ al slab-sz))))
      (put-u64! out24 0 al) (put-u64! out24 8 lead) (put-u64! out24 16 trail)
      (return 1))))

;; Compute 64 KiB-aligned stack_b (io16@0) and 64 B-aligned r0_struct (io16@8) with 0 divisions.
;; Reads mt=io16@0, rt=io16@8; clamps eff=(rt==0||rt>mt)?mt:rt; fails closed (0) on short io16 or u64 wrap.
(def ampk_open_e8_prep_sizing ((pmin i64) (base-stack i64) (m-sz i64) (pool-sz i64)
                               (io16 (slice u8 mut))) -> i64
  (if (< (len io16) 16) (return 0))
  (let ((smin i64 (if (u< base-stack pmin) pmin base-stack))
        (mt i64 (load-u64 io16 0))
        (rt i64 (load-u64 io16 8)))
    (if (or (u< -65536 smin) (u< -64 m-sz) (u< -64 pool-sz)) (return 0))
    (let ((stack-b i64 (bit-and (+ smin 65535) -65536))
          (eff i64 (if (or (= rt 0) (u< mt rt)) mt rt))
          (m-al i64 (bit-and (+ m-sz 63) -64))
          (p-al i64 (bit-and (+ pool-sz 63) -64)))
      (let ((r0 i64 (+ m-al (if (u< 1 eff) p-al 0))))
        (if (u< r0 m-al) (return 0))
        (put-u64! io16 0 stack-b)
        (put-u64! io16 8 r0)
        (return 1)))))

;; ampk_open.c open_run: the operation and open state, then prefix@256, ampk_prefix_info@1408, ampk_layout@1984, the
;; CPU and Metal ampk_budget_info@2280/2368 and the qualification entry. kind: 0=budget, 1=reader, 2=fd,
;; 3=path.
(struct-layout Run
  (pc u64) (kind u64) (bad u64) (ios u64) (fd i64) (fsize u64) (at u64) (ptr u64) (len u64) (got u64) (err u64)
  (stack u64) (r0 u64) (stack_min i64) (model_size u64) (pool_size u64) (slab u64) (slot u64) (tier u64)
  (backend u64) (weights u64) (metal u64) (tried u64) (reason u64) (pos u64) (end u64) (plan u64) (dst u64)
  (sec u64))
;; ampk_prefix_info@1408 with sections@1424, ampk_layout@1984 and ampk_budget_info.
(struct-layout Section (kind u32) (flags u32) (offset u64) (size u64) (align u32))
(struct-layout Prefix (file_size u64) (count u32))
(struct-layout Layout
  (r0 u64) (r0_size u64) (r0_gpu u64) (r1 u64) (r1_size u64) (r2 u64) (r2_size u64) (r3 u64) (r3_size u64) (r4 u64)
  (r4_size u64) (r5 u64) (r5_size u64) (slab_size u64) (kv0 u64) (kv1 u64) (kv2 u64) (kv3 u64) (kv4 u64) (work u64)
  (work_size u64) (bmp u64) (bmp_size u64) (trie u64) (trie_size u64) (vocab u64) (vocab_size u64) (meta u64)
  (tensors u64) (plan u64) (memplan u64) (tok u64) (ingress u64) (ingress_size u64) (vis u64) (vis_size u64)
  (eff_ctx u32) (eff_threads u32))
(struct-layout Budget (total u64) (owned u64) (measured u64) (cgroup u64))

;; ampk_model fields written while opening: the head, the region views at 2112, then literal offsets below.
(struct-layout Model
  (state u32) (pos u32) (eff u64) (weights_mode u32) (ledger_slot u32) (has_tok u32) (stack u32) (slab_base u64)
  (slab_size u64) (weights_base u64) (weights_size u64) (map_base u64) (map_size u64) (owned u64) (budget u64)
  (budget_cg u64))
(struct-layout Views
  (meta u64) (tensors u64) (plan u64) (memplan u64) (r2 u64) (r3 u64) (r4 u64) (bounce u64))

;; Finish by resizing the claimed slot to b and cg bytes; zero bytes release it.
(def- set_ledger ((s (slice u8 mut)) (b i64) (cg i64)) -> i64
  (if (< (len s) 2456) (return 0))
  (field-put! Run len s 0 b)
  (field-put! Run at s 0 cg)
  (field-put! Run pc s 0 40)
  (return 10))

;; Reject bad options as code 1 with message 4 + check; 0 accepts. ios marks a physical device.
(def- check_opts ((o (slice u8)) (flags i64) (ios i64)) -> i64
  (let ((bad i64 (call-leaf ampk_open_e4_validate_opts o flags ios)))
    (return (if (!= bad 0) (+ (+ 33 (shl 4 8)) (shl bad 8)) 0))))

;; Copy the words of s from offset i to end into d at j.
(def- copy_words ((d (slice u8 mut)) (j i64) (s (slice u8)) (i i64) (end i64)) -> i64
  (if (or (< (len d) 8) (< (len s) 8)) (return 0))
  (while (and (< i end) (>= i 0) (<= i (- (len s) 8)) (>= j 0) (<= j (- (len d) 8)))
    (put-u64! d j (load-u64 s i))
    (set! i (+ i 8))
    (set! j (+ j 8)))
  (return 0))

;; Fill the model at the start of the freshly mapped, so zero, slab from the validated prefix, layout and admitted
;; budget. Returns the address where the META tail goes.
(def- init_model ((s (slice u8 mut)) (m (slice u8 mut))) -> i64
  (if (or (< (len s) 2456) (< (len m) 3792)) (return 0))
  (let* ((slab i64 (field-get Run slab s 0)) (base i64 (+ slab (field-get Layout r1 s 1984)))
         (meta i64 (+ base (field-get Layout meta s 1984)))
         (bi i64 (+ 2280 (* 88 (bit-and (field-get Run metal s 0) 1)))))
    ;; ampk_prefix_info, whose last word is the META address, then ampk_layout.
    (put-u64! s 1976 meta)
    (call-leaf copy_words m 104 s 1408 2280)
    (call-leaf copy_words m (- meta slab) s 896 1408)
    (field-put! Model eff m 0 (load-u64 s 2272))
    (field-put! Model weights_mode m 0 (bit-and (field-get Run weights s 0) 1))
    (field-put! Model ledger_slot m 0 (bit-and (field-get Run slot s 0) 63))
    (field-put! Model slab_base m 0 slab)
    (field-put! Model slab_size m 0 (field-get Layout slab_size s 1984))
    (field-put! Model budget m 0 (field-get Budget total s bi))
    (field-put! Model owned m 0 (field-get Budget owned s bi))
    (field-put! Model budget_cg m 0 (field-get Budget cgroup s bi))
    (field-put! Views meta m 2112 meta)
    (field-put! Views tensors m 2112 (+ base (field-get Layout tensors s 1984)))
    (field-put! Views plan m 2112 (+ base (field-get Layout plan s 1984)))
    (field-put! Views memplan m 2112 (+ base (field-get Layout memplan s 1984)))
    (field-put! Views r2 m 2112 (+ slab (field-get Layout r2 s 1984)))
    (field-put! Views r3 m 2112 (+ slab (field-get Layout r3 s 1984)))
    (field-put! Views r4 m 2112 (+ slab (field-get Layout r4 s 1984)))
    (field-put! Views bounce m 2112 (+ slab (field-get Run r0 s 0)))
    (put-u64! m 2400 (field-get Run tier s 0))
    (return (+ meta 512))))

;; The steps below take the run record s and the result rc of the last operation, and return
;;   0 or an operation of ampk_open.c, which runs it and resumes at the next pc (0 finishes),
;;   32 + code + 256 * message to stop with an error,
;;   -1 to continue at pc with rc 0, or
;;   minus a read plan: next pc + 32 * mode + 128 * message. The cursor moves to end, mode 0 storing at dst,
;;   mode 1 requiring zero bytes and mode 2 discarding them, and then continues at the next pc.

;; Steps 0 to 11: arguments, sizes, layout, Metal eligibility, admission and the slab. o holds the live options.
(def- open_prepare ((s (slice u8 mut)) (o (slice u8)) (pc i64) (rc i64)) -> i64
  (if (or (< (len s) 2456) (< (len o) 64)) (return 0))
  (let ((kind i64 (field-get Run kind s 0)) (ios i64 (field-get Run ios s 0)) (metal i64 (field-get Run metal s 0))
        (backend i64 (field-get Run backend s 0)) (total i64 (field-get Layout slab_size s 1984)))
    (cond
      ;; Paths and descriptors check the Metal policy first and the other options once open.
      ((= pc 0)
       (if (>= kind 2)
         (let ((bad i64 (call-leaf check_opts o 1 0)))
           (if (!= bad 0) (return bad))))
       (if (!= (field-get Run bad s 0) 0) (return (+ (+ 33 (shl 1 8)) (shl kind 8))))
       (if (>= kind 2) (return 1))
       (field-put! Run pc s 0 2)
       (return -1))
      ((= pc 1) (return (if (>= rc 0) 2 (+ (* 257 kind) (+ 31 (shl 8 8))))))
      ((= pc 2)
       (if (>= kind 2)
         (progn
           (if (< rc 0) (return (+ (+ 34 (shl 10 8)) (shl kind 8))))
           (field-put! Run fsize s 0 rc)))
       (if (and (= kind 1) (= (load-u32 o 0) 1)) (return (+ 33 (shl 9 8))))
       (let ((bad i64 (call-leaf check_opts o (if (= kind 0) 3 7) ios)))
         (if (!= bad 0) (return bad)))
       (field-put! Run weights s 0 (load-u32 o 0))
       (field-put! Run backend s 0 (load-u32 o 12))
       (return (if (= kind 0) -1 3)))
      ((= pc 3)
       (field-put! Run tier s 0 rc)
       (if (and (!= kind 0) (= rc 0)) (return (+ 36 (shl 14 8))))
       (return (if (< kind 2) 4 -1)))
      ((= pc 4)
       (if (or (!= rc 0) (u>= (- (field-get Run fsize s 0) 1152) 1099511626624))
         (return (if (= kind 0) (+ 34 (shl 15 8)) (+ 34 (shl 16 8)))))
       (field-put! Run end s 0 1152)
       (return (- -5 (shl 17 7))))
      ((= pc 5) (return 6))
      ;; Sizing: META max_threads and the requested count become the stack and Region 0 sizes.
      ((= pc 6)
       (if (!= rc 0) (return (+ 34 (shl 18 8))))
       (field-put! Run stack s 0 (load-u32 s 1068))
       (field-put! Run r0 s 0 (load-u32 o 8))
       (slice-sub io s (offsetof Run stack) 16)
       (let* ((min i64 (field-get Run stack_min s 0)) (msz i64 (field-get Run model_size s 0))
              (psz i64 (field-get Run pool_size s 0)))
         (if (= (call-leaf ampk_open_e8_prep_sizing (if (> min 0) min 0) 65536 msz psz io) 0) (return (+ 35 (shl 19 8)))))
       (return 7))
      ((= pc 7)
       (if (!= rc 0) (return (+ 32 rc)))
       ;; A budget honors options changed by the reader's callbacks.
       (if (= kind 0)
         (progn
           (field-put! Run weights s 0 (load-u32 o 0))
           (set! backend (load-u32 o 12))
           (field-put! Run backend s 0 backend)))
       (return (if (!= backend 1) 8 -1)))
      ((= pc 8)
       (field-put! Run metal s 0 rc)
       (field-put! Run tried s 0 rc)
       (if (and (= rc 0) (= backend 3)) (return (+ 36 (shl 20 8))))
       (if (= kind 0) (return 0))
       (let ((bad i64 (call-leaf check_opts o 4 ios)))
         (return (if (!= bad 0) bad 9))))
      ;; Admission leaves metal naming the budget that fit.
      ((= pc 9)
       (if (< rc 0) (return (- (+ 35 (shl 20 8)) (shl rc 8))))
       (field-put! Run slot s 0 rc)
       (if (!= (field-get Run tried s 0) metal) (field-put! Run reason s 0 7))
       (field-put! Run len s 0 (+ total 65536))
       (return 11))
      ;; Trim the mapping to a 64 KiB-aligned slab.
      ((= pc 10)
       (if (= rc 0)
         (progn
           (field-put! Run err s 0 6915)
           (return (call-leaf set_ledger s 0 0))))
       (slice-sub cut s (offsetof Run pos) 24)
       (call-leaf ampk_open_e4_slab_align rc total cut)
       (field-put! Run slab s 0 (field-get Run pos s 0))
       (field-put! Run ptr s 0 rc)
       (field-put! Run len s 0 (field-get Run end s 0))
       (return (if (!= (field-get Run end s 0) 0) 12 -1)))
      (else
       (field-put! Run ptr s 0 (+ (field-get Run slab s 0) total))
       (field-put! Run len s 0 (field-get Run plan s 0))
       (field-put! Run pos s 0 1152)
       (return 12)))))

;; Steps 12 to 26: fill the model m, read the sections in file order, and start the pool and Metal.
;; WEIGHTS follow validation of all structure. Their section index@1948 is negative when absent.
(def- open_load ((s (slice u8 mut)) (m (slice u8 mut)) (pc i64) (rc i64)) -> i64
  (if (or (< (len s) 2456) (< (len m) 3792)) (return 0))
  (let* ((slab i64 (field-get Run slab s 0)) (pos i64 (field-get Run pos s 0)) (sec i64 (field-get Run sec s 0))
         (weights i64 (load-u32 s 1948)) (e i64 (+ 1424 (shl (bit-and sec 15) 5))) (fd i64 (field-get Run fd s 0))
         (start i64 (field-get Section offset s e)) (size i64 (field-get Section size s e))
         (fsize i64 (field-get Run fsize s 0)) (got i64 (field-get Run got s 0)))
    (cond
      ((= pc 12)
       (let ((tail i64 (call-leaf init_model s m)))
         (field-put! Run dst s 0 tail))
       (field-put! Run sec s 0 1)
       (field-put! Run end s 0 (+ start size))
       (return (if (>= weights 16) (+ 34 (shl 28 8)) (- -13 (shl 29 7)))))
      ((= pc 13)
       (return (if (!= pos 1152) 13 -1)))
      ;; Every gap before a section is zero.
      ((= pc 14)
       (if (!= rc 0) (return (+ 32 rc)))
       (if (= sec weights) (progn (field-put! Run pc s 0 17) (return 14)))
       (if (= sec (field-get Prefix count s 1408))
         (progn (field-put! Run end s 0 fsize) (return (- -54 (shl 33 7)))))
       (field-put! Run end s 0 start)
       (return (if (< sec weights) (- -47 (shl 30 7)) (- -47 (shl 32 7)))))
      ((= pc 15)
       (field-put! Run end s 0 (+ pos size))
       (field-put! Run sec s 0 (+ sec 1))
       (let ((k i64 (field-get Section kind s e)))
         ;; Kinds 2, 4, 5 and 6 are kept: TENSORS@2208, PLAN@2216, MEMPLAN@2224 and TOKENIZER@2232 are offsets from
         ;; Region 1.
         (if (and (< sec weights) (or (= k 2) (u<= (- k 4) 2)))
           (progn
             (field-put! Run dst s 0 (+ (+ slab (field-get Layout r1 s 1984))
                                        (load-u64 s (+ 2184 (shl (bit-and (if (= k 2) 3 k) 7) 3)))))
             (return (- -14 (shl (+ 34 k) 7))))))
       (if (>= fd 0) (field-put! Run pos s 0 (+ pos size)))
       (return (if (< sec weights) (- -78 (shl 34 7)) (- -78 (shl 35 7)))))
      ((= pc 17)
       (if (!= rc 0) (return (+ 32 rc)))
       (field-put! Run end s 0 start)
       (return (- -50 (shl 31 7))))
      ((= pc 18)
       (let ((dst i64 (+ slab (field-get Layout r5 s 1984))))
         (field-put! Model weights_size m 0 size)
         (field-put! Run sec s 0 (+ sec 1))
         (if (= (field-get Run weights s 0) 1) (return 2))
         (field-put! Model weights_base m 0 dst)
         (field-put! Run dst s 0 dst)
         (field-put! Run end s 0 (+ pos size))
         (return (- -14 (shl 37 7)))))
      ((= pc 19)
       (field-put! Run at s 0 pos)
       (field-put! Run len s 0 (field-get Model weights_size m 0))
       (return (if (= rc fsize) 11 (+ 34 (shl 41 8)))))
      ((= pc 20)
       (if (= rc 0) (return (+ 39 (shl 42 8))))
       (let ((n i64 (field-get Model weights_size m 0)))
         (field-put! Model map_base m 0 rc)
         (field-put! Model map_size m 0 n)
         (field-put! Model weights_base m 0 rc)
         (field-put! Run pos s 0 (+ pos n)))
       (field-put! Run pc s 0 14)
       (return -1))
      ;; The file must end where the prefix says, and a descriptor must not have changed size.
      ((= pc 22)
       (field-put! Run at s 0 fsize)
       (field-put! Run len s 0 1)
       (field-put! Run ptr s 0 (+ slab (field-get Run r0 s 0)))
       (return 5))
      ((= pc 23)
       (if (or (!= rc 0) (!= got 0)) (return (+ 34 (shl 43 8))))
       (return (if (>= fd 0) 2 -1)))
      ((= pc 24)
       (if (and (>= fd 0) (!= rc fsize)) (return (+ 34 (shl 44 8))))
       (if (<= (field-get Layout eff_threads s 1984) 1) (return -1))
       (put-u64! m 2408 (+ slab (bit-and (+ (field-get Run model_size s 0) 63) -64)))
       (return 15))
      ((= pc 25)
       (if (!= rc 0) (progn (put-u64! m 2408 0) (return (+ (+ 32 (shl 45 8)) rc))))
       (if (!= (field-get Run metal s 0) 0) (return 17))
       (field-put! Run pc s 0 40)
       (return 16))
      ;; Metal: active@3664, created@3668, then stats@3672 {active, profile, reason, created, residual}.
      ((= pc 26)
       (if (= rc 0) (progn (put-u64! m 3664 4294967297) (return 0)))
       (if (= (field-get Run backend s 0) 3) (return (+ 32 rc)))
       (let ((made i64 (bit-and got 1)) (cpu i64 (field-get Budget total s 2280))
             (gpu i64 (field-get Budget total s 2368)) (cg i64 (field-get Budget cgroup s 2280)))
         (put-u64! m 3664 (shl made 32))
         (put-u64! m 3672 0)
         (put-u32! m 3684 made)
         (put-u64! m 3688 (if (and (= made 1) (u> gpu cpu)) (- gpu cpu) 0))
         (if (= made 1) (return 0))
         ;; Nothing was created, so return the Metal allowance to the ledger.
         (field-put! Model budget m 0 cpu)
         (field-put! Model budget_cg m 0 cg)
         (return (call-leaf set_ledger s cpu cg))))
      (else (return 0)))))

;; Steps 30 and 31: request and check one read of the plan. Discarded and zero bytes pass through the 64 KiB bounce
;; buffer at r0, where dst counts the bytes of the current block.
(def- open_read ((s (slice u8 mut)) (m (slice u8)) (pc i64) (rc i64)) -> i64
  (if (< (len s) 2456) (return 0))
  (let* ((pos i64 (field-get Run pos s 0)) (dst i64 (field-get Run dst s 0)) (got i64 (field-get Run got s 0))
         (end i64 (field-get Run end s 0)) (left i64 (- end pos)) (r0 i64 (field-get Run r0 s 0))
         (plan i64 (field-get Run plan s 0)) (mode i64 (bit-and (shr plan 5) 3))
         (fault i64 (+ (shl (shr plan 7) 8) 34)) (room i64 65536))
    (cond
      ((= pc 30)
       (if (< left 0) (return fault))
       (if (= left 0)
         (progn
           (field-put! Run dst s 0 0)
           (field-put! Run pc s 0 (bit-and plan 31))
           (return -1)))
       (if (!= mode 0) (progn (set! room (- room dst)) (set! dst (+ (+ (field-get Run slab s 0) r0) dst))))
       (field-put! Run at s 0 pos)
       (field-put! Run ptr s 0 dst)
       (field-put! Run len s 0 (if (< left room) left room))
       (return 5))
      ((= pc 31)
       (if (or (!= rc 0) (= got 0) (u> got (field-get Run len s 0))) (return fault))
       (set! dst (+ dst got))
       (field-put! Run dst s 0 dst)
       (field-put! Run pos s 0 (+ pos got))
       (field-put! Run pc s 0 30)
       ;; A full bounce buffer or the end of the range completes one block.
       (if (and (!= mode 0) (or (= dst room) (= left got)))
         (progn
           (field-put! Run dst s 0 0)
           (if (or (< dst 0) (> dst room) (< r0 0) (< (len m) room) (> r0 (- (len m) dst))) (return fault))
           (slice-sub gap m r0 dst)
           (if (and (= mode 1) (= (call-leaf ampk_open_e4_mem_is_zero gap) 0)) (return fault))))
       (return -1))
      (else (return 0)))))

;; Advance one open: o holds the live 64-byte options, m the mapped slab or nothing, and rc the result of the last
;; operation. Returns the next operation; 0 means finished, with err set on failure.
(def ampk_open_next ((s (slice u8 mut)) (o (slice u8)) (m (slice u8 mut)) (rc i64)) -> i64
  (if (< (len s) 2456) (return 0))
  (while (= 1 1)
    (let ((pc i64 (field-get Run pc s 0)) (r i64 0))
      (field-put! Run pc s 0 (+ pc 1))
      (cond
        ((< pc 12) (set! r (call-leaf open_prepare s o pc rc)))
        ((< pc 30) (set! r (call-leaf open_load s m pc rc)))
        (else (set! r (call-leaf open_read s m pc rc))))
      (if (>= r 32) (progn (field-put! Run err s 0 (- r 32)) (return 0)))
      (if (>= r 0) (return r))
      (if (< r -1) (progn (field-put! Run plan s 0 (- 0 r)) (field-put! Run pc s 0 30)))
      (set! rc 0)))
  (return 0))
