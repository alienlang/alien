;;; Whisper META tail validation (keys 5..16), prompt grammar and greedy LOGIT_RULES (Sections 6.1, 7.2, 9.2, A.7).
;;; The C ABI lives in include/ampk_rt_internal.h and its layout pins in tests/ml_mobile/mlm_abi_pins.aln.
;;; A C int or uint32_t parameter is usize: i32 on wasm32, and on LP64 a register whose upper half is undefined.
;;; Records are read through typed pointers. META validation uses a bounded stack buffer.
;;; Word offsets of ampk_whisper_meta: valid 0, vocab 1, multilingual 2, eot 3, sot 4, prev 5, nots 6, blank 7,
;;; first_ts 8, transcribe 9, translate 10, has_solm 11, solm 12, suppress_blank 13, suppress_nst 14,
;;; max_init_ts_ticks 15, lang_count 16, suppress_count 17, langs 18..145, suppress 146..273.

(struct-layout Word (p c-ptr))

;; The LP64 or the ILP32 value of one constant.
(def- wh_at ((lp64 i64) (ilp32 i64)) -> i64 (return (if (= (sizeof Word) 8) lp64 ilp32)))

;; Read a pointer-sized field at a byte offset.
(def- wh_word ((p (ptr u32)) (off i64)) -> i64
  (let ((i i64 (shr off 2)))
    (if (= (sizeof Word) 8) (return (bit-or (ptr-load-u32 p i) (shl (ptr-load-u32 p (+ i 1)) 32))))
    (return (ptr-load-u32 p i))))

;; The address in role_ptr[role].
(def- wh_role ((m (ptr u32)) (role i64)) -> i64
  (return (call-leaf wh_word m (+ (call-leaf wh_at 2176 2136) (* role (sizeof Word))))))

;; Typed pointers for addresses taken from a record. The second value is zero.
(def- wh_p8 ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- wh_p32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- wh_p64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- wh_pf ((a i64)) -> (values (ptr f32) i64) (return (values a 0)))

;; Read a uint64_t field without truncating its high word on Wasm32.
(def- wh_u64 ((p (ptr u32)) (off i64)) -> i64
  (if (= (sizeof Word) 8)
    (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf wh_p64 (+ (ptr-addr p) off))
      (return (ptr-load-u64 q z))))
  (let ((i i64 (shr off 2)))
    (return (bit-or (ptr-load-u32 p i) (shl (ptr-load-u32 p (+ i 1)) 32)))))

;; Parse keys 5..16 into the zeroed record wm. Returns 0 or the number of the failed check (1..20).
(def- wh_keys ((tail (slice u8)) (raw-len i64) (wm (ptr u32 mut)) (vocab i64)) -> i64
  (let* ((nrec i64 (load-u32 tail 0)) (seen i64 0)
         (limit i64 (len tail)) (bstart i64 (+ 4 (* 12 nrec))) (i i64 0))
    (if (or (> nrec 64) (> bstart limit)) (return 1))
    (while (< i nrec)
      (let* ((ro i64 (+ 4 (* 12 i))) (key i64 (load-u32 tail ro)) (off i64 (load-u32 tail (+ ro 4)))
             (klen i64 (load-u32 tail (+ ro 8))))
        (if (or (< off bstart) (u> off raw-len) (u> klen (- raw-len off))) (return 2))
        (if (and (>= key 5) (<= key 16))
          (let ((kbit i64 (shl 1 key)) (cnt i64 (shr klen 2)) (j i64 0)
                ;; Word offsets of keys 5..16 as packed nibbles; the lists (11, 14) have none.
                (at i64 (bit-and (shr 0xdc0a90876543 (shl (- key 5) 2)) 15)))
            (if (!= (bit-and seen kbit) 0) (return 3))
            (set! seen (bit-or seen kbit))
            (if (!= (bit-and klen 3) 0) (return 4))
            ;; Unknown keys only need to fit the raw tail. Known values must fit the 16 MiB parser window.
            (if (> (+ off klen) limit) (return 2))
            (if (= at 0)
              (progn
                (if (or (and (= key 14) (< cnt 1)) (> cnt 128)) (return key))
                (ptr-put-u32! wm (if (= key 14) 16 17) cnt)
                (set! at (if (= key 14) 18 146)))
              (if (!= cnt (if (= key 16) 3 1)) (return key)))
            (if (= key 15) (ptr-put-u32! wm 11 1))
            (while (< j cnt)
              (ptr-put-u32! wm (+ at j) (load-u32 tail (+ off (shl j 2))))
              (set! j (+ j 1))))))
      (set! i (+ i 1)))
    ;; Required keys 5..10 and 16; the multilingual keys 12..14 come together or not at all.
    (if (!= (bit-and seen 67552) 67552) (return 17))
    (let ((mm i64 (bit-and seen 28672)))
      (if (= mm 28672) (ptr-put-u32! wm 2 1)
        (if (!= mm 0) (return 18))))
    (ptr-put-u32! wm 1 vocab)
    (let ((eot i64 (ptr-load-u32 wm 3)) (fts i64 (ptr-load-u32 wm 8)))
      (if (or (>= eot fts) (>= fts vocab)) (return 19))
      (return (if (>= (ptr-load-u32 wm 7) eot) 20 0)))))

