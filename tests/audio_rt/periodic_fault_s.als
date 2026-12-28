;;; tests/audio_rt/periodic_fault_s.als -- What the system faults planted in periodic_probe_driver.aln do, and every count of
;;; how a run copes with them. The linker sends every libc call in `hooks` of bridges/periodic_abi.aln to its hook at the end
;;; of this file. A hook only asks `adsp_lrt_before` whether to go on, makes the real call, and reports its result to
;;; `adsp_lrt_after`. An `op` is the call's place in that list: 0 pthread_create, 1 sem_init, 2 sem_destroy, 3 sem_wait,
;;; 4 sem_post, 5 getrusage, 6 malloc, 7 calloc, 8 realloc, 9 posix_memalign, 10 free.
;;; Compiled with `--alien-s --allow-static-mut --allow-tls -O2 --verify-ir` and the `--allow-extern-leaf` of `hook-externs`.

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

;; Do nothing for SIGUSR1, so that all it does is interrupt a wait. A handler's caller ignores the register that holds the
;; result, so this can stand in for a `void (int)` function.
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

;; The real functions, which `hook-asm` in bridges/periodic_abi.aln gives names that Alien-S accepts.
(extern-leaf adsp_real_pthread_create ((thread i64) (attr i64) (start i64) (arg i64)) -> i64)
(extern-leaf adsp_real_sem_init ((sem i64) (shared i64) (value i64)) -> i64)
(extern-leaf adsp_real_sem_destroy ((sem i64)) -> i64)
(extern-leaf adsp_real_sem_wait ((sem i64)) -> i64)
(extern-leaf adsp_real_sem_post ((sem i64)) -> i64)
(extern-leaf adsp_real_getrusage ((who i64) (usage i64)) -> i64)
(extern-leaf adsp_real_malloc ((n i64)) -> i64)
(extern-leaf adsp_real_calloc ((n i64) (size i64)) -> i64)
(extern-leaf adsp_real_realloc ((p i64) (n i64)) -> i64)
(extern-leaf adsp_real_posix_memalign ((out i64) (align i64) (n i64)) -> i64)
(extern-leaf adsp_real_free ((p i64)) -> i64)

;; The address of `errno`, the word at an offset in Alien's thread context, and two libc functions without a hook.
(extern-leaf adsp_real_errno () -> i64)
(extern-leaf adsp_real_context ((off i64)) -> i64)
(extern-leaf pthread_self () -> i64)
(extern-leaf usleep ((us i64)) -> i64)

;; Turn the address of an `int` into a pointer.
(def- int-at ((addr i64)) -> (values (ptr u32 mut) i64)
  (return (values addr 0)))

;; Read `errno`.
(def- errno () -> i64
  (let-mv ((p (ptr u32 mut)) (_ i64)) (call-leaf int-at (call-leaf adsp_real_errno))
    (return (ptr-load-u32 p 0))))

;; Set `errno`.
(def- set-errno ((err i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (_ i64)) (call-leaf int-at (call-leaf adsp_real_errno))
    (ptr-put-u32! p 0 err)
    (return 0)))

;; Widen a C `int` result, whose upper half is undefined.
(def- int-result ((rc i64)) -> i64
  (return (sar (shl rc 32) 32)))

;; Ask `adsp_lrt_before` until it decides, sleeping 100 us between turns. Returns its answer, with `errno` set to a refusal.
(def- refused ((op i64) (obj i64)) -> i64
  (let ((self i64 (call-leaf pthread_self)) (turn i64 0) (no i64 -1))
    (while (< no 0)
      (if (> turn 0) (call-leaf usleep 100))
      (set! no (call-leaf adsp_lrt_before op obj self turn))
      (set! turn (+ turn 1)))
    (if (> no 1) (call-leaf set-errno no))
    (return no)))

;; Settle the result `rc` of call `op`.
(def- settle ((op i64) (rc i64)) -> i64
  (return (call-leaf adsp_lrt_after op rc (call-leaf errno))))

