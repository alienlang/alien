;;; Allocation-free development reload policy. Only wire bytes, scalar fields
;;; and caller-owned work arrays cross this boundary. C owns the runtime objects,
;;; the calls across the SHA-256 leaf boundary, and turn effects.
;;;
;;; The client sends nonce_c[16], seq:u64, body_len:u32, HMAC[32], then AMBC.
;;; Its MAC covers the client prefix below plus SHA-256(AMBC). The reply MAC
;;; covers the host prefix with a signed status in place of body_len. The C
;;; adapter consumes the challenge before checking either the body or the MAC.
;;;
;;; AMDP v1 is little-endian (lib/touch/inc_compile.aln writes it):
;;;   [0..3] magic 0x50444D41 "AMDP"   [4..5] version 1        [6..7] flags 0
;;;   [8..39] base_sha256              [40..71] target_sha256
;;;   [72..75] new_const_count u32     [76..79] new_str_count u32
;;;   [80..81] patched_fn_count u16    [82..83] reserved 0
;;;   new_const_count 12-byte AMBC constants, then new_str_count records of (len u32, utf8), then
;;;   patched_fn_count records of (fn_idx u16, arity u16, locals u16, reserved 0 u16, word_count u32, words)

;; The first eleven words of the AMDP scratch plan are the base section
;; counts and offsets, in the order audited by the AMDP leaf test. This is
;; a flat work array, not a view of a host object.

;; Parse the base's section extents before hashing it or reading any AMDP body.
(def am_reload_s_base ((blob (slice u8)) (layout (ptr u32 mut))) -> i64
  (let ((n i64 (len blob)))
    (if (or (< n 80) (> n 4194304) (!= (load-u64 blob 0) 5423385921) (!= (load-u32 blob 8) n)) (return -22))
    (let* ((end i64 (- n 32))
           (counts i64 (load-u64 blob 24))
           (nc i64 (bit-and counts 4294967295))
           (ns i64 (shr counts 32))
           (nf i64 (load-u16 blob 32))
           (nw i64 (load-u32 blob 44)))
      (if (or (> nc 65536) (> ns 65536) (u> (- nf 1) 4095) (u> (- nw 1) 524287))
        (return -22))
      (let ((pool_size_off i64 (+ 48 (* nc 12))))
        (if (> (+ pool_size_off 4) end) (return -22))
        (let* ((pool i64 (load-u32 blob pool_size_off))
               (entries i64 (+ pool_size_off 4))
               (strings i64 (+ entries (* ns 8)))
               (fns i64 (+ strings (bit-and (+ pool 3) -4)))
               (code i64 (+ fns (* nf 12)))
               (desc_size_off i64 (+ code (shl nw 2)))
               (desc i64 (+ desc_size_off 4)))
          ;; The four section increments are nonnegative and fit well within i64.
          (if (or (> pool 2097152) (> desc end)) (return -22))
          (let ((dlen i64 (load-u32 blob desc_size_off)))
            (if (!= dlen (- end desc)) (return -22))
            (ptr-put-u32! layout 0 nc)
            (ptr-put-u32! layout 1 ns)
            (ptr-put-u32! layout 2 nf)
            (ptr-put-u32! layout 4 pool)
            (ptr-put-u32! layout 5 entries)
            (ptr-put-u32! layout 6 strings)
            (ptr-put-u32! layout 7 (bit-and fns 4194303))
            (ptr-put-u32! layout 8 (bit-and code 4194303))
            (ptr-put-u32! layout 9 dlen)
            (ptr-put-u32! layout 10 (bit-and desc 4194303)))
          (let ((i i64 fns) (sum i64 0))
            (while (< i code)
              (let* ((span i64 (load-u64 blob i)) (start i64 (bit-and span 4294967295))
                     (stop i64 (shr span 32)))
                (if (or (>= start stop) (> stop nw)) (return -22))
                (set! sum (+ sum (- stop start))))
              (set! i (+ i 12)))
            ;; At most 4096 spans of at most 524288 words fit in a u32.
            (ptr-put-u32! layout 3 (bit-and sum 4294967295))))))
    (return 0)))

