;;; Shared Linux wait4 timing adapter for the benchmark runners, in Typed Alien-S.
;;; lib/bench.aln (build-wait4-timer) compiles it with --alien-s --allow-syscall --verify-ir and
;;; links only the system process startup around the entry leaf for the host architecture.
;;;
;;;   timer [--allow-rc1] [--stdout PATH] STATS PROGRAM [ARGS...]
;;;
;;; The program runs as a direct child with its own argv, the inherited environment and the
;;; inherited standard streams, so a sample measures the program itself and never a shell, an
;;; interpreter or the Alien harness. CLOCK_MONOTONIC brackets the fork and the wait4 reaping.
;;; On success the adapter writes one line to STATS, "wall_ns user_us sys_us maxrss_kib", where
;;; the CPU times and the peak RSS are the child's own rusage from wait4. A child that exits
;;; nonzero, or dies on a signal, writes no stats at all: the adapter returns that exit code, or
;;; 128 plus the signal, so a failed run can never look like a fast one. --allow-rc1 also records
;;; stats for a child that exits 1, which tools such as grep use for a valid no-match answer.
;;; --stdout PATH sends the child's standard output to a file created with mode 0600, for tools
;;; whose output is too large to carry back through the harness.
;;;
;;; Errors print "<call>: <message>" to standard error, in the C locale. The exit codes are 1 for
;;; usage and adapter failures once the scratch page exists, 125 when that page can't be mapped at
;;; all (so the failure can't look like a child exiting 1), 126 when the child cannot redirect its
;;; output, and 127 when the program cannot be executed.
;;;
;;; Samples from this timer aren't directly comparable with stored results from the old C timer.c.
;;; A raw clone skips the C library's fork bookkeeping in both halves, so on a short, near-empty
;;; program the new timer measures about 23 us (4.4 percent) less wall time and about 22 us
;;; (6.0 percent) less CPU time; both percentages shrink as the program does real work, because the
;;; saved work is a fixed cost of starting the child. Arms within one run all go through the same
;;; timer, so comparisons inside a run remain apples-to-apples. New results record the timer name
;;; (a "timer" field in the JSON suites, a header comment in the TSV suite) precisely so nobody has
;;; to guess which side of that shift a stored number came from.
;;;
;;; One source serves x86-64 and AArch64. The two entry leaves differ only in their Linux syscall
;;; numbers, so the linker picks the host's leaf as main and the other leaf simply goes unused.
;;; Both architectures share the layouts this file relies on: timespec is two i64 words, timeval
;;; is two i64 words, rusage starts with the user and system timevals and then ru_maxrss, and the
;;; wait status carries the signal in its low seven bits and the exit code in the next byte.

;; Scratch layout in the one page the entry leaf maps before it starts any clock, because Typed
;; Alien-S hands a syscall an address and a slice or a stack buffer cannot supply one:
;;   0    start timespec            16   end timespec
;;   32   wait status (i32)         40   child rusage (144 bytes)
;;   256  output and error text     768  reversed decimal digits

;; Fixed texts, one per line: 0 usage, 1 --allow-rc1, 2 --stdout, 3 clock_gettime, 4 fork,
;; 5 execv, 6 wait4, 7 open stdout, 8 dup2, 9 open stats, 10 close stats, 11 Unknown error,
;; 12 write stats, 13 mmap scratch.
(const-bytes BT_TEXTS "usage: timer [--allow-rc1] [--stdout PATH] STATS PROGRAM [ARGS...]
--allow-rc1
--stdout
clock_gettime
fork
execv
wait4
open stdout
dup2
open stats
close stats
Unknown error
write stats
mmap scratch")

;; Errno values whose message is the matching line of BT_ERRNO_TEXTS. These are the values the
;; calls below can return, including the stale-handle, quota and key errors a network or
;; encrypted filesystem raises on an open.
(const-table BT_ERRNO_CODES (array u16 53)
  (1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35
   36 37 38 39 40 75 79 80 82 83 116 121 122 126 127 128 129 133))

;; C-locale message for each value in BT_ERRNO_CODES, in the same order.
(const-bytes BT_ERRNO_TEXTS "Operation not permitted
No such file or directory
No such process
Interrupted system call
Input/output error
No such device or address
Argument list too long
Exec format error
Bad file descriptor
No child processes
Resource temporarily unavailable
Cannot allocate memory
Permission denied
Bad address
Block device required
Device or resource busy
File exists
Invalid cross-device link
No such device
Not a directory
Is a directory
Invalid argument
Too many open files in system
Too many open files
Inappropriate ioctl for device
Text file busy
File too large
No space left on device
Illegal seek
Read-only file system
Too many links
Broken pipe
Numerical argument out of domain
Numerical result out of range
Resource deadlock avoided
File name too long
No locks available
Function not implemented
Directory not empty
Too many levels of symbolic links
Value too large for defined data type
Can not access a needed shared library
Accessing a corrupted shared library
Attempting to link in too many shared libraries
Cannot exec a shared library directly
Stale file handle
Remote I/O error
Disk quota exceeded
Required key not available
Key has expired
Key has been revoked
Key was rejected by service
Memory page has hardware error")

;; Turns the address the kernel returned for the scratch page into a byte pointer.
(def- bt_as_u8 ((addr i64)) -> (values (ptr u8 mut) i64) (return (values addr 0)))

;; Turns the scratch address into a word pointer, for the kernel structures at its start.
(def- bt_as_u64 ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))

;; Reads the i64 word at byte offset off of the scratch page.
(def- bt_word ((scr i64) (off i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf bt_as_u64 scr)
    (return (ptr-load-u64 p (/ off 8)))))

;; Stores one byte of the scratch page.
(def- bt_put ((scr i64) (off i64) (b i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf bt_as_u8 scr)
    (ptr-put-u8! p off b)
    (return 0)))

;; Reads one byte of the scratch page.
(def- bt_at ((scr i64) (off i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf bt_as_u8 scr)
    (return (ptr-load-u8 p off))))

;; Copies line idx of tbl into the text area at pos and returns the position after it. A missing
;; line copies nothing, so the offsets below stay inside the page whatever the tables hold.
(def- bt_line ((scr i64) (pos i64) (tbl (slice u8)) (idx i64)) -> i64
  (let ((i i64 0) (line i64 0) (w i64 pos) (n i64 (len tbl)))
    (while (and (< i n) (<= line idx) (< w 256))
      (let ((c i64 (at tbl i)))
        (if (= c 10)
          (set! line (+ line 1))
          (if (= line idx)
            (progn (call-leaf bt_put scr (+ 256 w) c) (set! w (+ w 1))))))
      (set! i (+ i 1)))
    (return w)))

;; Appends the decimal form of v, taken as an unsigned word, and returns the position after it.
(def- bt_dec ((scr i64) (pos i64) (v i64)) -> i64
  (let ((n i64 0) (x i64 v) (w i64 pos))
    (while (or (= n 0) (!= x 0))
      (call-leaf bt_put scr (+ 768 n) (+ 48 (urem x 10)))
      (set! x (udiv x 10))
      (set! n (+ n 1)))
    (while (> n 0)
      (set! n (- n 1))
      (call-leaf bt_put scr (+ 256 w) (call-leaf bt_at scr (+ 768 n)))
      (set! w (+ w 1)))
    (return w)))

;; Appends the signed decimal form of v. The magnitude goes through the unsigned path, so even
;; the smallest i64 prints correctly instead of wrapping.
(def- bt_sdec ((scr i64) (pos i64) (v i64)) -> i64
  (if (< v 0)
    (progn
      (call-leaf bt_put scr (+ 256 pos) 45)
      (return (call-leaf bt_dec scr (+ pos 1) (- 0 v))))
    (return (call-leaf bt_dec scr pos v))))

;; Appends the message for errno e, or "Unknown error <e>" for a value the table doesn't carry.
(def- bt_strerror ((scr i64) (pos i64) (e i64)) -> i64
  (let ((i i64 0) (hit i64 -1))
    (while (< i 53)
      (if (= (table-ref BT_ERRNO_CODES i) e) (set! hit i))
      (set! i (+ i 1)))
    (if (>= hit 0) (return (call-leaf bt_line scr pos BT_ERRNO_TEXTS hit)))
    (let ((w i64 (call-leaf bt_line scr pos BT_TEXTS 11)))
      (call-leaf bt_put scr (+ 256 w) 32)
      (return (call-leaf bt_sdec scr (+ w 1) e)))))

;; Writes len bytes of the text area to fd, retrying an interrupted call and finishing a partial
;; write. Returns 0, or the negative errno the kernel gave.
(def- bt_write_all ((nr_write i64) (scr i64) (fd i64) (len i64)) -> i64
  (let ((done i64 0))
    (while (< done len)
      (let ((r i64 (linux-syscall nr_write fd (+ scr (+ 256 done)) (- len done))))
        (if (= r -4) (continue))
        (if (= r 0) (return -5))
        (if (< r 0) (return r))
        (set! done (+ done r))))
    (return 0)))

;; Prints "<label>: <message>" for a negative errno to standard error and returns 1. Reporting
;; the failure mustn't replace it, so a closed or broken standard error changes nothing.
(def- bt_fail ((nr_write i64) (scr i64) (label i64) (r i64)) -> i64
  (let* ((a i64 (call-leaf bt_line scr 0 BT_TEXTS label))
         (_c i64 (call-leaf bt_put scr (+ 256 a) 58))
         (_s i64 (call-leaf bt_put scr (+ 257 a) 32))
         (w i64 (call-leaf bt_strerror scr (+ a 2) (- 0 r)))
         (_n i64 (call-leaf bt_put scr (+ 256 w) 10))
         (_w i64 (call-leaf bt_write_all nr_write scr 2 (+ w 1))))
    (return 1)))

;; Writes one byte to standard error through cell, the one writable byte the no-scratch path below
;; borrows, retrying an interrupted call. A broken standard error changes nothing, just as bt_fail
;; leaves the original failure standing.
(def- bt_emit ((nr_write i64) (cell i64) (b i64)) -> i64
  (call-leaf bt_put cell 0 b)
  (let ((r i64 -4))
    (while (= r -4)
      (set! r (linux-syscall nr_write 2 cell 1)))
    (return 0)))

;; Writes line idx of tbl to standard error one byte at a time, for the path that has no scratch
;; page to build a line in. A missing line writes nothing.
(def- bt_emit_line ((nr_write i64) (cell i64) (tbl (slice u8)) (idx i64)) -> i64
  (let ((i i64 0) (line i64 0) (n i64 (len tbl)))
    (while (and (< i n) (<= line idx))
      (let ((c i64 (at tbl i)))
        (if (= c 10)
          (set! line (+ line 1))
          (if (= line idx) (call-leaf bt_emit nr_write cell c))))
      (set! i (+ i 1)))
    (return 0)))

;; Writes a non-negative integer in decimal to standard error through cell.
(def- bt_emit_uint ((nr_write i64) (cell i64) (v i64)) -> i64
  (let ((d i64 1) (x i64 v))
    (while (<= d (/ v 10))
      (set! d (* d 10)))
    (while (> d 0)
      (let ((digit i64 (/ x d)))
        (call-leaf bt_emit nr_write cell (+ 48 digit))
        (set! x (- x (* digit d)))
        (set! d (/ d 10))))
    (return 0)))

;; Writes the message for errno e to standard error through cell, with the same "Unknown error <e>"
;; fallback bt_strerror builds in scratch.
(def- bt_emit_strerror ((nr_write i64) (cell i64) (e i64)) -> i64
  (let ((i i64 0) (hit i64 -1))
    (while (< i 53)
      (if (= (table-ref BT_ERRNO_CODES i) e) (set! hit i))
      (set! i (+ i 1)))
    (if (>= hit 0) (return (call-leaf bt_emit_line nr_write cell BT_ERRNO_TEXTS hit)))
    (call-leaf bt_emit_line nr_write cell BT_TEXTS 11)
    (call-leaf bt_emit nr_write cell 32)
    (return (call-leaf bt_emit_uint nr_write cell e))))

;; The one writable byte the adapter still owns when the scratch page can't be mapped: the first
;; byte of argv[0], whose string C lets main modify, or of the first environment string when there
;; is no argv[0]. Returns 0 when the process somehow has neither.
(def- bt_cell ((argc i64) (argv i64) (envp i64)) -> i64
  (if (and (> argc 0) (!= argv 0) (!= (call-leaf bt_word_at argv) 0))
    (return (call-leaf bt_word_at argv)))
  (return (if (= envp 0) 0 (call-leaf bt_word_at envp))))

;; Reports a failed scratch-page mapping and returns 125, distinct from every usage, adapter and
;; redirect code. There's no buffer to build the line in, and a slice can't supply write an
;; address, so the line goes out one byte at a time through cell and the borrowed byte is restored
;; before the process returns. Speed doesn't matter here: the run is already over.
(def- bt_no_scratch ((nr_write i64) (cell i64) (r i64)) -> i64
  (if (= cell 0) (return 125))
  (let ((saved i64 (call-leaf bt_at cell 0)))
    (call-leaf bt_emit_line nr_write cell BT_TEXTS 13)
    (call-leaf bt_emit nr_write cell 58)
    (call-leaf bt_emit nr_write cell 32)
    (call-leaf bt_emit_strerror nr_write cell (- 0 r))
    (call-leaf bt_emit nr_write cell 10)
    (call-leaf bt_put cell 0 saved)
    (return 125)))

;; True as 1 when the NUL-terminated string at addr is exactly line idx of the fixed texts. The
;; scan stops reading the string at its first mismatch, so it never reads past the terminator.
(def- bt_arg_is ((addr i64) (tbl (slice u8)) (idx i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf bt_as_u8 addr)
    (let ((i i64 0) (line i64 0) (k i64 0) (bad i64 0) (n i64 (len tbl)))
      (while (and (< i n) (<= line idx))
        (let ((c i64 (at tbl i)))
          (if (= c 10)
            (set! line (+ line 1))
            (if (= line idx)
              (progn
                (if (and (= bad 0) (!= (ptr-load-u8 p k) c)) (set! bad 1))
                (set! k (+ k 1))))))
        (set! i (+ i 1)))
      (return (if (and (= bad 0) (> k 0) (= (ptr-load-u8 p k) 0)) 1 0)))))

;; Reads CLOCK_MONOTONIC into the timespec at off and returns 0 or the negative errno.
(def- bt_clock ((nr_clock i64) (scr i64) (off i64)) -> i64
  (return (linux-syscall nr_clock 1 (+ scr off))))

;; Nanoseconds of the timespec at off, with the same wrapping i64 arithmetic the C locale prints.
(def- bt_ns ((scr i64) (off i64)) -> i64
  (return (+ (* (call-leaf bt_word scr off) 1000000000) (call-leaf bt_word scr (+ off 8)))))

;; Microseconds of the timeval at off inside the child's rusage.
(def- bt_us ((scr i64) (off i64)) -> i64
  (return (+ (* (call-leaf bt_word scr off) 1000000) (call-leaf bt_word scr (+ off 8)))))

;; Writes the four stats fields and a newline to stats_path, returning 0 or 1 after reporting the
;; failure that stopped it. The file gets mode 0666 before the umask, as a plain open for writing
;; would give it. Each failure keeps the name of the call that actually failed, as the old
;; adapter labelled its fprintf and fclose results, so a full disk found by the write says
;; "write stats" rather than masquerading as a close failure.
(def- bt_stats ((nr_write i64) (nr_close i64) (nr_openat i64) (scr i64) (path i64) (wall i64)) -> i64
  (let ((fd i64 (linux-syscall nr_openat -100 path 577 438)))
    (if (< fd 0) (return (call-leaf bt_fail nr_write scr 9 fd)))
    (let* ((a i64 (call-leaf bt_sdec scr 0 wall))
           (_1 i64 (call-leaf bt_put scr (+ 256 a) 32))
           (b i64 (call-leaf bt_sdec scr (+ a 1) (call-leaf bt_us scr 40)))
           (_2 i64 (call-leaf bt_put scr (+ 256 b) 32))
           (c i64 (call-leaf bt_sdec scr (+ b 1) (call-leaf bt_us scr 56)))
           (_3 i64 (call-leaf bt_put scr (+ 256 c) 32))
           (d i64 (call-leaf bt_sdec scr (+ c 1) (call-leaf bt_word scr 72)))
           (_4 i64 (call-leaf bt_put scr (+ 256 d) 10))
           (w i64 (call-leaf bt_write_all nr_write scr fd (+ d 1))))
      (if (< w 0)
        (progn
          (let ((_c i64 (linux-syscall nr_close fd))) (set! _c 0))
          (return (call-leaf bt_fail nr_write scr 12 w))))
      (let ((r i64 (linux-syscall nr_close fd)))
        (if (< r 0) (return (call-leaf bt_fail nr_write scr 10 r)))
        (return 0)))))

;; Child half of the fork: redirect standard output when asked, then execute the program with its
;; own argv and the inherited environment. Nothing here returns. A failed redirect exits 126 and
;; a failed exec 127, both through exit_group so no inherited buffer flushes twice.
;;
;; The redirect closes the descriptor the open returned even when that descriptor is 1 itself,
;; which happens only when the caller started the adapter with standard output already closed.
;; dup2 answers success for that case and the close then shuts it again, so this keeps the long
;; standing behavior instead of quietly inventing a different one.
(def- bt_child ((nr_write i64) (nr_close i64) (nr_openat i64) (nr_dup3 i64) (nr_execve i64)
                (nr_exit i64) (scr i64) (stdout_path i64) (prog i64) (envp i64)) -> i64
  (if (!= stdout_path 0)
    (let ((fd i64 (linux-syscall nr_openat -100 stdout_path 577 384)))
      (if (< fd 0)
        (progn
          (call-leaf bt_fail nr_write scr 7 fd)
          (return (linux-syscall nr_exit 126))))
      (if (!= fd 1)
        (let ((r i64 (linux-syscall nr_dup3 fd 1 0)))
          (if (< r 0)
            (progn
              (call-leaf bt_fail nr_write scr 8 r)
              (return (linux-syscall nr_exit 126))))))
      (let ((_c i64 (linux-syscall nr_close fd))) (set! _c 0))))
  (let ((r i64 (linux-syscall nr_execve (call-leaf bt_word_at prog) prog envp)))
    (call-leaf bt_fail nr_write scr 5 r)
    (return (linux-syscall nr_exit 127))))

;; Reads the pointer stored at addr, for argv entries and for the program path.
(def- bt_word_at ((addr i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf bt_as_u64 addr)
    (return (ptr-load-u64 p 0))))

;; Parses the options ahead of STATS and returns the argv index of STATS, or -1 for a usage error.
;; Options may repeat and may come in either order. Parsing stops at the first word that isn't an
;; option, and at a trailing --stdout with no path behind it, so both land in the usage check.
;; The two option results go to scratch words 192 and 200, which nothing else uses.
(def- bt_parse ((argc i64) (argv i64) (scr i64)) -> i64
  (let ((i i64 1) (go i64 1))
    (while (and (= go 1) (< i argc))
      (let ((a i64 (call-leaf bt_word_at (+ argv (* i 8)))))
        (cond
          ((= (call-leaf bt_arg_is a BT_TEXTS 1) 1)
           (progn (call-leaf bt_store scr 192 1) (set! i (+ i 1))))
          ((and (= (call-leaf bt_arg_is a BT_TEXTS 2) 1) (< (+ i 1) argc))
           (progn
             (call-leaf bt_store scr 200 (call-leaf bt_word_at (+ argv (* (+ i 1) 8))))
             (set! i (+ i 2))))
          (else (set! go 0)))))
    (return (if (< (- argc i) 2) -1 i))))

;; Stores one i64 word at byte offset off of the scratch page.
(def- bt_store ((scr i64) (off i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf bt_as_u64 scr)
    (ptr-put-u64! p (/ off 8) v)
    (return 0)))

;; The whole adapter, parameterized by the host's syscall numbers. Mapping the scratch page and
;; parsing the options both happen before the first clock read, so the timed region still starts
;; at the fork and ends when wait4 hands back the child.
;;
;; clone with SIGCHLD and no new stack is the fork the kernel itself offers on both
;; architectures, including AArch64, which has no fork call of its own. It skips the C library's
;; thread bookkeeping, and that costs nothing here: the child makes only raw calls before it
;; executes the program or exits, and the parent's library state isn't touched.
(def- bt_main ((argc i64) (argv i64) (envp i64) (nr_write i64) (nr_close i64) (nr_mmap i64)
               (nr_clone i64) (nr_execve i64) (nr_exit i64) (nr_wait4 i64) (nr_clock i64)
               (nr_openat i64) (nr_dup3 i64)) -> i64
  (let ((scr i64 (linux-syscall nr_mmap 0 4096 3 34 -1 0)))
    (if (and (< scr 0) (> scr -4096))
      (return (call-leaf bt_no_scratch nr_write (call-leaf bt_cell argc argv envp) scr)))
    (let ((i i64 (call-leaf bt_parse argc argv scr)))
      (if (< i 0)
        (let* ((w i64 (call-leaf bt_line scr 0 BT_TEXTS 0))
               (_n i64 (call-leaf bt_put scr (+ 256 w) 10))
               (_w i64 (call-leaf bt_write_all nr_write scr 2 (+ w 1))))
          (return 1)))
      (let ((r0 i64 (call-leaf bt_clock nr_clock scr 0)))
        (if (< r0 0) (return (call-leaf bt_fail nr_write scr 3 r0))))
      (let ((child i64 (linux-syscall nr_clone 17 0 0 0 0)))
        (if (< child 0) (return (call-leaf bt_fail nr_write scr 4 child)))
        (if (= child 0)
          (return (call-leaf bt_child nr_write nr_close nr_openat nr_dup3 nr_execve nr_exit scr
                             (call-leaf bt_word scr 200) (+ argv (* (+ i 1) 8)) envp)))
        (let ((w i64 -4))
          (while (= w -4)
            (set! w (linux-syscall nr_wait4 child (+ scr 32) 0 (+ scr 40))))
          (if (< w 0) (return (call-leaf bt_fail nr_write scr 6 w))))
        (let ((r1 i64 (call-leaf bt_clock nr_clock scr 16)))
          (if (< r1 0) (return (call-leaf bt_fail nr_write scr 3 r1))))
        (let* ((status i64 (bit-and (call-leaf bt_word scr 32) 0xffffffff))
               (sig i64 (bit-and status 127))
               (rc i64 (bit-and (shr status 8) 255)))
          (if (and (!= sig 0) (!= sig 127)) (return (+ 128 sig)))
          (if (!= sig 0) (return 1))
          (if (and (!= rc 0) (not (and (= rc 1) (!= (call-leaf bt_word scr 192) 0))))
            (return rc))
          (return (call-leaf bt_stats nr_write nr_close nr_openat scr
                             (call-leaf bt_word_at (+ argv (* i 8)))
                             (- (call-leaf bt_ns scr 16) (call-leaf bt_ns scr 0)))))))))

;; x86-64 entry: write, close, mmap, clone, execve, exit_group, wait4, clock_gettime, openat, dup3.
(def bench_timer_x86_64 ((argc i64) (argv (ptr u64)) (envp (ptr u64))) -> i64
  (return (call-leaf bt_main argc (ptr-addr argv) (ptr-addr envp)
                     1 3 9 56 59 231 61 228 257 292)))

;; AArch64 entry, with the asm-generic numbers in the same order.
(def bench_timer_aarch64 ((argc i64) (argv (ptr u64)) (envp (ptr u64))) -> i64
  (return (call-leaf bt_main argc (ptr-addr argv) (ptr-addr envp)
                     64 57 222 220 221 94 260 113 56 24)))
