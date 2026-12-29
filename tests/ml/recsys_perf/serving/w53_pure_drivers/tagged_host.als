;;; Host memory with the tag 0xb4 in the top byte of every address, as an AArch64 heap with memory tagging has it. driver_build.aln
;;; renames the calls of the driver to those below, so all its own memory comes from here, but not that of the C library.
;;;
;;; AArch64 ignores the top byte of an address. x86-64 faults on it, so a handler takes the tag out of the registers at a fault
;;; and lets the instruction run again. That is slow, and good for a few hundred thousand accesses.

(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_signal "signal" ((sig i64) (handler i64)) -> i64)
(extern-leaf c_getauxval "getauxval" ((what i64)) -> i64)
(extern-leaf c_abort "abort" () -> i64)

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- load ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))
(def- store ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))

;; Address without the tag (0 for a free row) and size of each block that the driver holds, 16 bytes a row.
(static-buf blocks 4096 :align 8)
;; Row of the block that a tagged address points into or right behind, or -1. Device addresses have the same top byte, and
;; random numbers can have it, too.
(def- row_of ((a i64)) -> i64
  (let ((row i64 0) (off i64 0))
    (if (!= (shr a 56) 0xb4) (return -1))
    (while (< row 4096)
      (set! off (- (bit-and a 0x00ffffffffffffff) (load-u64 blocks row)))
      (if (and (!= (load-u64 blocks row) 0) (u<= off (load-u64 blocks (+ row 8)))) (return row))
      (set! row (+ row 16)))
    (return -1)))
;; Enters the block of n bytes at p and returns its tagged address. A full table ends the process.
(def- enter ((p i64) (n i64)) -> i64
  (let ((row i64 0))
    (if (= p 0) (return 0))
    (while (and (< row 4096) (!= (load-u64 blocks row) 0)) (set! row (+ row 16)))
    (if (= row 4096) (call-leaf c_abort))
    (put-u64! blocks row p)
    (put-u64! blocks (+ row 8) n)
    (return (bit-or p 0xb400000000000000))))

;; SIGSEGV on x86-64. context is the ucontext_t, whose byte 40 is the first of 16 general registers. A fault without a tagged
;; address in any of them is a real one, which the default action then ends the process for.
(def- on_fault ((sig i64) (info i64) (context i64)) -> i64
  (let ((i i64 0) (cell i64 0) (found i64 0))
    (while (< i 16)
      (set! cell (+ (+ context 40) (shl i 3)))
      (if (>= (call-leaf row_of (call-leaf load cell)) 0)
        (progn (call-leaf store cell (bit-and (call-leaf load cell) 0x00ffffffffffffff)) (set! found 1)))
      (set! i (+ i 1)))
    (if (= found 0) (call-leaf c_signal 11 0))
    (return 0)))
(static-data handler (array u64 1) ((leaf-addr on_fault)) :ro)

;; Installs the handler before the first tagged address goes out. AT_PLATFORM (15) names the processor, such as "x86_64".
(static-i64 ready 0)
(def- prepare () -> i64
  (if (= (static-get ready) 0)
    (progn
      (static-set! ready 1)
      (if (= (bit-and (call-leaf load (call-leaf c_getauxval 15)) 0xffffffff) 0x5f363878)
        (call-leaf c_signal 11 (table-ref handler 0)))))
  (return 0))

(def tagged_malloc ((n i64)) -> i64
  (call-leaf prepare) (return (call-leaf enter (call-leaf c_malloc n) n)))
(def tagged_calloc ((n i64) (size i64)) -> i64
  (call-leaf prepare) (return (call-leaf enter (call-leaf c_calloc n size) (* n size))))
;; An address that lost its tag on the way back, or isn't the start of a block, ends the process.
(def tagged_free ((p i64)) -> i64
  (if (= p 0) (return 0))
  (let ((row i64 (call-leaf row_of p)) (plain i64 (bit-and p 0x00ffffffffffffff)))
    (if (< row 0) (call-leaf c_abort))
    (while (and (< row 4096) (!= (load-u64 blocks row) plain)) (set! row (+ row 16)))
    (if (= row 4096) (call-leaf c_abort))
    (put-u64! blocks row 0)
    (return (call-leaf c_free plain))))
;; Neither may a fill lose the tag or leave the block: unless all n bytes lie in one live block, it ends the process, too.
(def tagged_memset ((p i64) (v i64) (n i64)) -> i64
  (let ((row i64 (call-leaf row_of p)) (plain i64 (bit-and p 0x00ffffffffffffff)))
    (if (< row 0) (call-leaf c_abort))
    (if (u> n (- (+ (load-u64 blocks row) (load-u64 blocks (+ row 8))) plain)) (call-leaf c_abort))
    (call-leaf c_memset plain v n)
    (return p)))
