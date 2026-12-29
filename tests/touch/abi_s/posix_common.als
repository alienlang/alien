;;; Shared socket control flow. The compile helper prepends one platform's layouts and constants.
(struct-layout TestTimespec (sec i64) (nsec i64))
(struct-layout TestPollfd (fd i32) (events i16) (revents i16))
(struct-layout TestLinger (onoff i32) (seconds i32))
(extern-c p-clock ((id i32) (ts (ptr TestTimespec mut))) -> i32 "clock_gettime")
(extern-c p-socket ((domain i32) (kind i32) (protocol i32)) -> i32 "socket")
(extern-c p-close ((fd i32)) -> i32 "close")
(extern-c p-option ((fd i32) (level i32) (opt i32) (value (ptr void)) (n u32)) -> i32 "setsockopt")
(extern-c p-connect ((fd i32) (addr (ptr TestSockaddr)) (n u32)) -> i32 "connect")
(extern-c p-bind ((fd i32) (addr (ptr TestSockaddr)) (n u32)) -> i32 "bind")
(extern-c p-listen ((fd i32) (backlog i32)) -> i32 "listen")
(extern-c p-name ((fd i32) (addr (ptr TestSockaddr mut)) (n (ptr u32 mut))) -> i32 "getsockname")
(extern-c p-accept ((fd i32) (addr i64) (n i64)) -> i32 "accept")
(extern-c p-fcntl ((fd i32) (cmd i32) (arg i32)) -> i32 "fcntl" :variadic 2)
(extern-c p-poll ((fds (ptr void mut)) (n u64) (ms i32)) -> i32 "poll")
(extern-c p-read ((fd i32) (b (ptr u8 mut)) (n u64)) -> i64 "read")
(extern-c p-write ((fd i32) (b (ptr u8)) (n u64)) -> i64 "write")
(extern-c p-signal ((sig i32) (handler i64)) -> c-ptr "signal")

;; Monotonic clock, preserving the original -1 error result.
(def am_t_posix_ns_now () -> i64
  (alloca-fixed ts TestTimespec
    (if (!= (p-clock (call-leaf tp-clock) ts) 0) (return -1))
    (return (+ (* (field-get TestTimespec sec ts) 1000000000) (field-get TestTimespec nsec ts)))))

;; Swap the low 16 bits on the supported little-endian targets.
(def- tp-swap16 ((v i64)) -> i64
  (return (bit-or (shl (bit-and v 255) 8) (bit-and (shr v 8) 255))))

;; Set the loopback address without assuming the platform's family field width.
(def- tp-address ((a (ptr TestSockaddr mut) :borrowed) (port u32)) -> void
  (call-leaf tp-family a)
  (field-put! TestSockaddr port a (call-leaf tp-swap16 port))
  (field-put! TestSockaddr addr a 16777343)
  (return))

;; Dial loopback; every failed option or connect closes the newly owned descriptor.
(def am_t_posix_dial ((port u32) (rcvbuf i32)) -> i32
  (let ((fd i32 (p-socket 2 1 0)) (on i32 1) (bufsize i32 rcvbuf))
    (if (< fd 0) (return -1))
    (p-option fd 6 1 (slot-addr on) 4)
    (if (and (> rcvbuf 0) (!= (p-option fd (call-leaf tp-sol) (call-leaf tp-rcvbuf) (slot-addr bufsize) 4) 0))
      (progn (p-close fd) (return -1)))
    (alloca-fixed a TestSockaddr
      (call-leaf tp-address a port)
      (if (!= (p-connect fd a (sizeof TestSockaddr)) 0) (progn (p-close fd) (return -1))))
    (return fd)))

