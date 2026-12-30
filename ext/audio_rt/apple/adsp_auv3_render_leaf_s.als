;;; The AUv3 callback bridge: its six public render and parameter entry points, the render call state, the checked ABI
;;; views, the byte transfers and the control-thread lifecycle state. There is no C file beside it. Build with
;;; --hidden --allow-extern-c --allow-fp-simd --verify-ir, and link the object with adsp_plugin_leaf_s.aln, whose hidden
;;; leaves run the render machine, and with adsp_gate.c for the control thread. The callback gate itself is inline
;;; atomics in adsp_gate.h, so the leaves below repeat those orders exactly rather than calling a symbol that the
;;; header does not export. Every layout mirrors a C struct or a record of adsp_plugin_leaf_s.aln, and
;;; auv3_render_leaf_s_test compares each mirrored size, offset and width with the compiled headers.

;; Mirror the native AudioBufferList view. The leaves borrow the buffer array behind it.
(struct-layout AuBufferList
  (count u32) (buffers u64))

;; Mirror one struct adsp_au_buffer.
(struct-layout Auv3Buffer
  (num_channels u32) (data_byte_size u32) (data u64))

;; Mirror the size and the link of the portable event node. Only the render machine reads the rest.
(struct-layout AuEventLink (next u64) (body (array u64 4)))

;; Mirror struct adsp_plugin_desc.
(struct-layout AuDescriptor
  (abi_version u32) (id u64) (name u64) (count u32) (params u64) (note_map u64) (state_version u32))

;; Mirror one struct adsp_param_desc.
(struct-layout Auv3Param
  (id u32) (name u64) (min_val f64) (max_val f64) (default_val f64))

;; Mirror struct adsp_note_map.
(struct-layout Auv3NoteMap
  (voice_count u32) (base_param_id u32) (param_stride u32) (gate_off u32) (freq_off u32) (vel_off u32) (pitch_unit u32))

;; Mirror struct adsp_auv3_adapter, with the kernel vtable as opaque words.
(struct-layout Auv3Adapter
  (vt (array u64 18)) (desc u64) (quiesce_timeout_ns u64) (active_ctx u64) (retired_list u64)
  (param_bits (array u64 64)) (param_dirty_mask u64))

;; Mirror struct adsp_auv3_active_ctx. The voices and the event nodes stay opaque here.
(struct-layout Auv3Context
  (gate (array u32 3)) (slab u64) (slab_bytes u32) (slab_mlocked i32) (sample_rate u32) (max_frames u32) (h_max u32)
  (ring_cap u32) (channels_in u32) (channels_out u32) (in_scratch_mem u64) (out_scratch_mem u64)
  (in_ptrs (array u64 32)) (out_ptrs (array u64 32)) (voices (array u64 99))
  (ev_nodes (array AuEventLink 2049)) (retired_next u64))

;; The typed kernel vtable at the start of the adapter. Slabs are address words, because a pointer loaded from the
;; context could alias the tables that go to the same callback, and the render state reaches a callback only as a
;; borrowed slice of the stack buffer. The remaining slots keep the size and the offsets of the called ones pinned.
(struct-layout Auv3Vtable
  (abi_version (c-fn () -> u32)) (layout_hash (c-fn () -> u64))
  (slab_bytes (c-fn () -> u32)) (slab_align (c-fn () -> u32)) (max_frames (c-fn () -> u32))
  (channels_in (c-fn () -> u32)) (channels_out (c-fn () -> u32))
  (latency_frames (c-fn () -> u32)) (ring_capacity (c-fn () -> u32))
  (init (c-fn ((slab u64) (rate u32)) -> i32))
  (param_set (c-fn ((slab u64) (id u32) (value f64)) -> i32))
  (table_set (c-fn ((slab u64) (id u32) (data (ptr f32)) (n u32)) -> i32))
  (bank_set (c-fn ((slab u64) (id u32) (coeffs (ptr f64)) (n u32)) -> i32))
  (prefault (c-fn ((slab u64)) -> i32))
  (position (c-fn ((slab u64) (pos (ptr u32 mut) :borrowed)) -> i32))
  (ring_push_n (c-fn ((slab u64) (evs (ptr u8 mut) :borrowed) (n u32)) -> i32))
  (process (c-fn ((slab u64) (ins (ptr u8) :borrowed) (outs (ptr u8) :borrowed) (frames u32)) -> i32))
  (process_interleaved (c-fn ((slab u64) (in (ptr f32)) (out (ptr f32 mut)) (frames u32)) -> i32)))

;; The render machine and the parameter accessors of adsp_plugin_leaf_s.aln. Its byte slices go as the address and
;; length words of its C ABI, since most of them name host memory that a checked field holds and a missing object is
;; an empty view at address 0. Only the machine's own frame is a slice here, because this leaf owns that stack buffer.
(extern-c plg-clamp ((base i64) (off i64) (chunk i64) (ev_t i64)) -> i64 "adsp_s_plg_au_clamp_time")
(extern-c plg-chunk-end ((base i64) (off i64) (chunk i64)) -> i64 "adsp_s_plg_au_chunk_end")
(extern-c plg-render-step ((s (slice u8 mut)) (ad u64) (ad_n i64) (ctx u64) (ctx_n i64)
                           (params u64) (params_n i64) (notes u64) (notes_n i64)
                           (event u64) (event_n i64) (in_bufs u64) (in_n i64)
                           (out_bufs u64) (out_n i64)) -> i64 "adsp_s_plg_au_render_step")
