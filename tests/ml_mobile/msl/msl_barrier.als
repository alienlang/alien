;; Barrier counters, accessed only while the native threadgroup mutex is held.
;; Each scope has three words: arrivals, generation, and exited lanes.
;; Scope 0 is the threadgroup; scopes 1 through 8 are its SIMD groups.

;; Return -1 for an exited lane, 0 to wait, or 1 to wake the waiting lanes.
(def msl_barrier_arrive ((state (ptr u32 mut)) (scope i64) (total i64)) -> i64
  (let* ((base i64 (* scope 3))
         (n i64 (+ (ptr-load-u32 state base) 1)))
    (if (> (ptr-load-u32 state (+ base 2)) 0) (return -1))
    (if (= n total)
      (progn
        (ptr-put-u32! state base 0)
        (ptr-put-u32! state (+ base 1) (bit-and (+ (ptr-load-u32 state (+ base 1)) 1) 0xffffffff))
        (return 1))
      (progn
        (ptr-put-u32! state base n)
        (return 0)))))

;; Return a new generation on completion, -1 on exit, or the same generation while waiting.
(def msl_barrier_status ((state (ptr u32)) (scope i64) (gen i64)) -> i64
  (let* ((base i64 (* scope 3))
         (now i64 (ptr-load-u32 state (+ base 1))))
    (return (if (and (= now gen) (> (ptr-load-u32 state (+ base 2)) 0)) -1 now))))

;; Record the lane exit in both scopes and report whether it stranded arrivals.
(def msl_barrier_exit ((state (ptr u32 mut)) (scope i64)) -> i64
  (let ((base i64 (* scope 3)))
    (ptr-put-u32! state 2 (+ (ptr-load-u32 state 2) 1))
    (ptr-put-u32! state (+ base 2) (+ (ptr-load-u32 state (+ base 2)) 1))
    (return (if (or (> (ptr-load-u32 state 0) 0) (> (ptr-load-u32 state base) 0)) 1 0))))
