;;; Exact freestanding C ABI for AMBS v2 reassembly and monotonic host admission.
;;; Caller-owned pointers must name live spans. Native hosts borrow opaque storage; no GC or C veneer.

(struct-layout AmbsReader
  (dst c-ptr) (dst_cap u32) (dst_used u32) (view_epoch u32) (frame_seq u32)
  (total_ops u32) (expected_idx u16) (total_chunks u16)
  (started u8) (complete u8) (aborted u8) (full_reset u8))
(struct-layout AmbsGate
  (reader AmbsReader) (dst c-ptr) (dst_cap u32) (applied_epoch u32) (applied_seq u32)
  (inflight_epoch u32) (inflight_seq u32) (has_applied u8) (has_inflight u8)
  (chunk0_full_reset u8) (pad u8))

;; Layout of the wire envelope, used only for compile-time size queries.
(struct-layout AmbsChunkHeader
  (magic u32) (version u16) (flags u16) (epoch u32) (seq u32)
  (index u16) (chunks u16) (ops u32) (payload u32))

;; Wire chunks can be unaligned. Typed Alien-S pointer loads/stores are unaligned and exact width.
(def- half-address ((a i64)) -> (values (ptr u16 mut) (ptr u16)) (return (values a a)))
;; Caller-validated records also use exact-width stores, including paired fields.
(def- int-address ((a i64)) -> (values (ptr u32 mut) (ptr u32)) (return (values a a)))
;; Read only the requested halfword of a wire header.
(def- get2 ((p (ptr u8)) (off i64)) -> i64
  (let-mv ((ignored (ptr u16 mut)) (p16 (ptr u16))) (call-leaf half-address (+ (ptr-addr p) off))
    (return (ptr-load-u16 p16 0))))
;; Read one word without borrowing adjacent bytes.
(def- get4 ((p (ptr u8)) (off i64)) -> i64
  (let-mv ((ignored (ptr u32 mut)) (p32 (ptr u32))) (call-leaf int-address (+ (ptr-addr p) off))
    (return (ptr-load-u32 p32 0))))
;; Read a packed epoch/sequence or a 64-bit pointer field.
(def- get8 ((p (ptr u8)) (off i64)) -> i64
  (let-mv ((ignored (ptr u64 mut)) (p64 (ptr u64))) (call-leaf wide-address (+ (ptr-addr p) off))
    (return (ptr-load-u64 p64 0))))
;; The stream record's pointer fields have the target ABI width.
(def- word ((p (ptr u8)) (off i64) (n i64)) -> i64
  (return (if (= n 4) (call-leaf get4 p off) (call-leaf get8 p off))))
;; Write only the low halfword of the supplied value.
(def- put2 ((p (ptr u8 mut)) (off i64) (v i64)) -> void
  (let-mv ((p16 (ptr u16 mut)) (ignored (ptr u16))) (call-leaf half-address (+ (ptr-addr p) off))
    (ptr-put-u16! p16 0 (bit-and v 0xffff)))
  (return))
;; Write only the low word of the supplied value.
(def- put4 ((p (ptr u8 mut)) (off i64) (v i64)) -> void
  (let-mv ((p32 (ptr u32 mut)) (ignored (ptr u32))) (call-leaf int-address (+ (ptr-addr p) off))
    (ptr-put-u32! p32 0 (bit-and v 0xffffffff)))
  (return))
;; Store a packed epoch/sequence without alignment assumptions.
(def- put8 ((p (ptr u8 mut)) (off i64) (v i64)) -> void
  (let-mv ((p64 (ptr u64 mut)) (ignored (ptr u64))) (call-leaf wide-address (+ (ptr-addr p) off))
    (ptr-put-u64! p64 0 v))
  (return))
;; Store a pointer-sized field or a word in a caller-validated record.
(def- store ((p (ptr u8 mut)) (off i64) (n i64) (v i64)) -> void
  (if (= n 4) (call-leaf put4 p off v) (call-leaf put8 p off v))
  (return))
