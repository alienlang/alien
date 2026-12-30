;;; tests/touch/ios_host/part_d_leaves.als -- What part_d_probe.aln needs from the host's records. Joined after the host's files.
;;;
;;; The x_ functions take a controller, never a record of the host, so that the same probe can also run over the Objective-C host with
;;; other bodies for them. That is how part_d_trace.txt was recorded.

(def- x-node-of ((c i64) (id i64)) -> (ptr Node mut)
  (let ((s (ptr Host mut) (call-leaf state-of c))) (if (ptr-null? s) (return (null-ptr (ptr Node mut)))) (return (call-leaf find-node s id))))
;; Registers a node with a view, and gives the address of the node.
(def x_node ((c i64) (id i64) (kind i64) (view i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of c)))
    (if (ptr-null? s) (return 0))
    (if (!= (call-leaf registry-reserve s) 0) (return 0))
    (let ((n (ptr Node mut) (call-leaf node-new s id kind view)))
      (if (ptr-null? n) (return 0))
      (call-leaf registry-add s (ptr-addr n))
      (call-leaf mark-view s view id)
      (l_prop_state (ptr-field Node props_mask n) 1 0 0)
      (l_list_state (ptr-field Node list_parked n) 0 0 0 0 0)
      (return (ptr-addr n)))))
(def x_drop ((c i64) (id i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of c))) (if (ptr-null? s) (return -1)) (return (call-leaf registry-erase s id))))
(def x_handler ((c i64) (id i64) (event i64) (handler0 i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf x-node-of c id))) (if (ptr-null? n) (return -1)) (return (call-leaf put-handler n event handler0))))
(def x_prop ((c i64) (id i64) (p i64) (x i64)) -> i64 (return (l_prop_state (ptr-field Node props_mask (call-leaf x-node-of c id)) 0 p x)))
;; Field i: 0 to 8 the list state, 9 the local text revision, 10 moving, 11 chrome bits, 12 the bits of the pinch start.
(def x_get ((c i64) (id i64) (i i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf x-node-of c id)))
    (if (ptr-null? n) (return -99))
    (return (cond ((= i 9) (field-get Node text_local n)) ((= i 10) (field-get Node moving n)) ((= i 11) (field-get Node chrome_bits n))
                  ((= i 12) (field-get Node pinch_start n)) (t (ptr-load-i64 (ptr-field Node list_parked n) i))))))
(def x_put ((c i64) (id i64) (i i64) (x i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf x-node-of c id)))
    (if (ptr-null? n) (return -1))
    (cond ((= i 9) (field-put! Node text_local n x)) ((= i 10) (field-put! Node moving n x)) ((= i 11) (field-put! Node chrome_bits n x))
          (t (ptr-put-i64! (ptr-field Node list_parked n) i x)))
    (return 0)))
(def- x-put-slot ((n (ptr Node mut)) (i i64) (g i64)) -> i64
  (if (ptr-null? n) (return -1))
  (field-at-put! Node recognizers n i (c_retain g)) (return 0))
(def x_slot ((c i64) (id i64) (i i64) (g i64)) -> i64 (return (call-leaf x-put-slot (call-leaf x-node-of c id) i g)))
(def x_refresh ((c i64) (id i64) (o i64)) -> i64 (c_store (ptr-field Node refresh (call-leaf x-node-of c id)) o) (return 0))
(def x_committed ((c i64) (id i64)) -> i64 (return (field-get Node committed_text (call-leaf x-node-of c id))))
(def x_commit ((c i64) (id i64) (o i64)) -> i64 (c_store (ptr-field Node committed_text (call-leaf x-node-of c id)) o) (return 0))
(def x_suppress ((c i64) (x i64)) -> i64 (field-put! Host suppressed (call-leaf state-of c) x) (return 0))
;; Field i of a controller: 0 scroll epoch, 1 sequence, 2 clamped y, 3 undelivered batches, 4 display scale.
(def x_state ((c i64) (i i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of c)))
    (if (ptr-null? s) (return -99))
    (return (cond ((= i 0) (field-get Host scroll_epoch s)) ((= i 1) (field-get Host scroll_seq s)) ((= i 2) (field-get Host scroll_y s))
                  ((= i 3) (field-get Host effect_batches s)) (t (field-get Host scale_q4 s))))))
