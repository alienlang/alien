;;; Native thread identity and busy admission, joined to every variant but Wasm. Typed
;;; Alien-S thread-local storage is local-exec, which a shared library cannot link, so the
;;; owner is the host's own thread: pthread_self is in libc on Linux, Android and Apple,
;;; and the iOS host already names it the same way.

(extern-c c-self () -> c-ptr "pthread_self")
(extern-c c-i59-op ((op i64) (a i64) (b i64) (c i64) (out (ptr u64 mut))) -> i64 "am_core_s_i59_op")

;; The calling thread, as a word the app can store and compare.
(def am_current_tid () -> usize (return (c-self)))

;; A native build admits any valid configuration, not only the tiers.
(def- tier-ok ((cfg (ptr u8) :borrowed) (addr i64)) -> i64 (return (call-leaf cfg-ok cfg)))

;; Enter an app on its owner thread, once. The busy flag is a seq-cst compare-and-swap, as
;; the C atomic was, so a reentrant call hears AM_ERR_BUSY rather than corrupting a turn.
(def am_app_enter ((app (ptr u8 mut))) -> i32
  (if (or (ptr-null? app) (!= (call-leaf get32 (ptr-addr app) (offsetof AmApp magic)) 1346456897)) (return -1))
  (if (!= (call-leaf getw (ptr-addr app) (offsetof AmApp owner_tid)) (call-leaf am_current_tid)) (return -20))
  (let ((busy (ptr u32 mut) (call-leaf at32 app (offsetof AmApp busy))))
    (return (if (= (atomic-cas-u32! busy 0 0 1 :seq-cst) 0) 0 -21))))

;; Leave an app, releasing the busy flag for the next call.
(def am_app_leave ((app (ptr u8 mut))) -> void
  (let ((busy (ptr u32 mut) (call-leaf at32 app (offsetof AmApp busy))))
    (atomic-store-u32! busy 0 0 :seq-cst)
    (return)))

;;; Direct native AOT helpers: exact 59-bit arithmetic, which Wasm app modules carry
;;; themselves, so only a native build has these.

;; One checked operation, recording the error where the caller and the context can see it.
(def- i59-op ((ctx (ptr u8 mut)) (op i64) (a i64) (b i64) (c i64) (err (ptr i32 mut))) -> i64
  (let ((out u64 0))
    (let ((rc i64 (c-i59-op op a b c (slot-addr out))))
      (if (= rc 0) (return out))
      (if (not (ptr-null? err)) (ptr-put-i32! err 0 rc))
      (call-leaf fail (ptr-addr ctx) rc)
      (return 1))))

;; Operations 0 to 17 are + - * / %, the shifts, and or xor, the comparisons, min, max and
;; abs. The leaf's 18 is the clamp, and -1 is none.
(def am_rt_i59_op ((ctx (ptr u8 mut)) (op u32) (a u64) (b u64) (err (ptr i32 mut))) -> u64
  (return (call-leaf i59-op ctx (if (< op 18) op -1) a b 0 err)))
(def am_rt_i59_clamp ((ctx (ptr u8 mut)) (x u64) (lo u64) (hi u64) (err (ptr i32 mut))) -> u64
  (return (call-leaf i59-op ctx 18 x lo hi err)))