;; Recover caller-owned byte and pointer-slot addresses on native and Wasm32 targets.
(def- address ((a i64)) -> (values (ptr u8 mut) (ptr u8)) (return (values a a)))
;; Unaligned word views copy only complete eight-byte blocks of live payload spans.
(def- wide-address ((a i64)) -> (values (ptr u64 mut) (ptr u64)) (return (values a a)))
;; Build both output views from the same live byte address.
(def- copy-out ((a i64)) -> (values (ptr u8 mut) (ptr u64 mut)) (return (values a a)))
;; Build both input views from the same live byte address.
(def- copy-in ((a i64)) -> (values (ptr u8) (ptr u64)) (return (values a a)))
;; The public pointer output slot follows the target's native pointer width.
(def- pointer-slot ((a i64)) -> (values (ptr u32 mut) (ptr u64 mut)) (return (values a a)))
;; Zero all fields and padding, matching C aggregate initialization.
(def- zero ((p (ptr u8 mut)) (n i64)) -> void
  (let ((i i64 0))
    (let-mv ((out (ptr u64 mut)) (ignored (ptr u64))) (call-leaf wide-address (ptr-addr p))
      (while (<= (+ i 8) n)
        (ptr-put-u64! out (shr i 3) 0)
        (set! i (+ i 8))))
    (if (< i n) (call-leaf put4 p i 0)))
  (return))

;; Order two frame ids loaded as view_epoch | frame_seq << 32, by epoch first: -1, 0 or 1 for id
;; before, equal to or after the watermark, and 2 when no watermark is set.
(def- ambs-order ((id i64) (mark i64) (set i64)) -> i64
  (if (= set 0) (return 2))
  (let ((a i64 (bit-or (shl id 32) (shr id 32)))
        (b i64 (bit-or (shl mark 32) (shr mark 32))))
    (return
      (cond
        ((u> a b) 1)
        ((= a b) 0)
        (t -1)))))

