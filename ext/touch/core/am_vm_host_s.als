;;; The bytecode half of the runtime: the checks and buffers around am_vm_leaf_s.als, and
;;; the dispatch that can reach them. Only a build with a VM joins this file, so an AOT-only
;;; object has no am_vm_ or am_bc_ symbol to strip. The interpreter leaf checks section
;;; bounds and instructions; this file checks the digest, the schema and UTF-8.

(extern-c c-vm-load ((b @SIZE_T@) (n i64) (caps i64) (host-caps i64) (seen @SIZE_T@) (sn i64)) -> i64
          "am_vm_s_load")
(extern-c c-vm-fill ((p @SIZE_T@) (pn i64) (s @SIZE_T@) (sn i64) (out @SIZE_T@) (n i64)) -> i64 "am_vm_s_fill")
(extern-c c-vm-run ((b @SIZE_T@) (n i64) (nf i64) (c @SIZE_T@) (cn i64) (r @SIZE_T@) (rn i64)
                    (s @SIZE_T@) (sn i64) (w @SIZE_T@) (wn i64)) -> i64 "am_vm_s_run")
(extern-c c-literals ((arena @SIZE_T@) (entries @SIZE_T@) (n i64) (strs @SIZE_T@)) -> i32 "am_rt_s_literals")
(extern-c c-data ((ctx @SIZE_T@) (w i64) (regs @SIZE_T@) (err (ptr u32 mut))) -> i32 "am_rt_s_data")
(extern-c c-enter-fn ((ctx @SIZE_T@)) -> i32 "am_rt_enter_fn")
(extern-c c-sha256 ((msg @SIZE_T@) (n i64) (prefix @SIZE_T@) (pn i64) (out (ptr u8 mut)) (on i64)
                    (work (ptr u8 mut)) (wn i64) (tail (ptr u8 mut)) (tn i64)) -> i64 "am_codec_s_sha256")
(extern-c c-digest ((msg i64) (n i64) (prefix i64) (out i64) (out-len i64) (wipe i64)) -> i64 "am_codec_s_digest")
(extern-c c-utf8 ((s @SIZE_T@) (n i64)) -> i64 "am_codec_s_utf8")

;; SHA-256 of a span into 32 bytes. The hash refuses a missing or impossible range and
;; writes nothing, so any code but 0 divides by 0, which traps, as am_sha256 does.
(def- sha ((msg i64) (n i64) (out (ptr u8 mut) :borrowed)) -> i64
  (local-buf work 288)
  (local-buf tail 64)
  (return (call-leaf sha-with out work tail msg n)))
(def- sha-with ((out (ptr u8 mut) :borrowed) (work (slice u8 mut)) (tail (slice u8 mut)) (msg i64) (n i64)) -> i64
  (let ((rc i64 (c-sha256 (bit-and msg @AM_RT_ADDR_MASK@) n 0 0 out 32 work 288 tail 64)))
    (return (if (= rc 0) 0 (udiv 1 0)))))

;; 1 if two digests match, read in full either way.
(def- same-digest ((a (ptr u8) :borrowed) (b-addr i64)) -> i64
  (let ((b i64 b-addr) (i i64 0) (diff i64 0))
    (while (< i 32)
      (set! diff (bit-or diff (bit-xor (call-leaf get8-b a i) (call-leaf get8 b i))))
      (set! i (+ i 1)))
    (return (if (= diff 0) 1 0))))

;; Point a view at the sections of a module whose bounds the leaf has checked. fns is the
;; offset of the function table. A constant is 12 wire bytes, a string entry 8 and a
;; function 12, and a counted section carries its size in the four bytes before it.
(def- bc-view ((out i64) (buf-addr i64) (fns i64)) -> void
  (let ((buf i64 buf-addr))
  (let ((i i64 0))
    (while (< i (sizeof AmBcHeader)) (call-leaf put8 out i (call-leaf get8 buf i)) (set! i (+ i 1))))
  (let* ((consts i64 (call-leaf get32 out (+ (offsetof AmBcView hdr) (offsetof AmBcHeader const_count))))
         (strs i64 (call-leaf get32 out (+ (offsetof AmBcView hdr) (offsetof AmBcHeader str_count))))
         (count i64 (call-leaf get16 out (+ (offsetof AmBcView hdr) (offsetof AmBcHeader fn_count))))
         (words i64 (call-leaf get32 out (+ (offsetof AmBcView hdr) (offsetof AmBcHeader code_words))))
         (base i64 buf)
         (entries i64 (+ 48 (+ (* 12 consts) 4))) (bytes i64 (+ entries (* 8 strs)))
         (code i64 (+ fns (* 12 count))) (desc i64 (+ code (+ (* 4 words) 4))))
    (call-leaf putw out (offsetof AmBcView consts) (+ base 48))
    (call-leaf putw out (offsetof AmBcView str_entries) (+ base entries))
    (call-leaf putw out (offsetof AmBcView str_bytes) (+ base bytes))
    (call-leaf put32 out (offsetof AmBcView str_pool_bytes) (call-leaf get32 buf (- entries 4)))
    (call-leaf putw out (offsetof AmBcView fn_table) (+ base fns))
    (call-leaf putw out (offsetof AmBcView code) (+ base code))
    (call-leaf putw out (offsetof AmBcView desc) (+ base desc))
    (call-leaf put32 out (offsetof AmBcView desc_len) (call-leaf get32 buf (- desc 4)))
    (return))))

