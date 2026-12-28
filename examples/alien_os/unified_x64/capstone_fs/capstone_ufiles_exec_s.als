;;; examples/alien_os/unified_x64/capstone_fs/capstone_ufiles_exec_s.als -- Typed Alien-S effect runners of the ring-3
;;; AlienFS service (dom_id = 3). Each ufx_*_run leaf calls one storage FSM (ufs_{st,mt,pub,v21_pub,v21_ops,rpc_handle}_step)
;;; until it finishes, and performs the action that every step asks for directly on typed slices.
;;;
;;; What a runner guarantees:
;;;   - Every offset and length of an action is checked against the slice that owns the bytes, and a null slice is
;;;     refused even for an empty range. Pointers in a pubop, a CID list or a new-blob record must point into the
;;;     buffer that owns them. Only operands that the action uses are checked, because an FSM leaves old words in the rest.
;;;   - Keystore lengths fit the 4096 B keystore buffer, and a checkpoint length fits its 32768 B buffer.
;;;   - A failed check or an unknown action changes neither the service state (UfxRegs) nor the store: the *_fx decoder
;;;     returns -1, and the runner latches the store fence and exits with CAP_ERR_DEV_FAULT.
;;; Not checked: the page address of a received message, which the kernel returned; and the wanted length of a blob read,
;;; which the read FSM compares with the checked capacity.
;;;
;;; The *_fx decoders return 1 to continue, 0 when the FSM finished, or -1 for a fault. Results go to the word of m[]
;;; where the FSM reads them. The service buffers are static storage of x64_ustore.o, and x64_ubind.o passes them in.
;;; Offsets into struct afs_heap: 156936 ends the live afs_core, 313872 starts the checkpoint buffer (32768 B), 346640 the
;;; frame buffer and 363056 the pad frame (16416 B each).
;;; Compiled with -Os --verify-ir --emit-leaf-sigs and an explicit --allow-extern-leaf list (build_unified.aln).

;; ---- Layouts shared with kabi_files.aln ----

;; Service-wide scalar state (struct ufs_regs).
(struct-layout UfxRegs
  (sb_seq u64) (durable_seq u64) (ckpt_seq u64) (log_start u64)
  (ring_cap u64) (ring_head u64) (ring_tail u64) (blk_gen u64) (sp3_nkeys u64)
  (sb_flags u32) (erase_blk u32) (key_epoch u32) (max_rec_payload u32) (prog_unit u32) (cache_blk u32)
  (pend_head u32) (pend_n u32) (store_halted u32) (v1_saw_aosk u32) (v21_mode u32) (res u32)
  (sb_next u64)
  (store_uuid u64) (uuid_hi u64))

;; The scalar state and, behind it, the scratch digests that a runner hands to an external leaf (struct ufs_svc). Every
;; `regs` slice covers all of it. A nested run overwrites `dig` and `outc`; `prev` and `ents` survive one.
(struct-layout UfxSvc
  (r UfxRegs)
  (dig u64) (dig1 u64) (dig2 u64) (dig3 u64)
  (prev u64) (prev1 u64) (prev2 u64) (prev3 u64)
  (ents u64) (ents1 u64) (ents2 u64) (ents3 u64)
  (outc u64))

;; Space descriptor (struct afs_space).
(struct-layout UfxSpace
  (present u8) (name_len u8) (min_cls u8) (sync_en u8) (root_meta u8) (root_max_cls u8) (remint u8) (res0 u8)
  (root_ops u16) (root_types u16) (root_sinks u16) (max_snaps u16)
  (chunk u32) (max_objs u32) (max_ckpt u32) (pad0 u32)
  (owner u64) (gen u64) (soq u64) (next_oid u64) (obj_epoch u64) (max_bytes u64) (max_snap_bytes u64)
  (name u64) (name1 u64) (name2 u64) (name3 u64) (name4 u64) (name5 u64) (name6 u64) (name7 u64)
  (prev_root u64) (prev_root1 u64) (prev_root2 u64) (prev_root3 u64)
  (root u64) (root1 u64) (root2 u64) (root3 u64))

;; Head of struct afs_core: four Space descriptors, then the object table.
(struct-layout UfxCoreHead
  (sp UfxSpace) (sp1 UfxSpace) (sp2 UfxSpace) (sp3 UfxSpace)
  (objs u64))

;; Object slot head (struct afs_obj, stride 376 B); meta starts the 360 B metadata.
(struct-layout UfxObj
  (used u8) (sid u8) (meta_len u16) (res u32) (oid u64)
  (meta u64))

;; Publication request (struct pubop).
(struct-layout UfxPubop
  (kind u8) (rtype u8) (pad0 u16) (pad1 u32)
  (sid u64)
  (blob u64) (blob_len u32) (pad2 u32)
  (blob_cid u64)
  (meta_pl u64) (meta_len u32) (pad3 u32))

;; Up to two new blobs of a V2.1 publication (struct v21_new): addresses of their CIDs and bytes, and lengths.
(struct-layout UfxNew
  (cid0 u64) (cid1 u64) (data0 u64) (data1 u64) (len0 u32) (len1 u32))

;; Kernel-authenticated ticket provenance (struct afs_ticket_prov).
(struct-layout UfxProv
  (caller_id u32) (space_id u32) (caller_gen u64)
  (dom_hwm u64) (dom_fhwm u64) (dom_sinks_ceil u64)
  (space_epoch u64) (store_gen u64) (grant_ver u64))

;; Decoded client request (struct req, at byte 368 of struct rpc_ctx).
(struct-layout UfxReq
  (op u16) (plen u16) (src u32) (op_id u64) (rtok u64) (pl u64)
  (prov UfxProv))

;; Visibility fold (struct fold, at byte 464 of struct rpc_ctx).
(struct-layout UfxFold
  (cls u64) (fgn u64) (sinks u64))

;; Signed Space grant row (struct cap_fs_grant_row).
(struct-layout UfxGrant
  (dom_id u32) (space_id u32) (cap_kind u8) (op_mask u8) (type_mask u16)
  (sink_mask u8) (meta_mask u8) (max_cls u8) (flags u8))

;; ---- The six storage FSMs (capstone_ufiles_{store,mount,rpc,v21}_s.als) ----

(extern-leaf ufs_st_step
  ((core (slice u8 mut)) (ctx (slice u8 mut)) (blk_rb (slice u8 mut)) (cache_buf (slice u8))
   (pend (slice u8 mut)) (aux_in (slice u8)) (aux_out (slice u8 mut))) -> i64)
(extern-leaf ufs_mt_step
  ((core (slice u8 mut)) (ctx (slice u8 mut)) (blk (slice u8)) (in (slice u8)) (out (slice u8 mut))) -> i64)
(extern-leaf ufs_pub_step
  ((heap (slice u8 mut)) (core_addr i64) (ctx (slice u8 mut)) (blk (slice u8 mut))) -> i64)
(extern-leaf ufs_v21_pub_step
  ((v21 (slice u8 mut)) (heap (slice u8 mut)) (core_addr i64) (pctx (slice u8)) (kb (slice u8 mut))
   (pub (slice u8 mut))) -> i64)
(extern-leaf ufs_v21_ops_step
  ((v21 (slice u8 mut)) (heap (slice u8 mut)) (kb (slice u8 mut)) (blk (slice u8)) (ops (slice u8 mut))
   (aux (slice u8 mut))) -> i64)
(extern-leaf ufs_rpc_handle_step
  ((core (slice u8 mut)) (ctx (slice u8 mut)) (req_pg (slice u8)) (rep_pg (slice u8 mut)) (sp3_keys (slice u8))
   (commit_pl (slice u8 mut))) -> i64)

;; ---- Verified storage leaves (capstone_fs_leaves.aln) and wire packers (x64_fspol.o) ----