;; Listen on a kernel-chosen loopback port and optionally return its host-order number.
(def am_t_posix_listen_loopback ((out (ptr u32 mut))) -> i32
  (let ((fd i32 (p-socket 2 1 0)) (on i32 1) (n u32 (sizeof TestSockaddr)))
    (if (< fd 0) (return -1))
    (p-option fd (call-leaf tp-sol) (call-leaf tp-reuse) (slot-addr on) 4)
    (alloca-fixed a TestSockaddr
      (call-leaf tp-address a 0)
      (if (or (!= (p-bind fd a (sizeof TestSockaddr)) 0) (!= (p-listen fd 4) 0) (!= (p-name fd a (slot-addr n)) 0))
        (progn (p-close fd) (return -1)))
      (if (not (ptr-null? out)) (ptr-put-u32! out 0 (call-leaf tp-swap16 (field-get TestSockaddr port a)))))
    (return fd)))

;; Timed accept makes at least one attempt and restores the listening descriptor's flags.
(def am_t_posix_accept ((lfd i32) (timeout_ms i32)) -> i32
  (if (< lfd 0) (return -1))
  (let* ((t0 i64 (call-leaf am_t_posix_ns_now)) (fl i32 (p-fcntl lfd 3 0))
         (nb i64 (call-leaf tp-nonblock)) (added i64 (if (= (bit-and fl nb) 0) 1 0))
         (dl i64 (+ t0 (* (if (> timeout_ms 0) timeout_ms 0) 1000000))) (res i32 -1) (tried i64 0))
    (if (or (< t0 0) (< fl 0)) (return -1))
    (if (and (= added 1) (!= (p-fcntl lfd 4 (bit-or fl nb)) 0)) (return -1))
    (while (= res -1)
      (let ((now i64 (call-leaf am_t_posix_ns_now)))
        (if (or (< now 0) (and (= tried 1) (>= now dl))) (break)))
      (set! tried 1)
      (let ((fd i32 (p-accept lfd 0 0)))
        (if (>= fd 0)
          (let ((cfl i32 (p-fcntl fd 3 0)))
            (if (or (< cfl 0) (!= (p-fcntl fd 4 (bit-and cfl (bit-not nb))) 0))
              (p-close fd)
              (set! res fd))
            (break))))
      (let ((err i32 (call-leaf am_t_posix_errno)))
        (if (= err 4) (continue))
        (if (!= err (call-leaf tp-again)) (break)))
      (let* ((now i64 (call-leaf am_t_posix_ns_now)) (wait i64 (/ (+ (- dl now) 999999) 1000000)))
        (if (or (< now 0) (>= now dl)) (break))
        (local-buf pf 8)
        (put-u64! pf 0 (bit-or (bit-and lfd 4294967295) 4294967296))
        (if (and (< (p-poll pf 1 (if (> wait 60000) 60000 wait)) 0) (!= (call-leaf am_t_posix_errno) 4)) (break))))
    (if (= added 1) (p-fcntl lfd 4 fl))
    (return res)))

;; Abortive socket close is selected by the platform's SO_LINGER number.
(def am_t_posix_set_rst ((fd i32)) -> void
  (alloca-fixed lg TestLinger
    (field-put! TestLinger onoff lg 1)
    (p-option fd (call-leaf tp-sol) (call-leaf tp-linger) lg (sizeof TestLinger)))
  (return))

;; Retry only EINTR; preserve all other read and write failures for the caller.
(def am_t_posix_read ((fd i32) (b (ptr u8 mut)) (n u64)) -> i64
  (let ((r i64 -1))
    (while (= r -1)
      (set! r (p-read fd b n))
      (if (or (>= r 0) (!= (call-leaf am_t_posix_errno) 4)) (break)))
    (return r)))
(def am_t_posix_write ((fd i32) (b (ptr u8)) (n u64)) -> i64
  (let ((r i64 -1))
    (while (= r -1)
      (set! r (p-write fd b n))
      (if (or (>= r 0) (!= (call-leaf am_t_posix_errno) 4)) (break)))
    (return r)))

;; Let writes report EPIPE instead of terminating the harness.
(def am_t_posix_ignore_sigpipe () -> i32
  (p-signal 13 1)
  (return 0))
