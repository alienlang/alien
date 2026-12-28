;;; The case workspace is fixture storage only. Each leaf receives exact heap spans, with a shared allocation only for
;;; operands that deliberately alias. Modes: 0 absent, 1 input, 2 output, 3 in/out state.
(extern-leaf heap_alloc "malloc" ((n i64)) -> i64)
(extern-leaf heap_free "free" ((p i64)) -> i64)
(extern-leaf heap_fill "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf heap_copy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf heap_abort "abort" () -> i64)

;; Allocate precisely n bytes, even for a non-null zero-length ABI argument.
(def- alloc ((n i64)) -> i64
  (let ((p i64 (call-leaf heap_alloc n)))
    (if (= p 0) (call-leaf heap_abort))
    (return p)))

;; New result storage has no plausible zero-valued fields until the callee writes them.
(def- poisoned ((n i64)) -> i64
  (let ((p i64 (call-leaf alloc n)))
    (call-leaf heap_fill p 165 n)
    (return p)))

;; Each record holds the fixture address, extent, mode, group, mapped address, and owning heap block.
(static-buf spans 144)
(def- describe ((i i64) (p i64) (n i64) (mode i64)) -> i64
  (put-u64! spans i p)
  (put-u64! spans (+ i 8) (if (> n 0) n 0))
  (put-u64! spans (+ i 16) (if (= p 0) 0 mode))
  (put-u64! spans (+ i 24) i)
  (put-u64! spans (+ i 32) p)
  (put-u64! spans (+ i 40) 0)
  (return 0))

;; Merge every pair of intersecting spans (including identical zero-length bases).
(def- group-spans () -> i64
  (let ((i i64 0) (j i64 0) (k i64 0) (a i64 0) (b i64 0) (g i64 0) (h i64 0))
    (while (< i 144)
      (set! a (load-u64 spans i))
      (set! j (+ i 48))
      (while (< j 144)
        (set! b (load-u64 spans j))
        (if (and (!= (load-u64 spans (+ i 16)) 0) (!= (load-u64 spans (+ j 16)) 0)
                 (or (= a b) (and (< a (+ b (load-u64 spans (+ j 8)))) (< b (+ a (load-u64 spans (+ i 8)))))))
          (progn
            (set! g (load-u64 spans (+ i 24)))
            (set! h (load-u64 spans (+ j 24)))
            (if (< h g) (progn (set! k h) (set! h g) (set! g k)))
            (set! k 0)
            (while (< k 144)
              (if (= (load-u64 spans (+ k 24)) h) (put-u64! spans (+ k 24) g))
              (set! k (+ k 48)))))
        (set! j (+ j 48)))
      (set! i (+ i 48)))
    (return 0)))

;; Allocate a group, poison it, then restore only input bytes. In/out state and overlap inputs must retain their seeds.
(def- stage-group ((i i64)) -> i64
  (let* ((k i64 (+ i 48)) (a i64 (load-u64 spans i)) (lo i64 a) (hi i64 (+ a (load-u64 spans (+ i 8)))) (p i64 0))
    (while (< k 144)
      (if (= (load-u64 spans (+ k 24)) i)
        (let* ((x i64 (load-u64 spans k)) (end i64 (+ x (load-u64 spans (+ k 8)))))
          (if (< x lo) (set! lo x))
          (if (> end hi) (set! hi end))))
      (set! k (+ k 48)))
    (set! p (call-leaf poisoned (- hi lo)))
    (put-u64! spans (+ i 40) p)
    (set! k i)
    (while (< k 144)
      (if (= (load-u64 spans (+ k 24)) i)
        (let* ((src i64 (load-u64 spans k)) (d i64 (+ p (- src lo))))
          (put-u64! spans (+ k 32) d)
          (if (!= (load-u64 spans (+ k 16)) 2) (call-leaf heap_copy d src (load-u64 spans (+ k 8))))))
      (set! k (+ k 48)))
    (return 0)))

;; Stage at most three independently sized operands, preserving any intentional aliasing.
(def- stage ((a i64) (an i64) (am i64) (b i64) (bn i64) (bm i64) (c i64) (cn i64) (cm i64)) -> i64
  (call-leaf describe 0 a an am)
  (call-leaf describe 48 b bn bm)
  (call-leaf describe 96 c cn cm)
  (call-leaf group-spans)
  (let ((i i64 0))
    (while (< i 144)
      (if (and (!= (load-u64 spans (+ i 16)) 0) (= (load-u64 spans (+ i 24)) i)) (call-leaf stage-group i))
      (set! i (+ i 48)))
    (return 0)))

;; Address of staged operand i, or its original value when it was null or absent.
(def- staged ((i i64)) -> i64 (return (load-u64 spans (+ 32 (* i 48)))))

;; Only outputs go back to fixture storage. Free allocations after copying every alias.
(def- unstage ((v i64)) -> i64
  (let ((i i64 0))
    (while (< i 144)
      (if (>= (load-u64 spans (+ i 16)) 2)
        (call-leaf heap_copy (load-u64 spans i) (load-u64 spans (+ i 32)) (load-u64 spans (+ i 8))))
      (set! i (+ i 48)))
    (set! i 0)
    (while (< i 144)
      (call-leaf heap_free (load-u64 spans (+ i 40)))
      (set! i (+ i 48)))
    (return v)))

;; Hosted dispatcher ABI, shared by the table and randomized calls. Image, inset and deep-link ledgers are in/out state.
(extern-leaf raw_call "am_and_s_call"
  ((op i64) (a i64) (an i64) (b i64) (bn i64) (c i64) (cn i64) (alen i64) (s0 i64) (s1 i64) (s2 i64) (s3 i64) (s4 i64) (s5 i64)) -> i64)
(def- t_call ((op i64) (a i64) (an i64) (b i64) (bn i64) (c i64) (cn i64) (alen i64)
              (s0 i64) (s1 i64) (s2 i64) (s3 i64) (s4 i64) (s5 i64)) -> i64
  (call-leaf stage a an 1 b bn (if (or (= op 9) (= op 12) (= op 14)) 3 2) c cn 2)
  (return (call-leaf unstage
    (call-leaf raw_call op (call-leaf staged 0) an (call-leaf staged 1) bn (call-leaf staged 2) cn alen s0 s1 s2 s3 s4 s5))))

;; C-string operands have exactly one terminator. They are initialized in the fixture before the call.
(extern-leaf raw_strlen "strlen" ((p i64)) -> i64)
(def- cstr-size ((p i64)) -> i64 (return (if (= p 0) 0 (+ 1 (call-leaf raw_strlen p)))))
