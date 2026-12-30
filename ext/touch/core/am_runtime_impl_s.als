;;; AlienTouch core runtime: owner-thread and busy admission, engine dispatch, AMEV event
;;; admission and the dual-epoch transactional FSM (IDLE -> MEASURE_PENDING -> PATCH_PENDING
;;; -> commit / abort -> IDLE). am_runtime.h has the C prototypes this file implements.
;;;
;;; build_runtime.aln joins this file to the shared layouts and to the leaves of one build
;;; variant: the VM host or its stub, a host or freestanding allocator, and the native or
;;; Wasm thread leaf. It also fills in @AM_RT_DEV@, @AM_RT_AOT@ and @AM_RT_WASM_AOT@, which
;;; are 0 or 1, so a branch a variant cannot take folds away. The slab plan, the copying GC
;;; and the index tables are leaves of am_runtime_leaf_s.als. This file keeps the calls that
;;; a leaf cannot make: the engines, layout, reconciliation, the codecs and the host allocator.
;;;
;;; Status codes, profiles and limits below are am_protocol.h: AM_OK 0, AM_ERR_INVALID -1,
;;; AM_ERR_FUEL -5, AM_ERR_OOM -7, AM_ERR_SCHEMA_MISMATCH -10, AM_ERR_NO_ROW_RENDERER -12,
;;; AM_ERR_MEASURE_ENV -15, AM_ERR_EPOCH_EXHAUSTED -18, AM_ERR_EFFECT_CAP -19,
;;; AM_ERR_VERIFY -22, AM_ERR_CAP_DENIED -23, AM_STATUS_MEASURE_PENDING 1 and
;;; AM_STATUS_PATCH_PENDING 2. A C bool is a byte, and a bool result is a u32 whose low
;;; byte is the answer.

(struct-layout RtWord (v usize))
(struct-layout RtCell (p (ptr u8 mut)))

;;; Fields of a record at a byte offset. A cast traps on a null or misaligned address, and
;;; one shared body costs less than a checked access in place at every site.

;; Every target here is little-endian, and byte access needs no alignment check.
(def- get8-b ((p (ptr u8) :borrowed) (off i64)) -> i64 (return (ptr-load-u8 p off)))
;; Load a u16, u32 or u64 field.
(def- get16-b ((p (ptr u8) :borrowed) (off i64)) -> i64
  (return (ptr-load-u16 (ptr-cast (ptr-cast (ptr-add p off) (ptr void)) (ptr u16)) 0)))
(def- get32-b ((p (ptr u8) :borrowed) (off i64)) -> i64
  (return (ptr-load-u32 (ptr-cast (ptr-cast (ptr-add p off) (ptr void)) (ptr u32)) 0)))
(def- gi32-b ((p (ptr u8) :borrowed) (off i64)) -> i64 (return (sar (shl (call-leaf get32-b p off) 32) 32)))
(def- get64-b ((p (ptr u8) :borrowed) (off i64)) -> i64
  (return (ptr-load-u64 (ptr-cast (ptr-cast (ptr-add p off) (ptr void)) (ptr u64)) 0)))
;; Load a size_t field.
(def- getw-b ((p (ptr u8) :borrowed) (off i64)) -> i64
  (return (if (= (sizeof RtWord) 8) (call-leaf get64-b p off) (call-leaf get32-b p off))))
;; Load a pointer field.
(def- getp-b ((p (ptr u8) :borrowed) (off i64)) -> (ptr u8 mut)
  (return (call-leaf ptr-of (call-leaf getw-b p off))))
;; View a u32 field for writing.
(def- at32 ((p (ptr u8 mut)) (off i64)) -> (ptr u32 mut)
  (return (ptr-cast (ptr-cast (ptr-add p off) c-ptr) (ptr u32 mut))))
;; Store bytes of a value, low end first.
(def- put16-b ((p (ptr u8 mut) :borrowed) (off i64) (v i64)) -> void
  (ptr-put-u16! (ptr-cast (ptr-cast (ptr-add p off) c-ptr) (ptr u16 mut)) 0 (bit-and v 65535))
  (return))
(def- put32-b ((p (ptr u8 mut) :borrowed) (off i64) (v i64)) -> void
  (ptr-put-u32! (ptr-cast (ptr-cast (ptr-add p off) c-ptr) (ptr u32 mut)) 0 (bit-and v 4294967295))
  (return))
(def- put64-b ((p (ptr u8 mut) :borrowed) (off i64) (v i64)) -> void
  (ptr-put-u64! (ptr-cast (ptr-cast (ptr-add p off) c-ptr) (ptr u64 mut)) 0 v)
  (return))
(def- putw-b ((p (ptr u8 mut) :borrowed) (off i64) (v i64)) -> void
  (if (= (sizeof RtWord) 8) (call-leaf put64-b p off v) (call-leaf put32-b p off v)) (return))
;; Store a pointer field.
(def- putp ((p (ptr u8 mut) :borrowed) (off i64) (v (ptr u8 mut))) -> void
  (call-leaf putw-b p off (ptr-addr v)) (return))

;; One u64 out slot.
(def- out ((p (ptr u64 mut) :borrowed) (v i64)) -> void (ptr-put-u64! p 0 v) (return))
(def- out-get ((p (ptr u64 mut) :borrowed)) -> i64 (return (ptr-load-u64 p 0)))

;; One u32 out slot.
(def- cap ((p (ptr u32 mut) :borrowed) (v i64)) -> void (ptr-put-u32! p 0 (bit-and v 4294967295)) (return))
(def- cap-n ((p (ptr u32 mut) :borrowed)) -> i64 (return (ptr-load-u32 p 0)))

;; Copy or bump one u32 field.
(def- copy32 ((to i64) (o i64) (from i64) (f i64)) -> void (call-leaf put32 to o (call-leaf get32 from f)) (return))
(def- bump32 ((a i64) (o i64)) -> void (call-leaf put32 a o (+ (call-leaf get32 a o) 1)) (return))

;; Copy one u64, word or byte field.
(def- copy64 ((to i64) (o i64) (from i64) (f i64)) -> void (call-leaf put64 to o (call-leaf get64 from f)) (return))
(def- copyw ((to i64) (o i64) (from i64) (f i64)) -> void (call-leaf putw to o (call-leaf getw from f)) (return))

;; Fill n bytes with the low byte of v, a word at a time. The views below take any
;; address, so a span needs no alignment, and the last word overlaps the ones before
;; it rather than leaving a byte tail. This is the runtime's memset: it links no libc
;; symbol on any target, which the freestanding object isn't allowed to carry, and a
;; turn clears its whole record and the forwarding tables through here.
(def- fill-bytes ((a i64) (v i64) (n i64)) -> void
  (if (>= n 8)
    (let-mv ((d (ptr u64 mut)) (e (ptr u64 mut))) (call-leaf v64 a (- (+ a n) 8) 0 0)
      (let ((i i64 0) (w i64 (shr n 3)) (word i64 (* (bit-and v 255) 0x0101010101010101)))
        (while (<= (+ i 8) w)
          (ptr-put-u64! d i word) (ptr-put-u64! d (+ i 1) word) (ptr-put-u64! d (+ i 2) word)
          (ptr-put-u64! d (+ i 3) word) (ptr-put-u64! d (+ i 4) word) (ptr-put-u64! d (+ i 5) word)
          (ptr-put-u64! d (+ i 6) word) (ptr-put-u64! d (+ i 7) word) (set! i (+ i 8)))
        (while (< i w) (ptr-put-u64! d i word) (set! i (+ i 1)))
        (ptr-put-u64! e 0 word)))
    (let-mv ((d (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf v8 a 0 0 0)
      (let ((i i64 0))
        (while (< i n) (ptr-put-u8! d i (bit-and v 255)) (set! i (+ i 1))))))
  (return))
;; Clear n bytes.
(def- clear ((a i64) (n i64)) -> void (call-leaf fill-bytes a 0 n) (return))
;; Clear a stack record, whose address may not escape. Those records are whole words
;; and aligned for them, as the word fields read back out of them already need.
(def- clear-b ((p (ptr u8 mut) :borrowed) (n i64)) -> void
  (let ((i i64 0))
    (while (<= (+ i 8) n) (call-leaf put64-b p i 0) (set! i (+ i 8)))
    (while (< i n) (ptr-put-u8! p i 0) (set! i (+ i 1))))
  (return))

;; A record at an address. The runtime's own helpers take addresses for every record but
;; the first, because a checked leaf may not take two pointers that could be one span, and
;; nearly everything here lives in the same slab.
(def- as-ptr ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- ptr-of ((a i64)) -> (ptr u8 mut)
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as-ptr a) (return p)))

