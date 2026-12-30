;;; Wasm32 AMPK staged open, linked validator boundary, synchronous readers and RGB8 ingress.
;;; Browser links omit WASI entry points; --gc-sections then discards both preview1 imports.
;;; tests/ml_mobile/mlm_abi_pins.aln pins the shared C layouts and signatures.

;; Caller-supplied reader vtable (Wasm32 ILP32 layout matches ampk.h).
(struct-layout AmpkReader
  (read_at (c-fn ((ctx i32) (off u64) (dst (ptr u8 mut)) (n u32) (got (ptr u32 mut) :borrowed)) -> i32))
  (read_seq (c-fn ((ctx i32) (dst (ptr u8 mut) :borrowed) (n u32) (got (ptr u32 mut) :borrowed)) -> i32))
  (size (c-fn ((ctx i32) (out (ptr u64 mut) :borrowed)) -> i32))
  (ctx i32))

;; Linker-owned storage and libc-compatible byte operations live in the Wasm-only memory unit.
(extern-c c_stage "ampk_wasm_stage" () -> (ptr u8 mut))
(extern-c c_copy "memcpy" ((dst u32) (src u32) (n u32)) -> u32)
(extern-c c_move "memmove" ((dst u32) (src (ptr u8)) (n u32)) -> u32)
(extern-c c_fill "memset" ((dst u32) (v i32) (n u32)) -> u32)
(extern-c c_initial_extent "ampk_wasm_initial_extent" () -> u64)
(extern-c c_find_tier "ampk_find_tier" ((name u32)) -> u32)
(extern-c c_select_tier "ampk_select_tier" ((features u32)) -> u32)
(extern-c c_cpu_detect "ampk_cpu_detect" ((out u32)) -> void)
(extern-c c_tier_supported "ampk_tier_supported" ((tier u32) (features u32)) -> i32)
(extern-c c_validate_prefix "ampk_validate_prefix"
  ((prefix (ptr u8)) (size u64) (wasm32 i32) (pi u32) (diag u32)) -> i32)
(extern-c c_compute_layout "ampk_compute_layout"
  ((pi u32) (opts u32) (r0 u64) (retained u64) (lay u32) (binfo u32) (err u32)) -> i32)
(extern-c c_open_reads "ampk_open_reads"
  ((sec u32) (sec_len i64) (lay u32) (lay_len i64) (out u32) (out_len i64) (dst u32) (dst_len i64)) -> i64)
(extern-c c_view_tail "ampk_view_tail" ((s u32) (s_len i64) (vocab i64) (kind i64)) -> i64)
(extern-c c_validate_tensors "ampk_validate_tensors"
  ((sec u32) (n u64) (pi u32) (diag u32)) -> i32)
(extern-c c_validate_plan_full "ampk_validate_plan_full"
  ((plan u32) (plan_len u64) (memplan u32) (memplan_len u64) (tensors u32) (tensors_len u64)
   (pi u32) (work u32) (work_bytes u32) (diag u32)) -> i32)
(extern-c c_validate_tokenizer "ampk_validate_tokenizer"
  ((pi u32) (sec u32) (sec_size u64) (rbmp u32) (rbmp_size u64)
   (trie u32) (trie_size u64) (tok u32) (err u32)) -> i32)
(extern-c c_tok_build_vocab_idx "ampk_tok_build_vocab_idx"
  ((tok u32) (buf u32) (buf_sz u64)) -> void)
(extern-c c_whisper_parse_meta "ampk_whisper_parse_meta"
  ((m u32) (tail u32) (tail_len u64) (err u32)) -> i32)
(extern-c c_init_roles "ampk_init_roles" ((m u32) (err u32)) -> i32)
(extern-c c_read_exact "ampk_read_exact" ((r (ptr AmpkReader)) (off u64) (dst (ptr u8 mut)) (n u32)) -> i32)
(extern-c c_read_into "ampk_wasm_read_into" ((r (ptr AmpkReader)) (off u64) (dst u32) (n u32)) -> i32)

;; Preview1 filestat is a naturally aligned 64-byte record. Keep errno signed at the host boundary.
(struct-layout WasiFilestat (dev u64) (ino u64) (filetype u8) (nlink u64) (size u64) (atim u64) (mtim u64) (ctim u64))
(extern-leaf wasi_fd_filestat_get "fd_filestat_get" ((fd i32) (rec (ptr WasiFilestat mut) :borrowed)) -> i32
  :module "wasi_snapshot_preview1")
(extern-leaf wasi_fd_pread "fd_pread"
  ((fd i32) (iov (ptr u32 mut) :borrowed) (count u32) (off u64) (got (ptr u32 mut) :borrowed)) -> i32
  :module "wasi_snapshot_preview1")

;; Plan and cursors belong to the single pending generation. Admission and validator scratch never crosses a callback.
(static-buf control 16384 :align 64)
(static-buf messages 4096 :align 64)
(static-buf ampk_wasm_s_plan 4104 :align 8)
(static-buf cursors 1024 :align 8)
(static-buf prep-buf 968 :align 8)
(static-buf diag-buf 16 :align 8)
(static-buf feat-buf 8 :align 4)
(static-u32 serial 0)
(static-u32 pending 0)
(static-u32 structures 0)
(static-u32 open-model 0)
(static-i64 file-size 0)
(static-i64 structure-size 0)
(static-i64 ceiling 0)

