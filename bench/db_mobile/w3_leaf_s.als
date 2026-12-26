;;; bench/db_mobile/w3_leaf_s.als -- Row generation, ADMQ insert encoding, ADMP row decoding and FNV-1a row digests of
;;; the W3 durable benchmark, shared by w3_durable.aln and the timed loops of bench_w3_durable.c. Typed Alien-S, so
;;; a call from a timed loop costs a plain C call and allocates nothing.

;; AdmConfig and AdmOpenOptsV2 of adm_core.h, which bench_w3_durable.c compares with these field by field at build time.
(struct-layout W3Config
  (root_dir c-ptr) (container_dir c-ptr) (process_budget_bytes u64) (max_open_slots u32) (reserved u32))
(struct-layout W3OpenOpts
  (struct_size u32) (abi_version u32) (require_writable i32) (mmap_override i32) (open_defs_mv c-ptr) (open_defs_mv_len usize)
  (open_verify i32) (seg_format_override i32))
;; A decoded row: key, value, and the offset and length of the text in the reply.
(struct-layout W3Row (key i64) (val i64) (body i64) (len i64))
;; Header of an ADMR reply (lib/db_mobile/proto.aln).
(struct-layout Reply (magic u32) (version u32) (total u32) (status u32))

;; Fill in an AdmConfig for the directories at addresses root and container, with default limits.
(def w3_config ((dst (slice u8 mut)) (root i64) (container i64) (budget i64)) -> i64
  (slice-memset! dst 0 0 (sizeof W3Config))
  (field-put! W3Config root_dir dst 0 root)
  (field-put! W3Config container_dir dst 0 container)
  (field-put! W3Config process_budget_bytes dst 0 budget)
  (return (sizeof W3Config)))

;; Fill in an AdmOpenOptsV2 for a writable database with version 2 segments, default mmap and no search definitions, that
;; verifies checksums as given: 1 = all at open, 2 = each block when it is first read.
(def w3_open_opts ((dst (slice u8 mut)) (verify i64)) -> i64
  (slice-memset! dst 0 0 (sizeof W3OpenOpts))
  (field-put! W3OpenOpts struct_size dst 0 (sizeof W3OpenOpts))
  (field-put! W3OpenOpts abi_version dst 0 2)
  (field-put! W3OpenOpts require_writable dst 0 1)
  (field-put! W3OpenOpts open_verify dst 0 verify)
  (field-put! W3OpenOpts seg_format_override dst 0 2)
  (return (sizeof W3OpenOpts)))

;; 1 if buf is a whole ADMR reply with status 0, given the CRC32C of all but its last four bytes; else 0.
(def w3_reply_ok ((buf (slice u8)) (crc i64)) -> i64
  (let ((n i64 (len buf)))
    (if (< n 21) (return 0))
    (return (if (and (= (field-get Reply magic buf 0) 1380795457) (= (field-get Reply version buf 0) 1)
                     (= (field-get Reply total buf 0) n) (= (field-get Reply status buf 0) 0)
                     (= (load-u32 buf (- n 4)) crc))
              1 0))))

(const-bytes row-text "item-000000-payload-v1-durable-oltp-record-0000")

;; Next pseudo-random key in 1..span: one xorshift32 step on *state, reduced modulo span.
(def w3_pick ((state (ptr u32 mut)) (span i64)) -> i64
  (let ((x i64 (ptr-load-u32 state 0)))
    (set! x (bit-and (bit-xor x (shl x 13)) 4294967295))
    (set! x (bit-xor x (shr x 17)))
    (set! x (bit-and (bit-xor x (shl x 5)) 4294967295))
    (ptr-put-u32! state 0 x)
    (return (+ (mod x span) 1))))

;; The integer column of row pk.
(def w3_row_val ((pk i64)) -> i64
  (return (bit-and (* pk 2654435761) 2147483647)))

;; Write v as decimal digits that end just before end, over the zeros of the template.
(def- put_digits ((dst (slice u8 mut)) (end i64) (v i64)) -> i64
  (while (> v 0)
    (set! end (- end 1))
    (put! dst end (+ 48 (mod v 10)))
    (set! v (/ v 10)))
  (return end))

