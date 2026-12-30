;;; ext/db_mobile/core/adm_store_posix_s.als -- The POSIX storage adapter of AlienDB Mobile: every function of adm_store.h, over
;;; the C library of Linux, Android, iOS and macOS. See docs/designs/db/alien-db-mobile-storage-design.md.
;;;
;;; A parameter of an extern-c that takes an address as i64 names what C sees there: _p8, _pu32, _pu64 or _pi64 for an integer of
;;; that width and _ps for a record of the C library. On a typed pointer the suffix says what type the callee reads. The names
;;; are for readers: the c_core_suite check of these declarations lists each conversion from its own table.
;;;
;;; This file is not a complete leaf by itself. adm_posix_kit.aln beside it makes one source for each target from it:
;;; - $NAME is an ABI number of the target: a flag, an errno, an offset or a size. A build for a device compares every number with the
;;;   headers of its own target before it links the object.
;;; - ($ "text") is the address of a constant C string, and ($off "text") its offset among all of them.
;;; - A line ";; [if FLAG]" starts a part that only targets with FLAG get, up to ";; [end]".
;;;
;;; Policy lives in adm_store_posix_leaf_s.aln and lib/db_mobile/adm_store_leaf_s.aln; this file makes the calls. An address in C
;;; memory is an i64. A stack object can't be stored in a record, so an operation with large buffers owns one heap frame, and a
;;; frame that can't be allocated fails the operation before it changes a file.
;;;
;;; Build: --alien-s --hidden --allow-extern-c --allow-static-mut --verify-ir.

;; ---- C library ----

(extern-c c_errno_loc () -> i64 "$ERRNO_FN")
(extern-c c_open ((path_p8 i64) (flags i64) (mode i64)) -> i32 "open" :variadic 2)
(extern-c c_openat ((dir i64) (name_p8 i64) (flags i64) (mode i64)) -> i32 "openat" :variadic 3)
(extern-c c_close ((fd i64)) -> i32 "close")
(extern-c c_read ((fd i64) (p (ptr u8 mut)) (n u64)) -> i64 "read")
(extern-c c_pread ((fd i64) (p (ptr u8 mut)) (n u64) (off i64)) -> i64 "pread")
(extern-c c_pwrite ((fd i64) (p_p8 i64) (n u64) (off i64)) -> i64 "pwrite")
(extern-c c_fsync ((fd i64)) -> i32 "fsync")
(extern-c c_ftruncate ((fd i64) (n i64)) -> i32 "ftruncate")
(extern-c c_fchmod ((fd i64) (mode i64)) -> i32 "fchmod")
(extern-c c_flock ((fd i64) (op i64)) -> i32 "flock")
(extern-c c_stat ((path_p8 i64) (st (ptr u64 mut))) -> i32 "stat")
(extern-c c_fstat ((fd i64) (st (ptr u64 mut))) -> i32 "fstat")
(extern-c c_fstatat ((dir i64) (name_p8 i64) (st (ptr u64 mut)) (flags i64)) -> i32 "fstatat")
(extern-c c_fstatvfs ((fd i64) (v (ptr u64 mut))) -> i32 "fstatvfs")
(extern-c c_mkdirat ((dir i64) (name_p8 i64) (mode i64)) -> i32 "mkdirat")
(extern-c c_unlinkat ((dir i64) (name_p8 i64) (flags i64)) -> i32 "unlinkat")
(extern-c c_renameat ((from i64) (a_p8 i64) (to i64) (b_p8 i64)) -> i32 "renameat")
(extern-c c_mmap ((at_p8 i64) (n u64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64 "mmap")
(extern-c c_munmap ((p_p8 i64) (n u64)) -> i32 "munmap")
(extern-c c_madvise ((p_p8 i64) (n u64) (advice i64)) -> i32 "madvise")
(extern-c c_mincore ((p_p8 i64) (n u64) (v (ptr u8 mut))) -> i32 "mincore")
(extern-c c_getpid () -> i32 "getpid")
(extern-c c_malloc ((n u64)) -> i64 "malloc")
(extern-c c_calloc ((k u64) (n u64)) -> i64 "calloc")
(extern-c c_free ((p_p8 i64)) -> void "free")
(extern-c c_memcpy ((d_p8 i64) (s_p8 i64) (n u64)) -> i64 "memcpy")
(extern-c c_memset ((d_p8 i64) (v i64) (n u64)) -> i64 "memset")
(extern-c c_strlen ((s_p8 i64)) -> i64 "strlen")
(extern-c c_strndup ((s_p8 i64) (n u64)) -> i64 "strndup")
(extern-c c_strnlen ((s_p8 i64) (n u64)) -> i64 "strnlen")
(extern-c c_strchr ((s_p8 i64) (c i64)) -> i64 "strchr")
(extern-c c_strcmp ((a_p8 i64) (b_p8 i64)) -> i32 "strcmp")
(extern-c c_mutex_init ((m_ps i64) (attr_ps i64)) -> i32 "pthread_mutex_init")
(extern-c c_mutex_destroy ((m_ps i64)) -> i32 "pthread_mutex_destroy")
(extern-c c_mutex_lock ((m_ps i64)) -> i32 "pthread_mutex_lock")
(extern-c c_mutex_unlock ((m_ps i64)) -> i32 "pthread_mutex_unlock")
;; [if datasync]
(extern-c c_fdatasync ((fd i64)) -> i32 "fdatasync")
;; [end]
;; [if getrandom]
(extern-c c_getrandom ((p (ptr u8 mut)) (n u64) (flags i64)) -> i64 "getrandom")
;; [end]
;; [if arc4]
(extern-c c_arc4random_buf ((p_p8 i64) (n u64)) -> void "arc4random_buf")
;; [end]
;; [if fadvise]
(extern-c c_fadvise ((fd i64) (off i64) (n i64) (advice i64)) -> i32 "posix_fadvise")
;; [end]
;; [if getdents]
(extern-c c_lseek ((fd i64) (off i64) (whence i64)) -> i64 "lseek")
(extern-c c_syscall ((nr i64) (fd i64) (p i64) (n i64)) -> i64 "syscall" :variadic 1)
;; [end]
;; [if readdir]
(extern-c c_dup ((fd i64)) -> i32 "dup")
(extern-c c_fdopendir ((fd i64)) -> i64 "fdopendir")
(extern-c c_rewinddir ((d_ps i64)) -> void "rewinddir")
(extern-c c_readdir ((d_ps i64)) -> i64 "readdir")
(extern-c c_closedir ((d_ps i64)) -> i32 "closedir")
;; [end]
;; [if apple]
(extern-c c_fcntl ((fd i64) (cmd i64) (arg i64)) -> i32 "fcntl" :variadic 2)
(extern-c c_setxattr ((path_p8 i64) (name_p8 i64) (v (ptr u8 mut)) (n u64) (pos i64) (opts i64)) -> i32 "setxattr")
(extern-c c_sysctl ((name_p8 i64) (old (ptr u8 mut)) (n (ptr u64 mut)) (new_p8 i64) (newlen u64)) -> i32 "sysctlbyname")
(extern-c adm_apple_s_path_status ((path_p8 i64)) -> i64 "adm_apple_s_path_status")
(extern-c adm_apple_s_backup_plist ((out (ptr u8 mut)) (cap i64)) -> i64 "adm_apple_s_backup_plist")
(extern-c adm_apple_s_boot_id ((out_p8 i64) (cap i64) (raw (ptr u8 mut)) (n i64)) -> i64 "adm_apple_s_boot_id")
(extern-c adm_codec_s_cpu ((hw i64)) -> i64 "adm_codec_s_cpu")
;; [end]
;; [if device]
(extern-c c_proc_memory () -> i64 "os_proc_available_memory")
(extern-c adm_apple_s_memory ((avail u64)) -> u64 "adm_apple_s_memory")
;; [end]

;; ---- Codec and policy leaves ----

(extern-c adm_encode_name ((raw_p8 i64) (out_p8 i64) (cap i64)) -> i32 "adm_encode_name")
(extern-c adm_durability_valid ((mode i64) (cls i64)) -> i32 "adm_durability_valid")
(extern-c adm_admk_encode ((rec_p8 i64) (out_p8 i64) (cap i64) (n_p8 i64)) -> i32 "adm_admk_encode")
(extern-c adm_admt_encode ((rec_p8 i64) (out_p8 i64) (cap i64) (n_p8 i64)) -> i32 "adm_admt_encode")
(extern-c adm_admd_encode ((rec_p8 i64) (out_p8 i64) (cap i64) (n_p8 i64)) -> i32 "adm_admd_encode")
(extern-c adm_admf_encode ((rec_p8 i64) (out_p8 i64) (cap i64) (n_p8 i64)) -> i32 "adm_admf_encode")
(extern-c adm_admk_decode ((p_p8 i64) (n i64) (id_p8 i64) (enc_p8 i64) (rec_p8 i64)) -> i32 "adm_admk_decode")
(extern-c adm_admt_decode ((p_p8 i64) (n i64) (id_p8 i64) (enc_p8 i64) (rec_p8 i64)) -> i32 "adm_admt_decode")
(extern-c adm_admd_decode ((p_p8 i64) (n i64) (id_p8 i64) (enc_p8 i64) (rec_p8 i64)) -> i32 "adm_admd_decode")
(extern-c adm_admf_decode ((p_p8 i64) (n i64) (id_p8 i64) (enc_p8 i64) (rec_p8 i64)) -> i32 "adm_admf_decode")
(extern-c adm_admn_slot_header ((p_p8 i64) (n i64) (hdr_p8 i64)) -> i32 "adm_admn_slot_header")
(extern-c adm_hc_crc32c_hw ((p_p8 i64) (n i64)) -> u32 "adm_hc_crc32c_hw")
(extern-c adm_hc_parse_mountinfo_class ((text_p8 i64) (n i64) (major u64) (minor u64)) -> u32 "adm_hc_parse_mountinfo_class")

(extern-c adm_s_adme_log_hdr_valid ((p_p8 i64) (n i64) (crc i64)) -> i64 "adm_s_adme_log_hdr_valid")
(extern-c adm_s_admn_fast_pair_decide ((g_p8 i64) (gn i64) (o_p8 i64) (on i64) (other i64)) -> i64 "adm_s_admn_fast_pair_decide")
(extern-c adm_s_adrs_prefetch_targets ((p_p8 i64) (n i64) (size i64) (out_pu64 i64)) -> i64 "adm_s_adrs_prefetch_targets")
(extern-c adm_s_boot_id_op ((d_p8 i64) (dn i64) (s_p8 i64) (sn i64) (mode i64) (flag i64)) -> i64 "adm_s_boot_id_op")
(extern-c adm_s_check_io_span ((off i64) (n i64)) -> i64 "adm_s_check_io_span")
(extern-c adm_s_create_check_editions ((p_p8 i64) (n i64) (cnt i64)) -> i64 "adm_s_create_check_editions")
(extern-c adm_s_destroy_plan_editions ((p_p8 i64) (n i64) (cnt i64) (cls i64) (strong i64) (mc_p8 i64)) -> i64 "adm_s_destroy_plan_editions")
(extern-c adm_s_early_flush_op ((tab_p8 i64) (tn i64) (name_p8 i64) (n i64) (seq i64) (mode i64)) -> i64 "adm_s_early_flush_op")
(extern-c adm_s_ed_flow ((q i64) (rc i64)) -> i64 "adm_s_ed_flow")
(extern-c adm_s_file_step ((h_p8 i64) (hn i64) (name_p8 i64) (n i64) (w_p8 (ptr i64 mut)) (wn i64) (rc i64)) -> i64 "adm_s_file_step")
(extern-c adm_s_fmt_log_name ((seq i64) (d_p8 i64) (n i64)) -> i64 "adm_s_fmt_log_name")
;; [if getdents]
(extern-c adm_s_getdents64_next ((p_p8 i64) (n i64) (pos i64) (out_pi64 (ptr u64 mut))) -> i64 "adm_s_getdents64_next")
;; [end]
(extern-c adm_s_hex16_encode ((p_p8 i64) (n i64) (out_p8 i64) (on i64) (prefix i64)) -> i64 "adm_s_hex16_encode")
(extern-c adm_s_inproc_lock_op ((tab_p8 i64) (tn i64) (name_p8 i64) (n i64) (mode i64)) -> i64 "adm_s_inproc_lock_op")
(extern-c adm_s_log_ledger_op ((logs_p8 i64) (ln i64) (seq i64) (active i64) (off i64) (mode i64)) -> i64 "adm_s_log_ledger_op")
(extern-c adm_s_lru_cache_op ((c_p8 i64) (cn i64) (name_p8 i64) (n i64) (mode i64) (out (ptr i64 mut))) -> i64 "adm_s_lru_cache_op")
(extern-c adm_s_open_adopt ((h_p8 i64) (hn i64) (ed_p8 i64) (en i64) (ro i64) (need i64) (probed i64) (quar i64)) -> i64 "adm_s_open_adopt")
(extern-c adm_s_open_ed_eval ((ed_p8 i64) (en i64) (mode i64) (v_pi64 i64) (out (ptr i64 mut))) -> i64 "adm_s_open_ed_eval")
(extern-c adm_s_path_norm_and_contain ((r_p8 i64) (rn i64) (rl i64) (c_p8 i64) (cn i64) (cl i64)) -> i64 "adm_s_path_norm_and_contain")
(extern-c adm_s_path_split_parent ((p_p8 i64) (n i64) (cap i64) (out (ptr i64 mut))) -> i64 "adm_s_path_split_parent")
(extern-c adm_s_prepare_plan ((h_p8 i64) (hn i64) (armed i64)) -> i64 "adm_s_prepare_plan")
(extern-c adm_s_quar_has ((tab_p8 i64) (tn i64) (name_p8 i64) (n i64) (id_p8 i64) (idn i64)) -> i64 "adm_s_quar_has")
(extern-c adm_s_quar_mark ((tab_p8 i64) (tn i64) (name_p8 i64) (n i64) (id_p8 i64) (idn i64)) -> i64 "adm_s_quar_mark")
(extern-c adm_s_root_dir_plan ((r_p8 i64) (rn i64) (c_p8 i64) (cn i64) (out (ptr i64 mut))) -> i64 "adm_s_root_dir_plan")
(extern-c adm_s_seg_prefetch_spans ((size i64) (out (ptr i64 mut))) -> i64 "adm_s_seg_prefetch_spans")
(extern-c adm_s_statvfs_avail_bytes ((avail i64) (frsize i64)) -> i64 "adm_s_statvfs_avail_bytes")
(extern-c adm_s_store_fmt_name ((d_p8 i64) (dn i64) (mode i64) (v (ptr i64 mut)) (avoid_p8 i64) (n i64)) -> i64 "adm_s_store_fmt_name")
(extern-c adm_s_store_handle_guard ((mode i64) (a_p8 i64) (an i64) (b_p8 i64) (bn i64) (v (ptr i64 mut))) -> i64 "adm_s_store_handle_guard")
(extern-c adm_s_store_policy ((mode i64) (v (ptr i64 mut)) (out_pi64 i64)) -> i64 "adm_s_store_policy")

(extern-c adm_sp_s_ancestry_step ((c_p8 i64) (cn i64) (cl i64) (r_p8 i64) (rn i64) (cont_p8 i64) (contn i64)) -> i64 "adm_sp_s_ancestry_step")
(extern-c adm_sp_s_ascend ((ids_p8 i64) (n i64) (stage i64) (d i64) (dev i64) (ino i64)) -> i64 "adm_sp_s_ascend")
;; [if linux]
(extern-c adm_sp_s_boot_take ((out_p8 i64) (cap i64) (raw_p8 i64) (n i64)) -> i64 "adm_sp_s_boot_take")
;; [end]
(extern-c adm_sp_s_comp_next ((c_p8 i64) (cn i64) (rel_p8 i64) (n i64) (pos i64)) -> i64 "adm_sp_s_comp_next")
(extern-c adm_sp_s_delete ((name_p8 i64) (n i64) (active i64) (pois i64) (wr i64) (prep i64)) -> i64 "adm_sp_s_delete")
(extern-c adm_sp_s_cstr_class ((name_p8 i64)) -> i64 "adm_sp_s_cstr_class")
(extern-c adm_sp_s_destroy_actions ((p_p8 i64) (n i64) (cnt i64) (mc_p8 i64) (mn i64) (act_p8 i64) (an i64)) -> i64 "adm_sp_s_destroy_actions")
(extern-c adm_sp_s_ed_verdict ((ed_p8 i64) (n i64) (lk i64) (size i64) (scan i64) (unr i64)) -> i64 "adm_sp_s_ed_verdict")
(extern-c adm_sp_s_eff_boot ((s_p8 i64) (n i64) (out (ptr u64 mut))) -> i64 "adm_sp_s_eff_boot")
(extern-c adm_sp_s_errno_status ((site i64) (err i64) (tab_p8 i64) (n i64)) -> i64 "adm_sp_s_errno_status")
(extern-c adm_sp_s_fault ((s_p8 i64) (n i64) (op i64) (name_p8 i64) (out_pu32 i64)) -> i64 "adm_sp_s_fault")
(extern-c adm_sp_s_fd_count ((h_p8 i64) (n i64)) -> i64 "adm_sp_s_fd_count")
(extern-c adm_sp_s_handle_state ((h_p8 i64) (n i64) (op i64)) -> i64 "adm_sp_s_handle_state")
(extern-c adm_sp_s_identity_matches ((ed_p8 i64) (n i64) (dev i64) (ino i64)) -> i64 "adm_sp_s_identity_matches")
(extern-c adm_sp_s_intent_name ((out_p8 i64) (cap i64) (b_p8 i64) (bn i64)) -> i64 "adm_sp_s_intent_name")
(extern-c adm_sp_s_io_seed ((h_p8 i64) (hn i64) (w_p8 (ptr i64 mut)) (wn i64) (rc i64)) -> i64 "adm_sp_s_io_seed")
(extern-c adm_sp_s_log_plan ((seq i64) (pin i64) (app i64) (lsn i64) (n i64) (pois i64) (wr i64)) -> i64 "adm_sp_s_log_plan")
(extern-c adm_sp_s_log_route ((app i64) (plan i64)) -> i64 "adm_sp_s_log_route")
(extern-c adm_sp_s_log_step ((logs_p8 i64) (ln i64) (idx i64) (op i64) (n i64) (lsn i64)) -> i64 "adm_sp_s_log_step")
(extern-c adm_sp_s_man_plan ((rows_p8 i64) (n i64)) -> i64 "adm_sp_s_man_plan")
(extern-c adm_sp_s_man_stat ((row_p8 i64) (rn i64) (reg i64) (size i64) (links i64) (secs i64) (nsecs i64)) -> i64 "adm_sp_s_man_stat")
(extern-c adm_sp_s_marker_rec
  ((rec_p8 i64) (rn i64) (destroy i64) (mode i64) (cls i64) (budget i64) (id_p8 i64) (idn i64) (name_p8 i64) (n i64)) -> i64 "adm_sp_s_marker_rec")
(extern-c adm_sp_s_name_dir_plan ((mode i64) (step i64) (k i64)) -> i64 "adm_sp_s_name_dir_plan")
(extern-c adm_sp_s_open_pins ((h_p8 i64) (hn i64) (w_p8 (ptr i64 mut)) (wn i64) (saw i64)) -> i64 "adm_sp_s_open_pins")
(extern-c adm_sp_s_pick ((prev i64) (i i64) (n i64) (state i64) (fd i64) (known i64)) -> i64 "adm_sp_s_pick")
(extern-c adm_sp_s_pinned_fd ((name_p8 i64) (n i64) (m0 i64) (m1 i64) (lfd i64) (lseq i64)) -> i64 "adm_sp_s_pinned_fd")
(extern-c adm_sp_s_read_bound ((reg i64) (size i64) (max i64) (cap i64) (out_pu64 i64) (got_p8 i64) (gn i64)) -> i64 "adm_sp_s_read_bound")
(extern-c adm_sp_s_record ((ed_p8 i64) (en i64) (k i64) (rs i64) (n i64) (ok i64)) -> i64 "adm_sp_s_record")
(extern-c adm_sp_s_record_decoder ((k i64) (rs i64) (n i64) (slot i64)) -> i64 "adm_sp_s_record_decoder")
(extern-c adm_sp_s_reg_stat ((site i64) (kind i64) (links i64) (size i64) (out (ptr u64 mut))) -> i64 "adm_sp_s_reg_stat")
(extern-c adm_sp_s_retire ((a_p8 i64) (n i64) (ops_p8 i64) (on i64)) -> i64 "adm_sp_s_retire")
(extern-c adm_sp_s_rows_copy ((d_p8 i64) (dn i64) (s_p8 i64) (sn i64) (n i64) (w i64)) -> i64 "adm_sp_s_rows_copy")
(extern-c adm_sp_s_vec_stat ((op i64) (kind i64) (size i64) (arg i64)) -> i64 "adm_sp_s_vec_stat")
(extern-c adm_sp_s_visit_intent ((name_p8 i64) (n i64) (tab_p8 i64) (tn i64) (st_p8 i64) (sn i64)) -> i64 "adm_sp_s_visit_intent")
(extern-c adm_sp_s_visit_list ((name_p8 i64) (n i64) (tab_p8 i64) (tn i64) (st_p8 i64) (sn i64)) -> i64 "adm_sp_s_visit_list")
(extern-c adm_sp_s_visit_scan ((name_p8 i64) (n i64) (tab_p8 i64) (tn i64) (st_p8 i64) (sn i64)) -> i64 "adm_sp_s_visit_scan")
(extern-c adm_sp_s_visit_use ((name_p8 i64) (n i64) (tab_p8 i64) (tn i64) (st_p8 i64) (sn i64)) -> i64 "adm_sp_s_visit_use")

;; ---- Memory ----

;; Typed views of an address.
(def- u8_at ((p i64)) -> (values (ptr u8 mut) i64) (return (values p 0)))
(def- u32_at ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
(def- u64_at ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- any_at ((p i64)) -> c-ptr (return p))

;; Load an unsigned byte or a bool, two bytes, an unsigned or signed 32-bit word, or a 64-bit word.
(def- ld8 ((p i64)) -> i64 (let ((a (slice u8) (slice-from-addr p 1))) (return (at a 0))))
(def- ld32 ((p i64)) -> i64 (let ((a (slice u8) (slice-from-addr p 4))) (return (load-u32 a 0))))
(def- ld16 ((p i64)) -> i64 (let ((a (slice u8) (slice-from-addr p 2))) (return (load-u16 a 0))))
(def- lds32 ((p i64)) -> i64 (return (sar (shl (call-leaf ld32 p) 32) 32)))
(def- ld64 ((p i64)) -> i64 (let ((a (slice u8) (slice-from-addr p 8))) (return (load-u64 a 0))))

;; Descriptor of the edition of handle h.
(def- ed_fd_of ((h i64)) -> i64 (return (call-leaf lds32 (+ h $H_ED_FD))))

;; Store the low bits of v.
(def- st8 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u8 mut)) (_z i64)) (call-leaf u8_at p) (ptr-put-u8! a 0 (bit-and v 255))) (return 0))
(def- st32 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (_z i64)) (call-leaf u32_at p) (ptr-put-u32! a 0 (bit-and v 4294967295))) (return 0))
(def- st64 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (_z i64)) (call-leaf u64_at p) (ptr-put-u64! a 0 v)) (return 0))

