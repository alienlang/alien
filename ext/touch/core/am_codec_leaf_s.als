;;; AlienTouch wire codecs: AMEV v1 events, AMEF and AMMQ/AMMR headers, AMBP v1 patches, AMSD schema descriptors,
;;; State conformance and AMST v1 snapshots. Every entry that C calls follows its am_runtime.h prototype.
;;;
;;; The bytes are untrusted. Each read follows a check of the bytes that remain, a packet must be consumed exactly, and
;;; an error leaves the outputs as the format's rules say. A C caller may leave junk above a u8, u16 or bool
;;; argument, so entries mask those. A leaf that stands for a C bool returns exactly 0 or 1. Addresses are plain i64 and
;;; become typed pointers through the views below. Android tags heap addresses in their top byte, which makes them
;;; negative as numbers. So no address is compared by order or shares a result with an error: 0 is the only address that
;;; means failure, a status comes on its own, and spans are compared by their lengths.

;; Typed views of two addresses. -Os expands a helper in place only while its estimated size is below that of the calls,
;; and each unused parameter raises the second estimate, so x and y make a view free. Pass 0 for them.
(def- p8 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u8 mut) (ptr u8 mut)) (return (values a b)))
(def- p16 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u16 mut) (ptr u16 mut)) (return (values a b)))
(def- p32 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u32 mut) (ptr u32 mut)) (return (values a b)))
(def- p64 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))
(def- p64-32 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u64 mut) (ptr u32 mut)) (return (values a b)))
(def- p64-16 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u64 mut) (ptr u16 mut)) (return (values a b)))
(def- p16-64 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u16 mut) (ptr u64 mut)) (return (values a b)))
(def- p64-8 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u64 mut) (ptr u8 mut)) (return (values a b)))
(def- p8-64 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u8 mut) (ptr u64 mut)) (return (values a b)))
(def- p32-8 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u32 mut) (ptr u8 mut)) (return (values a b)))
(def- p16-8 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u16 mut) (ptr u8 mut)) (return (values a b)))

;; Unaligned little-endian loads and stores at an address whose span the caller has checked. These stay calls, so hot
;; paths use the views directly.
(def- rd8 ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf p8 a 0 0 0) (return (ptr-load-u8 p 0))))
(def- rd16 ((a i64)) -> i64
  (let-mv ((p (ptr u16 mut)) (z (ptr u16 mut))) (call-leaf p16 a 0 0 0) (return (ptr-load-u16 p 0))))
