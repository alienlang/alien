;;; The interposer's callback scope around the swap rack, the AAudio core and the CoreAudio duplex callback, for the
;;; rt_interpose mode of native_shim_test. None of those leaves enters a scope itself, so that build wraps their
;;; callbacks with this leaf at link time (see timed-modes).

(extern-c rt-enter () -> void "adsp_rt_enter_callback")
(extern-c rt-leave () -> void "adsp_rt_leave_callback")
(extern-c real-process ((r u64) (ins u64) (outs u64) (frames u32)) -> i32 "__real_adsp_swap_rack_process")

;; Render one block with every allocation, lock and system call of the rack and its kernels forbidden.
(def adsp_test_rack_process_in_scope ((r u64) (ins u64) (outs u64) (frames u32)) -> i32
  (rt-enter)
  (let ((rc i64 (real-process r ins outs frames)))
    (rt-leave)
    (return rc)))

(extern-c real-aa-callback ((ctx u64) (audio u64) (frames i32)) -> i32 "__real_adsp_aa_data_callback")
(extern-c real-aa-callback-ex ((ctx u64) (in u64) (audio u64) (frames i32)) -> i32 "__real_adsp_aa_data_callback_ex")

;; Run one AAudio callback with every allocation, lock and system call of the core and its kernel forbidden.
(def adsp_test_aa_callback_in_scope ((ctx u64) (audio u64) (frames i32)) -> i32
  (rt-enter)
  (let ((rc i64 (real-aa-callback ctx audio frames)))
    (rt-leave)
    (return rc)))
(def adsp_test_aa_callback_ex_in_scope ((ctx u64) (in u64) (audio u64) (frames i32)) -> i32
  (rt-enter)
  (let ((rc i64 (real-aa-callback-ex ctx in audio frames)))
    (rt-leave)
    (return rc)))

(extern-c real-ca-duplex ((ctx u64) (flags u64) (ts u64) (frames u32) (list u64)) -> i32 "__real_adsp_ca_duplex_render_callback")

;; Run one CoreAudio duplex callback with every allocation, lock and system call of the engine and its kernel forbidden.
(def adsp_test_ca_duplex_in_scope ((ctx u64) (flags u64) (ts u64) (frames u32) (list u64)) -> i32
  (rt-enter)
  (let ((rc i64 (real-ca-duplex ctx flags ts frames list)))
    (rt-leave)
    (return rc)))
