;;; Independent reference kernels for alien_s_os_bench.aln, in Typed Alien-S.
;;; They restate the Layer-0 leaves of tests/alien_s_os_selftest.aln in the plain order of a systems implementation and
;;; keep the same leaf call boundaries. The runner compiles this file with the released pipeline (build/alien -O2) and
;;; the leaves under test with the assembled compiler, then requires both to produce the same checksum.

(struct-layout ObjEntry (epoch u64) (owner u32) (kind u16) (state u16))
(struct-layout CapSlot (obj u64) (epoch u64) (rights u32) (slot_epoch u32) (kind u16) (flags u16))
(struct-layout IpcRingHdr (head u32) (tail u32) (mask u32) (dropped u32))
(struct-layout IpcDesc (frame u64) (src u32) (dst u32) (slot u32) (len u32))

;; Take the lowest clear bit of the frame bitmap, or return -1 when every frame is in use.
(def ref_frame_alloc ((bm (slice u8 mut))) -> i64
  (let ((off i64 0) (last i64 (- (len bm) 8)))
    (while (<= off last)
      (let ((w i64 (load-u64 bm off)))
        (if (!= w -1)
          (let ((bit i64 (ctz (bit-not w))))
            (put-u64! bm off (bit-or w (shl 1 bit)))
            (return (+ (* off 8) bit)))))
      (set! off (+ off 8)))
    (return -1)))

;; Clear the bit of one frame, or return -1 for a frame outside the bitmap.
(def ref_frame_free ((bm (slice u8 mut)) (frame i64)) -> i64
  (if (< frame 0) (return -1))
  (let ((off i64 (* (shr frame 6) 8)))
    (if (or (< (len bm) 8) (> off (- (len bm) 8))) (return -1))
    (put-u64! bm off (bit-and (load-u64 bm off) (bit-not (shl 1 (bit-and frame 63)))))
    (return 0)))

;; Build a page table entry from a physical address, its low flag bits and a no-execute request.
(def ref_pte_encode ((phys i64) (flags i64) (nx i64)) -> i64
  (return (bit-or (bit-or (bit-and phys 4503599627366400) (bit-and flags 4095)) (if (!= nx 0) (shl 1 63) 0))))

;; Physical address held in a page table entry.
(def ref_pte_phys ((pte i64)) -> i64 (return (bit-and pte 4503599627366400)))

;; 1 when a present user entry allows the access, which an instruction fetch from a no-execute page is not.
(def ref_pte_check ((pte i64) (exec i64)) -> i64
  (if (!= (bit-and pte 3) 3) (return 0))
  (return (if (and (!= exec 0) (!= (shr pte 63) 0)) 0 1)))

;; Epoch of an object, or -1 for an id outside the table.
(def ref_obj_epoch ((objs (slice u8)) (id i64)) -> i64
  (let ((off i64 (* id (sizeof ObjEntry))))
    (if (or (< id 0)
          (< (len objs) (sizeof ObjEntry))
          (> off (- (len objs) (sizeof ObjEntry))))
      (return -1))
    (return (field-get ObjEntry epoch objs off))))

;; Fill a capability slot for an object: both holds the object id above the slot number.
(def ref_cap_mint ((caps (slice u8 mut)) (objs (slice u8)) (both i64) (rights i64)) -> i64
  (let* ((obj i64 (shr both 32))
         (off i64 (* (bit-and both 0xffffffff) (sizeof CapSlot)))
         (epoch i64 (call-leaf ref_obj_epoch objs obj)))
    (if (or (< epoch 0)
          (< (len caps) (sizeof CapSlot))
          (> off (- (len caps) (sizeof CapSlot))))
      (return -1))
    (field-put! CapSlot obj caps off obj)
    (field-put! CapSlot epoch caps off epoch)
    (field-put! CapSlot rights caps off rights)
    (field-put! CapSlot slot_epoch caps off 1)
    (put-u32! caps (+ off (offsetof CapSlot kind)) 65537)
    (return 0)))

