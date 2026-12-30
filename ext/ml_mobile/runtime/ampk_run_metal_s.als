
;;; Section 8.4 Metal metadata boundary of a 64-bit target. ampk_metal_meta_s.als owns qualification, eligibility, stats and
;;; the emulated init and commands. This module keeps the test hooks, their lock and every call into a test callback. It is
;;; an object of its own, because only it has mutable static storage. The ABI ignores the upper half of the i64 that a C int or
;;; uint32_t arrives in, and so do the callees here.

;; ampk_run_s.als and ampk_run_native_s.als. ampk_run_text_s.als, before this file, declares run-at.
(extern-c copy ((d i64) (s i64) (n i64)) -> void "ampk_run_copy")
(extern-c invoke ((a i64) (b i64) (c i64) (d i64) (e i64) (cell i64)) -> i64 "ampk_run_invoke")
(extern-c plan-reason ((m i64) (env i64) (demand i64)) -> i64 "ampk_mtl_plan_reason")
(extern-c prefix-eligible ((pi i64) (weights i64) (ios i64) (cpu i64) (o i64) (qe i64) (b i64) (hash i64) (tag i64) (env i64)) -> i64
  "ampk_mtl_prefix_eligible")

;; Runtime shader qualification pins, for which the emulator checks the actual embedded bytes: AMPK_METAL_MSL_XXH64.
(def- msl-xxh64 () -> i64 (return 0xfe531c1c59f8b074))
(const-cstr compile-tag "safe-precise-nocontract")

;; A qualification row, whose strings are addresses. ampk_metal_meta_s.als reads the FTZ rules and the envelope.
(struct-layout ampk_metal_qual_entry
  (device_model_prefix u64) (gpu_family u64) (os_build u64) (msl_hash u64) (compile_opts_tag u64) (allowance_bytes u64)
  (profile u32) (highest_apple_gpu_family u32) (mtl_device_name u64) (ftz (array u8 8)) (env (array u64 6)))

;; What a test injects: ampk_metal_test_env, then a creation callback with its context, a footprint callback with its own, a
;; buffer limit and the commands to fail.
(struct-layout RunHooks
  (active u32) (device_model u64) (os_build u64) (is_ios_on_mac u32) (has_override_entry u32) (skip_msl_hash_check u32)
  (has_live_device_mock u32) (live_gpu_family u32) (live_device_name u64) (override_entry ampk_metal_qual_entry)
  (custom_table u64) (custom_table_count u64)
  (create_cb u64) (create_ctx u64) (footprint_cb u64) (footprint_ctx u64) (max_buf u64) (err_mask u32) (err_oneshot u32))
(static-buf hooks 240 :align 8)

;; No device is qualified yet: the built-in table has no rows.
(static-buf qual-rows 120 :align 8)
(def ampk_metal_qual_table ((count (ptr u64 mut))) -> i64
  (if (not (ptr-null? count)) (ptr-put-u64! count 0 0))
  (return (run-at qual-rows 0)))

;; Set or read hooks under the lock.
(def- hook-pair ((off i64) (a i64) (b i64)) -> i64
  (hook-lock)
  (put-u64! hooks off a)
  (put-u64! hooks (+ off 8) b)
  (hook-unlock)
  (return 0))
(def ampk_metal_test_set_create_cb ((fn i64) (ctx i64)) -> void (call-leaf hook-pair (offsetof RunHooks create_cb) fn ctx))
(def ampk_metal_test_set_footprint_hook ((fn i64) (ctx i64)) -> void (call-leaf hook-pair (offsetof RunHooks footprint_cb) fn ctx))
(def ampk_metal_test_set_cmd_err_hook ((mask u32) (oneshot u32)) -> void
  (hook-lock) (put-u64! hooks (offsetof RunHooks err_mask) (bit-or mask (shl oneshot 32))) (hook-unlock))
(def ampk_metal_test_set_max_buf_hook ((v u64)) -> void (hook-lock) (put-u64! hooks (offsetof RunHooks max_buf) v) (hook-unlock))
(def ampk_metal_test_set_env_hook ((env (ptr u32))) -> void
  (hook-lock)
  (if (or (ptr-null? env) (= (ptr-load-u32 env 0) 0)) (slice-memset! hooks 0 0 192)
    (copy (run-at hooks 0) (ptr-addr env) 192))
  (hook-unlock))
