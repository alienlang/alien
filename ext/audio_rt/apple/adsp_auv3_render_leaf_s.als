;;; Render call state, checked ABI views, byte transfers and control-thread lifecycle state for the AUv3 callback bridge.
;;; Every layout mirrors a C struct or a record of adsp_plugin_leaf_s.aln, and adsp_auv3_render_c.c asserts each
;;; mirrored offset and size. C calls the kernel and the render machine, and hands every other request to these leaves.

;; Mirror the native AudioBufferList view. The buffers address is passed back to C for borrowing.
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

;; View the C object behind an address that a checked struct field holds.
(def- auv3-view ((addr i64)) -> (values (ptr u64) (ptr u32)) (return (values addr addr)))

;; Cache the bounded event prefix and return its size and the head of the remaining suffix.
(def- auv3-event-prefix ((prefix (slice u8 mut)) (head c-ptr)) -> (values i64 i64)
  (let ((event i64 head) (count i64 0) (off i64 0))
    (if (or (slice-null? prefix) (< (len prefix) 8)) (return (values 0 head)))
    (while (and (!= event 0) (<= off (- (len prefix) 8)))
      (put-u64! prefix off event)
      (let-mv ((link (ptr u64)) (_ (ptr u32))) (call-leaf auv3-view event)
        (set! event (ptr-load-u64 link (shr (offsetof AuEventLink next) 3))))
      (set! count (+ count 1))
      (set! off (+ off 8)))
    (return (values count event))))

;; Mirror AuRender, the scalar state of the render machine. It names here what C or these leaves exchange with it.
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

;; Set up one render call. The views stay empty until the machine asks for them, and the status is "cannot do"
;; (-10863) until the machine decides on another.
(def adsp_s_auv3_begin ((s (slice u8 mut)) (base i64) (frames u32) (suffix_overflow i32)
                        (events c-ptr) (in_list c-ptr) (out_list c-ptr)) -> void
  (field-put! Auv3Machine phase s 0 0)
  (field-put! Auv3Machine rc s 0 -10863)
  (field-put! Auv3Machine base s 0 base)
  (field-put! Auv3Machine frames s 0 frames)
  (field-put! Auv3Machine suffix_overflow s 0 suffix_overflow)
  (field-put! Auv3Machine in_present s 0 (if (= in_list 0) 0 1))
  (field-put! Auv3Machine out_present s 0 (if (= out_list 0) 0 1))
  (field-put! Auv3Machine process_in s 0 (+ (slice-addr s) (offsetof Auv3Render chunk_in)))
  (field-put! Auv3Machine process_out s 0 (+ (slice-addr s) (offsetof Auv3Render chunk_out)))
  (field-put! Auv3Render in_list s 0 in_list)
  (field-put! Auv3Render out_list s 0 out_list)
  (field-put! Auv3Render cursor s 0 events)
  (slice-memset! s (offsetof Auv3Render event) 0 (- (offsetof Auv3Render prefix) (offsetof Auv3Render event))))

;; Show the machine one event, or none for address 0.
(def- auv3-show-event ((s (slice u8 mut)) (event i64)) -> void
  (field-put! Auv3Render event s 0 event)
  (field-put! Auv3Render event_n s 0 (if (= event 0) 0 (sizeof AuEventLink))))

;; Keep the bounded event prefix, leave the cursor at the first event past it, and borrow the descriptor's arrays.
(def- auv3-collect ((s (slice u8 mut)) (desc i64)) -> void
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
(def- auv3-gather ((s (slice u8 mut)) (ctx i64)) -> void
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
(def adsp_s_auv3_serve ((s (slice u8 mut)) (ad c-ptr) (ctx c-ptr) (act i64)) -> i32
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

;; Borrow an adapter's parameter array for the off-thread accessors. Without an adapter or a descriptor it is empty.
(def adsp_s_auv3_params ((ad c-ptr)) -> (c-struct Auv3Params (base u64) (bytes i64) (count i64))
  (if (= ad 0) (return 0 0 0))
  (let-mv ((a (ptr u64)) (_a (ptr u32))) (call-leaf auv3-view ad)
    (let-mv ((params i64) (count i64)) (call-leaf auv3-param-view (ptr-load-u64 a (shr (offsetof Auv3Adapter desc) 3)))
      (return params (call-leaf auv3-param-bytes params count) count))))

;; Clear four vectors per iteration, then clear the remaining bytes.
(def- auv3-zero ((dst (slice u8 mut))) -> i64
  (let ((i i64 0) (n i64 (len dst)) (zero v128 (v128-splat-u8 0)))
    (while (<= i (- n 64))
      (slice-sub block dst i 64)
      (put-v128-u8! block 0 zero)
      (put-v128-u8! block 16 zero)
      (put-v128-u8! block 32 zero)
      (put-v128-u8! block 48 zero)
      (set! i (+ i 64)))
    (if (< i n) (slice-memset! dst i 0 (- n i)))
    (return 0)))

;; Match the span lengths once. The signed and unsigned loop limits prove both bounds
;; for each fixed 256-byte block, so the vector operations need no per-access checks.
(def- auv3-copy-disjoint ((dst (slice u8 mut)) (src (slice u8))) -> i64
  (let ((i i64 0) (n i64 (len dst)))
    (slice-sub in src 0 n)
    (if (>= (len dst) 256)
      (while (and (<= i (- (len dst) 256)) (u<= i (- (len dst) 256)))
        (slice-sub block-out dst i 256)
        (slice-sub block-in in i 256)
        (put-v128-u8! block-out 0 (load-v128-u8 block-in 0))
        (put-v128-u8! block-out 16 (load-v128-u8 block-in 16))
        (put-v128-u8! block-out 32 (load-v128-u8 block-in 32))
        (put-v128-u8! block-out 48 (load-v128-u8 block-in 48))
        (put-v128-u8! block-out 64 (load-v128-u8 block-in 64))
        (put-v128-u8! block-out 80 (load-v128-u8 block-in 80))
        (put-v128-u8! block-out 96 (load-v128-u8 block-in 96))
        (put-v128-u8! block-out 112 (load-v128-u8 block-in 112))
        (put-v128-u8! block-out 128 (load-v128-u8 block-in 128))
        (put-v128-u8! block-out 144 (load-v128-u8 block-in 144))
        (put-v128-u8! block-out 160 (load-v128-u8 block-in 160))
        (put-v128-u8! block-out 176 (load-v128-u8 block-in 176))
        (put-v128-u8! block-out 192 (load-v128-u8 block-in 192))
        (put-v128-u8! block-out 208 (load-v128-u8 block-in 208))
        (put-v128-u8! block-out 224 (load-v128-u8 block-in 224))
        (put-v128-u8! block-out 240 (load-v128-u8 block-in 240))
        (set! i (+ i 256))))
    (if (< i n) (slice-memcpy! dst i in i (- n i)))
    (return 0)))

;; Execute one routed transfer. Reject negative lengths before touching either span.
(def adsp_s_auv3_copy ((dst (slice u8 mut)) (src (slice u8)) (kind i64)) -> i32
  (if (or (< (len dst) 0) (< (len src) 0)) (return -1))
  (if (= kind 1) (return (call-leaf auv3-zero dst)))
  (if (= kind 2) (return (call-leaf auv3-copy-disjoint dst src)))
  (slice-memmove! dst 0 src 0 (len dst))
  (return 0))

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