;; Verify a module for one profile, with the scratch the caller bounds, and point a view
;; at it. The digest comes first, then the leaf's sections, then every string's UTF-8 and
;; the schema with its hash.
(def- verify-in ((digest (ptr u8 mut) :borrowed) (out i64) (profile i64) (buf i64) (n i64) (mask i64) (scratch i64) (scratch-n i64)) -> i64
  (if (u> profile 2) (return -1))
  (if (or (= buf 0) (= scratch 0) (u< n 80) (u> n 4194304)) (return -22))
  (call-leaf sha buf (- n 32) digest)
  (if (= (call-leaf same-digest digest (+ buf (- n 32))) 0) (return -22))
  (return (call-leaf verify-rest out profile buf n mask scratch scratch-n)))
(def- verify-rest ((out i64) (profile i64) (buf i64) (n i64) (mask i64) (scratch i64) (scratch-n i64)) -> i64
  (let ((fns i64 (c-vm-load (bit-and buf @AM_RT_ADDR_MASK@) n (call-leaf caps profile) mask (bit-and scratch @AM_RT_ADDR_MASK@) scratch-n)))
    (if (< fns 0) (return fns))
    (call-leaf bc-view out buf fns)
    (let* ((entries i64 (call-leaf getw out (offsetof AmBcView str_entries)))
           (bytes i64 (call-leaf getw out (offsetof AmBcView str_bytes))) (off i64 0)
           (total i64 (- bytes entries)))
      (while (< off total)
        (if (= (c-utf8 (bit-and (+ bytes (call-leaf get32 entries off)) @AM_RT_ADDR_MASK@) (call-leaf get32 entries (+ off 4))) 0)
          (return -22))
        (set! off (+ off 8)))
      (return (if (and (= (c-schema-check (bit-and (call-leaf getw out (offsetof AmBcView desc)) @AM_RT_ADDR_MASK@) (bit-and (call-leaf get32 out (offsetof AmBcView desc_len)) 4294967295)) 0)
                       (= (c-schema-hash (bit-and (call-leaf getw out (offsetof AmBcView desc)) @AM_RT_ADDR_MASK@) (bit-and (call-leaf get32 out (offsetof AmBcView desc_len)) 4294967295))
                          (call-leaf get64 out (+ (offsetof AmBcView hdr) (offsetof AmBcHeader schema_hash)))))
                0 -22)))))
(def- verify ((out i64) (profile i64) (buf i64) (n i64) (mask i64) (scratch i64) (scratch-n i64)) -> i64
  (alloca-fixed digest (array u8 32) (return (call-leaf verify-in digest out profile buf n mask scratch scratch-n))))


;; Verify a module for a caller outside the loader. No view to fill is AM_ERR_VERIFY.
(def am_bc_verify_sized_profile ((profile u32) (buf (ptr u8)) (n usize) (mask u32) (scratch (ptr u8 mut))
                                 (scratch-n usize) (out (ptr u8 mut))) -> i32
  (return (if (ptr-null? out) (if (u> profile 2) -1 -22)
            (call-leaf verify (ptr-addr out) profile (ptr-addr buf) n mask (ptr-addr scratch) scratch-n))))

;; The same check with the full scratch, for the legacy profile, or both.
(def am_bc_verify_profile ((profile u32) (buf (ptr u8)) (n usize) (mask u32) (scratch (ptr u8 mut))
                           (out (ptr u8 mut))) -> i32
  (return (call-leaf am_bc_verify_sized_profile profile buf n mask scratch 262144 out)))