(extern-leaf cap_crc32c ((buf (slice u8)) (blen i64)) -> i64)
(extern-leaf afs_frame_seal ((fr (slice u8 mut)) (rtype i64) (flags i64) (seq i64) (sid i64)) -> i64)
(extern-leaf afs_frame_check ((fr (slice u8)) (max_pl i64)) -> i64)
(extern-leaf afs_blob_check ((pl (slice u8))) -> i64)
(extern-leaf afs_pad_split ((total i64) (max_pad i64) (out (slice u8 mut))) -> i64)
(extern-leaf afs_pad_plan ((cur i64) (le i64) (unit i64) (max_pad i64) (out (slice u8 mut))) -> i64)
(extern-leaf afs_wrap_need ((cur i64) (rlen i64) (le i64)) -> i64)
(extern-leaf afs_idx_lower ((keys (slice u8)) (n i64) (key i64)) -> i64)
(extern-leaf afs_label_ok ((lbl (slice u8))) -> i64)
(extern-leaf afs_name_ok ((nm (slice u8))) -> i64)
(extern-leaf afs_desc ((op i64) (cls i64) (foreign i64) (sinks i64)) -> i64)
(extern-leaf cap_msg_blk_raw_req ((op i64) (lba i64)) -> i64)

;; ---- Digests with the static SHA-256 scratch, system calls and copies at a kernel-provided address (x64_uapp_rt.o, x64_ubind.o) ----

(extern-leaf sys6 ((n i64) (a i64) (b i64) (c i64) (d i64) (e i64)) -> i64)
(extern-leaf fs_sha256 ((msg (slice u8)) (out (slice u8 mut))) -> i64)
(extern-leaf aosb1_leaf_cid ((msg (slice u8)) (out (slice u8 mut))) -> i64)
(extern-leaf slice_addr ((s (slice u8))) -> i64)
(extern-leaf copy_from_addr ((dst (slice u8 mut)) (addr i64)) -> i64)
(extern-leaf copy_to_addr ((addr i64) (src (slice u8))) -> i64)
(extern-leaf ipc_send ((cap i64) (msg i64) (va i64) (tok (slice u8 mut))) -> i64)
(extern-leaf ipc_recv5 ((r (slice u8 mut))) -> i64)
(extern-leaf ks_try ((op i64) (n i64) (out (slice u8 mut))) -> i64)

;; ---- Nested runs over the static buffers (x64_ubind.o) ----

(extern-leaf blk_read_4k ((rel i64) (out (slice u8 mut))) -> i64)
(extern-leaf blk_write_4k ((rel i64) (data (slice u8))) -> i64)
(extern-leaf blk_flush () -> i64)
(extern-leaf blk_twophase_write_verify ((rel i64) (data (slice u8))) -> i64)
(extern-leaf entries_root_live ((sid i64) (out (slice u8 mut))) -> i64)
(extern-leaf snap_entries_root ((sidx i64) (out (slice u8 mut))) -> i64)
(extern-leaf space_root_cid ((sid i64) (gen i64) (prev (slice u8)) (ents (slice u8)) (out (slice u8 mut))) -> i64)
(extern-leaf enc_checkpoint ((out (slice u8 mut))) -> i64)
(extern-leaf apply_checkpoint ((b (slice u8))) -> i64)
(extern-leaf cmp_collect () -> i64)
(extern-leaf v1_blob_read ((cid (slice u8)) (want i64) (out (slice u8 mut))) -> i64)
(extern-leaf v21_blob_read ((cid (slice u8)) (want i64) (out (slice u8 mut))) -> i64)
(extern-leaf v21_publish_state ((n_new i64) (nb (slice u8))) -> i64)

;; ---- Policy, reply and publication helpers (x64_ufiles.o), and the same with the current grant (x64_ubind.o) ----

(extern-leaf verify_policy_view () -> i64)
(extern-leaf rebuild_sp3_index () -> i64)
(extern-leaf enc_commit ((meta i64) (meta_len i64) (del_oid i64)) -> i64)
(extern-leaf files_reply
  ((rtok i64) (op i64) (err i64) (outcome i64) (op_id i64) (plen i64) (pl i64) (diag i64) (desc i64) (ok i64)) -> i64)
(extern-leaf files_fsm
  ((mode i64) (req i64) (op i64) (cid i64) (blob_len i64) (meta i64) (rep_len i64) (rep i64) (arg i64) (io i64)) -> i64)
(extern-leaf rpc_grant ((dom i64) (sid i64) (row (slice u8 mut))) -> i64)
(extern-leaf rpc_obj_check ((sid i64) (meta (slice u8)) (op i64) (types i64)) -> i64)
(extern-leaf rpc_eff_policy ((sid i64) (meta (slice u8)) (out (slice u8 mut))) -> i64)
(extern-leaf rpc_fold_add ((sid i64) (meta (slice u8)) (fold (slice u8 mut))) -> i64)
(extern-leaf rpc_count ((sid i64) (after i64) (fold (slice u8 mut))) -> i64)
(extern-leaf rpc_mutate_ok ((ctx (slice u8))) -> i64)

;; ---- Checks, system calls and digests ----

;; Return 1 iff s is a real buffer and [off, off + n) lies inside it, without overflow.
(def- fits ((s (slice u8)) (off i64) (n i64)) -> i64
  (if (or (slice-null? s) (< off 0) (< n 0) (> off (len s)) (> n (- (len s) off))) (return 0))
  (return 1))

;; Copy src[soff..soff+n) to dst[doff..doff+n); traps when a range does not fit.
(def- cp ((dst (slice u8 mut)) (doff i64) (src (slice u8)) (soff i64) (n i64)) -> i64
  (slice-memcpy! dst doff src soff n)
  (return 1))

;; Copy src[soff..soff+n) to dst[doff..doff+n) when both ranges fit; returns 1, or -1 without copying.
(def- copy_in ((dst (slice u8 mut)) (doff i64) (src (slice u8)) (soff i64) (n i64)) -> i64
  (if (or (= (call-leaf fits dst doff n) 0) (= (call-leaf fits src soff n) 0)) (return -1))
  (return (call-leaf cp dst doff src soff n)))

;; System call with up to three arguments.
(def- sys ((n i64) (a i64) (b i64) (c i64)) -> i64
  (return (call-leaf sys6 n a b c 0 0)))

;; Unmap one received or sent page (SYS_MEM_UNMAP).
(def- page_drop ((va i64)) -> i64
  (return (call-leaf sys 1 va 1 0)))

;; Low 32 bits of x as a signed value: what a C int result keeps.
(def- int32 ((x i64)) -> i64
  (return (sar (shl x 32) 32)))

;; Latch the guest guard and the kernel store fence (CAP32_OP_STORE_FENCE); exit with 9 when the kernel refuses it.
(def ufx_halt ((regs (slice u8 mut))) -> i64
  (if (>= (len regs) (sizeof UfxRegs)) (field-put! UfxRegs store_halted regs 0 1))
  (if (!= (call-leaf sys 20 8 0 0) 0) (call-leaf sys 16 9 0 0))
  (return 0))

;; Stop the service after a failed check or an unknown action: fence the store and exit with CAP_ERR_DEV_FAULT.
(def- dev_fault ((regs (slice u8 mut))) -> i64
  (call-leaf ufx_halt regs)
  (return (call-leaf sys 16 24 0 0)))

;; Digest src[off..off+n) into out; returns 1, or -1 when the range does not fit.
(def- digest_at ((src (slice u8)) (off i64) (n i64) (out (slice u8 mut)) (kind i64)) -> i64
  (if (= (call-leaf fits src off n) 0) (return -1))
  (slice-sub msg src off n)
  (if (= kind 0) (call-leaf fs_sha256 msg out) (call-leaf aosb1_leaf_cid msg out))
  (return 1))

;; Place the 6-byte domain tag "AOSE1\x03" of the empty entry trie at buf[off..).
(def- put_trie_tag ((buf (slice u8 mut)) (off i64)) -> i64
  (call-leaf cp buf off (bytes "AOSE1") 0 5)
  (put! buf (+ off 5) 3)
  (return 6))

;; Commit m[at0..at0+24) as the superblock, durable and checkpoint sequences.
(def- seq_in ((regs (slice u8 mut)) (m (slice u8)) (at0 i64)) -> i64
  (call-leaf cp regs 0 m at0 24)
  (return 0))

;; Keystore call bounded to 256 tries: yields after each AOS_EAGAIN. Returns the outcome, or -1 for a refused call.
(def- ks_call ((regs (slice u8 mut)) (op i64) (n i64)) -> i64
  (slice-sub out regs (offsetof UfxSvc outc) 8)
  (let ((rc i64 -11) (tries i64 0))
    (while (and (< tries 256) (= rc -11))
      (set! rc (call-leaf ks_try op n out))
      (if (= rc -11) (call-leaf sys 14 0 0 0))
      (set! tries (+ tries 1)))
    (if (!= rc 0) (return -1))
    (return (load-u64 out 0))))

