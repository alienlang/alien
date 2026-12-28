;;; tests/audio_rt/periodic_fault_s.als -- What the system faults planted in periodic_probe_driver.aln do, and every count of
;;; how a run copes with them. The C hooks that `c-fault-unit` in bridges/periodic_abi.aln renders only ask `adsp_lrt_before`
;;; whether to go on, make the real call, and report its result to `adsp_lrt_after`. An `op` is the call's place in the
;;; `hooks` table there: 0 pthread_create, 1 sem_init, 2 sem_destroy, 3 sem_wait, 4 sem_post, 5 getrusage, 6 malloc,
;;; 7 calloc, 8 realloc, 9 posix_memalign, 10 free.
;;; Compiled with `--alien-s --allow-static-mut --allow-tls -O2 --verify-ir`.

;; The counts that `adsp_lrt_count` reads, 8 bytes each: 0 threads started, 1 semaphores live, 2 uses of a semaphore that
;; isn't live, 3 blocks allocated and not freed, 4 interrupted waits, 5 frees during a held post, 6 frees, 7 posts. The
;; timed periods lie between two `getrusage(RUSAGE_THREAD)` calls: 8 how often they ended, 9 the audio thread's wrapped
;; allocator calls in them, 10 the bytes its Alien heap handed out. Memory from a direct `mmap` is in neither. Then 11
;; thread starts refused although the push they waited for never came, and 12 waits begun.
(static-buf counts 104)

;; The planted fault, the calls until it strikes, and the address of the push count that a refused start waits for.
(static-i64 fault 0 :atomic)
(static-i64 left 0 :atomic)
(static-i64 seen 0 :atomic)

;; The two live semaphores, the one being waited for with the thread that waits, the posts being held, and the thread
;; that a held post wants interrupted.
(static-i64 live0 0 :atomic)
(static-i64 live1 0 :atomic)
(static-i64 waiting 0 :atomic)
(static-i64 waiter 0 :atomic)
(static-i64 held 0 :atomic)
(static-i64 target 0 :atomic)

;; Per thread: 1 inside the timed periods, the heap bytes when they began, and the interrupted waits when a held post first
;; saw its waiter, or -1.
(static-i64 timed 0 :tls)
(static-i64 heap_from 0 :tls)
(static-i64 hold_from 0 :tls)

;; Add `n` to count `i`.
(def- bump ((i i64) (n i64)) -> i64
  (return (atomic-xadd-u64! counts (* i 8) n)))

;; Read count `i`.
(def adsp_lrt_count ((i i64)) -> i64
  (return (atomic-load-acq-u64 counts (* i 8))))

;; Clear the counts and plant one fault, or none for kind 0:
;; - 1 refuses the `nth` thread start with EAGAIN. When `push_count` isn't 0, it first waits until the word there is nonzero.
;; - 2 refuses the `nth` `sem_init` with ENOSPC.
;; - 3 holds each `sem_post` until the `sem_wait` on the same semaphore has returned EINTR 3 times.
;; - 4 fails every `sem_wait` with EINVAL.
;; Under 1, 3 and 4 `free` only counts. So when a planted bug makes a run end before its threads do, they keep valid
;; memory and the probe can report the bug instead of crashing on it.
(def adsp_lrt_fault ((kind i64) (nth i64) (push_count i64)) -> i64
  (let ((i i64 0))
    (while (< i 13)
      (atomic-store-rel-u64! counts (* i 8) 0)
      (set! i (+ i 1))))
  (static-atomic-store! live0 0)
  (static-atomic-store! live1 0)
  (static-atomic-store! waiting 0)
  (static-atomic-store! target 0)
  (static-atomic-store! seen push_count)
  (static-atomic-store! left nth)
  (static-atomic-store! fault kind)
  (return 0))

;; Do nothing for SIGUSR1, so that all it does is interrupt a wait. `signal` gets the C fixture's `adsp_lrt_signal`, which
;; calls this and has the `void (int)` type of a handler.
(def adsp_lrt_on_signal ((sig i64)) -> i64
  (return 0))

;; Take the thread to interrupt now, or 0. Returns -1 once both threads of a run have posted.
(def adsp_lrt_target () -> i64
  (if (>= (call-leaf adsp_lrt_count 7) 2) (return -1))
  (return (static-atomic-xchg! target 0)))

;; Return 1 when this is the call that fault `kind` has to refuse.
(def- strikes ((kind i64)) -> i64
  (let ((on i64 (static-atomic-load fault)) (n i64 (static-atomic-load left)))
    (if (or (!= on kind) (<= n 0)) (return 0))
    (return (if (= (static-atomic-xadd! left -1) 1) 1 0))))

;; Turn the address of a push count back into a pointer.
(def- count-at ((addr i64)) -> (values (ptr u32) i64)
  (return (values addr 0)))

;; Return 1 when the push that a refused start waits for has begun, or when there is none to wait for.
(def- push-begun () -> i64
  (let ((addr i64 (static-atomic-load seen)))
    (if (= addr 0) (return 1))
    (let-mv ((p (ptr u32)) (_ i64)) (call-leaf count-at addr)
      (return (if (= (atomic-load-acq-u32 p 0) 0) 0 1)))))

;; Let a thread start, or refuse it. After 10,000 turns of at least 100 us each, refuse it without the push and count
;; that, so a producer that never pushes can't hold up the run for more than a second or two.
(def- before-start ((turn i64)) -> i64
  (if (and (= turn 0) (= (call-leaf strikes 1) 0))
    (let ((_ i64 (call-leaf bump 0 1))) (return 0)))
  (if (= (call-leaf push-begun) 1) (return 11))
  (if (< turn 10000) (return -1))
  (let ((_ i64 (call-leaf bump 11 1))) (return 11)))