(extern-c plg-param-set ((ad u64) (ad_n i64) (params u64) (params_n i64)
                         (count i64) (param_id i64) (value f64)) -> i64 "adsp_s_plg_au_param_set")
(extern-c plg-param-get ((ad u64) (ad_n i64) (params u64) (params_n i64)
                         (count i64) (param_id i64) (out u64) (out_n i64)) -> i64 "adsp_s_plg_au_param_get")

;; View the C object behind an address that a checked struct field holds.
(def- auv3-view ((addr i64)) -> (values (ptr u64) (ptr u32)) (return (values addr addr)))

;; Cache the bounded event prefix and return its size and the head of the remaining suffix.
(def- auv3-event-prefix ((prefix (slice u8 mut) :borrowed) (head c-ptr)) -> (values i64 i64)
  (let ((event i64 head) (count i64 0) (off i64 0))
    (if (or (slice-null? prefix) (< (len prefix) 8)) (return (values 0 head)))
    (while (and (!= event 0) (<= off (- (len prefix) 8)))
      (put-u64! prefix off event)
      (let-mv ((link (ptr u64)) (_ (ptr u32))) (call-leaf auv3-view event)
        (set! event (ptr-load-u64 link (shr (offsetof AuEventLink next) 3))))
      (set! count (+ count 1))
      (set! off (+ off 8)))
    (return (values count event))))

;; Mirror AuRender, the scalar state of the render machine. It names here what these leaves exchange with it.
(struct-layout Auv3Machine
  (phase i64) (rc i64) (arg i64) (result i64) (pos i64) (base i64) (frames i64)
  (suffix_overflow i64) (in_present i64) (out_present i64)
  (process_in u64) (process_out u64) (prefix_n i64) (param_count i64) (desc_ok i64) (off i64) (chunk i64) (dirty i64)
  (ei i64) (chunk_end i64) (own (array i64 10)) (ncopy i64) (done (array i64 4)))

;; Mirror AuCopy, one queued transfer.
(struct-layout Auv3Copy (dst u64) (src u64) (bytes i64) (kind i64))

;; State of one render call. It opens with AuRenderFrame, whose event and channel tables the kernel reads. The rest is
;; what the call borrows from the host: its lists, the next event to read, the views that the machine is shown, and the
;; first 256 events.
(struct-layout Auv3Render
  (machine Auv3Machine) (ev (array u64 3)) (chunk_in (array u64 32)) (chunk_out (array u64 32)) (copies (array Auv3Copy 32))
  (in_list u64) (out_list u64) (cursor u64) (event u64) (event_n i64) (params u64) (params_n i64)
  (note_map u64) (note_map_n i64) (in_bufs u64) (in_n i64) (out_bufs u64) (out_n i64) (prefix (array u64 256)))

;; Record the host lists one render call borrows, and the first event it may read.
(def- auv3-begin-lists ((s (slice u8 mut) :borrowed) (events c-ptr) (in_list c-ptr) (out_list c-ptr)) -> void
  (field-put! Auv3Render in_list s 0 in_list)
  (field-put! Auv3Render out_list s 0 out_list)
  (field-put! Auv3Render cursor s 0 events))

;; Set up the machine state of one render call whose lists are recorded. The views stay empty until the machine
;; asks for them, and the status is "cannot do" (-10863) until the machine decides on another. Both channel tables
;; stand until the machine clears the one whose bus has no channels, and only that presence is recorded here: the
;; render loop owns the tables, so no address of its stack buffer is ever stored in the state.
(def- auv3-begin-state ((s (slice u8 mut) :borrowed) (base i64) (frames u32) (suffix_overflow i32)) -> void
  (field-put! Auv3Machine phase s 0 0)
  (field-put! Auv3Machine rc s 0 -10863)
  (field-put! Auv3Machine base s 0 base)
  (field-put! Auv3Machine frames s 0 frames)
  (field-put! Auv3Machine suffix_overflow s 0 suffix_overflow)
  (field-put! Auv3Machine in_present s 0 (if (= (field-get Auv3Render in_list s 0) 0) 0 1))
  (field-put! Auv3Machine out_present s 0 (if (= (field-get Auv3Render out_list s 0) 0) 0 1))
  (field-put! Auv3Machine process_in s 0 1)
  (field-put! Auv3Machine process_out s 0 1)
  (let ((i i64 (offsetof Auv3Render event)))
    (while (< i (offsetof Auv3Render prefix)) (put-u64! s i 0) (set! i (+ i 8)))))

;; Set up one render call in the two halves above.
(def adsp_s_auv3_begin ((s (slice u8 mut) :borrowed) (base i64) (frames u32) (suffix_overflow i32)
                        (events c-ptr) (in_list c-ptr) (out_list c-ptr)) -> void
  (call-leaf auv3-begin-lists s events in_list out_list)
  (call-leaf auv3-begin-state s base frames suffix_overflow))

;; Show the machine one event, or none for address 0.
(def- auv3-show-event ((s (slice u8 mut) :borrowed) (event i64)) -> void
  (field-put! Auv3Render event s 0 event)
  (field-put! Auv3Render event_n s 0 (if (= event 0) 0 (sizeof AuEventLink))))

