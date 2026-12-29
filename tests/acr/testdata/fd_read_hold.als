;;; tests/acr/testdata/fd_read_hold.als -- Stops one thread of t19_acr_fd_read_kill at a chosen instruction, so that a race
;;; between a kill and a read has the same outcome in every run. x86-64 Linux only.
;;; Usage: fd_read_hold MODE PROGRAM [ARGS...]. It traces PROGRAM and all its threads. The "worker" is the thread that calls
;;; read with a length of 77.
;;;   MODE r  Stops the worker right before the system call instruction of that read, until 100 ms after the first
;;;           signal was sent to it. The signals of that time run their handler before the read starts and end nothing.
;;;   MODE k  Stops the thread that sends the worker its first signal, right before it is sent. PROGRAM must then end the
;;;           read with input. The worker must do nothing but yield until the sender goes on, or the signal would reach
;;;           its next job.
;;; Exits with the status of PROGRAM, or 77 when tracing is not possible, 120 when the worker or the sender never got
;;; there, 121 when the worker went on in mode k, 122 when it did not come back from the read, and 124 after 60 s.

;; Turn an address from the kernel into a word pointer.
(def- hold_u64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))

;; Load one word from address a.
(def- hold_get ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (_z i64)) (call-leaf hold_u64 a) (return (ptr-load-u64 p 0))))

;; Store one word at address a.
(def- hold_put ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (_z i64)) (call-leaf hold_u64 a) (ptr-put-u64! p 0 v) (return 0)))

;; Monotonic time in ns. scr has room for two words.
(def- hold_now ((scr i64)) -> i64
  (call-leaf hold_nr 228 1 scr 0 0)
  (return (+ (* (call-leaf hold_get scr) 1000000000) (call-leaf hold_get (+ scr 8)))))

;; Make system call nr.
(def- hold_nr ((nr i64) (a i64) (b i64) (c i64) (d i64)) -> i64 (return (linux-syscall nr a b c d)))

;; ptrace(req, tid, addr, data).
(def- hold_pt ((req i64) (tid i64) (addr i64) (data i64)) -> i64 (return (call-leaf hold_nr 101 req tid addr data)))

;; End the traced program and exit with rc.
(def- hold_fail ((pid i64) (rc i64)) -> i64
  (call-leaf hold_nr 62 pid 9 0 0)
  (return (linux-syscall 231 rc)))

;; State words from s on: +0 phase (0 waiting, 1 read skipped, 2 held, 3 released), +8 the worker, +16 the held thread,
;; +24 time of the first signal, 0 = none yet, +32 system calls of the worker while the sender is held.

;; Look at one system call stop of thread tid. Returns 1 to keep the thread stopped.
(def- hold_sys ((s i64) (mode i64) (pid i64) (tid i64) (info i64) (now i64)) -> i64
  (call-leaf hold_pt 0x420e tid 88 info)
  (let ((op i64 (bit-and (call-leaf hold_get info) 255))
        (nr i64 (call-leaf hold_get (+ info 24)))
        (phase i64 (call-leaf hold_get s))
        (a1 i64 (call-leaf hold_get (+ info 40)))
        (a2 i64 (call-leaf hold_get (+ info 48)))
        (w i64 (call-leaf hold_get (+ s 8))))
    ;; Mode r: the read was skipped. Set its number again and go back to its instruction, which has two bytes.
    (if (and (= op 2) (= phase 1) (= tid w))
      (progn (call-leaf hold_pt 6 tid 80 0)
        (call-leaf hold_pt 6 tid 128 (- (call-leaf hold_get (+ info 8)) 2))
        (call-leaf hold_put s 2) (call-leaf hold_put (+ s 16) tid)
        (return 1)))
    (if (!= op 1) (return 0))
    (if (and (= nr 0) (= a2 77) (= w 0))
      (progn (call-leaf hold_put (+ s 8) tid)
        (if (= mode 114) (progn (call-leaf hold_pt 6 tid 120 -1) (call-leaf hold_put s 1)))
        (return 0)))
    (if (and (= nr 234) (= a1 w) (= (call-leaf hold_get (+ s 24)) 0))
      (progn (call-leaf hold_put (+ s 24) now)
        (if (= mode 107) (progn (call-leaf hold_put s 2) (call-leaf hold_put (+ s 16) tid) (return 1)))))
    (if (and (= mode 107) (= phase 2) (= tid w))
      (progn (if (!= nr 24) (call-leaf hold_fail pid 121))
        (call-leaf hold_put (+ s 32) (+ (call-leaf hold_get (+ s 32)) 1))))
    (return 0)))

