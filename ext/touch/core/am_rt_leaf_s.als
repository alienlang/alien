;;; Value runtime of AlienTouch: checked arithmetic, strings, pairs, vectors, structs, VNodes, effects, equality and
;;; freeze. These leaves are the am_rt_* C ABI of am_aot_rt.h, which generated C11, the ARM64 emitter and Wasm app
;;; modules call, along with the checked helpers generated C11 calls. Every build links them, and am_vm_leaf_s.als
;;; adds the bytecode VM where there is one.
;;; Contexts, arenas and objects are reached through addresses that C stored in records. `views` turns such an address
;;; into typed pointers, `object` is the check that a value really names an object of the context, and the bump arenas
;;; themselves live here too, so no C header allocates from one or resolves a value.
;;; With AM_VM_PINS, am_runtime.h compares every struct and constant here with C. build_wasm.aln compiles it so for
;;; Wasm32, and test_vm_leaf_s.aln for x86-64, AArch64 and Wasm32.

;; A size_t or an address, to tell 64-bit targets from Wasm32.
(struct-layout AmWord (at usize))
(struct-layout AmExecCtx
  (app c-ptr) (arena c-ptr) (spaces (array c-ptr 8)) (nspaces u32) (depth u32) (fuel i64) (work i64) (cap_mask u32)
  (trap i32) (code_slot c-ptr))
(struct-layout AmArena (base usize) (cap usize) (used usize) (arena_id u8))
(struct-layout AmSlabConfig (frame_arena_bytes u32) (state_nursery_bytes u32) (old_gen_bytes u32) (layout_scratch_bytes u32)
  (patch_buf_bytes u32) (effect_buf_bytes u32) (tree_snapshot_bytes u32) (mmq_buf_bytes u32) (mcache_slots u32)
  (mcache_max_entries u32) (mcache_pool_bytes u32) (reload_amst_bytes u32) (bc_max_bytes u32) (bc_max_consts u32)
  (bc_max_strs u32) (code_str_arena_bytes u32) (bc_verify_scratch_bytes u32))
(struct-layout AmCodeSlot (loaded u8) (is_aot u8) (aot_has_render_row u8) (aot usize) (cap_mask u32) (schema_hash u64)
  (desc usize) (desc_len u32) (bc usize) (bc_len u32) (hdr (array u64 6)) (fn_table usize) (code usize) (consts usize)
  (strs usize) (str_arena AmArena))
;; An app up to its profile. Arrays of other structs are arrays of words here.
(struct-layout AmApp (magic u32) (host_policy_mask u32) (owner_tid usize) (busy u32) (owns_slab u8) (slab usize)
  (slab_free usize) (gc_runs u32) (gc_compactions u32) (cfg AmSlabConfig) (mcache_mask u32) (slab_bytes usize)
  (frame AmArena) (nursery (array AmArena 2)) (old_gen (array AmArena 2)) (scratch AmArena) (patch_buf usize)
  (effect_buf usize) (tree_buf (array usize 2)) (mmq_buf usize) (fwd_frame usize) (fwd_nursery usize) (fwd_old usize)
  (fwd_code (array usize 2)) (verify_scratch usize) (reload_buf usize) (mcache usize) (mcache_pool usize)
  (mcache_pool_used u32) (mcache_count u32) (mcache_env_gen u32) (mreqs (array u64 2560)) (mreq_count u32) (mmq_len u32)
  (vm_regs usize) (vm_state (array u64 514)) (ev_recs (array u64 8192)) (consumed (array u32 2048))
  (text_revs (array u32 2048)) (scroll_acks (array u32 3072)) (staged_scroll (array u64 4096)) (staged_sv (array u64 2048))
  (staged_edit (array u64 3072)) (code (array AmCodeSlot 2)) (code_active u32) (state_active u32) (old_active u32)
  (tree_active u32) (has_tree u8) (force_full_reset u8) (unacked_effects u8) (profile u8))
;; A node is written as whole words. The words of its style are 8 to 15 from the header on.
(struct-layout AmVNodeObj (hdr u64) (kind u8) (prop_count u8) (bind_count u8) (flags u8) (child_count u32) (key i64)
  (field_id u32) (list_id u32) (lazy_total_items u32) (lazy_item_h_q4 u32) (lazy_base_overscan u16) (lazy_max_overscan u16)
  (scroll_target_y_q4 i64) (scroll_jump_seq u32) (pad1 u32) (style (array u32 15)) (props usize) (binds usize)
  (children usize))

;; ---- Memory ----

