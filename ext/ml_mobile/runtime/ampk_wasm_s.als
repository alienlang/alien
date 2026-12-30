;;; Wasm32 AMPK slab accounting, two-stage open protocol, synchronous open driver, RGB8 ingress and WASI transport.
;;;
;;; This module owns the C ABI, storage and the WASI preview1 transport (fd_filestat_get, fd_pread), including the
;;; reader callbacks and their per-call stack buffers. ampk_wasm.c retains only linked C validators and indirect
;;; reader callbacks. tests/ml_mobile/mlm_abi_pins.aln pins every C offset.
;;; Browser links export no WASI entry points, so wasm-ld --gc-sections discards the transport and both imports.
;;; A verdict is 0 for success or `code | text offset << 4`. Negative values ask the adapter for an effect:
;;;   -1 query size, -2 read n bytes at off into buf, -3 probe one byte at off, -4 compute the budget (kind 0) or
;;;   begin, -5 write, -6 return the last C status, -7 validate the loaded structure.

;; One synchronous transfer. Package kind: 0 budget, 1 caller reader, 2 WASI package.
(struct-layout ampk_wasm_io
  (size u64) (off u64) (total u64) (buf usize) (got usize) (n u32) (gen u32) (req u32) (pos u32)
  (kind u32) (seq u32) (state u32) (pass u32) (width u32) (height u32)
  ;; Image model and dimension-output addresses.
  (model usize) (out_w usize) (out_h usize))

(static-buf control 16384 :align 64)
(static-buf messages 4096 :align 64)
;; The public read plan (3080 bytes), then one slab destination per request.
(static-buf ampk_wasm_s_plan 4104 :align 8 :export)
(static-buf cursors 1024 :align 8)
(static-u32 serial 0)
(static-u32 pending 0)
(static-u32 structures 0)
(static-u32 open-model 0)
(static-i64 file-size 0)
(static-i64 structure-size 0)
(static-i64 ceiling 0)

;; Share checked operations across the open and transfer paths. Keep ABI offsets at the call sites.
(def- get-32 ((s (slice u8)) (off i64)) -> i64 (return (load-u32 s off)))
(def- get-64 ((s (slice u8)) (off i64)) -> i64 (return (load-u64 s off)))
(def- put-32 ((s (slice u8 mut)) (off i64) (v i64)) -> i64 (put-u32! s off v) (return 0))
(def- put-64 ((s (slice u8 mut)) (off i64) (v i64)) -> i64 (put-u64! s off v) (return 0))

;; Share the checked bulk loops. The META prefix and its destination may overlap on reopen.
(def- move-bytes ((dst (slice u8 mut)) (d i64) (src (slice u8)) (s i64) (n i64)) -> i64
  (slice-memmove! dst d src s n)
  (return 0))

;; Copy a staged chunk into the slab in 32-byte strides. The stage sits in static storage below the slab,
;; so these ranges never overlap, and the subslices reject a bad range before any byte moves. -Os outlines
;; slice-memmove!'s address checks into a call per eight bytes, which this hot path can't afford; the small
;; and possibly overlapping moves above keep the checked memmove.
(def ampk_wasm_s_copy ((dst (slice u8 mut)) (d i64) (src (slice u8)) (s i64) (n i64)) -> i64
  (slice-sub out dst d n)
  (slice-sub in src s n)
  (let ((i i64 0))
    (while (<= (+ i 32) n)
      (put-u64! out i (load-u64 in i))
      (put-u64! out (+ i 8) (load-u64 in (+ i 8)))
      (put-u64! out (+ i 16) (load-u64 in (+ i 16)))
      (put-u64! out (+ i 24) (load-u64 in (+ i 24)))
      (set! i (+ i 32)))
    (while (< i n)
      (put! out i (at in i))
      (set! i (+ i 1))))
  (return 0))

(def- fill-bytes ((dst (slice u8 mut)) (d i64) (v i64) (n i64)) -> i64
  (slice-memset! dst d v n)
  (return 0))

(def- compare-bytes ((a (slice u8)) (a-off i64) (b (slice u8)) (b-off i64) (n i64)) -> i64
  (return (slice-memcmp a a-off b b-off n)))

;; The byte offsets in this layout index the matching lines in diagnostic-text.
(struct-layout Diagnostic
  (metal_policy u8)
  (use_wasi u8)
  (wasm_size u8)
  (copy_weights u8)
  (backend_enum u8)
  (metal_backend u8)
  (open_pending u8)
  (begin_args u8)
  (overlap u8)
  (memory_ceiling u8)
  (prefix_output u8)
  (cpu_tier u8)
  (prefix_validation u8)
  (ceiling_limit u8)
  (read_plan_limit u8)
  (structure_grow u8)
  (stale_generation u8)
  (request_index u8)
  (premature_weights u8)
  (write_range u8)
  (nonzero_gap u8)
  (outside_slab u8)
  (bulk_ceiling u8)
  (bulk_grow u8)
  (out_overlap u8)
  (incomplete_structure u8)
  (final_length u8)
  (incomplete_request u8)
  (finish_ceiling u8)
  (budget_args u8)
  (reader_args u8)
  (wasi_args u8)
  (size_query u8)
  (reader_size u8)
  (wasi_file u8)
  (wasi_prefix u8)
  (short_prefix u8)
  (reader_short u8)
  (wasi_short u8)
  (eof_probe u8)
  (reader_final_size u8)
  (wasi_final_size u8)
  (image_args u8)
  (image_model u8)
  (image_ingress u8)
  (rgb8_magic u8)
  (rgb8_dimensions u8)
  (rgb8_size u8)
  (rgb8_file u8)
  (rgb8_header u8)
  (rgb8_payload u8)
  ;; The structure errors in the order of ampk_wasm_s_section.
  (tail_truncated u8)
  (tail_count u8)
  (tail_key u8)
  (tail_whisper_key u8)
  (tail_duplicate u8)
  (tail_bounds u8)
  (tail_utf8 u8)
  (tail_ids u8)
  (tail_id_range u8)
  (tensors u8)
  (plan u8))

