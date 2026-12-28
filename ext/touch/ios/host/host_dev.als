;;; ext/touch/ios/host/host_dev.als -- Bytecode loading, hot reload, gesture tape and the error label.
;;;
;;; Part D, not ported yet. Source: AMUIKitHost.m 1289-1293 and 1297-1372.
;;;
;;; A release or AOT-only engine leaves these C functions out, so host_c.als must not name them: the link would fail. The shell compiles
;;; with the app's configuration and passes their addresses, 0 for a missing one.

;; The shell's list. Test a field with ptr-null? on its word before a call.
(struct-layout Optional
  (load_bytecode (c-fn ((h i64) (p i64) (n i64)) -> i32)) (reload_diff (c-fn ((h i64) (p i64) (n i64) (viewport i64) (vn i64)) -> i32))
  (reload_live (c-fn ((h i64) (p i64) (n i64) (flags u32) (report i64)) -> i32))
  (apply_delta (c-fn ((base i64) (bn i64) (delta i64) (dn i64) (out i64) (cap i64) (out_n (ptr i64 mut) :borrowed)) -> i32))
  (tape_start (c-fn ((h i64)) -> i32)) (tape_stop (c-fn ((h i64)) -> i32)) (tape_count (c-fn ((h i64)) -> u32))
  (tape_replay (c-fn ((h i64) (p i64) (n i64) (flags u32) (report i64)) -> i32)))
(def- to-optional ((p c-ptr)) -> (ptr Optional) (return (ptr-cast p (ptr Optional))))
;; Word i of the list, 0 if this build leaves the function out.
(def- optional-word ((h (ptr Host)) (i i64)) -> i64 (return (call-leaf call-word (field-get Host optional h) (* 8 i))))

;; ---- Methods ----

(const-cstr stub-dev-on-bytecode "UIKit host stub: host_dev on-bytecode")
(def- on-bytecode ((self i64) (cmd i64) (data i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-dev-on-bytecode 134217984))))
(const-cstr stub-dev-on-diff "UIKit host stub: host_dev on-diff")
(def- on-diff ((self i64) (cmd i64) (data i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-dev-on-diff 134217984))))
(const-cstr stub-dev-on-live "UIKit host stub: host_dev on-live")
(def- on-live ((self i64) (cmd i64) (data i64) (flags i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-dev-on-live 134217984))))
(const-cstr stub-dev-on-delta "UIKit host stub: host_dev on-delta")
(def- on-delta ((self i64) (cmd i64) (delta i64) (base i64) (flags i64) (out i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-dev-on-delta 134217984))))
(const-cstr stub-dev-on-show-error "UIKit host stub: host_dev on-show-error")
(def- on-show-error ((self i64) (cmd i64) (text i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-dev-on-show-error 134217984))))
(const-cstr stub-dev-on-clear-error "UIKit host stub: host_dev on-clear-error")
(def- on-clear-error ((self i64) (cmd i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-dev-on-clear-error 134217984))))
(const-cstr stub-dev-on-tape-start "UIKit host stub: host_dev on-tape-start")
(def- on-tape-start ((self i64) (cmd i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-dev-on-tape-start 134217984))))
(const-cstr stub-dev-on-tape-stop "UIKit host stub: host_dev on-tape-stop")
(def- on-tape-stop ((self i64) (cmd i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-dev-on-tape-stop 134217984))))
(const-cstr stub-dev-on-tape-count "UIKit host stub: host_dev on-tape-count")
(def- on-tape-count ((self i64) (cmd i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-dev-on-tape-count 134217984))))
(const-cstr stub-dev-on-replay "UIKit host stub: host_dev on-replay")
(def- on-replay ((self i64) (cmd i64) (data i64) (flags i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-dev-on-replay 134217984))))

(const-cstr load-methods "loadBytecodeData: i@:@ ")
(const-cstr dev-methods "hotReloadDiffWithBytecodeData: i@:@ hotReloadLiveWithBytecodeData:flags: i@:@I hotReloadDeltaAmdp:baseAmbc:flags:outAmbc: i@:@@I^@ showDevErrorHud: v@:@ clearDevErrorHud v@: startGestureTape i@: stopGestureTape v@: gestureTapeCount I@: hotReloadReplayTapeWithBytecodeData:flags: i@:@I ")
(struct-layout DevCalls
  (bytecode (c-fn ((self i64) (cmd i64) (data i64)) -> i64))
  (diff (c-fn ((self i64) (cmd i64) (data i64)) -> i64))
  (live (c-fn ((self i64) (cmd i64) (data i64) (flags i64)) -> i64))
  (delta (c-fn ((self i64) (cmd i64) (delta i64) (base i64) (flags i64) (out i64)) -> i64))
  (show_error (c-fn ((self i64) (cmd i64) (text i64)) -> i64))
  (clear_error (c-fn ((self i64) (cmd i64)) -> i64))
  (tape_start (c-fn ((self i64) (cmd i64)) -> i64))
  (tape_stop (c-fn ((self i64) (cmd i64)) -> i64))
  (tape_count (c-fn ((self i64) (cmd i64)) -> i64))
  (replay (c-fn ((self i64) (cmd i64) (data i64) (flags i64)) -> i64)))
(def- to-dev-calls ((p c-ptr)) -> (ptr DevCalls mut) (return (ptr-cast p (ptr DevCalls mut))))
;; Adds the methods whose C functions this build has. 0, or -1.
(def- host_dev_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof DevCalls))))
    (if (= p 0) (return -1))
    (field-put! Host dev_calls m p)
    (let ((t0 (ptr DevCalls mut) (call-leaf to-dev-calls p)))
      (field-put! DevCalls bytecode t0 (leaf-addr on-bytecode)) (field-put! DevCalls diff t0 (leaf-addr on-diff))
      (field-put! DevCalls live t0 (leaf-addr on-live)) (field-put! DevCalls delta t0 (leaf-addr on-delta))
      (field-put! DevCalls show_error t0 (leaf-addr on-show-error)) (field-put! DevCalls clear_error t0 (leaf-addr on-clear-error))
      (field-put! DevCalls tape_start t0 (leaf-addr on-tape-start)) (field-put! DevCalls tape_stop t0 (leaf-addr on-tape-stop))
      (field-put! DevCalls tape_count t0 (leaf-addr on-tape-count)) (field-put! DevCalls replay t0 (leaf-addr on-replay)))
    (if (!= (call-leaf optional-word m 0) 0)
      (if (!= (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) load-methods 1) 0) (return -1)))
    (if (= (call-leaf optional-word m 1) 0) (return 0))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words (+ p 8)) dev-methods 9))))
