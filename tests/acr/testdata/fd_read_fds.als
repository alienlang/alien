;;; tests/acr/testdata/fd_read_fds.als -- Opens the descriptors that t19_acr_fd_read_dirtyio reads, then runs it
;;; Usage: fd_read_fds PROGRAM [ARGS...]. PROGRAM inherits these descriptors. "Empty" means that a writer or peer stays
;;; open and has sent nothing.
;;;   40/41  empty pipe with O_NONBLOCK at the read end, and its write end
;;;   42     empty eventfd with O_NONBLOCK
;;;   43     listening TCP socket
;;;   44/45  socket pair: 44 has a receive timeout of 100 ms
;;;   46/47  terminal with ICANON off and VMIN 0, and its other side
;;;   48/49  terminal with ICANON off and VMIN 1, and its other side
;;;   50     empty eventfd without O_NONBLOCK
;;;   51/52  pipe that a second process reads too, until its last writer is gone, and its write end
;;;   53/54  socket pair: 53 has a receive timeout of 60 s
;;; Exits with 120 when a call fails and with 127 when PROGRAM cannot run.

;; Linux system call numbers, x86-64 and then AArch64: 0 dup3, 1 close, 2 exit_group, 3 mmap, 4 pipe2, 5 eventfd2,
;; 6 socket, 7 listen, 8 socketpair, 9 setsockopt, 10 openat, 11 ioctl, 12 clone, 13 read, 14 close_range, 15 execve.
(const-table FDS_NR (array u16 32)
  (292 3 231 9 293 290 41 50 53 54 257 16 56 0 436 59
   24 57 94 222 59 19 198 201 199 208 56 29 220 63 436 221))

;; Turn an address from the kernel into a word pointer.
(def- fds_u64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))

;; Store one word at address a.
(def- fds_put ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (_z i64)) (call-leaf fds_u64 a) (ptr-put-u64! p 0 v) (return 0)))

;; Load one word from address a.
(def- fds_get ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (_z i64)) (call-leaf fds_u64 a) (return (ptr-load-u64 p 0))))

;; Make system call k of FDS_NR. arch is 0 or 16, the start of the row.
(def- fds_sys ((arch i64) (k i64) (a i64) (b i64) (c i64) (d i64)) -> i64
  (return (linux-syscall (table-ref FDS_NR (+ arch k)) a b c d)))

;; Return r, or exit when it is an error.
(def- fds_ok ((arch i64) (r i64)) -> i64
  (if (< r 0) (return (call-leaf fds_sys arch 2 120 0 0 0)))
  (return r))

;; Move descriptor from to number to. When from is an error, exit.
(def- fds_move ((arch i64) (from i64) (to i64)) -> i64
  (call-leaf fds_ok arch from)
  (call-leaf fds_ok arch (call-leaf fds_sys arch 0 from to 0 0))
  (return (call-leaf fds_sys arch 1 from 0 0 0)))

;; Move the two descriptors that call result rc left at scr to to and to + 1.
(def- fds_move2 ((arch i64) (scr i64) (rc i64) (to i64)) -> i64
  (call-leaf fds_ok arch rc)
  (let ((w i64 (call-leaf fds_get scr)))
    (call-leaf fds_move arch (bit-and w 0xffffffff) to)
    (return (call-leaf fds_move arch (shr w 32) (+ to 1)))))

