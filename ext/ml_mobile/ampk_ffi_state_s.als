;;; Native AMPK handle state. A slot holds a context address, generation, busy bit and retirement bit.
;;; Keep the table lock held only while updating slots. Model operations run outside the lock.

;; The pause instruction is enabled only for x86-64-none, as in the pool.
(def xa-mlm-ffi-pause ()
  '((def- ffi_spin_hint () -> i64 (x64-pause) (return 0))))

;; Other targets poll the shared word without repeating the CAS.
(def xa-mlm-ffi-poll ()
  '((def- ffi_spin_hint () -> i64 (return 0))))

;; Shared layout, exclusion, and diagnostic-key publication.
(def xa-mlm-ffi-state ()
  '(
    (static-buf ffi_slots 1536 :align 8)
    (static-u32 ffi_slot_lock 0 :atomic)

    ;; Spin until acquiring exclusive access to the handle table.
    (def- ffi_lock () -> i64
      (while (!= (static-atomic-cas! ffi_slot_lock 0 1 :acquire) 0)
        (while (!= (static-atomic-load-acq ffi_slot_lock) 0)
          (call-leaf ffi_spin_hint)))
      (return 0))

    ;; Handle ops over a caller-supplied table: mode 0 allocates (handle, or 0 when full); acquire (1) and close (2) return
    ;; the context pointer, or 1=invalid/2=stale/3=busy. No pointer is below 4, so tagged addresses stay valid.
    (def- ffi_slot_op ((slots (slice u8 mut)) (arg i64) (mode i64)) -> i64
      (if (= mode 0)
        (let ((i i64 0))
          (if (= arg 0) (return 0))
          (while (u< i 64)
            (let ((off i64 (* i 24)))
              (if (> (+ off 24) (len slots)) (return 0))
              (if (and (= (load-u64 slots off) 0)
                       (= (load-u32 slots (+ off 12)) 0)
                       (= (load-u32 slots (+ off 16)) 0))
                (let ((gen i64 (load-u32 slots (+ off 8))))
                  (if (= gen 0) (set! gen 1))
                  (put-u32! slots (+ off 8) (bit-and gen 4294967295))
                  (put-u64! slots off arg)
                  (return (bit-or (shl gen 7) (+ i 1))))))
            (set! i (+ i 1)))
          (return 0)))
      (if (<= arg 0) (return 1))
      (let ((slot i64 (- (bit-and arg 127) 1)) (gen i64 (shr arg 7)))
        ;; A separate unsigned branch preserves the slot bound through the AArch64 conditional-compare lowering.
        (if (u>= slot 64) (return 1))
        (if (= gen 0) (return 1))
        (let ((off i64 (* slot 24)))
          (if (> (+ off 24) (len slots)) (return 1))
          (let ((context i64 (load-u64 slots off))
                (slot_gen i64 (load-u32 slots (+ off 8)))
                (busy i64 (load-u32 slots (+ off 12))))
            (if (or (= context 0) (!= slot_gen gen)) (return 2))
            (if (!= busy 0) (return 3))
            (if (= mode 2)
              (progn
                (put-u64! slots off 0)
                (if (>= slot_gen 16777215)
                  (put-u32! slots (+ off 16) 1)
                  (put-u32! slots (+ off 8) (bit-and (+ slot_gen 1) 4294967295))))
              (put-u32! slots (+ off 12) (if (= mode 1) 1 0)))
            (return context)))))

    ;; Run one slot operation against a supplied table for the direct C-ABI contract tests.
    (def ampk_ffi_e3_slot_op ((slots (slice u8 mut)) (arg i64) (mode i64)) -> i64
      (return (call-leaf ffi_slot_op slots arg mode)))

    ;; Serialize allocation, acquisition, and close until their slot update is published.
    (def ampk_ffi_slot_op ((arg i64) (mode i64)) -> i64
      (call-leaf ffi_lock)
      (let ((result i64 (call-leaf ffi_slot_op ffi_slots arg mode)))
        (static-atomic-store-rel! ffi_slot_lock 0)
        (return result)))

    ;; Release an acquired slot after the operation finishes.
    (def ampk_ffi_slot_release ((slot i64)) -> i64
      (if (u>= slot 64) (return 0))
      (call-leaf ffi_lock)
      (put-u32! ffi_slots (+ (* slot 24) 12) 0)
      (static-atomic-store-rel! ffi_slot_lock 0)
      (return 0))


    ;; Check the raw pointer and flags through the hosted FFI argument converters without dereferencing.
    (def ampk_ffi_check_input ((ptr i64) (flags i64)) -> i64
      (return 0))

    (static-buf ffi_error_keys 16 :align 8)
    (static-u32 ffi_error_keys_state 0 :atomic)

    ;; Reserve both key cells for one creator. The cells fit either POSIX key width on supported LP64 hosts.
    (def ampk_ffi_claim_error_keys () -> i64
      (return (static-atomic-cas! ffi_error_keys_state 0 1 :acq-rel)))

    ;; Publish both initialized cells together, or permit a retry after failure.
    (def ampk_ffi_publish_error_keys ((keys (slice u8)) (ready i64)) -> i64
      (if (= ready 0)
        (static-atomic-store-rel! ffi_error_keys_state 0)
        (progn
          (put-u64! ffi_error_keys 0 (load-u64 keys 0))
          (put-u64! ffi_error_keys 8 (load-u64 keys 8))
          (static-atomic-store-rel! ffi_error_keys_state 2)))
      (return 0))

    ;; Readers acquire publication before loading either immutable key word.
    (def ampk_ffi_error_keys_state () -> i64
      (return (static-atomic-load-acq ffi_error_keys_state)))

    ;; Read the message key (0) or the metadata key (1) after publication.
    (def ampk_ffi_error_key ((which i64)) -> i64
      (return (load-u64 ffi_error_keys (* which 8))))))
