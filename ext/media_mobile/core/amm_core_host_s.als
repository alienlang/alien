;;; Mobile Media pthread host in Typed Alien-S. amm_core_leaf_s.als owns admission, requests, allocation, diagnostics,
;;; wire formats, output transfer and every lifecycle decision. This object owns the static context whose mutex and
;;; condition variables carry out those decisions, the worker thread, thread-local error text, and the public
;;; functions whose argument or result shapes don't fit the leaf's generated header.
;;; build_host.aln selects one platform group, one profile group, one mode group and the common group. A separate
;;; object keeps amm_run replaceable in the leaf suites, and quoted groups keep test hooks out of production code.

;; Linux cancellation: PTHREAD_CANCEL_DISABLE is 1.
(def amm-host-linux ()
  '((extern-c c-setcancel ((state i32) (old (ptr i32 mut))) -> i32 "pthread_setcancelstate")

    ;; Stop a pending cancellation from striking while the caller holds or waits on the context.
    (def- cancel-disable () -> i64
      (let ((old i32 0)) (c-setcancel 1 (slot-addr old)) (return old)))

    ;; Give the caller back the cancellation state it came in with.
    (def- cancel-restore ((old i64)) -> void (c-setcancel old 0))))

;; Darwin cancellation: PTHREAD_CANCEL_DISABLE is 0, the opposite of Linux.
(def amm-host-darwin ()
  '((extern-c c-setcancel ((state i32) (old (ptr i32 mut))) -> i32 "pthread_setcancelstate")

    ;; Stop a pending cancellation from striking while the caller holds or waits on the context.
    (def- cancel-disable () -> i64
      (let ((old i32 1)) (c-setcancel 0 (slot-addr old)) (return old)))

    ;; Give the caller back the cancellation state it came in with.
    (def- cancel-restore ((old i64)) -> void (c-setcancel old 0))))

;; Bionic has no pthread_setcancelstate, so Android callers can't be cancelled this way at all.
(def amm-host-android ()
  '((def- cancel-disable () -> i64 (return 0))
    (def- cancel-restore ((old i64)) -> void (return))))

;; The decode-only profile. It has no metadata allocator, because no command in it asks for one.
(def amm-host-decode ()
  '((def- profile () -> i64 (return 0))))

;; The full profile, with the engine's three-slot metadata allocator.
(def amm-host-full ()
  '((def- profile () -> i64 (return 1))

    ;; Allocate one metadata slot, unless a test asked this slot to fail. The leaf checks the context and slot.
    (def amm_host_alloc_meta ((vctx c-ptr) (slot i64) (nbytes i64)) -> c-ptr (attrs (visibility default))
      (if (!= (call-leaf meta-slot-failed slot) 0) (return 0))
      (return (s-host-alloc vctx 48 slot nbytes)))))

;; Production code has no hooks, and shutdown releases the Alien runtime.
(def amm-host-prod ()
  '((def- worker-hook ((c c-ptr) (start i64)) -> i64 (return 0))
    (def- spawn-failed ((c c-ptr)) -> i64 (return 0))
    (def- teardown-failed ((c c-ptr)) -> i64 (return 0))
    (def- meta-slot-failed ((slot i64)) -> i64 (return 0))
    (def- runtime-shutdown () -> i64 (return (lib-shutdown)))))

;; The Android library keeps its runtime loaded, because Java threads stay attached to it. Shutdown therefore
;; stops the worker and reports a clean runtime release. The bridge also asks for the profile before any runtime
;; call, so the answer is a constant here rather than the engine's export.
(def amm-host-keep ()
  '((def- worker-hook ((c c-ptr) (start i64)) -> i64 (return 0))
    (def- spawn-failed ((c c-ptr)) -> i64 (return 0))
    (def- teardown-failed ((c c-ptr)) -> i64 (return 0))
    (def- meta-slot-failed ((slot i64)) -> i64 (return 0))
    (def- runtime-shutdown () -> i64 (return 0))
    (def amm_profile () -> i64 (return (call-leaf profile)))))