(def- rd32 ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z (ptr u32 mut))) (call-leaf p32 a 0 0 0) (return (ptr-load-u32 p 0))))
(def- rd64 ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z (ptr u64 mut))) (call-leaf p64 a 0 0 0) (return (ptr-load-u64 p 0))))
(def- wr8 ((a i64) (v i64)) -> void
  (let-mv ((p (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf p8 a 0 0 0) (ptr-put-u8! p 0 (bit-and v 255)) (return)))
(def- wr32 ((a i64) (v i64)) -> void
  (let-mv ((p (ptr u32 mut)) (z (ptr u32 mut))) (call-leaf p32 a 0 0 0)
    (ptr-put-u32! p 0 (bit-and v 4294967295)) (return)))
(def- wr64 ((a i64) (v i64)) -> void
  (let-mv ((p (ptr u64 mut)) (z (ptr u64 mut))) (call-leaf p64 a 0 0 0) (ptr-put-u64! p 0 v) (return)))

;; The target's pointer and size_t width. The runtime's records come from am_layouts.als, which compile_layout.aln puts
;; before this file.
(struct-layout AmCodecWord (word usize))
(def- rdw ((a i64)) -> i64 (return (if (= (sizeof AmCodecWord) 8) (call-leaf rd64 a) (call-leaf rd32 a))))
(def- wrw ((a i64) (v i64)) -> void
  (if (= (sizeof AmCodecWord) 8) (call-leaf wr64 a v) (call-leaf wr32 a v))
  (return))

;; A status as a C int. The verifier needs the sign extension where a leaf has many exits.
(def- int ((v i64)) -> i32 (return (sar (shl v 32) 32)))

;; Copy n bytes and return the end of the destination, which may start in front of the source or at it, but not inside. The
;; last word or half may overlap those before it, so no span is copied byte by byte past 3. It is loaded first, because
;; the others may be stored over it.
(def- copy ((dst i64) (src i64) (n i64)) -> i64
  (if (= (sizeof AmCodecWord) 4)
    (let ((i i64 0))
      (while (<= i (- n 8))
        (let-mv ((d (ptr u64 mut)) (s (ptr u64 mut))) (call-leaf p64 (+ dst i) (+ src i) 0 0)
          (ptr-put-u64! d 0 (ptr-load-u64 s 0)))
        (set! i (+ i 8)))
      (while (< i n)
        (let-mv ((d (ptr u8 mut)) (s (ptr u8 mut))) (call-leaf p8 (+ dst i) (+ src i) 0 0)
          (ptr-put-u8! d 0 (ptr-load-u8 s 0)))
        (set! i (+ i 1)))
      (return (+ dst n))))
  (if (>= n 8)
    (let-mv ((d (ptr u64 mut)) (s (ptr u64 mut))) (call-leaf p64 dst src 0 0)
      (let-mv ((e (ptr u64 mut)) (r (ptr u64 mut))) (call-leaf p64 (- (+ dst n) 8) (- (+ src n) 8) 0 0)
        (let ((last i64 (ptr-load-u64 r 0)) (i i64 0) (words i64 (shr (- n 1) 3)))
          (while (< i words)
            (ptr-put-u64! d i (ptr-load-u64 s i))
            (set! i (+ i 1)))
          (ptr-put-u64! e 0 last)))
      (return (+ dst n))))
  (if (>= n 4)
    (let-mv ((d (ptr u32 mut)) (s (ptr u32 mut))) (call-leaf p32 dst src 0 0)
      (let-mv ((e (ptr u32 mut)) (r (ptr u32 mut))) (call-leaf p32 (- (+ dst n) 4) (- (+ src n) 4) 0 0)
        (let ((last i64 (ptr-load-u32 r 0)))
          (ptr-put-u32! d 0 (ptr-load-u32 s 0))
          (ptr-put-u32! e 0 last))
        (return (+ dst n)))))
  (let-mv ((d (ptr u8 mut)) (s (ptr u8 mut))) (call-leaf p8 dst src 0 0)
    (let ((i i64 0))
      (while (< i n)
        (ptr-put-u8! d i (ptr-load-u8 s i))
        (set! i (+ i 1)))))
  (return (+ dst n)))

;;; Byte grammars.

;; Share one byte loop for IDs (0), routes (1) and finding a byte (2, as its index plus one).
(def- scan ((s (ptr u8)) (n i64) (limit i64) (mode i64)) -> i64
  (if (ptr-null? s) (return 0))
  (let ((i i64 0) (prev i64 0) (c i64 0))
    (if (!= mode 2)
      (progn
        (if (or (= n 0) (> n limit)) (return 0))
        (if (= mode 1)
          (progn
            (if (!= (ptr-load-u8 s 0) 47) (return 0))
            ;; The first slash cannot be followed by another slash.
            (set! c 47)
            (set! i 1)))))
    (while (< i n)
      (set! prev c)
      (set! c (ptr-load-u8 s i))
      (if (= mode 2)
        (if (= c limit) (return (+ i 1)))
        (if (not (or (u<= (- c 97) 25) (u<= (- c 48) 9) (= c 95) (= c 45)
                     (if (= mode 0) (= c 46)
                       (or (u<= (- c 65) 25) (and (= c 47) (!= prev 47)))))) (return 0)))
      (set! i (+ i 1)))
    ;; Only the root route may end in a slash.
    (return (if (or (= mode 2) (and (= c 47) (!= i 1))) 0 1))))

(def am_deep_link_route_valid ((s (ptr u8)) (len u32)) -> i32
  (return (call-leaf scan s len 2048 1)))
(def am_ascii_id_valid ((s (ptr u8)) (len u32) (max_len u32)) -> i32
  (return (call-leaf scan s len max_len 0)))
(def am_bytes_have_nul ((s (ptr u8)) (len u32)) -> i32
  (return (if (= (call-leaf scan s len 0 2) 0) 0 1)))

;; Validate one complete RFC 3629 scalar at a time, including embedded NUL. n is not negative.
(def- utf8 ((a i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (= n n)
      ;; Skip full ASCII words, and never look past the end.
      (while (<= i (- n 8))
        (let-mv ((q (ptr u64 mut)) (z (ptr u64 mut))) (call-leaf p64 (+ a i) 0 0 0)
          (if (!= (bit-and (ptr-load-u64 q 0) 0x8080808080808080) 0) (break)))
        (set! i (+ i 8)))
      (if (= i n) (return 1))
      ;; If the last word is all ASCII, so are the bytes that are left.
      (if (and (= (sizeof AmCodecWord) 8) (> i (- n 8)) (>= n 8))
        (let-mv ((q (ptr u64 mut)) (z (ptr u64 mut))) (call-leaf p64 (- (+ a n) 8) 0 0 0)
          (if (= (bit-and (ptr-load-u64 q 0) 0x8080808080808080) 0) (return 1))))
      (let ((c i64 (call-leaf rd8 (+ a i))) (more i64 0) (k i64 0))
        (set! i (+ i 1))
        (if (>= c 128)
          (progn
            ;; A lead byte says how many continuation bytes follow. The scalar must need that many, and be neither a
            ;; surrogate nor above U+10FFFF.
            (if (u> (- c 194) 50) (return 0))
            (set! more (+ 1 (+ (if (>= c 224) 1 0) (if (>= c 240) 1 0))))
            (if (> more (- n i)) (return 0))
            (set! c (bit-and c (shr 63 more)))
            (while (< k more)
              (let ((b i64 (bit-xor (call-leaf rd8 (+ (+ a i) k)) 128)))
                (if (> b 63) (return 0))
                (set! c (bit-or (shl c 6) b)))
              (set! k (+ k 1)))
            (if (or (= (shr c (+ (* more 5) 1)) 0) (= (shr c 11) 27) (> c 1114111)) (return 0))
            (set! i (+ i more))))))
    (return 0)))

;; The runtime's am_utf8_valid. Reject a negative length, and a null span that is not empty.
(def am_codec_s_utf8 ((s (ptr u8)) (n i64)) -> i64
  (if (or (< n 0) (and (ptr-null? s) (> n 0))) (return 0))
  (return (call-leaf utf8 (ptr-addr s) n)))

;; An effect payload is a service ID, a newline and a NUL-free UTF-8 body.
(def am_eff_native_validate_payload ((s (ptr u8)) (len u32)) -> i32
  (let* ((n i64 len) (body i64 (call-leaf scan s n 10 2)) (rest i64 (- n body)))
    (if (or (= body 0) (= (call-leaf scan s (- body 1) 64 0) 0) (> rest 8192)) (return -1))
    (let-mv ((b (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf p8 (+ (ptr-addr s) body) 0 0 0)
      (if (!= (call-leaf scan b rest 0 2) 0) (return -1)))
    (return (if (= (call-leaf utf8 (+ (ptr-addr s) body) rest) 0) -24 0))))

;;; AMEV v1.

;; Decode the scalar fields of one record into an AmEvRec. Return -1 if the text span was not read, or its length plus
;; 65536 if later admission fails. The text pointer is stored after the span check, and the caller checks UTF-8 first.
(def- event ((w (ptr u32)) (r (ptr u32 mut)) (room i64) (profile i64)) -> i64
  (if (< room 44) (return -1))
  (let* ((head i64 (ptr-load-u32 w 0)) (kind i64 (bit-and head 255)) (n i64 (shr head 16)) (node i64 (ptr-load-u32 w 1))
         (aux i64 (ptr-load-u32 w 10)) (mask i64 (shl 1 kind)))
    (let-mv ((wq (ptr u64 mut)) (rq (ptr u64 mut))) (call-leaf p64 (ptr-addr w) (ptr-addr r) 0 0)
      ;; The record may overlap the packet. As in C, these fields are read ahead of the first store, the reserved byte behind
      ;; that of the kind, and handler_id and arg3 behind the others.
      (let ((a i64 (ptr-load-u64 wq 2)) (bc i64 (ptr-load-u64 wq 3)) (de i64 (ptr-load-u64 wq 4)) (handler i64 0) (d i64 0))
        (let-mv ((h (ptr u16 mut)) (b (ptr u8 mut))) (call-leaf p16-8 (ptr-addr r) (ptr-addr r) 0 0)
          (ptr-put-u8! b 0 kind)
          (if (!= (bit-and (ptr-load-u32 w 0) 65280) 0) (return -1))
          (ptr-put-u16! h 1 n))
        (ptr-put-u32! r 1 node)
        ;; The wire and AmEvRec agree from handler_id to arg4. The unsigned copies of arg3 and arg4 are adjacent too.
        (ptr-put-u64! rq 1 (ptr-load-u64 wq 1))
        (ptr-put-u64! rq 2 a)
        (ptr-put-u64! rq 3 bc)
        (ptr-put-u64! rq 4 de)
        (ptr-put-u64! rq 5 (bit-or (bit-and bc 4294967295) (shl de 32)))
        (ptr-put-u64! rq 6 (bit-or (shr de 32) (shl aux 32)))
        (if (< (- room n) 44) (return -1))
        (set! handler (ptr-load-u32 w 2))
        (set! d (ptr-load-u32 w 8))
        (if (= (sizeof AmCodecWord) 8) (ptr-put-u64! rq 7 (+ (ptr-addr w) 44))
          (ptr-put-u32! r 14 (bit-and (+ (ptr-addr w) 44) 4294967295)))
        ;; Legacy admits kinds 1 to 9, Wave 3 adds 11 to 14 and UI adds 15 to 19. Four of them carry text.
        (if (or (u> (- kind 1) (+ (* profile 5) 8)) (= kind 10) (!= (sar (shl a 5) 5) a)
                (and (= (bit-and mask 0x44210) 0) (!= n 0))) (return 65536))
        (let ((b i64 (sar (shl bc 32) 32)) (c i64 (sar bc 32)) (e i64 (shr de 32)))
          ;; Legacy permits arbitrary targets and arguments for LONG_PRESS, NAV_POP, TIMER and EFFECT_RESULT.
          (if (and (= profile 0) (!= (bit-and mask 0x388) 0)) (set! mask 0))
          (if (or
              ;; Only VIEWPORT, SCROLL and INSETS use aux_seq.
              (and (= (bit-and mask 0x2042) 0) (!= aux 0))
              ;; VIEWPORT, NAV_POP, TIMER, EFFECT_RESULT, INSETS, DEEP_LINK and LIFECYCLE are global.
              (and (!= (bit-and mask 0x86382) 0) (!= (bit-or node handler) 0))
              ;; LONG_PRESS, SWIPE, REFRESH, PINCH, PAN, DOUBLE_TAP and NATIVE_EVENT are bound.
              (and (!= (bit-and mask 0x79808) 0) (or (= node 0) (= handler 0)))
              ;; SWIPE, PAN and DOUBLE_TAP use a signed 30-bit q4 horizontal coordinate.
              (and (!= (bit-and mask 0x30800) 0) (!= (shr (+ a 536870912) 30) 0))
              ;; SCROLL, SWIPE, PINCH, PAN and DOUBLE_TAP use a signed q4 vertical coordinate.
              (and (!= (bit-and mask 0x38840) 0) (!= (shr (+ c 536870912) 30) 0))
              (and (!= (bit-and mask 0x2002) 0)
                   (or (u> (- aux 1) 4294967038)
                       (!= (shr (bit-or (bit-or b c) (bit-or d e)) 29) 0)))
              ;; LONG_PRESS, NAV_POP, REFRESH, INSETS, DEEP_LINK and DOUBLE_TAP to LIFECYCLE reserve arg4.
              (and (!= (bit-and mask 0xe7088) 0) (!= e 0))
              (and (!= (bit-and mask 0x18000) 0) (u> e 3))
              ;; LONG_PRESS, NAV_POP, INSETS and DEEP_LINK reserve arg0.
              (and (!= (bit-and mask 0x6088) 0) (!= a 0))
              ;; LONG_PRESS, REFRESH, DEEP_LINK, DOUBLE_TAP and LIFECYCLE reserve arg1.
              (and (!= (bit-and mask 0xa5008) 0) (!= b 0))
              ;; LONG_PRESS, NAV_POP, REFRESH, DEEP_LINK and LIFECYCLE reserve arg2.
              (and (!= (bit-and mask 0x85088) 0) (!= c 0))
              (and (= kind 1) (u> (- a 16) 112))
              (and (= kind 6) (or (u> a 1099511627776) (< b 0)))
              ;; The remaining range checks apply only to the named kinds.
              (and (= kind 5) (u> b 1))
              (and (= kind 7) (!= mask 0) (u> b 7))
              (and (= kind 12) (u> (- a 1024) 536869887))
              (and (= kind 15) (or (u> (- a 16) 4080) (!= (shr (+ b 536870912) 30) 0)))
              (and (= kind 18) (or (!= (shr (+ a 2147483648) 32) 0) (> n 4096)))
              (and (= kind 19) (u> a 4)))
            (return (+ n 65536)))
          (if (= kind 11)
            ;; The requested axis must have the right sign and dominate the other by 2:1.
            (let* ((axis i64 (if (<= b 2) a c)) (twice i64 (shl (- (+ a c) axis) 1)))
              (if (= (bit-and b 1) 1) (set! axis (- 0 axis)))
              (if (or (u> (- b 1) 3) (u> (- e 1) 499) (< axis 768) (< axis twice) (< (+ axis twice) 0))
                (return (+ n 65536)))))
          (return n))))))

;; A packet starts with its magic, protocol version 1 and 16 bits of flags. Return the flags once len proves the whole
;; header present, else -1.
(def- packet ((b (ptr u32)) (len i64) (magic i64) (min i64) (max i64)) -> i64
  (if (or (ptr-null? b) (u< len min) (u> len max) (!= (ptr-load-u32 b 0) magic)) (return -1))
  (let ((w i64 (ptr-load-u32 b 1)))
    (return (if (= (bit-and w 65535) 1) (shr w 16) -1))))

(def- amev ((prof i64) (buf (ptr u32)) (len i64) (hdr (ptr u32 mut)) (recs (ptr u8 mut)) (max_recs i64)) -> i64
  (if (or (> prof 2) (ptr-null? hdr)) (return -1))
  (let ((flags i64 (call-leaf packet buf len 0x56454d41 20 1048576)) (count i64 0) (i i64 0) (p i64 (+ (ptr-addr buf) 20))
        (end i64 (+ (ptr-addr buf) len)))
    (if (u> flags 3) (return -1))
    ;; The header may overlap the packet, so each field is read behind the store of the one before.
    (let-mv ((h (ptr u16 mut)) (z (ptr u16 mut))) (call-leaf p16 (ptr-addr hdr) 0 0 0)
      (ptr-put-u16! h 0 flags))
    (progn
      (ptr-put-u32! hdr 1 (ptr-load-u32 buf 2))
      (ptr-put-u32! hdr 2 (ptr-load-u32 buf 3))
      (set! count (ptr-load-u32 buf 4))
      (ptr-put-u32! hdr 3 count)
      (if (or (> count 1024) (> count max_recs) (> (* count 44) (- len 20))
              (and (!= count 0) (ptr-null? recs))) (return -1))
      (while (< i count)
        (let-mv ((w (ptr u32 mut)) (r (ptr u32 mut))) (call-leaf p32 p (+ (ptr-addr recs) (shl i 6)) 0 0)
          (let* ((rc i64 (call-leaf event w r (- end p) prof)) (n i64 (bit-and rc 65535)) (s i64 (+ p 44)) (kind i64 0))
            (if (< rc 0) (return -1))
            (set! kind (bit-and (ptr-load-u32 w 0) 255))
            (if (!= n 0) (if (= (call-leaf utf8 s n) 0) (return -24)))
            ;; DEEP_LINK text is a route and NATIVE_EVENT text has no NUL. Looking after UTF-8 keeps its early exit.
            (if (!= rc n) (return -1))
            (if (or (= kind 14) (= kind 18))
              (let-mv ((text (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf p8 s 0 0 0)
                (let ((x i64 (call-leaf scan text n (if (= kind 14) 2048 0) (if (= kind 14) 1 2))))
                  (if (if (= kind 14) (= x 0) (!= x 0)) (return -1)))))
            (set! p (+ s n))))
        (set! i (+ i 1)))
      (if (!= p end) (return -1))
      (return 0))))

(def am_amev_decode_profile ((profile u32) (buf (ptr u32)) (len usize) (hdr (ptr u32 mut)) (recs (ptr u8 mut))
                             (max_recs u32)) -> i32
  (return (call-leaf int (call-leaf amev profile buf len hdr recs max_recs))))
(def am_amev_decode ((buf (ptr u32)) (len usize) (hdr (ptr u32 mut)) (recs (ptr u8 mut)) (max_recs u32)) -> i32
  (return (call-leaf int (call-leaf amev 0 buf len hdr recs max_recs))))

;; Host event writers. Return the bytes written, or -1 if they do not fit.
(def am_amev_write_header ((buf (ptr u32 mut)) (cap usize) (flags u32) (view_epoch u32) (frame_seq u32)
                           (event_count u32)) -> i32
  (if (or (ptr-null? buf) (u< cap 20)) (return -1))
  (ptr-put-u32! buf 0 0x56454d41)
  (ptr-put-u32! buf 1 (bit-or 1 (shl (bit-and flags 65535) 16)))
  (ptr-put-u32! buf 2 view_epoch)
  (ptr-put-u32! buf 3 frame_seq)
  (ptr-put-u32! buf 4 event_count)
  (return 20))

(def am_amev_write_record ((buf (ptr u32 mut)) (cap usize) (r (ptr u32))) -> i32
  (if (or (ptr-null? r) (ptr-null? buf)) (return -1))
  (let* ((head i64 (bit-and (ptr-load-u32 r 0) 0xffff00ff)) (n i64 (shr head 16))
         (s i64 (call-leaf rdw (+ (ptr-addr r) 56))))
    (if (or (and (!= n 0) (= s 0)) (u< cap (+ n 44))) (return -1))
    ;; The output may overlap the record, so read the scalars before any stores.
    (let ((id i64 (ptr-load-u32 r 1)) (handler i64 (ptr-load-u32 r 2)) (time i64 (ptr-load-u32 r 3))
          (arg0 i64 (call-leaf rd64 (+ (ptr-addr r) 16))) (arg1 i64 (ptr-load-u32 r 6)) (arg2 i64 (ptr-load-u32 r 7))
          (arg3 i64 (ptr-load-u32 r 8)) (arg4 i64 (ptr-load-u32 r 9)) (aux i64 (ptr-load-u32 r 13)))
      (ptr-put-u32! buf 0 head)
      (ptr-put-u32! buf 1 id)
      (ptr-put-u32! buf 2 handler)
      (ptr-put-u32! buf 3 time)
      (call-leaf wr64 (+ (ptr-addr buf) 16) arg0)
      (ptr-put-u32! buf 6 arg1)
      (ptr-put-u32! buf 7 arg2)
      (ptr-put-u32! buf 8 arg3)
      (ptr-put-u32! buf 9 arg4)
      (ptr-put-u32! buf 10 aux))
    ;; The old writer copied text forward, byte by byte, including when the regions overlap.
    (let ((i i64 0))
      (while (< i n)
        (call-leaf wr8 (+ (+ (ptr-addr buf) 44) i) (call-leaf rd8 (+ s i)))
        (set! i (+ i 1))))
    (return (call-leaf int (+ n 44)))))

;;; AMEF v1.

(def am_amef_begin ((w (ptr u32 mut)) (buf (ptr u8 mut)) (cap u32)) -> void
  (call-leaf wrw (ptr-addr w) (ptr-addr buf))
  (ptr-put-u32! w (shr (offsetof AmEfWriter cap) 2) cap)
  (ptr-put-u32! w (shr (offsetof AmEfWriter len) 2) 16)
  (ptr-put-u32! w (shr (offsetof AmEfWriter count) 2) 0)
  (return))

(def am_amef_add ((w (ptr u32 mut)) (effect_id u32) (kind u32) (payload (ptr u8)) (payload_len u32)) -> i32
  (let ((buf i64 (call-leaf rdw (ptr-addr w))) (at i64 (ptr-load-u32 w (shr (offsetof AmEfWriter len) 2)))
        (count i64 (ptr-load-u32 w (shr (offsetof AmEfWriter count) 2))))
    (if (or (> payload_len 65535) (>= count 256) (= buf 0)
            (> (+ at (+ payload_len 8)) (ptr-load-u32 w (shr (offsetof AmEfWriter cap) 2)))
            (and (!= payload_len 0) (ptr-null? payload))) (return -19))
    (call-leaf wr64 (+ buf at) (bit-or effect_id (shl (bit-or (bit-and kind 255) (shl payload_len 16)) 32)))
    (call-leaf copy (+ (+ buf at) 8) (ptr-addr payload) payload_len)
    (ptr-put-u32! w (shr (offsetof AmEfWriter len) 2) (+ at (+ payload_len 8)))
    (ptr-put-u32! w (shr (offsetof AmEfWriter count) 2) (+ count 1))
    (return 0)))

(def am_amef_finish ((w (ptr u32)) (code_epoch u32)) -> void
  (let ((buf i64 (call-leaf rdw (ptr-addr w))))
    (if (or (= buf 0) (< (ptr-load-u32 w (shr (offsetof AmEfWriter cap) 2)) 16)) (return))
    (call-leaf wr64 buf 0x146454d41)
    (call-leaf wr64 (+ buf 8) (bit-or code_epoch (shl (ptr-load-u32 w (shr (offsetof AmEfWriter count) 2)) 32)))
    (return)))

;; Check that exactly n effects fill the rest of the packet, without disturbing overlapping output slots.
(def- amef-records ((p i64) (end i64) (n i64)) -> i64
  (if (> n 256) (return -1))
  (while (> n 0)
    (if (< (- end p) 8) (return -1))
    (let ((w i64 (call-leaf rd32 (+ p 4))))
      (if (!= (bit-and w 65280) 0) (return -1))
      (set! p (+ (+ p 8) (shr w 16))))
    (if (< (- end p) 0) (return -1))
    (set! n (- n 1)))
  (return (if (= p end) 0 -1)))

;; As in the C adapter, publish the fixed header even if a later record was refused.
(def am_amef_parse_header ((buf (ptr u32)) (len usize) (code_epoch (ptr u32 mut)) (count (ptr u32 mut))) -> i32
  (if (or (ptr-null? code_epoch) (ptr-null? count) (!= (call-leaf packet buf len 0x46454d41 16 262144) 0)) (return -1))
  (let* ((n i64 (ptr-load-u32 buf 3)) (rc i64 (call-leaf amef-records (+ (ptr-addr buf) 16) (+ (ptr-addr buf) len) n)))
    (ptr-put-u32! code_epoch 0 (ptr-load-u32 buf 2))
    (ptr-put-u32! count 0 n)
    (return (call-leaf int rc))))

;;; AMMQ and AMMR v1 share one 24-byte header.

(def- measure-header ((buf (ptr u64 mut)) (magic i64) (round i64) (token i64) (gen i64) (count i64)) -> i64
  (ptr-put-u64! buf 0 (bit-or magic (shl (bit-and round 65535) 48)))
  (ptr-put-u64! buf 1 token)
  (ptr-put-u64! buf 2 (bit-or (bit-and gen 4294967295) (shl count 32)))
  (return 24))

(def am_ammq_write_header ((buf (ptr u64 mut)) (round u32) (token u64) (measure_env_gen u32) (req_count u32)) -> i32
  (if (ptr-null? buf) (return -1))
  (return (call-leaf measure-header buf 0x1514d4d41 round token measure_env_gen req_count)))

(def am_ammr_write_header ((buf (ptr u64 mut)) (cap usize) (round u32) (token u64) (measure_env_gen u32)
                           (res_count u32)) -> i32
  (if (or (ptr-null? buf) (u< cap 24)) (return -1))
  (return (call-leaf measure-header buf 0x1524d4d41 round token measure_env_gen res_count)))

(def am_ammr_parse_header ((buf (ptr u32)) (len usize) (round (ptr u16 mut)) (token (ptr u64 mut))
                           (measure_env_gen (ptr u32 mut)) (res_count (ptr u32 mut))) -> i32
  (if (or (ptr-null? round) (ptr-null? token) (ptr-null? measure_env_gen) (ptr-null? res_count)) (return -1))
  (let ((r i64 (call-leaf packet buf len 0x524d4d41 24 -1)))
    (if (< r 0) (return -1))
    (ptr-put-u16! round 0 r)
    (ptr-put-u64! token 0 (call-leaf rd64 (+ (ptr-addr buf) 8)))
    (ptr-put-u32! measure_env_gen 0 (ptr-load-u32 buf 4))
    (let ((n i64 (ptr-load-u32 buf 5)))
      (ptr-put-u32! res_count 0 n)
      (return (if (or (> n 512) (!= len (+ 24 (* n 12)))) -1 0)))))

;;; AMBP v1 writer. The count_only and overflow bytes of AmPw share the word after ops. Counting mode stores nothing but
;;; keeps measuring past cap and past the operation limit.

(def am_pw_begin ((w (ptr u32 mut)) (buf (ptr u8 mut)) (cap u32) (count_only u32)) -> void
  (let ((only i64 (bit-and count_only 255)))
    (call-leaf wrw (ptr-addr w) (ptr-addr buf))
    (ptr-put-u32! w (shr (offsetof AmPw cap) 2) cap)
    (ptr-put-u32! w (shr (offsetof AmPw len) 2) 20)
    (ptr-put-u32! w (shr (offsetof AmPw ops) 2) 0)
    (ptr-put-u32! w (shr (offsetof AmPw count_only) 2) only)
    (if (or (< cap 20) (and (= only 0) (ptr-null? buf)))
      (ptr-put-u32! w (shr (offsetof AmPw count_only) 2) (+ only 256)))
    (return)))

;; Reserve n bytes, counting an operation if op is 1. Return where to write them, or 0 if nothing is to be stored: the
;; writer is counting, has overflowed or does so now. A counting one keeps measuring, up to the u32 maximum. ops and the
;; flags are one load and one store.
(def- pw-reserve ((w (ptr u32 mut)) (n i64) (op i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (f (ptr u32 mut)))
      (call-leaf p64-32 (+ (+ (ptr-addr w) (offsetof AmPw cap)) (- (offsetof AmPw ops) (offsetof AmPw cap)))
                 (+ (ptr-addr w) (offsetof AmPw cap)) 0 0)
    (let* ((buf i64 (call-leaf rdw (ptr-addr w))) (state i64 (ptr-load-u64 q 0)) (end i64 (+ (ptr-load-u32 f 1) n))
           (ops i64 (bit-and state 4294967295)) (only i64 (bit-and (shr state 32) 255)))
      (if (or (> end (ptr-load-u32 f 0)) (> (* op ops) 65535)
              (and (= only 0) (or (= buf 0) (!= (bit-and (shr state 32) 65535) 0))))
        (progn
          (set! state (bit-or state 0x10000000000))
          (ptr-put-u64! q 0 state)
          (if (= only 0) (return 0))))
      (ptr-put-u32! f 1 (if (> end 4294967295) 4294967295 end))
      (ptr-put-u64! q 0 (if (= ops 4294967295) state (+ state op)))
      (return (if (= only 0) (- (+ buf end) n) 0)))))

(def am_pw_finish ((w (ptr u32)) (flags u32) (view_epoch u32) (frame_seq u32)) -> void
  (if (!= (bit-and (ptr-load-u32 w (+ (shr (offsetof AmPw ops) 2) 1)) 65535) 0) (return))
  (let ((b i64 (call-leaf rdw (ptr-addr w))))
    (call-leaf wr64 b (bit-or 0x150424d41 (shl flags 48)))
    (call-leaf wr64 (+ b 8) (bit-or view_epoch (shl frame_seq 32)))
    (call-leaf wr32 (+ b 16) (ptr-load-u32 w (+ (shr (offsetof AmPw len) 2) 1)))
    (return)))

;; Append an operation of n bytes, 5 to 17 or 21 of them. lo holds its first bytes and hi its last, 4 each below 9
;; bytes and else 8, and mid holds the 8 from offset 8 on where those two do not meet. The stores overlap, but touch
;; nothing after the operation.
(def- pw-op ((w (ptr u32 mut)) (n i64) (lo i64) (hi i64) (mid i64)) -> void
  (let-mv ((q (ptr u64 mut)) (f (ptr u32 mut)))
      (call-leaf p64-32 (+ (+ (ptr-addr w) (offsetof AmPw cap)) (- (offsetof AmPw ops) (offsetof AmPw cap)))
                 (+ (ptr-addr w) (offsetof AmPw cap)) 0 0)
    (let* ((state i64 (ptr-load-u64 q 0)) (end i64 (+ (ptr-load-u32 f 1) n)))
      (if (and (= (bit-and state 0xffffffff0000) 0) (<= end (ptr-load-u32 f 0)))
        (let-mv ((b (ptr u64 mut)) (g (ptr u32 mut))) (call-leaf p64-32 (ptr-addr w) (ptr-addr w) 0 0)
          (let ((buf i64 (if (= (sizeof AmCodecWord) 8) (ptr-load-u64 b 0) (ptr-load-u32 g 0))))
            (if (!= buf 0)
              (progn
                (ptr-put-u32! f 1 (bit-and end 4294967295))
                (ptr-put-u64! q 0 (+ state 1))
                (set! end (+ buf end))
                (if (< n 9)
                  (let-mv ((p (ptr u32 mut)) (r (ptr u32 mut))) (call-leaf p32 (- end n) (- end 4) 0 0)
                    (ptr-put-u32! p 0 (bit-and lo 4294967295))
                    (ptr-put-u32! r 0 (bit-and hi 4294967295))
                    (return)))
                (let-mv ((p (ptr u64 mut)) (r (ptr u64 mut))) (call-leaf p64 (- end n) (- end 8) 0 0)
                  (ptr-put-u64! p 0 lo)
                  (if (> n 16) (ptr-put-u64! p 1 mid))
                  (ptr-put-u64! r 0 hi)
                  (return)))))))))
  (call-leaf pw-reserve w n 1)
  (return))

(def am_pw_create ((w (ptr u32 mut)) (id u32) (kind u32)) -> void
  (if (= (sizeof AmCodecWord) 8)
    (let-mv ((b (ptr u64 mut)) (f (ptr u32 mut))) (call-leaf p64-32 (ptr-addr w) (ptr-addr w) 0 0)
      (let ((at i64 (ptr-load-u32 f (shr (offsetof AmPw len) 2))) (buf i64 (ptr-load-u64 b 0))
            (state i64 (ptr-load-u64 b (shr (offsetof AmPw ops) 3))))
        (if (and (= (bit-and state 0xffffffff0000) 0) (<= (+ at 6) (ptr-load-u32 f (shr (offsetof AmPw cap) 2)))
                 (!= buf 0))
          (let-mv ((p (ptr u32 mut)) (o (ptr u8 mut))) (call-leaf p32-8 (+ (+ buf at) 1) (+ buf at) 0 0)
            (ptr-put-u32! f (shr (offsetof AmPw len) 2) (+ at 6))
            (ptr-put-u64! b (shr (offsetof AmPw ops) 3) (+ state 1))
            (ptr-put-u8! o 0 1)
            (ptr-put-u32! p 0 id)
            (ptr-put-u8! o 5 (bit-and kind 255))
            (return))))))
  (call-leaf pw-op w 6 (bit-or 1 (shl id 8)) (bit-or (shr id 8) (shl kind 24)) 0)
  (return))
(def am_pw_set_root ((w (ptr u32 mut)) (id u32)) -> void
  (call-leaf pw-op w 5 (bit-or 2 (shl id 8)) id 0)
  (return))
(def am_pw_destroy ((w (ptr u32 mut)) (id u32)) -> void
  (if (= (sizeof AmCodecWord) 8)
    (let-mv ((b (ptr u64 mut)) (f (ptr u32 mut))) (call-leaf p64-32 (ptr-addr w) (ptr-addr w) 0 0)
      (let ((at i64 (ptr-load-u32 f (shr (offsetof AmPw len) 2))) (buf i64 (ptr-load-u64 b 0))
            (state i64 (ptr-load-u64 b (shr (offsetof AmPw ops) 3))))
        (if (and (= (bit-and state 0xffffffff0000) 0) (<= (+ at 5) (ptr-load-u32 f (shr (offsetof AmPw cap) 2)))
                 (!= buf 0))
          (let-mv ((p (ptr u32 mut)) (o (ptr u8 mut))) (call-leaf p32-8 (+ (+ buf at) 1) (+ buf at) 0 0)
            (ptr-put-u32! f (shr (offsetof AmPw len) 2) (+ at 5))
            (ptr-put-u64! b (shr (offsetof AmPw ops) 3) (+ state 1))
            (ptr-put-u8! o 0 5)
            (ptr-put-u32! p 0 id)
            (return))))))
  (call-leaf pw-op w 5 (bit-or 5 (shl id 8)) id 0)
  (return))
(def am_pw_remove_child ((w (ptr u32 mut)) (parent u32) (child u32)) -> void
  (if (= (sizeof AmCodecWord) 8)
    (let-mv ((b (ptr u64 mut)) (f (ptr u32 mut))) (call-leaf p64-32 (ptr-addr w) (ptr-addr w) 0 0)
      (let ((at i64 (ptr-load-u32 f (shr (offsetof AmPw len) 2))) (buf i64 (ptr-load-u64 b 0))
            (state i64 (ptr-load-u64 b (shr (offsetof AmPw ops) 3))))
        (if (and (= (bit-and state 0xffffffff0000) 0) (<= (+ at 9) (ptr-load-u32 f (shr (offsetof AmPw cap) 2)))
                 (!= buf 0))
          (let-mv ((p (ptr u32 mut)) (o (ptr u8 mut))) (call-leaf p32-8 (+ (+ buf at) 1) (+ buf at) 0 0)
            (ptr-put-u32! f (shr (offsetof AmPw len) 2) (+ at 9))
            (ptr-put-u64! b (shr (offsetof AmPw ops) 3) (+ state 1))
            (ptr-put-u8! o 0 4)
            (ptr-put-u32! p 0 parent)
            (ptr-put-u32! p 1 child)
            (return))))))
  (let ((ids i64 (bit-or parent (shl child 32))))
    (call-leaf pw-op w 9 (bit-or 4 (shl ids 8)) ids 0)
    (return)))
(def am_pw_move_child ((w (ptr u32 mut)) (parent u32) (child u32) (idx u32)) -> void
  (if (= (sizeof AmCodecWord) 8)
    (let-mv ((b (ptr u64 mut)) (f (ptr u32 mut))) (call-leaf p64-32 (ptr-addr w) (ptr-addr w) 0 0)
      (let ((at i64 (ptr-load-u32 f (shr (offsetof AmPw len) 2))) (buf i64 (ptr-load-u64 b 0))
            (state i64 (ptr-load-u64 b (shr (offsetof AmPw ops) 3))))
        (if (and (= (bit-and state 0xffffffff0000) 0) (<= (+ at 13) (ptr-load-u32 f (shr (offsetof AmPw cap) 2)))
                 (!= buf 0))
          (let-mv ((p (ptr u32 mut)) (o (ptr u8 mut))) (call-leaf p32-8 (+ (+ buf at) 1) (+ buf at) 0 0)
            (ptr-put-u32! f (shr (offsetof AmPw len) 2) (+ at 13))
            (ptr-put-u64! b (shr (offsetof AmPw ops) 3) (+ state 1))
            (ptr-put-u8! o 0 6)
            (ptr-put-u32! p 0 parent)
            (ptr-put-u32! p 1 child)
            (ptr-put-u32! p 2 idx)
            (return))))))
  (call-leaf pw-op w 13 (bit-or 6 (shl (bit-or parent (shl child 32)) 8)) (bit-or child (shl idx 32)) 0)
  (return))
(def am_pw_insert_child ((w (ptr u32 mut)) (parent u32) (child u32) (idx u32)) -> void
  (if (= (sizeof AmCodecWord) 8)
    (let-mv ((b (ptr u64 mut)) (f (ptr u32 mut))) (call-leaf p64-32 (ptr-addr w) (ptr-addr w) 0 0)
      (let ((at i64 (ptr-load-u32 f (shr (offsetof AmPw len) 2))) (buf i64 (ptr-load-u64 b 0))
            (state i64 (ptr-load-u64 b (shr (offsetof AmPw ops) 3))))
        (if (and (= (bit-and state 0xffffffff0000) 0) (<= (+ at 13) (ptr-load-u32 f (shr (offsetof AmPw cap) 2)))
                 (!= buf 0))
          (let-mv ((p (ptr u32 mut)) (o (ptr u8 mut))) (call-leaf p32-8 (+ (+ buf at) 1) (+ buf at) 0 0)
            (ptr-put-u32! f (shr (offsetof AmPw len) 2) (+ at 13))
            (ptr-put-u64! b (shr (offsetof AmPw ops) 3) (+ state 1))
            (ptr-put-u8! o 0 7)
            (ptr-put-u32! p 0 parent)
            (ptr-put-u32! p 1 child)
            (ptr-put-u32! p 2 idx)
            (return))))))
  (call-leaf pw-op w 13 (bit-or 7 (shl (bit-or parent (shl child 32)) 8)) (bit-or child (shl idx 32)) 0)
  (return))
(def am_pw_set_i32 ((w (ptr u32 mut)) (id u32) (prop u32) (v u32)) -> void
  (if (= (sizeof AmCodecWord) 8)
    (let-mv ((b (ptr u64 mut)) (f (ptr u32 mut))) (call-leaf p64-32 (ptr-addr w) (ptr-addr w) 0 0)
      (let ((at i64 (ptr-load-u32 f (shr (offsetof AmPw len) 2))) (buf i64 (ptr-load-u64 b 0))
            (state i64 (ptr-load-u64 b (shr (offsetof AmPw ops) 3))))
        (if (and (= (bit-and state 0xffffffff0000) 0) (<= (+ at 11) (ptr-load-u32 f (shr (offsetof AmPw cap) 2)))
                 (!= buf 0))
          (let-mv ((p (ptr u64 mut)) (r (ptr u32 mut))) (call-leaf p64-32 (+ buf at) (+ (+ buf at) 7) 0 0)
            (ptr-put-u32! f (shr (offsetof AmPw len) 2) (+ at 11))
            (ptr-put-u64! b (shr (offsetof AmPw ops) 3) (+ state 1))
            (ptr-put-u64! p 0 (bit-or 8 (shl (bit-or id (shl (bit-and prop 65535) 32)) 8)))
            (ptr-put-u32! r 0 v)
            (return))))))
  (let ((rest i64 (bit-or (bit-and prop 65535) (shl v 16))))
    (call-leaf pw-op w 11 (bit-or 8 (shl (bit-or id (shl rest 32)) 8)) (bit-or (shr id 16) (shl rest 16)) 0)
    (return)))
(def am_pw_unset ((w (ptr u32 mut)) (id u32) (prop u32)) -> void
  (call-leaf pw-op w 7 (bit-or 10 (shl id 8)) (bit-or (shr id 16) (shl prop 16)) 0)
  (return))
(def am_pw_bind ((w (ptr u32 mut)) (id u32) (ev_kind u32) (handler u32)) -> void
  (if (= (sizeof AmCodecWord) 8)
    (let-mv ((b (ptr u64 mut)) (f (ptr u32 mut))) (call-leaf p64-32 (ptr-addr w) (ptr-addr w) 0 0)
      (let ((at i64 (ptr-load-u32 f (shr (offsetof AmPw len) 2))) (buf i64 (ptr-load-u64 b 0))
            (state i64 (ptr-load-u64 b (shr (offsetof AmPw ops) 3))))
        (if (and (= (bit-and state 0xffffffff0000) 0) (<= (+ at 10) (ptr-load-u32 f (shr (offsetof AmPw cap) 2)))
                 (!= buf 0))
          (let-mv ((p (ptr u64 mut)) (r (ptr u32 mut))) (call-leaf p64-32 (+ buf at) (+ (+ buf at) 6) 0 0)
            (ptr-put-u32! f (shr (offsetof AmPw len) 2) (+ at 10))
            (ptr-put-u64! b (shr (offsetof AmPw ops) 3) (+ state 1))
            (ptr-put-u64! p 0 (bit-or 11 (shl (bit-or id (shl (bit-and ev_kind 255) 32)) 8)))
            (ptr-put-u32! r 0 handler)
            (return))))))
  (let ((rest i64 (bit-or (bit-and ev_kind 255) (shl handler 8))))
    (call-leaf pw-op w 10 (bit-or 11 (shl (bit-or id (shl rest 32)) 8)) (bit-or (shr id 8) (shl rest 24)) 0)
    (return)))
(def am_pw_frame ((w (ptr u32 mut)) (id u32) (x u32) (y u32) (wq u32) (hq u32)) -> void
  (if (= (sizeof AmCodecWord) 8)
    (let-mv ((b (ptr u64 mut)) (f (ptr u32 mut))) (call-leaf p64-32 (ptr-addr w) (ptr-addr w) 0 0)
      (let ((at i64 (ptr-load-u32 f (shr (offsetof AmPw len) 2))) (buf i64 (ptr-load-u64 b 0))
            (state i64 (ptr-load-u64 b (shr (offsetof AmPw ops) 3))))
        (if (and (= (bit-and state 0xffffffff0000) 0) (<= (+ at 21) (ptr-load-u32 f (shr (offsetof AmPw cap) 2)))
                 (!= buf 0))
          (let-mv ((p (ptr u32 mut)) (o (ptr u8 mut))) (call-leaf p32-8 (+ (+ buf at) 1) (+ buf at) 0 0)
            (ptr-put-u32! f (shr (offsetof AmPw len) 2) (+ at 21))
            (ptr-put-u64! b (shr (offsetof AmPw ops) 3) (+ state 1))
            (ptr-put-u8! o 0 12)
            (ptr-put-u32! p 0 id)
            (ptr-put-u32! p 1 x)
            (ptr-put-u32! p 2 y)
            (ptr-put-u32! p 3 wq)
            (ptr-put-u32! p 4 hq)
            (return))))))
  (call-leaf pw-op w 21 (bit-or 12 (shl (bit-or id (shl x 32)) 8)) (bit-or wq (shl hq 32))
    (bit-or (shr x 24) (shl (bit-or y (shl wq 32)) 8)))
  (return))
(def- pw-scroll ((w (ptr u32 mut)) (head i64) (y i64) (jump_seq i64)) -> void
  (call-leaf pw-op w 17 (bit-or head (shl y 40)) (bit-or (shr y 32) (shl jump_seq 32))
             (bit-or (shr y 24) (shl jump_seq 40)))
  (return))
(def am_pw_scroll_to ((w (ptr u32 mut)) (id u32) (target i64) (jump_seq u32)) -> void
  (call-leaf pw-scroll w (bit-or 14 (shl id 8)) target jump_seq)
  (return))
(def am_pw_scroll_restore ((w (ptr u32 mut)) (id u32) (restore i64) (jump_seq u32)) -> void
  (call-leaf pw-scroll w (bit-or 15 (shl id 8)) restore jump_seq)
  (return))

;; Append a record of `head` bytes and a string. It starts with the 8 bytes in lo and ends in the 2 in mid and the length
;; of the string, which is read behind the stores of the others.
(def- pw-text ((w i64) (head i64) (op i64) (lo i64) (mid i64) (s i64) (len i64)) -> void
  (let ((n i64 (bit-and len 65535)))
    (if (= w 0) (return))
    (let-mv ((f (ptr u32 mut)) (z (ptr u32 mut))) (call-leaf p32 w 0 0 0)
      (if (and (!= n 0) (= s 0))
        (progn
          (ptr-put-u32! f (shr (offsetof AmPw count_only) 2)
                        (bit-or (ptr-load-u32 f (shr (offsetof AmPw count_only) 2)) 256))
          (return)))
      (let ((a i64 (call-leaf pw-reserve f (+ head n) op)))
        (if (= a 0) (return))
        (let-mv ((p (ptr u64 mut)) (r (ptr u32 mut))) (call-leaf p64-32 a (- (+ a head) 4) 0 0)
          (ptr-put-u64! p 0 lo)
          (ptr-put-u32! r 0 (bit-or (bit-and mid 65535) (shl n 16))))
        (call-leaf copy (+ a head) s n)
        (return)))))

(def am_pw_present_begin ((w (ptr u32 mut)) (depth u32) (total_title_bytes u32)) -> void
  (let ((a i64 (call-leaf pw-reserve w 2 1)))
    (if (!= a 0)
      (progn
        (call-leaf wr8 a 3)
        (call-leaf wr8 (+ a 1) depth)))
    (return)))

(def am_pw_present_entry ((w (ptr u32 mut)) (screen_id u32) (root_id u32) (pres_kind u32) (title (ptr u8))
                          (title_len u32)) -> void
  (call-leaf pw-text (ptr-addr w) 11 0 (bit-or screen_id (shl root_id 32)) (bit-or (shr root_id 24) (shl pres_kind 8))
             (ptr-addr title) title_len)
  (return))

(def am_pw_set_str ((w (ptr u32 mut)) (id u32) (prop u32) (s (ptr u8)) (len u32)) -> void
  (let ((n i64 (bit-and len 65535)) (lo i64 (bit-or 9 (shl (bit-or id (shl prop 32)) 8))))
    (if (and (= (sizeof AmCodecWord) 8) (not (ptr-null? w)) (not (ptr-null? s)))
      (let-mv ((b (ptr u64 mut)) (f (ptr u32 mut))) (call-leaf p64-32 (ptr-addr w) (ptr-addr w) 0 0)
        (let* ((end i64 (+ (+ (ptr-load-u32 f (shr (offsetof AmPw len) 2)) 9) n)) (buf i64 (ptr-load-u64 b 0))
               (state i64 (ptr-load-u64 b (shr (offsetof AmPw ops) 3))))
          (if (and (= (bit-and state 0xffffffff0000) 0) (<= end (ptr-load-u32 f (shr (offsetof AmPw cap) 2)))
                   (!= buf 0))
            (let-mv ((p (ptr u64 mut)) (r (ptr u16 mut)))
              (call-leaf p64-16 (- (- (+ buf end) n) 9) (- (- (+ buf end) n) 2) 0 0)
              (ptr-put-u32! f (shr (offsetof AmPw len) 2) (bit-and end 4294967295))
              (ptr-put-u64! b (shr (offsetof AmPw ops) 3) (+ state 1))
              (ptr-put-u64! p 0 lo)
              (ptr-put-u16! r 0 n)
              (if (< n 8)
                (let-mv ((d (ptr u8 mut)) (from (ptr u8 mut))) (call-leaf p8 (- (+ buf end) n) (ptr-addr s) 0 0)
                  (let ((i i64 0))
                    (while (< i n)
                      (ptr-put-u8! d i (ptr-load-u8 from i))
                      (set! i (+ i 1))))
                  (return)))
              ;; As in copy: whole words, then the last one, which was loaded first and may overlap them.
              (let-mv ((d (ptr u64 mut)) (from (ptr u64 mut))) (call-leaf p64 (- (+ buf end) n) (ptr-addr s) 0 0)
                (let-mv ((to (ptr u64 mut)) (rest (ptr u64 mut))) (call-leaf p64 (- (+ buf end) 8) (- (+ (ptr-addr s) n) 8) 0 0)
                  (let ((last i64 (ptr-load-u64 rest 0)) (i i64 0) (words i64 (shr (- n 1) 3)))
                    (while (< i words)
                      (ptr-put-u64! d i (ptr-load-u64 from i))
                      (set! i (+ i 1)))
                    (ptr-put-u64! to 0 last))))
              (return))))))
    (call-leaf pw-text (ptr-addr w) 9 1 lo prop (ptr-addr s) n)
    (return)))

(def am_pw_list_window ((w (ptr u32 mut)) (id u32) (list_id u32) (total u32) (first u32) (end u32)
                        (item_h u32) (content_h i64) (origin i64) (restore i64) (scroll_gen u32) (jump_seq u32)) -> void
  (let ((a i64 (call-leaf pw-reserve w 57 1)))
    (if (!= a 0)
      (let-mv ((p (ptr u64 mut)) (b (ptr u64 mut))) (call-leaf p64 (+ a 1) 0 0 0)
        (call-leaf wr8 a 13)
        (ptr-put-u64! p 0 (bit-or id (shl list_id 32)))
        (ptr-put-u64! p 1 (bit-or total (shl first 32)))
        (ptr-put-u64! p 2 (bit-or end (shl item_h 32)))
        (ptr-put-u64! p 3 content_h)
        (ptr-put-u64! p 4 origin)
        (ptr-put-u64! p 5 restore)
        (ptr-put-u64! p 6 (bit-or scroll_gen (shl jump_seq 32)))))
    (return)))

;; Bad flags are reported before they are rejected. An output may overlap the packet, so each field is read behind the store
;; of the one before. Every operation has an opcode and at least one more byte.
(def am_ambp_parse_header ((buf (ptr u32)) (len usize) (flags (ptr u16 mut)) (view_epoch (ptr u32 mut))
                           (frame_seq (ptr u32 mut)) (op_count (ptr u32 mut))) -> i32
  (if (or (ptr-null? flags) (ptr-null? view_epoch) (ptr-null? frame_seq) (ptr-null? op_count)) (return -1))
  (let ((f i64 (call-leaf packet buf len 0x50424d41 20 4194304)))
    (if (< f 0) (return -1))
    (ptr-put-u16! flags 0 f)
    (if (> f 1) (return -1))
    (ptr-put-u32! view_epoch 0 (ptr-load-u32 buf 2))
    (ptr-put-u32! frame_seq 0 (ptr-load-u32 buf 3))
    (let ((n i64 (ptr-load-u32 buf 4)))
      (ptr-put-u32! op_count 0 n)
      (return (if (or (> n 65536) (> (shl n 1) (- len 20))) -1 0)))))

;; SHA-256, FIPS 180-4. Alien-S has no 32-bit rotate, so a word to rotate is doubled: both halves of an i64 hold it.
;; Shifted right by r, the low half is the word rotated by r; shifted by 32 + r, it is the word shifted by r. All other
;; values only need a correct low half, since sums and bitwise operations never carry downwards. Memory holds the words
;; in pairs, the first one in the high half, as bswap64 delivers them.
;;
;; sha-msg and sha-block also run on a buffer in the frame of am_codec_s_digest, where --verify-ir must prove every
;; access. So each offset into work is a constant, or has a mask or an unsigned loop test to bound it.

;; Round constants of section 4.2.2, in pairs.
(const-table sha256-k (array u64 32)
  (0x428a2f9871374491 0xb5c0fbcfe9b5dba5 0x3956c25b59f111f1 0x923f82a4ab1c5ed5
   0xd807aa9812835b01 0x243185be550c7dc3 0x72be5d7480deb1fe 0x9bdc06a7c19bf174
   0xe49b69c1efbe4786 0x0fc19dc6240ca1cc 0x2de92c6f4a7484aa 0x5cb0a9dc76f988da
   0x983e5152a831c66d 0xb00327c8bf597fc7 0xc6e00bf3d5a79147 0x06ca635114292967
   0x27b70a852e1b2138 0x4d2c6dfc53380d13 0x650a7354766a0abb 0x81c2c92e92722c85
   0xa2bfe8a1a81a664b 0xc24b8b70c76c51a3 0xd192e819d6990624 0xf40e3585106aa070
   0x19a4c1161e376c08 0x2748774c34b0bcb5 0x391c0cb34ed8aa4a 0x5b9cca4f682e6ff3
   0x748f82ee78a5636f 0x84c878148cc70208 0x90befffaa4506ceb 0xbef9a3f7c67178f2))

;; The target's pointer width tells Wasm from the native targets.
(struct-layout ShaWord (word usize))

;; Typed pointers to an address, for the message and for a digest.
(def- sha-from ((addr i64)) -> (values (ptr u64) (ptr u8)) (return (values addr addr)))
(def- sha-to ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))

;; Compress the block in the first 64 bytes of work. The schedule fills 256 bytes, and the chaining state follows it.
;; The rounds start at the one for byte `from` of the schedule: 0, or 248 if sha-msg only clears registers.
(def- sha-block ((work (slice u8 mut)) (from i64)) -> i64
  ;; Reading the end of work first proves the bounds of every other access. m is the mask for the verifier. Wasm has no
  ;; such check, and there the mask folds away, so that the offsets share their address checks.
  (let* ((end i64 (load-u64 work 280)) (j i64 0) (m i64 (if (= (sizeof ShaWord) 8) 255 -1))
         ;; The two newest words, doubled.
         (w14 i64 (load-u32 work 60)) (y0 i64 (bit-or w14 (shl w14 32)))
         (w15 i64 (load-u32 work 56)) (y1 i64 (bit-or w15 (shl w15 32))))
    (while (u<= j 184)
      ;; Two more words from the 16 before them, which start at j.
      (let* ((w1 i64 (load-u32 work (bit-and (+ j 0) m))) (x1 i64 (bit-or w1 (shl w1 32)))
             (w2 i64 (load-u32 work (bit-and (+ j 12) m))) (x2 i64 (bit-or w2 (shl w2 32)))
             (s0 i64 (+ (+ (+ (load-u32 work (bit-and (+ j 4) m)) (load-u32 work (bit-and (+ j 32) m)))
                           (shr (bit-xor (shr (bit-xor (shr x1 17) x1) 11) x1) 7))
                        (bit-xor (bit-xor (shr y0 17) (shr y0 19)) (shr y0 42))))
             (s1 i64 (+ (+ (+ w1 (load-u32 work (bit-and (+ j 44) m)))
                           (shr (bit-xor (shr (bit-xor (shr x2 17) x2) 11) x2) 7))
                        (bit-xor (bit-xor (shr y1 17) (shr y1 19)) (shr y1 42))))
             (hi i64 (shl s0 32)) (lo i64 (bit-and s1 4294967295)))
        (put-u64! work (bit-and (+ j 64) m) (bit-or hi lo))
        (set! y0 (bit-or hi (shr hi 32)))
        (set! y1 (bit-or lo (shl lo 32))))
      (set! j (+ j 8))))
  ;; Of the state, only a and e get rotated. Each turn does two rounds. A sum starts with what is known early, because
  ;; the next round waits for e. k + w is added up at once to free a register: if work were spilled to the stack, the
  ;; verifier would lose track of it.
  (let* ((p3 i64 (load-u64 work 280)) (p2 i64 (load-u64 work 272)) (p1 i64 (load-u64 work 264))
         (p0 i64 (load-u64 work 256))
         (a0 i64 (shr p0 32)) (a i64 (bit-or a0 (shl a0 32))) (b i64 p0) (c i64 (shr p1 32)) (d i64 p1)
         (e0 i64 (shr p2 32)) (e i64 (bit-or e0 (shl e0 32))) (f i64 p2) (g i64 (shr p3 32)) (h i64 p3) (i i64 from))
    (while (u< i 256)
      (let* ((k i64 (table-ref sha256-k (shr i 3))) (w i64 (load-u64 work i))
             (h1 i64 (+ (+ h (shr w 32)) (shr k 32))) (kw i64 (+ k w))
             (t1 i64 (+ (+ h1 (bit-xor g (bit-and e (bit-xor f g))))
                        (bit-xor (bit-xor (shr e 6) (shr e 11)) (shr e 25))))
             (e1 i64 (+ d t1)) (e2 i64 (bit-or (bit-and e1 4294967295) (shl e1 32)))
             (a1 i64 (+ (+ t1 (bit-xor (bit-and a b) (bit-and c (bit-xor a b))))
                        (bit-xor (bit-xor (shr a 2) (shr a 13)) (shr a 22))))
             (a2 i64 (bit-or (bit-and a1 4294967295) (shl a1 32)))
             (t2 i64 (+ (+ (+ g kw) (bit-xor f (bit-and e2 (bit-xor e f))))
                        (bit-xor (bit-xor (shr e2 6) (shr e2 11)) (shr e2 25))))
             (e3 i64 (+ c t2)) (e4 i64 (bit-or (bit-and e3 4294967295) (shl e3 32)))
             (a3 i64 (+ (+ t2 (bit-xor (bit-and a2 a) (bit-and b (bit-xor a2 a))))
                        (bit-xor (bit-xor (shr a2 2) (shr a2 13)) (shr a2 22))))
             (a4 i64 (bit-or (bit-and a3 4294967295) (shl a3 32))))
        (set! d b) (set! c a) (set! b a2) (set! a a4)
        (set! h f) (set! g e) (set! f e2) (set! e e4))
      (set! i (+ i 8)))
    ;; Read the old state again. Kept through the rounds, it would be spilled to the stack, where nothing wipes it, and
    ;; for an HMAC it is as good as the key.
    (let* ((q0 i64 (load-u64 work 256)) (q1 i64 (load-u64 work 264)) (q2 i64 (load-u64 work 272))
           (q3 i64 (load-u64 work 280)))
      (put-u64! work 256 (bit-or (shl (+ (shr q0 32) a) 32) (shr (shl (+ q0 b) 32) 32)))
      (put-u64! work 264 (bit-or (shl (+ (shr q1 32) c) 32) (shr (shl (+ q1 d) 32) 32)))
      (put-u64! work 272 (bit-or (shl (+ (shr q2 32) e) 32) (shr (shl (+ q2 f) 32) 32)))
      (put-u64! work 280 (bit-or (shl (+ (shr q3 32) g) 32) (shr (shl (+ q3 h) 32) 32)))))
  (return 0))

;; Hash `total` bytes and leave the digest in the chaining state. The first block is at a and the others follow from
;; `next` on, so that a prefix block can come from another place.
;;
;; A hash leaves its last words in registers, and for a keyed one they are secret. If total is -8, there is no message:
;; the same code runs once more on public values, which replace them in registers and in work. Wasm has no registers.
(def- sha-msg ((work (slice u8 mut)) (a i64) (next i64) (total i64)) -> i64
  (put-u64! work 280 0x1f83d9ab5be0cd19)
  (put-u64! work 272 0x510e527f9b05688c)
  (put-u64! work 264 0x3c6ef372a54ff53a)
  (put-u64! work 256 0x6a09e667bb67ae85)
  (let ((left i64 total))
    ;; 9 bytes follow the message, at least: 0x80 and, at the end of a block, the length in bits.
    (while (>= left -8)
      (let-mv ((q (ptr u64)) (b (ptr u8))) (call-leaf sha-from a)
        (let ((i i64 0))
          (while (u< i 64)
            ;; k bytes of the message remain. Load 8 of them, or the last few from the back, starting with 0x80.
            (let* ((k i64 (- left i)) (x i64 (if (>= k 0) 128 0)))
              (while (and (> k 0) (< k 8))
                (set! k (- k 1))
                (set! x (bit-or (shl x 8) (ptr-load-u8 b (+ i k)))))
              (if (>= k 8) (set! x (ptr-load-u64 q (shr i 3))))
              (put-u64! work (bit-and i 63) (bswap64 x)))
            (set! i (+ i 8)))))
      (if (< left 56) (put-u64! work 56 (shl total 3)))
      (call-leaf sha-block work (if (and (= (sizeof ShaWord) 8) (< total 0)) 248 0))
      (set! left (- left 64))
      (set! a next)
      (set! next (+ next 64))))
  (return 0))

;; Hash a message after an optional prefix of one 64-byte block. work needs 288 bytes, and the caller wipes it if the
;; prefix or the message is secret. With a prefix, no secret stays in registers. Without one, words of the message do.
;; tail is no longer used.
;;
;; Return 0, or -1 if a length is not possible, out or work is too small, or an address that is needed is null. Then
;; nothing was read or written, so the caller must not go on with out. A message of 2^59 bytes has too many bits, and on
;; Wasm it has to end within 4 GiB.
(def am_codec_s_sha256 ((msg_base (ptr u8)) (msg_len i64) (prefix_base (ptr u8)) (prefix_len i64) (out (slice u8 mut))
                        (work (slice u8 mut)) (tail (slice u8 mut))) -> i64
  ;; On Wasm, the negated address in 32 bits is the room up to 4 GiB, or 0 for a null one.
  (if (or (u> msg_len (if (= (sizeof ShaWord) 8) (if (ptr-null? msg_base) 0 0x7ffffffffffffff)
                        (bit-and (- 0 (ptr-addr msg_base)) 4294967295)))
          (slice-null? out) (slice-null? work) (< (len work) 288) (< (len out) 32)
          ;; A null prefix is below 1.
          (u< (ptr-addr prefix_base) (shr prefix_len 6)) (!= (bit-and prefix_len -65) 0))
    (return -1))
  (call-leaf sha-msg work (if (= prefix_len 0) (ptr-addr msg_base) (ptr-addr prefix_base))
             (+ (- (ptr-addr msg_base) prefix_len) 64) (+ msg_len prefix_len))
  ;; In a pair of words, byte i of the digest is byte i ^ 7 of the chaining state, which starts at 256 in work.
  (let ((i i64 0))
    (while (< i 32)
      (put! out i (at-unchecked work (bit-xor i 263)))
      (set! i (+ i 1))))
  (if (and (= (sizeof ShaWord) 8) (!= prefix_len 0)) (call-leaf sha-msg work 0 0 -8))
  (return 0))

;; Return a negative number if n bytes can't be at addr, which may be 0 if n is. On Wasm, also load the last one, which
;; traps if the range is not in memory.
(def- sha-span ((addr i64) (n i64)) -> i64
  (if (= n 0) (return 0))
  (if (u>= (- addr 1) (- (if (= (sizeof ShaWord) 8) 0 4294967296) n)) (return -1))
  (if (= (sizeof ShaWord) 8) (return 0))
  (let-mv ((q (ptr u64)) (b (ptr u8))) (call-leaf sha-from (- (+ addr n) 1)) (return (ptr-load-u8 b 0))))

;; The same for callers in Alien-S, which can't lend a stack buffer to the leaf above: this one has its own. prefix is 0
;; or the address of a 64-byte block. Store the 8-byte words of the digest that fit into out_len bytes at out, and
;; return the first word. If wipe is not 0, no other secret stays in memory or registers.
;;
;; Return -1 if a length is not possible, or if a range would wrap around or start at 0. Then nothing was stored. One
;; digest in 2^64 starts with the same word, so a caller has to check any length that it doesn't know to be good.
;;
;; On Wasm, a range that is not in memory traps, before there is a secret to wipe. The trap does not give the leaf's
;; stack frame back, nor its caller's. So, as after any trap, that instance must not be used again.
;;
;; The parameters are addresses because the Wasm build sets up a frame before it widens pointers.
(def am_codec_s_digest ((msg i64) (n i64) (prefix i64) (out i64) (out_len i64) (wipe i64)) -> i64
  ;; 288 bytes, and 8 more for the verifier, which only sees that a masked offset is below 32.
  (local-buf work 296)
  (slice-sub state work 256 40)
  (if (or (!= (shr (bit-or n out_len) (if (= (sizeof ShaWord) 8) 59 32)) 0)
          (< (call-leaf sha-span out out_len) 0)
          (< (call-leaf sha-span msg n) 0)
          (< (call-leaf sha-span prefix (if (= prefix 0) 0 64)) 0))
    (return -1))
  (if (= prefix 0) (call-leaf sha-msg work msg (+ msg 64) n) (call-leaf sha-msg work prefix msg (+ n 64)))
  (let ((x i64 0) (i i64 24))
    (while (>= i 0)
      (set! x (bswap64 (load-u64 state (bit-and i 31))))
      (if (<= i (- out_len 8))
        (let-mv ((o (ptr u64 mut)) (z i64)) (call-leaf sha-to (+ out i)) (ptr-put-u64! o 0 x)))
      (set! i (- i 8)))
    (if (!= wipe 0)
      (progn
        (if (= (sizeof ShaWord) 8) (call-leaf sha-msg work 0 0 -8))
        (secure-wipe! work)))
    (return x)))

;; The first 8 bytes of a descriptor's digest. Without a digest there is no hash to return, so this divides by 0, which
;; traps. The digest that looks like a refusal is one in 2^64.
(def am_schema_hash ((desc (ptr u8)) (len u32)) -> u64
  (let ((h i64 (call-leaf am_codec_s_digest (ptr-addr desc) len 0 0 0 0)))
    (if (= h -1) (set! h (udiv 1 (+ h 1))))
    (return h)))

;;; AMSD descriptors: a u16 count of named types, those types, then the root type expression. Offsets are relative to
;;; the descriptor and fit 16 bits.

;; A type expression has at most 63 sequence prefixes and one primitive or named reference.
;; Return the next offset or AM_ERR_VERIFY. Every read follows a span check.
(def- sd-expr ((d i64) (n i64) (start i64) (tc i64)) -> i64
  (let ((p i64 start) (end i64 (if (> n (+ start 64)) (+ start 64) n)))
    (while (< p end)
      (let-mv ((b (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf p8 (+ d p) 0 0 0)
        (let ((tag i64 (ptr-load-u8 b 0)))
          (set! p (+ p 1))
          (if (!= (bit-and tag 254) 4)
            (progn
              (if (<= tag 3) (return p))
              (if (and (= tag 8) (>= (- n p) 2)) (if (u< (call-leaf rd16 (+ d p)) tc) (return (+ p 2))))
              (return -22))))))
    (return -22)))

;; The standalone schema-expression ABI has no caller that has already checked the span.
(def am_codec_s_sd_expr ((d (ptr u8)) (n i64) (start i64) (tc i64)) -> i64
  (if (or (ptr-null? d) (u> n 65536) (u>= start n)) (return -22))
  (return (call-leaf sd-expr (ptr-addr d) n start tc)))

;; A wire name is a bounded u16 count and, in strict mode, 1 to 255 bytes of valid UTF-8. Return its end or
;; AM_ERR_VERIFY.
(def- name ((d i64) (n i64) (pos i64) (strict i64)) -> i64
  (if (> (+ pos 2) n) (return -22))
  (let-mv ((h (ptr u16 mut)) (w (ptr u64 mut))) (call-leaf p16-64 (+ d pos) (+ (+ d pos) 2) 0 0)
    (let* ((k i64 (ptr-load-u16 h 0)) (end i64 (+ (+ pos 2) k)))
      (if (> end n) (return -22))
      (if (= strict 0) (return end))
      (if (u> (- k 1) 254) (return -22))
      ;; One load decides a short ASCII name.
      (if (and (= (sizeof AmCodecWord) 8) (<= k 8) (<= (+ pos 10) n))
        (if (= (bit-and (shl (ptr-load-u64 w 0) (- 64 (shl k 3))) 0x8080808080808080) 0) (return end)))
      (return (if (= (call-leaf utf8 (+ (+ d pos) 2) k) 0) -22 end)))))

;; Walk the named types and the root of a descriptor whose count is tc. Store each type's offset unless types is 0.
;; Return the root's offset or AM_ERR_VERIFY.
(def- schema ((d i64) (n i64) (tc i64) (types i64) (strict i64)) -> i64
  (let ((p i64 2) (i i64 0))
    (while (< i tc)
      (if (>= p n) (return -22))
      (if (!= types 0) (call-leaf wr32 (+ types (shl i 2)) p))
      (let ((kind i64 (call-leaf rd8 (+ d p))))
        (set! p (call-leaf name d n (+ p 1) strict))
        (if (or (< p 0) (> (+ p 2) n) (u> (- kind 6) 1)) (return -22))
        (let ((count i64 (call-leaf rd16 (+ d p))))
          (set! p (+ p 2))
          (if (and (!= strict 0) (or (> count 255) (and (= kind 7) (= count 0)))) (return -22))
          (while (> count 0)
            (set! p (call-leaf name d n p strict))
            (if (< p 0) (return -22))
            (let ((fields i64 1))
              (if (= kind 7)
                (progn
                  (if (> (+ p 2) n) (return -22))
                  (set! fields (call-leaf rd16 (+ d p)))
                  (set! p (+ p 2))
                  (if (and (!= strict 0) (> fields 255)) (return -22))))
              (while (> fields 0)
                (set! p (call-leaf sd-expr d n p tc))
                (if (< p 0) (return p))
                (set! fields (- fields 1))))
            (set! count (- count 1)))))
      (set! i (+ i 1)))
    (if (if (!= strict 0) (!= (call-leaf sd-expr d n p tc) n) (>= p n)) (return -22))
    (return p)))

;; The offset after `fields` type expressions of a validated descriptor.
(def- skip-fields ((d i64) (n i64) (p i64) (fields i64)) -> i64
  (let ((q i64 p) (i i64 fields))
    (while (> i 0)
      (set! q (call-leaf sd-expr d n q 65536))
      (set! i (- i 1)))
    (return q)))

;; The offset after a name in a validated descriptor.
(def- skip-name ((d i64) (p i64)) -> i64
  (let-mv ((b (ptr u16 mut)) (z (ptr u16 mut))) (call-leaf p16 (+ d p) 0 0 0) (return (+ (+ p 2) (ptr-load-u16 b 0)))))

;; Find a constructor of the ADT at toff in a validated descriptor by its name of text_len bytes. Return the offset of
;; its first field, its ordinal shifted by 32 and its field count by 40, or -1.
(def- find-ctor ((d i64) (n i64) (toff i64) (text i64) (text_len i64)) -> i64
  (let* ((p i64 (call-leaf skip-name d (+ toff 1))) (count i64 (call-leaf rd16 (+ d p))) (i i64 0))
    (set! p (+ p 2))
    (while (< i count)
      (let* ((at i64 p) (end i64 (call-leaf skip-name d p)) (fields i64 (call-leaf rd16 (+ d end))))
        (set! p (+ end 2))
        (if (and (= (- end at) (+ text_len 2)) (= (call-leaf same (+ (+ d at) 2) text text_len) 1))
          (return (bit-or p (bit-or (shl i 32) (shl fields 40)))))
        (set! p (call-leaf skip-fields d n p fields)))
      (set! i (+ i 1)))
    (return -1)))

;; 1 if two spans of n bytes match.
(def- same ((a i64) (b i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (<= i (- n 8))
      (if (!= (call-leaf rd64 (+ a i)) (call-leaf rd64 (+ b i))) (return 0))
      (set! i (+ i 8)))
    (while (< i n)
      (if (!= (call-leaf rd8 (+ a i)) (call-leaf rd8 (+ b i))) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;;; Runtime records. am_layouts.als has the layouts of AmArena and AmExecCtx for each pointer width.

;; Record the first error of an execution context and return it.
(def- fail ((c i64) (rc i64)) -> i64
  (let ((trap i64 (+ c (offsetof AmExecCtx trap))))
    (if (= (call-leaf rd32 trap) 0) (call-leaf wr32 trap rc))
    (return rc)))

;; Spend work units. Running short spends them all and is AM_ERR_FUEL. The budget is signed and may be any number, so it
;; is compared before anything is taken from it.
(def- charge ((c i64) (units i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z (ptr u64 mut))) (call-leaf p64 (+ c (offsetof AmExecCtx work)) 0 0 0)
    (let ((work i64 (ptr-load-u64 p 0)))
      (ptr-put-u64! p 0 (if (< work units) 0 (- work units)))
      (return (if (< work units) (call-leaf fail c -5) 0)))))

;; Take n bytes, rounded up to 8, from an arena. Return 0 if they do not fit. Its cap and used may be any size_t.
(def- take ((arena i64) (n i64)) -> i64
  (if (= arena 0) (return 0))
  (let-mv ((q (ptr u64 mut)) (w (ptr u32 mut))) (call-leaf p64-32 arena arena 0 0)
    (let ((base i64 (if (= (sizeof AmCodecWord) 8) (ptr-load-u64 q (shr (offsetof AmArena base) 3))
                      (ptr-load-u32 w (shr (offsetof AmArena base) 2))))
          (cap i64 (if (= (sizeof AmCodecWord) 8) (ptr-load-u64 q (shr (offsetof AmArena cap) 3))
                     (ptr-load-u32 w (shr (offsetof AmArena cap) 2))))
          (used i64 (if (= (sizeof AmCodecWord) 8) (ptr-load-u64 q (shr (offsetof AmArena used) 3))
                      (ptr-load-u32 w (shr (offsetof AmArena used) 2))))
          (need i64 (bit-and (+ n 7) -8)))
      (if (or (= base 0) (u> used cap) (u> need (- cap used))) (return 0))
      (if (= (sizeof AmCodecWord) 8) (ptr-put-u64! q (shr (offsetof AmArena used) 3) (+ used need))
        (ptr-put-u32! w (shr (offsetof AmArena used) 2) (bit-and (+ used need) 4294967295)))
      (return (+ base used)))))

;; Spend work units, then allocate a headered object. Return its address and 0, or 0 and the error.
(def- object ((c i64) (units i64) (kind i64) (payload i64)) -> (values i64 i64)
  (if (!= (call-leaf charge c units) 0) (return (values 0 -5)))
  (let-mv ((q (ptr u64 mut)) (w (ptr u32 mut))) (call-leaf p64-32 c c 0 0)
    (let* ((arena i64 (if (= (sizeof AmCodecWord) 8) (ptr-load-u64 q (shr (offsetof AmExecCtx arena) 3))
                        (ptr-load-u32 w (shr (offsetof AmExecCtx arena) 2))))
           (p i64 (call-leaf take arena (+ payload 8))))
      (if (= p 0) (return (values 0 (call-leaf fail c -7))))
      (let-mv ((id (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf p8 (+ arena (offsetof AmArena arena_id)) 0 0 0)
        (let-mv ((h (ptr u64 mut)) (y (ptr u64 mut))) (call-leaf p64 p 0 0 0)
          (ptr-put-u64! h 0 (bit-or (bit-or kind (shl (ptr-load-u8 id 0) 8)) (shl payload 32)))))
      (return (values p 0)))))

;; The constructors below return a value and 0, or 0 and the error.

;; A string of n bytes that are already known to be UTF-8. The last word is stored whole, so its padding is zero.
(def- mk-str ((c i64) (src i64) (n i64)) -> (values i64 i64)
  (let-mv ((p i64) (rc i64)) (call-leaf object c (+ (shr n 4) 1) 2 n)
    (if (!= rc 0) (return (values 0 rc)))
    (let ((words i64 (shr n 3)) (i i64 0) (tail i64 0) (k i64 (bit-and n 7)))
      (let-mv ((d (ptr u64 mut)) (s (ptr u64 mut))) (call-leaf p64 (+ p 8) src 0 0)
        (while (< i words)
          (ptr-put-u64! d i (ptr-load-u64 s i))
          (set! i (+ i 1)))
        (if (> k 0)
          (progn
            (let-mv ((b (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf p8 (+ src (shl words 3)) 0 0 0)
              (while (> k 0)
                (set! k (- k 1))
                (set! tail (bit-or (shl tail 8) (ptr-load-u8 b k)))))
            (ptr-put-u64! d words tail)))))
    (return (values (+ p 2) 0))))

(def- mk-pair ((c i64) (a i64) (b i64)) -> (values i64 i64)
  (let-mv ((p i64) (rc i64)) (call-leaf object c 1 6 16)
    (if (!= rc 0) (return (values 0 rc)))
    (let-mv ((h (ptr u64 mut)) (z (ptr u64 mut))) (call-leaf p64 p 0 0 0)
      (ptr-put-u64! h 1 a)
      (ptr-put-u64! h 2 b))
    (return (values (+ p 6) 0))))

;; A struct of the n values at src, or a vector of them if the struct's type tag is 0.
(def- mk-seq ((c i64) (tag i64) (src i64) (n i64)) -> (values i64 i64)
  (let ((head i64 (if (= tag 0) 0 8)))
    (let-mv ((p i64) (rc i64)) (call-leaf object c (+ n 1) (if (= tag 0) 3 4) (+ (shl n 3) head))
      (if (!= rc 0) (return (values 0 rc)))
      (if (!= tag 0) (call-leaf wr64 (+ p 8) (bit-or tag (shl n 32))))
      (call-leaf copy (+ (+ p 8) head) src (shl n 3))
      (return (values (+ p (if (= tag 0) 3 4)) 0)))))

;; The header of a value if it is a well-formed object of kind tag inside one of the context's arenas, else 0.
(def- resolve ((c i64) (v i64) (tag i64)) -> i64
  (if (!= (bit-and v 7) tag) (return 0))
  (let-mv ((cq (ptr u64 mut)) (cw (ptr u32 mut))) (call-leaf p64-32 c c 0 0)
    (let ((p i64 (- v tag)) (i i64 (udiv (offsetof AmExecCtx spaces) (sizeof AmCodecWord)))
          (end i64 (+ (ptr-load-u32 cw (shr (offsetof AmExecCtx nspaces) 2))
                      (udiv (offsetof AmExecCtx spaces) (sizeof AmCodecWord)))))
      (if (= (sizeof AmCodecWord) 4) (set! p (bit-and p 4294967295)))
      (while (< i end)
        (let ((s i64 (if (= (sizeof AmCodecWord) 8) (ptr-load-u64 cq i) (ptr-load-u32 cw i))))
          (if (!= s 0)
            (let-mv ((sq (ptr u64 mut)) (sw (ptr u32 mut))) (call-leaf p64-32 s s 0 0)
              (let* ((base i64 (if (= (sizeof AmCodecWord) 8) (ptr-load-u64 sq (shr (offsetof AmArena base) 3))
                                 (ptr-load-u32 sw (shr (offsetof AmArena base) 2))))
                     (used i64 (if (= (sizeof AmCodecWord) 8) (ptr-load-u64 sq (shr (offsetof AmArena used) 3))
                                 (ptr-load-u32 sw (shr (offsetof AmArena used) 2))))
                     (off i64 (- p base)))
                (if (and (!= base 0) (u>= used 8) (u<= off (- used 8)))
                  (let-mv ((h (ptr u64 mut)) (hw (ptr u32 mut))) (call-leaf p64-32 p p 0 0)
                    (let* ((x i64 (ptr-load-u64 h 0)) (len i64 (shr x 32)))
                      (if (or (!= (bit-and x 65535)
                                (bit-or tag (shl (bit-and (ptr-load-u32 sw (shr (offsetof AmArena arena_id) 2)) 255) 8)))
                            (u> len (- (- used 8) off))) (return 0))
                      (if (= tag 2) (return p))
                      ;; A payload below 8 bytes has no room for a struct's field count, which may lie behind the arena.
                      (return (if (cond ((= tag 3) (= (bit-and len 7) 0))
                                        ((= tag 6) (= len 16))
                                        (t (and (>= len 8) (= len (+ (shl (ptr-load-u32 hw 3) 3) 8))))) p 0)))))))))
        (set! i (+ i 1)))
      (return 0))))

;; Check a descriptor and return its root's offset or an error. If arena is not 0, take an array for the named types'
;; offsets from it and return that too. A strict walk reports a bad descriptor before a full arena, so it checks the
;; rest without that array.
(def- sd-walk ((arena i64) (d i64) (n i64) (strict i64)) -> (values i64 i64)
  (if (or (= d 0) (u> (- n 3) 65533)) (return (values -22 0)))
  (let ((tc i64 (call-leaf rd16 d)) (types i64 0))
    (if (> tc 28672) (return (values -22 0)))
    (if (!= tc 0)
      (progn
        (set! types (call-leaf take arena (shl tc 2)))
        (if (and (= types 0) (= strict 0)) (return (values -7 0)))))
    (let ((root i64 (call-leaf schema d n tc types strict)))
      (return (values (if (and (>= root 0) (= types 0) (!= tc 0)) -7 root) types)))))

(def am_schema_check ((desc (ptr u8)) (len u32)) -> i32
  (let-mv ((root i64) (types i64)) (call-leaf sd-walk 0 (ptr-addr desc) len 1)
    ;; Without an arena, a good descriptor with named types ends in AM_ERR_OOM.
    (return (if (or (>= root 0) (= root -7)) 0 -22))))

;; Bounded offset-only index walk for already-validated dev slot descriptors.
(def am_sd_index ((ctx (ptr u8 mut)) (desc (ptr u8)) (desc_len u32) (out_types (ptr u32 mut))
                  (out_type_count (ptr u32 mut)))
  -> i32
  (if (or (ptr-null? ctx) (ptr-null? desc) (ptr-null? out_types) (ptr-null? out_type_count)) (return -1))
  (let ((arena i64 (call-leaf rdw (+ (ptr-addr ctx) (offsetof AmExecCtx arena)))))
    (if (= arena 0) (return -1))
    (let-mv ((root i64) (types i64)) (call-leaf sd-walk arena (ptr-addr desc) desc_len 0)
      (if (>= root 0)
        (progn
          (call-leaf wrw (ptr-addr out_types) types)
          (ptr-put-u32! out_type_count 0 (call-leaf rd16 (ptr-addr desc)))))
      (return root))))

;;; State conformance and AMST v1 values. The walkers visit one value at a time. The innermost open container is in
;;; locals: `meta` is the type expression of its next child, the container's mode at bit 16 and the number of children
;;; to come at bit 32, and `kids` the address of that child or a list's remaining tail. The ones around it are in a
;;; fixed stack with one frame of those two words for each of the 64 levels a value may have. The modes are 0 vector, 1
;;; list, 2 constructor and 3 struct, whose children have names before their types.

;; Read and write word `row` of the frame at an offset below 512. The masks keep every access inside the stack.
(def- get ((st (slice u8)) (at i64) (row i64)) -> i64 (return (load-u64 st (bit-and (+ at (shl row 9)) 4088))))
(def- set ((st (slice u8 mut)) (at i64) (row i64) (v i64)) -> i64
  (put-u64! st (bit-and (+ at (shl row 9)) 4088) v)
  (return 0))

;; Store a whole frame.
(def- save ((st (slice u8 mut)) (at i64) (a i64) (b i64) (c i64)) -> i64
  (put-u64! st (bit-and at 504) a)
  (put-u64! st (+ (bit-and at 504) 512) b)
  (put-u64! st (+ (bit-and at 504) 1024) c)
  (return 0))

;; Match a struct value against the named type at toff. Return the meta of its fields, or -1 if they differ. Bit 26 is
;; set until the first field, and until then a constructor's meta has the length of its name at bit 18.
(def- struct-type ((p i64) (d i64) (n i64) (toff i64) (idx i64)) -> i64
  (let-mv ((h (ptr u32 mut)) (k (ptr u8 mut))) (call-leaf p32-8 (+ p 8) (+ d toff) 0 0)
    (let* ((tag i64 (ptr-load-u32 h 0)) (q i64 (call-leaf skip-name d (+ toff 1))) (count i64 (call-leaf rd16 (+ d q)))
           (left i64 (bit-and tag 65535)) (meta i64 0x4030000))
      (set! q (+ q 2))
      (if (!= (ptr-load-u8 k 0) 6)
        (progn
          ;; Skip the constructors before this one.
          (if (>= left count) (return -1))
          (while (>= left 0)
            (let ((at i64 q))
              (set! q (call-leaf skip-name d q))
              (set! count (call-leaf rd16 (+ d q)))
              (set! meta (+ 0x4020000 (shl (- (- q at) 2) 18)))
              (set! q (+ q 2)))
            (if (> left 0) (set! q (call-leaf skip-fields d n q count)))
            (set! left (- left 1)))
          (set! left 0)))
      (return (if (and (= left 0) (= (shr tag 16) (+ idx 1)) (= (ptr-load-u32 h 1) count))
                (bit-or (+ meta q) (shl count 32)) -1)))))

;; 1 if a value is of scalar type `tag`: nil, a boolean, a 59-bit integer or a string.
(def- scalar ((c i64) (v i64) (tag i64)) -> i64
  (if (= tag 3) (return (if (= (call-leaf resolve c v 2) 0) 0 1)))
  (return
    (if (= 0
          (cond
            ((= tag 2) (bit-or (bit-and v 7) (- (sar (shl v 2) 2) v)))
            ((= tag 0) (- v 1))
            (t (bit-and (- v 9) -9))))
      1
      0)))

;; Open a container value of the type at `at`. Return its meta, and where its children start. A meta of -1 is an error.
;; The pairs of a list are not resolved yet, so its count is 1 unless it is empty. `known` is the container's header if
;; the caller has resolved it, else 0.
(def- open ((c i64) (d i64) (n i64) (types i64) (at i64) (v i64) (known i64)) -> (values i64 i64)
  (let ((tag i64 (call-leaf rd8 (+ d at))) (h i64 known) (idx i64 0))
    (if (= tag 4) (return (values (+ (+ at 65537) (if (= v 1) 0 0x100000000)) v)))
    (if (= h 0) (set! h (call-leaf resolve c v (if (= tag 5) 3 4))))
    (if (= h 0) (return (values -1 0)))
    (if (= tag 5) (return (values (+ (+ at 0x4000001) (shl (shr (call-leaf rd32 (+ h 4)) 3) 32)) (+ h 8))))
    (set! idx (call-leaf rd16 (+ (+ d at) 1)))
    (return (values (call-leaf struct-type h d n (call-leaf rd32 (+ types (shl idx 2))) idx) (+ h 16)))))

;; Step to the next field of a struct or constructor: skip the type of the one before it, unless it is the first. Return
;; the offset of the next one's name or type.
(def- field ((d i64) (n i64) (meta i64)) -> i64
  (let ((at i64 (bit-and meta 65535)))
    (return (if (= (bit-and meta 0x4000000) 0) (call-leaf sd-expr d n at 65536) at))))

;; The writers below append to a snapshot at p, before `end`, and return the new p, or 0 if there is no room. What does
;; not fit is not stored at all. A p of 0 passes through.

;; The low n bytes of v, 1 or 2 of them.
(def- put-int ((p i64) (end i64) (v i64) (n i64)) -> i64
  (if (or (= p 0) (> n (- end p))) (return 0))
  (let-mv ((b (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf p8 p 0 0 0)
    (ptr-put-u8! b 0 (bit-and v 255))
    (if (= n 2) (ptr-put-u8! b 1 (bit-and (shr v 8) 255))))
  (return (+ p n)))

;; A tag, then a length or count.
(def- put-count ((p i64) (end i64) (tag i64) (count i64)) -> i64
  (if (<= 5 (- end p))
    (let-mv ((w (ptr u32 mut)) (b (ptr u8 mut))) (call-leaf p32-8 (+ p 1) p 0 0)
      (ptr-put-u8! b 0 (bit-and tag 255))
      (ptr-put-u32! w 0 (bit-and count 4294967295))
      (return (+ p 5))))
  (call-leaf put-int p end tag 1)
  (return 0))

;; The name at an offset of a descriptor of n bytes, with its length. A short one is one load and two stores that may
;; overlap.
(def- put-name ((p i64) (end i64) (d i64) (n i64) (at i64)) -> i64
  (let-mv ((w (ptr u64 mut)) (h (ptr u16 mut))) (call-leaf p64-16 (+ d at) (+ d at) 0 0)
    (let ((k i64 (+ (ptr-load-u16 h 0) 2)))
      (if (or (= p 0) (> k (- end p))) (return 0))
      (if (and (u<= (- k 4) 4) (<= (+ at 8) n))
        (let-mv ((a (ptr u32 mut)) (b (ptr u32 mut))) (call-leaf p32 p (- (+ p k) 4) 0 0)
          (let ((x i64 (ptr-load-u64 w 0)))
            (ptr-put-u32! a 0 (bit-and x 4294967295))
            (ptr-put-u32! b 0 (bit-and (shr x (shl (- k 4) 3)) 4294967295))
            (return (+ p k)))))
      (return (call-leaf copy p (+ d at) k)))))

;; Append a scalar value of type `tag`. Return the new p, or 0 for one of another type or without room.
(def- put-scalar ((c i64) (v i64) (tag i64) (p i64) (end i64)) -> i64
  (if (= tag 2)
    (progn
      (if (or (!= (bit-and v 7) 0) (!= (sar (shl v 2) 2) v) (> 9 (- end p))) (return 0))
      (let-mv ((w (ptr u64 mut)) (b (ptr u8 mut))) (call-leaf p64-8 (+ p 1) p 0 0)
        (ptr-put-u8! b 0 2)
        (ptr-put-u64! w 0 (sar v 3)))
      (return (+ p 9))))
  (if (= tag 3)
    (let ((h i64 (call-leaf resolve c v 2)))
      (if (= h 0) (return 0))
      (let-mv ((o (ptr u32 mut)) (z (ptr u32 mut))) (call-leaf p32 h 0 0 0)
        (let ((k i64 (ptr-load-u32 o 1)))
          (if (<= (+ k 5) (- end p))
            (let-mv ((w (ptr u32 mut)) (b (ptr u8 mut))) (call-leaf p32-8 (+ p 1) p 0 0)
              (ptr-put-u8! b 0 3)
              (ptr-put-u32! w 0 k)
              (return (call-leaf copy (+ p 5) (+ h 8) k))))
          (call-leaf put-count p end 3 k)
          (return 0)))))
  (if (= (call-leaf scalar c v tag) 0) (return 0))
  (return (call-leaf put-int p end (bit-or tag (shl (shr v 4) 8)) (+ tag 1))))

;; Why a value of type `tag` could not be appended. A scalar of another type is a mismatch even when there is no room.
(def- put-error ((c i64) (v i64) (tag i64)) -> i64
  (if (<= tag 3) (if (= (call-leaf scalar c v tag) 0) (return -10)))
  (return -9))

;; The number of pairs in a list, or an error. A list's length precedes it on the wire, so all of it is resolved first.
(def- list-length ((c i64) (list i64)) -> i64
  (let ((cur i64 list) (count i64 0))
    (while (!= cur 1)
      (let ((p i64 (call-leaf resolve c cur 6)))
        (if (= p 0) (return -10))
        (if (>= count 100000) (return -9))
        (set! count (+ count 1))
        (set! cur (call-leaf rd64 (+ p 16)))))
    (return count)))

;; Append what comes before the children of the container at `at`: its tag, a type's names and the number of children.
(def- put-open ((p i64) (end i64) (d i64) (n i64) (types i64) (at i64) (meta i64)) -> i64
  (let ((mode i64 (bit-and (shr meta 16) 3)) (q i64 0))
    (if (<= mode 1) (return (call-leaf put-count p end (- 5 mode) (shr meta 32))))
    (set! q (call-leaf put-name (call-leaf put-int p end (- 9 mode) 1) end d n
              (+ (call-leaf rd32 (+ types (shl (call-leaf rd16 (+ (+ d at) 1)) 2))) 1)))
    ;; A constructor's name comes before its field count and its first field.
    (if (= mode 2) (set! q (call-leaf put-name q end d n (- (- (bit-and meta 65535) 4) (bit-and (shr meta 18) 255)))))
    (return (call-leaf put-int q end (shr meta 32) 2))))

;; Check a value against the type at root. Return its node count or an error.
(def- conform ((c i64) (d i64) (n i64) (types i64) (root i64) (value i64)) -> i64
  (local-buf st 1024)
  (let ((v i64 value) (at i64 root) (sp i64 0) (nodes i64 0) (meta i64 0) (kids i64 0))
    (while (= n n)
      (if (or (>= sp 1024) (>= nodes 100000)) (return -9))
      (set! nodes (+ nodes 1))
      (let ((tag i64 (call-leaf rd8 (+ d at))))
        (if (<= tag 3)
          (if (= (call-leaf scalar c v tag) 0) (return -10))
          (let-mv ((new i64) (next i64)) (call-leaf open c d n types at v 0)
            (if (< new 0) (return -10))
            (put-u64! st (bit-and sp 1008) meta)
            (put-u64! st (+ (bit-and sp 1008) 8) kids)
            (set! sp (+ sp 16))
            (set! meta new)
            (set! kids next))))
      ;; Close finished containers, then step to the next child.
      (while (= (shr meta 32) 0)
        (if (= sp 0) (return nodes))
        (set! sp (- sp 16))
        (set! meta (load-u64 st (bit-and sp 1008)))
        (set! kids (load-u64 st (+ (bit-and sp 1008) 8))))
      (set! meta (- meta 0x100000000))
      (set! at (bit-and meta 65535))
      (if (= (bit-and meta 196608) 65536)
        (progn
          (set! kids (call-leaf resolve c kids 6))
          (if (= kids 0) (return -10))
          (set! v (call-leaf rd64 (+ kids 8)))
          (set! kids (call-leaf rd64 (+ kids 16)))
          (if (!= kids 1) (set! meta (+ meta 0x100000000))))
        (progn
          (set! v (call-leaf rd64 kids))
          (set! kids (+ kids 8))
          (if (!= (bit-and meta 131072) 0)
            (progn
              (set! at (call-leaf field d n meta))
              (if (!= (bit-and meta 65536) 0) (set! at (call-leaf skip-name d at)))
              (set! meta (bit-or (bit-and meta 0xffffffff00030000) at)))))))
    (return -9)))

;; Encode a value of the type at root at dst. Return its node count or an error, and the end of its encoding.
(def- encode ((c i64) (d i64) (n i64) (types i64) (root i64) (value i64) (dst i64) (end i64)) -> (values i64 i64)
  (local-buf st 1024)
  (let ((v i64 value) (at i64 root) (sp i64 0) (nodes i64 0) (meta i64 0) (kids i64 0) (p i64 dst))
    (while (= n n)
      (if (or (>= sp 1024) (>= nodes 100000)) (return (values -9 0)))
      (set! nodes (+ nodes 1))
      (let ((tag i64 (call-leaf rd8 (+ d at))))
        (if (<= tag 3)
          (set! p (call-leaf put-scalar c v tag p end))
          (let-mv ((new i64) (next i64)) (call-leaf open c d n types at v 0)
            (if (< new 0) (return (values -10 0)))
            (put-u64! st (bit-and sp 1008) meta)
            (put-u64! st (+ (bit-and sp 1008) 8) kids)
            (set! sp (+ sp 16))
            (set! meta new)
            (set! kids next)
            (if (= tag 4)
              (let ((left i64 (call-leaf list-length c v)))
                (if (< left 0) (return (values left 0)))
                (set! meta (bit-or (+ at 65537) (shl left 32)))))
            (set! p (call-leaf put-open p end d n types at meta))))
        (if (= p 0) (return (values (call-leaf put-error c v tag) 0))))
      (while (= (shr meta 32) 0)
        (if (= sp 0) (return (values nodes p)))
        (set! sp (- sp 16))
        (set! meta (load-u64 st (bit-and sp 1008)))
        (set! kids (load-u64 st (+ (bit-and sp 1008) 8))))
      (set! meta (- meta 0x100000000))
      (set! at (bit-and meta 65535))
      (if (= (bit-and meta 196608) 65536)
        (progn
          (set! v (call-leaf rd64 (+ kids 2)))
          (set! kids (call-leaf rd64 (+ kids 10))))
        (progn
          (set! v (call-leaf rd64 kids))
          (set! kids (+ kids 8))
          (if (!= (bit-and meta 131072) 0)
            (progn
              (set! at (call-leaf field d n meta))
              (if (!= (bit-and meta 65536) 0)
                (let ((q i64 (call-leaf put-name p end d n at)))
                  (if (= q 0) (return (values -9 0)))
                  (set! at (+ at (- q p)))
                  (set! p q)))
              (set! meta (bit-or (bit-and meta 0xffffffff00030000) at)))))))
    (return (values -9 0))))

;; Check the children of a vector, struct or constructor that come next, up to one that is a container or to `limit` of
;; them. Return the meta for the ones that are left, or an error. A vector's meta keeps bit 26, as all its children have
;; one type.
(def- scalars ((c i64) (d i64) (meta i64) (kids i64) (limit i64)) -> i64
  (let-mv ((b (ptr u8 mut)) (q (ptr u64 mut)))
    (call-leaf p8-64 d kids 0 0)
    (let ((at i64 (bit-and meta 0x400ffff))
          (same i64 (if (= (bit-and meta 131072) 0) 0x4000000 0))
          (i i64 0)
          (n i64 (shr meta 32)))
      (if (> n limit) (set! n limit))
      (while (< i n)
        (let ((a i64 (bit-and at 65535))
              (v i64 (ptr-load-u64 q i)))
          (if (= a at)
            (progn
              (if (> (ptr-load-u8 b a) 3) (break))
              (set! a (+ a 1))))
          (if (!= (bit-and meta 65536) 0)
            (set! a (+ (+ (+ a 2) (ptr-load-u8 b a)) (shl (ptr-load-u8 b (+ a 1)) 8))))
          (let ((tag i64 (ptr-load-u8 b a)))
            (if (> tag 3) (break))
            (if (cond
                  ((= tag 2)
                   (or (!= (bit-and v 7) 0) (!= (sar (shl v 2) 2) v)))
                  ((= tag 3) (= (call-leaf resolve c v 2) 0))
                  ((= tag 0) (!= v 1))
                  (t (!= (bit-and (- v 9) -9) 0)))
              (return -10)))
          (set! at (bit-or a same))
          (set! i (+ i 1))))
      (return (bit-or (- (bit-and meta 0xffffffff00030000) (shl i 32)) at)))))

;; Append the names and values of the children that scalars would check. Return the meta for the ones that are left, or
;; an error, and the new p.
(def- put-scalars ((c i64) (d i64) (n i64) (meta i64) (kids i64) (limit i64) (dst i64) (end i64)) -> (values i64 i64)
  (let-mv ((b (ptr u8 mut)) (q (ptr u64 mut))) (call-leaf p8-64 d kids 0 0)
    (let ((at i64 (bit-and meta 0x400ffff)) (same i64 (if (= (bit-and meta 131072) 0) 0x4000000 0)) (i i64 0)
          (count i64 (shr meta 32)) (p i64 dst))
      (if (> count limit) (set! count limit))
      (while (< i count)
        (let ((a i64 (bit-and at 65535)) (name-at i64 0) (tag i64 0))
          (if (= a at)
            (progn
              (if (> (ptr-load-u8 b a) 3) (break))
              (set! a (+ a 1))))
          (set! name-at a)
          (if (!= (bit-and meta 65536) 0)
            (set! a (+ (+ (+ a 2) (ptr-load-u8 b a)) (shl (ptr-load-u8 b (+ a 1)) 8))))
          (set! tag (ptr-load-u8 b a))
          (if (> tag 3) (break))
          (if (!= a name-at)
            (progn
              (set! p (call-leaf put-name p end d n name-at))
              (if (= p 0) (return (values -9 0)))))
          (set! p (call-leaf put-scalar c (ptr-load-u64 q i) tag p end))
          (if (= p 0) (return (values (call-leaf put-error c (ptr-load-u64 q i) tag) 0)))
          (set! at (bit-or a same))
          (set! i (+ i 1))))
      (return (values (bit-or (- (bit-and meta 0xffffffff00030000) (shl i 32)) at) p)))))

;; Check a value and, unless dst is 0, encode it, on 64-bit targets only. Give up with 1 << 32 if it has more than 8
;; levels or its encoding might not fit, and leave those to the two above. A short stack takes less time to clear, and
;; scalars have loops of their own. After the stack come 4 entries that remember structs by type, constructor and field
;; count: that word, the meta, where the text before the fields was written, and the offset of the reference in the
;; descriptor with the length of that text above it. A struct found there needs no lookup, and its text is copied.
(def- walk-8 ((c i64) (d i64) (n i64) (types i64) (root i64) (value i64) (dst i64) (end i64)) -> (values i64 i64)
  (local-buf st 256)
  (let ((v i64 value) (at i64 root) (sp i64 0) (nodes i64 0) (meta i64 0) (kids i64 0) (p i64 dst))
    (while (= n n)
      (if (>= nodes 100000) (return (values -9 0)))
      (set! nodes (+ nodes 1))
      (let ((tag i64 (call-leaf rd8 (+ d at))) (h i64 0))
        (if (<= tag 3)
          (if (!= p 0)
            (progn
              (set! p (call-leaf put-scalar c v tag p end))
              (if (= p 0) (return (values (call-leaf put-error c v tag) 0))))
            (if (= (call-leaf scalar c v tag) 0) (return (values -10 0))))
          (progn
            (if (>= sp 128) (return (values 0x100000000 0)))
            (put-u64! st (bit-and sp 112) meta)
            (put-u64! st (+ (bit-and sp 112) 8) kids)
            (set! sp (+ sp 16))
            (let ((w i64 0) (e i64 0))
              (if (= tag 8)
                (progn
                  (set! h (call-leaf resolve c v 4))
                  (if (= h 0) (return (values -10 0)))
                  (set! w (call-leaf rd64 (+ h 8)))
                  (set! e (shl (bit-and (bit-xor w (shr w 16)) 3) 5))))
              (if (and (!= h 0) (= (load-u64 st (+ (bit-and e 96) 128)) w)
                       (= (bit-and (load-u64 st (+ (bit-and e 96) 152)) 65535) at))
                (progn
                  (set! meta (load-u64 st (+ (bit-and e 96) 136)))
                  (set! kids (+ h 16))
                  (if (!= p 0)
                    (let ((size i64 (shr (load-u64 st (+ (bit-and e 96) 152)) 16)))
                      (if (> size (- end p)) (return (values 0x100000000 0)))
                      (set! p (call-leaf copy p (load-u64 st (+ (bit-and e 96) 144)) size)))))
                (let-mv ((new i64) (next i64)) (call-leaf open c d n types at v h)
                  (if (< new 0) (return (values -10 0)))
                  (set! meta new)
                  (set! kids next)
                  (if (!= p 0)
                    (progn
                      (if (= tag 4)
                        (let ((left i64 (call-leaf list-length c v)))
                          (if (< left 0) (return (values left 0)))
                          (set! meta (bit-or (+ at 65537) (shl left 32)))))
                      (set! next (call-leaf put-open p end d n types at meta))
                      (if (= next 0) (return (values -9 0)))))
                  (if (= tag 8)
                    (progn
                      (put-u64! st (+ (bit-and e 96) 128) w)
                      (put-u64! st (+ (bit-and e 96) 136) new)
                      (put-u64! st (+ (bit-and e 96) 144) p)
                      (put-u64! st (+ (bit-and e 96) 152) (bit-or at (shl (- next p) 16)))))
                  (if (!= p 0) (set! p next))))))))
      (while (= n n)
        (if (and (!= (bit-and meta 196608) 65536) (!= (shr meta 32) 0))
          (let ((rest i64 0) (done i64 0))
            (if (= p 0) (set! rest (call-leaf scalars c d meta kids (- 100000 nodes)))
              (let-mv ((left i64) (q i64)) (call-leaf put-scalars c d n meta kids (- 100000 nodes) p end)
                (set! rest left)
                (set! p q)))
            (if (< rest 0) (return (values rest 0)))
            (set! done (- (shr meta 32) (shr rest 32)))
            (set! nodes (+ nodes done))
            (set! kids (+ kids (shl done 3)))
            (set! meta rest)))
        (if (!= (shr meta 32) 0) (break))
        (if (= sp 0) (return (values nodes p)))
        (set! sp (- sp 16))
        (set! meta (load-u64 st (bit-and sp 112)))
        (set! kids (load-u64 st (+ (bit-and sp 112) 8))))
      (if (= (bit-and meta 196608) 65536)
        (let ((h i64 (if (= p 0) (call-leaf resolve c kids 6) (- kids 6))))
          (if (= h 0) (return (values -10 0)))
          (set! v (call-leaf rd64 (+ h 8)))
          (set! kids (call-leaf rd64 (+ h 16)))
          (if (or (!= p 0) (= kids 1)) (set! meta (- meta 0x100000000))))
        (progn
          (set! v (call-leaf rd64 kids))
          (set! kids (+ kids 8))
          (set! meta (- meta 0x100000000))
          (if (!= (bit-and meta 131072) 0)
            (progn
              (set! at (call-leaf field d n meta))
              (if (!= (bit-and meta 65536) 0)
                (if (= p 0) (set! at (call-leaf skip-name d at))
                  (let ((q i64 (call-leaf put-name p end d n at)))
                    (if (= q 0) (return (values -9 0)))
                    (set! at (+ at (- q p)))
                    (set! p q))))
              (set! meta (bit-or (bit-and meta 0xffffffff00030000) at))))))
      (set! at (bit-and meta 65535)))
    (return (values -9 0))))

(def- encode-any ((c i64) (d i64) (n i64) (types i64) (root i64) (value i64) (dst i64) (end i64)) -> (values i64 i64)
  (if (= (sizeof AmCodecWord) 8)
    (let-mv ((rc i64) (p i64)) (call-leaf walk-8 c d n types root value dst end)
      (if (!= rc 0x100000000) (return (values rc p)))))
  (let-mv ((rc i64) (p i64)) (call-leaf encode c d n types root value dst end) (return (values rc p))))

(def am_state_conforms ((ctx (ptr u8 mut)) (v u64) (desc (ptr u8)) (desc_len u32)) -> i32
  (if (ptr-null? ctx) (return -1))
  (let* ((c i64 (ptr-addr ctx)) (arena i64 (call-leaf rdw (+ c (offsetof AmExecCtx arena))))
         (at i64 (+ arena (offsetof AmArena used))))
    (if (= arena 0) (return -1))
    (let ((mark i64 (call-leaf rdw at)))
      (let-mv ((root i64) (types i64)) (call-leaf sd-walk arena (ptr-addr desc) desc_len 1)
        (let ((rc i64 root))
          (if (>= root 0)
            (progn
              (set! rc 0x100000000)
              (if (= (sizeof AmCodecWord) 8)
                (let-mv ((nodes i64) (p i64)) (call-leaf walk-8 c (ptr-addr desc) desc_len types root v 0 0)
                  (set! rc nodes)))
              (if (= rc 0x100000000) (set! rc (call-leaf conform c (ptr-addr desc) desc_len types root v)))
              (if (> rc 0) (set! rc (call-leaf charge c rc)))))
          (call-leaf wrw at mark)
          (return rc))))))

(def am_amst_encode ((ctx (ptr u8 mut)) (state u64) (desc (ptr u8)) (desc_len u32) (out (ptr u8 mut)) (cap u32)
                     (out_len (ptr u32 mut))) -> i32
  (if (or (ptr-null? ctx) (ptr-null? out) (ptr-null? out_len)) (return -1))
  (let* ((c i64 (ptr-addr ctx)) (arena i64 (call-leaf rdw (+ c (offsetof AmExecCtx arena))))
         (at i64 (+ arena (offsetof AmArena used)))
         (room i64 (if (> cap 4194304) 4194304 cap)) (o i64 (ptr-addr out)))
    (if (= arena 0) (return -1))
    (let ((mark i64 (call-leaf rdw at)))
      (let-mv ((root i64) (types i64)) (call-leaf sd-walk arena (ptr-addr desc) desc_len 1)
        (let ((rc i64 root))
          (if (>= root 0)
            (cond
              ((< room (+ desc_len 20)) (set! rc -9))
              ;; The values are written while the descriptor is still read, so the two may not overlap.
              ((or (u< (- (ptr-addr desc) o) room) (u< (- o (ptr-addr desc)) desc_len)) (set! rc -1))
              (t
                (call-leaf wr64 o 0x154534d41)
                (call-leaf wr32 (+ o 16) desc_len)
                (if (= (call-leaf am_codec_s_digest (ptr-addr desc) desc_len 0 (+ o 8) 8 0) -1)
                  (progn (call-leaf wrw at mark) (return -1)))
                (call-leaf copy (+ o 20) (ptr-addr desc) desc_len)
                (let-mv ((nodes i64) (p i64))
                    (call-leaf encode-any c (ptr-addr desc) desc_len types root state (+ (+ o 20) desc_len) (+ o room))
                  (set! rc nodes)
                  (if (> rc 0)
                    (progn
                      (set! rc (call-leaf charge c rc))
                      (if (= rc 0) (ptr-put-u32! out_len 0 (- p o)))))))))
          (call-leaf wrw at mark)
          (return rc))))))

;; Check a snapshot's header and descriptor. If arena is not 0, take the descriptor's type offsets from there. Return
;; the root's offset, -7 if only the arena was too small, or -1, then those offsets. If slot is not 0, the claimed hash goes
;; there once the fixed header is good. The slot may overlap the packet, so all other reads follow, also that of the hash.
(def- amst-open ((b (ptr u32)) (len i64) (arena i64) (slot i64)) -> (values i64 i64)
  (if (!= (call-leaf packet b len 0x54534d41 20 4194304) 0) (return (values -1 0)))
  (let ((hash i64 (+ (ptr-addr b) 8)) (n i64 0))
    (if (!= slot 0)
      (progn
        (call-leaf wr64 slot (call-leaf rd64 hash))
        (set! hash slot)))
    (set! n (ptr-load-u32 b 4))
    (if (> n (- len 20)) (return (values -1 0)))
    (let-mv ((root i64) (types i64)) (call-leaf sd-walk arena (+ (ptr-addr b) 20) n 1)
      (let ((h i64 (call-leaf am_codec_s_digest (+ (ptr-addr b) 20) n 0 0 0 0)))
        ;; -1 is a refusal, which a snapshot must not be able to claim as its hash.
        (if (or (and (< root 0) (!= root -7)) (= h -1) (!= h (call-leaf rd64 hash)))
          (return (values -1 0))))
      (return (values root types)))))

;; The claimed hash is published once the fixed header is good, and the rest after the descriptor is.
(def am_amst_header ((buf (ptr u32)) (len u32) (schema_hash (ptr u64 mut)) (desc (ptr u32 mut)) (desc_len (ptr u32 mut))
                     (values_off (ptr u32 mut))) -> i32
  (if (or (ptr-null? schema_hash) (ptr-null? desc) (ptr-null? desc_len) (ptr-null? values_off)) (return -1))
  (let-mv ((root i64) (types i64)) (call-leaf amst-open buf len 0 (ptr-addr schema_hash))
    (if (= root -1) (return -1))
    (let ((n i64 (ptr-load-u32 buf 4)))
      (call-leaf wrw (ptr-addr desc) (+ (ptr-addr buf) 20))
      (ptr-put-u32! desc_len 0 n)
      (ptr-put-u32! values_off 0 (+ n 20)))
    (return 0)))

;; The bytes between a value's tag and its contents, by tag: 1 for BOOL, 8 for I59 and 4 for a length or count.
(def- prefix-len ((tag i64)) -> i64 (return (bit-and (shr 0x444810 (shl tag 2)) 15)))

;; Read a value's tag and prefix. `want` is a schema tag, or -1 to accept any. Return the wire tag, or an error, and
;; the boolean, integer, byte length or child count. In a decode against a schema a wrong tag or short prefix is a
;; mismatch, whereas a malformed payload is not.
(def- value ((s i64) (n i64) (pos i64) (want i64)) -> (values i64 i64)
  (if (>= pos n) (return (values -1 0)))
  (let* ((tag i64 (call-leaf rd8 (+ s pos))) (p i64 (+ pos 1)) (x i64 0)
         (need i64 (bit-and (shr 0x444810 (shl (bit-and tag 15) 2)) 15))
         (mismatch i64 (if (< want 0) -1 -10)))
    (if (> tag 7) (return (values mismatch 0)))
    (if (and (>= want 0) (!= tag want) (not (and (= want 8) (>= tag 6)))) (return (values -10 0)))
    (if (> need (- n p)) (return (values mismatch 0)))
    (cond
      ((= need 1)
       (set! x (call-leaf rd8 (+ s p)))
       (if (> x 1) (return (values -1 0))))
      ((= need 8)
       (set! x (call-leaf rd64 (+ s p)))
       (if (!= (sar (shl x 5) 5) x) (return (values -1 0))))
      ((= need 4)
       (set! x (call-leaf rd32 (+ s p)))
       (if (and (!= tag 3) (> x 100000)) (return (values -9 0)))
       (if (> x (- (- n p) 4)) (return (values -1 0)))
       (if (and (= tag 3) (= (call-leaf utf8 (+ (+ s p) 4) x) 0)) (return (values -24 0)))))
    (return (values tag x))))

;; The end of the name at p in the snapshot if it is the one at an offset of the descriptor. A name that matches needs
;; no check of its own. Otherwise return AM_ERR_INVALID for a malformed name and AM_ERR_SCHEMA_MISMATCH for another one.
(def- match-name ((s i64) (n i64) (p i64) (d i64) (dn i64) (off i64)) -> i64
  (let* ((k i64 (+ (call-leaf rd16 (+ d off)) 2)) (end i64 (+ p k)))
    (if (and (<= k 8) (<= (+ p 8) n) (<= (+ off 8) dn))
      ;; A short name is one load on each side, less the bytes after it.
      (let-mv ((a (ptr u64 mut)) (b (ptr u64 mut))) (call-leaf p64 (+ s p) (+ d off) 0 0)
        (if (= (shl (bit-xor (ptr-load-u64 a 0) (ptr-load-u64 b 0)) (- 64 (shl k 3))) 0) (return end)))
      (if (<= end n)
        (if (= (call-leaf same (+ s p) (+ d off) k) 1) (return end))))
    (return (if (< (call-leaf name s n p 1) 0) -1 -10))))

;; Open a wire STRUCT or ADT against the reference at `at`. Return the meta of its fields, their count shifted by 18,
;; and the position of the first, or an error in place of that.
(def- open-wire ((s i64) (n i64) (start i64) (d i64) (dn i64) (types i64) (tc i64) (at i64) (tag i64))
  -> (values i64 i64)
  (let* ((idx i64 (call-leaf rd16 (+ (+ d at) 1))) (toff i64 (call-leaf rd32 (+ types (shl idx 2)))) (word i64 0)
         (pos i64 0))
    (if (!= tag (call-leaf rd8 (+ d toff))) (return (values 0 -10)))
    (set! pos (call-leaf match-name s n start d dn (+ toff 1)))
    (if (< pos 0) (return (values 0 pos)))
    (if (= tag 6)
      (let ((q i64 (call-leaf skip-name d (+ toff 1))))
        (set! word (bit-or (+ q 196610) (shl (call-leaf rd16 (+ d q)) 18))))
      (let ((end i64 (call-leaf name s n pos 1)) (f i64 0))
        (if (< end 0) (return (values 0 -1)))
        (set! f (call-leaf find-ctor d dn toff (+ (+ s pos) 2) (- (- end pos) 2)))
        (if (< f 0) (return (values 0 -10)))
        (set! pos end)
        (set! word (bit-or (bit-or (+ (bit-and f 65535) 131072) (bit-and f 0xff00000000)) (shl (shr f 40) 18)))))
    (if (or (< (- n pos) 2) (!= (call-leaf rd16 (+ s pos)) (bit-and (shr word 18) 255))) (return (values 0 -10)))
    (return (values (bit-or word (shl (+ idx 1) 48)) (+ pos 2)))))

;; Build the value of a container from its children. Return it and 0, or 0 and an error. Only a struct's meta has a tag.
(def- finish ((c i64) (meta i64) (from i64) (count i64)) -> (values i64 i64)
  (if (!= (bit-and meta 196608) 65536)
    (let-mv ((v i64) (rc i64)) (call-leaf mk-seq c (shr meta 32) from count) (return (values v rc))))
  (let ((i i64 count) (v i64 1))
    (while (> i 0)
      (set! i (- i 1))
      (let-mv ((pair i64) (rc i64)) (call-leaf mk-pair c (call-leaf rd64 (+ from (shl i 3))) v)
        (if (!= rc 0) (return (values 0 rc)))
        (set! v pair)))
    (return (values v 0))))

;; Decode the values from pos on against the type at root. Besides meta and kids, the innermost container has the number
;; of its children and of those done. meta holds a struct's type tag above the mode.
;; A failed constructor leaves nil in its slot, except a list's, as only the last of its pairs is stored.
(def- decode ((c i64) (s i64) (n i64) (start i64) (d i64) (dn i64) (types i64) (root i64) (out i64)) -> i64
  (local-buf st 1536)
  (let ((at i64 root) (sp i64 0) (nodes i64 0) (pos i64 start) (dst i64 out) (v i64 0) (rc i64 0)
        (tc i64 (call-leaf rd16 d))
        (meta i64 0) (kids i64 0) (i i64 0) (total i64 0) (new i64 0) (left i64 0))
    (while (= n n)
      (if (or (>= sp 512) (>= nodes 100000)) (return -9))
      (set! nodes (+ nodes 1))
      (set! new 0)
      (let-mv ((tag i64) (x i64)) (call-leaf value s n pos (call-leaf rd8 (+ d at)))
        (if (< tag 0) (return tag))
        (set! pos (+ (+ pos 1) (bit-and (shr 0x444810 (shl tag 2)) 15)))
        (set! left x)
        (cond
          ((= tag 2) (set! v (shl x 3)))
          ((<= tag 1) (set! v (if (= tag 0) 1 (+ 9 (shl x 3)))))
          ((= tag 3)
           (let-mv ((text i64) (err i64)) (call-leaf mk-str c (+ s pos) x)
             (set! v (if (= err 0) text 1))
             (set! rc err))
           (set! pos (+ pos x)))
          ((<= tag 5) (set! new (bit-or (+ at 1) (shl (- 5 tag) 16))))
          (t
           (let-mv ((word i64) (next i64)) (call-leaf open-wire s n pos d dn types tc at tag)
             (if (< next 0) (return next))
             (set! pos next)
             (set! left (bit-and (shr word 18) 255))
             (set! new (bit-and word 0xffffffff0003ffff))))))
      (if (!= new 0)
        (progn
          (call-leaf save st sp meta kids (bit-or i (shl total 32)))
          ;; Room for the children, raw. A container without any needs none, so even a broken arena is no error.
          (set! kids (call-leaf take (call-leaf rdw (+ c (offsetof AmExecCtx arena))) (shl left 3)))
          (if (and (= kids 0) (!= left 0)) (return -7))
          (set! sp (+ sp 8))
          (set! meta new)
          (set! i 0)
          (set! total left))
        (progn
          (let-mv ((o (ptr u64 mut)) (z (ptr u64 mut))) (call-leaf p64 dst 0 0 0) (ptr-put-u64! o 0 v))
          (if (!= rc 0) (return rc))
          (if (= sp 0) (return (if (= pos n) 0 -1)))
          (set! i (+ i 1))))
      ;; Find the next child, finishing the containers that have them all.
      (while (>= i total)
        (let-mv ((done i64) (err i64)) (call-leaf finish c meta kids total)
          (if (and (!= err 0) (= (bit-and meta 196608) 65536)) (return err))
          (set! sp (- sp 8))
          (set! meta (call-leaf get st sp 0))
          (set! kids (call-leaf get st sp 1))
          (set! i (call-leaf get st sp 2))
          (set! total (shr i 32))
          (set! i (bit-and i 4294967295))
          (set! dst (if (= sp 0) out (+ kids (shl i 3))))
          (call-leaf wr64 dst (if (= err 0) done 1))
          (if (!= err 0) (return err))
          (if (= sp 0) (return (if (= pos n) 0 -1)))
          (set! i (+ i 1))))
      (set! at (bit-and meta 65535))
      (set! dst (+ kids (shl i 3)))
      (if (!= (bit-and meta 131072) 0)
        (progn
          (if (!= (bit-and meta 65536) 0)
            (progn
              (set! pos (call-leaf match-name s n pos d dn at))
              (if (< pos 0) (return pos))
              (set! at (call-leaf skip-name d at))))
          (set! meta (bit-or (bit-and meta -65536) (call-leaf sd-expr d dn at tc))))))
    (return -9)))

;; The embedded descriptor must equal desc, so one walk checks it and indexes its types. A failure before the values
;; gives back the array it took.
(def am_amst_decode_direct ((ctx (ptr u8 mut)) (buf (ptr u32)) (len u32) (desc (ptr u8)) (desc_len u32)
                            (out (ptr u64 mut))) -> i32
  (if (or (ptr-null? ctx) (ptr-null? desc) (ptr-null? out)) (return -1))
  (let* ((c i64 (ptr-addr ctx)) (arena i64 (call-leaf rdw (+ c (offsetof AmExecCtx arena)))))
    (if (= arena 0) (return -1))
    (let* ((at i64 (+ arena (offsetof AmArena used))) (mark i64 (call-leaf rdw at)))
      (let-mv ((root i64) (types i64)) (call-leaf amst-open buf len arena 0)
        (let ((rc i64 root))
          (if (!= root -1)
            (if (or (!= (ptr-load-u32 buf 4) desc_len)
                    (= (call-leaf same (+ (ptr-addr buf) 20) (ptr-addr desc) desc_len) 0))
              (set! rc -10)))
          (if (< rc 0)
            (progn
              (call-leaf wrw at mark)
              (return rc)))
          (return (call-leaf decode c (ptr-addr buf) len (+ desc_len 20) (ptr-addr desc) desc_len types root
                             (ptr-addr out))))))))

;; A generic AmstVal of n fields. Only the first n of x, y and z are stored.
(def- mk-amst ((c i64) (ctor i64) (n i64) (x i64) (y i64) (z i64)) -> (values i64 i64)
  (let-mv ((p i64) (rc i64)) (call-leaf object c (+ n 1) 4 (+ (shl n 3) 8))
    (if (!= rc 0) (return (values 0 rc)))
    (call-leaf wr64 (+ p 8) (bit-or (+ 0x7f000000 ctor) (shl n 32)))
    (if (> n 0) (call-leaf wr64 (+ p 16) x))
    (if (> n 1) (call-leaf wr64 (+ p 24) y))
    (if (> n 2) (call-leaf wr64 (+ p 32) z))
    (return (values (+ p 4) 0))))

;; Make a string of the name at pos. Return it and the end of the name, or 0 and an error.
(def- name-str ((c i64) (s i64) (n i64) (pos i64)) -> (values i64 i64)
  (let ((end i64 (call-leaf name s n pos 1)))
    (if (< end 0) (return (values 0 -1)))
    (let-mv ((text i64) (rc i64)) (call-leaf mk-str c (+ (+ s pos) 2) (- (- end pos) 2))
      (return (values text (if (= rc 0) end rc))))))

;; Decode the values from pos on into generic AmstVal structs. Frames hold the wire tag, the address of the child
;; values, the count done with the total above it, a struct's type name, a constructor's name and a field's name. The
;; next value to build has constructor `ctor` and `fields` fields, x, y and z, or -1 of them after opening a container.
(def- decode-any ((c i64) (s i64) (n i64) (start i64) (out i64)) -> i64
  (local-buf st 3072)
  (let ((sp i64 0)
        (nodes i64 0)
        (pos i64 start)
        (ctor i64 0)
        (fields i64 0)
        (x i64 0)
        (y i64 0)
        (z i64 0))
    (while (= n n)
      (if (or (>= sp 512) (>= nodes 100000)) (return -9))
      (set! nodes (+ nodes 1))
      (let-mv ((tag i64) (payload i64)) (call-leaf value s n pos -1)
        (if (< tag 0) (return tag))
        (set! pos (+ (+ pos 1) (call-leaf prefix-len tag)))
        (if (<= tag 3)
          (progn
            (set! ctor tag)
            (set! fields (if (= tag 0) 0 1))
            (set! x (if (= tag 1) (+ 9 (shl payload 3)) (shl payload 3)))
            (if (= tag 3)
              (let-mv ((text i64) (err i64)) (call-leaf mk-str c (+ s pos) payload)
                (if (!= err 0) (return err))
                (set! pos (+ pos payload))
                (set! x text))))
          (let ((left i64 payload))
            (if (>= tag 6)
              (let ((slot i64 (+ sp 1536)) (last i64 (+ sp (if (= tag 7) 2048 1536))))
                (while (<= slot last)
                  (let-mv ((text i64) (end i64)) (call-leaf name-str c s n pos)
                    (if (< end 0) (return end))
                    (call-leaf set st slot 0 text)
                    (set! pos end))
                  (set! slot (+ slot 512)))
                (if (< (- n pos) 2) (return -1))
                (set! left (call-leaf rd16 (+ s pos)))
                (set! pos (+ pos 2))
                (if (> left 255) (return -1))))
            (let ((kids i64 (call-leaf take (call-leaf rdw (+ c (offsetof AmExecCtx arena))) (shl left 3))))
              (if (and (= kids 0) (!= left 0)) (return -7))
              (call-leaf set st sp 0 tag) (call-leaf set st sp 1 kids) (call-leaf set st sp 2 (shl left 32))
              (set! sp (+ sp 8))
              (set! fields -1)))))
      ;; Build and store a finished value, then find the next child, finishing containers that have them all.
      (while (= n n)
        (if (>= fields 0)
          (let-mv ((made i64) (err i64)) (call-leaf mk-amst c ctor fields x y z)
            (if (= sp 0)
              (progn
                (call-leaf wr64 out (if (= err 0) made 1))
                (return
                  (cond
                    ((!= err 0) err)
                    ((= pos n) 0)
                    (t -1)))))
            (if (!= err 0) (return err))
            (let* ((f i64 (- sp 8)) (count i64 (call-leaf get st f 2)))
              (if (= (call-leaf get st f 0) 6)
                (let-mv ((pair i64) (err2 i64)) (call-leaf mk-pair c (call-leaf get st f 5) made)
                  (if (!= err2 0) (return err2))
                  (set! made pair)))
              (call-leaf wr64 (+ (call-leaf get st f 1) (shl (bit-and count 4294967295) 3)) made)
              (call-leaf set st f 2 (+ count 1)))))
        (let* ((f i64 (- sp 8)) (tag i64 (call-leaf get st f 0)) (count i64 (call-leaf get st f 2))
               (total i64 (shr count 32)))
          (if (< (bit-and count 4294967295) total)
            (progn
              (if (= tag 6)
                (let-mv ((text i64) (end i64)) (call-leaf name-str c s n pos)
                  (if (< end 0) (return end))
                  (call-leaf set st f 5 text)
                  (set! pos end)))
              (break)))
          (set! sp f)
          (let-mv ((vec i64) (err i64)) (call-leaf mk-seq c 0 (call-leaf get st f 1) total)
            (if (!= err 0) (return err))
            ;; The vector is the last field, after the names of a struct or constructor.
            (set! ctor tag)
            (set! fields (if (<= tag 5) 1 (- tag 4)))
            (set! x (if (<= tag 5) vec (call-leaf get st f 3)))
            (set! y (if (= tag 6) vec (call-leaf get st f 4)))
            (set! z vec)))))
    (return -9)))

(def am_amst_decode_amstval ((ctx (ptr u8 mut)) (buf (ptr u32)) (len u32) (out (ptr u64 mut))) -> i32
  (if (or (ptr-null? ctx) (ptr-null? out)) (return -1))
  (if (= (call-leaf rdw (+ (ptr-addr ctx) (offsetof AmExecCtx arena))) 0) (return -1))
  (let-mv ((root i64) (types i64)) (call-leaf amst-open buf len 0 0)
    (if (= root -1) (return -1))
    (return (call-leaf decode-any (ptr-addr ctx) (ptr-addr buf) len (+ (ptr-load-u32 buf 4) 20) (ptr-addr out)))))
