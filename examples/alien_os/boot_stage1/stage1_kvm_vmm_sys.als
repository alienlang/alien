;;; examples/alien_os/boot_stage1/stage1_kvm_vmm_sys.als -- Zero-libc Typed Alien-S Linux syscall
;;; leaves for the Stage 1 /dev/kvm VMM: ioctl, openat, and a handler-free SIGALRM boot watchdog.
;;;
;;; Built with `build/alien --alien-s --target x86-64-linux --allow-syscall` and verified with
;;; `alien-ir-verify --strict-unpriv --allow-syscall`. Every leaf returns the raw kernel result (-errno).

;; Raw SYS_ioctl (16).
(def s1_sys_ioctl ((fd i64) (req i64) (arg i64)) -> i64
  (return (linux-syscall 16 fd req arg)))

;; Raw SYS_openat (257) relative to the current directory (AT_FDCWD = -100).
(def s1_sys_open ((path (ptr u8)) (flags i64) (mode i64)) -> i64
  (return (linux-syscall 257 -100 path flags mode)))

;; Arm the watchdog without a signal handler: block SIGALRM (mask bit 13) on this thread via
;; SYS_rt_sigprocmask (14), saving the old mask at st[8..16), then unblock it only inside KVM_RUN via
;; KVM_SET_SIGNAL_MASK (0x4004ae8b), so an expired timer makes every later KVM_RUN return -EINTR.
;; st[0..64) is caller-owned scratch at address st_addr. Returns 0, or -errno with the old mask restored.
(def s1_watchdog_arm ((st (slice u8 mut)) (st_addr i64) (vcpu_fd i64)) -> i64
  (if (or (< (len st) 64) (= st_addr 0)) (return -22))
  (put-u64! st 0 8192)
  (let ((rc i64 (linux-syscall 14 0 st_addr (+ st_addr 8) 8)))
    (if (< rc 0) (return rc)))
  (put-u32! st 16 8)
  (put-u64! st 20 (bit-and (load-u64 st 8) (bit-not 8192)))
  (let ((rc i64 (linux-syscall 16 vcpu_fd 1074048651 (+ st_addr 16))))
    (if (< rc 0)
      (let ((_r i64 (linux-syscall 14 2 (+ st_addr 8) 0 8)))
        (return rc))))
  (return 0))

;; Finish the watchdog after the interval timer is disarmed: consume any pending SIGALRM with a zero-timeout
;; SYS_rt_sigtimedwait (128) until -EAGAIN, then restore the saved mask. Returns 1 iff it had expired, else 0.
;; On any other drain error returns -errno and leaves SIGALRM blocked: unblocking a pending one would be fatal.
(def s1_watchdog_finish ((st (slice u8 mut)) (st_addr i64)) -> i64
  (if (or (< (len st) 64) (= st_addr 0)) (return -22))
  (put-u64! st 0 8192)
  (put-u64! st 32 0)
  (put-u64! st 40 0)
  (let ((fired i64 0)
        (rc i64 -4))
    (while (or (= rc -4) (= rc 14))
      (set! rc (linux-syscall 128 st_addr 0 (+ st_addr 32) 8))
      (if (= rc 14) (set! fired 1)))
    (if (!= rc -11) (return (if (< rc 0) rc -22)))
    (set! rc (linux-syscall 14 2 (+ st_addr 8) 0 8))
    (return (if (< rc 0) rc fired))))