;; Admit one AMBS v2 chunk to a bare AmbsReader or, when s spans one, to an AmbsGate. Return the
;; payload's offset in dst, or a status. A gate rejects stale frames (-29) without touching the frame
;; in flight; every other error aborts it. A bare reader aborts on every error.
(def- admit-chunk ((s (ptr u8 mut)) (size i64) (c (ptr u8)) (n i64)) -> i64
  (if (ptr-null? s) (return -1))
  (let ((rc i64 -1))
    (if (and (not (ptr-null? c)) (>= n (sizeof AmbsChunkHeader)))
      (let* ((span i64 (call-leaf get8 c 16)) (chunks i64 (bit-and span 0xffffffff))
             (idx i64 (bit-and chunks 0xffff)) (total i64 (shr chunks 16))
             (chunk-ops i64 (shr span 32)) (payload i64 (call-leaf get4 c 24)) (head i64 (call-leaf get8 c 0)))
        ;; After removing the expected CONTINUES bit, only FULL_RESET on chunk 0 may remain.
        (if (and (= (shl head 16) 0x000253424d410000) (< idx total) (<= total 64)
                 (u<= (bit-xor (shr head 48) (if (< (+ idx 1) total) 2 0)) (if (= idx 0) 1 0))
                 (<= chunk-ops 65536) (= payload (- n (sizeof AmbsChunkHeader))))
          (let ((id i64 (call-leaf get8 c 8)))
            (if (>= size (sizeof AmbsGate))
              (let ((order i64 (call-leaf ambs-order id (call-leaf get8 s (offsetof AmbsGate inflight_epoch))
                                 (ptr-load-u8 s (offsetof AmbsGate has_inflight)))))
                (if (!= idx 0)
                  (if (u> order 1) (return -29))
                  (progn
                    (if (or (<= order 0)
                            (<= (call-leaf ambs-order id (call-leaf get8 s (offsetof AmbsGate applied_epoch))
                                  (ptr-load-u8 s (offsetof AmbsGate has_applied))) 0))
                      (return -29))
                    (call-leaf put2 s (offsetof AmbsGate has_inflight) (bit-or 1 (shl (bit-and (ptr-load-u8 c 6) 1) 8)))
                    ;; The fresh reader takes the gate's buffer, whatever it was last initialized with.
                    (call-leaf store s 0 (offsetof AmbsReader dst_cap) (call-leaf word s (offsetof AmbsGate dst) (offsetof AmbsReader dst_cap)))
                    (call-leaf store s (offsetof AmbsReader dst_cap) 4 (call-leaf word s (offsetof AmbsGate dst_cap) 4))
                    ;; Zero dst_used through full_reset.
                    (call-leaf put8 s (offsetof AmbsReader dst_used) 0)
                    (call-leaf put8 s (offsetof AmbsReader frame_seq) 0)
                    (call-leaf put8 s (offsetof AmbsReader expected_idx) 0)))))
            (let* ((state i64 (call-leaf get4 s (offsetof AmbsReader started)))
                   (used i64 (call-leaf get4 s (offsetof AmbsReader dst_used)))
                   (ops i64 (+ (call-leaf get4 s (offsetof AmbsReader total_ops)) chunk-ops)))
              ;; expected_idx | total_chunks << 16 is the exact word the next chunk must carry. No valid
              ;; header matches it once the frame is complete, so only `aborted` needs a test.
              (if (and (= (bit-and state 0xff0000) 0) (<= ops 65536)
                       (if (= (bit-and state 1) 0) (= idx 0)
                         (and (= chunks (call-leaf get4 s (offsetof AmbsReader expected_idx)))
                              (= id (call-leaf get8 s (offsetof AmbsReader view_epoch))))))
                (let ((end i64 (+ used payload)))
                  (if (<= end (call-leaf get4 s (offsetof AmbsReader dst_cap)))
                    (progn
                      (call-leaf put4 s (offsetof AmbsReader dst_used) (bit-and end 0xffffffff))
                      (call-leaf put8 s (offsetof AmbsReader view_epoch) id)
                      (call-leaf put8 s (offsetof AmbsReader total_ops) (bit-or ops (shl (+ chunks 1) 32)))
                      (ptr-put-u8! s (offsetof AmbsReader started) 1)
                      (ptr-put-u8! s (offsetof AmbsReader full_reset)
                        (bit-or (ptr-load-u8 s (offsetof AmbsReader full_reset)) (bit-and (ptr-load-u8 c 6) 1)))
                      (if (= (bit-and (ptr-load-u8 c 6) 2) 0) (ptr-put-u8! s (offsetof AmbsReader complete) 1))
                      (if (>= size (sizeof AmbsGate)) (call-leaf put8 s (offsetof AmbsGate inflight_epoch) id))
                      (return used)))
                  (set! rc -7))))
            (call-leaf put4 s (offsetof AmbsReader total_ops) 0)))))
    (if (< size (sizeof AmbsGate))
      (call-leaf put4 s (offsetof AmbsReader total_ops) 0)
      (progn
        (if (= (ptr-load-u8 s (offsetof AmbsGate has_inflight)) 0) (return rc))
        (call-leaf put2 s (offsetof AmbsGate has_inflight) 0)))
    (call-leaf put4 s (offsetof AmbsReader dst_used) 0)
    (call-leaf put2 s (offsetof AmbsReader complete) 256)
    (return rc)))