(def am_bc_verify_sized ((buf (ptr u8)) (n usize) (mask u32) (scratch (ptr u8 mut)) (scratch-n usize)
                         (out (ptr u8 mut))) -> i32
  (return (call-leaf am_bc_verify_sized_profile 0 buf n mask scratch scratch-n out)))
(def am_bc_verify ((buf (ptr u8)) (n usize) (mask u32) (scratch (ptr u8 mut)) (out (ptr u8 mut))) -> i32
  (return (call-leaf am_bc_verify_profile 0 buf n mask scratch out)))

;; The loader's digest lives in the slab and comes from the codec's own digest, which
;; carries its workspace; a refusal traps, as sha does.
(def- load-verify ((digest i64) (out i64) (profile i64) (buf i64) (n i64) (mask i64) (scratch i64) (scratch-n i64)) -> i64
  (if (u> profile 2) (return -1))
  (if (or (= buf 0) (= scratch 0) (u< n 80) (u> n 4194304)) (return -22))
  (if (= (c-digest buf (- n 32) 0 digest 32 0) -1) (return (udiv 1 0)))
  (if (= (call-leaf same-digest (call-leaf ptr-of digest) (+ buf (- n 32))) 0) (return -22))
  (return (call-leaf verify-rest out profile buf n mask scratch scratch-n)))

;; Copy, verify and materialize a module into a slot. The code that was here is gone once
;; its bytes and strings are overwritten, so the slot unloads before the copy.
(def- load-in ((app i64) (slot-addr i64) (buf (ptr u8)) (n i64) (v i64)) -> i64
  (let ((slot i64 slot-addr) (cfg i64 (+ app (offsetof AmApp cfg))))
    (if (or (= (call-leaf getw slot (offsetof AmCodeSlot bc)) 0)
            (= (call-leaf getw slot (offsetof AmCodeSlot consts)) 0)
            (= (call-leaf getw slot (offsetof AmCodeSlot strs)) 0)
            (= (call-leaf getw app (offsetof AmApp verify_scratch)) 0))
      (return -23))
    (if (or (ptr-null? buf) (u< n 80)
            (u> n (call-leaf get32 cfg (offsetof AmSlabConfig bc_max_bytes))))
      (return -22))
    (call-leaf put8 slot (offsetof AmCodeSlot loaded) 0)
    (call-leaf put8 slot (offsetof AmCodeSlot is_aot) 0)
    (call-leaf putw slot (offsetof AmCodeSlot aot) 0)
    (call-leaf copy-at (call-leaf getw slot (offsetof AmCodeSlot bc)) (ptr-addr buf) n)
    (let ((rc i64 (call-leaf load-verify (+ v 112) v (call-leaf c8 app (- (offsetof AmApp profile) (offsetof AmApp code_active)))
                               (call-leaf getw slot (offsetof AmCodeSlot bc)) n
                               (call-leaf get32 app (offsetof AmApp host_policy_mask))
                               (call-leaf getw app (offsetof AmApp verify_scratch))
                               (call-leaf get32 cfg (offsetof AmSlabConfig bc_verify_scratch_bytes)))))
      (if (!= rc 0) (return rc))
      (return (call-leaf materialize app slot-addr v n)))))
(def- load-slot ((app i64) (slot-addr i64) (buf (ptr u8)) (n i64)) -> i64
  (call-leaf clear (call-leaf work-buf app) 112) (return (call-leaf load-in app slot-addr buf n (call-leaf work-buf app))))

