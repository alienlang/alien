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

;; Wire chunks and caller-validated records use unaligned exact-width pointer views.
(def- narrow-ptr ((a i64)) -> (values (ptr u16 mut) (ptr u32 mut)) (return (values a a)))
(def- wide-ptr ((a i64)) -> (values (ptr u8 mut) (ptr u64 mut)) (return (values a a)))
;; Read one word without borrowing adjacent bytes.
(def- get4 ((p (ptr u8)) (off i64)) -> i64
  (let-mv ((ignored (ptr u16 mut)) (p32 (ptr u32 mut))) (call-leaf narrow-ptr (+ (ptr-addr p) off))
    (return (ptr-load-u32 p32 0))))
;; Read a packed epoch/sequence or a 64-bit pointer field.
(def- get8 ((p (ptr u8)) (off i64)) -> i64
  (let-mv ((ignored (ptr u8 mut)) (p64 (ptr u64 mut))) (call-leaf wide-ptr (+ (ptr-addr p) off))
    (return (ptr-load-u64 p64 0))))
;; Write only the low halfword of the supplied value.
(def- put2 ((p (ptr u8 mut)) (off i64) (v i64)) -> void
  (let-mv ((p16 (ptr u16 mut)) (ignored (ptr u32 mut))) (call-leaf narrow-ptr (+ (ptr-addr p) off))
    (ptr-put-u16! p16 0 (bit-and v 0xffff)))
  (return))
;; Write only the low word of the supplied value.
(def- put4 ((p (ptr u8 mut)) (off i64) (v i64)) -> void
  (let-mv ((ignored (ptr u16 mut)) (p32 (ptr u32 mut))) (call-leaf narrow-ptr (+ (ptr-addr p) off))
    (ptr-put-u32! p32 0 (bit-and v 0xffffffff)))
  (return))
;; Store a packed epoch/sequence without alignment assumptions.
(def- put8 ((p (ptr u8 mut)) (off i64) (v i64)) -> void
  (let-mv ((ignored (ptr u8 mut)) (p64 (ptr u64 mut))) (call-leaf wide-ptr (+ (ptr-addr p) off))
    (ptr-put-u64! p64 0 v))
  (return))
;; Zero all fields and padding, matching C aggregate initialization.
(def- zero ((p (ptr u8 mut)) (n i64)) -> void
  (let ((i i64 0))
    (while (<= (+ i 8) n)
      (call-leaf put8 p i 0)
      (set! i (+ i 8)))
    (if (< i n) (call-leaf put4 p i 0)))
  (return))

;; Order two frame ids loaded as view_epoch | frame_seq << 32, by epoch first: -1, 0 or 1 for id
;; before, equal to or after the watermark, and 2 when no watermark is set.
(def- ambs-order ((id i64) (mark i64) (set i64)) -> i64
  (if (= set 0) (return 2))
  (let ((a i64 (bit-or (shl id 32) (shr id 32)))
        (b i64 (bit-or (shl mark 32) (shr mark 32))))
    (return (- (if (u> a b) 1 0) (if (u< a b) 1 0)))))

