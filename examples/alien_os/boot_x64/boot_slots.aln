;; Linux x86-64 KVM_SET_USER_MEMORY_REGION. The caller supplies an aligned
;; four-word region for the synchronous ioctl; no address escapes the call.
(def- register_slot ((region (ptr u64 mut)) (fd i64) (ram i64) (slot i64) (flags i64) (start i64) (end i64)) -> i64
  (ptr-put-u64! region 0 (bit-or slot (shl flags 32)))
  (ptr-put-u64! region 1 start)
  (ptr-put-u64! region 2 (- end start))
  (ptr-put-u64! region 3 (+ ram start))
  (return (linux-syscall 16 fd 0x4020ae46 region)))

;; The ELF loader already rejected a non-interior or unaligned hybrid slot.
;; Slot zero is clean; dirty logging covers both disjoint remaining spans.
(def boot_register_ram ((region (ptr u64 mut)) (fd i64) (ram i64) (hybrid i64) (start i64) (end i64)) -> i64
  (if (= hybrid 0) (return (call-leaf register_slot region fd ram 0 0 0 0x800000)))
  (if (= (call-leaf boot_hybrid_span_valid start end) 0) (return -22))
  (let ((rc i64 (call-leaf register_slot region fd ram 0 0 start end)))
    (if (!= rc 0) (return rc))
    (set! rc (call-leaf register_slot region fd ram 1 1 0 start))
    (if (!= rc 0) (return rc))
    (return (call-leaf register_slot region fd ram 2 1 end 0x800000))))