;; Each message has a stable run-time address in the messages buffer.
(const-bytes diagnostic-text "unknown metal_profile_policy
use ampk_wasi_open_fd or ampk_wasm_open_begin on WebAssembly
invalid wasm32 package size
WebAssembly supports copy weights mode only
unknown backend enum
Metal backend unavailable on WebAssembly
another model is open or an open is pending
invalid arguments to ampk_wasm_open_begin
output buffers overlap runtime slab or each other
WebAssembly open requires a non-zero memory_ceiling
invalid prefix or output buffer
requested CPU tier unsupported in this wasm module
prefix validation failed
max(retained memory, B) exceeds host memory ceiling
package exceeds 128 wasm read requests
WebAssembly memory.grow failed in structure stage
stale or inactive wasm open generation
wasm read request id out of range
WEIGHTS write before structural validation
invalid wasm write offset or length
non-zero byte in package gap
wasm write destination out of slab bounds
linear memory exceeded ceiling before bulk stage
WebAssembly memory.grow failed in bulk stage
out pointer overlaps runtime slab
structural stage incomplete
final length does not match header file size
incomplete wasm read request
linear memory exceeded ceiling before finish
invalid arguments to ampk_budget
invalid reader
invalid WASI fd or output
unable to query package size
invalid package size
invalid WASI package file
short WASI prefix read
short prefix read
short read during wasm open
short WASI fd_pread
EOF probe failed
final size query failed
final WASI filestat failed
invalid WASI image args
model is not the open WebAssembly model
model has no WebAssembly image ingress buffer
bad RGB8 magic
RGB8 dimensions out of max_input bounds
RGB8 payload size mismatch or exceeds ingress capacity
invalid RGB8 image file
short RGB8 header read
truncated RGB8 payload read
META variable tail truncated
META variable tail count exceeds section
unknown META tail key
Whisper META tail key in a non-Whisper package
duplicate META tail key
META tail entry out of bounds
invalid UTF-8 in META tail
invalid token-id array in META tail
META tail token id >= vocab
TENSORS validation failed
PLAN/MEMPLAN validation failed
")

;; Locate the diagnostic's line, then copy it once into its zero-terminated slot.
(def- fail ((code i64) (msg i64)) -> i64
  (let ((i i64 0) (start i64 0))
    (while (= 1 1)
      (if (= (at diagnostic-text i) 10)
        (progn
          (if (= msg 0) (break))
          (set! msg (- msg 1))
          (set! start (+ i 1))))
      (set! i (+ i 1)))
    (if (= (at messages start) 0)
      (call-leaf move-bytes messages start diagnostic-text start (- i start)))
    (return (bit-or code (shl start 4)))))

;; Decode a protocol verdict without clearing a caller's previous error on success. A nonzero verdict names a
;; stable zero-terminated diagnostic in this module, with a four-bit status code.
(def ampk_wasm_s_end ((e (ptr u32 mut)) (v i64)) -> i32
  (if (= v 0) (return 0))
  (let ((code i64 (bit-and v 15)))
    (if (not (ptr-null? e))
      (progn
        (ptr-put-u32! e 0 code)
        (ptr-put-u32! e 1 (+ (static-addr messages) (shr v 4)))))
    (return code)))

;; The verdict of structure error k: 1 to 9 are the results of ampk_view_tail, 10 is TENSORS and 11 PLAN or MEMPLAN.
(def ampk_wasm_s_section ((k i64)) -> i64
  (return (call-leaf fail 2 (+ (offsetof Diagnostic tail_truncated) (- k 1)))))

;; The control buffer has a stable address below the slab on every open, abort and close.
(def ampk_wasm_ctl_buf ((cap (ptr u32 mut))) -> c-ptr
  (if (not (ptr-null? cap)) (ptr-put-u32! cap 0 16384))
  (return (static-addr control)))

;; ---- Linear memory ----

;; The reusable slab starts on the next page after the linker-owned footprint.
(def ampk_wasm_initial_extent () -> u64
  (return (bit-and (+ (wasm-heap-base) 65535) -65536)))

;; WebAssembly retains pages after abort and close.
(def ampk_wasm_retained_bytes () -> u64
  (return (shl (wasm-memory-size) 16)))

;; The module's only memory.grow (Sections 7.5, 7.9), capped one page below the 32-bit address limit.
(def- grow-slab ((bytes u64)) -> i64
  (let* ((initial i64 (shr (call-leaf ampk_wasm_initial_extent) 16)) (have i64 (wasm-memory-size)))
    (if (or (>= initial 65535) (u> bytes (shl (- 65535 initial) 16))) (return 0))
    (let ((need i64 (+ initial (shr (+ bytes 65535) 16))))
      (if (<= need have) (return 1))
      (return (if (< (wasm-memory-grow (- need have)) 0) 0 1)))))

;; Output destinations must end before the slab, even when its pages are already retained. Null passes.
(def- below-slab ((addr i64) (size i64)) -> i64
  (let ((base i64 (call-leaf ampk_wasm_initial_extent)))
    (return (if (or (= addr 0) (and (u< addr base) (u<= size (- base addr)))) 1 0))))

;; ---- Options and budget ----

;; ampk_open_opts words: weights 0, backend 3, memory_ceiling 4..5, max_input 10, metal_profile_policy 12.
(def- policy ((o (ptr u32))) -> i64
  (if (not (ptr-null? o))
    (if (u> (ptr-load-u32 o 12) 1) (return (call-leaf fail 1 (offsetof Diagnostic metal_policy)))))
  (return 0))

;; Native file entry points have no Wasm implementation.
(def- unsupported ((o (ptr u32))) -> i64
  (let ((v i64 (call-leaf policy o)))
    (if (!= v 0) (return v))
    (return (call-leaf fail 4 (offsetof Diagnostic use_wasi)))))

;; Check package size and every option except the tier.
(def- check-options ((o (ptr u32)) (size i64)) -> i64
  (let ((v i64 (call-leaf policy o)))
    (if (!= v 0) (return v))
    (if (or (u< size 1152) (u>= size 4294967296))
      (return (call-leaf fail 2 (offsetof Diagnostic wasm_size))))
    (if (ptr-null? o) (return 0))
    (if (!= (ptr-load-u32 o 0) 0)
      (return (call-leaf fail 4 (offsetof Diagnostic copy_weights))))
    (if (u> (ptr-load-u32 o 3) 3) (return (call-leaf fail 1 (offsetof Diagnostic backend_enum))))
    (if (= (ptr-load-u32 o 3) 3)
      (return (call-leaf fail 4 (offsetof Diagnostic metal_backend))))
    (return 0)))

;; Check the arguments of an open, whose outputs must miss the slab and each other. Clear the read plan, including
;; the entries this package will not use.
(def- check-begin ((prefix (ptr u8)) (n usize) (o (ptr u32)) (reads (ptr u8 mut)) (gen (ptr u32 mut))
                   (e (ptr u32 mut))) -> i64
  (if (or (!= (static-get open-model) 0) (!= (static-get pending) 0))
    (return (call-leaf fail 1 (offsetof Diagnostic open_pending))))
  (if (or (ptr-null? prefix) (!= n 1152) (ptr-null? reads) (ptr-null? gen))
    (return (call-leaf fail 1 (offsetof Diagnostic begin_args))))
  (let ((a i64 (ptr-addr reads)) (b i64 (ptr-addr gen)))
    (if (or (= (call-leaf below-slab a 3080) 0) (= (call-leaf below-slab b 4) 0)
            (= (call-leaf below-slab (ptr-addr e) 8) 0) (and (u< a (+ b 4)) (u< b (+ a 3080))))
      (return (call-leaf fail 1 (offsetof Diagnostic overlap)))))
  (if (or (ptr-null? o) (= (bit-or (ptr-load-u32 o 4) (ptr-load-u32 o 5)) 0))
    (return (call-leaf fail 1 (offsetof Diagnostic memory_ceiling))))
  (call-leaf fill-bytes ampk_wasm_s_plan 0 0 4104)
  (return 0))

;; Admit a budget query (begin = 0, out is ampk_budget_info) or an open (out is ampk_wasm_reads).
(def ampk_wasm_s_admit ((begin usize) (prefix (ptr u8)) (n usize) (size u64) (o (ptr u32)) (out (ptr u8 mut))
                        (gen (ptr u32 mut)) (e (ptr u32 mut))) -> i64
  (let ((v i64 0))
    (if (= begin 0)
      (progn
        (set! v (call-leaf policy o))
        (if (!= v 0) (return v))
        (if (or (ptr-null? prefix) (!= n 1152) (ptr-null? out))
          (return (call-leaf fail 1 (offsetof Diagnostic prefix_output)))))
      (set! v (call-leaf check-begin prefix n o out gen e)))
    (if (!= v 0) (return v)))
  (return (call-leaf check-options o size)))

;; Report the tier before the prefix.
(def ampk_wasm_s_prefix ((tier_ok usize) (rc usize)) -> i64
  (if (= tier_ok 0)
    (return (call-leaf fail 4 (offsetof Diagnostic cpu_tier))))
  (if (!= rc 0) (return (call-leaf fail 2 (offsetof Diagnostic prefix_validation))))
  (return 0))

;; ---- Two-stage open ----

;; Write the model, which starts the slab, from its validated prefix (576 bytes), layout (296) and tier. Region
;; pointers may name pages that the bulk stage has not grown yet.
(def- publish-model ((slab (slice u8 mut)) (p (slice u8)) (total i64) (edge i64)) -> i64
  (let* ((base i64 (call-leaf ampk_wasm_initial_extent)) (r1 i64 (+ base (call-leaf get-64 p 600)))
         (r4 i64 (+ base (call-leaf get-64 p 648))))
    (call-leaf move-bytes slab 104 p 0 872)
    (call-leaf put-64 slab 8 (bit-or 4294967296 (call-leaf get-32 p 864)))     ; eff_ctx, eff_threads
    (call-leaf put-32 slab 32 base)                                            ; slab_base
    (call-leaf move-bytes slab 40 p 680 8)                                ; slab_size
    (call-leaf put-32 slab 48 (+ base (call-leaf get-64 p 664)))                       ; weights_base
    (call-leaf move-bytes slab 56 p 672 8)                                ; weights_size
    (call-leaf put-64 slab 80 total)                                           ; owned_bytes, budget_b, budget_b_cg
    (call-leaf put-64 slab 88 total)
    (call-leaf put-64 slab 96 total)
    (let ((meta-ptr i64 (+ r1 (call-leaf get-64 p 792))))
      (call-leaf put-32 slab 672 meta-ptr)                       ; pi.meta
      (call-leaf put-32 slab 2104 meta-ptr))                     ; meta_sec
    ;; TENSORS, PLAN and MEMPLAN offsets are adjacent u64s in the layout and pointers in the model.
    (let ((i i64 0))
      (while (< i 3)
        (call-leaf put-32 slab (+ 2108 (* 4 i)) (+ r1 (call-leaf get-64 p (+ 800 (* 8 i)))))
        (set! i (+ i 1))))
    (call-leaf put-32 slab 2120 (+ base (call-leaf get-64 p 616)))                     ; r2_static
    (if (!= (call-leaf get-64 p 640) 0)
      (call-leaf put-32 slab 2124 (+ base (call-leaf get-64 p 632))))                  ; r3_kv
    (call-leaf put-32 slab 2128 r4)                                            ; r4_scratch
    (call-leaf put-32 slab 2132 (- (+ base (call-leaf get-64 p 592)) 65536))           ; r0_bounce, 64 KiB below the Metal control block
    (call-leaf put-32 slab 2304 (call-leaf get-32 p 960))                              ; tier
    (if (!= (call-leaf get-64 p 840) 0)
      (call-leaf put-32 slab 3504 (+ r4 (call-leaf get-64 p 832))))                    ; wasm_ingress_ptr
    (call-leaf put-64 slab 3508 (bit-or (call-leaf get-32 p 840) (shl edge 32)))) ; ingress cap and max input
  (return 0))

;; Reserve the structural slab, write the model and META prefix into it and publish a new generation. p is the
;; adapter's wasm_prep: prefix info at 0, layout at 576, budget at 872 and tier at 960. planned reports whether the
;; read planner fitted 128 requests. The options and the prefix may lie in retained slab pages, so read both before
;; clearing them.
(def ampk_wasm_s_begin ((planned i64) (size u64) (prefix (slice u8)) (o (ptr u32)) (p (slice u8))
                        (slab (slice u8 mut)) (reads (slice u8 mut)) (gen (ptr u32 mut))) -> i64
  (let* ((limit i64 (bit-or (ptr-load-u32 o 4) (shl (ptr-load-u32 o 5) 32))) (edge i64 (ptr-load-u32 o 10))
         (total i64 (call-leaf get-64 p 872)) (r1 i64 (call-leaf get-64 p 600)) (structure i64 (+ r1 (call-leaf get-64 p 608)))
         (meta i64 (+ r1 (call-leaf get-64 p 792))) (tail i64 (+ meta 512)))
    (if (or (u> (call-leaf get-64 p 952) limit) (u> total limit))
      (return (call-leaf fail 3 (offsetof Diagnostic ceiling_limit))))
    (if (= planned 0) (return (call-leaf fail 2 (offsetof Diagnostic read_plan_limit))))
    (if (= (call-leaf grow-slab structure) 0)
      (return (call-leaf fail 3 (offsetof Diagnostic structure_grow))))
    (call-leaf move-bytes slab meta prefix 640 512)
    (call-leaf fill-bytes slab 0 0 meta)
    (call-leaf fill-bytes slab tail 0 (- structure tail))
    (if (= edge 0) (set! edge 2048))
    (call-leaf publish-model slab p total edge)
    (static-set! ceiling limit)
    (static-set! file-size size)
    (static-set! structure-size structure))
  (call-leaf fill-bytes cursors 0 0 1024)
  (static-set! structures 0)
  (let ((next i64 (bit-and (+ (static-get serial) 1) 4294967295)))
    (if (= next 0) (set! next 1))
    (static-set! serial next)
    (static-set! pending next)
    ;; The synchronous driver reads the internal plan in place.
    (call-leaf move-bytes reads 0 ampk_wasm_s_plan 0 3080)
    (ptr-put-u32! gen 0 next))
  (return 0))

;; Drop only the named generation, so an old host request cannot abort a newer open.
(def ampk_wasm_s_abort ((gen usize)) -> i64
  (if (= gen (static-get pending)) (static-set! pending 0))
  (return 0))

;; Abort an open whose structure failed a C validator, and pass its status through.
(def ampk_wasm_s_settle ((gen usize) (rc isize)) -> isize
  (if (!= rc 0) (call-leaf ampk_wasm_s_abort gen))
  (return rc))

;; Release the generation, then report a malformed package.
(def- fail-open ((msg i64)) -> i64
  (static-set! pending 0)
  (return (call-leaf fail 2 msg)))

;; Gaps carry no model data. Reject the first nonzero byte.
(def- all-zero ((s (slice u8)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (!= (at s i) 0) (return 0))
      (set! i (+ i 1))))
  (return 1))

