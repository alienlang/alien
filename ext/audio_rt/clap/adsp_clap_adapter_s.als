;;; CLAP callback policy. The C edge owns host/kernel calls, object lifetimes and audio copies.
;;; The caller supplies workspace, so no address of an Alien-S stack slot crosses an import.

(struct-layout ClapVoiceWork
  (batch (array u8 96))
  (push (array u8 48))
  (decoded (array u8 32))
  (times (array u8 1024))
  (queue (array u8 2048)))
(struct-layout ClapRender
  (context u64) (adapter u64) (inputs u64) (outputs u64) (events u64)
  (frames u32) (chunk_limit u32) (ring_capacity u32) (sample_rate u32)
  (param_count u32)
  (dirty u64))
(struct-layout ClapDescriptor
  (abi_version u32) (id u64) (name u64) (param_count u32) (params u64) (note_map u64) (state_version u32))
(struct-layout ClapEventHeader (size u32) (time u32) (space_id u16) (type u16) (flags u32))

;; The effect selector is shared with the C edge. Payload addresses stay in caller-owned views.
(extern-leaf adsp_clap_invoke ((io (slice u8 mut)) (op i64) (a i64) (b i64) (c i64)) -> i64)
(extern-leaf adsp_s_plg_clap_ev_decode ((event (slice u8)) (out (slice u8 mut))) -> i64)
(extern-leaf adsp_s_plg_midi_pitch ((hz f64) (rate i64) (dt i64)) -> f64)
(extern-leaf adsp_s_clap_find_param_slot ((pt (slice u8)) (id i64)) -> i64)
(extern-leaf adsp_s_clap_param_store_slot ((params (slice u8)) (pt (slice u8 mut)) (slot i64) (bits i64)) -> i64)
(extern-leaf adsp_s_clap_clamp_bits ((bits i64) (lo i64) (hi i64) (df i64)) -> i64)
(extern-leaf adsp_s_clap_fill_param_ev ((batch (slice u8 mut)) (index i64) (id i64) (time i64) (bits i64)) -> i64)
(extern-leaf adsp_s_clap_voice_step ((push (slice u8 mut)) (voices (slice u8 mut)) (count i64) (rc i64)) -> i64)
(extern-leaf adsp_s_clap_alloc_voice ((voices (slice u8)) (count i64)) -> i64)
(extern-leaf adsp_s_clap_midi_hz_bits ((key i64)) -> i64)
(extern-leaf adsp_s_clap_note_on_evs ((map (slice u8)) (batch (slice u8 mut)) (values (ptr u64)) (voice_time i64)) -> i64)
(extern-leaf adsp_s_clap_voice_commit_on ((voices (slice u8 mut)) (voice i64) (key_channel i64) (note i64)) -> i64)
(extern-leaf adsp_s_clap_match_note ((voices (slice u8)) (count i64) (key_channel i64) (note i64)) -> i64)
(extern-leaf adsp_s_clap_note_mask_evs ((map (slice u8)) (batch (slice u8 mut)) (meta (ptr u64 mut)) (time i64)) -> i64)
(extern-leaf adsp_s_clap_suffix_note_off ((voices (slice u8 mut)) (count i64) (key_channel i64) (note i64)) -> i64)
(extern-leaf adsp_s_clap_first_event ((time i64) (frames i64) (chunk i64)) -> i64)
(extern-leaf adsp_s_clap_chunk_due ((times (slice u8)) (queue (slice u8 mut)) (n i64) (chunk i64) (prev i64) (end i64)) -> i64)
(extern-leaf adsp_s_clap_suffix_plan ((count i64) (map (slice u8))) -> i64)
(extern-leaf adsp_s_clap_ev_action ((kind i64) (map (slice u8))) -> i64)
(extern-leaf adsp_s_clap_state_pack ((buf (slice u8 mut)) (params (slice u8)) (bits (slice u8))) -> i64)
(extern-leaf adsp_s_clap_state_hdr_ok ((magic i64) (version i64) (count i64) (expected i64)) -> i64)
(extern-leaf adsp_s_clap_state_apply ((payload (slice u8)) (params (slice u8)) (pt (slice u8 mut))) -> i64)
(extern-leaf adsp_s_clap_gate_id ((map (slice u8)) (voice i64)) -> i64)

