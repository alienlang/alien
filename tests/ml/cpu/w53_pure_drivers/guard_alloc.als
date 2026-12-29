;;; Host tensor memory with an unreadable block on each side, for guard_driver.aln, and the slot allocator that the runtime's
;;; CPU kernels call for their output. The kernels are compiled without the rest of the runtime, so its allocator isn't there.

(extern-leaf c_mmap "mmap" ((a i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64)
(extern-leaf c_mprotect "mprotect" ((a i64) (n i64) (prot i64)) -> i64)
(extern-leaf c_munmap "munmap" ((a i64) (n i64)) -> i64)

;; Where tensors go: 1 right after the leading guard, 0 right before the trailing one.
(static-i64 left 0)
;; Offsets of the first slot in RtState and of its dtype, numel, nbytes and host_ptr.
(static-buf offsets 32 :align 8)

(def guard_side ((side i64)) -> i64 (static-set! left side) (return 0))
(def guard_slot_layout ((dtype i64) (numel i64) (nbytes i64) (host_ptr i64)) -> i64
  (put-u64! offsets 0 dtype)
  (put-u64! offsets 8 numel)
  (put-u64! offsets 16 nbytes)
  (put-u64! offsets 24 host_ptr)
  (return 0))

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- store ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))
(def- store32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (ptr-put-u32! p z v) (return 0)))

;; n bytes rounded up to 64 KiB, a multiple of the page size on every host. The guards have that size, too.
(def- rounded ((n i64)) -> i64 (return (bit-and (+ (if (= n 0) 1 n) 65535) -65536)))
;; Whether the 64 KiB at p are now unreadable. C leaves the upper half of its 32-bit status open.
(def- sealed ((p i64)) -> i64
  (return (if (= (bit-and (call-leaf c_mprotect p 65536 0) 0xffffffff) 0) 1 0)))

;; n zero bytes that touch the guard on the chosen side to the byte, or 0.
(def guard_map ((n i64)) -> i64
  (let* ((data i64 (call-leaf rounded n)) (size i64 (+ data 131072)) (base i64 (call-leaf c_mmap 0 size 3 0x22 -1 0)))
    (if (= base -1) (return 0))
    (if (or (= (call-leaf sealed base) 0) (= (call-leaf sealed (+ (+ base 65536) data)) 0))
      (progn (call-leaf c_munmap base size) (return 0)))
    (return (+ (+ base 65536) (if (= (static-get left) 1) 0 (- data n))))))
;; Unmaps the n bytes at p with their guards, so that a late access faults, too. Returns the status of munmap.
(def guard_unmap ((p i64) (n i64)) -> i64
  (let ((data i64 (call-leaf rounded n)))
    (return (bit-and (call-leaf c_munmap (- (- p 65536) (if (= (static-get left) 1) 0 (- data n))) (+ data 131072)) 0xffffffff))))

;; rt_alloc_slot_ex of the runtime for the f32 and bool outputs of these kernels: always slot 0, whose handle is 1. Its memory
;; is zero from the start. The driver unmaps it. Another type or a failed mapping returns -1, as the original does.
(def guard_alloc_slot ((st i64) (dtype i64) (numel i64) (zero i64) (handle i64) (text i64) (size i64)) -> i64
  (let* ((dt i64 (bit-and dtype 0xffffffff)) (n i64 (if (= dt 0) (* numel 4) numel)) (p i64 0))
    (if (or (< numel 0) (and (!= dt 0) (!= dt 6))) (return -1))
    (set! p (call-leaf guard_map n))
    (if (= p 0) (return -1))
    (call-leaf store32 (+ st (load-u64 offsets 0)) dt)
    (call-leaf store (+ st (load-u64 offsets 8)) numel)
    (call-leaf store (+ st (load-u64 offsets 16)) n)
    (call-leaf store (+ st (load-u64 offsets 24)) p)
    (call-leaf store handle 1)
    (return 0)))
;; The kernels free a slot only on an error, which ends the driver.
(def guard_free_slot ((st i64) (slot i64)) -> i64 (return 0))
