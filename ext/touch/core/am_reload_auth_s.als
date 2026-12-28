;;; AlienTouch reload authentication: a mutual HMAC-SHA256 handshake for hot reload over a socket (am_runtime.h has the
;;; C prototypes). Only native development builds that use it link this object, never release or Wasm32 ones.
;;;
;;; The client sends nonce_c[16], seq:u64, body_len:u32, HMAC[32], then the AMBC. Its MAC covers the client prefix below
;;; plus SHA-256(AMBC). The reply's MAC covers the host prefix with a signed status in place of body_len. A request
;;; consumes the challenge before its body or MAC is checked. SHA-256 is the wire codec's, and every buffer that held
;;; key bytes, a pad or a hash state is wiped before its leaf returns or stops the program.

(struct-layout RaCell (p (ptr u8)))
;; The client's nonce and the sequence number, copied before any output is written, since an output may overlap the request.
(struct-layout RaHead (lo u64) (hi u64) (seq u64))

(extern-c c_sha256 ((msg (ptr u8)) (n i64) (prefix (ptr u8)) (prefix_n i64) (out (ptr u8 mut)) (out_n i64)
                    (work (ptr u8 mut)) (work_n i64) (tail (ptr u8 mut)) (tail_n i64)) -> i64 "am_codec_s_sha256")
(extern-c c_reload ((app (ptr u8 mut)) (ambc (ptr u8)) (n i64) (vp (ptr u8)) (vp_len i64) (patch (ptr u8 mut))
                    (measure (ptr u8 mut))) -> i64 "am_reload_s_plain")

;; Apply the RFC 2104 inner or outer pad in place. The second pass changes the inner pad into the outer one using their
;; XOR, 0x6a. am_mem.h's am_hmac_sha256 calls this leaf and the next.
(def am_reload_s_hmac_pad ((pad (slice u8 mut)) (outer i64)) -> i64
  (let ((i i64 0) (mask i64 (if (= outer 0) 0x3636363636363636 0x6a6a6a6a6a6a6a6a)))
    (while (< i 64)
      (put-u64! pad i (bit-xor (load-u64 pad i) mask))
      (set! i (+ i 8))))
  (return 0))

;; Erase all keyed state, including the SHA schedule and final block.
(def am_reload_s_hmac_wipe ((pad (slice u8 mut)) (inner (slice u8 mut)) (work (slice u8 mut)) (tail (slice u8 mut)))
  -> i64
  (secure-wipe! inner)
  (secure-wipe! pad)
  (secure-wipe! tail)
  (secure-wipe! work)
  (return 0))

;; The n-byte little-endian integer at an offset of the unaligned wire.
(def- word ((p (ptr u8)) (off i64) (n i64)) -> i64
  (let ((v i64 0) (i i64 n))
    (while (> i 0)
      (set! i (- i 1))
      (set! v (bit-or (shl v 8) (ptr-load-u8 p (+ off i)))))
    (return v)))

;; Store 8 little-endian bytes there.
(def- put-word ((p (ptr u8 mut)) (off i64) (v i64)) -> i64
  (let ((i i64 0))
    (while (< i 8)
      (ptr-put-u8! p (+ off i) (bit-and (shr v (shl i 3)) 255))
      (set! i (+ i 1))))
  (return 0))

;; Return the advertised AMBC size, or -1. The socket preflight admits a bare header; request verification also requires
;; the exact body length.
(def- body-size ((req (ptr u8)) (n i64) (exact i64)) -> i64
  (if (or (ptr-null? req) (< n 60)) (return -1))
  (let ((body i64 (call-leaf word req 24 4)))
    (return (if (or (u> (- body 80) 4194224) (and (!= exact 0) (!= n (+ 60 body)))) -1 body))))

;; A pad and the message under it, and a digest.
(struct-layout RaBlock (pad (array u8 64)) (msg (array u8 92)) (n u32))
(struct-layout RaDigest (b (array u8 32)))

;; Go on only with a digest. The hash refuses a missing or impossible range with -1 and writes nothing. Any code but 0
;; divides by 0 here, which traps, as am_hmac_sha256 does. Like that one, `mac` wipes its frame first.
(def- hashed ((rc i64)) -> i64 (return (if (= rc 0) 0 (udiv 1 0))))

