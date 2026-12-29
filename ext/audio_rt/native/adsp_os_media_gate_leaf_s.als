;;; AlienOS media gate: a fenced seqlock for the capture permit and a wait-free four-slot SPSC block ring.
;;; Every function of its C API is a leaf here, including the two that call back into the embedder.
;;; Build with --hidden --allow-extern-c --allow-fp-simd --verify-ir. The object needs no C file beside it, and
;;; --emit-header with --emit-struct-defs writes its C header.
;;; Permit readers (adsp_os_media_permit_read_snapshot, adsp_os_media_permit_read_valid) return a boolean: 1 for a
;;; valid snapshot/permit and 0 for any failure (including bad arguments or exceeding the 64-attempt seqlock bound).
;;; Status codes: ring_init returns 0 or -1 (bad argument); ring_produce and ring_produce_ex return 0, 1 or 2 (permit
;;; failure before or after the copy), 3 (ring full), or -1 (bad argument); ring_consume returns 0, 1 (permit failure),
;;; 4 (ring empty), or -1 (bad argument); consume_and_process returns 0, 1 (permit failure), 4 (ring empty), or -1
;;; (bad argument or non-zero kernel callback return, in which case outputs are zeroed).

;; The layouts of the C API. os_media_gate_leaf_s_test.aln pins every size, offset and type that the generated header
;; gives them. slots holds four blocks as plain bytes, so that a leaf can take a checked slice of it.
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
  (permit_shm (ptr adsp_permit_shm)) (slots (array u8 15456)))

;; View structs or samples as words, since atomics take no struct pointer.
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

;; Bind an empty four-slot ring to its permit page, clearing slots but no padding.
(def adsp_os_media_ring_init ((ring (ptr adsp_os_media_ring mut)) (permit_shm (ptr adsp_permit_shm))) -> i32
  (attrs (visibility default))
  (if (or (ptr-null? ring) (ptr-null? permit_shm)) (return -1))
  (let-mv ((r (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr ring) 0)
    (atomic-store-u64! r (shr (offsetof adsp_os_media_ring head) 3) 0 :relaxed)
    (atomic-store-u64! r (shr (offsetof adsp_os_media_ring tail) 3) 0 :relaxed)
    (atomic-store-u64! r (shr (offsetof adsp_os_media_ring dropped_blocks) 3) 0 :relaxed))
  (field-put! adsp_os_media_ring permit_shm ring permit_shm)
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
  (let ((shm (ptr adsp_permit_shm) (field-get adsp_os_media_ring permit_shm ring)))
    (if (ptr-null? shm) (return (values 0 0)))
    (let-mv ((page (ptr u64 mut)) (none (ptr u64 mut))) (call-leaf as-words (ptr-addr shm) 0)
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
  (if (ptr-null? (field-get adsp_os_media_ring permit_shm ring)) (return (values -1 0)))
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

;; Publish a block, running the mid-copy hook between the copy and the second permit check.
(def adsp_os_media_ring_produce_ex ((ring (ptr adsp_os_media_ring mut)) (expected (ptr adsp_permit_tuple)) (src_pcm (ptr f32))
                                    (frames u32) (now_ms u64) (block_ms u64)
                                    (mid_copy_hook (c-fn ((ctx c-ptr)) -> void)) (hook_ctx c-ptr)) -> i32
  (attrs (visibility default))
  (let-mv ((step i64) (gen i64)) (call-leaf produce-begin ring expected src_pcm frames now_ms block_ms)
    (if (!= step 0) (return step))
    (if (not (ptr-null? mid_copy_hook)) (call-fn-ptr mid_copy_hook hook_ctx))
    (return (call-leaf produce-end ring expected frames now_ms block_ms gen))))

;; Inspect the block at tail and revalidate its permit and generation. Returns the public status and the frame
;; count, which is 0 unless a block was there. After status 0 or 1 the caller has to release the slot.
(def- claim-slot ((ring (ptr adsp_os_media_ring mut)) (expected (ptr adsp_permit_tuple)) (now_ms i64)
                  (block_ms i64)) -> (values i64 i64)
  (if (ptr-null? (field-get adsp_os_media_ring permit_shm ring)) (return (values -1 0)))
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
          (return (values (if (and (> n 0) (= validity 1) (!= ok 0) (= gen slot_gen)) 0 1) n)))))))

