;;; tests/ml/ffi/cuda_leaves/pure_drivers/etbe_state.als -- State of the ETBE driver, which all its modules share.

;; A kernel of the module, which is also its handle: name, parameter sizes from its PTX declaration, and whether an unmodified
;; request launched it.
(struct-layout Kernel (name (array u8 64)) (n i64) (size (array u64 24)) (used i64))

(struct-layout G
  ;; The words of a request, 160 bytes each, their addresses, and how many there are. A page of its own, so that no address in the
  ;; request depends on the driver.
  (tok (array u8 64000) :align 4096) (toks (array u64 400)) (nt i64)
  (ns i64) (next i64)                            ; tensors of the case, and the requests still to come
  (line (array u8 8192))                         ; the request being split
  ;; Trace digest, digest of errno and FP flags, and the text of a traced case.
  (h i64) (fh i64) (quiet i64) (print i64) (out (array u8 65536)) (out_n i64)
  (word (array u8 128))                          ; a literal on its way into the trace
  ;; Driver calls of the request thread are numbered. One can fail, and one lookup can succeed without a module or kernel.
  (calls i64) (fail i64) (null_at i64) (nalloc i64) (nev i64) (nst i64)
  (main_thread i64) (clock_key i64) (oom i64) (allocs i64)
  (wfail i64)                                    ; failure of the snapshot writer: 1 its event, 2 the write, 3 fsync, 4 close
  (fns (array u64 64)) (nfn i64)
  (plain i64)                                    ; 1 while the request is unmodified
  (ptx i64) (st i64) (groups i64)                ; the module image, the runtime state and its process groups
  (rng i64) (sweep i64)
  (path (array u8 160)) (cases i64) (ncase i64) (case_at (array u64 128))
  ;; The checks: four pages that end at an unreadable one, their size, and a call frame.
  (pg i64) (room i64) (map (array u64 4)) (frame (array u8 1152) :align 64)
  (file (array u8 1048576)))

;; 1 on the thread that runs the requests.
(def- on_main () -> i64
  (return (if (= (call-leaf c_pthread_self) (call-leaf gget (offsetof G main_thread))) 1 0)))
;; 1 when the trace takes in what happens now.
(def- logging () -> i64
  (if (!= (call-leaf gget (offsetof G quiet)) 0) (return 0))
  (return (call-leaf on_main)))
