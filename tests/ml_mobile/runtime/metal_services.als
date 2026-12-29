;;; A scripted Metal, Objective-C runtime and OS version, so that a Linux test can run ampk_metal_host_s.als. Each call is
;;; logged as nine words: who called, its arguments and its result.

(static-buf log 147456 :align 16)
(static-i64 used 0)
(static-i64 fail -1)
(static-i64 maps 0)
(static-buf rules 160 :align 16)

;; Read the byte, or write the word, at an address from C.
(def- byte-at ((addr i64)) -> i64
  (let ((s (slice u8) (slice-from-addr addr 1))) (return (at s 0))))
(def- word-at ((addr i64)) -> i64
  (let ((s (slice u8) (slice-from-addr addr 8))) (return (load-u64 s 0))))
(def- as-words ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))
(def- store ((addr i64) (i i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (_z i64)) (call-leaf as-words addr)
    (if (or (ptr-null? p) (u>= i 21)) (return 0))
    (ptr-put-u64! p i v))
  (return 0))

;; Whether two C strings are equal.
(def- same ((a i64) (b i64)) -> i64
  (let ((i i64 0))
    (while (< i 256)
      (let ((c i64 (call-leaf byte-at (+ a i))))
        (if (!= c (call-leaf byte-at (+ b i))) (return 0))
        (if (= c 0) (return 1)))
      (set! i (+ i 1))))
  (return 0))

;; Restart the log. Call number k fails: it returns nil.
(def mlm_metal_reset ((k i64)) -> i64
  (static-set! used 0)
  (static-set! fail k)
  (static-set! maps 0)
  (return 0))
;; Messages with the selector name return v from now on, and those of rule 8 then v + 32768 and v + 65536. Any other
;; message returns a new handle.
(def mlm_metal_rule ((i i64) (name i64) (v i64)) -> i64
  (if (u>= i 10) (return 0))
  (put-u64! rules (shl i 4) name)
  (put-u64! rules (+ (shl i 4) 8) v)
  (return 0))
(def mlm_metal_logged () -> i64 (return (static-get used)))
(def mlm_metal_word ((k i64) (i i64)) -> i64
  (if (or (u>= k 2048) (u>= i 9)) (return -1))
  (return (load-u64 log (+ (* k 72) (shl i 3)))))

;; Log a call and return its result r, or nil when the script fails it.
(def- note ((who i64) (a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64) (r i64)) -> i64
  (let ((k i64 (static-get used)))
    (if (u>= k 2048) (return 0))
    (static-set! used (+ k 1))
    (if (= k (static-get fail)) (set! r 0))
    (slice-sub row log (* k 72) 72)
    (put-u64! row 0 who) (put-u64! row 8 a) (put-u64! row 16 b) (put-u64! row 24 c) (put-u64! row 32 d)
    (put-u64! row 40 e) (put-u64! row 48 f) (put-u64! row 56 g) (put-u64! row 64 r)
    (return r)))

;; The handle that the next call would create, which does not fit 32 bits.
(def- fresh () -> i64 (return (+ 343597383680 (shl (static-get used) 4))))

;; The C int v in a register, whose upper 32 bits are undefined, so set some.
(def- dirty ((v i64)) -> i64 (return (bit-or v (shl 3735928559 32))))

;; A message to nil returns 0. Some arguments are logged with the data at their address, which is gone after the call: the two
;; MTLSize of dispatchThreadgroups:, the packet that starts with the 144 bytes of setBytes: (its
;; pipeline, grid and position), the first bytes of the shader and
;; the name behind the "ampk_k_" of a kernel. The BOOL of supportsFamily: is only the low byte.
(def msg_send ((self i64) (sel i64) (a i64) (b i64) (c i64) (d i64)) -> i64 (attrs (link-name "objc_msgSend"))
  (let ((r i64 (call-leaf fresh)) (i i64 0) (start i64 (bit-and (call-leaf word-at sel) 4294967295)))
    (while (< i 10)
      (let ((name i64 (load-u64 rules (shl i 4))))
        (if (and (!= name 0) (= (call-leaf same name sel) 1))
          (progn
            (set! r (load-u64 rules (+ (shl i 4) 8)))
            (if (= i 8)
              (progn
                (set! r (+ r (shl (urem (static-get maps) 3) 15)))
                (static-set! maps (+ (static-get maps) 1)))))))
      (set! i (+ i 1)))
    (if (= self 0) (set! r 0))
    (cond
      ((and (= start 0x70736964) (!= self 0))
       (return (call-leaf note sel self (call-leaf word-at a) (call-leaf word-at (+ a 8)) (call-leaf word-at (+ a 16))
                 (call-leaf word-at b) (call-leaf word-at (+ b 8)) (call-leaf word-at (+ b 16)) r)))
      ((= start 0x70707573) (return (call-leaf note sel self a 0 0 0 0 0 (+ 43776 (if (= a r) 1 0)))))
      ((and (= start 0x42746573) (= b 144))
       (return (call-leaf note sel self a b c (call-leaf word-at (+ a 144)) (call-leaf word-at (+ a 152))
                 (call-leaf word-at (+ a 104)) r)))
      ((= (bit-and (call-leaf word-at sel) 0xffffffffff) 0x5774696e69) (return (call-leaf note sel self a b c (call-leaf word-at a) 0 0 r)))
      ((= start 0x69727473) (return (call-leaf note sel self a 0 0 (call-leaf word-at (+ a 7)) 0 0 r))))
    (return (call-leaf note sel self a b c d 0 0 r))))