;; Word offset of the named id after the one at i, or 274: eot, sot, prev, nots, solm, tasks, langs, suppress.
(def- wh_next ((wm (ptr u32)) (i i64)) -> i64
  (if (>= i 18)
    (progn
      (set! i (+ i 1))
      (if (and (< i 146) (>= (- i 18) (ptr-load-u32 wm 16))) (set! i 146)))
    (progn
      (if (= i 6) (if (!= (ptr-load-u32 wm 11) 0) (return 12) (set! i 12)))
      (if (= i 12)
        (return
          (cond
            ((!= (ptr-load-u32 wm 2) 0) 9)
            ((!= (ptr-load-u32 wm 17) 0) 146)
            (t 274))))
      (set! i (if (= i 10) 18 (+ i 1)))))
  (return (if (and (>= i 146) (>= (- i 146) (ptr-load-u32 wm 17))) 274 i)))

;; Check ranges and parameters before collisions to preserve error precedence.
;; Every named ID is at least eot, so the blank text token cannot collide.
(def- wh_ids ((wm (ptr u32 mut))) -> i64
  (local-buf ids 1052)
  (let ((eot i64 (ptr-load-u32 wm 3))
        (fts i64 (ptr-load-u32 wm 8))
        (i i64 3)
        (n i64 0))
    (while (< i 274)
      (let ((v i64 (ptr-load-u32 wm i)))
        (if (or (< v eot) (>= v fts))
          (return
            (cond
              ((>= i 146) 24)
              ((>= i 18) 23)
              ((or (= i 9) (= i 10)) 22)
              (t 21)))))
      (put-u32! ids (* 4 n) (ptr-load-u32 wm i))
      (set! n (+ n 1))
      (set! i (call-leaf wh_next wm i)))
    (if (or (> (ptr-load-u32 wm 13) 1) (>= (+ fts (ptr-load-u32 wm 15)) (ptr-load-u32 wm 1))) (return 25))
    (if (!= (ptr-load-u32 wm 14) 0) (return 26))
    ;; Heapify bottom-up, then extract maxima in descending order. Adjacent equals collide.
    (let ((build i64 (shr n 1)) (prev i64 -1))
      (while (> n 0)
        (let ((root i64 0) (value i64 0))
          (if (> build 0)
            (progn
              (set! build (- build 1))
              (set! root build)
              (set! value (load-u32 ids (* 4 root))))
            (progn
              (let ((top i64 (load-u32 ids 0)))
                (if (= top prev) (return 27))
                (set! prev top))
              (set! n (- n 1))
              (if (= n 0) (break))
              (set! value (load-u32 ids (* 4 n)))))
          (let ((child i64 (+ (* 2 root) 1)))
            (while (< child n)
              (if (and (< (+ child 1) n)
                       (> (load-u32 ids (* 4 (+ child 1))) (load-u32 ids (* 4 child))))
                (set! child (+ child 1)))
              (let ((next i64 (load-u32 ids (* 4 child))))
                (if (<= next value) (break))
                (put-u32! ids (* 4 root) next))
              (set! root child)
              (set! child (+ (* 2 root) 1)))
            (put-u32! ids (* 4 root) value)))))
    (ptr-put-u32! wm 0 1)
    (return 0)))

;; 1 if the token's bytes are a single space, with the bounds of ampk_token_bytes.
(def- wh_space ((m (ptr u32)) (tok i64)) -> i64
  (let* ((sec i64 (call-leaf wh_word m 976)) (size i64 (call-leaf wh_u64 m 984))
         (te i64 (+ (call-leaf wh_u64 m 1024) (* tok 12))) (blob i64 (call-leaf wh_u64 m 1048)))
    (if (or (= sec 0) (>= tok 2147483648) (>= tok (ptr-load-u32 m 249)) (< size 8) (u> te (- size 8))) (return 0))
    (let-mv ((r (ptr u32 mut)) (z i64)) (call-leaf wh_p32 (+ sec te))
      (let ((off i64 (+ blob (ptr-load-u32 r z))))
        (if (or (!= (ptr-load-u32 r 1) 1) (u> off (- size 1))) (return 0))
        (let-mv ((b (ptr u8 mut)) (y i64)) (call-leaf wh_p8 (+ sec off))
          (return (if (= (ptr-load-u8 b y) 32) 1 0)))))))

;; Clear a record.
(def- wh_zero ((wm (ptr u32 mut))) -> i64
  (let ((i i64 0))
    (while (< i 274)
      (ptr-put-u32! wm i 0)
      (set! i (+ i 1)))
    (return 0)))