;; Copy a 64-bit word.
(def- cp64 ((d i64) (s i64)) -> i64 (return (call-leaf st64 d (call-leaf ld64 s))))

;; Address of the constant string at offset o.
(def- str_at ((o i64)) -> i64 (return (+ (table-ref p_addrs 0) o)))

;; The name "vec_staging".
(def- staging_name () -> i64 (return ($ "vec_staging")))

;; The name ".write-failed".
(def- wf_name () -> i64 (return ($ ".write-failed")))

;; Copy C string s with its NUL to d; returns the address of that NUL.
(def- copy_str ((d i64) (s i64)) -> i64
  (let ((n i64 (c_strlen s))) (c_memcpy d s (+ n 1)) (return (+ d n))))

;; Kind of file by the word of a struct stat with its mode: 1 regular, 2 a directory, else 0. And its number of links.
(def- st_kind ((w i64)) -> i64
  (let ((k i64 (bit-and (shr w $ST_MODE_S) 61440)))
    (return (cond ((= k $S_IFREG) 1) ((= k $S_IFDIR) 2) (t 0)))))
(def- st_links ((w i64)) -> i64 (return (bit-and (shr w $ST_NLINK_S) $ST_NLINK_M)))

;; ---- Faults, errno and descriptors ----

(def- errno () -> i64 (return (call-leaf ld32 (c_errno_loc))))

;; Errno that the armed fault injects into operation op on name, or 0. A NULL store has no faults.
(def- fault ((s i64) (op i64) (name i64)) -> i64 (return (adm_sp_s_fault s $S_SIZE op name 0)))

;; Take and give back the mutex of the store.
(def- lock ((s i64)) -> i64 (return (c_mutex_lock (+ s $S_MU))))
(def- unlock ((s i64)) -> i64 (return (c_mutex_unlock (+ s $S_MU))))

;; Add one to the counter at offset at of the fault hooks.
(def- count ((s i64) (at i64)) -> i64
  (let ((p i64 (+ (+ s $S_FAULTS) at))) (call-leaf st64 p (+ (call-leaf ld64 p) 1)))
  (return 0))

;; 1 when any fault is armed.
(def- armed ((s i64)) -> i64 (if (= s 0) (return 0)) (return (if (= (call-leaf ld32 (+ s (+ $S_FAULTS $F_OP))) $ADM_FAULT_NONE) 0 1)))

;; Platform errno values in the slot order of adm_sp_s_errno_status, which owns the policy of each call site.
(static-data k_errnos (array u32 17)
  ($ENOENT $ENOSPC $EDQUOT $ELOOP $ENOTDIR $EISDIR $ENXIO $EINVAL $ENOMEM $EAGAIN $EWOULDBLOCK $EOPNOTSUPP $ENOLCK $EEXIST $ESPIPE
   $EBADF $EROFS) :ro)
(def- errno_status ((site i64) (err i64)) -> i64 (return (adm_sp_s_errno_status site err (table-ref p_addrs 1) 68)))
;; The status of site for the errno of the call that just failed.
(def- failed ((site i64)) -> i64 (return (call-leaf errno_status site (call-leaf errno))))

;; Addresses of the constant strings and of that table.
(static-data p_addrs (array u64 2) ((static-addr p_strings) (static-addr k_errnos)) :ro)

;; Every open below a directory refuses a symlink; opens of files that may exist add O_NONBLOCK for FIFOs.
(def- open_nf ((dir i64) (name i64) (flags i64)) -> i64
  (return (c_openat dir name (bit-or flags (bit-or $O_CLOEXEC $O_NOFOLLOW)) 384)))
(def- open_dir_nf ((dir i64) (name i64)) -> i64 (return (call-leaf open_nf dir name (bit-or $O_RDONLY $O_DIRECTORY))))
(def- open_ro_nf ((dir i64) (name i64)) -> i64 (return (call-leaf open_nf dir name (bit-or $O_RDONLY $O_NONBLOCK))))

;; Fill st for name in dir, or for descriptor dir itself when name is 0: 0, or -1 with an errno.
(def- stat_to ((dir i64) (name i64) (st (ptr u64 mut) :borrowed)) -> i64
  (return (if (= name 0) (c_fstat dir st) (c_fstatat dir name st $AT_SYMLINK_NOFOLLOW))))

;; Kind and size of name in dir, or of descriptor dir itself when name is 0, or (minus errno, 0): what adm_sp_s_vec_stat takes. With id, the two words there get
;; the device as C converts it to 64 bits and the inode of a file that is there.
(def- stat_id ((dir i64) (name i64) (id i64)) -> (values i64 i64)
  (alloca-fixed st (array u64 18)
    (if (!= (call-leaf stat_to dir name st) 0) (return (values (- 0 (call-leaf errno)) 0)))
    (if (!= id 0)
      (progn (call-leaf st64 id (sar (shl (ptr-load-u64 st 0) $ST_DEV_S) $ST_DEV_S)) (call-leaf st64 (+ id 8) (ptr-load-u64 st 1))))
    (let ((mode i64 (ptr-load-u64 st $ST_MODE_W)) (size i64 (ptr-load-u64 st $ST_SIZE_W)))
      (return (values (call-leaf st_kind mode) size)))))
(def- stat_of ((dir i64) (name i64)) -> (values i64 i64)
  (let-mv ((kind i64) (size i64)) (call-leaf stat_id dir name 0) (return (values kind size))))

;; Open directory path, which may be a symlink unless extra has O_NOFOLLOW.
(def- open_dir ((path i64) (extra i64)) -> i64
  (return (c_open path (bit-or extra (bit-or $O_RDONLY (bit-or $O_DIRECTORY $O_CLOEXEC))) 0)))

;; Close fd unless it is negative and return result: a close error never replaces it.
(def- close_result ((fd i64) (result i64)) -> i64 (if (>= fd 0) (c_close fd)) (return result))
;; Close the descriptor in the record at p and leave -1 there.
(def- close_fd_p ((p i64)) -> i64 (call-leaf st32 p (call-leaf close_result (call-leaf lds32 p) -1)) (return 0))

;; ---- Reads, writes and flushes ----

;; [if inject]
;; Test hook in place of pwrite: (fd, name, bytes, count, offset, errno out).
(static-i64 pwrite_hook 0)
(static-data p_hook (array u64 1) ((static-addr pwrite_hook)) :ro)
;; Address of the word that holds the hook, or 0 for pwrite itself.
(def adm_test_pwrite_hook () -> i64 (attrs (visibility default)) (return (table-ref p_hook 0)))
(struct-layout WriteHook (fn (c-fn ((fd i32) (name i64) (p i64) (n u64) (off u64) (err (ptr i32 mut) :borrowed)) -> i64)))
(def- write_once ((fd i64) (name i64) (p i64) (n i64) (off i64)) -> i64
  (if (= (call-leaf ld64 (table-ref p_hook 0)) 0) (return (c_pwrite fd p n off)))
  (alloca-fixed err (array i32 1)
    (let ((h (ptr WriteHook mut) (ptr-cast (call-leaf any_at (table-ref p_hook 0)) (ptr WriteHook mut))))
      (let ((r i64 (call-fn-ptr (field-get WriteHook fn h) fd name p n off err)))
        (if (and (>= r 0) (u<= r n)) (return r))
        (call-leaf st32 (c_errno_loc) (if (and (< r 0) (!= (ptr-load-i32 err 0) 0)) (ptr-load-i32 err 0) $EIO))
        (return -1)))))
;; [end]
;; [if noinject]
(def- write_once ((fd i64) (name i64) (p i64) (n i64) (off i64)) -> i64 (return (c_pwrite fd p n off)))
;; [end]

;; Write n bytes at off, or n zeros a page at a time when buf is NULL. A failure poisons handle h, unless that is NULL. A caller
;; with a new file must still flush a torn marker.
(def- write_all ((s i64) (h i64) (fd i64) (name i64) (buf i64) (n i64) (off i64)) -> i64
  (let ((e i64 (if (= (adm_s_check_io_span off n) 0) $EOVERFLOW (call-leaf fault s $ADM_FAULT_FILE_WRITE name))) (done i64 0)
        (zeros i64 (if (= buf 0) (c_calloc 1 4096) 0)))
    (if (and (= e 0) (= (bit-or buf zeros) 0)) (set! e $ENOMEM))
    (while (and (= e 0) (u< done n))
      (let* ((left i64 (- n done))
             (p i64 (if (= buf 0) zeros (+ buf done)))
             (want i64 (if (or (!= buf 0) (< left 4096)) left 4096))
             (k i64 (call-leaf write_once fd name p want (+ off done))))
        (if (> k 0)
          (set! done (+ done k))
          (progn
            (set! e (if (= k 0) $EIO (call-leaf errno)))
            (if (and (< k 0) (= e $EINTR)) (set! e 0))))))
    (c_free zeros)
    (if (= e 0) (return 0))
    (if (!= h 0) (call-leaf st8 (+ h $H_POISONED) 1))
    (return (call-leaf errno_status 3 e))))

;; Read once at off + done, or with off -1 at the descriptor's own offset. Descriptor -2 is the random source of Linux.
(def- read_once ((fd i64) (at i64) (n i64) (off i64) (done i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf u8_at at)
    ;; [if getrandom]
    (if (= fd -2) (return (c_getrandom p n 0)))
    ;; [end]
    (if (= off -1) (return (c_read fd p n)))
    (return (c_pread fd p n (+ off done)))))

;; Read up to n bytes. Returns their count, short only at the end of the file, or a negative errno.
(def- pread_n ((fd i64) (buf i64) (n i64) (off i64)) -> i64
  (if (and (!= off -1) (= (adm_s_check_io_span off n) 0)) (return (- 0 $EOVERFLOW)))
  (let ((done i64 0))
    (while (u< done n)
      (let ((k i64 (call-leaf read_once fd (+ buf done) (- n done) off done)))
        (if (= k 0) (break))
        (if (> k 0)
          (set! done (+ done k))
          (let ((e i64 (call-leaf errno))) (if (!= e $EINTR) (return (- 0 e)))))))
    (return done)))

;; Flush a file or directory and count it. Returns 0 or the errno.
(def- flush_err ((s i64) (fd i64) (name i64) (dir i64)) -> i64
  (if (!= s 0) (call-leaf count s (if (= dir 0) $F_FILE_FLUSHES $F_DIR_FLUSHES)))
  (let ((e i64 (call-leaf fault s (if (= dir 0) $ADM_FAULT_FILE_FLUSH $ADM_FAULT_DIR_FLUSH) name)))
    (if (!= e 0) (return e)))
  (let ((e i64 $EINTR))
    (while (= e $EINTR)
      ;; [if datasync]
      (set! e (if (= (if (= dir 0) (c_fdatasync fd) (c_fsync fd)) 0) 0 (call-leaf errno)))
      ;; [end]
      ;; [if apple]
      (set! e (if (= (c_fsync fd) 0) 0 (call-leaf errno)))
      ;; [end]
      )
    (return e)))
;; The same as 0 or -1.
(def- flush_fd ((s i64) (fd i64) (name i64) (dir i64)) -> i64 (return (if (= (call-leaf flush_err s fd name dir) 0) 0 -1)))

;; Judge name in dir, or descriptor dir itself when name is 0, by the policy of site: the size that the policy publishes, or size
;; where it publishes none, and a status.
(def- reg_stat ((dir i64) (name i64) (site i64) (size i64)) -> (values i64 i64)
  (alloca-fixed st (array u64 18)
    (let ((kind i64 (call-leaf stat_to dir name st)) (rc i64 0) (n i64 size))
      (if (and (!= kind 0) (!= name 0))
        (set! rc (call-leaf failed site))
        (alloca-fixed out (array u64 1)
          (ptr-put-u64! out 0 size)
          (if (= kind 0) (set! kind (call-leaf st_kind (ptr-load-u64 st $ST_MODE_W))))
          (set! rc (adm_sp_s_reg_stat site kind (call-leaf st_links (ptr-load-u64 st $ST_NLINK_W)) (ptr-load-u64 st $ST_SIZE_W) out))
          (set! n (ptr-load-u64 out 0))))
      (return (values n rc)))))

;; Open a regular file of an edition with flags acc. Returns the descriptor or a status, and the size as in reg_stat. dirty is the
;; address of a flag that a created entry sets, even if the file is refused later. Site -1 is a manifest pin and -2 a log pin: they
;; only report -1 when the open fails.
(def- open_reg ((dir i64) (name i64) (acc i64) (site i64) (size i64) (dirty i64)) -> (values i64 i64)
  (let ((missed i64 0))
    (if (and (!= dirty 0) (!= (bit-and acc $O_CREAT) 0))
      (let-mv ((kind i64) (_z i64)) (call-leaf stat_of dir name) (set! missed (if (= kind (- 0 $ENOENT)) 1 0))))
    (let ((fd i64 (call-leaf open_nf dir name (bit-or acc $O_NONBLOCK))))
      (if (< fd 0) (return (values (if (< site 0) -1 (call-leaf failed site)) size)))
      (if (!= missed 0) (call-leaf st8 dirty 1))
      (let-mv ((n i64) (rc i64)) (call-leaf reg_stat fd 0 site size)
        (return (values (if (= rc 0) fd (call-leaf close_result fd rc)) n))))))

;; Flush a directory or a verified regular file by name: nothing else takes part in a barrier.
(def- flush_named ((s i64) (dir i64) (name i64) (is_dir i64)) -> i64
  (let ((fd i64 -1))
    (if (!= is_dir 0)
      (set! fd (call-leaf open_dir_nf dir name))
      (let-mv ((f i64) (_z i64)) (call-leaf open_reg dir name $O_RDONLY 7 0 0) (set! fd f)))
    (if (< fd 0) (return -1))
    (return (call-leaf close_result fd (call-leaf flush_fd s fd name is_dir)))))

;; Unlink name after a check of its type (section 3.2): 1 when it was there, 0 when it wasn't, else a status.
(def- safe_unlinkat ((s i64) (dir i64) (name i64) (want_dir i64)) -> i64
  (let ((e i64 (call-leaf fault s $ADM_FAULT_STAT name)))
    (if (!= e 0) (return (call-leaf errno_status 15 e))))
  (let-mv ((kind i64) (_z i64)) (call-leaf stat_of dir name)
    (if (< kind 0) (return (call-leaf errno_status 15 (- 0 kind))))
    (if (!= kind (+ want_dir 1)) (return -6)))
  (if (!= (call-leaf fault s $ADM_FAULT_UNLINK name) 0) (return -7))
  (let ((rc i64 (if (< (c_unlinkat dir name (if (= want_dir 0) 0 $AT_REMOVEDIR)) 0) (call-leaf failed 15) 0)))
    (return (if (= rc 0) 1 rc))))

;; ---- Platform: boot id, random bytes, durability class, free space ----

;; The boot id in force and its length, borrowed: the override in mode 1, unknown in mode 2, else the cached one. Unknown is
;; (0, -1), as is an override without a NUL or with a refused byte.
(def- eff_boot ((s i64)) -> (values i64 i64)
  (alloca-fixed at (array u64 1)
    (let ((n i64 (adm_sp_s_eff_boot s $S_SIZE at))) (return (values (ptr-load-u64 at 0) n)))))

;; Read a file of procfs or a device from its start: the count, or a negative number.
(def- read_path ((path i64) (buf i64) (cap i64)) -> i64
  (let ((fd i64 (c_open path (bit-or $O_RDONLY $O_CLOEXEC) 0)))
    (if (< fd 0) (return -1))
    (let ((n i64 (call-leaf pread_n fd buf cap -1))) (c_close fd) (return n))))

;; [if linux]
;; The durability classes that a root can have, without a probe.
(def adm_store_strongest_root_class () -> i64 (attrs (visibility default)) (return 2))
(def adm_apple_exclude_backup ((path i64)) -> i64 (attrs (visibility default)) (return 0))
(def adm_apple_set_protection ((path i64)) -> i64 (attrs (visibility default)) (return 0))
(def adm_apple_proc_available_memory () -> u64 (attrs (visibility default)) (return -1))
(def adm_apple_read_boot_id ((out i64) (cap i64)) -> i64 (attrs (visibility default)) (return 0))

;; 1 when the kernel's boot id is in out.
(def- read_boot_id ((out i64) (cap i64)) -> i64
  (let ((buf i64 (c_malloc 135)))
    (if (= buf 0) (return 0))
    (let* ((n i64 (call-leaf read_path ($ "/proc/sys/kernel/random/boot_id") buf 135))
           (ok i64 (if (< n 0) 0 (if (> (adm_sp_s_boot_take out cap buf n) 0) 1 0))))
      (c_free buf)
      (return ok))))
;; [end]
;; [if apple]
(def adm_store_strongest_root_class () -> i64 (attrs (visibility default)) (return 1))