;; Test hooks. They live in the context beside the other worker state, under the same mutex, and the public
;; setters exist only in this group.
(def amm-host-testing ()
  '((extern-c c-nanosleep ((ts i64) (rest i64)) -> i32 "nanosleep")

    ;; AmmTestHooks of amm_core.h, whose last two fields are the callbacks.
    (struct-layout TestHooks (fail_pthread_create i32) (fail_lib_init i32) (delay_start_ms i32)
      (delay_cmd_ms i32) (force_trap_once i32) (fail_teardown i32) (on_starting (c-fn () -> void))
      (on_cmd (c-fn () -> void)))

    ;; The callback a test installed, read while the mutex is held.
    (def- hook-of ((h (ptr TestHooks)) (start i64)) -> (c-fn () -> void)
      (return (if (= start 1) (field-get TestHooks on_starting h) (field-get TestHooks on_cmd h))))

    ;; True when a test asked pthread_create to fail. The caller holds the mutex.
    (def- spawn-failed ((c c-ptr)) -> i64 (return (call-leaf get-i32 c 824)))

    ;; True when a test asked the teardown to fail. The caller holds the mutex.
    (def- teardown-failed ((c c-ptr)) -> i64 (return (call-leaf get-i32 c 844)))

    ;; True when a test asked this metadata slot to fail.
    (def- meta-slot-failed ((slot i64)) -> i64
      (let ((c c-ptr (call-leaf context)))
        (if (= c 0) (return 0))
        (call-leaf lock c)
        (let ((failed i64 (if (= slot (call-leaf get64 c 816)) 1 0)))
          (call-leaf unlock c)
          (return failed))))

    ;; Release the Alien runtime at shutdown, as production does.
    (def- runtime-shutdown () -> i64 (return (lib-shutdown)))

    ;; Run the hook for a starting worker (start 1) or an entering command, wait out its delay, and return the
    ;; failure it asks for. A forced trap fires once, so it's cleared under the mutex before the hook runs.
    (def- worker-hook ((c c-ptr) (start i64)) -> i64
      (call-leaf lock c)
      (let ((hook (c-fn () -> void) (call-leaf hook-of (ptr-cast (call-leaf at c 824) (ptr TestHooks)) start))
            (ms i64 (call-leaf get-i32 c (if (= start 1) 832 836)))
            (fail i64 (call-leaf get-i32 c (if (= start 1) 828 840))))
        (if (= start 0) (call-leaf put32 c 840 0))
        (call-leaf unlock c)
        (if (not (ptr-null? hook)) (call-fn-ptr hook))
        (if (> ms 0)
          (progn
            (call-leaf put64 c 864 (/ ms 1000))
            (call-leaf put64 c 872 (* (mod ms 1000) 1000000))
            (c-nanosleep (call-leaf at c 864) 0)))
        (return fail)))

    ;; Install the 40-byte AmmTestHooks record, or clear every hook when it's null.
    (def amm_test_set_hooks ((h c-ptr)) -> void (attrs (visibility default))
      (let ((c c-ptr (call-leaf context)))
        (if (= c 0) (return))
        (call-leaf lock c)
        (let ((i i64 0))
          (while (< i 40)
            (call-leaf put64 c (+ 824 i) (if (= h 0) 0 (call-leaf get64 h i)))
            (set! i (+ i 8))))
        (call-leaf unlock c)))

    ;; Make a stopped SDK usable again for the next scenario. No command outlives that state.
    (def amm_test_reset_after_shutdown () -> void (attrs (visibility default))
      (let ((c c-ptr (call-leaf context)))
        (if (= c 0) (return))
        (call-leaf lock c)
        (if (= (bit-and (call-leaf get64 c 768) 7) 4)
          (progn
            (call-leaf put64 c 768 0)
            (call-leaf put64 c 776 0)
            (call-leaf put64 c 784 0)
            (call-leaf put64 c 816 -1)
            (call-leaf err-lock c)
            (call-leaf put64 c 880 0)
            (call-leaf put64 c 888 0)
            (call-leaf put64 c 1560 0)
            (call-leaf put64 c 1576 0)
            (call-leaf err-unlock c)
            (let ((i i64 0))
              (while (< i 40) (call-leaf put64 c (+ 824 i) 0) (set! i (+ i 8))))))
        (call-leaf unlock c)))))

;; The metadata slot failure exists only where the metadata allocator does.
(def amm-host-testing-full ()
  '((def amm_test_set_fail_meta_slot ((slot i32)) -> void (attrs (visibility default))
      (let ((c c-ptr (call-leaf context)))
        (if (= c 0) (return))
        (call-leaf lock c)
        (call-leaf put64 c 816 slot)
        (call-leaf unlock c)))))