;; Keep the bounded event prefix, leave the cursor at the first event past it, and borrow the descriptor's arrays.
(def- auv3-collect ((s (slice u8 mut) :borrowed) (desc i64)) -> void
  (slice-sub prefix s (offsetof Auv3Render prefix) (* (countof Auv3Render prefix) (elem-sizeof Auv3Render prefix)))
  (let-mv ((n i64) (suffix i64)) (call-leaf auv3-event-prefix prefix (field-get Auv3Render cursor s 0))
    (field-put! Auv3Machine prefix_n s 0 n)
    (field-put! Auv3Render cursor s 0 suffix))
  (let-mv ((params i64) (count i64)) (call-leaf auv3-param-view desc)
    (field-put! Auv3Machine param_count s 0 count)
    (field-put! Auv3Render params s 0 params)
    (field-put! Auv3Render params_n s 0 (call-leaf auv3-param-bytes params count)))
  (field-put! Auv3Machine desc_ok s 0 (if (= desc 0) 0 1))
  (if (!= desc 0)
    (let-mv ((d (ptr u64)) (_d (ptr u32))) (call-leaf auv3-view desc)
      (let ((notes i64 (ptr-load-u64 d (shr (offsetof AuDescriptor note_map) 3))))
        (field-put! Auv3Render note_map s 0 notes)
        (field-put! Auv3Render note_map_n s 0 (if (= notes 0) 0 (sizeof Auv3NoteMap)))))))

;; Borrow the buffers of both buses. The machine asks only after it has seen a context.
(def- auv3-gather ((s (slice u8 mut) :borrowed) (ctx i64)) -> void
  (let-mv ((_c (ptr u64)) (c (ptr u32))) (call-leaf auv3-view ctx)
    (let-mv ((in i64) (in_n i64)) (call-leaf auv3-buffer-view (field-get Auv3Render in_list s 0)
                                             (ptr-load-u32 c (shr (offsetof Auv3Context channels_in) 2)))
      (field-put! Auv3Render in_bufs s 0 in)
      (field-put! Auv3Render in_n s 0 in_n))
    (let-mv ((out i64) (out_n i64)) (call-leaf auv3-buffer-view (field-get Auv3Render out_list s 0)
                                               (ptr-load-u32 c (shr (offsetof Auv3Context channels_out) 2)))
      (field-put! Auv3Render out_bufs s 0 out)
      (field-put! Auv3Render out_n s 0 out_n))))

;; Serve a machine request that needs neither the kernel nor a sample copy: 5 shows prefix event `arg`, 6 shows the next
;; suffix event, 7 collects events and descriptor, and 8 gathers the buffers. Return 0 for any other request.
(def adsp_s_auv3_serve ((s (slice u8 mut) :borrowed) (ad c-ptr) (ctx c-ptr) (act i64)) -> i32
  (cond
    ((= act 5)
     (call-leaf auv3-show-event s (field-at Auv3Render prefix s 0 (field-get Auv3Machine arg s 0))))
    ((= act 6)
     (let ((event i64 (field-get Auv3Render cursor s 0)))
       (call-leaf auv3-show-event s event)
       (if (!= event 0)
         (let-mv ((link (ptr u64)) (_l (ptr u32))) (call-leaf auv3-view event)
           (field-put! Auv3Render cursor s 0 (ptr-load-u64 link (shr (offsetof AuEventLink next) 3)))))))
    ((= act 7)
     (let-mv ((a (ptr u64)) (_a (ptr u32))) (call-leaf auv3-view ad)
       (call-leaf auv3-collect s (ptr-load-u64 a (shr (offsetof Auv3Adapter desc) 3)))))
    ((= act 8) (call-leaf auv3-gather s ctx))
    (t (return 0)))
  (return 1))

;; Read a buffer list only for an active bus. Return the array address and its byte extent.
(def- auv3-buffer-view ((list i64) (channels i64)) -> (values i64 i64)
  (if (or (= channels 0) (= list 0)) (return (values 0 0)))
  (let-mv ((l (ptr u64)) (l32 (ptr u32))) (call-leaf auv3-view list)
    (let ((bufs i64 (ptr-load-u64 l (shr (offsetof AuBufferList buffers) 3))))
      (if (= bufs 0) (return (values 0 0)))
      (return (values bufs (* (ptr-load-u32 l32 (shr (offsetof AuBufferList count) 2)) (sizeof Auv3Buffer)))))))

;; Read the address and count of a descriptor's parameter array. A missing descriptor has no parameters.
(def- auv3-param-view ((desc i64)) -> (values i64 i64)
  (if (= desc 0) (return (values 0 0)))
  (let-mv ((d (ptr u64)) (d32 (ptr u32))) (call-leaf auv3-view desc)
    (return (values (ptr-load-u64 d (shr (offsetof AuDescriptor params) 3))
                    (ptr-load-u32 d32 (shr (offsetof AuDescriptor count) 2))))))

;; The byte extent of a parameter array, which is empty when its address is missing.
(def- auv3-param-bytes ((params i64) (count i64)) -> i64
  (return (if (= params 0) 0 (* count (sizeof Auv3Param)))))

;; Both ends of one transfer between host buffers, typed in a single call. The render machine queues addresses
;; that a checked buffer field or the context scratch holds, so no slice of them exists here.
(def- auv3-copy-ends ((dst i64) (src i64)) -> (values (ptr u8 mut) (ptr u8)) (return (values dst src)))

