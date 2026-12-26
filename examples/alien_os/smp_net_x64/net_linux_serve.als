;;; Server side of the Linux socket baselines (net_linux.aln): the guest's services as one
;;; zero-GC leaf, plus the pause the busy-polling server spins on. The reply bytes are the
;;; guest's, so a Linux arm and a guest arm answer the same request the same way.

;; 1 when q[0..len(hdr)) equals hdr, else 0. The caller has checked that q holds that much.
(def- starts_with ((q (slice u8)) (hdr (slice u8))) -> i64
  (return (if (= (slice-memcmp q 0 hdr 0 (len hdr)) 0) 1 0)))

;; The big-endian word at q[off..off+8).
(def- be64 ((q (slice u8)) (off i64)) -> i64
  (let ((v i64 0) (i i64 0))
    (while (< i 8)
      (set! v (bit-or (shl v 8) (at q (+ off i))))
      (set! i (+ i 1)))
    (return v)))

;; Write v at r[off..off+8) big-endian.
(def- put_be64 ((r (slice u8 mut)) (off i64) (v i64)) -> i64
  (let ((i i64 0))
    (while (< i 8)
      (put! r (+ off i) (bit-and (shr v (- 56 (* 8 i))) 255))
      (set! i (+ i 1)))
    (return 0)))

;; Framed RPC add: keep the 12-byte head, mark it a reply, clear the status and the second word,
;; and put the wrapping sum in the first word. The reply is always 28 bytes.
(def- serve_rpc ((q (slice u8)) (r (slice u8 mut))) -> i64
  (let ((s i64 (+ (call-leaf be64 q 12) (call-leaf be64 q 20))))
    (slice-memcpy! r 0 q 0 12)
    (put! r 4 (bit-or (at r 4) 128))
    (put! r 6 0)
    (put! r 7 0)
    (call-leaf put_be64 r 12 s)
    (slice-memset! r 20 0 8)
    (return 28)))

;; Decimal digits of v (1..1025) at r[off..), returning the offset just past them.
(def- put_dec ((r (slice u8 mut)) (off i64) (v i64)) -> i64
  (let ((n i64 off))
    (if (>= v 1000)
      (progn (put! r n (+ 48 (/ v 1000))) (set! n (+ n 1))))
    (if (>= v 100)
      (progn (put! r n (+ 48 (mod (/ v 100) 10))) (set! n (+ n 1))))
    (if (>= v 10)
      (progn (put! r n (+ 48 (mod (/ v 10) 10))) (set! n (+ n 1))))
    (put! r n (+ 48 (mod v 10)))
    (return (+ n 1))))

;; HTTP/1.0 GET echoing the path. Like the guest, an overlong path is a 400, and the reply
;; stays inside the caller's 2048-byte buffer either way.
(def- serve_http ((q (slice u8)) (n i64) (r (slice u8 mut))) -> i64
  (let ((e i64 4))
    (while (and (< e n) (!= (at q e) 32) (!= (at q e) 13) (!= (at q e) 10))
      (set! e (+ e 1)))
    (let ((plen i64 (- e 4)) (h i64 0))
      (if (> plen 1024)
        (progn
          (slice-memcpy! r 0 (bytes "HTTP/1.0 400 Bad Request\r\nContent-Length: 0\r\n\r\n") 0 47)
          (return 47)))
      (slice-memcpy! r 0 (bytes "HTTP/1.0 200 OK\r\nContent-Type: text/plain\r\nContent-Length: ") 0 59)
      (set! h (call-leaf put_dec r 59 (+ plen 1)))
      (put! r h 13)
      (put! r (+ h 1) 10)
      (put! r (+ h 2) 13)
      (put! r (+ h 3) 10)
      (set! h (+ h 4))
      (slice-memcpy! r h q 4 plen)
      (put! r (+ h plen) 10)
      (return (+ (+ h plen) 1)))))

;; Answer one datagram of n bytes in q into r, returning the reply length: RPC add for a
;; framed request, HTTP/1.0 for a GET, and a plain echo for everything else.
(def net_linux_serve ((q (slice u8)) (n i64) (r (slice u8 mut))) -> i64
  (if (or (< n 0) (> n (len q)) (> n (len r)) (< (len r) 2048)) (return 0))
  (if (and (>= n 28) (= (call-leaf starts_with q (bytes "ARPC")) 1))
    (return (call-leaf serve_rpc q r)))
  (if (and (>= n 14) (= (call-leaf starts_with q (bytes "GET /")) 1))
    (return (call-leaf serve_http q n r)))
  (slice-memcpy! r 0 q 0 n)
  (return n))

;; One pause for the busy-polling server, which mirrors the poll-mode device thread.
(def net_linux_pause () -> i64
  (x64-pause)
  (return 0))
