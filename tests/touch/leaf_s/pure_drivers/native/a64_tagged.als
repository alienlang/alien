;;; Calls the wire codec through tagged addresses. arm64 Android 11 and later puts a tag in the top byte of every heap
;;; address, which makes it negative as a signed number, and the hardware ignores that byte. The same calls run with a
;;; plain address and with three tags. Statuses, arena marks, work, values and bytes must not depend on the tag. The
;;; result is 0, or 42 for a difference. One 8 KiB buffer holds, by offset: 0 context, 128 arena, 160 outputs, 256
;;; snapshot, 768 second snapshot or writer output, 1536 event records, 2048 arena bytes.
(extern-leaf am_amst_decode_direct ((ctx (ptr u8 mut)) (buf (ptr u32)) (len u32) (desc (ptr u8)) (desc_len u32)
                                    (out (ptr u64 mut))) -> i32)
(extern-leaf am_amst_decode_amstval ((ctx (ptr u8 mut)) (buf (ptr u32)) (len u32) (out (ptr u64 mut))) -> i32)
(extern-leaf am_amst_encode ((ctx (ptr u8 mut)) (state u64) (desc (ptr u8)) (desc_len u32) (out (ptr u8 mut)) (cap u32)
                             (out_len (ptr u32 mut))) -> i32)
(extern-leaf am_state_conforms ((ctx (ptr u8 mut)) (v u64) (desc (ptr u8)) (desc_len u32)) -> i32)
(extern-leaf am_sd_index ((ctx (ptr u8 mut)) (desc (ptr u8)) (desc_len u32) (out_types (ptr u32 mut))
                          (out_type_count (ptr u32 mut))) -> i32)
(extern-leaf am_schema_hash ((desc (ptr u8)) (len u32)) -> u64)
(extern-leaf am_amst_header ((buf (ptr u32)) (len u32) (schema_hash (ptr u64 mut)) (desc (ptr u32 mut))
                             (desc_len (ptr u32 mut)) (values_off (ptr u32 mut))) -> i32)
(extern-leaf am_eff_native_validate_payload ((s (ptr u8)) (len u32)) -> i32)
(extern-leaf am_amef_begin ((w (ptr u32 mut)) (buf (ptr u8 mut)) (cap u32)) -> void)
(extern-leaf am_amef_add ((w (ptr u32 mut)) (effect_id u32) (kind u32) (payload (ptr u8)) (payload_len u32)) -> i32)
(extern-leaf am_amef_finish ((w (ptr u32)) (code_epoch u32)) -> void)
(extern-leaf am_amef_parse_header ((buf (ptr u32)) (len usize) (code_epoch (ptr u32 mut)) (count (ptr u32 mut))) -> i32)
(extern-leaf am_pw_begin ((w (ptr u32 mut)) (buf (ptr u8 mut)) (cap u32) (count_only u32)) -> void)
(extern-leaf am_pw_set_str ((w (ptr u32 mut)) (id u32) (prop u32) (s (ptr u8)) (len u32)) -> void)
(extern-leaf am_pw_finish ((w (ptr u32)) (flags u32) (view_epoch u32) (frame_seq u32)) -> void)
(extern-leaf am_amev_decode_profile ((profile u32) (buf (ptr u32)) (len usize) (hdr (ptr u32 mut)) (recs (ptr u8 mut))
                                     (max_recs u32)) -> i32)

(extern-leaf am_memmove ((dst c-ptr) (src c-ptr) (n usize)) -> c-ptr)