;; Clear four vectors per iteration, then one vector at a time, then the remaining bytes.
(def- auv3-zero ((dst i64) (n i64)) -> i64
  (let-mv ((to (ptr u8 mut)) (_from (ptr u8))) (call-leaf auv3-copy-ends dst 0)
    (let ((i i64 0) (zero v128 (v128-splat-u8 0)))
      (while (<= i (- n 64))
        (ptr-put-v128-u8! to i zero)
        (ptr-put-v128-u8! to (+ i 16) zero)
        (ptr-put-v128-u8! to (+ i 32) zero)
        (ptr-put-v128-u8! to (+ i 48) zero)
        (set! i (+ i 64)))
      (while (<= i (- n 16))
        (ptr-put-v128-u8! to i zero)
        (set! i (+ i 16)))
      (while (< i n)
        (ptr-put-u8! to i 0)
        (set! i (+ i 1)))
      (return 0))))

;; Copy separate buffers forward in fixed 256-byte blocks, then a vector at a time, then bytes. The machine
;; routes a transfer here only when the address gap covers it, and the forward blocks are what make a wrong
;; route visible instead of quietly right.
(def- auv3-copy-disjoint ((dst i64) (src i64) (n i64)) -> i64
  (let-mv ((to (ptr u8 mut)) (from (ptr u8))) (call-leaf auv3-copy-ends dst src)
    (let ((i i64 0))
      (while (<= i (- n 256))
        (ptr-put-v128-u8! to i (ptr-load-v128-u8 from i))
        (ptr-put-v128-u8! to (+ i 16) (ptr-load-v128-u8 from (+ i 16)))
        (ptr-put-v128-u8! to (+ i 32) (ptr-load-v128-u8 from (+ i 32)))
        (ptr-put-v128-u8! to (+ i 48) (ptr-load-v128-u8 from (+ i 48)))
        (ptr-put-v128-u8! to (+ i 64) (ptr-load-v128-u8 from (+ i 64)))
        (ptr-put-v128-u8! to (+ i 80) (ptr-load-v128-u8 from (+ i 80)))
        (ptr-put-v128-u8! to (+ i 96) (ptr-load-v128-u8 from (+ i 96)))
        (ptr-put-v128-u8! to (+ i 112) (ptr-load-v128-u8 from (+ i 112)))
        (ptr-put-v128-u8! to (+ i 128) (ptr-load-v128-u8 from (+ i 128)))
        (ptr-put-v128-u8! to (+ i 144) (ptr-load-v128-u8 from (+ i 144)))
        (ptr-put-v128-u8! to (+ i 160) (ptr-load-v128-u8 from (+ i 160)))
        (ptr-put-v128-u8! to (+ i 176) (ptr-load-v128-u8 from (+ i 176)))
        (ptr-put-v128-u8! to (+ i 192) (ptr-load-v128-u8 from (+ i 192)))
        (ptr-put-v128-u8! to (+ i 208) (ptr-load-v128-u8 from (+ i 208)))
        (ptr-put-v128-u8! to (+ i 224) (ptr-load-v128-u8 from (+ i 224)))
        (ptr-put-v128-u8! to (+ i 240) (ptr-load-v128-u8 from (+ i 240)))
        (set! i (+ i 256)))
      (while (<= i (- n 16))
        (ptr-put-v128-u8! to i (ptr-load-v128-u8 from i))
        (set! i (+ i 16)))
      (while (< i n)
        (ptr-put-u8! to i (ptr-load-u8 from i))
        (set! i (+ i 1)))
      (return 0))))

;; Move bytes that may overlap. The direction follows the unsigned address order, and each vector is loaded
;; before it is stored, so a gap under a vector still reads every source byte before anything replaces it.
(def- auv3-move ((dst i64) (src i64) (n i64)) -> i64
  (let-mv ((to (ptr u8 mut)) (from (ptr u8))) (call-leaf auv3-copy-ends dst src)
    (if (u<= dst src)
      (let ((i i64 0))
        (while (<= i (- n 16))
          (ptr-put-v128-u8! to i (ptr-load-v128-u8 from i))
          (set! i (+ i 16)))
        (while (< i n)
          (ptr-put-u8! to i (ptr-load-u8 from i))
          (set! i (+ i 1))))
      (let ((i i64 n))
        (while (>= i 16)
          (set! i (- i 16))
          (ptr-put-v128-u8! to i (ptr-load-v128-u8 from i)))
        (while (> i 0)
          (set! i (- i 1))
          (ptr-put-u8! to i (ptr-load-u8 from i)))))
    (return 0)))

;; Execute one transfer the machine routed: 1 clears, 2 copies separate buffers, and anything else moves.
;; A negative length is refused before either buffer is touched.
(def- auv3-transfer ((dst i64) (src i64) (n i64) (kind i64)) -> i64
  (if (< n 0) (return -1))
  (let ((rc i64 (cond ((= kind 1) (call-leaf auv3-zero dst n))
                      ((= kind 2) (call-leaf auv3-copy-disjoint dst src n))
                      (t (call-leaf auv3-move dst src n)))))
    (return rc)))

;; Execute one routed transfer over borrowed spans. Reject negative lengths before touching either span, and
;; let a source shorter than the destination trap on the subspan, as it did when the copy itself was checked.
(def adsp_s_auv3_copy ((dst (slice u8 mut)) (src (slice u8)) (kind i64)) -> i32
  (if (or (< (len dst) 0) (< (len src) 0)) (return -1))
  (if (= kind 1)
    (let ((rc i64 (call-leaf auv3-transfer (slice-addr dst) 0 (len dst) kind))) (return rc)))
  (slice-sub in src 0 (len dst))
  (let ((rc i64 (call-leaf auv3-transfer (slice-addr dst) (slice-addr in) (len dst) kind))) (return rc)))

