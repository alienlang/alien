;;; tests/ml/ffi/host_leaves/w7a_pure_drivers/leaves.als -- Leaf imports, record offsets and independent
;;; references for m18_w7a_parquet_dynemb_fs_test.aln.
;;;
;;; The offsets are the flat record layouts the leaves themselves define and pin with static assertions in
;;; ext/ml/rt_dyn_emb.h and ext/ml/rt_parquet_ops.h, so a layout change breaks those assertions before it can
;;; quietly move a field here. The CRC and Murmur references below are the naive published algorithms, written
;;; independently of the leaves, and they stay live rather than becoming golden numbers.

(extern-leaf de_as_advance_gen ((a0 i64)) -> i64)
(extern-leaf de_as_make_handle ((a0 i64) (a1 i64)) -> i64)
(extern-leaf de_as_parse_handle ((a0 i64) (a1 i64) (a2 i64)) -> i64)
(extern-leaf de_as_validate_bags ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf de_as_tab_init ((a0 i64) (a1 i64) (a2 i64)) -> i64)
(extern-leaf de_as_tab_plan_bwd ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64) (a8 i64) (a9 i64) (a10 i64)) -> i64)
(extern-leaf de_as_tab_ok ((a0 i64) (a1 i64)) -> i64)
(extern-leaf de_as_find ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf de_as_use_lru ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i64)
(extern-leaf de_as_use_lfu ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i64)
(extern-leaf de_as_insert ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64) (a8 i64) (a9 i64) (a10 i64) (a11 i64) (a12 i64) (a13 i64) (a14 i64)) -> i64)
(extern-leaf de_as_dedup ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64)) -> i64)
(extern-leaf de_as_fmt_stats ((a0 i64) (a1 i64) (a2 i64) (a3 i64)) -> i64)
(extern-leaf de_as_parse_policy ((a0 i64) (a1 i64)) -> i64)
(extern-leaf de_as_match_verb ((a0 i64) (a1 i64)) -> i64)
(extern-leaf pq_as_snappy ((a0 i64) (a1 i64) (a2 i64) (a3 i64)) -> i64)
(extern-leaf pq_as_crc32 ((a0 i64) (a1 i64)) -> i64)
(extern-leaf pq_as_run_init ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf pq_as_run_next ((a0 i64) (a1 i64) (a2 i64) (a3 i64)) -> i64)
(extern-leaf pq_as_run_end ((a0 i64) (a1 i64)) -> i64)
(extern-leaf pq_as_parse_footer_meta ((a0 i64) (a1 i64) (a2 i64) (a3 i64)) -> i64)
(extern-leaf pq_as_parse_footer_groups ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf pq_as_index_group_chunks ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64)) -> i64)
(extern-leaf pq_as_parse_chunk ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf pq_as_parse_page_hdr ((a0 i64) (a1 i64) (a2 i64) (a3 i64)) -> i64)
(extern-leaf pq_as_grow_cap ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i64)
(extern-leaf pqw_page_extent ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i64)
(extern-leaf pqw_page_body ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64) (a8 i64) (a9 i64) (a10 i64)) -> i64)
(extern-leaf pqw_decode_page ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64) (a8 i64) (a9 i64) (a10 i64) (a11 i64) (a12 i64) (a13 i64) (a14 i64) (a15 i64)) -> i64)
(extern-leaf pqa_project_column ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf pqa_batch_plan ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64) (a8 i64) (a9 i64) (a10 i64)) -> i64)
(extern-leaf pqa_csr_plan ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64)) -> i64)
(extern-leaf pqa_csr_bytes ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64) (a8 i64)) -> i64)
(extern-leaf pqa_as_arrow_parse_msg ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf pqa_as_arrow_parse_schema ((a0 i64) (a1 i64) (a2 i64) (a3 i64)) -> i64)
(extern-leaf pqa_as_arrow_parse_footer ((a0 i64) (a1 i64) (a2 i64) (a3 i64)) -> i64)
(extern-leaf pqa_as_arrow_validate_views ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf pqa_as_hash_bytes_bucket ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i64)
(extern-leaf pqa_as_emit_offsets ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf pqa_as_emit_int_proj ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf pqa_as_parse_projection ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf pqa_as_parse_hex_path ((a0 i64) (a1 i64) (a2 i64) (a3 i64)) -> i64)
(extern-leaf pqa_as_find_group ((a0 i64) (a1 i64) (a2 i64) (a3 i64)) -> i64)
(extern-leaf pqa_as_match_verb ((a0 i64) (a1 i64)) -> i64)
(extern-leaf pqa_as_arrow_msg_hdr ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf pqa_as_arrow_block_check ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64) (a8 i64) (a9 i64)) -> i64)
(extern-leaf pqa_as_format_schema ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64)) -> i64)
(extern-leaf pqa_as_err_code ((a0 i64) (a1 i64) (a2 i64)) -> i64)
(extern-leaf pqa_as_parse_cmd ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64)) -> i64)
(extern-leaf c_fopen "fopen" ((a0 i64) (a1 i64)) -> i64)
(extern-leaf c_fseek "fseek" ((a0 i64) (a1 i64) (a2 i64)) -> i64)
(extern-leaf c_ftell "ftell" ((a0 i64)) -> i64)
(extern-leaf c_rewind "rewind" ((a0 i64)) -> i64)
(extern-leaf c_fread "fread" ((a0 i64) (a1 i64) (a2 i64) (a3 i64)) -> i64)
(extern-leaf c_fclose "fclose" ((a0 i64)) -> i64)
(extern-leaf c_open "open" ((a0 i64) (a1 i64) (a2 i64)) -> i64)
(extern-leaf c_unlink "unlink" ((a0 i64)) -> i64)
(extern-leaf c_pread "pread" ((a0 i64) (a1 i64) (a2 i64) (a3 i64)) -> i64)
(extern-leaf c_socketpair "socketpair" ((a0 i64) (a1 i64) (a2 i64) (a3 i64)) -> i64)
(extern-leaf c_getpid "getpid" () -> i64)
(extern-leaf c_strtoull "strtoull" ((a0 i64) (a1 i64) (a2 i64)) -> i64)
(extern-leaf c_feclearexcept "feclearexcept" ((a0 i64)) -> i64)
(extern-leaf c_fetestexcept "fetestexcept" ((a0 i64)) -> i64)
(extern-leaf c_sysconf "sysconf" ((a0 i64)) -> i64)
(extern-leaf c_mmap "mmap" ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf c_mprotect "mprotect" ((a0 i64) (a1 i64) (a2 i64)) -> i64)
(extern-leaf c_munmap "munmap" ((a0 i64) (a1 i64)) -> i64)