;; Typed views of two addresses, and the calls above with plain ones.
(def- p32-32 ((a i64) (b i64)) -> (values (ptr u32 mut) (ptr u32 mut)) (return (values a b)))
(def- p32-64 ((a i64) (b i64)) -> (values (ptr u32 mut) (ptr u64 mut)) (return (values a b)))
(def- p32-8 ((a i64) (b i64)) -> (values (ptr u32 mut) (ptr u8 mut)) (return (values a b)))
(def- p64-64 ((a i64) (b i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))
(def- p8-32 ((a i64) (b i64)) -> (values (ptr u8 mut) (ptr u32 mut)) (return (values a b)))
(def- p8-64 ((a i64) (b i64)) -> (values (ptr u8 mut) (ptr u64 mut)) (return (values a b)))
(def- p8-8 ((a i64) (b i64)) -> (values (ptr u8 mut) (ptr u8 mut)) (return (values a b)))
(def- direct ((ctx i64) (buf i64) (len i64) (desc i64) (desc_len i64) (out i64)) -> i64
  (let-mv ((ctx-p (ptr u8 mut)) (buf-p (ptr u32 mut))) (call-leaf p8-32 ctx buf)
    (let-mv ((desc-p (ptr u8 mut)) (out-p (ptr u64 mut))) (call-leaf p8-64 desc out)
      (return (call-leaf am_amst_decode_direct ctx-p buf-p len desc-p desc_len out-p)))))
(def- generic ((ctx i64) (buf i64) (len i64) (out i64)) -> i64
  (let-mv ((ctx-p (ptr u8 mut)) (buf-p (ptr u32 mut))) (call-leaf p8-32 ctx buf)
    (let-mv ((out-p (ptr u64 mut)) (none (ptr u64 mut))) (call-leaf p64-64 out 0)
      (return (call-leaf am_amst_decode_amstval ctx-p buf-p len out-p)))))
(def- encode ((ctx i64) (state i64) (desc i64) (desc_len i64) (out i64) (cap i64) (out_len i64)) -> i64
  (let-mv ((ctx-p (ptr u8 mut)) (desc-p (ptr u8 mut))) (call-leaf p8-8 ctx desc)
    (let-mv ((out-p (ptr u8 mut)) (out_len-p (ptr u32 mut))) (call-leaf p8-32 out out_len)
      (return (call-leaf am_amst_encode ctx-p state desc-p desc_len out-p cap out_len-p)))))
(def- conforms ((ctx i64) (v i64) (desc i64) (desc_len i64)) -> i64
  (let-mv ((ctx-p (ptr u8 mut)) (desc-p (ptr u8 mut))) (call-leaf p8-8 ctx desc)
    (return (call-leaf am_state_conforms ctx-p v desc-p desc_len))))
(def- sd-index ((ctx i64) (desc i64) (desc_len i64) (out_types i64) (out_type_count i64)) -> i64
  (let-mv ((ctx-p (ptr u8 mut)) (desc-p (ptr u8 mut))) (call-leaf p8-8 ctx desc)
    (let-mv ((out_types-p (ptr u32 mut)) (out_type_count-p (ptr u32 mut))) (call-leaf p32-32 out_types out_type_count)
      (return (call-leaf am_sd_index ctx-p desc-p desc_len out_types-p out_type_count-p)))))
(def- hash ((desc i64) (len i64)) -> i64
  (let-mv ((desc-p (ptr u8 mut)) (none (ptr u8 mut))) (call-leaf p8-8 desc 0)
    (return (call-leaf am_schema_hash desc-p len))))
(def- amst-header ((buf i64) (len i64) (schema_hash i64) (desc i64) (desc_len i64) (values_off i64)) -> i64
  (let-mv ((buf-p (ptr u32 mut)) (schema_hash-p (ptr u64 mut))) (call-leaf p32-64 buf schema_hash)
    (let-mv ((desc-p (ptr u32 mut)) (desc_len-p (ptr u32 mut))) (call-leaf p32-32 desc desc_len)
      (let-mv ((values_off-p (ptr u32 mut)) (none (ptr u32 mut))) (call-leaf p32-32 values_off 0)
        (return (call-leaf am_amst_header buf-p len schema_hash-p desc-p desc_len-p values_off-p))))))
(def- payload ((s i64) (len i64)) -> i64
  (let-mv ((s-p (ptr u8 mut)) (none (ptr u8 mut))) (call-leaf p8-8 s 0)
    (return (call-leaf am_eff_native_validate_payload s-p len))))
(def- ef-begin ((w i64) (buf i64) (cap i64)) -> i64
  (let-mv ((w-p (ptr u32 mut)) (buf-p (ptr u8 mut))) (call-leaf p32-8 w buf)
    (call-leaf am_amef_begin w-p buf-p cap)
    (return 0)))
(def- ef-add ((w i64) (effect_id i64) (kind i64) (payload i64) (payload_len i64)) -> i64
  (let-mv ((w-p (ptr u32 mut)) (payload-p (ptr u8 mut))) (call-leaf p32-8 w payload)
    (return (call-leaf am_amef_add w-p effect_id kind payload-p payload_len))))
(def- ef-finish ((w i64) (code_epoch i64)) -> i64
  (let-mv ((w-p (ptr u32 mut)) (none (ptr u32 mut))) (call-leaf p32-32 w 0)
    (call-leaf am_amef_finish w-p code_epoch)
    (return 0)))
(def- ef-parse ((buf i64) (len i64) (code_epoch i64) (count i64)) -> i64
  (let-mv ((buf-p (ptr u32 mut)) (code_epoch-p (ptr u32 mut))) (call-leaf p32-32 buf code_epoch)
    (let-mv ((count-p (ptr u32 mut)) (none (ptr u32 mut))) (call-leaf p32-32 count 0)
      (return (call-leaf am_amef_parse_header buf-p len code_epoch-p count-p)))))
(def- pw-begin ((w i64) (buf i64) (cap i64) (count_only i64)) -> i64
  (let-mv ((w-p (ptr u32 mut)) (buf-p (ptr u8 mut))) (call-leaf p32-8 w buf)
    (call-leaf am_pw_begin w-p buf-p cap count_only)
    (return 0)))
(def- pw-str ((w i64) (id i64) (prop i64) (s i64) (len i64)) -> i64
  (let-mv ((w-p (ptr u32 mut)) (s-p (ptr u8 mut))) (call-leaf p32-8 w s)
    (call-leaf am_pw_set_str w-p id prop s-p len)
    (return 0)))
(def- pw-finish ((w i64) (flags i64) (view_epoch i64) (frame_seq i64)) -> i64
  (let-mv ((w-p (ptr u32 mut)) (none (ptr u32 mut))) (call-leaf p32-32 w 0)
    (call-leaf am_pw_finish w-p flags view_epoch frame_seq)
    (return 0)))
(def- events ((profile i64) (buf i64) (len i64) (hdr i64) (recs i64) (max_recs i64)) -> i64
  (let-mv ((buf-p (ptr u32 mut)) (hdr-p (ptr u32 mut))) (call-leaf p32-32 buf hdr)
    (let-mv ((recs-p (ptr u8 mut)) (none (ptr u8 mut))) (call-leaf p8-8 recs 0)
      (return (call-leaf am_amev_decode_profile profile buf-p len hdr-p recs-p max_recs)))))

;; Struct S has an i59 a, a string b, a list c of T, a vector d of booleans and a list e of i59. T is N or J with an i59.
(const-table Types (array u8 50)
  (2 0  6 1 0 83 5 0  1 0 97 2  1 0 98 3  1 0 99 4 8 1 0  1 0 100 5 1  1 0 101 4 2
   7 1 0 84 2 0  1 0 78 0 0  1 0 74 1 0 2))
;; S of 7, "hey", a list of N and J 5, a vector of true and a list of 9.
(const-table Value (array u8 91)
  (6 1 0 83 5 0  1 0 97 2 7 0 0 0 0 0 0 0  1 0 98 3 3 0 0 0 104 101 121
   1 0 99 4 2 0 0 0  7 1 0 84 1 0 78 0 0  7 1 0 84 1 0 74 1 0 2 5 0 0 0 0 0 0 0
   1 0 100 5 1 0 0 0 1 1  1 0 101 4 1 0 0 0 2 9 0 0 0 0 0 0 0))

;; Fold v into a digest.
(def- mix ((h i64) (v i64)) -> i64
  (let ((x i64 (* (bit-xor h v) 0x100000001b3))) (return (bit-xor x (shr x 29)))))

;; A context with one arena of cap bytes. All addresses in it carry the tag of a.
(def- reset ((b (slice u8 mut)) (a i64) (work i64) (cap i64)) -> i64
  (slice-memset! b 0 0 176)
  (put-u64! b 8 (+ a 128))
  (put-u64! b 16 (+ a 128))
  (put-u32! b 80 1)
  (put-u64! b 96 work)
  (put-u64! b 128 (+ a 2048))
  (put-u64! b 136 cap)
  (return 0))

;; Fold a status, the arena mark, the work left, the trap and the value at offset 160, whose address part is relative.
(def- outcome ((b (slice u8)) (a i64) (h i64) (rc i64)) -> i64
  (let ((v i64 (load-u64 b 160)))
    (if (> (bit-and v 7) 1) (set! v (- v a)))
    (return (call-leaf mix (call-leaf mix (call-leaf mix (call-leaf mix (call-leaf mix h rc) (load-u64 b 144))
                                                (load-u64 b 96)) (load-u32 b 108)) v))))

;; Write the snapshot, whose root is S inside `deep` vectors of one value. Return the length of its descriptor.
(def- fixture ((b (slice u8 mut)) (a i64) (deep i64)) -> i64
  (let ((i i64 0) (dn i64 (+ deep 53)))
    (slice-memset! b 256 0 256)
    (while (< i 50)
      (put! b (+ i 276) (table-ref Types i))
      (set! i (+ i 1)))
    (slice-memset! b 326 5 deep)
    (put! b (+ deep 326) 8)
    (put-u32! b 256 0x54534d41)
    (put-u32! b 260 1)
    (put-u32! b 272 dn)
    (put-u64! b 264 (call-leaf hash (+ a 276) dn))
    (set! i 0)
    (while (< i deep)
      (put! b (+ (+ 276 dn) (* i 5)) 5)
      (put! b (+ (+ 277 dn) (* i 5)) 1)
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i 91)
      (put! b (+ (+ (+ 276 dn) (* deep 5)) i) (table-ref Value i))
      (set! i (+ i 1)))
    (return dn)))

