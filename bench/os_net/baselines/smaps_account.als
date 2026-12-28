;;; Account for one fgets chunk from Linux /proc/<pid>/smaps.
(struct-layout SmapsTotals (rss i64) (pss i64) (anon_rw i64) (in_anon_rw i64))

;; Search for the first occurrence of a field marker within this chunk.
(def- find_bytes ((line (slice u8)) (needle (slice u8))) -> i64
  (let ((i i64 0))
    (while (<= i (- (len line) (len needle)))
      (let ((j i64 0))
        (while (and (< j (len needle)) (= (at line (+ i j)) (at needle j)))
          (set! j (+ j 1)))
        (if (= j (len needle)) (return i)))
      (set! i (+ i 1)))
    (return -1)))

;; Match the original hexadecimal-initial header detection.
(def- header ((line (slice u8))) -> i64
  (if (= (len line) 0) (return 0))
  (let ((c i64 (at line 0)))
    (if (and (or (and (>= c 48) (<= c 57))
                 (and (>= c 65) (<= c 70))
                 (and (>= c 97) (<= c 102)))
             (>= (call-leaf find_bytes line (bytes "-")) 0))
      (return 1))
    (return 0)))

;; Count private read/write mappings with zero device and inode and no name.
(def- anonymous_rw ((line (slice u8))) -> i64
  (let ((device i64 (call-leaf find_bytes line (bytes " 00:00 0"))))
    (if (or (< device 0) (< (call-leaf find_bytes line (bytes " rw-p ")) 0)) (return 0))
    (let ((i i64 (+ device 8)))
      (while (and (< i (len line)) (or (= (at line i) 32) (= (at line i) 9)))
        (set! i (+ i 1)))
      (if (or (= i (len line)) (= (at line i) 10)) (return 1))
      (return 0))))

;; Read the signed decimal field using the Linux LP64 sscanf %ld range.
(def- kib ((line (slice u8))) -> (values i64 i64)
  (let ((i i64 4) (negative i64 0) (value i64 0) (digits i64 0) (limit i64 7))
    (while (and (< i (len line))
                (or (= (at line i) 32) (and (>= (at line i) 9) (<= (at line i) 13))))
      (set! i (+ i 1)))
    (if (< i (len line))
      (cond
        ((= (at line i) 45)
         (set! negative 1)
         (set! limit 8)
         (set! i (+ i 1)))
        ((= (at line i) 43) (set! i (+ i 1)))))
    (while (and (< i (len line)) (>= (at line i) 48) (<= (at line i) 57))
      (let ((digit i64 (- (at line i) 48)))
        (if (or (u> value 922337203685477580)
                (and (= value 922337203685477580) (> digit limit)))
          (if (= negative 1)
            (return (values 1 -9223372036854775808))
            (return (values 1 9223372036854775807))))
        (set! value (+ (* value 10) digit)))
      (set! digits 1)
      (set! i (+ i 1)))
    (if (= negative 1)
      (return (values digits (- 0 value)))
      (return (values digits value)))))

;; Update the totals and carry the current mapping classification across chunks.
(def smaps_account ((line (slice u8)) (totals (slice u8 mut))) -> i64
  (if (or (slice-null? line) (slice-null? totals) (< (len totals) (sizeof SmapsTotals)))
    (return -1))
  (if (= (call-leaf header line) 1)
    (field-put! SmapsTotals in_anon_rw totals 0 (call-leaf anonymous_rw line))
    (if (>= (len line) 4)
      ;; Little-endian prefixes "Rss:" and "Pss:".
      (let ((key i64 (load-u32 line 0)))
        (if (or (= key 0x3a737352) (= key 0x3a737350))
          (let-mv ((found i64) (kb i64)) (call-leaf kib line)
            (if (= found 1)
              (if (= key 0x3a737352)
                (progn
                  (field-put! SmapsTotals rss totals 0 (+ (field-get SmapsTotals rss totals 0) kb))
                  (if (= (field-get SmapsTotals in_anon_rw totals 0) 1)
                    (field-put! SmapsTotals anon_rw totals 0 (+ (field-get SmapsTotals anon_rw totals 0) kb))))
                (field-put! SmapsTotals pss totals 0 (+ (field-get SmapsTotals pss totals 0) kb)))))))))
  (return 0))