(def ampk_metal_test_get_max_buf_hook () -> u64
  (hook-lock)
  (let ((v i64 (load-u64 hooks (offsetof RunHooks max_buf)))) (hook-unlock) (return v)))
(def ampk_metal_test_has_footprint_hook () -> i32
  (hook-lock)
  (let ((v i64 (load-u64 hooks (offsetof RunHooks footprint_cb)))) (hook-unlock) (return (if (= v 0) 0 1))))
(def ampk_metal_test_skip_msl_hash () -> i32
  (hook-lock)
  (let ((v i64 (if (= (field-get RunHooks active hooks 0) 0) 0 (field-get RunHooks skip_msl_hash_check hooks 0)))) (hook-unlock) (return v)))
(def ampk_metal_test_consume_cmd_err ((target i64)) -> i32
  (hook-lock)
  (let* ((mask i64 (field-get RunHooks err_mask hooks 0)) (hit i64 (bit-and mask target)))
    (if (!= (field-get RunHooks err_oneshot hooks 0) 0) (field-put! RunHooks err_mask hooks 0 (bit-xor mask hit)))
    (hook-unlock)
    (return (if (= hit 0) 0 1))))
(def ampk_metal_test_get_live_device_mock ((family (ptr u32 mut)) (name (ptr u64 mut))) -> i32
  (hook-lock)
  (let ((hit i64 (if (or (= (field-get RunHooks active hooks 0) 0) (= (field-get RunHooks has_live_device_mock hooks 0) 0)) 0 1)))
    (if (!= hit 0)
      (progn
        (if (not (ptr-null? family)) (ptr-put-u32! family 0 (field-get RunHooks live_gpu_family hooks 0)))
        (if (not (ptr-null? name)) (ptr-put-u64! name 0 (field-get RunHooks live_device_name hooks 0)))))
    (hook-unlock)
    (return hit)))

;; Call the callback stored at off with its context and out. The lock isn't held, so a callback may set hooks.
(def- hook-call ((off i64) (out i64)) -> i64
  (local-buf cell 8)
  (hook-lock)
  (put-u64! cell 0 (load-u64 hooks off))
  (let ((ctx i64 (load-u64 hooks (+ off 8))) (rc i64 0))
    (hook-unlock)
    (if (!= (load-u64 cell 0) 0) (set! rc (invoke ctx out 0 0 0 (run-at cell 0))))
    (return (+ rc 0))))
(def ampk_metal_test_notify_create () -> void (call-leaf hook-call (offsetof RunHooks create_cb) 0))
(def ampk_metal_test_measure_footprint ((out i64)) -> i32
  (return (if (= out 0) 0 (call-leaf hook-call (offsetof RunHooks footprint_cb) out))))

;; Store a rejection reason and say whether there is none.
(def- eligible ((out (ptr u32 mut)) (reason i64)) -> i64
  (if (not (ptr-null? out)) (ptr-put-u32! out 0 (bit-and reason 0xffffffff)))
  (return (if (= reason 0) 1 0)))
(def ampk_metal_plan_eligible ((m i64) (env i64) (demand i64) (reason (ptr u32 mut))) -> i32
  (return (call-leaf eligible reason (plan-reason m env demand))))
(def ampk_metal_prefix_eligible ((pi i64) (weights i64) (ios i64) (cpu i64) (o i64) (qe i64) (b i64) (reason (ptr u32 mut))) -> i32
  (local-buf env 192)
  (local-buf dev 64) ; @apple
  (local-buf os 64) ; @apple
  (let ((at i64 (run-at env 0)))
    (hook-lock)
    (copy at (run-at hooks 0) 192)
    (hook-unlock)
    (call-leaf host-ids env dev os) ; @apple
    (if (= (load-u64 env (offsetof RunHooks custom_table)) 0)
      (progn
        (put-u64! env (offsetof RunHooks custom_table) (run-at qual-rows 0))
        (put-u64! env (offsetof RunHooks custom_table_count) 0)))
    (return (call-leaf eligible reason
      (prefix-eligible pi weights ios cpu o qe b (call-leaf msl-xxh64) (run-at compile-tag 0) at)))))