;; Write the text column of row pk (1..999999) at dst[off..]; returns the end offset, or -1 if it does not fit.
(def w3_row_body ((dst (slice u8 mut)) (off i64) (pk i64)) -> i64
  (let ((n i64 (len row-text)))
    (if (or (< pk 1) (> pk 999999) (< off 0) (< (len dst) n) (> off (- (len dst) n))) (return -1))
    (slice-memcpy! dst off row-text 0 n)
    (call-leaf put_digits dst (+ off 11) pk)
    (call-leaf put_digits dst (+ off n) (mod (* pk 7919) 10000))
    (return (+ off n))))

;; Write an ADMP list header (tag 7) or integer (tag 3) at dst[off..]; returns the next offset.
(def- put_list ((dst (slice u8 mut)) (off i64) (n i64)) -> i64
  (put! dst off 7)
  (put-u32! dst (+ off 1) n)
  (return (+ off 5)))
(def- put_int ((dst (slice u8 mut)) (off i64) (v i64)) -> i64
  (put! dst off 3)
  (put-u64! dst (+ off 1) v)
  (return (+ off 9)))

;; Encode the ADMQ write request (op 16) that inserts rows first..first+n-1 into table 1. Returns its length without the
;; trailing CRC32C, which the caller appends, or -1 if a row is out of range.
(def w3_insert_request ((dst (slice u8 mut)) (first i64) (n i64) (budget i64)) -> i64
  (let ((p i64 16) (pk i64 first))
    (set! p (call-leaf put_list dst p 2))
    (set! p (call-leaf put_list dst p n))
    (while (< pk (+ first n))
      (set! p (call-leaf put_list dst p 3))
      (set! p (call-leaf put_int dst p 1)) ; insert
      (set! p (call-leaf put_int dst p 1)) ; table 1
      (set! p (call-leaf put_list dst p 2))
      (set! p (call-leaf put_int dst p pk))
      (set! p (call-leaf put_list dst p 3))
      (set! p (call-leaf put_int dst p pk))
      (set! p (call-leaf put_int dst p (call-leaf w3_row_val pk)))
      (put! dst p 5)
      (put-u32! dst (+ p 1) (len row-text))
      (set! p (call-leaf w3_row_body dst (+ p 5) pk))
      (if (< p 0) (return -1))
      (set! pk (+ pk 1)))
    (set! p (call-leaf put_int dst p budget))
    (put-u32! dst 0 1364018241) ; "ADMQ"
    (put-u32! dst 4 1)
    (put-u32! dst 8 (+ p 4))
    (put-u32! dst 12 16)
    (return p)))

;; Digest h extended by the eight little-endian bytes of v.
(def- mix_u64 ((h i64) (v i64)) -> i64
  (let ((k i64 0))
    (while (< k 8)
      (set! h (* (bit-xor h (bit-and v 255)) 1099511628211))
      (set! v (shr v 8))
      (set! k (+ k 1)))
    (return h)))

;; FNV-1a digest h extended by one row: key, value, text length and text.
(def w3_hash_row ((h i64) (pk i64) (val i64) (body (slice u8))) -> i64
  (set! h (call-leaf mix_u64 h pk))
  (set! h (call-leaf mix_u64 h val))
  (set! h (call-leaf mix_u64 h (len body)))
  (let ((i i64 0))
    (while (< i (len body))
      (set! h (* (bit-xor h (at body i)) 1099511628211))
      (set! i (+ i 1)))
    (return h)))

