;; Test syscall leaves: alarm arming, vector counting, and direct PAL checks.
;; The PAL leaves only null-check their context, so the probe forges a pointer
;; from a small nonzero word for mmap and then uses the mapped page itself.

;; Supply a real process identifier to the GC role.
(def linux_role_test_getpid () -> i64 (return (linux-syscall 172)))

;; Borrow a readable word pointer from a mapped address.
(def- addr-to-i64ro ((addr i64)) -> (values (ptr i64) i64)
  (return (values addr 0)))

;; Count the whole vector, or only the injected W57E environment entries.
(def linux_count_vec ((vec i64) (injected_only i64)) -> i64
  (if (<= vec 0) (return -1))
  (let-mv ((p (ptr i64)) (d i64)) (call-leaf addr-to-i64ro vec)
    (let ((n i64 0) (count i64 0))
      (while (and (< n 200000) (!= (ptr-load-i64 p n) 0))
        (let ((entry i64 (ptr-load-i64 p n)))
          (if (= injected_only 0)
            (set! count (+ count 1))
            (let ((prefix (slice u8) (slice-from-addr entry 4)))
              (if (and (= (at prefix 0) 87) (= (at prefix 1) 53)
                       (= (at prefix 2) 55) (= (at prefix 3) 69))
                (set! count (+ count 1))))))
        (set! n (+ n 1)))
      (if (!= (ptr-load-i64 p n) 0) (return -2))
      (return count))))

;; Count delivered SIGALRM signals.
(static-i64 linux_alarm_count_v 0)

;; Record one alarm without allocating or issuing a syscall.
(def linux_alarm_handler ((sig i64)) -> void
  (static-set! linux_alarm_count_v (+ (static-get linux_alarm_count_v) 1))
  (return))

;; Restore the interrupted context through rt_sigreturn.
(def linux_alarm_restorer () -> void
  (let ((r i64 (linux-syscall 139)))
    (return)))

;; Store handler addresses for rt_sigaction.
(const-ptr-table LINUX_ALARM_ADDRS ((leaf-addr linux_alarm_handler) (leaf-addr linux_alarm_restorer)))

;; Borrow a writable unsigned word pointer for kernel structs.
(def- addr-to-u64mut ((addr i64)) -> (values (ptr u64 mut) i64)
  (return (values addr 0)))

;; Arm SIGALRM without SA_RESTART so a blocked write receives EINTR.
(def linux_arm_alarm ((period_us i64)) -> i64
  (if (<= period_us 0) (return -22))
  (let ((page i64 (linux-syscall 222 0 4096 3 34 -1 0)))
    (if (<= page 0) (return -12))
    (let-mv ((sa (ptr u64 mut)) (d0 i64)) (call-leaf addr-to-u64mut page)
      (let ((h i64 (table-ref LINUX_ALARM_ADDRS 0)))
        (let ((r i64 (table-ref LINUX_ALARM_ADDRS 1)))
          (ptr-put-u64! sa 0 h)
          (ptr-put-u64! sa 1 67108864)
          (ptr-put-u64! sa 2 r)
          (ptr-put-u64! sa 3 0)
          (let ((rc i64 (linux-syscall 134 14 page 0 8)))
            (if (!= rc 0) (return rc))
            (let-mv ((it (ptr u64 mut)) (d1 i64)) (call-leaf addr-to-u64mut (+ page 64))
              (ptr-put-u64! it 0 0)
              (ptr-put-u64! it 1 period_us)
              (ptr-put-u64! it 2 0)
              (ptr-put-u64! it 3 period_us)
              (let ((rc2 i64 (linux-syscall 103 0 (+ page 64) 0)))
                (return rc2)))))))))

;; Expose the number of delivered alarms to the role.
(def linux_alarm_count () -> i64
  (return (static-get linux_alarm_count_v)))

(extern-leaf alienos_pal_mmap ((ctx (ptr i64 mut)) (size i64) (sp i64)) -> i64)
(extern-leaf alienos_pal_munmap ((ctx (ptr i64 mut)) (addr i64) (size i64) (sp i64)) -> i64)
(extern-leaf alienos_pal_mprotect ((ctx (ptr i64)) (addr i64) (size i64) (prot i64)) -> i64)

;; Borrow a writable word pointer for the PAL context.
(def- addr-to-i64mut ((addr i64)) -> (values (ptr i64 mut) i64)
  (return (values addr 0)))

;; Check W^X and that interior holes without a whole page return -22 unchanged.
(def linux_pal_probe () -> i64
  (let-mv ((dctx (ptr i64 mut)) (d0 i64)) (call-leaf addr-to-i64mut 8)
    (let ((page i64 (call-leaf alienos_pal_mmap dctx 4096 8)))
      (if (<= page 0) (return 1))
      (let-mv ((rctx (ptr i64)) (d1 i64)) (call-leaf addr-to-i64ro page)
        (if (!= (call-leaf alienos_pal_mprotect rctx page 4096 4) -13) (return 2))
        (if (!= (call-leaf alienos_pal_mprotect rctx page 4096 1) 0) (return 3))
        (if (!= (call-leaf alienos_pal_mprotect rctx page 4096 3) 0) (return 4))
        (let-mv ((ctx (ptr i64 mut)) (d2 i64)) (call-leaf addr-to-i64mut page)
          (if (!= (call-leaf alienos_pal_munmap ctx (+ page 100) 100 8) -22) (return 5))
          (let ((big i64 (call-leaf alienos_pal_mmap ctx 12288 8)))
            (if (<= big 0) (return 6))
            (if (!= (call-leaf alienos_pal_munmap ctx (+ big 100) 12000 8) 0) (return 7))
            (if (!= (call-leaf alienos_pal_munmap ctx big 4096 8) 0) (return 8))
            (if (!= (call-leaf alienos_pal_munmap ctx (+ big 8192) 4096 8) 0) (return 9))
            (if (!= (call-leaf alienos_pal_munmap ctx page 4096 8) 0) (return 10))
            (return 0)))))))
