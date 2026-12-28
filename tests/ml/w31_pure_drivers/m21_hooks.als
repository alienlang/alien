;;; tests/ml/w31_pure_drivers/m21_hooks.als
;;; State words and freestanding entry points of the m21 whitebox suites. A signal handler, a plain pthread body and a driver
;;; call that only records or injects a value need no Alien runtime, so they are leaves here. Driver hooks that also forward to
;;; the function they replaced are in m21_driver_hooks.aln. Every word is read and written by the suites through the bridge
;;; table, by the name and width it has here; expected values and verdicts live only in the suites.
;;;
;;; Build: --alien-s --allow-static-mut --verify-ir --allow-extern-leaf <the leaves below>, in every build: TSan does not see these leaves.

;; A borrowed slice is two C arguments, its address and its length. setjmp ignores the length, and siglongjmp takes it as the
;; value to return.
(extern-leaf c-setjmp "setjmp" ((env (slice u8 mut) :borrowed)) -> i64) ; saves the signal mask too in glibc and Darwin
(extern-leaf c-siglongjmp "siglongjmp" ((env-and-value (slice u8 mut) :borrowed)) -> i64)
(extern-leaf c-raise "raise" ((sig i64)) -> i64)
(extern-leaf c-yield "sched_yield" () -> i64)
(extern-leaf c-self "pthread_self" () -> i64)
(extern-leaf c-getspecific "pthread_getspecific" ((key i64)) -> i64)
(extern-leaf c-sigblock "sigblock" ((mask i64)) -> i64)
(extern-leaf c-lock "pthread_mutex_lock" ((m i64)) -> i64)
(extern-leaf c-unlock "pthread_mutex_unlock" ((m i64)) -> i64)
;; Private functions of the runtime under test; the runner makes these names global in its object.
(extern-leaf guard-install "guard_sigbus_init" () -> i64)
(extern-leaf guard-remove "guard_sigbus_uninstall" () -> i64)
(extern-leaf call-enter "ffi_lock" () -> i64)
(extern-leaf call-leave "ffi_unlock" () -> i64)

