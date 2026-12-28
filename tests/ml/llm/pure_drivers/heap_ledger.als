;;; tests/ml/llm/pure_drivers/heap_ledger.als -- Counts the live heap blocks of a driver process by requested size.
;;;
;;; The driver's link puts these allocator functions in front of glibc's for the whole process, so the code under test and
;;; every library it loads allocate through them. A leak therefore shows up as a size with one live block too many, whether
;;; or not some pointer to it survives. calloc isn't here because the mock CUDA driver interposes it and calls malloc.
;;;
;;; Each block is 8 bytes longer than requested, and its last 8 usable bytes hold the requested size. A write that runs that
;;; far past the end changes the size and unbalances the ledger.
;;;
;;; Under Valgrind the ledger must step aside, or Memcheck would miss reads and writes in those 8 bytes. Run it with
;;; --soname-synonyms=somalloc=NONE, which replaces these functions but not the mock's calloc. Then nothing is counted.

;; glibc's own functions. The link step supplies these names for __libc_malloc and the others.
(extern-leaf libc_malloc ((n i64)) -> i64)
(extern-leaf libc_free ((p i64)) -> i64)
(extern-leaf libc_realloc ((p i64) (n i64)) -> i64)
(extern-leaf libc_memalign ((align i64) (n i64)) -> i64)
(extern-leaf c_usable "malloc_usable_size" ((p i64)) -> i64)
(extern-leaf c_abort "abort" () -> i64)

;; Open-addressed table of 16384 rows: the size plus 1, or 0 for a free row, and the number of live blocks. Any thread may
;; allocate, so both words are atomic. A row keeps its size for good.
(static-buf rows 262144 :align 8)
(const-ptr-table row-base ((static-addr rows)))

(def- word ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
;; Address of row i.
(def- row_at ((i i64)) -> i64 (return (+ (table-ref row-base 0) (shl (bit-and i 16383) 4))))
(def- load ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf word a) (return (atomic-load-u64 p z))))

;; Row of size n, claimed on first use. A full table stops the process.
(def- row_of ((n i64)) -> i64
  (let ((i i64 (bit-xor n (shr n 14))) (tries i64 0) (key i64 (+ n 1)) (seen i64 0))
    (while (< tries 16384)
      (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf word (call-leaf row_at i))
        (set! seen (atomic-load-u64 p z))
        (if (= seen 0) (set! seen (atomic-cas-u64! p z 0 key)))
        (if (or (= seen 0) (= seen key)) (return (call-leaf row_at i))))
      (set! i (+ i 1))
      (set! tries (+ tries 1)))
    (return (call-leaf c_abort))))
;; Add d to the live blocks of size n.
(def- tally ((n i64) (d i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf word (+ (call-leaf row_of n) 8))
    (atomic-xadd-u64! p z d)
    (return 0)))

;; Address of the word that holds the requested size of block p.
(def- tail ((p i64)) -> i64 (return (- (+ p (call-leaf c_usable p)) 8)))
;; Record block p of n bytes, unless the allocation failed, and return it.
(def- enter ((p i64) (n i64)) -> i64
  (if (= p 0) (return 0))
  (let-mv ((w (ptr u64 mut)) (z i64)) (call-leaf word (call-leaf tail p)) (ptr-put-u64! w z n))
  (call-leaf tally n 1)
  (return p))

;; Length to ask glibc for. A length that can't be served stays one.
(def- grown ((n i64)) -> i64 (return (if (< n 0) n (+ n 8))))

(def drv_malloc ((n i64)) -> i64 (return (call-leaf enter (call-leaf libc_malloc (call-leaf grown n)) n)))
(def drv_free ((p i64)) -> i64
  (if (= p 0) (return 0))
  (call-leaf tally (call-leaf load (call-leaf tail p)) -1)
  (return (call-leaf libc_free p)))
(def drv_realloc ((p i64) (n i64)) -> i64
  (if (= p 0) (return (call-leaf drv_malloc n)))
  (let ((old i64 (call-leaf load (call-leaf tail p))) (q i64 (call-leaf libc_realloc p (call-leaf grown n))))
    (if (!= q 0) (call-leaf tally old -1))
    (return (call-leaf enter q n))))
(def drv_memalign ((align i64) (n i64)) -> i64
  (return (call-leaf enter (call-leaf libc_memalign align (call-leaf grown n)) n)))
;; Stores the block at out. Returns 0, EINVAL or ENOMEM.
(def drv_posix_memalign ((out (ptr u64 mut)) (align i64) (n i64)) -> i64
  (if (or (u< align 8) (!= (bit-and align (- align 1)) 0)) (return 22))
  (let ((p i64 (call-leaf drv_memalign align n)))
    (if (= p 0) (return 12))
    (ptr-put-u64! out 0 p)
    (return 0)))

;; ---- For the driver ----

;; Forget the blocks that exist now, which belong to the loader and the C library.
(def drv_heap_start () -> i64
  (let ((i i64 0))
    (while (< i 16384)
      (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf word (+ (call-leaf row_at i) 8)) (atomic-store-u64! p z 0))
      (set! i (+ i 1)))
    (return 0)))
;; Size of row i, or -1 for a free row, and its live blocks since the start.
(def drv_heap_size ((i i64)) -> i64 (return (- (call-leaf load (call-leaf row_at i)) 1)))
(def drv_heap_live ((i i64)) -> i64 (return (call-leaf load (+ (call-leaf row_at i) 8))))