;; Generation-0 root of Space sid into out: zero parent, empty entry trie.
(def- space_genesis ((sid i64) (regs (slice u8 mut)) (out (slice u8 mut))) -> i64
  (slice-sub prev regs (offsetof UfxSvc prev) 32)
  (slice-sub ents regs (offsetof UfxSvc ents) 32)
  (call-leaf digest_at prev 0 (call-leaf put_trie_tag prev 0) out 0)
  (call-leaf cp ents 0 out 0 32)
  (slice-memset! prev 0 0 32)
  (return (call-leaf space_root_cid sid 0 prev ents out)))

;; Commit the live entries of Space sid (descriptor sp) as its next generation.
(def- space_advance ((sid i64) (regs (slice u8 mut)) (sp (slice u8 mut))) -> i64
  (if (< (len sp) 216) (return -1))
  (slice-sub prev regs (offsetof UfxSvc prev) 32)
  (slice-sub ents regs (offsetof UfxSvc ents) 32)
  (call-leaf entries_root_live sid ents)
  (call-leaf cp prev 0 sp (offsetof UfxSpace root) 32)
  (call-leaf cp sp (offsetof UfxSpace prev_root) prev 0 32)
  (let ((gen i64 (+ (field-get UfxSpace gen sp 0) 1)))
    (field-put! UfxSpace gen sp 0 gen)
    (slice-sub root sp (offsetof UfxSpace root) 32)
    (return (call-leaf space_root_cid sid gen prev ents root))))

;; Read the blob `cid` of `want` bytes into out through the active storage mode; returns 1 or 0.
(def- blob_read ((regs (slice u8)) (cid (slice u8)) (want i64) (out (slice u8 mut))) -> i64
  (if (!= (field-get UfxRegs v21_mode regs 0) 0) (return (call-leaf v21_blob_read cid want out)))
  (return (call-leaf v1_blob_read cid want out)))

;; ---- Store transport, hashing and block IPC (ufs_st_step) ----