;; Hook `pthread_create`.
(def adsp_lrt_pthread_create ((thread i64) (attr i64) (start i64) (arg i64)) -> i64
  (let ((no i64 (call-leaf refused 0 0)))
    (if (= no 0) (set! no (call-leaf int-result (call-leaf adsp_real_pthread_create thread attr start arg))))
    (return (call-leaf settle 0 no))))

;; Hook `sem_init`.
(def adsp_lrt_sem_init ((sem i64) (shared i64) (value i64)) -> i64
  (let ((no i64 (call-leaf refused 1 sem)))
    (if (= no 0) (set! no (call-leaf int-result (call-leaf adsp_real_sem_init sem shared value))))
    (return (call-leaf settle 1 no))))

;; Hook `sem_destroy`.
(def adsp_lrt_sem_destroy ((sem i64)) -> i64
  (let ((no i64 (call-leaf refused 2 sem)))
    (if (= no 0) (set! no (call-leaf int-result (call-leaf adsp_real_sem_destroy sem))))
    (return (call-leaf settle 2 no))))

;; Hook `sem_wait`.
(def adsp_lrt_sem_wait ((sem i64)) -> i64
  (let ((no i64 (call-leaf refused 3 sem)))
    (if (= no 0) (set! no (call-leaf int-result (call-leaf adsp_real_sem_wait sem))))
    (return (call-leaf settle 3 no))))

;; Hook `sem_post`.
(def adsp_lrt_sem_post ((sem i64)) -> i64
  (let ((no i64 (call-leaf refused 4 sem)))
    (if (= no 0) (set! no (call-leaf int-result (call-leaf adsp_real_sem_post sem))))
    (return (call-leaf settle 4 no))))

;; The bytes that this thread's Alien heap has handed out: `gc-bytes-alloc`, plus `ffi-saved-hp` less `nursery-start`
;; (docs/air.md, Appendix B).
(def- heap-bytes () -> i64
  (return (- (+ (call-leaf adsp_real_context 160) (call-leaf adsp_real_context 70016)) (call-leaf adsp_real_context 16))))

;; Hook `getrusage`. RUSAGE_THREAD is 1.
(def adsp_lrt_getrusage ((who i64) (usage i64)) -> i64
  (let ((heap i64 -1))
    (if (= (bit-and who 0xFFFFFFFF) 1) (set! heap (call-leaf heap-bytes)))
    (let ((no i64 (call-leaf refused 5 heap)))
      (if (= no 0) (set! no (call-leaf int-result (call-leaf adsp_real_getrusage who usage))))
      (return (call-leaf settle 5 no)))))

;; Hook `malloc`. No fault refuses an allocator call.
(def adsp_lrt_malloc ((n i64)) -> i64
  (let ((_ i64 (call-leaf refused 6 0)))
    (return (call-leaf settle 6 (call-leaf adsp_real_malloc n)))))

;; Hook `calloc`.
(def adsp_lrt_calloc ((n i64) (size i64)) -> i64
  (let ((_ i64 (call-leaf refused 7 0)))
    (return (call-leaf settle 7 (call-leaf adsp_real_calloc n size)))))

;; Hook `realloc`.
(def adsp_lrt_realloc ((p i64) (n i64)) -> i64
  (let ((_ i64 (call-leaf refused 8 p)))
    (return (call-leaf settle 8 (call-leaf adsp_real_realloc p n)))))

;; Hook `posix_memalign`.
(def adsp_lrt_posix_memalign ((out i64) (align i64) (n i64)) -> i64
  (let ((_ i64 (call-leaf refused 9 0)))
    (return (call-leaf settle 9 (call-leaf int-result (call-leaf adsp_real_posix_memalign out align n))))))

;; Hook `free`, which keeps the block when `adsp_lrt_before` says so.
(def adsp_lrt_free ((p i64)) -> i64
  (if (= (call-leaf refused 10 p) 0) (call-leaf adsp_real_free p))
  (return 0))