;; Index replacement functions and compute the final word count. The base table and
;; its count come from am_reload_s_base. The C caller supplies a zeroed offset table.
(def am_reload_s_patch_words ((patch (slice u8)) (pos i64) (fns (slice u8)) (count i64)
                             (base_words i64) (offsets (ptr u32 mut))) -> i64
  (let ((end i64 (len patch)) (p i64 pos) (words i64 base_words))
    (while (> count 0)
      (set! count (- count 1))
      (if (or (< end 12) (u> p (- end 12))) (return -1))
      (let* ((sig i64 (load-u64 patch p)) (idx i64 (bit-and sig 65535))
             (arity i64 (bit-and (shr sig 16) 65535)) (local_word i64 (shr sig 32))
             (wc i64 (load-u32 patch (+ p 8)))
             (next i64 (+ (+ p 12) (shl wc 2))) (fe i64 (* idx 12)))
        ;; The locals word includes the reserved u16, which must be zero.
        (if (or (> (+ fe 12) (len fns)) (> arity 16) (> local_word 64) (> arity local_word)
                (u> (- wc 1) 524287) (> next end) (!= (ptr-load-u32 offsets idx) 0))
          (return -1))
        (ptr-put-u32! offsets idx (bit-and p 4194303))
        (let* ((span i64 (load-u64 fns fe)) (base_wc i64 (- (shr span 32) (bit-and span 4294967295))))
          (set! words (+ words (- wc base_wc))))
        (set! p next)))
    ;; Positive spans bound the new-only sum too, once each replacement is counted once.
    (return (if (or (!= p end) (u> (- words 1) 524287)) -1 words))))

;; Called after the output-capacity check to preserve public error precedence.
(def am_reload_s_consts ((entries (slice u8)) (out_strs i64)) -> i64
  (let ((p i64 0) (last i64 (- (len entries) 12)))
    (while (<= p last)
      (slice-sub entry entries p 12)
      ;; A 32-bit read folds the three reserved zero bytes into the tag check.
      (let* ((tag i64 (load-u32 entry 0)) (v i64 (load-u64 entry 4)) (sign i64 (sar v 58)))
        (if (not (or (and (= tag 1) (not (u> (+ sign 1) 1))) (and (= tag 2) (u< v out_strs)) (and (= tag 3) (u<= v 2))))
          (return -1)))
      (set! p (+ p 12)))
    (return 0)))

;; Reinterpret the first word after the shared plan as the replacement-offset table.
(def- rl_offsets ((plan (ptr u32 mut))) -> (values (ptr u32 mut) i64)
  (return (values (+ (ptr-addr plan) 72) 0)))

;; Finish a validated cursor: index replacements, admit output size, then check new constants.
(def am_reload_s_finish ((patch (slice u8)) (base (slice u8)) (plan (ptr u32 mut)) (cap i64)) -> i64
  (let-mv ((offsets (ptr u32 mut)) (ignored i64)) (call-leaf rl_offsets plan)
    (let ((fn_off i64 (ptr-load-u32 plan 7))
          (fn_count i64 (ptr-load-u32 plan 2))
          (span i64 (ptr-load-u32 plan 3))
          (pos i64 (ptr-load-u32 plan 14)))
      (slice-sub fns base fn_off (* fn_count 12))
      (let ((words i64 (call-leaf am_reload_s_patch_words patch pos fns (load-u16 patch 80) span offsets)))
        (if (< words 0) (return words))
        (let ((need i64 (+ (ptr-load-u32 plan 16) (shl words 2))))
          (if (> need 4194304) (return -1))
          (if (> need cap) (return -7))
          (slice-sub entries patch 84 (* (ptr-load-u32 plan 11) 12))
          (if (!= (call-leaf am_reload_s_consts entries (+ (ptr-load-u32 plan 1) (ptr-load-u32 plan 12))) 0)
            (return -1))
          (ptr-put-u32! plan 17 (bit-and words 4294967295))
          (return need))))))