;; Validate the tail of a Whisper package into m->wm, which is zero for other packages and on failure.
(def ampk_whisper_meta_check ((m (ptr u32)) (tail (slice u8)) (raw-len i64)) -> isize
  (if (ptr-null? m) (return 31))
  (let ((vocab i64 0) (rc i64 0))
    (let-mv ((wm (ptr u32 mut)) (y i64)) (call-leaf wh_p32 (+ (ptr-addr m) (call-leaf wh_at 2476 2360)))
      (call-leaf wh_zero wm)
      (let-mv ((meta (ptr u32 mut)) (z i64)) (call-leaf wh_p32 (call-leaf wh_word m 672))
        (if (!= (ptr-load-u32 meta z) 2) (return 0))
        (set! vocab (ptr-load-u32 meta 16)))
      (if (or (= (ptr-load-u32 m 6) 0) (!= (ptr-load-u32 m 248) 4)) (return 28))
      (if (or (slice-null? tail) (u< raw-len 4)) (return 29))
      (set! rc (call-leaf wh_keys tail raw-len wm vocab))
      (if (= rc 0) (set! rc (if (= (call-leaf wh_space m (ptr-load-u32 wm 7)) 0) 30 (call-leaf wh_ids wm))))
      (if (= rc 0) (return y))
      (call-leaf wh_zero wm)
      (return rc))))

;; Next state in the low 32 bits, or 4294967295 to reject. Bit 32 means that the header now ends after this token
;; and bit 33 that the token was no-timestamps.
(def- wh_step ((wm (ptr u32)) (st i64) (tok i64)) -> i64
  (let ((multi i64 (ptr-load-u32 wm 2))
        (eot i64 (ptr-load-u32 wm 3))
        (vocab i64 (ptr-load-u32 wm 1))
        (body i64 0)
        (bad i64 4294967295))
    (if (or (>= tok 2147483648) (and (> vocab 0) (>= tok vocab))) (return bad))
    (if (or (< tok eot) (>= tok (ptr-load-u32 wm 8))) (set! body 1))
    (cond
      ((or (= st 0) (= st 1))
       (if (and (= st 0) (= tok (ptr-load-u32 wm 5))) (return 1))
       (if (= tok (ptr-load-u32 wm 4)) (return (if (!= multi 0) 2 4294967300)))
       (return (if (and (= st 1) (!= body 0)) 1 bad)))
      ((and (= st 2) (!= multi 0))
       (let ((j i64 0) (n i64 (ptr-load-u32 wm 16)))
         (while (and (< j n) (< j 128))
           (if (= (ptr-load-u32 wm (+ 18 j)) tok) (return 3))
           (set! j (+ j 1)))))
      ((and (= st 3) (!= multi 0))
       (if (or (= tok (ptr-load-u32 wm 9)) (= tok (ptr-load-u32 wm 10))) (return 4294967300)))
      ((or (= st 4) (= st 5))
       (if (and (= st 4) (= tok (ptr-load-u32 wm 6))) (return 12884901893))
       (return
         (cond
           ((= tok eot) 6)
           ((!= body 0) 5)
           (t bad)))))
    (return bad)))

;; Run cnt tokens from position base. Returns the state, then the header length with no-timestamps in bit 32.
(def- wh_run ((wm (ptr u32)) (toks (ptr u32)) (st i64) (base i64) (cnt i64)) -> (values i64 i64)
  (let ((i i64 0) (head i64 0))
    (if (> cnt 16777216) (return (values 4294967295 0)))
    (while (and (< i cnt) (!= st 4294967295))
      (let ((r i64 (call-leaf wh_step wm st (ptr-load-u32 toks i))))
        (set! i (+ i 1))
        (set! st (bit-and r 4294967295))
        (if (!= (shr r 32) 0)
          (set! head (bit-or (bit-and (+ base i) 4294967295) (shl (shr r 33) 32))))))
    (return (values st head))))

;; Advance by the token at position idx. The outputs keep their values unless the header changes.
(def ampk_whisper_grammar_step ((wm (ptr u32)) (st usize) (tok usize) (idx usize)
                                (hdr (ptr u32 mut)) (nots (ptr u32 mut))) -> usize
  (if (ptr-null? wm) (return 4294967295))
  (if (= (ptr-load-u32 wm 0) 0) (return 4294967295))
  (let ((r i64 (call-leaf wh_step wm (bit-and st 4294967295) (bit-and tok 4294967295))))
    (if (and (!= (shr r 32) 0) (not (ptr-null? hdr))) (ptr-put-u32! hdr 0 (bit-and (+ idx 1) 4294967295)))
    (if (and (!= (shr r 33) 0) (not (ptr-null? nots))) (ptr-put-u32! nots 0 1))
    (return (bit-and r 4294967295))))