;; Turn a linear-memory address into a typed pointer.
(def- as-words ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))
(def- as-u64 ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))

;; Clear a checked slab span or linker-owned scratch.
(def- zero-mem ((dst i64) (n i64)) -> i64
  (c_fill dst 0 n)
  (return 0))

;; The byte offsets in this layout index the matching lines in diagnostic-text.
(struct-layout Diagnostic
  (metal_policy u8) (use_wasi u8) (wasm_size u8) (copy_weights u8) (backend_enum u8) (metal_backend u8)
  (open_pending u8) (begin_args u8) (overlap u8) (memory_ceiling u8) (prefix_output u8) (cpu_tier u8)
  (prefix_validation u8) (ceiling_limit u8) (read_plan_limit u8) (structure_grow u8) (stale_generation u8)
  (request_index u8) (premature_weights u8) (write_range u8) (nonzero_gap u8) (outside_slab u8)
  (bulk_ceiling u8) (bulk_grow u8) (out_overlap u8) (incomplete_structure u8) (final_length u8)
  (incomplete_request u8) (finish_ceiling u8) (budget_args u8) (reader_args u8) (wasi_args u8)
  (size_query u8) (reader_size u8) (wasi_file u8) (wasi_prefix u8) (short_prefix u8) (reader_short u8)
  (wasi_short u8) (eof_probe u8) (reader_final_size u8) (wasi_final_size u8) (image_args u8) (image_model u8)
  (image_ingress u8) (rgb8_magic u8) (rgb8_dimensions u8) (rgb8_size u8) (rgb8_file u8) (rgb8_header u8)
  (rgb8_payload u8) (tail_truncated u8) (tail_count u8) (tail_key u8) (tail_whisper_key u8) (tail_duplicate u8)
  (tail_bounds u8) (tail_utf8 u8) (tail_ids u8) (tail_id_range u8) (tensors u8) (plan u8))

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

;; Pack the status and diagnostic index; do not materialize text for callers that omit ampk_err.
(def- fail ((code i64) (msg i64)) -> i64
  (return (bit-or code (shl msg 4))))

;; Materialize the zero-terminated messages up to this one. Errors are cold, and the table is 2 KiB.
(def- diagnostic ((msg i64)) -> i64
  (let ((i i64 0) (start i64 0))
    (while (= 1 1)
      (let ((b i64 (at diagnostic-text i)))
        (if (= b 10)
          (progn
            (if (= msg 0) (break))
            (set! msg (- msg 1))
            (set! start (+ i 1)))
          (put! messages i b)))
      (set! i (+ i 1)))
    (return (+ (static-addr messages) start))))

;; Decode a protocol verdict without clearing a caller's previous error on success.
(def- end-err ((e (ptr u32 mut)) (v i64)) -> i32
  (if (= v 0) (return 0))
  (let ((code i64 (bit-and v 15)))
    (if (not (ptr-null? e))
      (progn (ptr-put-u32! e 0 code) (ptr-put-u32! e 1 (call-leaf diagnostic (shr v 4)))))
    (return code)))

;; Report one diagnostic through the caller's error record.
(def- err ((e (ptr u32 mut)) (code i64) (msg i64)) -> i32
  (return (call-leaf end-err e (call-leaf fail code msg))))

;; A stable control address below the reusable slab.
(def ampk_wasm_ctl_buf ((cap (ptr u32 mut))) -> c-ptr
  (if (not (ptr-null? cap)) (ptr-put-u32! cap 0 16384))
  (return (static-addr control)))

;; WebAssembly retains pages after abort and close.
(def ampk_wasm_retained_bytes () -> u64 (return (shl (wasm-memory-size) 16)))

;; The module's only memory.grow (Sections 7.5, 7.9), capped one page below the 32-bit address limit.
(def- grow-slab ((bytes u64)) -> i64
  (let* ((initial i64 (shr (c_initial_extent) 16)) (have i64 (wasm-memory-size)))
    (if (or (>= initial 65535) (u> bytes (shl (- 65535 initial) 16))) (return 0))
    (let ((need i64 (+ initial (shr (+ bytes 65535) 16))))
      (if (<= need have) (return 1))
      (return (if (>= (wasm-memory-grow (- need have)) 0) 1 0)))))

;; Output destinations must end before the slab, even when its pages are already retained. Null passes.
(def- below-slab ((addr i64) (size i64)) -> i64
  (let ((base u32 (c_initial_extent)))
    (return (if (or (= addr 0) (and (u< addr base) (u<= size (- base addr)))) 1 0))))

;; ---- Options and budget ----

(def- policy ((o (ptr u32))) -> i64
  (if (and (not (ptr-null? o)) (u> (ptr-load-u32 o 12) 1))
    (return (call-leaf fail 1 (offsetof Diagnostic metal_policy))))
  (return 0))