;; The policy of these hooks is in adm_apple_hooks_s.als.
(def adm_apple_exclude_backup ((path i64)) -> i64 (attrs (visibility default))
  (let ((st i64 (adm_apple_s_path_status path)))
    (if (!= st 0) (return st))
    (alloca-fixed plist (array u8 61)
      (let ((n i64 (adm_apple_s_backup_plist plist 61)))
        (if (<= n 0) (return -7))
        (return (if (= (c_setxattr path ($ "com.apple.metadata:com_apple_backup_excludeItem") plist n 0 0) 0) 0 -7))))))
(def adm_apple_set_protection ((path i64)) -> i64
  (attrs (visibility default))
  (let ((st i64 (adm_apple_s_path_status path)))
    (if (!= st 0) (return st)))
  ;; [if ios]
  (let ((fd i64 (c_open path (bit-or $O_RDONLY (bit-or $O_NOFOLLOW $O_CLOEXEC)) 0)))
    (if (< fd 0) (return -7))
    ;; Class 3 is NSFileProtectionCompleteUntilFirstUserAuthentication.
    (let ((rc i64 (c_fcntl fd $F_SETPROTECTIONCLASS 3)))
      ;; [if sim]
      (if (!= rc 0)
        (let ((e i64 (call-leaf errno)))
          (if (or (= e $ENOTSUP) (= e $ENOTTY) (= e $EINVAL))
            (set! rc 0))))
      ;; [end]
      (c_close fd)
      (if (!= rc 0) (return -7))))
  ;; [end]
  (return 0))
;; [if device]
(def adm_apple_proc_available_memory () -> u64 (attrs (visibility default)) (return (adm_apple_s_memory (c_proc_memory))))
;; [end]
;; [if nodevice]
(def adm_apple_proc_available_memory () -> u64 (attrs (visibility default)) (return -1))
;; [end]
(def adm_apple_read_boot_id ((out i64) (cap i64)) -> i64 (attrs (visibility default))
  (if (< cap 0) (return 0))
  (alloca-fixed buf (array u8 129)
    (alloca-fixed n (array u64 1)
      (ptr-put-u64! n 0 129)
      (if (!= (c_sysctl ($ "kern.bootsessionuuid") buf n 0 0) 0) (return 0))
      (if (u> (ptr-load-u64 n 0) 129) (return 0))
      (return (if (= (adm_apple_s_boot_id out cap buf (ptr-load-u64 n 0)) 0) 0 1)))))
(def- read_boot_id ((out i64) (cap i64)) -> i64 (return (call-leaf adm_apple_read_boot_id out cap)))

;; Tell the codec whether the CPU has CRC32C instructions, which cores before A10 lack. Until then it uses its tables.
(def- probe_cpu () -> i64
  ;; The answer is a C int: all four bytes count.
  (alloca-fixed hw
    (array u8 4)
    (alloca-fixed n
      (array u64 1)
      (ptr-put-u64! n 0 4)
      (let ((rc i64 (c_sysctl ($ "hw.optional.armv8_crc32") hw n 0 0)))
        (adm_codec_s_cpu
          (if (and (= rc 0) (= (ptr-load-u64 n 0) 4) (!= (bit-or (bit-or (ptr-load-u8 hw 0) (ptr-load-u8 hw 1)) (bit-or (ptr-load-u8 hw 2) (ptr-load-u8 hw 3))) 0))
            1
            0)))))
  (return 0))
;; [end]

(def adm_store_init ((s i64) (root i64) (container i64)) -> i64
  (attrs (visibility default))
  (if (or (= s 0) (= root 0)) (return -1))
  (let ((rl i64 (c_strlen root))
        (cl i64 (if (= container 0) 0 (c_strlen container))))
    (if (or (= rl 0) (u>= rl 1024) (u>= cl 1024))
      (return -1))
    (c_memset s 0 $S_SIZE)
    (c_memcpy s root (+ rl 1))
    (if (> cl 0) (c_memcpy (+ s $S_CONTAINER) container (+ cl 1)))
    (if (= (adm_s_path_norm_and_contain s 1024 rl (+ s $S_CONTAINER) 1024 cl) 0)
      (progn (c_memset s 0 $S_SIZE) (return -1))))
  (if (!= (c_mutex_init (+ s $S_MU) 0) 0) (return -16))
  (call-leaf st64 (+ s $S_SCRATCH) (c_calloc 1 65584))
  (call-leaf st8 (+ s $S_BOOT_KNOWN) (call-leaf read_boot_id (+ s $S_BOOT_ID) 129))
  ;; [if apple]
  (call-leaf probe_cpu)
  ;; [end]
  (call-leaf adm_store_reset_faults s)
  (return 0))

(def adm_store_destroy ((s i64)) -> void (attrs (visibility default))
  (if (= s 0) (return))
  (c_free (call-leaf ld64 (+ s $S_SCRATCH)))
  (c_mutex_destroy (+ s $S_MU))
  (c_memset s 0 $S_SIZE)
  (return))

;; The store's slot buffer if it is free, else a new one. Both are 32 bytes of head, the slot and 16 bytes of tail.
(def adm_store_borrow_slot_buf ((s i64)) -> i64 (attrs (visibility default))
  (if (!= s 0)
    (let ((p i64 (call-leaf ld64 (+ s $S_SCRATCH))))
      (if (!= p 0)
        (progn
          (call-leaf lock s)
          (if (= (call-leaf ld8 (+ s $S_SCRATCH_USED)) 0) (call-leaf st8 (+ s $S_SCRATCH_USED) 1) (set! p 0))
          (call-leaf unlock s)
          (if (!= p 0) (return p))))))
  (return (c_malloc 65584)))
(def adm_store_release_slot_buf ((s i64) (buf i64)) -> void (attrs (visibility default))
  (if (= buf 0) (return))
  (if (!= s 0)
    (if (= buf (call-leaf ld64 (+ s $S_SCRATCH)))
      (progn
        (call-leaf lock s)
        (call-leaf st8 (+ s $S_SCRATCH_USED) 0)
        (call-leaf unlock s)
        (return))))
  (c_free buf)
  (return))

(def adm_store_reset_faults ((s i64)) -> void (attrs (visibility default))
  (if (= s 0) (return))
  (c_memset (+ s $S_FAULTS) 0 $F_SIZE)
  (call-leaf st32 (+ s (+ $S_FAULTS $F_CLASS)) -1)
  (call-leaf st64 (+ s (+ $S_FAULTS $F_SPACE)) -1)
  (return))

(def adm_store_boot_id ((s i64) (out i64) (cap i64)) -> i64
  (attrs (visibility default))
  (if (or (= s 0) (= out 0) (= cap 0))
    (return 0))
  (let-mv ((b i64) (bl i64)) (call-leaf eff_boot s)
    (return (if (= (adm_s_boot_id_op out cap b (if (> bl 0) bl 0) 1 (if (>= bl 0) 1 0)) 0) 0 1))))

(def adm_store_random_bytes ((out i64) (n i64)) -> i64 (attrs (visibility default))
  (if (= n 0) (return 0))
  (if (= out 0) (return -1))
  ;; [if arc4]
  (c_arc4random_buf out n)
  (return 0)
  ;; [end]
  ;; [if getrandom]
  (if (= (call-leaf pread_n -2 out n -1) n) (return 0))
  (return (if (= (call-leaf read_path ($ "/dev/urandom") out n) n) 0 -16))
  ;; [end]
  )

;; Class of device major:minor by the text of /proc/self/mountinfo.
(def adm_store_parse_mountinfo_class ((text i64) (major u64) (minor u64)) -> i64 (attrs (visibility default))
  (if (= text 0) (return 1))
  (return (bit-and (adm_hc_parse_mountinfo_class text (c_strlen text) major minor) 255)))

;; Copy the deepest existing directory at or above the store's root to the 1024 bytes at out: 1 and its device when there is one.
(def- find_nearest_existing_dir ((s i64) (out i64)) -> (values i64 i64)
  (let ((n i64 (- (call-leaf copy_str out s) out)))
    (alloca-fixed st (array u64 18)
      (while (> n 0)
        (if (= (c_stat out st) 0) (if (= (call-leaf st_kind (ptr-load-u64 st $ST_MODE_W)) 2) (return (values 1 (ptr-load-u64 st 0)))))
        (set! n (adm_sp_s_ancestry_step out 1024 n out n ($ "/") 1))))
    (return (values 0 0))))

;; [if linux]
;; Class of the store's device: buf holds 1024 bytes for a path and then 64 KiB for the text.
(def- mount_class ((s i64) (buf i64)) -> i64
  (let-mv ((ok i64) (dev i64)) (call-leaf find_nearest_existing_dir s buf)
    (if (= ok 0) (return 1))
    (let* ((path i64 (call-leaf ld64 (+ s (+ $S_FAULTS $F_MOUNTINFO)))) (text i64 (+ buf 1024))
           (n i64 (call-leaf read_path (if (= path 0) ($ "/proc/self/mountinfo") path) text 65536)))
      (if (or (< n 0) (>= n 65536)) (return 1))
      (return (bit-and (adm_hc_parse_mountinfo_class text (c_strnlen text n)
                         (bit-or (bit-and (shr dev 8) 4095) (bit-and (shr dev 32) 4294963200))
                         (bit-or (bit-and dev 255) (bit-and (shr dev 12) 4294967040))) 255)))))
;; [end]

(def adm_store_detect_class ((s i64)) -> i64 (attrs (visibility default))
  (if (= s 0) (return 1))
  (let ((f i64 (+ s $S_FAULTS)))
    (call-leaf count s $F_PROBES)
    (if (>= (call-leaf lds32 (+ f $F_CLASS)) 0) (return (call-leaf ld8 (+ f $F_CLASS)))))
  ;; [if linux]
  (let ((buf i64 (c_malloc 66560)))
    (if (= buf 0) (return 1))
    (let ((cls i64 (call-leaf mount_class s buf))) (c_free buf) (return cls)))
  ;; [end]
  ;; [if apple]
  (return 1)
  ;; [end]
  )

;; Free bytes of the file system of fd, or 0 when they can't be read.
(def- fd_space ((fd i64)) -> i64
  (alloca-fixed v (array u64 18)
    (if (!= (c_fstatvfs fd v) 0) (return -1))
    (if (= (ptr-load-u64 v 1) 0) (return -1))
    (return (adm_s_statvfs_avail_bytes (bit-and (ptr-load-u64 v $VFS_BAVAIL_W) $VFS_BAVAIL_M) (ptr-load-u64 v 1)))))

;; Free bytes by the borrowed fd, or else by the nearest existing directory of the root.
(def- free_space ((s i64) (fd i64)) -> i64
  (if (= s 0) (return 0))
  (let ((forced i64 (call-leaf ld64 (+ s (+ $S_FAULTS $F_SPACE))))) (if (>= forced 0) (return forced)))
  (let ((n i64 (call-leaf fd_space fd))) (if (!= n -1) (return n)))
  (let ((dir i64 (c_malloc 1024)) (own i64 -1))
    (if (= dir 0) (return 0))
    (let-mv ((ok i64) (_z i64)) (call-leaf find_nearest_existing_dir s dir)
      (if (!= ok 0) (set! own (call-leaf open_dir dir 0))))
    (c_free dir)
    (let ((n i64 (call-leaf fd_space own))) (call-leaf close_result own 0) (return (if (= n -1) 0 n)))))
(def adm_store_free_space ((s i64)) -> u64 (attrs (visibility default)) (return (call-leaf free_space s -1)))
(def adm_store_handle_free_space ((h i64)) -> u64 (attrs (visibility default))
  (if (= h 0) (return 0))
  (let ((fd i64 (call-leaf ed_fd_of h)))
    (return (call-leaf free_space (call-leaf ld64 h) (if (>= fd 0) fd (call-leaf lds32 (+ h $H_ROOT_FD)))))))

;; ---- Quarantine and lock registries (sections 6.3, 6.4) ----

(def adm_store_quar_mark ((tab i64) (over i64) (name i64) (id i64)) -> void (attrs (visibility default))
  (if (or (= tab 0) (= over 0) (= name 0) (= id 0))
    (return))
  (if (or (!= (call-leaf ld8 over) 0)
        (= (call-leaf ld8 name) 0)
        (= (call-leaf ld8 id) 0))
    (return))
  (if (!= (adm_s_quar_mark tab $QUAR_TAB name (c_strlen name) id (c_strlen id)) 0) (call-leaf st8 over 1))
  (return))
(def adm_store_quar_has ((tab i64) (over i32) (name i64) (id i64)) -> i64 (attrs (visibility default))
  (if (or (!= (bit-and over 255) 0) (= tab 0)) (return 1))
  (if (= name 0) (return 0))
  (let ((n i64 0))
    (if (!= id 0) (progn (set! n (c_strlen id)) (if (= n 0) (return 0))))
    (return (if (= (adm_s_quar_has tab $QUAR_TAB name (c_strlen name) id n) 0) 0 1))))

;; Look up (op even) or mark (op odd) name and id in registry op / 2 under the lock: 0 is data, 1 intent, 2 unmap. A NULL argument
;; reads as quarantined.
(def- quar_op ((s i64) (name i64) (id i64) (op i64)) -> i64
  (if (or (= s 0) (= name 0) (= id 0))
    (return 1))
  (let* ((tab i64 (+ (+ s $S_QUAR) (* (shr op 1) (+ $QUAR_TAB 1)))) (over i64 (+ tab $QUAR_TAB)) (r i64 1))
    (call-leaf lock s)
    (if (= (bit-and op 1) 0) (set! r (call-leaf adm_store_quar_has tab (call-leaf ld8 over) name id))
      (progn (call-leaf adm_store_quar_mark tab over name id) (set! r 0)))
    (call-leaf unlock s)
    (return r)))
(def adm_store_mark_data_quarantine ((s i64) (name i64) (id i64)) -> void (attrs (visibility default))
  (call-leaf quar_op s name id 1) (return))
(def adm_store_is_data_quarantined ((s i64) (name i64) (id i64)) -> i64 (attrs (visibility default))
  (return (call-leaf quar_op s name id 0)))
(def adm_store_mark_intent_quarantine ((s i64) (name i64) (id i64)) -> void (attrs (visibility default))
  (call-leaf quar_op s name id 3) (return))
(def adm_store_is_intent_quarantined ((s i64) (name i64) (id i64)) -> i64 (attrs (visibility default))
  (return (call-leaf quar_op s name id 2)))
(def adm_store_mark_unmap_quarantine ((s i64) (name i64) (id i64)) -> void (attrs (visibility default))
  (call-leaf quar_op s name id 5) (return))
(def adm_store_is_unmap_quarantined ((s i64) (name i64) (id i64)) -> i64 (attrs (visibility default))
  (return (call-leaf quar_op s name id 4)))

;; Take (mode 0) or release (mode 1) the in-process lock of a name.
(def- inproc_lock_op ((s i64) (name i64) (mode i64)) -> i64
  (call-leaf lock s)
  (let ((st i64 (adm_s_inproc_lock_op (+ s $S_LOCKS) $LOCK_TAB name (c_strlen name) mode)))
    (call-leaf unlock s)
    (return st)))

;; ---- Records and quarantine markers (sections 3.2, 6.4) ----

;; Read a whole file of at most max bytes, or a marker of at most cap bytes when size is 0. size and got are the addresses of the
;; file size and the byte count, or 0. A short first read needs no stat.
(def- read_bounded ((fd i64) (buf i64) (cap i64) (max i64) (size i64) (got i64)) -> i64
  (if (and (u>= cap 64) (u>= max cap))
    (let ((n i64 (call-leaf pread_n fd buf cap 0)))
      (if (< n 0) (return (call-leaf errno_status 18 (- 0 n))))
      (if (and (> n 0) (< n cap)) (return (adm_sp_s_read_bound -1 n 0 0 size got 8)))))
  (let-mv ((kind i64) (now i64)) (call-leaf stat_of fd 0)
    (if (< kind 0) (return -16))
    (let ((plan i64 (adm_sp_s_read_bound (if (= kind 1) 1 0) now max cap size got 8)))
      (if (<= plan 0) (return plan))
      (let ((n i64 (call-leaf pread_n fd buf (if (= plan 1) (call-leaf ld64 size) cap) 0)))
        (if (< n 0) (return -16))
        (if (and (!= plan 1) (= n cap))
          ;; Ask for one byte more in the place of the first one, which comes back.
          (let* ((was i64 (call-leaf ld8 buf)) (more i64 (call-leaf pread_n fd buf 1 cap)))
            (call-leaf st8 buf was)
            (if (< more 0) (return -16))
            (set! n (+ n more))))
        (if (!= got 0) (call-leaf st64 got n))
        (return 0)))))

;; Read marker or slot name into buf: 0 absent, 1 read with its length at got, 2 unreadable.
(def- read_file_bounded ((s i64) (dir i64) (name i64) (buf i64) (cap i64) (got i64)) -> i64
  (if (!= got 0) (call-leaf st64 got 0))
  (if (!= (call-leaf fault s $ADM_FAULT_REC_READ name) 0) (return 2))
  (let ((fd i64 (call-leaf open_ro_nf dir name)) (max i64 512))
    (if (< fd 0) (return (if (= (call-leaf errno) $ENOENT) 0 2)))
    (if (!= (call-leaf armed s) 0) (set! max 0))
    (return (if (= (call-leaf close_result fd (call-leaf read_bounded fd buf cap max 0 got)) 0) 1 2))))

;; Create name with n bytes of data. flush is 0 for none, 1 for a file flush after a full write, and 2 for a best-effort marker:
;; its file flush runs even after a failed write, and then the directory's. Returns a status, or 1 when only the flush failed.
(def- write_new_file ((s i64) (dir i64) (name i64) (data i64) (n i64) (flush i64)) -> i64
  (let ((st i64 (call-leaf fault s $ADM_FAULT_CREATE name)) (fd i64 0))
    (if (!= st 0) (return (call-leaf errno_status 3 st)))
    (set! fd (call-leaf open_nf dir name (bit-or (bit-or $O_CREAT $O_EXCL) (if (> flush 1) $O_WRONLY $O_RDWR))))
    (if (< fd 0) (return (call-leaf failed 3)))
    (if (!= n 0) (set! st (call-leaf write_all s 0 fd name data n 0)))
    (if (or (> flush 1) (and (= flush 1) (= st 0)))
      (if (!= (call-leaf flush_err s fd name 0) 0) (if (= st 0) (set! st 1))))
    (c_close fd)
    (if (> flush 1) (call-leaf flush_err s dir name 1))
    (return st)))

;; Compare the boot in .write-failed with the one in force: 0 the same, 1 another, 2 unknown, -1 no valid marker.
(def- read_disk_wf_boot_cmp ((s i64) (ed_fd i64) (enc i64) (id i64)) -> i64
  (let ((fr i64 (c_malloc 912)) (r i64 -1))
    (if (= fr 0) (return -1))
    (let ((buf i64 (+ fr 400)))
      (if (= (call-leaf read_file_bounded s ed_fd (call-leaf wf_name) buf 512 (+ fr 392)) 1)
        (if (u<= (call-leaf ld64 (+ fr 392)) 512)
          (if (= (adm_admf_decode buf (call-leaf ld64 (+ fr 392)) id enc fr) 0)
            (let ((known i64 (call-leaf ld8 fr)))
              (let-mv ((b i64) (bl i64)) (call-leaf eff_boot s)
                (set! r (adm_s_boot_id_op b (if (> bl 0) bl 0) (+ fr 1) (if (= known 0) 0 (c_strlen (+ fr 1))) 2
                                          (bit-or (if (>= bl 0) 1 0) (if (= known 0) 0 2))))))))))
    (c_free fr)
    (return r)))