;; Replay a history from the start state.
(def ampk_whisper_grammar_state ((wm (ptr u32)) (hist (ptr u32)) (n usize)
                                 (hdr (ptr u32 mut)) (nots (ptr u32 mut))) -> usize
  (let ((k i64 (bit-and n 4294967295)) (st i64 4294967295) (head i64 0))
    (if (not (ptr-null? wm))
      (if (and (!= (ptr-load-u32 wm 0) 0) (or (= k 0) (not (ptr-null? hist))))
        (let-mv ((s i64) (h i64)) (call-leaf wh_run wm hist 0 0 k)
          (set! st s)
          (set! head h))))
    (if (not (ptr-null? hdr)) (ptr-put-u32! hdr 0 (bit-and head 4294967295)))
    (if (not (ptr-null? nots)) (ptr-put-u32! nots 0 (shr head 32)))
    (return st)))

;; 1 if the grammar accepts the history followed by the added tokens.
(def ampk_whisper_grammar_accept ((wm (ptr u32)) (hist (ptr u32)) (n usize) (add (ptr u32)) (n_add usize)) -> isize
  (let ((k i64 (bit-and n 4294967295)) (more i64 (bit-and n_add 4294967295)))
    (if (or (ptr-null? wm) (and (> more 0) (ptr-null? add)) (and (> k 0) (ptr-null? hist))) (return 0))
    (if (= (ptr-load-u32 wm 0) 0) (return 0))
    (let-mv ((st i64) (h i64)) (call-leaf wh_run wm hist 0 0 k)
      (let-mv ((r i64) (g i64)) (call-leaf wh_run wm add st k more)
        (return (if (!= r 4294967295) 1 0))))))

;; Set bits [lo, hi) of the mask of n bytes at address mask to val. Bits past the mask are ignored.
(def- wh_fill ((mask i64) (n i64) (lo i64) (hi i64) (val i64)) -> i64
  (if (or (< lo 0) (>= lo hi)) (return 0))
  (let ((b0 i64 (shr lo 3)) (b1 i64 (shr hi 3)) (fill i64 (if (!= val 0) 255 0))
        (m0 i64 (bit-and (shl 255 (bit-and lo 7)) 255)) (m1 i64 (- (shl 1 (bit-and hi 7)) 1)))
    (if (= b0 b1) (progn (set! m0 (bit-and m0 m1)) (set! m1 0)))
    (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf wh_p8 mask)
      (if (< b0 n)
        (ptr-put-u8! b b0 (bit-or (bit-and (ptr-load-u8 b b0) (bit-xor m0 255)) (bit-and fill m0))))
      (if (and (!= m1 0) (< b1 n))
        (ptr-put-u8! b b1 (bit-or (bit-and (ptr-load-u8 b b1) (bit-xor m1 255)) (bit-and fill m1))))
      (let ((p i64 (+ (+ b0 1) z)) (lim i64 (if (< b1 n) b1 n)))
        (let-mv ((q (ptr u64 mut)) (k i64)) (call-leaf wh_p64 (+ mask p))
          (while (<= (+ p 8) lim)
            (ptr-put-u64! q k (- 0 (bit-and fill 1)))
            (set! k (+ k 1))
            (set! p (+ p 8))))
        (while (< p lim)
          (ptr-put-u8! b p fill)
          (set! p (+ p 1)))))
    (return 0)))

;; The latest token above first_ts in positions [hdr-len, tlen), or 0.
(def- wh_last ((wm (ptr u32)) (hist (ptr u32)) (hdr-len i64) (tlen i64)) -> i64
  (let ((i i64 tlen) (fts i64 (ptr-load-u32 wm 8)))
    (while (> i hdr-len)
      (let ((ht i64 (ptr-load-u32 hist (- i 1))))
        (if (> ht fts) (return ht)))
      (set! i (- i 1)))
    (return 0)))

;; Follow the grammar cache {len, st, hdr_len, last_ts, has_nots, valid} at address from over toks[0..n) and write the
;; result to the cache at address to. Returns its valid word, 0 when the grammar rejects a token or m->wm is not valid.
;; No tokens at all leave the state alone. Only the text after the header has timestamps.
(def- wh_track ((wm (ptr u32)) (from i64) (to i64) (toks (ptr u32)) (n i64)) -> i64
  (let-mv ((c (ptr u32 mut)) (z i64)) (call-leaf wh_p32 from)
    (let ((pos i64 (ptr-load-u32 c 0)) (hdr i64 (ptr-load-u32 c 2)) (last i64 (ptr-load-u32 c 3))
          (nots i64 (ptr-load-u32 c 4)))
      (let-mv ((st i64) (head i64)) (call-leaf wh_run wm toks (ptr-load-u32 c 1) pos n)
        (if (and (> n 0) (= (ptr-load-u32 wm 0) 0)) (set! st 4294967295))
        (if (!= head 0) (progn (set! hdr (bit-and head 4294967295)) (set! nots (shr head 32))))
        (let* ((body i64 (if (= hdr 0) n (- hdr pos))) (new i64 (call-leaf wh_last wm toks (if (< body 0) 0 body) n)))
          (if (!= new 0) (set! last new)))
        (let-mv ((d (ptr u32 mut)) (y i64)) (call-leaf wh_p32 to)
          (ptr-put-u32! d 0 (bit-and (+ pos n) 4294967295))
          (ptr-put-u32! d 1 (bit-and st 4294967295))
          (ptr-put-u32! d 2 hdr)
          (ptr-put-u32! d 3 last)
          (ptr-put-u32! d 4 (bit-and nots 4294967295))
          (let ((ok i64 (if (= st 4294967295) 0 1)))
            (ptr-put-u32! d 5 ok)
            (return ok)))))))