(def- v8 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u8 mut) (ptr u8 mut)) (return (values a b)))
(def- v16 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u16 mut) (ptr u16 mut)) (return (values a b)))
(def- v32 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u32 mut) (ptr u32 mut)) (return (values a b)))
(def- v64 ((a i64) (b i64) (x i64) (y i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))
;; The same fields by address. A derived pointer local would carry a range check to
;; every call, and nearly every record here is in the slab; stack records use -b above.
(def- get8 ((a i64) (off i64)) -> i64 (if (= a 0) (return (udiv 1 0))) (let-mv ((q (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf v8 (+ a off) 0 0 0) (return (ptr-load-u8 q 0))))
(def- get16 ((a i64) (off i64)) -> i64 (if (= a 0) (return (udiv 1 0))) (let-mv ((q (ptr u16 mut)) (z (ptr u16 mut))) (call-leaf v16 (+ a off) 0 0 0) (return (ptr-load-u16 q 0))))
(def- get32 ((a i64) (off i64)) -> i64 (if (= a 0) (return (udiv 1 0))) (let-mv ((q (ptr u32 mut)) (z (ptr u32 mut))) (call-leaf v32 (+ a off) 0 0 0) (return (ptr-load-u32 q 0))))
(def- gi32 ((a i64) (off i64)) -> i64 (return (sar (shl (call-leaf get32 a off) 32) 32)))
(def- get64 ((a i64) (off i64)) -> i64 (if (= a 0) (return (udiv 1 0))) (let-mv ((q (ptr u64 mut)) (z (ptr u64 mut))) (call-leaf v64 (+ a off) 0 0 0) (return (ptr-load-u64 q 0))))
(def- getw ((a i64) (off i64)) -> i64 (return (if (= (sizeof RtWord) 8) (call-leaf get64 a off) (call-leaf get32 a off))))
(def- put8 ((a i64) (off i64) (v i64)) -> void (if (= a 0) (call-leaf get8 a 0)) (let-mv ((q (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf v8 (+ a off) 0 0 0) (ptr-put-u8! q 0 (bit-and v 255))) (return))
(def- put16 ((a i64) (off i64) (v i64)) -> void (if (= a 0) (call-leaf get8 a 0)) (let-mv ((q (ptr u16 mut)) (z (ptr u16 mut))) (call-leaf v16 (+ a off) 0 0 0) (ptr-put-u16! q 0 (bit-and v 65535))) (return))
(def- put32 ((a i64) (off i64) (v i64)) -> void (if (= a 0) (call-leaf get8 a 0)) (let-mv ((q (ptr u32 mut)) (z (ptr u32 mut))) (call-leaf v32 (+ a off) 0 0 0) (ptr-put-u32! q 0 (bit-and v 4294967295))) (return))
(def- put64 ((a i64) (off i64) (v i64)) -> void (if (= a 0) (call-leaf get8 a 0)) (let-mv ((q (ptr u64 mut)) (z (ptr u64 mut))) (call-leaf v64 (+ a off) 0 0 0) (ptr-put-u64! q 0 v)) (return))
(def- putw ((a i64) (off i64) (v i64)) -> void (if (= (sizeof RtWord) 8) (call-leaf put64 a off v) (call-leaf put32 a off v)) (return))

;; Copy n bytes between spans that do not overlap, as am_memcpy requires, a word at
;; a time through the same unaligned views fill-bytes uses. The last word loads first and
;; overlaps the ones before it, so no span of eight bytes or more ends in bytes. The
;; codec leaf copies its packets this way too, for the same reason.
(def- copy-at ((dst i64) (src i64) (n i64)) -> void
  (if (>= n 8)
    (let-mv ((d (ptr u64 mut)) (s (ptr u64 mut))) (call-leaf v64 dst src 0 0)
      (let-mv ((e (ptr u64 mut)) (r (ptr u64 mut))) (call-leaf v64 (- (+ dst n) 8) (- (+ src n) 8) 0 0)
        (let ((last i64 (ptr-load-u64 r 0)) (i i64 0) (w i64 (shr n 3)))
          (while (<= (+ i 4) w)
            (ptr-put-u64! d i (ptr-load-u64 s i)) (ptr-put-u64! d (+ i 1) (ptr-load-u64 s (+ i 1)))
            (ptr-put-u64! d (+ i 2) (ptr-load-u64 s (+ i 2))) (ptr-put-u64! d (+ i 3) (ptr-load-u64 s (+ i 3)))
            (set! i (+ i 4)))
          (while (< i w) (ptr-put-u64! d i (ptr-load-u64 s i)) (set! i (+ i 1)))
          (ptr-put-u64! e 0 last))))
    (let-mv ((d (ptr u8 mut)) (s (ptr u8 mut))) (call-leaf v8 dst src 0 0)
      (let ((i i64 0))
        (while (< i n) (ptr-put-u8! d i (ptr-load-u8 s i)) (set! i (+ i 1))))))
  (return))

;; Copy the slab configuration, the one span that may be a stack record whose address
;; may not escape and whose alignment is only a configuration's. Bytecode and the Wasm
;; memory helpers hold plain addresses, so they copy through copy-at above.
(def- copy ((dst i64) (s (ptr u8) :borrowed) (n i64)) -> void
  (let-mv ((d (ptr u8 mut)) (z (ptr u8 mut))) (call-leaf v8 dst 0 0 0)
    (let ((i i64 0))
      (while (< i n) (ptr-put-u8! d i (ptr-load-u8 s i)) (set! i (+ i 1)))))
  (return))

;;; The leaves and codecs the runtime orders.

(extern-c c-vp-admit ((e @SIZE_T@) (en i64) (v @SIZE_T@) (vn i64) (r @SIZE_T@) (rn i64) (tree i64)) -> i64
          "am_core_s_vp_admit")
(extern-c c-batch-route ((a @SIZE_T@) (an i64) (h (ptr u8)) (hn i64) (e @SIZE_T@) (en i64)) -> i64 "am_core_s_batch_route")
(extern-c c-async ((s @SIZE_T@) (n i64) (count i64) (kind i64) (id i64) (retire i64)) -> i64 "am_core_s_async")
(extern-c c-table-cap ((count i64) (mincap i64)) -> i64 "am_core_s_table_cap")
(extern-c c-measure-replies ((q @SIZE_T@) (qn i64) (r @SIZE_T@) (rn i64)) -> i64 "am_core_s_measure_replies")
(extern-c c-turn-begin ((a @SIZE_T@) (an i64) (turn @SIZE_T@) (tn i64) (kind i64)) -> i64 "am_core_s_turn_begin")
(extern-c c-turn-guard ((a @SIZE_T@) (an i64) (turn @SIZE_T@) (tn i64) (op i64) (token u64) (mode i64)) -> i64
          "am_core_s_turn_guard")
(extern-c c-turn-commit ((a @SIZE_T@) (an i64) (turn @SIZE_T@) (tn i64) (n @SIZE_T@) (nn i64)
                         (s @SIZE_T@) (sn i64)) -> i64 "am_core_s_turn_commit")
(extern-c c-turn-finish ((a @SIZE_T@) (an i64) (turn @SIZE_T@) (tn i64)) -> i64 "am_core_s_turn_finish")
(extern-c c-scroll-candidate ((turn @SIZE_T@) (tn i64) (tree @SIZE_T@) (n i64) (id i64) (gen i64) (seq i64)) -> i64
          "am_core_s_scroll_candidate")
(extern-c c-scroll-window ((n @SIZE_T@) (nn i64) (s @SIZE_T@) (sn i64) (raw i64) (is-sv i64) (out (ptr u8 mut))) -> i64
          "am_core_s_scroll_window")
(extern-c c-event-route ((a @SIZE_T@) (an i64) (e @SIZE_T@) (en i64) (ui i64)) -> i64 "am_core_s_event_route")
(extern-c c-rec-run ((m @SIZE_T@) (n i64) (r (ptr u8 mut))) -> i64 "am_rec_s_run")
(extern-c c-rec-window ((m @SIZE_T@) (n i64) (q i64) (p i64) (y i64) (gen i64)) -> i64 "am_rec_s_window")
(extern-c c-rec-header ((m @SIZE_T@) (n i64) (p i64) (full i64) (epoch i64) (seq i64) (ops i64)) -> i64 "am_rec_s_header")
(extern-c c-layout-run ((m @SIZE_T@) (n i64) (job @SIZE_T@) (work @SIZE_T@) (rc i64) (v i64)) -> i64
          "am_layout_s_run")
(extern-c c-layout-insert ((m @SIZE_T@) (n i64) (k0 i64) (k1 i64) (from i64) (w i64) (h i64)) -> i64 "am_layout_s_insert")
(extern-c c-gc ((s @SIZE_T@) (n i64) (base i64) (root i64) (nur i64) (old i64) (from i64) (out @SIZE_T@)) -> i64
          "am_rt_s_gc")
(extern-c c-slab-valid ((cfg (ptr u8)) (limit (ptr u8)) (dev i64)) -> i64 "am_rt_s_slab_valid")
(extern-c c-slab-plan ((s @SIZE_T@) (n i64) (base i64) (cfg (ptr u8)) (size i64) (skip i64)) -> i64 "am_rt_s_slab_plan")
(extern-c c-lists ((n @SIZE_T@) (nn i64) (f (ptr u8 mut)) (fn i64)) -> i64 "am_rt_s_lists")
(extern-c c-index ((h @SIZE_T@) (hn i64) (k @SIZE_T@) (kn i64) (stride i64) (n i64) (step i64)
                   (f (ptr u8)) (fn i64)) -> i64 "am_rt_s_index")
(extern-c c-native ((s @SIZE_T@) (n @SIZE_T@)) -> i32 "am_rt_s_native")
(extern-c c-amef-begin ((w @SIZE_T@) (buf @SIZE_T@) (cap u32)) -> void "am_amef_begin")
(extern-c c-amef-add ((w @SIZE_T@) (id u32) (kind u32) (p @SIZE_T@) (n u32)) -> i32 "am_amef_add")
(extern-c c-amef-finish ((w @SIZE_T@) (epoch u32)) -> void "am_amef_finish")
(extern-c c-events ((profile u32) (buf @SIZE_T@) (n @SIZE_T@) (hdr (ptr u8 mut)) (recs @SIZE_T@) (max u32)) -> i32
          "am_amev_decode_profile")
(extern-c c-ammr-header ((buf @SIZE_T@) (n @SIZE_T@) (round (ptr u32 mut)) (token (ptr u64 mut))
                         (gen (ptr u32 mut)) (count (ptr u32 mut))) -> i32 "am_ammr_parse_header")
(extern-c c-schema-check ((d @SIZE_T@) (n u32)) -> i32 "am_schema_check")
(extern-c c-schema-hash ((d @SIZE_T@) (n u32)) -> u64 "am_schema_hash")
(extern-c c-conforms ((ctx @SIZE_T@) (v u64) (d @SIZE_T@) (n u32)) -> i32 "am_state_conforms")
(extern-c c-mk-str ((ctx @SIZE_T@) (s @SIZE_T@) (n u32) (err (ptr u32 mut))) -> u64 "am_rt_mk_str")
(extern-c c-mk-struct ((ctx @SIZE_T@) (tag u32) (f (ptr u8)) (n u32) (err (ptr u32 mut))) -> u64 "am_rt_mk_struct")

;;; Places in an app, and the views the leaves take. The committed view runs from
;;; code_active through turn_state, which is 2172 bytes. The turn view stops before ef and
;;; the record view before str, so neither covers a pointer.

;; The turn, the execution context and code slot i of an app.
(def- turn ((app i64)) -> i64 (return (+ app (offsetof AmApp turn))))
(def- ctx-of ((app i64)) -> i64 (return (+ app (offsetof AmApp ctx))))
(def- code ((app i64) (i i64)) -> i64
  (return (+ app (+ (offsetof AmApp code) (* i (sizeof AmCodeSlot))))))
;; The active code slot, and the one this turn stages.
(def- active ((app i64)) -> i64
  (return (call-leaf code app (call-leaf c32 app (- (offsetof AmApp code_active) (offsetof AmApp code_active))))))
(def- staged ((app i64)) -> i64
  (return (call-leaf code app (call-leaf get32 (call-leaf turn app) (offsetof AmTurn staged_code_slot)))))
;; Arena i of a pair at off, and the buffer of tree i.
(def- arena ((app i64) (off i64) (i i64)) -> i64
  (return (+ app (+ off (* i (sizeof AmArena))))))
(def- tree-at ((app i64) (i i64)) -> i64
  (return (call-leaf getw app (+ (offsetof AmApp tree_buf) (* i (sizeof RtWord))))))
;; The committed view of an app.
(def- comm ((app i64)) -> i64 (return (+ app (offsetof AmApp code_active))))
;; The slab's size in bytes.
(def- slab-n ((app i64)) -> i64 (return (call-leaf getw app (offsetof AmApp slab_bytes))))
;; Reset an arena, and read or set how much of it is used.
(def- areset ((a i64)) -> void (call-leaf putw a (offsetof AmArena used) 0) (return))
(def- a-used ((a i64)) -> i64 (return (call-leaf getw a (offsetof AmArena used))))
;; One statistic, and the active old space's used bytes.
(def- stat32 ((app i64) (o i64) (v i64)) -> void (call-leaf put32 app (+ (offsetof AmApp stats) o) v) (return))
(def- old-n ((app i64)) -> i64
  (return (call-leaf a-used (call-leaf arena app (offsetof AmApp old_gen) (call-leaf c32 app (- (offsetof AmApp old_active) (offsetof AmApp code_active)))))))
;; Clear both envelopes.
(def- env ((patch i64) (measure i64)) -> void
  (call-leaf clear patch (sizeof AmPatchEnvelope))
  (call-leaf clear measure (sizeof AmMeasureEnvelope)) (return))

;; The committed tree, and one app arena reset or measured.
(def- tree ((app i64)) -> i64 (return (call-leaf tree-at app (call-leaf c32 app (- (offsetof AmApp tree_active) (offsetof AmApp code_active))))))
(def- reset ((app i64) (o i64)) -> void (call-leaf areset (+ app o)) (return))
(def- used ((app i64) (o i64)) -> i64 (return (call-leaf a-used (+ app o))))

;; Fields from code_active on, whose app offsets are large.
(def- c8 ((a i64) (o i64)) -> i64 (return (call-leaf get8 a (+ o (offsetof AmApp code_active)))))
(def- c32 ((a i64) (o i64)) -> i64 (return (call-leaf get32 a (+ o (offsetof AmApp code_active)))))
(def- c64 ((a i64) (o i64)) -> i64 (return (call-leaf get64 a (+ o (offsetof AmApp code_active)))))
(def- pc8 ((a i64) (o i64) (v i64)) -> void (call-leaf put8 a (+ o (offsetof AmApp code_active)) v) (return))
(def- pc32 ((a i64) (o i64) (v i64)) -> void (call-leaf put32 a (+ o (offsetof AmApp code_active)) v) (return))
(def- pc64 ((a i64) (o i64) (v i64)) -> void (call-leaf put64 a (+ o (offsetof AmApp code_active)) v) (return))

;; Turn fields from consumed_count on, behind the pending async array, and the event records.
(def- t8 ((a i64) (o i64)) -> i64 (return (call-leaf get8 a (+ o (offsetof AmTurn consumed_count)))))
(def- t32 ((a i64) (o i64)) -> i64 (return (call-leaf get32 a (+ o (offsetof AmTurn consumed_count)))))
(def- pt8 ((a i64) (o i64) (v i64)) -> void (call-leaf put8 a (+ o (offsetof AmTurn consumed_count)) v) (return))
(def- pt32 ((a i64) (o i64) (v i64)) -> void (call-leaf put32 a (+ o (offsetof AmTurn consumed_count)) v) (return))
(def- evr ((app i64)) -> i64 (return (+ app (offsetof AmApp ev_recs))))
;; Scratch words no engine call crosses: the interpreter state, idle outside an invoke.
(def- work-buf ((app i64)) -> i64 (return (+ app (offsetof AmApp vm_state))))
;; No scratch lives in the patch buffer: a configuration may give it only the 20 bytes of a header, and a
;; turn that can't fit its patch still may not write past it. Headers, indexes and engine arguments are
;; stack words, as they were in C.

;; The capability mask of a profile: 31 for legacy and Wave 3, 63 for UI, and 0 for none.
(def- caps ((p i64)) -> i64 (return (cond ((u< p 2) 31) ((= p 2) 63) (t 0))))
;; Keep the first error in a context, and return it.
(def- fail ((ctx i64) (err i64)) -> i64
  (if (and (!= ctx 0) (= (call-leaf gi32 ctx (offsetof AmExecCtx trap)) 0))
    (call-leaf put32 ctx (offsetof AmExecCtx trap) err))
  (return err))

;; The object of a value if its header and payload lie in one of the context's arenas and
;; fit the tag, and null otherwise: am_val_obj. A string is 2, a vector 3 with whole words,
;; a struct 4 with a field count that matches its payload, a view node 5 of at least a
;; record, and a pair 6 of two words.
(def- obj ((ctx i64) (v i64) (tag i64)) -> i64
  (if (!= (bit-and v 7) tag) (return 0))
  (let* ((addr i64 (if (= (sizeof RtWord) 8) (bit-and v -8) (bit-and (bit-and v -8) 4294967295)))
         (i i64 0) (n i64 (call-leaf get32 ctx (offsetof AmExecCtx nspaces)))
         (space i64 0) (off i64 0) (used i64 0))
    (while (and (< i n) (= space 0))
      (let ((s i64 (call-leaf getw ctx (+ (offsetof AmExecCtx spaces) (* i (sizeof RtWord))))))
        (if (!= s 0)
          (let* ((base i64 (call-leaf getw s (offsetof AmArena base)))
                 (u i64 (call-leaf a-used s)) (o i64 (- addr base)))
            (if (and (!= base 0) (u>= u 8) (u<= o (- u 8)))
              (progn (set! space s) (set! off o) (set! used u))))))
      (set! i (+ i 1)))
    (if (= space 0) (return 0))
    (let* ((h i64 addr)
           (n2 i64 (call-leaf get32 h (offsetof AmObjHdr payload_len))))
      (if (or (!= (call-leaf get8 h (offsetof AmObjHdr kind_tag)) tag)
              (!= (call-leaf get8 h (offsetof AmObjHdr arena_id)) (call-leaf get8 space (offsetof AmArena arena_id)))
              (u> n2 (- (- used off) 8))
              (and (= tag 3) (!= (bit-and n2 7) 0))
              (and (= tag 6) (!= n2 16))
              (and (= tag 5) (< n2 (- (sizeof AmVNodeObj) 8))))
        (return 0))
      (if (and (= tag 4) (or (< n2 8) (!= (+ (* (call-leaf get32 h (offsetof AmStructObj field_count)) 8) 8) n2)))
        (return 0))
      (return h))))

;;; Slab tiers, plan and app lifecycle.

;; Frozen: hosts and their recorded patches depend on every tier. Alien-S names a static in
;; lower case and keeps it hidden, so am_runtime.h points the C names at these objects.
(static-data am_slab_max (array u32 17)
  (4194304 4194304 16777216 8388608 4194304 262144 6291456 1048576 16384 8192 2097152 4194304 4194304 65536 65536 3145728 262144)
  @AM_RT_RO@ :export)
;; 908,096 bytes on LP64 in release and 940,864 in dev.
(static-data am_slab_widget (array u32 17)
  (32768 16384 32768 32768 32768 12288 24576 16384 128 64 16384 32768 32768 512 512 32768 4096) @AM_RT_RO@ :export)
(static-data am_slab_compact (array u32 17)
  (131072 65536 131072 131072 65536 16384 98304 65536 512 256 65536 131072 131072 2048 2048 262144 32768) @AM_RT_RO@ :export)
;; The tree holds only the visible rows of a list, so 384 KiB, or about 2,600 nodes, serves any AM_MAX_LAZY_ROWS.
(static-data am_slab_feed (array u32 17)
  (262144 262144 524288 393216 196608 32768 393216 131072 2048 1024 131072 393216 262144 4096 4096 262144 32768)
  @AM_RT_RO@ :export)

;; Copy the largest tier out, because a static's address may not reach a C call on a native
;; target, where nothing would keep that call from writing through it.
(def- max ((b (ptr u8 mut) :borrowed)) -> void
  (let ((i i64 0))
    (while (< i 17) (call-leaf put32-b b (* i 4) (table-ref am_slab_max i)) (set! i (+ i 1))))
  (return))

;; 1 if a configuration is one the planner can carve.
(def- cfg-ok ((cfg (ptr u8) :borrowed)) -> i64
  (alloca-fixed m (array u8 68)
    (call-leaf max m)
    (return (if (= (c-slab-valid cfg m @AM_RT_DEV@) 0) 0 1))))

;; Whether cfg is a valid slab configuration for this build.
(def am_slab_config_valid ((cfg (ptr u8))) -> u32 (return (call-leaf cfg-ok cfg)))

;; Compute the slab size and, when app is there, carve every buffer behind it. cfg must be
;; valid and the app clear. The mask names the rows of the plan that a build leaves out: the
;; reload buffer, and all that serves only bytecode.
(def- mask () -> i64 (return (+ (if (= @AM_RT_AOT@ 1) 0x1e718000 0) (if (= @AM_RT_DEV@ 0) 131072 0))))
(def- size ((cfg (ptr u8) :borrowed)) -> i64
  (return (c-slab-plan 0 0 0 cfg (sizeof AmApp) (call-leaf mask))))

;; The bytes a configuration needs, or 0 for one this build does not admit.
(def- bytes-for ((cfg (ptr u8) :borrowed) (addr i64)) -> i64
  (return (if (= (call-leaf tier-ok cfg addr) 0) 0 (call-leaf size cfg))))
(def am_app_required_bytes_for ((cfg (ptr u8))) -> usize
  (return (call-leaf bytes-for cfg (ptr-addr cfg))))

;; The bytes the largest tier needs.
(def am_app_required_bytes () -> usize
  (alloca-fixed m (array u8 68)
    (call-leaf max m)
    (return (call-leaf size m))))

;; Start an app in clear memory the caller or the allocator supplied. free-addr is the
;; allocator's free, or 0 for caller memory, which destroy never frees.
(def- init-in ((profile i64) (cfg (ptr u8) :borrowed) (cfg-addr i64) (mem-addr i64) (n i64) (policy i64) (owns i64) (free-addr i64))
  -> (ptr u8 mut)
  (let ((mem i64 mem-addr))
  (if (or (u> profile 2) (= (call-leaf tier-ok cfg cfg-addr) 0) (= mem 0)
          (!= (bit-and mem 15) 0))
    (return (null-ptr (ptr u8 mut))))
  (let ((need i64 (call-leaf size cfg)))
    (if (u< n need) (return (null-ptr (ptr u8 mut))))
    (call-leaf clear mem (sizeof AmApp))
    (call-leaf copy (+ mem (offsetof AmApp cfg)) cfg (sizeof AmSlabConfig))
    (call-leaf put32 mem (offsetof AmApp mcache_mask) (- (call-leaf get32-b cfg (offsetof AmSlabConfig mcache_slots)) 1))
    (call-leaf putw mem (offsetof AmApp slab_bytes) need)
    (c-slab-plan (bit-and mem-addr @AM_RT_ADDR_MASK@) (sizeof AmApp) mem-addr cfg (sizeof AmApp) (call-leaf mask))
    (call-leaf put32 mem (offsetof AmApp magic) 1346456897)
    (call-leaf pc8 mem (- (offsetof AmApp profile) (offsetof AmApp code_active)) profile)
    (call-leaf put32 mem (offsetof AmApp host_policy_mask) policy)
    (call-leaf putw mem (offsetof AmApp owner_tid) (call-leaf am_current_tid))
    (call-leaf put32 mem (offsetof AmApp busy) 0)
    (call-leaf put8 mem (offsetof AmApp owns_slab) owns)
    (call-leaf putw mem (offsetof AmApp slab) mem-addr)
    (call-leaf putw mem (offsetof AmApp slab_free) free-addr)
    (call-leaf clear (call-leaf getw mem (offsetof AmApp mcache))
                         (* (call-leaf get32-b cfg (offsetof AmSlabConfig mcache_slots)) (sizeof AmMEntry)))
    (call-leaf clear (call-leaf tree-at mem 0) (sizeof AmTreeHdr))
    (call-leaf clear (call-leaf tree-at mem 1) (sizeof AmTreeHdr))
    (call-leaf pc64 mem (- (offsetof AmApp next_view_epoch) (offsetof AmApp code_active)) 4294967297)
    (call-leaf put32 mem (+ (offsetof AmApp committed_vp) (offsetof AmViewport scale)) 16)
    (call-leaf pc64 mem (- (offsetof AmApp committed_state) (offsetof AmApp code_active)) 1)
    (call-leaf pc32 mem (- (offsetof AmApp next_effect_id) (offsetof AmApp code_active)) 1)
    (call-leaf pc8 mem (- (offsetof AmApp force_full_reset) (offsetof AmApp code_active)) 1)
    (call-leaf pc64 mem (- (offsetof AmApp next_token) (offsetof AmApp code_active)) 1)
    (call-leaf ctx mem 0)
    (return (call-leaf ptr-of mem)))))

;; Start a legacy app of the largest tier in caller memory.
(def am_app_create_in_buffer ((mask u32) (buf (ptr u8 mut)) (n usize)) -> (ptr u8 mut)
  (alloca-fixed m (array u8 68)
    (call-leaf max m)
    (return (call-leaf init-in 0 m 0 (ptr-addr buf) n mask 0 0))))

;; Start an app of one profile in caller memory, with the configuration given.
(def am_app_init_with_config_profile ((profile u32) (mask u32) (slab (ptr u8 mut)) (n usize) (cfg (ptr u8)))
  -> (ptr u8 mut)
  (return (call-leaf init-in profile cfg (ptr-addr cfg) (ptr-addr slab) n mask 0 0)))

;; The same for the legacy profile.
(def am_app_init_with_config ((mask u32) (slab (ptr u8 mut)) (n usize) (cfg (ptr u8))) -> (ptr u8 mut)
  (return (call-leaf init-in 0 cfg (ptr-addr cfg) (ptr-addr slab) n mask 0 0)))

;; Allocate an app of one profile through this build's allocator, if it has one.
(def am_app_create_with_config_profile ((profile u32) (mask u32) (cfg (ptr u8))) -> (ptr u8 mut)
  (return (call-leaf rt-create profile mask cfg (ptr-addr cfg))))

;; The same for the legacy profile.
(def am_app_create_with_config ((mask u32) (cfg (ptr u8))) -> (ptr u8 mut)
  (return (call-leaf rt-create 0 mask cfg (ptr-addr cfg))))

;; Allocate a legacy app of the largest tier.
(def am_app_create ((mask u32)) -> (ptr u8 mut)
  (alloca-fixed m (array u8 68)
    (call-leaf max m)
    (return (call-leaf rt-create 0 mask m 0))))

;; The profile an app runs, or 0 for anything that is not an app.
(def am_app_profile ((app (ptr u8))) -> u32
  (return (if (and (not (ptr-null? app)) (= (call-leaf get32 (ptr-addr app) (offsetof AmApp magic)) 1346456897))
            (call-leaf c8 (ptr-addr app) (- (offsetof AmApp profile) (offsetof AmApp code_active))) 0)))

;; Only the owner destroys an app, and not from within a call.
(def am_app_destroy ((app (ptr u8 mut))) -> void
  (if (= (call-leaf am_app_enter app) 0)
    (progn
      (call-leaf put32 (ptr-addr app) (offsetof AmApp magic) 0)
      (call-leaf rt-slab-free (ptr-addr app))))
  (return))

;; Ask the turn leaf whether an operation may run now: 0 idle, 1 measure, 2 commit, 3 abort.
(def- guard ((app i64) (op i64) (token i64) (mode i64)) -> i64
  (return (c-turn-guard (bit-and (call-leaf comm app) @AM_RT_ADDR_MASK@) 2172 (bit-and (+ app (offsetof AmApp turn)) @AM_RT_ADDR_MASK@) (offsetof AmTurn ef) op token mode)))

;; Whether the app is idle, so a new turn or a load may start.
(def am_app_guard_turn ((app (ptr u8 mut))) -> i32 (return (call-leaf guard (ptr-addr app) 0 0 0)))

;;; Execution context and engine dispatch. Every engine entrypoint allocates only from the
;;; per-turn frame arena. The nurseries, old spaces and code strings are read-only sources
;;; of the GC, so a write there would move live values and defeat rollback. ctx-gen
;;; alone sets the context's arena, and engine checks it.

;; Point a context at the frame arena, nursery sn, old space so and the strings of a loaded slot.
(def- ctx-gen ((app i64) (ctx-addr i64) (slot-addr i64) (sn i64) (so i64)) -> void
  (let* ((ctx i64 ctx-addr) (slot i64 slot-addr)
         (frame i64 (+ app (offsetof AmApp frame)))
         (loaded i64 (if (and (!= slot 0) (!= (call-leaf get8 slot (offsetof AmCodeSlot loaded)) 0)) 1 0))
         (spaces i64 (offsetof AmExecCtx spaces)) (w i64 (sizeof RtWord)))
    (call-leaf putw ctx (offsetof AmExecCtx app) app)
    (call-leaf putw ctx (offsetof AmExecCtx arena) frame)
    (call-leaf putw ctx spaces frame)
    (call-leaf putw ctx (+ spaces w) (call-leaf arena app (offsetof AmApp nursery) sn))
    (call-leaf putw ctx (+ spaces (* w 2)) (call-leaf arena app (offsetof AmApp old_gen) so))
    (if (= loaded 1) (call-leaf putw ctx (+ spaces (* w 3)) (+ slot (offsetof AmCodeSlot str_arena))))
    (call-leaf put32 ctx (offsetof AmExecCtx nspaces) (+ 3 loaded))
    (call-leaf put32 ctx (offsetof AmExecCtx cap_mask)
                     (if (= slot 0) 0
                       (bit-and (call-leaf get32 slot (offsetof AmCodeSlot cap_mask))
                                (call-leaf get32 app (offsetof AmApp host_policy_mask)))))
    (call-leaf putw ctx (offsetof AmExecCtx code_slot) (if (= loaded 1) slot 0))
    (return)))

;; Point a context at the committed spaces and one code slot, or no slot.
(def am_ctx_setup ((app (ptr u8 mut)) (ctx (ptr u8 mut)) (slot (ptr u8 mut))) -> void
  (let ((a i64 (ptr-addr app)))
  (call-leaf ctx-gen a (ptr-addr ctx) (ptr-addr slot) (call-leaf c32 a (- (offsetof AmApp state_active) (offsetof AmApp code_active)))
             (call-leaf c32 a (- (offsetof AmApp old_active) (offsetof AmApp code_active))))
  (return)))

;; Point the app's own context at the committed spaces and the slot at an address, or none.
(def- ctx ((app i64) (slot i64)) -> void
  (call-leaf ctx-gen app (call-leaf ctx-of app) slot
                       (call-leaf c32 app (- (offsetof AmApp state_active) (offsetof AmApp code_active)))
                       (call-leaf c32 app (- (offsetof AmApp old_active) (offsetof AmApp code_active)))) (return))

;; Post-staging spaces: the frame, the staged nursery and old space, and the staged code.
(def- ctx-staged ((app i64)) -> void
  (let ((turn i64 (call-leaf turn app)))
    (call-leaf ctx-gen app (call-leaf ctx-of app) (call-leaf staged app)
                       (bit-xor (call-leaf c32 app (- (offsetof AmApp state_active) (offsetof AmApp code_active)))
                                (if (= (call-leaf get8 turn (offsetof AmTurn state_changed)) 0) 0 1))
                       (bit-xor (call-leaf c32 app (- (offsetof AmApp old_active) (offsetof AmApp code_active)))
                                (if (= (call-leaf get8 turn (offsetof AmTurn compacted)) 0) 0 1))) (return)))

;; Whether loaded code can render a list row. The Wasm app module says so in its metadata,
;; because the core imports its functions and holds no table of them.
(def- has-row ((slot i64)) -> i64
  (if (= (call-leaf get8 slot (offsetof AmCodeSlot loaded)) 0) (return 0))
  (if (= @AM_RT_WASM_AOT@ 1) (return (call-leaf get8 slot (offsetof AmCodeSlot aot_has_render_row))))
  (return
    (cond
      ((!= (call-leaf get8 slot (offsetof AmCodeSlot is_aot)) 0)
       (if (= (call-leaf getw (call-leaf getw slot (offsetof AmCodeSlot aot)) (offsetof AmAotVTable fn_render_row)) 0) 0 1))
      ((= (call-leaf get16 slot (+ (offsetof AmCodeSlot hdr) (offsetof AmBcHeader entry_render_row))) 65535)
       0)
      (t 1))))

;; Whether loaded code can render a list row, for the layout and the hosts.
(def am_engine_has_render_row ((slot (ptr u8))) -> u32 (return (call-leaf has-row (ptr-addr slot))))

;; Run one engine operation on up to three arguments: 0 init, 1 update, 2 view, 3 migrate
;; and 4 a list row. A positive status or a trap of the context is an error too. The
;; variant's engine-run answers -1000 for bytecode with no such entry, which C refused
;; before it touched the call depth.
(def- engine ((app i64) (outv i64) (slot-addr i64) (op i64) (a i64) (b i64) (c i64)) -> (values i64 i64)
  (let ((ctx i64 (call-leaf ctx-of app)) (slot i64 slot-addr) (out i64 outv))
    (if (= (call-leaf get8 slot (offsetof AmCodeSlot loaded)) 0) (return (values -1 out)))
    (set! out 1)
    (if (or (!= (call-leaf getw ctx (offsetof AmExecCtx arena)) (+ app (offsetof AmApp frame)))
            (!= (call-leaf get8 (call-leaf getw ctx (offsetof AmExecCtx arena)) (offsetof AmArena arena_id)) 0))
      (return (values -1 out)))
    (let-mv ((rc i64) (out i64)) (call-leaf engine-run app out slot-addr op a b c)
      (if (= rc -1000) (return (values -10 out)))
      (call-leaf put32 ctx (offsetof AmExecCtx depth) 0)
      (return (values (cond ((= rc 0) (call-leaf gi32 ctx (offsetof AmExecCtx trap)))
                            ((> rc 0) -1)
                            (t rc)) out)))))

;; One engine operation for a C caller, through its out slot.
(def- eng-out ((app i64) (out (ptr u64 mut) :borrowed) (slot i64) (op i64) (a i64) (b i64) (c i64)) -> i64
  (let-mv ((rc i64) (v i64)) (call-leaf engine app (call-leaf out-get out) slot op a b c)
    (call-leaf out out v) (return rc)))

;; The engine's entrypoints, each with the arguments its app function takes.
(def am_engine_init ((app (ptr u8 mut)) (slot (ptr u8 mut)) (out (ptr u64 mut))) -> i32
  (return (call-leaf eng-out (ptr-addr app) out (ptr-addr slot) 0 0 0 0)))
(def am_engine_update ((app (ptr u8 mut)) (slot (ptr u8 mut)) (state u64) (ev u64) (out (ptr u64 mut))) -> i32
  (return (call-leaf eng-out (ptr-addr app) out (ptr-addr slot) 1 state ev 0)))
(def am_engine_view ((app (ptr u8 mut)) (slot (ptr u8 mut)) (state u64) (out (ptr u64 mut))) -> i32
  (return (call-leaf eng-out (ptr-addr app) out (ptr-addr slot) 2 state 0 0)))
(def am_engine_migrate ((app (ptr u8 mut)) (slot (ptr u8 mut)) (amst u64) (hex u64) (out (ptr u64 mut))) -> i32
  (return (call-leaf eng-out (ptr-addr app) out (ptr-addr slot) 3 amst hex 0)))

;; Render one list row, which has to come back as a view node.
(def- render-row ((app i64) (slot i64) (state i64) (list-id i64) (idx i64) (outv i64)) -> (values i64 i64)
  (if (= (call-leaf has-row slot) 0) (return (values -12 outv)))
  (let-mv ((rc i64) (v i64)) (call-leaf engine app outv slot 4 state list-id idx)
    (return (values (if (and (= rc 0) (!= (bit-and v 7) 5)) -1 rc) v))))

;; Render one list row for a caller outside the layout.
(def am_engine_render_row ((app (ptr u8 mut)) (slot (ptr u8 mut)) (state u64) (list-id u32) (idx u32)
                           (out (ptr u64 mut))) -> i32
  (let-mv ((rc i64) (v i64)) (call-leaf render-row (ptr-addr app) (ptr-addr slot) state list-id idx (call-leaf out-get out))
    (call-leaf out out v) (return rc)))

;; Clear the forwarding tables a collection reads. An AOT-only build has one code slot, and
;; only a compaction reads the old space's table, a word for every two bytes of it.
(def- clear-fwd ((app i64) (src-addr i64) (compacted i64)) -> void
  (call-leaf clear (call-leaf getw app (offsetof AmApp fwd_frame))
             (call-leaf used app (offsetof AmApp frame)))
  (call-leaf clear (call-leaf getw app (offsetof AmApp fwd_nursery))
             (call-leaf a-used (call-leaf arena app (offsetof AmApp nursery)
                                                      (call-leaf c32 app (- (offsetof AmApp state_active) (offsetof AmApp code_active))))))
  (call-leaf clear (call-leaf getw app (offsetof AmApp fwd_code))
             (call-leaf a-used (+ (call-leaf code app 0) (offsetof AmCodeSlot str_arena))))
  (if (= @AM_RT_AOT@ 0)
    (call-leaf clear (call-leaf getw app (+ (offsetof AmApp fwd_code) (sizeof RtWord)))
               (call-leaf a-used (+ (call-leaf code app 1) (offsetof AmCodeSlot str_arena)))))
  (if (= compacted 1)
    (call-leaf clear (call-leaf getw app (offsetof AmApp fwd_old)) (shr (call-leaf a-used src-addr) 1)))
  (return))

;; Stage a root in the inactive nursery and the old space. When that runs out of room or
;; leaves the old space more than 80% full, compact the old space into the inactive one
;; instead. A failure leaves both destinations as they were.
(def- gc-stage ((app i64) (root i64) (outv i64)) -> (values i64 i64)
  (let* ((turn i64 (call-leaf turn app)) (active i64 (call-leaf c32 app (- (offsetof AmApp state_active) (offsetof AmApp code_active))))
         (old-active i64 (call-leaf c32 app (- (offsetof AmApp old_active) (offsetof AmApp code_active))))
         (nur i64 (call-leaf arena app (offsetof AmApp nursery) (- 1 active)))
         (src i64 (call-leaf arena app (offsetof AmApp old_gen) old-active))
         (old i64 src) (from i64 (bit-or 33 (bit-or (shl 2 active) (shl 8 old-active)))) (rc i64 0) (out i64 outv))
    (call-leaf copyw src (offsetof AmArena used) turn (offsetof AmTurn old_watermark))
    (call-leaf put8 turn (offsetof AmTurn compacted) 0)
    (while (= 1 1)
      (let ((mark i64 (call-leaf a-used old)) (compacted i64 (call-leaf get8 turn (offsetof AmTurn compacted))))
        (call-leaf areset nur)
        (call-leaf clear-fwd app src compacted)
        (call-leaf bump32 app (offsetof AmApp gc_runs))
        ;; A stack out slot cannot spill to an extern, so the leaf writes the first
        ;; event record and the caller sees the root only on success.
        (set! rc (c-gc (bit-and app @AM_RT_ADDR_MASK@) (call-leaf slab-n app) app root (- nur app) (- old app) from (bit-and (call-leaf evr app) @AM_RT_ADDR_MASK@)))
        (if (= rc 0) (set! out (call-leaf get64 (call-leaf evr app) 0)))
        (if (= rc 0)
          (progn
            (call-leaf put32 app (+ (offsetof AmApp stats) (offsetof AmAppStats state_bytes_copied))
                       (+ (call-leaf a-used nur) (- (call-leaf a-used old) mark)))
            (if (u<= (* (call-leaf a-used old) 5) (* (call-leaf getw old (offsetof AmArena cap)) 4))
              (progn (call-leaf put8 turn (offsetof AmTurn state_changed) 1) (return (values 0 out))))
            (set! rc -7)))
        (call-leaf putw old (offsetof AmArena used) mark)
        (if (= compacted 1) (set! out 1))
        (if (or (!= rc -7) (= compacted 1))
          (progn
            (call-leaf areset nur)
            (call-leaf put8 turn (offsetof AmTurn compacted) 0)
            (return (values rc out))))
        (call-leaf bump32 app (offsetof AmApp gc_compactions))
        (set! old (call-leaf arena app (offsetof AmApp old_gen) (- 1 old-active)))
        (call-leaf areset old)
        (call-leaf put8 turn (offsetof AmTurn compacted) 1)))
    (return (values rc out))))

;; Stage a root for a caller outside the turn.
(def am_gc_stage_state ((app (ptr u8 mut)) (root u64) (out (ptr u64 mut))) -> i32
  (let-mv ((rc i64) (v i64)) (call-leaf gc-stage (ptr-addr app) root (call-leaf out-get out))
    (call-leaf out out v) (return rc)))

;;; Turn lifecycle.

;; Start a turn of one kind from the committed state, with a fresh fuel and work budget.
(def- begin ((app i64) (kind i64)) -> void
  (let* ((turn i64 (call-leaf turn app)) (ctx i64 (call-leaf ctx-of app)))
    (call-leaf clear turn (sizeof AmTurn))
    (c-turn-begin (bit-and (call-leaf comm app) @AM_RT_ADDR_MASK@) 2172 (bit-and turn @AM_RT_ADDR_MASK@) (offsetof AmTurn ef) kind)
    (call-leaf copy-at (+ turn (offsetof AmTurn measure_env_gen)) (+ app (offsetof AmApp committed_measure_env_gen)) (+ 4 (sizeof AmViewport)))
    (call-leaf copy-at (+ turn (offsetof AmTurn pending_async)) (+ app (offsetof AmApp pending_async))
               (* (call-leaf get32 turn (offsetof AmTurn pending_async_count)) (sizeof AmAsyncSlot)))
    (call-leaf putw turn (offsetof AmTurn old_watermark)
               (call-leaf a-used (call-leaf arena app (offsetof AmApp old_gen)
                                                         (call-leaf c32 app (- (offsetof AmApp old_active) (offsetof AmApp code_active))))))
    (call-leaf reset app (offsetof AmApp frame))
    (call-leaf reset app (offsetof AmApp scratch))
    (call-leaf put64 app (offsetof AmApp mreq_count) 0)
    (call-leaf pc32 app (- (offsetof AmApp staged_effect_len) (offsetof AmApp code_active)) 0)
    (call-leaf put64 ctx (offsetof AmExecCtx fuel) 500000)
    (call-leaf put64 ctx (offsetof AmExecCtx work) 1000000)
    (call-leaf put32 ctx (offsetof AmExecCtx depth) 0)
    (call-leaf put32 ctx (offsetof AmExecCtx trap) 0)
    (call-leaf ctx app (call-leaf staged app))
    (c-amef-begin (bit-and (+ turn (offsetof AmTurn ef)) @AM_RT_ADDR_MASK@) (bit-and (call-leaf getw app (offsetof AmApp effect_buf)) @AM_RT_ADDR_MASK@) (bit-and (call-leaf get32 app (+ (offsetof AmApp cfg) (offsetof AmSlabConfig effect_buf_bytes))) 4294967295))
    (return)))
(def am_turn_begin ((app (ptr u8 mut)) (kind u32)) -> i32 (call-leaf begin (ptr-addr app) kind) (return 0))

;; Give a turn back, so the committed code, State and tree stand as they were.
(def- rollback ((app i64)) -> void
  (let ((turn i64 (call-leaf turn app)))
    (call-leaf copyw (call-leaf arena app (offsetof AmApp old_gen) (call-leaf c32 app (- (offsetof AmApp old_active) (offsetof AmApp code_active)))) (offsetof AmArena used) turn (offsetof AmTurn old_watermark))
    (if (!= (call-leaf get8 turn (offsetof AmTurn compacted)) 0)
      (call-leaf areset (call-leaf arena app (offsetof AmApp old_gen)
                                                 (- 1 (call-leaf c32 app (- (offsetof AmApp old_active) (offsetof AmApp code_active)))))))
    (call-leaf areset (call-leaf arena app (offsetof AmApp nursery)
                                               (- 1 (call-leaf c32 app (- (offsetof AmApp state_active) (offsetof AmApp code_active))))))
    (call-leaf reset app (offsetof AmApp frame))
    (call-leaf reset app (offsetof AmApp scratch))
    (if (!= (call-leaf get32 turn (offsetof AmTurn staged_code_slot)) (call-leaf c32 app (- (offsetof AmApp code_active) (offsetof AmApp code_active))))
      (call-leaf put8 (call-leaf staged app) (offsetof AmCodeSlot loaded) 0))
    (call-leaf put64 app (offsetof AmApp mreq_count) 0)
    (call-leaf put32 (call-leaf ctx-of app) (offsetof AmExecCtx depth) 0)
    (c-turn-finish (bit-and (call-leaf comm app) @AM_RT_ADDR_MASK@) 2172 (bit-and turn @AM_RT_ADDR_MASK@) (offsetof AmTurn ef))
    (return)))
(def am_turn_rollback ((app (ptr u8 mut))) -> void (call-leaf rollback (ptr-addr app)) (return))

;; Leave a patch pending, with the receipts of everything this turn consumed or staged.
(def- stage-patch ((app i64) (patch-len i64) (out i64)) -> i64
  (let ((turn i64 (call-leaf turn app)))
    (if (> (call-leaf t32 turn (- (offsetof AmTurn effect_count) (offsetof AmTurn consumed_count))) 0)
      (progn
        (c-amef-finish (bit-and (+ turn (offsetof AmTurn ef)) @AM_RT_ADDR_MASK@) (bit-and (call-leaf get32 turn (offsetof AmTurn staged_code_epoch)) 4294967295))
        (call-leaf copy32 app (offsetof AmApp staged_effect_len) turn (+ (offsetof AmTurn ef) (offsetof AmEfWriter len)))))
    (call-leaf pc32 app (- (offsetof AmApp turn_state) (offsetof AmApp code_active)) 2)
    (call-leaf copy64 out (offsetof AmPatchEnvelope pending_token) turn (offsetof AmTurn token))
    (call-leaf copy32 out (offsetof AmPatchEnvelope code_epoch) turn (offsetof AmTurn staged_code_epoch))
    (call-leaf copy32 out (offsetof AmPatchEnvelope measure_env_gen) turn (offsetof AmTurn measure_env_gen))
    (call-leaf copyw out (offsetof AmPatchEnvelope patch_bytes) app (offsetof AmApp patch_buf))
    (call-leaf put32 out (offsetof AmPatchEnvelope patch_len) patch-len)
    (call-leaf copy32 out (offsetof AmPatchEnvelope consumed_count) turn (offsetof AmTurn consumed_count))
    (call-leaf putw out (offsetof AmPatchEnvelope consumed_async) (+ app (offsetof AmApp consumed)))
    (call-leaf copy32 out (offsetof AmPatchEnvelope committed_text_rev_count) turn (offsetof AmTurn text_rev_count))
    (call-leaf putw out (offsetof AmPatchEnvelope committed_text_revs) (+ app (offsetof AmApp text_revs)))
    (call-leaf copy32 out (offsetof AmPatchEnvelope committed_scroll_ack_count) turn (offsetof AmTurn scroll_ack_count))
    (call-leaf putw out (offsetof AmPatchEnvelope committed_scroll_acks) (+ app (offsetof AmApp scroll_acks)))
    (return 2)))

;; Write the header of an incremental patch, which slab tiers always have room for.
(def- header ((app i64) (epoch i64) (seq i64) (ops i64)) -> i64
  (return (c-rec-header (bit-and app @AM_RT_ADDR_MASK@) (call-leaf slab-n app) (- (call-leaf getw app (offsetof AmApp patch_buf)) app) 0 epoch seq ops)))

;; One position in the slab, and one word of a reconcile run.
(def- pos ((app i64) (p i64)) -> i64
  (return (- p app)))

;; Fill the words of a reconcile run, in the order of Rec in am_reconcile_leaf_s.als: the
;; slab's address, the trees, the scratch, the patch, the staged records and their counts,
;; then the work, epochs and whether this is a full reset or a recovery.

;; Reconcile the staged tree with the committed one, or for full 2 recover the committed
;; one. Returns the patch length.
(def- rec ((app i64) (full i64)) -> i64
  (let ((r i64 (call-leaf work-buf app))) (call-leaf clear r 132)
  (let* ((turn i64 (call-leaf turn app)) (tree i64 (call-leaf c32 app (- (offsetof AmApp tree_active) (offsetof AmApp code_active))))
         (mem i64 (call-leaf pos app (call-leaf getw (+ app (offsetof AmApp scratch)) (offsetof AmArena base))))
         (scrolls i64 (call-leaf t32 turn (- (offsetof AmTurn staged_scroll_count) (offsetof AmTurn consumed_count))))
         (views i64 (call-leaf t32 turn (- (offsetof AmTurn staged_sv_count) (offsetof AmTurn consumed_count))))
         (edits i64 (call-leaf t32 turn (- (offsetof AmTurn staged_edit_count) (offsetof AmTurn consumed_count))))
         (work i64 (call-leaf get64 (call-leaf ctx-of app) (offsetof AmExecCtx work))))
    (call-leaf put32 r 0 app)
    (call-leaf put32 r 4 (if (or (= full 2) (!= (call-leaf get8 turn (offsetof AmTurn has_old_tree)) 0))
                              (call-leaf pos app (call-leaf tree-at app tree)) 0))
    (call-leaf put32 r 8 (call-leaf pos app (call-leaf tree-at app (- 1 tree))))
    (call-leaf put32 r 12 mem)
    (call-leaf put32 r 16 (+ mem (call-leaf getw (+ app (offsetof AmApp scratch)) (offsetof AmArena cap))))
    (call-leaf put32 r 20 (call-leaf pos app (call-leaf getw app (offsetof AmApp patch_buf))))
    (call-leaf put32 r 24 (call-leaf get32 app (+ (offsetof AmApp cfg) (offsetof AmSlabConfig patch_buf_bytes))))
    (call-leaf put32 r 28 (offsetof AmApp staged_scroll))
    (call-leaf put32 r 32 (+ (offsetof AmApp staged_scroll) (* scrolls (sizeof AmStagedScroll))))
    (call-leaf put32 r 36 (offsetof AmApp staged_sv))
    (call-leaf put32 r 40 (+ (offsetof AmApp staged_sv) (* views (sizeof AmStagedSv))))
    (call-leaf put32 r 44 (offsetof AmApp staged_edit))
    (call-leaf put32 r 48 (+ (offsetof AmApp staged_edit) (* edits (sizeof AmStagedEdit))))
    (call-leaf put32 r 52 (+ scrolls (+ views edits)))
    (call-leaf put32 r 56 (if (= (call-leaf c8 app (- (offsetof AmApp profile) (offsetof AmApp code_active))) 2) 1 0))
    (call-leaf put32 r 60 (cond ((or (= full 2) (> work 4294967295)) 4294967295) ((< work 0) 0) (t work)))
    (call-leaf put32 r 64 (call-leaf c32 app (- (offsetof AmApp committed_view_epoch) (offsetof AmApp code_active))))
    (call-leaf put32 r 68 (call-leaf c32 app (- (offsetof AmApp next_view_epoch) (offsetof AmApp code_active))))
    (call-leaf put32 r 72 (call-leaf c32 app (- (offsetof AmApp committed_frame_seq) (offsetof AmApp code_active))))
    (call-leaf put32 r 76 full)
    )
  (call-leaf reset app (offsetof AmApp scratch))
  (let ((rc i64 (c-rec-run (bit-and app @AM_RT_ADDR_MASK@) (call-leaf slab-n app) (call-leaf ptr-of r))) (turn i64 (call-leaf turn app)))
    (if (!= full 2) (call-leaf put64 (call-leaf ctx-of app) (offsetof AmExecCtx work) (call-leaf get32 r 60)))
    (if (= rc -5) (return (call-leaf fail (call-leaf ctx-of app) rc)))
    (if (< rc 0) (return rc))
    (call-leaf pc32 app (- (offsetof AmApp next_view_epoch) (offsetof AmApp code_active)) (call-leaf get32 r 68))
    (call-leaf put32 turn (offsetof AmTurn staged_view_epoch) (call-leaf get32 r 64))
    (call-leaf put32 turn (offsetof AmTurn staged_frame_seq) (call-leaf get32 r 72))
    (call-leaf put8 turn (offsetof AmTurn is_full_reset) (if (= (call-leaf get32 r 76) 0) 0 1))
    (call-leaf put8 turn (offsetof AmTurn tree_changed) 1)
    (call-leaf stat32 app (offsetof AmAppStats last_patch_bytes) rc)
    (call-leaf stat32 app (offsetof AmAppStats last_patch_ops) (call-leaf get32 r 80))
    (return rc)))
)

;; Emit this turn's patch, or the recovery reset of the committed tree.
(def am_reconcile_emit ((app (ptr u8 mut))) -> i32
  (return (call-leaf rec (ptr-addr app) (call-leaf get8 (call-leaf turn (ptr-addr app)) (offsetof AmTurn want_full_reset)))))
(def am_reconcile_recovery ((app (ptr u8 mut))) -> i32 (return (call-leaf rec (ptr-addr app) 2)))

;; One run of the layout leaf.
(def- layout-step ((app i64) (job i64) (ctx i64) (rc i64) (v i64)) -> i64
  (return (c-layout-run (bit-and app @AM_RT_ADDR_MASK@) (call-leaf slab-n app) (bit-and job @AM_RT_ADDR_MASK@) (bit-and (+ ctx (offsetof AmExecCtx work)) @AM_RT_ADDR_MASK@) rc v)))

;; The layout itself is am_layout_leaf_s.als. A leaf cannot call the engine, so it returns
;; 2 to have row job[6] of list job[5] rendered, and 3 to look that list up in the
;; committed tree and in this turn's scroll events.
(def- layout ((app i64)) -> i64
  (let* ((turn i64 (call-leaf turn app)) (slot i64 (call-leaf staged app))
         (old i64 (if (!= (call-leaf get8 turn (offsetof AmTurn has_old_tree)) 0)
                             (call-leaf tree app)
                             0))
         (job i64 (call-leaf evr app))
         (rc i64 1) (v i64 (call-leaf has-row slot)) (ctx i64 (call-leaf ctx-of app)) (lists i64 0) (events i64 0) (n i64 -1) (m i64 0))
    (progn
      (set! rc (call-leaf layout-step app job ctx rc v))
      (while (> rc 1)
        (if (= rc 2)
          (let-mv ((rc2 i64) (v2 i64)) (call-leaf render-row app slot (call-leaf get64 turn (offsetof AmTurn staged_state))
                            (call-leaf get32 job 40)
                            (call-leaf get32 job 48) v)
            (set! rc rc2) (set! v v2))
          (progn
            (if (= n -1)
              (progn
                (let-mv ((a i64) (b i64)) (call-leaf lists app old) (set! lists a) (set! n (if (< b 0) (- (- 0 b) 1) b)) (set! rc (if (< b 0) -7 0)))
                (if (= rc 0)
                  (let-mv ((a i64) (b i64)) (call-leaf staged-build app 0) (set! events a) (set! m (if (< b 0) (- (- 0 b) 1) b)) (set! rc (if (< b 0) -7 0)))))
              (set! rc 0))
            (if (= rc 0)
              (progn
                (let ((id i64 (call-leaf get32 job 40)))
                  (set! v (bit-or (call-leaf list old lists n id)
                                  (shl (call-leaf staged-find app events m 0 id) 32))))
                (set! rc 3)))))
        (set! rc (call-leaf layout-step app job ctx rc v)))
      (if (= rc 0)
        (let* ((used i64 (call-leaf used app (offsetof AmApp frame)))
               (hdr i64 (call-leaf tree-at app (- 1 (call-leaf c32 app (- (offsetof AmApp tree_active) (offsetof AmApp code_active)))))))
          (if (> used (call-leaf get32 app (+ (offsetof AmApp stats) (offsetof AmAppStats frame_arena_peak))))
            (call-leaf stat32 app (offsetof AmAppStats frame_arena_peak) used))
          (call-leaf put32 app (+ (offsetof AmApp stats) (offsetof AmAppStats tree_bytes_copied))
                     (+ 64 (+ (* (call-leaf get32 hdr (offsetof AmTreeHdr node_count)) (sizeof AmTNode))
                              (call-leaf get32 hdr (offsetof AmTreeHdr back_bytes)))))))
      (return rc))))
(def am_layout_run ((app (ptr u8 mut))) -> i32 (return (call-leaf layout (ptr-addr app))))

;; Lay the staged tree out and reconcile it, leaving a measure round or a patch pending.
(def- pipeline ((app i64) (patch i64) (measure i64)) -> i64
  (let* ((turn i64 (call-leaf turn app)) (rc i64 (call-leaf layout app)))
    (if (= rc 1)
      (progn
        (call-leaf pc32 app (- (offsetof AmApp turn_state) (offsetof AmApp code_active)) 1)
        (call-leaf copy64 measure (offsetof AmMeasureEnvelope pending_token) turn (offsetof AmTurn token))
        (call-leaf copy32 measure (offsetof AmMeasureEnvelope measure_env_gen) turn (offsetof AmTurn measure_env_gen))
        (call-leaf put16 measure (offsetof AmMeasureEnvelope round) (call-leaf t32 turn (- (offsetof AmTurn measure_round) (offsetof AmTurn consumed_count))))
        (call-leaf copyw measure (offsetof AmMeasureEnvelope ammq_bytes) app (offsetof AmApp mmq_buf))
        (call-leaf copy32 measure (offsetof AmMeasureEnvelope ammq_len) app (offsetof AmApp mmq_len))
        (return 1)))
    (if (!= rc 0)
      (progn (call-leaf rollback app) (return (if (< rc 0) rc -1))))
    (let ((n i64 (call-leaf rec app (call-leaf get8 turn (offsetof AmTurn want_full_reset)))))
      (if (< n 0)
        (progn (call-leaf rollback app) (return n)))
      (call-leaf reset app (offsetof AmApp frame))
      (return (call-leaf stage-patch app n patch)))))

;; am_turn_begin has staged the committed state, which stands unless the caller brings a
;; new one. Render the view, then lay it out and reconcile it.
(def- view ((app i64) (new-state i64) (changed i64) (patch i64) (measure i64)) -> i64
  (let* ((turn i64 (call-leaf turn app)) (staged i64 1) (root i64 1) (rc i64 0))
    (if (!= (bit-and changed 255) 0)
      (let-mv ((rc2 i64) (v i64)) (call-leaf gc-stage app new-state staged) (set! rc rc2) (set! staged v)))
    (if (!= (bit-and changed 255) 0) (call-leaf put64 turn (offsetof AmTurn staged_state) staged))
    (if (= rc 0)
      (progn
        (call-leaf ctx-staged app)
        (let-mv ((rc2 i64) (v i64)) (call-leaf engine app root (call-leaf staged app) 2
                            (call-leaf get64 turn (offsetof AmTurn staged_state)) 0 0) (set! rc rc2) (set! root v))
        (call-leaf put64 turn (offsetof AmTurn view_root) root)))
    (if (!= rc 0)
      (progn (call-leaf rollback app) (return rc)))
    (call-leaf putw turn (offsetof AmTurn frame_mark) (call-leaf used app (offsetof AmApp frame)))
    (call-leaf copy64 turn (offsetof AmTurn fuel_mark) (call-leaf ctx-of app) (offsetof AmExecCtx fuel))
    (call-leaf copy64 turn (offsetof AmTurn work_mark) (call-leaf ctx-of app) (offsetof AmExecCtx work))
    (return (call-leaf pipeline app patch measure))))

;; That view and pipeline for a caller outside the step.
(def am_turn_view_and_pipeline ((app (ptr u8 mut)) (new-state u64) (changed i32) (patch (ptr u8 mut))
                                (measure (ptr u8 mut))) -> i32
  (return (call-leaf view (ptr-addr app) new-state changed (ptr-addr patch) (ptr-addr measure))))

;;; Event admission.

;; One VIEWPORT record, or the VIEWPORT and INSETS pair of one resize. A resize blocks the
;; fast scroll path, because the rows on screen change.
(def- vp ((app i64) (vp i64) (in i64)) -> i64
  (let ((rc i64 (c-vp-admit (bit-and (+ (call-leaf turn app) (offsetof AmTurn measure_env_gen)) @AM_RT_ADDR_MASK@) (+ 4 (sizeof AmViewport)) (bit-and vp @AM_RT_ADDR_MASK@) (offsetof AmEvRec str) (bit-and in @AM_RT_ADDR_MASK@) (offsetof AmEvRec str) (call-leaf c8 app (- (offsetof AmApp has_tree) (offsetof AmApp code_active))))))
    (if (= rc 0) (call-leaf pt8 (call-leaf turn app) (- (offsetof AmTurn fast_scroll_state) (offsetof AmTurn consumed_count)) 1))
    (return rc)))

;; Admit one viewport record, or a coherent viewport and insets pair.
(def am_viewport_admit ((app (ptr u8 mut)) (r (ptr u8))) -> i32
  (return (call-leaf vp (ptr-addr app) (ptr-addr r) 0)))
(def- insets ((app i64) (vp i64) (in i64)) -> i64
  (if (or (= vp 0) (= in 0) (!= (call-leaf get8 vp (offsetof AmEvRec kind)) 1)
          (!= (call-leaf get8 in (offsetof AmEvRec kind)) 13))
    (return -1))
  (return (call-leaf vp app vp in)))
(def am_insets_admit ((app (ptr u8 mut)) (vp (ptr u8)) (in (ptr u8))) -> i32
  (return (call-leaf insets (ptr-addr app) (ptr-addr vp) (ptr-addr in))))

;; Add one effect the app returned. An effect kind is its capability bit, counted from one:
;; 1 timer, 2 log, 3 haptic, 4 http, 5 storage and 6 native, which only the UI profile
;; admits. Timer, net, storage and native effects stay pending until the host answers.
(def- effect ((app i64) (e i64)) -> i64
  (let* ((turn i64 (call-leaf turn app)) (ctx i64 (call-leaf ctx-of app))
         (slot i64 (call-leaf staged app)) (so i64 (call-leaf obj ctx e 4)))
    (if (or (= so 0) (!= (shr (call-leaf get32 so (offsetof AmStructObj type_tag)) 16) 0x7e00)
            (!= (call-leaf get32 so (offsetof AmStructObj field_count)) 1))
      (return -1))
    (let* ((kind i64 (bit-and (call-leaf get32 so (offsetof AmStructObj type_tag)) 65535))
           (cap i64 (if (u< (- kind 1) 6) (shl 1 (- kind 1)) 0))
           (str i64 (call-leaf obj ctx (call-leaf get64 so (sizeof AmStructObj)) 2)))
      (if (= (bit-and (call-leaf caps (call-leaf c8 app (- (offsetof AmApp profile) (offsetof AmApp code_active)))) cap) 0) (return -1))
      (if (or (= (bit-and (call-leaf get32 slot (offsetof AmCodeSlot cap_mask)) cap) 0)
              (= (bit-and (call-leaf get32 app (offsetof AmApp host_policy_mask)) cap) 0))
        (return -23))
      (if (or (= str 0) (> (call-leaf get32 str (offsetof AmObjHdr payload_len)) 65535)) (return -1))
      (let* ((s i64 (+ str 8)) (n i64 (call-leaf get32 str (offsetof AmObjHdr payload_len)))
             (tracks i64 (if (= (bit-and cap 57) 0) 0 1)) (rc i64 0) (id i64 (call-leaf get32 turn (offsetof AmTurn staged_next_effect_id)))
             (ef i64 (+ turn (offsetof AmTurn ef))))
        (if (= kind 6)
          (progn (set! rc (c-native (bit-and s @AM_RT_ADDR_MASK@) (bit-and n @AM_RT_ADDR_MASK@))) (if (!= rc 0) (return rc))))
        (if (or (>= id 0xffffff00) (= id 0)
                (and (= tracks 1) (>= (call-leaf get32 turn (offsetof AmTurn pending_async_count)) 256)))
          (return -19))
        (if (and (= (call-leaf c8 app (- (offsetof AmApp profile) (offsetof AmApp code_active))) 2)
                 (or (> (call-leaf get32 ef (offsetof AmEfWriter len)) (call-leaf get32 ef (offsetof AmEfWriter cap)))
                     (> (+ 8 n) (- (call-leaf get32 ef (offsetof AmEfWriter cap))
                                   (call-leaf get32 ef (offsetof AmEfWriter len))))))
          (return -7))
        (let ((id i64 id))
          (set! rc (c-amef-add (bit-and ef @AM_RT_ADDR_MASK@) (bit-and id 4294967295) (bit-and kind 4294967295) (bit-and s @AM_RT_ADDR_MASK@) (bit-and n 4294967295)))
          (if (!= rc 0) (return rc))
          (if (= tracks 1)
            (let* ((k i64 (call-leaf get32 turn (offsetof AmTurn pending_async_count)))
                   (at i64 (+ turn (+ (offsetof AmTurn pending_async) (* k (sizeof AmAsyncSlot))))))
              (call-leaf clear at (sizeof AmAsyncSlot))
              (call-leaf put8 at (offsetof AmAsyncSlot kind) (if (= kind 1) 8 9))
              (call-leaf put32 at (offsetof AmAsyncSlot id) id)
              (call-leaf put32 turn (offsetof AmTurn pending_async_count) (+ k 1))))
          (call-leaf put32 turn (offsetof AmTurn staged_next_effect_id) (+ id 1))
          (call-leaf bump32 turn (offsetof AmTurn effect_count))
          (return 0))))))

;; Effects are nil, a vector or a proper list.
(def- effects ((app i64) (effs i64)) -> i64
  (let ((ctx i64 (call-leaf ctx-of app)) (rc i64 0) (v i64 effs))
    (if (!= v 1)
      (let ((vec i64 (call-leaf obj ctx v 3)))
        (if (!= vec 0)
          (let ((i i64 0) (n i64 (shr (call-leaf get32 vec (offsetof AmObjHdr payload_len)) 3)))
            (while (and (< i n) (= rc 0))
              (set! rc (call-leaf effect app (call-leaf get64 vec (+ 8 (* i 8)))))
              (set! i (+ i 1)))
            (return rc)))))
    (while (and (= rc 0) (!= v 1))
      (let ((p i64 (call-leaf obj ctx v 6)))
        (if (= p 0) (return -1))
        (set! rc (call-leaf effect app (call-leaf get64 p (offsetof AmPairObj car))))
        (set! v (call-leaf get64 p (offsetof AmPairObj cdr)))))
    (return rc)))

;; The event value update receives: its ids and arguments as fixnums, then the text of a
;; text change, effect result, deep link or native event, and nil for the rest.

;; The error slot is a C int in a u32 word, so it sign-extends on the way out: -7
;; widened unsigned reads as a positive status, which the dispatch drops as an
;; event it won't fire.
(def- mk-str ((app i64) (ctx i64) (str i64) (n i64)) -> (values i64 i64)
  (let ((err u32 0))
    (let ((v i64 (c-mk-str (bit-and ctx @AM_RT_ADDR_MASK@) (bit-and str @AM_RT_ADDR_MASK@) (bit-and n 4294967295) (slot-addr err))))
      (return (values v (sar (shl err 32) 32))))))

;; Build that value in the frame arena.
(def- ev-in ((ctx i64) (r-addr i64) (outv i64) (f (ptr u8 mut) :borrowed)) -> (values i64 i64)
  ;; The record offsets of the seven fixnum fields, a byte each from the low end: target, handler, arg0,
  ;; arg1_u, arg2, arg3_u and arg4_u. Only arg0 is a word, and only arg2 is signed.
  (let ((i i64 0) (kind i64 (call-leaf get8 r-addr (offsetof AmEvRec kind))) (err u32 0))
    (while (< i 7)
      (let* ((o i64 (bit-and (shr 0x302c1c28100804 (* i 8)) 255))
             (v i64 (cond ((= i 2) (call-leaf get64 r-addr o))
                          ((= i 4) (call-leaf gi32 r-addr o))
                          (t (call-leaf get32 r-addr o)))))
        (call-leaf put64-b f (* i 8) (shl v 3)))
      (set! i (+ i 1)))
    (call-leaf put64-b f 56 1)
    (if (or (= kind 4) (= kind 9) (= kind 14) (= kind 18))
      (call-leaf put64-b f 56 (c-mk-str (bit-and ctx @AM_RT_ADDR_MASK@) (bit-and (call-leaf getw r-addr (offsetof AmEvRec str)) @AM_RT_ADDR_MASK@) (bit-and (call-leaf get16 r-addr (offsetof AmEvRec str_len)) 4294967295) (slot-addr err))))
    (let ((v i64 (if (= err 0) (c-mk-struct (bit-and ctx @AM_RT_ADDR_MASK@) (bit-and (bit-or (shl 0x7d00 16) kind) 4294967295) f (bit-and 8 4294967295) (slot-addr err)) outv)))
      (return (values (sar (shl err 32) 32) v)))))
(def- ev-val ((ctx i64) (r-addr i64) (outv i64)) -> (values i64 i64)
  (alloca-fixed f (array u8 64)
    (let-mv ((a i64) (b i64)) (call-leaf ev-in ctx r-addr outv f) (return (values a b)))))

;; That event value for a caller outside the dispatch.
(def am_ev_to_val ((ctx (ptr u8 mut)) (r (ptr u8)) (out (ptr u64 mut))) -> i32
  (let-mv ((rc i64) (v i64)) (call-leaf ev-val (ptr-addr ctx) (ptr-addr r) (call-leaf out-get out))
    (call-leaf out out v) (return rc)))

;; update(state, ev) -> (new_state . effects), conformance-checked. The event leaf or a
;; resize pair has admitted the record. A scroll that leaves the state and the effects
;; alone keeps the fast path it had.
(def- update ((app i64) (r-addr i64) (state i64)) -> (values i64 i64)
  (let* ((r i64 r-addr) (turn i64 (call-leaf turn app)) (ctx i64 (call-leaf ctx-of app))
         (slot i64 (call-leaf staged app))
         (prev-fast i64 (call-leaf t8 turn (- (offsetof AmTurn fast_scroll_state) (offsetof AmTurn consumed_count))))
         (prev-effects i64 (call-leaf t32 turn (- (offsetof AmTurn effect_count) (offsetof AmTurn consumed_count))))
         (ev i64 1) (res i64 1) (rc i64 0))
    (call-leaf pt8 turn (- (offsetof AmTurn fast_scroll_state) (offsetof AmTurn consumed_count)) 1)
    (let-mv ((rc2 i64) (v i64)) (call-leaf ev-val ctx r-addr ev) (set! rc rc2) (set! ev v))
    (if (= rc 0)
      (let-mv ((rc2 i64) (v i64)) (call-leaf engine app res slot 1 state ev 0) (set! rc rc2) (set! res v)))
    (if (!= rc 0) (return (values rc state)))
    (let ((p i64 (call-leaf obj ctx res 6)))
      (if (= p 0) (return (values -1 state)))
      (let ((ns i64 (call-leaf get64 p (offsetof AmPairObj car))))
        (set! rc (call-leaf effects app (call-leaf get64 p (offsetof AmPairObj cdr))))
        (if (= rc 0)
          (set! rc (c-conforms (bit-and ctx @AM_RT_ADDR_MASK@) ns (bit-and (call-leaf getw slot (offsetof AmCodeSlot desc)) @AM_RT_ADDR_MASK@) (bit-and (call-leaf get32 slot (offsetof AmCodeSlot desc_len)) 4294967295))))
        (if (!= rc 0) (return (values rc state)))
        (if (and (= (call-leaf get8 r (offsetof AmEvRec kind)) 6) (= ns state)
                 (= (call-leaf t32 turn (- (offsetof AmTurn effect_count) (offsetof AmTurn consumed_count))) prev-effects))
          (call-leaf pt8 turn (- (offsetof AmTurn fast_scroll_state) (offsetof AmTurn consumed_count)) prev-fast))
        (return (values 0 ns))))))

;; Whether an earlier, committed turn issued the effect. Those of this turn are not
;; completable yet.
(def- async-ok ((app i64) (kind i64) (id i64)) -> i64
  (return (if (>= (c-async (bit-and (+ app (offsetof AmApp pending_async)) @AM_RT_ADDR_MASK@) (* 256 (sizeof AmAsyncSlot)) (call-leaf c32 app (- (offsetof AmApp pending_async_count) (offsetof AmApp code_active))) kind id 0) 0) 1 0)))

;; Only the staged queue is retired. The committed queue survives an abort.
(def- async-rm ((turn i64) (kind i64) (id i64)) -> i64
  (let ((turn i64 turn))
    (if (< (c-async (bit-and (+ turn (offsetof AmTurn pending_async)) @AM_RT_ADDR_MASK@) (* 256 (sizeof AmAsyncSlot)) (call-leaf get32 turn (offsetof AmTurn pending_async_count)) kind id 1) 0)
      (return 0))
    (call-leaf put32 turn (offsetof AmTurn pending_async_count)
               (- (call-leaf get32 turn (offsetof AmTurn pending_async_count)) 1))
    (return 1)))

;;; Index tables in the scratch arena.

;; Allocate an 8-byte aligned raw block, or null when the arena is full.
(def- alloc ((a i64) (n i64)) -> i64
  (if (= a 0) (return 0))
  (let* ((base i64 (call-leaf getw a (offsetof AmArena base))) (cap i64 (call-leaf getw a (offsetof AmArena cap)))
         (used i64 (call-leaf a-used a)) (need i64 (bit-and (+ n 7) -8)))
    (if (or (= base 0) (u> used cap) (u< need n) (u> need (- cap used)))
      (return 0))
    (call-leaf putw a (offsetof AmArena used) (+ used need))
    (return (+ base used))))

;; A clear table of words for n records, with its capacity. No table for a refused count,
;; or on a 32-bit target when its byte size would wrap.
(def- ht32 ((s i64) (n i64)) -> (values i64 i64)
  (let ((cap i64 (c-table-cap n 8)))
    (if (or (= cap 0) (u>= (bit-and (- cap 1) 4294967295)
             (if (= (sizeof RtWord) 8) 0x3fffffffffffffff 0x3fffffff)))
      (return (values 0 cap)))
    (let ((ht i64 (call-leaf alloc s (* cap 4))))
      (if (!= ht 0) (call-leaf clear ht (* cap 4)))
      (return (values ht cap)))))
(def- table ((s i64) (n i64)) -> i64
  (let-mv ((ht i64) (cap i64)) (call-leaf ht32 s n) (return ht)))

;; That table for a caller outside the indexes.
(def am_alloc_ht32 ((s (ptr u8 mut)) (n u32) (out-cap (ptr u32 mut))) -> (ptr u32 mut)
  (let-mv ((ht i64) (cap i64)) (call-leaf ht32 (ptr-addr s) n) (call-leaf cap out-cap cap) (return (ptr-cast (ptr-cast (call-leaf ptr-of ht) c-ptr) (ptr u32 mut)))))

;; Fill an empty table with n records: all of them, or the lists whose numbers found starts
;; to give, with keys at the kind of the first node. Of the records with one key, a probe
;; finds the first if step is 1, and the last if it is -1.
(def- fill ((found i64) (ht i64) (cap i64) (keys i64) (stride i64) (records i64) (n i64) (step i64)) -> i64
  (return (c-index (bit-and ht @AM_RT_ADDR_MASK@) (* cap 4) (bit-and keys @AM_RT_ADDR_MASK@) (+ (* (- records 1) stride) 12) stride n step (call-leaf ptr-of found) 256)))
(def- fill-all ((ht i64) (cap i64) (keys i64) (stride i64) (n i64) (step i64)) -> i64
  (return (c-index (bit-and ht @AM_RT_ADDR_MASK@) (* cap 4) (bit-and keys @AM_RT_ADDR_MASK@) (+ (* (- n 1) stride) 12) stride n step (null-ptr (ptr u8)) 0)))

;; The slot of a key, or the empty one where it belongs, and null when a full table lacks
;; it. A leaf call would cost more than one short probe.
(def- slot ((ht-addr i64) (cap i64) (keys-addr i64) (stride i64) (key i64)) -> i64
  (let ((keys i64 keys-addr) (s i64 (* key 2654435761)) (left i64 cap))
    (while (!= left 0)
      (let* ((at i64 (* (bit-and s (- cap 1)) 4)) (v i64 (call-leaf get32 ht-addr at)))
        (if (or (= v 0) (= (call-leaf get32 keys (* (- v 1) stride)) key))
          (return (+ ht-addr at))))
      (set! left (- left 1))
      (set! s (+ s 1)))
    (return 0)))

;; The number of the record with this key, or 0.
(def- find ((ht i64) (cap i64) (keys i64) (stride i64) (key i64)) -> i64
  (let ((slot i64 (call-leaf slot ht cap keys stride key)))
    (return (if (= slot 0) 0 (call-leaf get32 slot 0)))))

;; The nodes of a tree, which follow its header.
(def- nodes ((tb i64)) -> i64 (return (+ tb (sizeof AmTreeHdr))))

;; Index the committed tree's lists by list id in the scratch. No tree or list, no table.
(def- lists ((app i64) (ob-addr i64)) -> (values i64 i64)
  (let ((found i64 (call-leaf work-buf app)))
  (if (= ob-addr 0) (return (values 0 0)))
  (let* ((ob i64 ob-addr) (nodes i64 (call-leaf nodes ob)) (n i64 (call-leaf get32 ob (offsetof AmTreeHdr node_count)))
         (lists i64 (c-lists (bit-and nodes @AM_RT_ADDR_MASK@) (* n (sizeof AmTNode)) (call-leaf ptr-of found) 256)))
    (if (= lists 0) (return (values 0 0)))
    (let-mv ((table i64) (cv i64)) (call-leaf ht32 (+ app (offsetof AmApp scratch)) lists)
      (if (= table 0) (return (values 0 (- 0 (+ cv 1)))))
      (let ((rc i64 (call-leaf fill found table cv (+ nodes (offsetof AmTNode kind)) (sizeof AmTNode) n lists 1)))
        (return (values table (if (= rc 0) cv (- 0 (+ cv 1)))))))))
)

;; Index the committed lists for a caller outside the layout.
(def am_index_old_lists ((app (ptr u8 mut)) (ob (ptr u8 mut)) (ht (ptr u8 mut)) (cap (ptr u32 mut))) -> i32
  (let-mv ((table i64) (cv i64)) (call-leaf lists (ptr-addr app) (ptr-addr ob))
    (call-leaf putw (ptr-addr ht) 0 table)
    (call-leaf cap cap (if (< cv 0) (- (- 0 cv) 1) cv))
    (return (if (< cv 0) -7 0))))

;; The number of a committed list, or 0.
(def- list ((ob i64) (ht i64) (cap i64) (list-id i64)) -> i64
  (if (= cap 0) (return 0))
  (return (call-leaf find ht cap (+ ob (+ (sizeof AmTreeHdr) (offsetof AmTNode list_id)))
                     (sizeof AmTNode) list-id)))

;; That number for a caller outside the layout.
(def am_old_list ((ob (ptr u8 mut)) (ht (ptr u32 mut)) (cap u32) (list-id u32)) -> u32
  (return (call-leaf list (ptr-addr ob) (ptr-addr ht) cap list-id)))

;; The kinds of staged records, 0 scroll samples by list, 1 scroll views and 2 edits by
;; node: where their keys start, where the turn counts them, and the bytes between keys.
(def- keys ((app i64) (kind i64)) -> i64
  (return (+ app (cond ((= kind 0) (+ (offsetof AmApp staged_scroll) (offsetof AmStagedScroll list_id)))
                             ((= kind 1) (+ (offsetof AmApp staged_sv) (offsetof AmStagedSv old_node_id)))
                             (t (+ (offsetof AmApp staged_edit) (offsetof AmStagedEdit old_node_id)))))))
(def- stride ((kind i64)) -> i64
  (return (cond ((= kind 0) (sizeof AmStagedScroll)) ((= kind 1) (sizeof AmStagedSv)) (t (sizeof AmStagedEdit)))))
(def- count ((app i64) (kind i64)) -> i64
  (return (call-leaf t32 (call-leaf turn app) (cond ((= kind 0) 12) ((= kind 1) 16) (t 20)))))

;; The slot of a staged record, building its table on first use.
(def am_staged_ht_slot ((app (ptr u8 mut)) (htp (ptr u8 mut)) (cap u32) (kind i32) (key u32)) -> (ptr u32 mut)
  (let ((ht i64 (call-leaf getw (ptr-addr htp) 0)))
    (if (= ht 0)
      (progn
        (set! ht (call-leaf table (+ (ptr-addr app) (offsetof AmApp scratch)) (shr cap 1)))
        (if (= ht 0) (return (null-ptr (ptr u32 mut))))
        (call-leaf putw (ptr-addr htp) 0 ht)))
    (return (ptr-cast (ptr-cast (call-leaf ptr-of (call-leaf slot ht cap (call-leaf keys (ptr-addr app) kind) (call-leaf stride kind) key)) c-ptr) (ptr u32 mut)))))

;; Index the staged records of one kind, so a probe finds the last of a key.
(def- staged-build ((app i64) (kind i64)) -> (values i64 i64)
  (let ((n i64 (call-leaf count app kind)))
    (if (= n 0) (return (values 0 0)))
    (let-mv ((table i64) (cv i64)) (call-leaf ht32 (+ app (offsetof AmApp scratch)) n)
      (if (= table 0) (return (values 0 (- 0 (+ cv 1)))))
      (let ((rc i64 (call-leaf fill-all table cv (call-leaf keys app kind) (call-leaf stride kind) n -1)))
        (return (values table (if (= rc 0) cv (- 0 (+ cv 1)))))))))

;; That index for a caller outside the layout.
(def am_staged_ht_build ((app (ptr u8 mut)) (kind i32) (out (ptr u8 mut)) (cap (ptr u32 mut))) -> i32
  (let-mv ((table i64) (cv i64)) (call-leaf staged-build (ptr-addr app) kind)
    (call-leaf putw (ptr-addr out) 0 table)
    (call-leaf cap cap (if (< cv 0) (- (- 0 cv) 1) cv))
    (return (if (< cv 0) -7 0))))

;; The number of a staged record, or 0.
(def- staged-find ((app i64) (ht i64) (cap i64) (kind i64) (key i64)) -> i64
  (return (call-leaf find ht cap (call-leaf keys app kind) (call-leaf stride kind) key)))

;; That number for a caller outside the layout.
(def am_staged_ht_find ((app (ptr u8 mut)) (ht (ptr u32 mut)) (cap u32) (kind i32) (key u32)) -> u32
  (return (call-leaf staged-find (ptr-addr app) (ptr-addr ht) cap kind key)))

;;; One batch of events. The index of the committed tree, and this turn's staged tables,
;;; live in the scratch and are built on demand.

;; Index the committed nodes by id.
(def- nbuild ((app i64) (ix (ptr u8 mut) :borrowed)) -> i64
  (let* ((tb i64 (call-leaf tree app))
         (n i64 (call-leaf get32 tb (offsetof AmTreeHdr node_count))))
    (let-mv ((ht i64) (cap i64)) (call-leaf ht32 (+ app (offsetof AmApp scratch)) n)
    (call-leaf put64-b ix 24 tb)
    (if (= ht 0) (return -7))
    (call-leaf put64-b ix 8 ht)
    (call-leaf put64-b ix 16 cap)
    (call-leaf put64-b ix 0 1)
    (return (call-leaf fill-all ht cap (+ tb (+ (sizeof AmTreeHdr) (offsetof AmTNode node_id)))
                       (sizeof AmTNode) n 1)))))

;; The committed node with this id, or null. Without a table, which is how a lone event
;; comes, the nodes are searched in order.
(def- nfind ((ix (ptr u8 mut) :borrowed) (id i64)) -> i64
  (let* ((tb i64 (call-leaf get64-b ix 24)) (nodes i64 (call-leaf nodes tb))
         (n i64 (call-leaf get32 tb (offsetof AmTreeHdr node_count))) (v i64 0))
    (if (= (call-leaf get64-b ix 8) 0)
      (while (and (< v n) (!= (call-leaf get32 nodes (+ (* v (sizeof AmTNode)) (offsetof AmTNode node_id))) id))
        (set! v (+ v 1)))
      (set! v (- (call-leaf find (call-leaf get64-b ix 8) (call-leaf get64-b ix 16)
                                             (+ nodes (offsetof AmTNode node_id)) (sizeof AmTNode) id) 1)))
    (return (if (or (= id 0) (u>= v n)) 0 (+ nodes (* v (sizeof AmTNode)))))))

;; The handler a node binds for one event kind, or 0.
(def- binding ((tb u64) (n-addr i64) (kind i64)) -> i64
  (let* ((n i64 n-addr) (b i64 (+ tb (+ (call-leaf get32 n (offsetof AmTNode extra_off))
                                        (* 16 (call-leaf get16 n (offsetof AmTNode prop_count))))))
         (i i64 0) (count i64 (call-leaf get16 n (offsetof AmTNode bind_count))))
    (while (< i count)
      (if (= (call-leaf get8 b (+ (* i (sizeof AmTBind)) (offsetof AmTBind ev_kind))) kind)
        (return (call-leaf get32 b (+ (* i (sizeof AmTBind)) (offsetof AmTBind handler_id)))))
      (set! i (+ i 1)))
    (return 0)))

;; The staged table of one kind, building it on first use, and the slot of a key in it.
(def- idx-slot ((app i64) (ix (ptr u8 mut) :borrowed) (kind i64) (key i64)) -> i64
  (let ((ht i64 (call-leaf get64-b ix (+ 32 (* kind 8)))))
    (if (= ht 0)
      (progn
        (set! ht (call-leaf table (+ app (offsetof AmApp scratch)) (shr (call-leaf get64-b ix 56) 1)))
        (if (= ht 0) (return 0))
        (call-leaf put64-b ix (+ 32 (* kind 8)) ht)))
    (return (call-leaf slot ht (call-leaf get64-b ix 56) (call-leaf keys app kind)
                       (call-leaf stride kind) key))))

;; Claim a staged record if its slot is empty, or always for an edit.
(def- claim ((turn i64) (sp i64) (count-off i64) (always i64)) -> void
  (if (or (= always 1) (= (call-leaf get32 sp 0) 0))
    (progn (call-leaf put32 sp 0 (+ (call-leaf get32 turn count-off) 1))
           (call-leaf copy32 turn count-off sp 0)))
  (return))
;; A receipt record, counted in the turn.
(def- receipt ((app i64) (turn i64) (off i64) (size i64) (count-off i64)) -> i64
  (let ((k i64 (call-leaf get32 turn count-off)))
    (call-leaf put32 turn count-off (+ k 1))
    (return (+ app (+ off (* k size))))))

;; Stage a text revision newer than the last one, with its receipt. A revision is even,
;; nonzero and below the rollover limit, and only a bound text field takes one.
(def- edit ((app i64) (ix (ptr u8 mut) :borrowed) (n-addr i64) (r-addr i64) (fire i64)) -> i64
  (let* ((n i64 n-addr) (r i64 r-addr) (turn i64 (call-leaf turn app)) (rev i64 (call-leaf get32 r (offsetof AmEvRec arg1_u))))
    (if (or (!= (call-leaf get8 n (offsetof AmTNode kind)) 6) (= fire 0) (= rev 0)
            (>= rev 0xffffff00) (!= (bit-and rev 1) 0))
      (return 1))
    (let ((sp i64 (call-leaf idx-slot app ix 2 (call-leaf get32 n (offsetof AmTNode node_id)))))
      (if (= sp 0) (return -7))
      (if (<= rev (if (!= (call-leaf get32 sp 0) 0)
                    (call-leaf get32 app (+ (offsetof AmApp staged_edit)
                                            (+ (* (- (call-leaf get32 sp 0) 1) (sizeof AmStagedEdit))
                                               (offsetof AmStagedEdit rev))))
                    (call-leaf get32 n (offsetof AmTNode last_host_rev))))
        (return 1))
      (let-mv ((text i64) (err i64)) (call-leaf mk-str app (call-leaf ctx-of app) (call-leaf getw r (offsetof AmEvRec str)) (call-leaf get16 r (offsetof AmEvRec str_len)))
        (let ((text i64 text))
          (if (!= err 0) (return err))
          (call-leaf claim turn sp (offsetof AmTurn staged_edit_count) 1)
          (let* ((at i64 (+ app (+ (offsetof AmApp staged_edit)
                                                  (* (- (call-leaf get32 sp 0) 1) (sizeof AmStagedEdit)))))
                 (receipt i64 (call-leaf receipt app turn (offsetof AmApp text_revs) (sizeof AmTextRevReceipt) (offsetof AmTurn text_rev_count))))
            (call-leaf clear at (sizeof AmStagedEdit))
            (call-leaf copy32 at (offsetof AmStagedEdit field_id) n (offsetof AmTNode field_id))
            (call-leaf copy32 at (offsetof AmStagedEdit old_node_id) n (offsetof AmTNode node_id))
            (call-leaf put32 at (offsetof AmStagedEdit rev) rev)
            (call-leaf put64 at (offsetof AmStagedEdit text) text)
            (call-leaf copy32 receipt (offsetof AmTextRevReceipt field_id) n (offsetof AmTNode field_id))
            (call-leaf put32 receipt (offsetof AmTextRevReceipt rev) rev)
            (return 0)))))))

;; Stage a scroll view's offset, which the latest sample simply replaces.
(def- sv ((app i64) (ix (ptr u8 mut) :borrowed) (n-addr i64) (r-addr i64)) -> i64
  (let* ((n i64 n-addr) (r i64 r-addr) (turn i64 (call-leaf turn app))
         (sp i64 (call-leaf idx-slot app ix 1 (call-leaf get32 n (offsetof AmTNode node_id)))))
    (if (= sp 0) (return -7))
    (call-leaf claim turn sp (offsetof AmTurn staged_sv_count) 0)
    (let ((at i64 (+ app (+ (offsetof AmApp staged_sv) (* (- (call-leaf get32 sp 0) 1) (sizeof AmStagedSv))))))
      (call-leaf clear at (sizeof AmStagedSv))
      (call-leaf copy32 at (offsetof AmStagedSv old_node_id) n (offsetof AmTNode node_id))
      (call-leaf copy64 at (offsetof AmStagedSv scroll_y) r (offsetof AmEvRec arg0))
      (return 0))))

;; Stage a list scroll sample newer than the last one, with its receipt. A sample from an
;; older scroll generation is dropped.
(def- scroll ((app i64) (ix (ptr u8 mut) :borrowed) (n-addr i64) (r-addr i64)) -> i64
  (let ((n i64 n-addr) (r i64 r-addr) (turn i64 (call-leaf turn app)))
    (if (or (!= (call-leaf get8 n (offsetof AmTNode kind)) 9)
            (!= (call-leaf get32 r (offsetof AmEvRec arg4_u)) (call-leaf get32 n (offsetof AmTNode scroll_gen))))
      (return 1))
    (let ((sp i64 (call-leaf idx-slot app ix 0 (call-leaf get32 n (offsetof AmTNode list_id)))))
      (if (= sp 0) (return -7))
      (if (<= (call-leaf get32 r (offsetof AmEvRec aux_seq))
              (if (!= (call-leaf get32 sp 0) 0)
                (call-leaf get32 app (+ (offsetof AmApp staged_scroll)
                                        (+ (* (- (call-leaf get32 sp 0) 1) (sizeof AmStagedScroll))
                                           (offsetof AmStagedScroll sample_seq))))
                (call-leaf get32 n (offsetof AmTNode last_sample_seq))))
        (return 1))
      (call-leaf claim turn sp (offsetof AmTurn staged_scroll_count) 0)
      (let* ((at i64 (+ app (+ (offsetof AmApp staged_scroll)
                                              (* (- (call-leaf get32 sp 0) 1) (sizeof AmStagedScroll)))))
             (receipt i64 (call-leaf receipt app turn (offsetof AmApp scroll_acks) (sizeof AmScrollAckReceipt) (offsetof AmTurn scroll_ack_count))))
        (call-leaf clear at (sizeof AmStagedScroll))
        (call-leaf copy32 at (offsetof AmStagedScroll list_id) n (offsetof AmTNode list_id))
        (call-leaf copy64 at (offsetof AmStagedScroll scroll_y) r (offsetof AmEvRec arg0))
        (call-leaf put32 at (offsetof AmStagedScroll velocity) (call-leaf gi32 r (offsetof AmEvRec arg2)))
        (call-leaf copy32 at (offsetof AmStagedScroll sample_seq) r (offsetof AmEvRec aux_seq))
        (call-leaf copy32 at (offsetof AmStagedScroll origin_gen) r (offsetof AmEvRec arg4_u))
        (call-leaf copy32 receipt (offsetof AmScrollAckReceipt list_id) n (offsetof AmTNode list_id))
        (call-leaf copy32 receipt (offsetof AmScrollAckReceipt origin_scroll_gen) r (offsetof AmEvRec arg4_u))
        (call-leaf copy32 receipt (offsetof AmScrollAckReceipt sample_seq) r (offsetof AmEvRec aux_seq))
        (return 0)))))

;; Stage what one user-interface event carries, then run its handler if the node binds it.
;; The staging leaves answer 1 for an event that is dropped, which runs no handler.
(def- ui-event ((app i64) (ix (ptr u8 mut) :borrowed) (n i64) (r i64) (fire i64)
                        (state i64)) -> (values i64 i64)
  (let* ((kind i64 (call-leaf get8 r (offsetof AmEvRec kind))) (node-kind i64 (call-leaf get8 n (offsetof AmTNode kind)))
         (rc i64 (cond ((= kind 4) (call-leaf edit app ix n r fire))
                       ((= kind 6) (if (= node-kind 8) (call-leaf sv app ix n r)
                                     (call-leaf scroll app ix n r)))
                       ((and (= kind 12) (!= node-kind 8) (!= node-kind 9)) 1)
                       ((and (= kind 18) (!= node-kind 12)) 1)
                       (t 0))))
    (if (!= rc 0) (return (values (if (> rc 0) 0 rc) state)))
    (if (= fire 1) (let-mv ((a i64) (b i64)) (call-leaf update app r state) (return (values a b)))) (return (values 0 state))))

;; Receipt of a consumed completion.
(def- consumed ((app i64) (r-addr i64)) -> void
  (let* ((r i64 r-addr) (turn i64 (call-leaf turn app)) (k i64 (call-leaf t32 turn (- (offsetof AmTurn consumed_count) (offsetof AmTurn consumed_count))))
         (at i64 (+ app (+ (offsetof AmApp consumed) (* k (sizeof AmAsyncReceipt))))))
    (call-leaf clear at (sizeof AmAsyncReceipt))
    (call-leaf put8 at (offsetof AmAsyncReceipt kind) (call-leaf get8 r (offsetof AmEvRec kind)))
    (call-leaf copy32 at (offsetof AmAsyncReceipt id) r (offsetof AmEvRec arg1_u))
    (call-leaf pt32 turn (- (offsetof AmTurn consumed_count) (offsetof AmTurn consumed_count)) (+ k 1))
    (return)))

;; One event, as the event leaf routes it: 0 dropped, 1 a viewport, 2 an update, 3 a
;; completion of a committed effect, and 4 a node to look up.
(def- event ((app i64) (ix (ptr u8 mut) :borrowed) (r-addr i64) (ui i64)
                     (state i64)) -> (values i64 i64)
  (let* ((r i64 r-addr) (route i64 (c-event-route (bit-and (call-leaf comm app) @AM_RT_ADDR_MASK@) 2172 (bit-and r-addr @AM_RT_ADDR_MASK@) (offsetof AmEvRec str) ui)))
    (cond
      ((= route 0) (return (values 0 state)))
      ((= route 1) (return (values (call-leaf vp app r-addr 0) state)))
      ((= route 2) (let-mv ((a i64) (b i64)) (call-leaf update app r-addr state) (return (values a b))))
      ((= route 3)
       (if (or (= (call-leaf async-ok app (call-leaf get8 r (offsetof AmEvRec kind))
                                     (call-leaf get32 r (offsetof AmEvRec arg1_u))) 0)
               (= (call-leaf async-rm (call-leaf turn app) (call-leaf get8 r (offsetof AmEvRec kind))
                                     (call-leaf get32 r (offsetof AmEvRec arg1_u))) 0))
         (return (values 0 state)))
       (call-leaf consumed app r-addr)
       (let-mv ((a i64) (b i64)) (call-leaf update app r-addr state) (return (values a b))))
      ((!= route 4) (return (values -1 state))))
    (if (and (= (call-leaf get64-b ix 0) 0) (!= (call-leaf nbuild app ix) 0)) (return (values -7 state)))
    (let ((n i64 (call-leaf nfind ix (call-leaf get32 r (offsetof AmEvRec target_node_id)))))
      (if (= n 0) (return (values 0 state)))
      (let ((bound i64 (call-leaf binding (call-leaf get64-b ix 24) n (call-leaf get8 r (offsetof AmEvRec kind)))))
        (let-mv ((a i64) (b i64)) (call-leaf ui-event app ix n r-addr
                           (if (and (!= bound 0) (= bound (call-leaf get32 r (offsetof AmEvRec handler_id)))) 1 0)
                           state) (return (values a b)))))))

;;; Code loading.

;; Run init() and commit the resulting State, with no patch and no tree. An error unloads
;; the slot.
(def- boot ((app i64) (slot-addr i64)) -> i64
  (call-leaf begin app 0)
  (let* ((turn i64 (call-leaf turn app)) (slot i64 slot-addr) (st i64 1) (staged i64 1) (rc i64 0))
    (let-mv ((rc2 i64) (v i64)) (call-leaf engine app st slot-addr 0 0 0 0) (set! rc rc2) (set! st v))
    (if (= rc 0)
      (set! rc (c-conforms (bit-and (call-leaf ctx-of app) @AM_RT_ADDR_MASK@) st (bit-and (call-leaf getw slot (offsetof AmCodeSlot desc)) @AM_RT_ADDR_MASK@) (bit-and (call-leaf get32 slot (offsetof AmCodeSlot desc_len)) 4294967295))))
    (if (= rc 0)
      (let-mv ((rc2 i64) (v i64)) (call-leaf gc-stage app st staged) (set! rc rc2) (set! staged v)))
    (call-leaf put64 turn (offsetof AmTurn staged_state) staged)
    (if (!= rc 0)
      (progn
        (call-leaf rollback app)
        (call-leaf put8 slot (offsetof AmCodeSlot loaded) 0)
        (return rc)))
    (call-leaf pc32 app (- (offsetof AmApp state_active) (offsetof AmApp code_active))
               (bit-xor (call-leaf c32 app (- (offsetof AmApp state_active) (offsetof AmApp code_active))) 1))
    (call-leaf copy64 app (offsetof AmApp committed_state) turn (offsetof AmTurn staged_state))
    (if (!= (call-leaf get8 turn (offsetof AmTurn compacted)) 0)
      (call-leaf pc32 app (- (offsetof AmApp old_active) (offsetof AmApp code_active)) (bit-xor (call-leaf c32 app (- (offsetof AmApp old_active) (offsetof AmApp code_active))) 1)))
    (call-leaf reset app (offsetof AmApp frame))
    (call-leaf put64 turn (offsetof AmTurn token) 0)
    (call-leaf ctx app slot-addr)
    (call-leaf stat32 app (offsetof AmAppStats old_gen_used) (call-leaf old-n app))
    (return 0)))

;; Enter an idle app whose active slot is still free, or leave it again with the reason.
;; A null code argument is refused here, so neither loader has to ask.
(def- load0 ((app i64) (code (ptr u8))) -> i64
  (let ((rc i64 (call-leaf am_app_enter (call-leaf ptr-of app))))
    (if (!= rc 0) (return rc))
    (set! rc (call-leaf guard app 0 0 0))
    (if (and (= rc 0)
             (or (!= (call-leaf get8 (call-leaf active app) (offsetof AmCodeSlot loaded)) 0) (ptr-null? code)))
      (set! rc -1))
    (if (!= rc 0) (call-leaf am_app_leave (call-leaf ptr-of app)))
    (return rc)))

;; Load bytecode into the active slot and boot it. An AOT-only build has no loader, so its
;; stub refuses the module and the slot stays free.
(def am_app_load_bytecode ((app (ptr u8 mut)) (ambc (ptr u8)) (n usize)) -> i32
  (let ((a i64 (ptr-addr app)))
  (let ((rc i64 (call-leaf load0 a ambc)))
    (if (!= rc 0) (return rc))
    (let ((slot i64 (call-leaf active a)))
      (set! rc (call-leaf rt-vm-load a slot ambc n))
      (if (= rc 0) (set! rc (call-leaf boot a slot))
        (call-leaf put8 slot (offsetof AmCodeSlot loaded) 0))
      (progn (call-leaf am_app_leave app) (return rc))))))

;; Check an AOT table against the profile, the host policy and its own schema. The
;; AOT-only Wasm core imports its app module, so the table has no code, and nothing there
;; reads the schema hash.
(def- aot-ok ((app i64) (vt (ptr u8))) -> i64
  (let ((vtv i64 (ptr-addr vt)))
  (if (or (!= (call-leaf get32 vtv (offsetof AmAotVTable abi_version)) 1)
          (= (call-leaf getw vtv (offsetof AmAotVTable schema_desc)) 0))
    (return -1))
  (if (and (= @AM_RT_WASM_AOT@ 0)
           (or (= (call-leaf getw vtv (offsetof AmAotVTable fn_init)) 0)
               (= (call-leaf getw vtv (offsetof AmAotVTable fn_update)) 0)
               (= (call-leaf getw vtv (offsetof AmAotVTable fn_view)) 0)))
    (return -1))
  (let ((caps i64 (call-leaf get32 vtv (offsetof AmAotVTable cap_mask))))
    (if (!= (bit-and caps (bit-not (call-leaf caps (call-leaf c8 app (- (offsetof AmApp profile) (offsetof AmApp code_active)))))) 0)
      (return -22))
    (if (!= (bit-and caps (bit-not (call-leaf get32 app (offsetof AmApp host_policy_mask)))) 0)
      (return -23))
    (if (!= (c-schema-check (bit-and (call-leaf getw vtv (offsetof AmAotVTable schema_desc)) @AM_RT_ADDR_MASK@) (bit-and (call-leaf get32 vtv (offsetof AmAotVTable schema_desc_len)) 4294967295)) 0)
      (return -22))
    (if (and (= @AM_RT_WASM_AOT@ 0)
             (!= (c-schema-hash (bit-and (call-leaf getw vtv (offsetof AmAotVTable schema_desc)) @AM_RT_ADDR_MASK@) (bit-and (call-leaf get32 vtv (offsetof AmAotVTable schema_desc_len)) 4294967295))
                 (call-leaf get64 vtv (offsetof AmAotVTable schema_hash))))
      (return -22))
    (return 0))))

;; Register an AOT module in the active slot and boot it.
(def am_app_register_aot ((app (ptr u8 mut)) (vt (ptr u8))) -> i32
  (let ((vtv i64 (ptr-addr vt)))
  (let ((a i64 (ptr-addr app)))
  (let ((rc i64 (call-leaf load0 a vt)))
    (if (!= rc 0) (return rc))
    (set! rc (call-leaf aot-ok a vt))
    (if (= rc 0)
      (let ((slot i64 (call-leaf active a)))
        (call-leaf put8 slot (offsetof AmCodeSlot is_aot) 1)
        (call-leaf put8 slot (offsetof AmCodeSlot aot_has_render_row)
                   (if (= (call-leaf getw vtv (offsetof AmAotVTable fn_render_row)) 0) 0 1))
        (call-leaf putw slot (offsetof AmCodeSlot aot) vtv)
        (call-leaf copy32 slot (offsetof AmCodeSlot cap_mask) vtv (offsetof AmAotVTable cap_mask))
        (if (= @AM_RT_WASM_AOT@ 0)
          (progn
            (call-leaf clear (+ slot (offsetof AmCodeSlot hdr)) (sizeof AmBcHeader))
            (call-leaf put16 slot (+ (offsetof AmCodeSlot hdr) (offsetof AmBcHeader entry_migrate)) 65535)
            (call-leaf put16 slot (+ (offsetof AmCodeSlot hdr) (offsetof AmBcHeader entry_render_row)) 65535)
            (call-leaf copy64 slot (offsetof AmCodeSlot schema_hash) vtv (offsetof AmAotVTable schema_hash))))
        (call-leaf putw slot (offsetof AmCodeSlot desc) (call-leaf getw vtv (offsetof AmAotVTable schema_desc)))
        (call-leaf copy32 slot (offsetof AmCodeSlot desc_len) vtv (offsetof AmAotVTable schema_desc_len))
        (call-leaf put32 slot (offsetof AmCodeSlot bc_len) 0)
        (call-leaf reset slot (offsetof AmCodeSlot str_arena))
        (call-leaf clear (call-leaf getw slot (offsetof AmCodeSlot strs))
                   (* (call-leaf get32 a (+ (offsetof AmApp cfg) (offsetof AmSlabConfig bc_max_strs))) 8))
        (call-leaf put8 slot (offsetof AmCodeSlot loaded) 1)
        (set! rc (call-leaf boot a slot))))
    (progn (call-leaf am_app_leave app) (return rc))))))

;;; Step, recovery and quarantine.

;; Emit the committed tree again as a full reset, recording a mismatch when asked.
(def- recovery ((app i64) (patch i64) (record i64) (me i64) (ms i64)) -> i64
  (if (= (call-leaf c8 app (- (offsetof AmApp has_tree) (offsetof AmApp code_active))) 0) (return -1))
  (if (>= (call-leaf c32 app (- (offsetof AmApp next_view_epoch) (offsetof AmApp code_active))) 0xffffff00) (return -18))
  (call-leaf begin app 2)
  (let* ((turn i64 (call-leaf turn app))
         (tb i64 (call-leaf tree app))
         (insets i64 (+ turn (+ (offsetof AmTurn vp) (offsetof AmViewport safe_left)))))
    ;; The tree has the generation and viewport it was laid out for, and later profiles
    ;; keep the other insets apart.
    (call-leaf copy-at (+ turn (offsetof AmTurn measure_env_gen)) (+ tb (offsetof AmTreeHdr measure_env_gen)) 24)
    (call-leaf clear insets 12)
    (if (and (!= (call-leaf get32 tb (offsetof AmTreeHdr env_off)) 0)
             (<= (+ (call-leaf get32 tb (offsetof AmTreeHdr env_off)) (sizeof AmWave3EnvBlock))
                 (call-leaf get32 tb (offsetof AmTreeHdr cap))))
      (call-leaf copy-at insets (+ tb (call-leaf get32 tb (offsetof AmTreeHdr env_off))) 12))
    (let ((n i64 (call-leaf rec app 2)))
      (if (< n 0)
        (progn (call-leaf rollback app) (return n)))
      (call-leaf pt8 turn (- (offsetof AmTurn record_mismatch) (offsetof AmTurn consumed_count)) record)
      (call-leaf pt32 turn (- (offsetof AmTurn mismatch_epoch) (offsetof AmTurn consumed_count)) me)
      (call-leaf pt32 turn (- (offsetof AmTurn mismatch_seq) (offsetof AmTurn consumed_count)) ms)
      (return (call-leaf stage-patch app n patch)))))

;; Quarantine one stale completion. The batch leaf routes only a lone event here.
(def- quarantine ((app i64) (patch i64)) -> i64
  (let ((r i64 (call-leaf evr app)))
    (if (or (and (!= (call-leaf get8 r (offsetof AmEvRec kind)) 8) (!= (call-leaf get8 r (offsetof AmEvRec kind)) 9))
            (!= (call-leaf get32 r (offsetof AmEvRec arg3_u)) (call-leaf c32 app (- (offsetof AmApp committed_code_epoch) (offsetof AmApp code_active))))
            (= (call-leaf async-ok app (call-leaf get8 r (offsetof AmEvRec kind))
                                     (call-leaf get32 r (offsetof AmEvRec arg1_u))) 0))
      (return -1))
    (call-leaf begin app 3)
    (call-leaf async-rm (call-leaf turn app) (call-leaf get8 r (offsetof AmEvRec kind)) (call-leaf get32 r (offsetof AmEvRec arg1_u)))
    (call-leaf consumed app r)
    (call-leaf header app (call-leaf c32 app (- (offsetof AmApp committed_view_epoch) (offsetof AmApp code_active)))
               (call-leaf c32 app (- (offsetof AmApp committed_frame_seq) (offsetof AmApp code_active))) 0)
    (return (call-leaf stage-patch app 20 patch))))

;; The clamped window of one scroll, through a slice the extern can spill.

;; The 120 Hz scroll path. A batch that leaves state, effects, viewport and code alone,
;; and the rows of the only live list materialized, needs no view, layout or reconciliation:
;; emit the list window, or no operation at all, and commit the scroll in place. The patch
;; and the committed tree are those of the full path, which takes over on 0.
(def- fast ((app i64) (patch i64)) -> (values i64 i64)
  (let ((scroll i64 (call-leaf work-buf app)))
  (let* ((turn i64 (call-leaf turn app))
         (cb i64 (call-leaf tree app))
         (list-idx i64 (c-scroll-candidate (bit-and turn @AM_RT_ADDR_MASK@) (offsetof AmTurn ef) (bit-and cb @AM_RT_ADDR_MASK@) (call-leaf get32 app (+ (offsetof AmApp cfg) (offsetof AmSlabConfig tree_snapshot_bytes))) (call-leaf get32 app (+ (offsetof AmApp staged_sv)
                                                                   (offsetof AmStagedSv old_node_id))) (call-leaf get32 app (offsetof AmApp mcache_env_gen)) (call-leaf c32 app (- (offsetof AmApp committed_frame_seq) (offsetof AmApp code_active))))))
    (if (< list-idx 0) (return (values 0 0)))
    (let* ((o i64 (+ (call-leaf nodes cb) (* list-idx (sizeof AmTNode))))
           (ss i64 (+ app (offsetof AmApp staged_scroll)))
           (is-sv i64 (if (= (call-leaf t32 turn (- (offsetof AmTurn staged_sv_count) (offsetof AmTurn consumed_count))) 0) 0 1))
           (raw i64 (if (= is-sv 1)
                      (call-leaf get64 app (+ (offsetof AmApp staged_sv) (offsetof AmStagedSv scroll_y)))
                      (call-leaf get64 ss (offsetof AmStagedScroll scroll_y)))))
      (if (= (c-scroll-window (bit-and o @AM_RT_ADDR_MASK@) (sizeof AmTNode) (bit-and ss @AM_RT_ADDR_MASK@) (sizeof AmStagedScroll) raw is-sv (call-leaf ptr-of scroll)) 0) (return (values 0 0)))
      (let ((clamped i64 (call-leaf get64 scroll 0)) (n i64 20) (ops i64 0) (seq i64 0))
        (if (= is-sv 0)
          (progn
            (if (or (!= clamped (call-leaf get64 o (offsetof AmTNode eff_scroll)))
                    (!= (call-leaf get32 scroll 8) (call-leaf get32 o (offsetof AmTNode scroll_gen))))
              (progn
                (set! n (+ n 57))
                (set! ops 1)
                (if (< (call-leaf get32 app (+ (offsetof AmApp cfg) (offsetof AmSlabConfig patch_buf_bytes))) n)
                  (return (values 0 0)))
                (call-leaf put8 (call-leaf getw app (offsetof AmApp patch_buf)) 20 13)
                (c-rec-window (bit-and app @AM_RT_ADDR_MASK@) (call-leaf slab-n app) (+ (- (call-leaf getw app (offsetof AmApp patch_buf)) app) 20) (- o app) clamped (call-leaf get32 scroll 8))))
            (call-leaf put32 ss (offsetof AmStagedScroll sample_seq) (call-leaf get64 scroll 16))
            (call-leaf put32 ss (offsetof AmStagedScroll origin_gen) (call-leaf get64 scroll 8))))
        (call-leaf put32 ss (offsetof AmStagedScroll list_id) list-idx)
        (call-leaf put64 ss (offsetof AmStagedScroll scroll_y) clamped)
        (call-leaf pt8 turn (- (offsetof AmTurn fast_scroll_state) (offsetof AmTurn consumed_count)) (if (= is-sv 1) 3 2))
        (set! seq (+ (call-leaf c32 app (- (offsetof AmApp committed_frame_seq) (offsetof AmApp code_active))) 1))
        (call-leaf put32 turn (offsetof AmTurn staged_frame_seq) seq)
        (call-leaf header app (call-leaf get32 turn (offsetof AmTurn staged_view_epoch)) seq ops)
        (call-leaf put8 turn (offsetof AmTurn tree_changed) 1)
        (call-leaf stat32 app (offsetof AmAppStats last_patch_bytes) n)
        (call-leaf stat32 app (offsetof AmAppStats last_patch_ops) ops)
        (call-leaf reset app (offsetof AmApp frame))
        (return (values 1 (call-leaf stage-patch app n patch)))))))
)

;; Run the events of one batch. A lone event looks its target up once, so it searches the
;; nodes without an index.
(def- events-in ((app i64) (hdr (ptr u8 mut) :borrowed) (ui i64) (state0 i64) (ix (ptr u8 mut) :borrowed)) -> (values i64 i64)
  (let ((count i64 (call-leaf get32-b hdr (offsetof AmEvHdr event_count))) (rc i64 0) (i i64 0) (state i64 state0))
    (progn
      (call-leaf put64-b ix 0 (if (= count 1) 1 0))
      (call-leaf put64-b ix 24 (call-leaf tree app))
      (call-leaf put64-b ix 56 (c-table-cap count 16))
      (while (and (< i count) (= rc 0))
        (let-mv ((rc2 i64) (v i64)) (call-leaf event app ix
                            (+ (call-leaf evr app) (* i (sizeof AmEvRec))) ui state) (set! rc rc2) (set! state v))
        (set! i (+ i 1)))
      (return (values rc state)))))
(def- events ((app i64) (hdr (ptr u8 mut) :borrowed) (ui i64) (state0 i64)) -> (values i64 i64)
  (alloca-fixed ix (array u8 64)
    (call-leaf clear-b ix 64)
    (let-mv ((a i64) (b i64)) (call-leaf events-in app hdr ui state0 ix) (return (values a b)))))

;; One batch, as the batch leaf routes it: 1 a resize pair, 2 quarantine, 3 recovery, 4 a
;; mismatch to record, 5 the same mismatch again, 8 user-interface events allowed and 16 a
;; full reset, with the last three combined.
(def- step-in ((app i64) (amev (ptr u8)) (n i64) (patch i64) (measure i64) (hdr (ptr u8 mut) :borrowed)) -> i64
  (let ((rc i64 (call-leaf guard app 0 0 0)))
    (if (!= rc 0) (return rc))
    (if (or (= (call-leaf get8 (call-leaf active app) (offsetof AmCodeSlot loaded)) 0) (ptr-null? amev))
      (return -1))
    (set! rc (c-events (bit-and (call-leaf c8 app (- (offsetof AmApp profile) (offsetof AmApp code_active))) 4294967295) (bit-and (ptr-addr amev) @AM_RT_ADDR_MASK@) (bit-and n @AM_RT_ADDR_MASK@) hdr (bit-and (call-leaf evr app) @AM_RT_ADDR_MASK@) (bit-and 1024 4294967295)))
    (if (!= rc 0) (return rc))
    (let ((route i64 (c-batch-route (bit-and (call-leaf comm app) @AM_RT_ADDR_MASK@) 2172 hdr (sizeof AmEvHdr) (bit-and (call-leaf evr app) @AM_RT_ADDR_MASK@) (* 1024 (sizeof AmEvRec)))))
      (if (< route 0) (return route))
      (cond
        ((= route 2) (return (call-leaf quarantine app patch)))
        ((= route 3) (return (call-leaf recovery app patch 0 0 0)))
        ((= route 4) (return (call-leaf recovery app patch 1 (call-leaf get32-b hdr (offsetof AmEvHdr view_epoch))
                                                      (call-leaf get32-b hdr (offsetof AmEvHdr last_applied_frame_seq)))))
        ((= route 5) (return 0)))
      (call-leaf begin app 0)
      (let ((turn i64 (call-leaf turn app)) (state i64 (call-leaf c64 app (- (offsetof AmApp committed_state) (offsetof AmApp code_active)))))
        (if (!= (bit-and route 16) 0) (call-leaf put8 turn (offsetof AmTurn want_full_reset) 1))
        (if (!= (bit-and route 1) 0)
          (progn
            (set! rc (call-leaf insets app (call-leaf evr app)
                                (+ (call-leaf evr app) (sizeof AmEvRec))))
            (if (= rc 0)
              (let-mv ((rc2 i64) (v i64)) (call-leaf update app (+ (call-leaf evr app) (sizeof AmEvRec)) state)
                (set! rc rc2) (set! state v))))
          (let-mv ((rc2 i64) (v i64)) (call-leaf events app hdr (if (= (bit-and route 8) 0) 0 1) state) (set! rc rc2) (set! state v)))
        (if (!= rc 0)
          (progn (call-leaf rollback app) (return rc)))
        (call-leaf reset app (offsetof AmApp scratch))
        (if (and (= (call-leaf t8 turn (- (offsetof AmTurn fast_scroll_state) (offsetof AmTurn consumed_count))) 0)
                 (= state (call-leaf c64 app (- (offsetof AmApp committed_state) (offsetof AmApp code_active)))))
          (let-mv ((hit i64) (fast-rc i64)) (call-leaf fast app patch)
            (if (= hit 1) (return fast-rc))))
        (return (call-leaf view app state
                           (if (= state (call-leaf c64 app (- (offsetof AmApp committed_state) (offsetof AmApp code_active)))) 0 1)
                           patch measure))))))
(def- step ((app i64) (amev (ptr u8)) (n i64) (patch i64) (measure i64)) -> i64
  (alloca-fixed hdr (array u8 16)
    (call-leaf clear-b hdr 16)
    (return (call-leaf step-in app amev n patch measure hdr))))

;; Run one event batch, leaving a measure round or a patch pending.
(def am_app_step ((app (ptr u8 mut)) (amev (ptr u8)) (n usize) (patch (ptr u8 mut)) (measure (ptr u8 mut))) -> i32
  (let ((rc i64 (call-leaf am_app_enter app)))
    (if (!= rc 0) (return rc))
    (if (or (ptr-null? patch) (ptr-null? measure))
      (progn (call-leaf am_app_leave app) (return -1)))
    (call-leaf env (ptr-addr patch) (ptr-addr measure))
    (set! rc (call-leaf step (ptr-addr app) amev n (ptr-addr patch) (ptr-addr measure)))
    (progn (call-leaf am_app_leave app) (return rc))))

;; Emit the full reset a host applies when its tree and the engine's disagree.
(def am_app_emit_recovery_reset ((app (ptr u8 mut)) (patch (ptr u8 mut))) -> i32
  (let ((rc i64 (call-leaf am_app_enter app)))
    (if (!= rc 0) (return rc))
    (set! rc (call-leaf guard (ptr-addr app) 0 0 0))
    (if (and (= rc 0) (ptr-null? patch)) (set! rc -1))
    (if (= rc 0)
      (progn
        (call-leaf clear (ptr-addr patch) (sizeof AmPatchEnvelope))
        (set! rc (call-leaf recovery (ptr-addr app) (ptr-addr patch) 0 0 0))))
    (progn (call-leaf am_app_leave app) (return rc))))

;; Check a measure reply against the pending round, then let the leaf read its rows.
(def- meas-ok ((app i64) (token i64) (ammr (ptr u8)) (n i64)) -> i64
  (let* ((turn i64 (call-leaf turn app)) (round u32 0) (tok u64 0) (gen u32 0) (count u32 0)
         (rc i64 (c-ammr-header (bit-and (ptr-addr ammr) @AM_RT_ADDR_MASK@) (bit-and n @AM_RT_ADDR_MASK@) (slot-addr round) (slot-addr tok) (slot-addr gen) (slot-addr count))))
    (if (!= rc 0) (return rc))
    (if (or (!= tok token) (!= (bit-and round 65535) (bit-and (call-leaf t32 turn (- (offsetof AmTurn measure_round) (offsetof AmTurn consumed_count))) 65535)))
      (return -1))
    (if (!= gen (call-leaf get32 turn (offsetof AmTurn measure_env_gen))) (return -15))
    (if (!= count (call-leaf get32 app (offsetof AmApp mreq_count))) (return -1))
    (return (c-measure-replies (bit-and (+ app (offsetof AmApp mreqs)) @AM_RT_ADDR_MASK@) (* count (sizeof AmMReq)) (bit-and (ptr-addr ammr) @AM_RT_ADDR_MASK@) n))))

;; Answer the pending measure round: cache every measurement, then lay out again.
(def am_app_provide_measures ((app (ptr u8 mut)) (token u64) (ammr (ptr u8)) (n usize) (patch (ptr u8 mut))
                              (measure (ptr u8 mut))) -> i32
  (let ((mr i64 (ptr-addr ammr)))
  (let ((a i64 (ptr-addr app)))
  (let ((rc i64 (call-leaf am_app_enter app)))
    (if (!= rc 0) (return rc))
    (set! rc (if (or (ptr-null? patch) (ptr-null? measure) (ptr-null? ammr)
                     (!= (call-leaf guard a 1 token 0) 0))
               -1 (call-leaf meas-ok a token ammr n)))
    (if (!= rc 0)
      (progn (call-leaf am_app_leave app) (return rc)))
    (call-leaf env (ptr-addr patch) (ptr-addr measure))
    (let ((i i64 0) (count i64 (call-leaf get32 a (offsetof AmApp mreq_count))))
      (while (< i count)
        (let* ((p i64 (+ 24 (* 12 i)))
               (q i64 (+ a (+ (offsetof AmApp mreqs)
                                               (* (- (call-leaf get32 mr p)
                                                     (call-leaf get32 a (+ (offsetof AmApp mreqs)
                                                                             (offsetof AmMReq req_id))))
                                                  (sizeof AmMReq)))))
               (k i64 (+ q (offsetof AmMReq font_id)))
               (mrc i64 (c-layout-insert (bit-and a @AM_RT_ADDR_MASK@) (call-leaf slab-n a) (call-leaf get64 k 0) (call-leaf get64 k 8) (+ (- (call-leaf getw a (offsetof AmApp mmq_buf)) a)
                                            (call-leaf get32 q (offsetof AmMReq text_off))) (sar (shl (call-leaf get32 mr (+ p 4)) 32) 32) (sar (shl (call-leaf get32 mr (+ p 8)) 32) 32))))
          (if (!= mrc 0)
            (progn
              (call-leaf am_turn_rollback app)
              (progn (call-leaf am_app_leave app) (return mrc)))))
        (set! i (+ i 1))))
    (set! rc (call-leaf pipeline a (ptr-addr patch) (ptr-addr measure)))
    (progn (call-leaf am_app_leave app) (return rc))))))

;;; Commit, abort, effects and stats.

;; Commit a pending patch. A fast scroll turn also writes its scroll into the committed
;; node it named.
(def am_app_commit ((app (ptr u8 mut)) (token u64)) -> i32
  (let ((a i64 (ptr-addr app)))
  (let ((rc i64 (call-leaf am_app_enter app)))
    (if (!= rc 0) (return rc))
    (let* ((turn i64 (call-leaf turn a)) (old-slot i64 (call-leaf c32 a (- (offsetof AmApp code_active) (offsetof AmApp code_active))))
           (n i64 (if (and (!= (call-leaf get8 turn (offsetof AmTurn tree_changed)) 0)
                                    (>= (call-leaf t8 turn (- (offsetof AmTurn fast_scroll_state) (offsetof AmTurn consumed_count))) 2))
                             (+ (call-leaf nodes
                                                 (call-leaf tree-at a (call-leaf c32 a (- (offsetof AmApp tree_active) (offsetof AmApp code_active))))) (* (call-leaf get32 a (+ (offsetof AmApp staged_scroll)
                                                                 (offsetof AmStagedScroll list_id)))
                                         (sizeof AmTNode)))
                             0)))
      (if (or (!= (call-leaf guard a 2 token @AM_RT_AOT@) 0)
              (!= (c-turn-commit (bit-and (call-leaf comm a) @AM_RT_ADDR_MASK@) 2172 (bit-and turn @AM_RT_ADDR_MASK@) (offsetof AmTurn ef) (bit-and n @AM_RT_ADDR_MASK@) (if (= n 0) 0 (sizeof AmTNode)) (bit-and (+ a (offsetof AmApp staged_scroll)) @AM_RT_ADDR_MASK@) (sizeof AmStagedScroll)) 0))
        (progn (call-leaf am_app_leave app) (return -1)))
      (if (and (= @AM_RT_AOT@ 0) (!= (call-leaf c32 a (- (offsetof AmApp code_active) (offsetof AmApp code_active))) old-slot))
        (call-leaf put8 (call-leaf code a old-slot) (offsetof AmCodeSlot loaded) 0))
      (call-leaf copy-at (+ a (offsetof AmApp committed_measure_env_gen)) (+ turn (offsetof AmTurn measure_env_gen)) (+ 4 (sizeof AmViewport)))
      (call-leaf copy-at (+ a (offsetof AmApp pending_async)) (+ turn (offsetof AmTurn pending_async))
                 (* (call-leaf get32 turn (offsetof AmTurn pending_async_count)) (sizeof AmAsyncSlot)))
      (call-leaf reset a (offsetof AmApp frame))
      (call-leaf ctx a (call-leaf active a))
      (call-leaf stat32 a (offsetof AmAppStats old_gen_used) (call-leaf old-n a))
      (progn (call-leaf am_app_leave app) (return 0))))))

;; Roll a pending turn back for the host's reason. A host reset forces the next full reset.
(def am_app_abort ((app (ptr u8 mut)) (token u64) (reason i32)) -> i32
  (let ((a i64 (ptr-addr app)))
  (let ((rc i64 (call-leaf am_app_enter app)))
    (if (!= rc 0) (return rc))
    (if (!= (call-leaf guard a 3 token reason) 0)
      (progn (call-leaf am_app_leave app) (return -1)))
    (call-leaf am_turn_rollback app)
    (call-leaf ctx a (call-leaf active a))
    (if (= reason 2) (call-leaf pc8 a (- (offsetof AmApp force_full_reset) (offsetof AmApp code_active)) 1))
    (progn (call-leaf am_app_leave app) (return 0)))))

;; Borrow the committed effects span until the host acknowledges it.
(def am_app_read_effects ((app (ptr u8 mut)) (out-buf (ptr u8 mut)) (out-len (ptr u32 mut))) -> i32
  (let ((a i64 (ptr-addr app)))
  (let ((rc i64 (call-leaf am_app_enter app)))
    (if (!= rc 0) (return rc))
    (if (or (ptr-null? out-buf) (ptr-null? out-len))
      (progn (call-leaf am_app_leave app) (return -1)))
    (let ((live i64 (call-leaf c8 a (- (offsetof AmApp unacked_effects) (offsetof AmApp code_active)))))
      (call-leaf putw (ptr-addr out-buf) 0 (if (!= live 0) (call-leaf getw a (offsetof AmApp effect_buf)) 0))
      (call-leaf cap out-len (if (!= live 0) (call-leaf c32 a (- (offsetof AmApp effect_len) (offsetof AmApp code_active))) 0))
      (progn (call-leaf am_app_leave app) (return 0))))))

;; Release the effects span, which also unblocks the next turn.
(def am_app_ack_effects ((app (ptr u8 mut))) -> i32
  (let ((rc i64 (call-leaf am_app_enter app)))
    (if (!= rc 0) (return rc))
    (call-leaf pc8 (ptr-addr app) (- (offsetof AmApp unacked_effects) (offsetof AmApp code_active)) 0)
    (call-leaf pc32 (ptr-addr app) (- (offsetof AmApp effect_len) (offsetof AmApp code_active)) 0)
    (progn (call-leaf am_app_leave app) (return 0))))

;; The counters of the last turns, with the old space as it stands now.
(def am_app_get_stats ((app (ptr u8)) (out (ptr u8 mut))) -> void
  (if (or (ptr-null? app) (ptr-null? out)) (return))
  (call-leaf copy-at (ptr-addr out) (+ (ptr-addr app) (offsetof AmApp stats)) (sizeof AmAppStats))
  (call-leaf put32-b out (offsetof AmAppStats old_gen_used)
             (call-leaf old-n (ptr-addr app)))
  (return))

;; What the last committed frame was built from.
(def am_app_committed_view_epoch ((app (ptr u8))) -> u32
  (return (if (ptr-null? app) 0 (call-leaf c32 (ptr-addr app) (- (offsetof AmApp committed_view_epoch) (offsetof AmApp code_active))))))
(def am_app_committed_code_epoch ((app (ptr u8))) -> u32
  (return (if (ptr-null? app) 0 (call-leaf c32 (ptr-addr app) (- (offsetof AmApp committed_code_epoch) (offsetof AmApp code_active))))))
(def am_app_committed_frame_seq ((app (ptr u8))) -> u32
  (return (if (ptr-null? app) 0 (call-leaf c32 (ptr-addr app) (- (offsetof AmApp committed_frame_seq) (offsetof AmApp code_active))))))

;; Whether a value is a struct of the expected type, as an Alien boolean.
(def am_rt_struct_pred ((ctx (ptr u8 mut)) (obj u64) (tag u32) (err (ptr u32 mut))) -> u64
  (let ((so i64 (call-leaf obj (ptr-addr ctx) obj 4)))
    (return (if (and (!= so 0) (= (call-leaf get32 so (offsetof AmStructObj type_tag)) tag)) 17 9))))