;; Mark the edition's data as quarantined, in memory and best effort in .write-failed. The old marker goes only once its
;; replacement is encoded, so a failed allocation keeps it on disk.
(def- record_data_quarantine ((s i64) (ed_fd i64) (enc i64) (id i64)) -> i64
  (call-leaf quar_op s enc id 1)
  (if (< ed_fd 0) (return 0))
  (if (= (call-leaf read_disk_wf_boot_cmp s ed_fd enc id) 0) (return 0))
  (let ((fr i64 (c_calloc 1 912)))
    (if (= fr 0) (return 0))
    (call-leaf st8 fr (call-leaf adm_store_boot_id s (+ fr 1) 129))
    (call-leaf copy_str (+ fr $WF_ED_ID) id)
    (call-leaf copy_str (+ fr $WF_ENC_NAME) enc)
    (if (= (adm_admf_encode fr (+ fr 400) 512 (+ fr 392)) 0)
      (progn
        (call-leaf safe_unlinkat s ed_fd (call-leaf wf_name) 0)
        (call-leaf write_new_file 0 ed_fd (call-leaf wf_name) (+ fr 400) (call-leaf ld64 (+ fr 392)) 2)))
    (c_free fr)
    (return 0)))

;; Mark the edition's intent as quarantined, in memory and best effort in the empty file .intent-failed-<boot>.
(def- record_intent_quarantine ((s i64) (ed_fd i64) (enc i64) (id i64)) -> i64
  (call-leaf quar_op s enc id 3)
  (if (< ed_fd 0) (return 0))
  (let ((name i64 (c_malloc 160)))
    (if (= name 0) (return 0))
    (let-mv ((b i64) (bl i64)) (call-leaf eff_boot s)
      (if (> (adm_sp_s_intent_name name 160 b bl) 0)
        (let ((fd i64 (call-leaf open_nf ed_fd name (bit-or $O_CREAT (bit-or $O_WRONLY $O_NONBLOCK)))))
          (if (>= fd 0) (progn (c_close fd) (call-leaf flush_fd 0 ed_fd name 1))))))
    (c_free name)
    (return 0)))

;; Whether .write-failed quarantines the edition: 1 yes, 0 no such file, 2 it is there but from another boot.
(def- disk_write_failed ((s i64) (ed_fd i64) (enc i64) (id i64)) -> i64
  (let-mv ((kind i64) (_z i64)) (call-leaf stat_of ed_fd (call-leaf wf_name))
    (if (= kind (- 0 $ENOENT)) (return 0))
    (if (= kind 1) (if (= (call-leaf read_disk_wf_boot_cmp s ed_fd enc id) 1) (return 2)))
    (return 1)))

;; ---- Directory listings ----

;; Pass an entry to one of the visitors of adm_store_posix_leaf_s.aln: 0 looks for an intent marker, 1 for evidence of use, 2 lists
;; and 3 scans.
(def- visit_entry ((name i64) (n i64) (tab i64) (tn i64) (st i64) (sn i64) (visit i64)) -> i64
  (if (= visit 0) (return (adm_sp_s_visit_intent name n tab tn st sn)))
  (if (= visit 1) (return (adm_sp_s_visit_use name n tab tn st sn)))
  (if (= visit 2) (return (adm_sp_s_visit_list name n tab tn st sn)))
  (return (adm_sp_s_visit_scan name n tab tn st sn)))

;; Pass each entry of directory fd, from its first one when how has bit 2, to the visitor in the low bits of how with the table of tn bytes at tab and the state of
;; sn bytes at st. Returns 0, also when a visitor stopped with 1, or the negative result of a visitor or of a failed listing.
;; [if getdents]
(def- read_entries ((fd i64) (buf i64)) -> i64
  (let ((n i64 -1))
    (while (< n 0)
      (set! n (c_syscall $SYS_GETDENTS64 fd buf 4096))
      (if (and (< n 0) (!= (call-leaf errno) $EINTR)) (return -1)))
    (return n)))
(def- walk_dir_entries ((fd i64) (how i64) (tab i64) (tn i64) (st i64) (sn i64)) -> i64
  (if (>= how 4) (if (= (c_lseek fd 0 0) -1) (return -1)))
  (let ((buf i64 (c_malloc 4096)) (rc i64 0) (n i64 0))
    (if (= buf 0) (return -1))
    (alloca-fixed e (array u64 3)
      (while (= rc 0)
        (if (= n 0)
          (progn
            (set! n (call-leaf read_entries fd buf))
            (if (<= n 0) (progn (set! rc n) (break)))
            (ptr-put-u64! e 2 0)))
        (set! rc (adm_s_getdents64_next buf n (ptr-load-u64 e 2) e))
        (if (= rc 0) (set! n 0))
        (if (> rc 0) (set! rc (call-leaf visit_entry (+ buf (ptr-load-u64 e 0)) (ptr-load-u64 e 1) tab tn st sn (bit-and how 3))))))
    (c_free buf)
    (return (if (> rc 0) 0 rc))))
;; [end]
;; [if readdir]
(def- walk_dir_entries ((fd i64) (how i64) (tab i64) (tn i64) (st i64) (sn i64)) -> i64
  (let* ((own i64 (c_dup fd)) (dir i64 (if (< own 0) 0 (c_fdopendir own))) (rc i64 0))
    (if (= dir 0) (return (call-leaf close_result own -1)))
    (c_rewinddir dir)
    (while (= rc 0)
      (call-leaf st32 (c_errno_loc) 0)
      (let ((e i64 (c_readdir dir)))
        (if (= e 0) (progn (if (!= (call-leaf errno) 0) (set! rc -1)) (break)))
        (set! rc (call-leaf visit_entry (+ e $DIRENT_NAME) (c_strlen (+ e $DIRENT_NAME)) tab tn st sn (bit-and how 3)))))
    (c_closedir dir)
    (return (if (> rc 0) 0 rc))))
;; [end]

;; Fill the table of n bytes at rows with the names of directory fd but keep (0 for none) in rows of w bytes, whose width also
;; selects the names. Returns 0, -1 for a failed listing, -3 for a full table or -4 for a name that is too long, and their number.
(def- list_rows ((fd i64) (rewind i64) (rows i64) (n i64) (w i64) (keep i64)) -> (values i64 i64)
  (let ((st i64 (c_malloc 32)) (rc i64 -1) (k i64 0))
    (if (= st 0) (return (values -1 0)))
    (call-leaf st64 st 0) (call-leaf st64 (+ st 8) w)
    (call-leaf st64 (+ st 16) keep) (call-leaf st64 (+ st 24) (if (= keep 0) 0 (c_strlen keep)))
    (set! rc (call-leaf walk_dir_entries fd (bit-or 2 (shl rewind 2)) rows n st 32))
    (set! k (call-leaf ld64 st))
    (c_free st)
    (return (values rc k))))

;; Status of result rc of a listing that is complete or fails: a full table is out of capacity, and anything else is status bad.
(def- listed ((rc i64) (bad i64)) -> i64 (return (cond ((= rc 0) 0) ((= rc -3) -11) (t bad))))

;; 1 when an .intent-failed marker of this boot is on disk or in memory, or that can't be told (section 5 check 2).
(def- check_active_intent_quarantine ((s i64) (ed_fd i64) (enc i64) (id i64)) -> i64
  (if (!= (call-leaf adm_store_is_intent_quarantined s enc id) 0) (return 1))
  (if (!= (call-leaf fault s $ADM_FAULT_READDIR id) 0) (return 1))
  (let-mv ((b i64) (bl i64)) (call-leaf eff_boot s)
    (return (if (= (call-leaf walk_dir_entries ed_fd 4 0 0 b bl) 0) 0 1))))

;; ---- Edition classifier (section 3.2) ----

;; The manifests that an open prefetches: two descriptors, that of the lazy segment, two rows of adm_sp_s_man_plan, the plan.
;; Set the mapping, its length and its advice in handle h.
(def- set_premap ((h i64) (p i64) (n i64) (random i64)) -> i64
  (let-mv ((w (ptr u64 mut)) (_z i64)) (call-leaf u64_at (+ h $H_PREMAP)) (ptr-put-u64! w 0 p) (ptr-put-u64! w 1 n))
  (call-leaf st8 (+ h $H_PREMAP_RANDOM) random)
  (return 0))

(def- open_manifest_pref_fd ((ed_fd i64) (k i64) (rw i64) (p i64)) -> i64
  (let* ((name i64 (if (= k 0) ($ "manifest.0") ($ "manifest.1"))) (row i64 (+ (+ p $P_ROWS) (* k 40)))
         (fd i64 (if (= rw 0) -1 (call-leaf open_nf ed_fd name (bit-or $O_RDWR $O_NONBLOCK)))))
    (call-leaf st64 row (if (>= fd 0) 5 1))
    (if (< fd 0)
      (let ((e i64 (if (= rw 0) $EACCES (call-leaf errno))))
        (if (or (= e $EACCES) (= e $EROFS)) (set! fd (call-leaf open_ro_nf ed_fd name)))))
    (call-leaf st32 (+ p (* k 4)) fd)
    (if (< fd 0) (progn (call-leaf st64 row (if (= (call-leaf errno) $ENOENT) 2 0)) (return 0)))
    (alloca-fixed st (array u64 18)
      (if (= (c_fstat fd st) 0)
        (adm_sp_s_man_stat row 40 (if (= (call-leaf st_kind (ptr-load-u64 st $ST_MODE_W)) 1) 1 0) (ptr-load-u64 st $ST_SIZE_W) (call-leaf st_links (ptr-load-u64 st $ST_NLINK_W))
                           (ptr-load-u64 st $ST_MTIM_W) (ptr-load-u64 st (+ $ST_MTIM_W 1)))))
    (return 0)))

;; Ask the kernel to read a span ahead, where it can be asked.
;; [if fadvise]
(def- will_need ((fd i64) (off i64) (n i64)) -> i64 (c_fadvise fd off n $POSIX_FADV_WILLNEED) (return 0))
;; [end]
;; [if nofadvise]
(def- will_need ((fd i64) (off i64) (n i64)) -> i64 (return 0))
;; [end]

;; 1 when the first page of the mapping at p is not in memory.
(def- cold_map ((p i64)) -> i64
  (alloca-fixed v (array u8 1)
    (if (!= (c_mincore p 4096 v) 0) (return 1))
    (return (bit-xor (bit-and (ptr-load-u8 v 0) 1) 1))))

;; Open the manifests that the scan saw (bits 5 and 6 of sm) into p, and map the best segment of a lazy open into h. A cold
;; segment, or none, also reads the manifests ahead.
(def- ed_prefetch_manifest_and_seg ((ed_fd i64) (sm i64) (rw i64) (best i64) (h i64) (p i64)) -> i64
  (if (!= (bit-and sm 32) 0) (call-leaf open_manifest_pref_fd ed_fd 0 rw p))
  (if (!= (bit-and sm 64) 0) (call-leaf open_manifest_pref_fd ed_fd 1 rw p))
  (let* ((plan i64 (adm_sp_s_man_plan (+ p $P_ROWS) 80)) (none i64 (if (= (call-leaf ld8 best) 0) 1 0)) (sfd i64 -1) (n i64 0) (pm i64 -1)
         (cold i64 0) (win i64 (bit-and (shr plan 1) 1)))
    (call-leaf st64 (+ p $P_PLAN) plan)
    (if (= none 0) (let-mv ((f i64) (size i64)) (call-leaf open_reg ed_fd best $O_RDONLY 7 0 0) (set! sfd f) (set! n size)))
    (if (and (u>= n 100) (u<= n 67113060)) (set! pm (c_mmap 0 n $PROT_READ $MAP_PRIVATE sfd 0)))
    (if (!= pm -1) (set! cold (call-leaf cold_map pm)))
    (alloca-fixed sp (array i64 5)
      (if (!= cold 0) (adm_s_seg_prefetch_spans n sp))
      (if (!= (bit-or none cold) 0)
        (let ((k i64 0))
          (while (< k 2)
            (let ((fd i64 (call-leaf lds32 (+ p (* k 4))))) (if (>= fd 0) (call-leaf will_need fd 0 (if (= k win) 65536 4096))))
            (set! k (+ k 1)))))
      (if (!= (ptr-load-i64 sp 0) 0) (call-leaf will_need sfd 0 (ptr-load-i64 sp 0)))
      (if (!= (ptr-load-i64 sp 2) 0) (call-leaf will_need sfd (ptr-load-i64 sp 1) (ptr-load-i64 sp 2)))
      (if (and (= $HAS_FADVISE 1) (!= (ptr-load-i64 sp 3) 0)) (call-leaf st32 (+ p $P_SEG_FD) sfd))
      (let ((random i64 (if (= (ptr-load-i64 sp 4) 0) 0 1)))
        (if (!= random 0) (c_madvise pm n $MADV_RANDOM))
        (if (!= pm -1)
          (progn
            (call-leaf copy_str (+ h $H_PREMAP_NAME) best)
            (call-leaf set_premap h pm n random)))))
    (if (!= sfd (call-leaf lds32 (+ p $P_SEG_FD))) (call-leaf close_result sfd 0))
    (return 0)))

;; Read the likely winner whole and the header of the other manifest, then the rest of that one when the guess was wrong. pay is
;; the slot in a slot buffer, whose head holds the second header meanwhile. Returns record kind 5 or 6, or -1 for the slow path.
(def- fast_slot ((p i64) (pay i64)) -> i64
  (let* ((win i64 (bit-and (shr (call-leaf ld64 (+ p $P_PLAN)) 1) 1)) (oth i64 (call-leaf lds32 (+ p (* 4 (- 1 win))))) (hdr i64 (- pay 32))
         (has i64 (if (>= oth 0) 1 0)))
    (if (!= (call-leaf pread_n (call-leaf lds32 (+ p (* 4 win))) pay 65536 0) 65536) (return -1))
    (if (!= has 0) (if (!= (call-leaf pread_n oth hdr 32 0) 32) (return -1)))
    (let ((dec i64 (adm_s_admn_fast_pair_decide pay 32 hdr (* 32 has) has)))
      (if (< dec 0) (return -1))
      (if (= dec 0) (return (+ 5 win))))
    (c_memcpy pay hdr 32)
    (return (if (= (call-leaf pread_n oth (+ pay 32) 65504 32) 65504) (- 6 win) -1))))

;; The files of record kinds 0..4 of the record leaf, and the first log.
(static-data ed_files (array u32 6)
  (($off ".destroying") ($off ".created") ($off ".stable") ($off "manifest.0") ($off "manifest.1") ($off "log-1.adml")) :ro)
(def- ed_file ((k i64)) -> i64 (return (call-leaf str_at (table-ref ed_files k))))

;; Decode record kind dec of n bytes at b into its place in the edition; 1 when it is valid.
(def- decode_record ((dec i64) (b i64) (n i64) (enc i64) (ed i64)) -> i64
  (let ((id i64 (+ ed $E_ID)) (rc i64 -6))
    (cond ((= dec 0) (set! rc (adm_admd_decode b n id enc (+ ed $E_DESTROY))))
          ((= dec 1) (set! rc (adm_admk_decode b n id enc (+ ed $E_CREATED))))
          ((= dec 2) (set! rc (adm_admt_decode b n id enc (+ ed $E_STABLE))))
          ((= dec 3) (set! rc (adm_admn_slot_header b n (+ ed $E_SLOT0))))
          ((= dec 4) (set! rc (adm_admn_slot_header b n (+ ed $E_SLOT1)))))
    (return (if (= rc 0) 1 0))))

;; Read and judge record k of an edition, or with p the pair of prefetched manifests. A slot that the plan keeps moves into h.
;; Returns 1 for a valid record. A failed speculative read doesn't taint the slow retry.
(def- inspect_record ((s i64) (fd i64) (enc i64) (ed i64) (k0 i64) (h i64) (p i64)) -> i64
  (let* ((k i64 k0)
         (marker i64 (if (< k 3) 1 0))
         ;; A slot buffer has 32 bytes before its slot. Either buffer starts with the byte count.
         (at i64 (if (= marker 1) (c_malloc 520) (call-leaf adm_store_borrow_slot_buf (if (= p 0) 0 s))))
         (b i64 (+ at (if (= marker 1) 8 32)))
         (n i64 (if (= marker 1) 512 65536))
         (rs i64 1))
    (cond ((= at 0) (progn (set! rs 2) (if (!= p 0) (set! k -1))))
          ((!= p 0) (set! k (call-leaf fast_slot p b)))
          (t (progn (set! rs (call-leaf read_file_bounded s fd (call-leaf ed_file k) b n at)) (set! n (call-leaf ld64 at)))))
    (let* ((dec i64 (adm_sp_s_record_decoder k rs n (bit-xor marker 1)))
           (plan i64 (adm_sp_s_record ed $E_SIZE k rs n (call-leaf decode_record dec b n enc ed))))
      (cond
        ((= marker 1) (c_free at))
        ((and (!= at 0) (!= h 0) (!= plan 0))
         (let ((c i64 (+ h (if (or (= k 3) (= k 5)) $H_CACHED_M0 $H_CACHED_M1)))) (call-leaf st64 c at) (call-leaf st64 (+ c 8) n)))
        (t (call-leaf adm_store_release_slot_buf s at)))
      (return (if (= plan 1) 1 0)))))

;; Collect the evidence of use, from log-1.adml and with scan from the engine files, and let the leaf name the state.
(def- ed_settle_state ((s i64) (ed_fd i64) (ed_dir i64) (sm i64) (scan i64) (ed i64)) -> i64
  (let ((unr i64 (if (= (call-leaf fault s $ADM_FAULT_STAT ($ "log-1.adml")) 0) 0 1)) (lk i64 0) (size i64 0))
    (if (and (= unr 0) (!= (bit-and sm 128) 0))
      (let-mv ((kind i64) (n i64)) (call-leaf stat_of ed_fd ($ "log-1.adml"))
        (set! size n)
        (set! lk (cond ((= kind 1) 2) ((>= kind 0) 1) ((= kind (- 0 $ENOENT)) 0) (t 3)))))
    (if (and (= lk 2) (= size 100))
      ;; A log of exactly its header is plain only when that header is valid.
      (let* ((fr i64 (c_malloc 108)) (rs i64 (if (= fr 0) 2 (call-leaf read_file_bounded s ed_fd ($ "log-1.adml") (+ fr 8) 100 fr))))
        (if (= rs 2) (set! unr 1)
          (if (or (= rs 0) (!= (call-leaf ld64 fr) 100) (= (adm_s_adme_log_hdr_valid (+ fr 8) 100 (adm_hc_crc32c_hw (+ fr 8) 96)) 0))
            (call-leaf st8 (+ ed $E_EVIDENCE) 1)))
        (c_free fr)))
    (if (!= (call-leaf fault s $ADM_FAULT_READDIR ed_dir) 0) (set! unr 1)
      (if (!= scan 0)
        (if (< (call-leaf walk_dir_entries ed_fd 5 ed $E_SIZE 0 0) 0) (set! unr 1))))
    (call-leaf st32 ed (adm_sp_s_ed_verdict ed $E_SIZE lk size scan unr))
    (return 0)))

;; Record the identity of an edition's directory. Without one it must not keep that of an earlier descriptor.
(def- ed_identity ((fd i64) (ed i64)) -> i64
  (c_memset (+ ed $E_DEV) 0 16)
  (let-mv ((kind i64) (_z i64)) (call-leaf stat_id fd 0 (+ ed $E_DEV)) (call-leaf st8 (+ ed $E_STAT_VALID) (if (< kind 0) 0 1)))
  (return 0))

;; Read the index blocks of the retained cold segment ahead and close it. fr has room for 512 bytes of header and 16 words.
(def- prefetch_index ((p i64) (h i64) (fr i64)) -> i64
  (let ((fd i64 (call-leaf lds32 (+ p $P_SEG_FD))))
    (if (< fd 0) (return 0))
    (let* ((got i64 (call-leaf pread_n fd fr 512 80)) (blks i64 (+ fr 512)) (i i64 0)
           (n i64 (adm_s_adrs_prefetch_targets fr (if (< got 0) 0 got) (call-leaf ld64 (+ h $H_PREMAP_LEN)) blks)))
      (while (< i n)
        (call-leaf will_need fd (call-leaf ld64 (+ blks (* i 16))) (call-leaf ld64 (+ blks (+ (* i 16) 8))))
        (set! i (+ i 1)))
      (c_close fd)
      (return 0))))

