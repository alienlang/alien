;;; bench/perf_guard/maxrss.als -- Peak-RSS wrapper for the perf guard and the touch bench, in Typed Alien-S.
;;;
;;;   maxrss OUT PROGRAM [ARGS...]
;;;
;;; Runs PROGRAM (looked up in PATH) as a child, writes the child's ru_maxrss from wait4 and a newline to OUT, and exits
;;; with the child's status, or 128 plus the signal that killed it. Linux reports KiB and Darwin bytes. GNU time is not
;;; used because its %M is unreliable across versions, and bench/wait4_timer.als is Linux-only and records no failed child.
;;; Own exit codes: 125 usage, 126 fork, wait or output failure, 127 PROGRAM cannot be executed.
;;;
;;; The wrapper stays a small C-startup process on purpose: Linux carries a process's peak RSS across execve, so a child
;;; forked from a large runtime would report the runtime's peak instead of its own.

(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> void)
(extern-leaf c_fork "fork" () -> i32)
(extern-leaf c_execvp "execvp" ((file i64) (argv i64)) -> void)
(extern-leaf c_wait4 "wait4" ((pid i64) (status i64) (options i64) (usage i64)) -> i32)
(extern-leaf c_creat "creat" ((path i64) (mode i64)) -> i32)
(extern-leaf c_close "close" ((fd i64)) -> i32)

;; Typed view of an address.
(def- as_i64 ((a i64)) -> (values (ptr i64 mut) i64) (return (values a 0)))

;; Writes v and a newline to the file at path, created or truncated like fopen "w". Returns 0, or 1 on any failure.
(def- save ((path i64) (v i64)) -> i64
  (let* ((fd i64 (call-leaf c_creat path 438)) (n i64 (call-leaf put_text (call-leaf put_dec 0 v) (bytes "\n"))))
    (if (< fd 0) (return 1))
    (let* ((bad i64 (call-leaf emit fd n)) (closed i64 (call-leaf c_close fd)))
      (return (if (and (= bad 0) (= closed 0)) 0 1)))))

;; Runs the program and records its peak. The scratch block holds the wait status in word 0 and the child's rusage from
;; word 1 on, whose fifth word (after two timevals) is ru_maxrss. No signal handler is installed, so wait4 is never
;; interrupted. Returns the exit code.
(def- run ((argv (ptr i64)) (scratch i64)) -> i64
  (let ((pid i64 (call-leaf c_fork)))
    (if (< pid 0) (return 126))
    (if (= pid 0)
      (progn
        (call-leaf c_execvp (ptr-load-i64 argv 2) (+ (ptr-addr argv) 16))
        (return 127)))
    (if (!= (call-leaf c_wait4 pid scratch 0 (+ scratch 8)) pid) (return 126)))
  (let-mv ((words (ptr i64 mut)) (z i64)) (call-leaf as_i64 scratch)
    (let* ((status i64 (bit-and (ptr-load-i64 words 0) 0xffff)) (sig i64 (bit-and status 127)))
      (if (!= (call-leaf save (ptr-load-i64 argv 1) (ptr-load-i64 words 5)) 0) (return 126))
      (return (if (= sig 0) (shr status 8) (+ 128 sig))))))

;; The driver. A child whose execvp failed comes back here too and just returns its 127.
(def maxrss_main ((argc i32) (argv (ptr i64))) -> i64
  (if (< argc 3) (return 125))
  (let* ((scratch i64 (call-leaf c_malloc 256)) (code i64 (if (= scratch 0) 126 (call-leaf run argv scratch))))
    (call-leaf c_free scratch)
    (return code)))
