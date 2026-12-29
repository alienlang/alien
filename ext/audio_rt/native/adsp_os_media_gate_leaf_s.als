;;; AlienOS media gate: a fenced seqlock for the capture permit and a wait-free four-slot SPSC block ring.
;;; Every C function of adsp_os_media_gate.h is a leaf here, except the two that call back into the
;;; embedder. Those stay in adsp_os_media_gate.c and run the hidden adsp_s_omg_* steps around each callback.
;;; Build with --hidden --allow-fp-simd --verify-ir and --emit-header adsp_os_media_gate_leaf_s.h.

;; The layouts of adsp_os_media_gate.h. The C file checks every offset the generated header gives them. slots
;; is an array of four blocks in C and plain bytes here, so that a leaf can take a checked slice of it.
(struct-layout adsp_permit_tuple
  (boot_id u64) (sensor u64) (sess_id u64) (sess_epoch u64) (power_epoch u64) (display_epoch u64))
(struct-layout adsp_permit_shm
  (seq u64) (boot_id u64) (sensor u64) (sess_id u64) (sess_epoch u64) (power_epoch u64) (display_epoch u64)
  (expires_ms u64) (revocation_gen u64) (valid u64) (rail_ok u64))
(struct-layout adsp_permit_snapshot
  (seq u64) (tuple adsp_permit_tuple) (expires_ms u64) (revocation_gen u64) (valid u64) (rail_ok u64))
(struct-layout adsp_os_media_block
  (rev_gen u64) (capture_ms u64) (frames u32) (validity u32) (pcm (array f32 960)))
(struct-layout adsp_os_media_ring
  (head u64 :align 128) (tail u64 :align 128) (dropped_blocks u64 :align 128)
  (permit_shm c-ptr) (slots (array u8 15456)))