;; Decide a frame id against both watermarks: op 0 admits a direct patch, 1 commits one, 2 commits the
;; completed stream, and 3 binds the reassembled patch, whose reset flag is `reset`, to its envelope.
;; Op 4 and a failed op 3 drop the frame in flight; so does a commit that supersedes or completes it.
;; A negative reset marks an unparsable patch.
(def- gate-transition ((g (ptr u8 mut)) (op i64) (epoch i64) (seq i64) (reset i64)) -> i64
  (if (or (ptr-null? g) (and (= op 0) (< reset 0))) (return -1))
  (let* ((id i64 (bit-or epoch (shl seq 32)))
         (order i64 (call-leaf ambs-order id (call-leaf get8 g (offsetof AmbsGate inflight_epoch))
                      (ptr-load-u8 g (offsetof AmbsGate has_inflight))))
         (rc i64 (if (<= (call-leaf ambs-order id (call-leaf get8 g (offsetof AmbsGate applied_epoch))
                           (ptr-load-u8 g (offsetof AmbsGate has_applied))) 0) -29 0)))
    (if (= op 3)
      (progn (if (or (!= order 0) (!= reset (ptr-load-u8 g (offsetof AmbsGate chunk0_full_reset)))) (set! rc -1))
             (if (= rc 0) (return 0))))
    (if (< op 3)
      (progn
        (if (or (!= rc 0) (and (= op 0) (<= order 0))
                (and (= op 2) (or (!= order 0) (= (ptr-load-u8 g (offsetof AmbsReader complete)) 0))))
          (return -29))
        (if (= op 0) (return 0))
        (call-leaf put8 g (offsetof AmbsGate applied_epoch) id)
        (ptr-put-u8! g (offsetof AmbsGate has_applied) 1)
        (if (u> order 1) (return 0))))
    ;; Halfword stores clear has_inflight with chunk0_full_reset, then set complete:aborted.
    (call-leaf put2 g (offsetof AmbsGate has_inflight) 0)
    (call-leaf put4 g (offsetof AmbsReader dst_used) 0)
    (call-leaf put2 g (offsetof AmbsReader complete) (if (= op 2) 0 256))
    (return rc)))

;; Match am_ambp_parse_header's version, flags, length and operation-count limits.
;; Return reset and packed frame id in registers; a negative reset marks any parse failure.
(def- ambs-parse ((bp (ptr u8)) (n usize)) -> (values i64 i64)
  (if (or (ptr-null? bp) (< n 20) (u> n 4194304)
          (!= (call-leaf get4 bp 0) 0x50424d41) (!= (call-leaf get2 bp 4) 1))
    (return (values -1 0)))
  (let ((flags i64 (call-leaf get2 bp 6)) (ops i64 (call-leaf get4 bp 16)))
    (if (or (!= (bit-and flags 0xfffe) 0) (> ops 65536) (> ops (/ (- n 20) 2)))
      (return (values -1 0)))
    (return (values flags (call-leaf get8 bp 8)))))

;; Initialize the reader without touching invalid caller storage.
(def am_ambs_reader_init ((r (ptr u8 mut)) (dst (ptr u8 mut)) (cap u32)) -> i32
  (if (or (ptr-null? r) (and (> cap 0) (ptr-null? dst))) (return -1))
  (call-leaf zero r (sizeof AmbsReader))
  (call-leaf store r 0 (offsetof AmbsReader dst_cap) (ptr-addr dst))
  (call-leaf put4 r (offsetof AmbsReader dst_cap) cap)
  (return 0))

