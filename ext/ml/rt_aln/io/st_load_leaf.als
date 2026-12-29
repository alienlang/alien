;;; ext/ml/rt_aln/io/st_load_leaf.als -- One pread slice for parallel ST_LOAD, in freestanding Typed Alien-S
;;;
;;; The worker behind large ST_LOAD reads. io.safetensors loads this file's shared object with dlopen, looks up
;;; st_slice_main, and runs one pthread per slice over it, plus the caller's own slice through the same entry.
;;; No actor runtime, heap, libc startup code, or mutable global is involved: the only external symbols are
;;; pread and the errno cell, and the build passes no --allow-static-mut.
;;;
;;; Work item, nine i64 words (72 bytes) owned by the caller:
;;;   0 fd, 8 dst, 16 base, 24 lo, 32 hi, 40 status, 48 bytes, 56 pos, 64 err
;;; The worker reads file bytes [base + lo, base + hi) into memory [dst + lo, dst + hi) and stores:
;;;   status 1, bytes hi - lo, pos hi, err 0                       on full success
;;;   status 0, bytes cur - lo, pos cur, err E                      on failure at slice offset cur, with raw errno E
;;; A zero return from pread is EOF (E 0); a return above the request is EIO (E 5); EINTR (4) retries.
;;; Every other negative return stores its errno. An inverted range (lo above hi) is EINVAL (E 22) with
;;; no byte touched. The caller keeps the item alive until the worker returns,
;;; so a failed spawn joins the workers it started before it releases anything.
;;;
;;; Build (Linux x86-64, also the nm check below):
;;;   build/alien --alien-s --file ext/ml/rt_aln/io/st_load_leaf.als --out-obj /tmp/st_leaf.o --allow-extern-c -Os
;;;   objcopy --redefine-sym errno_location=__errno_location /tmp/st_leaf.o
;;;   cc -shared /tmp/st_leaf.o -o /tmp/libst_leaf.so \
;;;     $(nm -u /tmp/st_leaf.o | grep -o 'xa_leafsig_[A-Za-z0-9_]*' | sed 's/^/-Wl,--defsym=/' | sed 's/$/=0/')
;;;   nm -u /tmp/libst_leaf.so   # want only pread and __errno_location (plus weak toolchain symbols)
;;;
;;; The compiler rejects leading underscores in extern-leaf names, so the source spells the errno cell
;;; errno_location and objcopy renames the reference to the glibc __errno_location afterwards. The
;;; --defsym lines resolve the compiler's link-time signature companions, as in plan_build.aln. The leaf
;;; is Linux-only (glibc pread and errno); without the object the loader stays single-threaded.

;; One pread: fd, buffer, length, file offset. Lengths here stay far below 2^63.
(extern-leaf c-pread "pread" ((fd i64) (buf i64) (n i64) (off i64)) -> i64)
;; Address of the calling thread's errno cell. Renamed to __errno_location at link time (see above).
(extern-leaf c-errno-loc "errno_location" () -> i64)

;; View an address as u64 words.
(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
;; View an address as u32 words.
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))

;; Loads the u64 at a.
(def- ld64 ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))

;; Stores v as the u64 at a.
(def- st64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))

;; Loads the u32 at a. Errno values fit, and the caller treats the word as an errno number.
(def- ld32 ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (ptr-load-u32 p z))))

;; The calling thread's errno number.
(def- errno-now () -> i64
  (return (call-leaf ld32 (call-leaf c-errno-loc))))

;; ABI number: version 1 above "STLD" in ASCII. The loader refuses any other value.
(def st_load_leaf_abi () -> i64
  (return 0x153544C44))

;; Reads one slice described by the work item at arg (see above) and returns 0. Safe to run as a
;; pthread start routine: it touches only its item, the destination bytes, and its own errno cell.
(def st_slice_main ((arg i64)) -> i64
  (let ((fd i64 (call-leaf ld64 arg))
        (dst i64 (call-leaf ld64 (+ arg 8)))
        (base i64 (call-leaf ld64 (+ arg 16)))
        (lo i64 (call-leaf ld64 (+ arg 24)))
        (hi i64 (call-leaf ld64 (+ arg 32)))
        (cur i64 (call-leaf ld64 (+ arg 24)))
        (failed i64 0))
    (if (> lo hi)
      (progn
        (call-leaf st64 (+ arg 40) 0)
        (call-leaf st64 (+ arg 48) 0)
        (call-leaf st64 (+ arg 56) lo)
        (call-leaf st64 (+ arg 64) 22)
        (return 0))
      (set! failed 0))
    (while (and (= failed 0) (< cur hi))
      (let ((r i64 (call-leaf c-pread fd (+ dst cur) (- hi cur) (+ base cur))))
        (cond
          ((> r (- hi cur))
           (progn
             (call-leaf st64 (+ arg 40) 0)
             (call-leaf st64 (+ arg 48) (- cur lo))
             (call-leaf st64 (+ arg 56) cur)
             (call-leaf st64 (+ arg 64) 5)
             (set! failed 1)))
          ((> r 0) (set! cur (+ cur r)))
          ((= r 0)
           (progn
             (call-leaf st64 (+ arg 40) 0)
             (call-leaf st64 (+ arg 48) (- cur lo))
             (call-leaf st64 (+ arg 56) cur)
             (call-leaf st64 (+ arg 64) 0)
             (set! failed 1)))
          (t (let ((e i64 (call-leaf errno-now)))
               (if (= e 4)
                 (set! cur cur)
                 (progn
                   (call-leaf st64 (+ arg 40) 0)
                   (call-leaf st64 (+ arg 48) (- cur lo))
                   (call-leaf st64 (+ arg 56) cur)
                   (call-leaf st64 (+ arg 64) e)
                   (set! failed 1))))))))
    (if (= failed 0)
      (progn
        (call-leaf st64 (+ arg 40) 1)
        (call-leaf st64 (+ arg 48) (- hi lo))
        (call-leaf st64 (+ arg 56) hi)
        (call-leaf st64 (+ arg 64) 0))
      (set! failed 1))
    (return 0)))