;; Use the declared size of a non-null CLAP event; decoding checks format-specific extents.
(def- decode ((address i64) (fields (slice u8 mut))) -> i64
  (if (= address 0) (return 0))
  (let ((header (slice u8) (slice-from-addr address (sizeof ClapEventHeader))))
    (let ((event (slice u8) (slice-from-addr address (load-u32 header (offsetof ClapEventHeader size)))))
      (return (call-leaf adsp_s_plg_clap_ev_decode event fields)))))

;; Find a parameter and publish its clamped value. The owner of the update marks it dirty.
(def adsp_s_clap_store ((pt (slice u8 mut)) (params (slice u8)) (id i64) (bits i64)) -> i64
  (let ((slot i64 (call-leaf adsp_s_clap_find_param_slot pt id)))
    (if (u>= slot (udiv (len params) 40)) (return -1))
    (call-leaf adsp_s_clap_param_store_slot params pt slot bits)
    (return slot)))

;; Refuse invalid scalars before following the optional note-map pointer.
(def adsp_s_clap_desc_valid ((desc (slice u8))) -> i64
  (let ((abi i64 (field-get ClapDescriptor abi_version desc 0))
        (np i64 (field-get ClapDescriptor param_count desc 0))
        (params i64 (field-get ClapDescriptor params desc 0))
        (map i64 (field-get ClapDescriptor note_map desc 0)))
    (if (or (!= abi 1) (> np 64) (and (> np 0) (= params 0))) (return 0))
    (if (= map 0) (return 1))
    (let ((notes (slice u8) (slice-from-addr map 28)))
      (return (if (<= (load-u32 notes 0) 64) 1 0)))))

;; The descriptor count determines the legal slot range, including the empty table.
(def adsp_s_clap_param_value ((pt (slice u8)) (id i64) (count i64) (out (ptr f64 mut))) -> i64
  (let ((slot i64 (call-leaf adsp_s_clap_find_param_slot pt id)))
    (if (u>= slot count) (return 0))
    (ptr-put-f64! out 0 (bits->f64 (atomic-load-acq-u64 pt (* slot 8))))
    (return 1)))

;; Apply selected shadow parameters directly to a quiesced or admitted kernel.
(def adsp_s_clap_apply_shadow ((io (slice u8 mut)) (params (slice u8)) (pt (slice u8)) (mask i64)) -> void
  (let ((dirty i64 mask))
    (while (!= dirty 0)
      (let ((slot i64 (ctz dirty)))
        (if (>= (* slot 40) (len params)) (break))
        (call-leaf adsp_clap_invoke io 6 (load-u32 params (* slot 40)) (atomic-load-acq-u64 pt (* slot 8)) 0)
        (set! dirty (bit-and dirty (- dirty 1)))))))

;; Voice gates must be zero after activation or reset, even when a previous context had active notes.
(def adsp_s_clap_zero_gates ((io (slice u8 mut)) (map (slice u8))) -> void
  (let ((voice i64 0))
    (while (< voice 64)
      (let ((id i64 (call-leaf adsp_s_clap_gate_id map voice)))
        (if (< id 0) (break))
        (call-leaf adsp_clap_invoke io 6 id 0 0))
      (set! voice (+ voice 1)))))

;; One group at a time, using the previous push's result to settle retries on the next step.
(def- voices-push ((io (slice u8 mut)) (ws (slice u8 mut)) (voices (slice u8 mut))
                   (map (slice u8)) (meta (ptr u64 mut)) (mode i64) (todo i64) (bits i64) (time i64)) -> void
  (slice-sub push ws (offsetof ClapVoiceWork push) 48)
  (slice-sub batch ws (offsetof ClapVoiceWork batch) 96)
  (put-u64! push 0 mode)
  (put-u64! push 8 todo)
  (put-u64! push 16 0)
  (put-u64! push 24 0)
  (put-u64! push 32 0)
  (put-u64! push 40 (field-get ClapRender ring_capacity io 0))
  (let ((rc i64 0) (count i64 (load-u32 map 0)))
    (while (= 0 0)
      (let ((group i64 (call-leaf adsp_s_clap_voice_step push voices count rc)))
        (if (= group 0) (break))
        (ptr-put-u64! meta 0 group)
        (ptr-put-u64! meta 1 (if (= mode 1) 1 0))
        (ptr-put-u64! meta 2 bits)
        (let ((n i64 (call-leaf adsp_s_clap_note_mask_evs map batch meta time)))
          (set! rc (call-leaf adsp_clap_invoke io 3 (slice-addr batch) n 0)))))))