;; Copy a nonce and a sequence number.
(def- put-head ((h (ptr RaHead mut) :borrowed) (nonce_c (ptr u8)) (seq i64)) -> i64
  (field-put! RaHead lo h (call-leaf word nonce_c 0 8))
  (field-put! RaHead hi h (call-leaf word nonce_c 8 8))
  (field-put! RaHead seq h seq)
  (return 0))

;; Hash m's pad and message. Return 0, or -1 without a digest.
(def- hash-block ((work (slice u8 mut)) (d (ptr RaDigest mut) :borrowed)
                  (m (ptr RaBlock) :borrowed)) -> i64
  (field-slice pad RaBlock pad m)
  (field-slice msg RaBlock msg m)
  (field-slice out RaDigest b d)
  (return (c_sha256 msg (field-get RaBlock n m) pad 64 out 32 work 288 0 0)))

;; SHA-256 of the AMBC. Return 0, or -1 without a digest.
(def- hash-body ((work (slice u8 mut)) (d (ptr RaDigest mut) :borrowed) (ambc (ptr u8)) (n i64))
  -> i64
  (field-slice out RaDigest b d)
  (return (c_sha256 ambc n 0 0 out 32 work 288 0 0)))

;; The message is the prefix, and in a request (reply is 0) the AMBC's digest after it. w is the AMBC's size or a
;; reply's status.
(def- put-prefix ((m (ptr RaBlock mut) :borrowed) (nonce_h (ptr u8)) (h (ptr RaHead) :borrowed) (w i64) (reply i64))
  -> i64
  (field-slice msg RaBlock msg m)
  ;; Two little-endian ASCII words, with no terminating NUL.
  (put-u64! msg 0 4706063996240612673)
  (put-u64! msg 8 (if (= reply 0) 3555078743959743812 3555078722485235012))
  (put-u64! msg 16 (call-leaf word nonce_h 0 8))
  (put-u64! msg 24 (call-leaf word nonce_h 8 8))
  (put-u64! msg 32 (field-get RaHead lo h))
  (put-u64! msg 40 (field-get RaHead hi h))
  (put-u64! msg 48 (field-get RaHead seq h))
  (put-u32! msg 56 (bit-and w 4294967295))
  (field-put! RaBlock n m (if (= reply 0) 92 60))
  (return 0))

;; The pad is the key, zero-extended, under the inner mask.
(def- put-key ((m (ptr RaBlock mut) :borrowed) (key (ptr u8))) -> i64
  (field-slice pad RaBlock pad m)
  (put-u64! pad 0 (call-leaf word key 0 8))
  (put-u64! pad 8 (call-leaf word key 8 8))
  (put-u64! pad 16 (call-leaf word key 16 8))
  (put-u64! pad 24 (call-leaf word key 24 8))
  (return (call-leaf am_reload_s_hmac_pad pad 0)))

;; End a request's message with the AMBC's digest.
(def- put-body ((m (ptr RaBlock mut) :borrowed) (d (ptr RaDigest) :borrowed)) -> i64
  (field-slice msg RaBlock msg m)
  (field-slice from RaDigest b d)
  (put-u64! msg 60 (load-u64 from 0))
  (put-u64! msg 68 (load-u64 from 8))
  (put-u64! msg 76 (load-u64 from 16))
  (put-u64! msg 84 (load-u64 from 24))
  (return 0))

;; Set m up for the outer pass, whose message is the inner digest.
(def- turn-over ((m (ptr RaBlock mut) :borrowed) (d (ptr RaDigest) :borrowed)) -> i64
  (field-slice pad RaBlock pad m)
  (field-slice msg RaBlock msg m)
  (field-slice from RaDigest b d)
  (put-u64! msg 0 (load-u64 from 0))
  (put-u64! msg 8 (load-u64 from 8))
  (put-u64! msg 16 (load-u64 from 16))
  (put-u64! msg 24 (load-u64 from 24))
  (field-put! RaBlock n m 32)
  (return (call-leaf am_reload_s_hmac_pad pad 1)))

;; Erase the pad, the message and the digest.
(def- wipe ((m (ptr RaBlock mut) :borrowed) (d (ptr RaDigest mut) :borrowed)) -> i64
  (field-slice pad RaBlock pad m)
  (field-slice msg RaBlock msg m)
  (field-slice digest RaDigest b d)
  (secure-wipe! pad)
  (secure-wipe! msg)
  (secure-wipe! digest)
  (return 0))