;; Classify edition ed_dir of the name directory name_fd. out_fd is the address of a descriptor that gets the open edition, or 0.
;; hints has bit 0 for a lazy open and bit 1 for one that may write. With h, one scan fills that handle's caches and the mask of entries at saw. The zeroed frame has the state of
;; adm_sp_s_visit_scan, whose name of the best segment is at 40, the manifest pair at 112 and 640 bytes for prefetch_index at 224.
(def- classify_edition_internal ((s i64) (name_fd i64) (enc i64) (ed_dir i64) (ed i64) (out_fd i64) (hints i64) (h i64) (saw i64)) -> i64
  (if (!= out_fd 0) (call-leaf st32 out_fd -1))
  (if (or (= s 0)
        (< name_fd 0)
        (= enc 0)
        (= ed 0)
        (!= (adm_sp_s_cstr_class ed_dir) 1))
    (return -1))
  (c_memset ed 0 $E_SIZE)
  (c_memcpy (+ ed $E_ID) (+ ed_dir 3) 17)
  (let ((ed_fd i64 (call-leaf open_dir_nf name_fd ed_dir)) (fr i64 0) (sm i64 255)
        ;; Whether the caches of a handle may be filled: no fault may be skipped.
        (fill i64 (if (= h 0) 0 (bit-xor (call-leaf armed s) 1))))
    (if (< ed_fd 0)
      (let ((st i64 (call-leaf failed 1))) (if (= st 0) (call-leaf st32 ed 2)) (return st)))
    (set! fr (c_calloc 1 864))
    (if (= fr 0) (return (call-leaf close_result ed_fd -11)))
    (call-leaf ed_identity ed_fd ed)
    (if (and (= $FAST_SCAN 1) (= fill 1))
      (progn
        (call-leaf st64 (+ fr 32) (bit-and hints 1))
        (if (= (call-leaf walk_dir_entries ed_fd 3 (+ h $H_ENG_FILES) 2048 fr 104) 0)
          (progn
            (set! sm (call-leaf ld32 fr))
            (call-leaf cp64 (+ h $H_ENG_CNT) (+ fr 8))
            (call-leaf st8 (+ h $H_ENG_VALID) (bit-xor (call-leaf ld8 (+ fr 16)) 1)))
          (call-leaf st8 (+ fr 40) 0))))
    (if (!= saw 0) (call-leaf st32 saw sm))
    (if (!= (bit-and sm 1) 0) (call-leaf inspect_record s ed_fd enc ed 0 0 0))
    ;; An edition with a valid .destroying is closed: whoever finishes it opens it again.
    (if (= (call-leaf ld8 (+ ed $E_HAS_DESTROY)) 0)
      (let ((p i64 (+ fr 112)) (pair i64 0) (plan i64 0) (fast i64 0) (k i64 1))
        (c_memset p 255 12)
        (call-leaf st64 (+ p $P_ROWS) 2)
        (call-leaf st64 (+ p (+ $P_ROWS 40)) 2)
        (if (and (= fill 1) (= (bit-and sm 6) 6) (= (call-leaf ld8 (+ ed $E_DESTROY_UNREADABLE)) 0))
          (call-leaf ed_prefetch_manifest_and_seg ed_fd sm (bit-and hints 2) (+ fr 40) h p))
        (while (< k 3)
          (if (!= (bit-and (shr sm k) 1) 0) (call-leaf inspect_record s ed_fd enc ed k 0 0))
          (set! k (+ k 1)))
        (set! k 0)
        (set! pair (bit-and (call-leaf ld8 (+ ed $E_HAS_CREATED)) (call-leaf ld8 (+ ed $E_HAS_STABLE))))
        (set! plan (call-leaf ld64 (+ p $P_PLAN)))
        (if (and (= pair 1) (!= (bit-and plan 1) 0)) (set! fast (call-leaf inspect_record s ed_fd enc ed 3 h p)))
        ;; A manifest that may stay pinned moves into h; every other one closes.
        (while (< k 2)
          (let ((at i64 (+ p (* k 4))))
            (if (and (= fast 1) (!= (bit-and plan (shl 4 k)) 0))
              (call-leaf st32 (+ (+ h $H_M0_FD) (* k 4)) (call-leaf ld32 at))
              (call-leaf close_fd_p at)))
          (set! k (+ k 1)))
        (call-leaf prefetch_index p h (+ fr 224))
        (if (= fast 0) (while (< k 4) (call-leaf inspect_record s ed_fd enc ed (+ k 1) h 0) (set! k (+ k 1))))
        (call-leaf ed_settle_state s ed_fd ed_dir sm (bit-xor (bit-and pair fill) 1) ed)
        (if (!= out_fd 0) (progn (call-leaf st32 out_fd ed_fd) (set! ed_fd -1)))))
    (c_free fr)
    (return (call-leaf close_result ed_fd 0))))
(def adm_store_classify_edition ((s i64) (name_fd i32) (enc i64) (ed_dir i64) (ed i64)) -> i64 (attrs (visibility default))
  (return (call-leaf classify_edition_internal s name_fd enc ed_dir ed 0 0 0 0)))

;; ---- Barriers and removal (section 5) ----

;; Flush every ancestor of the root up to the container or "/", once for each class.
(def- ancestry_flush ((s i64) (cls i64)) -> i64
  (let ((want i64 (bit-and cls 255)) (at i64 (+ s $S_FLUSHED)) (done i64 0) (n i64 -1) (depth i64 0) (cur i64 0))
    (if (= want $ADM_DUR_CLASS_NONE) (return 0))
    (call-leaf lock s)
    (set! done (call-leaf ld8 at))
    (call-leaf unlock s)
    (if (or (>= done want) (= (c_strchr s 47) 0)) (return 0))
    (set! cur (c_malloc 1024))
    (if (= cur 0) (return -7))
    (while (!= n 0)
      (set! n (adm_sp_s_ancestry_step cur 1024 n s (c_strlen s) (+ s $S_CONTAINER) (c_strlen (+ s $S_CONTAINER))))
      (if (> n 0) (if (or (>= depth 32) (< (call-leaf flush_named s $AT_FDCWD cur 1) 0)) (set! n -1)))
      (if (< n 0) (break))
      (set! depth (+ depth 1)))
    (c_free cur)
    (if (!= n 0) (return -7))
    (call-leaf lock s)
    (if (< (call-leaf ld8 at) want) (call-leaf st8 at want))
    (call-leaf unlock s)
    (return 0)))

;; Delete every entry of directory fd but keep (0 for none), 64 at a time. None may be a directory, but with staging vec_staging
;; may, which is emptied and removed as soon as it is met. Its names have the second half of the 32 KiB.
(def- delete_edition_contents_except_depth ((s i64) (fd i64) (keep i64) (staging i64)) -> i64
  (let ((batch i64 (c_malloc 32768)) (at i64 0) (dir i64 fd) (n i64 0) (i i64 0) (removed i64 1) (n0 i64 0) (i0 i64 0) (removed0 i64 0) (st i64 0))
    (if (= batch 0) (return -7))
    (set! at batch)
    (while (= st 0)
      (let ((sub i64 -1) (nested i64 0))
        (if (= i n)
          (progn
            ;; A pass that removed nothing would go on for ever.
            (if (= removed 0) (progn (set! st -7) (break)))
            (let-mv ((rc i64) (k i64)) (call-leaf list_rows dir 1 at 16384 256 (if (= dir fd) keep 0))
              ;; A full batch leaves the rest to the next pass.
              (if (and (< rc 0) (!= rc -3)) (progn (set! st (if (= rc -4) -6 -7)) (break)))
              (set! n k))
            (set! i 0)
            (set! removed 0)
            (if (= n 0)
              (progn
                (if (= dir fd) (break))
                (c_close dir)
                (set! dir fd) (set! at batch) (set! n n0) (set! i i0) (set! removed removed0) (set! nested 1)))))
        (let ((name i64 (+ at (* i 256))))
          (if (and (!= (bit-and staging 255) 0) (= dir fd) (= nested 0))
            (if (= (c_strcmp name (call-leaf staging_name)) 0) (set! sub (call-leaf open_dir_nf fd name))))
          (if (>= sub 0)
            (progn
              (set! n0 n) (set! i0 i) (set! removed0 removed)
              (set! dir sub) (set! at (+ batch 16384)) (set! n 0) (set! i 0) (set! removed 1))
            (let ((r i64 (call-leaf safe_unlinkat s dir name nested)))
              (if (< r 0) (set! st r))
              (set! removed (+ removed r))
              (set! i (+ i 1)))))))
    (if (!= dir fd) (c_close dir))
    (c_free batch)
    (return st)))

(def- remove_garbage_edition ((s i64) (name_fd i64) (ed_dir i64)) -> i64
  (let ((fd i64 (call-leaf open_dir_nf name_fd ed_dir)))
    (if (< fd 0) (return (call-leaf failed 15)))
    (let ((st i64 (call-leaf close_result fd (call-leaf delete_edition_contents_except_depth s fd 0 1))))
      (if (= st 0) (set! st (call-leaf safe_unlinkat s name_fd ed_dir 1)))
      (return (if (< st 0) st 0)))))

;; List the editions of a name into cap rows of 20 bytes: a status and their number.
(def- list_editions ((s i64) (name_fd i64) (fresh i64) (dirs i64) (cap i64)) -> (values i64 i64)
  (if (!= (call-leaf fault s $ADM_FAULT_READDIR ($ "name-dir")) 0) (return (values -7 0)))
  (let-mv ((rc i64) (n i64))
    (call-leaf list_rows name_fd (bit-xor fresh 1) dirs (* cap 20) 20 0)
    (return (values (call-leaf listed rc -7) n))))

;; Walk rel below fd without following a link, and with create make what is missing. Consumes fd. Returns the last directory or
;; a status.
(def- walk_from ((fd i64) (rel i64) (create i64)) -> i64
  (let ((comp i64 (c_malloc 256)) (cur i64 fd) (n i64 (c_strlen rel)) (pos i64 0) (st i64 0))
    (if (= comp 0) (return (call-leaf close_result fd -11)))
    (while (= st 0)
      (let-mv ((kind i64) (_z i64)) (call-leaf stat_of cur 0) (if (!= kind 2) (progn (set! st -6) (break))))
      (set! pos (adm_sp_s_comp_next comp 256 rel n pos))
      (if (< pos 0) (progn (set! st -1) (break)))
      (if (= pos 0) (break))
      (let ((next i64 (call-leaf open_dir_nf cur comp)) (site i64 (+ 12 create)))
        (if (and (< next 0) (!= create 0))
          (if (= (call-leaf errno) $ENOENT)
            (if (= (if (= (c_mkdirat cur comp 448) 0) $EEXIST (call-leaf errno)) $EEXIST)
              (set! next (call-leaf open_dir_nf cur comp))
              (set! site 3))))
        (if (< next 0) (set! st (call-leaf failed site)))
        (c_close cur)
        (set! cur next)))
    (c_free comp)
    (return (if (= st 0) cur (call-leaf close_result cur st)))))

;; Open the root directory: at once where the plan allows it, else component by component from the container, "/" or the cwd.
(def- open_root_dir_nofollow ((s i64) (create i64)) -> i64
  (let ((cont i64 (+ s $S_CONTAINER)))
    (alloca-fixed rp (array i64 3)
      (let ((pk i64 (adm_s_root_dir_plan s (c_strlen s) cont (c_strlen cont) rp)))
        (if (< pk 0) (return -1))
        (if (and (!= (ptr-load-i64 rp 1) 0) (= create 0))
          (let ((fd i64 (call-leaf open_dir s (if (= (ptr-load-i64 rp 2) 0) 0 $O_NOFOLLOW))))
            (if (>= fd 0) (return fd))
            (let ((st i64 (call-leaf failed 0))) (if (!= st -7) (return st)))))
        (let ((fd i64 (call-leaf open_dir (if (= pk 0) cont (if (= pk 1) ($ "/") ($ "."))) 0)))
          (if (< fd 0) (return (if (and (= pk 0) (= create 0)) (call-leaf failed 16) -7)))
          (return (call-leaf walk_from fd (+ s (ptr-load-i64 rp 0)) create)))))))

;; ---- Edition protocols: creation (S4), preparation (section 5.2), destruction (S7 and S9) ----

;; Arguments of the ed_flow_rows requests in adm_store_leaf_s.aln, in index order.
(static-data flow_names (array u32 25)
  (($off "genesis.adms") ($off "log-1.adml") ($off "manifest.0") ($off "manifest.1") ($off ".created") ($off ".stable")
   ($off ".destroying") ($off "edition-dir") ($off "name-dir") ($off "root-dir") ($off "create-init-dir") ($off "create-stable-dir")
   ($off "unlink-torn-stable") ($off "stabilize-dir") ($off "unlink-invalid-destroying") ($off "destroying-dir")
   ($off "post-del-edition-dir") ($off "name-dir-post-rmdir") ($off "create.before_created") ($off "create.after_created")
   ($off "create.before_stable") ($off "open.after_creation_barrier") ($off "destroy.after_barrier")
   ($off "destroy.before_post_del_dirsync") ($off "destroy.before_unlink_destroying")) :ro)

;; Set up the record of a protocol at f for edition dir ("ed-" and the id) in name scope nd, with mode and class in the two bytes of
;; mc. It has no edition directory, budget or initial files yet.
(def- flow_init ((f i64) (nd i64) (dir i64) (mc i64)) -> i64
  (let-mv ((w (ptr u64 mut)) (_z i64)) (call-leaf u64_at f)
    (let ((fds i64 (call-leaf ld64 (+ nd $N_ROOT_FD))))
      (ptr-put-u64! w 0 (call-leaf ld64 nd)) (ptr-put-u64! w 1 (call-leaf ld64 (+ nd 8))) (ptr-put-u64! w 2 dir)
      ;; Descriptors: the edition's, the name directory's and the root's. A scope has the last two the other way round.
      (ptr-put-u64! w 3 (bit-or fds 4294967295)) (ptr-put-u64! w 4 (bit-or (bit-and fds 4294967295) (shl mc 32)))
      (ptr-put-u64! w 5 0) (ptr-put-u64! w 6 0)))
  (return 0))

;; Encode and create .created, .stable or .destroying (kind 4, 5 or 6), with the result of write_new_file.
(def- write_ed_marker ((f i64) (kind i64) (file i64)) -> i64
  (let ((fr i64 (c_calloc 1 800)) (st i64 0))
    (if (= fr 0) (return -11))
    (let-mv ((w (ptr u64 mut)) (_z i64)) (call-leaf u64_at f)
      ;; Word 4 has the mode in byte 4 and the class in byte 5.
      (let* ((name i64 (ptr-load-u64 w 1)) (mode i64 (bit-and (shr (ptr-load-u64 w 4) 32) 255)) (buf i64 (+ fr 288)) (len i64 (+ fr 280)))
        (set! st (adm_sp_s_marker_rec fr 280 (if (= kind 6) 1 0) mode (bit-and (shr (ptr-load-u64 w 4) 40) 255) (ptr-load-u64 w 5)
                                      (+ (ptr-load-u64 w 2) 3) 17 name (+ (c_strlen name) 1)))
        (if (= st 0)
          (set! st
            (cond
              ((= kind 6) (adm_admd_encode fr buf 512 len))
              ((= kind 5) (adm_admt_encode fr buf 512 len))
              (t (adm_admk_encode fr buf 512 len)))))
        (if (= st 0)
          (set! st (call-leaf write_new_file (ptr-load-u64 w 0) (call-leaf lds32 (+ f $W_FD)) file buf (call-leaf ld64 len)
                              (if (= mode $ADM_DUR_MODE_NONE) 0 1))))))
    (c_free fr)
    (return st)))

;; Call the step hook of the store, if there is one, with the tag of a step.
(struct-layout StepHook (fn (c-fn ((ctx i64) (tag i64) (name i64) (id i64)) -> void)) (ctx i64))
(def- call_step_hook ((s i64) (tag i64) (name i64) (id i64)) -> i64
  (if (= s 0) (return 0))
  (let ((at i64 (+ s (+ $S_FAULTS $F_STEP_HOOK))))
    (if (= (call-leaf ld64 at) 0) (return 0))
    (let ((h (ptr StepHook mut) (ptr-cast (call-leaf any_at at) (ptr StepHook mut))))
      (call-fn-ptr (field-get StepHook fn h) (field-get StepHook ctx h) tag name id)))
  (return 0))

;; Perform request op with argument a of a protocol. A request without a case fails, so it can't pass unnoticed.
(def- flow_step ((f i64) (op i64) (a i64) (sync i64)) -> i64
  (let-mv ((w (ptr u64 mut)) (_z i64)) (call-leaf u64_at f)
    (let* ((s i64 (ptr-load-u64 w 0)) (name i64 (ptr-load-u64 w 1)) (dir i64 (ptr-load-u64 w 2)) (id i64 (+ dir 3))
           (ed_fd i64 (sar (shl (ptr-load-u64 w 3) 32) 32)) (cls i64 (bit-and (shr (ptr-load-u64 w 4) 40) 255))
           (arg i64 (call-leaf str_at (table-ref flow_names a))))
      (cond ((= op 1) (progn (call-leaf call_step_hook s arg name id) (return 0)))
            ((= op 2) (return (call-leaf ancestry_flush s cls)))
            ((= op 3) (return (call-leaf flush_named s ed_fd arg 0)))
            ((and (>= op 4) (<= op 6)) (return (call-leaf flush_fd s (call-leaf lds32 (+ (+ f $W_FD) (* (- op 4) 4))) arg 1)))
            ((= op 7) (return (call-leaf safe_unlinkat s ed_fd arg 0)))
            ((= op 8) (return (call-leaf delete_edition_contents_except_depth s ed_fd arg 1)))
            ((= op 9) (progn (call-leaf close_fd_p (+ f $W_FD)) (return (call-leaf safe_unlinkat s (call-leaf lds32 (+ f (+ $W_FD 4))) dir 1))))
            ((= op 10)
             ;; Genesis, first log and manifest.0 come from the caller, and manifest.1 is an invalid slot of zeros.
             (let ((at i64 (+ (call-leaf ld64 (+ f $W_FILES)) (* a 16))))
               (return (call-leaf write_new_file s ed_fd arg (if (= a 3) 0 (call-leaf ld64 at)) (if (= a 3) 65536 (call-leaf ld64 (+ at 8))) sync))))
            ((= op 11) (return (call-leaf write_ed_marker f a arg)))
            ((= op 12) (return (if (< (call-leaf adm_store_detect_class s) cls) 1 0)))
            ((= op 13) (progn (call-leaf quar_op s name id 3) (return 0)))
            ((= op 14) (progn (call-leaf record_data_quarantine s ed_fd name id) (return 0)))
            ((= op 15) (progn (call-leaf record_intent_quarantine s ed_fd name id) (return 0)))
            ((= op 16) (return (call-leaf check_active_intent_quarantine s ed_fd name id)))))
    (return -7)))

;; Run a protocol: kind 0 checks, 1 writes an intent, 3 destroys, 4 prepares and 5 creates. adm_s_ed_flow owns the order of its
;; requests, their durability conditions and the failure policy.
(def- run_flow ((f i64) (kind i64) (flags i64)) -> i64
  (let* ((sync i64 (if (= (call-leaf ld8 (+ f $W_MODE)) $ADM_DUR_MODE_NONE) 0 1)) (rc i64 0)
         (q i64 (bit-or (shl (bit-or flags sync) 24) (shl kind 8))))
    (while (= 0 0)
      (set! q (adm_s_ed_flow q rc))
      (if (<= q 0) (return q))
      (set! rc (call-leaf flow_step f (bit-and q 255) (bit-and (shr q 8) 255) sync)))
    (return q)))

;; Run a protocol on the edition of f inside the open name directory. Only a destruction accepts an edition that is gone.
(def- open_and_run ((f i64) (kind i64) (flags i64)) -> i64
  (let ((fd i64 (call-leaf open_dir_nf (call-leaf lds32 (+ f (+ $W_FD 4))) (call-leaf ld64 (+ f $W_DIR)))))
    (if (< fd 0) (return (if (= kind 3) (call-leaf failed 15) -7)))
    (call-leaf st32 (+ f $W_FD) fd))
  (let ((st i64 (call-leaf run_flow f kind flags))) (call-leaf close_fd_p (+ f $W_FD)) (return st)))