;; Admit one AMBS v2 chunk to a bare AmbsReader, or to an AmbsGate when gate is 1. Return the
;; payload's offset in dst, or a status. A gate rejects stale frames (-29) without touching the frame
;; in flight; every other error aborts it. A bare reader aborts on every error.
(def- admit-chunk ((s (ptr u8 mut)) (gate i64) (c (ptr u8)) (n i64)) -> i64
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
            (if (!= gate 0)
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
                    ;; The fresh reader takes the gate's buffer, whatever it was last initialized with. Where
                    ;; pointers are four bytes, one word carries the capacity with it.
                    (call-leaf put8 s 0 (call-leaf get8 s (offsetof AmbsGate dst)))
                    (if (= (offsetof AmbsReader dst_cap) 8)
                      (call-leaf put4 s 8 (call-leaf get4 s (offsetof AmbsGate dst_cap))))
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
                      (if (!= gate 0) (call-leaf put8 s (offsetof AmbsGate inflight_epoch) id))
                      (return used)))
                  (set! rc -7))))
            (call-leaf put4 s (offsetof AmbsReader total_ops) 0)))))
    (if (= gate 0)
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
;; Return the reset flag, or -1 on any parse failure.
(def- ambs-parse ((bp (ptr u8)) (n usize)) -> i64
  (if (or (ptr-null? bp) (< n 20) (u> n 4194304)) (return -1))
  ;; Shifting the first word left drops the flags and leaves the magic and version to compare at once.
  (let* ((head i64 (call-leaf get8 bp 0)) (flags i64 (shr head 48)) (ops i64 (call-leaf get4 bp 16)))
    (if (!= (shl head 16) 0x000150424d410000) (return -1))
    (if (or (!= (bit-and flags 0xfffe) 0) (> ops 65536) (> ops (/ (- n 20) 2)))
      (return -1))
    (return flags)))

;; Initialize the reader without touching invalid caller storage.
(def am_ambs_reader_init ((r (ptr u8 mut)) (dst (ptr u8 mut)) (cap u32)) -> i32
  (if (or (ptr-null? r) (and (> cap 0) (ptr-null? dst))) (return -1))
  (call-leaf zero r (sizeof AmbsReader))
  (if (= (offsetof AmbsReader dst_cap) 4)
    (call-leaf put8 r 0 (bit-or (ptr-addr dst) (shl cap 32)))
    (progn (call-leaf put8 r 0 (ptr-addr dst)) (call-leaf put4 r 8 cap)))
  (return 0))

;; Views of the two ends of a copy. Each step of a copy loop makes its own, so it reads and writes at a fixed
;; offset and needs no range check of the running index.
(def- copy-words ((a i64) (b i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))
(def- copy-bytes ((a i64) (b i64)) -> (values (ptr u8 mut) (ptr u8 mut)) (return (values a b)))

;; Admit before copying, then move complete words and an exact byte tail in overlap-safe order.
(def- feed ((r (ptr u8 mut)) (gate i64) (chunk (ptr u8)) (n u32)) -> i32
  (let ((off i64 (call-leaf admit-chunk r gate chunk n)))
    (if (< off 0) (return off))
    (if (!= n (sizeof AmbsChunkHeader))
      (let* ((d c-ptr (+ (if (= (offsetof AmbsReader dst_cap) 4) (call-leaf get4 r 0) (call-leaf get8 r 0)) off)) (src c-ptr (+ (ptr-addr chunk) (sizeof AmbsChunkHeader)))
             (count i64 (- n (sizeof AmbsChunkHeader))) (i i64 0))
        (if (and (u> d src) (u< (- d src) count))
          (progn
            (set! i count)
            (while (> i 0)
              (set! i (- i 1))
              (let-mv ((out (ptr u8 mut)) (in (ptr u8 mut))) (call-leaf copy-bytes (+ d i) (+ src i))
                (ptr-put-u8! out 0 (ptr-load-u8 in 0)))))
          (progn
            ;; Keep the Wasm32 loop compact; unroll the native forward path.
            (if (= (offsetof AmbsReader dst_cap) 8)
              (while (<= (+ i 64) count)
                (let-mv ((out (ptr u64 mut)) (in (ptr u64 mut))) (call-leaf copy-words (+ d i) (+ src i))
                  (ptr-put-u64! out 0 (ptr-load-u64 in 0))
                  (ptr-put-u64! out 1 (ptr-load-u64 in 1))
                  (ptr-put-u64! out 2 (ptr-load-u64 in 2))
                  (ptr-put-u64! out 3 (ptr-load-u64 in 3))
                  (ptr-put-u64! out 4 (ptr-load-u64 in 4))
                  (ptr-put-u64! out 5 (ptr-load-u64 in 5))
                  (ptr-put-u64! out 6 (ptr-load-u64 in 6))
                  (ptr-put-u64! out 7 (ptr-load-u64 in 7)))
                (set! i (+ i 64))))
            (while (<= (+ i 8) count)
              (let-mv ((out (ptr u64 mut)) (in (ptr u64 mut))) (call-leaf copy-words (+ d i) (+ src i))
                (ptr-put-u64! out 0 (ptr-load-u64 in 0)))
              (set! i (+ i 8)))
            (while (< i count)
              (let-mv ((out (ptr u8 mut)) (in (ptr u8 mut))) (call-leaf copy-bytes (+ d i) (+ src i))
                (ptr-put-u8! out 0 (ptr-load-u8 in 0)))
              (set! i (+ i 1)))))))
    (return 0)))

;; Feed a bare reader, not a gate.
(def am_ambs_reader_feed ((r (ptr u8 mut)) (chunk (ptr u8)) (n u32)) -> i32
  (return (call-leaf feed r 0 chunk n)))

;; The C bool ABI consumes the low byte of the canonical 0/1 u32 result.
(def am_ambs_reader_is_complete ((r (ptr u8))) -> u32
  (if (ptr-null? r) (return 0))
  (return (if (and (!= (ptr-load-u8 r (offsetof AmbsReader complete)) 0)
                   (= (ptr-load-u8 r (offsetof AmbsReader aborted)) 0)) 1 0)))

;; Give both records the same caller-owned destination.
(def- attach ((g (ptr u8 mut)) (dst (ptr u8 mut)) (cap u32)) -> void
  (if (= (offsetof AmbsReader dst_cap) 4)
    (let ((span i64 (bit-or (ptr-addr dst) (shl cap 32))))
      (call-leaf put8 g 0 span)
      (call-leaf put8 g (offsetof AmbsGate dst) span))
    (let ((a i64 (ptr-addr dst)))
      (call-leaf put8 g 0 a)
      (call-leaf put4 g 8 cap)
      (call-leaf put8 g (offsetof AmbsGate dst) a)
      (call-leaf put4 g (offsetof AmbsGate dst_cap) cap)))
  (return))

;; Initialize both records with the same caller-owned destination.
(def am_ambs_gate_init ((g (ptr u8 mut)) (dst (ptr u8 mut)) (cap u32)) -> i32
  (if (or (ptr-null? g) (and (> cap 0) (ptr-null? dst))) (return -1))
  (call-leaf zero g (sizeof AmbsGate))
  (call-leaf attach g dst cap)
  (return 0))

;; Opaque hosts query storage size (0), attach a buffer (1), read used bytes (2), or query the chunk header size (3).
;; An attachment changes only the four pointer/capacity fields, even during an in-flight frame.
(def am_ambs_gate_storage ((g (ptr u8 mut)) (dst (ptr u8 mut)) (cap u32) (op u32)) -> usize
  (if (= op 0) (return (sizeof AmbsGate)))
  (if (= op 3) (return (sizeof AmbsChunkHeader)))
  (if (ptr-null? g) (return 0))
  (if (= op 2) (return (call-leaf get4 g (offsetof AmbsReader dst_used))))
  (if (and (= op 1) (or (= cap 0) (not (ptr-null? dst))))
    (call-leaf attach g dst cap))
  (return 0))

;; Store a patch address, or 0, through a pointer output that may be NULL.
(def- put-out ((o c-ptr) (v i64)) -> void
  (if (!= o 0)
    (if (= (offsetof AmbsReader dst_cap) 4)
      (let-mv ((ignored16 (ptr u16 mut)) (p32 (ptr u32 mut))) (call-leaf narrow-ptr o) (ptr-put-u32! p32 0 v))
      (let-mv ((ignored8 (ptr u8 mut)) (p64 (ptr u64 mut))) (call-leaf wide-ptr o) (ptr-put-u64! p64 0 v))))
  (return))

;; Parse and bind exactly the supplied patch extent, publishing only on successful admission.
(def- bind ((g (ptr u8 mut)) (op i64) (bp (ptr u8)) (n usize) (obp c-ptr)
            (olen (ptr u32 mut)) (oe (ptr u32 mut)) (os (ptr u32 mut))) -> i32
  (let* ((reset i64 (call-leaf ambs-parse bp n))
         (id i64 (if (< reset 0) 0 (call-leaf get8 bp 8)))
         (epoch i64 (bit-and id 0xffffffff)) (seq i64 (shr id 32))
         (rc i64 (call-leaf gate-transition g op epoch seq reset)))
    (if (!= rc 0) (return rc))
    (call-leaf put-out obp (ptr-addr bp))
    (if (not (ptr-null? olen)) (ptr-put-u32! olen 0 n))
    (if (not (ptr-null? oe)) (ptr-put-u32! oe 0 epoch))
    (if (not (ptr-null? os)) (ptr-put-u32! os 0 seq))
    (return 0)))

;; Admission is read-only despite the shared binding helper's mutable pointer type.
(def am_ambs_gate_admit_direct ((g (ptr u8)) (bp (ptr u8)) (n usize)
                               (oe (ptr u32 mut)) (os (ptr u32 mut))) -> i32
  (let-mv ((mut (ptr u8 mut)) (ignored64 (ptr u64 mut))) (call-leaf wide-ptr (ptr-addr g))
    (let-mv ((ignored16 (ptr u16 mut)) (none (ptr u32 mut))) (call-leaf narrow-ptr 0)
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
  (call-leaf put-out obp 0)
  (if (not (ptr-null? olen)) (ptr-put-u32! olen 0 0))
  (let ((rc i64 (call-leaf feed g 1 chunk n)))
    (if (!= rc 0) (return rc)))
  (if (< (ptr-load-u8 g (offsetof AmbsReader complete)) 1) (return 2))
  (let-mv ((bp (ptr u8 mut)) (ignored (ptr u64 mut)))
    (call-leaf wide-ptr (if (= (offsetof AmbsReader dst_cap) 4) (call-leaf get4 g (offsetof AmbsGate dst)) (call-leaf get8 g (offsetof AmbsGate dst))))
    (return (call-leaf bind g 3 bp (call-leaf get4 g (offsetof AmbsReader dst_used)) obp olen oe os))))

;; Commit only after the completed stream was applied by the native reconciler.
(def am_ambs_gate_commit_ambs ((g (ptr u8 mut)) (epoch u32) (seq u32)) -> i32
  (return (call-leaf gate-transition g 2 epoch seq 0)))