(def amm-host-common ()
  '((extern-c c-calloc ((n u64) (size u64)) -> c-ptr "calloc")
    (extern-c c-free ((p c-ptr)) -> void "free")
    (extern-c c-yield () -> i32 "sched_yield")
    (extern-c c-mutex-init ((m i64) (attr i64)) -> i32 "pthread_mutex_init")
    (extern-c c-mutex-destroy ((m i64)) -> i32 "pthread_mutex_destroy")
    (extern-c c-mutex-lock ((m i64)) -> i32 "pthread_mutex_lock")
    (extern-c c-mutex-unlock ((m i64)) -> i32 "pthread_mutex_unlock")
    (extern-c c-cond-init ((v i64) (attr i64)) -> i32 "pthread_cond_init")
    (extern-c c-cond-destroy ((v i64)) -> i32 "pthread_cond_destroy")
    (extern-c c-cond-wait ((v i64) (m i64)) -> i32 "pthread_cond_wait")
    (extern-c c-cond-broadcast ((v i64)) -> i32 "pthread_cond_broadcast")
    (extern-c c-key-create ((key i64) (destroy (c-fn ((p c-ptr)) -> void))) -> i32 "pthread_key_create")
    (extern-c c-key-delete ((key i64)) -> i32 "pthread_key_delete")
    (extern-c c-getspecific ((key i64)) -> c-ptr "pthread_getspecific")
    (extern-c c-setspecific ((key i64) (p i64)) -> i32 "pthread_setspecific")
    (extern-c c-attr-init ((attr i64)) -> i32 "pthread_attr_init")
    (extern-c c-attr-stack ((attr i64) (size u64)) -> i32 "pthread_attr_setstacksize")
    (extern-c c-attr-destroy ((attr i64)) -> i32 "pthread_attr_destroy")
    (extern-c c-create ((thread i64) (attr i64) (start i64) (arg i64)) -> i32
              "pthread_create")
    (extern-c c-join ((thread i64) (result i64)) -> i32 "pthread_join")
    ;; The leaf. Slices cross as an address and a length, which is how the leaf declares them too.
    (extern-c s-request-bytes () -> i64 "amm_s_request_bytes")
    (extern-c s-step-fx ((state i64) (event i64) (out (slice u8 mut))) -> i64 "amm_s_step_fx")
    (extern-c s-admit ((args (ptr i64)) (limits (slice u8 mut)) (err (slice u8 mut)) (kind i64) (prof i64)
                       (lim i64) (limn i64) (out i64) (outn i64) (olen i64) (olenn i64)) -> i64
              "amm_s_admit_host")
    (extern-c s-fail-prepared ((kind i64) (out i64) (outn i64)) -> i64 "amm_s_fail_prepared")
    (extern-c s-open ((kind i64) (prof i64) (args (ptr i64)) (lim i64) (limn i64) (out i64) (outn i64)
                      (olen i64) (olenn i64) (err i64) (errn i64) (r i64)) -> i64 "amm_s_open")
    (extern-c s-close ((why i64) (out i64) (outn i64) (olen i64) (olenn i64) (err i64) (errn i64) (r i64))
              -> i64 "amm_s_close")
    (extern-c s-execute ((r i64) (engine (c-fn ((kind i64) (args u64) (extent i64) (limits c-ptr) (own c-ptr) (wire c-ptr) (err c-ptr) (cap i64)) -> i64)) (trap-text (c-fn () -> (ptr u8)))) -> i64 "amm_s_execute")
    (extern-c s-host-alloc ((own i64) (n i64) (slot i64) (nbytes i64)) -> c-ptr "amm_s_host_alloc")
    (extern-c s-shutdown-outcome ((why i64) (detach i64) (shut i64) (err (slice u8 mut))) -> i64
              "amm_s_shutdown_outcome")
    (extern-c s-limits-default ((out (slice u8 mut))) -> i64 "amm_s_limits_default")
    (extern-c s-tiff ((tiff i64) (n i64)) -> i64 "amm_s_tiff_exif_orient")
    (extern-c s-copy-cstr ((dst i64) (n i64) (src (ptr u8))) -> i64 "amm_s_copy_cstr")
    ;; The engine and its runtime.
    (extern-c native-execute ((kind i64) (args u64) (extent i64) (limits i64) (own i64) (wire i64)
                              (err i64) (cap i64)) -> i64 "amm_native_execute")
    (extern-c lib-init () -> i32 "amm_alien_lib_init")
    (extern-c lib-detach () -> i32 "amm_alien_lib_thread_detach")
    (extern-c lib-shutdown () -> i32 "amm_alien_lib_shutdown")
    (extern-c lib-last-error () -> (ptr u8) "amm_alien_last_error")

    (static-data empty-text (array u8 1) (0) :ro)
    (static-data text-table (array u64 1) ((static-addr empty-text)) :ro)
    (const-cstr oom-text "amm: host output allocation failed")
    ;; The leaf's ten encode diagnostics, for a cold thread that can't allocate anywhere to keep the text it
    ;; was handed. Its thread-local slot carries the row as an odd-tagged index instead.
    ;; "amm: host output allocation failed"
    (static-data cold-0 (array u8 35) (97 109 109 58 32 104 111 115 116 32 111 117 116 112 117 116 32 97 108 108 111 99 97 116 105 111 110 32 102 97 105 108 101 100 0) :ro)
    ;; "amm: overlapping encode arguments"
    (static-data cold-1 (array u8 34) (97 109 109 58 32 111 118 101 114 108 97 112 112 105 110 103 32 101 110 99 111 100 101 32 97 114 103 117 109 101 110 116 115 0) :ro)
    ;; "amm: out_buf and out_len must be non-NULL"
    (static-data cold-2 (array u8 42) (97 109 109 58 32 111 117 116 95 98 117 102 32 97 110 100 32 111 117 116 95 108 101 110 32 109 117 115 116 32 98 101 32 110 111 110 45 78 85 76 76 0) :ro)
    ;; "amm: encode disabled in AMM_PROFILE=0 (decode-only)"
    (static-data cold-3 (array u8 52) (97 109 109 58 32 101 110 99 111 100 101 32 100 105 115 97 98 108 101 100 32 105 110 32 65 77 77 95 80 82 79 70 73 76 69 61 48 32 40 100 101 99 111 100 101 45 111 110 108 121 41 0) :ro)
    ;; "amm: invalid AmmLimits"
    (static-data cold-4 (array u8 23) (97 109 109 58 32 105 110 118 97 108 105 100 32 65 109 109 76 105 109 105 116 115 0) :ro)
    ;; "amm: unsupported destination container format"
    (static-data cold-5 (array u8 46) (97 109 109 58 32 117 110 115 117 112 112 111 114 116 101 100 32 100 101 115 116 105 110 97 116 105 111 110 32 99 111 110 116 97 105 110 101 114 32 102 111 114 109 97 116 0) :ro)
    ;; "amm: invalid pixel format"
    (static-data cold-6 (array u8 26) (97 109 109 58 32 105 110 118 97 108 105 100 32 112 105 120 101 108 32 102 111 114 109 97 116 0) :ro)
    ;; "amm: RGBA8 is not supported by JPEG or WebP-VP8"
    (static-data cold-7 (array u8 48) (97 109 109 58 32 82 71 66 65 56 32 105 115 32 110 111 116 32 115 117 112 112 111 114 116 101 100 32 98 121 32 74 80 69 71 32 111 114 32 87 101 98 80 45 86 80 56 0) :ro)
    ;; "amm: invalid encode argument"
    (static-data cold-8 (array u8 29) (97 109 109 58 32 105 110 118 97 108 105 100 32 101 110 99 111 100 101 32 97 114 103 117 109 101 110 116 0) :ro)
    ;; "amm: pixel buffer byte count mismatch or overflow"
    (static-data cold-9 (array u8 50) (97 109 109 58 32 112 105 120 101 108 32 98 117 102 102 101 114 32 98 121 116 101 32 99 111 117 110 116 32 109 105 115 109 97 116 99 104 32 111 114 32 111 118 101 114 102 108 111 119 0) :ro)
    ;; "amm: image exceeds encode limits"
    (static-data cold-10 (array u8 33) (97 109 109 58 32 105 109 97 103 101 32 101 120 99 101 101 100 115 32 101 110 99 111 100 101 32 108 105 109 105 116 115 0) :ro)
    (static-data cold-table (array u64 11) ((static-addr cold-0) (static-addr cold-1) (static-addr cold-2) (static-addr cold-3) (static-addr cold-4) (static-addr cold-5) (static-addr cold-6) (static-addr cold-7) (static-addr cold-8) (static-addr cold-9) (static-addr cold-10)) :ro)

    ;; The context in .bss, and whether it's unbuilt, being built or ready beside it. Static storage means a
    ;; cold thread needs no allocation to reach a key, and an unload leaks no context at all:
    ;;   0 worker mutex, 128/256/384/512 the idle, stopped, command and done condition variables,
    ;;   640 thread attributes, 768 lifecycle state, 776 detach result, 784 shutdown result, 792 worker,
    ;;   800 submitted request, 808 error-text key, 816 failing metadata slot, 824 test hooks (40 bytes),
    ;;   864 hook delay, 880 whether shutdown has written its diagnostic, 888 that diagnostic (512 bytes),
    ;;   1408 diagnostic mutex, 1536 calls in progress, 1544 diagnostic nodes, 1552 key state
    ;;   (0 none, 1 live, 2 deleting), 1560 retired, 1568 cold slots, and 1576 a fallback cold row plus one.
    ;; Each pthread object gets 128 bytes, more than glibc, Bionic or Darwin asks for on a 64-bit target. The
    ;; diagnostic mutex is its own, so a thread exit never waits on a worker drain.
    (static-buf amm-ctx-buf 1600 :align 64)
    (static-data amm-ctx-table (array u64 1) ((static-addr amm-ctx-buf)) :ro)
    (static-i64 amm-ctx-state 0 :atomic)

    ;; An address inside a block.
    (def- at ((p c-ptr) (off i64)) -> c-ptr (return (+ p off)))

    ;; Read and write the context's words. Hook fields are C ints, so they keep their sign.
    (def- get64 ((p c-ptr) (off i64)) -> i64 (return (ptr-load-u64 (ptr-cast (call-leaf at p off) (ptr u64 mut)) 0)))
    (def- put64 ((p c-ptr) (off i64) (v i64)) -> i64 (ptr-put-u64! (ptr-cast (call-leaf at p off) (ptr u64 mut)) 0 v) (return 0))
    (def- get-i32 ((p c-ptr) (off i64)) -> i64
      (return (sar (shl (ptr-load-u32 (ptr-cast (call-leaf at p off) (ptr u32 mut)) 0) 32) 32)))
    (def- put32 ((p c-ptr) (off i64) (v i64)) -> i64
      (ptr-put-u32! (ptr-cast (call-leaf at p off) (ptr u32 mut)) 0 (bit-and v 4294967295)) (return 0))

    ;; Take and release the worker mutex, and the diagnostic mutex beside it.
    (def- lock ((c c-ptr)) -> i64 (return (c-mutex-lock c)))
    (def- unlock ((c c-ptr)) -> i64 (return (c-mutex-unlock c)))
    (def- err-lock ((c c-ptr)) -> i64 (return (c-mutex-lock (call-leaf at c 1408))))
    (def- err-unlock ((c c-ptr)) -> i64 (return (c-mutex-unlock (call-leaf at c 1408))))

    ;; The static context's address.
    (def- ctx () -> c-ptr (return (table-ref amm-ctx-table 0)))

    ;; Unlink diagnostic node p, whose first two words are its neighbours. The caller holds the diagnostic
    ;; mutex, and the list exists only so retirement can tell whether any thread still owns a buffer.
    (def- unlink-node ((c c-ptr) (p c-ptr)) -> i64
      (let ((prev c-ptr (call-leaf get64 p 0)) (next c-ptr (call-leaf get64 p 8)))
        (if (= prev 0) (call-leaf put64 c 1544 next) (call-leaf put64 prev 8 next))
        (if (!= next 0) (call-leaf put64 next 0 prev))
        (return 0)))

    ;; The key to delete once retirement is safe, or -1 where there isn't one yet. The caller holds the
    ;; diagnostic mutex and deletes it only after letting go. Retirement needs a shutdown behind it, no call
    ;; in progress, no buffer and no cold slot left, because pthread_key_delete runs no destructors and
    ;; mustn't race a getspecific. The state moves to deleting rather than none, so nobody can create a
    ;; replacement while the deletion is in flight. A key value of 0 is ordinary, hence -1 as the refusal.
    (def- key-to-retire ((c c-ptr)) -> i64
      (if (and (= (call-leaf get64 c 1560) 1) (= (call-leaf get64 c 1552) 1)
               (= (call-leaf get64 c 1536) 0) (= (call-leaf get64 c 1544) 0) (= (call-leaf get64 c 1568) 0))
        (progn (call-leaf put64 c 1552 2) (return (call-leaf get64 c 808))))
      (return -1))

    ;; Delete a key the caller claimed, then record what actually happened. A failure restores the live
    ;; state instead of discarding ownership, so a later call reuses the same key and retirement tries again.
    (def- finish-retire ((c c-ptr) (k i64)) -> void
      (let ((rc i64 (c-key-delete k)))
        (call-leaf err-lock c)
        (call-leaf put64 c 1552 (if (= rc 0) 0 1))
        (call-leaf err-unlock c)))

    ;; Wait out a deletion, with the diagnostic mutex held on return.
    (def- err-lock-settled ((c c-ptr)) -> void
      (while (= 1 1)
        (call-leaf err-lock c)
        (if (!= (call-leaf get64 c 1552) 2) (return))
        (call-leaf err-unlock c)
        (c-yield)))

    ;; Free a thread's diagnostic when the thread ends, through the same c-free that matches c-calloc under
    ;; every allocator. An odd slot owns no heap, but it does own the key until its thread has read it.
    ;; The last thread out also deletes a retired key, which POSIX allows from inside a destructor, and that
    ;; is what bounds keys across repeated loads. This is library code, so the unload contract in the README
    ;; asks callers to quiesce caller threads before dlclose.
    (def- drop-text ((p c-ptr)) -> void
      (if (= p 0) (return))
      (let ((c c-ptr (call-leaf ctx)))
        (call-leaf err-lock c)
        (if (!= (bit-and p 1) 0)
          (call-leaf put64 c 1568 (- (call-leaf get64 c 1568) 1))
          (call-leaf unlink-node c p))
        (let ((k i64 (call-leaf key-to-retire c)))
          (call-leaf err-unlock c)
          (if (!= k -1) (call-leaf finish-retire c k))
          (if (= (bit-and p 1) 0) (c-free p)))))

    ;; Build the static context, or report failure with nothing kept. The mutexes go first, then the condition
    ;; variables in order, so a failure knows exactly what to undo before a later call tries again.
    (def- build-context ((c c-ptr)) -> i64
      (let ((made i64 0) (ok i64 1) (i i64 0))
        (while (< i 1600) (call-leaf put64 c i 0) (set! i (+ i 8)))
        (call-leaf put64 c 816 -1)
        (if (!= (c-mutex-init c 0) 0) (return 0))
        (if (!= (c-mutex-init (call-leaf at c 1408) 0) 0) (progn (c-mutex-destroy c) (return 0)))
        (while (and (= ok 1) (< made 4))
          (if (= (c-cond-init (call-leaf at c (+ 128 (shl made 7))) 0) 0) (set! made (+ made 1)) (set! ok 0)))
        (if (= ok 1) (return 1))
        (while (> made 0) (set! made (- made 1)) (c-cond-destroy (call-leaf at c (+ 128 (shl made 7)))))
        (c-mutex-destroy (call-leaf at c 1408))
        (c-mutex-destroy c)
        (return 0)))

    ;; The context, built by the first caller that needs it. Other threads wait for that caller, and a failed
    ;; build leaves the state empty so a later call can try again. The state is a small integer rather than an
    ;; address now, so an Android 0xb4-tagged pointer can't be mistaken for one.
    (def- context () -> c-ptr
      (while (= 1 1)
        (let ((state i64 (static-atomic-load-acq amm-ctx-state)))
          (if (= state 2) (return (call-leaf ctx)))
          (if (= state 1)
            (c-yield)
            (if (= (static-atomic-cas! amm-ctx-state 0 1) 0)
              (let ((ok i64 (call-leaf build-context (call-leaf ctx))))
                (static-atomic-store-rel! amm-ctx-state (if (= ok 1) 2 0))
                (return (if (= ok 1) (call-leaf ctx) 0))))))))

    ;; The context if a call has already built it, or null. Reading a diagnostic mustn't build anything.
    (def- context-if-built () -> c-ptr
      (while (= 1 1)
        (let ((state i64 (static-atomic-load-acq amm-ctx-state)))
          (if (!= state 1) (return (if (= state 2) (call-leaf ctx) 0)))
          (c-yield))))

    ;; Join the calls in progress, creating the diagnostic key where a retired one has gone. A command after
    ;; shutdown therefore gets ordinary thread-local text again, and retirement still deletes that key when
    ;; the last buffer and cold slot go. Returns 0 only where no key could be created, with nothing counted.
    (def- enter ((c c-ptr)) -> i64
      (call-leaf err-lock-settled c)
      (if (= (call-leaf get64 c 1552) 0)
        (if (!= (c-key-create (call-leaf at c 808) (leaf-addr drop-text)) 0)
          (progn (call-leaf err-unlock c) (return 0))
          (call-leaf put64 c 1552 1)))
      (call-leaf put64 c 1536 (+ (call-leaf get64 c 1536) 1))
      (call-leaf err-unlock c)
      (return 1))

    ;; Leave the calls in progress, deleting a retired key where this was the last thing holding it.
    (def- leave ((c c-ptr)) -> void
      (call-leaf err-lock c)
      (call-leaf put64 c 1536 (- (call-leaf get64 c 1536) 1))
      (let ((k i64 (call-leaf key-to-retire c)))
        (call-leaf err-unlock c)
        (if (!= k -1) (call-leaf finish-retire c k))))

    ;; This thread's 512 bytes of error text, or null when they can't be had. The caller has entered first.
    ;; A shared library can't carry Alien-S thread-local storage, so a pthread key keeps the nodes instead.
    ;; Each node belongs to the one thread the key holds it for and nothing looks it up by a recyclable
    ;; identity. An odd slot is a cold diagnostic from an earlier allocation failure, and a heap node replaces
    ;; it here.
    (def- error-text ((c c-ptr)) -> c-ptr
      (let* ((old c-ptr (c-getspecific (call-leaf get64 c 808))) (p c-ptr old))
        (if (and (!= p 0) (= (bit-and p 1) 0)) (return (call-leaf at p 16)))
        (set! p (c-calloc 1 536))
        (if (= p 0) (return 0))
        (call-leaf err-lock c)
        (call-leaf put64 p 8 (call-leaf get64 c 1544))
        (if (!= (call-leaf get64 c 1544) 0) (call-leaf put64 (call-leaf get64 c 1544) 0 p))
        (call-leaf put64 c 1544 p)
        (call-leaf err-unlock c)
        (if (!= (c-setspecific (call-leaf get64 c 808) p) 0)
          (progn
            (call-leaf err-lock c)
            (call-leaf unlink-node c p)
            (call-leaf err-unlock c)
            (c-free p)
            (return 0)))
        (if (!= (bit-and old 1) 0)
          (progn (call-leaf err-lock c) (call-leaf put64 c 1568 (- (call-leaf get64 c 1568) 1)) (call-leaf err-unlock c)))
        (return (call-leaf at p 16))))

    ;; The immutable diagnostic behind a cold index, where 0 is the allocation failure itself.
    (def- cold-text ((i i64)) -> (ptr u8)
      (let-mv ((q (ptr u8)) (_z i64)) (call-leaf as-text (table-ref cold-table (if (and (>= i 0) (<= i 10)) i 0))) (return q)))

    ;; Publish a cold diagnostic row for this thread, which the SDK can do without allocating anything. The
    ;; platform's setspecific may still need its own thread-specific storage, though, and some implementations
    ;; allocate second-level blocks for larger keys. Where that fails, the row goes into the static context
    ;; instead, so the text survives; that fallback is process-wide rather than per-thread, and the README
    ;; says so. An entered caller has no heap buffer, so its slot is empty or already cold. A caller that
    ;; couldn't enter because key creation failed has no slot to try, so it takes the static row directly.
    (def- publish-cold ((c c-ptr) (row i64) (in-call i64)) -> void
      (let* ((old c-ptr (if (= in-call 1) (c-getspecific (call-leaf get64 c 808)) 0))
             (rc i64 (if (= in-call 1) (c-setspecific (call-leaf get64 c 808) (+ (shl row 1) 1)) -1))
             (cleared i64 (if (and (!= rc 0) (!= (bit-and old 1) 0)) (c-setspecific (call-leaf get64 c 808) 0) -1)))
        (call-leaf err-lock c)
        (if (= rc 0)
          (if (= old 0) (call-leaf put64 c 1568 (+ (call-leaf get64 c 1568) 1)))
          (progn
            (if (= cleared 0) (call-leaf put64 c 1568 (- (call-leaf get64 c 1568) 1)))
            (call-leaf put64 c 1576 (+ row 1))))
        (call-leaf err-unlock c)))

    ;; The empty diagnostic, whose address a table holds because a constant slice can't be returned.
    (def- as-text ((a i64)) -> (values (ptr u8) i64) (return (values a 0)))
    (def- empty () -> (ptr u8)
      (let-mv ((p (ptr u8)) (_z i64)) (call-leaf as-text (table-ref text-table 0)) (return p)))

    ;; AMM_ERR_OOM, with its text in err when this thread has somewhere to keep it.
    (def- oom ((err c-ptr)) -> i64
      (if (!= err 0) (s-copy-cstr err 512 oom-text))
      (return 5))

    ;; Call the engine. The leaf takes a callback so a test can pass a null engine for a trap.
    (def- engine ((kind i64) (args u64) (extent i64) (limits c-ptr) (own c-ptr) (wire c-ptr) (err c-ptr)
                  (cap i64)) -> i64
      (return (native-execute kind args extent limits own wire err cap)))

    ;; The runtime's own trap message, for the leaf.
    (def- trap-text () -> (ptr u8) (return (lib-last-error)))

    ;; The worker's address, in a table because a direct leaf-addr would close a cycle: the step loop spawns
    ;; the worker, and the worker runs the step loop.
    (static-data worker-table (array u64 1) ((leaf-addr worker-main)) :ro)
    (def- worker-entry () -> c-ptr (return (table-ref worker-table 0)))

    ;; Start the worker with an 8 MiB stack. The caller holds the mutex, and the attributes live in the context.
    (def- spawn ((c c-ptr)) -> i64
      (if (!= (call-leaf spawn-failed c) 0) (return -1))
      (let ((rc i64 (c-attr-init (call-leaf at c 640))))
        (if (= rc 0)
          (progn
            (c-attr-stack (call-leaf at c 640) 8388608)
            (set! rc (c-create (call-leaf at c 792) (call-leaf at c 640) (call-leaf worker-entry) c))
            (c-attr-destroy (call-leaf at c 640))))
        (return rc)))

    ;; Run one event to its result with the mutex held. The leaf decides every transition, and this loop
    ;; performs the effects it names: wake a mask of condition variables, then wait, spawn, join, run the
    ;; command, or tear the runtime down. The last three drop the mutex, because they block.
    (def- step ((c c-ptr) (event i64)) -> i64
      (local-buf fx 40)
      (let ((ev i64 event))
        (while (= 1 1)
          (put-u64! fx 0 0) (put-u64! fx 8 0) (put-u64! fx 16 0) (put-u64! fx 24 0) (put-u64! fx 32 0)
          (s-step-fx (call-leaf get64 c 768) ev fx)
          (call-leaf put64 c 768 (load-u64 fx 0))
          (set! ev (load-u64 fx 8))
          (let ((i i64 0) (mask i64 (load-u64 fx 16)))
            (while (!= mask 0)
              (if (!= (bit-and mask 1) 0) (c-cond-broadcast (call-leaf at c (+ 128 (shl i 7)))))
              (set! i (+ i 1))
              (set! mask (shr mask 1))))
          (let ((op i64 (load-u64 fx 24)))
            (if (= op 0) (return (load-u64 fx 32)))
            (if (<= op 4)
              (c-cond-wait (call-leaf at c (+ 128 (shl (- op 1) 7))) c)
              (if (= op 5)
                (if (!= (call-leaf spawn c) 0) (set! ev 10))
                (let ((req c-ptr (call-leaf get64 c 800)) (detach i64 0) (shut i64 0))
                  (call-leaf unlock c)
                  (cond
                    ((= op 6) (c-join (call-leaf get64 c 792) 0))
                    ((= op 7)
                     (if (!= (call-leaf worker-hook c 0) 0)
                       (set! detach (s-execute req (null-ptr) (leaf-addr trap-text)))
                       (set! detach (s-execute req (leaf-addr engine) (leaf-addr trap-text))))
                     (set! ev (+ ev detach)))
                    (t (progn (set! detach (lib-detach)) (set! shut (call-leaf runtime-shutdown)))))
                  (call-leaf lock c)
                  (if (= op 8)
                    (progn
                      (if (!= (call-leaf teardown-failed c) 0) (set! shut -1))
                      (call-leaf put64 c 776 detach)
                      (call-leaf put64 c 784 shut)
                      (if (and (= detach 0) (= shut 0)) (return 0)))))))))))

    ;; The worker. It starts the runtime, reports how that went, and then follows the leaf's events until the
    ;; step loop ends it.
    (def- worker-main ((arg c-ptr)) -> c-ptr
      (let ((ok i64 0))
        (if (and (= (call-leaf worker-hook arg 1) 0) (= (lib-init) 0)) (set! ok 1))
        (call-leaf lock arg)
        (call-leaf step arg (+ 7 ok))
        (call-leaf unlock arg)
        (return 0)))

    ;; Raise an event for the calling thread and return the leaf's result code. With 0, the worker is done with
    ;; req. codes receives the two results of the runtime teardown.
    (def- raise ((c c-ptr) (ev i64) (req c-ptr) (codes (slice u8 mut))) -> i64
      (let ((old i64 (call-leaf cancel-disable)))
        (call-leaf lock c)
        (let ((why i64 (call-leaf step c ev)))
          (if (and (!= req 0) (= why 0))
            (progn (call-leaf put64 c 800 req) (call-leaf step c 2) (call-leaf put64 c 800 0)))
          (put-u64! codes 0 (call-leaf get64 c 776))
          (put-u64! codes 8 (call-leaf get64 c 784))
          (call-leaf unlock c)
          (call-leaf cancel-restore old)
          (return why))))

    ;; Admit a call that an allocation failure kept from the worker, using only stack storage. A validation
    ;; error therefore keeps its precedence and its exact output rules, including the overlapping output that
    ;; admission must not touch. A call that would have run leaves the output a worker failure would leave.
    (def- oom-run ((args (ptr i64) :borrowed) (kind i64) (lim c-ptr) (out c-ptr) (sz i64) (olen c-ptr)
                   (err c-ptr)) -> i32
      (local-buf limits 56)
      (local-buf diag 512)
      (let ((extent i64 (s-admit args limits diag kind (call-leaf profile) lim 48 out sz olen 8)))
        (if (< extent 0)
          (progn (if (!= err 0) (s-copy-cstr err 512 diag)) (return (- 0 extent))))
        (s-fail-prepared kind out sz)
        (return (call-leaf oom err))))

    ;; Has the worker run one command and publishes its result. The request is heap memory because the worker
    ;; reads it while this thread waits, and it goes away once the slot comes back. Every allocation failure
    ;; still goes through admission on the stack, so no output keeps a stale pointer or orientation.
    (def amm_run ((kind i64) (args (ptr i64) :borrowed) (lim c-ptr) (out c-ptr) (sz i64) (olen c-ptr)) -> i32
      (let ((c c-ptr (call-leaf context)))
        (if (or (= c 0) (= (call-leaf enter c) 0)) (return (call-leaf oom-run args kind lim out sz olen 0)))
        (let* ((err c-ptr (call-leaf error-text c)) (rc i64 5))
          (if (= err 0)
            (set! rc (call-leaf oom-run args kind lim out sz olen 0))
            (let ((r c-ptr (c-calloc 1 (s-request-bytes))))
              (if (= r 0)
                (set! rc (call-leaf oom-run args kind lim out sz olen err))
                (progn
                  (set! rc (s-open kind (call-leaf profile) args lim 48 out sz olen 8 err 512 r))
                  (if (< rc 0)
                    (set! rc (- 0 rc))
                    (progn
                      (local-buf codes 16)
                      (set! rc (s-close (call-leaf raise c 1 r codes) out sz olen 8 err 512 r))
                      (if (< rc 0) (progn (call-leaf raise c 9 0 codes) (set! rc 8)))))
                  (c-free r)))))
          (call-leaf leave c)
          (return rc))))

    ;; The calling thread's diagnostic, read without creating anything. This call builds no context, creates
    ;; no key and allocates no buffer, because a caller has to be able to read the shutdown diagnostic and
    ;; then unload the library. A thread with a buffer gets its own text. One without a buffer gets the
    ;; diagnostic shutdown wrote into the context, which covers a caller whose buffer couldn't be allocated,
    ;; and it gets empty text before any shutdown has happened. Shutdown writes that text once and later
    ;; shutdowns leave it alone, so a reader isn't looking at bytes another thread is writing. The getspecific
    ;; happens under the diagnostic mutex, because retirement mustn't delete the key underneath it.
    (def amm_last_error () -> (ptr u8) (attrs (visibility default))
      (let ((c c-ptr (call-leaf context-if-built)))
        (if (= c 0) (return (call-leaf empty)))
        (call-leaf err-lock-settled c)
        (let* ((p c-ptr (if (= (call-leaf get64 c 1552) 1) (c-getspecific (call-leaf get64 c 808)) 0))
               (written i64 (call-leaf get64 c 880)) (fallback i64 (call-leaf get64 c 1576)))
          (call-leaf err-unlock c)
          (cond ((and (!= p 0) (= (bit-and p 1) 0)) (return (ptr-cast (call-leaf at p 16) (ptr u8))))
                ((!= (bit-and p 1) 0) (return (call-leaf cold-text (shr p 1))))
                ((!= fallback 0) (return (call-leaf cold-text (- fallback 1))))
                ((= written 1) (return (ptr-cast (call-leaf at c 888) (ptr u8))))
                (t (return (call-leaf empty)))))))

    ;; The default limits by value, read back out of the record the leaf fills so the two can't drift.
    (def amm_limits_default () -> (c-struct AmmLimits (struct_size u32) (max_width u32) (max_height u32)
                                            (max_pixels u64) (max_bytes u64) (max_frames u32)
                                            (max_input_bytes u32) (max_output_bytes u32) (auto_orient u8))
      (attrs (visibility default))
      (local-buf l 48)
      (s-limits-default l)
      (return (load-u32 l 0) (load-u32 l 4) (load-u32 l 8) (load-u64 l 16) (load-u64 l 24)
              (load-u32 l 32) (load-u32 l 36) (load-u32 l 40) (at l 44)))

    ;; EXIF orientation of a TIFF payload. The length shrinks before it crosses as an i64, and the result
    ;; keeps only the byte the C prototype promises.
    (def amm_exif_tiff_orientation ((tiff c-ptr) (n usize)) -> i32 (attrs (visibility default))
      (return (bit-and (s-tiff tiff (if (u> n 65536) 65536 n)) 255)))

    ;; Encode admission where the argument vector couldn't be allocated. This leaf never sees the static
    ;; context, because its stack diagnostic would otherwise make the verifier reject a spilled context
    ;; pointer. It returns the status in the low byte and the cold row plus one above it, where zero there
    ;; means the warmed thread's buffer already has the exact text or there is no context to keep a row in.
    (def- encode-fallback-admit ((in (ptr u8)) (n usize) (w u32) (h u32) (pf u32) (fmt u32) (q i64) (lim c-ptr)
                                 (out c-ptr) (olen c-ptr) (err c-ptr) (keep-row i64)) -> i64
      (let ((cold i64 -1) (result i64 5))
        (alloca-fixed v (array i64 11)
          (ptr-put-i64! v 0 (ptr-addr in))
          (ptr-put-i64! v 1 n)
          (ptr-put-i64! v 2 w)
          (ptr-put-i64! v 3 h)
          (ptr-put-i64! v 4 pf)
          (ptr-put-i64! v 5 fmt)
          (ptr-put-i64! v 6 (bit-and q 255))
          (ptr-put-i64! v 7 lim)
          (ptr-put-i64! v 8 out)
          (ptr-put-i64! v 9 olen)
          (ptr-put-i64! v 10 (call-leaf profile))
          (local-buf limits 56)
          (local-buf diag 512)
          (let* ((extent i64 (s-admit v limits diag 3 (call-leaf profile) lim 48 out 8 olen 8)) (rc i64 5))
            (if (< extent 0)
              (progn
                (set! rc (- 0 extent))
                (if (!= err 0)
                  (s-copy-cstr err 512 diag)
                  (if (= keep-row 1)
                    (let ((row i64 8) (cand i64 1))
                      (while (<= cand 10)
                        (let* ((text c-ptr (table-ref cold-table cand)) (i i64 0) (same i64 1))
                          (while (and (= same 1) (< i 512))
                            (if (!= (at diag i) (ptr-load-u8 (ptr-cast (call-leaf at text 0) (ptr u8 mut)) i)) (set! same 0))
                            (if (= (at diag i) 0) (set! i 512) (set! i (+ i 1))))
                          (if (= same 1) (set! row cand)))
                        (set! cand (+ cand 1)))
                      (set! cold row)))))
              (progn
                (s-fail-prepared 3 out 8)
                (if (!= err 0)
                  (call-leaf oom err)
                  (if (= keep-row 1) (set! cold 0)))))
            (set! result rc)))
        (return (+ result (shl (+ cold 1) 8)))))

    ;; The caller around that admission, which owns entering, publishing a cold row and leaving. Keeping the
    ;; stack diagnostic in the admission leaf means this frame's address doesn't escape at all.
    (def- encode-fallback ((in (ptr u8)) (n usize) (w u32) (h u32) (pf u32) (fmt u32) (q i64) (lim c-ptr)
                           (out c-ptr) (olen c-ptr)) -> i32
      (let* ((c c-ptr (call-leaf context)) (in-call i64 (if (= c 0) 0 (call-leaf enter c)))
             (p c-ptr (if (= in-call 1) (c-getspecific (call-leaf get64 c 808)) 0))
             (err c-ptr (if (and (!= p 0) (= (bit-and p 1) 0)) (call-leaf at p 16) 0))
             (packed i64 (call-leaf encode-fallback-admit in n w h pf fmt q lim out olen err (if (= c 0) 0 1))))
        (if (!= (shr packed 8) 0) (call-leaf publish-cold c (- (shr packed 8) 1) in-call))
        (if (= in-call 1) (call-leaf leave c))
        (return (bit-and packed 255))))

    ;; Encode pixels. The leaf can't declare a uint8_t ** or a lone uint8_t, so the output slot crosses as an
    ;; address and quality keeps only its low byte, which is all a C caller defines. The argument vector is
    ;; heap memory because the IR verifier won't let a frame pointer cross the call into amm_run. When that
    ;; allocation fails, the stack vector goes through the same admission every other allocation failure
    ;; uses in oom-run, so the status, the output and the diagnostic all keep their usual ordering. A warmed
    ;; thread keeps the exact text in its buffer. The fallback makes no further heap allocation for a cold
    ;; thread: the context is static, admission and exact byte comparison use the stack, and the slot carries
    ;; the diagnostic row as an odd-tagged index. If the platform can't allocate its own thread-specific
    ;; storage there, publish-cold keeps the row in the static context instead.
    (def amm_encode ((in (ptr u8)) (n usize) (w u32) (h u32) (pf u32) (fmt u32) (q i64) (lim c-ptr) (out c-ptr)
                     (olen c-ptr)) -> i32 (attrs (visibility default))
      (let ((a c-ptr (c-calloc 1 88)))
        (if (= a 0)
          (return (call-leaf encode-fallback in n w h pf fmt q lim out olen)))
        (call-leaf put64 a 0 (ptr-addr in))
        (call-leaf put64 a 8 n)
        (call-leaf put64 a 16 w)
        (call-leaf put64 a 24 h)
        (call-leaf put64 a 32 pf)
        (call-leaf put64 a 40 fmt)
        (call-leaf put64 a 48 (bit-and q 255))
        (call-leaf put64 a 56 lim)
        (call-leaf put64 a 64 out)
        (call-leaf put64 a 72 olen)
        (call-leaf put64 a 80 (call-leaf profile))
        (let ((rc i64 (call-leaf amm_run 3 (ptr-cast a (ptr i64)) lim out 8 olen)))
          (c-free a)
          (return rc))))

    ;; Drain the worker and release the runtime. A failed teardown wins over the lifecycle result. The drain
    ;; doesn't depend on allocating this thread's error text, because the diagnostic forms on the stack first.
    ;; The first shutdown writes it into the context, and later shutdowns leave that text alone, so a clean
    ;; racer can't blank a failing teardown's diagnostic and a reader never sees bytes in motion. This caller
    ;; then reclaims its own node and marks the key retired. Leaving deletes the key where nothing else is
    ;; alive, and otherwise the last thread out does it from its destructor, without freeing live threads'
    ;; buffers from under them. Keep mode takes this same path: it keeps the runtime loaded, but the key, the
    ;; buffers and the worker still behave as they do in production.
    (def amm_shutdown () -> i32 (attrs (visibility default))
      (let ((c c-ptr (call-leaf context)))
        (if (= c 0) (return 5))
        (local-buf codes 16)
        (local-buf diag 512)
        (let* ((in-call i64 (call-leaf enter c))
               (err c-ptr (if (= in-call 1) (call-leaf error-text c) 0))
               (why i64 (call-leaf raise c 3 0 codes))
               (rc i64 (s-shutdown-outcome why (load-u64 codes 0) (load-u64 codes 8) diag)))
          (if (!= err 0) (s-copy-cstr err 512 diag))
          (call-leaf err-lock c)
          (if (= (call-leaf get64 c 880) 0)
            (progn (s-copy-cstr (call-leaf at c 888) 512 diag) (call-leaf put64 c 880 1)))
          (call-leaf put64 c 1576 0)
          (call-leaf put64 c 1560 1)
          (call-leaf err-unlock c)
          (if (= in-call 1)
            (let ((p c-ptr (c-getspecific (call-leaf get64 c 808))))
              (if (!= p 0) (c-setspecific (call-leaf get64 c 808) 0))
              (if (!= (bit-and p 1) 0)
                (progn (call-leaf err-lock c) (call-leaf put64 c 1568 (- (call-leaf get64 c 1568) 1)) (call-leaf err-unlock c))
                (if (!= p 0)
                  (progn (call-leaf err-lock c) (call-leaf unlink-node c p) (call-leaf err-unlock c) (c-free p))))
              (call-leaf leave c)))
          (return rc))))))