;; The scope of a name: store, encoded name, root and name directory, and whether the name lock is held.
(def- scope_init ((nd i64) (s i64) (enc i64)) -> i64
  (let-mv ((w (ptr u64 mut)) (_z i64)) (call-leaf u64_at nd)
    (ptr-put-u64! w 0 s) (ptr-put-u64! w 1 enc) (ptr-put-u64! w 2 -1) (ptr-put-u64! w 3 0))
  (return 0))
;; Close both directories, and with them the flock, and then give the name lock back.
(def- name_dir_scope_close ((nd i64)) -> i64
  (call-leaf close_fd_p (+ nd $N_NAME_FD))
  (call-leaf close_fd_p (+ nd $N_ROOT_FD))
  (if (and (!= (call-leaf ld8 (+ nd $N_HELD)) 0) (!= (call-leaf ld64 nd) 0))
    (call-leaf inproc_lock_op (call-leaf ld64 nd) (call-leaf ld64 (+ nd 8)) 1))
  (call-leaf st8 (+ nd $N_HELD) 0)
  (return 0))

;; Lock name raw, open its directory and flock it, in the fresh scope nd; mode 0 opens, 1 creates and 2 destroys. A destroy of
;; a name that isn't there succeeds and leaves the name directory at -1.
(def- store_open_locked_name_dir ((nd i64) (raw i64) (mode i64)) -> i64
  (let* ((s i64 (call-leaf ld64 nd)) (enc i64 (call-leaf ld64 (+ nd 8))) (st i64 (adm_encode_name raw enc 241)))
    (if (!= st 0) (return st))
    (set! st (call-leaf inproc_lock_op s enc 0))
    (if (!= st 0) (return st))
    (call-leaf st8 (+ nd $N_HELD) 1)
    (let ((root_fd i64 (call-leaf open_root_dir_nofollow s (if (= mode 1) 1 0))))
      (if (< root_fd 0) (return (if (and (= mode 2) (= root_fd -3)) 0 root_fd)))
      (call-leaf st32 (+ nd $N_ROOT_FD) root_fd)
      (let ((plan i64 0) (kind i64 2))
        (if (!= mode 0) (let-mv ((k i64) (_z i64)) (call-leaf stat_of root_fd enc) (set! kind k)))
        ;; What the root directory has there: 0 a directory, 1 something else, 2 nothing, 3 unknown.
        (set! plan (adm_sp_s_name_dir_plan mode 0 (cond ((= kind 2) 0) ((>= kind 0) 1) ((= kind (- 0 $ENOENT)) 2) (t 3))))
        (if (<= plan 0) (return plan))
        (if (= plan 2)
          (if (< (c_mkdirat root_fd enc 448) 0)
            (let ((e i64 (call-leaf errno))) (if (!= e $EEXIST) (return (call-leaf errno_status 3 e)))))))
      (let ((fd i64 (call-leaf open_dir_nf root_fd enc)))
        (call-leaf st32 (+ nd $N_NAME_FD) fd)
        (if (< fd 0)
          (let ((e i64 (call-leaf errno)))
            (return (if (= mode 0) (call-leaf errno_status 0 e)
                      (adm_sp_s_name_dir_plan mode 1 (if (or (= e $ENOTDIR) (= e $ELOOP)) 0 1))))))
        (while (< (c_flock fd 6) 0)
          (let ((e i64 (call-leaf errno))) (if (!= e $EINTR) (return (call-leaf errno_status 9 e)))))
        (return 0)))))

;; Finish or remove every edition of scope nd. The frame holds the class records of 64 editions, their directory names, the plan of
;; S9, actions, operations and a protocol. S4 refuses a live edition at once and checks each inherited intent as it finishes it. S9
;; checks the unmap quarantine before it classifies, and every intent before it writes a new one.
(def- retire_editions ((nd i64) (create i64)) -> i64
  (let ((b i64 (c_calloc 1 62080)) (st i64 0) (n i64 0) (i i64 0))
    (if (= b 0) (return -11))
    (let ((s i64 (call-leaf ld64 nd)) (name i64 (call-leaf ld64 (+ nd 8))) (fd i64 (call-leaf lds32 (+ nd $N_NAME_FD)))
          (dirs i64 (+ b 60416)) (mc i64 (+ b 61696)) (act i64 (+ b 61824)) (ops i64 (+ b 61888)))
      (let-mv ((rc i64) (cnt i64)) (call-leaf list_editions s fd 0 dirs 64) (set! st rc) (if (= rc 0) (set! n cnt)))
      (if (= create 0)
        (while (< i n)
          (if (!= (call-leaf adm_store_is_unmap_quarantined s name (+ (+ dirs (* i 20)) 3)) 0) (progn (set! st -16) (break)))
          (set! i (+ i 1))))
      (set! i 0)
      (while (and (< i n) (= st 0))
        (let ((row i64 (+ b (* i $E_SIZE))))
          (set! st (call-leaf adm_store_classify_edition s fd name (+ dirs (* i 20)) row))
          (if (and (= st 0) (!= create 0)) (set! st (adm_s_create_check_editions row $E_SIZE 1))))
        (set! i (+ i 1)))
      (if (and (= st 0) (> n 0))
        (let ((bytes i64 (* n $E_SIZE)) (plan i64 (bit-xor create 1)) (pass i64 0) (end i64 0) (p i64 0))
          (while (and (< pass 2) (= plan 1))
            (set! plan (adm_s_destroy_plan_editions b bytes n (if (= pass 0) -1 (call-leaf adm_store_detect_class s))
                                                    (call-leaf adm_store_strongest_root_class) mc))
            (set! pass (+ pass 1)))
          (set! st plan)
          (if (= st 0)
            (progn
              (set! end (adm_sp_s_retire act (adm_sp_s_destroy_actions b bytes n mc 128 act 64) ops 128))
              (if (< end 0) (set! st -6))))
          (while (and (< p end) (= st 0))
            (let* ((op i64 (call-leaf ld8 (+ ops p))) (k i64 (bit-and op 63)) (dir i64 (+ dirs (* k 20))) (f i64 (+ b 62016)))
              ;; mc repeats an inherited record, but only for S9.
              (call-leaf flow_init f nd dir (call-leaf ld16 (if (= create 0) (+ mc (* 2 k)) (+ (+ b (* k $E_SIZE)) $E_DESTROY))))
              (set! st (if (= (shr op 6) 2) (call-leaf remove_garbage_edition s fd dir)
                         (call-leaf open_and_run f (shr op 6) (if (= create 0) 0 8)))))
            (set! p (+ p 1))))))
    (c_free b)
    (return st)))

;; Keep a new path out of backups, where there are any, and count the call.
(def- exclude_backup ((s i64) (what i64) (path i64)) -> i64
  (call-leaf count s $F_BACKUPS)
  (if (!= (call-leaf fault s $ADM_FAULT_BACKUP_EXCLUDE what) 0) (return -7))
  ;; [if apple]
  (if (!= (call-leaf adm_apple_exclude_backup path) 0) (return -7))
  ;; [end]
  (return 0))

;; Create an edition. The frame has room for its path at 0, the protocol at 1400, "ed-" and the id at 1456, 8 random bytes at 1480,
;; the name scope at 1488 and the encoded name at 1520.
(def adm_store_create_edition ((s i64) (raw i64) (mode0 u32) (cls0 u32) (budget i64) (files i64) (out_id i64) (id_cap u64)) -> i64
  (attrs (visibility default))
  (let ((mode i64 (bit-and mode0 255)) (cls i64 (bit-and cls0 255)) (given i64 0) (plan i64 0) (mlen i64 0) (fr i64 0) (st i64 0))
    (if (!= files 0)
      (progn
        (set! mlen (call-leaf ld64 (+ files 40)))
        (if (and (!= s 0) (!= raw 0) (!= (call-leaf ld64 files) 0) (!= (call-leaf ld64 (+ files 16)) 0) (!= (call-leaf ld64 (+ files 32)) 0))
          (set! given 1))))
    (alloca-fixed v (array i64 5)
      (ptr-put-i64! v 0 given) (ptr-put-i64! v 1 mlen)
      (ptr-put-i64! v 2 (bit-and (adm_durability_valid mode cls) 255))
      (ptr-put-i64! v 3 budget) (ptr-put-i64! v 4 mode)
      (set! plan (adm_s_store_policy 2 v 0)))
    (if (< plan 0) (return plan))
    (set! fr (c_malloc 1776))
    (if (= fr 0) (return -11))
    (let ((f i64 (+ fr 1400)) (dir i64 (+ fr 1456)) (rnd i64 (+ fr 1480)) (nd i64 (+ fr 1488)) (enc i64 (+ fr 1520)))
      (call-leaf scope_init nd s enc)
      ;; One pass, which a failure leaves early.
      (while (= 0 0)
        (set! st (adm_encode_name raw enc 241))
        (if (!= st 0) (break))
        (if (= plan 1) (if (< (call-leaf adm_store_detect_class s) cls) (progn (set! st -8) (break))))
        (set! st (call-leaf store_open_locked_name_dir nd raw 1))
        (if (= st 0) (set! st (call-leaf retire_editions nd 1)))
        (if (= st 0) (set! st (call-leaf exclude_backup s ($ "root") s)))
        (if (!= st 0) (break))
        ;; [if apple]
        (call-leaf adm_apple_set_protection s)
        ;; [end]
        (set! st (call-leaf adm_store_random_bytes rnd 8))
        (if (!= st 0) (break))
        (adm_s_hex16_encode rnd 8 dir 20 1)
        (if (!= (c_mkdirat (call-leaf lds32 (+ nd $N_NAME_FD)) dir 448) 0) (progn (set! st (call-leaf failed 3)) (break)))
        ;; [if apple]
        (let ((p i64 (call-leaf copy_str fr s)))
          (call-leaf st8 p 47)
          (set! p (call-leaf copy_str (+ p 1) enc))
          (call-leaf st8 p 47)
          (call-leaf copy_str (+ p 1) dir))
        ;; [end]
        (set! st (call-leaf exclude_backup s dir fr))
        (if (!= st 0) (break))
        (call-leaf flow_init f nd dir (bit-or mode (shl cls 8)))
        (call-leaf st64 (+ f $W_BUDGET) budget)
        (call-leaf st64 (+ f $W_FILES) files)
        (set! st (call-leaf open_and_run f 5 0))
        (if (and (= st 0) (!= out_id 0) (u> id_cap 16)) (c_memcpy out_id (+ dir 3) 17))
        (break))
      (call-leaf name_dir_scope_close nd))
    (c_free fr)
    (return st)))

(def adm_store_destroy_name ((s i64) (raw i64)) -> i64 (attrs (visibility default))
  (if (or (= s 0) (= raw 0)) (return -1))
  (let ((nd i64 (c_malloc 280)))
    (if (= nd 0) (return -11))
    (call-leaf scope_init nd s (+ nd 32))
    (let ((st i64 (call-leaf store_open_locked_name_dir nd raw 2)))
      (if (and (= st 0) (>= (call-leaf lds32 (+ nd $N_NAME_FD)) 0)) (set! st (call-leaf retire_editions nd 0)))
      (call-leaf name_dir_scope_close nd)
      (c_free nd)
      (return st))))

;; ---- Open handles (sections 3.3, 5.2, 6.2) ----

(def adm_store_handle_discard_premmap ((h i64)) -> void (attrs (visibility default))
  (if (= h 0) (return))
  (let ((p i64 (call-leaf ld64 (+ h $H_PREMAP)))) (if (!= p 0) (c_munmap p (call-leaf ld64 (+ h $H_PREMAP_LEN)))))
  (call-leaf st8 (+ h $H_PREMAP_NAME) 0)
  (call-leaf set_premap h 0 0 0)
  (return))

;; Release what an open edition owns: manifest pins, mapped segment, cached slots, engine listing and descriptor.
(def- handle_drop_products ((h i64)) -> i64
  (let ((s i64 (call-leaf ld64 h)))
    (call-leaf close_fd_p (+ h $H_M0_FD))
    (call-leaf close_fd_p (+ h $H_M1_FD))
    (call-leaf adm_store_handle_discard_premmap h)
    (call-leaf adm_store_release_slot_buf s (call-leaf ld64 (+ h $H_CACHED_M0)))
    (call-leaf adm_store_release_slot_buf s (call-leaf ld64 (+ h $H_CACHED_M1)))
    (adm_sp_s_handle_state h $H_SIZE 5)
    (call-leaf close_fd_p (+ h $H_ED_FD))
    (return 0)))

;; Pick the live edition with the frame fr of an open: its row with the flags of adm_sp_s_pick, or a status. Only the first live candidate's products stay in h.
;; Later ones are still classified, because an error among them wins.
(def- open_select_ed ((h i64) (hints i64) (fr i64)) -> i64
  (let ((s i64 (call-leaf ld64 h)) (name_fd i64 (call-leaf lds32 (+ h $H_NAME_FD))) (enc i64 (+ h $H_ENC_NAME)) (pick i64 -3) (n i64 0) (i i64 0) (st i64 0))
    (let-mv ((rc i64) (cnt i64)) (call-leaf list_editions s name_fd 1 fr 64) (set! st rc) (set! n cnt))
    (call-leaf st64 (+ fr 3232) n)
    (while (and (< i n) (= st 0))
      (let* ((first i64 (if (= pick -3) -1 0)) (ed i64 (+ fr (if (= pick -3) 1280 2224))))
        (set! st (call-leaf classify_edition_internal s name_fd enc (+ fr (* i 20)) ed (bit-and (+ h $H_ED_FD) first) hints
                            (bit-and h first) (bit-and (+ fr 3224) first)))
        (if (= st 0)
          (progn
            (set! pick (adm_sp_s_pick pick i n (call-leaf ld32 ed) (call-leaf ed_fd_of h) (call-leaf ld8 (+ ed $E_STAT_VALID))))
            (if (= pick -3) (call-leaf handle_drop_products h)))))
      (set! i (+ i 1)))
    (if (or (!= st 0) (= pick -6)) (call-leaf handle_drop_products h))
    (if (!= st 0) (return st))
    (if (= pick -3)
      (progn
        (set! i 0)
        (while (< i n)
          (if (!= (call-leaf adm_store_is_unmap_quarantined s enc (+ (+ fr (* i 20)) 3)) 0) (return -16))
          (call-leaf remove_garbage_edition s name_fd (+ fr (* i 20)))
          (set! i (+ i 1)))))
    (return pick)))

;; Record name in the table of early flushes, which the first one allocates, or take it out: 1 when it was there.
(def- early_flush ((h i64) (name i64) (rec i64)) -> i64
  (let ((tab i64 (call-leaf ld64 (+ h $H_EARLY))) (add i64 rec) (seq i64 0))
    (if (and (= tab 0) (!= add 0)) (progn (set! tab (c_calloc 448 80)) (call-leaf st64 (+ h $H_EARLY) tab)))
    (if (= tab 0) (return 0))
    (if (!= add 0) (progn (set! seq (+ (call-leaf ld64 (+ h $H_EARLY_SEQ)) 1)) (call-leaf st64 (+ h $H_EARLY_SEQ) seq)))
    (return (if (= (adm_s_early_flush_op tab 35840 name (c_strlen name) seq (if (= add 0) 1 0)) 0) 0 1))))

;; Cut a manifest to its slot size.
(def- cut_slot ((fd i64)) -> i64
  (while (< (c_ftruncate fd 65536) 0)
    (let ((e i64 (call-leaf errno))) (if (!= e $EINTR) (return (call-leaf errno_status 3 e)))))
  (return 0))
;; File of pin i: the two manifests and the first log. A branch, because --verify-ir can't follow a table index from a buffer.
(def- pin_file ((i i64)) -> i64
  (if (= i 0) (return ($ "manifest.0")))
  (return (if (= i 1) ($ "manifest.1") ($ "log-1.adml"))))

;; Requests 12 to 15 of adm_s_file_step for handle h: flush the edition, quarantine its data, find or make the ledger row of log seq,
;; whose file has size bytes, and pin the log.
(def- flush_edition ((h i64)) -> i64 (return (call-leaf flush_fd (call-leaf ld64 h) (call-leaf ed_fd_of h) ($ "edition-dir-dirty") 1)))
(def- quarantine_edition ((h i64)) -> i64
  (return (call-leaf record_data_quarantine (call-leaf ld64 h) (call-leaf ed_fd_of h) (+ h $H_ENC_NAME) (+ h $H_ED_ID))))
(def- admit_log ((h i64) (seq i64) (size i64)) -> i64
  (return (adm_s_log_ledger_op (+ h $H_LOGS) 640 seq (call-leaf ld64 (+ h $H_LOG_SEQ)) size 1)))
(def- pin_log ((h i64) (seq i64) (fd i64)) -> i64
  (call-leaf adm_store_handle_set_active_log h seq)
  (return (call-leaf st32 (+ h $H_LOG_FD) fd)))

;; Flags of request 7 from its bits: 1 write, 2 create, 4 exclusive.
(def- open_flags ((bits i64)) -> i64
  (return (bit-or (if (= (bit-and bits 1) 0) $O_RDONLY $O_RDWR)
                  (bit-or (if (= (bit-and bits 2) 0) 0 $O_CREAT) (if (= (bit-and bits 4) 0) 0 $O_EXCL)))))

;; Run one file operation. adm_s_file_step in adm_store_leaf_s.aln owns the order, the cache slots, the manifest pins and the
;; failure policy, and its header lists the kinds, the seven words and the requests. The low byte of req is the kind, the next one word
;; 4 and the rest word 3; fd0 is word 1, and off is the log sequence of an admission or a pin. Returns a status, or for kind 0 (get) the descriptor; and the descriptor in the high
;; half and the slot or ledger row in the low half of a word.
(def- file_op ((h i64) (name i64) (req i64) (fd0 i64) (buf i64) (n i64) (off i64)) -> (values i64 i64)
  (alloca-fixed w (array i64 7)
    (let* ((s i64 (call-leaf ld64 h)) (kind i64 (bit-and req 255)) (nn i64 (if (<= kind 5) (c_strlen name) 0)) (rc i64 0) (op i64 0) (pin i64 -1))
      (ptr-put-i64! w 0 kind) (ptr-put-i64! w 1 fd0) (ptr-put-i64! w 3 (shr req 16)) (ptr-put-i64! w 4 (bit-and (shr req 8) 255))
      (if (< kind 4)
        (set! pin (adm_sp_s_pinned_fd name nn (call-leaf lds32 (+ h $H_M0_FD)) (call-leaf lds32 (+ h $H_M1_FD))
                                      (call-leaf lds32 (+ h $H_LOG_FD)) (call-leaf ld64 (+ h $H_LOG_SEQ)))))
      (if (>= pin 0)
        (progn (ptr-put-i64! w 1 pin) (set! rc 16))
        (if (<= kind 5) (set! rc (adm_s_lru_cache_op (+ h $H_CACHE) 1408 name nn 0 (ptr-add w 2)))))
      (set! rc (adm_sp_s_io_seed h $H_SIZE w 56 rc))
      (while (= 0 0)
        (set! op (adm_s_file_step h $H_SIZE name nn w 56 rc))
        (if (<= op 0) (break))
        (let ((fd i64 (ptr-load-i64 w 1)) (idx i64 (ptr-load-i64 w 2)) (w4 i64 (ptr-load-i64 w 4)) (w5 i64 (ptr-load-i64 w 5))
              (slot i64 (+ h (+ (* (ptr-load-i64 w 2) 88) (+ $H_CACHE 24)))))
          (set! rc 0)
          (cond ((= op 3) (set! rc (call-leaf flush_fd s fd slot 0)))
                ((= op 4) (call-leaf early_flush h slot 1))
                ((= op 5) (set! rc (call-leaf early_flush h name 0)))
                ((= op 6) (c_close w4))
                ;; A pin opens its own file, and reports a new entry of an exclusive open to nobody.
                ((= op 7)
                 (let-mv ((r i64) (size i64))
                   (call-leaf open_reg (call-leaf ed_fd_of h) (if (< w5 0) (call-leaf pin_file idx) name) (call-leaf open_flags w4) w5 w5
                              (if (= (bit-and w4 4) 0) (+ h $H_DIR_DIRTY) 0))
                   (set! rc r)
                   (ptr-put-i64! w 5 size)))
                ((= op 8) (set! rc (call-leaf write_all s h fd name buf n off)))
                ((= op 9)
                 (let-mv ((k i64) (size i64)) (call-leaf stat_of fd 0) (ptr-put-i64! w 5 size) (if (< k 0) (set! rc -1))))
                ((= op 10) (set! rc (call-leaf cut_slot fd)))
                ((= op 11) (set! rc (call-leaf flush_fd s fd name 0)))
                ((= op 12) (set! rc (call-leaf flush_edition h)))
                ((= op 13) (call-leaf quarantine_edition h))
                ((= op 14) (set! rc (call-leaf admit_log h off w5)))
                ((= op 15) (call-leaf pin_log h off fd))
                ;; A request without a case fails, so it can't pass unnoticed.
                (t (set! rc -7)))))
      (set! op (sar (shl op 32) 32))
      (return (values (if (= (bit-or op kind) 0) (ptr-load-i64 w 1) op)
                      (bit-or (shl (ptr-load-i64 w 1) 32) (bit-and (ptr-load-i64 w 2) 4294967295)))))))
