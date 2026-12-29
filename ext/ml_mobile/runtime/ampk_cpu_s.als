;;; Native C ABI adapters over the verified CPU policy. Wasm32 passes feature records by address.
;;; Direct C calls are not yet part of Typed Alien-S; the AArch64 OS probes remain in ampk_cpu.c.

;; Native ABIs pass and return the two unsigned feature fields in one 64-bit register.
(def xa-mlm-cpu-native ()
  '((extern-data scalar "ampk_tier_scalar")
    (def ampk_cpu_from_hwcap ((h1 u64) (h2 u64)) -> u64
      (return (call-leaf ampk_cpu_from_hwcap_s h1 h2)))

    ;; Match each compiled tier's NUL-terminated name without copying its table.
    (def ampk_find_tier ((name (ptr u8))) -> c-ptr
      (if (ptr-null? name) (return 0))
      (let ((i i64 0))
        (while (< i (call-leaf tier_count))
          (let* ((tier i64 (call-leaf tier_at i)) (candidate i64 (call-leaf address tier 0 8)))
            (let-mv ((s (ptr u8)) (unused i64)) (call-leaf as_name candidate)
              (if (= (call-leaf name_equal name s) 1) (return tier))))
          (set! i (+ i 1))))
      (return 0))

    ;; Feature fields are nonzero booleans, not necessarily canonical 0 or 1.
    (def ampk_select_tier ((features u64)) -> c-ptr
      (return (call-leaf tier_at (call-leaf selected features (call-leaf tier_count)))))
    (def ampk_tier_supported ((tier c-ptr) (features u64)) -> i32
      (let ((i i64 (call-leaf selected features (call-leaf tier_count))))
        (while (>= i 0)
          (if (= tier (call-leaf tier_at i)) (return 1))
          (set! i (- i 1))))
      (return 0))))

;; All AArch64 builds link the same four tier objects, in increasing feature order.
(def xa-mlm-cpu-a64 ()
  '((extern-data neon "ampk_tier_neon")
    (extern-data dotprod "ampk_tier_dotprod")
    (extern-data i8mm "ampk_tier_i8mm")
    (def- tier_count () -> i64 (return 4))
    (def- tier_at ((i i64)) -> i64
      (return (cond ((= i 0) (extern-addr scalar)) ((= i 1) (extern-addr neon))
                    ((= i 2) (extern-addr dotprod)) (else (extern-addr i8mm)))))))

;; x86-64 has only the scalar tier and no ARM hardware feature bits.
(def xa-mlm-cpu-x64 ()
  '((def- tier_count () -> i64 (return 1))
    (def- tier_at ((i i64)) -> i64 (return (extern-addr scalar)))
    (def ampk_cpu_detect () -> u64 (return 0))))

;; Wasm32's C aggregate return is an explicit first pointer; unsigned long is 32 bits.
(def xa-mlm-cpu-wasm ()
  '((def ampk_cpu_from_hwcap ((out (ptr u32 mut)) (h1 u32) (h2 u32)) -> void
      (let ((bits u64 (call-leaf ampk_cpu_from_hwcap_s h1 h2)))
        (ptr-put-u32! out 0 (bit-and bits 4294967295))
        (ptr-put-u32! out 1 (shr bits 32)))
      (return))
    (def ampk_cpu_detect ((out (ptr u32 mut))) -> void
      (ptr-put-u32! out 0 0)
      (ptr-put-u32! out 1 0)
      (return))))