;; Note-on updates the voice only after the kernel admits the whole parameter batch.
(def- note-on ((io (slice u8 mut)) (ws (slice u8 mut)) (voices (slice u8 mut))
               (map (slice u8)) (meta (ptr u64 mut)) (time i64)) -> void
  (slice-sub batch ws (offsetof ClapVoiceWork batch) 96)
  (slice-sub fields ws (offsetof ClapVoiceWork decoded) 32)
  (let* ((voice i64 (call-leaf adsp_s_clap_alloc_voice voices (load-u32 map 0)))
         (hz f64 (bits->f64 (call-leaf adsp_s_clap_midi_hz_bits (load-u64 fields 24))))
         (pitch f64 (call-leaf adsp_s_plg_midi_pitch hz (field-get ClapRender sample_rate io 0)
                       (if (= (load-u32 map 24) 1) 1 0))))
    (ptr-put-u64! meta 0 (f64->bits pitch))
    (ptr-put-u64! meta 1 (load-u64 fields 16))
    (let ((n i64 (call-leaf adsp_s_clap_note_on_evs map batch meta (bit-or voice (shl time 32)))))
      (if (and (> n 0) (= (call-leaf adsp_clap_invoke io 3 (slice-addr batch) n 0) 0))
        (call-leaf adsp_s_clap_voice_commit_on voices voice (load-u64 fields 0) (load-u64 fields 8))))))

;; Decode one event into caller-owned workspace; dispatch only recognized events to the kernel.
(def- apply-event ((io (slice u8 mut)) (ws (slice u8 mut)) (voices (slice u8 mut)) (map (slice u8))
                   (meta (ptr u64 mut)) (params (slice u8)) (pt (slice u8 mut)) (address i64) (time i64)) -> void
  (slice-sub fields ws (offsetof ClapVoiceWork decoded) 32)
  (slice-sub batch ws (offsetof ClapVoiceWork batch) 96)
  (let ((kind i64 (call-leaf decode address fields)))
    (if (= kind 1)
      (let* ((id i64 (load-u64 fields 0))
             (slot i64 (call-leaf adsp_s_clap_find_param_slot pt id)))
        (if (u< slot (field-get ClapRender param_count io 0))
          (let ((bits i64 (call-leaf adsp_s_clap_param_store_slot params pt slot (load-u64 fields 16))))
            (call-leaf adsp_s_clap_fill_param_ev batch 0 id time bits)
            (call-leaf adsp_clap_invoke io 3 (slice-addr batch) 1 0)))
        (return)))
    (let ((action i64 (call-leaf adsp_s_clap_ev_action kind map)))
      (cond
        ((= action 2) (call-leaf note-on io ws voices map meta time))
        ((>= action 3)
         (let ((matched i64 (call-leaf adsp_s_clap_match_note voices (load-u32 map 0)
                             (load-u64 fields 0) (load-u64 fields 8))))
           (call-leaf voices-push io ws voices map meta (if (= action 4) 1 0)
             matched (load-u64 fields 16) time)))))))