;; Decode the snapshot with one of the decoders and fold what came out.
(def- decode ((b (slice u8 mut)) (a i64) (h i64) (any i64) (n i64) (dn i64) (work i64) (cap i64)) -> (values i64 i64)
  (call-leaf reset b a work cap)
  (let ((rc i64 (if (= any 0) (call-leaf direct a (+ a 256) n (+ a 276) dn (+ a 160))
                  (call-leaf generic a (+ a 256) n (+ a 160)))))
    (return (values rc (call-leaf outcome b a h rc)))))

;; Both decoders at every work and arena limit, then the value back through the checker and the encoder at every limit.
;; Return the digest, or 0 if a call without a limit fails or does not give the snapshot back.
(def- snapshots ((b (slice u8 mut)) (a i64) (deep i64)) -> i64
  (let* ((dn i64 (call-leaf fixture b a deep)) (n i64 (+ (+ dn 111) (* deep 5)))
         (h i64 1) (any i64 0) (i i64 0) (v i64 0))
    (while (< any 2)
      (let-mv ((rc i64) (d i64)) (call-leaf decode b a h any n dn 1000 6144)
        (if (!= rc 0) (return 0))
        (set! h d))
      (set! i 0)
      (while (< i 128)
        (let-mv ((rc i64) (d i64)) (call-leaf decode b a h any n dn i 6144) (set! h d))
        (let-mv ((rc i64) (d i64)) (call-leaf decode b a h any n dn 1000 (shl i 4)) (set! h d))
        (let-mv ((rc i64) (d i64)) (call-leaf decode b a h any (+ i 64) dn 1000 6144) (set! h d))
        (set! i (+ i 1)))
      (set! any (+ any 1)))
    (let-mv ((rc i64) (d i64)) (call-leaf decode b a h 0 n dn 1000 6144)
      (set! v (load-u64 b 160)))
    (put-u64! b 96 1000)
    (if (or (!= (call-leaf conforms a v (+ a 276) dn) 0)
            (!= (call-leaf encode a v (+ a 276) dn (+ a 768) 512 (+ a 168)) 0)
            (!= (load-u32 b 168) n) (!= (slice-memcmp b 256 b 768 n) 0)) (return 0))
    (set! i 0)
    (while (<= i n)
      (put-u64! b 96 i)
      (set! h (call-leaf outcome b a h (call-leaf conforms a v (+ a 276) dn)))
      (put-u64! b 96 1000)
      (slice-memset! b 768 165 256)
      (set! h (call-leaf outcome b a h (call-leaf encode a v (+ a 276) dn (+ a 768) i (+ a 168))))
      (set! h (call-leaf mix h (call-leaf hash (+ a 768) 256)))
      (set! i (+ i 1)))
    ;; A boolean where the struct's number belongs is a mismatch, with and without room for it.
    (put! b (+ (+ dn 285) (* deep 5)) 1)
    (let-mv ((rc i64) (d i64)) (call-leaf decode b a h 0 n dn 1000 6144)
      (set! h d))
    (return h)))