;; Check the grammar of a Whisper model: n > 0 admits toks[0..n) and leaves their state in m->wpg_tent, 0 admits
;; sampling and -1 decoding. m->wpg follows the committed history and is replayed after a rollback left it behind.
;; Without a history buffer the cache is invalid and nothing is admitted. Returns 0 or a message of ampk_run_text_s.als.
(def ampk_whisper_admit ((m (ptr u32)) (toks (ptr u32)) (n i64)) -> i64
  (let ((pos i64 (ptr-load-u32 m 1)) (ca i64 (+ (ptr-addr m) (call-leaf wh_at 3572 3456))))
    (let-mv ((c (ptr u32 mut)) (z i64)) (call-leaf wh_p32 ca)
      (let-mv ((wm (ptr u32 mut)) (y i64)) (call-leaf wh_p32 (- ca 1096))
        (let-mv ((hist (ptr u32 mut)) (x i64)) (call-leaf wh_p32 (call-leaf wh_role m 7))
          (if (ptr-null? hist)
            (progn
              (ptr-put-u32! c 1 4294967295)
              (ptr-put-u32! c 5 0)
              (return (if (> n 0) 32 (- 16 n)))))
          (if (or (= (ptr-load-u32 c 5) 0) (!= (ptr-load-u32 c 0) pos))
            (progn
              (let ((i i64 0)) (while (< i 5) (ptr-put-u32! c i 0) (set! i (+ i 1))))
              (call-leaf wh_track wm ca ca hist pos))))
        (let ((st i64 (ptr-load-u32 c 1)))
          (if (<= n 0) (return (if (u< (- st 4) (+ 3 n)) 0 (- 16 n))))
          (if (= st 4294967295) (return 32)))
        (return (if (= (call-leaf wh_track wm ca (+ ca 24) toks n) 0) 12 0))))))

;; Write the eligible-token mask for tlen tokens in grammar state st. Text tokens are eligible in [first value,
;; eot + 1); the second value packs the eligible timestamps [low word, high word), or is 0 when there are none.
(def- wh_prep ((wm (ptr u32)) (hist (ptr u32)) (mask i64) (vocab i64) (tlen i64) (st i64) (head i64) (last-ts i64))
  -> (values i64 i64)
  (let ((n i64 (shr (+ vocab 7) 3)) (hdr-len i64 (bit-and head 4294967295)) (eot i64 (ptr-load-u32 wm 3))
        (blank i64 (ptr-load-u32 wm 7)) (fts i64 (ptr-load-u32 wm 8)) (max-t i64 (ptr-load-u32 wm 15))
        (ts-lo i64 0) (ts-hi i64 vocab) (text-lo i64 0))
    (call-leaf wh_fill mask n 0 (shl n 3) 0)
    (if (or (and (!= st 4) (!= st 5)) (> eot vocab) (> fts vocab) (> hdr-len tlen)) (return (values 0 0)))
    (call-leaf wh_fill mask n 0 (+ eot 1) 1)
    (let ((slen i64 (- tlen hdr-len)))
      (if (and (= slen 0) (!= (ptr-load-u32 wm 13) 0))
        (progn
          (call-leaf wh_fill mask n blank (+ blank 1) 0)
          (call-leaf wh_fill mask n eot (+ eot 1) 0)))
      (if (!= (shr head 32) 0) (return (values 0 0)))
      ;; Timestamps come in pairs, except that one may open the body. They never decrease, and the first is capped.
      (set! ts-lo fts)
      (if (>= slen 1)
        (if (>= (ptr-load-u32 hist (- tlen 1)) fts)
          (let ((prev-ts i64 1))
            (if (>= slen 2) (if (< (ptr-load-u32 hist (- tlen 2)) fts) (set! prev-ts 0)))
            (if (!= prev-ts 0) (return (values 0 0)))
            (call-leaf wh_fill mask n 0 eot 0)
            (set! text-lo eot))))
      (if (and (= slen 0) (> max-t 0))
        (let ((cap i64 (+ (+ fts max-t) 1)))
          (if (< cap ts-hi) (set! ts-hi cap)))))
    (if (> last-ts ts-lo) (set! ts-lo last-ts))
    (if (>= ts-lo ts-hi) (return (values text-lo 0)))
    (call-leaf wh_fill mask n ts-lo ts-hi 1)
    (return (values text-lo (bit-or ts-lo (shl ts-hi 32))))))

