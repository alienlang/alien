;;; Wasm32 arena bounds, joined to the shipped leaf bodies by test_ports.aln. arena-contains is the generic
;;; object lookup's bound, since production object asks it for a header, so these rows run that exact body at a 32-bit
;;; pointer width: addresses that wrap past 4 GiB, a used size of 2^32 - 1, and the object check on top of it.
;;; m names zeroed memory: an arena at m, a context at m + 256, and an object at m + 512.

;; 0 when the arena of base and used bytes holds the n bytes at p exactly as want says, or 1.
(def- bounds-row ((m i64) (base i64) (used i64) (p i64) (n i64) (want i64)) -> i64
  (call-leaf wr32 m base)
  (call-leaf wr32 (+ m 8) used)
  (let-mv ((inside i64) (left i64)) (call-leaf arena-contains m p n) (return (if (= inside want) 0 1))))

(def- bounds-none () -> i64
  (let-mv ((inside i64) (left i64)) (call-leaf arena-contains 0 4096 0) (return inside)))

;; 0 when val_obj accepts or refuses the string at at as want says, in an arena of base, used and id 7.
(def- bounds-obj ((m i64) (base i64) (used i64) (at i64) (size i64) (want i64)) -> i64
  (call-leaf wr32 m base)
  (call-leaf wr32 (+ m 8) used)
  (call-leaf wr32 (+ m 12) 7)
  (call-leaf wr32 (+ m (+ 256 (offsetof AmExecCtx spaces))) m)
  (call-leaf wr32 (+ m (+ 256 (offsetof AmExecCtx nspaces))) 1)
  (call-leaf wr64 (+ m 512) (bit-or 1794 (shl size 32)))
  (return (if (= (if (= (call-leaf am_rt_s_val_obj (+ m 256) (+ at 2) 2) 0) 0 1) want) 0 1)))

;; How many Wasm32 rows disagreed. 4294967295 is the largest size_t here, and 4294967280 sits 16 bytes below
;; the top of the address space, so 0 and 32 are 16 and 48 bytes into an arena that starts there.
(def am_t_bounds_wasm ((m i64)) -> i32
  (let ((bad i64 0))
    (set! bad (+ bad (call-leaf bounds-none)))
    (set! bad (+ bad (call-leaf bounds-row m 0 64 0 0 0)))
    (set! bad (+ bad (call-leaf bounds-row m 4096 0 4096 0 1)))
    (set! bad (+ bad (call-leaf bounds-row m 4096 64 4095 0 0)))
    (set! bad (+ bad (call-leaf bounds-row m 4096 64 4096 64 1)))
    (set! bad (+ bad (call-leaf bounds-row m 4096 64 4096 65 0)))
    (set! bad (+ bad (call-leaf bounds-row m 4096 64 4160 0 1)))
    (set! bad (+ bad (call-leaf bounds-row m 4096 64 4161 0 0)))
    (set! bad (+ bad (call-leaf bounds-row m 4294967280 64 4294967280 64 1)))
    (set! bad (+ bad (call-leaf bounds-row m 4294967280 64 0 48 1)))
    (set! bad (+ bad (call-leaf bounds-row m 4294967280 64 0 49 0)))
    (set! bad (+ bad (call-leaf bounds-row m 4294967280 64 32 16 1)))
    (set! bad (+ bad (call-leaf bounds-row m 4294967280 64 4294967279 0 0)))
    (set! bad (+ bad (call-leaf bounds-row m 4096 4294967295 4096 4294967295 1)))
    (set! bad (+ bad (call-leaf bounds-row m 4096 4294967295 4097 4294967295 0)))
    (set! bad (+ bad (call-leaf bounds-row m 4096 4294967295 4095 0 1)))
    (set! bad (+ bad (call-leaf bounds-row m 4096 4294967295 4095 1 0)))
    (set! bad (+ bad (call-leaf bounds-obj m (+ m 512) 16 (+ m 512) 8 1)))
    (set! bad (+ bad (call-leaf bounds-obj m (+ m 512) 16 (+ m 512) 9 0)))
    (set! bad (+ bad (call-leaf bounds-obj m 4096 4294967295 (+ m 512) 8 1)))
    (set! bad (+ bad (call-leaf bounds-obj m 4294967280 64 4294967272 8 0)))
    (return bad)))