;; Function pointers a hook replaced, counters, fault switches and recorded values.
(static-i64 g_c6b_mod_unload_orig 0 :export)
(static-u32 g_c6b_mod_unload_calls 0 :export)
(static-i64 g_c6b_mod_load_orig 0 :export)
(static-u32 g_c6b_mod_load_calls 0 :export)
(static-i64 g_c6b_memset_orig 0 :export)
(static-u8 g_c6b_memset_fail 0 :export)
(static-i64 g_c6b_wu_orig_launch 0 :export)
(static-i64 g_c6b_wu_orig_sync 0 :export)
(static-i64 g_c6b_wu_rt 0 :export)
(static-i64 g_c6b_wu_pl 0 :export)
(static-u32 g_c6b_wu_syncs_before_eager 0 :export)
(static-u32 g_c6b_wu_active_at_sync 4294967295 :export)
(static-u32 g_c6b_wu_active_at_eager 4294967295 :export)
(static-u8 g_c6b_wu_failed 0 :export)
(static-u8 g_c6b_wu_eager_launched 0 :export)
(static-u8 g_c6b_wu_fail_drain_sync 0 :export)
(static-i64 g_c6b_psn_orig_ev_sync 0 :export)
(static-i64 g_c6b_psn_orig_alloc 0 :export)
(static-i64 g_c6b_psn_orig_memset 0 :export)
(static-i64 g_c6b_psn_orig_memset32 0 :export)
(static-i64 g_c6b_psn_orig_launch 0 :export)
(static-u8 g_c6b_psn_armed 0 :export)
(static-u32 g_c6b_psn_drv_calls 0 :export)
(static-i64 g_c6b_q_orig_alloc 0 :export)
(static-i64 g_c6b_q_orig_free 0 :export)
(static-i64 g_c6b_q_orig_ginst 0 :export)
(static-i64 g_c6b_q_orig_gexec_free 0 :export)
(static-i64 g_c6b_q_orig_mod_load 0 :export)
(static-i64 g_c6b_q_orig_mod_unload 0 :export)
(static-buf g_c6b_q_dev 2048 :align 8 :export)
(static-buf g_c6b_q_exec 2048 :align 8 :export)
(static-buf g_c6b_q_mod 2048 :align 8 :export)
(static-u32 g_c6b_q_dev_n 0 :export)
(static-u32 g_c6b_q_exec_n 0 :export)
(static-u32 g_c6b_q_mod_n 0 :export)
(static-u8 g_c6b_q_overflow 0 :export)
(static-i64 g_c6b_ext_orig_mod_load 0 :export)
(static-i64 g_c6b_ext_orig_mod_unload 0 :export)
(static-i64 g_c6b_ext_orig_mem_free 0 :export)
(static-u32 g_c6b_ext_mod_loads 0 :export)
(static-u32 g_c6b_ext_mod_unloads 0 :export)
(static-u32 g_c6b_ext_mem_frees 0 :export)
(static-buf g_c6b_ext_poison_mods 128 :align 8 :export)
(static-buf g_c6b_ext_poison_awq 32 :align 8 :export)
(static-u32 g_c6b_ext_poison_nmods 0 :export)
(static-u32 g_c6b_ext_poison_nawq 0 :export)
(static-u32 g_c6b_ext_poison_hits 0 :export)
(static-i64 g_c6b_tbf_fail_fn 0 :export)
(static-u32 g_c6b_tbf_launches 0 :export)
(static-buf g_c6b_arena 65536 :align 8 :export)
(static-u32 g_c6b_arena_n 0 :export)
(static-u32 g_c6b_bus_hits 0 :atomic :export)
(static-u32 g_c6b_bus_usr1 0 :atomic :export)
(static-u32 g_c6b_bus_state 0 :atomic :export)
(static-u32 g_c6b_bus_cycles 0 :atomic :export)
(static-u32 g_c6b_bus_chained 0 :atomic :export)
(static-u32 g_c6b_bus_failed 0 :atomic :export)
(static-u32 g_c6b_bus_code 0 :export)
(static-i64 g_c6b_bus_addr 0 :export)
(static-i64 g_c6b_w31d_orig_alloc 0 :export)
(static-i64 g_c6b_w31d_orig_free 0 :export)
(static-i64 g_c6b_w31d_orig_exch_mode 0 :export)
(static-i64 g_c6b_w31d_orig_end_cap 0 :export)
(static-i64 g_c6b_w31d_orig_get_cap 0 :export)
(static-i64 g_c6b_w31d_orig_stream_sync 0 :export)
(static-i64 g_c6b_w31d_orig_event_sync 0 :export)
(static-i64 g_c6b_w31d_orig_launch 0 :export)
(static-i64 g_c6b_w31d_orig_ev_record 0 :export)
(static-i64 g_c6b_w31d_orig_stream_destroy 0 :export)
(static-i64 g_c6b_w31d_active_rt 0 :export)
(static-buf g_c6b_w31d_recs 8192 :align 8 :export)
(static-u32 g_c6b_w31d_nrecs 0 :export)
(static-u32 g_c6b_w31d_live_allocs 0 :export)
(static-u32 g_c6b_w31d_double_frees 0 :export)
(static-u32 g_c6b_w31d_midcap_frees 0 :export)
(static-u32 g_c6b_w31d_alloc_calls 0 :export)
(static-u32 g_c6b_w31d_fail_allocs 0 :export)
(static-i64 g_c6b_w31d_fail_free_ptr 0 :export)
(static-u8 g_c6b_w31d_withhold_free 0 :export)
(static-buf g_c6b_w31d_withheld 1024 :align 8 :export)
(static-u32 g_c6b_w31d_n_withheld 0 :export)
(static-u32 g_c6b_w31d_exch_calls 0 :export)
(static-u32 g_c6b_w31d_exch_fail_on 0 :export)
(static-u32 g_c6b_w31d_stream_sync_calls 0 :export)
(static-u32 g_c6b_w31d_event_sync_calls 0 :export)
(static-u32 g_c6b_w31d_post_endcap_frees 0 :export)
(static-u32 g_c6b_w31d_post_endcap_syncs 0 :export)
(static-u32 g_c6b_w31d_fail_launch_in_cap 0 :export)
(static-i64 g_c6b_w31d_synth_next 0 :export)
(static-u32 g_c6b_w31d_synth_free_calls 0 :export)
(static-u32 g_c6b_w31d_exec_destroy_calls 0 :export)
(static-u32 g_c6b_w31d_end_cap_mode 0 :export)
(static-u32 g_c6b_w31d_end_cap_calls 0 :export)
(static-u32 g_c6b_w31d_cap_info_status 1 :export)
(static-i64 g_c6b_w31d_cap_stuck_stream 0 :export)
(static-u32 g_c6b_w31d_cap_info_rc 0 :export)
(static-buf g_c6b_w31d_rejoined_streams 256 :align 8 :export)
(static-u32 g_c6b_w31d_n_rejoined 0 :export)
(static-u32 g_c6b_w31d_nccl_ag_calls 0 :export)
(static-u32 g_c6b_w31d_nccl_abort_calls 0 :export)
(static-u32 g_c6b_w31d_nccl_destroy_calls 0 :export)
(static-u32 g_c6b_w31d_nccl_ag_op 0 :export)
(static-i64 g_c6b_w31d_lora_dequant_scratch 0 :export)
(static-i64 g_c6b_w31d_lora_gemm_scratch 0 :export)
(static-i64 g_c6b_w31d_lora_last_ws 0 :export)
(static-u32 g_c6b_w31d_lora_gemm_calls 0 :export)
(static-u32 g_c6b_w31d_lora_simt_launches 0 :export)
(static-u32 g_c6b_w31d_lora_tc_launches 0 :export)
(static-i64 g_c6b_w31d_lora_fn_dequant 0 :export)
(static-i64 g_c6b_w31d_lora_fn_project 0 :export)
(static-i64 g_c6b_w31d_lora_fn_linear 0 :export)
(static-i64 g_c6b_w31d_destroy_check_pa 0 :export)
(static-i64 g_c6b_w31d_destroy_check_kv 0 :export)
(static-u32 g_c6b_w31d_destroy_calls 0 :export)
(static-u32 g_c6b_w31d_destroy_pa_nsws 4294967295 :export)
(static-u32 g_c6b_w31d_destroy_kv_nsws 4294967295 :export)
(static-u32 g_c6b_w31d_staging_calls 0 :export)
(static-u32 g_c6b_w31d_cublas_destroy_calls 0 :export)
(static-u32 g_c6b_w31d_cublaslt_destroy_calls 0 :export)
(static-u32 g_c6b_w31d_host_unreg_calls 0 :export)
(static-u32 g_c6b_w31d_host_free_calls 0 :export)
(static-u32 g_c6b_w31d_mod_unload_calls 0 :export)
(static-u32 g_c6b_w31d_ev_destroy_calls 0 :export)
(static-u32 g_c6b_w31d_stream_destroy_calls 0 :export)