;; Start a run: mode, four arguments, read-cache tag, pending-queue cursor and block-driver generation.
(def ufx_st_begin ((mode i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (ctx (slice u8 mut)) (regs (slice u8))) -> i64
  (if (or (< (len ctx) 192) (< (len regs) 248)) (return -1))
  (slice-memset! ctx 0 0 192)
  (put-u64! ctx 8 mode)
  (put-u64! ctx 16 a0)
  (put-u64! ctx 24 a1)
  (put-u64! ctx 32 a2)
  (put-u64! ctx 40 a3)
  (put-u64! ctx 48 (field-get UfxRegs cache_blk regs 0))
  (put-u64! ctx 56 (field-get UfxRegs pend_head regs 0))
  (put-u64! ctx 64 (field-get UfxRegs pend_n regs 0))
  (put-u64! ctx 72 (field-get UfxRegs blk_gen regs 0))
  (return 0))

;; Send one block-driver request, moving page src when `paged`: ticket to m[10], result to m[23] (-2: no page).
(def- st_send ((ctx (slice u8 mut)) (msg i64) (src (slice u8)) (paged i64)) -> i64
  (if (< (len ctx) 18288) (return -1))
  (let ((va i64 (if (!= paged 0) 0x40102000 0)))
    (if (and (!= paged 0) (= (call-leaf fits src 0 4096) 0)) (return -1))
    (put-u64! ctx 80 0)
    (put-u64! ctx 184 -2)
    (if (!= paged 0)
      (progn
        (if (!= (call-leaf sys 0 va 1 0) 1) (return 1))
        (slice-sub pg src 0 4096)
        (call-leaf copy_to_addr va pg)))
    (slice-sub tok ctx 80 8)
    (let ((rc i64 (call-leaf ipc_send 16 msg va tok)))
      (put-u64! ctx 184 rc))
    (if (!= paged 0) (call-leaf page_drop va))
    (return 1)))

;; Move a received page into dst and unmap it.
(def- page_take ((dst (slice u8 mut)) (va i64)) -> i64
  (if (= (call-leaf fits dst 0 4096) 0) (return -1))
  (slice-sub pg dst 0 4096)
  (call-leaf copy_from_addr pg va)
  (call-leaf page_drop va)
  (return 1))

;; Refuse the client request in m[11..16) with CAP_ERR_STATE when the pending queue is full.
(def- st_refuse ((ctx (slice u8)) (regs (slice u8 mut))) -> i64
  (if (< (len ctx) 18288) (return -1))
  (slice-sub oid regs (offsetof UfxSvc dig) 8)
  (put-u64! oid 0 0)
  (let ((va i64 (load-u64 ctx 104)))
    (if (!= va 0)
      (progn (call-leaf copy_from_addr oid (+ va 64)) (call-leaf page_drop va)))
    (call-leaf files_reply (load-u64 ctx 120) (load-u16 ctx 88) 7 0 (load-u64 oid 0) 0 0 0 0 0)
    (return 1)))

;; Perform one ufs_st_step action: hash, block send, receive or page move, clock, yield and fence.
(def- st_fx ((act i64) (ctx (slice u8 mut)) (blk_rb (slice u8 mut)) (cache (slice u8 mut)) (in (slice u8))
             (out (slice u8 mut)) (regs (slice u8 mut))) -> i64
  (if (or (< (len ctx) 18288) (< (len regs) 248)) (return -1))
  (slice-sub d regs (offsetof UfxSvc dig) 32)
  (let ((a0 i64 (load-u64 ctx 160))
        (a1 i64 (load-u64 ctx 168))
        (a2 i64 (load-u64 ctx 176))
        (r i64 1))
    (cond
      ((= act 0)
       (field-put! UfxRegs cache_blk regs 0 (load-u32 ctx 48))
       (field-put! UfxRegs pend_n regs 0 (load-u32 ctx 64))
       (return 0))
      ((or (= act 1) (= act 2))
       (if (= act 2)
         (set! r (call-leaf digest_at out 0 a0 d 1))
         (progn
           (if (= a0 0) (progn (set! a1 18256) (set! a2 (call-leaf put_trie_tag ctx a1))))
           (set! r (call-leaf digest_at ctx a1 a2 d 0))))
       (if (= r 1) (call-leaf cp ctx 18256 d 0 32))
       (return r))
      ((= act 3)
       (if (u> a0 1) (return (call-leaf st_send ctx 0x0402 in 0)))
       (let ((msg i64 (call-leaf cap_msg_blk_raw_req (+ 0x0400 a0) (+ a1 1026))))
         (if (and (= a0 1) (!= a2 0)) (return (call-leaf st_send ctx msg blk_rb 1)))
         (return (call-leaf st_send ctx msg in a0))))
      ((= act 4)
       (cond
         ((= a0 0)
          (slice-sub r5 ctx 88 40)
          (call-leaf ipc_recv5 r5)
          (return 1))
         ((= a0 1)
          (let ((va i64 (load-u64 ctx 104)))
            (cond ((= a1 0) (return (call-leaf page_take out va)))
                  ((= a1 1) (return (call-leaf page_take blk_rb va)))
                  (else (return (call-leaf page_take cache va))))))
         ((= a0 2) (call-leaf page_drop (load-u64 ctx 104)) (return 1))
         (else (return (call-leaf st_refuse ctx regs)))))
      ((= act 5)
       (cond ((= a0 0) (put-u64! ctx 184 (call-leaf sys 13 0 0 0)))
             ((= a0 1) (call-leaf sys 14 0 0 0))
             (else (call-leaf ufx_halt regs)))
       (return 1))
      (else (return -1)))))

;; Run ufs_st_step to its end; returns m[20].
(def ufx_st_run ((core (slice u8 mut)) (ctx (slice u8 mut)) (blk_rb (slice u8 mut)) (cache (slice u8 mut))
                 (pend (slice u8 mut)) (in (slice u8)) (out (slice u8 mut)) (regs (slice u8 mut))) -> i64
  (let ((more i64 1))
    (while (= more 1)
      (set! more (call-leaf st_fx (call-leaf ufs_st_step core ctx blk_rb cache pend in out)
                            ctx blk_rb cache in out regs)))
    (if (< more 0) (call-leaf dev_fault regs))
    (return (load-u64 ctx 160))))

;; ---- Mount and replay (ufs_mt_step) ----

;; Start a run over a cleared context: mode, Space and record offset.
(def ufx_mt_begin ((ctx (slice u8 mut)) (mode i64) (sid i64) (rec_off i64)) -> i64
  (if (< (len ctx) 768) (return -1))
  (slice-memset! ctx 0 0 (len ctx))
  (put-u64! ctx 8 mode)
  (put-u64! ctx 16 sid)
  (put-u64! ctx 24 rec_off)
  (return 0))

;; Perform action 4: the genesis root of Space sid (a0 = 0), or its root for generation gen over the entries in b32[0].
(def- mt_space_root ((core (slice u8 mut)) (ctx (slice u8 mut)) (in (slice u8)) (regs (slice u8 mut)) (a0 i64) (sid i64)
                     (gen i64)) -> i64
  (if (or (< (len ctx) 768) (< (len core) 156936)) (return -1))
  (slice-sub prev regs (offsetof UfxSvc prev) 32)
  (slice-sub ents regs (offsetof UfxSvc ents) 32)
  (let ((sp i64 (* sid (sizeof UfxSpace)))
        (from_sp i64 (if (= a0 0) (if (= gen 0) 1 0) (if (!= (load-u64 ctx 152) 0) 1 0))))
    (if (and (= from_sp 1) (u>= sid 4)) (return -1))
    (if (and (= a0 0) (= from_sp 1))
      (progn
        (slice-sub root core (+ sp (offsetof UfxSpace root)) 32)
        (call-leaf space_genesis sid regs root)
        (return 1)))
    (slice-sub out ctx 480 32)
    (if (= a0 0) (progn (call-leaf space_genesis sid regs out) (return 1)))
    (if (= from_sp 1)
      (call-leaf cp prev 0 core (+ sp (offsetof UfxSpace prev_root)) 32)
      (if (< (call-leaf copy_in prev 0 in 8 32) 0) (return -1)))
    (call-leaf cp ents 0 ctx 448 32)
    (call-leaf space_root_cid sid gen prev ents out)
    (return 1)))

;; Perform one ufs_mt_step action: block read, record CID, entry roots and Space roots.
(def- mt_fx ((act i64) (core (slice u8 mut)) (ctx (slice u8 mut)) (blk (slice u8 mut)) (in (slice u8))
             (regs (slice u8 mut))) -> i64
  (if (or (< (len ctx) 768) (< (len regs) 248)) (return -1))
  (let ((a0 i64 (load-u64 ctx 128))
        (a1 i64 (load-u64 ctx 136))
        (a2 i64 (load-u64 ctx 144)))
    (cond
      ((= act 0)
       (if (!= (bit-and a2 1) 0) (field-put! UfxRegs v1_saw_aosk regs 0 1))
       (if (!= (bit-and a2 2) 0)
         (field-put! UfxRegs sb_next regs 0 (bit-or (load-u32 ctx 96) (shl (load-u64 ctx 104) 32))))
       (return 0))
      ((= act 1) (put-u64! ctx 152 (call-leaf blk_read_4k a0 blk)) (return 1))
      ((= act 2)
       (slice-sub cid ctx 448 32)
       (return (call-leaf digest_at in a0 a1 cid 1)))
      ((= act 3)
       (if (= a0 0)
         (progn (slice-sub ents ctx 448 32) (call-leaf entries_root_live a1 ents) (return 1)))
       (if (u>= a1 4) (return -1))
       (slice-sub er ctx (+ 576 (shl a1 5)) 32)
       (call-leaf snap_entries_root a1 er)
       (return 1))
      ((= act 4) (return (call-leaf mt_space_root core ctx in regs a0 a1 a2)))
      (else (return -1)))))

;; Run ufs_mt_step to its end; returns the int in m[16].
(def ufx_mt_run ((core (slice u8 mut)) (ctx (slice u8 mut)) (blk (slice u8 mut)) (in (slice u8))
                 (out (slice u8 mut)) (regs (slice u8 mut))) -> i64
  (let ((more i64 1))
    (while (= more 1)
      (set! more (call-leaf mt_fx (call-leaf ufs_mt_step core ctx blk in out) core ctx blk in regs)))
    (if (< more 0) (call-leaf dev_fault regs))
    (return (call-leaf int32 (load-u64 ctx 128)))))

;; ---- V1 publication and compaction (ufs_pub_step) ----

;; Start a run: store geometry and cursors, then the pubop words, or a0 and a1 for a null op.
(def ufx_pub_begin ((ctx (slice u8 mut)) (regs (slice u8)) (op (slice u8)) (mode i64) (a0 i64) (a1 i64)) -> i64
  (if (or (< (len ctx) 15048) (< (len regs) 248)) (return -1))
  (slice-memset! ctx 0 0 336)
  (put-u64! ctx 8 mode)
  (call-leaf cp ctx 16 regs 0 24)
  (call-leaf cp ctx 40 regs (offsetof UfxRegs log_start) 32)
  (put-u64! ctx 72 (field-get UfxRegs sb_flags regs 0))
  (put-u64! ctx 80 (field-get UfxRegs erase_blk regs 0))
  (put-u64! ctx 88 (field-get UfxRegs key_epoch regs 0))
  (put-u64! ctx 96 (field-get UfxRegs max_rec_payload regs 0))
  (put-u64! ctx 104 (field-get UfxRegs prog_unit regs 0))
  (put-u64! ctx 112 (load-u32 regs (offsetof UfxRegs sb_next)))
  (put-u64! ctx 120 (load-u32 regs (+ (offsetof UfxRegs sb_next) 4)))
  (call-leaf cp ctx 4788 regs (offsetof UfxRegs store_uuid) 16)
  (put-u64! ctx 128 a0)
  (put-u64! ctx 136 a1)
  (if (not (slice-null? op))
    (progn
      (put-u64! ctx 128 (load-u16 op 0))
      (put-u64! ctx 136 (field-get UfxPubop sid op 0))
      (put-u64! ctx 144 (field-get UfxPubop blob_len op 0))
      (put-u64! ctx 152 (field-get UfxPubop meta_len op 0))))
  (return 0))

;; Perform action 10: stage the pubop's metadata payload (a0 != 0), or its blob CID and bytes, into the frame buffer.
;; Returns 1 when staged, 0 for a missing CID or blob, or -1.
(def- pub_stage ((a0 i64) (frame (slice u8 mut)) (op (slice u8)) (commit (slice u8)) (rpc (slice u8))) -> i64
  (if (slice-null? op) (return -1))
  (if (!= a0 0)
    (return (call-leaf copy_in frame 28 commit (- (field-get UfxPubop meta_pl op 0) (call-leaf slice_addr commit))
                       (field-get UfxPubop meta_len op 0))))
  (let ((own i64 (call-leaf slice_addr rpc))
        (cid i64 (field-get UfxPubop blob_cid op 0))
        (blob i64 (field-get UfxPubop blob op 0))
        (n i64 (field-get UfxPubop blob_len op 0)))
    (if (or (= cid 0) (and (!= n 0) (= blob 0))) (return 0))
    (if (and (!= n 0) (< (call-leaf copy_in frame 65 rpc (- blob own) n) 0)) (return -1))
    (return (call-leaf copy_in frame 28 rpc (- cid own) 32))))

;; Perform action 7: read the live blob whose CID the FSM lists at index i into the frame buffer.
(def- pub_blob ((heap (slice u8 mut)) (ctx (slice u8 mut)) (regs (slice u8 mut)) (i i64) (want i64)) -> i64
  (if (or (< (len ctx) 15048) (< (len heap) 379472)) (return -1))
  (slice-sub cid regs (offsetof UfxSvc prev) 32)
  (if (u>= i 512) (return -1))
  (let ((off i64 (- (load-u64 ctx (+ 4808 (shl i 3))) (call-leaf slice_addr heap))))
    (if (or (< off 0) (> off (- 156936 32))) (return -1))
    (call-leaf cp cid 0 heap off 32))
  (slice-sub dst heap (+ 346640 65) 4096)
  (put-u64! ctx 320 (call-leaf blob_read regs cid want dst))
  (return 1))

;; Perform one ufs_pub_step action: block I/O, frame placement and sealing, blob copies, checkpoint and mutation bracket.
(def- pub_fx ((act i64) (heap (slice u8 mut)) (ctx (slice u8 mut)) (blk (slice u8 mut)) (regs (slice u8 mut))
              (op (slice u8)) (commit (slice u8)) (rpc (slice u8))) -> i64
  (if (or (< (len ctx) 15048) (< (len heap) 379472) (< (len regs) 248)) (return -1))
  (let ((a0 i64 (load-u64 ctx 296))
        (a1 i64 (load-u64 ctx 304))
        (a2 i64 (load-u64 ctx 312))
        (r i64 0))
    (cond
      ((= act 0)
       (if (!= (bit-and a2 1) 0)
         (progn
           (call-leaf seq_in regs ctx 16)
           (call-leaf cp regs (offsetof UfxRegs ring_head) ctx 56 16)
           (field-put! UfxRegs sb_next regs 0 (bit-or (load-u32 ctx 112) (shl (load-u64 ctx 120) 32)))))
       (if (!= (bit-and a2 2) 0) (call-leaf ufx_halt regs))
       (return 0))
      ((= act 1) (set! r (call-leaf blk_read_4k a0 blk)))
      ((= act 2)
       (if (!= a1 0)
         (set! r (call-leaf blk_twophase_write_verify a0 blk))
         (progn (slice-sub b ctx 336 4096) (set! r (call-leaf blk_twophase_write_verify a0 b)))))
      ((= act 3) (set! r (call-leaf afs_wrap_need a0 a1 a2)))
      ((or (= act 4) (= act 5))
       (slice-sub sizes ctx 4432 256)
       (if (= act 4)
         (set! r (call-leaf afs_pad_split a0 a1 sizes))
         (set! r (call-leaf afs_pad_plan a0 a1 4096 a2 sizes))))
      ((= act 6)
       (if (u> a1 16416) (return -1))
       (slice-sub fr heap (if (!= a0 0) 363056 346640) a1)
       (set! r (call-leaf afs_frame_seal fr (bit-and a2 0xff) (bit-and (shr a2 8) 0xff)
                          (if (!= a0 0) 0 (load-u64 ctx 168)) (shr a2 16))))
      ((= act 7) (return (call-leaf pub_blob heap ctx regs a0 a1)))
      ((= act 8) (slice-sub ck heap 313872 32768) (set! r (call-leaf enc_checkpoint ck)))
      ((= act 9) (set! r (call-leaf sys 20 a0 0x10e a1)))
      ((= act 10)
       (slice-sub frame heap 346640 16416)
       (set! r (call-leaf pub_stage a0 frame op commit rpc))
       (if (< r 0) (return -1)))
      (else (return -1)))
    (put-u64! ctx 320 r)
    (return 1)))

;; Run ufs_pub_step to its end; returns m[37].
(def ufx_pub_run ((heap (slice u8 mut)) (ctx (slice u8 mut)) (blk (slice u8 mut)) (regs (slice u8 mut))
                  (op (slice u8)) (commit (slice u8)) (rpc (slice u8))) -> i64
  (let ((more i64 1) (core_addr i64 (call-leaf slice_addr heap)))
    (while (= more 1)
      (set! more (call-leaf pub_fx (call-leaf ufs_pub_step heap core_addr ctx blk) heap ctx blk regs op commit rpc)))
    (if (< more 0) (call-leaf dev_fault regs))
    (return (load-u64 ctx 296))))

;; ---- V2.1 copy-on-write publication (ufs_v21_pub_step) ----

;; Start a run over the cleared context pub (struct v21_pub, then the data words of nb): collects the reachable blobs,
;; encodes the checkpoint and copies the CIDs of up to two new blobs. Returns 0, or CAP_ERR_QUOTA without a checkpoint.
(def ufx_v21p_begin ((pub (slice u8 mut)) (regs (slice u8)) (n_new i64) (nb (slice u8)) (ckpt (slice u8 mut))) -> i64
  (if (or (< (len pub) 1664) (< (len nb) 40)) (return -1))
  (let ((n_reach i64 (call-leaf cmp_collect)) (n i64 0) (k i64 0))
    (if (>= n_reach 0) (set! n (call-leaf enc_checkpoint ckpt)))
    (if (= n 0) (return 13))
    (put-u64! pub 1328 (bit-and n_reach 0xffffffff))
    (put-u64! pub 1336 n)
    (put-u64! pub 1344 n_new)
    (call-leaf cp pub 1352 regs 0 16)
    (call-leaf cp pub 1640 nb (offsetof UfxNew data0) 24)
    (while (and (< k n_new) (< k 2))
      (let ((cid i64 (load-u64 nb (shl k 3))))
        (if (!= cid 0)
          (progn
            (slice-sub dst pub (+ 1512 (shl k 5)) 32)
            (call-leaf copy_from_addr dst cid)
            (put-u32! pub (+ 1576 (shl k 2)) (load-u32 nb (+ (offsetof UfxNew len0) (shl k 2)))))))
      (set! k (+ k 1)))
    (return 0)))

;; Perform action 3: copy new blob k from the RPC data or the seed buffer to kb[off..). The result is its CRC32C when
;; the blob is too long for an AOSL frame, else 0.
(def- v21p_blob ((kb (slice u8 mut)) (pub (slice u8 mut)) (rpc (slice u8)) (seed (slice u8)) (k i64) (off i64)) -> i64
  (if (< (len pub) 1664) (return -1))
  (if (u> k 1) (return -1))
  (let* ((n i64 (load-u32 pub (+ 1656 (shl k 2))))
         (src i64 (load-u64 pub (+ 1640 (shl k 3))))
         (ro i64 (- src (call-leaf slice_addr rpc)))
         (r i64 1))
    (if (= (call-leaf fits kb off n) 0) (return -1))
    (if (!= n 0)
      (if (u< ro (len rpc))
        (set! r (call-leaf copy_in kb off rpc ro n))
        (set! r (call-leaf copy_in kb off seed (- src (call-leaf slice_addr seed)) n))))
    (if (< r 0) (return -1))
    (put-u64! pub 1440 0)
    (if (> n 3963)
      (progn (slice-sub b kb off n) (put-u64! pub 1440 (bit-and (call-leaf cap_crc32c b n) 0xffffffff))))
    (return 1)))

;; Write block `rel` from kb; returns 1 on success.
(def- v21p_write ((rel i64) (kb (slice u8))) -> i64
  (return (if (= (call-leaf blk_write_4k rel kb) 1) 1 0)))

;; Perform one ufs_v21_pub_step action; terminal actions leave the wire error in m[13].
(def- v21p_fx ((act i64) (gpub (slice u8 mut)) (kb (slice u8 mut)) (pub (slice u8 mut)) (regs (slice u8 mut))
               (rpc (slice u8)) (seed (slice u8))) -> i64
  (if (< (len pub) 1664) (return -1))
  (let ((a0 i64 (load-u64 pub 1424))
        (a1 i64 (load-u64 pub 1432))
        (r i64 0))
    (cond
      ((= act 0) (call-leaf seq_in regs pub 1352) (put-u64! pub 1424 0) (return 0))
      ((= act 1) (return 0))
      ((= act 2)
       (if (u> a1 4096) (return -1))
       (set! r (if (= (call-leaf ks_call regs a0 a1) 0) 1 0)))
      ((= act 3) (return (call-leaf v21p_blob kb pub rpc seed a0 a1)))
      ((= act 4)
       (let ((off i64 (bit-and a0 0xffff)) (n i64 (bit-and (shr a0 16) 0xffffffff)) (rt i64 (bit-and a1 0xff)))
         (if (= (call-leaf fits kb off n) 0) (return -1))
         (slice-sub fr kb off n)
         (set! r (call-leaf afs_frame_seal fr rt (bit-and (shr a1 8) 0xff) (if (!= rt 0) (load-u64 pub 1360) 0) 0))))
      ((= act 5)
       (slice-sub root pub 1608 32)
       (call-leaf fs_sha256 kb root)
       (if (= (call-leaf v21p_write a0 kb) 1) (set! r (if (!= (call-leaf blk_flush) 0) 1 0))))
      ((= act 6)
       (put-u64! pub 1424 24)
       (if (!= a0 0) (call-leaf ks_call regs 11 16))
       (call-leaf ufx_halt regs)
       (return 0))
      ((= act 7) (slice-sub sizes gpub 4432 64) (set! r (call-leaf afs_pad_split a0 4032 sizes)))
      ((= act 8) (set! r (call-leaf v21p_write a0 kb)))
      (else (return -1)))
    (put-u64! pub 1440 r)
    (return 1)))

;; Run ufs_v21_pub_step to its end; returns the wire error in m[13].
(def ufx_v21p_run ((v21 (slice u8 mut)) (heap (slice u8 mut)) (gpub (slice u8 mut)) (kb (slice u8 mut))
                   (pub (slice u8 mut)) (regs (slice u8 mut)) (rpc (slice u8)) (seed (slice u8))) -> i64
  (let ((more i64 1) (core_addr i64 (call-leaf slice_addr heap)))
    (while (= more 1)
      (set! more (call-leaf v21p_fx (call-leaf ufs_v21_pub_step v21 heap core_addr gpub kb pub)
                            gpub kb pub regs rpc seed)))
    (if (< more 0) (call-leaf dev_fault regs))
    (return (bit-and (load-u64 pub 1424) 0xffff))))

;; ---- V2.1 blob read, keystore attach and mount (ufs_v21_ops_step) ----

;; Start a run over the cleared context ops (struct v21_ops_ctx, then a new-blob record): mode, committed sequences, two
;; arguments and an optional CID.
(def ufx_ops_begin ((ops (slice u8 mut)) (regs (slice u8)) (mode i64) (a0 i64) (a1 i64) (cid (slice u8))) -> i64
  (if (< (len ops) 1568) (return -1))
  (put-u64! ops 8 mode)
  (call-leaf cp ops 16 regs 0 24)
  (put-u64! ops 40 a0)
  (put-u64! ops 48 a1)
  (if (not (slice-null? cid)) (call-leaf cp ops 1344 cid 0 32))
  (return 0))

;; Perform actions 6 (leaf CID of aux, unsealed or seed bytes) and 7 (SHA-256 of a block or the genesis tag) into b32[1].
(def- ops_digest ((act i64) (frame (slice u8)) (kb (slice u8)) (ops (slice u8 mut)) (aux (slice u8))
                  (regs (slice u8 mut))) -> i64
  (if (< (len ops) 1568) (return -1))
  (let ((a0 i64 (load-u64 ops 160))
        (a1 i64 (load-u64 ops 168))
        (a2 i64 (load-u64 ops 176))
        (mode i64 (load-u64 ops 8)))
    (slice-sub out ops 1376 32)
    (if (= act 7)
      (progn
        (if (!= a0 0) (return (call-leaf digest_at frame a1 4096 out 0)))
        (slice-sub tag regs (offsetof UfxSvc prev) 18)
        (call-leaf cp tag 0 (bytes "AOSK-GEN1-EMPTY-V1") 0 18)
        (return (call-leaf digest_at tag 0 18 out 0))))
    (if (u> a1 4096) (return -1))
    (cond ((= a0 0) (return (call-leaf digest_at aux 0 a2 out 1)))
          ((= a0 1) (return (call-leaf digest_at kb (+ 32 a1) a2 out 1)))
          ((= mode 3) (return (call-leaf digest_at aux a1 a2 out 1)))
          (else (return -1)))))

;; Perform actions 2..5: keystore call (reconcile first resets the store geometry), frame check, blob check and CRC32C.
(def- ops_check ((act i64) (frame (slice u8)) (kb (slice u8)) (regs (slice u8 mut)) (ops (slice u8 mut))) -> i64
  (if (or (< (len ops) 1568) (< (len regs) 248)) (return -1))
  (let ((a0 i64 (load-u64 ops 160))
        (a1 i64 (load-u64 ops 168))
        (r i64 0))
    (cond
      ((= act 2)
       (if (u> a1 4096) (return -1))
       (if (= a0 5)
         (progn
           (field-put! UfxRegs cache_blk regs 0 0xffffffff)
           (field-put! UfxRegs max_rec_payload regs 0 16384)
           (field-put! UfxRegs erase_blk regs 0 4096)
           (field-put! UfxRegs prog_unit regs 0 512)
           (field-put! UfxRegs key_epoch regs 0 1)))
       (set! r (call-leaf ks_call regs a0 a1)))
      ((= act 3)
       (if (or (u> a0 4064) (= (call-leaf fits kb (+ 32 a0) a1) 0)) (return -1))
       (slice-sub fr kb (+ 32 a0) a1)
       (set! r (call-leaf afs_frame_check fr (field-get UfxRegs max_rec_payload regs 0))))
      ((= act 4)
       (if (= a0 0)
         (progn
           (if (= (call-leaf fits kb 60 a1) 0) (return -1))
           (slice-sub pl kb 60 a1)
           (set! r (call-leaf afs_blob_check pl)))
         (progn
           (if (= (call-leaf fits frame 0 a1) 0) (return -1))
           (slice-sub pl frame 0 a1)
           (set! r (call-leaf afs_blob_check pl)))))
      (else
       (if (= (call-leaf fits kb 48 a0) 0) (return -1))
       (slice-sub b kb 48 a0)
       (set! r (bit-and (call-leaf cap_crc32c b a0) 0xffffffff))))
    (put-u64! ops 184 r)
    (return 1)))

;; Perform action 8: stage the signed Space table (a0 = 2), derive a genesis root (a0 = 0) or advance a Space root.
(def- ops_space ((heap (slice u8 mut)) (blk (slice u8 mut)) (ops (slice u8 mut)) (regs (slice u8 mut))
                 (spaces (slice u8))) -> i64
  (if (or (< (len ops) 1568) (< (len heap) 379472)) (return -1))
  (let ((a0 i64 (load-u64 ops 160)) (sid i64 (load-u64 ops 168)))
    (if (= a0 2)
      (progn
        (put-u64! ops 184 (/ (len spaces) 40))
        (return (call-leaf copy_in blk 0 spaces 0 (len spaces)))))
    (if (u>= sid 4) (return -1))
    (slice-sub sp heap (* sid (sizeof UfxSpace)) (sizeof UfxSpace))
    (if (= a0 0)
      (progn (slice-sub root sp (offsetof UfxSpace root) 32) (call-leaf space_genesis sid regs root))
      (call-leaf space_advance sid regs sp))
    (return 1)))

;; Perform action 10: publish n_new (0..2) seeded blobs from the digests and the seed buffer, and commit the FSM's
;; sequences first. A slot at or past n_new still holds words of an earlier phase, so it is neither checked nor passed on.
(def- ops_publish ((ops (slice u8 mut)) (seed (slice u8)) (regs (slice u8 mut))) -> i64
  (if (< (len ops) 1568) (return -1))
  (slice-sub nb ops 1528 (sizeof UfxNew))
  (let ((n_new i64 (load-u64 ops 160)) (k i64 0) (cids i64 0) (data i64 0))
    (if (u> n_new 2) (return -1))
    (slice-memset! nb 0 0 (sizeof UfxNew))
    (if (> n_new 0)
      (progn
        (slice-sub b32 ops 1344 96)
        (set! cids (call-leaf slice_addr b32))
        (set! data (call-leaf slice_addr seed))))
    (while (< k n_new)
      (let ((off i64 (load-u64 ops (+ 80 (shl k 3)))) (n i64 (load-u64 ops (+ 96 (shl k 3)))))
        (if (or (!= (load-u64 ops 8) 3) (= (call-leaf fits seed off n) 0)) (return -1))
        (put-u64! nb (shl k 3) (+ cids (shl k 6)))
        (put-u64! nb (+ (offsetof UfxNew data0) (shl k 3)) (+ data off))
        (put-u32! nb (+ (offsetof UfxNew len0) (shl k 2)) (bit-and n 0xffffffff)))
      (set! k (+ k 1)))
    (call-leaf seq_in regs ops 16)
    (put-u64! ops 184 (call-leaf v21_publish_state n_new nb))
    (call-leaf cp ops 16 regs 0 24)
    (return 1)))

;; Perform action 12: receive a message into m[4..9); a request page goes to blk, and m[6] only says that one arrived.
(def- ops_recv ((ops (slice u8 mut)) (blk (slice u8 mut))) -> i64
  (if (< (len ops) 1568) (return -1))
  (slice-sub r ops 32 40)
  (call-leaf ipc_recv5 r)
  (let ((msg i64 (load-u64 r 0)) (va i64 (load-u64 r 16)))
    (if (= va 0) (return 1))
    (put-u64! r 16 1)
    (if (and (>= msg 0) (= (bit-and msg 0x4000000000000000) 0)) (return (call-leaf page_take blk va)))
    (call-leaf page_drop va)
    (return 1)))

;; Perform one ufs_v21_ops_step action.
(def- ops_fx ((act i64) (heap (slice u8 mut)) (kb (slice u8 mut)) (blk (slice u8 mut)) (ops (slice u8 mut))
              (aux (slice u8 mut)) (regs (slice u8 mut)) (spaces (slice u8))) -> i64
  (if (or (< (len ops) 1568) (< (len heap) 379472)) (return -1))
  (let ((a0 i64 (load-u64 ops 160))
        (a1 i64 (load-u64 ops 168))
        (a2 i64 (load-u64 ops 176))
        (r i64 0))
    (cond
      ((= act 0)
       (if (!= (bit-and a2 1) 0) (call-leaf seq_in regs ops 16))
       (if (!= (bit-and a2 2) 0) (call-leaf ufx_halt regs))
       (return 0))
      ((= act 1)
       (if (= a1 0)
         (set! r (call-leaf blk_read_4k a0 blk))
         (progn
           (if (or (< a2 0) (> a2 (- 16416 4096))) (return -1))
           (slice-sub b heap (+ 346640 a2) 4096)
           (set! r (call-leaf blk_read_4k a0 b)))))
      ((and (>= act 2) (<= act 5))
       (slice-sub frame heap 346640 16416)
       (return (call-leaf ops_check act frame kb regs ops)))
      ((or (= act 6) (= act 7))
       (slice-sub frame heap 346640 16416)
       (return (call-leaf ops_digest act frame kb ops aux regs)))
      ((= act 8) (return (call-leaf ops_space heap blk ops regs spaces)))
      ((= act 9)
       (if (u> a0 32768) (return -1))
       (slice-sub ck heap 313872 a0)
       (set! r (call-leaf apply_checkpoint ck)))
      ((= act 10) (return (call-leaf ops_publish ops aux regs)))
      ((= act 11)
       (if (!= (call-leaf verify_policy_view) 0) (set! r (if (!= (call-leaf rebuild_sp3_index) 0) 1 0))))
      ((= act 12) (return (call-leaf ops_recv ops blk)))
      ((= act 13)
       (call-leaf files_reply (load-u64 ops 64) (bit-and a0 0xffff) (bit-and a1 0xffff) a2 (load-u64 ops 72) 0 0 0 0 0)
       (return 1))
      ((= act 14) (set! r (call-leaf sys 20 a0 0x10e a1)))
      (else (return -1)))
    (put-u64! ops 184 r)
    (return 1)))

;; Run ufs_v21_ops_step to its end; returns the int in m[20]. aux is the read target (mode 1) or the seed buffer (mode 3).
(def ufx_ops_run ((v21 (slice u8 mut)) (heap (slice u8 mut)) (kb (slice u8 mut)) (blk (slice u8 mut))
                  (ops (slice u8 mut)) (aux (slice u8 mut)) (regs (slice u8 mut)) (spaces (slice u8))) -> i64
  (let ((more i64 1))
    (while (= more 1)
      (set! more (call-leaf ops_fx (call-leaf ufs_v21_ops_step v21 heap kb blk ops aux) heap kb blk ops aux regs spaces)))
    (if (< more 0) (call-leaf dev_fault regs))
    (return (call-leaf int32 (load-u64 ops 160)))))

;; ---- RPC admission, authorization and dispatch (ufs_rpc_handle_step) ----

;; Start a run from the received IPC words: takes the request page, then clears m[] and fills it.
(def ufx_rpc_begin ((ctx (slice u8 mut)) (regs (slice u8)) (req_pg (slice u8 mut)) (msg i64) (rdx i64) (pva i64)
                    (sgen i64) (rtok i64)) -> i64
  (if (or (< (len ctx) 4528) (< (len regs) 248)) (return -1))
  (if (!= pva 0) (call-leaf page_take req_pg pva))
  (slice-memset! ctx 0 0 256)
  (put-u64! ctx 8 msg)
  (put-u64! ctx 16 rdx)
  (put-u64! ctx 24 (if (!= pva 0) 1 0))
  (put-u64! ctx 32 sgen)
  (put-u64! ctx 40 rtok)
  (put-u64! ctx 48 (field-get UfxRegs store_halted regs 0))
  (put-u64! ctx 56 (field-get UfxRegs sb_seq regs 0))
  (put-u64! ctx 64 (field-get UfxRegs sp3_nkeys regs 0))
  (put-u64! ctx 72 (call-leaf slice_addr req_pg))
  (return 0))

;; Perform action 1: copy the kernel's ticket snapshot into req.prov, only for this request's caller domain and generation.
(def- rpc_prov ((ctx (slice u8 mut)) (regs (slice u8 mut))) -> i64
  (if (< (len ctx) 4528) (return 0))
  (slice-sub pv regs (offsetof UfxSvc dig) (sizeof UfxProv))
  (if (!= (call-leaf sys 20 9 (load-u64 ctx 40) 0x40100400) 0) (return 0))
  (call-leaf copy_from_addr pv 0x40100400)
  (if (or (!= (field-get UfxProv caller_id pv 0) (field-get UfxReq src ctx 368))
          (!= (field-get UfxProv caller_gen pv 0) (load-u64 ctx 32)))
    (return 0))
  (call-leaf cp ctx (+ 368 (offsetof UfxReq prov)) pv 0 (sizeof UfxProv))
  (return 1))

;; Perform action 2: look up the caller's grant on Space sid and start the visibility fold from its sinks. Returns
;; valid(63) | sink_mask << 32 | op_mask, or 0 without a grant.
(def- rpc_take_grant ((ctx (slice u8 mut)) (regs (slice u8 mut)) (sid i64)) -> i64
  (if (< (len ctx) 4528) (return 0))
  (slice-sub row regs (offsetof UfxSvc dig) (sizeof UfxGrant))
  (slice-memset! ctx 464 0 (sizeof UfxFold))
  (if (= (call-leaf rpc_grant (field-get UfxReq src ctx 368) sid row) 0) (return 0))
  (let ((sinks i64 (field-get UfxGrant sink_mask row 0)))
    (field-put! UfxFold sinks ctx 464 sinks)
    (return (bit-or (field-get UfxGrant op_mask row 0) (bit-or (shl sinks 32) (shl 1 63))))))

;; Perform action 0: an error reply (then exit after a V2.1 device fault), a success reply or a refusal.
(def- rpc_done ((ctx (slice u8 mut)) (rep_pg (slice u8)) (regs (slice u8))) -> i64
  (if (or (< (len ctx) 4528) (< (len regs) 248)) (return -1))
  (let ((kind i64 (load-u64 ctx 160))
        (a1 i64 (load-u64 ctx 168))
        (a2 i64 (load-u64 ctx 176))
        (rtok i64 (field-get UfxReq rtok ctx 368))
        (op i64 (field-get UfxReq op ctx 368))
        (oid i64 (field-get UfxReq op_id ctx 368))
        (desc i64 0))
    (cond
      ((= kind 1)
       (call-leaf files_reply rtok op (bit-and a1 0xffff) 0 oid 0 0 0 0 0)
       (if (and (!= a2 0) (!= (field-get UfxRegs v21_mode regs 0) 0)) (call-leaf sys 16 24 0 0)))
      ((= kind 2)
       (let ((n i64 (bit-and a2 0xffff)))
         (if (> n (len rep_pg)) (return -1))
         (if (!= (load-u64 ctx 152) 0)
           (set! desc (call-leaf afs_desc op (field-get UfxFold cls ctx 464) (field-get UfxFold fgn ctx 464)
                                 (field-get UfxFold sinks ctx 464))))
         (call-leaf files_reply rtok op 0 a1 oid n (call-leaf slice_addr rep_pg) (load-u64 ctx 144) desc 1)))
      ((= kind 3)
       (slice-sub req ctx 368 (sizeof UfxReq))
       (call-leaf files_fsm 2 (call-leaf slice_addr req) 0 0 0 0 0 0 (bit-and a1 0xffffffff) 0)))
    (return 0)))

;; Perform action 10: build the pubop and hand it to the publication FSM (0: create or write, 1: delete, 2: snapshot).
;; files_fsm also answers the client, so the run ends here.
(def- rpc_publish ((core (slice u8 mut)) (ctx (slice u8 mut)) (rep_pg (slice u8)) (commit_addr i64)
                   (regs (slice u8 mut)) (op (slice u8 mut))) -> i64
  (if (or (< (len ctx) 4528) (< (len op) 56) (< (len core) 156936)) (return -1))
  (let ((kind i64 (load-u64 ctx 160))
        (a1 i64 (load-u64 ctx 168))
        (a2 i64 (load-u64 ctx 176))
        (rlen i64 0) (rep i64 0) (cid i64 0) (n i64 0) (meta i64 0) (mlen i64 0) (del i64 0)
        (self i64 (call-leaf slice_addr ctx)))
    (slice-memset! op 0 0 (sizeof UfxPubop))
    (field-put! UfxPubop kind op 0 2)
    (field-put! UfxPubop rtype op 0 2)
    (field-put! UfxPubop sid op 0 3)
    (field-put! UfxPubop meta_pl op 0 commit_addr)
    (cond
      ((= kind 0)
       (if (or (u>= a1 200) (u> a2 4008)) (return -1))
       (let ((oo i64 (+ (offsetof UfxCoreHead objs) (* a1 376))))
         (set! mlen (field-get UfxObj meta_len core oo))
         (set! meta (+ (+ (call-leaf slice_addr core) oo) (offsetof UfxObj meta))))
       (set! rlen (load-u16 ctx 152))
       (set! n a2)
       (set! cid (+ self 488))
       (if (> mlen 360) (return -1))
       (if (!= a2 0) (field-put! UfxPubop kind op 0 1))
       (field-put! UfxPubop blob op 0 (+ self 520))
       (field-put! UfxPubop blob_len op 0 a2)
       (field-put! UfxPubop blob_cid op 0 cid))
      ((= kind 1) (set! del a1))
      (else
       (let ((ml i64 (bit-and a1 0xffffffff)))
         (if (> ml 256) (return -1))
         (field-put! UfxPubop meta_len op 0 ml))
       (field-put! UfxPubop kind op 0 3)
       (field-put! UfxPubop rtype op 0 6)
       (set! rlen (bit-and a2 0xffff))))
    (if (> rlen (len rep_pg)) (return -1))
    (if (or (= kind 0) (and (u> kind 1) (!= a2 0))) (set! rep (call-leaf slice_addr rep_pg)))
    (if (u<= kind 1)
      (progn
        (slice-sub sp3 core (offsetof UfxCoreHead sp3) (sizeof UfxSpace))
        (call-leaf space_advance 3 regs sp3)
        (field-put! UfxPubop meta_len op 0 (bit-and (call-leaf enc_commit meta mlen del) 0xffffffff))))
    (call-leaf files_fsm 1 (+ self 368) (call-leaf slice_addr op) cid n meta rlen rep 0 0)
    (return 0)))

;; Perform actions 3 (request label, snapshot name, index lower bound) and 11 (SpaceEpoch snapshot, consent mint).
(def- rpc_parse ((act i64) (ctx (slice u8 mut)) (req_pg (slice u8)) (keys (slice u8)) (regs (slice u8))) -> i64
  (if (or (< (len ctx) 4528) (< (len regs) 248)) (return -1))
  (let ((a0 i64 (load-u64 ctx 160))
        (a1 i64 (load-u64 ctx 168))
        (po i64 (- (field-get UfxReq pl ctx 368) (call-leaf slice_addr req_pg)))
        (r i64 0))
    (cond
      ((and (= act 3) (u> a0 1)) (set! r (call-leaf afs_idx_lower keys (field-get UfxRegs sp3_nkeys regs 0) a1)))
      ((= act 3)
       (set! po (+ po (if (= a0 0) 20 12)))
       (if (= (call-leaf fits req_pg po a1) 0) (return -1))
       (slice-sub nm req_pg po a1)
       (if (= a0 0) (set! r (call-leaf afs_label_ok nm)) (set! r (call-leaf afs_name_ok nm))))
      ((= a0 0) (set! r (call-leaf sys 20 7 2 0)))
      (else
       (if (= (call-leaf fits req_pg po 96) 0) (return -1))
       (slice-sub ticket req_pg po 96)
       (call-leaf copy_to_addr 0x40100800 ticket)
       (set! r (call-leaf sys 20 1 0x40100800 0))))
    (put-u64! ctx 184 r)
    (return 1)))

;; Perform actions 4 (object check) and 5 (effective policy, fold or visible count) on 88 B of object metadata.
(def- rpc_policy ((act i64) (core (slice u8)) (ctx (slice u8 mut))) -> i64
  (if (< (len ctx) 4528) (return -1))
  (let* ((a0 i64 (load-u64 ctx 160))
         (a1 i64 (load-u64 ctx 168))
         (a2 i64 (load-u64 ctx 176))
         (off i64 (if (= act 4) a0 a2)))
    (slice-sub fold ctx 464 (sizeof UfxFold))
    (if (and (= act 5) (u> a0 1))
      (progn (let ((n i64 (call-leaf rpc_count a1 a2 fold))) (put-u64! ctx 184 n)) (return 1)))
    (if (= (call-leaf fits core off 88) 0) (return -1))
    (slice-sub meta core off 88)
    (cond
      ((= act 4) (put-u64! ctx 184 (call-leaf rpc_obj_check a1 meta (bit-and a2 0xffff) (shr a2 16))))
      ((= a0 0) (slice-sub eff ctx 112 32) (call-leaf rpc_eff_policy a1 meta eff))
      (else (call-leaf rpc_fold_add a1 meta fold)))
    (return 1)))

;; Perform one ufs_rpc_handle_step action.
(def- rpc_fx ((act i64) (core (slice u8 mut)) (ctx (slice u8 mut)) (req_pg (slice u8)) (rep_pg (slice u8 mut))
              (keys (slice u8)) (commit_addr i64) (regs (slice u8 mut)) (op (slice u8 mut))) -> i64
  (if (< (len ctx) 4528) (return -1))
  (let ((a0 i64 (load-u64 ctx 160))
        (a1 i64 (load-u64 ctx 168))
        (a2 i64 (load-u64 ctx 176))
        (r i64 0))
    (cond
      ((= act 0) (return (call-leaf rpc_done ctx rep_pg regs)))
      ((= act 1) (set! r (call-leaf rpc_prov ctx regs)))
      ((= act 2) (set! r (call-leaf rpc_take_grant ctx regs a0)))
      ((or (= act 3) (= act 11)) (return (call-leaf rpc_parse act ctx req_pg keys regs)))
      ((or (= act 4) (= act 5)) (return (call-leaf rpc_policy act core ctx)))
      ((= act 6) (set! r (call-leaf rpc_mutate_ok ctx)))
      ((= act 7)
       (let ((cap i64 (load-u32 ctx 152)))
         (if (or (= (call-leaf fits core a0 32) 0) (= (call-leaf fits rep_pg a2 cap) 0)) (return -1))
         (slice-sub cid core a0 32)
         (slice-sub dst rep_pg a2 cap)
         (set! r (call-leaf blob_read regs cid a1 dst))))
      ((= act 8)
       (slice-sub req ctx 368 (sizeof UfxReq))
       (set! r (call-leaf int32 (call-leaf files_fsm 0 (call-leaf slice_addr req) 0 0 0 0 0 0 (bit-and a0 0xffffffff) 0))))
      ((= act 9)
       (slice-sub cid regs (offsetof UfxSvc dig) 32)
       (if (u> a0 4008) (return -1))
       (call-leaf digest_at ctx 520 a0 cid 1)
       (call-leaf cp ctx 488 cid 0 32)
       (return 1))
      ((= act 10) (return (call-leaf rpc_publish core ctx rep_pg commit_addr regs op)))
      (else (return -1)))
    (put-u64! ctx 184 r)
    (return 1)))

;; Run ufs_rpc_handle_step to its end for one client request.
(def ufx_rpc_run ((core (slice u8 mut)) (ctx (slice u8 mut)) (req_pg (slice u8)) (rep_pg (slice u8 mut))
                  (keys (slice u8)) (commit (slice u8 mut)) (regs (slice u8 mut)) (op (slice u8 mut))) -> i64
  (let ((more i64 1) (commit_addr i64 (call-leaf slice_addr commit)))
    (while (= more 1)
      (set! more (call-leaf rpc_fx (call-leaf ufs_rpc_handle_step core ctx req_pg rep_pg keys commit)
                            core ctx req_pg rep_pg keys commit_addr regs op)))
    (if (< more 0) (call-leaf dev_fault regs))
    (return 0)))
