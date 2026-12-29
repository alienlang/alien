;;; tests/multi_target/ffi/ffi_b_drivers/r15_gs_host.als -- Freestanding Typed Alien-S host for C1-actor-extern-c-sees-host-gs
;;; (zero Alien runtime on host thread so ARCH_SET_GS marker stays untouched across al_host_gs and al_actor_gs).
;;; Calls into the library go through the guard_* entries of asm_guards.aln, which check the callee-saved registers.

(extern-leaf sut_init "sut_lib_init" () -> i64)
(extern-leaf sut_detach "sut_lib_thread_detach" () -> i64)
(extern-leaf sut_shutdown "sut_lib_shutdown" () -> i64)
(extern-leaf al_actor_gs "guard_al_actor_gs" () -> u64)
(extern-leaf al_host_gs "guard_al_host_gs" () -> u64)

(static-buf g_marker 64 :align 16)
(static-buf g_gs_slot 8 :align 8)
(static-buf g_ok_msg 8 :align 8)
(static-data g_gs_ptrs (array u64 3) ((static-addr g_marker) (static-addr g_gs_slot) (static-addr g_ok_msg)) :ro)

;; Read current thread %gs base via Linux x86-64 SYS_arch_prctl (158), ARCH_GET_GS (0x1004 = 4100).
(def c_get_gs () -> u64
  (put-u64! g_gs_slot 0 0)
  (let ((_r i64 (linux-syscall 158 4100 (at g_gs_ptrs 1))))
    (return (load-u64 g_gs_slot 0))))

;; Host main (linked via -Wl,--defsym=main=r15_gs_main): verify host & actor extern-c calls see ARCH_SET_GS marker.
(def r15_gs_main () -> i64
  (if (!= (bit-and (call-leaf sut_init) 0xffffffff) 0) (return 1))
  (let* ((marker u64 (at g_gs_ptrs 0))
         (_s1 i64 (linux-syscall 158 4097 marker))
         (h u64 (call-leaf al_host_gs))
         (a u64 (call-leaf al_actor_gs))
         (a2 u64 (call-leaf al_actor_gs))
         (after u64 (call-leaf c_get_gs))
         (_s0 i64 (linux-syscall 158 4097 0)))
    (if (or (!= h marker) (!= a marker) (!= a2 marker) (!= after marker))
      (return 2))
    (if (!= (bit-and (call-leaf sut_detach) 0xffffffff) 0) (return 3))
    (if (!= (bit-and (call-leaf sut_shutdown) 0xffffffff) 0) (return 4))
    ;; "GS_OK\n" = 71, 83, 95, 79, 75, 10
    (put-u8! g_ok_msg 0 71)
    (put-u8! g_ok_msg 1 83)
    (put-u8! g_ok_msg 2 95)
    (put-u8! g_ok_msg 3 79)
    (put-u8! g_ok_msg 4 75)
    (put-u8! g_ok_msg 5 10)
    (let ((_w i64 (linux-syscall 1 1 (at g_gs_ptrs 2) 6)))
      (return 0))))