(def default_device () -> i64 (attrs (link-name "MTLCreateSystemDefaultDevice"))
  (return (call-leaf note 1 0 0 0 0 0 0 0 (call-leaf fresh))))
(def pool_push () -> i64 (attrs (link-name "objc_autoreleasePoolPush"))
  (return (call-leaf note 2 0 0 0 0 0 0 0 (call-leaf fresh))))
(def pool_pop ((pool i64)) -> i64 (attrs (link-name "objc_autoreleasePoolPop"))
  (return (call-leaf note 3 pool 0 0 0 0 0 0 (call-leaf fresh))))
(def objc_release ((h i64)) -> i64 (return (call-leaf note 4 h 0 0 0 0 0 0 (call-leaf fresh))))

;; The OS of this script is version rule 0 at most.
(def mlm_os_at_least ((platform i64) (major i64) (minor i64) (patch i64)) -> i64
  (return (call-leaf note 5 platform major minor patch 0 0 0 (call-leaf dirty (if (<= major (load-u64 rules 8)) 1 0)))))
;; The footprint grows by 1000 bytes with each call.
(def ampk_apple_phys_footprint ((out i64) (peak i64) (valid i64)) -> i64
  (call-leaf store out 0 (* 1000 (+ 1 (static-get used))))
  (return (call-leaf note 6 0 peak valid 0 0 0 0 (call-leaf dirty 1))))
(def register_name ((name i64)) -> i64 (attrs (link-name "sel_registerName"))
  (return (call-leaf note 7 name 0 0 0 0 0 0 name)))
(def get_class ((name i64)) -> i64 (attrs (link-name "objc_getClass"))
  (return (call-leaf note 8 name 0 0 0 0 0 0 name)))

;; The linker sends the calls that change the FP environment here. They only log which state they were given.
(def mlm_wrap_ampk_fenv_enter ((env i64)) -> i64 (return (call-leaf note 11 env 0 0 0 0 0 0 0)))
(def mlm_wrap_ampk_fenv_leave ((env i64)) -> i64 (return (call-leaf note 12 env 0 0 0 0 0 0 0)))

;; The linker sends the call of ampk_mtl_qual_next here. A real GPU has to answer its probes, so this one accepts all 46
;; and names a packet for each: pipelines in turn, the weights with every second one and the output with every third. The
;; real one starts the first probe, which it refuses when an argument is wrong or misplaced.
(extern-leaf mlm_real_qual_next
  ((qe i64) (qn i64) (slab i64) (bn i64) (weights i64) (wn i64) (out i64) (on i64) (x i64) (xn i64) (row i64) (rn i64)
   (state i64) (sn i64) (done i64)) -> i64)
(def mlm_wrap_ampk_mtl_qual_next
  ((qe i64) (qn i64) (slab i64) (bn i64) (weights i64) (wn i64) (out i64) (on i64) (x i64) (xn i64) (row i64) (rn i64)
   (state i64) (sn i64) (done i64)) -> i64
  (call-leaf note 9 qe slab weights out (- x state) (- row state) state 0)
  (if (and (= done 0) (!= slab 0) (!= weights 0) (!= out 0))
    (return (call-leaf note 10 qn bn wn on xn rn sn
              (call-leaf mlm_real_qual_next qe qn slab bn weights wn out on x xn row rn state sn done))))
  (call-leaf store state 18 (bit-or (urem done 12) (shl (+ done 2) 32)))
  (call-leaf store state 19 (bit-or 3 (shl 64 32)))
  (call-leaf store state 20 (bit-or (if (= (urem done 2) 0) 0 4294967295) (shl (if (= (urem done 3) 0) 1 4294967295) 32)))
  (return (call-leaf note 10 qn bn wn on xn rn sn (+ done 1))))