;; Byte offset in slots of the block at tail, which only the consumer moves.
(def- tail-offset ((ring (ptr adsp_os_media_ring))) -> i64
  (let-mv ((r (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr ring) 0)
    (return (call-leaf slot-offset (atomic-load-u64 r (shr (offsetof adsp_os_media_ring tail) 3) :relaxed)))))

;; Scrub the claimed slot at tail and hand it back to the producer.
(def- release-slot ((ring (ptr adsp_os_media_ring mut))) -> void
  (let-mv ((r (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr ring) 0)
    (let* ((tl i64 (atomic-load-u64 r (shr (offsetof adsp_os_media_ring tail) 3) :relaxed))
           (off i64 (call-leaf slot-offset tl)))
      (field-slice slots adsp_os_media_ring slots ring)
      (call-leaf scrub-pcm slots off)
      (field-put! adsp_os_media_block validity slots off 0)
      (field-put! adsp_os_media_block rev_gen slots off 0)
      (field-put! adsp_os_media_block frames slots off 0)
      (atomic-store-u64! r (shr (offsetof adsp_os_media_ring tail) 3) (+ tl 1) :release))))

;; Pop one block into out_capture and report its frame count and validity.
(def adsp_os_media_ring_consume ((ring (ptr adsp_os_media_ring mut)) (expected (ptr adsp_permit_tuple)) (now_ms u64)
                                 (block_ms u64) (out_capture (ptr f32 mut)) (out_frames (ptr u32 mut))
                                 (out_validity (ptr u32 mut))) -> i32
  (attrs (visibility default))
  (if (or (ptr-null? ring) (ptr-null? expected) (ptr-null? out_capture) (ptr-null? out_frames) (ptr-null? out_validity))
    (return -1))
  (let-mv ((rc i64) (n i64)) (call-leaf claim-slot ring expected now_ms block_ms)
    (if (< rc 0) (return rc))
    (if (< rc 2)
      (progn
        (field-slice slots adsp_os_media_ring slots ring)
        (if (= rc 0)
          (call-leaf load-pcm out_capture slots (call-leaf tail-offset ring) n)
          (call-leaf fill-pcm out_capture n 0))
        (call-leaf release-slot ring)))
    (ptr-put-u32! out_frames 0 n)
    (ptr-put-u32! out_validity 0 (if (= rc 0) 1 0))
    (return rc)))

;; Settle a callback after the kernel ran, so authorized errors scrub both outputs. Muted audio (rc 1) always
;; loses its send block, whatever the kernel returned or wrote there.
(def- settle-outputs ((rc i64) (failed i64) (out_speaker (ptr f32 mut)) (out_send (ptr f32 mut)) (n i64)) -> i64
  (if (= rc 0)
    (progn
      (if (= failed 0) (return 0))
      (call-leaf fill-pcm out_speaker n 0)))
  (call-leaf fill-pcm out_send n 0)
  (return (if (= rc 0) -1 1)))

;; Run one block through the embedder's kernel, or pass it through when there is none. The post-authorization
;; hook runs only for authorized audio, after the slot went back to the producer. The kernel's table holds void *
;; entries, which have to be mutable, so far_end is too although nothing here writes it. cap and valid hold two samples
;; a word, since the verifier bounds indexed stack stores only for integers. They start zeroed, which is what
;; muted audio needs.
(def adsp_os_media_consume_and_process ((ring (ptr adsp_os_media_ring mut)) (expected (ptr adsp_permit_tuple)) (now_ms u64)
                                        (block_ms u64) (far_end (ptr f32 mut)) (frames_cap u32) (out_speaker (ptr f32 mut))
                                        (out_send (ptr f32 mut)) (out_frames (ptr u32 mut))
                                        (process_fn (c-fn ((slab c-ptr) (in (ptr c-ptr) :borrowed) (out (ptr c-ptr) :borrowed)
                                                           (frames u32)) -> i32))
                                        (slab c-ptr) (post_auth_hook (c-fn ((ctx c-ptr)) -> void)) (hook_ctx c-ptr)) -> i32
  (attrs (visibility default))
  (if (or (ptr-null? ring) (ptr-null? expected) (ptr-null? far_end) (ptr-null? out_speaker)
          (ptr-null? out_send) (ptr-null? out_frames) (= frames_cap 0) (> frames_cap (countof adsp_os_media_block pcm))
          (and (not (ptr-null? process_fn)) (ptr-null? slab)))
    (return -1))
  (let-mv ((rc i64) (n0 i64)) (call-leaf claim-slot ring expected now_ms block_ms)
    (if (< rc 0) (return -1))
    (alloca-fixed cap (array u64 480)
      (alloca-fixed valid (array u64 480)
        (if (= rc 0)
          (let ((pcm i64 (+ (call-leaf tail-offset ring) (offsetof adsp_os_media_block pcm))) (i i64 0))
            (field-slice slots adsp_os_media_ring slots ring)
            (while (< i (shl n0 2))
              (ptr-put-u64! cap (shr i 3) (load-u64 slots (+ pcm i)))
              (ptr-put-u64! valid (shr i 3) 4575657222473777152)
              (set! i (+ i 8)))))
        (if (< rc 2) (call-leaf release-slot ring))
        (let ((n i64 (if (> n0 frames_cap) frames_cap n0)))
          (ptr-put-u32! out_frames 0 n)
          (if (and (= rc 0) (not (ptr-null? post_auth_hook))) (call-fn-ptr post_auth_hook hook_ctx))
          (if (or (ptr-null? process_fn) (= n 0))
            (let-mv ((send (ptr u64 mut)) (_n (ptr u64 mut))) (call-leaf as-words (ptr-addr out_send) 0)
              (call-leaf copy-pcm out_speaker far_end n)
              (let ((i i64 0))
                (while (< (+ i 1) n)
                  (ptr-put-u64! send (shr i 1) (ptr-load-u64 cap (shr i 1)))
                  (set! i (+ i 2)))
                (if (< i n)
                  (ptr-put-f32! out_send i (bits->f32 (bit-and (ptr-load-u64 cap (shr i 1)) 4294967295)))))
              (return rc)))
          (alloca-ptr-table ins 3
            (alloca-ptr-table outs 2
              (ptr-table-set! ins 0 cap)
              (ptr-table-set! ins 1 far_end)
              (ptr-table-set! ins 2 valid)
              (ptr-table-set! outs 0 out_speaker)
              (ptr-table-set! outs 1 out_send)
              (let ((failed i64 (if (= (call-fn-ptr process_fn slab ins outs n) 0) 0 1)))
                (return (call-leaf settle-outputs rc failed out_speaker out_send n))))))))))
