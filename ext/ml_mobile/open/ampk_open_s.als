;;; Sequence hosted AMPK budgets, opens and closes. ampk_open_host_s.als makes the calls that the steps ask for.

;; Validate ampk_open_opts (LP64 64 B: backend@12, memory_ceiling@16, disable_avail@32, policy@56).
;; flags: bit0=policy, bit1=backend, bit2=disable_avail_check.
;; Fails closed (-1) on short slice; otherwise 0=OK, 1=backend, 2=policy, 3=ios, 4=ceil.
(def ampk_open_e4_validate_opts ((opts (slice u8)) (flags i64) (is_phys_ios i64)) -> i64
  (if (< (len opts) 64) (return -1))
  (if (and (!= (bit-and flags 2) 0) (> (load-u32 opts 12) 3)) (return 1))
  (if (and (!= (bit-and flags 1) 0) (> (load-u32 opts 56) 1)) (return 2))
  (if (and (!= (bit-and flags 4) 0) (!= (load-u32 opts 32) 0))
    (progn
      (if (!= is_phys_ios 0) (return 3))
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
(def ampk_open_e4_slab_align ((raw_p i64) (slab_sz i64) (out24 (slice u8 mut))) -> i64
  (if (< (len out24) 24) (return 0))
  (let ((al i64 (bit-and (+ raw_p 65535) -65536)))
    (let ((lead i64 (- al raw_p)) (trail i64 (- (+ raw_p (+ slab_sz 65536)) (+ al slab_sz))))
      (put-u64! out24 0 al) (put-u64! out24 8 lead) (put-u64! out24 16 trail)
      (return 1))))

;; Compute 64 KiB-aligned stack_b (io16@0) and 64 B-aligned r0_struct (io16@8) with 0 divisions.
;; Reads mt=io16@0, rt=io16@8; clamps eff=(rt==0||rt>mt)?mt:rt; fails closed (0) on short io16 or u64 wrap.
(def ampk_open_e8_prep_sizing ((pmin i64) (base_stack i64) (m_sz i64) (pool_sz i64)
                               (io16 (slice u8 mut))) -> i64
  (if (< (len io16) 16) (return 0))
  (let ((smin i64 (if (u< base_stack pmin) pmin base_stack))
        (mt i64 (load-u64 io16 0))
        (rt i64 (load-u64 io16 8)))
    (if (or (u< -65536 smin) (u< -64 m_sz) (u< -64 pool_sz)) (return 0))
    (let ((stack-b i64 (bit-and (+ smin 65535) -65536))
          (eff i64 (if (or (= rt 0) (u< mt rt)) mt rt))
          (m-al i64 (bit-and (+ m_sz 63) -64))
          (p-al i64 (bit-and (+ pool_sz 63) -64)))
      (let ((r0 i64 (+ m-al (if (u< 1 eff) p-al 0))))
        (if (u< r0 m-al) (return 0))
        (put-u64! io16 0 stack-b)
        (put-u64! io16 8 r0)
        (return 1)))))

;; The record of one budget, open or close. It starts with a request: the operation words a to d, then
;; got, a second result. Then come the mapped slab, which the caller passes back as m, its inputs and private state.
;; ampk_prefix is at 256, ampk_prefix_info at 1408 with sections at 1424, ampk_layout at 1984, the CPU and Metal
;; ampk_budget_info at 2280 and 2368 and the Metal qualification entry at 2456.
;; kind: 0=budget, 1=reader, 2=fd, 3=path. src is the reader, the descriptor or the path.
(struct-layout Run
  (pc u64) (a u64) (b u64) (c u64) (d u64) (got u64) (slab u64) (slab_len u64)
  (kind u64) (src i64) (out u64) (ios u64) (stack_min i64) (pool_size u64)
  (fd i64) (fsize u64) (stack u64) (r0 u64) (slot u64) (tier u64) (backend u64) (weights u64) (metal u64) (tried u64)
  (reason u64) (pos u64) (end u64) (plan u64) (dst u64) (sec u64) (err u64))
(struct-layout Section (kind u32) (flags u32) (offset u64) (size u64) (align u32))
(struct-layout Prefix (file_size u64) (count u32))
(struct-layout Layout
  (r0 u64) (r0_size u64) (r0_gpu u64) (r1 u64) (r1_size u64) (r2 u64) (r2_size u64) (r3 u64) (r3_size u64) (r4 u64)
  (r4_size u64) (r5 u64) (r5_size u64) (slab_size u64) (kv0 u64) (kv1 u64) (kv2 u64) (kv3 u64) (kv4 u64) (work u64)
  (work_size u64) (bmp u64) (bmp_size u64) (trie u64) (trie_size u64) (vocab u64) (vocab_size u64) (meta u64)
  (tensors u64) (plan u64) (memplan u64) (tok u64) (ingress u64) (ingress_size u64) (vis u64) (vis_size u64)
  (eff_ctx u32) (eff_threads u32))
(struct-layout Budget (total u64) (owned u64) (measured u64) (cgroup u64))

;; ampk_model fields that opening writes: the head, the region views at 2112, then literal offsets below.
(struct-layout Model
  (state u32) (pos u32) (eff u64) (weights_mode u32) (ledger_slot u32) (has_tok u32) (stack u32) (slab_base u64)
  (slab_size u64) (weights_base u64) (weights_size u64) (map_base u64) (map_size u64) (owned u64) (budget u64)
  (budget_cg u64))
(struct-layout Views
  (meta u64) (tensors u64) (plan u64) (memplan u64) (r2 u64) (r3 u64) (r4 u64) (bounce u64))

;; Operations of ampk_open_host_s.als, with their words and their result rc:
;;   0 finish with error a            1 open path a, or duplicate b    2 close a
;;   3 size of regular file a, or -1  4 read b bytes of c at d to a    5 the same from reader c, leaving got
;;   6 size of reader a, to b         7 map a bytes of b at c, or 0    8 unmap b bytes at a
;;   9 CPU tier, or 0                10 validate prefix a of b to c   11 lay out a for r0 b and stack c to d
;;  12 Metal budget of a, weights b, after c   13 check a bytes of META tail
;;  14 check Region 1 at a, META ending at b, then zero d bytes at c
;;  15 start pool a with stack b     16 lock (a=1) or unlock ledger   17 host (a=0) or cgroup (1) headroom to b
;;  18 admit budget a for headroom b and c, checks d                  19 set slot a to b and c bytes
;;  20 Metal stats of entry a, reason b        21 start Metal entry a, required b    22 stop Metal and the pool
;; Operation 7 maps private zero pages when b is negative.

;; Turn an address from C into a pointer.
(def- as-words ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))

;; Finish by resizing the claimed slot to b and cg bytes; zero bytes release it.
(def- set_ledger ((s (slice u8 mut)) (b i64) (cg i64)) -> i64
  (if (< (len s) 256) (return 0))
  (field-put! Run pc s 0 40)
  (field-put! Run a s 0 (field-get Run slot s 0))
  (field-put! Run b s 0 b)
  (field-put! Run c s 0 cg)
  (return 19))

;; Read n bytes at offset off to dst from the descriptor or the reader.
(def- ask_read ((s (slice u8 mut)) (dst i64) (n i64) (off i64)) -> i64
  (if (< (len s) 256) (return 0))
  (let ((fd i64 (field-get Run fd s 0)))
    (field-put! Run a s 0 dst)
    (field-put! Run b s 0 n)
    (field-put! Run c s 0 (if (>= fd 0) fd (field-get Run src s 0)))
    (field-put! Run d s 0 off)
    (return (if (>= fd 0) 4 5))))

;; The byte count of the last read, or -1 when it failed.
(def- read_size ((s (slice u8)) (rc i64)) -> i64
  (if (< (len s) 256) (return 0))
  (return
    (cond
      ((>= (field-get Run fd s 0) 0) rc)
      ((!= rc 0) -1)
      (t (field-get Run got s 0)))))

;; Reject bad options as code 1 with message 4 + check; 0 accepts. ios marks a physical device.
(def- check_opts ((o (slice u8)) (flags i64) (ios i64)) -> i64
  (let ((bad i64 (call-leaf ampk_open_e4_validate_opts o flags ios)))
    (return (if (!= bad 0) (+ (+ 33 (shl 4 8)) (shl bad 8)) 0))))

;; Nonzero when the caller's source or output is unusable. A reader needs size@16 and one of read_at@0 and read_seq@8.
(def- bad_args ((kind i64) (src i64) (out i64)) -> i64
  (if (= out 0) (return 1))
  (if (= kind 2) (return (if (< src 0) 1 0)))
  (if (= src 0) (return 1))
  (if (= kind 3) (return 0))
  (let-mv ((r (ptr u64 mut)) (_z i64)) (call-leaf as-words src)
    (if (ptr-null? r) (return 1))
    (return (if (or (= (ptr-load-u64 r 2) 0) (= (bit-or (ptr-load-u64 r 0) (ptr-load-u64 r 1)) 0)) 1 0))))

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
;;   an operation of ampk_open_host_s.als, which runs it and resumes at the next pc,
;;   32 + code + 256 * message to stop with an error (message 0 keeps the callee's),
;;   -1 to continue at pc with rc 0, or
;;   minus a read plan: next pc + 64 * mode + 256 * message. The cursor moves to end, mode 0 storing at dst,
;;   mode 1 requiring zero bytes and mode 2 discarding them, and then continues at the next pc.

;; Steps 0 to 8: arguments, sizes, layout and Metal eligibility. o holds the live options.
(def- open_prepare ((s (slice u8 mut)) (o (slice u8)) (pc i64) (rc i64)) -> i64
  (if (or (< (len s) 2456) (< (len o) 64)) (return 0))
  (let ((kind i64 (field-get Run kind s 0)) (ios i64 (field-get Run ios s 0)) (src i64 (field-get Run src s 0))
        (backend i64 (field-get Run backend s 0)) (at i64 (slice-addr s)))
    (cond
      ;; Paths and descriptors check the Metal policy first and the other options once open.
      ((= pc 0)
       (field-put! Run fd s 0 -1)
       (if (>= kind 2)
         (let ((bad i64 (call-leaf check_opts o 1 0)))
           (if (!= bad 0) (return bad))))
       (if (!= (call-leaf bad_args kind src (field-get Run out s 0)) 0) (return (+ (+ 33 (shl 1 8)) (shl kind 8))))
       (if (>= kind 2)
         (progn
           (field-put! Run a s 0 (if (= kind 3) src 0))
           (field-put! Run b s 0 src)
           (return 1)))
       (field-put! Run pc s 0 2)
       (return -1))
      ((= pc 1)
       (if (< rc 0) (return (+ (* 257 kind) (+ 31 (shl 8 8)))))
       (field-put! Run fd s 0 rc)
       (field-put! Run a s 0 rc)
       (return 3))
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
       (return (if (= kind 0) -1 9)))
      ((= pc 3)
       (field-put! Run tier s 0 rc)
       (if (and (!= kind 0) (= rc 0)) (return (+ 36 (shl 14 8))))
       (if (>= kind 2) (return -1))
       (field-put! Run a s 0 src)
       (field-put! Run b s 0 (+ at (offsetof Run fsize)))
       (return 6))
      ((= pc 4)
       (if (or (!= rc 0) (u>= (- (field-get Run fsize s 0) 1152) 1099511626624))
         (return (if (= kind 0) (+ 34 (shl 15 8)) (+ 34 (shl 16 8)))))
       (field-put! Run dst s 0 (+ at 256))
       (field-put! Run end s 0 1152)
       (return (- -5 (shl 17 8))))
      ((= pc 5)
       (field-put! Run a s 0 (+ at 256))
       (field-put! Run b s 0 (field-get Run fsize s 0))
       (field-put! Run c s 0 (+ at 1408))
       (return 10))
      ;; Sizing: META max_threads and the requested count become the stack and Region 0 sizes.
      ((= pc 6)
       (if (!= rc 0) (return (+ 34 (shl 18 8))))
       (field-put! Run stack s 0 (load-u32 s 1068))
       (field-put! Run r0 s 0 (load-u32 o 8))
       (slice-sub io s (offsetof Run stack) 16)
       (let* ((min i64 (field-get Run stack_min s 0)) (psz i64 (field-get Run pool_size s 0)))
         (if (= (call-leaf ampk_open_e8_prep_sizing (if (> min 0) min 0) 65536 3792 psz io) 0) (return (+ 35 (shl 19 8)))))
       (field-put! Run a s 0 (+ at 1408))
       (field-put! Run b s 0 (field-get Run r0 s 0))
       (field-put! Run c s 0 (field-get Run stack s 0))
       (field-put! Run d s 0 (+ at 1984))
       (return 11))
      ((= pc 7)
       (if (!= rc 0) (return (+ 32 rc)))
       ;; The Metal budget starts from the CPU one.
       (let ((i i64 2280))
         (while (and (>= i 2280) (<= i 2360))
           (put-u64! s (+ i 88) (load-u64 s i))
           (set! i (+ i 8))))
       ;; A budget honors options changed by the reader's callbacks, so check the backend again.
       (if (= kind 0)
         (progn
           (field-put! Run weights s 0 (load-u32 o 0))
           (set! backend (load-u32 o 12))
           (if (> backend 3) (return (+ 33 (shl 5 8))))
           (field-put! Run backend s 0 backend)))
       (field-put! Run got s 0 0)
       (if (= backend 1) (return -1))
       (field-put! Run a s 0 (+ at 1408))
       (field-put! Run b s 0 (field-get Run weights s 0))
       (field-put! Run c s 0 (+ at 2280))
       (return 12))
      (else
       (field-put! Run metal s 0 rc)
       (field-put! Run tried s 0 rc)
       (field-put! Run reason s 0 (field-get Run got s 0))
       (if (and (= rc 0) (= backend 3)) (return (+ 36 (shl 20 8))))
       (if (= kind 0) (progn (field-put! Run pc s 0 40) (return -1)))
       (let ((bad i64 (call-leaf check_opts o 4 ios)))
         (if (!= bad 0) (return bad)))
       (field-put! Run a s 0 1)
       (return 16)))))

;; Steps 9 to 16: admission under the ledger lock, then the slab.
(def- open_admit ((s (slice u8 mut)) (o (slice u8)) (pc i64) (rc i64)) -> i64
  (if (or (< (len s) 2456) (< (len o) 64)) (return 0))
  (let ((metal i64 (field-get Run metal s 0)) (total i64 (field-get Layout slab_size s 1984)) (at i64 (slice-addr s)))
    (cond
      ;; Unless disabled, check host available memory and then, where it exists, cgroup headroom. pos and end take both,
      ;; and sec the checks for ampk_open_admit: -1 when the host query failed.
      ((= pc 9)
       (if (!= (load-u32 o 32) 0) (progn (field-put! Run pc s 0 12) (return -1)))
       (field-put! Run a s 0 0)
       (field-put! Run b s 0 (+ at (offsetof Run pos)))
       (return 17))
      ((= pc 10)
       (if (= rc 0)
         (progn
           (field-put! Run sec s 0 -1)
           (field-put! Run pc s 0 12)
           (return -1)))
       (field-put! Run a s 0 1)
       (field-put! Run b s 0 (+ at (offsetof Run end)))
       (return 17))
      ((= pc 11)
       (field-put! Run sec s 0 (if (!= rc 0) 3 1))
       (return -1))
      ((= pc 12)
       (field-put! Run a s 0 (+ (+ at 2280) (* 88 metal)))
       (field-put! Run b s 0 (field-get Run pos s 0))
       (field-put! Run c s 0 (field-get Run end s 0))
       (field-put! Run d s 0 (field-get Run sec s 0))
       (return 18))
      ;; Fall back to the CPU budget unless Metal is required, which leaves metal naming the budget that fit.
      ((= pc 13)
       (if (and (< rc 0) (!= metal 0) (!= (field-get Run backend s 0) 3))
         (progn
           (field-put! Run metal s 0 0)
           (field-put! Run pc s 0 12)
           (return -1)))
       (field-put! Run slot s 0 rc)
       (field-put! Run a s 0 0)
       (return 16))
      ((= pc 14)
       (let ((slot i64 (field-get Run slot s 0)))
         (if (< slot 0) (return (- (+ 35 (shl 20 8)) (shl slot 8)))))
       (if (!= (field-get Run tried s 0) metal) (field-put! Run reason s 0 7))
       (field-put! Run a s 0 (+ total 65536))
       (field-put! Run b s 0 -1)
       (field-put! Run c s 0 0)
       (return 7))
      ;; Trim the mapping to a 64 KiB-aligned slab.
      ((= pc 15)
       (if (= rc 0)
         (progn
           (field-put! Run err s 0 6915)
           (return (call-leaf set_ledger s 0 0))))
       (slice-sub cut s (offsetof Run pos) 24)
       (call-leaf ampk_open_e4_slab_align rc total cut)
       (field-put! Run dst s 0 (field-get Run pos s 0))
       (field-put! Run a s 0 rc)
       (field-put! Run b s 0 (field-get Run end s 0))
       (return (if (!= (field-get Run end s 0) 0) 8 -1)))
      (else
       (let ((slab i64 (field-get Run dst s 0)))
         (field-put! Run slab s 0 slab)
         (field-put! Run a s 0 (+ slab total)))
       (field-put! Run slab_len s 0 total)
       (field-put! Run b s 0 (field-get Run plan s 0))
       (field-put! Run pos s 0 1152)
       (field-put! Run sec s 0 0)
       (field-put! Run pc s 0 20)
       (return 8)))))

;; Steps 20 to 32: fill the model m, read the sections in file order, and start the pool and Metal.
;; WEIGHTS follow validation of all structure. Their section index@1948 is negative when absent.
(def- open_load ((s (slice u8 mut)) (m (slice u8 mut)) (pc i64) (rc i64)) -> i64
  (if (or (< (len s) 2456) (< (len m) 3792)) (return 0))
  (let* ((slab i64 (field-get Run slab s 0)) (pos i64 (field-get Run pos s 0)) (sec i64 (field-get Run sec s 0))
         (weights i64 (load-u32 s 1948)) (e i64 (+ 1424 (shl (bit-and sec 15) 5))) (fd i64 (field-get Run fd s 0))
         (start i64 (field-get Section offset s e)) (size i64 (field-get Section size s e))
         (fsize i64 (field-get Run fsize s 0)) (r1 i64 (+ slab (field-get Layout r1 s 1984))) (at i64 (slice-addr s)))
    (cond
      ((= pc 20)
       (let ((tail i64 (call-leaf init_model s m)))
         (field-put! Run dst s 0 tail))
       (field-put! Run sec s 0 1)
       (field-put! Run end s 0 (+ start size))
       (return (if (>= weights 16) (+ 34 (shl 28 8)) (- -21 (shl 29 8)))))
      ((= pc 21)
       (field-put! Run a s 0 (- pos 1152))
       (return (if (!= pos 1152) 13 -1)))
      ;; Every gap before a section is zero.
      ((= pc 22)
       (if (!= rc 0) (return (+ 32 rc)))
       (if (= sec weights)
         (let ((r2 i64 (field-get Layout r2 s 1984)))
           ;; Regions 2 to 4 are adjacent. Touch them before the first step.
           (field-put! Run a s 0 r1)
           (field-put! Run b s 0 (+ (load-u64 s 1432) (load-u64 s 1440)))
           (field-put! Run c s 0 (+ slab r2))
           (field-put! Run d s 0 (- (+ (field-get Layout r4 s 1984) (field-get Layout r4_size s 1984)) r2))
           (field-put! Run pc s 0 24)
           (return 14)))
       (if (= sec (field-get Prefix count s 1408))
         (progn (field-put! Run end s 0 fsize) (return (- -92 (shl 33 8)))))
       (field-put! Run end s 0 start)
       (return (if (< sec weights) (- -87 (shl 30 8)) (- -87 (shl 32 8)))))
      ((= pc 23)
       (field-put! Run end s 0 (+ pos size))
       (field-put! Run sec s 0 (+ sec 1))
       (let ((k i64 (field-get Section kind s e)))
         ;; Kinds 2, 4, 5 and 6 are kept: TENSORS@2208, PLAN@2216, MEMPLAN@2224 and TOKENIZER@2232 are offsets from
         ;; Region 1.
         (if (and (< sec weights) (or (= k 2) (u<= (- k 4) 2)))
           (progn
             (field-put! Run dst s 0 (+ r1 (load-u64 s (+ 2184 (shl (bit-and (if (= k 2) 3 k) 7) 3)))))
             (return (- -22 (shl (+ 34 k) 8))))))
       (if (>= fd 0) (field-put! Run pos s 0 (+ pos size)))
       (return (if (< sec weights) (- -150 (shl 34 8)) (- -150 (shl 35 8)))))
      ((= pc 24)
       (if (!= rc 0) (return (+ 32 rc)))
       (field-put! Run end s 0 start)
       (return (- -89 (shl 31 8))))
      ((= pc 25)
       (let ((dst i64 (+ slab (field-get Layout r5 s 1984))))
         (field-put! Model weights_size m 0 size)
         (field-put! Run sec s 0 (+ sec 1))
         (field-put! Run a s 0 fd)
         (if (= (field-get Run weights s 0) 1) (return 3))
         (field-put! Model weights_base m 0 dst)
         (field-put! Run dst s 0 dst)
         (field-put! Run end s 0 (+ pos size))
         (return (- -22 (shl 37 8)))))
      ((= pc 26)
       (field-put! Run a s 0 (field-get Model weights_size m 0))
       (field-put! Run b s 0 fd)
       (field-put! Run c s 0 pos)
       (return (if (= rc fsize) 7 (+ 34 (shl 41 8)))))
      ((= pc 27)
       (if (= rc 0) (return (+ 39 (shl 42 8))))
       (let ((n i64 (field-get Model weights_size m 0)))
         (field-put! Model map_base m 0 rc)
         (field-put! Model map_size m 0 n)
         (field-put! Model weights_base m 0 rc)
         (field-put! Run pos s 0 (+ pos n)))
       (field-put! Run pc s 0 22)
       (return -1))
      ;; The file must end where the prefix says, and a descriptor must not have changed size.
      ((= pc 28) (return (call-leaf ask_read s (+ slab (field-get Run r0 s 0)) 1 fsize)))
      ((= pc 29)
       (if (!= (call-leaf read_size s rc) 0) (return (+ 34 (shl 43 8))))
       (field-put! Run a s 0 fd)
       (return (if (>= fd 0) 3 -1)))
      ((= pc 30)
       (if (and (>= fd 0) (!= rc fsize)) (return (+ 34 (shl 44 8))))
       (if (<= (field-get Layout eff_threads s 1984) 1) (return -1))
       ;; The pool follows the 3792-byte model on the next cache line.
       (let ((pool i64 (+ slab 3840)))
         (put-u64! m 2408 pool)
         (field-put! Run a s 0 pool))
       (field-put! Run b s 0 (field-get Run stack s 0))
       (return 15))
      ((= pc 31)
       (if (!= rc 0) (progn (put-u64! m 2408 0) (return (+ (+ 32 (shl 45 8)) rc))))
       (field-put! Run a s 0 (+ at 2456))
       (if (!= (field-get Run metal s 0) 0)
         (progn
           (field-put! Run b s 0 (if (= (field-get Run backend s 0) 3) 1 0))
           (return 21)))
       (field-put! Run b s 0 (field-get Run reason s 0))
       (field-put! Run pc s 0 40)
       (return 20))
      ;; Metal: active@3664, created@3668, then stats@3672 {active, profile, reason, created, residual}.
      (else
       (field-put! Run pc s 0 40)
       (if (= rc 0) (progn (put-u64! m 3664 4294967297) (return -1)))
       (if (= (field-get Run backend s 0) 3) (return (+ 32 rc)))
       (let ((made i64 (bit-and (field-get Run got s 0) 1)) (cpu i64 (field-get Budget total s 2280))
             (gpu i64 (field-get Budget total s 2368)) (cg i64 (field-get Budget cgroup s 2280)))
         (put-u64! m 3664 (shl made 32))
         (put-u64! m 3672 0)
         (put-u32! m 3684 made)
         (put-u64! m 3688 (if (and (= made 1) (u> gpu cpu)) (- gpu cpu) 0))
         (if (= made 1) (return -1))
         ;; Nothing was created, so return the Metal allowance to the ledger.
         (field-put! Model budget m 0 cpu)
         (field-put! Model budget_cg m 0 cg)
         (return (call-leaf set_ledger s cpu cg)))))))

;; Store the model, or the budget that Metal eligibility selected, through the caller's pointer.
(def- publish ((s (slice u8))) -> i64
  (if (< (len s) 2456) (return 0))
  (let-mv ((out (ptr u64 mut)) (_z i64)) (call-leaf as-words (field-get Run out s 0))
    (if (ptr-null? out) (return 0))
    (if (!= (field-get Run kind s 0) 0)
      (ptr-put-u64! out 0 (field-get Run slab s 0))
      (let ((i i64 0) (bi i64 (+ 2280 (* 88 (bit-and (field-get Run metal s 0) 1)))))
        (while (and (< i 11) (not (ptr-null? out)))
          (ptr-put-u64! out i (load-u64 s (+ bi (shl i 3))))
          (set! i (+ i 1))))))
  (return 0))

;; Steps 40 to 46: close the descriptor and publish the result, or release the slab m of a failed open. Closing a model
;; starts at step 42.
(def- open_finish ((s (slice u8 mut)) (m (slice u8)) (pc i64)) -> i64
  (if (< (len s) 256) (return 0))
  (let ((fd i64 (field-get Run fd s 0)) (slab i64 (field-get Run slab s 0)) (err i64 (field-get Run err s 0)))
    (cond
      ((= pc 40)
       (field-put! Run a s 0 fd)
       (return (if (>= fd 0) 2 -1)))
      ((= pc 41)
       (if (= err 0) (call-leaf publish s))
       (field-put! Run a s 0 err)
       (return (if (and (!= err 0) (!= slab 0)) -1 0)))
      ;; The slab is gone, but its ledger slot was kept.
      ((= pc 45)
       (let ((op i64 (call-leaf set_ledger s 0 0)))
         (field-put! Run pc s 0 46)
         (return op)))
      ((= pc 46)
       (field-put! Run a s 0 err)
       (return 0))
      ((< (len m) 3792) (return 0))
      ((= pc 42)
       (field-put! Run slot s 0 (field-get Model ledger_slot m 0))
       (return 22))
      ((= pc 43)
       (let ((map i64 (field-get Model map_base m 0)))
         (field-put! Run a s 0 map)
         (field-put! Run b s 0 (field-get Model map_size m 0))
         (return (if (!= map 0) 8 -1))))
      (else
       (field-put! Run a s 0 slab)
       (field-put! Run b s 0 (field-get Model slab_size m 0))
       (field-put! Run slab s 0 0)
       (field-put! Run slab_len s 0 0)
       (return 8)))))

;; Steps 50 and 51: request and check one read of the plan. Discarded and zero bytes pass through the 64 KiB bounce
;; buffer at r0, where dst counts the bytes of the current block.
(def- open_read ((s (slice u8 mut)) (m (slice u8)) (pc i64) (rc i64)) -> i64
  (if (< (len s) 256) (return 0))
  (let* ((pos i64 (field-get Run pos s 0)) (dst i64 (field-get Run dst s 0)) (left i64 (- (field-get Run end s 0) pos))
         (r0 i64 (field-get Run r0 s 0)) (plan i64 (field-get Run plan s 0)) (mode i64 (bit-and (shr plan 6) 3))
         (fault i64 (bit-or (bit-and plan -256) 34)) (room i64 65536))
    (cond
      ((= pc 50)
       (if (< left 0) (return fault))
       (if (= left 0)
         (progn
           (field-put! Run dst s 0 0)
           (field-put! Run pc s 0 (bit-and plan 63))
           (return -1)))
       (if (!= mode 0) (progn (set! room (- room dst)) (set! dst (+ (+ (field-get Run slab s 0) r0) dst))))
       (return (call-leaf ask_read s dst (if (< left room) left room) pos)))
      (else
       (let ((got i64 (call-leaf read_size s rc)))
         (if (or (<= got 0) (> got (field-get Run b s 0))) (return fault))
         (set! dst (+ dst got))
         (field-put! Run dst s 0 dst)
         (field-put! Run pos s 0 (+ pos got))
         (field-put! Run pc s 0 50)
         ;; A full bounce buffer or the end of the range completes one block.
         (if (and (!= mode 0) (or (= dst room) (= left got)))
           (progn
             (field-put! Run dst s 0 0)
             (if (or (< dst 0) (> dst room) (< r0 0) (< (len m) room) (> r0 (- (len m) dst))) (return fault))
             (slice-sub gap m r0 dst)
             (if (and (= mode 1) (= (call-leaf ampk_open_e4_mem_is_zero gap) 0)) (return fault)))))
       (return -1)))))

;; Advance one budget, open or close: o holds the live 64-byte options, m the mapped slab or nothing, and rc the result
;; of the last operation. Returns the next operation; 0 means finished with the error in a.
(def ampk_open_next ((s (slice u8 mut)) (o (slice u8)) (m (slice u8 mut)) (rc i64)) -> i64
  (if (< (len s) 256) (return 0))
  (while (= 1 1)
    (let ((pc i64 (field-get Run pc s 0)) (r i64 0))
      (field-put! Run pc s 0 (+ pc 1))
      (cond
        ((< pc 9) (set! r (call-leaf open_prepare s o pc rc)))
        ((< pc 20) (set! r (call-leaf open_admit s o pc rc)))
        ((< pc 40) (set! r (call-leaf open_load s m pc rc)))
        ((< pc 50) (set! r (call-leaf open_finish s m pc)))
        (else (set! r (call-leaf open_read s m pc rc))))
      (if (>= r 32)
        (progn
          (field-put! Run err s 0 (- r 32))
          (field-put! Run pc s 0 40)
          (set! r -1)))
      (if (>= r 0) (return r))
      (if (< r -1) (progn (field-put! Run plan s 0 (- 0 r)) (field-put! Run pc s 0 50)))
      (set! rc 0)))
  (return 0))