;; Spell the old schema hash as exactly 16 lowercase hex digits for explicit State migration.
(def am_reload_s_schema_hex ((out (ptr u8 mut)) (hash i64)) -> i64
  (let ((i i64 0))
    (while (< i 16)
      (let ((n i64 (shr hash 60)))
        (ptr-put-u8! out i (+ n (if (< n 10) 48 87))))
      (set! hash (shl hash 4))
      (set! i (+ i 1)))
    (return i)))

;; Return the advertised AMBC size. The socket preflight admits a bare header;
;; request verification also requires the exact body length and reads its sequence.
(def am_reload_s_request ((req (slice u8)) (exact i64) (seq (ptr u64 mut))) -> i64
  (if (or (slice-null? req) (< (len req) 60)) (return -1))
  (let ((body i64 (load-u32 req 24)))
    (if (u> (- body 80) 4194224) (return -1))
    (if (!= exact 0)
      (progn
        (if (!= (len req) (+ 60 body)) (return -1))
        (ptr-put-u64! seq 0 (load-u64 req 16))))
    (return body)))

;; Apply the RFC 2104 inner or outer pad in place. The second pass changes
;; the inner pad into the outer one using their XOR, 0x6a.
(def am_reload_s_hmac_pad ((pad (slice u8 mut)) (outer i64)) -> i64
  (slice-sub key pad 0 64)
  (let ((i i64 0) (mask i64 (if (= outer 0) 0x3636363636363636 0x6a6a6a6a6a6a6a6a)))
    (while (< i 64)
      (put-u64! key i (bit-xor (load-u64 key i) mask))
      (set! i (+ i 8))))
  (return 0))

;; Erase all keyed state, including the SHA schedule and final block.
(def am_reload_s_hmac_wipe ((pad (slice u8 mut)) (inner (slice u8 mut)) (work (slice u8 mut))
                            (tail (slice u8 mut))) -> i64
  (secure-wipe! inner)
  (secure-wipe! pad)
  (secure-wipe! tail)
  (secure-wipe! work)
  (return 0))

;; Write the common HMAC input prefix in wire order. The client appends SHA-256(AMBC).
(def am_reload_s_mac_prefix ((msg (slice u8 mut)) (host (slice u8)) (client (slice u8))
                             (seq i64) (word i64) (reply i64)) -> i64
  (slice-sub prefix msg 0 60)
  ;; Two little-endian ASCII words, with no terminating NUL.
  (put-u64! prefix 0 4706063996240612673)
  (put-u64! prefix 8 (if (= reply 0) 3555078743959743812 3555078722485235012))
  (slice-memcpy! prefix 16 host 0 16)
  (slice-memcpy! prefix 32 client 0 16)
  (put-u64! prefix 48 seq)
  (put-u32! prefix 56 (bit-and word 4294967295))
  (return 0))

;; Compare all 32 digest bytes before exposing a sequence error. Only a valid,
;; strictly newer unsigned sequence updates the caller's last-sequence field.
(def am_reload_s_auth ((req (slice u8)) (mac (slice u8)) (seq i64) (last (ptr u64 mut))) -> i64
  (if (or (slice-null? req) (slice-null? mac) (< (len req) 60) (< (len mac) 32)) (return -1))
  (let ((diff i64 0) (i i64 0))
    (while (< i 32)
      (set! diff (bit-or diff (bit-xor (at req (+ 28 i)) (at mac i))))
      (set! i (+ i 1)))
    (if (!= diff 0) (return -28)))
  (if (u<= seq (ptr-load-u64 last 0)) (return -29))
  (ptr-put-u64! last 0 seq)
  (return 0))

;; The decoded batch supplies an event-kind bitset and the two raw kinds.
;; An absent batch uses bytes=0. A required INSETS pair shares a sequence and time.
(def am_reload_s_viewport ((profile i64) (flags i64) (tree i64) (bytes i64) (evflags i64)
                           (count i64) (kinds i64) (first i64) (second i64) (coherent i64)) -> i64
  (let* ((insets i64 (bit-and flags 0x40000000)) (inset-kind i64 (shl 1 13))
         (wave-pair i64 (if (and (!= insets 0) (= profile 1)) 1 0)))
    (if (= bytes 0) (return (if (= tree 0) (- 0 wave-pair) 0)))
    (if (and (u<= evflags 1) (= (bit-and kinds (bit-not (bit-or (shl 1 1) inset-kind))) 0))
      (progn
        (if (= (bit-or wave-pair (bit-and kinds inset-kind)) 0) (return 0))
        (if (and (!= insets 0) (u<= (- profile 1) 1) (= count 2) (= first 1) (= second 13) (!= coherent 0))
          (return 1))))
    (return -1)))

