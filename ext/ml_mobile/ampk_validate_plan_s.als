;;; Public C ABI of the AMPK validators. Callers declare these entry points in Typed Alien-S, and the checks pin
;;; the declarations that the compiler writes from these definitions.
;;; Compiled as one module with ampk_view_s.aln and ampk_plan_s.aln, whose leaves do every check, so that all targets
;;; including wasm32-none call them directly. A C `int` is isize here, which --emit-header prints as ptrdiff_t: a full
;;; register on LP64, whose low half C reads, and 32 bits on wasm32. `size_t` is usize.

;; These seven entry points stay visible in shared libraries. Every other leaf in the module is hidden.
;; @fs-public: ampk_validate_prefix ampk_validate_tensors ampk_validate_plan ampk_validate_plan_ops
;; @fs-public: ampk_validate_plan_full ampk_per_thread_scratch ampk_plan_work_bytes

;; Offsets of ampk_prefix_info, equal on LP64 and Wasm32: file_size 0, count 8, sec[16] 16, idx[7] 528,
;; unknown_optional 560, meta 568, size 576. mlm_abi_pins.aln checks them and the ampk_diag layout. The leaves index the
;; struct by word, so idx starts at u32 word 132 and meta is u32 words 142 and 143.
(def xa-mlm-abi-src ()
  '(
    ;; One target pointer.
    (struct-layout CPtr (p c-ptr))

    ;; The META pointer stored by ampk_validate_prefix.
    (def- abi_meta ((pi (ptr u8))) -> (values (ptr u32) i64)
      (let-mv ((info (ptr u32)) (z i64)) (call-leaf span_ro32 (ptr-addr pi))
        (return (values (if (= (sizeof CPtr) 8) (bit-or (ptr-load-u32 info 142) (shl (ptr-load-u32 info 143) 32))
                          (ptr-load-u32 info 142)) 0))))

    ;; Byte size of section `kind`, or -1 when the package has none.
    (def- abi_size ((pi (ptr u8)) (kind i64)) -> i64
      (let-mv ((info (ptr u32)) (z i64)) (call-leaf span_ro32 (ptr-addr pi))
        (let ((slot i64 (ptr-load-u32 info (+ 132 kind))))
          (if (> slot 15) (return -1))
          (let-mv ((sec (ptr u64)) (z1 i64)) (call-leaf span_ro64 (+ (ptr-addr pi) (* 32 slot)))
            (return (ptr-load-u64 sec 4))))))

    ;; Store the packed diagnostic r (check + 256 * where) and return AMPK_ERR_FORMAT, or AMPK_OK for zero.
    (def- abi_diag ((d (ptr u64 mut)) (r i64)) -> i64
      (ptr-put-u64! d 0 (bit-and r 255))
      (ptr-put-u64! d 1 (shr r 8))
      (return (if (= r 0) 0 2)))

    ;; The proved scratch leaf reads META as a slice.
    (def- abi_scratch ((a (ptr u32)) (validate i64)) -> i64
      (local-buf meta 512)
      (let ((k i64 0))
        (while (< k 128)
          (put-u32! meta (bit-and (shl k 2) 511) (ptr-load-u32 a k))
          (set! k (+ k 1))))
      (return (call-leaf ampk_view_scratch meta validate)))

    ;; p always holds the 1152 prefix bytes, whatever file size the caller observed.
    (def ampk_validate_prefix ((p (ptr u8)) (observed u64) (wasm32 isize) (out (ptr u8 mut)) (d (ptr u64 mut))) ->
         isize
      (let-mv ((prefix (ptr u64)) (z i64)) (call-leaf span_ro64 (ptr-addr p))
      (let-mv ((info (ptr u64 mut)) (z1 i64)) (call-leaf span_p64 (ptr-addr out))
      (let-mv ((idx (ptr u32 mut)) (z2 i64)) (call-leaf span_p32 (+ (ptr-addr out) 528))
        (let ((k i64 2) (r i64 (call-leaf ampk_view_prefix prefix observed (bit-and wasm32 0xffffffff))))
          (if (>= r 0) (return (call-leaf abi_diag d r)))
          ;; Five bits per kind hold slot + 1, so an absent section becomes -1. The optional byte count is above them.
          (set! r (bit-not r))
          (ptr-put-u64! info 0 observed)
          (ptr-put-u64! info 1 (shr (ptr-load-u64 prefix 1) 32))
          (while (< k 66)
            (ptr-put-u64! info k (ptr-load-u64 prefix (+ 14 k)))
            (set! k (+ k 1)))
          (ptr-put-u64! info 70 (shr r 35))
          ;; A one above the seven slot fields ends the walk. A counted loop would be unrolled.
          (set! r (bit-or (bit-and r 0x7ffffffff) 0x800000000))
          (set! k 0)
          (while (!= r 1)
            (ptr-put-u32! idx k (bit-and (- (bit-and r 31) 1) 0xffffffff))
            (set! r (shr r 5))
            (set! k (+ k 1)))
          ;; On Wasm32 the high half is zero and fills the struct's tail padding.
          (ptr-put-u64! info 71 (+ (ptr-addr p) 640))
          (return (call-leaf abi_diag d 0)))))))

    ;; The caller's length must match the section table before any record is read.
    (def ampk_validate_tensors ((ts (slice u8)) (pi (ptr u8)) (d (ptr u64 mut))) -> isize
      (call-leaf abi_diag d 0)
      (let ((size i64 (call-leaf abi_size pi 2)) (weights i64 (call-leaf abi_size pi 3)))
        (if (or (< size 0) (< weights 0)) (return 1))
        (return (call-leaf abi_diag d (if (!= (len ts) size) 60 (call-leaf ampk_view_tensors ts weights))))))

    ;; Structural PLAN and MEMPLAN checks. Inconsistent TENSORS counts are the caller's error, not the package's.
    (def ampk_validate_plan ((plan (ptr u8)) (plan_len u64) (m (ptr u8)) (m_len u64) (ts (ptr u8)) (ts_len u64)
                             (pi (ptr u8)) (d (ptr u64 mut))) -> isize
      (call-leaf abi_diag d 0)
      (let-mv ((a (ptr u32)) (z i64)) (call-leaf abi_meta pi)
      (let-mv ((t4 (ptr u32)) (z1 i64)) (call-leaf span_ro32 (ptr-addr ts))
        (if (or (< (call-leaf abi_size pi 4) 0) (< (call-leaf abi_size pi 5) 0) (< ts_len 16)
                (> (ptr-load-u32 a 4) 1024) (!= ts_len (call-leaf abi_size pi 2))
                (!= ts_len (+ 16 (+ (* 64 (ptr-load-u32 t4 0)) (* 16 (ptr-load-u32 t4 1))))))
          (return 1))
        (let-mv ((plan8 (ptr u64)) (z2 i64)) (call-leaf span_ro64 (ptr-addr plan))
          (let ((r i64 (call-leaf ampk_view_plan plan8 plan_len t4 ts_len a)))
            (if (= r 0)
              (let-mv ((m8 (ptr u64)) (z3 i64)) (call-leaf span_ro64 (ptr-addr m))
                (set! r (call-leaf ampk_view_memory m8 m_len a (if (< (call-leaf abi_size pi 6) 0) 0 1)))))
            (return (call-leaf abi_diag d r)))))))

    ;; Scratch bytes of one worker thread.
    (def ampk_per_thread_scratch ((pi (ptr u8))) -> u64
      (let-mv ((a (ptr u32)) (z i64)) (call-leaf abi_meta pi) (return (call-leaf abi_scratch a 0))))

    ;; Workspace bytes for the operation checks, including seven to align its start.
    (def ampk_plan_work_bytes ((pi (ptr u8))) -> usize
      (let-mv ((a (ptr u32)) (z i64)) (call-leaf abi_meta pi)
        (return (call-leaf ampk_plan_need (ptr-load-u32 a 4) (ptr-load-u32 a 8)))))

    ;; Operation checks on sections that passed ampk_validate_plan, with lengths from the section table. An accepted
    ;; plan leaves the diagnostic alone.
    (def ampk_validate_plan_ops ((plan (ptr u8)) (m (ptr u8)) (ts (ptr u8)) (pi (ptr u8)) (work (ptr u8 mut))
                                 (work_bytes usize) (d (ptr u64 mut))) -> isize
      (let ((need i64 (call-leaf ampk_plan_work_bytes pi)))
        (if (or (ptr-null? work) (u< work_bytes need)) (return 1))
        (let-mv ((a (ptr u32)) (z i64)) (call-leaf abi_meta pi)
          (let ((r i64 (call-leaf ampk_plan_ops (ptr-addr plan) (call-leaf abi_size pi 4)
                                  (ptr-addr m) (call-leaf abi_size pi 5) (ptr-addr ts) (call-leaf abi_size pi 2)
                                  a (bit-and (+ (ptr-addr work) 7) -8) (- need 7) (call-leaf abi_scratch a 1))))
            (return (if (= r 0) 0 (call-leaf abi_diag d r)))))))

    ;; Structure, then operations.
    (def ampk_validate_plan_full ((plan (ptr u8)) (plan_len u64) (m (ptr u8)) (m_len u64) (ts (ptr u8)) (ts_len u64)
                                  (pi (ptr u8)) (work (ptr u8 mut)) (work_bytes usize) (d (ptr u64 mut))) -> isize
      (if (or (ptr-null? work) (u< work_bytes (call-leaf ampk_plan_work_bytes pi)))
        (progn (call-leaf abi_diag d 0) (return 1)))
      (let ((rc i64 (call-leaf ampk_validate_plan plan plan_len m m_len ts ts_len pi d)))
        (if (!= rc 0) (return rc))
        (return (call-leaf ampk_validate_plan_ops plan m ts pi work work_bytes d))))))
