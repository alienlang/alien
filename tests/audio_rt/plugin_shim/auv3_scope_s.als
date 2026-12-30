;;; The interposer's callback scope around the AUv3 render bridge, for the rt_interpose mode of plugin_shim_test.
;;; The C bridge entered that scope only when ADSP_USE_RT_INTERPOSE was defined, and the Typed Alien-S bridge has no
;;; such build variant, so that mode wraps its three render entry points with these leaves at link time. Every other
;;; build links the bridge exactly as it ships, with no interposer symbol in it.

(extern-c rt-enter () -> void "adsp_rt_enter_callback")
(extern-c rt-leave () -> void "adsp_rt_leave_callback")
(extern-c real-render ((ad u64) (base i64) (frames u32) (events u64) (in_opt u64) (output u64)) -> i32
  "__real_adsp_auv3_render_c")
(extern-c real-locked ((ad u64) (ctx u64) (base i64) (frames u32) (events u64) (in_opt u64) (output u64)) -> i32
  "__real_adsp_auv3_render_c_locked")
(extern-c real-ctx ((ad u64) (ctx u64) (base i64) (frames u32) (events u64) (overflow i32) (in_opt u64) (output u64)) -> i32
  "__real_adsp_auv3_render_ctx_c")

;; Render through the gate with every allocation, lock and system call of the bridge and its kernel forbidden.
(def adsp_test_auv3_render_in_scope ((ad u64) (base i64) (frames u32) (events u64) (in_opt u64) (output u64)) -> i32
  (rt-enter)
  (let ((rc i64 (real-render ad base frames events in_opt output)))
    (rt-leave)
    (return rc)))

;; Render a call whose caller holds the gate, under the same scope.
(def adsp_test_auv3_locked_in_scope ((ad u64) (ctx u64) (base i64) (frames u32) (events u64) (in_opt u64) (output u64)) -> i32
  (rt-enter)
  (let ((rc i64 (real-locked ad ctx base frames events in_opt output)))
    (rt-leave)
    (return rc)))

;; Render a call that may carry a truncated event list, under the same scope.
(def adsp_test_auv3_ctx_in_scope ((ad u64) (ctx u64) (base i64) (frames u32) (events u64) (overflow i32)
                                  (in_opt u64) (output u64)) -> i32
  (rt-enter)
  (let ((rc i64 (real-ctx ad ctx base frames events overflow in_opt output)))
    (rt-leave)
    (return rc)))