;; LOGIT_RULES scores. The integer-only audit compiles the definitions above.
;; 1 if all n scores are finite: x * 0 is NaN for the others, and a sum with a NaN stays NaN.
;; n is the zero-extended u32 vocabulary size. Full blocks start at a multiple of 16.
;; The masks preserve every visited index and make its bound visible to native codegen.
(def- wh_finite ((x (ptr f32)) (n i64)) -> i64
  (let ((i i64 0) (z f32x4 (v128-splat-f32 0.0)) (a f32x4 (v128-splat-f32 0.0))
        (b f32x4 (v128-splat-f32 0.0)) (c f32x4 (v128-splat-f32 0.0)) (d f32x4 (v128-splat-f32 0.0)))
    (while (<= (+ i 16) n)
      (let ((at i64 (bit-and i 0xFFFFFFF0)))
        (set! a (v128-f32x4-add a (v128-f32x4-mul (load-v128-f32 x at) z)))
        (set! b (v128-f32x4-add b (v128-f32x4-mul (load-v128-f32 x (+ at 4)) z)))
        (set! c (v128-f32x4-add c (v128-f32x4-mul (load-v128-f32 x (+ at 8)) z)))
        (set! d (v128-f32x4-add d (v128-f32x4-mul (load-v128-f32 x (+ at 12)) z))))
      (set! i (+ i 16)))
    (let ((sum f32 (v128-f32x4-hsum (v128-f32x4-add (v128-f32x4-add a b) (v128-f32x4-add c d)))))
      (while (< i n)
        (set! sum (f32+ sum (f32* (ptr-load-f32 x (bit-and i 0xFFFFFFFF)) 0.0)))
        (set! i (+ i 1)))
      (return (f32-eq sum 0.0)))))

;; Largest eligible finite score in [lo, hi), or -inf without one. The sign of a zero result does not matter.
(def- wh_max ((x (ptr f32)) (mask (ptr u8)) (lo i64) (hi i64)) -> f32
  (let ((i i64 lo) (best f32 (bits->f32 0xFF800000)) (a f32x4 (v128-splat-f32 (bits->f32 0xFF800000)))
        (b f32x4 (v128-splat-f32 (bits->f32 0xFF800000))))
    (while (< i hi)
      (let ((mb i64 (ptr-load-u8 mask (shr i 3))) (step i64 8))
        (if (or (!= (bit-and i 7) 0) (> (+ i 8) hi) (and (!= mb 0) (!= mb 255)))
          (progn
            (set! step 1)
            (if (!= (bit-and (shr mb (bit-and i 7)) 1) 0) (set! best (f32-max best (ptr-load-f32 x i)))))
          (if (= mb 255)
            (progn
              (set! a (v128-f32x4-max a (load-v128-f32 x i)))
              (set! b (v128-f32x4-max b (load-v128-f32 x (+ i 4)))))))
        (set! i (+ i step))))
    (set! a (v128-f32x4-max a b))
    (set! best (f32-max best (f32-max (v128-f32x4-extract a 0) (v128-f32x4-extract a 1))))
    (return (f32-max best (f32-max (v128-f32x4-extract a 2) (v128-f32x4-extract a 3))))))