;; Bind a zeroed adapter to a vtable and an admissible descriptor, then seed every parameter with its
;; default. Return 0 without writing anything when the descriptor breaks a limit or lacks its arrays.
(def adsp_s_auv3_init ((ad (slice u8 mut)) (vt (slice u8)) (desc c-ptr) (timeout_ns u64)) -> i32
  (if (or (slice-null? ad) (slice-null? vt) (= desc 0) (< (len ad) (sizeof Auv3Adapter))
          (< (len vt) (offsetof Auv3Adapter desc)))
    (return 0))
  (let-mv ((d (ptr u64)) (d32 (ptr u32))) (call-leaf auv3-view desc)
    (let ((count i64 (ptr-load-u32 d32 (shr (offsetof AuDescriptor count) 2)))
          (params i64 (ptr-load-u64 d (shr (offsetof AuDescriptor params) 3)))
          (notes i64 (ptr-load-u64 d (shr (offsetof AuDescriptor note_map) 3)))
          (s i64 0))
      (if (or (!= (ptr-load-u32 d32 (shr (offsetof AuDescriptor abi_version) 2)) 1)
              (> count (countof Auv3Adapter param_bits)) (and (> count 0) (= params 0)))
        (return 0))
      (if (!= notes 0)
        (let-mv ((_w (ptr u64)) (nm (ptr u32))) (call-leaf auv3-view notes)
          (if (> (ptr-load-u32 nm (shr (offsetof Auv3NoteMap voice_count) 2)) 64) (return 0))))
      (slice-memset! ad 0 0 (sizeof Auv3Adapter))
      (slice-memcpy! ad (offsetof Auv3Adapter vt) vt 0 (offsetof Auv3Adapter desc))
      (field-put! Auv3Adapter desc ad 0 desc)
      (field-put! Auv3Adapter quiesce_timeout_ns ad 0 (if (= timeout_ns 0) 500000000 timeout_ns))
      (while (< s count)
        (let-mv ((p (ptr u64)) (_h (ptr u32))) (call-leaf auv3-view (+ params (* s (sizeof Auv3Param))))
          (field-at-put! Auv3Adapter param_bits ad 0 s (ptr-load-u64 p (shr (offsetof Auv3Param default_val) 3))))
        (set! s (+ s 1)))
      (return 1))))

;; Record what the kernel reported in a zeroed context. Refuse an empty block or a channel count past the pointer
;; tables, and raise the host cap to one kernel block.
(def adsp_s_auv3_ctx_plan ((ctx (slice u8 mut)) (slab_bytes u32) (max_frames u32) (ring_cap u32) (channels_in u32)
                          (channels_out u32) (sample_rate u32) (h_max u32)) -> i32
  (if (or (slice-null? ctx) (< (len ctx) (sizeof Auv3Context))) (return 0))
  (field-put! Auv3Context slab_bytes ctx 0 slab_bytes)
  (field-put! Auv3Context max_frames ctx 0 max_frames)
  (field-put! Auv3Context ring_cap ctx 0 ring_cap)
  (field-put! Auv3Context channels_in ctx 0 channels_in)
  (field-put! Auv3Context channels_out ctx 0 channels_out)
  (field-put! Auv3Context sample_rate ctx 0 sample_rate)
  (if (or (= max_frames 0) (> channels_in (countof Auv3Context in_ptrs)) (> channels_out (countof Auv3Context out_ptrs)))
    (return 0))
  (field-put! Auv3Context h_max ctx 0 (if (>= h_max max_frames) h_max max_frames))
  (return 1))

;; Forget the slab and scratch that C has just freed.
(def adsp_s_auv3_ctx_clear ((ctx (slice u8 mut))) -> void
  (field-put! Auv3Context slab ctx 0 0)
  (field-put! Auv3Context in_scratch_mem ctx 0 0)
  (field-put! Auv3Context out_scratch_mem ctx 0 0))

;; Put a closed context at the head of the retired list. A callback may still hold it, so only destroy takes it off.
(def adsp_s_auv3_retire ((ad (slice u8 mut)) (ctx (slice u8 mut))) -> void
  (field-put! Auv3Context retired_next ctx 0 (field-get Auv3Adapter retired_list ad 0))
  (field-put! Auv3Adapter retired_list ad 0 (slice-addr ctx)))

;; Take the newest context off the retired list for C to free or keep. Return 0 when the list is empty or there is no
;; whole adapter.
(def adsp_s_auv3_unretire ((ad (slice u8 mut))) -> c-ptr
  (if (or (slice-null? ad) (< (len ad) (sizeof Auv3Adapter))) (return 0))
  (let ((ctx i64 (field-get Auv3Adapter retired_list ad 0)))
    (if (!= ctx 0)
      (let-mv ((c (ptr u64)) (_c (ptr u32))) (call-leaf auv3-view ctx)
        (field-put! Auv3Adapter retired_list ad 0 (ptr-load-u64 c (shr (offsetof Auv3Context retired_next) 3)))))
    (return ctx)))

