;;; Phase 0 C ABI adapters. The builder joins the private leaves from their shipped sources, not copies.
;;; Arithmetic uses the VM's tagged evaluator, arenas use the codec and value runtime, and ranges use the normative core leaf.
(extern-c p0_hash ((p (ptr u8)) (n i64) (prefix (ptr u8)) (pn i64) (out (ptr u8 mut)) (on i64)
                   (work (ptr u8 mut)) (wn i64) (tail (ptr u8 mut)) (tn i64)) -> i64 "am_codec_s_sha256")
(extern-c p0_calloc ((n u64) (size u64)) -> c-ptr "calloc")
(extern-c p0_free ((p c-ptr)) -> void "free")

;; Phase 0 is built without either exclusion flag; this matches the bridge's build fingerprint.
(def am_t_build () -> u32 (return 0))

;; Exactly one bit of truth, as the C bool ABI requires.
(def am_i_mob_in_range ((x i64)) -> i32 (return (if (= (sar (shl x 5) 5) x) 1 0)))

;; Convert only admitted inputs to tagged words; errors leave the output untouched.
(def- math ((op i64) (a i64) (b i64) (out (ptr i64 mut))) -> i32
  (if (= (call-leaf am_i_mob_in_range a) 0) (return -2))
  (if (>= op 11)
    (if (u> b 58) (return -4))
    (if (= (call-leaf am_i_mob_in_range b) 0) (return -2)))
  (let ((v i64 (call-leaf vm-arith op (shl a 3) (shl b 3))))
    (if (u<= (+ v 4) 3) (return v))
    (ptr-put-i64! out 0 (sar v 3))
    (return 0)))

;; The first three C helpers return success, the remaining six a status.
(def am_mob_add ((a i64) (b i64) (out (ptr i64 mut))) -> i32 (return (if (= (call-leaf math 6 a b out) 0) 1 0)))
(def am_mob_sub ((a i64) (b i64) (out (ptr i64 mut))) -> i32 (return (if (= (call-leaf math 7 a b out) 0) 1 0)))
(def am_mob_mul ((a i64) (b i64) (out (ptr i64 mut))) -> i32 (return (if (= (call-leaf math 8 a b out) 0) 1 0)))
(def am_mob_div_trunc ((a i64) (b i64) (out (ptr i64 mut))) -> i32 (return (call-leaf math 9 a b out)))
(def am_mob_mod_trunc ((a i64) (b i64) (out (ptr i64 mut))) -> i32 (return (call-leaf math 10 a b out)))
(def am_mob_shl ((a i64) (b i64) (out (ptr i64 mut))) -> i32 (return (call-leaf math 11 a b out)))
(def am_mob_shr_arith ((a i64) (b i64) (out (ptr i64 mut))) -> i32 (return (call-leaf math 12 a b out)))
(def am_mob_shr_log ((a i64) (b i64) (out (ptr i64 mut))) -> i32 (return (call-leaf math 13 a b out)))

;; These are the tagged words consumed by vm-arith and vm-prim.
(def am_val_from_i59 ((x i64)) -> u64 (return (shl x 3)))
(def am_val_to_i59 ((v u64)) -> i64 (return (sar v 3)))
(def am_val_is_fixnum ((v u64)) -> i32 (return (if (= (bit-and v 7) 0) 1 0)))
(def am_val_is_bool ((v u64)) -> i32 (return (if (or (= v 9) (= v 17)) 1 0)))
(def am_val_truthy ((v u64)) -> i32 (return (if (or (= v 1) (= v 9)) 0 1)))

;; Decode only I_MOB fixnums, as the hosted lookup does. A rejected value does not change the output.
(def am_val_get_i64 ((v u64) (out (ptr i64 mut))) -> i32
  (let ((x i64 (sar v 3)))
    (if (or (!= (bit-and v 7) 0) (!= (sar (shl x 5) 5) x)) (return 0))
    (ptr-put-i64! out 0 x)
    (return 1)))

;; Wire access uses the unaligned readers and writers of the shipped codec.
(def am_wr_u32 ((p (ptr u8 mut)) (v u32)) -> void (call-leaf wr32 (ptr-addr p) v) (return))
(def am_rd_u32 ((p (ptr u8))) -> u32 (return (call-leaf rd32 (ptr-addr p))))
(def am_wr_i64 ((p (ptr u8 mut)) (v i64)) -> void (call-leaf wr64 (ptr-addr p) v) (return))
(def am_rd_i64 ((p (ptr u8))) -> i64 (return (call-leaf rd64 (ptr-addr p))))

