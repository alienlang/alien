;;; Zero-GC wire admission for native.share, native.clipboard and native.open_url.
;;; The host lends independent decoded byte spans and four i64 result slots.

;; Hex digit value or -1.
(def- nsv-hex ((c i64)) -> i64
  (let ((q i64 (- (bit-or c 32) 97)))
    (return (cond ((u<= (- c 48) 9) (- c 48)) ((u<= q 5) (+ q 10)) (t -1)))))

;; Four hex digits, without looking beyond the JSON body.
(def- nsv-hex4 ((s (slice u8)) (p i64)) -> i64
  (if (> p (- (len s) 4)) (return -1))
  (let ((v i64 0) (end i64 (+ p 4)))
    (while (< p end)
      (let ((h i64 (call-leaf nsv-hex (at s p))))
        (if (< h 0) (return -1))
        (set! v (bit-or (shl v 4) h)))
      (set! p (+ p 1)))
    (return v)))

;; Delimiters that end the DNS authority.
(def- nsv-authority-end ((c i64)) -> i64
  (return (if (or (= c 47) (= c 63) (= c 35)) 1 0)))

;; RFC 3986 ASCII bytes allowed after the authority, apart from escapes.
(def- nsv-url-tail ((c i64)) -> i64
  (return (if (or (u<= (- (bit-or c 32) 97) 25) (u<= (- c 48) 9)
                  (= c 45) (= c 46) (= c 95) (= c 126) (= c 33) (= c 36) (= c 38) (= c 39)
                  (u<= (- c 40) 4) (= c 59) (= c 61) (= c 58) (= c 64)
                  (= (call-leaf nsv-authority-end c) 1)) 1 0)))

;; Require a literal HTTPS scheme, bounded lowercase DNS labels and complete escapes.
(def am_https_url_valid ((s (slice u8))) -> i64
  (if (or (slice-null? s) (< (len s) 11) (> (len s) 2048)
          (!= (slice-memcmp s 0 (bytes "https://") 0 8) 0)) (return 0))
  (let ((i i64 8) (labels i64 0) (label i64 0) (first i64 0) (prev i64 0))
    (while (< i (len s))
      (let ((c i64 (at s i)))
        (if (= (call-leaf nsv-authority-end c) 1) (break))
        (if (= c 46)
          (progn
            (if (or (= label 0) (= prev 45)) (return 0))
            (set! labels (+ labels 1))
            (set! label 0))
          (progn
            (if (not (or (u<= (- c 97) 25) (u<= (- c 48) 9) (= c 45))) (return 0))
            (if (= label 0) (progn (if (= c 45) (return 0)) (set! first c)))
            (set! label (+ label 1))
            (if (> label 63) (return 0))
            (set! prev c))))
      (set! i (+ i 1)))
    (if (or (> (- i 8) 253) (= label 0) (= prev 45) (= labels 0) (u> (- first 97) 25)) (return 0))
    (while (< i (len s))
      (let ((c i64 (at s i)))
        (if (= c 37)
          (progn
            (if (>= (+ i 2) (len s)) (return 0))
            (if (or (< (call-leaf nsv-hex (at s (+ i 1))) 0) (< (call-leaf nsv-hex (at s (+ i 2))) 0)) (return 0))
            (set! i (+ i 2)))
          (if (= (call-leaf nsv-url-tail c) 0) (return 0))))
      (set! i (+ i 1)))
    (return 1)))

;; Skip only JSON whitespace at and after the given byte cursor.
(def am_nsv_ws ((s (slice u8)) (i i64)) -> i64
  (if (or (slice-null? s) (< i 0)) (return i))
  (while (< i (len s))
    (let ((c i64 (at s i)))
      (if (not (or (= c 32) (= c 9) (= c 10) (= c 13))) (break)))
    (set! i (+ i 1)))
  (return i))

