;;; The interposer's callback scope around the swap rack, for the rt_interpose mode of native_shim_test. The rack enters no
;;; scope itself, so that build wraps adsp_swap_rack_process with this leaf at link time (see timed-modes).

(extern-c rt-enter () -> void "adsp_rt_enter_callback")
(extern-c rt-leave () -> void "adsp_rt_leave_callback")
(extern-c real-process ((r u64) (ins u64) (outs u64) (frames u32)) -> i32 "__real_adsp_swap_rack_process")

;; Render one block with every allocation, lock and system call of the rack and its kernels forbidden.
(def adsp_test_rack_process_in_scope ((r u64) (ins u64) (outs u64) (frames u32)) -> i32
  (rt-enter)
  (let ((rc i64 (real-process r ins outs frames)))
    (rt-leave)
    (return rc)))