;; The same for a caller that needs only the result.
(def- run_kind ((h i64) (name i64) (kind i64) (fd i64) (buf i64) (n i64) (off i64)) -> i64
  (let-mv ((rc i64) (_z i64)) (call-leaf file_op h name kind fd buf n off) (return rc)))
;; And for one that needs nothing but a name.
(def- run_name ((h i64) (name i64) (kind i64)) -> i64 (return (call-leaf run_kind h name kind 0 0 0 0)))

;; The request of file_op for the pinning step of an open, and whether the edition's vec_staging must be emptied.
(def- pin_plan ((h i64) (saw i64)) -> (values i64 i64)
  (alloca-fixed w (array i64 7)
    (let ((sweep i64 (adm_sp_s_open_pins h $H_SIZE w 56 saw)))
      (return (values (bit-or (shl (ptr-load-i64 w 3) 16) (ptr-load-i64 w 0)) sweep)))))
(def- open_pinned ((h i64) (saw i64)) -> i64
  (let-mv ((req i64) (sweep i64)) (call-leaf pin_plan h saw)
    (if (!= sweep 0)
      (let ((fd i64 (call-leaf open_dir_nf (call-leaf ed_fd_of h) (call-leaf staging_name))))
        (if (>= fd 0) (call-leaf close_result fd (call-leaf delete_edition_contents_except_depth (call-leaf ld64 h) fd 0 0)))))
    (let-mv ((rc i64) (_z i64)) (call-leaf file_op h ($ "") req -1 0 0 1) (return rc))))

;; S7: open the one live edition of a name after it was judged, and adopt it, check it again or open it again. The frame holds 64
;; directory names, the selected and another class record, a protocol at 3168, the entry mask at 3224, the edition count at 3232 and
;; the name scope at 3240.
(def adm_store_open_edition_v2 ((s i64) (raw i64) (opts i64) (lazy i32) (h i64)) -> i64
  (attrs (visibility default))
  (if (or (= s 0) (= raw 0) (= opts 0) (= h 0))
    (return -1))
  (let ((need i64 (call-leaf ld8 opts)) (ro i64 (call-leaf ld8 (+ opts 1))) (fr i64 0) (enc i64 (+ h $H_ENC_NAME)) (st i64 0))
    (if (and (!= need 0) (!= ro 0)) (return -1))
    (adm_sp_s_handle_state h $H_SIZE 1)
    (call-leaf st64 h s)
    (set! fr (c_malloc 3280))
    (if (= fr 0) (return -11))
    (let ((nd i64 (+ fr 3240)) (ed i64 (+ fr 1280)) (id i64 (+ fr (+ 1280 $E_ID))) (pick i64 0) (dir i64 0) (quar i64 0) (cls i64 0))
      (call-leaf scope_init nd s enc)
      (set! st (call-leaf store_open_locked_name_dir nd raw 0))
      (call-leaf cp64 (+ h $H_ROOT_FD) (+ nd $N_ROOT_FD))
      (if (!= (call-leaf ld8 (+ nd $N_HELD)) 0)
        (progn (call-leaf st8 (+ h $H_LOCK_HELD) 1) (call-leaf copy_str (+ h $H_RAW_NAME) raw)))
      ;; One pass, which a failure leaves early.
      (while (= st 0)
        (call-leaf st64 (+ fr 3224) 255)
        (set! pick (call-leaf open_select_ed h (bit-or (bit-and lazy 1) (shl (bit-xor ro 1) 1)) fr))
        (if (< pick 0) (progn (set! st pick) (break)))
        (call-leaf st8 (+ h $H_HAD_GARBAGE) (if (> (call-leaf ld64 (+ fr 3232)) 1) 1 0))
        (set! dir (+ fr (* (bit-and pick 63) 20)))
        (if (!= (call-leaf adm_store_is_unmap_quarantined s enc id) 0) (progn (set! st -16) (break)))
        (alloca-fixed ev (array i64 3) (set! st (adm_s_open_ed_eval ed $E_SIZE 0 0 ev)))
        (if (= st 1)
          (progn
            (call-leaf flow_init (+ fr 3168) nd dir (call-leaf ld16 (+ ed $E_DESTROY)))
            (set! st (call-leaf open_and_run (+ fr 3168) 3 8))
            (if (= st 0) (set! st -3))))
        (if (!= st 0) (break))
        (if (!= (bit-and pick 64) 0)
          ;; It must still be the directory that was classified.
          (let-mv ((kind i64) (_z i64)) (call-leaf stat_id (call-leaf lds32 (+ h $H_NAME_FD)) dir (+ fr 2224))
            (if (or (!= kind 2) (= (adm_sp_s_identity_matches ed $E_SIZE (call-leaf ld64 (+ fr 2224)) (call-leaf ld64 (+ fr 2232))) 0))
              (progn (set! st -7) (break))))
          (if (!= (bit-and pick 128) 0)
            (progn
              (call-leaf handle_drop_products h)
              (let ((fd i64 (call-leaf open_dir_nf (call-leaf lds32 (+ h $H_NAME_FD)) dir)))
                (call-leaf st32 (+ h $H_ED_FD) fd)
                (if (< fd 0) (progn (set! st -7) (break)))
                (call-leaf ed_identity fd ed))
              ;; Nothing of the scan is left, so probe for every entry.
              (call-leaf st64 (+ fr 3224) 255))))
        (if (!= (call-leaf ld8 (+ ed $E_CREATED)) $ADM_DUR_MODE_NONE) (set! cls (call-leaf adm_store_detect_class s)))
        (set! quar (call-leaf adm_store_is_data_quarantined s enc id))
        (if (and (= quar 0) (!= (bit-and (call-leaf ld32 (+ fr 3224)) 8) 0))
          (let ((wf i64 (call-leaf disk_write_failed s (call-leaf ed_fd_of h) enc id)))
            (call-leaf st8 (+ h $H_OTHER_BOOT) (if (= wf 2) 1 0))
            (set! quar (if (= wf 1) 1 0))))
        (set! st (adm_s_open_adopt h $H_SIZE ed $E_SIZE ro need cls quar))
        (if (= st 0) (set! st (call-leaf open_pinned h (call-leaf ld32 (+ fr 3224)))))
        (break)))
    (if (!= st 0) (call-leaf adm_store_handle_close h))
    (c_free fr)
    (return st)))
(def adm_store_open_edition ((s i64) (raw i64) (opts i64) (h i64)) -> i64 (attrs (visibility default))
  (return (call-leaf adm_store_open_edition_v2 s raw opts 0 h)))

;; Section 5.2 step 6: run the creation barrier, stabilize .stable, and clean up a stale .write-failed and garbage.
(def adm_store_handle_prepare_mutation ((h i64)) -> i64 (attrs (visibility default))
  (if (= h 0) (return -1))
  (let ((s i64 (call-leaf ld64 h)) (ed_fd i64 0) (plan i64 0))
    (if (= s 0) (return -1))
    (set! plan (adm_s_prepare_plan h $H_SIZE (call-leaf armed s)))
    (if (<= plan 0) (return plan))
    (set! ed_fd (call-leaf ed_fd_of h))
    (let ((fr i64 (c_malloc 2304)))
      (if (= fr 0) (return -11))
      (let ((dir i64 fr) (f i64 (+ fr 24)) (nd i64 (+ fr 80)) (st i64 0))
        (call-leaf copy_str dir ($ "ed-"))
        (call-leaf copy_str (+ dir 3) (+ h $H_ED_ID))
        (call-leaf scope_init nd s (+ h $H_ENC_NAME))
        (call-leaf cp64 (+ nd $N_ROOT_FD) (+ h $H_ROOT_FD))
        (call-leaf flow_init f nd dir (call-leaf ld16 (+ h $H_MODE)))
        (call-leaf st32 (+ f $W_FD) ed_fd)
        (call-leaf cp64 (+ f $W_BUDGET) (+ h $H_BUDGET))
        (set! st (adm_sp_s_handle_state h $H_SIZE (if (= (call-leaf run_flow f 4 plan) 0) 2 3)))
        (if (= st 0)
          (progn
            (if (!= (bit-and plan 8) 0)
              (if (= (call-leaf disk_write_failed s ed_fd (+ h $H_ENC_NAME) (+ h $H_ED_ID)) 2)
                (call-leaf safe_unlinkat s ed_fd (call-leaf wf_name) 0)))
            ;; Every other edition that is garbage goes too; none when the listing fails.
            (if (!= (bit-and plan 16) 0)
              (let-mv ((rc i64) (cnt i64)) (call-leaf list_editions s (call-leaf lds32 (+ h $H_NAME_FD)) 0 fr 64)
                (let ((i i64 (if (= rc 0) 0 cnt)))
                  (while (< i cnt)
                    (let ((ed i64 (+ fr (* i 20))) (name_fd i64 (call-leaf lds32 (+ h $H_NAME_FD))))
                      (if (!= (c_strcmp (+ ed 3) (+ h $H_ED_ID)) 0)
                        (if (= (call-leaf adm_store_classify_edition s name_fd (+ h $H_ENC_NAME) ed (+ fr 1280)) 0)
                          (if (= (call-leaf ld32 (+ fr 1280)) $ADM_ED_GARBAGE) (call-leaf remove_garbage_edition s name_fd ed)))))
                    (set! i (+ i 1))))))
            (call-leaf st8 (+ h $H_PREPARED) 1)))
        (c_free fr)
        (return st)))))

;; ---- File operations ----

;; 1 when a call on file name of handle h has no handle or a name that isn't one of an engine file.
(def- bad_file ((h i64) (name i64)) -> i64
  (if (= h 0) (return 1))
  (return (if (< (adm_sp_s_cstr_class name) 2) 1 0)))
;; The same for a call that also moves n bytes at offset off of the file from or to buf.
(def- bad_io ((h i64) (name i64) (off i64) (buf i64) (n i64)) -> i64
  (if (or (and (= buf 0) (!= n 0)) (= (adm_s_check_io_span off n) 0)) (return 1))
  (return (call-leaf bad_file h name)))

(def adm_store_handle_read_file ((h i64) (name i64) (off i64) (buf i64) (n u64) (got i64)) -> i64
  (attrs (visibility default))
  (if (= (call-leaf bad_io h name off buf n) 1) (return -1))
  (let ((fd i64 (call-leaf run_name h name 0)))
    (if (< fd 0) (return fd))
    (let ((k i64 (call-leaf pread_n fd buf n off)))
      (if (< k 0) (return -16))
      (if (!= got 0) (call-leaf st64 got k))
      (return 0))))

(def adm_store_handle_read_small_ro ((h i64) (name i64) (max u64) (buf i64) (cap u64) (size i64) (got i64)) -> i64
  (attrs (visibility default))
  (if (or (= (call-leaf bad_file h name) 1)
        (and (= buf 0) (!= cap 0))
        (= size 0)
        (= got 0))
    (return -1))
  (let ((ed_fd i64 (call-leaf ed_fd_of h)) (s i64 (call-leaf ld64 h)))
    (if (< ed_fd 0) (return -1))
    (call-leaf st64 size 0) (call-leaf st64 got 0)
    (if (!= (call-leaf armed s) 0) (return -20))
    (let ((fd i64 (call-leaf open_ro_nf ed_fd name)))
      (if (< fd 0) (return (call-leaf failed 2)))
      (return (call-leaf close_result fd (call-leaf read_bounded fd buf cap max size got))))))

;; [if hooks]
;; Test counts of the mappings by advice: MADV_NORMAL, MADV_RANDOM and MADV_WILLNEED.
(static-i64 madv_normal 0 :atomic)
(static-i64 madv_random 0 :atomic)
(static-i64 madv_willneed 0 :atomic)
(def adm_test_reset_madv_counts () -> void (attrs (visibility default))
  (static-atomic-store! madv_normal 0) (static-atomic-store! madv_random 0) (static-atomic-store! madv_willneed 0) (return))
(def adm_test_get_madv_counts ((normal i64) (random i64) (willneed i64)) -> void (attrs (visibility default))
  (if (!= normal 0) (call-leaf st64 normal (static-atomic-load madv_normal)))
  (if (!= random 0) (call-leaf st64 random (static-atomic-load madv_random)))
  (if (!= willneed 0) (call-leaf st64 willneed (static-atomic-load madv_willneed)))
  (return))
(def- note_map ((random i64)) -> i64
  (if (= random 0) (static-atomic-xadd! madv_normal 1) (static-atomic-xadd! madv_random 1)) (return 0))
;; [end]

(def adm_store_handle_open_fd_count ((h i64)) -> i64 (attrs (visibility default)) (return (adm_sp_s_fd_count h $H_SIZE)))

(def adm_store_handle_mmap_segment ((h i64) (name i64) (n i64) (kind i32) (base i64) (len i64)) -> i64
  (attrs (visibility default))
  (if (or (= (call-leaf bad_file h name) 1) (= base 0) (= len 0))
    (return -1))
  (let ((ed_fd i64 (call-leaf ed_fd_of h)) (st i64 0) (p i64 -1))
    (if (< ed_fd 0) (return -1))
    (call-leaf st64 base 0) (call-leaf st64 len 0)
    (alloca-fixed v (array i64 7)
      (ptr-put-i64! v 0 4) (ptr-put-i64! v 4 n) (ptr-put-i64! v 5 kind) (ptr-put-i64! v 6 (call-leaf adm_store_handle_open_fd_count h))
      (set! st (adm_s_store_handle_guard 3 0 0 0 0 v)))
    (if (!= st 0) (return st))
    (let-mv ((fd i64) (size i64)) (call-leaf open_reg ed_fd name $O_RDONLY 7 0 0)
      (if (< fd 0) (return fd))
      (if (!= size n) (set! st -6)
        (progn (set! p (c_mmap 0 n $PROT_READ $MAP_PRIVATE fd 0)) (if (= p -1) (set! st (call-leaf failed 4)))))
      (c_close fd))
    (if (!= st 0) (return st))
    (if (!= (bit-and kind $ADM_MMAP_FLAG_RANDOM) 0) (c_madvise p n $MADV_RANDOM))
    ;; [if hooks]
    (call-leaf note_map (bit-and kind $ADM_MMAP_FLAG_RANDOM))
    ;; [end]
    (call-leaf st64 base p) (call-leaf st64 len n)
    (return 0)))

(def adm_store_handle_take_premmap ((h i64) (name i64) (n i64) (kind i32) (base i64) (len i64) (adaptive i64)) -> i64
  (attrs (visibility default))
  (if (!= adaptive 0) (call-leaf st8 adaptive 0))
  (if (= h 0) (return -1))
  (let ((take i64 0) (pn i64 (+ h $H_PREMAP_NAME)))
    (if (and (!= name 0) (!= base 0) (!= len 0))
      (alloca-fixed v (array i64 4)
        (ptr-put-i64! v 0 (if (= (call-leaf ld64 (+ h $H_PREMAP)) 0) 0 1)) (ptr-put-i64! v 1 (call-leaf ld64 (+ h $H_PREMAP_LEN)))
        (ptr-put-i64! v 2 n) (ptr-put-i64! v 3 kind)
        (set! take (adm_s_store_handle_guard 1 pn (c_strlen pn) name (c_strlen name) v))))
    (if (!= take 0)
      (progn
        (call-leaf cp64 base (+ h $H_PREMAP))
        (call-leaf cp64 len (+ h $H_PREMAP_LEN))
        (if (!= adaptive 0) (call-leaf st8 adaptive (call-leaf ld8 (+ h $H_PREMAP_RANDOM))))
        ;; [if hooks]
        (call-leaf note_map (call-leaf ld8 (+ h $H_PREMAP_RANDOM)))
        ;; [end]
        ;; Handed out, so the discard only resets the other fields.
        (call-leaf st64 (+ h $H_PREMAP) 0)))
    (call-leaf adm_store_handle_discard_premmap h)
    (if (!= take 0) (return 0))
    (return (call-leaf adm_store_handle_mmap_segment h name n kind base len))))

(def adm_store_handle_file_size ((h i64) (name i64) (out i64)) -> i64
  (attrs (visibility default))
  (if (or (= (call-leaf bad_file h name) 1) (= out 0))
    (return -1))
  (let-mv ((size i64) (rc i64)) (call-leaf reg_stat (call-leaf ed_fd_of h) name 17 0)
    (if (= rc 0) (call-leaf st64 out size))
    (return rc)))

(def adm_store_handle_write_file ((h i64) (name i64) (off i64) (buf i64) (n u64) (create i32)) -> i64
  (attrs (visibility default))
  (if (= (call-leaf bad_io h name off buf n) 1) (return -1))
  (return (call-leaf run_kind h name (if (= (bit-and create 255) 0) 1 2) 0 buf n off)))

;; Append a frame to log seq, or with frame 0 flush that log. Only an append moves the pinned descriptor (at most 23 are open), and
;; only success moves the ledger. The usual append, to the pinned log, only writes. Nothing but an injected fault looks at the name
;; then, so it allocates none.
(def- log_io ((h i64) (seq i64) (frame i64) (n i64) (lsn i64) (out i64)) -> i64
  (if (= h 0) (return -1))
  (let* ((s i64 (call-leaf ld64 h)) (logs i64 (+ h $H_LOGS)) (app i64 (if (= frame 0) 0 1)) (fd i64 (call-leaf lds32 (+ h $H_LOG_FD)))
         (plan i64 (adm_sp_s_log_plan seq (if (< fd 0) 0 (call-leaf ld64 (+ h $H_LOG_SEQ))) app lsn n (call-leaf ld8 (+ h $H_POISONED))
                                      (call-leaf ld8 (+ h $H_WRITABLE))))
         (route i64 0) (idx i64 -1) (name i64 0) (pos i64 0) (st i64 0))
    (if (< plan 0) (return plan))
    (if (= plan 0) (set! idx (adm_s_log_ledger_op logs 640 seq 0 0 0)))
    (if (or (= $INJECT 1) (= app 0) (< idx 0) (!= (call-leaf armed s) 0))
      (progn
        (set! name (c_malloc 64))
        (if (= name 0) (return -11))
        (adm_s_fmt_log_name seq name 64)))
    (set! route (adm_sp_s_log_route app plan))
    (if (< idx 0)
      (let-mv ((rc i64) (at i64)) (call-leaf file_op h name (bit-or (bit-and route 15) (shl plan 8)) fd 0 0 seq)
        (set! st rc)
        (set! fd (sar at 32))
        (set! idx (sar (shl at 32) 32))))
    (if (and (= st 0) (= app 1))
      (progn (set! pos (adm_sp_s_log_step logs 640 idx 0 n lsn)) (if (< pos 0) (set! st -1))))
    (if (= st 0)
      (set! st (if (= app 0)
                 (call-leaf run_kind h name (bit-and (sar route 4) 15) fd 0 0 0)
                 (call-leaf write_all s h fd name frame n pos))))
    (if (= st 0)
      (progn
        (set! pos (adm_sp_s_log_step logs 640 idx (sar route 8) n lsn))
        (if (!= out 0) (call-leaf st64 out pos))))
    (c_free name)
    (return st)))