;; Let the held thread go on when it is time.
(def- hold_release ((s i64) (mode i64) (pid i64) (now i64)) -> i64
  (let ((t0 i64 (call-leaf hold_get (+ s 24))))
    (if (or (!= (call-leaf hold_get s) 2) (= t0 0)) (return 0))
    (if (= mode 114)
      (if (< now (+ t0 100000000)) (return 0))
      (if (< (call-leaf hold_get (+ s 32)) 50)
        (progn (if (> now (+ t0 5000000000)) (call-leaf hold_fail pid 122)) (return 0))))
    (call-leaf hold_put s 3)
    (return (call-leaf hold_pt 24 (call-leaf hold_get (+ s 16)) 0 0))))

;; Follow every thread of pid until the program ends.
(def- hold_loop ((s i64) (mode i64) (pid i64)) -> i64
  (let ((t0 i64 (call-leaf hold_now (+ s 64))) (now i64 0) (tid i64 0) (st i64 0) (sig i64 0) (keep i64 0))
    (while (= 0 0)
      (set! now (call-leaf hold_now (+ s 64)))
      (if (> now (+ t0 60000000000)) (call-leaf hold_fail pid 124))
      (call-leaf hold_release s mode pid now)
      ;; __WALL and WNOHANG.
      (set! tid (linux-syscall 61 -1 (+ s 80) 0x40000001 0))
      (if (<= tid 0)
        (progn (call-leaf hold_put (+ s 64) 0) (call-leaf hold_put (+ s 72) 100000) (call-leaf hold_nr 35 (+ s 64) 0 0 0))
        (progn
          (set! st (bit-and (call-leaf hold_get (+ s 80)) 0xffffffff))
          (if (= (bit-and st 127) 127)
            (progn
              (set! sig (bit-and (shr st 8) 255))
              (set! keep 0)
              ;; 133 is a system call stop. Drop SIGTRAP and SIGSTOP, which come from the tracing, and pass other signals on.
              (if (= sig 133) (progn (set! keep (call-leaf hold_sys s mode pid tid (+ s 128) now)) (set! sig 0)))
              (if (or (= sig 5) (= sig 19)) (set! sig 0))
              (if (= keep 0) (call-leaf hold_pt 24 tid 0 sig)))
            (if (= tid pid)
              (progn
                (if (!= (bit-and st 127) 0) (return (+ 128 (bit-and st 127))))
                (if (!= (shr st 8) 0) (return (shr st 8)))
                (return (if (= (call-leaf hold_get s) 3) 0 120))))))))
    (return 0)))

;; Start the program stopped and trace it.
(def fd_read_hold_main ((_argc i64) (argv_p (ptr u64)) (envp_p (ptr u64))) -> i64
  (let ((argv i64 (ptr-addr argv_p))
        (s i64 (linux-syscall 9 0 4096 3 34 -1 0))
        (mode i64 0)
        (pid i64 0))
    (if (and (< s 0) (> s -4096)) (return 77))
    (set! mode (bit-and (call-leaf hold_get (call-leaf hold_get (+ argv 8))) 255))
    (set! pid (linux-syscall 56 17 0 0 0 0))
    (if (< pid 0) (return 77))
    (if (= pid 0)
      (progn
        (if (!= (call-leaf hold_pt 0 0 0 0) 0) (return 77))
        (call-leaf hold_nr 62 (linux-syscall 39) 19 0 0)
        (call-leaf hold_nr 59 (call-leaf hold_get (+ argv 16)) (+ argv 16) (ptr-addr envp_p) 0)
        (return 127)))
    (call-leaf hold_nr 61 pid (+ s 80) 0x40000000 0)
    ;; TRACESYSGOOD, TRACECLONE and EXITKILL. Then look for PTRACE_GET_SYSCALL_INFO.
    (if (or (!= (bit-and (call-leaf hold_get (+ s 80)) 255) 127)
          (!= (call-leaf hold_pt 0x4200 pid 0 0x100009) 0)
          (<= (call-leaf hold_pt 0x420e pid 88 (+ s 128)) 0))
      (progn (call-leaf hold_nr 62 pid 9 0 0) (return 77)))
    (call-leaf hold_pt 24 pid 0 0)
    (return (call-leaf hold_loop s mode pid))))
