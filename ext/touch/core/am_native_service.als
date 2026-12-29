;;; Zero-GC wire admission for native.share, native.clipboard and native.open_url.
;;; The host lends independent decoded byte spans and four i64 result slots.

;; Read one checked byte from s at index i.
(def- nsv-at ((s (slice u8)) (i i64)) -> i64
  (return (at s i)))

;; Write the low byte of b to out at index n and return the advanced length.
(def- nsv-put ((out (slice u8 mut)) (n i64) (b i64)) -> i64
  (put! out n (bit-and b 255))
  (return (+ n 1)))

;; Parse k hex digits starting at p without looking past s, or return -1.
(def- nsv-hexn ((s (slice u8)) (p i64) (k i64)) -> i64
  (if (or (< p 0) (> p (- (len s) k))) (return -1))
  (let ((v i64 0) (end i64 (+ p k)))
    (while (< p end)
      (let* ((c i64 (at s p))
             (d i64 (- c 48))
             (q i64 (- (bit-or c 32) 97))
             (h i64 (cond ((u<= d 9) d) ((u<= q 5) (+ q 10)) (t -1))))
        (if (< h 0) (return -1))
        (set! v (bit-or (shl v 4) h)))
      (set! p (+ p 1)))
    (return v)))

;; Match s[0..n) against [off..off+m) in the packed scheme, service and key table.
(def- nsv-eq ((s (slice u8)) (n i64) (off i64) (m i64)) -> i64
  (if (or (!= n m) (< n 0) (> n (len s)) (< off 0) (> (+ off m) 68)) (return 0))
  (let ((lit (slice u8) (bytes "https://native.share....native.clipboardnative.open_urltitletext.url")))
    (let ((i i64 0))
      (while (< i m)
        (if (!= (at s i) (at lit (+ off i))) (return 0))
        (set! i (+ i 1)))
      (return 1))))

;; Require a literal HTTPS scheme, bounded lowercase DNS labels and complete escapes.
(def am_https_url_valid ((s (slice u8))) -> i64
  (if (or (slice-null? s) (< (len s) 11) (> (len s) 2048)
          (= (call-leaf nsv-eq s 8 0 8) 0)) (return 0))
  (let ((i i64 8)
        (labels i64 0)
        (label i64 0)
        (first i64 0)
        (prev i64 0))
    (while (< i (len s))
      (let ((c i64 (at s i)))
        (if (or (= c 47) (= c 63) (= c 35)) (break))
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
            (if (< (call-leaf nsv-hexn s (+ i 1) 2) 0) (return 0))
            (set! i (+ i 2)))
          (let ((d i64 (- c 33)))
            (if (=
                  (cond
                    ((u<= d 62) (bit-and (shr 0x43ffffffd7ffffed d) 1))
                    ((or (u<= (- c 97) 25) (= c 126)) 1)
                    (t 0))
                  0)
              (return 0)))))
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
  (if (or (< n 0) (> n (len s))) (return 0))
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
  (if (or (< i 0) (>= i (len s)) (!= (call-leaf nsv-at s i) 34)) (return (values -1 0)))
  (set! i (+ i 1))
  (let ((n i64 0))
    (while (< i (len s))
      (let ((c i64 (call-leaf nsv-at s i)) (more i64 0))
        (set! i (+ i 1))
        (if (= c 34)
          (return (values (if (= (call-leaf nsv-utf8 out n) 0) -1 i) n)))
        (if (or (< c 32) (slice-null? out)) (return (values -1 0)))
        (if (= c 92)
          (progn
            (if (>= i (len s)) (return (values -1 0)))
            (set! c (call-leaf nsv-at s i))
            (set! i (+ i 1))
            (let ((k i64 (- c 98)))
              (cond
                ((u<= k 18)
                 (let ((e i64 (bit-and (shr 0x86003000005001 (* k 3)) 7)))
                   (if (= e 0) (return (values -1 0)))
                   (set! c (+ e 7))))
                ((= c 117)
                 (set! c (call-leaf nsv-hexn s i 4))
                 (if (or (<= c 0) (= (shr c 10) 55)) (return (values -1 0)))
                 (set! i (+ i 4))
                 (if (= (shr c 10) 54)
                   (progn
                     (if (or (> i (- (len s) 6)) (!= (call-leaf nsv-at s i) 92)
                             (!= (call-leaf nsv-at s (+ i 1)) 117)) (return (values -1 0)))
                     (let ((lo i64 (call-leaf nsv-hexn s (+ i 2) 4)))
                       (if (!= (sar lo 10) 55) (return (values -1 0)))
                       (set! c (+ (+ (shl (- c 0xd800) 10) (- lo 0xdc00)) 0x10000)))
                     (set! i (+ i 6))))
                 (set! more (cond ((< c 128) 0) ((< c 2048) 1) ((< c 65536) 2) (t 3))))
                ((= (if (or (= c 34) (= c 92) (= c 47)) 1 0) 0) (return (values -1 0)))))))
        (if (>= more (- (len out) n)) (return (values -1 0)))
        (set! n (call-leaf nsv-put out n (if (= more 0) c (bit-or (sar -128 more) (shr c (* more 6))))))
        (while (> more 0)
          (set! more (- more 1))
          (set! n (call-leaf nsv-put out n (bit-or 128 (bit-and (shr c (* more 6)) 63)))))))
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
  (if (or (< cap 0) (> cap 8192) (< (len out) cap)) (return (values -1 0)))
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
  (let* ((idn i64 (len id))
         (svc i64 (cond ((= idn 12) 1) ((= idn 16) 2) ((= idn 15) 3) (t 0))))
    (let-mv ((i0 i64) (open i64)) (call-leaf nsv-punct s 0)
      (if (or (= svc 0) (!= open 123)
              (= (call-leaf nsv-eq id idn (- (shl svc 4) 8) idn) 0))
        (return -26))
      (slice-sub key scratch 0 32)
      (let ((i i64 i0))
        (while (< i (len s))
          (let-mv ((next i64) (klen i64)) (call-leaf nsv-string s i key)
            (let-mv ((vi i64) (colon i64)) (call-leaf nsv-punct s next)
              (let ((slot i64 (- 5 klen))
                    (seen i64 (ptr-load-i64 result 3)))
                (if (or (!= colon 58) (u> slot 2) (not (or (= svc 1) (= (+ slot 1) svc)))
                        (!= (bit-and seen (shl 1 slot)) 0)
                        (= (call-leaf nsv-eq key klen (+ 55 (* slot 5)) klen) 0))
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
                  (ptr-put-i64! result (bit-and slot 3) vlen)
                  (if (and (= svc 2) (= vlen 0)) (return -26))
                  (if (= slot 2)
                    (progn
                      (if (or (< vlen 0) (> vlen (len url))) (return -26))
                      (slice-sub u url 0 vlen)
                      (if (= (call-leaf am_https_url_valid u) 0) (return -26))))
                  (ptr-put-i64! result 3 (bit-or seen (shl 1 slot)))))))
          (let-mv ((after i64) (sep i64)) (call-leaf nsv-punct s i)
            (set! i after)
            (if (= sep 125)
              (return (if (and (= i (len s)) (!= (bit-and (ptr-load-i64 result 3) 6) 0)) 0 -26)))
            (if (!= sep 44) (return -26))))
        (return -26)))))
