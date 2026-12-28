;;; Native-only hooks for the production SDK JNI object, with no C layout assumptions.
(static-i64 sdk_calls 0 :atomic)
(static-i64 role_calls 0 :atomic)
(static-i64 theme_calls 0 :atomic)
(static-i64 reject_op -1)
(static-i64 reject_arg 0)
(static-i64 reject_skip 0)
(static-i64 reject_reply 0)

(extern-data sdk_entries_begin)
(extern-data sdk_entries_end)

;; Count only entry addresses in the linker-marked JNI section, not static C helpers.
(def sdk_profile_enter ((fn i64) (caller i64)) -> i64
  (if (and (u>= fn (extern-addr sdk_entries_begin)) (u< fn (extern-addr sdk_entries_end)))
    (return (static-atomic-xadd! sdk_calls 1 :relaxed)))
  (return 0))

;; The test counts entries, not exits.
(def sdk_profile_exit ((fn i64) (caller i64)) -> i64
  (return 0))

;; A distinct counter distinguishes role lookups from other JNI entries.
(def sdk_profile_role () -> i64
  (return (static-atomic-xadd! role_calls 1 :relaxed)))

;; Theme and rejection controls apply to scalar-plan requests only. The test arms faults on the UI thread.
(def sdk_profile_reject ((fn i64) (op i64) (arg i64)) -> i64
  (if (!= fn 6) (return 0))
  (if (= op 12) (static-atomic-xadd! theme_calls 1 :relaxed))
  (if (or (!= op (static-get reject_op)) (and (>= (static-get reject_arg) 0) (!= arg (static-get reject_arg))))
    (return 0))
  (let ((skip i64 (static-get reject_skip)))
    (static-set! reject_skip (- skip 1))
    (if (> skip 0) (return 0))
    (static-atomic-xadd! sdk_calls 1 :relaxed)
    (return 1)))

;; Supply the planted native reply without changing the production object.
(def sdk_profile_reply () -> i64
  (return (static-get reject_reply)))

;; JNI bindings used only by the host tests.
(def Java_com_alien_touch_sdk_SdkLeafJniProbe_calls ((env i64) (cls i64)) -> i64
  (return (static-atomic-load sdk_calls :relaxed)))

;; Read the number of native role lookups.
(def Java_com_alien_touch_sdk_SdkLeafJniProbe_roleIdCalls ((env i64) (cls i64)) -> i64
  (return (static-atomic-load role_calls :relaxed)))

;; Read the number of scalar theme requests, including planted rejects.
(def Java_com_alien_touch_sdk_SdkLeafJniProbe_themeCalls ((env i64) (cls i64)) -> i64
  (return (static-atomic-load theme_calls :relaxed)))

;; Arm or disarm one scalar-plan reply after skipping matching requests.
(def Java_com_alien_touch_sdk_SdkLeafJniProbe_reject ((env i64) (cls i64) (op i64) (arg i64) (skip i64) (reply i64)) -> i64
  (static-set! reject_op op)
  (static-set! reject_arg arg)
  (static-set! reject_skip skip)
  (static-set! reject_reply reply)
  (return 0))