;; A table record's word, and a store to it. Every field the drivers touch is one word.
(def- tw ((tb i64) (off i64)) -> i64 (return (call-leaf ld (+ tb off))))
(def- ts ((tb i64) (off i64) (v i64)) -> i64 (return (call-leaf sto (+ tb off) v)))

;; MurmurHash3 x86_32, the published algorithm.
(def- ref_mur32 ((p i64) (n i64) (seed i64)) -> i64
  (let ((h i64 (bit-and seed 4294967295)) (i i64 0) (tb i64 0) (tl i64 0))
    (while (< i (shr n 2))
      (let ((k i64 (bit-and (* (call-leaf qu p i) 3432918353) 4294967295)))
        (set! k (bit-or (bit-and (shl k 15) 4294967295) (shr k 17)))
        (set! k (bit-and (* k 461845907) 4294967295))
        (set! h (bit-xor h k))
        (set! h (bit-or (bit-and (shl h 13) 4294967295) (shr h 19)))
        (set! h (bit-and (+ (* h 5) 3864292196) 4294967295)))
      (set! i (+ i 1)))
    (set! tl (+ p (shl (shr n 2) 2)))
    (if (= (bit-and n 3) 3) (set! tb (bit-xor tb (shl (call-leaf ldb (+ tl 2)) 16))))
    (if (>= (bit-and n 3) 2) (set! tb (bit-xor tb (shl (call-leaf ldb (+ tl 1)) 8))))
    (if (>= (bit-and n 3) 1)
      (progn
        (set! tb (bit-and (* (bit-xor tb (call-leaf ldb tl)) 3432918353) 4294967295))
        (set! tb (bit-or (bit-and (shl tb 15) 4294967295) (shr tb 17)))
        (set! h (bit-xor h (bit-and (* tb 461845907) 4294967295)))))
    (set! h (bit-xor h n))
    (set! h (bit-xor h (shr h 16)))
    (set! h (bit-and (* h 2246822507) 4294967295))
    (set! h (bit-xor h (shr h 13)))
    (set! h (bit-and (* h 3266489909) 4294967295))
    (return (bit-and (bit-xor h (shr h 16)) 4294967295))))