;; Sum of ampk_math_e10_expdiff_f32(x[i], top) over [i, hi) for finite scores and their maximum, in eight partial
;; sums reduced like ampk_reduce8_f32. Differences are clamped to -104.5, where the exponential is already 0, so its
;; exponent k is in [-151, 0]. Each term is exact but at the cutoff -103.972076, which gives 2^-149 instead of 0 and
;; cannot change a sum that includes exp(0). Scaling by 2^(k+64) and then by 2^-64 rounds a subnormal result once. The low half of
;; 128*k + 191*128 + 1.5*2^23 is the high half of 2^(k+64), and the 16-bit unpacks move it there.
(def- wh_expsum ((x (ptr f32)) (i i64) (hi i64) (top f32)) -> f32
  (let ((sa f32x4 (v128-splat-f32 0.0)) (sb f32x4 (v128-splat-f32 0.0)) (vt f32x4 (v128-splat-f32 top)))
    (while (< i hi)
      (let ((n i64 (- hi i)) (a f32x4 (v128-splat-f32 (bits->f32 0xFF800000)))
            (b f32x4 (v128-splat-f32 (bits->f32 0xFF800000))))
        (if (>= n 8)
          (progn (set! a (load-v128-f32 x i)) (set! b (load-v128-f32 x (+ i 4))))
          (progn
            (set! a (v128-insert-f32 a 0 (ptr-load-f32 x i)))
            (if (> n 1) (set! a (v128-insert-f32 a 1 (ptr-load-f32 x (+ i 1)))))
            (if (> n 2) (set! a (v128-insert-f32 a 2 (ptr-load-f32 x (+ i 2)))))
            (if (> n 3) (set! a (v128-insert-f32 a 3 (ptr-load-f32 x (+ i 3)))))
            (if (> n 4) (set! b (v128-insert-f32 b 0 (ptr-load-f32 x (+ i 4)))))
            (if (> n 5) (set! b (v128-insert-f32 b 1 (ptr-load-f32 x (+ i 5)))))
            (if (> n 6) (set! b (v128-insert-f32 b 2 (ptr-load-f32 x (+ i 6)))))))
        (set! i (+ i 8))
        (let* ((cut f32x4 (v128-splat-f32 (bits->f32 0xC2D10000)))
               (magic f32x4 (v128-splat-f32 (bits->f32 0x4B400000)))
               (inv f32x4 (v128-splat-f32 (bits->f32 0x3FB8AA3B)))
               (da f32x4 (v128-f32x4-max (v128-f32x4-sub a vt) cut))
               (db f32x4 (v128-f32x4-max (v128-f32x4-sub b vt) cut))
               (ka f32x4 (v128-f32x4-sub (v128-f32x4-add (v128-f32x4-mul da inv) magic) magic))
               (kb f32x4 (v128-f32x4-sub (v128-f32x4-add (v128-f32x4-mul db inv) magic) magic))
               (c f32x4 (v128-splat-f32 (bits->f32 0x3F317200))) (l f32x4 (v128-splat-f32 (bits->f32 0x35BFBE8E)))
               (p f32x4 (v128-splat-f32 (bits->f32 0x3AB60B61))) (q f32x4 p))
          (set! da (v128-f32x4-sub (v128-f32x4-sub da (v128-f32x4-mul ka c)) (v128-f32x4-mul ka l)))
          (set! db (v128-f32x4-sub (v128-f32x4-sub db (v128-f32x4-mul kb c)) (v128-f32x4-mul kb l)))
          (set! c (v128-splat-f32 (bits->f32 0x3C088889)))
          (set! p (v128-f32x4-add (v128-f32x4-mul p da) c))
          (set! q (v128-f32x4-add (v128-f32x4-mul q db) c))
          (set! c (v128-splat-f32 (bits->f32 0x3D2AAAAB)))
          (set! p (v128-f32x4-add (v128-f32x4-mul p da) c))
          (set! q (v128-f32x4-add (v128-f32x4-mul q db) c))
          (set! c (v128-splat-f32 (bits->f32 0x3E2AAAAB)))
          (set! p (v128-f32x4-add (v128-f32x4-mul p da) c))
          (set! q (v128-f32x4-add (v128-f32x4-mul q db) c))
          (set! c (v128-splat-f32 (bits->f32 0x3F000000)))
          (set! p (v128-f32x4-add (v128-f32x4-mul p da) c))
          (set! q (v128-f32x4-add (v128-f32x4-mul q db) c))
          (set! c (v128-splat-f32 (bits->f32 0x3F800000)))
          (set! p (v128-f32x4-add (v128-f32x4-mul p da) c))
          (set! q (v128-f32x4-add (v128-f32x4-mul q db) c))
          (set! c (v128-splat-f32 (bits->f32 0x3F800000)))
          (set! p (v128-f32x4-add (v128-f32x4-mul p da) c))
          (set! q (v128-f32x4-add (v128-f32x4-mul q db) c))
          (set! c (v128-splat-f32 128.0))
          (set! l (v128-splat-f32 (bits->f32 0x4B405F80)))
          (set! ka (v128-f32x4-add (v128-f32x4-mul ka c) l))
          (set! kb (v128-f32x4-add (v128-f32x4-mul kb c) l))
          (let ((zero v128 (v128-splat-i16 0)) (small f32x4 (v128-splat-f32 (bits->f32 0x1F800000))))
            (set! ka (v128-shuffle-f32 (v128-unpacklo-i16 zero ka) (v128-unpackhi-i16 zero ka) 136))
            (set! kb (v128-shuffle-f32 (v128-unpacklo-i16 zero kb) (v128-unpackhi-i16 zero kb) 136))
            (set! sa (v128-f32x4-add sa (v128-f32x4-mul (v128-f32x4-mul p ka) small)))
            (set! sb (v128-f32x4-add sb (v128-f32x4-mul (v128-f32x4-mul q kb) small)))))))
    (return (f32+ (f32+ (f32+ (v128-f32x4-extract sa 0) (v128-f32x4-extract sa 1))
                        (f32+ (v128-f32x4-extract sa 2) (v128-f32x4-extract sa 3)))
                  (f32+ (f32+ (v128-f32x4-extract sb 0) (v128-f32x4-extract sb 1))
                        (f32+ (v128-f32x4-extract sb 2) (v128-f32x4-extract sb 3)))))))