(def x_scroll_seq ((c i64) (epoch i64) (seq i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of c))) (field-put! Host scroll_epoch s epoch) (field-put! Host scroll_seq s seq) (return 0)))
;; The operations as the engine calls them.
(def x_window ((c i64) (id i64) (window i64)) -> i64 (return (call-leaf op-window (call-leaf state-of c) id window)))
(def x_scroll_to ((c i64) (id i64) (y i64) (jump i64) (incarnation i64)) -> i64
  (return (call-leaf op-scroll (call-leaf state-of c) id y jump incarnation 0)))
;; out gets the two results.
(def x_measure ((c i64) (size i64) (max_w i64) (lines i64) (utf8 i64) (n i64) (out i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of c)))
    (return (call-fn-ptr (field-get XMeasure f (call-leaf to-x-measure (+ (field-get Host ops_calls s) (offsetof Ops measure)))) s 0 400 size max_w lines utf8 n
              out (+ out 4)))))
(struct-layout XMeasure (f (c-fn ((s (ptr Host mut)) (font_id i64) (weight i64) (size i64) (max_w i64) (lines i64) (utf8 i64) (n i64) (w i64) (h i64)) -> i64)))
(def- to-x-measure ((p c-ptr)) -> (ptr XMeasure) (return (ptr-cast p (ptr XMeasure))))

;; ---- The functions that a debug shell passes ----

(extern-c xe_load ((h i64) (p i64) (n i64)) -> i32 "am_ios_host_load_bytecode")
(extern-c xe_diff ((h i64) (p i64) (n i64) (viewport i64) (vn i64)) -> i32 "am_ios_host_hot_reload_diff")
(extern-c xe_live ((h i64) (p i64) (n i64) (flags u32) (report i64)) -> i32 "am_ios_host_hot_reload_live")
(extern-c xe_delta ((base i64) (bn i64) (delta i64) (dn i64) (out i64) (cap i64) (out_n i64)) -> i32 "am_bc_apply_delta_unverified")
(extern-c xe_tape_start ((h i64)) -> i32 "am_ios_host_tape_start")
(extern-c xe_tape_stop ((h i64)) -> i32 "am_ios_host_tape_stop")
(extern-c xe_tape_count ((h i64)) -> u32 "am_ios_host_tape_count")
(extern-c xe_replay ((h i64) (p i64) (n i64) (flags u32) (report i64)) -> i32 "am_ios_host_tape_replay_reload")
(def- x-load ((h i64) (p i64) (n i64)) -> i64 (return (xe_load h p n)))
(def- x-diff ((h i64) (p i64) (n i64) (viewport i64) (vn i64)) -> i64 (return (xe_diff h p n viewport vn)))
(def- x-live ((h i64) (p i64) (n i64) (flags i64) (report i64)) -> i64 (return (xe_live h p n (bit-and flags 4294967295) report)))
(def- x-delta ((base i64) (bn i64) (delta i64) (dn i64) (out i64) (cap i64) (out_n i64)) -> i64 (return (xe_delta base bn delta dn out cap out_n)))
(def- x-tape-start ((h i64)) -> i64 (return (xe_tape_start h)))
(def- x-tape-stop ((h i64)) -> i64 (return (xe_tape_stop h)))
(def- x-tape-count ((h i64)) -> i64 (return (xe_tape_count h)))
(def- x-replay ((h i64) (p i64) (n i64) (flags i64) (report i64)) -> i64 (return (xe_replay h p n (bit-and flags 4294967295) report)))
(struct-layout XOptional
  (load_m (c-fn ((h i64) (p i64) (n i64)) -> i64)) (diff_m (c-fn ((h i64) (p i64) (n i64) (viewport i64) (vn i64)) -> i64))
  (live_m (c-fn ((h i64) (p i64) (n i64) (flags i64) (report i64)) -> i64))
  (delta_m (c-fn ((base i64) (bn i64) (delta i64) (dn i64) (out i64) (cap i64) (out_n i64)) -> i64))
  (start_m (c-fn ((h i64)) -> i64)) (stop_m (c-fn ((h i64)) -> i64)) (count_m (c-fn ((h i64)) -> i64))
  (replay_m (c-fn ((h i64) (p i64) (n i64) (flags i64) (report i64)) -> i64)) (dev_m (c-fn ((m i64) (variable i64)) -> i64)))
