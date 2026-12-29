;;; tests/ml/runtime_leaves/w54_pure_drivers/probe_clock.als -- Clock, sleep and heap of the C runtime under the
;;; teardown probes. Worker threads of the runtime call them, so they can't be plain Alien.
;;;
;;; The first four words of the driver's state hold the addresses of rpc_ms, rpc_tick, probe_on_calloc and
;;; probe_on_free. While rpc_ms isn't 0 it is the monotonic clock in milliseconds, and only sleeping moves it.

(extern-leaf entry "w54_entry" ((i i64)) -> i64)
(extern-leaf c_clock "clock_gettime" ((id i64) (ts i64)) -> i64)
(extern-leaf c_sleep "nanosleep" ((ts i64) (rest i64)) -> i64)
(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf tell_tick "probe_tell_tick" () -> i64)
(extern-leaf tell_calloc "probe_tell_calloc" ((p i64) (n i64) (size i64)) -> i64)
(extern-leaf tell_free "probe_tell_free" ((p i64)) -> i64)

(def- words ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- word ((a i64) (i i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words (+ a (shl i 3))) (return (ptr-load-u64 p z))))
(def- put_word ((a i64) (i i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words (+ a (shl i 3))) (ptr-put-u64! p z v) (return 0)))

;; Address of C variable i, or 0 before the driver starts, and its value.
(def- at_var ((i i64)) -> i64 (return (call-leaf word (call-leaf entry 0) i)))
(def- var ((i i64)) -> i64
  (let ((a i64 (call-leaf at_var i)))
    (if (= a 0) (return 0))
    (return (call-leaf word a 0))))

;; clock_gettime. Clock 1 is CLOCK_MONOTONIC on Linux.
(def probe_clock ((id i64) (ts i64)) -> i64
  (let ((ms i64 (call-leaf var 0)))
    (if (or (= ms 0) (!= (bit-and id 4294967295) 1)) (return (call-leaf c_clock id ts)))
    (call-leaf put_word ts 0 (udiv ms 1000))
    (call-leaf put_word ts 1 (* (urem ms 1000) 1000000))
    (return 0)))

;; nanosleep.
(def probe_sleep ((ts i64) (rest i64)) -> i64
  (let ((ms i64 (call-leaf var 0)))
    (if (= ms 0) (return (call-leaf c_sleep ts rest)))
    (set! ms (+ ms (+ (* (call-leaf word ts 0) 1000) (udiv (+ (call-leaf word ts 1) 999999) 1000000))))
    (call-leaf put_word (call-leaf at_var 0) 0 ms)
    (if (!= (call-leaf var 1) 0) (call-leaf tell_tick))
    (return 0)))

(def probe_calloc ((n i64) (size i64)) -> i64
  (let ((p i64 (call-leaf c_calloc n size)))
    (if (!= (call-leaf var 2) 0) (call-leaf tell_calloc p n size))
    (return p)))

(def probe_free ((p i64)) -> i64
  (if (!= (call-leaf var 3) 0) (call-leaf tell_free p))
  (call-leaf c_free p)
  (return 0))