;; Write a finished MAC to out.
(def- publish ((d (ptr RaDigest) :borrowed) (out (ptr u8 mut))) -> i64
  (field-slice mac RaDigest b d)
  (call-leaf put-word out 0 (load-u64 mac 0))
  (call-leaf put-word out 8 (load-u64 mac 8))
  (call-leaf put-word out 16 (load-u64 mac 16))
  (call-leaf put-word out 24 (load-u64 mac 24))
  (return 0))

;; Compare every byte of a finished MAC with the one that was sent. Return 0 or AM_ERR_AUTH.
(def- compare ((d (ptr RaDigest) :borrowed) (sent (ptr u8))) -> i64
  (field-slice mac RaDigest b d)
  (let ((diff i64 (bit-xor (load-u64 mac 0) (call-leaf word sent 0 8))))
    (set! diff (bit-or diff (bit-xor (load-u64 mac 8) (call-leaf word sent 8 8))))
    (set! diff (bit-or diff (bit-xor (load-u64 mac 16) (call-leaf word sent 16 8))))
    (set! diff (bit-or diff (bit-xor (load-u64 mac 24) (call-leaf word sent 24 8))))
    (return (if (= diff 0) 0 -28))))

;; One MAC under a 32-byte key. out gets it unless it is null, and then it is compared with the one at sent. After a refused
;; hash nothing more is hashed, compared or written, and the program stops once the frame is wiped.
(def- mac ((key (ptr u8)) (nonce_h (ptr u8)) (h (ptr RaHead) :borrowed) (ambc (ptr u8)) (w i64) (reply i64)
           (out (ptr u8 mut)) (sent (ptr u8))) -> i64
  (local-buf work 288)
  (alloca-fixed m RaBlock
    (alloca-fixed d RaDigest
      (let ((rc i64 0) (no i64 0))
        (call-leaf put-prefix m nonce_h h w reply)
        (if (= reply 0) (set! no (call-leaf hash-body work d ambc w)))
        (if (= no 0)
          (progn
            (if (= reply 0) (call-leaf put-body m d))
            (call-leaf put-key m key)
            (set! no (call-leaf hash-block work d m))))
        (if (= no 0)
          (progn
            (call-leaf turn-over m d)
            (set! no (call-leaf hash-block work d m))))
        (if (= no 0)
          (if (ptr-null? out) (set! rc (call-leaf compare d sent)) (call-leaf publish d out)))
        (call-leaf wipe m d)
        (secure-wipe! work)
        (return (+ rc (call-leaf hashed no)))))))

;;; The C entries. Results are C ints: isize is as wide as an int's register, and a void entry returns 0.

;; Copy n bytes to an offset.
(def- copy ((dst (ptr u8 mut)) (at0 i64) (src (ptr u8)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-u8! dst (+ at0 i) (ptr-load-u8 src i))
      (set! i (+ i 1))))
  (return 0))

;; Clear n bytes.
(def- clear ((p (ptr u8 mut)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-u8! p i 0)
      (set! i (+ i 1))))
  (return 0))

;; Start a session under a key.
(def am_reload_auth_init ((auth (ptr u8 mut)) (key (ptr u8))) -> isize
  (if (or (ptr-null? auth) (ptr-null? key)) (return 0))
  (call-leaf clear auth (sizeof AmReloadAuth))
  (return (call-leaf copy auth (offsetof AmReloadAuth key) key (countof AmReloadAuth key))))

;; Offer the client the host's nonce for one request.
(def am_reload_challenge ((auth (ptr u8 mut)) (nonce_h (ptr u8))) -> isize
  (if (or (ptr-null? auth) (ptr-null? nonce_h)) (return 0))
  (call-leaf copy auth (offsetof AmReloadAuth nonce_h) nonce_h (countof AmReloadAuth nonce_h))
  (ptr-put-u8! auth (offsetof AmReloadAuth challenge_open) 1)
  (return 0))

;; The MAC of a request.
(def am_reload_client_mac ((key (ptr u8)) (nonce_h (ptr u8)) (nonce_c (ptr u8)) (seq u64) (ambc (ptr u8)) (n usize)
                           (out (ptr u8 mut))) -> isize
  (alloca-fixed h RaHead
    (let ((sent (ptr u8) (null-ptr)))
      (call-leaf put-head h nonce_c seq)
      (return (call-leaf mac key nonce_h h ambc (bit-and n 4294967295) 0 out sent)))))