(def adm_store_handle_append_log ((h i64) (seq i64) (lsn i64) (p i64) (n i64)) -> i64 (attrs (visibility default))
  (return (if (= p 0) -1 (call-leaf log_io h seq p n lsn 0))))
(def adm_store_handle_flush_log ((h i64) (seq i64) (out i64)) -> i64 (attrs (visibility default))
  (return (call-leaf log_io h seq 0 0 0 out)))

(def adm_store_handle_flush_file ((h i64) (name i64)) -> i64 (attrs (visibility default))
  (if (= (call-leaf bad_file h name) 1) (return -1))
  (return (call-leaf run_name h name 3)))
(def adm_store_handle_close_file ((h i64) (name i64)) -> i64 (attrs (visibility default))
  (if (= (call-leaf bad_file h name) 1) (return -1))
  (call-leaf run_name h name 4)
  (return 0))
(def adm_store_handle_write_manifest_slot ((h i64) (k i32) (buf i64) (n i64)) -> i64
  (attrs (visibility default))
  (if (or (= h 0) (= buf 0) (u> k 1) (!= n 65536))
    (return -1))
  (return (call-leaf run_kind h (call-leaf ed_file (+ 3 k)) (+ 6 k) 0 buf n 0)))
(def adm_store_handle_set_active_log ((h i64) (seq i64)) -> void (attrs (visibility default))
  (if (or (= h 0) (= seq 0)) (return))
  (if (!= (call-leaf ld64 (+ h $H_LOG_SEQ)) seq) (call-leaf close_fd_p (+ h $H_LOG_FD)))
  (call-leaf st64 (+ h $H_LOG_SEQ) seq)
  (return))

(def adm_store_handle_delete_file ((h i64) (name i64)) -> i64 (attrs (visibility default))
  (if (or (= h 0) (= name 0)) (return -1))
  (let ((seq i64 (adm_sp_s_delete name (c_strnlen name 33) (call-leaf ld64 (+ h $H_LOG_SEQ)) (call-leaf ld8 (+ h $H_POISONED))
                                  (call-leaf ld8 (+ h $H_WRITABLE)) (call-leaf ld8 (+ h $H_PREPARED)))))
    (if (< seq 0) (return seq))
    (call-leaf run_name h name 4)
    (if (!= seq 0) (adm_s_log_ledger_op (+ h $H_LOGS) 640 seq 0 0 2))
    (let ((st i64 (call-leaf safe_unlinkat (call-leaf ld64 h) (call-leaf ed_fd_of h) name 0))) (return (if (< st 0) st 0)))))

;; Names of the engine files in rows of 64 bytes: once from the scan of the open when they fit, else from the directory.
(def adm_store_handle_list_engine_files ((h i64) (names i64) (cap u64) (out i64)) -> i64
  (attrs (visibility default))
  (if (or (= h 0) (= out 0) (and (= names 0) (!= cap 0)))
    (return -1))
  (let ((bytes i64 (if (u> cap 144115188075855871) 9223372036854775807 (* cap 64)))
        (n i64 -1))
    (if (!= (call-leaf ld8 (+ h $H_ENG_VALID)) 0)
      (set! n (adm_sp_s_rows_copy names bytes (+ h $H_ENG_FILES) 2048 (call-leaf ld64 (+ h $H_ENG_CNT)) 64)))
    (call-leaf st8 (+ h $H_ENG_VALID) 0)
    (if (>= n 0) (progn (call-leaf st64 out n) (return 0)))
    (let-mv ((rc i64) (cnt i64)) (call-leaf list_rows (call-leaf ed_fd_of h) 1 names bytes 64 0)
      (call-leaf st64 out cnt)
      (return (call-leaf listed rc -16)))))

(def adm_store_handle_close ((h i64)) -> void (attrs (visibility default))
  (if (= h 0) (return))
  (let ((i i64 0))
    (while (< i 16)
      (let ((c i64 (+ (+ h $H_CACHE) (* i 88)))) (if (!= (call-leaf ld8 c) 0) (c_close (call-leaf lds32 (+ c 4)))))
      (set! i (+ i 1))))
  (call-leaf close_result (adm_sp_s_handle_state h $H_SIZE 0) 0)
  (call-leaf handle_drop_products h)
  (c_free (call-leaf ld64 (+ h $H_EARLY)))
  ;; The same order as name_dir_scope_close: the name directory with its flock, the root, then the name lock.
  (call-leaf close_fd_p (+ h $H_NAME_FD))
  (call-leaf close_fd_p (+ h $H_ROOT_FD))
  (if (and (!= (call-leaf ld8 (+ h $H_LOCK_HELD)) 0) (!= (call-leaf ld64 h) 0)) (call-leaf inproc_lock_op (call-leaf ld64 h) (+ h $H_ENC_NAME) 1))
  (adm_sp_s_handle_state h $H_SIZE 4)
  (return))

;; ---- Import and export of ADMH v1 vector files (addendum section 2.5) ----

;; [if linux]
;; Refuse directory pfd when it is the edition or below it, by the identity of every ancestor.
(def- vec_check_parent_outside_managed ((h i64) (pfd i64)) -> i64
  (let ((ids i64 (c_calloc 8 8)) (ed_fd i64 (call-leaf ed_fd_of h)) (stage i64 0) (d i64 0) (cur i64 pfd) (step i64 1))
    (if (= ids 0) (return -11))
    (if (!= (call-leaf ld8 (+ h $H_STAT_VALID)) 0)
      (c_memcpy ids (+ h $H_DEV) 16)
      (let-mv ((kind i64) (_z i64)) (call-leaf stat_id ed_fd 0 ids) (if (< kind 0) (set! step -1))))
    (if (>= ed_fd 0)
      (let-mv ((kind i64) (_z i64)) (call-leaf stat_id ed_fd (call-leaf staging_name) (+ ids 16)) (if (>= kind 0) (set! stage 1))))
    (while (> step 0)
      (let ((next i64 -1))
        (let-mv ((kind i64) (_z i64)) (call-leaf stat_id cur 0 (+ ids 48))
          (set! step (if (< kind 0) -1 (adm_sp_s_ascend ids 48 stage d (call-leaf ld64 (+ ids 48)) (call-leaf ld64 (+ ids 56))))))
        (if (> step 0) (progn (set! next (c_openat cur ($ "..") (bit-or $O_PATH (bit-or $O_DIRECTORY $O_CLOEXEC)) 0)) (if (< next 0) (set! step -1))))
        ;; The caller keeps pfd.
        (if (!= cur pfd) (c_close cur))
        (set! cur next)
        (set! d (+ d 1))))
    (c_free ids)
    (return (if (= step 0) 0 -1))))
;; [end]
;; [if apple]
;; Refuse directory pfd when its path is that of the edition or below it.
(def- vec_check_parent_outside_managed ((h i64) (pfd i64)) -> i64
  (let ((p i64 (c_calloc 2 $PATH_MAX))
        (r i64 -1))
    (if (= p 0) (return -11))
    (let ((e i64 (+ p $PATH_MAX)))
      (if (>= (c_fcntl pfd $F_GETPATH p) 0)
        (if (>= (c_fcntl (call-leaf ed_fd_of h) $F_GETPATH e) 0)
          (let ((pn i64 (c_strlen p))
                (en i64 (c_strlen e)))
            (if (and (!= pn 0)
                  (!= en 0)
                  (not (and (= en 1) (= (call-leaf ld8 e) 47))))
              (if (= (adm_s_path_norm_and_contain p $PATH_MAX pn e $PATH_MAX en) 0) (set! r 0)))))))
    (c_free p)
    (return r)))
;; [end]

;; Open directory dir for a vector file; with opath a directory without read permission is enough.
(def- open_vec_dir ((dir i64) (opath i64)) -> i64
  (let ((fd i64 (c_openat $AT_FDCWD dir (bit-or $O_RDONLY (bit-or $O_DIRECTORY $O_CLOEXEC)) 0)))
    ;; [if linux]
    (if (and (< fd 0) (!= opath 0))
      (if (= (call-leaf errno) $EACCES) (set! fd (c_openat $AT_FDCWD dir (bit-or $O_PATH (bit-or $O_DIRECTORY $O_CLOEXEC)) 0))))
    ;; [end]
    (return fd)))

;; Split path for a leaf buffer of cap bytes with adm_s_path_split_parent: -1 when it has no usable last component, else the kind of
;; its directory (0 for a bare name, 1 for "/", 2 for a longer path) with the length of that path above the low byte; and the offset
;; (high half) and the length of the last component.
(def- split_path ((path i64) (cap i64)) -> (values i64 i64)
  (let ((n i64 (c_strlen path)))
    (if (>= n 1073741824) (return (values -1 0)))
    (alloca-fixed p (array i64 4)
      (if (= (adm_s_path_split_parent path n cap p) 0) (return (values -1 0)))
      (return (values (bit-or (ptr-load-i64 p 0) (shl (ptr-load-i64 p 1) 8)) (bit-or (shl (ptr-load-i64 p 2) 32) (ptr-load-i64 p 3)))))))

;; Check path, open its directory and copy its last component to the cap bytes at out_leaf. The directory must be outside of h.
(def adm_store_vec_split_and_check_parent ((h i64) (path i64) (opath i32) (reserve u32) (out_fd i64) (out_leaf i64) (cap u64)) -> i64
  (attrs (visibility default))
  (if (or (= h 0) (= path 0) (= out_fd 0) (= out_leaf 0) (u< cap 4))
    (return -1))
  (if (= (call-leaf ld8 path) 0) (return -1))
  (call-leaf st32 out_fd -1)
  (call-leaf st8 out_leaf 0)
  (let-mv ((head i64) (tail i64)) (call-leaf split_path path cap)
    (if (= head -1) (return -1))
    (if (> (+ reserve (call-leaf adm_store_handle_open_fd_count h)) 23) (return -11))
    (let ((kind i64 (bit-and head 255)) (own i64 0) (fd i64 -1) (st i64 0))
      (if (= kind 2)
        (progn (set! own (c_strndup path (shr head 8))) (if (= own 0) (return -11))))
      (set! fd (call-leaf open_vec_dir (cond ((= kind 2) own) ((= kind 0) ($ ".")) (t ($ "/"))) (if (= kind 1) 0 (bit-and opath 255))))
      (set! st (if (< fd 0) (call-leaf failed 5) (call-leaf vec_check_parent_outside_managed h fd)))
      (c_free own)
      (if (!= st 0) (return (call-leaf close_result fd st)))
      (c_memcpy out_leaf (+ path (shr tail 32)) (+ (bit-and tail 4294967295) 1))
      (call-leaf st32 out_fd fd)
      (return 0))))

;; Copy exactly size bytes from sfd, which must then be at its end, through the 64 KiB at buf: 1 on success.
(def- vec_copy_fd_exact ((sfd i64) (dfd i64) (size i64) (buf i64)) -> i64
  (let ((done i64 0))
    (while (u< done size)
      (let ((want i64 (if (u> (- size done) 65536) 65536 (- size done))))
        (if (!= (call-leaf pread_n sfd buf want -1) want) (return 0))
        (if (!= (call-leaf write_all 0 0 dfd (call-leaf staging_name) buf want done) 0) (return 0))
        (set! done (+ done want))))
    (return (if (= (call-leaf pread_n sfd buf 1 -1) 0) 1 0))))

;; Format name i of a stage or, beside the file avoid, of an export: 1, 0 to try the next one, or negative when there is none.
(static-i64 vec_seq 0 :atomic)
(def- next_vec_seq () -> i64 (return (+ (static-atomic-xadd! vec_seq 1) 1)))
(def- fmt_vec_name ((a i64) (b i64) (avoid i64) (name i64)) -> i64
  (alloca-fixed v (array i64 2)
    (ptr-put-i64! v 0 a) (ptr-put-i64! v 1 b)
    (return (adm_s_store_fmt_name name 96 (if (= avoid 0) 0 2) v avoid (if (= avoid 0) 0 (c_strlen avoid))))))

;; Create a new file with a name from seq and sid, or beside the file avoid, and write the name to the 96 bytes at name.
(def- vec_open_unique_excl ((dir i64) (seq i64) (sid i64) (avoid i64) (name i64)) -> i64
  (let ((i i64 0) (rc i64 0))
    (while (< i 256)
      (set! rc (if (= avoid 0) (call-leaf fmt_vec_name (+ seq i) sid 0 name) (call-leaf fmt_vec_name seq (call-leaf next_vec_seq) avoid name)))
      (if (< rc 0) (return -1))
      (if (!= rc 0)
        (let ((fd i64 (call-leaf open_nf dir name (bit-or $O_CREAT (bit-or $O_EXCL $O_WRONLY)))))
          (if (>= fd 0) (return fd))
          (if (!= (call-leaf errno) $EEXIST) (return fd))))
      (set! i (+ i 1)))
    (return -1)))

;; Copy vector file sfd, which is closed in any case, to a read-only file in the edition's vec_staging. Returns its descriptor or a
;; status, and leaves nothing behind after a failure. name gets the 96 bytes of its name.
(def- vec_stage ((h i64) (sfd i64) (seq i64) (sid i64) (size i64) (name i64)) -> i64
  (let ((s i64 (call-leaf ld64 h)) (ed_fd i64 (call-leaf ed_fd_of h)) (dir i64 -1) (dst i64 -1) (fd i64 -1) (buf i64 0) (st i64 0))
    (if (u< (call-leaf adm_store_free_space s) size)
      (set! st -10)
      (progn
        (set! st -16)
        (if (= (if (= (c_mkdirat ed_fd (call-leaf staging_name) 448) 0) $EEXIST (call-leaf errno)) $EEXIST)
          (set! dir (call-leaf open_dir_nf ed_fd (call-leaf staging_name))))
        (if (>= dir 0) (set! dst (call-leaf vec_open_unique_excl dir seq sid 0 name)))))
    (if (>= dst 0)
      (progn
        (set! buf (c_malloc 65536))
        (if (= buf 0) (set! st -11)
          (if (!= (call-leaf vec_copy_fd_exact sfd dst size buf) 0)
            (if (= (c_fchmod dst 256) 0) (if (= (c_fsync dst) 0) (set! st 0)))))
        (c_free buf)
        (c_close dst)
        (if (= st 0)
          (let ((e i64 (call-leaf flush_err s dir (call-leaf staging_name) 1))) (if (!= e 0) (set! st (call-leaf errno_status 19 e)))))
        (if (= st 0)
          (progn
            (set! fd (call-leaf open_ro_nf dir name))
            (if (< fd 0) (set! st -16)
              (let-mv ((kind i64) (now i64)) (call-leaf stat_of fd 0) (set! st (adm_sp_s_vec_stat 2 kind now size))))))
        (if (!= st 0) (progn (c_unlinkat dir name 0) (set! fd (call-leaf close_result fd st))))
        (set! st fd)))
    (call-leaf close_result sfd 0)
    (return (call-leaf close_result dir st))))

;; Open vector file path, or with copy a read-only copy of it in the edition's vec_staging, whose name goes to out_name. The frame
;; holds a file name and at 256 the directory above path.
(def adm_store_vec_open_and_stage ((h i64) (path i64) (copy i32) (seq i64) (sid i64) (out_size i64) (out_fd i64) (out_name i64) (name_cap i64)) -> i64
  (attrs (visibility default))
  (if (or (= h 0) (= path 0) (= out_size 0) (= out_fd 0))
    (return -1))
  (call-leaf st64 out_size 0)
  (call-leaf st32 out_fd -1)
  (if (and (!= out_name 0) (!= name_cap 0)) (call-leaf st8 out_name 0))
  (let ((fr i64 (c_malloc 264)) (st i64 0) (sfd i64 -1) (op i64 (if (= (bit-and copy 255) 0) 0 1)))
    (if (= fr 0) (return -11))
    (set! st (call-leaf adm_store_vec_split_and_check_parent h path 1 (+ 3 op) (+ fr 256) fr 256))
    (if (= st 0)
      (progn
        (set! sfd (call-leaf open_ro_nf (call-leaf lds32 (+ fr 256)) fr))
        (if (< sfd 0) (set! st (call-leaf failed 8)))
        (c_close (call-leaf lds32 (+ fr 256)))))
    (if (= st 0)
      (let-mv ((kind i64) (size i64)) (call-leaf stat_of sfd 0)
        (let ((may i64 (if (and (!= (call-leaf ld8 (+ h $H_WRITABLE)) 0) (and (>= (call-leaf ed_fd_of h) 0) (and (!= (call-leaf ld64 h) 0) (!= out_name 0))))
                         name_cap 0)))
          (set! st (adm_sp_s_vec_stat op kind size may)))
        (if (> st 0)
          (progn
            (set! sfd (call-leaf vec_stage h sfd seq sid size fr))
            (set! st (if (< sfd 0) sfd 0))
            (if (= st 0) (call-leaf copy_str out_name fr))))
        (if (= st 0) (progn (call-leaf st64 out_size size) (call-leaf st32 out_fd sfd) (set! sfd -1)))))
    (c_free fr)
    (return (call-leaf close_result sfd st))))

;; 1 when path is the name of one entry of a directory: without "/", and neither "", "." nor "..". A caller's name that is anything
;; else would leave the directory that it is meant for.
(def- one_name ((path i64)) -> i64
  (if (= path 0) (return 0))
  (let-mv ((head i64) (tail i64)) (call-leaf split_path path 256)
    (return (if (or (= head -1) (!= (shr tail 32) 0)) 0 1))))

(def adm_store_vec_unlink_staged ((h i64) (name i64)) -> void (attrs (visibility default))
  (if (or (= h 0) (= (call-leaf one_name name) 0)) (return))
  (let ((dir i64 (call-leaf open_dir_nf (call-leaf ed_fd_of h) (call-leaf staging_name))))
    (if (>= dir 0) (progn (c_unlinkat dir name 0) (c_close dir))))
  (return))

(def adm_store_vec_export_preflight ((h i64) (path i64) (out_fd i64) (out_leaf i64) (cap u64)) -> i64 (attrs (visibility default))
  (let ((st i64 0) (pfd i64 0))
    (if (= out_fd 0) (return -1))
    (let ((keep i64 (call-leaf lds32 out_fd)))
      (set! st (call-leaf adm_store_vec_split_and_check_parent h path 0 3 out_fd out_leaf cap))
      (if (!= st 0) (progn (call-leaf st32 out_fd keep) (return st)))
      (set! pfd (call-leaf lds32 out_fd))
      (let-mv ((kind i64) (_z i64)) (call-leaf stat_of pfd out_leaf) (set! st (adm_sp_s_vec_stat 3 kind 0 0)))
      (if (= st 0) (return 0))
      (call-leaf st8 out_leaf 0)
      (call-leaf st32 out_fd keep)
      (return (call-leaf close_result pfd st)))))

;; Write data to a new file beside leaf, make it durable and rename it to leaf. A failure removes the new file.
(def adm_store_vec_export_commit ((dir i32) (leaf i64) (data i64) (n u64)) -> i64
  (attrs (visibility default))
  (if (or (< dir 0) (and (= data 0) (!= n 0)) (= (call-leaf one_name leaf) 0))
    (return -1))
  (let ((tmp i64 (c_malloc 96)) (fd i64 -1) (st i64 -16))
    (if (= tmp 0) (return -11))
    (set! fd (call-leaf vec_open_unique_excl dir (c_getpid) 0 leaf tmp))
    (if (>= fd 0)
      (progn
        (if (and (= (call-leaf write_all 0 0 fd tmp data n 0) 0) (= (c_fsync fd) 0)) (set! st 0))
        (c_close fd)
        (if (= st 0) (if (!= (c_renameat dir tmp dir leaf) 0) (set! st (call-leaf failed 6)) (set! fd -1)))
        (if (>= fd 0) (c_unlinkat dir tmp 0) (if (< (c_fsync dir) 0) (set! st (call-leaf failed 19))))))
    (c_free tmp)
    (return st)))