;; Typed pointers to one address, or to two. The Wasm32 compiler puts such a leaf in line while it has at most four
;; callers. That saves the call and a check of the upper half of the address, so the busiest places have their own.
(def- views ((a i64)) -> (values (ptr u64 mut) (ptr u32 mut)) (return (values a a)))
(def- arena-at ((a i64)) -> (values (ptr u64 mut) (ptr u32 mut)) (return (values a a)))
(def- bytes-at ((a i64) (b i64)) -> (values (ptr u8 mut) (ptr u8 mut)) (return (values a b)))
(def- str-bytes ((a i64) (b i64)) -> (values (ptr u8 mut) (ptr u8 mut)) (return (values a b)))
(def- cmp-bytes ((a i64) (b i64)) -> (values (ptr u8 mut) (ptr u8 mut)) (return (values a b)))
(def- str-u32 ((a i64) (b i64)) -> (values (ptr u32 mut) (ptr u32 mut)) (return (values a b)))
(def- cmp-u32 ((a i64) (b i64)) -> (values (ptr u32 mut) (ptr u32 mut)) (return (values a b)))
(def- words-at ((a i64) (b i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))
(def- str-words ((a i64) (b i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))
(def- cmp-words ((a i64) (b i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))
(def- utf8-words ((a i64) (b i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))
(def- records ((a i64) (b i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))
(def- cell ((a i64) (b i64)) -> (values (ptr u64 mut) (ptr u64 mut)) (return (values a b)))

(def- slot-and-app ((a i64) (b i64)) -> (values (ptr u64 mut) (ptr u32 mut)) (return (values a b)))

;; The word or the byte at an address, and a store of one. Where speed matters, a leaf indexes a typed pointer instead,
;; which saves a call but costs Wasm32 a range check of five times the size.
(def- peek ((a i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (same (ptr u64 mut))) (call-leaf cell a a) (return (ptr-load-u64 q 0))))
(def- poke ((a i64) (v i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (same (ptr u64 mut))) (call-leaf cell a a) (ptr-put-u64! q 0 v) (return 0)))
(def- peek8 ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (same (ptr u8 mut))) (call-leaf bytes-at a a) (return (ptr-load-u8 p 0))))

;; Word k, of the size of an address, in the record at a. The view starts at the word, so Wasm32 checks no index.
(def- word ((a i64) (k i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf arena-at (+ a (shl k (if (= (sizeof AmWord) 4) 2 3))))
    (return (if (= (sizeof AmWord) 4) (ptr-load-u32 d 0) (ptr-load-u64 q 0)))))

;; Copy n bytes between disjoint ranges without reading or writing past n.
(def- copy ((dst i64) (src i64) (n i64)) -> i64
  (let ((i i64 0))
    (if (>= n 8)
      (progn
        (if (= (sizeof AmWord) 8)
          (while (<= i (- n 32))
            (let-mv ((d (ptr u64 mut)) (s (ptr u64 mut))) (call-leaf words-at (+ dst i) (+ src i))
              (ptr-put-u64! d 0 (ptr-load-u64 s 0))
              (ptr-put-u64! d 1 (ptr-load-u64 s 1))
              (ptr-put-u64! d 2 (ptr-load-u64 s 2))
              (ptr-put-u64! d 3 (ptr-load-u64 s 3)))
            (set! i (+ i 32))))
        (while (<= i (- n 8))
          (let-mv ((d (ptr u64 mut)) (s (ptr u64 mut))) (call-leaf words-at (+ dst i) (+ src i))
            (ptr-put-u64! d 0 (ptr-load-u64 s 0)))
          (set! i (+ i 8)))
        (if (< i n)
          (let-mv ((d (ptr u64 mut)) (s (ptr u64 mut))) (call-leaf words-at (+ dst (- n 8)) (+ src (- n 8)))
            (ptr-put-u64! d 0 (ptr-load-u64 s 0))))
        (return 0)))
    (if (>= n 4)
      (let-mv ((d0 (ptr u32 mut)) (s0 (ptr u32 mut))) (call-leaf str-u32 dst src)
        (let-mv ((d1 (ptr u32 mut)) (s1 (ptr u32 mut))) (call-leaf str-u32 (+ dst (- n 4)) (+ src (- n 4)))
          (let ((w0 i64 (ptr-load-u32 s0 0)) (w1 i64 (ptr-load-u32 s1 0)))
            (ptr-put-u32! d0 0 w0)
            (ptr-put-u32! d1 0 w1)
            (return 0)))))
    (while (< i n)
      (let-mv ((d (ptr u8 mut)) (s (ptr u8 mut))) (call-leaf bytes-at (+ dst i) (+ src i)) (ptr-put-u8! d 0 (ptr-load-u8 s 0)))
      (set! i (+ i 1)))
    (return 0)))

;; Strict RFC 3629 check of n bytes: 1 or 0. A NUL is allowed. The private leaf takes whole words, as its callers have them.
(def- utf8-valid ((s i64) (n i64)) -> i64
  ;; `more` bytes of the current character are still to come, the next one from lo to hi.
  (let ((i i64 0)
        (more i64 0)
        (lo i64 128)
        (hi i64 191))
    (let-mv ((p (ptr u8 mut)) (same (ptr u8 mut)))
      (call-leaf bytes-at s s)
      (while (< i n)
        (if (= more 0)
          (progn
            (if (= (sizeof AmWord) 8)
              (while (<= i (- n 32))
                (let-mv ((q (ptr u64 mut)) (q2 (ptr u64 mut))) (call-leaf utf8-words (+ s i) (+ s i))
                  (if (!= (bit-and (bit-or (bit-or (ptr-load-u64 q 0) (ptr-load-u64 q 1))
                                           (bit-or (ptr-load-u64 q 2) (ptr-load-u64 q 3))) 0x8080808080808080) 0)
                    (break)))
                (set! i (+ i 32))))
            (while (<= i (- n 8))
              (let-mv ((q (ptr u64 mut)) (q2 (ptr u64 mut))) (call-leaf utf8-words (+ s i) (+ s i))
                (if (!= (bit-and (ptr-load-u64 q 0) 0x8080808080808080) 0) (break)))
              (set! i (+ i 8)))
            (if (= i n) (return 1))))
        (let ((b i64 (if (= (sizeof AmWord) 4) (call-leaf peek8 (+ s i)) (ptr-load-u8 p i))))
          (if (!= more 0)
            (progn
              (if (or (< b lo) (> b hi)) (return 0))
              (set! more (- more 1))
              (set! lo 128)
              (set! hi 191))
            (if (> b 127)
              (progn
                (if (or (< b 194) (> b 244)) (return 0))
                (set! more
                  (cond
                    ((< b 224) 1)
                    ((< b 240) 2)
                    (t 3)))
                ;; The second byte also rules out overlong forms, surrogates and values past U+10FFFF.
                (if (= b 224) (set! lo 160))
                (if (= b 240) (set! lo 144))
                (if (= b 237) (set! hi 159))
                (if (= b 244) (set! hi 143))))))
        (set! i (+ i 1))))
    (return (if (= more 0) 1 0))))

;; ---- Context ----
;; The context is a typed view of 64-bit words, whose loads and stores are single instructions: --verify-ir takes no field-get
;; or field-put! of a C record without --allow-extern-c. The field at byte offset o is in word o / 8. nspaces is the low half of
;; a word and depth the high one, and so are cap_mask and trap. On Wasm32 app and code_slot are low halves too, and arena a high one.

;; Record the first error of a turn and return the code.
(def- fail ((c (ptr u64 mut)) (code i64)) -> i64
  (let ((w i64 (ptr-load-u64 c (/ (offsetof AmExecCtx trap) 8))))
    (if (= (shr w 32) 0) (ptr-put-u64! c (/ (offsetof AmExecCtx trap) 8) (bit-or w (shl code 32)))))
  (return code))

;; Fail with a code, which *err also takes unless it is null. The value is AM_NIL (1).
(def- reject ((c (ptr u64 mut)) (err (ptr u32 mut)) (code i64)) -> i64
  (if (not (ptr-null? err)) (ptr-put-u32! err 0 (bit-and code 4294967295)))
  (call-leaf fail c code)
  (return 1))

;; Succeed with v.
(def- done ((err (ptr u32 mut)) (v i64)) -> i64
  (if (not (ptr-null? err)) (ptr-put-u32! err 0 0))
  (return v))

;; Finish a constructor that returned a value and a status. Only a status other than 0 is a failure. The value says
;; nothing about it: Android tags heap addresses in their top byte, so a good value may have any sign.
(def- finish ((c (ptr u64 mut)) (err (ptr u32 mut)) (v i64) (status i64)) -> i64
  (return (if (!= status 0) (call-leaf reject c err status) (call-leaf done err v))))

;; Take `units` from the work budget: 0, or AM_ERR_FUEL (-5), which empties it.
(def- charge ((c (ptr u64 mut)) (units i64)) -> i64
  (let ((left i64 (- (ptr-load-u64 c (/ (offsetof AmExecCtx work) 8)) (if (< units 0) 0 units))))
    (ptr-put-u64! c (/ (offsetof AmExecCtx work) 8) (if (< left 0) 0 left))
    (return (if (< left 0) (call-leaf fail c -5) 0))))

;; Charge one unit of fuel, which must leave some, or fail with AM_ERR_FUEL (-5) and none left. Then enter one of 256
;; levels, or fail with AM_ERR_STACK (-6).
(def am_rt_enter_fn ((c (ptr u64 mut))) -> i32
  (let ((fuel i64 (- (ptr-load-u64 c (/ (offsetof AmExecCtx fuel) 8)) 1))
        (levels i64 (ptr-load-u64 c (/ (offsetof AmExecCtx depth) 8))))
    (if (<= fuel 0) (progn (ptr-put-u64! c (/ (offsetof AmExecCtx fuel) 8) 0) (return (call-leaf fail c -5))))
    (ptr-put-u64! c (/ (offsetof AmExecCtx fuel) 8) fuel)
    (if (u>= levels (shl 256 32)) (return (call-leaf fail c -6)))
    (ptr-put-u64! c (/ (offsetof AmExecCtx depth) 8) (+ levels (shl 1 32)))
    (return 0)))

;; Leave a level.
(def am_rt_leave_fn ((c (ptr u64 mut))) -> void
  (let ((levels i64 (ptr-load-u64 c (/ (offsetof AmExecCtx depth) 8))))
    (if (u>= levels (shl 1 32)) (ptr-put-u64! c (/ (offsetof AmExecCtx depth) 8) (- levels (shl 1 32))))))

;; Take `units` of fuel, which must leave some, or fail with AM_ERR_FUEL and none left.
(def am_rt_charge_fuel ((c (ptr u64 mut)) (units i64)) -> i32
  (let ((left i64 (- (ptr-load-u64 c (/ (offsetof AmExecCtx fuel) 8)) (if (< units 0) 0 units))))
    (ptr-put-u64! c (/ (offsetof AmExecCtx fuel) 8) (if (<= left 0) 0 left))
    (return (if (<= left 0) (call-leaf fail c -5) 0))))

;; ---- Checked arithmetic ----
;; The helpers generated C11 calls for the signed 59-bit operations whose result can leave the range. Addition and
;; subtraction, range, conversion and clamping stay inline in am_mem.h, because the compiler folds those into the
;; surrounding checks. A value is in range exactly when the five bits above it are copies of its sign, as in the VM's
;; evaluator. An error leaves the output word untouched, so the word travels as an address rather than a typed pointer
;; that the leaf would check before it knows whether there is a result.

;; Multiplication as a C bool: 1 with the product stored, or 0 when an operand or the product is out of range. The
;; wrapping product divided back by a recovers b only when nothing wrapped, which is the VM's own test.
(def am_mob_mul ((a i64) (b i64) (out c-ptr)) -> i32
  (if (or (!= (sar (shl a 5) 5) a) (!= (sar (shl b 5) 5) b)) (return 0))
  (if (= a 0) (progn (call-leaf poke out 0) (return 1)))
  (let ((r i64 (* a b)))
    (if (or (!= (/ r a) b) (!= (sar (shl r 5) 5) r)) (return 0))
    (call-leaf poke out r)
    (return 1)))

;; Truncating division and remainder: 0, -3 for a zero divisor, or -2 when an operand or the quotient is out of range.
;; The remainder of the smallest value by -1 is 0, so only division can lose its result that way.
(def am_mob_div_trunc ((a i64) (b i64) (out c-ptr)) -> i32
  (if (or (!= (sar (shl a 5) 5) a) (!= (sar (shl b 5) 5) b)) (return -2))
  (if (= b 0) (return -3))
  (let ((r i64 (/ a b)))
    (if (!= (sar (shl r 5) 5) r) (return -2))
    (call-leaf poke out r)
    (return 0)))
(def am_mob_mod_trunc ((a i64) (b i64) (out c-ptr)) -> i32
  (if (or (!= (sar (shl a 5) 5) a) (!= (sar (shl b 5) 5) b)) (return -2))
  (if (= b 0) (return -3))
  (call-leaf poke out (mod a b))
  (return 0))

;; Shifts by 0 through 58: 0, -4 for any other count, or -2 for an operand or a left-shifted result out of range. The
;; unsigned count test rejects negative and wide counts together, as the VM's does. A logical right shift works on the
;; explicit 59-bit width, so shifting -1 by 1 gives the largest value and shifting by 0 gives the value itself.
(def am_mob_shl ((a i64) (s i64) (out c-ptr)) -> i32
  (if (!= (sar (shl a 5) 5) a) (return -2))
  (if (u> s 58) (return -4))
  (let ((k i64 (+ s 5)))
    (if (!= (sar (shl a k) k) a) (return -2))
    (call-leaf poke out (shl a s))
    (return 0)))
(def am_mob_shr_arith ((a i64) (s i64) (out c-ptr)) -> i32
  (if (!= (sar (shl a 5) 5) a) (return -2))
  (if (u> s 58) (return -4))
  (call-leaf poke out (sar a s))
  (return 0))
(def am_mob_shr_log ((a i64) (s i64) (out c-ptr)) -> i32
  (if (!= (sar (shl a 5) 5) a) (return -2))
  (if (u> s 58) (return -4))
  (call-leaf poke out (if (= s 0) a (shr (shl a 5) (+ s 5))))
  (return 0))

;; ---- Objects ----
;; The header of an object is one word: kind, arena id << 8, flags << 16 and payload length << 32. Payloads start at
;; word 1. Tags are 2 string, 3 vector, 4 struct, 5 VNode and 6 pair.

;; 1 and the used bytes after them if the n bytes at p lie in an arena, or 0 and 0. This is the generic object
;; lookup's bound: object asks it for a header and then holds the payload to what follows, and the Phase 0 table
;; asks it directly, on Wasm32 as well as natively. text-of and vec-or-nil keep narrower 64-bit fast-path checks
;; of their own, and both fall back to object whenever those don't settle the value. One unsigned subtraction at the pointer's width catches an
;; address below the base, because that difference wraps to a number no used size reaches.
(def- arena-contains ((a i64) (p i64) (n i64)) -> (values i64 i64)
  (if (= a 0) (return (values 0 0)))
  (let-mv ((q (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views a)
    (let* ((small i64 (if (= (sizeof AmWord) 4) 1 0)) (base i64 (if (= small 1) (ptr-load-u32 d 0) (ptr-load-u64 q 0)))
           (used i64 (if (= small 1) (ptr-load-u32 d 2) (ptr-load-u64 q 2)))
           (off i64 (if (= small 1) (bit-and (- p base) 4294967295) (- p base))))
      (if (and (!= base 0) (u>= used n) (u<= off (- used n))) (return (values 1 (- (- used n) off))))
      (return (values 0 0)))))

;; The object that v names and the length of its payload, or length -1. v must have the tag, and the first space that holds
;; its address must hold the whole object, with that kind, that arena and a length that suits it.
(def- object ((c (ptr u64 mut)) (v i64) (tag i64)) -> (values (ptr u64 mut) i64)
  (let ((at i64 (if (= (sizeof AmWord) 4) (bit-and v 4294967288) (- v tag))) (i i64 0)
        (n i64 (bit-and (ptr-load-u64 c (/ (offsetof AmExecCtx nspaces) 8)) 4294967295)))
    (if (!= (bit-and v 7) tag) (return (values 0 -1)))
    (while (< i n)
      (let-mv ((o (ptr u64 mut)) (s (ptr u64 mut))) (call-leaf words-at at
          (if (= (sizeof AmWord) 4) (call-leaf word (ptr-addr c) (+ (/ (offsetof AmExecCtx spaces) 4) (bit-and i 7)))
            (ptr-load-u64 c (+ (/ (offsetof AmExecCtx spaces) 8) (bit-and i 7)))))
        (let-mv ((inside i64) (left i64)) (call-leaf arena-contains (ptr-addr s) at 8)
          (if (!= inside 0)
              (let* ((h i64 (ptr-load-u64 o 0)) (size i64 (shr h 32))
                     (id i64 (if (= (sizeof AmWord) 4) (shr (ptr-load-u64 s 1) 32) (ptr-load-u64 s 3))))
                (if (and (= (bit-and h 65535) (bit-or tag (shl (bit-and id 255) 8))) (u<= size left))
                  ;; Strings (and any other tag the caller names) have any length, vectors whole words, pairs two words,
                  ;; structs as many fields as their first word says, and VNodes 144 bytes, or 128 on Wasm32, first.
                  (if (cond
                        ((= tag 3) (= (bit-and size 7) 0))
                        ((= tag 6) (= size 16))
                        ((= tag 4) (and (>= size 8) (= size (+ 8 (shl (shr (ptr-load-u64 o 1) 32) 3)))))
                        ((= tag 5) (>= size (- (sizeof AmVNodeObj) 8)))
                        (t (= 0 0)))
                    (return (values (ptr-addr o) size))))
                (return (values 0 -1))))))
      (set! i (+ i 1)))
    (return (values 0 -1))))

;; ---- Arenas for the C runtime ----
;; am_runtime.c is the only C caller. Every build that links it also links this leaf, because it already calls the
;; am_rt_* constructors above, so these names stay hidden and an app that owns a like-named helper cannot replace one.
;; An arena is three words of the pointer's width (base, capacity, used) and its id, and spaces[0] does not need a
;; case of its own: object visits the spaces in order, so the frame arena that holds most values still comes first.

;; Empty an arena without touching its bytes, which the next allocations write over.
(def am_rt_s_arena_reset ((a c-ptr)) -> void
  (let-mv ((q (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views a)
    (if (= (sizeof AmWord) 4) (ptr-put-u32! d 2 0) (ptr-put-u64! q 2 0)))
  (return))

;; Take need bytes, which the caller has rounded up to 8, from an arena: the block and the arena's id, or 0 for a
;; missing arena or base, an arena used past its end, or a block that does not fit what remains.
(def- bump ((arena i64) (need i64)) -> (values i64 i64)
  (if (= arena 0) (return (values 0 0)))
  (let-mv ((q (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views arena)
    (let* ((small i64 (if (= (sizeof AmWord) 4) 1 0)) (base i64 (if (= small 1) (ptr-load-u32 d 0) (ptr-load-u64 q 0)))
           (cap i64 (if (= small 1) (ptr-load-u32 d 1) (ptr-load-u64 q 1)))
           (used i64 (if (= small 1) (ptr-load-u32 d 2) (ptr-load-u64 q 2))))
      ;; Sizes compare unsigned here and below, so that an arena in use past its end is full.
      (if (or (= base 0) (u> used cap) (u> need (- cap used))) (return (values 0 0)))
      (if (= small 1) (ptr-put-u32! d 2 (bit-and (+ used need) 4294967295)) (ptr-put-u64! q 2 (+ used need)))
      (return (values (+ base used) (bit-and (ptr-load-u32 d (if (= small 1) 3 6)) 255))))))

;; Take a raw block of n bytes, rounded up to 8, with no header and nothing cleared. Rounding that wraps fits nothing.
(def am_rt_s_arena_alloc_raw ((a c-ptr) (n usize)) -> c-ptr
  (let ((need i64 (bit-and (+ n 7) -8)))
    (if (u< need n) (return 0))
    (let-mv ((at i64) (id i64)) (call-leaf bump a need) (return at))))

;; Record the first error of a turn and return it. A missing context records nothing, which the arithmetic entry
;; points of am_runtime.c rely on.
(def am_rt_s_ctx_fail ((c c-ptr) (err i32)) -> i32
  (if (= c 0) (return err))
  (let-mv ((q (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views c) (return (call-leaf fail q err))))

;; The checked header of the object that v names, or 0. This is object without its payload length.
(def am_rt_s_val_obj ((c c-ptr) (v u64) (tag i32)) -> c-ptr
  (let-mv ((q (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views c)
    (let-mv ((o (ptr u64 mut)) (size i64)) (call-leaf object q v tag) (return (ptr-addr o)))))

;; The payload of a string or a vector, by its tag, or 0. Its length goes to *n, in bytes for a string and in values
;; for a vector, and a refusal leaves *n as the caller left it.
(def am_rt_s_payload ((c c-ptr) (v u64) (tag i32) (n c-ptr)) -> c-ptr
  (let-mv ((q (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views c)
    (let-mv ((o (ptr u64 mut)) (size i64)) (call-leaf object q v tag)
      (if (< size 0) (return 0))
      (let-mv ((p (ptr u64 mut)) (w (ptr u32 mut))) (call-leaf views n)
        (ptr-put-u32! w 0 (if (= tag 3) (shr size 3) size)))
      (return (+ (ptr-addr o) 8)))))

;; The fields of a struct object, which follow its header and the word that counts them.
(def am_rt_s_struct_fields ((s c-ptr)) -> c-ptr (return (+ s 16)))

;; The string that v names and its length, or length -1. 64-bit targets look in the frame arena and in space 3, which
;; holds the literals of the module, before they search.
(def- text-of ((c (ptr u64 mut)) (v i64)) -> (values (ptr u64 mut) i64)
  (if (= (sizeof AmWord) 8)
    (let ((i i64 0) (n i64 (bit-and (ptr-load-u64 c (/ (offsetof AmExecCtx nspaces) 8)) 4294967295)))
      (while (< i n)
        (let-mv ((o (ptr u64 mut)) (s (ptr u64 mut))) (call-leaf words-at (- v 2) (ptr-load-u64 c (+ (/ (offsetof AmExecCtx spaces) 8) (bit-and i 7))))
          (if (not (ptr-null? s))
            (let ((off i64 (- (ptr-addr o) (ptr-load-u64 s 0))) (end i64 (ptr-load-u64 s 2)))
              (if (and (u< off end) (= (bit-and off 7) 0) (<= (+ off 8) end))
                (let ((h i64 (ptr-load-u64 o 0)))
                  (if (and (= (bit-and h 65535) (+ 2 (shl (bit-and (ptr-load-u64 s 3) 255) 8)))
                           (<= (+ (+ off (shr h 32)) 8) end))
                    (return (values (ptr-addr o) (shr h 32)))))))))
        (set! i (+ i 3)))))
  (let-mv ((o (ptr u64 mut)) (n i64)) (call-leaf object c v 2)
    (return (values (ptr-addr o) n))))

;; The vector that v names and its length in values, or length -1, and for nil no vector and length 0.
(def- vec-or-nil ((c (ptr u64 mut)) (v i64)) -> (values i64 i64)
  (if (= v 1) (return (values 0 0)))
  (if (and (= (sizeof AmWord) 8) (!= (bit-and (ptr-load-u64 c (/ (offsetof AmExecCtx nspaces) 8)) 4294967295) 0))
    (let-mv ((o (ptr u64 mut)) (s (ptr u64 mut))) (call-leaf words-at (- v 3) (ptr-load-u64 c (/ (offsetof AmExecCtx spaces) 8)))
      (if (not (ptr-null? s))
        (let ((off i64 (- (ptr-addr o) (ptr-load-u64 s 0))) (end i64 (ptr-load-u64 s 2)))
          (if (and (u< off end) (= (bit-and off 7) 0) (<= (+ off 8) end))
            ;; The kind, the arena, and a length in whole words.
            (let ((h i64 (ptr-load-u64 o 0)))
              (if (and (= (bit-and h 0x70000ffff) (+ 3 (shl (bit-and (ptr-load-u64 s 3) 255) 8)))
                       (<= (+ (+ off (shr h 32)) 8) end))
                (return (values (ptr-addr o) (shr h 35))))))))))
  (let-mv ((o (ptr u64 mut)) (n i64)) (call-leaf object c v 3)
    (return (values (ptr-addr o) (sar n 3)))))

;; Allocate an object whose payload the caller fills: the object and its value, or 0 if it does not fit. The padding
;; after the payload is zeroed, so that the bytes of an arena stay deterministic.
(def- alloc-in ((arena i64) (tag i64) (size i64)) -> (values (ptr u64 mut) i64)
  (if (> size 4294967280) (return (values 0 0)))
  (let ((need i64 (bit-and (+ size 15) -8)))
    (let-mv ((at i64) (id i64)) (call-leaf bump arena need)
      (if (= at 0) (return (values 0 0)))
      (let-mv ((o (ptr u64 mut)) (tail (ptr u64 mut))) (call-leaf words-at at (+ at (- need 8)))
        (if (!= (bit-and size 7) 0) (ptr-put-u64! tail 0 0))
        (ptr-put-u64! o 0 (bit-or (bit-or tag (shl id 8)) (shl size 32)))
        (return (values (ptr-addr o) (+ at tag)))))))

;; Charge `units` of work, then allocate a new object of a turn, and set *err. The object and its value are 0 on failure.
(def- new-obj-from ((c (ptr u64 mut)) (tag i64) (size i64) (units i64) (err (ptr u32 mut))) -> (values (ptr u64 mut) i64)
  (if (!= (call-leaf charge c units) 0) (progn (call-leaf reject c err -5) (return (values 0 0))))
  (let-mv ((o (ptr u64 mut)) (v i64))
    (call-leaf alloc-in (shr (ptr-load-u64 c (/ (offsetof AmExecCtx arena) 8)) (if (= (sizeof AmWord) 4) 32 0)) tag size)
    (if (= v 0) (call-leaf reject c err -7) (call-leaf done err 0))
    (return (values (ptr-addr o) v))))

;; The same with the usual case in line for 64-bit targets. Here and below, bytes in use so near the top of a word that
;; the new end wraps around leave no room, as in alloc-in.
(def- new-obj ((c (ptr u64 mut)) (tag i64) (size i64) (units i64) (err (ptr u32 mut))) -> (values (ptr u64 mut) i64)
  (if (and (= (sizeof AmWord) 8) (>= (ptr-load-u64 c (/ (offsetof AmExecCtx work) 8)) units) (<= size 4294967280))
    (let-mv ((a (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf arena-at (ptr-load-u64 c (/ (offsetof AmExecCtx arena) 8)))
      (if (not (ptr-null? a))
        (let* ((base i64 (ptr-load-u64 a 0)) (used i64 (ptr-load-u64 a 2)) (end i64 (+ used (bit-and (+ size 15) -8))))
          (if (and (!= base 0) (u< used end) (u<= end (ptr-load-u64 a 1)))
            (let-mv ((o (ptr u64 mut)) (z (ptr u64 mut))) (call-leaf words-at (+ base used) (- (+ base end) 8))
              (ptr-put-u64! c (/ (offsetof AmExecCtx work) 8) (- (ptr-load-u64 c (/ (offsetof AmExecCtx work) 8)) units))
              (ptr-put-u64! a 2 end)
              ;; The last word first, which holds the padding. It is the header itself in an empty object.
              (ptr-put-u64! z 0 0)
              (ptr-put-u64! o 0 (bit-or (bit-or tag (shl (bit-and (ptr-load-u64 a 3) 255) 8)) (shl size 32)))
              (if (not (ptr-null? err)) (ptr-put-u32! err 0 0))
              (return (values (ptr-addr o) (+ (ptr-addr o) tag)))))))))
  (let-mv ((o (ptr u64 mut)) (v i64)) (call-leaf new-obj-from c tag size units err)
    (return (values (ptr-addr o) v))))

;; ---- Strings ----

;; A string of n bytes at utf8. 64-bit targets check and copy pure ASCII in one word-wide pass when the arena has room.
(def am_rt_mk_str ((c (ptr u64 mut)) (utf8 c-ptr) (n u32) (err (ptr u32 mut))) -> u64
  (let* ((size i64 (bit-and n 4294967295)) (need-work i64 (+ 1 (shr size 4))))
    (if (and (= (sizeof AmWord) 8) (>= (ptr-load-u64 c (/ (offsetof AmExecCtx work) 8)) need-work)
             (or (= size 0) (!= utf8 0)) (<= size 4294967280))
      (let-mv ((a (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf arena-at (ptr-load-u64 c (/ (offsetof AmExecCtx arena) 8)))
        (if (not (ptr-null? a))
          (let* ((base i64 (ptr-load-u64 a 0)) (used i64 (ptr-load-u64 a 2)) (end i64 (+ used (bit-and (+ size 15) -8))))
            (if (and (!= base 0) (u< used end) (u<= end (ptr-load-u64 a 1)))
              (let ((at i64 (+ base used)) (dst i64 (+ (+ base used) 8)) (i i64 0) (ascii i64 1) (mask i64 0x8080808080808080))
                (while (<= i (- size 32))
                  (let-mv ((q (ptr u64 mut)) (p (ptr u64 mut))) (call-leaf str-words (+ dst i) (+ utf8 i))
                    (let ((w0 i64 (ptr-load-u64 p 0)) (w1 i64 (ptr-load-u64 p 1))
                          (w2 i64 (ptr-load-u64 p 2)) (w3 i64 (ptr-load-u64 p 3)))
                      (if (!= (bit-and (bit-or (bit-or w0 w1) (bit-or w2 w3)) mask) 0) (progn (set! ascii 0) (break)))
                      (ptr-put-u64! q 0 w0)
                      (ptr-put-u64! q 1 w1)
                      (ptr-put-u64! q 2 w2)
                      (ptr-put-u64! q 3 w3)))
                  (set! i (+ i 32)))
                (if (= ascii 1)
                  (while (<= i (- size 8))
                    (let-mv ((q (ptr u64 mut)) (p (ptr u64 mut))) (call-leaf str-words (+ dst i) (+ utf8 i))
                      (let ((w i64 (ptr-load-u64 p 0)))
                        (if (!= (bit-and w mask) 0) (progn (set! ascii 0) (break)))
                        (ptr-put-u64! q 0 w)))
                    (set! i (+ i 8))))
                (if (and (= ascii 1) (< i size))
                  (let-mv ((last (ptr u64 mut)) (z2 (ptr u64 mut))) (call-leaf str-words (- (+ base end) 8) (- (+ base end) 8))
                    (ptr-put-u64! last 0 0)
                    (if (>= size 8)
                      (let-mv ((q (ptr u64 mut)) (p (ptr u64 mut))) (call-leaf str-words (+ dst (- size 8)) (+ utf8 (- size 8)))
                        (let ((w i64 (ptr-load-u64 p 0)))
                          (if (!= (bit-and w mask) 0) (set! ascii 0) (ptr-put-u64! q 0 w))))
                      (while (< i size)
                        (let-mv ((q (ptr u8 mut)) (p (ptr u8 mut))) (call-leaf str-bytes (+ dst i) (+ utf8 i))
                          (let ((b i64 (ptr-load-u8 p 0)))
                            (if (> b 127) (progn (set! ascii 0) (break)))
                            (ptr-put-u8! q 0 b)))
                        (set! i (+ i 1))))))
                (if (= ascii 1)
                  (let-mv ((o (ptr u64 mut)) (o2 (ptr u64 mut))) (call-leaf str-words at at)
                    (ptr-put-u64! c (/ (offsetof AmExecCtx work) 8) (- (ptr-load-u64 c (/ (offsetof AmExecCtx work) 8)) need-work))
                    (ptr-put-u64! a 2 end)
                    (ptr-put-u64! o 0 (bit-or (+ 2 (shl (bit-and (ptr-load-u64 a 3) 255) 8)) (shl size 32)))
                    (if (not (ptr-null? err)) (ptr-put-u32! err 0 0))
                    (return (+ at 2))))))))))
    (if (!= (call-leaf charge c need-work) 0) (return (call-leaf reject c err -5)))
    (if (and (!= size 0) (= utf8 0)) (return (call-leaf reject c err -1)))
    (if (= (call-leaf utf8-valid utf8 size) 0) (return (call-leaf reject c err -24)))
    (let-mv ((o (ptr u64 mut)) (v i64))
      (call-leaf alloc-in (shr (ptr-load-u64 c (/ (offsetof AmExecCtx arena) 8)) (if (= (sizeof AmWord) 4) 32 0)) 2 size)
      (if (= v 0) (return (call-leaf reject c err -7)))
      (if (!= size 0) (call-leaf copy (+ (ptr-addr o) 8) utf8 size))
      (return (call-leaf done err v)))))

;; Make a frozen string of n valid bytes for a code slot: its value, or 0 if it does not fit in the arena.
(def- literal ((arena i64) (utf8 i64) (n i64)) -> i64
  (let-mv ((o (ptr u64 mut)) (v i64)) (call-leaf alloc-in arena 2 n)
    (if (!= v 0)
      (progn
        (ptr-put-u64! o 0 (bit-or (ptr-load-u64 o 0) 65536))
        (if (!= n 0) (call-leaf copy (+ (ptr-addr o) 8) utf8 n))))
    (return v)))

;; Make the string table of a verified module: n entries, each the offset and the length of its bytes in the pool that
;; follows them. Returns 0 or AM_ERR_OOM.
(def am_rt_s_literals ((arena c-ptr) (entries c-ptr) (n i64) (strs c-ptr)) -> i32
  (let ((i i64 0))
    (while (< i n)
      (let* ((e i64 (call-leaf peek (+ entries (shl i 3))))
             (v i64 (call-leaf literal arena (+ (+ entries (shl n 3)) (bit-and e 4294967295)) (shr e 32))))
        (if (= v 0) (return -7))
        (call-leaf poke (+ strs (shl i 3)) v))
      (set! i (+ i 1)))
    (return 0)))

;; The AOT code slot whose string arena is a space of the context: 0 if there is none, or -1 if both slots are.
(def- const-slot ((c (ptr u64 mut)) (app i64)) -> i64
  (let ((slot i64 (bit-and (ptr-load-u64 c (/ (offsetof AmExecCtx code_slot) 8)) (if (= (sizeof AmWord) 4) 4294967295 -1)))
        (i i64 (bit-and (ptr-load-u64 c (/ (offsetof AmExecCtx nspaces) 8)) 4294967295))
        (code i64 (+ app (+ (offsetof AmApp code) (offsetof AmCodeSlot str_arena)))))
    ;; code is the string arena of slot 0, and slot + heap that of the cached slot.
    (if (or (= slot 0) (!= i 4)
            (!= (if (= (sizeof AmWord) 4) (call-leaf word (ptr-addr c) (+ (/ (offsetof AmExecCtx spaces) 4) 3))
                  (ptr-load-u64 c (+ (/ (offsetof AmExecCtx spaces) 8) 3)))
              (+ slot (offsetof AmCodeSlot str_arena))))
      (progn
        (set! slot 0)
        (while (> i 0)
          (set! i (- i 1))
          (let ((at i64 (if (= (sizeof AmWord) 4) (call-leaf word (ptr-addr c) (+ (/ (offsetof AmExecCtx spaces) 4) (bit-and i 7)))
                          (ptr-load-u64 c (+ (/ (offsetof AmExecCtx spaces) 8) (bit-and i 7))))))
            (if (or (= at code) (= at (+ code (sizeof AmCodeSlot))))
              (progn
                (if (!= slot 0) (return -1))
                (set! slot (- at (offsetof AmCodeSlot str_arena)))))))
        (if (= slot 0) (return 0))))
    ;; loaded and is_aot are the first two bytes of the slot.
    (return (if (= (bit-and (call-leaf peek slot) 65535) 257) slot 0))))

;; Literal i of the AOT slot, made of `size` bytes at utf8 on first use, and a status.
(def- slot-str ((app i64) (slot i64) (i i64) (utf8 i64) (size i64)) -> (values i64 i64)
  (if (= slot -1) (return (values 0 -1)))
  (let-mv ((q (ptr u64 mut)) (cfg (ptr u32 mut))) (call-leaf views app)
    (if (>= i (ptr-load-u32 cfg (/ (+ (offsetof AmApp cfg) (offsetof AmSlabConfig bc_max_strs)) 4))) (return (values 0 -7))))
  (let* ((at i64 (+ (call-leaf word slot (/ (offsetof AmCodeSlot strs) (sizeof AmWord))) (shl i 3))) (known i64 (call-leaf peek at)))
    (if (!= known 0) (return (values known 0)))
    (if (or (> size 65535) (and (!= size 0) (= utf8 0))) (return (values 0 -1)))
    (if (= (call-leaf utf8-valid utf8 size) 0) (return (values 0 -24)))
    (set! known (call-leaf literal (+ slot (offsetof AmCodeSlot str_arena)) utf8 size))
    (if (= known 0) (return (values 0 -7)))
    (call-leaf poke at known)
    (return (values known 0))))

;; A string literal of a module. An AOT slot makes each one once, frozen and in its own arena, and then reuses it.
(def am_rt_const_str ((c (ptr u64 mut)) (index u32) (utf8 c-ptr) (n u32) (err (ptr u32 mut))) -> u64
  (let* ((app i64 (if (ptr-null? c) 0 (bit-and (ptr-load-u64 c (/ (offsetof AmExecCtx app) 8)) (if (= (sizeof AmWord) 4) 4294967295 -1))))
         (i i64 (bit-and index 4294967295))
         (slot i64 (if (= app 0) 0 (bit-and (ptr-load-u64 c (/ (offsetof AmExecCtx code_slot) 8)) (if (= (sizeof AmWord) 4) 4294967295 -1)))))
    ;; The usual case for 64-bit targets: the cached slot is the AOT module of the context and already has the literal.
    (if (and (= (sizeof AmWord) 8) (!= slot 0)
             (= (bit-and (ptr-load-u64 c (/ (offsetof AmExecCtx nspaces) 8)) 4294967295) 4)
             (= (ptr-load-u64 c (+ (/ (offsetof AmExecCtx spaces) 8) 3)) (+ slot (offsetof AmCodeSlot str_arena))))
      (let-mv ((q (ptr u64 mut)) (cfg (ptr u32 mut))) (call-leaf slot-and-app slot app)
        (if (and (= (bit-and (ptr-load-u64 q 0) 65535) 257)
                 (< i (ptr-load-u32 cfg (/ (+ (offsetof AmApp cfg) (offsetof AmSlabConfig bc_max_strs)) 4))))
          (let ((v i64 (call-leaf peek (+ (ptr-load-u64 q (/ (offsetof AmCodeSlot strs) 8)) (shl i 3)))))
            (if (!= v 0) (return (call-leaf done err v)))))))
    (if (!= app 0) (set! slot (call-leaf const-slot c app)))
    (if (= slot 0) (return (call-leaf am_rt_mk_str c utf8 n err)))
    (let-mv ((v i64) (status i64)) (call-leaf slot-str app slot i utf8 (bit-and n 4294967295))
      (return (call-leaf finish c err v status)))))

;; Admit the string table of an AOT module as the loader admits one: AM_ERR_VERIFY (-22), AM_ERR_OOM or 0.
(def am_rt_const_str_reserve ((c (ptr u64 mut)) (count u32) (size u64)) -> i32
  (let ((app i64 (if (ptr-null? c) 0 (bit-and (ptr-load-u64 c (/ (offsetof AmExecCtx app) 8)) (if (= (sizeof AmWord) 4) 4294967295 -1)))))
    (if (= app 0) (return 0))
    (let-mv ((q (ptr u64 mut)) (cfg (ptr u32 mut))) (call-leaf views app)
      (if (> (bit-and count 4294967295) (ptr-load-u32 cfg (/ (+ (offsetof AmApp cfg) (offsetof AmSlabConfig bc_max_strs)) 4))) (return (call-leaf fail c -22)))
      (if (u> size (ptr-load-u32 cfg (/ (+ (offsetof AmApp cfg) (offsetof AmSlabConfig code_str_arena_bytes)) 4))) (return (call-leaf fail c -7))))
    (return 0)))

;; The bytes of a, then those of b.
(def am_rt_str_cat ((c (ptr u64 mut)) (a u64) (b u64) (err (ptr u32 mut))) -> u64
  (let-mv ((p (ptr u64 mut)) (n i64)) (call-leaf text-of c a)
    (let-mv ((q (ptr u64 mut)) (m i64)) (call-leaf text-of c b)
      (if (< (bit-or n m) 0) (return (call-leaf reject c err -1)))
      (let-mv ((o (ptr u64 mut)) (v i64)) (call-leaf new-obj c 2 (+ n m) (+ 1 (shr (+ n m) 4)) err)
        (if (= v 0) (return 1))
        ;; Whole words are quicker, and the bytes after a are its padding, which is zero.
        (call-leaf copy (+ (ptr-addr o) 8) (+ (ptr-addr p) 8) (bit-and (+ n 7) -8))
        (call-leaf copy (+ (+ (ptr-addr o) 8) n) (+ (ptr-addr q) 8) m)
        (return v)))))

;; Offset i of the n bytes at a, if a character starts or the string ends there. Inside a character, the start of that
;; character with floor, and -1 without it.
(def- char-start ((a i64) (i i64) (n i64) (floor i64)) -> i64
  (while (and (!= i 0) (!= i n) (= (bit-and (call-leaf peek8 (+ a i)) 192) 128))
    (if (= floor 0) (return -1))
    (set! i (- i 1)))
  (return i))

;; The bytes from start to end. With floor both first move back to the start of a character, and without it neither may
;; be inside one.
(def- slice-of ((c (ptr u64 mut)) (s i64) (start i64) (end i64) (floor i64) (err (ptr u32 mut))) -> i64
  (let-mv ((o (ptr u64 mut)) (n i64)) (call-leaf text-of c s)
    (if (or (< start 0) (< end start) (> end n)) (return (call-leaf reject c err -1)))
    (let* ((text i64 (+ (ptr-addr o) 8)) (a i64 (call-leaf char-start text start n floor)) (b i64 (call-leaf char-start text end n floor)))
      (if (< (bit-or a b) 0) (return (call-leaf reject c err -24)))
      (return (call-leaf am_rt_mk_str c (+ text a) (bit-and (- b a) 4294967295) err)))))
;; Both kinds of slice for generated code.
(def am_rt_str_slice ((c (ptr u64 mut)) (s u64) (start i64) (end i64) (err (ptr u32 mut))) -> u64
  (return (call-leaf slice-of c s start end 0 err)))
(def am_rt_str_slice_floor ((c (ptr u64 mut)) (s u64) (start i64) (end i64) (err (ptr u32 mut))) -> u64
  (return (call-leaf slice-of c s start end 1 err)))

;; Write the digits of `left` to the `size` bytes after address a from the last one back, and a minus first if sign is 1.
;; The base is an argument because a division by a constant would become a long multiplication on Wasm32. It is faster
;; on 64-bit targets.
(def- put-digits ((a i64) (size i64) (sign i64) (left i64) (base i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (same (ptr u8 mut))) (call-leaf bytes-at a a)
    (if (= sign 1) (ptr-put-u8! p 1 45))
    (while (> size sign)
      (let ((q i64 (if (= (sizeof AmWord) 4) (udiv left base) (udiv left 10))))
        (ptr-put-u8! p size (+ 48 (bit-and (- left (* q base)) 15)))
        (set! left q))
      (set! size (- size 1)))
    (return 0)))

;; Decimal text of an integer, written from its last digit back.
(def am_rt_str_from_int ((c (ptr u64 mut)) (n i64) (err (ptr u32 mut))) -> u64
  (if (!= (sar (shl n 5) 5) n) (return (call-leaf reject c err -2)))
  (let* ((left i64 (if (< n 0) (- 0 n) n)) (sign i64 (shr n 63)) (size i64 (+ sign 1)) (power i64 10))
    (while (>= left power)
      (set! size (+ size 1))
      (set! power (* power 10)))
    (let-mv ((o (ptr u64 mut)) (v i64)) (call-leaf new-obj c 2 size (+ 1 (shr size 4)) err)
      (if (= v 0) (return 1))
      (call-leaf put-digits (+ (ptr-addr o) 7) size sign left 10)
      (return v))))

;; The length of a string in bytes.
(def am_rt_str_byte_len ((c (ptr u64 mut)) (s u64) (err (ptr u32 mut))) -> i64
  (let-mv ((o (ptr u64 mut)) (n i64)) (call-leaf text-of c s)
    (if (< n 0) (progn (call-leaf reject c err -1) (return 0)))
    (return (call-leaf done err n))))

;; The characters of a string are its bytes less the continuation bytes, 10xxxxxx.
(def am_rt_str_codepoints ((c (ptr u64 mut)) (s u64) (err (ptr u32 mut))) -> i64
  (let-mv ((o (ptr u64 mut)) (n i64)) (call-leaf text-of c s)
    (if (< n 0) (progn (call-leaf reject c err -1) (return 0)))
    (if (!= (call-leaf charge c (+ 1 (shr n 4))) 0) (progn (call-leaf reject c err -5) (return 0)))
    (let ((at i64 (+ (ptr-addr o) 8)) (i i64 0) (count i64 0))
      (while (<= i (- n 8))
        (let-mv ((q (ptr u64 mut)) (q2 (ptr u64 mut))) (call-leaf utf8-words (+ at i) (+ at i))
          (let ((w i64 (ptr-load-u64 q 0)))
            (set! count (+ count (- 8 (shr (* (bit-and (shr (bit-and w (bit-not (shl w 1))) 7) 0x0101010101010101)
                                              0x0101010101010101) 56))))))
        (set! i (+ i 8)))
      (while (< i n)
        (if (!= (bit-and (call-leaf peek8 (+ at i)) 192) 128) (set! count (+ count 1)))
        (set! i (+ i 1)))
      (return (call-leaf done err count)))))

;; Whether the first n payload bytes of two strings are equal, 1 or 0, without reading past n.
(def- same-bytes ((p i64) (q i64) (n i64)) -> i64
  (if (or (<= n 0) (= p q)) (return 1))
  (let ((a i64 (+ p 8)) (b i64 (+ q 8)) (i i64 0))
    (if (>= n 8)
      (let-mv ((x (ptr u64 mut)) (y (ptr u64 mut))) (call-leaf cmp-words a b)
        (if (and (= (sizeof AmWord) 8) (>= n 32))
          (let ((lim i64 (- (shr (bit-and n 4294967295) 3) 4)))
            (while (<= i lim)
              (if (!= (bit-or (bit-or (bit-xor (ptr-load-u64 x i) (ptr-load-u64 y i))
                                      (bit-xor (ptr-load-u64 x (+ i 1)) (ptr-load-u64 y (+ i 1))))
                              (bit-or (bit-xor (ptr-load-u64 x (+ i 2)) (ptr-load-u64 y (+ i 2)))
                                      (bit-xor (ptr-load-u64 x (+ i 3)) (ptr-load-u64 y (+ i 3))))) 0)
                (return 0))
              (set! i (+ i 4)))))
        (set! i (shl i 3))
        (while (<= i (- n 8))
          (let-mv ((u (ptr u64 mut)) (v (ptr u64 mut))) (call-leaf cmp-words (+ a i) (+ b i))
            (if (!= (ptr-load-u64 u 0) (ptr-load-u64 v 0)) (return 0)))
          (set! i (+ i 8)))
        (if (< i n)
          (let-mv ((xt (ptr u64 mut)) (yt (ptr u64 mut))) (call-leaf cmp-words (+ a (- n 8)) (+ b (- n 8)))
            (if (!= (ptr-load-u64 xt 0) (ptr-load-u64 yt 0)) (return 0))))
        (return 1)))
    (if (>= n 4)
      (let-mv ((x0 (ptr u32 mut)) (y0 (ptr u32 mut))) (call-leaf cmp-u32 a b)
        (let-mv ((x1 (ptr u32 mut)) (y1 (ptr u32 mut))) (call-leaf cmp-u32 (+ a (- n 4)) (+ b (- n 4)))
          (return (if (= (bit-or (bit-xor (ptr-load-u32 x0 0) (ptr-load-u32 y0 0))
                                 (bit-xor (ptr-load-u32 x1 0) (ptr-load-u32 y1 0))) 0) 1 0)))))
    (while (< i n)
      (let-mv ((x (ptr u8 mut)) (y (ptr u8 mut))) (call-leaf cmp-bytes (+ a i) (+ b i))
        (if (!= (ptr-load-u8 x 0) (ptr-load-u8 y 0)) (return 0)))
      (set! i (+ i 1)))
    (return 1)))

;; Compare two strings, or with `whole` 0 a string and a prefix: 1, 0 or a status.
(def- match-strings ((c (ptr u64 mut)) (a i64) (b i64) (whole i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (n i64))
    (call-leaf text-of c a)
    (let-mv ((q (ptr u64 mut)) (m i64))
      (call-leaf text-of c b)
      (if (< (bit-or n m) 0) (return -1))
      ;; The work depends on the lengths, not on where the bytes differ.
      (let ((cost i64
              (+ 1
                (shr
                  (cond
                    ((= whole 1) n)
                    ((> m n) 0)
                    (t m))
                  4))))
        (if (and (= (sizeof AmWord) 8) (>= (ptr-load-u64 c (/ (offsetof AmExecCtx work) 8)) cost))
          (ptr-put-u64! c (/ (offsetof AmExecCtx work) 8) (- (ptr-load-u64 c (/ (offsetof AmExecCtx work) 8)) cost))
          (if (!= (call-leaf charge c cost) 0) (return -5))))
      (if (or (> m n) (and (= whole 1) (!= m n))) (return 0))
      (return (call-leaf same-bytes (ptr-addr p) (ptr-addr q) m)))))

;; Turn 1, 0 or a status into a C bool and *err.
(def- answer ((c (ptr u64 mut)) (err (ptr u32 mut)) (r i64)) -> i64
  (if (< r 0) (progn (call-leaf reject c err r) (return 0)))
  (return (call-leaf done err r)))

;; Equality as a C bool, and the prefix test as a value.
(def am_rt_str_eq ((c (ptr u64 mut)) (a u64) (b u64) (err (ptr u32 mut))) -> i32
  (if (= (sizeof AmWord) 8)
    (let ((r i64 (call-leaf match-strings c a b 1)))
      (if (< r 0) (progn (call-leaf reject c err r) (return 0)))
      (if (not (ptr-null? err)) (ptr-put-u32! err 0 0))
      (return r)))
  (return (call-leaf answer c err (call-leaf match-strings c a b 1))))
(def am_rt_str_starts_with ((c (ptr u64 mut)) (text u64) (prefix u64) (err (ptr u32 mut))) -> u64
  (let ((r i64 (call-leaf match-strings c text prefix 0)))
    (if (< r 0) (return (call-leaf reject c err r)))
    (if (and (= (sizeof AmWord) 8) (not (ptr-null? err)))
      (progn (ptr-put-u32! err 0 0) (return (+ 9 (shl r 3)))))
    ;; AM_FALSE is 9 and AM_TRUE 17.
    (return (call-leaf done err (+ 9 (shl r 3))))))

;; ---- Pairs, vectors and structs ----

;; A new pair. 64-bit targets make the usual one in line.
(def am_rt_mk_pair ((c (ptr u64 mut)) (car u64) (cdr u64) (err (ptr u32 mut))) -> u64
  (let ((left i64 (- (ptr-load-u64 c (/ (offsetof AmExecCtx work) 8)) 1)))
    (if (and (= (sizeof AmWord) 8) (>= left 0))
      (let-mv ((a (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views (ptr-load-u64 c (/ (offsetof AmExecCtx arena) 8)))
        (if (not (ptr-null? a))
          (let ((base i64 (ptr-load-u64 a 0)) (used i64 (ptr-load-u64 a 2)))
            (if (and (!= base 0) (u< used (+ used 24)) (u<= (+ used 24) (ptr-load-u64 a 1)))
              (let-mv ((o (ptr u64 mut)) (e (ptr u32 mut))) (call-leaf views (+ base used))
                (ptr-put-u64! c (/ (offsetof AmExecCtx work) 8) left)
                (ptr-put-u64! a 2 (+ used 24))
                (ptr-put-u64! o 0 (+ 0x1000000006 (shl (bit-and (ptr-load-u64 a 3) 255) 8)))
                (ptr-put-u64! o 1 car)
                (ptr-put-u64! o 2 cdr)
                (if (not (ptr-null? err)) (ptr-put-u32! err 0 0))
                (return (+ (ptr-addr o) 6)))))))))
  (return (call-leaf new-pair c car cdr err)))

;; The same without the usual case in line.
(def- new-pair ((c (ptr u64 mut)) (car i64) (cdr i64) (err (ptr u32 mut))) -> i64
  (let-mv ((o (ptr u64 mut)) (v i64)) (call-leaf new-obj-from c 6 16 1 err)
    (if (= v 0) (return 1))
    (ptr-put-u64! o 1 car)
    (ptr-put-u64! o 2 cdr)
    (return v)))

;; Value i of an object after the first `skip` words of its payload, if there is one.
(def- item ((c (ptr u64 mut)) (v i64) (tag i64) (skip i64) (i i64) (err (ptr u32 mut))) -> i64
  (let-mv ((o (ptr u64 mut)) (n i64)) (call-leaf object c v tag)
    (if (or (< n 0) (u>= i (- (shr n 3) skip))) (return (call-leaf reject c err -1)))
    (if (not (ptr-null? err)) (ptr-put-u32! err 0 0))
    (if (= (sizeof AmWord) 4)
      (let-mv ((q (ptr u64 mut)) (same (ptr u64 mut))) (call-leaf records (+ (ptr-addr o) (shl (+ (+ i skip) 1) 3)) 0) (return (ptr-load-u64 q 0))))
    (return (ptr-load-u64 o (+ (+ i skip) 1)))))
;; Parts of pairs, vectors and structs.
(def am_rt_car ((c (ptr u64 mut)) (p u64) (err (ptr u32 mut))) -> u64 (return (call-leaf item c p 6 0 0 err)))
(def am_rt_cdr ((c (ptr u64 mut)) (p u64) (err (ptr u32 mut))) -> u64 (return (call-leaf item c p 6 0 1 err)))
(def am_rt_vec_get ((c (ptr u64 mut)) (v u64) (i i64) (err (ptr u32 mut))) -> u64
  (return (call-leaf item c v 3 0 i err)))
(def am_rt_struct_get ((c (ptr u64 mut)) (s u64) (i u32) (err (ptr u32 mut))) -> u64
  (return (call-leaf item c s 4 1 (bit-and i 4294967295) err)))

;; The number of values in a vector.
(def am_rt_vec_len ((c (ptr u64 mut)) (v u64) (err (ptr u32 mut))) -> i64
  (let-mv ((o (ptr u64 mut)) (n i64)) (call-leaf object c v 3)
    (if (< n 0) (progn (call-leaf reject c err -1) (return 0)))
    (return (call-leaf done err (shr n 3)))))

;; A new vector of `total` values, the first `count` from src and the others for the caller to fill: the object and its
;; value, or 0. A null src has no values.
(def- new-vec-from ((c (ptr u64 mut)) (src i64) (count i64) (total i64) (err (ptr u32 mut))) -> (values (ptr u64 mut) i64)
  (if (and (= src 0) (!= count 0))
    (progn
      (call-leaf reject c err (if (= (call-leaf charge c (+ 1 count)) 0) -1 -5))
      (return (values 0 0))))
  (let-mv ((o (ptr u64 mut)) (v i64)) (call-leaf new-obj-from c 3 (shl total 3) (+ 1 total) err)
    (if (and (!= v 0) (!= count 0)) (call-leaf copy (+ (ptr-addr o) 8) src (shl count 3)))
    (return (values (ptr-addr o) v))))

;; `count` values from src, which is not null, and `extra` others, with the usual case in line for 64-bit targets.
(def- new-vec ((c (ptr u64 mut)) (src i64) (count i64) (extra i64) (err (ptr u32 mut))) -> (values (ptr u64 mut) i64)
  (let ((total i64 (+ count extra)))
    (if (and (= (sizeof AmWord) 8) (> (ptr-load-u64 c (/ (offsetof AmExecCtx work) 8)) total) (<= total 536870910))
      (let-mv ((a (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views (ptr-load-u64 c (/ (offsetof AmExecCtx arena) 8)))
        (if (not (ptr-null? a))
          (let* ((base i64 (ptr-load-u64 a 0)) (used i64 (ptr-load-u64 a 2)) (end i64 (+ (+ used (shl total 3)) 8)))
            (if (and (!= base 0) (u< used end) (u<= end (ptr-load-u64 a 1)))
              (let-mv ((o (ptr u64 mut)) (e (ptr u32 mut))) (call-leaf views (+ base used))
                (ptr-put-u64! c (/ (offsetof AmExecCtx work) 8) (- (- (ptr-load-u64 c (/ (offsetof AmExecCtx work) 8)) total) 1))
                (ptr-put-u64! a 2 end)
                (ptr-put-u64! o 0 (bit-or (+ 3 (shl (bit-and (ptr-load-u64 a 3) 255) 8)) (shl total 35)))
                (if (not (ptr-null? err)) (ptr-put-u32! err 0 0))
                (let ((i i64 0) (size i64 (shl count 3)))
                  (while (<= i (- size 32))
                    (let-mv ((q (ptr u64 mut)) (p (ptr u64 mut))) (call-leaf words-at (+ (ptr-addr o) i) (+ src i))
                      (ptr-put-u64! q 1 (ptr-load-u64 p 0))
                      (ptr-put-u64! q 2 (ptr-load-u64 p 1))
                      (ptr-put-u64! q 3 (ptr-load-u64 p 2))
                      (ptr-put-u64! q 4 (ptr-load-u64 p 3)))
                    (set! i (+ i 32)))
                  (while (< i size)
                    (let-mv ((q (ptr u64 mut)) (p (ptr u64 mut))) (call-leaf words-at (+ (ptr-addr o) i) (+ src i))
                      (ptr-put-u64! q 1 (ptr-load-u64 p 0)))
                    (set! i (+ i 8))))
                (return (values (ptr-addr o) (+ (ptr-addr o) 3)))))))))
    (let-mv ((o (ptr u64 mut)) (v i64)) (call-leaf new-vec-from c src count total err)
      (return (values (ptr-addr o) v)))))

;; A vector of n values at elems.
(def am_rt_mk_vec ((c (ptr u64 mut)) (elems c-ptr) (n u32) (err (ptr u32 mut))) -> u64
  (let ((count i64 (bit-and n 4294967295)))
    (if (or (= (sizeof AmWord) 4) (= elems 0))
      (let-mv ((o (ptr u64 mut)) (v i64)) (call-leaf new-vec-from c elems count count err) (return (if (= v 0) 1 v))))
    (let-mv ((o (ptr u64 mut)) (v i64)) (call-leaf new-vec c elems count 0 err) (return (if (= v 0) 1 v)))))

;; A copy of v with val at i, or with val added at the end if extra is 1.
(def- vec-with ((c (ptr u64 mut)) (v i64) (i i64) (val i64) (extra i64) (err (ptr u32 mut))) -> i64
  (let-mv ((o i64) (n i64)) (call-leaf vec-or-nil c v)
    (let ((at i64 (if (= extra 0) i n)))
      (if (or (= o 0) (< n 0) (u>= at (+ n extra))) (return (call-leaf reject c err -1)))
      (let-mv ((r (ptr u64 mut)) (w i64)) (call-leaf new-vec c (+ o 8) n extra err)
        (if (= w 0) (return 1))
        (if (= (sizeof AmWord) 4)
          (let-mv ((q (ptr u64 mut)) (same (ptr u64 mut))) (call-leaf records (+ (ptr-addr r) (shl (+ at 1) 3)) 0) (ptr-put-u64! q 0 val))
          (ptr-put-u64! r (+ at 1) val))
        (return w)))))
;; Both kinds of copy for generated code.
(def am_rt_vec_set ((c (ptr u64 mut)) (v u64) (i i64) (val u64) (err (ptr u32 mut))) -> u64
  (return (call-leaf vec-with c v i val 0 err)))
(def am_rt_vec_push ((c (ptr u64 mut)) (v u64) (val u64) (err (ptr u32 mut))) -> u64
  (return (call-leaf vec-with c v 0 val 1 err)))

;; The values from start to end.
(def am_rt_vec_slice ((c (ptr u64 mut)) (v u64) (start i64) (end i64) (err (ptr u32 mut))) -> u64
  (let-mv ((o (ptr u64 mut)) (n i64)) (call-leaf object c v 3)
    (if (or (< n 0) (< start 0) (< end start) (> end (shr n 3))) (return (call-leaf reject c err -1)))
    (return (call-leaf am_rt_mk_vec c (+ (+ (ptr-addr o) 8) (shl start 3)) (bit-and (- end start) 4294967295) err))))

;; A struct of n fields. The first word of its payload is the type tag and, in its high half, the field count.
(def am_rt_mk_struct ((c (ptr u64 mut)) (type u32) (fields c-ptr) (n u32) (err (ptr u32 mut))) -> u64
  (let ((count i64 (bit-and n 4294967295)))
    (if (or (> count 65535) (and (= fields 0) (!= count 0))) (return (call-leaf reject c err -1)))
    (let-mv ((o (ptr u64 mut)) (v i64)) (call-leaf new-obj c 4 (+ 8 (shl count 3)) (+ 1 count) err)
      (if (= v 0) (return 1))
      (ptr-put-u64! o 1 (bit-or (bit-and type 4294967295) (shl count 32)))
      (if (!= count 0) (call-leaf copy (+ (ptr-addr o) 16) fields (shl count 3)))
      (return v))))

;; The type tag of a struct.
(def am_rt_struct_tag_of ((c (ptr u64 mut)) (s u64) (err (ptr u32 mut))) -> u32
  (let-mv ((o (ptr u64 mut)) (n i64)) (call-leaf object c s 4)
    (if (< n 0) (progn (call-leaf reject c err -1) (return 0)))
    (return (call-leaf done err (bit-and (ptr-load-u64 o 1) 4294967295)))))

;; ---- VNodes ----
;; A node reads many small objects, nearly all from the frame arena (space 0). 64-bit targets check those in line and ask
;; `object` about the others.

;; The AmProfile of the context: 0 legacy, 1 Wave 3 or 2 UI. A context without an app is legacy.
(def- profile-of ((c (ptr u64 mut))) -> i64
  (let ((app i64 (bit-and (ptr-load-u64 c (/ (offsetof AmExecCtx app) 8)) (if (= (sizeof AmWord) 4) 4294967295 -1))))
    (if (= app 0) (return 0))
    ;; The last byte of a word of four.
    (let-mv ((q (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views app)
      (return (shr (ptr-load-u32 d (/ (offsetof AmApp profile) 4)) 24)))))

;; Length of the identifier ([a-z0-9_.-]) at the start of the n bytes at a.
(def- id-length ((a i64) (n i64)) -> i64
  (let ((i i64 0))
    (if (and (= (sizeof AmWord) 8) (> n 0))
      (let-mv ((p (ptr u8 mut)) (same (ptr u8 mut))) (call-leaf bytes-at a a)
        (while (< i n)
          (let ((b i64 (ptr-load-u8 p i)))
            (if (not (or (u<= (- b 97) 25) (u<= (- b 48) 9) (= b 95) (u<= (- b 45) 1))) (return i)))
          (set! i (+ i 1)))
        (return i)))
    (while (< i n)
      (let ((b i64 (call-leaf peek8 (+ a i))))
        (if (not (or (u<= (- b 97) 25) (u<= (- b 48) 9) (= b 95) (u<= (- b 45) 1))) (return i)))
      (set! i (+ i 1)))
    (return i)))

;; Status of text for the host: AM_ERR_INVALID for more than 8192 bytes or a NUL, or AM_ERR_UTF8.
(def- host-text ((a i64) (n i64)) -> i64
  (if (> n 8192) (return -1))
  (let ((i i64 0))
    (while (<= i (- n 8))
      (let-mv ((q (ptr u64 mut)) (q2 (ptr u64 mut))) (call-leaf utf8-words (+ a i) (+ a i))
        (let ((w i64 (ptr-load-u64 q 0)))
          (if (!= (bit-and (- w 0x0101010101010101) (bit-and (bit-not w) 0x8080808080808080)) 0) (break))))
      (set! i (+ i 8)))
    (while (< i n)
      (if (= (call-leaf peek8 (+ a i)) 0) (return -1))
      (set! i (+ i 1))))
  (return (if (= (call-leaf utf8-valid a n) 0) -24 0)))

;; Whether number property `id` admits x. Colors and the field id (1, 2, 7 and 16) are any 32 bits, and the z-index (9)
;; any signed ones. Font size (3) and scale (23) lie in 16 to 4096, weight (4) in 100 to 900, the translations (24 and
;; 25) in 29 bits and a sign, and the rotation (26) within 5760. The others start at 0.
(def- number-fits ((id i64) (x i64)) -> i64
  (let ((low i64 0) (high i64 0))
    (cond
      ((!= (bit-and (shr 0x10286 id) 1) 0) (set! low -2147483648) (set! high (if (= id 9) 2147483647 4294967295)))
      ((!= (bit-and (shr 0x800008 id) 1) 0) (set! low 16) (set! high 4096))
      ((= id 4) (set! low 100) (set! high 900))
      ((= id 26) (set! low -5760) (set! high 5760))
      ((= (bit-or id 1) 25) (set! low -536870912) (set! high 536870911))
      ((u<= (- id 5) 1) (set! high 536870911))
      ((= id 8) (set! high 255))
      ((= id 14) (set! high 65535))
      ((= id 19) (set! high 256))
      ((= id 27) (set! high 10000))
      ;; The others, four bits each from id 10 and from id 28 on.
      ((< id 28) (set! high (bit-and (shr 0x7210200200111 (shl (- id 10) 2)) 15)))
      (else (set! high (bit-and (shr 0x14423 (shl (- id 28) 2)) 15))))
    (return (if (u<= (- x low) (- high low)) 1 0))))

;; Insert a record of `step` bytes (w, and val if it has two words) into the records from address p to e, which are
;; sorted by the low 16 bits of their first word. Addresses compare unsigned.
(def- insert ((p i64) (e i64) (step i64) (w i64) (val i64)) -> i64
  (let ((at i64 e))
    (while (u> at p)
      (let-mv ((o (ptr u64 mut)) (e (ptr u64 mut))) (call-leaf records at (- at step))
        (let ((u i64 (ptr-load-u64 e 0)))
          (if (< (bit-and u 65535) (bit-and w 65535)) (break))
          (if (= step 16) (ptr-put-u64! o 1 (ptr-load-u64 e 1)))
          (ptr-put-u64! o 0 u)))
      (set! at (- at step)))
    (let-mv ((o (ptr u64 mut)) (e (ptr u64 mut))) (call-leaf records at at)
      (ptr-put-u64! o 0 w)
      (if (= step 16) (ptr-put-u64! o 1 val)))
    (return 0)))

;; Element i of a vector, which must be a pair: its object, or 0.
(def- pair-in ((c (ptr u64 mut)) (list i64) (i i64)) -> i64
  (let ((v i64 0))
    (let-mv ((q (ptr u64 mut)) (s (ptr u64 mut)))
      (call-leaf words-at (+ list (shl i 3))
        (if (or (= (sizeof AmWord) 4) (= (bit-and (ptr-load-u64 c (/ (offsetof AmExecCtx nspaces) 8)) 4294967295) 0)) 0
          (ptr-load-u64 c (/ (offsetof AmExecCtx spaces) 8))))
      (set! v (ptr-load-u64 q 0))
      (if (and (= (sizeof AmWord) 8) (not (ptr-null? s)))
        (let ((off i64 (- (- v 6) (ptr-load-u64 s 0))) (end i64 (ptr-load-u64 s 2)))
          (if (and (u< off end) (= (bit-and off 7) 0) (<= (+ off 24) end))
            (let-mv ((o (ptr u64 mut)) (same (ptr u64 mut))) (call-leaf cell (- v 6) 0)
              ;; Everything but the flags.
              (if (= (bit-and (ptr-load-u64 o 0) -4294901761) (+ 0x1000000006 (shl (bit-and (ptr-load-u64 s 3) 255) 8)))
                (return (- v 6))))))))
    (let-mv ((o (ptr u64 mut)) (size i64)) (call-leaf object c v 6) (return (ptr-addr o)))))

;; Check value v of property `id`. Returns its entry and the text or nil, or a status and 0. An entry is the id, with bit 16
;; for text or a number in the high half.
(def- read-prop ((c (ptr u64 mut)) (kind i64) (id i64) (v i64)) -> (values i64 i64)
  (if (< id 100)
    (let ((x i64 (cond ((= (bit-and v 7) 0) (sar v 3)) ((= v 17) 1) ((= v 9) 0) (else -4294967296))))
      ;; A field id (16) belongs to a TEXT_FIELD (6).
      (if (or (= (call-leaf number-fits id x) 0) (and (= id 16) (!= kind 6))) (return (values -1 0)))
      (return (values (bit-or id (shl x 32)) 1))))
  (let-mv ((o (ptr u64 mut)) (m i64)) (call-leaf text-of c v)
    ;; A native kind (108) is an identifier and a native config (109) host text. Both need a NATIVE view (12).
    (if (or (u> m 65535) (and (> id 107) (!= kind 12))
            (and (= id 108) (or (u> (- m 1) 63) (!= (call-leaf id-length (+ (ptr-addr o) 8) m) m)))) (return (values -1 0)))
    (if (= id 109)
      (let ((rc i64 (call-leaf host-text (+ (ptr-addr o) 8) m)))
        (if (!= rc 0) (return (values rc 0))))))
  (return (values (+ id 65536) v)))

;; Check the property pairs (id . value) in words 1 to n of a vector and write them sorted to address p, unless p is 0.
;; Returns the field id, or a status. The profiles admit number ids up to 17, 22 and 32 and text ids up to 105, 107 and
;; 109, except for 13 and 17, which only the runtime sets.
(def- put-props ((c (ptr u64 mut)) (profile i64) (kind i64) (list i64) (n i64) (p i64)) -> i64
  (let ((i i64 1) (last i64 0) (field i64 0)
        ;; The admitted ids that are left. Text ids follow the number ids, from bit 40 on.
        (ids i64 (cond ((= profile 2) 0x3ff01fffddffe) ((= profile 1) 0xff00007ddffe) (else 0x3f000001dffe))))
    (while (<= i n)
      (let-mv ((pair (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views (call-leaf pair-in c list i))
        (if (ptr-null? pair) (return -1))
        (let* ((id i64 (shr (ptr-load-u64 pair 1) 3))
               (bit i64 (cond ((u<= id 32) (shl 1 id)) ((u<= (- id 100) 9) (shl 1 (- id 60))) (else 0))))
          (if (or (!= (bit-and (ptr-load-u64 pair 1) 7) 0) (= (bit-and ids bit) 0)) (return -1))
          (set! ids (bit-xor ids bit))
          (let-mv ((w i64) (v i64)) (call-leaf read-prop c kind id (ptr-load-u64 pair 2))
            (if (= v 0) (return w))
            (if (= id 16) (set! field (shr w 32)))
            (if (!= p 0)
              ;; Most lists are sorted. Appending directly saves 64-bit targets the search.
              (if (and (= (sizeof AmWord) 8) (> id last))
                (let-mv ((o (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views (+ p (shl (- i 1) 4)))
                  (set! last id)
                  (ptr-put-u64! o 0 w)
                  (ptr-put-u64! o 1 v))
                (call-leaf insert p (+ p (shl (- i 1) 4)) 16 w v))))))
      (set! i (+ i 1)))
    ;; A TEXT_FIELD needs a field id other than 0 and a NATIVE view its kind.
    (return (if (or (and (= kind 6) (= field 0)) (and (= kind 12) (!= (bit-and (shr ids 48) 1) 0))) -1 field))))

;; Check the pairs (event . handler) in words 1 to n of a vector and write those with a handler sorted to address p,
;; unless p is 0. Returns their number, or -1. Each profile binds a set of events, and only a NATIVE view NATIVE_EVENT (18).
(def- put-binds ((c (ptr u64 mut)) (profile i64) (kind i64) (list i64) (n i64) (p i64)) -> i64
  (let ((i i64 1) (live i64 0) (seen i64 0)
        (events i64 (cond ((= profile 0) 0x7c) ((= profile 1) 0x187c) ((= kind 12) 0x7987c) (else 0x3987c))))
    (while (<= i n)
      (let-mv ((pair (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views (call-leaf pair-in c list i))
        (if (ptr-null? pair) (return -1))
        (let* ((ev i64 (ptr-load-u64 pair 1)) (handler i64 (ptr-load-u64 pair 2)) (bit i64 (shl 1 (shr ev 3))))
          (if (or (!= (bit-and (bit-or ev handler) 7) 0) (u> ev 504) (u> handler 34359738360) (= (bit-and events bit) 0)) (return -1))
          (if (!= handler 0)
            (progn
              (if (!= (bit-and seen bit) 0) (return -1))
              (set! seen (bit-or seen bit))
              (if (!= p 0) (call-leaf insert p (+ p (shl live 3)) 8 (bit-or (shr ev 3) (shl handler 29)) 0))
              (set! live (+ live 1))))))
      (set! i (+ i 1)))
    (return live)))

;; Whether the 17 or 18 integers in words 1 to n of vector e are a style in AmLayoutStyle order: 1 or 0. Lengths are 29
;; bits. Width, height and basis may be -1 (auto) and align-self 255. Flags hold wrap (0 to 2), align-content (0 to 5)
;; and a direction bit. Unless o is null, the style is also written to words 8 to 15 of that node: 14 integers of 32 bits,
;; then four bytes and zeros. A maximum below its minimum becomes that minimum.
(def- put-style ((o (ptr u64 mut)) (e (ptr u64)) (n i64)) -> i64
  (if (u> (- n 17) 1) (return 0))
  (let ((w i64 (ptr-load-u64 e 1)) (h i64 (ptr-load-u64 e 2)) (basis i64 (ptr-load-u64 e 14)) (lens i64 0))
    (set! lens (bit-or (if (= w -8) 0 w) (bit-or (if (= h -8) 0 h) (if (= basis -8) 0 basis))))
    (set! lens (bit-or (bit-or (bit-or lens (ptr-load-u64 e 3)) (ptr-load-u64 e 4)) (ptr-load-u64 e 5)))
    (set! lens (bit-or (bit-or (bit-or lens (ptr-load-u64 e 6)) (ptr-load-u64 e 7)) (ptr-load-u64 e 8)))
    (set! lens (bit-or (bit-or (bit-or lens (ptr-load-u64 e 9)) (ptr-load-u64 e 10)) (ptr-load-u64 e 11)))
    (if (!= (bit-and lens -4294967289) 0) (return 0)))
  (let ((grow i64 (ptr-load-u64 e 12)) (shrink i64 (ptr-load-u64 e 13)) (align i64 (ptr-load-u64 e 15))
        (justify i64 (ptr-load-u64 e 16)) (self i64 (ptr-load-u64 e 17)) (flags i64 (if (= n 18) (ptr-load-u64 e 18) 0)))
    (if (or (!= (bit-and (bit-or (bit-or grow shrink) (bit-or (bit-or align justify) (bit-or self flags))) 7) 0)
            (u> grow 32768) (u> shrink 32768) (u> align 24) (u> justify 40) (and (!= self 2040) (u> self 24))
            (u> flags 504) (= (bit-and flags 24) 24) (= (bit-and flags 192) 192)) (return 0))
    (if (ptr-null? o) (return 1))
    (ptr-put-u64! o 15 (bit-or (bit-or (shr align 3) (shl justify 5)) (bit-or (shl self 13) (shl flags 21)))))
  ;; The checks leave a tagged integer of at most 32 bits, or -8 for auto.
  (if (= (sizeof AmWord) 4)
    ;; A loop compresses better, and straight code is faster. Counting down keeps the compiler from unrolling the loop.
    (let ((i i64 48))
      (while (>= i 0)
        (let-mv ((q (ptr u64 mut)) (p (ptr u64 mut))) (call-leaf words-at (+ (ptr-addr o) i) (+ (ptr-addr e) (* i 2)))
          (let ((lo i64 (ptr-load-u64 p 1)) (hi i64 (ptr-load-u64 p 2)))
            (if (and (< hi lo) (u<= (- i 8) 8)) (set! hi lo))
            (ptr-put-u64! q 8 (bit-or (bit-and (shr lo 3) 4294967295) (shl hi 29)))))
        (set! i (- i 8))))
    (progn
      (ptr-put-u64! o 8 (bit-or (bit-and (shr (ptr-load-u64 e 1) 3) 4294967295) (shl (ptr-load-u64 e 2) 29)))
      (let ((lo i64 (ptr-load-u64 e 3)) (hi i64 (ptr-load-u64 e 4)))
        (ptr-put-u64! o 9 (bit-or (shr lo 3) (shl (if (< hi lo) lo hi) 29))))
      (let ((lo i64 (ptr-load-u64 e 5)) (hi i64 (ptr-load-u64 e 6)))
        (ptr-put-u64! o 10 (bit-or (shr lo 3) (shl (if (< hi lo) lo hi) 29))))
      (ptr-put-u64! o 11 (bit-or (shr (ptr-load-u64 e 7) 3) (shl (ptr-load-u64 e 8) 29)))
      (ptr-put-u64! o 12 (bit-or (shr (ptr-load-u64 e 9) 3) (shl (ptr-load-u64 e 10) 29)))
      (ptr-put-u64! o 13 (bit-or (shr (ptr-load-u64 e 11) 3) (shl (ptr-load-u64 e 12) 29)))
      (ptr-put-u64! o 14 (bit-or (shr (ptr-load-u64 e 13) 3) (shl (ptr-load-u64 e 14) 29)))))
  (return 1))

;; The default style: auto width, height and basis, no limits, shrink 1, stretch (3) and align-self 255.
(def- put-default-style ((a i64)) -> i64
  (let-mv ((o (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views a)
  (ptr-put-u64! o 8 -1)
  (let ((limit i64 0x1fffffff00000000)) (ptr-put-u64! o 9 limit) (ptr-put-u64! o 10 limit))
  (ptr-put-u64! o 11 0)
  (ptr-put-u64! o 12 0)
  (ptr-put-u64! o 13 0)
  (ptr-put-u64! o 14 0xffffffff00000001)
  (ptr-put-u64! o 15 0xff0003))
  (return 0))

;; Integer i of the seven that describe a list: its id, items, item height, base and largest overscan, jump target and
;; jump sequence. A LAZY_LIST (9) has them all in words 1 to 7 of the vector at e, and a SCROLL_VIEW (8) the last two in
;; words 1 and 2. The value still has its tag.
(def- extra-int ((e i64) (n i64) (i i64)) -> i64 (return (call-leaf peek (+ e (shl (- (+ i n) 6) 3)))))

;; Whether the n integers at e are such a description.
(def- extra-fits ((e i64) (n i64)) -> i64
  (let ((i i64 (- 7 n)))
    (while (< i 7)
      (let ((v i64 (call-leaf extra-int e n i)))
        (if (or (!= (bit-and v 7) 0)
                (u> (shr v 3) (cond ((!= (bit-and (shr 65 i) 1) 0) 4294967295) ((= i 1) 16777216) ((= i 2) 65536)
                                    ((= i 5) 288230376151711743) (else 64)))) (return 0)))
      (set! i (+ i 1)))
    (return (if (and (= n 7) (or (= (call-leaf extra-int e 7 0) 0) (< (call-leaf extra-int e 7 2) 128)
                                 (> (+ (call-leaf extra-int e 7 3) (call-leaf extra-int e 7 4)) 512))) 0 1))))

;; Write the field id and that description to words 3 to 7 of a node. What the node does not have is 0.
(def- put-extra ((o i64) (field i64) (e i64) (n i64)) -> i64
  (let ((list i64 0) (counts i64 0) (spare i64 0) (target i64 0) (seq i64 0))
    (if (= (sizeof AmWord) 8)
      (let-mv ((p (ptr u64 mut)) (ep (ptr u32 mut))) (call-leaf views o)
        (if (!= n 0)
          (let-mv ((v (ptr u64 mut)) (v2 (ptr u64 mut))) (call-leaf cell e e)
            (if (= n 7)
              (progn
                (set! list (shl (ptr-load-u64 v 1) 29))
                (set! counts (bit-or (shr (ptr-load-u64 v 2) 3) (shl (ptr-load-u64 v 3) 29)))
                (set! spare (bit-or (shr (ptr-load-u64 v 4) 3) (shl (ptr-load-u64 v 5) 13)))
                (set! target (shr (ptr-load-u64 v 6) 3))
                (set! seq (shr (ptr-load-u64 v 7) 3)))
              (progn
                (set! target (shr (ptr-load-u64 v 1) 3))
                (set! seq (shr (ptr-load-u64 v 2) 3))))))
        (ptr-put-u64! p 3 (bit-or field list))
        (ptr-put-u64! p 4 counts)
        (ptr-put-u64! p 5 spare)
        (ptr-put-u64! p 6 target)
        (ptr-put-u64! p 7 seq)
        (return 0)))
    (if (= n 7)
      (progn
        (set! list (shl (call-leaf extra-int e n 0) 29))
        (set! counts (bit-or (shr (call-leaf extra-int e n 1) 3) (shl (call-leaf extra-int e n 2) 29)))
        (set! spare (bit-or (shr (call-leaf extra-int e n 3) 3) (shl (call-leaf extra-int e n 4) 13)))))
    (if (!= n 0)
      (progn
        (set! target (shr (call-leaf extra-int e n 5) 3))
        (set! seq (shr (call-leaf extra-int e n 6) 3))))
    (let-mv ((p (ptr u64 mut)) (d (ptr u32 mut))) (call-leaf views o)
      (ptr-put-u64! p 3 (bit-or field list))
      (ptr-put-u64! p 4 counts)
      (ptr-put-u64! p 5 spare)
      (ptr-put-u64! p 6 target)
      (ptr-put-u64! p 7 seq))
    (return 0)))

;; Whether all of the children in words 1 to n are VNodes: 1 or 0.
(def- nodes-fit ((c (ptr u64 mut)) (kids i64) (n i64)) -> i64
  (let ((i i64 1) (base i64 0) (end i64 0) (want i64 0))
    (if (and (= (sizeof AmWord) 8) (!= (bit-and (ptr-load-u64 c (/ (offsetof AmExecCtx nspaces) 8)) 4294967295) 0))
      (let-mv ((s (ptr u64 mut)) (same (ptr u64 mut))) (call-leaf cell (ptr-load-u64 c (/ (offsetof AmExecCtx spaces) 8)) 0)
        (if (not (ptr-null? s))
          (progn
            (set! base (ptr-load-u64 s 0))
            (set! end (ptr-load-u64 s 2))
            (set! want (+ 5 (shl (bit-and (ptr-load-u64 s 3) 255) 8)))))))
    (while (<= i n)
      (let-mv ((q (ptr u64 mut)) (same (ptr u64 mut))) (call-leaf cell (+ kids (shl i 3)) 0)
        (let* ((v i64 (ptr-load-u64 q 0)) (off i64 (- (- v 5) base)) (h i64 0))
          (if (and (= (sizeof AmWord) 8) (u< off end) (= (bit-and off 7) 0) (<= (+ off 8) end))
            (let-mv ((o (ptr u64 mut)) (same2 (ptr u64 mut))) (call-leaf cell (- v 5) 0) (set! h (ptr-load-u64 o 0))))
          ;; A header is never 0, so `object` decides about whatever was not read, too.
          (if (or (= h 0) (!= (bit-and h 65535) want) (< (shr h 32) (- (sizeof AmVNodeObj) 8))
                  (> (+ (+ off (shr h 32)) 8) end))
            (let-mv ((o (ptr u64 mut)) (size i64)) (call-leaf object c v 5)
              (if (< size 0) (return 0))))))
      (set! i (+ i 1)))
    (return 1)))

;; Build a VNode from 2 to 7 arguments: kind, key, properties, binds, children, style and extra integers. The node is
;; written to free space of the arena before it is taken, so no value can point into it. If the largest node does not
;; fit, a first pass only checks, which puts AM_ERR_INVALID and AM_ERR_UTF8 before AM_ERR_OOM and counts the binds.
(def am_rt_mk_vnode ((c (ptr u64 mut)) (args (ptr u64)) (argc u32) (err (ptr u32 mut))) -> u64
  (let ((n i64 (bit-and argc 4294967295)) (profile i64 0) (kind i64 0) (key i64 0) (binds i64 0) (nb i64 0)
        (kids i64 0) (nk i64 0) (style i64 0) (ns i64 0) (extra i64 0) (nx i64 0))
    (if (or (u> (- n 2) 5) (ptr-null? args)) (return (call-leaf reject c err -1)))
    (set! profile (call-leaf profile-of c))
    (set! kind (ptr-load-u64 args 0))
    (set! key (ptr-load-u64 args 1))
    ;; Only the UI profile has the NATIVE view (12). The key is an integer.
    (if (or (> profile 2) (!= (bit-and (bit-or kind key) 7) 0) (u> kind (if (= profile 2) 96 88)) (!= (sar (shl key 2) 2) key))
      (return (call-leaf reject c err -1)))
    (set! kind (shr kind 3))
    ;; 64-bit targets save the call for nil.
    (if (and (> n 3) (or (= (sizeof AmWord) 4) (!= (ptr-load-u64 args 3) 1)))
      (let-mv ((v i64) (m i64)) (call-leaf vec-or-nil c (ptr-load-u64 args 3)) (set! binds v) (set! nb m)))
    (if (and (> n 4) (or (= (sizeof AmWord) 4) (!= (ptr-load-u64 args 4) 1)))
      (let-mv ((v i64) (m i64)) (call-leaf vec-or-nil c (ptr-load-u64 args 4)) (set! kids v) (set! nk m)))
    (if (> n 5) (let-mv ((v i64) (m i64)) (call-leaf vec-or-nil c (ptr-load-u64 args 5)) (set! style v) (set! ns m)))
    (if (and (> n 6) (or (= (sizeof AmWord) 4) (!= (ptr-load-u64 args 6) 1)))
      (let-mv ((v i64) (m i64)) (call-leaf vec-or-nil c (ptr-load-u64 args 6)) (set! extra v) (set! nx m)))
    (let-mv ((props i64) (np i64)) (call-leaf vec-or-nil c (if (> n 2) (ptr-load-u64 args 2) 1))
      ;; Boxes, stacks and scroll views (0 to 3 and 8) are the containers.
      (if (or (u> np 64) (u> nb 16) (u> nk 65536) (and (!= nk 0) (> kind 3) (!= kind 8)))
        (return (call-leaf reject c err -1)))
      (let ((left i64 (- (- (ptr-load-u64 c (/ (offsetof AmExecCtx work) 8)) (+ (+ np nb) nk)) 1)))
        (if (and (= (sizeof AmWord) 8) (>= left 0))
          (ptr-put-u64! c (/ (offsetof AmExecCtx work) 8) left)
          (if (!= (call-leaf charge c (+ (+ (+ np nb) nk) 1)) 0) (return (call-leaf reject c err -5)))))
      (if (!= nk 0) (if (= (call-leaf nodes-fit c kids nk) 0) (return (call-leaf reject c err -1))))
      (let-mv ((a (ptr u64 mut)) (d (ptr u32 mut)))
        (call-leaf arena-at (shr (ptr-load-u64 c (/ (offsetof AmExecCtx arena) 8)) (if (= (sizeof AmWord) 4) 32 0)))
        ;; `at` is where the node goes, or 0 to only check it.
        (let ((free i64 0) (room i64 -1) (at i64 0) (live i64 nb) (field i64 0)
              (size i64 (+ (+ (sizeof AmVNodeObj) (shl np 4)) (shl nk 3))))
          (if (not (ptr-null? a))
            (let ((base i64 (if (= (sizeof AmWord) 4) (ptr-load-u32 d 0) (ptr-load-u64 a 0)))
                  (cap i64 (if (= (sizeof AmWord) 4) (ptr-load-u32 d 1) (ptr-load-u64 a 1)))
                  (used i64 (if (= (sizeof AmWord) 4) (ptr-load-u32 d 2) (ptr-load-u64 a 2))))
              (set! free (+ base used))
              (if (and (!= base 0) (u<= used cap)) (set! room (- cap used)))))
          (if (<= (+ size (shl nb 3)) room) (set! at free))
          (while (>= live 0)
            (set! field (call-leaf put-props c profile kind props np (if (= at 0) 0 (+ at (sizeof AmVNodeObj)))))
            (if (< field 0) (return (call-leaf reject c err field)))
            (if (!= nb 0)
              (set! live
                (call-leaf put-binds c profile kind binds nb (if (= at 0) 0 (+ (+ at (sizeof AmVNodeObj)) (shl np 4))))))
            (if (< live 0) (return (call-leaf reject c err live)))
            (let-mv ((o (ptr u64 mut)) (e (ptr u64 mut))) (call-leaf words-at at style)
              ;; An empty vector is no style. A LAZY_LIST (9) needs its state, and only a SCROLL_VIEW (8) may have a jump.
              (if (or (and (or (!= ns 0) (!= style 0)) (= (call-leaf put-style o e ns) 0))
                      (and (or (= kind 9) (!= nx 0) (!= extra 0))
                           (or (!= nx (cond ((= kind 9) 7) ((= kind 8) 2) (else -2))) (= (call-leaf extra-fits extra nx) 0))))
                (return (call-leaf reject c err -1)))
              (if (!= at 0)
                (let ((id i64 (bit-and (if (= (sizeof AmWord) 4) (ptr-load-u32 d 3) (ptr-load-u64 a 3)) 255))
                      (p i64 (+ at (sizeof AmVNodeObj))) (b i64 0) (k i64 0))
                  (set! b (+ p (shl np 4)))
                  (set! k (+ b (shl live 3)))
                  (set! size (+ size (shl live 3)))
                  (if (= ns 0) (call-leaf put-default-style at))
                  (ptr-put-u64! o 0 (bit-or (+ 5 (shl id 8)) (shl (- size 8) 32)))
                  (ptr-put-u64! o 1
                    (bit-or (bit-or (bit-or kind (shl np 8)) (bit-or (shl live 16) (if (= nx 2) 16777216 0))) (shl nk 32)))
                  (ptr-put-u64! o 2 (sar key 3))
                  (if (or (= (sizeof AmWord) 4) (!= nx 0))
                    (call-leaf put-extra at field extra nx)
                    (progn
                      (ptr-put-u64! o 3 field)
                      (ptr-put-u64! o 4 0)
                      (ptr-put-u64! o 5 0)
                      (ptr-put-u64! o 6 0)
                      (ptr-put-u64! o 7 0)))
                  ;; The addresses of the properties, the binds and the children follow the style.
                  (if (= (sizeof AmWord) 4)
                    (let-mv ((q (ptr u64 mut)) (w (ptr u32 mut))) (call-leaf views at)
                      (ptr-put-u32! w 31 p)
                      (ptr-put-u32! w 32 b)
                      (ptr-put-u32! w 33 k)
                      (ptr-put-u32! d 2 (+ (ptr-load-u32 d 2) size)))
                    (progn
                      (ptr-put-u64! o 16 p)
                      (ptr-put-u64! o 17 b)
                      (ptr-put-u64! o 18 k)
                      (ptr-put-u64! a 2 (+ (ptr-load-u64 a 2) size))))
                  (if (!= nk 0) (call-leaf copy k (+ kids 8) (shl nk 3)))
                  (return (call-leaf done err (+ at 5))))))
            (if (> (+ size (shl live 3)) room) (return (call-leaf reject c err -7)))
            (set! at free))
          (return 1))))))

;; ---- Effects, equality and freeze ----

;; Status of the payload of a native effect: a service identifier of 1 to 64 bytes, a newline and a body for the host.
(def am_rt_s_native ((s c-ptr) (n usize)) -> i32
  (let ((name i64 (call-leaf id-length s n)))
    (if (or (u> (- name 1) 63) (= name n)) (return -1))
    (if (!= (call-leaf peek8 (+ s name)) 10) (return -1))
    (return (call-leaf host-text (+ (+ s name) 1) (- (- n name) 1)))))

;; Effect kinds 1 to 5, and 6 (native) in the UI profile, each need the capability bit 1 << (kind - 1). An effect is a
;; struct of AM_EFFECT_TYPE_ID (0x7e00) with the kind as its constructor and the payload as its only field.
(def am_rt_mk_effect ((c (ptr u64 mut)) (kind i64) (payload u64) (err (ptr u32 mut))) -> u64
  (let ((profile i64 (call-leaf profile-of c)))
    (if (or (> profile 2) (u> (- kind 1) (if (= profile 2) 5 4))) (return (call-leaf reject c err -1))))
  (if (= (bit-and (shr (ptr-load-u64 c (/ (offsetof AmExecCtx cap_mask) 8)) (- kind 1)) 1) 0) (return (call-leaf reject c err -23)))
  (let-mv ((o (ptr u64 mut)) (n i64)) (call-leaf text-of c payload)
    (if (u> n 65535) (return (call-leaf reject c err -1)))
    (if (= kind 6)
      (let ((rc i64 (call-leaf am_rt_s_native (+ (ptr-addr o) 8) n)))
        (if (< rc 0) (return (call-leaf reject c err rc))))))
  (let-mv ((o (ptr u64 mut)) (v i64)) (call-leaf new-obj c 4 16 2 err)
    (if (= v 0) (return 1))
    (ptr-put-u64! o 1 (+ 0x17e000000 kind))
    (ptr-put-u64! o 2 payload)
    (return v)))

;; One step of an equality at a nesting depth, for one unit of work: 1 or 0, a status, or for two objects that may be
;; equal 2 plus the word where their values start. The second word is the number of those values.
(def- compare-step ((c (ptr u64 mut)) (a i64) (b i64) (depth i64)) -> (values i64 i64)
  (if (!= (call-leaf charge c 1) 0) (return (values -5 0)))
  (if (= a b) (return (values 1 0)))
  (let ((tag i64 (bit-and a 7)))
    ;; Different integers, immediates and VNodes differ.
    (if (or (!= tag (bit-and b 7)) (< tag 2) (= tag 5)) (return (values 0 0)))
    (if (> depth 256) (return (values -6 0)))
    (if (= tag 7) (return (values 0 0)))
    (if (= tag 2) (return (values (call-leaf match-strings c a b 1) 0)))
    (let-mv ((p (ptr u64 mut)) (n i64)) (call-leaf object c a tag)
      (let-mv ((q (ptr u64 mut)) (m i64)) (call-leaf object c b tag)
        (if (< (bit-or n m) 0) (return (values -1 0)))
        ;; The type and field count of a struct are its first word.
        (let ((from i64 (if (= tag 4) 2 1)))
          (if (or (!= n m) (and (= tag 4) (!= (ptr-load-u64 p 1) (ptr-load-u64 q 1)))) (return (values 0 0)))
          (if (= (shr n 3) (- from 1)) (return (values 1 0)))
          (return (values (+ from 2) (- (+ (shr n 3) 1) from))))))))

;; The values of a level that are still to be compared: their number, the depth of the level << 32 and, for a pair,
;; 1 << 48, because its tail stays at the depth of the pair. step and left are what compare-step returned.
(def- level ((a i64) (left i64) (depth i64)) -> i64
  (return (bit-or left (shl (+ depth (if (= (bit-and a 7) 6) 65537 1)) 32))))
;; The depth of the last of those values if none is left, or of any other.
(def- level-depth ((rest i64)) -> i64
  (return (- (bit-and (shr rest 32) 65535) (if (= (shl rest 32) 0) (shr rest 48) 0))))

;; Compare the values at q and r of the level `in`, then those at p and o of the level `out` around it. The deepest level
;; is 256, so 256 entries of 32 bytes are enough. The masks and the spare entries only show that to the IR verifier.
(def- compare-deep ((c (ptr u64 mut)) (p i64) (o i64) (out i64) (q i64) (r i64) (in i64)) -> i64
  (local-buf stack 8448)
  (put-u64! stack 0 p)
  (put-u64! stack 8 o)
  (put-u64! stack 16 out)
  (let ((pa i64 q) (pb i64 r) (rest i64 in) (top i64 32))
    (while (>= top 0)
      (if (= (shl rest 32) 0)
        (progn
          (if (= top 0) (return 1))
          (set! top (bit-and (- top 32) 8160))
          (set! pa (load-u64 stack top))
          (set! pb (load-u64 stack (+ top 8)))
          (set! rest (load-u64 stack (+ top 16)))))
      (set! rest (- rest 1))
      (let ((a i64 (call-leaf peek pa)) (b i64 (call-leaf peek pb)) (depth i64 (call-leaf level-depth rest)))
        (set! pa (+ pa 8))
        (set! pb (+ pb 8))
        (let-mv ((step i64) (left i64)) (call-leaf compare-step c a b depth)
          (if (< step 1) (return step))
          (if (> step 1)
            (progn
              (if (!= (shl rest 32) 0)
                (progn
                  (put-u64! stack (bit-and top 8160) pa)
                  (put-u64! stack (+ (bit-and top 8160) 8) pb)
                  (put-u64! stack (+ (bit-and top 8160) 16) rest)
                  (set! top (+ top 32))))
              (set! pa (+ (bit-and a -8) (shl (- step 2) 3)))
              (set! pb (+ (bit-and b -8) (shl (- step 2) 3)))
              (set! rest (call-leaf level a left depth)))))))
    (return 1)))

;; Structural equality: 1 or 0, or a status. Values whose only nested object is the last one of its level, such as flat
;; structs and lists, need no stack.
(def- compare ((c (ptr u64 mut)) (x i64) (y i64)) -> i64
  (let ((a i64 x) (b i64 y) (pa i64 0) (pb i64 0) (rest i64 0) (depth i64 0))
    (while (>= depth 0)
      (let-mv ((step i64) (left i64)) (call-leaf compare-step c a b depth)
        (if (< step 1) (return step))
        (if (> step 1)
          (let ((qa i64 (+ (bit-and a -8) (shl (- step 2) 3))) (qb i64 (+ (bit-and b -8) (shl (- step 2) 3)))
                (in i64 (call-leaf level a left depth)))
            (if (!= (shl rest 32) 0) (return (call-leaf compare-deep c pa pb rest qa qb in)))
            (set! pa qa)
            (set! pb qb)
            (set! rest in))))
      (if (= (shl rest 32) 0) (return 1))
      (set! rest (- rest 1))
      (set! depth (call-leaf level-depth rest))
      (set! a (call-leaf peek pa))
      (set! b (call-leaf peek pb))
      (set! pa (+ pa 8))
      (set! pb (+ pb 8)))
    (return 1)))

(def am_rt_val_eq ((c (ptr u64 mut)) (a u64) (b u64) (err (ptr u32 mut))) -> i32
  ;; Integers and immediates have tags 0 and 1. 64-bit targets compare them here.
  (if (and (= (sizeof AmWord) 8) (= (bit-and (bit-or a b) 6) 0) (> (ptr-load-u64 c (/ (offsetof AmExecCtx work) 8)) 0))
    (progn
      (ptr-put-u64! c (/ (offsetof AmExecCtx work) 8) (- (ptr-load-u64 c (/ (offsetof AmExecCtx work) 8)) 1))
      (return (call-leaf done err (if (= a b) 1 0)))))
  (return (call-leaf answer c err (call-leaf compare c a b))))

;; Mark v to be promoted by the next collection. The committed nurseries (arenas 1 and 2) are read-only during a turn, so
;; an object there is copied to the frame arena first. Older and code objects need no mark.
(def am_rt_freeze ((c (ptr u64 mut)) (v u64) (err (ptr u32 mut))) -> u64
  (let ((tag i64 (bit-and v 7)) (arena i64 (shr (ptr-load-u64 c (/ (offsetof AmExecCtx arena) 8)) (if (= (sizeof AmWord) 4) 32 0))))
    (if (or (< tag 2) (= tag 5) (= tag 7)) (return (call-leaf done err v)))
    (let-mv ((o (ptr u64 mut)) (n i64)) (call-leaf object c v tag)
      (if (< n 0) (return (call-leaf reject c err -1)))
      (let ((h i64 (ptr-load-u64 o 0)))
        (if (and (!= arena 0) (u< (- (ptr-addr o) (call-leaf word arena 0)) (call-leaf word arena 2)))
          (ptr-put-u64! o 0 (bit-or h 65536))
          (if (u<= (- (bit-and (shr h 8) 255) 1) 1)
            (progn
              (let-mv ((r (ptr u64 mut)) (w i64)) (call-leaf new-obj c tag n (+ 1 (shr n 3)) err)
                (if (= w 0) (return 1))
                (call-leaf copy (+ (ptr-addr r) 8) (+ (ptr-addr o) 8) n)
                (ptr-put-u64! r 0 (bit-or (ptr-load-u64 r 0) 65536))
                (return w)))))))
    (return (call-leaf done err v))))

;; ---- Instructions of the VM on heap values ----
;; `id` is the opcode, or 36 plus a string operation or 44 plus a primitive.

;; v itself if it is a tagged integer in range, and nil (1) if it is none.
(def- int-of ((v i64)) -> i64
  (return (if (or (!= (bit-and v 7) 0) (!= (sar (shl v 2) 2) v)) 1 v)))

;; Run an instruction with integer operands: VEC_GET (29), VEC_SET (31), MAKE_STRUCT (32), the string slices (40 and 43),
;; from-int (41), vec-slice (49) or make-effect (50). `at` is the address of its first operand and r that of register 0.
(def- run-int ((c (ptr u64 mut)) (id i64) (at i64) (r i64) (k i64) (err (ptr u32 mut))) -> i64
  (let ((x i64 0) (y i64 0) (lo i64 0) (hi i64 0) (slices i64 (bit-and (shr 0x2090000000000 id) 1)))
    (let-mv ((a (ptr u64 mut)) (e (ptr u64 mut))) (call-leaf cell at 0)
      (set! x (ptr-load-u64 a 0))
      (set! y (ptr-load-u64 a 1))
      (if (and (= (sizeof AmWord) 8) (= id 41) (= (bit-and x 7) 0) (= (sar (shl x 2) 2) x))
        (return (call-leaf am_rt_str_from_int c (sar x 3) err)))
      ;; The string slices and vec-slice take y and the value after it, vector accesses register k, and the others x.
      (set! lo (cond ((< id 32) (call-leaf peek (+ r (shl k 3)))) ((= slices 1) y) (t x)))
      (if (= slices 1) (set! hi (call-leaf int-of (ptr-load-u64 a 2)))))
    (set! lo (call-leaf int-of lo))
    (if (or (= lo 1) (= hi 1)) (progn (ptr-put-u32! err 0 4294967295) (return 1)))
    (set! lo (sar lo 3))
    (set! hi (sar hi 3))
    (if (= id 41) (return (call-leaf am_rt_str_from_int c lo err)))
    (if (= id 29) (return (call-leaf item c x 3 0 lo err)))
    (if (= id 31) (return (call-leaf vec-with c x lo (call-leaf peek (+ (+ r (shl k 3)) 8)) 0 err)))
    (if (= id 49) (return (call-leaf am_rt_vec_slice c x lo hi err)))
    (if (= id 50) (return (call-leaf am_rt_mk_effect c lo y err)))
    (if (!= id 32) (return (call-leaf slice-of c x lo hi (shr (- id 40) 1) err)))
    ;; A program may not build events (0x7d00) or effects (0x7e00).
    (if (or (u> lo 4294967295) (= (shr lo 16) 0x7d00) (= (shr lo 16) 0x7e00))
      (progn (ptr-put-u32! err 0 4294967295) (return 1)))
    (return (call-leaf am_rt_mk_struct c (bit-and lo 4294967295) (+ at 8) (bit-and k 255) err))))

;; Run one verified instruction w for which am_vm_s_run stopped. r is the first register of the frame and *err room for a
;; status, which is also returned. The destination is only written on success. Windows of fewer than two registers read
;; on into spare ones, whose values do not count.
(def am_rt_s_data ((c (ptr u64 mut)) (w i64) (r c-ptr) (err (ptr u32 mut))) -> i32
  (let ((k i64 (shr w 24)) (op i64 (bit-and w 255)) (at i64 (+ r (bit-and (shr w 13) 2040))) (v i64 1))
    (ptr-put-u32! err 0 0)
    (let-mv ((a (ptr u64 mut)) (d (ptr u64 mut))) (call-leaf cell at (+ r (bit-and (shr w 5) 2040)))
      ;; The most frequent ones first.
      (cond
        ((= op 28) (set! v (call-leaf am_rt_mk_vec c at (bit-and k 255) err)))
        ((= op 34) (set! v (call-leaf am_rt_mk_vnode c a (bit-and k 255) err)))
        (t
          (let ((id i64 (cond ((= op 27) (+ k 36)) ((= op 35) (+ k 44)) (t op)))
                (x i64 (ptr-load-u64 a 0)) (y i64 (ptr-load-u64 a 1)))
            (cond
              ((= id 48) (set! v (call-leaf vec-with c x 0 y 1 err)))
              ((= id 44) (set! v (call-leaf am_rt_mk_pair c x y err)))
              ((= id 39) (set! v (call-leaf am_rt_str_cat c x y err)))
              ;; Bit id of the instructions of run-int.
              ((= (bit-and (shr 0x60b01a0000000 id) 1) 1) (set! v (call-leaf run-int c id at r k err)))
              ;; A struct field is no register, and 255 asks for the type tag.
              ((= id 33) (set! v (if (= k 255) (shl (call-leaf am_rt_struct_tag_of c x err) 3) (call-leaf item c x 4 1 k err))))
              ((u<= (- id 45) 1) (set! v (call-leaf item c x 6 0 (- id 45) err)))
              ((= id 17) (set! v (+ 9 (shl (call-leaf am_rt_val_eq c x (call-leaf peek (+ r (shl k 3))) err) 3))))
              ((= id 30) (set! v (shl (call-leaf am_rt_vec_len c x err) 3)))
              ((= id 36) (set! v (shl (call-leaf am_rt_str_byte_len c x err) 3)))
              ((= id 37) (set! v (shl (call-leaf am_rt_str_codepoints c x err) 3)))
              ((= id 38) (set! v (+ 9 (shl (call-leaf am_rt_str_eq c x y err) 3))))
              ((= id 42) (set! v (call-leaf am_rt_str_starts_with c x y err)))
              (t (set! v (call-leaf am_rt_freeze c x err)))))))
      (let ((rc i64 (ptr-load-u32 err 0)))
        (if (= rc 0) (ptr-put-u64! d 0 v))
        (return rc)))))