;; What the signal leaves need to know about this host, set once by c6b_bus_setup.
(static-i64 bus-signal 0 :atomic)
(static-i64 usr1-signal 0 :atomic)
(static-i64 code-offset 0 :atomic)
(static-i64 addr-offset 0 :atomic)
(static-i64 guard-mutex 0 :atomic)
(static-i64 depth-key 0 :atomic)
(static-i64 depth-offset 0 :atomic)
(static-buf bus-env 1024 :align 16)
(static-u8 probe-byte 0)

;; Typed views of an address handed over by C.
(def- p64 ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- p32 ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))

;; Loads one 64-bit word.
(def- get64 ((p i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf p64 p) (return (ptr-load-u64 a z))))

;; Stores one 64-bit word.
(def- put64 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf p64 p) (ptr-put-u64! a z v) (return 0)))

;; Loads one C int as its unsigned 32 bits.
(def- get32 ((p i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (z i64)) (call-leaf p32 p) (return (ptr-load-u32 a z))))

;; Stores the low 32 bits of v.
(def- put32 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (z i64)) (call-leaf p32 p) (ptr-put-u32! a z (bit-and v 0xffffffff)) (return 0)))

;; One more than counter value v, as a C int.
(def- next ((v i64)) -> i64 (return (bit-and (+ v 1) 0xffffffff)))

;; ---- SIGBUS handlers and thread bodies ----

;; Records the host's signal numbers and siginfo_t offsets, the runtime's guard mutex, and where this program keeps the runtime's
;; per-thread handler depth: at a fixed distance from pthread_self() when key is negative, else at an offset inside the block that
;; pthread_getspecific(key) returns.
(def c6b_bus_setup ((sigbus i64) (sigusr1 i64) (code i64) (addr i64) (mutex i64) (key i64) (depth i64)) -> i64
  (static-atomic-store! bus-signal sigbus)
  (static-atomic-store! usr1-signal sigusr1)
  (static-atomic-store! code-offset code)
  (static-atomic-store! addr-offset addr)
  (static-atomic-store! guard-mutex mutex)
  (static-atomic-store! depth-key key)
  (static-atomic-store! depth-offset depth)
  (return 0))