;; Materialize a verified view: its strings in the code arena, its constants as values,
;; then the header and the sections the interpreter reads.
(def- materialize ((app i64) (slot-addr i64) (v i64) (n i64)) -> i64
  (let* ((slot i64 slot-addr) (cfg i64 (+ app (offsetof AmApp cfg)))
         (consts i64 (call-leaf get32 v (+ (offsetof AmBcView hdr) (offsetof AmBcHeader const_count))))
         (strs i64 (call-leaf get32 v (+ (offsetof AmBcView hdr) (offsetof AmBcHeader str_count)))))
    (if (or (> consts (call-leaf get32 cfg (offsetof AmSlabConfig bc_max_consts)))
            (> strs (call-leaf get32 cfg (offsetof AmSlabConfig bc_max_strs))))
      (return -22))
    (call-leaf areset (+ slot (offsetof AmCodeSlot str_arena)))
    (let ((rc i64 (c-literals (bit-and (+ slot (offsetof AmCodeSlot str_arena)) @AM_RT_ADDR_MASK@) (bit-and (call-leaf getw v (offsetof AmBcView str_entries)) @AM_RT_ADDR_MASK@) strs (bit-and (call-leaf getw slot (offsetof AmCodeSlot strs)) @AM_RT_ADDR_MASK@))))
      (if (!= rc 0) (return rc))
      (c-vm-fill (bit-and (call-leaf getw v (offsetof AmBcView consts)) @AM_RT_ADDR_MASK@) (* consts 12) (bit-and (call-leaf getw slot (offsetof AmCodeSlot strs)) @AM_RT_ADDR_MASK@) (* strs 8) (bit-and (call-leaf getw slot (offsetof AmCodeSlot consts)) @AM_RT_ADDR_MASK@) (* consts 8))
      (call-leaf copy-at (+ slot (offsetof AmCodeSlot hdr)) v (sizeof AmBcHeader))
      (call-leaf putw slot (offsetof AmCodeSlot fn_table) (call-leaf getw v (offsetof AmBcView fn_table)))
      (call-leaf putw slot (offsetof AmCodeSlot code) (call-leaf getw v (offsetof AmBcView code)))
      (call-leaf putw slot (offsetof AmCodeSlot desc) (call-leaf getw v (offsetof AmBcView desc)))
      (call-leaf put32 slot (offsetof AmCodeSlot desc_len) (call-leaf get32 v (offsetof AmBcView desc_len)))
      (call-leaf put32 slot (offsetof AmCodeSlot cap_mask) (call-leaf get32 v (+ (offsetof AmBcView hdr) (offsetof AmBcHeader cap_mask))))
      (call-leaf put64 slot (offsetof AmCodeSlot schema_hash)
                 (call-leaf get64 v (+ (offsetof AmBcView hdr) (offsetof AmBcHeader schema_hash))))
      (call-leaf put32 slot (offsetof AmCodeSlot bc_len) n)
      (call-leaf put8 slot (offsetof AmCodeSlot loaded) 1)
      (return 0))))

;; Load a module into a slot, for the reload and the hosts.
(def am_vm_load_slot ((app (ptr u8 mut)) (slot (ptr u8 mut)) (buf (ptr u8)) (n usize)) -> i32
  (return (call-leaf load-slot (ptr-addr app) (ptr-addr slot) buf n)))

;; What the runtime's loader reaches, which the stub denies instead.
(def- rt-vm-load ((app i64) (slot i64) (buf (ptr u8)) (n i64)) -> i64
  (return (call-leaf load-slot app slot buf n)))

(def- vm-data ((app i64) (ctx i64) (w i64) (regs i64)) -> i64
  (let ((err u32 0))
    (return (c-data (bit-and ctx @AM_RT_ADDR_MASK@) w (bit-and regs @AM_RT_ADDR_MASK@) (slot-addr err)))))