;; The planner fits at most 128 slots. Every consumer enforces that cap before indexing.
(def- request-count () -> i64
  (let ((n i64 (load-u32 ampk_wasm_s_plan 0)))
    (return (if (u> n 128) 128 n))))

;; The emitted requests have 32-bit lengths and offsets, stored in their public 64-bit fields.
(def- request-field ((id i64) (off i64)) -> i64
  (return (load-u64 ampk_wasm_s_plan (+ (+ 8 (* 24 id)) off))))

;; Accept the next staged chunk of a request. Returns -7 when the last structural byte arrives.
(def ampk_wasm_s_write ((gen usize) (request usize) (offset usize) (n usize) (stage (slice u8))
                        (slab (slice u8 mut))) -> i64
  (if (or (= gen 0) (!= gen (static-get pending)))
    (return (call-leaf fail 1 (offsetof Diagnostic stale_generation))))
  (if (u>= request (call-leaf request-count))
    (return (call-leaf fail 1 (offsetof Diagnostic request_index))))
  (let* ((rq i64 (+ 8 (* 24 request))) (kind i64 (call-leaf get-32 ampk_wasm_s_plan (+ rq 4)))
         (size i64 (call-leaf request-field request 16)) (cursor i64 (call-leaf get-64 cursors (* 8 request)))
         (done i64 (static-get structures)) (total i64 (load-u32 ampk_wasm_s_plan 4)))
    (if (and (= kind 4) (!= done total))
      (return (call-leaf fail 1 (offsetof Diagnostic premature_weights))))
    (if (or (= n 0) (u> n (len stage)) (!= offset cursor) (u> cursor size) (u> n (- size cursor)))
      (return (call-leaf fail 1 (offsetof Diagnostic write_range))))
    (if (= kind 2)
      (if (= (call-leaf all-zero stage n) 0) (return (call-leaf fail-open (offsetof Diagnostic nonzero_gap)))))
    (if (or (= kind 1) (= kind 4))
      (let ((limit i64 (if (= kind 1) (static-get structure-size) (call-leaf get-64 slab 40)))
            (dst i64 (load-u64 ampk_wasm_s_plan (+ 3080 (* 8 request)))))
        (if (or (u> dst limit) (u> offset (- limit dst)) (u> n (- (- limit dst) offset)))
          (return (call-leaf fail-open (offsetof Diagnostic outside_slab))))
        (call-leaf ampk_wasm_s_copy slab (+ dst offset) stage 0 n)))
    (put-u64! cursors (* 8 request) (+ cursor n))
    (if (or (!= kind 1) (!= (+ cursor n) size)) (return 0))
    (static-set! structures (+ done 1))
    (return (if (= (+ done 1) total) -7 0))))