;; True (1) when the runtime's handler is below the caller on this thread.
(def- in-runtime-handler () -> i64
  (let* ((key i64 (static-atomic-load depth-key)) (block i64 (if (< key 0) (call-leaf c-self) (call-leaf c-getspecific key))))
    (if (= block 0) (return 0))
    (let ((d i64 (call-leaf get32 (+ block (static-atomic-load depth-offset)))))
      (return (if (and (> d 0) (< d 0x80000000)) 1 0)))))

;; Acquire load of a control word, sign-extended.
(def c6b_word_load ((p i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (z i64)) (call-leaf p32 p)
    (return (sar (shl (atomic-load-u32 a z :acquire) 32) 32))))

;; Release store to a control word.
(def c6b_word_store ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (z i64)) (call-leaf p32 p)
    (atomic-store-u32! a z (bit-and v 0xffffffff) :release)
    (return 0)))

;; Host handler that records the kernel's siginfo and leaves through siglongjmp.
(def c6b_bus_jump ((sig i64) (si i64) (uc i64)) -> i64
  (static-set! g_c6b_bus_code (if (= si 0) 0xfffffc19 (call-leaf get32 (+ si (static-atomic-load code-offset)))))
  (static-set! g_c6b_bus_addr (if (= si 0) 0 (call-leaf get64 (+ si (static-atomic-load addr-offset)))))
  (let ((env-and-1 (slice u8 mut) (slice-sub bus-env 0 1)))
    (return (call-leaf c-siglongjmp env-and-1))))

;; 1 when signal sig, below 32, is blocked on this thread. sigblock(0) blocks nothing and returns the mask as an int, so the
;; handler needs no sigset_t, which would have to be shared by the threads that take signals at once.
(def- blocked ((sig i64)) -> i64
  (return (bit-and (shr (call-leaf c-sigblock 0) (- sig 1)) 1)))

;; Host handler that returns: it records whether SIGUSR1 is blocked, whether the runtime's handler called it, and the delivery.
(def c6b_bus_count ((sig i64) (si i64) (uc i64)) -> i64
  (if (= (call-leaf blocked (static-atomic-load usr1-signal)) 1) (static-atomic-store! g_c6b_bus_usr1 1))
  (if (= (call-leaf in-runtime-handler) 1) (static-atomic-xadd! g_c6b_bus_chained 1))
  (static-atomic-xadd! g_c6b_bus_hits 1)
  (return 0))

;; Reads the byte at p: 1 when c6b_bus_jump caught a fault. The byte is stored, because Valgrind drops a load nobody uses.
(def c6b_bus_probe ((p i64)) -> i64
  (if (!= (bit-and (call-leaf c-setjmp bus-env) 0xffffffff) 0) (return 1))
  (let ((s (slice u8) (slice-from-addr p 1)))
    (static-set! probe-byte (mmio-load-u8 s 0)))
  (return 0))

;; Thread body: raises SIGBUS until the control word changes.
(def c6b_bus_raiser ((arg i64)) -> i64
  (while (= (static-atomic-load g_c6b_bus_state) 0) (call-leaf c-raise (static-atomic-load bus-signal)))
  (return arg))

;; Thread body: installs and removes the runtime's guard until the control word changes, counting the cycles in which both
;; succeeded and those in which one failed.
(def c6b_bus_toggler ((arg i64)) -> i64
  (while (= (static-atomic-load g_c6b_bus_state) 0)
    (let ((ok i64 (bit-and (call-leaf guard-install) 255)))
      (if (!= ok 0)
        (progn
          (call-leaf c-yield) ; lets the raising thread in while the guard is installed
          (set! ok (bit-and (call-leaf guard-remove) 255))))
      (if (!= ok 0) (static-atomic-xadd! g_c6b_bus_cycles 1) (static-atomic-xadd! g_c6b_bus_failed 1))))
  (return arg))