;; CRC-32 with the reflected polynomial, one bit at a time.
(def- ref_crc32 ((p i64) (n i64)) -> i64
  (let ((c i64 4294967295) (i i64 0) (b i64 0))
    (while (< i n)
      (set! c (bit-xor c (call-leaf ldb (+ p i))))
      (set! b 0)
      (while (< b 8)
        (set! c (bit-xor (shr c 1) (if (= (bit-and c 1) 1) 3988292384 0)))
        (set! b (+ b 1)))
      (set! i (+ i 1)))
    (return (bit-and (bit-xor c 4294967295) 4294967295))))

;; Read a checked-in fixture into its own exact allocation, with its size at out_n.
(def- slurp ((path i64) (out_n i64)) -> i64
  (let ((f i64 0) (sz i64 0) (b i64 0) (mode i64 0))
    (set! mode (call-leaf litbuf (bytes "rb")))
    (set! f (call-leaf c_fopen path mode))
    (call-leaf c_free mode)
    (call-leaf ck (if (!= f 0) 1 0) 101)
    (call-leaf ck (call-leaf eqw (call-leaf c_fseek f 0 2) 0) 102)
    (set! sz (call-leaf c_ftell f))
    (call-leaf ck (if (> sz 0) 1 0) 103)
    (call-leaf c_rewind f)
    (set! b (call-leaf c_malloc sz))
    (call-leaf ck (if (!= b 0) 1 0) 104)
    (call-leaf ck (call-leaf eqw (call-leaf c_fread b 1 sz f) sz) 105)
    (call-leaf c_fclose f)
    (call-leaf sto out_n sz)
    (return b)))

;; Little-endian words, which is what both formats write. The hosts this suite runs on are little-endian, and
;; the fixtures would fail their magic checks anywhere else.
(def- u32le ((p i64)) -> i64 (return (call-leaf ldu p)))
(def- u64le ((p i64)) -> i64 (return (call-leaf ld p)))

;; Double bits, through a small heap word so the conversion is the hardware's own.
(def- f64_bits ((v f64)) -> i64
  (let ((p i64 (call-leaf c_malloc 8)) (r i64 0))
    (call-leaf stod p v)
    (set! r (call-leaf ld p))
    (call-leaf c_free p)
    (return r)))

;; Float bits of a double narrowed by the hardware.
(def- f32_bits_of ((v f64)) -> i64
  (let ((p i64 (call-leaf c_malloc 4)) (r i64 0))
    (call-leaf stof p (f64->f32 v))
    (set! r (call-leaf ldu p))
    (call-leaf c_free p)
    (return r)))

;; A quiet NaN, from its bits, because division in this dialect is integer division.
(def- nan_f64 () -> f64
  (let ((p i64 (call-leaf c_malloc 8)) (v f64 0.0))
    (call-leaf sto p 9221120237041090560)
    (set! v (call-leaf ldd p))
    (call-leaf c_free p)
    (return v)))