;; Check checkpoint and turn bounds before the caller can form any tape slice.
(def am_reload_s_tape_valid ((snap i64) (snap_cap i64) (desc i64) (desc_cap i64) (used i64) (cap i64)
                             (count i64) (limit i64) (off (ptr u32)) (sizes (ptr u32))) -> i64
  ;; A zero length wraps to the largest unsigned value, so it fails its capacity check too.
  (if (or (u>= (- snap 1) snap_cap) (u>= (- desc 1) desc_cap) (u> count limit) (u> used cap)) (return 0))
  (while (> count 0)
    (set! count (- count 1))
    (let ((p i64 (ptr-load-u32 off count)))
      (if (or (u> p cap) (u> (ptr-load-u32 sizes count) (- cap p))) (return 0))))
  (return 1))

;; Admit only complete records and update the two native scalar tape cursors last.
(def am_reload_s_tape_record ((dst (slice u8 mut)) (ev (slice u8)) (limit i64) (off (ptr u32 mut))
                              (sizes (ptr u32 mut)) (count (ptr u32 mut)) (used (ptr u32 mut))) -> i64
  (if (or (slice-null? dst) (slice-null? ev) (<= (len ev) 0) (> (len ev) (len dst))) (return -1))
  (let ((i i64 (ptr-load-u32 count 0)) (p i64 (ptr-load-u32 used 0)))
    (if (or (u>= i limit) (u> (+ p (len ev)) (len dst))) (return -9))
    (slice-sub to dst p (len ev))
    (slice-memmove! to 0 ev 0 (len ev))
    (ptr-put-u32! off i p)
    (ptr-put-u32! sizes i (bit-and (len ev) 4294967295))
    (ptr-put-u32! used 0 (bit-and (+ p (len ev)) 4294967295))
    (ptr-put-u32! count 0 (bit-and (+ i 1) 4294967295)))
  (return 0))

;; Pick the migration recipe in precedence order. A schema hash match is not
;; enough: descriptor bytes must match too. -10 is deferred until after encoding.
(def am_reload_s_mode ((old (slice u8)) (next (slice u8)) (same_hash i64) (flags i64) (migrate i64)) -> i64
  (if (!= (bit-and flags 4) 0) (return 3))
  (if (and (!= same_hash 0) (= (len old) (len next)))
    (let ((n i64 (len next)))
      ;; A forged negative length must trap, never match.
      (if (< n 0) (return (at old n)))
      (while (> n 0)
        (if (> n 7)
          (progn
            (if (!= (load-u64 old (- n 8)) (load-u64 next (- n 8))) (break))
            (set! n (- n 8)))
          (progn
            (if (!= (at old (- n 1)) (at next (- n 1))) (break))
            (set! n (- n 1)))))
      (if (<= n 0) (return 0))))
  (return (cond ((!= migrate 0) 2) ((!= (bit-and flags 0x80000000) 0) 3) ((!= (bit-and flags 2) 0) 1) (t -10))))

;; Keep the argument error ahead of exhaustion, and never stage a wrapping epoch.
(def am_reload_s_admit ((valid i64) (view i64) (code i64)) -> i64
  (return (cond ((= valid 0) -1) ((or (u>= view 0xffffff00) (u>= code 0xffffff00)) -18) (t 0))))

;; The old tree is comparable only for unchanged or structurally migrated State.
(def am_reload_s_full_reset ((flags i64) (tree i64) (forced i64) (viewport_len i64) (mode i64)) -> i64
  (return (if (and (!= (bit-and flags 1) 0) (!= tree 0) (= (bit-or forced viewport_len) 0) (<= mode 1)) 0 1)))
