;;; tests/db_mobile/c_core_wb/wb_drain_close.als -- A real adm_db_close on a second thread, started at a chosen moment of a trap
;;; drain, for wb_drain_close_suite.aln. c_core_suite_store.aln sends the pthread_mutex_unlock of adm_core_bridge_s.aln to
;;; wb_race_unlock and the pthread_cond_wait of adm_core_api_s.aln to wb_race_wait, so a race begins exactly when the drain lets
;;; adm_mu go and the drain doesn't go on until the close is known to be waiting or finished.
;;;
;;; The first race starts once the drain has published a drained handle. The second one starts once it has claimed the handle,
;;; and it poisons that handle first, as an operation that had found it live would. A close that then went ahead would clear the
;;; slot the drain is about to read again and free the handle under it.

;; Words: 0 the handle, 1 the shell's adm_mu, 2 the handle's state, 3 its callback or live slot, 4 the thread, 5 whether armed,
;; 6 which race (1 drained, 2 poisoned), 7 whether the close reached adm_cv, 8 whether it returned, 9 the state after the poison,
;; 10 and 11 the live slot and the returned flag when the drain went on, 12 the poison's status, and 13 and 14 the state and the
;; live slot that the close was waiting on.
(static-buf race 128 :align 8)

(extern-c c-unlock ((m i64)) -> i32 "pthread_mutex_unlock")
(extern-c c-wait ((cv i64) (m i64)) -> i32 "pthread_cond_wait")
(extern-c c-create ((thread (ptr i64 mut)) (attr i64) (start (c-fn ((a i64)) -> i64)) (a i64)) -> i32 "pthread_create")
(extern-c c-thread-join ((thread i64) (out (ptr i64 mut))) -> i32 "pthread_join")
(extern-c c-yield () -> i32 "sched_yield")
(extern-c c-close-db ((h i64)) -> i32 "adm_db_close")
(extern-c c-poison ((h i64)) -> i32 "adm_s_poison_handle")

;; Word i of the race, and a store of v there. The threads meet only through these words, so both are atomic.
(def- r ((i i64)) -> i64 (return (atomic-load-acq-u64 race (* i 8))))
(def- put-word ((i i64) (v i64)) -> i64 (atomic-store-rel-u64! race (* i 8) v) (return 0))

;; View the word or 32-bit word at address a, which the caller knows to be live.
(def- at-word ((a i64)) -> (values (ptr i64 mut) i64) (return (values a 0)))
(def- at-u32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))

;; The 64-bit word at a, and the handle's state with acquire order.
(def- g64 ((a i64)) -> i64
  (let-mv ((p (ptr i64 mut)) (i i64)) (call-leaf at-word a) (return (ptr-load-i64 p i))))
(def- state-of () -> i64
  (let-mv ((p (ptr u32 mut)) (i i64)) (call-leaf at-u32 (call-leaf r 2)) (return (atomic-load-acq-u32 p i))))

;; The second thread. Its result is the status of the close.
(def- closer ((h i64)) -> i64
  (let ((rc i64 (c-close-db h)))
    (call-leaf put-word 8 1)
    (return rc)))

;; Watch handle h: mu is its shell's adm_mu, state its state word and slot its loss callback (race 1) or its live slot (race 2).
(def- arm ((h i64) (mu i64) (state i64) (slot i64) (kind i64)) -> i64
  (let ((i i64 0))
    (while (< i 15) (call-leaf put-word i 0) (set! i (+ i 1))))
  (call-leaf put-word 0 h) (call-leaf put-word 1 mu) (call-leaf put-word 2 state) (call-leaf put-word 3 slot)
  (call-leaf put-word 5 1) (call-leaf put-word 6 kind)
  (return 0))

;; Race 1: close the handle once the drain has published it.
(def wb_race_arm ((h i64) (mu i64) (state i64) (slot i64)) -> i64 (return (call-leaf arm h mu state slot 1)))

;; Race 2: poison the handle once the drain has claimed it, and then close it.
(def wb_race_arm_poison ((h i64) (mu i64) (state i64) (slot i64)) -> i64 (return (call-leaf arm h mu state slot 2)))

;; Word i of the race, for the suite's checks.
(def wb_race_word ((i i64)) -> i64 (return (call-leaf r i)))

;; Start the close; 1 when its thread is running.
(def- start-close () -> i64
  (local-buf thread 8)
  (if (!= (c-create thread 0 (leaf-addr closer) (call-leaf r 0)) 0) (return 0))
  (call-leaf put-word 4 (load-u64 thread 0))
  (return 1))

;; Yield until word i is set or the close has returned, and at most a bounded number of times.
(def- until ((i i64)) -> i64
  (let ((spins i64 0))
    (while (and (= (call-leaf r i) 0) (= (call-leaf r 8) 0) (< spins 100000000))
      (c-yield)
      (set! spins (+ spins 1))))
  (return 0))

;; pthread_cond_wait of the database operations. The close of race 2 records what it is waiting on before it really waits, which
;; is how the drain knows that the close got that far and no further.
(def wb_race_wait ((cv i64) (m i64)) -> i32
  (if (and (= (call-leaf r 6) 2) (= m (call-leaf r 1)) (= (call-leaf r 7) 0))
    (progn
      (call-leaf put-word 13 (call-leaf state-of))
      (call-leaf put-word 14 (call-leaf g64 (call-leaf r 3)))
      (call-leaf put-word 7 1)))
  (return (c-wait cv m)))

;; pthread_mutex_unlock of the mapping registry. Race 1 starts the close the first time that adm_mu goes with the handle drained,
;; and waits until that has cleared the callback, after which the close waits for the drain's report. Race 2 poisons the handle
;; the first time that adm_mu goes with it claimed, starts the close, and waits until the close is on adm_cv or has returned;
;; what the live slot and the returned flag hold at that moment is the verdict, because the drain hasn't retired anything yet.
(def wb_race_unlock ((m i64)) -> i32
  (let ((rc i32 (c-unlock m)))
    (if (or (= (call-leaf r 5) 0) (!= m (call-leaf r 1))) (return rc))
    (if (= (call-leaf r 6) 1)
      (progn
        (if (!= (call-leaf state-of) 3) (return rc))
        (call-leaf put-word 5 0)
        (if (= (call-leaf start-close) 0) (return rc))
        (let ((spins i64 0))
          (while (and (!= (call-leaf g64 (call-leaf r 3)) 0) (< spins 100000000))
            (c-yield)
            (set! spins (+ spins 1))))
        (return rc)))
    (if (!= (call-leaf state-of) 2) (return rc))
    (call-leaf put-word 5 0)
    (call-leaf put-word 12 (c-poison (call-leaf r 0)))
    (call-leaf put-word 9 (call-leaf state-of))
    (if (= (call-leaf start-close) 0) (return rc))
    (call-leaf until 7)
    (call-leaf put-word 10 (call-leaf g64 (call-leaf r 3)))
    (call-leaf put-word 11 (call-leaf r 8))
    (return rc)))

;; The status of the close, after it has ended, or -1000 when none was started.
(def wb_race_join () -> i64
  (local-buf out 8)
  (if (= (call-leaf r 4) 0) (return -1000))
  (put-u64! out 0 0)
  (if (!= (c-thread-join (call-leaf r 4) out) 0) (return -1000))
  (return (load-u64 out 0)))