;; Replay dirty parameters, preserving the refused slot and all remaining slots for the next block.
(def- push-dirty ((io (slice u8 mut)) (batch (slice u8 mut)) (params (slice u8)) (pt (slice u8))
                  (mask i64) (position i64)) -> void
  (let ((dirty i64 mask))
    (while (!= dirty 0)
      (let* ((slot i64 (ctz dirty)) (offset i64 (* slot 40)))
        (if (>= offset (len params)) (break))
        (let ((bits i64 (call-leaf adsp_s_clap_clamp_bits (atomic-load-acq-u64 pt (* slot 8))
                          (load-u64 params (+ offset 16)) (load-u64 params (+ offset 24))
                          (load-u64 params (+ offset 32)))))
          (call-leaf adsp_s_clap_fill_param_ev batch 0 (load-u32 params offset) position bits)
          (if (!= (call-leaf adsp_clap_invoke io 3 (slice-addr batch) 1 0) 0)
            (progn (call-leaf adsp_clap_invoke io 5 dirty 0 0) (break))))
        (set! dirty (bit-and dirty (- dirty 1)))))))

;; A missing event is distinct from a timestamp beyond the end of the block.
(def- timestamp ((address i64)) -> i64
  (if (= address 0) (return -1))
  (let ((header (slice u8) (slice-from-addr address (sizeof ClapEventHeader))))
    (return (field-get ClapEventHeader time header 0))))

;; Only note-off/choke events in the bounded suffix contribute to the pending mask.
(def- scan-suffix ((io (slice u8 mut)) (fields (slice u8 mut)) (map (slice u8))
                   (voices (slice u8 mut)) (count i64)) -> void
  (let* ((plan i64 (call-leaf adsp_s_clap_suffix_plan count map))
         (end i64 (bit-and plan 4294967295))
         (i i64 256))
    (while (< i end)
      (let ((address i64 (call-leaf adsp_clap_invoke io 2 i 0 0)))
        (if (!= address 0)
          (let ((header (slice u8) (slice-from-addr address (sizeof ClapEventHeader))))
            (let ((type i64 (field-get ClapEventHeader type header 0)))
              (if (and (or (= type 1) (= type 2)) (= (call-leaf decode address fields) 3))
                (call-leaf adsp_s_clap_suffix_note_off voices (load-u32 map 0)
                  (load-u64 fields 0) (load-u64 fields 8)))))))
      (set! i (+ i 1)))
    (if (!= (shr plan 32) 0)
      (call-leaf adsp_s_clap_suffix_note_off voices (load-u32 map 0) 4294967295 -1))))

;; Schedule a single host block in bounded chunks, preserving event order within each chunk.
(def adsp_s_clap_render ((io (slice u8 mut)) (ws (slice u8 mut)) (voices (slice u8 mut))
                        (map (slice u8)) (meta (ptr u64 mut)) (params (slice u8)) (pt (slice u8 mut))) -> i32
  (slice-sub batch ws (offsetof ClapVoiceWork batch) 96)
  (slice-sub fields ws (offsetof ClapVoiceWork decoded) 32)
  (slice-sub times ws (offsetof ClapVoiceWork times) 1024)
  (slice-sub queue ws (offsetof ClapVoiceWork queue) 2048)
  (let* ((frames i64 (field-get ClapRender frames io 0))
         (limit i64 (field-get ClapRender chunk_limit io 0))
         (count i64 (call-leaf adsp_clap_invoke io 1 0 0 0))
         (prefix i64 (if (> count 256) 256 count))
         (off i64 0) (due i64 -1))
    (while (< off frames)
      (let ((chunk i64 (if (> (- frames off) limit) limit (- frames off)))
            (pos i64 (call-leaf adsp_clap_invoke io 0 0 0 0)))
        (if (< pos 0) (return 0))
        (if (> (len map) 0)
          (let ((pending i64 (atomic-load-acq-u64 voices 8)))
            (if (!= pending 0) (call-leaf voices-push io ws voices map meta 2 pending 0 pos))))
        (if (= off 0)
          (progn
            (call-leaf push-dirty io batch params pt (field-get ClapRender dirty io 0) pos)
            (let ((i i64 0))
              (while (< i prefix)
                (let* ((address i64 (call-leaf adsp_clap_invoke io 2 i 0 0))
                       (when i64 (call-leaf adsp_s_clap_first_event (call-leaf timestamp address) frames chunk)))
                  (if (< chunk frames) (put-u32! times (* i 4) (bit-and when 4294967295)))
                  (if (= (shr when 32) 1)
                    (call-leaf apply-event io ws voices map meta params pt address (+ pos (bit-and when 4294967295)))))
                (set! i (+ i 1)))))
          (if (> prefix 0)
            (progn
              (let ((read-times (slice u8) (slice-from-addr (slice-addr times) (len times))))
                (set! due (call-leaf adsp_s_clap_chunk_due read-times queue prefix limit due (+ off chunk))))
              (let ((j i64 (bit-and due 65535)) (end i64 (bit-and (shr due 16) 65535)))
                (while (< j end)
                  (let* ((i i64 (bit-and (load-u64 queue (* j 8)) 255))
                         (address i64 (call-leaf adsp_clap_invoke io 2 i 0 0)))
                    (if (!= address 0)
                      (call-leaf apply-event io ws voices map meta params pt address (+ pos (- (load-u32 times (* i 4)) off)))))
                  (set! j (+ j 1)))))))
        (if (!= (call-leaf adsp_clap_invoke io 4 off chunk 0) 0) (return 0))
        (set! off (+ off chunk))))
    (call-leaf adsp_clap_invoke io 7 0 0 0)
    (call-leaf scan-suffix io fields map voices count)
    (return 1)))