;; Grow to the full slab once the structure is valid. The host may have grown memory since begin, so check the
;; ceiling again. Clear static, KV and scratch storage up to the copied weights.
(def ampk_wasm_s_bulk ((slab (slice u8 mut))) -> i64
  (if (u> (call-leaf ampk_wasm_retained_bytes) (static-get ceiling))
    (return (call-leaf fail 3 (offsetof Diagnostic bulk_ceiling))))
  (if (= (call-leaf grow-slab (call-leaf get-64 slab 40)) 0)
    (return (call-leaf fail 3 (offsetof Diagnostic bulk_grow))))
  (let ((start i64 (call-leaf get-64 slab 720)))
    (call-leaf fill-bytes slab start 0 (- (call-leaf get-64 slab 768) start)))
  (return 0))

;; Publish the model, which starts the slab, after every request has been read in full.
(def- ampk_wasm_s_finish ((gen usize) (size u64) (out (ptr u32 mut))) -> i64
  (if (or (ptr-null? out) (= gen 0) (!= gen (static-get pending)))
    (return (call-leaf fail 1 (offsetof Diagnostic stale_generation))))
  (if (= (call-leaf below-slab (ptr-addr out) 4) 0)
    (return (call-leaf fail 1 (offsetof Diagnostic out_overlap))))
  (ptr-put-u32! out 0 0)
  (if (!= (static-get structures) (load-u32 ampk_wasm_s_plan 4))
    (return (call-leaf fail-open (offsetof Diagnostic incomplete_structure))))
  (if (!= size (static-get file-size))
    (return (call-leaf fail-open (offsetof Diagnostic final_length))))
  (let ((i i64 0) (count i64 (call-leaf request-count)) (model i64 (call-leaf ampk_wasm_initial_extent)))
    (while (< i count)
      (if (!= (call-leaf get-64 cursors (* 8 i)) (call-leaf request-field i 16))
        (return (call-leaf fail-open (offsetof Diagnostic incomplete_request))))
      (set! i (+ i 1)))
    (static-set! pending 0)
    (if (u> (call-leaf ampk_wasm_retained_bytes) (static-get ceiling))
      (return (call-leaf fail 3 (offsetof Diagnostic finish_ceiling))))
    (static-set! open-model model)
    (ptr-put-u32! out 0 model))
  (return 0))