;; Admit before copying, then move complete words and an exact byte tail in overlap-safe order.
(def- feed ((r (ptr u8 mut)) (size i64) (chunk (ptr u8)) (n u32)) -> i32
  (let ((off i64 (call-leaf admit-chunk r size chunk n)))
    (if (< off 0) (return off))
    (if (!= n (sizeof AmbsChunkHeader))
      (let* ((dst c-ptr (call-leaf word r 0 (offsetof AmbsReader dst_cap)))
             (d c-ptr (+ dst off)) (src c-ptr (+ (ptr-addr chunk) (sizeof AmbsChunkHeader)))
             (count i64 (- n (sizeof AmbsChunkHeader))))
        (let-mv ((out (ptr u8 mut)) (out8 (ptr u64 mut))) (call-leaf copy-out d)
          (let-mv ((in (ptr u8)) (in8 (ptr u64))) (call-leaf copy-in src)
            (let ((i i64 0))
              (if (and (u> d src) (u< (- d src) count))
                (progn
                  (set! i count)
                  (while (!= (bit-and i 7) 0)
                    (set! i (- i 1))
                    (ptr-put-u8! out i (ptr-load-u8 in i)))
                  (while (> i 0)
                    (set! i (- i 8))
                    (ptr-put-u64! out8 (shr i 3) (ptr-load-u64 in8 (shr i 3)))))
                (let ((w i64 0) (words i64 (shr count 3)))
                  ;; Keep the Wasm32 loop compact; unroll the native forward path.
                  (if (= (offsetof AmbsReader dst_cap) 8)
                    (while (<= (+ w 4) words)
                      (ptr-put-u64! out8 w (ptr-load-u64 in8 w))
                      (ptr-put-u64! out8 (+ w 1) (ptr-load-u64 in8 (+ w 1)))
                      (ptr-put-u64! out8 (+ w 2) (ptr-load-u64 in8 (+ w 2)))
                      (ptr-put-u64! out8 (+ w 3) (ptr-load-u64 in8 (+ w 3)))
                      (set! w (+ w 4))))
                  (while (< w words)
                    (ptr-put-u64! out8 w (ptr-load-u64 in8 w))
                    (set! w (+ w 1)))
                  (set! i (shl w 3))
                  (while (< i count)
                    (ptr-put-u8! out i (ptr-load-u8 in i))
                    (set! i (+ i 1))))))))))
    (return 0)))

;; Feed a bare reader with its exact record extent, not a gate.
(def am_ambs_reader_feed ((r (ptr u8 mut)) (chunk (ptr u8)) (n u32)) -> i32
  (return (call-leaf feed r (sizeof AmbsReader) chunk n)))

;; The C bool ABI consumes the low byte of the canonical 0/1 u32 result.
(def am_ambs_reader_is_complete ((r (ptr u8))) -> u32
  (if (ptr-null? r) (return 0))
  (return (if (and (!= (ptr-load-u8 r (offsetof AmbsReader complete)) 0)
                   (= (ptr-load-u8 r (offsetof AmbsReader aborted)) 0)) 1 0)))

;; Initialize both records with the same caller-owned destination.
(def am_ambs_gate_init ((g (ptr u8 mut)) (dst (ptr u8 mut)) (cap u32)) -> i32
  (if (or (ptr-null? g) (and (> cap 0) (ptr-null? dst))) (return -1))
  (call-leaf zero g (sizeof AmbsGate))
  (call-leaf store g 0 (offsetof AmbsReader dst_cap) (ptr-addr dst))
  (call-leaf put4 g (offsetof AmbsReader dst_cap) cap)
  (call-leaf store g (offsetof AmbsGate dst) (offsetof AmbsReader dst_cap) (ptr-addr dst))
  (call-leaf put4 g (offsetof AmbsGate dst_cap) cap)
  (return 0))

;; Opaque hosts query storage size (0), attach a buffer (1), read used bytes (2), or query the chunk header size (3).
;; An attachment changes only the four pointer/capacity fields, even during an in-flight frame.
(def am_ambs_gate_storage ((g (ptr u8 mut)) (dst (ptr u8 mut)) (cap u32) (op u32)) -> usize
  (if (= op 0) (return (sizeof AmbsGate)))
  (if (= op 3) (return (sizeof AmbsChunkHeader)))
  (if (ptr-null? g) (return 0))
  (if (= op 2) (return (call-leaf get4 g (offsetof AmbsReader dst_used))))
  (if (and (= op 1) (or (= cap 0) (not (ptr-null? dst))))
    (progn
      (call-leaf store g 0 (offsetof AmbsReader dst_cap) (ptr-addr dst))
      (call-leaf put4 g (offsetof AmbsReader dst_cap) cap)
      (call-leaf store g (offsetof AmbsGate dst) (offsetof AmbsReader dst_cap) (ptr-addr dst))
      (call-leaf put4 g (offsetof AmbsGate dst_cap) cap)))
  (return 0))