;; Open-only checks. The synchronous driver owns its generation word rather than publishing it to a caller.
(def- check-admit ((px i64) (n i64) (out i64) (gen i64) (o (ptr u32)) (e (ptr u32 mut)) (internal i64)) -> i64
  (if (or (!= (static-get open-model) 0) (!= (static-get pending) 0))
    (return (call-leaf fail 1 (offsetof Diagnostic open_pending))))
  (if (or (= px 0) (!= n 1152) (= out 0) (and (= gen 0) (= internal 0)))
    (return (call-leaf fail 1 (offsetof Diagnostic begin_args))))
  (if (or (= (call-leaf below-slab out 3080) 0) (= (call-leaf below-slab gen 4) 0)
          (= (call-leaf below-slab (ptr-addr e) 8) 0) (and (u< out (+ gen 4)) (u< gen (+ out 3080))))
    (return (call-leaf fail 1 (offsetof Diagnostic overlap))))
  (if (or (ptr-null? o) (= (bit-or (ptr-load-u32 o 4) (ptr-load-u32 o 5)) 0))
    (return (call-leaf fail 1 (offsetof Diagnostic memory_ceiling))))
  (call-leaf zero-mem (static-addr ampk_wasm_s_plan) 4104)
  (return 0))

;; Check package size and each option other than the CPU tier.
(def- check-options ((size i64) (o (ptr u32))) -> i64
  (let ((v i64 (call-leaf policy o)))
    (if (!= v 0) (return v)))
  (if (or (u< size 1152) (u>= size 4294967296))
    (return (call-leaf fail 2 (offsetof Diagnostic wasm_size))))
  (if (ptr-null? o) (return 0))
  (if (!= (ptr-load-u32 o 0) 0) (return (call-leaf fail 4 (offsetof Diagnostic copy_weights))))
  (let ((be i64 (ptr-load-u32 o 3)))
    (if (u> be 3) (return (call-leaf fail 1 (offsetof Diagnostic backend_enum))))
    (if (= be 3) (return (call-leaf fail 4 (offsetof Diagnostic metal_backend)))))
  (return 0))

;; ---- Two-stage open ----

;; Write one slab pointer from a layout offset in the preparation record.
(def- put-ptr ((m32 (ptr u32 mut)) (w i64) (base i64) (off i64)) -> i64
  (ptr-put-u32! m32 w (+ base (load-u64 prep-buf off)))
  (return 0))

;; Reserve the structural slab, write the model and META prefix into it and publish a new generation.
(def- s-begin ((planned i64) (size u64) (px (ptr u8) :borrowed) (o (ptr u32)) (reads i64)) -> i64
  (let* ((base u32 (c_initial_extent))
         (limit i64 (bit-or (ptr-load-u32 o 4) (shl (ptr-load-u32 o 5) 32)))
         (edge i64 (ptr-load-u32 o 10))
         (total i64 (load-u64 prep-buf 872))
         (r1 i64 (load-u64 prep-buf 600))
         (structure i64 (+ r1 (load-u64 prep-buf 608)))
         (meta i64 (+ r1 (load-u64 prep-buf 792)))
         (tail i64 (+ meta 512))
         (r1a i64 (+ base r1))
         (r4a i64 (+ base (load-u64 prep-buf 648)))
         (meta-ptr i64 (+ base meta)))
    (if (or (u> (load-u64 prep-buf 952) limit) (u> total limit))
      (return (call-leaf fail 3 (offsetof Diagnostic ceiling_limit))))
    (if (= planned 0) (return (call-leaf fail 2 (offsetof Diagnostic read_plan_limit))))
    (if (= (call-leaf grow-slab structure) 0)
      (return (call-leaf fail 3 (offsetof Diagnostic structure_grow))))
    (c_move meta-ptr (ptr-add px 640) 512)
    (call-leaf zero-mem base meta)
    (call-leaf zero-mem (+ base tail) (- structure tail))
    (if (= edge 0) (set! edge 2048))
    (c_copy (+ base 104) (static-addr prep-buf) 872)
    (let-mv ((m32 (ptr u32 mut)) (_0 i64)) (call-leaf as-words base)
      (let-mv ((m64 (ptr u64 mut)) (_1 i64)) (call-leaf as-u64 base)
        (ptr-put-u64! m64 1 (bit-or 4294967296 (load-u32 prep-buf 864)))
        (ptr-put-u32! m32 8 base)
        (ptr-put-u64! m64 5 (load-u64 prep-buf 680))
        (call-leaf put-ptr m32 12 base 664)
        (ptr-put-u64! m64 7 (load-u64 prep-buf 672))
        (ptr-put-u64! m64 10 total)
        (ptr-put-u64! m64 11 total)
        (ptr-put-u64! m64 12 total)
        (ptr-put-u32! m32 168 meta-ptr)
        (ptr-put-u32! m32 526 meta-ptr)
        (call-leaf put-ptr m32 527 r1a 800)
        (call-leaf put-ptr m32 528 r1a 808)
        (call-leaf put-ptr m32 529 r1a 816)
        (call-leaf put-ptr m32 530 base 616)
        (if (!= (load-u64 prep-buf 640) 0)
          (call-leaf put-ptr m32 531 base 632))
        (ptr-put-u32! m32 532 r4a)
        (ptr-put-u32! m32 533 (- (+ base (load-u64 prep-buf 592)) 65536))
        (ptr-put-u32! m32 576 (load-u32 prep-buf 960))
        (if (!= (load-u64 prep-buf 840) 0)
          (call-leaf put-ptr m32 876 r4a 832))
        (ptr-put-u32! m32 877 (load-u32 prep-buf 840))
        (ptr-put-u32! m32 878 edge)))
    (static-set! ceiling limit)
    (static-set! file-size size)
    (static-set! structure-size structure))
  (call-leaf zero-mem (static-addr cursors) 1024)
  (static-set! structures 0)
  (let ((next i64 (bit-and (+ (static-get serial) 1) 4294967295)))
    (if (= next 0) (set! next 1))
    (static-set! serial next)
    (static-set! pending next)
    (if (!= reads (static-addr ampk_wasm_s_plan)) (c_copy reads (static-addr ampk_wasm_s_plan) 3080)))
  (return 0))