;; Only its own handle closes the open model. Its pages stay retained.
(def ampk_close ((m (ptr u8))) -> void
  (if (= (ptr-addr m) (static-get open-model)) (static-set! open-model 0)))

;; Return the open vision model's ingress pointer and capacity, or zero for both. Do not touch slab memory when no
;; model is open, including before the first grow. The model fields are pinned in mlm_abi_pins.aln.
(def ampk_wasm_image_ingress ((cap (ptr u32 mut))) -> c-ptr
  (let ((n i64 0) (ptr i64 0))
    (if (!= (static-get open-model) 0)
      (let-mv ((m (ptr u32 mut)) (_z i64)) (call-leaf as-words (static-get open-model))
        (set! n (ptr-load-u32 m 877))
        (set! ptr (ptr-load-u32 m 876))))
    (if (not (ptr-null? cap)) (ptr-put-u32! cap 0 n))
    (return ptr)))

;; Public C signatures use 32-bit status and void, while the protocol verdict remains a 64-bit packed diagnostic.
(def ampk_wasm_open_finish ((gen u32) (size u64) (out (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (return (call-leaf ampk_wasm_s_end e (call-leaf ampk_wasm_s_finish gen size out))))
(def ampk_wasm_open_abort ((gen u32)) -> void (call-leaf ampk_wasm_s_abort gen))

;; Native file entry points always report unsupported, but still validate the Metal policy first. They leave out
;; untouched, just like the reader adapter; no host import is required for either entry point.
(def ampk_open_fd ((fd i32) (o (ptr u32)) (out (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (return (call-leaf ampk_wasm_s_end e (call-leaf unsupported o))))
(def ampk_open_path ((path (ptr u8)) (o (ptr u32)) (out (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (return (call-leaf ampk_open_fd -1 o out e)))

;; ---- Synchronous driver ----

;; Publish the state that will consume the adapter's next result.
(def- effect ((io (slice u8 mut)) (state i64) (op i64)) -> i64
  (call-leaf put-32 io (offsetof ampk_wasm_io state) state)
  (return op))

;; Read a nonempty chunk at the supplied file offset.
(def- read-effect ((io (slice u8 mut)) (off i64) (n i64) (state i64)) -> i64
  (call-leaf put-64 io (offsetof ampk_wasm_io off) off)
  (call-leaf put-32 io (offsetof ampk_wasm_io n) n)
  (return (call-leaf effect io state -2)))

;; Turn an address stored in a transfer record back into a pointer.
(def- as-words ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))

;; Store one image output.
(def- put-word ((addr i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (_z i64)) (call-leaf as-words addr) (ptr-put-u32! p 0 v))
  (return 0))

;; Each group has one diagnostic per transfer kind, in kind order.
(def- fail-kind ((code i64) (kind i64) (first i64)) -> i64
  (return (call-leaf fail code (+ first (if (u< kind 2) kind 2)))))

;; Admit a budget query or package open. A nonzero reader has a usable read and size callback.
(def- start-package ((io (slice u8 mut)) (o (ptr u32)) (reader usize) (out (ptr u32 mut))) -> i64
  (let ((kind i64 (call-leaf get-32 io (offsetof ampk_wasm_io kind))) (v i64 0))
    (if (and (!= kind 0) (not (ptr-null? out))) (ptr-put-u32! out 0 0))
    (set! v (call-leaf policy o))
    (if (!= v 0) (return v))
    (if (or (= reader 0) (ptr-null? out))
      (return (call-leaf fail-kind 1 kind (offsetof Diagnostic budget_args)))))
  (if (= reader 2) (call-leaf put-32 io (offsetof ampk_wasm_io seq) 1))
  (return (call-leaf effect io 1 -1)))

;; Abort this transfer's generation, then report a read failure.
(def- fail-read ((io (slice u8)) (reader_msg i64) (wasi_msg i64)) -> i64
  (call-leaf ampk_wasm_s_abort (call-leaf get-32 io (offsetof ampk_wasm_io gen)))
  (return (call-leaf fail 2 (if (u< (call-leaf get-32 io (offsetof ampk_wasm_io kind)) 2) reader_msg wasi_msg))))

;; Choose the next chunk of at most 8 MiB. A WASI file reads all structure first; a reader goes forward once.
(def- next-read ((io (slice u8 mut))) -> i64
  (let ((req i64 (call-leaf get-32 io (offsetof ampk_wasm_io req))) (pos i64 (call-leaf get-32 io (offsetof ampk_wasm_io pos)))
        (pass i64 (call-leaf get-32 io (offsetof ampk_wasm_io pass))) (wasi i64 (if (= (call-leaf get-32 io (offsetof ampk_wasm_io kind)) 2) 1 0))
        (count i64 (call-leaf request-count)))
    (while (<= pass wasi)
      (while (< req count)
        (let* ((rq i64 (+ 8 (* 24 req))) (length i64 (call-leaf request-field req 16))
               (left i64 (- length pos))
               (structural i64 (if (= (call-leaf get-32 ampk_wasm_s_plan (+ rq 4)) 1) 0 1)))
          (if (and (u< pos length) (or (= wasi 0) (= structural pass)))
            (progn
              (call-leaf put-32 io (offsetof ampk_wasm_io req) req)
              (call-leaf put-32 io (offsetof ampk_wasm_io pos) pos)
              (call-leaf put-32 io (offsetof ampk_wasm_io pass) pass)
              (return (call-leaf read-effect io (+ (call-leaf request-field req 8) pos)
                                            (if (> left 8388608) 8388608 left) 4)))))
        (set! pos 0)
        (set! req (+ req 1)))
      (set! req 0)
      (set! pass (+ pass 1))))
  (call-leaf put-64 io (offsetof ampk_wasm_io off) (call-leaf get-64 io (offsetof ampk_wasm_io total)))
  (if (= (call-leaf get-32 io (offsetof ampk_wasm_io kind)) 2) (return (call-leaf effect io 6 -1)))
  (return (call-leaf effect io 5 -3)))

;; Finish a synchronous open with the final size of its source.
(def- finish-read ((io (slice u8)) (out (ptr u32 mut)) (size i64)) -> i64
  (return (call-leaf ampk_wasm_s_finish (call-leaf get-32 io (offsetof ampk_wasm_io gen)) size out)))

;; State zero takes the reader kind. Subsequent states consume C status from the last effect:
;; 1 size, 2 header, 3 begin or write, 4 chunk, 5 end probe, 6 final size.
(def ampk_wasm_s_step ((io (slice u8 mut)) (slab (slice u8 mut)) (o (ptr u32)) (out (ptr u32 mut)) (rc isize)) -> i64
  (let ((state i64 (call-leaf get-32 io (offsetof ampk_wasm_io state))) (kind i64 (call-leaf get-32 io (offsetof ampk_wasm_io kind)))
        (size i64 (call-leaf get-64 io (offsetof ampk_wasm_io size))) (n i64 (call-leaf get-32 io (offsetof ampk_wasm_io n)))
        (total i64 (call-leaf get-64 io (offsetof ampk_wasm_io total))))
    (cond
      ((= state 0) (return (call-leaf start-package io o rc out)))
      ((= state 1)
       (if (or (!= rc 0) (and (!= kind 0) (u< size 1152)))
         (return (call-leaf fail-kind 2 kind (offsetof Diagnostic size_query))))
       (return (call-leaf read-effect io 0 1152 2)))
      ((= state 2)
       (if (!= rc 0)
         (if (= kind 2)
           (return (call-leaf fail 2 (offsetof Diagnostic wasi_prefix)))
           (return (call-leaf fail 2 (offsetof Diagnostic short_prefix)))))
       (call-leaf put-64 io (offsetof ampk_wasm_io total) 1152)
       (call-leaf put-32 io (offsetof ampk_wasm_io n) 0)
       (return (call-leaf effect io 3 -4)))
      ((= state 3)
       (call-leaf ampk_wasm_s_settle (call-leaf get-32 io (offsetof ampk_wasm_io gen)) rc)
       (if (or (!= rc 0) (= kind 0)) (return -6))
       (call-leaf put-32 io (offsetof ampk_wasm_io pos) (+ (call-leaf get-32 io (offsetof ampk_wasm_io pos)) n))
       (call-leaf put-64 io (offsetof ampk_wasm_io total) (+ total n))
       (return (call-leaf next-read io)))
      ((= state 4)
       (if (!= rc 0)
         (return (call-leaf fail-read io (offsetof Diagnostic reader_short) (offsetof Diagnostic wasi_short))))
       (return (call-leaf effect io 3 -5)))
      ((= state 5)
       (if (!= rc 0) (return (call-leaf fail-read io (offsetof Diagnostic eof_probe) (offsetof Diagnostic eof_probe))))
       (if (= (call-leaf get-32 io (offsetof ampk_wasm_io seq)) 0)
         (return (call-leaf effect io 6 -1)))
       (return (call-leaf finish-read io out (+ total (call-leaf get-32 io (offsetof ampk_wasm_io got))))))
      ((= state 6)
       (if (!= rc 0)
         (return (call-leaf fail-read io (offsetof Diagnostic reader_final_size) (offsetof Diagnostic wasi_final_size))))
       ;; A reader whose size still equals the bytes read may yet have produced one more.
       (if (and (= kind 1) (= size total))
         (set! size (+ total (call-leaf get-32 io (offsetof ampk_wasm_io got)))))
       (return (call-leaf finish-read io out size))))
    (return 1)))

;; ---- WASI ----

;; The 64-byte preview1 filestat record at its natural alignment, with filetype at 16 and size at 32.
(struct-layout WasiFilestat (dev u64) (ino u64) (filetype u8) (nlink u64) (size u64) (atim u64) (mtim u64) (ctim u64))

;; WASI preview1 host imports. Descriptors and errnos keep their signed i32 type, and the :borrowed pointers (which need --allow-extern-c) let each callback own its stack buffers.
(extern-leaf wasi-fd-filestat-get "fd_filestat_get" ((fd i32) (record (ptr WasiFilestat mut) :borrowed)) -> i32 :module "wasi_snapshot_preview1")
(extern-leaf wasi-fd-pread "fd_pread" ((fd i32) (iov (ptr u32 mut) :borrowed) (count u32) (off u64) (got (ptr u32 mut) :borrowed)) -> i32 :module "wasi_snapshot_preview1")

;; Admit an RGB8 load into the open vision model. Clear both results once the arguments are present.
(def- start-image ((io (slice u8 mut)) (slab (slice u8)) (reader usize)) -> i64
  (let ((w i64 (call-leaf get-32 io (offsetof ampk_wasm_io out_w)))
        (h i64 (call-leaf get-32 io (offsetof ampk_wasm_io out_h)))
        (model i64 (call-leaf get-32 io (offsetof ampk_wasm_io model))))
    (if (or (= reader 0) (= w 0) (= h 0) (= model 0))
      (return (call-leaf fail 1 (offsetof Diagnostic image_args))))
    (call-leaf put-word w 0)
    (call-leaf put-word h 0)
    (if (!= model (static-get open-model))
      (return (call-leaf fail 1 (offsetof Diagnostic image_model))))
    (if (= (call-leaf get-32 slab 3508) 0)
      (return (call-leaf fail 4 (offsetof Diagnostic image_ingress)))))
  (return (call-leaf effect io 1 -1)))

;; Validate an RGB8 header and direct its payload to the ingress.
(def- image-payload ((io (slice u8 mut)) (slab (slice u8)) (header (ptr u32))) -> i64
  (if (or (!= (ptr-load-u32 header 0) 0x4B504D41) (!= (ptr-load-u32 header 1) 0x38424752))
    (return (call-leaf fail 2 (offsetof Diagnostic rgb8_magic))))
  (let* ((w i64 (ptr-load-u32 header 2)) (h i64 (ptr-load-u32 header 3)) (edge i64 (call-leaf get-32 slab 3512))
         (n i64 (- (call-leaf get-64 io (offsetof ampk_wasm_io size)) 16)))
    ;; A vision layout caps edge at 4096, so 3*w*h and the ingress address fit in u32.
    (if (or (= w 0) (= h 0) (u> w edge) (u> h edge))
      (return (call-leaf fail 2 (offsetof Diagnostic rgb8_dimensions))))
    (if (or (!= (* 3 (* w h)) n) (u> n (call-leaf get-32 slab 3508)))
      (return (call-leaf fail 2 (offsetof Diagnostic rgb8_size))))
    (call-leaf put-32 io (offsetof ampk_wasm_io width) w)
    (call-leaf put-32 io (offsetof ampk_wasm_io height) h)
    (call-leaf put-32 io (offsetof ampk_wasm_io buf) (call-leaf get-32 slab 3504))
    (return (call-leaf read-effect io 16 n 7))))

;; Consume stat, RGB8 header and payload results. Invalidate the previous image and clear any partial payload.
(def ampk_wasm_s_image_step ((io (slice u8 mut)) (slab (slice u8 mut)) (o (ptr u32)) (out (ptr u32 mut)) (rc isize)) -> i64
  (let ((state i64 (call-leaf get-32 io (offsetof ampk_wasm_io state))))
    (cond
      ((= state 0) (return (call-leaf start-image io slab rc)))
      ((= state 1)
       (call-leaf put-32 slab 3516 0)
       (if (or (!= rc 0) (u< (call-leaf get-64 io (offsetof ampk_wasm_io size)) 16))
         (return (call-leaf fail 2 (offsetof Diagnostic rgb8_file))))
       (return (call-leaf read-effect io 0 16 2)))
      ((= state 2)
       (if (!= rc 0) (return (call-leaf fail 2 (offsetof Diagnostic rgb8_header))))
       (let-mv ((header (ptr u32 mut)) (_z i64)) (call-leaf as-words (call-leaf get-32 io (offsetof ampk_wasm_io buf)))
         (return (call-leaf image-payload io slab header))))))
  (if (!= rc 0)
    (progn
      (call-leaf fill-bytes slab (- (call-leaf get-32 io (offsetof ampk_wasm_io buf))
                                   (call-leaf get-32 io (offsetof ampk_wasm_io model)))
                   0 (call-leaf get-32 io (offsetof ampk_wasm_io n)))
      (return (call-leaf fail 2 (offsetof Diagnostic rgb8_payload)))))
  (call-leaf put-32 slab 3516 1)
  (call-leaf put-word (call-leaf get-32 io (offsetof ampk_wasm_io out_w)) (call-leaf get-32 io (offsetof ampk_wasm_io width)))
  (call-leaf put-word (call-leaf get-32 io (offsetof ampk_wasm_io out_h)) (call-leaf get-32 io (offsetof ampk_wasm_io height)))
  (return 0))

;; The ampk_reader size callback for a descriptor, using its own zeroed stack record. It checks errno before
;; filetype, so a hostile record written alongside an error never publishes a size.
(def ampk_wasi_s_size ((fd_ptr (ptr i32)) (out (ptr u64 mut))) -> i32
  (alloca-fixed record WasiFilestat
    (let ((rc i64 (call-leaf wasi-fd-filestat-get (ptr-load-i32 fd_ptr 0) record)))
      (if (!= rc 0) (return 1))
      (if (!= (field-get WasiFilestat filetype record) 4) (return 1))
      (ptr-put-u64! out 0 (field-get WasiFilestat size record))
      (return 0))))

;; The ampk_reader read_at callback for a descriptor: one iovec at the full 64-bit offset, with its own stack
;; iovec and got slot. The slot starts at 0, and got publishes only on success.
(def ampk_wasi_s_read ((fd_ptr (ptr i32)) (off u64) (dst (ptr u8 mut)) (n u32) (got_out (ptr u32 mut))) -> i32
  (alloca-fixed iov (array u32 2)
    (let ((got u32 0))
      (ptr-put-u32! iov 0 (ptr-addr dst))
      (ptr-put-u32! iov 1 n)
      (let ((rc i64 (call-leaf wasi-fd-pread (ptr-load-i32 fd_ptr 0) iov 1 off (slot-addr got))))
        (if (!= rc 0) (return rc))
        (ptr-put-u32! got_out 0 got)
        (return 0)))))

;; ---- Freestanding libc fallbacks ----

(def ampk_wasm_s_move ((dst (slice u8 mut)) (src (slice u8))) -> i64
  (call-leaf move-bytes dst 0 src 0 (len src))
  (return 0))

(def ampk_wasm_s_fill ((dst (slice u8 mut)) (v usize)) -> i64
  (call-leaf fill-bytes dst 0 v (len dst))
  (return 0))

(def ampk_wasm_s_compare ((a (slice u8)) (b (slice u8))) -> i64
  (return (call-leaf compare-bytes a 0 b 0 (len a))))