;; Flush only parameter-value events and return a single aggregate dirty-mask publication.
(def adsp_s_clap_flush ((io (slice u8 mut)) (fields (slice u8 mut)) (params (slice u8))
                       (pt (slice u8 mut))) -> u64
  (let* ((count i64 (call-leaf adsp_clap_invoke io 1 0 0 0))
         (limit i64 (if (> count 256) 256 count))
         (i i64 0) (dirty u64 0))
    (while (< i limit)
      (let ((address i64 (call-leaf adsp_clap_invoke io 2 i 0 0)))
        (if (!= address 0)
          (let ((header (slice u8) (slice-from-addr address (sizeof ClapEventHeader))))
            (if (and (= (field-get ClapEventHeader type header 0) 5)
                     (= (call-leaf decode address fields) 1))
              (let ((slot i64 (call-leaf adsp_s_clap_store pt params (load-u64 fields 0) (load-u64 fields 16))))
                (if (>= slot 0) (set! dirty (bit-or dirty (shl 1 slot)))))))))
      (set! i (+ i 1)))
    (return dirty)))

;; A stream may transfer a positive short count. A zero or overlarge transfer fails the exchange.
(def- transfer ((io (slice u8 mut)) (buffer (slice u8 mut)) (size i64) (op i64)) -> i64
  (let ((offset i64 0))
    (while (< offset size)
      (let ((n i64 (call-leaf adsp_clap_invoke io op (+ (slice-addr buffer) offset) (- size offset) 0)))
        (if (or (<= n 0) (> n (- size offset))) (return 0))
        (set! offset (+ offset n))))
    (return 1)))

;; Pack the established CLAP state envelope and send it through the host stream.
(def adsp_s_clap_save ((io (slice u8 mut)) (buffer (slice u8 mut)) (params (slice u8))
                      (pt (slice u8)) (version i64) (count i64)) -> i64
  (put-u32! buffer 4 version)
  (put-u32! buffer 8 count)
  (let ((n i64 (call-leaf adsp_s_clap_state_pack buffer params pt)))
    (return (if (> n 0) (call-leaf transfer io buffer n 8) 0))))

;; Check the header and complete input before publishing any state change.
(def adsp_s_clap_load ((io (slice u8 mut)) (buffer (slice u8 mut)) (params (slice u8))
                      (pt (slice u8 mut)) (version i64)) -> i64
  (if (= (call-leaf transfer io buffer 12 9) 0) (return 0))
  (let ((count i64 (load-u32 buffer 8)))
    (if (= (call-leaf adsp_s_clap_state_hdr_ok (load-u32 buffer 0) (load-u32 buffer 4) count version) 0)
      (return 0))
    (let ((size i64 (* count 12)))
      (if (= (call-leaf transfer io buffer size 9) 0) (return 0))
      (slice-sub payload buffer 0 size)
      (let ((dirty i64 (call-leaf adsp_s_clap_state_apply payload params pt)))
        (if (!= dirty 0) (call-leaf adsp_clap_invoke io 5 dirty 0 0)))))
  (return 1))