(extern-c xe_dev ((m i64) (variable i64)) -> i64 "am_uikit_host_dev")
(def- x-dev ((m i64) (variable i64)) -> i64 (return (xe_dev m variable)))
(def- to-x-optional ((p c-ptr)) -> (ptr XOptional mut) (return (ptr-cast p (ptr XOptional mut))))
(def x_optional () -> i64
  (let* ((p i64 (c_calloc 1 (sizeof XOptional))) (o (ptr XOptional mut) (call-leaf to-x-optional p)))
    (if (= p 0) (return 0))
    (field-put! XOptional load_m o (leaf-addr x-load)) (field-put! XOptional diff_m o (leaf-addr x-diff))
    (field-put! XOptional live_m o (leaf-addr x-live)) (field-put! XOptional delta_m o (leaf-addr x-delta))
    (field-put! XOptional start_m o (leaf-addr x-tape-start)) (field-put! XOptional stop_m o (leaf-addr x-tape-stop))
    (field-put! XOptional count_m o (leaf-addr x-tape-count)) (field-put! XOptional replay_m o (leaf-addr x-replay))
    (field-put! XOptional dev_m o (leaf-addr x-dev))
    (return p)))
;; The class of a stack block, for blocks that the probe makes.
(def x_stack_block () -> i64 (return (field-get Host stack_block (call-leaf table))))
(def x_keyboard_key () -> i64 (return (field-get Host keyboard_end_key (call-leaf table))))
;; The scroll path on either side of the SDK/runtime availability gate.
(def x_scroll_api ((c i64) (api i64)) -> i64
  (field-put! Host scroll_api (call-leaf state-of c) api)
  (return 0))
;; Gives a controller a cache of measured texts while host_font_cache is a stub, which makes none.
(def x_cache ((c i64) (cache i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of c)))
    (if (= (field-get Host size_cache s) 0) (c_store (ptr-field Host size_cache s) cache))
    (return 0)))

;; The double is single-threaded, so the pthreads exercise the actual receipt claim leaf without calling into hosted Alien.
(extern-c x_pthread_create ((out i64) (attr i64) (work (c-fn ((x c-ptr)) -> i64)) (ctx i64)) -> i32 "pthread_create")
(extern-c x_pthread_join ((worker i64) (result i64)) -> i32 "pthread_join")
(extern-c x_sched_yield () -> i32 "sched_yield")
(struct-layout ClaimRace (phase u64) (claim u64) (arrived u64) (wins u64) (ready u64) (worker_a i64) (worker_b i64) (slot u64) (hold u64) (held u64))
(def- to-claim-race ((p c-ptr)) -> (ptr ClaimRace mut) (return (ptr-cast p (ptr ClaimRace mut))))
(struct-layout RaceCall (work (c-fn ((x c-ptr)) -> i64)))
;; The race that runs now, or 0. test_ios_host.aln puts a call to x-claim-overlap into the copy of getter-take that it compiles, just after the load
;; of the slot and its test for 0. The shipped file has no such call, and here it does nothing outside the last rounds of the race below.
(static-i64 x-race-state 0)
;; Holds the first worker to have read the invocation until the second has read it too, in the rounds that ask for it.
;; Taking an invocation is a load and then a compare-and-swap a few instructions later. Only a second worker that reads the slot between the two
;; can tell that from a load and a plain store of 0, and a busy machine may never give the workers CPUs close enough together for that: the first
;; one to run finishes the round before the second starts, in every round, as it must when the two share one CPU and take turns at sched_yield.
;; Holding the first one at this point is a delay the scheduler could have chosen itself, and it changes no word of the host, so the leaf still
;; has to make exactly one of them the winner once both have read the same invocation.
(def- x-claim-overlap () -> i64
  (let ((p i64 (static-get x-race-state)))
    (if (= p 0) (return 0))
    (let* ((r (ptr ClaimRace mut) (call-leaf to-claim-race p)) (held (ptr u64 mut) (ptr-field ClaimRace held r))
           (hold (ptr u64 mut) (ptr-field ClaimRace hold r)) (seen i64 0))
      (if (= (atomic-load-acq-u64 hold 0) 0) (return 0))
      (set! seen (atomic-xadd-u64! held 0 1))
      (while (!= (atomic-load-acq-u64 held 0) 2) (x_sched_yield))
      (return 0))))