;; Headers, effects, patches, events and byte grammars, with text that is ASCII and text that is not.
(def- others ((b (slice u8 mut)) (a i64)) -> i64
  (let ((h i64 1))
    (call-leaf reset b a 1000 6144)
    (let ((dn i64 (call-leaf fixture b a 0)))
      (if (or (!= (call-leaf sd-index a (+ a 276) dn (+ a 160) (+ a 168)) 50) (!= (load-u64 b 160) (+ a 2048))
              (!= (load-u32 b 168) 2)) (return 0))
      (if (or (!= (call-leaf amst-header (+ a 256) 164 (+ a 160) (+ a 168) (+ a 176) (+ a 184)) 0)
              (!= (load-u64 b 168) (+ a 276)) (!= (load-u32 b 184) 73)) (return 0)))
    ;; "ab", a newline and a body of 18 bytes, the last two of them one character.
    (put-u64! b 256 0x6c6c6568200a6261)
    (put-u64! b 264 0x6c726f77206f6c6c)
    (put-u64! b 272 0x00000096d0646c72)
    (if (or (!= (call-leaf payload (+ a 256) 21) 0)
            (!= (call-leaf payload (+ a 256) 20) -24)) (return 0))
    (call-leaf ef-begin (+ a 192) (+ a 768) 200)
    (if (or (!= (call-leaf ef-add (+ a 192) 7 6 (+ a 256) 21) 0)
            (!= (call-leaf ef-add (+ a 192) 8 6 (+ a 256) 13) 0)) (return 0))
    (call-leaf ef-finish (+ a 192) 3)
    (let ((i i64 0))
      (while (< i 80)
        (set! h (call-leaf mix h (call-leaf ef-parse (+ a 768) i (+ a 160) (+ a 164))))
        (set! i (+ i 1))))
    (if (!= (call-leaf ef-parse (+ a 768) 66 (+ a 160) (+ a 164)) 0) (return 0))
    (call-leaf pw-begin (+ a 192) (+ a 768) 200 0)
    (call-leaf pw-str (+ a 192) 5 6 (+ a 256) 21)
    (call-leaf pw-str (+ a 192) 5 6 (+ a 256) 3)
    (call-leaf pw-finish (+ a 192) 1 2 3)
    (if (or (!= (load-u32 b 204) 62) (!= (load-u32 b 208) 2) (!= (load-u32 b 212) 0)) (return 0))
    (set! h (call-leaf mix h (call-leaf hash (+ a 768) 200)))
    ;; A text change whose text is the 21 bytes above.
    (slice-memset! b 768 0 128)
    (put-u32! b 768 0x56454d41)
    (put-u32! b 772 1)
    (put-u32! b 784 1)
    (put-u32! b 788 0x150004)
    (slice-memmove! b 832 b 256 21)
    (if (or (!= (call-leaf events 2 (+ a 768) 85 (+ a 160) (+ a 1536) 2) 0)
            (!= (load-u64 b 1592) (+ a 832))
            (!= (call-leaf events 2 (+ a 768) 84 (+ a 160) (+ a 1536) 2) -1)) (return 0))
    (return h)))

