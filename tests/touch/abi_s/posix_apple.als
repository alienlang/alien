;;; Darwin socket ABI: sin_len precedes the one-byte family; no Linux SOCK_CLOEXEC flag is used.
(struct-layout TestSockaddr (length u8) (family u8) (port u16) (addr u32) (padding (array u8 8)))
(extern-c tp-errno-address () -> (ptr i32) "__error")
(def am_t_posix_errno () -> i32 (return (ptr-load-i32 (tp-errno-address) 0)))
(def- tp-family ((a (ptr TestSockaddr mut) :borrowed)) -> void
  (field-put! TestSockaddr length a (sizeof TestSockaddr))
  (field-put! TestSockaddr family a 2) (return))
(def- tp-clock () -> i32 (return 6))
(def- tp-sol () -> i32 (return 65535))
(def- tp-rcvbuf () -> i32 (return 4098))
(def- tp-reuse () -> i32 (return 4))
(def- tp-linger () -> i32 (return 128))
(def- tp-nonblock () -> i32 (return 4))
(def- tp-again () -> i32 (return 35))