;; Two workers wait at each numbered round, then race for the same word, and for the invocation in a slot of the process table. The first counts
;; as 1 and the second as 1,024. The first 16,384 rounds run as the scheduler leaves them. In the last 256 the race holds the taking of the
;; invocation open, see x-claim-overlap, so that the workers overlap however few CPUs they get.
(def- x-claim-worker ((at0 c-ptr)) -> i64
  (let* ((r (ptr ClaimRace mut) (ptr-cast at0 (ptr ClaimRace mut))) (i i64 1) (phase i64 0)
         (ready (ptr u64 mut) (ptr-field ClaimRace ready r)) (phase-word (ptr u64 mut) (ptr-field ClaimRace phase r))
         (wins (ptr u64 mut) (ptr-field ClaimRace wins r)) (arrived (ptr u64 mut) (ptr-field ClaimRace arrived r)))
    (while (<= i 16640)
      (set! phase (atomic-xadd-u64! ready 0 1))
      (set! phase (atomic-load-acq-u64 phase-word 0))
      (while (< phase i)
        (x_sched_yield)
        (set! phase (atomic-load-acq-u64 phase-word 0)))
      (if (= phase 16641) (return 0))
      (if (= (call-leaf effect-claim-flag (ptr-field ClaimRace claim r)) 1)
        (set! phase (atomic-xadd-u64! wins 0 1)))
      (if (!= (call-leaf getter-take (ptr-field ClaimRace slot r)) 0)
        (set! phase (atomic-xadd-u64! wins 0 1024)))
      (set! phase (atomic-xadd-u64! arrived 0 1))
      (set! i (+ i 1)))
    (return 0)))
;; C entry from the test runner. Returns the number of rounds with other than one winner of each, or in which a held round did not hold both
;; workers, or -7 if no threads.
(def x_claim_race () -> i64
  (let ((p i64 (c_calloc 1 (sizeof ClaimRace))))
    (if (= p 0) (return -7))
    (static-set! x-race-state p)
    (let ((rc i64 (call-leaf x-start-race p)))
      (static-set! x-race-state 0)
      (c_free p)
      (return rc))))
