;;; Zero-GC wire admission for native.share, native.clipboard and native.open_url.
;;; The host lends independent decoded byte spans and four i64 result slots.

;; Parse k hex digits starting at p without looking past s, or return -1.
(def- nsv-hexn ((s (slice u8)) (p i64) (k i64)) -> i64
  (if (or (< p 0) (> p (- (len s) k))) (return -1))
  (let ((v i64 0) (end i64 (+ p k)))
    (while (< p end)
      (let* ((c i64 (at s p))
             (d i64 (- c 48))
             (q i64 (- (bit-or c 32) 97)))
        (if (not (u<= d 9))
          (progn
            (if (not (u<= q 5)) (return -1))
            (set! d (+ q 10))))
        (set! v (+ (shl v 4) d)))
      (set! p (+ p 1)))
    (return v)))

;; Match s[0..n) against the bytes at off in the packed service and key table, last byte first.
(def- nsv-eq ((s (slice u8)) (n i64) (off i64)) -> i64
  (let ((lit (slice u8) (bytes "native.share....native.clipboardnative.open_urltitletext.url")))
    (while (> n 0)
      (set! n (- n 1))
      (if (!= (at s n) (at lit (+ off n))) (return 0)))
    (return 1)))

;; Require a literal HTTPS scheme, bounded lowercase DNS labels and complete escapes. The word is "https://".
(def am_https_url_valid ((s (slice u8))) -> i64
  (if (or (slice-null? s) (< (len s) 11) (> (len s) 2048)
          (!= (load-u64 s 0) 0x2f2f3a7370747468)) (return 0))
  (let ((i i64 8) (start i64 8) (first i64 0))
    ;; Each turn scans one label, then checks its length, its first byte and its last.
    (while (= 0 0)
      (while (< i (len s))
        (let ((c i64 (at s i)))
          (if (not (or (u<= (- c 97) 25) (u<= (- c 48) 9) (= c 45))) (break)))
        (set! i (+ i 1)))
      (if (u> (- (- i start) 1) 62) (return 0))
      (set! first (at s start))
      (if (or (= first 45) (= (at s (- i 1)) 45)) (return 0))
      (if (>= i (len s)) (break))
      (let ((c i64 (at s i)))
        (if (!= c 46)
          (progn
            (if (not (or (= c 47) (= c 63) (= c 35))) (return 0))
            (break))))
      (set! i (+ i 1))
      (set! start i))
    (if (or (> (- i 8) 253) (= start 8) (u> (- first 97) 25)) (return 0))
    (while (< i (len s))
      (let ((c i64 (at s i)))
        (if (= c 37)
          (progn
            (if (< (call-leaf nsv-hexn s (+ i 1) 2) 0) (return 0))
            (set! i (+ i 2)))
          (if (not (or (u<= (- c 97) 25) (= c 126)))
            (let ((d i64 (- c 33)))
              (if (or (u> d 62) (= (bit-and (shr 0x43ffffffd7ffffed d) 1) 0))
                (return 0))))))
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

;; Validate the decoded UTF-8 in one pass; w continuation bytes are still due, and a is the lead before the first one.
(def- nsv-utf8 ((s (slice u8)) (n i64)) -> i64
  (if (or (< n 0) (> n (len s))) (return 0))
  (let ((i i64 0) (a i64 0) (w i64 0))
    (while (< i n)
      (let ((b i64 (at s i)))
        (if (= w 0)
          (if (>= b 128)
            (progn
              (set! a b)
              (if (u> (- a 194) 50) (return 0))
              (set! w (+ (+ 1 (if (>= a 224) 1 0)) (if (>= a 240) 1 0)))))
          (progn
            (if (or (!= (bit-and b 192) 128)
                    (and (= a 224) (< b 160)) (and (= a 237) (>= b 160))
                    (and (= a 240) (< b 144)) (and (= a 244) (> b 143))) (return 0))
            (set! a 0)
            (set! w (- w 1)))))
      (set! i (+ i 1)))
    (return (if (= w 0) 1 0))))

;; Decode the escape after a backslash at i; return (next, bytes), or -1 for next. The first UTF-8 byte is the lowest
;; one of the word, and no byte is zero, since \u0000 is refused.
(def- nsv-esc ((s (slice u8)) (i i64)) -> (values i64 i64)
  (if (or (< i 0) (>= i (len s))) (return (values -1 0)))
  (let* ((c i64 (at s i)) (k i64 (- c 98)) (bs i64 0) (lim i64 63))
    (set! i (+ i 1))
    (if (or (= c 34) (= c 92) (= c 47)) (return (values i c)))
    (if (u<= k 18)
      (let ((e i64 (bit-and (shr 0x86003000005001 (* k 3)) 7)))
        (if (= e 0) (return (values -1 0)))
        (return (values i (+ e 7)))))
    (if (!= c 117) (return (values -1 0)))
    (set! c (call-leaf nsv-hexn s i 4))
    (if (or (<= c 0) (= (shr c 10) 55)) (return (values -1 0)))
    (set! i (+ i 4))
    (if (= (shr c 10) 54)
      (progn
        (if (or (< i 0) (> i (- (len s) 6)) (!= (load-u16 s i) 0x755c)) (return (values -1 0)))
        (let ((lo i64 (call-leaf nsv-hexn s (+ i 2) 4)))
          (if (!= (sar lo 10) 55) (return (values -1 0)))
          (set! c (+ (shl c 10) (- lo (- 0x360dc00 0x10000)))))
        (set! i (+ i 6))))
    (if (< c 128) (return (values i c)))
    ;; lim is the largest payload of the lead byte so far: 31, 15 or 7 after one, two or three continuation bytes.
    (while (> c lim)
      (set! bs (shl (bit-or bs (bit-or (bit-and c 63) 128)) 8))
      (set! c (shr c 6))
      (set! lim (shr lim 1)))
    (return (values i (bit-or bs (+ c (- 254 (* lim 2))))))))

;; Decode at i; return (next, length). A failed decode leaves the cursor unpublished.
(def- nsv-string ((s (slice u8)) (i i64) (out (slice u8 mut))) -> (values i64 i64)
  (if (or (< i 0) (>= i (len s)) (!= (at s i) 34)) (return (values -1 0)))
  (set! i (+ i 1))
  (let ((n i64 0))
    (while (< i (len s))
      (let ((c i64 (at s i)))
        (set! i (+ i 1))
        (if (= c 34)
          (return (values (if (= (call-leaf nsv-utf8 out n) 0) -1 i) n)))
        (if (or (< c 32) (slice-null? out)) (return (values -1 0)))
        (if (= c 92)
          (let-mv ((next i64) (bs i64)) (call-leaf nsv-esc s i)
            ;; A scalar that does not fit writes none of its bytes.
            (let ((room i64 (- (len out) n)))
              (if (or (< next 0) (<= room 0) (and (< room 4) (!= (shr bs (* room 8)) 0))) (return (values -1 0))))
            (set! i next)
            (while (!= bs 0)
              (put! out n (bit-and bs 255))
              (set! n (+ n 1))
              (set! bs (shr bs 8))))
          (progn
            (if (>= n (len out)) (return (values -1 0)))
            (put! out n c)
            (set! n (+ n 1))))))
    (return (values -1 0))))

;; Publish the two scalar cursor words on success only. An empty output may be NULL.
(def am_nsv_string ((s (slice u8)) (out (slice u8 mut)) (io (ptr i64 mut))) -> i64
  (if (or (slice-null? s) (ptr-null? io)) (return 0))
  (let-mv ((next i64) (n i64)) (call-leaf nsv-string s (ptr-load-i64 io 0) out)
    (if (< next 0) (return 0))
    (ptr-put-i64! io 0 next)
    (ptr-put-i64! io 1 n)
    (return 1)))

;; Read the next non-whitespace delimiter byte at or after i and skip whitespace after it.
(def- nsv-punct ((s (slice u8)) (i i64)) -> (values i64 i64)
  (set! i (call-leaf am_nsv_ws s i))
  (if (or (< i 0) (>= i (len s))) (return (values -1 0)))
  (return (values (call-leaf am_nsv_ws s (+ i 1)) (at s i))))

;; Decode into out[0..cap) when out has at least cap bytes; return (next, length).
(def- nsv-dec ((s (slice u8)) (i i64) (out (slice u8 mut)) (cap i64)) -> (values i64 i64)
  (if (or (< cap 0) (< (len out) cap)) (return (values -1 0)))
  (slice-sub dst out 0 cap)
  (let-mv ((nx i64) (n i64)) (call-leaf nsv-string s i dst)
    (return (values nx n))))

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
  ;; Two bits for each id length: 12 is share (1), 16 is clipboard (2) and 15 is open_url (3).
  (let* ((idn i64 (len id))
         (svc i64 (if (u<= idn 16) (bit-and (shr 0x2c1000000 (* idn 2)) 3) 0)))
    (if (or (= svc 0) (= (call-leaf nsv-eq id idn (shl (- svc 1) 4)) 0)) (return -26))
    (let-mv ((i0 i64) (open i64)) (call-leaf nsv-punct s 0)
      (if (!= open 123) (return -26))
      (slice-sub key scratch 0 32)
      (let ((i i64 i0) (seen i64 0))
        (while (= 0 0)
          (let-mv ((next i64) (klen i64)) (call-leaf nsv-string s i key)
            (let-mv ((vi i64) (colon i64)) (call-leaf nsv-punct s next)
              (let ((slot i64 (- 5 klen)))
                (if (or (!= colon 58) (u> slot 2) (not (or (= svc 1) (= (+ slot 1) svc)))
                        (!= (bit-and seen (shl 1 slot)) 0)
                        (= (call-leaf nsv-eq key klen (+ 47 (* slot 5))) 0))
                  (return -26))
                (let ((vlen i64 0))
                  (cond
                    ((= slot 0)
                     (let-mv ((nx i64) (n i64)) (call-leaf nsv-dec s vi title 120)
                       (set! i nx) (set! vlen n)))
                    ((= slot 1)
                     (let-mv ((nx i64) (n i64)) (call-leaf nsv-dec s vi text (if (= svc 1) 1024 7800))
                       (set! i nx) (set! vlen n)))
                    (t
                     (let-mv ((nx i64) (n i64)) (call-leaf nsv-dec s vi url 2048)
                       (set! i nx) (set! vlen n))))
                  (if (< i 0) (return -26))
                  (ptr-put-i64! result slot vlen)
                  (if (and (= svc 2) (= vlen 0)) (return -26))
                  (if (= slot 2)
                    (progn
                      (if (or (< vlen 0) (> vlen (len url))) (return -26))
                      (slice-sub u url 0 vlen)
                      (if (= (call-leaf am_https_url_valid u) 0) (return -26))))
                  (set! seen (bit-or seen (shl 1 slot)))
                  (ptr-put-i64! result 3 seen)))))
          (let-mv ((after i64) (sep i64)) (call-leaf nsv-punct s i)
            (set! i after)
            (if (= sep 125)
              (if (and (= i (len s)) (!= (bit-and (ptr-load-i64 result 3) 6) 0)) (return 0)))
            (if (!= sep 44) (return -26))))))))