;; Open a terminal pair with ICANON and ECHO off and the given VMIN: the terminal at to, the other side at to + 1.
(def- fds_tty ((arch i64) (scr i64) (to i64) (vmin i64)) -> i64
  ;; The path /dev/ptmx, then O_RDWR and O_NOCTTY.
  (call-leaf fds_put scr 0x6d74702f7665642f)
  (call-leaf fds_put (+ scr 8) 0x78)
  (let ((m i64 (call-leaf fds_ok arch (call-leaf fds_sys arch 10 -100 scr 258 0))))
    (call-leaf fds_put scr 0)
    ;; TIOCSPTLCK, TIOCGPTPEER, TCGETS.
    (call-leaf fds_ok arch (call-leaf fds_sys arch 11 m 0x40045431 scr 0))
    (let ((s i64 (call-leaf fds_ok arch (call-leaf fds_sys arch 11 m 0x5441 258 0))))
      (call-leaf fds_ok arch (call-leaf fds_sys arch 11 s 0x5401 scr 0))
      ;; struct termios: +0 iflag, +4 oflag, +8 cflag, +12 lflag, +16 line, +17 cc (+22 VTIME, +23 VMIN). Then TCSETS.
      (call-leaf fds_put scr 0)
      (call-leaf fds_put (+ scr 8) (bit-and (call-leaf fds_get (+ scr 8)) 0xffffffff))
      (call-leaf fds_put (+ scr 16) (bit-or (bit-and (call-leaf fds_get (+ scr 16)) 0xffffffffffff) (shl vmin 56)))
      (call-leaf fds_ok arch (call-leaf fds_sys arch 11 s 0x5402 scr 0))
      (call-leaf fds_move arch s to)
      (return (call-leaf fds_move arch m (+ to 1))))))

;; Open a socket pair whose first end has the receive timeout sec, usec.
(def- fds_timeout ((arch i64) (scr i64) (to i64) (sec i64) (usec i64)) -> i64
  (call-leaf fds_move2 arch scr (call-leaf fds_sys arch 8 1 1 0 scr) to)
  (call-leaf fds_put scr sec)
  (call-leaf fds_put (+ scr 8) usec)
  (return (call-leaf fds_ok arch (linux-syscall (table-ref FDS_NR (+ arch 9)) to 1 20 scr 16))))

;; The second process: keep only the read end, and read until end of input.
(def- fds_thief ((arch i64) (scr i64)) -> i64
  (call-leaf fds_sys arch 14 0 50 0 0)
  (call-leaf fds_sys arch 14 52 0xffffffff 0 0)
  (let ((r i64 1))
    (while (or (> r 0) (= r -4)) (set! r (call-leaf fds_sys arch 13 51 scr 64 0)))
    (return (call-leaf fds_sys arch 2 0 0 0 0))))

;; Open everything, start the second process and run the program.
(def- fds_main ((arch i64) (argv i64) (envp i64)) -> i64
  (let ((scr i64 (linux-syscall (table-ref FDS_NR (+ arch 3)) 0 4096 3 34 -1 0)))
    (if (and (< scr 0) (> scr -4096)) (return 120))
    (call-leaf fds_move2 arch scr (call-leaf fds_sys arch 4 scr 2048 0 0) 40)
    (call-leaf fds_move arch (call-leaf fds_sys arch 5 0 2048 0 0) 42)
    (call-leaf fds_move arch (call-leaf fds_sys arch 6 2 1 0 0) 43)
    (call-leaf fds_ok arch (call-leaf fds_sys arch 7 43 8 0 0))
    (call-leaf fds_timeout arch scr 44 0 100000)
    (call-leaf fds_tty arch scr 46 0)
    (call-leaf fds_tty arch scr 48 1)
    (call-leaf fds_move arch (call-leaf fds_sys arch 5 0 0 0 0) 50)
    (call-leaf fds_move2 arch scr (call-leaf fds_sys arch 4 scr 0 0 0) 51)
    (call-leaf fds_timeout arch scr 53 60 0)
    ;; clone with SIGCHLD and no new stack is a fork.
    (if (= (call-leaf fds_ok arch (call-leaf fds_sys arch 12 17 0 0 0)) 0) (return (call-leaf fds_thief arch scr)))
    (call-leaf fds_sys arch 15 (call-leaf fds_get (+ argv 8)) (+ argv 8) envp 0)
    (return 127)))

;; x86-64 entry.
(def fd_read_fds_x86_64 ((_argc i64) (argv (ptr u64)) (envp (ptr u64))) -> i64
  (return (call-leaf fds_main 0 (ptr-addr argv) (ptr-addr envp))))

;; AArch64 entry.
(def fd_read_fds_aarch64 ((_argc i64) (argv (ptr u64)) (envp (ptr u64))) -> i64
  (return (call-leaf fds_main 16 (ptr-addr argv) (ptr-addr envp))))