(def- x-start-race ((p i64)) -> i64
  (alloca-fixed cb RaceCall
    (field-put! RaceCall work cb (leaf-addr x-claim-worker))
    (let* ((work (c-fn ((x c-ptr)) -> i64) (field-get RaceCall work cb)) (r (ptr ClaimRace mut) (call-leaf to-claim-race p))
           (bad i64 0) (i i64 1) (ready (ptr u64 mut) (ptr-field ClaimRace ready r))
           (phase (ptr u64 mut) (ptr-field ClaimRace phase r)) (claim (ptr u64 mut) (ptr-field ClaimRace claim r)) (place (ptr u64 mut) (ptr-field ClaimRace slot r))
           (wins (ptr u64 mut) (ptr-field ClaimRace wins r)) (arrived (ptr u64 mut) (ptr-field ClaimRace arrived r))
           (hold (ptr u64 mut) (ptr-field ClaimRace hold r)) (held (ptr u64 mut) (ptr-field ClaimRace held r)))
      (if (!= (x_pthread_create (+ p (offsetof ClaimRace worker_a)) 0 work p) 0) (return -7))
      (if (!= (x_pthread_create (+ p (offsetof ClaimRace worker_b)) 0 work p) 0)
        (progn
          (atomic-store-rel-u64! phase 0 16641)
          (x_pthread_join (field-get ClaimRace worker_a r) 0)
          (return -7)))
      (while (<= i 16640)
        (while (!= (atomic-load-acq-u64 ready 0) 2) (x_sched_yield))
        (atomic-store-rel-u64! ready 0 0)
        (atomic-store-rel-u64! claim 0 0)
        (atomic-store-rel-u64! place 0 5)
        (atomic-store-rel-u64! arrived 0 0)
        (atomic-store-rel-u64! wins 0 0)
        ;; Both workers are out of the round before once both are ready, so its hold can go now. The phase goes last.
        (atomic-store-rel-u64! held 0 0)
        (atomic-store-rel-u64! hold 0 (if (> i 16384) 1 0))
        (atomic-store-rel-u64! phase 0 i)
        (while (!= (atomic-load-acq-u64 arrived 0) 2) (x_sched_yield))
        ;; A held round has to have held both workers. Without that, a copy of the host that lost the call into x-claim-overlap would pass
        ;; whenever the scheduler happened to keep the workers apart, which is the fault this race missed on a busy runner.
        (if (or (!= (atomic-load-acq-u64 wins 0) 1025) (and (> i 16384) (!= (atomic-load-acq-u64 held 0) 2))) (set! bad (+ bad 1)))
        (set! i (+ i 1)))
      (if (!= (x_pthread_join (field-get ClaimRace worker_a r) 0) 0) (set! bad (+ bad 1)))
      (if (!= (x_pthread_join (field-get ClaimRace worker_b r) 0) 0) (set! bad (+ bad 1)))
      (return bad))))
;; The start of the host from two threads. The first one has the lock, as while it adds the methods, when the other one comes. That one has to wait
;; until the first is through, and then finds the class ready. Bits: 1 it did not wait, 2 it failed, 4 the first one failed, 8 no thread.
(extern-c x_usleep ((us u32)) -> i32 "usleep")
(struct-layout StartRace (class i64) (done u64) (worker i64))
(def- to-start-race ((p c-ptr)) -> (ptr StartRace mut) (return (ptr-cast p (ptr StartRace mut))))
(def- x-start-worker ((at0 c-ptr)) -> i64
  (let* ((r (ptr StartRace mut) (call-leaf to-start-race at0)) (done (ptr u64 mut) (ptr-field StartRace done r)))
    (atomic-store-rel-u64! done 0 (+ 1000 (call-leaf am_uikit_host_attach_class (field-get StartRace class r) 0 0)))
    (return 0)))
(def x_start_race () -> i64
  (let ((p i64 (c_calloc 1 (sizeof StartRace))) (class i64 (field-get Host controller_class (call-leaf table))) (bad i64 0))
    (field-put! StartRace class (call-leaf to-start-race p) class)
    (alloca-fixed cb RaceCall
      (field-put! RaceCall work cb (leaf-addr x-start-worker))
      (let* ((work (c-fn ((x c-ptr)) -> i64) (field-get RaceCall work cb)) (r (ptr StartRace mut) (call-leaf to-start-race p)) (done (ptr u64 mut) (ptr-field StartRace done r)))
        (c_sync_enter class)
        (if (!= (x_pthread_create (+ p (offsetof StartRace worker)) 0 work p) 0) (progn (c_sync_exit class) (c_free p) (return 8)))
        (x_usleep 50000)
        (if (!= (atomic-load-acq-u64 done 0) 0) (set! bad 1))
        (if (!= (call-leaf am_uikit_host_attach_class class 0 0) 0) (set! bad (bit-or bad 4)))
        (c_sync_exit class)
        (x_pthread_join (field-get StartRace worker r) 0)
        (if (!= (atomic-load-acq-u64 done 0) 1000) (set! bad (bit-or bad 2)))))
    (c_free p)
    (return bad)))
