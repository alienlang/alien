;;; The CoreAudio render callback in the scope of the RT-safety interposer, for the rt_interpose
;;; mode of native_shim_test. The CoreAudio core leaf enters no scope itself, so that build wraps
;;; adsp_ca_render_callback with this leaf at link time (see timed-modes). A production build
;;; leaves this module out.
;;; Build with --hidden --allow-extern-c --verify-ir. Link the object with these two flags, which
;;; put it in front of adsp_ca_render_callback:
;;; -Wl,--wrap=adsp_ca_render_callback
;;; -Wl,--defsym=__wrap_adsp_ca_render_callback=adsp_ca_render_callback_in_rt_scope

(extern-c rt-enter () -> void "adsp_rt_enter_callback")
(extern-c rt-leave () -> void "adsp_rt_leave_callback")
(extern-c real-callback ((ctx u64) (act u64) (ts u64) (frames u32) (in_o u64) (io_o u64)) -> i32
  "__real_adsp_ca_render_callback")

;; Render one block with every allocation, lock and system call of the core and its kernel forbidden.
(def adsp_ca_render_callback_in_rt_scope ((ctx u64) (act u64) (ts u64) (frames u32) (in_o u64)
  (io_o u64)) -> i32
  (rt-enter)
  (let ((rc i64 (real-callback ctx act ts frames in_o io_o)))
    (rt-leave)
    (return rc)))
