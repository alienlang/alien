;;; tests/os/boot/watchdog_race_shim.als -- LD_PRELOAD shim that forces the watchdog race of run_os_boot_test.aln.
;;; Before the first KVM_RUN it cancels the pending watchdog alarm and raises SIGALRM synchronously, so the handler runs
;;; after the stop check of the launcher but before the guest entry. Every ioctl then goes to the kernel through syscall(2),
;;; which sets errno as the ioctl function of libc does. x86-64 only, like the launcher.

(extern-leaf c-syscall "syscall" ((nr i64) (fd i32) (req i64) (arg i64)) -> i64)
(extern-leaf c-alarm "alarm" ((secs u32)) -> void)
(extern-leaf c-write "write" ((fd i32) (text i64) (n i64)) -> void)
(extern-leaf c-raise "raise" ((sig i32)) -> void)

(const-cstr note "race-shim: fired\n")
(const-ptr-table addrs ((const-addr note)))
;; 1 once the race has been forced.
(static-i64 fired 0)

;; int ioctl(int, unsigned long, ...). 0xae80 is KVM_RUN (pinned by check_uapi_pins.aln) and 14 is SIGALRM.
(def ioctl ((fd i32) (req i64) (arg i64)) -> i32
  (if (and (= req 0xae80) (= (static-get fired) 0))
    (progn
      (static-set! fired 1)
      (call-leaf c-alarm 0)
      (call-leaf c-write 2 (table-ref addrs 0) 17)
      (call-leaf c-raise 14)))
  (return (call-leaf c-syscall 16 fd req arg)))
