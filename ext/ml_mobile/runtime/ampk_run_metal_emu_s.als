
;;; The Metal backend of a host without Metal: the emulated commands of ampk_metal_meta_s.als and the hooks they ask for.
(extern-c exec-step ((m i64) (pos i64) (n i64) (last i64)) -> i32 "ampk_exec_step")
(extern-c begin-cmd ((m i64)) -> i64 "ampk_mtl_begin_cmd")
(extern-c init-next ((m i64) (qe i64) (io i64) (hash i64) (tag i64)) -> i64 "ampk_mtl_init_next")
(extern-c emu-argmax ((m i64) (ctrl i64) (out i64)) -> i32 "ampk_mtl_sample_argmax")
(extern-c mtl-close ((m i64)) -> i64 "ampk_mtl_close")

;; The state of ampk_mtl_init_next and the answers of the hooks it asks for.
(struct-layout RunMetalInit
  (step u64) (bytes u64) (before u64) (limits (array u64 2)) (max_buf u64) (name u64) (family u32) (mock u32) (ok u32) (fp u32) (skip u32))

(def ampk_metal_init ((m i64) (qe i64) (made (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (local-buf w (sizeof RunMetalInit))
  (let ((io i64 (run-at w 0)) (rc i64 -1))
    (if (not (ptr-null? made)) (ptr-put-u32! made 0 0))
    (if (or (= m 0) (= qe 0)) (return (call-leaf ampk_run_report e 86 0)))
    (open-lock)
    (field-put! RunMetalInit fp w 0 (call-leaf ampk_metal_test_has_footprint_hook))
    (field-put! RunMetalInit skip w 0 (bit-and (call-leaf ampk_metal_test_skip_msl_hash) 0xffffffff))
    (while (< rc 0)
      (set! rc (init-next m qe io (call-leaf msl-xxh64) (run-at compile-tag 0)))
      (if (= rc -1)
        (field-put! RunMetalInit ok w 0 (bit-and (call-leaf ampk_metal_test_measure_footprint (+ io (offsetof RunMetalInit bytes))) 0xffffffff)))
      (if (= rc -2)
        (progn
          (if (not (ptr-null? made)) (ptr-put-u32! made 0 1))
          (call-leaf ampk_metal_test_notify_create)
          ;; The callback may still change the hooks of the device.
          (hook-lock)
          (put-u64! w (offsetof RunMetalInit max_buf) (load-u64 hooks (offsetof RunHooks max_buf)))
          (if (and (!= (field-get RunHooks active hooks 0) 0) (!= (field-get RunHooks has_live_device_mock hooks 0) 0))
            (progn
              (put-u64! w (offsetof RunMetalInit name) (load-u64 hooks (offsetof RunHooks live_device_name)))
              (put-u64! w (offsetof RunMetalInit family) (bit-or 0x100000000 (field-get RunHooks live_gpu_family hooks 0)))))
          (hook-unlock))))
    (open-unlock)
    (return (call-leaf ampk_run_report e (if (= rc 0) 0 (+ (bit-and rc 255) 86)) 0))))

;; The control block of a command, or 0 when it can't start or a test makes it fail.
(def- begin ((m i64) (target i64)) -> i64
  (let ((ctrl i64 (begin-cmd m)))
    (return (if (or (= ctrl 0) (!= (call-leaf ampk_metal_test_consume_cmd_err target) 0)) 0 ctrl))))
(def ampk_metal_exec_step ((m i64) (pos i64) (n i64) (last i64)) -> i32
  (return (if (= (call-leaf begin m 1) 0) 8 (exec-step m pos n last))))
(def ampk_metal_sample_argmax ((m i64) (out i64)) -> i32
  (let ((ctrl i64 (if (= out 0) 0 (call-leaf begin m 2))))
    (return (if (= ctrl 0) 8 (emu-argmax m ctrl out)))))
(def ampk_metal_close ((m i64)) -> void (mtl-close m))