;; Initialize the canonical arena layout without another struct definition.
(def am_arena_init ((a (ptr u8 mut)) (base (ptr u8 mut)) (cap usize) (id u32)) -> void
  (call-leaf wrw (ptr-addr a) (ptr-addr base))
  (call-leaf wrw (+ (ptr-addr a) (offsetof AmArena cap)) cap)
  (call-leaf wrw (+ (ptr-addr a) (offsetof AmArena used)) 0)
  (ptr-put-u8! a (offsetof AmArena arena_id) (bit-and id 255)) (return))

;; Preserve the old raw alignment-overflow guard before calling the shipped allocator.
(def am_arena_alloc_raw ((a c-ptr) (n usize)) -> c-ptr
  (if (u< (bit-and (+ n 7) -8) n) (return 0))
  (return (call-leaf take a n)))
(def am_arena_alloc_obj_uninit ((a c-ptr) (tag u32) (n u32)) -> c-ptr
  (let-mv ((o (ptr u64 mut)) (v i64)) (call-leaf alloc-in a (bit-and tag 255) n) (return (ptr-addr o))))
(def am_arena_alloc_obj ((a c-ptr) (tag u32) (n u32)) -> c-ptr
  (let-mv ((o (ptr u64 mut)) (v i64)) (call-leaf alloc-in a (bit-and tag 255) n)
    (if (!= v 0)
      (let ((i i64 8) (end i64 (bit-and (+ n 15) -8)))
        (while (< i end) (call-leaf wr64 (+ (ptr-addr o) i) 0) (set! i (+ i 8)))))
    (return (ptr-addr o))))

;; The shipped arena and object leaves of am_rt_leaf_s.als, which am_runtime.c calls. The builder joins their bodies
;; and the bodies below them, so these names carry no second implementation.
(def am_t_rt_arena_contains ((a c-ptr) (p c-ptr) (n u64)) -> i32
  (let-mv ((inside i64) (left i64)) (call-leaf arena-contains a p n) (return inside)))
(def am_t_rt_arena_reset ((a c-ptr)) -> void (call-leaf am_rt_s_arena_reset a) (return))
(def am_t_rt_arena_alloc_raw ((a c-ptr) (n usize)) -> c-ptr (return (call-leaf am_rt_s_arena_alloc_raw a n)))
(def am_t_rt_ctx_fail ((c c-ptr) (err i32)) -> i32 (return (call-leaf am_rt_s_ctx_fail c err)))
(def am_t_rt_val_obj ((c c-ptr) (v u64) (tag i32)) -> c-ptr (return (call-leaf am_rt_s_val_obj c v tag)))
(def am_t_rt_payload ((c c-ptr) (v u64) (tag i32) (n c-ptr)) -> c-ptr (return (call-leaf am_rt_s_payload c v tag n)))
(def am_t_rt_struct_fields ((s c-ptr)) -> c-ptr (return (call-leaf am_rt_s_struct_fields s)))

;; App-settable property checks omit computed fields; this ABI must expose all protocol ranges, including 13 and 17.
(def am_prop_i32_valid ((id u32) (v i32)) -> i32
  (return (if (u> (- (bit-and id 65535) 1) 31) 0 (call-leaf am_core_s_prop_i32_valid (bit-and id 65535) v))))

;; SHA delegates to the shipped codec; a refused hash traps before any output is used.
;; UTF-8 and constant-time comparison use the one core_codec object in every profile.
(def am_t_sha256 ((p (ptr u8)) (n u64) (out (ptr u8 mut))) -> void
  ;; The compiler cannot lend a local-buf in SHA's seventh ABI word. Heap scratch preserves the exact shipped call.
  (let* ((work c-ptr (p0_calloc 1 288)) (rc i64 (p0_hash p n (null-ptr) 0 out 32 (ptr-cast work (ptr u8 mut)) 288 (null-ptr) 0)))
    (p0_free work)
    (if (!= rc 0) (let ((trap i64 (udiv 1 0))) (return))))
  (return))