;; Invoke one function with its exact arity under the context's metering. The leaf runs
;; instructions on scalars and answers a positive word for one on heap values, which
;; am_rt_leaf_s.als runs in the frame st[1] names.
(def- invoke ((app i64) (outv i64) (args i64) (slot-addr i64) (ctx-addr i64) (fn i64) (argc i64)) -> (values i64 i64)
  ;; A slot without bytecode may have no function table, and an offset from a null one is
  ;; not an address.
  (let ((slot i64 slot-addr) (ctx i64 ctx-addr))
  (if (or (= (call-leaf get8 slot (offsetof AmCodeSlot loaded)) 0)
          (!= (call-leaf get8 slot-addr (offsetof AmCodeSlot is_aot)) 0)
          (>= fn (call-leaf get16 slot (+ (offsetof AmCodeSlot hdr) (offsetof AmBcHeader fn_count)))))
    (return (values -1 outv)))
  (let* ((body i64 (call-leaf getw slot (offsetof AmCodeSlot fn_table)))
         (f i64 (* 12 fn)) (rc i64 0))
    (if (!= argc (call-leaf get16 body (+ f 8))) (return (values -1 outv)))
    (set! rc (c-enter-fn (bit-and ctx @AM_RT_ADDR_MASK@)))
    (if (!= rc 0) (return (values rc outv)))
    (let* ((regs i64 (call-leaf getw app (offsetof AmApp vm_regs)))
           (st i64 (+ app (offsetof AmApp vm_state)))
           (w i64 (call-leaf get16 body (+ f 10))) (i i64 0)
           (nf i64 (call-leaf get16 slot (+ (offsetof AmCodeSlot hdr) (offsetof AmBcHeader fn_count))))
           (total i64 (+ (* nf 12) (* (call-leaf get32 slot (+ (offsetof AmCodeSlot hdr)
                                                               (offsetof AmBcHeader code_words))) 4))))
      ;; Frame 0, then fuel, the program counter, the end of the saved frames, and bytes of
      ;; locals with the next saved frame. The depth is at most 256 calls of 64 locals.
      (while (< i w)
        (call-leaf put64 regs (* i 8) (if (< i argc) (call-leaf get64 args (* i 8)) 1))
        (set! i (+ i 1)))
      (call-leaf copy64 st 0 ctx (offsetof AmExecCtx fuel))
      (call-leaf put64 st 8 (call-leaf get32 body f))
      (call-leaf put64 st 16 (+ 32 (* 16 (- 256 (call-leaf get32 ctx (offsetof AmExecCtx depth))))))
      (call-leaf put64 st 24 (bit-or (* w 8) (shl 32 32)))
      (set! rc 1)
      (while (> rc 0)
  (set! rc (c-vm-run (bit-and body @AM_RT_ADDR_MASK@) total nf (bit-and (call-leaf getw slot (offsetof AmCodeSlot consts)) @AM_RT_ADDR_MASK@) (* (call-leaf get32 slot (+ (offsetof AmCodeSlot hdr)
                                                     (offsetof AmBcHeader const_count))) 8) (bit-and regs @AM_RT_ADDR_MASK@) 131584 (bit-and st @AM_RT_ADDR_MASK@) (* 514 8) (bit-and (+ ctx (offsetof AmExecCtx work)) @AM_RT_ADDR_MASK@) 8))
        (if (> rc 0) (progn (set! rc (call-leaf vm-data app ctx rc (+ regs (* (shr (call-leaf get64 st 8) 35) 8))))
                            (if (= rc 0) (set! rc 1)))))
      (call-leaf copy64 ctx (offsetof AmExecCtx fuel) st 0)
      (call-leaf put32 ctx (offsetof AmExecCtx depth) (- (call-leaf get32 ctx (offsetof AmExecCtx depth)) 1))
      (return (values (call-leaf fail ctx rc) (if (= rc 0) (call-leaf get64 regs 0) outv)))))))

;; Invoke one function for a caller outside the dispatch. A C uint16_t keeps only its low
;; half, so the index is masked here.
(def am_vm_invoke ((app (ptr u8 mut)) (slot (ptr u8 mut)) (ctx (ptr u8 mut)) (fn u32) (args (ptr u8)) (argc u32)
                   (out (ptr u64 mut))) -> i32
  (let-mv ((rc i64) (v i64)) (call-leaf invoke (ptr-addr app) (call-leaf out-get out) (ptr-addr args) (ptr-addr slot) (ptr-addr ctx) (bit-and fn 65535) argc)
    (call-leaf out out v) (return rc)))

;; Run one operation through the AOT table or the bytecode. The entries of the header are
;; in operation order, and their arities are 0, 2, 1, 2 and 3, a nibble each from the low
;; end. Bytecode with no such entry answers -1000, which the dispatch refuses outright.
;; The arguments go straight into the registers invoke copies them to, so no buffer holds them first.
(def- vm-call ((app i64) (outv i64) (slot-addr i64) (op i64) (a i64) (b i64) (c i64) (entry i64)) -> (values i64 i64)
  (let ((args i64 (call-leaf getw app (offsetof AmApp vm_regs))))
      (call-leaf put64 args 0 a)
      (call-leaf put64 args 8 (if (= op 4) (shl b 3) b))
      (call-leaf put64 args 16 (shl c 3))
      (let-mv ((x i64) (y i64)) (call-leaf invoke app outv args slot-addr (call-leaf ctx-of app) entry
                           (bit-and (shr 0x32120 (* 4 op)) 15)) (return (values x y)))))
(def- engine-run ((app i64) (outv i64) (slot-addr i64) (op i64) (a i64) (b i64) (c i64)) -> (values i64 i64)
  (if (!= (call-leaf get8 slot-addr (offsetof AmCodeSlot is_aot)) 0)
    (let-mv ((x i64) (y i64)) (call-leaf vtable app outv slot-addr op a b c) (return (values x y))))
  (let ((entry i64 (call-leaf get16 slot-addr (+ (offsetof AmCodeSlot hdr) (+ (offsetof AmBcHeader entry_init) (* op 2))))))
    (if (= entry 65535) (return (values -1000 outv)))
    (let-mv ((x i64) (y i64)) (call-leaf vm-call app outv slot-addr op a b c entry) (return (values x y)))))