;; Return 1 when `sem` is live, else count a stray use and return 0.
(def- check-live ((sem i64)) -> i64
  (let ((s0 i64 (static-atomic-load live0)) (s1 i64 (static-atomic-load live1)))
    (if (or (= sem s0) (= sem s1)) (return 1))
    (let ((_ i64 (call-leaf bump 2 1))) (return 0))))

;; Refuse a `sem_init`, or note that its semaphore is live.
(def- before-init ((sem i64)) -> i64
  (if (= (call-leaf strikes 2) 1) (return 28))
  (if (!= (static-atomic-cas! live0 0 sem) 0) (static-atomic-store! live1 sem))
  (let ((_ i64 (call-leaf bump 1 1))) (return 0)))

;; Note that a semaphore is gone, or refuse to destroy one that isn't live.
(def- before-destroy ((sem i64)) -> i64
  (if (= (call-leaf check-live sem) 0) (return 22))
  (if (!= (static-atomic-cas! live0 sem 0) sem) (static-atomic-store! live1 0))
  (let ((_ i64 (call-leaf bump 1 -1))) (return 0)))

;; Note who waits for what, or fail the wait.
(def- before-wait ((sem i64) (self i64)) -> i64
  (let ((_ i64 (call-leaf check-live sem)) (_n i64 (call-leaf bump 12 1)))
    (if (= (static-atomic-load fault) 4) (return 22))
    (static-atomic-store! waiter self)
    (static-atomic-store! waiting sem)
    (return 0)))

;; Hold a post under fault 3 until its waiter has been interrupted 3 times, a block is freed, or 20,000 turns are over.
;; Each turn that finds the waiter in its wait asks for one more signal.
(def- before-post ((sem i64) (turn i64)) -> i64
  (if (= (static-atomic-load fault) 3)
    (let ((eintrs i64 (call-leaf adsp_lrt_count 4)))
      (if (= turn 0)
        (let ((_ i64 (static-atomic-xadd! held 1))) (static-set! hold_from -1)))
      (if (= (static-atomic-load waiting) sem)
        (progn
          (if (< (static-get hold_from) 0) (static-set! hold_from eintrs))
          (static-atomic-store! target (static-atomic-load waiter))))
      (if (and (< turn 20000) (= (call-leaf adsp_lrt_count 5) 0)
               (or (< (static-get hold_from) 0) (< (- eintrs (static-get hold_from)) 3)))
        (return -1))
      (static-atomic-store! target 0)
      (let ((_ i64 (static-atomic-xadd! held -1))) (static-set! hold_from -1))))
  (let ((_ i64 (call-leaf check-live sem)) (_n i64 (call-leaf bump 7 1))) (return 0)))

;; Begin or end the timed periods at a `getrusage` whose heap byte count is `heap`, which is -1 for another `who`.
(def- before-usage ((heap i64)) -> i64
  (if (>= heap 0)
    (if (= (static-get timed) 1)
      (let ((_ i64 (call-leaf bump 10 (- heap (static-get heap_from)))) (_n i64 (call-leaf bump 8 1)))
        (static-set! timed 0))
      (progn (static-set! heap_from heap) (static-set! timed 1))))
  (return 0))

;; Take a block back before `realloc` hands out its replacement.
(def- before-realloc ((p i64)) -> i64
  (let ((_ i64 (call-leaf bump 3 (if (= p 0) 0 -1)))) (return 0)))

;; Count a `free`, and return 1 when the block must stay.
(def- before-free ((p i64)) -> i64
  (if (= p 0) (return 1))
  (let ((_ i64 (call-leaf bump 9 (static-get timed))) (_n i64 (call-leaf bump 6 1))
        (_h i64 (call-leaf bump 5 (if (> (static-atomic-load held) 0) 1 0))) (kind i64 (static-atomic-load fault)))
    (if (and (!= kind 0) (!= kind 2)) (return 1))
    (let ((_b i64 (call-leaf bump 3 -1))) (return 0))))

;; Decide call `op` on object `obj` by thread `self`. 0 lets it through, -1 asks again after a short sleep with the next
;; `turn`, and a positive result refuses it with that errno, or skips a `free`.
(def adsp_lrt_before ((op i64) (obj i64) (self i64) (turn i64)) -> i64
  (return (cond ((= op 0) (call-leaf before-start turn))
                ((= op 1) (call-leaf before-init obj))
                ((= op 2) (call-leaf before-destroy obj))
                ((= op 3) (call-leaf before-wait obj self))
                ((= op 4) (call-leaf before-post obj turn))
                ((= op 5) (call-leaf before-usage obj))
                ((= op 8) (call-leaf before-realloc obj))
                ((= op 10) (call-leaf before-free obj))
                (t 0))))

;; Take the result `rc` of call `op`, or the errno it was refused with, and return what its caller gets. `err` is `errno`.
(def adsp_lrt_after ((op i64) (rc i64) (err i64)) -> i64
  (if (and (>= op 6) (<= op 9))
    (let ((got i64 (if (= op 9) (if (= rc 0) 1 0) (if (= rc 0) 0 1)))
          (_ i64 (call-leaf bump 9 (static-get timed))))
      (if (= got 1) (let ((_b i64 (call-leaf bump 3 1))) (return rc)))))
  (if (= op 3)
    (progn
      (static-atomic-store! waiting 0)
      (if (and (= rc -1) (= err 4)) (let ((_ i64 (call-leaf bump 4 1))) (return -1)))))
  (return (if (and (>= op 1) (<= op 4) (> rc 0)) -1 rc)))