;; Point each channel at its own h_max floats of scratch. Return 0 if the slab or a needed scratch block is missing.
(def adsp_s_auv3_ctx_wire ((ctx (slice u8 mut))) -> i32
  (if (or (slice-null? ctx) (< (len ctx) (sizeof Auv3Context))) (return 0))
  (let ((ci i64 (field-get Auv3Context channels_in ctx 0)) (co i64 (field-get Auv3Context channels_out ctx 0))
        (in i64 (field-get Auv3Context in_scratch_mem ctx 0)) (out i64 (field-get Auv3Context out_scratch_mem ctx 0))
        (stride i64 (* (field-get Auv3Context h_max ctx 0) 4)) (c i64 0))
    (if (or (= (field-get Auv3Context slab ctx 0) 0) (and (> ci 0) (= in 0)) (and (> co 0) (= out 0))) (return 0))
    (while (< c ci)
      (field-at-put! Auv3Context in_ptrs ctx 0 c (+ in (* c stride)))
      (set! c (+ c 1)))
    (set! c 0)
    (while (< c co)
      (field-at-put! Auv3Context out_ptrs ctx 0 c (+ out (* c stride)))
      (set! c (+ c 1)))
    (return 1)))

;; Give the `step`th parameter write that brings a fresh kernel up to date: each stored parameter, then a closed
;; gate for each voice. Step 0 clears the dirty mask before any value is read, so a concurrent set is never lost.
(def adsp_s_auv3_replay ((ad (slice u8 mut)) (step u32) (id (ptr u32 mut)) (value (ptr f64 mut))) -> i32
  (if (or (slice-null? ad) (< (len ad) (sizeof Auv3Adapter))) (return 0))
  (if (= step 0)
    (atomic-xchg-u64! ad (offsetof Auv3Adapter param_dirty_mask) 0 :acq-rel))
  (let-mv ((desc (ptr u64)) (desc32 (ptr u32))) (call-leaf auv3-view (field-get Auv3Adapter desc ad 0))
    (let ((raw i64 (ptr-load-u32 desc32 (shr (offsetof AuDescriptor count) 2)))
          (notes i64 (ptr-load-u64 desc (shr (offsetof AuDescriptor note_map) 3))))
      (let ((count i64 (if (> raw (countof Auv3Adapter param_bits)) (countof Auv3Adapter param_bits) raw)))
        (if (< step count)
          (let-mv ((_p (ptr u64)) (param (ptr u32)))
              (call-leaf auv3-view (+ (ptr-load-u64 desc (shr (offsetof AuDescriptor params) 3))
                                      (* step (sizeof Auv3Param))))
            (ptr-put-u32! id 0 (ptr-load-u32 param (shr (offsetof Auv3Param id) 2)))
            (ptr-put-f64! value 0
              (bits->f64 (atomic-load-u64 ad (+ (offsetof Auv3Adapter param_bits) (shl step 3)) :relaxed)))
            (return 1)))
        (if (= notes 0) (return 0))
        (let-mv ((_n (ptr u64)) (nm (ptr u32))) (call-leaf auv3-view notes)
          (let ((v i64 (- step count)) (voices i64 (ptr-load-u32 nm (shr (offsetof Auv3NoteMap voice_count) 2))))
            (if (>= v (if (> voices 64) 64 voices)) (return 0))
            (ptr-put-u32! id 0
              (bit-and (+ (+ (ptr-load-u32 nm (shr (offsetof Auv3NoteMap base_param_id) 2))
                             (* v (ptr-load-u32 nm (shr (offsetof Auv3NoteMap param_stride) 2))))
                          (ptr-load-u32 nm (shr (offsetof Auv3NoteMap gate_off) 2)))
                4294967295))
            (ptr-put-f64! value 0 0.0)
            (return 1)))))))

;; Clamp an event into [0, chunk - 1] relative to base + off, without overflow. The machine leaf owns the
;; saturated arithmetic, and its result already fits the unsigned chunk it was given.
(def adsp_auv3_clamp_event_time ((base i64) (off u32) (chunk u32) (ev_t i64)) -> u32
  (attrs (visibility default))
  (let ((rc i64 (plg-clamp base off chunk ev_t))) (return rc)))

;; Run one borrowed parameter view through the machine's accessor. A missing adapter is an empty view, and a
;; missing result is an empty one too, so the accessor refuses both without touching memory.
(def- auv3-param-call ((ad c-ptr) (params i64) (bytes i64) (count i64) (param_id u32) (value f64)
                       (out c-ptr) (write i64)) -> i64
  (let ((rc i64 (if (!= write 0)
                  (plg-param-set ad (if (= ad 0) 0 (sizeof Auv3Adapter)) params bytes count param_id value)
                  (plg-param-get ad (if (= ad 0) 0 (sizeof Auv3Adapter)) params bytes count param_id out
                                 (if (= out 0) 0 8)))))
    (return rc)))

;; Borrow an adapter's parameter array for one off-thread access. Without an adapter or a descriptor it is empty.
(def- auv3-param-op ((ad c-ptr) (param_id u32) (value f64) (out c-ptr) (write i64)) -> i64
  (let ((desc i64 0))
    (if (!= ad 0)
      (let-mv ((a (ptr u64)) (_a (ptr u32))) (call-leaf auv3-view ad)
        (set! desc (ptr-load-u64 a (shr (offsetof Auv3Adapter desc) 3)))))
    (let-mv ((params i64) (count i64)) (call-leaf auv3-param-view desc)
      (let ((rc i64 (call-leaf auv3-param-call ad params (call-leaf auv3-param-bytes params count) count param_id
                               value out write)))
        (return rc)))))

;; Store a clamped parameter value from any thread and mark its slot dirty for the next render.
(def adsp_auv3_set_param_offthread ((ad c-ptr) (param_id u32) (value f64)) -> i32
  (attrs (visibility default))
  (let ((rc i64 (call-leaf auv3-param-op ad param_id value 0 1))) (return rc)))