;; Validate the decoded UTF-8; escaped scalars are already encoded canonically.
(def- nsv-utf8 ((s (slice u8)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((a i64 (at s i))
             (w i64 (cond ((< a 128) 1) ((u<= (- a 194) 29) 2) ((u<= (- a 224) 15) 3)
                          ((u<= (- a 240) 4) 4) (t 0))))
        (if (or (= w 0) (> w (- n i))) (return 0))
        (if (> w 1)
          (let ((b i64 (at s (+ i 1))) (j i64 1))
            (if (or (and (= a 224) (< b 160)) (and (= a 237) (>= b 160))
                    (and (= a 240) (< b 144)) (and (= a 244) (> b 143))) (return 0))
            (while (< j w)
              (if (!= (bit-and (at s (+ i j)) 192) 128) (return 0))
              (set! j (+ j 1)))))
        (set! i (+ i w))))
    (return 1)))

;; Decode at i; return (next, length). A failed decode leaves the cursor unpublished.
(def- nsv-string ((s (slice u8)) (i i64) (out (slice u8 mut))) -> (values i64 i64)
  (if (or (< (len out) 0) (< i 0) (>= i (len s)) (!= (at s i) 34)) (return (values -1 0)))
  (set! i (+ i 1))
  (let ((n i64 0))
    (while (< i (len s))
      (let ((c i64 (at s i)) (more i64 0))
        (set! i (+ i 1))
        (if (= c 34)
          (return (values (if (= (call-leaf nsv-utf8 out n) 0) -1 i) n)))
        (if (or (< c 32) (slice-null? out)) (return (values -1 0)))
        (if (= c 92)
          (progn
            (if (>= i (len s)) (return (values -1 0)))
            (set! c (at s i))
            (set! i (+ i 1))
            (cond
              ((= c 98) (set! c 8))
              ((= c 102) (set! c 12))
              ((= c 110) (set! c 10))
              ((= c 114) (set! c 13))
              ((= c 116) (set! c 9))
              ((= c 117)
               (set! c (call-leaf nsv-hex4 s i))
               (set! i (+ i 4))
               (if (or (<= c 0) (= (shr c 10) 55)) (return (values -1 0)))
               (if (= (shr c 10) 54)
                 (progn
                   (if (or (> i (- (len s) 6)) (!= (at s i) 92) (!= (at s (+ i 1)) 117)) (return (values -1 0)))
                   (let ((lo i64 (call-leaf nsv-hex4 s (+ i 2))))
                     (if (!= (sar lo 10) 55) (return (values -1 0)))
                     (set! c (+ (+ (shl (- c 0xd800) 10) (- lo 0xdc00)) 0x10000)))
                   (set! i (+ i 6))))
               (set! more (cond ((< c 128) 0) ((< c 2048) 1) ((< c 65536) 2) (t 3))))
              ((and (!= c 34) (!= c 92) (!= c 47)) (return (values -1 0))))))
        (if (>= more (- (len out) n)) (return (values -1 0)))
        (if (> more 0)
          (progn
            (put! out n (bit-or (bit-and (sar -128 more) 255) (shr c (* more 6))))
            (set! n (+ n 1))
            (while (> more 1)
              (set! more (- more 1))
              (put! out n (bit-or 128 (bit-and (shr c (* more 6)) 63)))
              (set! n (+ n 1)))
            (set! c (bit-or 128 (bit-and c 63)))))
        (put! out n c)
        (set! n (+ n 1))))
    (return (values -1 0))))

;; Publish the two scalar cursor words on success only. An empty output may be NULL.
(def am_nsv_string ((s (slice u8)) (out (slice u8 mut)) (io (ptr i64 mut))) -> i64
  (if (or (slice-null? s) (ptr-null? io)) (return 0))
  (let-mv ((next i64) (n i64)) (call-leaf nsv-string s (ptr-load-i64 io 0) out)
    (if (< next 0) (return 0))
    (ptr-put-i64! io 0 next)
    (ptr-put-i64! io 1 n)
    (return 1)))

;; Match a whole decoded key or service ID against a literal.
(def- nsv-eq ((s (slice u8)) (n i64) (lit (slice u8))) -> i64
  (return (if (and (= n (len lit)) (= (slice-memcmp s 0 lit 0 n) 0)) 1 0)))