;; ampk_math_e10_log_f32 for finite x >= 1.
(def- wh_log ((x f32)) -> f32
  (let* ((ux i64 (f32->bits x)) (m i64 (bit-or (bit-and ux 0x7FFFFF) 0x800000)) (up i64 (if (>= m 0xB504F3) 1 0))
         (ef f32 (i64->f32 (+ (- (shr ux 23) 127) up))) (one f32 (bits->f32 0x3F800000))
         (f f32 (bits->f32 (bit-or (shl (- 127 up) 23) (bit-and m 0x7FFFFF))))
         (tv f32 (f32/ (f32- f one) (f32+ f one))) (t2 f32 (f32* tv tv))
         (p f32 (f32+ (bits->f32 0x3E124925) (f32* t2 (bits->f32 0x3DE38E39)))))
    (set! p (f32+ (bits->f32 0x3E4CCCCD) (f32* t2 p)))
    (set! p (f32+ (bits->f32 0x3EAAAAAB) (f32* t2 p)))
    (set! p (f32+ one (f32* t2 p)))
    (return (f32+ (f32+ (f32* ef (bits->f32 0x3F317200)) (f32* (f32* (bits->f32 0x40000000) tv) p))
                  (f32* ef (bits->f32 0x35BFBE8E))))))

;; 1 if the timestamps in span together outweigh the best text token in [text-lo, text-hi) (Section 9.2).
(def- wh_prefer ((x (ptr f32)) (mask (ptr u8)) (text-lo i64) (text-hi i64) (span i64)) -> i64
  (let* ((lo i64 (bit-and span 4294967295)) (hi i64 (shr span 32)) (none f32 (bits->f32 0xFF800000))
         (text f32 (call-leaf wh_max x mask text-lo text-hi)) (top f32 (call-leaf wh_max x mask lo hi)))
    (if (or (= (f32-gt text none) 0) (= (f32-gt top none) 0)) (return 0))
    (return (f32-gt (f32+ top (call-leaf wh_log (call-leaf wh_expsum x lo hi top))) text))))

;; LOGIT_RULES entry. Write the mask for the logits of a history of total_len tokens. The state comes from the tentative grammar cache
;; m->wpg_tent {len, st, hdr_len, last_ts, has_nots, valid} when it describes this history.
(def ampk_exec_logit_rules ((m (ptr u32)) (total_len usize)) -> isize
  (let ((n i64 (bit-and total_len 4294967295)) (vocab i64 0) (st i64 0) (head i64 0) (last i64 0)
        (c i64 (call-leaf wh_at 899 870)))
    (if (ptr-null? m) (return 4))
    (let* ((xa i64 (call-leaf wh_role m 4)) (ha i64 (call-leaf wh_role m 7)) (mask i64 (call-leaf wh_role m 13)))
      (let-mv ((wm (ptr u32 mut)) (z i64)) (call-leaf wh_p32 (+ (ptr-addr m) (call-leaf wh_at 2476 2360)))
        (if (= (ptr-load-u32 wm 0) z) (return 4))
        (if (!= (ptr-load-u32 wm 14) 0) (return 2))
        (let-mv ((meta (ptr u32 mut)) (y i64)) (call-leaf wh_p32 (call-leaf wh_word m 672))
          (set! vocab (+ (ptr-load-u32 meta 16) y)))
        (if (or (= xa 0) (= ha 0) (= mask 0)) (return 8))
        (let-mv ((x (ptr f32)) (y i64)) (call-leaf wh_pf xa)
          (if (= (call-leaf wh_finite x (+ vocab y)) 0) (return 5)))
        (if (or (> vocab 262144) (> n 131072)) (return 1))
        (let-mv ((hist (ptr u32 mut)) (y i64)) (call-leaf wh_p32 ha)
          (if (and (!= (ptr-load-u32 m (+ c 5)) y) (= (ptr-load-u32 m c) n))
            (progn
              (set! st (ptr-load-u32 m (+ c 1)))
              (set! head (bit-or (ptr-load-u32 m (+ c 2)) (shl (ptr-load-u32 m (+ c 4)) 32)))
              (set! last (ptr-load-u32 m (+ c 3))))
            (let-mv ((s i64) (h i64)) (call-leaf wh_run wm hist 0 0 n)
              (set! st s)
              (set! head h)
              (set! last (call-leaf wh_last wm hist (bit-and h 4294967295) n))))
          (let-mv ((text i64) (span i64)) (call-leaf wh_prep wm hist mask vocab n st head last)
            (if (!= span 0)
              (let-mv ((x (ptr f32)) (w i64)) (call-leaf wh_pf xa)
                (let-mv ((b (ptr u8 mut)) (v i64)) (call-leaf wh_p8 mask)
                  (if (!= (call-leaf wh_prefer x b text (+ (ptr-load-u32 wm 3) 1) span) (+ v w))
                    (call-leaf wh_fill mask (shr (+ vocab 7) 3) 0 (ptr-load-u32 wm 8) 0))))))))
      (return 0))))