;; Read a parameter's current value, or return 0 when the descriptor has no such id.
(def adsp_auv3_get_param ((ad c-ptr) (param_id u32) (out_value c-ptr)) -> i32
  (attrs (visibility default))
  (let ((rc i64 (call-leaf auv3-param-op ad param_id 0.0 out_value 0))) (return rc)))

;; View the gate the callback updates. It opens the context, so its three words are the first ones.
(def- auv3-gate ((ctx i64)) -> (values (ptr u32 mut) i64) (return (values ctx 0)))

;; Admit one callback through a context's gate, with the orders adsp_gate.h spells inline: acquire the ready
;; word, then swap to BUSY with acquire, retrying from the word a failed swap saw. A busy gate that isn't closing
;; gets a gap mark for its owner first, and a closed one refuses without touching the slab. Returns 1 when the
;; caller may render and must exit the gate.
(def- auv3-try-enter ((ctx i64)) -> i64
  (let-mv ((gate (ptr u32 mut)) (_n i64)) (call-leaf auv3-gate ctx)
    (if (= (atomic-load-u32 gate 1 :acquire) 0) (return 0))
    (let ((cur i64 (atomic-load-u32 gate 0 :relaxed)))
      (while (= 0 0)
        (cond
          ((!= (bit-and cur 1) 0)
           (if (= (bit-and cur 6) 0)
             (let ((prev i64 (atomic-cas-u32! gate 0 cur (bit-or cur 4) :relaxed)))
               (if (!= prev cur) (set! cur prev) (return 0)))
             (return 0)))
          ((!= (bit-and cur 2) 0) (return 0))
          (t (let ((prev i64 (atomic-cas-u32! gate 0 cur 1 :acquire)))
               (if (= prev cur) (return 1) (set! cur prev)))))))
    (return 0)))

;; Admit one callback through the published context's gate, or return 0. The caller exits the gate.
(def- auv3-enter ((ad c-ptr)) -> i64
  (let-mv ((a (ptr u64)) (_a (ptr u32))) (call-leaf auv3-view ad)
    (let ((ctx i64 (atomic-load-u64 a (shr (offsetof Auv3Adapter active_ctx) 3) :acquire)))
      (return (if (and (!= ctx 0) (!= (call-leaf auv3-try-enter ctx) 0)) ctx 0)))))

;; Release the gate, preserving a gap or close request that arrived while the callback ran.
(def- auv3-leave ((ctx i64)) -> void
  (let-mv ((gate (ptr u32 mut)) (_n i64)) (call-leaf auv3-gate ctx)
    (atomic-fetch-and-u32! gate 0 -2 :release)))

;; Read the kernel position, which starts at zero so a kernel that fails without writing it leaves a defined
;; word behind. This call has its own leaf, because the render loop can't also spill a stack slot for it.
(def- auv3-position ((ad c-ptr) (ctx c-ptr)) -> (values i64 i64)
  (let* ((pos u32 0)
         (rc i64 (call-fn-ptr (field-get Auv3Vtable position (ptr-cast ad (ptr Auv3Vtable)))
                              (field-get Auv3Context slab (ptr-cast ctx (ptr Auv3Context))) (slot-addr pos))))
    (return (values rc pos))))

;; Run every transfer the machine queued for this chunk, in the order it queued them. The table itself bounds
;; the walk, since a chunk has at most one transfer per channel.
(def- auv3-copies ((s (slice u8 mut) :borrowed)) -> void
  (let ((n i64 (load-u64 s (offsetof Auv3Machine ncopy))) (i i64 0) (at i64 (offsetof Auv3Render copies)))
    (while (< i 32)
      (if (< i n)
        (call-leaf auv3-transfer (load-u64 s at) (load-u64 s (+ at (offsetof Auv3Copy src)))
                   (load-u64 s (+ at (offsetof Auv3Copy bytes))) (load-u64 s (+ at (offsetof Auv3Copy kind)))))
      (set! at (+ at (sizeof Auv3Copy)))
      (set! i (+ i 1)))))

;; Ask the machine for its next request, showing it only its own frame and the views the leaves borrowed for it.
;; A missing adapter or context is an empty view, which the machine refuses before it dereferences anything.
(def- auv3-step ((s (slice u8 mut) :borrowed) (ad c-ptr) (ctx c-ptr)) -> i64
  (slice-sub frame s 0 (offsetof Auv3Render in_list))
  (let ((act i64 (plg-render-step frame ad (if (= ad 0) 0 (sizeof Auv3Adapter)) ctx (if (= ctx 0) 0 (sizeof Auv3Context))
                                  (field-get Auv3Render params s 0) (field-get Auv3Render params_n s 0)
                                  (field-get Auv3Render note_map s 0) (field-get Auv3Render note_map_n s 0)
                                  (field-get Auv3Render event s 0) (field-get Auv3Render event_n s 0)
                                  (field-get Auv3Render in_bufs s 0) (field-get Auv3Render in_n s 0)
                                  (field-get Auv3Render out_bufs s 0) (field-get Auv3Render out_n s 0)))) (return act)))