;; Decode the row [key [key val body]] at buf[pos..] into out; returns the next
;; position, or -1 if the row is malformed or its two keys differ.
(def- read_row ((buf (slice u8)) (pos i64) (out (slice u8 mut))) -> i64
  (if (or (< (len out) (sizeof W3Row)) (< (len buf) 42) (< pos 0) (> pos (- (len buf) 42))) (return -1))
  (if (or (!= (at buf pos) 7) (!= (load-u32 buf (+ pos 1)) 2)
          (!= (at buf (+ pos 5)) 3)
          (!= (at buf (+ pos 14)) 7) (!= (load-u32 buf (+ pos 15)) 3)
          (!= (at buf (+ pos 19)) 3) (!= (at buf (+ pos 28)) 3) (!= (at buf (+ pos 37)) 5))
    (return -1))
  (let ((key i64 (load-u64 buf (+ pos 6))) (n i64 (load-u32 buf (+ pos 38))) (body i64 (+ pos 42)))
    (if (or (!= key (load-u64 buf (+ pos 20))) (> n (- (len buf) body))) (return -1))
    (field-put! W3Row key out 0 key)
    (field-put! W3Row val out 0 (load-u64 buf (+ pos 29)))
    (field-put! W3Row body out 0 body)
    (field-put! W3Row len out 0 n)
    (return (+ body n))))

;; Decode the reply [found row] of adm_db_get_pk, which must be exactly row pk, as read_row does; returns 1, or 0.
(def w3_point_row ((buf (slice u8)) (pk i64) (out (slice u8 mut))) -> i64
  (if (or (< (len buf) 6) (!= (at buf 0) 7) (!= (load-u32 buf 1) 2) (!= (at buf 5) 2)) (return 0))
  (if (!= (call-leaf read_row buf 6 out) (len buf)) (return 0))
  (return (if (= (field-get W3Row key out 0) pk) 1 0)))

;; 1 if buf is the reply of adm_db_get_pk for row pk as generated, else 0.
(def w3_is_row ((buf (slice u8)) (pk i64)) -> i64
  (local-buf row 32)
  (return (if (and (= (call-leaf w3_point_row buf pk row) 1) (= (field-get W3Row val row 0) (call-leaf w3_row_val pk))) 1 0)))

;; Decode the reply of adm_db_range_pk, which must be exactly rows lo..hi in order, and extend the digest *hash by them;
;; returns 1, or 0 with *hash as it was if the reply is anything else.
(def w3_range_rows ((buf (slice u8)) (lo i64) (hi i64) (hash (ptr i64 mut))) -> i64
  (local-buf row 32)
  (if (or (< (len buf) 5) (!= (at buf 0) 7) (!= (load-u32 buf 1) (+ (- hi lo) 1))) (return 0))
  (let ((pos i64 5) (pk i64 lo) (h i64 (ptr-load-i64 hash 0)))
    (while (<= pk hi)
      (set! pos (call-leaf read_row buf pos row))
      (if (or (< pos 0) (!= (field-get W3Row key row 0) pk)) (return 0))
      (slice-sub body buf (field-get W3Row body row 0) (field-get W3Row len row 0))
      (set! h (call-leaf w3_hash_row h pk (field-get W3Row val row 0) body))
      (set! pk (+ pk 1)))
    (if (!= pos (len buf)) (return 0))
    (ptr-put-i64! hash 0 h)
    (return 1)))

;; Sort xs[0..n-1] ascending (heapsort).
(def w3_sort ((xs (ptr i64 mut)) (n i64)) -> i64
  (let ((heap i64 (/ n 2)) (end i64 n))
    (while (> end 1)
      (if (> heap 0)
        (set! heap (- heap 1)) ; still building the heap
        (let ((top i64 (ptr-load-i64 xs 0)))
          (set! end (- end 1))
          (ptr-put-i64! xs 0 (ptr-load-i64 xs end))
          (ptr-put-i64! xs end top)))
      (let ((at i64 heap) (v i64 (ptr-load-i64 xs heap)) (kid i64 (+ (* 2 heap) 1)))
        (while (< kid end)
          (if (and (< (+ kid 1) end) (< (ptr-load-i64 xs kid) (ptr-load-i64 xs (+ kid 1)))) (set! kid (+ kid 1)))
          (if (>= v (ptr-load-i64 xs kid)) (break))
          (ptr-put-i64! xs at (ptr-load-i64 xs kid))
          (set! at kid)
          (set! kid (+ (* 2 at) 1)))
        (ptr-put-i64! xs at v)))
    (return n)))