;; Decode one bounded field; return its next cursor, or -1.
;; Result slots 0..2 are lengths in title/text/url order; slot 3 is the presence mask.
(def- nsv-field ((s (slice u8)) (i i64) (out (slice u8 mut)) (cap i64) (slot i64)
                 (svc i64) (result (ptr i64 mut))) -> i64
  (let ((flag i64 (shl 1 slot)) (seen i64 (ptr-load-i64 result 3)))
    (if (or (!= (bit-and seen flag) 0) (< (len out) cap)) (return -1))
    (slice-sub dst out 0 cap)
    (let-mv ((next i64) (n i64)) (call-leaf nsv-string s i dst)
      (if (< next 0) (return -1))
      (ptr-put-i64! result slot n)
      (if (and (= svc 2) (= n 0)) (return -1))
      (if (= slot 2)
        (progn
          (slice-sub url dst 0 n)
          (if (= (call-leaf am_https_url_valid url) 0) (return -1))))
      (ptr-put-i64! result 3 (bit-or seen flag))
      (return next))))

;; Validate and decode a complete flat service object. Result and byte buffers are disjoint.
;; Returns zero or -26 (AM_ERR_DISPATCH_FAILED), preserving partial lengths/flags on rejection.
(def am_nsv_parse ((id (slice u8)) (s (slice u8)) (title (slice u8 mut)) (text (slice u8 mut))
                   (url (slice u8 mut)) (scratch (slice u8 mut)) (result (ptr i64 mut))) -> i64
  (if (or (slice-null? id) (slice-null? s) (slice-null? title) (slice-null? text) (slice-null? url)
          (slice-null? scratch) (< (len scratch) 32) (ptr-null? result)) (return -26))
  (ptr-put-i64! result 0 0)
  (ptr-put-i64! result 1 0)
  (ptr-put-i64! result 2 0)
  (ptr-put-i64! result 3 0)
  (let ((svc i64 (cond ((= (call-leaf nsv-eq id (len id) (bytes "native.share")) 1) 1)
                       ((= (call-leaf nsv-eq id (len id) (bytes "native.clipboard")) 1) 2)
                       ((= (call-leaf nsv-eq id (len id) (bytes "native.open_url")) 1) 3) (t 0)))
        (i i64 (call-leaf am_nsv_ws s 0)))
    (if (or (= svc 0) (>= i (len s)) (!= (at s i) 123)) (return -26))
    (set! i (call-leaf am_nsv_ws s (+ i 1)))
    (slice-sub key scratch 0 32)
    (while (< i (len s))
      (let-mv ((next i64) (klen i64)) (call-leaf nsv-string s i key)
        (if (< next 0) (return -26))
        (set! i (call-leaf am_nsv_ws s next))
        (if (or (>= i (len s)) (!= (at s i) 58)) (return -26))
        (set! i (call-leaf am_nsv_ws s (+ i 1)))
        (set! i
          (cond
            ((and (= svc 1) (= (call-leaf nsv-eq key klen (bytes "title")) 1))
             (call-leaf nsv-field s i title 120 0 svc result))
            ((and (!= svc 3) (= (call-leaf nsv-eq key klen (bytes "text")) 1))
             (call-leaf nsv-field s i text (if (= svc 1) 1024 7800) 1 svc result))
            ((and (!= svc 2) (= (call-leaf nsv-eq key klen (bytes "url")) 1))
             (call-leaf nsv-field s i url 2048 2 svc result))
            (t -1))))
      (if (< i 0) (return -26))
      (set! i (call-leaf am_nsv_ws s i))
      (if (>= i (len s)) (return -26))
      (let ((c i64 (at s i)))
        (set! i (call-leaf am_nsv_ws s (+ i 1)))
        (if (= c 125)
          (return (if (and (= i (len s)) (!= (bit-and (ptr-load-i64 result 3) 6) 0)) 0 -26)))
        (if (!= c 44) (return -26))))
    (return -26)))