;; 1 when a live slot's epoch still matches its object and it grants every requested right.
(def ref_cap_check ((caps (slice u8)) (objs (slice u8)) (slot i64) (req i64)) -> i64
  (let ((off i64 (* slot (sizeof CapSlot))))
    (if (or (< slot 0)
          (< (len caps) (sizeof CapSlot))
          (> off (- (len caps) (sizeof CapSlot))))
      (return 0))
    (if (= (field-get CapSlot flags caps off) 0) (return 0))
    (let ((epoch i64 (field-get CapSlot epoch caps off))
          (cur i64 (call-leaf ref_obj_epoch objs (field-get CapSlot obj caps off))))
      (return (if (and (= epoch cur) (= (bit-and (field-get CapSlot rights caps off) req) req)) 1 0)))))

;; Drop a slot's live flag and advance its epoch, which stays at its maximum once it gets there.
(def ref_cap_revoke ((caps (slice u8 mut)) (slot i64)) -> i64
  (let ((off i64 (* slot (sizeof CapSlot))))
    (if (or (< slot 0)
          (< (len caps) (sizeof CapSlot))
          (> off (- (len caps) (sizeof CapSlot))))
      (return -1))
    (let ((epoch i64 (field-get CapSlot slot_epoch caps off)))
      (field-put! CapSlot flags caps off 0)
      (if (< epoch 0xffffffff) (field-put! CapSlot slot_epoch caps off (+ epoch 1)))
      (return 0))))

;; Append one message descriptor: -1 for a short ring, -2 when it is full, -3 for a descriptor outside it.
(def ref_ring_push ((ring (slice u8 mut)) (frame i64) (src i64) (dst i64) (bytes i64)) -> i64
  (if (< (len ring) (sizeof IpcRingHdr)) (return -1))
  (let ((head i64 (field-get IpcRingHdr head ring 0))
        (tail i64 (field-get IpcRingHdr tail ring 0))
        (mask i64 (field-get IpcRingHdr mask ring 0)))
    (if (>= (- tail head) (+ mask 1)) (return -2))
    (let ((off i64 (+ (sizeof IpcRingHdr) (* (bit-and tail mask) (sizeof IpcDesc)))))
      (if (or (< (len ring) (sizeof IpcDesc)) (> off (- (len ring) (sizeof IpcDesc)))) (return -3))
      (field-put! IpcDesc frame ring off frame)
      (field-put! IpcDesc src ring off src)
      (field-put! IpcDesc dst ring off dst)
      (field-put! IpcDesc slot ring off 0)
      (field-put! IpcDesc len ring off bytes)
      (field-put! IpcRingHdr tail ring 0 (+ tail 1))
      (return 0))))

;; Take the oldest frame from the ring: -1 for a short or empty ring, -3 for a descriptor outside it.
(def ref_ring_pop ((ring (slice u8 mut))) -> i64
  (if (< (len ring) (sizeof IpcRingHdr)) (return -1))
  (let ((head i64 (field-get IpcRingHdr head ring 0)) (tail i64 (field-get IpcRingHdr tail ring 0)))
    (if (= head tail) (return -1))
    (let ((off i64 (+ (sizeof IpcRingHdr)
                      (* (bit-and head (field-get IpcRingHdr mask ring 0)) (sizeof IpcDesc)))))
      (if (or (< (len ring) (sizeof IpcDesc)) (> off (- (len ring) (sizeof IpcDesc)))) (return -3))
      (let ((frame i64 (field-get IpcDesc frame ring off)))
        (field-put! IpcRingHdr head ring 0 (+ head 1))
        (return frame)))))

;; Allocate and free one frame n times.
(def- ref_bitmap ((n i64) (bm (slice u8 mut))) -> i64
  (let ((i i64 0) (sum i64 0))
    (while (< i n)
      (let ((f i64 (call-leaf ref_frame_alloc bm)))
        (set! sum (+ sum (+ f (call-leaf ref_frame_free bm f)))))
      (set! i (+ i 1)))
    (return sum)))

