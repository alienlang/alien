;;; tests/db_mobile/posix_cases/wb_bridge.als -- The names by which the C fixtures of the POSIX adapter whitebox reach the private
;;; leaves of adm_store_posix_s.als, and the codec entries whose pending trap each call of the adapter reports. wb_adapter.aln
;;; declares these functions for C. A C int arrives as i32, and a C bool as u32 of which only the low byte counts. The three that
;;; need both words of a pair result are in wb_inside.als, which is compiled with the adapter.
;;;
;;; Build: --alien-s --allow-extern-c --allow-static-mut --verify-ir.

;; ---- Private leaves of the adapter, exposed for the whitebox ----

(extern-c fault ((s i64) (op i64) (name i64)) -> i64 "fault")
(extern-c read_boot_id ((out i64) (cap i64)) -> i64 "read_boot_id")
(extern-c pread_n ((fd i64) (buf i64) (n i64) (off i64)) -> i64 "pread_n")
(extern-c disk_write_failed ((s i64) (ed_fd i64) (enc i64) (id i64)) -> i64 "disk_write_failed")
(extern-c walk_from ((fd i64) (rel i64) (create i64)) -> i64 "walk_from")
(extern-c open_select_ed ((h i64) (hints i64) (fr i64)) -> i64 "open_select_ed")
(extern-c classify_edition_internal
  ((s i64) (name_fd i64) (enc i64) (ed_dir i64) (ed i64) (out_fd i64) (hints i64) (h i64) (saw i64)) -> i64 "classify_edition_internal")

;; ---- C library, codec and fixtures ----

(extern-c c_calloc ((k u64) (n u64)) -> i64 "calloc")
(extern-c c_free ((p i64)) -> void "free")
(extern-c c_memcpy ((d i64) (s i64) (n u64)) -> i64 "memcpy")
(extern-c q_latch () -> void "q_latch")
(extern-c adm_hc_crc32c_hw ((p i64) (n i64)) -> u32 "adm_hc_crc32c_hw")
(extern-c adm_encode_name ((raw i64) (out i64) (cap i64)) -> i32 "adm_encode_name")
(extern-c adm_admk_encode ((rec i64) (out i64) (cap i64) (n i64)) -> i32 "adm_admk_encode")
(extern-c adm_admt_encode ((rec i64) (out i64) (cap i64) (n i64)) -> i32 "adm_admt_encode")
(extern-c adm_admd_encode ((rec i64) (out i64) (cap i64) (n i64)) -> i32 "adm_admd_encode")
(extern-c adm_admf_encode ((rec i64) (out i64) (cap i64) (n i64)) -> i32 "adm_admf_encode")
(extern-c adm_admk_decode ((p i64) (n i64) (id i64) (enc i64) (rec i64)) -> i32 "adm_admk_decode")
(extern-c adm_admt_decode ((p i64) (n i64) (id i64) (enc i64) (rec i64)) -> i32 "adm_admt_decode")
(extern-c adm_admd_decode ((p i64) (n i64) (id i64) (enc i64) (rec i64)) -> i32 "adm_admd_decode")
(extern-c adm_admf_decode ((p i64) (n i64) (id i64) (enc i64) (rec i64)) -> i32 "adm_admf_decode")
(extern-c adm_admn_slot_header ((p i64) (n i64) (hdr i64)) -> i32 "adm_admn_slot_header")
(extern-c adm_durability_valid ((mode i64) (cls i64)) -> i32 "adm_durability_valid")
(extern-c adm_hc_parse_mountinfo_class ((text i64) (n i64) (major u64) (minor u64)) -> u32 "adm_hc_parse_mountinfo_class")

;; ---- Data that the fixtures read and write ----

;; While word 0 is not 0, encoding a name fails without a call, and word 1 counts those failures.
(static-data stub (array u32 2) (0 0))
(static-data p_stub (array u64 1) ((static-addr stub)) :ro)

;; Store into C memory.
(def- u8_at ((p i64)) -> (values (ptr u8 mut) i64) (return (values p 0)))
(def- u32_at ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
(def- u64_at ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- st8 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u8 mut)) (_z i64)) (call-leaf u8_at p) (ptr-put-u8! a 0 (bit-and v 255))) (return 0))
(def- st32 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (_z i64)) (call-leaf u32_at p) (ptr-put-u32! a 0 (bit-and v 4294967295))) (return 0))
(def- st64 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (_z i64)) (call-leaf u64_at p) (ptr-put-u64! a 0 v)) (return 0))
(def- ld64 ((p i64)) -> i64 (let ((a (slice u8) (slice-from-addr p 8))) (return (load-u64 a 0))))

;; ---- The adapter in the shapes that the fixtures call ----

(def wb_stub_words () -> i64 (return (table-ref p_stub 0)))

;; 1 when the armed fault fires for op on name, with its errno at err unless that is NULL.
(def fault_should_fail ((s i64) (op i32) (name i64) (err i64)) -> i64
  (let ((e i64 (fault s op name)))
    (if (= e 0) (return 0))
    (if (!= err 0) (call-leaf st32 err e))
    (return 1)))