;; Size one package. begin also starts its open, and then out receives the read plan instead of the budget.
(def- admit ((begin i64) (px (ptr u8) :borrowed) (size u64) (o (ptr u32)) (out i64) (e (ptr u32 mut))) -> i32
  (let ((v i64 (call-leaf check-options size o)))
    (if (!= v 0) (return (call-leaf end-err e v))))
  (let ((paddr i64 (static-addr prep-buf)) (faddr i64 (static-addr feat-buf))
        (pladdr i64 (static-addr ampk_wasm_s_plan)) (tier i64 0)
        (ft i64 (if (not (ptr-null? o)) (ptr-load-u32 o 11) 0)))
    (c_cpu_detect faddr)
    (set! tier (if (!= ft 0) (c_find_tier ft) (c_select_tier faddr)))
    (put-u32! prep-buf 960 tier)
    (let* ((tok i64 (if (and (!= tier 0) (!= (c_tier_supported tier faddr) 0)) 1 0))
           (vrc i64 (c_validate_prefix px size 0 paddr (static-addr diag-buf))))
      (if (or (= tok 0) (!= vrc 0)) (put-u32! prep-buf 568 0))
      (if (= tok 0) (return (call-leaf err e 4 (offsetof Diagnostic cpu_tier))))
      (if (!= vrc 0) (return (call-leaf err e 2 (offsetof Diagnostic prefix_validation)))))
    (let ((lrc i64 (c_compute_layout paddr (ptr-addr o) 3712 (call-leaf ampk_wasm_retained_bytes)
                                     (+ paddr 576) (if (!= begin 0) (+ paddr 872) out) (ptr-addr e))))
      (if (or (!= lrc 0) (= begin 0))
        (progn (put-u32! prep-buf 568 0) (return lrc))))
    (let ((planned i64 (c_open_reads (+ paddr 16) (* (load-u32 prep-buf 8) 32) (+ paddr 576) 296
                                     pladdr 3080 (+ pladdr 3080) 1024)))
      (let ((rc i64 (call-leaf s-begin planned size px o out)))
        (put-u32! prep-buf 568 0)
        (return (call-leaf end-err e rc))))))

(def ampk_wasm_budget_prefix ((prefix (ptr u8)) (prefix_len u32) (file_size u64) (o (ptr u32))
                              (out (ptr u8 mut)) (e (ptr u32 mut))) -> i32
  (let ((v i64 (call-leaf policy o)))
    (if (!= v 0) (return (call-leaf end-err e v)))
    (if (or (ptr-null? prefix) (!= prefix_len 1152) (ptr-null? out))
      (return (call-leaf err e 1 (offsetof Diagnostic prefix_output))))
    (return (call-leaf admit 0 prefix file_size o (ptr-addr out) e))))