;; Render one call whose caller holds the context's gate. The machine decides every step and this loop serves
;; what it asks for: the borrowed views through the leaves above, and the kernel's push, position and process
;; callbacks through its vtable. A request nobody serves ends the call with the status the machine left standing,
;; which is "cannot do" until it decides on another. The call state and the event and channel tables the kernel
;; reads are stack buffers, so a render allocates nothing, locks nothing and reaches no library call of its own.
;; The tables are copies, which the kernel contract already requires it to treat as read-only, and the four
;; borrowed-view requests go to their leaves directly here: the verifier can't follow this stack buffer through
;; the combined adsp_s_auv3_serve leaf on AArch64, or two subslices of it into one callback in a loop.
(def adsp_auv3_render_ctx_c ((ad c-ptr) (ctx c-ptr) (base i64) (frames u32) (event_head c-ptr)
                             (suffix_overflow i32) (in_opt c-ptr) (output c-ptr)) -> i32
  (attrs (visibility default))
  (local-buf s (sizeof Auv3Render))
  (local-buf ins 256)
  (local-buf outs 256)
  (local-buf ev 24)
  ;; Two setup calls and a step leaf of its own keep every call from this large frame in argument registers,
  ;; so its stack-clash probe can't land in an outgoing stack area.
  (call-leaf auv3-begin-lists s event_head in_opt output)
  (call-leaf auv3-begin-state s base frames suffix_overflow)
  (while (= 0 0)
    (let ((act i64 (call-leaf auv3-step s ad ctx)))
      (cond
        ((= act 5) (call-leaf auv3-show-event s (field-at Auv3Render prefix s 0 (field-get Auv3Machine arg s 0))))
        ((= act 7) (let-mv ((a (ptr u64)) (_a (ptr u32))) (call-leaf auv3-view ad) (call-leaf auv3-collect s (ptr-load-u64 a (shr (offsetof Auv3Adapter desc) 3)))))
        ((= act 8) (call-leaf auv3-gather s ctx))
        ((= act 6)
         (let ((event i64 (field-get Auv3Render cursor s 0)))
           (call-leaf auv3-show-event s event)
           (if (!= event 0)
             (let-mv ((link (ptr u64)) (_l (ptr u32))) (call-leaf auv3-view event)
               (field-put! Auv3Render cursor s 0 (ptr-load-u64 link (shr (offsetof AuEventLink next) 3)))))))
        ((= act 1)
         (slice-memcpy! ev 0 s (offsetof Auv3Render ev) 24)
         (field-put! Auv3Machine result s 0
           (call-fn-ptr (field-get Auv3Vtable ring_push_n (ptr-cast ad (ptr Auv3Vtable)))
                        (field-get Auv3Context slab (ptr-cast ctx (ptr Auv3Context))) ev 1)))
        ((= act 2)
         (let-mv ((rc i64) (pos i64)) (call-leaf auv3-position ad ctx)
           (field-put! Auv3Machine result s 0 rc)
           (field-put! Auv3Machine pos s 0 pos)
           (field-put! Auv3Machine chunk_end s 0
             (plg-chunk-end base (bit-and (field-get Auv3Machine off s 0) 4294967295)
                            (bit-and (field-get Auv3Machine chunk s 0) 4294967295)))))
        ((= act 3)
        (let ((in_at i64 (field-get Auv3Machine process_in s 0)) (out_at i64 (field-get Auv3Machine process_out s 0))
              (chunk i64 (bit-and (field-get Auv3Machine chunk s 0) 4294967295))
              (slab i64 (field-get Auv3Context slab (ptr-cast ctx (ptr Auv3Context))))
              (process (c-fn ((slab u64) (ins (ptr u8) :borrowed) (outs (ptr u8) :borrowed) (frames u32)) -> i32)
                       (field-get Auv3Vtable process (ptr-cast ad (ptr Auv3Vtable)))))
          (slice-memcpy! ins 0 s (offsetof Auv3Render chunk_in) 256)
          (slice-memcpy! outs 0 s (offsetof Auv3Render chunk_out) 256)
          (cond
            ((= in_at 0)
             (if (= out_at 0)
               (field-put! Auv3Machine result s 0
                 (call-fn-ptr process slab 0 0 chunk))
               (progn
                 (field-put! Auv3Machine result s 0
                   (call-fn-ptr process slab 0 outs chunk)))))
            ((= out_at 0)
             (field-put! Auv3Machine result s 0
               (call-fn-ptr process slab ins 0 chunk)))
            (t
             (field-put! Auv3Machine result s 0
               (call-fn-ptr process slab ins outs chunk))))))
        ((= act 4) (call-leaf auv3-copies s))
        (t (break)))))
  (let ((rc i64 (field-get Auv3Machine rc s 0))) (return rc)))

;; Render one call whose caller holds the context's gate, with no truncated event list to scan.
(def adsp_auv3_render_c_locked ((ad c-ptr) (ctx c-ptr) (base i64) (frames u32) (event_head c-ptr)
                                (in_opt c-ptr) (output c-ptr)) -> i32
  (attrs (visibility default))
  (let ((rc i64 (call-leaf adsp_auv3_render_ctx_c ad ctx base frames event_head 0 in_opt output))) (return rc)))

;; Acquire the gate, render, and release it. A missing adapter or output list is a parameter error, and a context
;; that isn't ready, or one another callback holds, can't render now.
(def adsp_auv3_render_c ((ad c-ptr) (base i64) (frames u32) (event_head c-ptr) (in_opt c-ptr) (output c-ptr)) -> i32
  (attrs (visibility default))
  (if (or (= ad 0) (= output 0)) (return -50))
  (let ((ctx i64 (call-leaf auv3-enter ad)))
    (if (= ctx 0) (return -10863))
    (let ((rc i64 (call-leaf adsp_auv3_render_ctx_c ad ctx base frames event_head 0 in_opt output)))
      (call-leaf auv3-leave ctx)
      (return rc))))