;; One digest for each of the three parts, folded.
(def- all ((b (slice u8 mut)) (a i64)) -> i64
  (let ((x i64 (call-leaf snapshots b a 0)) (y i64 (call-leaf snapshots b a 9)) (z i64 (call-leaf others b a)))
    (return (if (or (= x 0) (= y 0) (= z 0)) 0 (call-leaf mix (call-leaf mix x y) z)))))

;; One overlapping move against the bytes the standard slice move produces. The buffer starts as a counting
;; pattern in its first 128 bytes and a copy of it at 256, the leaf moves one span with the given tags, and every
;; byte of both spans must then agree. Differently tagged addresses naming one span are the point: a comparison
;; that keeps the top byte takes the forward copy and corrupts the overlap.
(def- move-case ((b (slice u8 mut)) (a i64) (dtag i64) (stag i64) (doff i64) (soff i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i 128)
      (put! b i (bit-and (+ (* i 37) 11) 255))
      (set! i (+ i 1))))
  (slice-memmove! b 256 b 0 128)
  (slice-memmove! b (+ 256 doff) b (+ 256 soff) n)
  (if (!= (call-leaf am_memmove (bit-or (+ a doff) dtag) (bit-or (+ a soff) stag) n) (bit-or (+ a doff) dtag))
    (return 0))
  (let ((i i64 0) (same i64 1))
    (while (< i 128)
      (if (!= (at b i) (at b (+ 256 i))) (set! same 0))
      (set! i (+ i 1)))
    (return same)))