;; Thread body: holds the guard mutex, and the entry lock too when in-call is not 0, while the control word is 1.
(def c6b_bus_holder ((in-call i64)) -> i64
  (if (!= in-call 0) (call-leaf call-enter))
  (call-leaf c-lock (static-atomic-load guard-mutex))
  (static-atomic-store! g_c6b_bus_state 1)
  (while (!= (static-atomic-load g_c6b_bus_state) 2) (call-leaf c-yield))
  (call-leaf c-unlock (static-atomic-load guard-mutex))
  (if (!= in-call 0) (call-leaf call-leave))
  (return 0))

;; Overwrites 4 KiB of the C stack with a pattern that starts at fill.
(def c6b_bus_stir ((fill i64)) -> i64
  (local-buf junk 4096)
  (let ((i i64 0))
    (while (< i 4096)
      (mmio-put-u8! junk i (bit-and (+ fill i) 255))
      (set! i (+ i 1)))
    (return 0)))

;; ---- Driver calls that only record or inject ----

;; cuEventSynchronize that fails and arms the driver-call counter.
(def c6b_psn_ev_sync ((ev i64)) -> i64 (static-set! g_c6b_psn_armed 1) (return 999))

;; Distributed stream sync that fails once the warm-up fault has fired.
(def c6b_wu_fail_dist_sync ((st i64) (wait-all i64) (sync-all i64) (ec i64) (eb i64) (esz i64)) -> i64
  (return (if (= (static-get g_c6b_wu_failed) 0) 1 0)))

;; cuEventCreate that fails.
(def c6b_ext_fail_event_create ((ev i64) (flags i64)) -> i64 (return 1))