;; Write one entry and walk the one before it n times, in a table of 256 entries.
(def- ref_pte ((n i64) (pt (slice u8 mut))) -> i64
  (let ((i i64 0) (sum i64 0))
    (while (< i n)
      (put-u64! pt (* (bit-and i 255) 8) (call-leaf ref_pte_encode (shl i 12) 3 (bit-and i 2)))
      (let* ((walked i64 (load-u64 pt (* (bit-and (- i 1) 255) 8)))
             (phys i64 (call-leaf ref_pte_phys walked)))
        (set! sum (+ sum (+ (shr phys 12) (call-leaf ref_pte_check walked (bit-and i 1))))))
      (set! i (+ i 1)))
    (return sum)))

;; Mint, check and revoke a capability n times, over eight slots.
(def- ref_caps ((n i64) (caps (slice u8 mut)) (objs (slice u8))) -> i64
  (let ((i i64 0) (sum i64 0))
    (while (< i n)
      (let* ((slot i64 (bit-and i 7))
             (mint i64 (call-leaf ref_cap_mint caps objs (bit-or (shl slot 32) slot) 39))
             (check i64 (call-leaf ref_cap_check caps objs slot 3)))
        (set! sum (+ sum (+ (+ mint check) (call-leaf ref_cap_revoke caps slot)))))
      (set! i (+ i 1)))
    (return sum)))

;; Push four messages and pop four messages n times.
(def- ref_ipc ((n i64) (ring (slice u8 mut))) -> i64
  (let ((i i64 0) (sum i64 0) (j i64 0))
    (while (< i n)
      (set! j 0)
      (while (< j 4) (set! sum (+ sum (call-leaf ref_ring_push ring (+ i j) 1 2 4096))) (set! j (+ j 1)))
      (set! j 0)
      (while (< j 4) (set! sum (+ sum (call-leaf ref_ring_pop ring))) (set! j (+ j 1)))
      (set! i (+ i 1)))
    (return sum)))

;; Run kernel 0 bitmap, 1 PTE, 2 capability or 3 IPC, with the signature of the image entry under test.
(def os_ref_run ((kernel i64) (n i64) (a (slice u8 mut)) (b (slice u8))) -> i64
  (cond
    ((= kernel 0) (return (call-leaf ref_bitmap n a)))
    ((= kernel 1) (return (call-leaf ref_pte n a)))
    ((= kernel 2) (return (call-leaf ref_caps n a b)))
    (else (return (call-leaf ref_ipc n a)))))

;; Reset both buffers to the kernel's starting state and return how many bytes of the first one it uses.
(def os_ref_init ((kernel i64) (a (slice u8 mut)) (b (slice u8 mut))) -> i64
  (slice-memset! a 0 0 (len a))
  (slice-memset! b 0 0 (len b))
  (cond
    ((= kernel 0) (put-u64! a 0 -1) (put-u64! a 8 31) (return 16))
    ((= kernel 1) (return 2048))
    ((= kernel 2)
     (let ((i i64 0))
       (while (< i 8)
         (field-put! ObjEntry epoch b (* i (sizeof ObjEntry)) (+ i 1))
         (set! i (+ i 1)))
       (return (* 8 (sizeof CapSlot)))))
    (else (field-put! IpcRingHdr mask a 0 7) (return (+ (sizeof IpcRingHdr) (* 8 (sizeof IpcDesc)))))))

;; Fold the bytes a kernel left behind into its return value, FNV-1a style.
(def os_ref_digest ((sum i64) (a (slice u8))) -> i64
  (let ((i i64 0) (h i64 sum))
    (while (< i (len a))
      (set! h (* (bit-xor h (at a i)) 1099511628211))
      (set! i (+ i 1)))
    (return h)))