;; View structs as words, since atomics take no struct pointer.
(def- as-words ((a i64) (b i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))

;; Clear a slot's samples from first on.
(def- clear-pcm ((pcm (slice f32 mut)) (first i64)) -> void
  (let ((i i64 first) (z v128 (v128-splat-f32 (bits->f32 0))))
    (while (<= (+ i 16) (len pcm))
      (put-v128-f32! pcm i z)
      (put-v128-f32! pcm (+ i 4) z)
      (put-v128-f32! pcm (+ i 8) z)
      (put-v128-f32! pcm (+ i 12) z)
      (set! i (+ i 16)))
    (while (<= (+ i 4) (len pcm))
      (put-v128-f32! pcm i z)
      (set! i (+ i 4)))
    (while (< i (len pcm))
      (put-f32! pcm i (bits->f32 0))
      (set! i (+ i 1)))))

;; Clear every sample of the slot at off.
(def- scrub-pcm ((slots (slice u8 mut)) (off i64)) -> void
  (field-slice pcm adsp_os_media_block pcm slots off)
  (call-leaf clear-pcm pcm 0))

;; Copy n samples into the slot at off and clear the rest.
(def- store-pcm ((slots (slice u8 mut)) (off i64) (src (ptr f32)) (n i64)) -> void
  (field-slice pcm adsp_os_media_block pcm slots off)
  (let ((i i64 0))
    (while (<= (+ i 16) n)
      (put-v128-f32! pcm i (ptr-load-v128-f32 src i))
      (put-v128-f32! pcm (+ i 4) (ptr-load-v128-f32 src (+ i 4)))
      (put-v128-f32! pcm (+ i 8) (ptr-load-v128-f32 src (+ i 8)))
      (put-v128-f32! pcm (+ i 12) (ptr-load-v128-f32 src (+ i 12)))
      (set! i (+ i 16)))
    (while (<= (+ i 4) n)
      (put-v128-f32! pcm i (ptr-load-v128-f32 src i))
      (set! i (+ i 4)))
    (while (< i n)
      (put-f32! pcm i (ptr-load-f32 src i))
      (set! i (+ i 1)))
    (call-leaf clear-pcm pcm i)))

;; Copy n samples out of the slot at off. Checking dst once here keeps the check out of the loop.
(def- load-pcm ((dst (ptr f32 mut)) (slots (slice u8)) (off i64) (n i64)) -> void
  (if (ptr-null? dst) (return))
  (field-slice pcm adsp_os_media_block pcm slots off)
  (let ((i i64 0))
    (while (<= (+ i 16) n)
      (ptr-put-v128-f32! dst i (load-v128-f32 pcm i))
      (ptr-put-v128-f32! dst (+ i 4) (load-v128-f32 pcm (+ i 4)))
      (ptr-put-v128-f32! dst (+ i 8) (load-v128-f32 pcm (+ i 8)))
      (ptr-put-v128-f32! dst (+ i 12) (load-v128-f32 pcm (+ i 12)))
      (set! i (+ i 16)))
    (while (<= (+ i 4) n)
      (ptr-put-v128-f32! dst i (load-v128-f32 pcm i))
      (set! i (+ i 4)))
    (while (< i n)
      (ptr-put-f32! dst i (load-f32 pcm i))
      (set! i (+ i 1)))))

;; Fill n samples of a caller's buffer with one bit pattern.
(def- fill-pcm ((dst (ptr f32 mut)) (n i64) (bits i64)) -> void
  (let ((i i64 0) (v v128 (v128-splat-f32 (bits->f32 bits))))
    (while (<= (+ i 16) n)
      (ptr-put-v128-f32! dst i v)
      (ptr-put-v128-f32! dst (+ i 4) v)
      (ptr-put-v128-f32! dst (+ i 8) v)
      (ptr-put-v128-f32! dst (+ i 12) v)
      (set! i (+ i 16)))
    (while (<= (+ i 4) n)
      (ptr-put-v128-f32! dst i v)
      (set! i (+ i 4)))
    (while (< i n)
      (ptr-put-f32! dst i (bits->f32 bits))
      (set! i (+ i 1)))))

;; Copy n samples between a caller's buffers, which may be the same one.
(def- copy-pcm ((dst (ptr f32 mut)) (src (ptr f32)) (n i64)) -> void
  (let ((i i64 0))
    (while (<= (+ i 16) n)
      (ptr-put-v128-f32! dst i (ptr-load-v128-f32 src i))
      (ptr-put-v128-f32! dst (+ i 4) (ptr-load-v128-f32 src (+ i 4)))
      (ptr-put-v128-f32! dst (+ i 8) (ptr-load-v128-f32 src (+ i 8)))
      (ptr-put-v128-f32! dst (+ i 12) (ptr-load-v128-f32 src (+ i 12)))
      (set! i (+ i 16)))
    (while (<= (+ i 4) n)
      (ptr-put-v128-f32! dst i (ptr-load-v128-f32 src i))
      (set! i (+ i 4)))
    (while (< i n)
      (ptr-put-f32! dst i (ptr-load-f32 src i))
      (set! i (+ i 1)))))

;; Read the seqlock once per attempt, optionally validate it, and write only a successful snapshot.
;; Returns whether it succeeded and the revocation generation it saw.
(def- permit-read ((shm (ptr u64)) (expected (ptr u64)) (now_ms i64) (block_ms i64)
                   (out (ptr u64 mut)) (check i64)) -> (values i64 i64)
  (let ((tries i64 0))
    (while (< tries 64)
      (let ((s1 i64 (atomic-load-u64 shm (shr (offsetof adsp_permit_shm seq) 3) :acquire)))
        (if (= (bit-and s1 1) 0)
          (let* ((boot_id i64 (atomic-load-u64 shm (shr (offsetof adsp_permit_shm boot_id) 3) :relaxed))
                 (sensor i64 (atomic-load-u64 shm (shr (offsetof adsp_permit_shm sensor) 3) :relaxed))
                 (sess_id i64 (atomic-load-u64 shm (shr (offsetof adsp_permit_shm sess_id) 3) :relaxed))
                 (sess_epoch i64 (atomic-load-u64 shm (shr (offsetof adsp_permit_shm sess_epoch) 3) :relaxed))
                 (power_epoch i64 (atomic-load-u64 shm (shr (offsetof adsp_permit_shm power_epoch) 3) :relaxed))
                 (display_epoch i64 (atomic-load-u64 shm (shr (offsetof adsp_permit_shm display_epoch) 3) :relaxed))
                 (expires_ms i64 (atomic-load-u64 shm (shr (offsetof adsp_permit_shm expires_ms) 3) :relaxed))
                 (gen i64 (atomic-load-u64 shm (shr (offsetof adsp_permit_shm revocation_gen) 3) :relaxed))
                 (valid i64 (atomic-load-u64 shm (shr (offsetof adsp_permit_shm valid) 3) :relaxed))
                 (rail i64 (atomic-load-u64 shm (shr (offsetof adsp_permit_shm rail_ok) 3) :relaxed)))
            (fence-acq)
            (if (= s1 (atomic-load-u64 shm (shr (offsetof adsp_permit_shm seq) 3) :relaxed))
              (progn
                (if (!= check 0)
                  (progn
                    (if (or (!= boot_id (ptr-load-u64 expected (shr (offsetof adsp_permit_tuple boot_id) 3)))
                            (!= sensor (ptr-load-u64 expected (shr (offsetof adsp_permit_tuple sensor) 3)))
                            (!= sess_id (ptr-load-u64 expected (shr (offsetof adsp_permit_tuple sess_id) 3)))
                            (!= sess_epoch (ptr-load-u64 expected (shr (offsetof adsp_permit_tuple sess_epoch) 3)))
                            (!= power_epoch (ptr-load-u64 expected (shr (offsetof adsp_permit_tuple power_epoch) 3)))
                            (!= display_epoch (ptr-load-u64 expected (shr (offsetof adsp_permit_tuple display_epoch) 3))))
                      (return (values 0 0)))
                    (if (or (!= valid 1) (!= rail 1) (= expires_ms 0) (= block_ms 0)) (return (values 0 0)))
                    (if (u> block_ms (- -1 now_ms)) (return (values 0 0)))
                    (if (or (u> (+ now_ms block_ms) expires_ms) (u>= now_ms expires_ms)) (return (values 0 0)))))
                (if (not (ptr-null? out))
                  (progn
                    (ptr-put-u64! out (shr (offsetof adsp_permit_snapshot seq) 3) s1)
                    (ptr-put-u64! out (shr (+ (offsetof adsp_permit_snapshot tuple) (offsetof adsp_permit_tuple boot_id)) 3) boot_id)
                    (ptr-put-u64! out (shr (+ (offsetof adsp_permit_snapshot tuple) (offsetof adsp_permit_tuple sensor)) 3) sensor)
                    (ptr-put-u64! out (shr (+ (offsetof adsp_permit_snapshot tuple) (offsetof adsp_permit_tuple sess_id)) 3) sess_id)
                    (ptr-put-u64! out (shr (+ (offsetof adsp_permit_snapshot tuple) (offsetof adsp_permit_tuple sess_epoch)) 3) sess_epoch)
                    (ptr-put-u64! out (shr (+ (offsetof adsp_permit_snapshot tuple) (offsetof adsp_permit_tuple power_epoch)) 3) power_epoch)
                    (ptr-put-u64! out (shr (+ (offsetof adsp_permit_snapshot tuple) (offsetof adsp_permit_tuple display_epoch)) 3) display_epoch)
                    (ptr-put-u64! out (shr (offsetof adsp_permit_snapshot expires_ms) 3) expires_ms)
                    (ptr-put-u64! out (shr (offsetof adsp_permit_snapshot revocation_gen) 3) gen)
                    (ptr-put-u64! out (shr (offsetof adsp_permit_snapshot valid) 3) valid)
                    (ptr-put-u64! out (shr (offsetof adsp_permit_snapshot rail_ok) 3) rail)))
                (return (values 1 gen)))))))
      (set! tries (+ tries 1))))
  (return (values 0 0)))

;; Leave the permit page revoked, with an even sequence and a release fence.
(def adsp_os_media_permit_init ((shm (ptr adsp_permit_shm mut))) -> void
  (attrs (visibility default))
  (if (ptr-null? shm) (return))
  (let-mv ((page (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr shm) 0)
    (atomic-store-u64! page (shr (offsetof adsp_permit_shm seq) 3) 0 :relaxed)
    (atomic-store-u64! page (shr (offsetof adsp_permit_shm boot_id) 3) 0 :relaxed)
    (atomic-store-u64! page (shr (offsetof adsp_permit_shm sensor) 3) 0 :relaxed)
    (atomic-store-u64! page (shr (offsetof adsp_permit_shm sess_id) 3) 0 :relaxed)
    (atomic-store-u64! page (shr (offsetof adsp_permit_shm sess_epoch) 3) 0 :relaxed)
    (atomic-store-u64! page (shr (offsetof adsp_permit_shm power_epoch) 3) 0 :relaxed)
    (atomic-store-u64! page (shr (offsetof adsp_permit_shm display_epoch) 3) 0 :relaxed)
    (atomic-store-u64! page (shr (offsetof adsp_permit_shm expires_ms) 3) 0 :relaxed)
    (atomic-store-u64! page (shr (offsetof adsp_permit_shm revocation_gen) 3) 0 :relaxed)
    (atomic-store-u64! page (shr (offsetof adsp_permit_shm valid) 3) 0 :relaxed)
    (atomic-store-u64! page (shr (offsetof adsp_permit_shm rail_ok) 3) 0 :relaxed))
  (fence-rel))

;; Publish one permit update through the Boehm fenced seqlock, as its only writer.
(def adsp_os_media_permit_publish ((shm (ptr adsp_permit_shm mut)) (tuple (ptr adsp_permit_tuple)) (expires_ms u64)
                                   (revocation_gen u64) (valid u64) (rail_ok u64)) -> void
  (attrs (visibility default))
  (if (or (ptr-null? shm) (ptr-null? tuple)) (return))
  (let-mv ((page (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr shm) 0)
    (let ((s i64 (atomic-load-u64 page (shr (offsetof adsp_permit_shm seq) 3) :relaxed)))
      (atomic-store-u64! page (shr (offsetof adsp_permit_shm seq) 3) (+ s 1) :relaxed)
      (fence-rel)
      (atomic-store-u64! page (shr (offsetof adsp_permit_shm boot_id) 3) (field-get adsp_permit_tuple boot_id tuple) :relaxed)
      (atomic-store-u64! page (shr (offsetof adsp_permit_shm sensor) 3) (field-get adsp_permit_tuple sensor tuple) :relaxed)
      (atomic-store-u64! page (shr (offsetof adsp_permit_shm sess_id) 3) (field-get adsp_permit_tuple sess_id tuple) :relaxed)
      (atomic-store-u64! page (shr (offsetof adsp_permit_shm sess_epoch) 3) (field-get adsp_permit_tuple sess_epoch tuple) :relaxed)
      (atomic-store-u64! page (shr (offsetof adsp_permit_shm power_epoch) 3) (field-get adsp_permit_tuple power_epoch tuple) :relaxed)
      (atomic-store-u64! page (shr (offsetof adsp_permit_shm display_epoch) 3) (field-get adsp_permit_tuple display_epoch tuple) :relaxed)
      (atomic-store-u64! page (shr (offsetof adsp_permit_shm expires_ms) 3) expires_ms :relaxed)
      (atomic-store-u64! page (shr (offsetof adsp_permit_shm revocation_gen) 3) revocation_gen :relaxed)
      (atomic-store-u64! page (shr (offsetof adsp_permit_shm valid) 3) valid :relaxed)
      (atomic-store-u64! page (shr (offsetof adsp_permit_shm rail_ok) 3) rail_ok :relaxed)
      (atomic-store-u64! page (shr (offsetof adsp_permit_shm seq) 3) (+ s 2) :release))))

;; Read a consistent permit snapshot, failing closed when the seqlock stays busy.
(def adsp_os_media_permit_read_snapshot ((shm (ptr adsp_permit_shm)) (out_snap (ptr adsp_permit_snapshot mut))) -> i32
  (attrs (visibility default))
  (if (or (ptr-null? shm) (ptr-null? out_snap)) (return 0))
  (let-mv ((page (ptr u64 mut)) (out (ptr u64 mut))) (call-leaf as-words (ptr-addr shm) (ptr-addr out_snap))
    (let-mv ((ok i64) (_g i64)) (call-leaf permit-read page page 0 0 out 0)
      (return ok))))

;; Check identity, validity, the power rail, and overflow-safe expiry for one snapshot.
(def adsp_os_media_permit_read_valid ((shm (ptr adsp_permit_shm)) (expected (ptr adsp_permit_tuple)) (now_ms u64)
                                      (block_ms u64) (out_snap (ptr adsp_permit_snapshot mut))) -> i32
  (attrs (visibility default))
  (if (or (ptr-null? shm) (ptr-null? expected)) (return 0))
  (let-mv ((page (ptr u64 mut)) (ids (ptr u64 mut))) (call-leaf as-words (ptr-addr shm) (ptr-addr expected))
    (let-mv ((out (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr out_snap) 0)
      (let-mv ((ok i64) (_g i64)) (call-leaf permit-read page ids now_ms block_ms out 1)
        (return ok)))))

;; Blocks in a ring.
(def- ring-slots () -> i64 (return (/ (countof adsp_os_media_ring slots) (sizeof adsp_os_media_block))))

;; Bind an empty four-slot ring to its permit page, clearing slots but no padding. permit_shm is
;; a word pointer because the verifier lets no leaf store a struct pointer.
(def adsp_os_media_ring_init ((ring (ptr adsp_os_media_ring mut)) (permit_shm (ptr u64))) -> i32
  (attrs (visibility default))
  (if (or (ptr-null? ring) (ptr-null? permit_shm)) (return -1))
  (let-mv ((r (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr ring) 0)
    (atomic-store-u64! r (shr (offsetof adsp_os_media_ring head) 3) 0 :relaxed)
    (atomic-store-u64! r (shr (offsetof adsp_os_media_ring tail) 3) 0 :relaxed)
    (atomic-store-u64! r (shr (offsetof adsp_os_media_ring dropped_blocks) 3) 0 :relaxed))
  (field-put! adsp_os_media_ring permit_shm ring (ptr-addr permit_shm))
  (field-slice slots adsp_os_media_ring slots ring)
  (let ((i i64 0))
    (while (< i (len slots))
      (put-u64! slots i 0)
      (set! i (+ i 8))))
  (fence-rel)
  (return 0))

;; Return the modular ring occupancy, capped at the four slots a valid ring can hold.
(def adsp_os_media_ring_occupancy ((ring (ptr adsp_os_media_ring))) -> u64
  (attrs (visibility default))
  (if (ptr-null? ring) (return 0))
  (let-mv ((r (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr ring) 0)
    (let* ((tail i64 (atomic-load-u64 r (shr (offsetof adsp_os_media_ring tail) 3) :acquire))
           (head i64 (atomic-load-u64 r (shr (offsetof adsp_os_media_ring head) 3) :acquire))
           (occ i64 (- head tail)))
      (return (if (u> occ (call-leaf ring-slots)) (call-leaf ring-slots) occ)))))

;; Return how many blocks the producer dropped because the ring was full.
(def adsp_os_media_ring_dropped ((ring (ptr adsp_os_media_ring))) -> u64
  (attrs (visibility default))
  (if (ptr-null? ring) (return 0))
  (let-mv ((r (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr ring) 0)
    (return (atomic-load-u64 r (shr (offsetof adsp_os_media_ring dropped_blocks) 3) :acquire))))

;; Validate the ring's permit, failing closed when the stored pointer is null. Returns success and generation.
(def- ring-permit ((ring (ptr adsp_os_media_ring)) (expected (ptr adsp_permit_tuple)) (now_ms i64)
                   (block_ms i64)) -> (values i64 i64)
  (let ((addr i64 (field-get adsp_os_media_ring permit_shm ring)))
    (if (= addr 0) (return (values 0 0)))
    (let-mv ((page (ptr u64 mut)) (none (ptr u64 mut))) (call-leaf as-words addr 0)
      (let-mv ((ids (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr expected) 0)
        (let-mv ((ok i64) (gen i64)) (call-leaf permit-read page ids now_ms block_ms none 1)
          (return (values ok gen)))))))

;; Byte offset in slots of the block that a wrapping head or tail ticket names.
(def- slot-offset ((ticket i64)) -> i64
  (return (* (bit-and ticket (- (call-leaf ring-slots) 1)) (sizeof adsp_os_media_block))))

;; Publish the slot at head, whose samples are in place, or a scrubbed one when ok is zero. Denied blocks pass gen 0.
(def- commit-slot ((ring (ptr adsp_os_media_ring mut)) (frames i64) (now_ms i64) (gen i64) (ok i64)) -> void
  (let-mv ((r (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr ring) 0)
    (let* ((h i64 (atomic-load-u64 r (shr (offsetof adsp_os_media_ring head) 3) :relaxed))
           (off i64 (call-leaf slot-offset h)))
      (field-slice slots adsp_os_media_ring slots ring)
      (if (= ok 0) (call-leaf scrub-pcm slots off))
      (field-put! adsp_os_media_block rev_gen slots off gen)
      (field-put! adsp_os_media_block capture_ms slots off now_ms)
      (field-put! adsp_os_media_block frames slots off frames)
      (field-put! adsp_os_media_block validity slots off (if (= ok 0) 0 1))
      (atomic-store-u64! r (shr (offsetof adsp_os_media_ring head) 3) (+ h 1) :release))))

;; Validate a producer block, claim ring space, check the permit, and copy the block into its slot, zeroing
;; the rest. Returns 0 and the permit's generation when the block still needs produce-end, else a final status.
(def- produce-begin ((ring (ptr adsp_os_media_ring mut)) (expected (ptr adsp_permit_tuple)) (src (ptr f32))
                     (frames i64) (now_ms i64) (block_ms i64)) -> (values i64 i64)
  (if (or (ptr-null? ring) (ptr-null? expected) (ptr-null? src) (= frames 0) (> frames (countof adsp_os_media_block pcm)))
    (return (values -1 0)))
  (if (= (field-get adsp_os_media_ring permit_shm ring) 0) (return (values -1 0)))
  (let-mv ((r (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr ring) 0)
    (let* ((h i64 (atomic-load-u64 r (shr (offsetof adsp_os_media_ring head) 3) :relaxed))
           (tl i64 (atomic-load-u64 r (shr (offsetof adsp_os_media_ring tail) 3) :acquire)))
      (if (u>= (- h tl) (call-leaf ring-slots))
        (let ((d i64 (atomic-load-u64 r (shr (offsetof adsp_os_media_ring dropped_blocks) 3) :relaxed)))
          (atomic-store-u64! r (shr (offsetof adsp_os_media_ring dropped_blocks) 3) (+ d 1) :release)
          (return (values 3 0))))
      (let-mv ((ok i64) (gen i64)) (call-leaf ring-permit ring expected now_ms block_ms)
        (if (= ok 0)
          (progn
            (call-leaf commit-slot ring frames now_ms 0 0)
            (return (values 1 0))))
        (field-slice slots adsp_os_media_ring slots ring)
        (call-leaf store-pcm slots (call-leaf slot-offset h) src frames)
        (return (values 0 gen))))))

;; Revalidate the permit after the copy, scrubbing the slot when it lapsed or its generation moved.
(def- produce-end ((ring (ptr adsp_os_media_ring mut)) (expected (ptr adsp_permit_tuple)) (frames i64)
                   (now_ms i64) (block_ms i64) (gen0 i64)) -> i64
  (let-mv ((ok i64) (gen i64)) (call-leaf ring-permit ring expected now_ms block_ms)
    (if (or (= ok 0) (!= gen gen0))
      (progn
        (call-leaf commit-slot ring frames now_ms 0 0)
        (return 2)))
    (call-leaf commit-slot ring frames now_ms gen0 1)
    (return 0)))

;; Publish a block without a mid-copy hook.
(def adsp_os_media_ring_produce ((ring (ptr adsp_os_media_ring mut)) (expected (ptr adsp_permit_tuple)) (src_pcm (ptr f32))
                                 (frames u32) (now_ms u64) (block_ms u64)) -> i32
  (attrs (visibility default))
  (let-mv ((step i64) (gen i64)) (call-leaf produce-begin ring expected src_pcm frames now_ms block_ms)
    (if (!= step 0) (return step))
    (return (call-leaf produce-end ring expected frames now_ms block_ms gen))))

;; First half of a publish with a hook. Zero asks C to run the hook and then the second half with out_gen.
(def adsp_s_omg_gate_prod_pre ((ring (ptr adsp_os_media_ring mut)) (expected (ptr adsp_permit_tuple)) (src_pcm (ptr f32))
                               (frames u32) (now_ms u64) (block_ms u64) (out_gen (ptr u64 mut))) -> i32
  (let-mv ((step i64) (gen i64)) (call-leaf produce-begin ring expected src_pcm frames now_ms block_ms)
    (ptr-put-u64! out_gen 0 gen)
    (return step)))

;; Second half of a publish with a hook.
(def adsp_s_omg_gate_prod_post ((ring (ptr adsp_os_media_ring mut)) (expected (ptr adsp_permit_tuple)) (frames u32)
                                (now_ms u64) (block_ms u64) (gen u64)) -> i32
  (return (call-leaf produce-end ring expected frames now_ms block_ms gen)))

;; Pop one block after revalidating its permit and generation, muting out_cap on any failure and scrubbing
;; the slot. Returns the public status and the frame count, which is 0 unless a block was there.
(def- consume-core ((ring (ptr adsp_os_media_ring mut)) (expected (ptr adsp_permit_tuple)) (now_ms i64) (block_ms i64)
                    (out_cap (ptr f32 mut))) -> (values i64 i64)
  (if (= (field-get adsp_os_media_ring permit_shm ring) 0) (return (values -1 0)))
  (let-mv ((r (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr ring) 0)
    (let* ((h i64 (atomic-load-u64 r (shr (offsetof adsp_os_media_ring head) 3) :acquire))
           (tl i64 (atomic-load-u64 r (shr (offsetof adsp_os_media_ring tail) 3) :relaxed)))
      (if (= tl h) (return (values 4 0)))
      (field-slice slots adsp_os_media_ring slots ring)
      (let* ((off i64 (call-leaf slot-offset tl))
             (n0 i64 (field-get adsp_os_media_block frames slots off))
             (n i64 (if (> n0 (countof adsp_os_media_block pcm)) (countof adsp_os_media_block pcm) n0))
             (validity i64 (field-get adsp_os_media_block validity slots off))
             (slot_gen i64 (field-get adsp_os_media_block rev_gen slots off)))
        (let-mv ((ok i64) (gen i64)) (call-leaf ring-permit ring expected now_ms block_ms)
          (let ((auth i64 (if (and (> n 0) (= validity 1) (!= ok 0) (= gen slot_gen)) 1 0)))
            (if (= auth 1)
              (call-leaf load-pcm out_cap slots off n)
              (call-leaf fill-pcm out_cap n 0))
            (call-leaf scrub-pcm slots off)
            (field-put! adsp_os_media_block validity slots off 0)
            (field-put! adsp_os_media_block rev_gen slots off 0)
            (field-put! adsp_os_media_block frames slots off 0)
            (atomic-store-u64! r (shr (offsetof adsp_os_media_ring tail) 3) (+ tl 1) :release)
            (return (values (- 1 auth) n))))))))

;; Pop one block into out_capture and report its frame count and validity.
(def adsp_os_media_ring_consume ((ring (ptr adsp_os_media_ring mut)) (expected (ptr adsp_permit_tuple)) (now_ms u64)
                                 (block_ms u64) (out_capture (ptr f32 mut)) (out_frames (ptr u32 mut))
                                 (out_validity (ptr u32 mut))) -> i32
  (attrs (visibility default))
  (if (or (ptr-null? ring) (ptr-null? expected) (ptr-null? out_capture) (ptr-null? out_frames) (ptr-null? out_validity))
    (return -1))
  (let-mv ((rc i64) (n i64)) (call-leaf consume-core ring expected now_ms block_ms out_capture)
    (if (>= rc 0)
      (progn
        (ptr-put-u32! out_frames 0 n)
        (ptr-put-u32! out_validity 0 (if (= rc 0) 1 0))))
    (return rc)))

;; Validate a callback block, consume it into cap_buf, cap its frame count, and say whether it stayed authorized.
;; A negative result is final. 0 means run the post-authorization hook first, 1 muted and 4 empty.
(def adsp_s_omg_gate_proc_begin ((ring (ptr adsp_os_media_ring mut)) (expected (ptr adsp_permit_tuple)) (now_ms u64)
                                 (block_ms u64) (far_end (ptr f32)) (frames_cap u32) (out_speaker (ptr f32))
                                 (out_send (ptr f32)) (out_frames (ptr u32 mut)) (has_process i32)
                                 (has_slab i32) (cap_buf (ptr f32 mut))) -> i32
  (if (or (ptr-null? ring) (ptr-null? expected) (ptr-null? far_end) (ptr-null? out_speaker)
          (ptr-null? out_send) (ptr-null? out_frames) (= frames_cap 0) (> frames_cap (countof adsp_os_media_block pcm))
          (and (!= has_process 0) (= has_slab 0)))
    (return -1))
  (let-mv ((rc i64) (n0 i64)) (call-leaf consume-core ring expected now_ms block_ms cap_buf)
    (if (< rc 0) (return rc))
    (ptr-put-u32! out_frames 0 (if (> n0 frames_cap) frames_cap n0))
    (return rc)))

;; Mark the block's validity for the kernel, or finish without a kernel when the caller supplied none.
;; consume-core has already silenced a muted cap_buf, so the kernel and the fallback send both see silence.
;; Step 10 asks C to run the kernel on authorized audio and 11 on muted audio. The rest is final. An empty ring's 4
;; has no frames, so it passes through.
(def adsp_s_omg_gate_proc_prepare ((step i32) (cap_buf (ptr f32)) (val_buf (ptr f32 mut)) (far_end (ptr f32))
                                   (out_speaker (ptr f32 mut)) (out_send (ptr f32 mut)) (n u32)
                                   (has_process i32)) -> i32
  (call-leaf fill-pcm val_buf n (if (= step 0) 1065353216 0))
  (if (and (!= has_process 0) (> n 0)) (return (+ step 10)))
  (call-leaf copy-pcm out_speaker far_end n)
  (call-leaf copy-pcm out_send cap_buf n)
  (return step))

;; Settle a callback after the kernel ran, so authorized errors scrub both outputs.
;; Muted audio always loses its send block, whatever the kernel returned or wrote there.
(def adsp_s_omg_gate_proc_finish ((step i32) (process_rc i32) (out_speaker (ptr f32 mut))
                                  (out_send (ptr f32 mut)) (n u32)) -> i32
  (if (and (= step 10) (= process_rc 0)) (return 0))
  (if (= step 10) (call-leaf fill-pcm out_speaker n 0))
  (call-leaf fill-pcm out_send n 0)
  (return (if (= step 10) -1 1)))