(def ampk_wasm_open_begin ((prefix (ptr u8)) (prefix_len u32) (file_size u64) (o (ptr u32))
                           (out_reads (ptr u8 mut)) (out_generation (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (let ((v i64 (call-leaf check-admit (ptr-addr prefix) prefix_len (ptr-addr out_reads) (ptr-addr out_generation) o e 0)))
    (if (!= v 0) (return (call-leaf end-err e v)))
    (set! v (call-leaf admit 1 prefix file_size o (ptr-addr out_reads) e))
    (if (= v 0) (ptr-put-u32! out_generation 0 (static-get pending)))
    (return v)))

(def- s-abort ((gen i64)) -> i64
  (if (= gen (static-get pending)) (static-set! pending 0))
  (return 0))

(def- fail-open ((msg i64)) -> i64
  (static-set! pending 0)
  (return (call-leaf fail 2 msg)))

(def- request-count () -> i64
  (let ((n i64 (load-u32 ampk_wasm_s_plan 0)))
    (return (if (u> n 128) 128 n))))

(def- request-field ((id i64) (off i64)) -> i64
  (return (load-u64 ampk_wasm_s_plan (+ (+ 8 (* 24 id)) off))))

;; The stage kind of one planned request.
(def- request-kind ((id i64)) -> i64 (return (load-u32 ampk_wasm_s_plan (+ 12 (* 24 id)))))

;; Accept the next staged chunk of a request. Returns -7 when the last structural byte arrives.
(def- s-write ((gen i64) (request i64) (offset i64) (n i64) (base i64)) -> i64
  (if (or (= gen 0) (!= gen (static-get pending)))
    (return (call-leaf fail 1 (offsetof Diagnostic stale_generation))))
  (if (u>= request (call-leaf request-count))
    (return (call-leaf fail 1 (offsetof Diagnostic request_index))))
  (let* ((kind i64 (call-leaf request-kind request))
         (size i64 (call-leaf request-field request 16))
         (cursor i64 (load-u64 cursors (* 8 request)))
         (done i64 (static-get structures))
         (total i64 (load-u32 ampk_wasm_s_plan 4)))
    (if (and (= kind 4) (!= done total))
      (return (call-leaf fail 1 (offsetof Diagnostic premature_weights))))
    (if (or (= n 0) (u> n 8388608) (!= offset cursor) (u> cursor size) (u> n (- size cursor)))
      (return (call-leaf fail 1 (offsetof Diagnostic write_range))))
    (if (= kind 2)
      (let ((i i64 0) (stage (ptr u8 mut) (c_stage)))
        (while (< i n)
          (if (!= (ptr-load-u8 stage i) 0) (return (call-leaf fail-open (offsetof Diagnostic nonzero_gap))))
          (set! i (+ i 1)))))
    (if (or (= kind 1) (= kind 4))
      (let ((dst i64 (load-u64 ampk_wasm_s_plan (+ 3080 (* 8 request)))) (limit i64 (static-get structure-size)))
        (if (= kind 4)
          (let-mv ((m64 (ptr u64 mut)) (_0 i64)) (call-leaf as-u64 base)
            (set! limit (ptr-load-u64 m64 5))))
        (if (or (u> dst limit) (u> offset (- limit dst)) (u> n (- (- limit dst) offset)))
          (return (call-leaf fail-open (offsetof Diagnostic outside_slab))))
        (c_copy (+ (+ base dst) offset) (ptr-addr (c_stage)) n)))
    (put-u64! cursors (* 8 request) (+ cursor n))
    (if (or (!= kind 1) (!= (+ cursor n) size)) (return 0))
    (static-set! structures (+ done 1))
    (return (if (= (+ done 1) total) -7 0))))

;; The byte size of the section whose index word sits at w in the model.
(def- sec-size ((m32 (ptr u32 mut)) (m64 (ptr u64 mut)) (w i64)) -> i64
  (return (ptr-load-u64 m64 (+ 17 (* (ptr-load-u32 m32 w) 4)))))

;; Validate the loaded structure. Section error k: 1..9 from ampk_view_tail, 10 TENSORS, 11 PLAN/MEMPLAN.
(def- check-structure ((m u32) (e (ptr u32 mut))) -> i32
  (let-mv ((m32 (ptr u32 mut)) (_0 i64)) (call-leaf as-words m)
    (let-mv ((m64 (ptr u64 mut)) (_1 i64)) (call-leaf as-u64 m)
      (let* ((pi i64 (+ m 104)) (da i64 (static-addr diag-buf)) (ea i64 (ptr-addr e))
             (r1 i64 (+ m (ptr-load-u64 m64 88)))
             (end i64 (+ (ptr-load-u64 m64 16) (ptr-load-u64 m64 17)))
             (tail i64 (if (u> end 1152) (- end 1152) 0))
             (tensors i64 (call-leaf sec-size m32 m64 160))
             (tsec i64 (ptr-load-u32 m32 527))
             (mp i64 (ptr-load-u32 m32 168))
             (meta i64 (+ mp 512)))
        (let-mv ((mpp (ptr u32 mut)) (_2 i64)) (call-leaf as-words mp)
          (let* ((kind i64 (ptr-load-u32 mpp 0))
                 (bad i64 (if (!= tail 0) (c_view_tail meta tail (ptr-load-u32 mpp 16) kind) 0)))
            (if (and (= bad 0) (!= (c_validate_tensors tsec tensors pi da) 0)) (set! bad 10))
            (if (and (= bad 0)
                     (!= (c_validate_plan_full (ptr-load-u32 m32 528)
                                               (call-leaf sec-size m32 m64 162)
                                               (ptr-load-u32 m32 529)
                                               (call-leaf sec-size m32 m64 163)
                                               tsec tensors pi (+ r1 (ptr-load-u64 m64 104))
                                               (ptr-load-u64 m64 105) da) 0))
              (set! bad 11))
            (if (!= bad 0)
              (return (call-leaf err e 2 (+ (offsetof Diagnostic tail_truncated) (- bad 1)))))
            (let ((toki i64 (ptr-load-u32 m32 164)))
              (if (u< toki 2147483648)
                (let ((rc i64 (c_validate_tokenizer pi (+ r1 (ptr-load-u64 m64 116))
                                                    (ptr-load-u64 m64 (+ 17 (* toki 4)))
                                                    (+ r1 (ptr-load-u64 m64 106)) (ptr-load-u64 m64 107)
                                                    (+ r1 (ptr-load-u64 m64 108)) (ptr-load-u64 m64 109)
                                                    (+ m 976) ea)))
                  (if (!= rc 0) (return rc))
                  (c_tok_build_vocab_idx (+ m 976) (+ r1 (ptr-load-u64 m64 110)) (ptr-load-u64 m64 111))
                  (ptr-put-u32! m32 6 1))))
            (if (= kind 2) (return (c_whisper_parse_meta m meta tail ea)))
            (return 0)))))))

(def ampk_wasm_open_write ((generation u32) (request u32) (offset u32) (n u32) (e (ptr u32 mut))) -> i32
  (let* ((base u32 (c_initial_extent)) (v i64 (call-leaf s-write generation request offset n base)))
    (if (>= v 0) (return (call-leaf end-err e v)))
    (let ((rc i64 (call-leaf check-structure base e)))
      (if (= rc 0)
        (if (u> (call-leaf ampk_wasm_retained_bytes) (static-get ceiling))
          (set! rc (call-leaf err e 3 (offsetof Diagnostic bulk_ceiling)))
          (let-mv ((m64 (ptr u64 mut)) (_0 i64)) (call-leaf as-u64 base)
            (if (= (call-leaf grow-slab (ptr-load-u64 m64 5)) 0)
              (set! rc (call-leaf err e 3 (offsetof Diagnostic bulk_grow)))
              (let ((start i64 (ptr-load-u64 m64 90)))
                (call-leaf zero-mem (+ base start) (- (ptr-load-u64 m64 96) start)))))))
      (if (= rc 0) (set! rc (c_init_roles base (ptr-addr e))))
      (if (!= rc 0) (call-leaf s-abort generation))
      (return rc))))

;; Publish the model, which starts the slab, after every request has been read in full.
(def- s-finish ((gen i64) (size u64) (out (ptr u32 mut))) -> i64
  (if (or (ptr-null? out) (= gen 0) (!= gen (static-get pending)))
    (return (call-leaf fail 1 (offsetof Diagnostic stale_generation))))
  (if (= (call-leaf below-slab (ptr-addr out) 4) 0)
    (return (call-leaf fail 1 (offsetof Diagnostic out_overlap))))
  (ptr-put-u32! out 0 0)
  (if (!= (static-get structures) (load-u32 ampk_wasm_s_plan 4))
    (return (call-leaf fail-open (offsetof Diagnostic incomplete_structure))))
  (if (!= size (static-get file-size))
    (return (call-leaf fail-open (offsetof Diagnostic final_length))))
  (let ((i i64 0) (count i64 (call-leaf request-count)) (model u32 (c_initial_extent)))
    (while (< i count)
      (if (!= (load-u64 cursors (* 8 i)) (call-leaf request-field i 16))
        (return (call-leaf fail-open (offsetof Diagnostic incomplete_request))))
      (set! i (+ i 1)))
    (static-set! pending 0)
    (if (u> (call-leaf ampk_wasm_retained_bytes) (static-get ceiling))
      (return (call-leaf fail 3 (offsetof Diagnostic finish_ceiling))))
    (static-set! open-model model)
    (ptr-put-u32! out 0 model))
  (return 0))

(def ampk_close ((m (ptr u8))) -> void
  (if (= (ptr-addr m) (static-get open-model)) (static-set! open-model 0)))

(def ampk_wasm_image_ingress ((cap (ptr u32 mut))) -> c-ptr
  (let ((n i64 0) (ptr i64 0) (model i64 (static-get open-model)))
    (if (!= model 0)
      (let-mv ((m (ptr u32 mut)) (_z i64)) (call-leaf as-words model)
        (set! n (ptr-load-u32 m 877))
        (set! ptr (ptr-load-u32 m 876))))
    (if (not (ptr-null? cap)) (ptr-put-u32! cap 0 n))
    (return ptr)))

(def ampk_wasm_open_finish ((gen u32) (size u64) (out (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (return (call-leaf end-err e (call-leaf s-finish gen size out))))
(def ampk_wasm_open_abort ((gen u32)) -> void (call-leaf s-abort gen))

(def ampk_open_fd ((fd i32) (o (ptr u32)) (out (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (let ((v i64 (call-leaf policy o)))
    (return (call-leaf end-err e (if (!= v 0) v (call-leaf fail 4 (offsetof Diagnostic use_wasi)))))))
(def ampk_open_path ((path (ptr u8)) (o (ptr u32)) (out (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (return (call-leaf ampk_open_fd -1 o out e)))

;; ---- Synchronous readers ----

;; Query size through the reader's callback, borrowing only the invocation's result slot.
(def- reader-size ((r (ptr AmpkReader) :borrowed) (out (ptr u64 mut) :borrowed)) -> i32
  (return (call-fn-ptr (field-get AmpkReader size r) (field-get AmpkReader ctx r) out)))

;; On ordinary readers, probe EOF even if the size callback still claims the original size.
(def- eof-probe ((r (ptr AmpkReader) :borrowed) (off u64)) -> i64
  (let ((got u32 0) (rc i64 0) (ctx i64 (field-get AmpkReader ctx r)) (stage (ptr u8 mut) (c_stage)))
    (if (ptr-null? (field-get AmpkReader read_at r))
      (set! rc (call-fn-ptr (field-get AmpkReader read_seq r) ctx stage 1 (slot-addr got)))
      (set! rc (call-fn-ptr (field-get AmpkReader read_at r) ctx off stage 1 (slot-addr got))))
    (return (if (= rc 0) got -1))))

;; Abort only this invocation's open on read failures, including a failed final size query.
(def- read-error ((gen u32) (msg i64) (e (ptr u32 mut))) -> i32
  (call-leaf s-abort gen)
  (return (call-leaf err e 2 msg)))

;; The published generation owns staging while this loop runs. Ordinary readers go forward once; WASI reads
;; structure first, then bulk. Offsets, cursors and callback outputs belong to the current invocation.
(def- transfer ((r (ptr AmpkReader) :borrowed) (kind i64) (gen u32) (seq i64) (size0 u64) (out (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (let ((wasi i64 (if (= kind 2) 1 0)) (pass i64 0) (total u64 1152) (got i64 0)
        (size u64 size0) (count i64 (call-leaf request-count)))
    (while (<= pass wasi)
      (let ((req i64 0))
        (while (< req count)
          (let ((stage-kind i64 (if (= (call-leaf request-kind req) 1) 0 1)))
            (if (or (= wasi 0) (= stage-kind pass))
              (let ((off i64 (call-leaf request-field req 8)) (end i64 (call-leaf request-field req 16)) (pos i64 0))
                (while (u< pos end)
                  (let* ((left i64 (- end pos)) (n i64 (if (u> left 8388608) 8388608 left)))
                    (if (= (c_read_into r (+ off pos) (ptr-addr (c_stage)) n) 0)
                      (return (call-leaf read-error gen (+ (offsetof Diagnostic reader_short) wasi) e)))
                    (let ((rc i64 (call-leaf ampk_wasm_open_write gen req pos n e)))
                      (if (!= rc 0) (progn (call-leaf s-abort gen) (return rc))))
                    (set! pos (+ pos n))
                    (set! total (+ total n)))))))
          (set! req (+ req 1))))
      (set! pass (+ pass 1)))
    (if (= wasi 0)
      (progn
        (set! got (call-leaf eof-probe r total))
        (if (< got 0) (return (call-leaf read-error gen (offsetof Diagnostic eof_probe) e)))
        (if (!= seq 0)
          (return (call-leaf ampk_wasm_open_finish gen (+ total got) out e)))))
    (if (!= (call-leaf reader-size r (slot-addr size)) 0)
      (return (call-leaf read-error gen (+ (offsetof Diagnostic reader_final_size) wasi) e)))
    (return (call-leaf ampk_wasm_open_finish gen (if (and (= wasi 0) (= size total)) (+ total got) size) out e))))

;; Budget and open both read the prefix into invocation-local storage, including during a nested callback.
(def- run-package ((r (ptr AmpkReader) :borrowed) (kind i64) (o (ptr u32)) (out (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (if (and (!= kind 0) (not (ptr-null? out))) (ptr-put-u32! out 0 0))
  (let ((v i64 (call-leaf policy o)) (size u64 0) (seq i64 0))
    (if (!= v 0) (return (call-leaf end-err e v)))
    (if (or (ptr-null? r) (ptr-null? out) (ptr-null? (field-get AmpkReader size r))
            (and (ptr-null? (field-get AmpkReader read_at r)) (ptr-null? (field-get AmpkReader read_seq r))))
      (return (call-leaf err e 1 (+ (offsetof Diagnostic budget_args) kind))))
    ;; Classify the reader before any callback can rewrite its vtable. The final size slot also keeps
    ;; this first answer, in case the last size callback succeeds without writing one.
    (if (ptr-null? (field-get AmpkReader read_at r)) (set! seq 1))
    (if (or (!= (call-leaf reader-size r (slot-addr size)) 0) (and (!= kind 0) (u< size 1152)))
      (return (call-leaf err e 2 (+ (offsetof Diagnostic size_query) kind))))
    (alloca-fixed prefix (array u8 1152) :align 8
      (if (= (c_read_exact r 0 prefix 1152) 0)
        (return (call-leaf err e 2 (if (= kind 2) (offsetof Diagnostic wasi_prefix) (offsetof Diagnostic short_prefix)))))
      (if (= kind 0) (return (call-leaf admit 0 prefix size o (ptr-addr out) e)))
      (let ((plan i64 (static-addr ampk_wasm_s_plan)))
        (set! v (call-leaf check-admit 1 1152 plan 0 o e 1))
        (if (!= v 0) (return (call-leaf end-err e v)))
        (set! v (call-leaf admit 1 prefix size o plan e))
        (if (!= v 0) (return v))))
    (return (call-leaf transfer r kind (static-get pending) seq size out e))))

;; The public caller-reader entry points share the same prefix and validation path as WASI.
(def ampk_budget ((r (ptr AmpkReader)) (o (ptr u32)) (out (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (return (call-leaf run-package r 0 o out e)))
(def ampk_open_reader ((r (ptr AmpkReader)) (o (ptr u32)) (out (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (return (call-leaf run-package r 1 o out e)))

;; ---- WASI preview1 ----

;; Only regular files have the package semantics expected by the open driver. The size callback uses its
;; own zeroed stack record and checks errno before filetype, so a hostile record written alongside an
;; error never publishes a size.
(def- wasi-size ((fd i32) (out (ptr u64 mut) :borrowed)) -> i32
  (alloca-fixed rec WasiFilestat
    (let ((rc i64 (call-leaf wasi_fd_filestat_get fd rec)))
      (if (!= rc 0) (return 1))
      (if (!= (field-get WasiFilestat filetype rec) 4) (return 1))
      (ptr-put-u64! out 0 (field-get WasiFilestat size rec))
      (return 0))))

;; The read_at callback: one iovec at the full 64-bit offset, with its own stack iovec and got slot. The
;; slot starts at 0, got publishes only on success, and a hostile errno passes through signed.
(def- wasi-read ((fd i32) (off u64) (dst (ptr u8 mut)) (n u32) (got_out (ptr u32 mut) :borrowed)) -> i32
  (alloca-fixed iov (array u32 2)
    (let ((got u32 0))
      (ptr-put-u32! iov 0 (ptr-addr dst))
      (ptr-put-u32! iov 1 n)
      (let ((rc i64 (call-leaf wasi_fd_pread fd iov 1 off (slot-addr got))))
        (if (!= rc 0) (return rc))
        (ptr-put-u32! got_out 0 got)
        (return 0)))))

;; The descriptor reader callbacks in ampk_reader form, where ctx addresses the descriptor. The protocol
;; suite drives these directly in a test module; shipping links export neither, and the export audit
;; pins both sets. Each one forwards to the callback the reader vtable holds, whose ctx is the descriptor.
(def ampk_wasi_s_size ((fd_ptr (ptr i32)) (out (ptr u64 mut))) -> i32
  (return (call-leaf wasi-size (ptr-load-i32 fd_ptr 0) out)))
(def ampk_wasi_s_read ((fd_ptr (ptr i32)) (off u64) (dst (ptr u8 mut)) (n u32) (got_out (ptr u32 mut))) -> i32
  (return (call-leaf wasi-read (ptr-load-i32 fd_ptr 0) off dst n got_out)))

;; Bind the preview1 callbacks in a caller-owned reader record.
(def- init-wasi-reader ((r (ptr AmpkReader mut) :borrowed) (fd i32)) -> void
  (field-put! AmpkReader read_at r (leaf-addr wasi-read))
  (field-put! AmpkReader size r (leaf-addr wasi-size))
  (field-put! AmpkReader ctx r fd))

;; Present a descriptor as a synchronous reader. The vtable and the descriptor word are invocation-local.
(def ampk_wasi_open_fd ((fd i32) (o (ptr u32)) (out (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (if (< fd 0)
    (let ((v i64 (call-leaf policy o)))
      (if (not (ptr-null? out)) (ptr-put-u32! out 0 0))
      (return (call-leaf end-err e (if (!= v 0) v (call-leaf fail 1 (offsetof Diagnostic wasi_args)))))))
  (alloca-fixed r AmpkReader
    (call-leaf init-wasi-reader r fd)
    (return (call-leaf run-package r 2 o out e))))

;; Read the header locally and publish a ready ingress only after the exact payload read succeeds.
(def- load-image ((r (ptr AmpkReader) :borrowed) (m (ptr u32 mut)) (out_w (ptr u32 mut)) (out_h (ptr u32 mut))
                  (e (ptr u32 mut))) -> i32
  (if (or (ptr-null? m) (ptr-null? out_w) (ptr-null? out_h))
    (return (call-leaf err e 1 (offsetof Diagnostic image_args))))
  (ptr-put-u32! out_w 0 0)
  (ptr-put-u32! out_h 0 0)
  (if (!= (ptr-addr m) (static-get open-model))
    (return (call-leaf err e 1 (offsetof Diagnostic image_model))))
  (if (= (ptr-load-u32 m 877) 0)
    (return (call-leaf err e 4 (offsetof Diagnostic image_ingress))))
  (let* ((size u64 0) (rc i64 (call-leaf reader-size r (slot-addr size))))
    (ptr-put-u32! m 879 0)
    (if (or (!= rc 0) (u< size 16))
      (return (call-leaf err e 2 (offsetof Diagnostic rgb8_file))))
    (alloca-fixed header (array u32 4)
      (if (= (c_read_exact r 0 (ptr-cast (ptr-cast header (ptr void mut)) (ptr u8 mut)) 16) 0)
        (return (call-leaf err e 2 (offsetof Diagnostic rgb8_header))))
      (progn
        (if (or (!= (ptr-load-u32 header 0) 0x4B504D41) (!= (ptr-load-u32 header 1) 0x38424752))
          (return (call-leaf err e 2 (offsetof Diagnostic rgb8_magic))))
        (let ((w i64 (ptr-load-u32 header 2)) (h i64 (ptr-load-u32 header 3)) (edge i64 (ptr-load-u32 m 878))
              (n i64 (- size 16)) (dst i64 (ptr-load-u32 m 876)))
          (if (or (= w 0) (= h 0) (u> w edge) (u> h edge))
            (return (call-leaf err e 2 (offsetof Diagnostic rgb8_dimensions))))
          (if (or (!= (* 3 (* w h)) n) (u> n (ptr-load-u32 m 877)))
            (return (call-leaf err e 2 (offsetof Diagnostic rgb8_size))))
          (if (= (c_read_into r 16 dst n) 0)
            (progn
              (call-leaf zero-mem dst n)
              (return (call-leaf err e 2 (offsetof Diagnostic rgb8_payload)))))
          (ptr-put-u32! m 879 1)
          (ptr-put-u32! out_w 0 w)
          (ptr-put-u32! out_h 0 h)
          (return 0))))))

;; Do not retain any pointers to this reader or its header between calls.
(def ampk_wasi_load_image_rgb8 ((fd i32) (m (ptr u32 mut)) (out_w (ptr u32 mut)) (out_h (ptr u32 mut))
                                (e (ptr u32 mut))) -> i32
  (if (< fd 0) (return (call-leaf err e 1 (offsetof Diagnostic image_args))))
  (alloca-fixed r AmpkReader
    (call-leaf init-wasi-reader r fd)
    (return (call-leaf load-image r m out_w out_h e))))