;; cuLaunchKernel that counts launches and fails for one function.
(def c6b_tbf_launch ((fn i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (s i64) (params i64) (extra i64)) -> i64
  (static-set! g_c6b_tbf_launches (call-leaf next (static-get g_c6b_tbf_launches)))
  (return (if (= fn (static-get g_c6b_tbf_fail_fn)) 700 0)))

;; cuMemsetD32Async that does nothing.
(def c6b_tbf_memset32 ((d i64) (v i64) (n i64) (s i64)) -> i64 (return 0))

;; cuMemcpyHtoDAsync_v2 and cuMemcpyHtoD_v2 that only count.
(def c6b_w31d_count_htod_async ((dst i64) (src i64) (n i64) (s i64)) -> i64
  (static-set! g_c6b_w31d_staging_calls (call-leaf next (static-get g_c6b_w31d_staging_calls)))
  (return 0))
(def c6b_w31d_count_htod ((dst i64) (src i64) (n i64)) -> i64
  (static-set! g_c6b_w31d_staging_calls (call-leaf next (static-get g_c6b_w31d_staging_calls)))
  (return 0))

;; Handle destructors that only count.
(def c6b_w31d_mock_cublas_destroy ((h i64)) -> i64
  (static-set! g_c6b_w31d_cublas_destroy_calls (call-leaf next (static-get g_c6b_w31d_cublas_destroy_calls)))
  (return 0))
(def c6b_w31d_mock_cublaslt_destroy ((h i64)) -> i64
  (static-set! g_c6b_w31d_cublaslt_destroy_calls (call-leaf next (static-get g_c6b_w31d_cublaslt_destroy_calls)))
  (return 0))
(def c6b_w31d_synth_free ((p i64)) -> i64
  (static-set! g_c6b_w31d_synth_free_calls (call-leaf next (static-get g_c6b_w31d_synth_free_calls)))
  (return 0))
(def c6b_w31d_synth_exec_destroy ((e i64)) -> i64
  (static-set! g_c6b_w31d_exec_destroy_calls (call-leaf next (static-get g_c6b_w31d_exec_destroy_calls)))
  (return 0))
(def c6b_w31d_mock_nccl_abort ((comm i64)) -> i64
  (static-set! g_c6b_w31d_nccl_abort_calls (call-leaf next (static-get g_c6b_w31d_nccl_abort_calls)))
  (return 0))
(def c6b_w31d_mock_nccl_destroy ((comm i64)) -> i64
  (static-set! g_c6b_w31d_nccl_destroy_calls (call-leaf next (static-get g_c6b_w31d_nccl_destroy_calls)))
  (return 0))
(def c6b_w31d_mock_host_unreg ((p i64)) -> i64
  (static-set! g_c6b_w31d_host_unreg_calls (call-leaf next (static-get g_c6b_w31d_host_unreg_calls)))
  (return 0))
(def c6b_w31d_mock_host_free ((p i64)) -> i64
  (static-set! g_c6b_w31d_host_free_calls (call-leaf next (static-get g_c6b_w31d_host_free_calls)))
  (return 0))
(def c6b_w31d_mock_mod_unload ((m i64)) -> i64
  (static-set! g_c6b_w31d_mod_unload_calls (call-leaf next (static-get g_c6b_w31d_mod_unload_calls)))
  (return 0))
(def c6b_w31d_mock_ev_destroy ((e i64)) -> i64
  (static-set! g_c6b_w31d_ev_destroy_calls (call-leaf next (static-get g_c6b_w31d_ev_destroy_calls)))
  (return 0))
(def c6b_w31d_mock_stream_destroy ((s i64)) -> i64
  (static-set! g_c6b_w31d_stream_destroy_calls (call-leaf next (static-get g_c6b_w31d_stream_destroy_calls)))
  (return 0))

;; cuMemAlloc_v2 that hands out synthetic addresses 256 bytes apart.
(def c6b_w31d_synth_alloc ((out i64) (bytes i64)) -> i64
  (static-set! g_c6b_w31d_synth_next (+ (static-get g_c6b_w31d_synth_next) 256))
  (if (!= out 0) (call-leaf put64 out (+ 0x570c0000 (static-get g_c6b_w31d_synth_next))))
  (return 0))

;; cuStreamGetCaptureInfo_v2 with an injected result, and either one stuck stream or one status for all.
(def c6b_w31d_mock_get_cap_info ((s i64) (status i64) (id i64) (graph i64) (deps i64) (ndeps i64)) -> i64
  (if (!= (static-get g_c6b_w31d_cap_info_rc) 0) (return (static-get g_c6b_w31d_cap_info_rc)))
  (if (!= status 0)
    (if (!= (static-get g_c6b_w31d_cap_stuck_stream) 0)
      (call-leaf put32 status (if (= s (static-get g_c6b_w31d_cap_stuck_stream)) 1 0))
      (call-leaf put32 status (static-get g_c6b_w31d_cap_info_status))))
  (if (!= id 0) (call-leaf put64 id 1))
  (return 0))

;; cublasSetMathMode, and cublasSetWorkspace_v2 that records the workspace.
(def c6b_w31d_mock_set_math ((h i64) (mode i64)) -> i64 (return 0))
(def c6b_w31d_mock_set_ws ((h i64) (ws i64) (bytes i64)) -> i64 (static-set! g_c6b_w31d_lora_last_ws ws) (return 0))

;; cublasGemmEx, whose eighth argument is matrix A: counts calls and records the A of the first. The caller passes eleven more
;; arguments, which both C ABIs let a callee ignore.
(def c6b_w31d_mock_gemm_ex ((h i64) (ta i64) (tb i64) (m i64) (n i64) (k i64) (alpha i64) (a-mat i64)) -> i64
  (if (= (static-get g_c6b_w31d_lora_gemm_calls) 0) (static-set! g_c6b_w31d_lora_gemm_scratch a-mat))
  (static-set! g_c6b_w31d_lora_gemm_calls (call-leaf next (static-get g_c6b_w31d_lora_gemm_calls)))
  (return 0))

;; cuLaunchKernel of the LoRA path: sorts launches by kernel and records the scratch pointer (argument 3) of the dequantizer.
(def c6b_w31d_mock_lora_launch ((fn i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (s i64) (params i64)
                                (extra i64)) -> i64
  (if (and (= fn (static-get g_c6b_w31d_lora_fn_dequant)) (!= params 0))
    (let ((cell i64 (call-leaf get64 (+ params 24))))
      (if (!= cell 0)
        (progn
          (static-set! g_c6b_w31d_lora_dequant_scratch (call-leaf get64 cell))
          (static-set! g_c6b_w31d_lora_tc_launches (call-leaf next (static-get g_c6b_w31d_lora_tc_launches)))
          (return 0)))))
  (if (or (= fn (static-get g_c6b_w31d_lora_fn_project)) (= fn (static-get g_c6b_w31d_lora_fn_linear)))
    (static-set! g_c6b_w31d_lora_simt_launches (call-leaf next (static-get g_c6b_w31d_lora_simt_launches)))
    (static-set! g_c6b_w31d_lora_tc_launches (call-leaf next (static-get g_c6b_w31d_lora_tc_launches))))
  (return 0))
