;;; C ABI adapters over the verified CPU policy. Wasm32 passes feature records by address.
;;; build_cpu.aln picks one operating system probe for AArch64 and always verifies its IR together with the policy.

;; The shared dispatch over the tiers that the target's tier_count and tier_at name, in increasing feature order.
(def xa-mlm-cpu-common ()
  '((extern-data scalar "ampk_tier_scalar")

    ;; Match each compiled tier's NUL-terminated name without copying its table.
    (def ampk_find_tier ((name (ptr u8))) -> c-ptr
      (if (ptr-null? name) (return 0))
      (let ((i i64 0))
        (while (< i (call-leaf tier_count))
          (let* ((tier i64 (call-leaf tier_at i)) (candidate i64 (call-leaf address tier 0 (call-leaf tier_width))))
            (let-mv ((s (ptr u8)) (unused i64)) (call-leaf as_name candidate)
              (if (= (call-leaf name_equal name s) 1) (return tier))))
          (set! i (+ i 1))))
      (return 0))

    ;; Feature fields are nonzero booleans, not necessarily canonical 0 or 1.
    (def- select_word ((features u64)) -> i64
      (return (call-leaf tier_at (call-leaf selected features (call-leaf tier_count)))))
    (def- supported_word ((tier c-ptr) (features u64)) -> i32
      (let ((i i64 (call-leaf selected features (call-leaf tier_count))))
        (while (>= i 0)
          (if (= tier (call-leaf tier_at i)) (return 1))
          (set! i (- i 1))))
      (return 0))))

;; Native ABIs pass and return the two unsigned feature fields in one 64-bit register, and a tier slot is 8 bytes.
(def xa-mlm-cpu-native ()
  '((def- tier_width () -> i64 (return 8))
    (def ampk_cpu_from_hwcap ((h1 u64) (h2 u64)) -> u64
      (return (call-leaf ampk_cpu_from_hwcap_s h1 h2)))
    (def ampk_select_tier ((features u64)) -> c-ptr (return (call-leaf select_word features)))
    (def ampk_tier_supported ((tier c-ptr) (features u64)) -> i32
      (return (call-leaf supported_word tier features)))))

;; All AArch64 builds link the same four tier objects, in increasing feature order.
(def xa-mlm-cpu-a64 ()
  '((extern-data neon "ampk_tier_neon")
    (extern-data dotprod "ampk_tier_dotprod")
    (extern-data i8mm "ampk_tier_i8mm")
    (def- tier_count () -> i64 (return 4))
    (def- tier_at ((i i64)) -> i64
      (return (cond ((= i 0) (extern-addr scalar)) ((= i 1) (extern-addr neon))
                    ((= i 2) (extern-addr dotprod)) (else (extern-addr i8mm)))))))

;; Linux and Android report AT_HWCAP (16) and AT_HWCAP2 (26) in the auxiliary vector.
(def xa-mlm-cpu-linux ()
  '((extern-c auxv ((type u64)) -> u64 "getauxval")
    (def ampk_cpu_detect () -> u64
      (let* ((h1 u64 (auxv 16)) (h2 u64 (auxv 26)))
        (return (call-leaf ampk_cpu_from_hwcap_s h1 h2))))))

;; Apple systems name each feature. A name that sysctl does not know, or a value of 0, means that it is absent.
(def xa-mlm-cpu-apple ()
  '((extern-c sysctl ((name (ptr u8)) (old (ptr u32 mut)) (size (ptr u64 mut)) (new c-ptr) (new_size u64)) -> i32
      "sysctlbyname")
    (const-cstr dotprod_key "hw.optional.arm.FEAT_DotProd")
    (const-cstr i8mm_key "hw.optional.arm.FEAT_I8MM")
    (def ampk_cpu_detect () -> u64
      (let ((dp u32 0) (mm u32 0) (size u64 4) (bits u64 0))
        (if (and (= (sysctl dotprod_key (slot-addr dp) (slot-addr size) (null-ptr) 0) 0) (!= dp 0)) (set! bits 1))
        (set! size 4)
        (if (and (= (sysctl i8mm_key (slot-addr mm) (slot-addr size) (null-ptr) 0) 0) (!= mm 0))
          (set! bits (bit-or bits 4294967296)))
        (return bits)))))

;; Without an operating system to ask, only the baseline tier is safe.
(def xa-mlm-cpu-bare ()
  '((def ampk_cpu_detect () -> u64 (return 0))))

;; x86-64 has only the scalar tier and no ARM hardware feature bits.
(def xa-mlm-cpu-x64 ()
  '((def- tier_count () -> i64 (return 1))
    (def- tier_at ((i i64)) -> i64 (return (extern-addr scalar)))
    (def ampk_cpu_detect () -> u64 (return 0))))

;; Wasm32's C aggregate return is an explicit first pointer; unsigned long is 32 bits. These records carry no tier
;; address, so build_cpu.aln verifies their IR together with the policy.
(def xa-mlm-cpu-wasm-records ()
  '((def ampk_cpu_from_hwcap ((out (ptr u32 mut)) (h1 u32) (h2 u32)) -> void
      (let ((bits u64 (call-leaf ampk_cpu_from_hwcap_s h1 h2)))
        (ptr-put-u32! out 0 (bit-and bits 4294967295))
        (ptr-put-u32! out 1 (shr bits 32)))
      (return))
    (def ampk_cpu_detect ((out (ptr u32 mut))) -> void
      (ptr-put-u32! out 0 0)
      (ptr-put-u32! out 1 0)
      (return))))

;; A Wasm32 module contains the tiers its link selected: scalar always, then SIMD128 and Relaxed-SIMD when their
;; objects were linked. Weak references read as 0 for a tier that wasn't linked, so one CPU object serves every
;; module and no importer can disagree with the link about which tiers exist. A tier slot is a 4-byte C pointer.
(def xa-mlm-cpu-wasm ()
  '((extern-data simd "ampk_tier_wasm" :weak)
    (extern-data relaxed "ampk_tier_wasm_relaxed" :weak)
    (def- tier_width () -> i64 (return 4))
    (def- tier_count () -> i64
      (return (+ 1 (+ (if (= (extern-addr simd) 0) 0 1) (if (= (extern-addr relaxed) 0) 0 1)))))
    (def- tier_at ((i i64)) -> i64
      (return (cond ((= i 0) (extern-addr scalar))
                    ((and (= i 1) (!= (extern-addr simd) 0)) (extern-addr simd))
                    (else (extern-addr relaxed)))))

    ;; The feature record arrives by address, dotprod first.
    (def- feature_word ((features (ptr u32))) -> u64
      (return (bit-or (ptr-load-u32 features 0) (shl (ptr-load-u32 features 1) 32))))
    (def ampk_select_tier ((features (ptr u32))) -> c-ptr
      (return (call-leaf select_word (call-leaf feature_word features))))
    (def ampk_tier_supported ((tier c-ptr) (features (ptr u32))) -> i32
      (return (call-leaf supported_word tier (call-leaf feature_word features))))))