;; The MAC of a reply.
(def am_reload_host_mac ((key (ptr u8)) (nonce_h (ptr u8)) (nonce_c (ptr u8)) (seq u64) (status usize)
                         (out (ptr u8 mut))) -> isize
  (alloca-fixed h RaHead
    (let ((ambc (ptr u8) (null-ptr)) (sent (ptr u8) (null-ptr)))
      (call-leaf put-head h nonce_c seq)
      (return (call-leaf mac key nonce_h h ambc status 1 out sent)))))

;; Check a request header before its body is read.
(def am_reload_check_prebody ((hdr (ptr u8)) (n usize) (out_len (ptr u32 mut))) -> isize
  (let ((body i64 (call-leaf body-size hdr n 0)))
    (if (< body 0) (return body))
    (if (not (ptr-null? out_len)) (ptr-put-u32! out_len 0 body))
    (return 0)))

;; Spend the challenge on a request. Return its AMBC size, or an error, and keep its nonce and sequence number in h. The MAC
;; decides before the sequence number, and only a valid request with a newer one, compared unsigned, moves last_reload_seq.
(def- verify ((auth (ptr u8 mut)) (req (ptr u8)) (n i64) (h (ptr RaHead mut) :borrowed)) -> i64
  (if (or (ptr-null? auth) (ptr-null? req)) (return -1))
  (if (= (ptr-load-u8 auth (offsetof AmReloadAuth challenge_open)) 0) (return -28))
  (ptr-put-u8! auth (offsetof AmReloadAuth challenge_open) 0)
  (let ((body i64 (call-leaf body-size req n 1)) (seq i64 0) (out (ptr u8 mut) (null-ptr)))
    (if (< body 0) (return body))
    (set! seq (call-leaf word req 16 8))
    (call-leaf put-head h req seq)
    (if (!= (call-leaf mac (ptr-add auth (offsetof AmReloadAuth key)) (ptr-add auth (offsetof AmReloadAuth nonce_h)) h
                       (ptr-add req 60) body 0 out (ptr-add req 28)) 0) (return -28))
    (if (u<= seq (call-leaf word auth (offsetof AmReloadAuth last_reload_seq) 8)) (return -29))
    (call-leaf put-word auth (offsetof AmReloadAuth last_reload_seq) seq)
    (return body)))

;; Verify a request and point at its AMBC.
(def am_reload_verify_request ((auth (ptr u8 mut)) (req (ptr u8)) (n usize) (out_ambc (ptr RaCell mut))
                               (out_len (ptr u32 mut)) (out_seq (ptr u64 mut)) (out_nonce_c (ptr u8 mut))) -> isize
  (alloca-fixed h RaHead
    (let ((body i64 (call-leaf verify auth req n h)))
      (if (< body 0) (return body))
      (if (not (ptr-null? out_ambc)) (field-put! RaCell p out_ambc (ptr-add req 60)))
      (if (not (ptr-null? out_len)) (ptr-put-u32! out_len 0 body))
      (if (not (ptr-null? out_seq)) (ptr-put-u64! out_seq 0 (field-get RaHead seq h)))
      (if (not (ptr-null? out_nonce_c))
        (progn
          (call-leaf put-word out_nonce_c 0 (field-get RaHead lo h))
          (call-leaf put-word out_nonce_c 8 (field-get RaHead hi h))))
      (return 0))))

;; Reload only after the request is verified, and answer with a MAC of the reload's result. Otherwise host_mac is zero. It
;; may lie in the request, so it is written last.
(def am_app_hot_reload_authenticated ((app (ptr u8 mut)) (auth (ptr u8 mut)) (req (ptr u8)) (n usize) (vp (ptr u8))
                                      (vp_len usize) (patch (ptr u8 mut)) (measure (ptr u8 mut))
                                      (host_mac (ptr u8 mut))) -> isize
  (alloca-fixed h RaHead
    (let ((rc i64 (call-leaf verify auth req n h)) (ambc (ptr u8) (null-ptr)) (sent (ptr u8) (null-ptr)))
      (if (< rc 0)
        (progn
          (if (not (ptr-null? host_mac)) (call-leaf clear host_mac 32))
          (return rc)))
      (set! rc (c_reload app (ptr-add req 60) rc vp vp_len patch measure))
      (if (not (ptr-null? host_mac))
        (call-leaf mac (ptr-add auth (offsetof AmReloadAuth key)) (ptr-add auth (offsetof AmReloadAuth nonce_h)) h ambc rc 1
                   host_mac sent))
      (return rc))))
