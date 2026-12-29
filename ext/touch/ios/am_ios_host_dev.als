;;; ext/touch/ios/am_ios_host_dev.als -- Hot reload and gesture tape of the iOS host (am_ios_reconciler.h), for dev builds only.
;;;
;;; ALIEN_TOUCH_RELEASE and ALIEN_TOUCH_AOT_ONLY leave out these exports and the core functions behind them, so those links leave
;;; out this object. am_ios_host.als runs the turns. Compile with --allow-extern-c.

;; The start of AmIosHost, as in am_ios_host.als.
(struct-layout Host
  (words u32) (words_ (array u32 143)) (app c-ptr) (profile u32) (gated u32) (ops (array u64 17)) (owner c-ptr) (tape c-ptr))

(extern-c c-self "pthread_self" () -> c-ptr)
(extern-c reload-via "am_ios_host_reload_via"
  ((h i64)
   (core (c-fn ((app i64) (x i64) (b i64) (n i64) (vp i64) (vn i64) (fl i64) (out i64) (pe i64) (me i64)) -> i64))
   (kind i64) (b i64) (n i64) (vp i64) (vn i64) (auth i64) (fl i64) (out i64)) -> i64)
(extern-c tape-start-via "am_ios_host_tape_start_via"
  ((h i64) (start (c-fn ((tape i64) (app i64)) -> i64)) (append (c-fn ((tape i64) (b i64) (n i64)) -> i64)) (size i64)) -> i64)

(extern-c app-reload "am_app_hot_reload" ((app i64) (b i64) (n u64) (vp i64) (vn u64) (pe i64) (me i64)) -> i32)
(extern-c app-reload-diff "am_app_hot_reload_diff" ((app i64) (b i64) (n u64) (vp i64) (vn u64) (pe i64) (me i64)) -> i32)
(extern-c app-reload-auth "am_app_hot_reload_authenticated"
  ((app i64) (auth i64) (b i64) (n u64) (vp i64) (vn u64) (pe i64) (me i64) (mac i64)) -> i32)
(extern-c app-reload-live "am_app_hot_reload_live"
  ((app i64) (b i64) (n u64) (vp i64) (vn u64) (fl u32) (pe i64) (me i64) (rep i64)) -> i32)
(extern-c tape-replay "am_dev_tape_replay_reload"
  ((app i64) (tape i64) (b i64) (n u64) (fl u32) (pe i64) (me i64) (rep i64)) -> i32)
(extern-c tape-init "am_dev_tape_init" ((tape i64)) -> void)
(extern-c tape-check "am_dev_tape_checkpoint" ((tape i64) (app i64)) -> i32)
(extern-c tape-record "am_dev_tape_record" ((tape i64) (b i64) (n u64)) -> i32)

;; The core call of each reload kind, with the arguments of am_ios_host_reload_via.
(def- core-reload ((app i64) (x i64) (b i64) (n i64) (vp i64) (vn i64) (fl i64) (out i64) (pe i64) (me i64)) -> i64
  (return (app-reload app b n vp vn pe me)))
(def- core-diff ((app i64) (x i64) (b i64) (n i64) (vp i64) (vn i64) (fl i64) (out i64) (pe i64) (me i64)) -> i64
  (return (app-reload-diff app b n vp vn pe me)))
(def- core-auth ((app i64) (x i64) (b i64) (n i64) (vp i64) (vn i64) (fl i64) (out i64) (pe i64) (me i64)) -> i64
  (return (app-reload-auth app x b n vp vn pe me out)))
(def- core-live ((app i64) (x i64) (b i64) (n i64) (vp i64) (vn i64) (fl i64) (out i64) (pe i64) (me i64)) -> i64
  (return (app-reload-live app b n vp vn fl pe me out)))
(def- core-replay ((app i64) (x i64) (b i64) (n i64) (vp i64) (vn i64) (fl i64) (out i64) (pe i64) (me i64)) -> i64
  (return (tape-replay app x b n fl pe me out)))
;; A checkpoint that fails leaves the tape empty.
(def- core-start ((tape i64) (app i64)) -> i64
  (tape-init tape)
  (let ((rc i64 (tape-check tape app)))
    (if (!= rc 0) (tape-init tape))
    (return rc)))
(def- core-append ((tape i64) (b i64) (n i64)) -> i64 (return (tape-record tape b n)))

(def am_ios_host_hot_reload ((h c-ptr) (b c-ptr) (n usize) (vp c-ptr) (vn usize)) -> i32
  (return (reload-via h (leaf-addr core-reload) 0 b n vp vn 0 0 0)))
(def am_ios_host_hot_reload_diff ((h c-ptr) (b c-ptr) (n usize) (vp c-ptr) (vn usize)) -> i32
  (return (reload-via h (leaf-addr core-diff) 1 b n vp vn 0 0 0)))
(def am_ios_host_hot_reload_authenticated
  ((h c-ptr) (auth c-ptr) (r c-ptr) (rn usize) (vp c-ptr) (vn usize) (mac c-ptr)) -> i32
  (return (reload-via h (leaf-addr core-auth) 2 r rn vp vn auth 0 mac)))
(def am_ios_host_hot_reload_live ((h c-ptr) (b c-ptr) (n usize) (fl u32) (rep c-ptr)) -> i32
  (return (reload-via h (leaf-addr core-live) 3 b n 0 0 0 fl rep)))
(def am_ios_host_tape_replay_reload ((h c-ptr) (b c-ptr) (n usize) (fl u32) (rep c-ptr)) -> i32
  (return (reload-via h (leaf-addr core-replay) 4 b n 0 0 0 fl rep)))
;; An AmDevTape has 197152 bytes.
(def am_ios_host_tape_start ((h c-ptr)) -> i32
  (return (tape-start-via h (leaf-addr core-start) (leaf-addr core-append) 197152)))

(def- host ((h c-ptr)) -> (ptr Host mut) (return (ptr-cast h (ptr Host mut))))
;; 0 on the thread that made the host, -1 for a NULL host and AM_ERR_WRONG_THREAD elsewhere.
(def- owner-status ((h c-ptr)) -> i64
  (if (= h 0) (return -1))
  (return (if (= (field-get Host owner (call-leaf host h)) (c-self)) 0 -20)))
;; Host word 90 says whether the tape records, and 86 whether the host is busy.
(def am_ios_host_tape_stop ((h c-ptr)) -> i32
  (let ((rc i64 (call-leaf owner-status h)))
    (if (!= rc 0) (return rc))
    (let ((w (ptr u32 mut) (ptr-field Host words (call-leaf host h))))
      (if (!= (ptr-load-u32 w 86) 0) (return -21))
      (ptr-put-u32! w 90 0)
      (return 0))))
;; AmDevTape.turn_count, at byte 197144.
(def am_ios_host_tape_count ((h c-ptr)) -> u32
  (if (!= (call-leaf owner-status h) 0) (return 0))
  (let ((tape c-ptr (field-get Host tape (call-leaf host h))))
    (return (if (= tape 0) 0 (ptr-load-u32 (ptr-cast tape (ptr u32)) 49286)))))
(def am_ios_host_tape_recording ((h c-ptr)) -> u32
  (if (!= (call-leaf owner-status h) 0) (return 0))
  (return (if (= (ptr-load-u32 (ptr-field Host words (call-leaf host h)) 90) 0) 0 1)))