(def read_linux_boot_id ((out i64) (cap i64)) -> i64 (return (if (= (read_boot_id out cap) 0) 0 1)))

;; 0 when all n bytes are read, 1 for fewer, and -1 for a failure, whose errno goes to err.
(def pread_all ((fd i32) (p i64) (n i64) (off i64) (got i64) (err i64)) -> i64
  (let ((k i64 (pread_n fd p n off)))
    (if (< k 0) (progn (if (!= err 0) (call-leaf st32 err (- 0 k))) (return -1)))
    (if (!= got 0) (call-leaf st64 got k))
    (return (if (= k n) 0 1))))

(def check_disk_write_failed ((s i64) (fd i32) (enc i64) (id i64) (diff i64)) -> i64
  (let ((r i64 (disk_write_failed s fd enc id)))
    (call-leaf st8 diff (if (= r 2) 1 0))
    (return (if (= r 1) 1 0))))

(def walk_components_nofollow ((fd i32) (rel i64) (create u32) (out i64)) -> i64
  (let ((r i64 (walk_from fd rel (bit-and create 1))))
    (if (< r 0) (return r))
    (call-leaf st32 out r)
    (return 0)))

;; open_select_ed with its frame: the directory names, the selected class record, the entry mask and the edition count.
(def wb_open_select_ed ((h i64) (lazy u32) (rw u32) (dirs i64) (n i64) (sel i64) (saw i64)) -> i64
  (let ((fr i64 (c_calloc 1 3280)))
    (if (= fr 0) (return -16))
    (let ((r i64 (open_select_ed h (bit-or (bit-and lazy 1) (shl (bit-and rw 1) 1)) fr)))
      (c_memcpy dirs fr 1280)
      (c_memcpy sel (+ fr 1280) 944)
      (c_memcpy saw (+ fr 3224) 4)
      (c_memcpy n (+ fr 3232) 8)
      (c_free fr)
      (return r))))

(def wb_classify ((s i64) (dir i32) (enc i64) (ed i64) (c i64) (fd i64) (lazy u32) (rw u32) (h i64) (saw i64)) -> i64
  (return (classify_edition_internal s dir enc ed c fd (bit-or (bit-and lazy 1) (shl (bit-and rw 1) 1)) h saw)))

;; ---- Codec entries that report a pending trap ----

(def q_adm_encode_name ((raw i64) (out i64) (cap i64)) -> i64
  (if (!= (table-ref stub 0) 0)
    (progn (table-set! stub 1 (+ (table-ref stub 1) 1)) (return -1)))
  (let ((r i64 (adm_encode_name raw out cap))) (q_latch) (return r)))
(def q_adm_admk_encode ((r i64) (o i64) (c i64) (n i64)) -> i64
  (let ((st i64 (adm_admk_encode r o c n))) (q_latch) (return st)))
(def q_adm_admt_encode ((r i64) (o i64) (c i64) (n i64)) -> i64
  (let ((st i64 (adm_admt_encode r o c n))) (q_latch) (return st)))
(def q_adm_admd_encode ((r i64) (o i64) (c i64) (n i64)) -> i64
  (let ((st i64 (adm_admd_encode r o c n))) (q_latch) (return st)))
(def q_adm_admf_encode ((r i64) (o i64) (c i64) (n i64)) -> i64
  (let ((st i64 (adm_admf_encode r o c n))) (q_latch) (return st)))
(def q_adm_admk_decode ((p i64) (n i64) (i i64) (e i64) (r i64)) -> i64
  (let ((st i64 (adm_admk_decode p n i e r))) (q_latch) (return st)))
(def q_adm_admt_decode ((p i64) (n i64) (i i64) (e i64) (r i64)) -> i64
  (let ((st i64 (adm_admt_decode p n i e r))) (q_latch) (return st)))
(def q_adm_admd_decode ((p i64) (n i64) (i i64) (e i64) (r i64)) -> i64
  (let ((st i64 (adm_admd_decode p n i e r))) (q_latch) (return st)))
(def q_adm_admf_decode ((p i64) (n i64) (i i64) (e i64) (r i64)) -> i64
  (let ((st i64 (adm_admf_decode p n i e r))) (q_latch) (return st)))
(def q_adm_admn_slot_header ((p i64) (n i64) (h i64)) -> i64
  (let ((st i64 (adm_admn_slot_header p n h))) (q_latch) (return st)))
(def q_adm_durability_valid ((m i64) (c i64)) -> i64
  (let ((r i64 (adm_durability_valid m c))) (q_latch) (return r)))
(def q_adm_hc_parse_mountinfo_class ((text i64) (n i64) (a u64) (b u64)) -> u32
  (let ((r u32 (adm_hc_parse_mountinfo_class text n a b))) (q_latch) (return r)))
(def q_adm_hc_crc32c_hw ((p i64) (n i64)) -> u32
  (let ((r u32 (adm_hc_crc32c_hw p n))) (q_latch) (return r)))
