;;; Single-vCPU Ring-0 user boundary. No privilege grant or unchecked pointer operations.
;;; The object verifier binds static sizes and sections. boot_ud_emit checks the compiler's
;;; layout assertions against the independent register, leaf and hardware ABIs before linking.

;; Fixed-width blocks for the inline arrays of the wire records below.
(struct-layout Block16 (a u64) (b u64))
(struct-layout Block32 (a Block16) (b Block16))
(struct-layout Block64 (a Block32) (b Block32))
(struct-layout Block128 (a Block64) (b Block64))
(struct-layout Block256 (a Block128) (b Block128))
(struct-layout Block512 (a Block256) (b Block256))
(struct-layout Block1024 (a Block512) (b Block512))
(struct-layout Block2048 (a Block1024) (b Block1024))
(struct-layout Block4096 (a Block2048) (b Block2048))

;; GS:0 is always supervisor-selected. GS:8 receives the untrusted RSP.
(struct-layout UdEntry (kernel_sp u64) (user_sp u64))
;; Push order at os_syscall_entry, reversed. RCX and R11 hold RIP and flags.
(struct-layout UdRegs
  (rax u64) (rbx u64) (rdx u64) (rsi u64) (rdi u64) (rbp u64) (r8 u64) (r9 u64)
  (r10 u64) (r12 u64) (r13 u64) (r14 u64) (r15 u64) (rip u64) (flags u64) (rsp u64))
;; Per-process capability slots are addressed by ud_aln_authorize.
(struct-layout UdCap (handle u64) (parent u64) (generation u64) (rights u32) (target u32))
(struct-layout UdCaps
  (c0 UdCap) (c1 UdCap) (c2 UdCap) (c3 UdCap) (c4 UdCap) (c5 UdCap) (c6 UdCap) (c7 UdCap))
;; The dispatch pointer is also the GS entry pointer, never a user-supplied PID.
(struct-layout UdProcess
  (entry UdEntry) (regs UdRegs) (caps UdCaps) (generation u64) (next_handle u64)
  (message u64) (y u64) (moves u64) (state i64) (status i64) (full i64) (quiet_fault i64) (name c-ptr))
;; One mailbox per service, with a 32-byte key and a 256-byte value.
(struct-layout UdRequest
  (key_len u64) (value_len u64) (cursor u64) (result i64) (key Block32) (value Block256))
;; Command state and scratch spans passed to the ud5_* state machines.
(struct-layout UdCtx
  (out Block128) (out_tail Block32) (act Block64) (args Block256) (args_tail Block32)
  (req UdRequest) (rep UdRequest) (phase u64) (op u64) (v Block32) (v_tail Block16)
  (pcid u64) (cr4_prot u64) (dirty_traps u64) (dirty_flag_bits u64) (flag_leaks u64)
  (umip_vec u64) (pages_va u64) (ret_mode u64))

;; Hardware-defined packed TSS and interrupt gate. The IDT and TSS buffers start at 16-byte boundaries.
(struct-layout :packed UdTss
  (reserved0 u32) (rsp u64) (rsp1 u64) (rsp2 u64) (reserved1 u64)
  (ist u64) (ist2 u64) (ist3 u64) (ist4 u64) (ist5 u64) (ist6 u64) (ist7 u64)
  (reserved2 u64) (reserved3 u16) (iomap u16))
(struct-layout :packed UdGate
  (lo u16) (selector u16) (ist u8) (kind u8) (mid u16) (hi u32) (reserved u32))
(struct-layout UdControl
  (idt Block4096) (tss UdTss) (padding u64) (caps Block512) (objs Block128)
  (ring Block64) (ring_tail Block32) (ring_end Block16))
;; Ring-0 command and domain buffers shared with the guest emitter.
(struct-layout UdDomain (active u32) (frame u32) (name Block16) (name_tail u64))
(struct-layout UdState
  (blk_sectors u64) (boot_ram u64) (flags u64) (boot_memmap_entries u64) (active_count u64)
  (probe_slot u64) (probe_vector u64) (probe_running u64) (fs_status i64) (domains Block256) (bitmap u64))
(struct-layout UdCommand (act Block64) (req UdRequest) (out Block4096) (out_tail Block256) (st Block64))

;; Four 4-level roots. Keep these separate from the warm supervisor state and page aligned.
(static-buf ud_table 65536 :align 4096 :section ".bss.cold" :export)
(static-buf ud_proc 1920 :align 16 :export)
(static-buf ud_owners 64 :align 16 :export)

;; Reject stale, interior or out-of-array running pointers before deriving a PID.
(def ud_pid ((running i64) (base i64)) -> i64
  (let ((off i64 (- running base)))
    (if (or (u>= off (len ud_proc)) (!= (urem off (sizeof UdProcess)) 0)) (return -1))
    (return (udiv off (sizeof UdProcess)))))

;; Address the last page of one four-page root only after checking PID and user window.
(def- ud_pte ((pid i64) (va i64)) -> i64
  (let ((index i64 (shr (- va 0x40000000) 12)))
    (return (load-u64 ud_table (+ (+ (* pid 16384) 12288) (shl index 3))))))

;; Never dereference user VAs. Check the entire one-page span, P/U/required bits, physical
;; frame pool and owner before returning a supervisor alias. Zero denotes failure.
(def user_span ((pid i64) (va i64) (n i64) (required i64) (pages i64)) -> i64
  (if (u>= pid 4) (return 0))
  (if (or (u< va 0x40000000) (u>= va 0x40020000) (u> n (- 4096 (bit-and va 4095)))) (return 0))
  (let* ((pte i64 (call-leaf ud_pte pid va))
         (mask i64 (bit-or 5 required))
         (pa i64 (bit-and pte 0x000ffffffffff000))
         (delta i64 (- pa pages)))
    (if (or (!= (bit-and pte mask) mask) (u>= delta 262144)) (return 0))
    (if (!= (at ud_owners (shr delta 12)) (+ pid 1)) (return 0))
    (return (bit-or pa (bit-and va 4095)))))

;; SYSRET can fault in Ring 0. Require owned RX text and the byte below RSP in the owned writable stack.
(def valid_return ((pid i64) (rip i64) (rsp i64) (pages i64)) -> i64
  (if (or (u<= rsp 0x4001f000) (u> rsp 0x40020000)) (return 0))
  (if (= (call-leaf user_span pid rip 1 0 pages) 0) (return 0))
  (let ((pte i64 (call-leaf ud_pte pid rip)))
    (if (!= (bit-and pte 0x8000000000000002) 0) (return 0)))
  (return (if (!= (call-leaf user_span pid (- rsp 1) 1 2 pages) 0) 1 0)))

;; Record dirty-trap diagnostics before this call. Arithmetic flags only, with reserved bit 1 set.
;; Never let high bits of the untrusted opcode supply a dispatcher phase or suppress validation.
(def ud_syscall_meta ((regs (slice u8 mut)) (pid i64) (pages i64)) -> i64
  (let* ((flags i64 (field-get UdRegs flags regs 0))
         (rip i64 (field-get UdRegs rip regs 0))
         (rsp i64 (field-get UdRegs rsp regs 0))
         (op i64 (field-get UdRegs rax regs 0))
         (meta i64 (bit-or pid (shl (if (u> op 255) 255 op) 8))))
    (field-put! UdRegs flags regs 0 (bit-or (bit-and flags 0x8d5) 2))
    (if (= (call-leaf valid_return pid rip rsp pages) 0) (return (bit-or meta 0x1000000)))
    (return meta)))