;; Every overlap direction with the tag on either side, on both, and on neither, plus a self-move whose two
;; addresses differ only in their tags.
(def- moves ((b (slice u8 mut)) (a i64)) -> i64
  (let ((tag i64 0xb400000000000000))
    (return
      (if (and (= (call-leaf move-case b a tag 0 3 0 61) 1)
               (= (call-leaf move-case b a 0 tag 3 0 61) 1)
               (= (call-leaf move-case b a tag tag 3 0 61) 1)
               (= (call-leaf move-case b a 0 0 3 0 61) 1)
               (= (call-leaf move-case b a tag 0 0 3 61) 1)
               (= (call-leaf move-case b a 0 tag 0 3 61) 1)
               (= (call-leaf move-case b a tag 0 1 0 127) 1)
               (= (call-leaf move-case b a 0 tag 0 1 127) 1)
               (= (call-leaf move-case b a tag 0 0 0 128) 1)) 1 0))))

;; Everything with the buffer's plain address, then with the tag of Android's heap and two others.
(def am_probe_tagged ((b (slice u8 mut))) -> i64
  (let* ((a i64 (slice-addr b)) (plain i64 (call-leaf all b a)))
    (return
      (if (and (!= plain 0) (= (call-leaf all b (bit-or a 0xb400000000000000)) plain)
               (= (call-leaf all b (bit-or a 0x8000000000000000)) plain)
               (= (call-leaf all b (bit-or a 0xff00000000000000)) plain)
               (= (call-leaf moves b a) 1)) 0 42))))