;; Parse and bind exactly the supplied patch extent, publishing only on successful admission.
(def- bind ((g (ptr u8 mut)) (op i64) (bp (ptr u8)) (n usize) (obp c-ptr)
            (olen (ptr u32 mut)) (oe (ptr u32 mut)) (os (ptr u32 mut))) -> i32
  (let-mv ((reset i64) (id i64)) (call-leaf ambs-parse bp n)
    (let* ((epoch i64 (bit-and id 0xffffffff)) (seq i64 (shr id 32))
           (rc i64 (call-leaf gate-transition g op epoch seq reset)))
      (if (!= rc 0) (return rc))
      (if (!= obp 0)
        (let-mv ((p32 (ptr u32 mut)) (p64 (ptr u64 mut))) (call-leaf pointer-slot obp)
          (if (= (offsetof AmbsReader dst_cap) 4)
            (ptr-put-u32! p32 0 (ptr-addr bp))
            (ptr-put-u64! p64 0 (ptr-addr bp)))))
      (if (not (ptr-null? olen)) (ptr-put-u32! olen 0 n))
      (if (not (ptr-null? oe)) (ptr-put-u32! oe 0 epoch))
      (if (not (ptr-null? os)) (ptr-put-u32! os 0 seq))
      (return 0))))

;; Admission is read-only despite the shared binding helper's mutable pointer type.
(def am_ambs_gate_admit_direct ((g (ptr u8)) (bp (ptr u8)) (n usize)
                               (oe (ptr u32 mut)) (os (ptr u32 mut))) -> i32
  (let-mv ((mut (ptr u8 mut)) (ro (ptr u8))) (call-leaf address (ptr-addr g))
    (let-mv ((none (ptr u32 mut)) (none64 (ptr u64 mut))) (call-leaf pointer-slot 0)
      (return (call-leaf bind mut 0 bp n 0 none oe os)))))

;; Commit only after the direct patch was applied by the native reconciler.
(def am_ambs_gate_commit_direct ((g (ptr u8 mut)) (epoch u32) (seq u32)) -> i32
  (return (call-leaf gate-transition g 1 epoch seq 0)))

;; Drop unapplied state without a return value in the public C ABI.
(def am_ambs_gate_abort_inflight ((g (ptr u8 mut))) -> void
  (call-leaf gate-transition g 4 0 0 0)
  (return))

;; Clear patch outputs before feed; pending chunks never publish an applyable patch.
(def am_ambs_gate_feed_chunk ((g (ptr u8 mut)) (chunk (ptr u8)) (n u32) (obp c-ptr)
                             (olen (ptr u32 mut)) (oe (ptr u32 mut)) (os (ptr u32 mut))) -> i32
  (if (or (ptr-null? g) (ptr-null? chunk)) (return -1))
  (if (!= obp 0)
    (let-mv ((p32 (ptr u32 mut)) (p64 (ptr u64 mut))) (call-leaf pointer-slot obp)
      (if (= (offsetof AmbsReader dst_cap) 4) (ptr-put-u32! p32 0 0) (ptr-put-u64! p64 0 0))))
  (if (not (ptr-null? olen)) (ptr-put-u32! olen 0 0))
  (let ((rc i64 (call-leaf feed g (sizeof AmbsGate) chunk n)))
    (if (!= rc 0) (return rc)))
  (if (< (ptr-load-u8 g (offsetof AmbsReader complete)) 1) (return 2))
  (let-mv ((dst (ptr u8 mut)) (bp (ptr u8)))
    (call-leaf address (call-leaf word g (offsetof AmbsGate dst) (offsetof AmbsReader dst_cap)))
    (return (call-leaf bind g 3 bp (call-leaf get4 g (offsetof AmbsReader dst_used)) obp olen oe os))))

;; Commit only after the completed stream was applied by the native reconciler.
(def am_ambs_gate_commit_ambs ((g (ptr u8 mut)) (epoch u32) (seq u32)) -> i32
  (return (call-leaf gate-transition g 2 epoch seq 0)))
