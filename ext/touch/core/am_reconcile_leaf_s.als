;;; Keyed reconciliation of two layout trees into an AMBP patch, and AMBS v2 stream admission, for Touch.

;; Load or store the word at p. A call is smaller than a checked access, so only hot loops do without.
(def- get ((m (slice u8)) (p i64)) -> i64 (return (load-u32 m p)))
(def- set ((m (slice u8 mut)) (p i64) (v i64)) -> i64
  (put-u32! m p (bit-and v 0xffffffff))
  (return 0))

;; Clear n bytes, a multiple of 8.
(def- clear ((m (slice u8 mut)) (p i64) (n i64)) -> i64
  (while (> n 0)
    (set! n (- n 8))
    (put-u64! m (+ p n) 0))
  (return 0))

;; Plan the fewest moves that turn a list into another order. `row` starts six rows of n words and four words more. Row
;; 0 holds the old place of each element in new order, a permutation. The leaf stores the elements to move, from the
;; last to the first, in row 2 and the index each goes to in row 3 and returns how many there are. The rest is scratch,
;; but row 1.
(def am_rec_s_moves ((m (slice u8 mut)) (row i64) (n i64)) -> i64
  (let* ((wide i64 (* n 4)) (k i64 0) (runs i64 0) (anchor i64 n) (out i64 (+ row (* wide 2)))
         (length i64 (+ row (* wide 4)))
         (tree i64 (+ length wide)) (from i64 out))
    ;; `tree` first holds the least last place of the ascending runs of each length. Note how long a run each element
    ;; can end. The longest run stays: from the back, the last element of each length.
    (while (< k wide)
      (let ((x i64 (load-u32 m (+ row k))) (lo i64 0) (hi i64 runs))
        (while (< lo hi)
          (let ((mid i64 (shr (+ lo hi) 1)))
            (if (< (load-u32 m (+ tree (* mid 4))) x) (set! lo (+ mid 1)) (set! hi mid))))
        (put-u32! m (+ tree (* lo 4)) x)
        (put-u32! m (+ length k) (bit-and lo 0xffffffff))
        (if (= lo runs) (set! runs (+ runs 1))))
      (set! k (+ k 4)))
    ;; Then it counts the elements moved from below each place, as a Fenwick tree from index 1. Going back, elements
    ;; only go to or right of the places of those to come, so just their removal shifts these.
    (call-leaf clear m tree (bit-and (+ wide 11) -8))
    (while (> k 0)
      (set! k (- k 4))
      (let ((i i64 (+ (load-u32 m (+ row k)) 1)) (index i64 anchor))
        (if (= (load-u32 m (+ length k)) (- runs 1))
          (progn (set! anchor (- i 1)) (set! runs (- runs 1)))
          (progn
            (while (<= i n)
              (put-u32! m (+ tree (* i 4)) (bit-and (+ (load-u32 m (+ tree (* i 4))) 1) 0xffffffff))
              (set! i (+ i (bit-and i (- 0 i)))))
            (set! i anchor)
            (while (> i 0)
              (set! index (- index (load-u32 m (+ tree (* i 4)))))
              (set! i (bit-and i (- i 1))))
            (call-leaf set m out (shr k 2))
            (call-leaf set m (+ out wide) index)
            (set! out (+ out 4))))))
    (return (shr (- out from) 2))))

;; Reassembly state of am_ambp_stream.h. c-ptr follows the target pointer width, so the same
;; source addresses the LP64 and Wasm32 layouts; the C bridge pins every field of both.
(struct-layout AmbsReader
  (dst c-ptr)
  (dst_cap u32)
  (dst_used u32)
  (view_epoch u32)
  (frame_seq u32)
  (total_ops u32)
  (expected_idx u16)
  (total_chunks u16)
  (started u8)
  (complete u8)
  (aborted u8)
  (full_reset u8))

(struct-layout AmbsGate
  (reader AmbsReader)
  (dst c-ptr)
  (dst_cap u32)
  (applied_epoch u32)
  (applied_seq u32)
  (inflight_epoch u32)
  (inflight_seq u32)
  (has_applied u8)
  (has_inflight u8)
  (chunk0_full_reset u8)
  (pad u8))

;; Order two frame ids loaded as view_epoch | frame_seq << 32, by epoch first: -1, 0 or 1 for id
;; before, equal to or after the watermark, and 2 when no watermark is set.
(def- ambs-order ((id i64) (mark i64) (set i64)) -> i64
  (if (= set 0) (return 2))
  (let ((a i64 (bit-or (shl id 32) (shr id 32)))
        (b i64 (bit-or (shl mark 32) (shr mark 32))))
    (return
      (cond
        ((u> a b) 1)
        ((= a b) 0)
        (t -1)))))

;; Admit one AMBS v2 chunk to a bare AmbsReader or, when s spans one, to an AmbsGate. Return the
;; payload's offset in dst, or a status. A gate rejects stale frames (-29) without touching the frame
;; in flight; every other error aborts it. A bare reader aborts on every error.
(def am_rec_s_ambs_feed ((s (slice u8 mut)) (c (slice u8))) -> i64
  (if (slice-null? s) (return -1))
  (let ((rc i64 -1))
    (if (and (not (slice-null? c)) (>= (len c) 28))
      (progn
        (slice-sub ch c 0 28)
        (let* ((idx i64 (load-u16 ch 16)) (total i64 (load-u16 ch 18)) (head i64 (load-u64 ch 0)))
          ;; After removing the expected CONTINUES bit, only FULL_RESET on chunk 0 may remain.
          (if (and (= (shl head 16) 0x000253424d410000) (< idx total) (<= total 64)
                   (u<= (bit-xor (shr head 48) (if (< (+ idx 1) total) 2 0)) (if (= idx 0) 1 0))
                   (<= (load-u32 c 20) 65536) (= (load-u32 c 24) (- (len c) 28)))
            (let ((id i64 (load-u64 ch 8)))
              (if (>= (len s) (sizeof AmbsGate))
                (let ((order i64 (call-leaf ambs-order id (load-u64 s (offsetof AmbsGate inflight_epoch))
                                   (at s (offsetof AmbsGate has_inflight)))))
                  (if (!= idx 0)
                    (if (u> order 1) (return -29))
                    (progn
                      (if (or (<= order 0)
                              (<= (call-leaf ambs-order id (load-u64 s (offsetof AmbsGate applied_epoch))
                                    (at s (offsetof AmbsGate has_applied))) 0))
                        (return -29))
                      (put-u16! s (offsetof AmbsGate has_inflight) (bit-or 1 (shl (bit-and (at c 6) 1) 8)))
                      ;; The fresh reader takes the gate's buffer, whatever it was last initialized with.
                      (field-put! AmbsReader dst s 0 (field-get AmbsGate dst s 0))
                      (field-put! AmbsReader dst_cap s 0 (field-get AmbsGate dst_cap s 0))
                      ;; Zero dst_used through full_reset.
                      (put-u64! s (offsetof AmbsReader dst_used) 0)
                      (put-u64! s (offsetof AmbsReader frame_seq) 0)
                      (put-u64! s (offsetof AmbsReader expected_idx) 0)))))
              (let* ((state i64 (load-u32 s (offsetof AmbsReader started)))
                     (used i64 (load-u32 s (offsetof AmbsReader dst_used)))
                     (ops i64 (+ (load-u32 s (offsetof AmbsReader total_ops)) (load-u32 ch 20))))
                ;; expected_idx | total_chunks << 16 is the exact word the next chunk must carry. No valid
                ;; header matches it once the frame is complete, so only `aborted` needs a test.
                (if (and (= (bit-and state 0xff0000) 0) (<= ops 65536)
                         (if (= (bit-and state 1) 0) (= idx 0)
                           (and (= (load-u32 c 16) (load-u32 s (offsetof AmbsReader expected_idx)))
                                (= id (load-u64 s (offsetof AmbsReader view_epoch))))))
                  (let ((end i64 (+ used (load-u32 ch 24))))
                    (if (<= end (load-u32 s (offsetof AmbsReader dst_cap)))
                      (progn
                        (put-u32! s (offsetof AmbsReader dst_used) (bit-and end 0xffffffff))
                        (put-u64! s (offsetof AmbsReader view_epoch) id)
                        (put-u64! s (offsetof AmbsReader total_ops) (bit-or ops (shl (+ (load-u32 c 16) 1) 32)))
                        (put! s (offsetof AmbsReader started) 1)
                        (put! s (offsetof AmbsReader full_reset)
                          (bit-or (at s (offsetof AmbsReader full_reset)) (bit-and (at c 6) 1)))
                        (if (= (bit-and (at c 6) 2) 0) (put! s (offsetof AmbsReader complete) 1))
                        (if (>= (len s) (sizeof AmbsGate)) (put-u64! s (offsetof AmbsGate inflight_epoch) id))
                        (return used)))
                    (set! rc -7))))
              (put-u32! s (offsetof AmbsReader total_ops) 0))))))
    (if (< (len s) (sizeof AmbsGate))
      (put-u32! s (offsetof AmbsReader total_ops) 0)
      (progn
        (if (= (at s (offsetof AmbsGate has_inflight)) 0) (return rc))
        (put-u16! s (offsetof AmbsGate has_inflight) 0)))
    (put-u32! s (offsetof AmbsReader dst_used) 0)
    (put-u16! s (offsetof AmbsReader complete) 256)
    (return rc)))

;; Decide a frame id against both watermarks: op 0 admits a direct patch, 1 commits one, 2 commits the
;; completed stream, and 3 binds the reassembled patch, whose reset flag is `reset`, to its envelope.
;; Op 4 and a failed op 3 drop the frame in flight; so does a commit that supersedes or completes it.
;; A negative reset marks an unparsable patch.
(def am_rec_s_ambs_gate ((g (slice u8 mut)) (op i64) (epoch i64) (seq i64) (reset i64)) -> i64
  (if (or (slice-null? g) (< (len g) (sizeof AmbsGate)) (and (= op 0) (< reset 0))) (return -1))
  (let* ((id i64 (bit-or epoch (shl seq 32)))
         (order i64 (call-leaf ambs-order id (load-u64 g (offsetof AmbsGate inflight_epoch))
                      (at g (offsetof AmbsGate has_inflight))))
         (rc i64 (if (<= (call-leaf ambs-order id (load-u64 g (offsetof AmbsGate applied_epoch))
                           (at g (offsetof AmbsGate has_applied))) 0) -29 0)))
    (if (= op 3)
      (progn (if (or (!= order 0) (!= reset (at g (offsetof AmbsGate chunk0_full_reset)))) (set! rc -1))
             (if (= rc 0) (return 0))))
    (if (< op 3)
      (progn
        (if (or (!= rc 0) (and (= op 0) (<= order 0))
                (and (= op 2) (or (!= order 0) (= (at g (offsetof AmbsReader complete)) 0))))
          (return -29))
        (if (= op 0) (return 0))
        (put-u64! g (offsetof AmbsGate applied_epoch) id)
        (put! g (offsetof AmbsGate has_applied) 1)
        (if (u> order 1) (return 0))))
    ;; Halfword stores clear has_inflight with chunk0_full_reset, then set complete:aborted.
    (put-u16! g (offsetof AmbsGate has_inflight) 0)
    (put-u32! g (offsetof AmbsReader dst_used) 0)
    (put-u16! g (offsetof AmbsReader complete) (if (= op 2) 0 256))
    (return rc)))

;; ---- Trees ----
;;
;; `m` spans the slab of one app and every position is a byte offset into it, so a wrong one traps. The app itself
;; starts at 0, which hence also stands for "none" and for a failed allocation. am_runtime.c fills a Rec, and pins these
;; records and constants. Out-of-line accesses keep the code of rare paths small.

;; The start of a tree, whose nodes follow at 64. `main` is the number of the main root, or 0.
(struct-layout Tree
  (magic u32) (count u32) (next_id u32) (main u32) (screens u32) (screens_at u32) (back u32) (cap u32)
  (env_gen u32) (w i32) (h i32) (safe_top i32) (safe_bot i32) (scale i32) (env_at u32) (pad u32))

;; `parent` and `link`, the matching old node, are node numbers from 1, or 0 for none. Layout leaves every link at 0.
;; `counts` holds the number of properties and, from bit 16, of bindings. `look` holds the kind, flags from bit 8 and
;; the depth from bit 16. Only text fields have a `field` and only lazy lists a `list`. Kinds: 6 text field, 8 scroll
;; view, 9 lazy list, 12 native view. Flags: 1 emit the text, 2 start a new scroll generation, 4 a jump.
(struct-layout Node
  (key i64) (id u32) (parent u32) (first u32) (count u32) (extra u32) (counts u32) (look u32) (field u32) (list u32)
  (x i32) (y i32) (w i32) (h i32) (text_rev u32) (host_rev u32) (total u32) (item_h i32) (over u32) (from u32) (to u32)
  (gen u32) (sample u32) (jump u32) (speed i32) (scroll i64) (max_scroll i64) (content i64) (jump_to i64) (jump_seq u32)
  (link u32))

;; One run, by word. The runtime fills those up to `full`, and reads back `work` to `ops`.
(struct-layout Rec
  (base u8) (old u8) (fresh u8) (mem u8) (mem_end u8) (patch u8) (cap u8) (scrolls u8) (scrolls_end u8)
  (views u8) (views_end u8) (edits u8) (edits_end u8) (staged u8) (ui u8) (work u8) (epoch u8) (next_epoch u8) (seq u8)
  (full u8)
  (ops u8)
  ;; The new number of each old node, and a table of `mask` + 1 words.
  (inverse u8) (table u8) (mask u8)
  ;; How many new nodes match, whether a family is not in place, and how many nodes scroll.
  (matched u8) (moved u8) (scrolling u8)
  ;; The node indices in pre-order, or 0 if no op depends on that, and of the listed nodes, then by id, and how
  ;; many bytes those take.
  (order u8) (list u8) (listed u8)
  ;; Where the next op goes and where the patch must end. Ops past that go to the sink, and leave `at` one past the end.
  (at u8) (end u8) (sink u8))

;; Take scratch, or return 0.
(def- alloc ((r (ptr u32 mut)) (n i64)) -> i64
  (let* ((p i64 (ptr-load-u32 r (offsetof Rec mem))) (end i64 (+ p (bit-and (+ n 7) -8))))
    (if (> end (ptr-load-u32 r (offsetof Rec mem_end))) (return 0))
    (ptr-put-u32! r (offsetof Rec mem) (bit-and end 0xffffffff))
    (return p)))

;; Copy n bytes.
(def- copy ((m (slice u8 mut)) (to i64) (from i64) (n i64)) -> i64
  (while (> n 0)
    (set! n (- n 1))
    (put! m (+ to n) (at m (+ from n))))
  (return 0))

;; 1 if two byte ranges are equal.
(def- same-bytes ((m (slice u8)) (a i64) (n i64) (b i64) (k i64)) -> i64
  (if (!= n k) (return 0))
  (while (> n 0)
    (set! n (- n 1))
    (if (!= (at m (+ a n)) (at m (+ b n))) (return 0)))
  (return 1))

;; Pay for n units of work, or none if n is negative, or return the error once it runs out.
(def- charge ((r (ptr u32 mut)) (n i64)) -> i64
  (let ((left i64 (- (ptr-load-u32 r (offsetof Rec work)) (if (< n 0) 0 n))))
    (ptr-put-u32! r (offsetof Rec work) (if (< left 0) 0 left))
    (return (if (< left 0) -5 0))))

;; The property `id` of the node at p, or 0. A property has four words: its u16 id and from bit 16 whether it's a
;; string, an i32, and the string's offset in the tree and length.
(def- prop ((m (slice u8)) (tree i64) (p i64) (id i64)) -> i64
  (let* ((a i64 (+ tree (call-leaf get m (+ p 24)))) (end i64 (+ a (shl (bit-and (call-leaf get m (+ p 28)) 65535) 4))))
    (while (< a end)
      (if (= (bit-and (call-leaf get m a) 65535) id) (return a))
      (set! a (+ a 16)))
    (return 0)))

;; 1 if the string properties at a in the old tree and at b in the new one are equal or both missing.
(def- same-text ((m (slice u8)) (r (ptr u32)) (a i64) (b i64)) -> i64
  (if (or (= a 0) (= b 0)) (return (if (= a b) 1 0)))
  (return (call-leaf same-bytes m (+ (ptr-load-u32 r (offsetof Rec old)) (call-leaf get m (+ a 8)))
                     (call-leaf get m (+ a 12)) (+ (ptr-load-u32 r (offsetof Rec fresh)) (call-leaf get m (+ b 8)))
                     (call-leaf get m (+ b 12)))))

;; Link the new nodes from a on, up to `end`, to the old ones from b on, by number from `link` on, while they have the
;; same key, kind, field and list, and node number `fam` as their parent, or 0. Return the next number.
(def- pair ((m (slice u8 mut)) (a i64) (end i64) (b i64) (link i64) (fam i64)) -> i64
  (while (< a end)
    (slice-sub x m a 144)
    (slice-sub y m b 144)
    (if (or (!= (field-get Node key x 0) (field-get Node key y 0)) (!= (at x 32) (at y 32))
            (!= (load-u64 x 36) (load-u64 y 36)) (!= (field-get Node parent x 0) fam))
      (break))
    (field-put! Node link x 0 link)
    (set! link (+ link 1))
    (set! a (+ a 144))
    (set! b (+ b 144)))
  (return link))

;; Find the node at p among the children of new node number `fam`, or its field or list id in the whole tree when fam is
;; 0. Return its position, or 0 after entering `put`, unless that's 0. An entry is a position, a multiple of 8, plus 1
;; for an identity or 2 for an id.
(def- probe ((m (slice u8 mut)) (r (ptr u32)) (p i64) (fam i64) (put i64)) -> i64
  (slice-sub n m p 144)
  (let* ((kind i64 (at n 32)) (ids i64 (load-u64 n 36)) (key i64 (if (= fam 0) 0 (field-get Node key n 0)))
         (h i64 (shr (* (+ (+ key ids) (shl fam 20)) 0x9E3779B97F4A7C15) 32)) (v i64 1))
    (while (!= v 0)
      (set! h (bit-and h (ptr-load-u32 r (offsetof Rec mask))))
      (set! v (load-u32 m (+ (ptr-load-u32 r (offsetof Rec table)) (* h 4))))
      (if (!= v 0)
        (let ((q i64 (bit-and v -8)))
          (slice-sub k m q 144)
          (if (and (= (at k 32) kind) (= (load-u64 k 36) ids)
                   (if (= fam 0) (!= (bit-and v 2) 0)
                     (and (= (field-get Node key k 0) key) (= (field-get Node parent k 0) fam))))
            (return q))
          (set! h (+ h 1)))))
    (if (!= put 0) (call-leaf set m (+ (ptr-load-u32 r (offsetof Rec table)) (* h 4)) (+ p put)))
    (return 0)))

;; Link the root of each screen of the new tree to that of the old one, and the main root too. Matching unlinks those
;; that differ. A screen has four words: its id, its root, its kind and from bit 16 the length of its title, and the
;; title's offset in the tree.
(def- link-roots ((m (slice u8 mut)) (r (ptr u32))) -> i64
  (let* ((old i64 (ptr-load-u32 r (offsetof Rec old))) (fresh i64 (ptr-load-u32 r (offsetof Rec fresh)))
         (links i64 (+ fresh 60)) (i i64 (+ fresh (call-leaf get m (+ fresh 20))))
         (end i64 (+ i (* (call-leaf get m (+ fresh 16)) 16))) (main i64 (call-leaf get m (+ fresh 12))))
    (if (!= main 0) (call-leaf set m (+ links (* main 144)) (call-leaf get m (+ old 12))))
    (while (< i end)
      (let ((j i64 (+ old (call-leaf get m (+ old 20)))) (k i64 (call-leaf get m (+ old 16))))
        (while (!= k 0)
          (if (= (call-leaf get m i) (call-leaf get m j))
              (call-leaf set m (+ links (* (call-leaf get m (+ i 4)) 144)) (call-leaf get m (+ j 4))))
          (set! j (+ j 16))
          (set! k (- k 1))))
      (set! i (+ i 16)))
    (return 0)))

;; Check that the new siblings from a to `end`, the children of node number `fam`, are unique, and link them to the old
;; siblings from number `link` up to `last`. Return 0, or the position of a duplicate.
(def- family ((m (slice u8 mut)) (r (ptr u32)) (a i64) (end i64) (fam i64) (link i64) (last i64)) -> i64
  (let ((p i64 0))
    (while (< a end)
      (set! p (call-leaf probe m r a fam 1))
      (if (!= p 0) (return p))
      (set! a (+ a 144)))
    (while (< link last)
      (set! p (call-leaf probe m r (+ (ptr-load-u32 r (offsetof Rec old)) (- (* link 144) 80)) fam 0))
      (if (!= p 0) (call-leaf set m (+ p 140) link))
      (set! link (+ link 1)))
    (return 0)))

;; Check that siblings and field and list ids are unique, link each new node to its old counterpart, fill `inverse` and
;; pay for the children visited and for counting the nodes and children of the new tree. Children match only below
;; matched parents.
(def- match ((m (slice u8 mut)) (r (ptr u32 mut)) (n i64)) -> i64
  (let* ((old i64 (ptr-load-u32 r (offsetof Rec old))) (fresh i64 (ptr-load-u32 r (offsetof Rec fresh))) (i i64 1)
         (p i64 (+ fresh 64)) (work i64 (* n 3)) (left i64 n))
    (ptr-put-u32! r (offsetof Rec matched) 0)
    (ptr-put-u32! r (offsetof Rec moved) 0)
    (ptr-put-u32! r (offsetof Rec scrolling) 0)
    (while (<= i n)
      (slice-sub f m p 144)
      ;; Without an old tree a link can only be stale. More children than nodes would overfill the table, and those past
      ;; the last node may lie past the slab. Only a damaged root has a link before its parent comes.
      (let* ((c i64 (field-get Node count f 0)) (link i64 (if (= old 0) 0 (field-get Node link f 0)))
             (o i64 (+ old (- (* link 144) 80))) (kind i64 (at f 32)))
        (if (= (bit-and kind 254) 8)
            (ptr-put-u32! r (offsetof Rec scrolling) (bit-and (+ (ptr-load-u32 r (offsetof Rec scrolling)) 1) 0xffffffff)))
        (if (!= (load-u64 f 36) 0)
          (if (!= (call-leaf probe m r p 0 2) 0) (return -13)))
        (if (!= link 0)
          (progn
            (if (= (field-get Node parent f 0) 0)
              (if (= (call-leaf pair m p (+ p 144) o link 0) link) (set! link 0))
              (if (>= (field-get Node parent f 0) i) (return -1)))
            (if (= kind 12)
              (if (= (call-leaf same-text m r (call-leaf prop m old o 108) (call-leaf prop m fresh p 108)) 0)
                  (set! link 0)))
            (if (!= link 0)
              (progn (call-leaf set m (+ (ptr-load-u32 r (offsetof Rec inverse)) (* link 4)) i)
                     (ptr-put-u32! r (offsetof Rec matched) (bit-and (+ (ptr-load-u32 r (offsetof Rec matched)) 1) 0xffffffff))))))
        (field-put! Node link f 0 link)
        (if (!= c 0)
          (let* ((a i64 (+ fresh (+ (* (field-get Node first f 0) 144) 64))) (k i64 0) (oc i64 0)
                 (next i64 0))
            (set! work (+ work c))
            (set! left (- left c))
            (if (or (< left 0) (> (+ (field-get Node first f 0) c) n)) (return -1))
            (if (!= link 0)
              (progn
                (set! k (+ (call-leaf get m (+ o 16)) 1))
                (set! oc (call-leaf get m (+ o 20)))
                (if (!= oc 0) (set! work (+ work (+ c oc))))
                ;; Old siblings are unique, so new ones that equal them place by place are too.
                (set! next
                      (- (call-leaf pair m a (+ a (* (if (< oc c) oc c) 144)) (+ old (- (* k 144) 80)) k i) k))))
            (if (< next c)
              (progn
                (ptr-put-u32! r (offsetof Rec moved) 1)
                (if (!= (call-leaf family m r a (+ a (* c 144)) i (+ k next) (+ k oc)) 0) (return -13)))))))
      (set! i (+ i 1))
      (set! p (+ p 144)))
    (return (call-leaf charge r work))))

;; Store the node indices of a tree in pre-order, or in post-order, and return their position or an error. Roots are in
;; order of presentation, but other nodes lie between them. Node i starts at 64 + 144 * i. Siblings follow each other. A
;; node must name the one it is entered from as its parent, so none comes twice and even a cycle ends the walk. That's an
;; error, -1, and so are nodes left out and a wrong number of children.
(def- walk ((m (slice u8 mut)) (r (ptr u32 mut)) (tree i64) (post i64)) -> i64
  (let* ((n i64 (call-leaf get m (+ tree 4))) (out i64 (call-leaf alloc r (* n 4))) (at i64 out) (i i64 0) (up i64 0))
    (if (= out 0) (return -7))
    (while (< i n)
      (let ((p i64 (+ tree (+ (* i 144) 76))))
        (if (!= (load-u32 m p) up) (return -1))
        (if (= post 0) (progn (call-leaf set m at i) (set! at (+ at 4))))
        (set! i (+ i 1))
        (if (!= (load-u32 m (+ p 8)) 0) (progn (set! up i) (set! i (call-leaf get m (+ p 4))))
          ;; Leave the node, and each parent whose last child it was.
          (while (= 0 0)
            (if (!= post 0) (progn (call-leaf set m at (- i 1)) (set! at (+ at 4))))
            (set! p (+ p 144))
            (if (= up 0)
              (progn (while (and (< i n) (!= (load-u32 m p) 0)) (set! i (+ i 1)) (set! p (+ p 144))) (break)))
            (if (and (< i n) (= (load-u32 m p) up)) (break))
            (set! p (+ tree (- (* up 144) 68)))
            (if (!= (+ (call-leaf get m (+ p 4)) (call-leaf get m (+ p 8))) i) (return -1))
            (set! i up)
            (set! up (call-leaf get m p))))))
    (return (if (or (!= up 0) (!= at (+ out (* n 4)))) -1 out))))

;; ---- Node state ----

;; The position of the word equal to `key` within lo..hi, or 0. If lo is 0, enter hi for the key instead. The table also
;; holds the staged ids and the old lists.
(def- seek ((m (slice u8 mut)) (r (ptr u32)) (key i64) (lo i64) (hi i64)) -> i64
  (let ((h i64 (* key 2654435761)))
    (while (= 0 0)
      (let* ((slot i64 (+ (ptr-load-u32 r (offsetof Rec table)) (* (bit-and h (ptr-load-u32 r (offsetof Rec mask))) 4)))
             (v i64 (call-leaf get m slot)))
        (if (= v 0)
          (progn (if (= lo 0) (call-leaf set m slot hi)) (return 0)))
        (if (and (!= lo 0) (>= v lo) (< v hi))
          (if (= (call-leaf get m v) key) (return v))))
      (set! h (+ h 1)))
    (return 0)))

;; Enter the position of the nonzero word at each `step` from a on, below `end`, the last one first. So `seek` finds the
;; latest of several edits of a field.
(def- index ((m (slice u8 mut)) (r (ptr u32)) (a i64) (end i64) (step i64)) -> i64
  (while (> end a)
    (set! end (- end step))
    (let ((key i64 (call-leaf get m end)))
      (if (!= key 0) (call-leaf seek m r key 0 end))))
  (return 0))

;; Give a text field a new revision if its text differs from what the host shows, which is the staged edit if there's
;; one and else the old text. Revisions of the app are odd. Return 1 if they ran out.
(def- set-text ((m (slice u8 mut)) (r (ptr u32)) (p i64) (o i64)) -> i64
  (let* ((fresh i64 (ptr-load-u32 r (offsetof Rec fresh))) (old i64 (ptr-load-u32 r (offsetof Rec old)))
         (text i64 (call-leaf prop m fresh p 100))
         (rev i64 (call-leaf prop m fresh p 13)) (host i64 0) (last i64 0)
         (same i64 0) (shown i64 0) (size i64 0))
    (if (!= o 0)
      (let ((e i64 (call-leaf seek m r (call-leaf get m (+ o 8)) (ptr-load-u32 r (offsetof Rec edits))
                              (ptr-load-u32 r (offsetof Rec edits_end))))
            (was i64 (call-leaf prop m old o 100)))
        (set! host (call-leaf get m (+ o 64)))
        (set! last (call-leaf get m (+ o 60)))
        (set! shown (+ old (call-leaf get m (+ was 8))))
        (if (!= was 0) (set! size (call-leaf get m (+ was 12))))
        ;; An edit: its field, the old id, its revision, and at byte 16 the tagged address of a string, whose bytes
        ;; follow their number. The low word is enough to find it in the slab.
        (if (!= e 0)
          (if (= (call-leaf get m (- e 4)) (call-leaf get m (+ p 36)))
            (progn
              (set! host (call-leaf get m (+ e 4)))
              (set! shown
                    (+ (bit-and (- (bit-and (call-leaf get m (+ e 12)) -8) (ptr-load-u32 r (offsetof Rec base)))
                                0xffffffff) 8))
              (set! size (call-leaf get m (- shown 4))))))
        (set! same (call-leaf same-bytes m shown size
                              (+ fresh (call-leaf get m (+ text 8)))
                              (if (= text 0) 0 (call-leaf get m (+ text 12)))))))
    (call-leaf set m (+ p 64) host)
    (call-leaf set m (+ p 32) (bit-or (bit-and (call-leaf get m (+ p 32)) -257) (- 256 (shl same 8))))
    (if (= same 0) (set! last (bit-or (+ (if (> host last) host last) (if (= o 0) 0 1)) 1)))
    (set! host 0)
    (if (>= last 0xffffff00) (progn (set! host 1) (set! last 1)))
    (call-leaf set m (+ p 60) last)
    (if (!= rev 0) (call-leaf set m (+ rev 4) last))
    (return host)))

;; Set the revision, generation or offset that the node at p takes over from the old one at o, or from none if o is 0.
;; A full reset starts all but the offset of a scroll view anew. Return 1 if one of them ran out.
(def- settle ((m (slice u8 mut)) (r (ptr u32)) (p i64) (o i64) (full i64)) -> i64
  (slice-sub n m p 144)
  (let ((old i64 (ptr-load-u32 r (offsetof Rec old))) (look i64 (field-get Node look n 0)) (a i64 0) (gen i64 0)
        (y i64 0) (max i64 0))
    (if (= (bit-and look 255) 6) (return (call-leaf set-text m r p (if (= full 0) o 0))))
    (if (= (bit-and look 255) 9)
      (progn
        (if (= full 0)
          (progn
            (set! a (call-leaf seek m r (field-get Node list n 0) old (+ old (call-leaf get m (+ old 28)))))
            (if (!= a 0)
              (progn
                (set! gen (call-leaf get m (+ a 48)))
                (set! y (call-leaf get m (+ a 52)))
                (if (= o 0) (set! look 512))))
            (set! a (call-leaf seek m r (field-get Node list n 0) (ptr-load-u32 r (offsetof Rec scrolls))
                               (ptr-load-u32 r (offsetof Rec scrolls_end))))
            (if (!= a 0) (set! y (call-leaf get m (+ a 20))))
            (if (!= (bit-and look 512) 0) (progn (set! gen (+ gen 1)) (set! y 0)))))
        (field-put! Node gen n 0 (bit-and gen 0xffffffff))
        (field-put! Node sample n 0 (bit-and y 0xffffffff))
        (return (if (>= gen 0xffffff00) 1 0))))
    (if (!= o 0)
      (progn
        (set! gen (call-leaf get m (+ o 96)))
        (set! a (call-leaf seek m r (call-leaf get m (+ o 8)) (ptr-load-u32 r (offsetof Rec views))
                           (ptr-load-u32 r (offsetof Rec views_end))))
        (set! y (load-u64 m (if (= a 0) (+ o 104) (+ a 8))))))
    (set! look (bit-and look 0xfffffbff))
    (if (> (field-get Node jump_seq n 0) gen)
      (progn (set! y (field-get Node jump_to n 0)) (set! gen (field-get Node jump_seq n 0))
             (set! look (bit-or look 1024))))
    (set! max (- (field-get Node content n 0) (field-get Node h n 0)))
    (if (< max 0) (set! max 0))
    (if (> y max) (set! y max))
    (field-put! Node look n 0 look)
    (field-put! Node jump n 0 gen)
    (field-put! Node scroll n 0 (if (< y 0) 0 y))
    (field-put! Node max_scroll n 0 max)
    (return 0)))

;; ---- The patch ----

;; Reserve an op of n bytes, write its tag and, unless n is 2, its node id and return its position. An op that doesn't
;; fit goes to the sink, and so do all after it.
(def- op ((m (slice u8 mut)) (r (ptr u32 mut)) (n i64) (tag i64) (id i64)) -> i64
  (let* ((q i64 (ptr-load-u32 r (offsetof Rec at))) (end i64 (+ q n)) (last i64 (ptr-load-u32 r (offsetof Rec end))))
    (if (> end last) (progn (set! q (ptr-load-u32 r (offsetof Rec sink))) (set! end (+ last 1))))
    (ptr-put-u32! r (offsetof Rec at) (bit-and end 0xffffffff))
    (ptr-put-u32! r (offsetof Rec ops) (bit-and (+ (ptr-load-u32 r (offsetof Rec ops)) 1) 0xffffffff))
    (put! m q (bit-and tag 255))
    (if (> n 2) (put-u32! m (+ q 1) (bit-and id 0xffffffff)))
    (return q)))

;; 1 if the node at p equals the old one at o, apart from its scroll state. Text to emit has a new revision among the
;; properties, and padding is 0.
(def- same-state ((m (slice u8)) (r (ptr u32)) (p i64) (o i64)) -> i64
  (slice-sub n m p 144)
  (slice-sub k m o 144)
  (if (or (!= (load-u64 n 44) (load-u64 k 44)) (!= (load-u64 n 52) (load-u64 k 52))
          (!= (field-get Node counts n 0) (field-get Node counts k 0)))
      (return 0))
  (let* ((a i64 (+ (ptr-load-u32 r (offsetof Rec fresh)) (field-get Node extra n 0)))
         (b i64 (+ (ptr-load-u32 r (offsetof Rec old)) (field-get Node extra k 0)))
         (end i64 (+ a (shl (bit-and (field-get Node counts n 0) 65535) 4)))
         (last i64 (+ end (shl (shr (field-get Node counts n 0) 16) 3))))
    (while (< a last)
      (let ((w i64 (load-u64 m a)))
        (if (and (< a end) (!= (bit-and w 65536) 0))
          (progn
            (if (!= (bit-and (bit-xor w (load-u64 m b)) 0xffffffff) 0) (return 0))
            (if (= (call-leaf same-text m r b a) 0) (return 0)))
          (if (!= w (load-u64 m b)) (return 0)))
        (set! w (if (< a end) 16 8))
        (set! a (+ a w))
        (set! b (+ b w))))
    (return 1)))

;; Number the nodes in pre-order, emit the creates, settle the nodes and list those that may need more ops. A full reset
;; (1) starts from id 1. A recovery (2) also drops links and pending jumps, and keeps the offsets of scroll views. If
;; all nodes match in place, no op depends on the order. Return 1 if an id, revision or generation ran out.
(def- number ((m (slice u8 mut)) (r (ptr u32 mut)) (full i64)) -> i64
  (let* ((old i64 (ptr-load-u32 r (offsetof Rec old))) (fresh i64 (ptr-load-u32 r (offsetof Rec fresh)))
         (n i64 (call-leaf get m (+ fresh 4))) (order i64 0) (list i64 0) (k i64 0) (next i64 1) (spent i64 0))
    (if (or (!= full 0) (!= (ptr-load-u32 r (offsetof Rec moved)) 0) (!= (ptr-load-u32 r (offsetof Rec matched)) n))
      (progn
        (set! order (call-leaf walk m r fresh 0))
        (if (< order 0) (return order))))
    (set! list (call-leaf alloc r (* n 4)))
    (if (= list 0) (return -7))
    (ptr-put-u32! r (offsetof Rec order) (bit-and order 0xffffffff))
    (ptr-put-u32! r (offsetof Rec list) (bit-and list 0xffffffff))
    (if (= full 0)
      (if (!= (call-leaf get m (+ old 8)) 0) (set! next (call-leaf get m (+ old 8)))))
    (while (< k n)
      (let* ((i i64 (if (= order 0) k (load-u32 m (+ order (* k 4))))) (p i64 (+ fresh (+ (* i 144) 64))) (o i64 0)
             (id i64 next)
             (kind i64 0))
        (slice-sub f m p 144)
        (set! kind (field-get Node look f 0))
        (if (= full 2)
          (progn (field-put! Node link f 0 0) (field-put! Node look f 0 (bit-and kind 0xfffff9ff)))
          (if (!= (field-get Node link f 0) 0)
              (set! o (+ old (- (* (field-get Node link f 0) 144) 80)))))
        (set! kind (bit-and kind 255))
        (if (and (= full 0) (!= o 0)) (set! id (load-u32 m (+ o 8)))
          (progn
            (set! next (+ next 1))
            (put! m (+ (call-leaf op m r 6 1 id) 5) kind)))
        (field-put! Node id f 0 (bit-and id 0xffffffff))
        (if (or (= kind 6) (= kind 9) (and (= kind 8) (!= full 2)))
          (set! spent (bit-or spent (call-leaf settle m r p o full))))
        (set! kind (if (or (!= full 0) (= o 0) (= kind 8) (= kind 9)) 0 (call-leaf same-state m r p o)))
        (if (= kind 0) (progn (put-u32! m list i) (set! list (+ list 4)))))
      (set! k (+ k 1)))
    (put-u32! m (+ fresh 8) (bit-and next 0xffffffff))
    (ptr-put-u32! r (offsetof Rec listed) (bit-and (- list (ptr-load-u32 r (offsetof Rec list))) 0xffffffff))
    (return (if (>= next 0xffffff00) 1 spent))))

;; Move the surviving children of the node at p that changed their relative order.
(def- move ((m (slice u8 mut)) (r (ptr u32 mut)) (p i64)) -> i64
  (let* ((o i64 (+ (ptr-load-u32 r (offsetof Rec old)) (- (* (call-leaf get m (+ p 140)) 144) 80)))
         (first i64 (call-leaf get m (+ o 16))) (on i64 (* (call-leaf get m (+ o 20)) 4))
         (cn i64 (call-leaf get m (+ p 20))) (mem i64 (ptr-load-u32 r (offsetof Rec mem)))
         (rank i64 (call-leaf alloc r (+ on (+ (* cn 24) 16))))
         (inverse i64 (+ (- (ptr-load-u32 r (offsetof Rec inverse)) (- rank 4)) (* first 4)))
         (c i64 (+ (ptr-load-u32 r (offsetof Rec fresh)) (+ (* (call-leaf get m (+ p 16)) 144) 64))) (i i64 rank)
         (row i64 (+ rank on)) (k i64 0))
    (if (= rank 0) (return -7))
    (ptr-put-u32! r (offsetof Rec mem) mem)
    (while (< i row)
      (call-leaf set m i k)
      (if (!= (call-leaf get m (+ i inverse)) 0) (set! k (+ k 1)))
      (set! i (+ i 4)))
    ;; Then rows of k words follow: the rank of each survivor, the position of its id, and the plan.
    (set! k (* k 4))
    (set! cn (+ c (* cn 144)))
    (while (< c cn)
      (let ((link i64 (call-leaf get m (+ c 140))))
        (if (!= link 0)
          (progn
            (call-leaf set m i (call-leaf get m (+ rank (* (- (- link 1) first) 4))))
            (call-leaf set m (+ i k) (+ c 8))
            (set! i (+ i 4)))))
      (set! c (+ c 144)))
    (set! c (call-leaf am_rec_s_moves m row (shr k 2)))
    (set! row (+ row k))
    (set! i (+ row k))
    (while (> c 0)
      (let ((q i64 (call-leaf op m r 13 6 (call-leaf get m (+ p 8)))))
        (put-u64! m (+ q 5) (bit-or (call-leaf get m (call-leaf get m (+ row (* (call-leaf get m i) 4))))
                                    (shl (call-leaf get m (+ i k)) 32))))
      (set! i (+ i 4))
      (set! c (- c 1)))
    (return 0)))

;; Order the listed nodes by id, with an LSD radix sort by digits of 4 or 8 bits unless they are.
(def- sort ((m (slice u8 mut)) (r (ptr u32 mut)) (top i64)) -> i64
  (let* ((fresh i64 (ptr-load-u32 r (offsetof Rec fresh))) (n i64 (ptr-load-u32 r (offsetof Rec listed)))
         (bits i64 (if (> n 256) 8 4)) (digits i64 (shl 4 bits)) (from i64 (ptr-load-u32 r (offsetof Rec list)))
         (table i64 0) (to i64 from) (shift i64 0) (last i64 0))
    (while (= 0 0)
      (if (>= to (+ from n)) (return 0))
      (let ((id i64 (call-leaf id-of m fresh (+ (load-u32 m to) 1))))
        (if (< id last) (break))
        (set! last id))
      (set! to (+ to 4)))
    (set! table (call-leaf alloc r (+ n (+ digits 8))))
    (set! to (+ table digits))
    (if (= table 0) (return -7))
    (while (!= (shr top shift) 0)
      (call-leaf clear m table digits)
      ;; Count the digits, turn the counts into places, then fill those.
      (let ((i i64 0) (fill i64 0))
        (while (= 0 0)
          (if (= i n)
            (let ((d i64 table) (sum i64 to))
              (if (!= fill 0) (break))
              (while (< d (+ table digits))
                (let ((c i64 (load-u32 m d)))
                  (put-u32! m d (bit-and sum 0xffffffff))
                  (set! sum (+ sum c)))
                (set! d (+ d 4)))
              (set! i 0)
              (set! fill 1)))
          (let* ((x i64 (load-u32 m (+ from i)))
                 (id i64 (load-u32 m (+ (+ fresh 72) (* x 144))))
                 (d i64 (+ table (bit-and (shl (shr id shift) 2) (- digits 4)))) (c i64 (load-u32 m d)))
            (if (!= fill 0) (put-u32! m c x))
            (put-u32! m d (bit-and (+ c 4) 0xffffffff)))
          (set! i (+ i 4))))
      (ptr-put-u32! r (offsetof Rec list) (bit-and to 0xffffffff))
      (set! to from)
      (set! from (ptr-load-u32 r (offsetof Rec list)))
      (set! shift (+ shift bits)))
    (return 0)))

;; Emit the property at a, which has four words, or if `step` is 8 the binding there. That has two, its event in the
;; first byte and its handler.
(def- put ((m (slice u8 mut)) (r (ptr u32 mut)) (id i64) (a i64) (step i64)) -> i64
  (slice-sub x m a 8)
  (let ((w i64 (load-u32 x 0)) (n i64 0) (q i64 0))
    (if (or (= step 8) (= (shr w 16) 0))
      (progn
        ;; The value covers the high bytes of the first word.
        (set! n (if (= step 8) 10 11))
        (set! q (call-leaf op m r n (if (= step 8) 11 8) id))
        (call-leaf set m (+ q 5) w)
        (call-leaf set m (- (+ q n) 4) (load-u32 x 4)))
      (progn
        (set! n (call-leaf get m (+ a 12)))
        (set! q (call-leaf op m r (+ n 9) 9 id))
        (call-leaf set m (+ q 5) (bit-or (bit-and w 65535) (shl n 16)))
        (if (<= (ptr-load-u32 r (offsetof Rec at)) (ptr-load-u32 r (offsetof Rec end)))
            (call-leaf copy m (+ q 9) (+ (ptr-load-u32 r (offsetof Rec fresh)) (call-leaf get m (+ a 8))) n))))
    (return 0)))

;; Emit how the properties, or bindings, of the node with the given id differ from the old ones, by one merge of two
;; sorted lists from a to `end` and from b to `last`. `own` is 1 for a text field, or 2 if its text and revision go out,
;; and only then.
(def- merge ((m (slice u8 mut)) (r (ptr u32 mut)) (id i64) (a i64) (end i64) (b i64) (last i64) (step i64)
             (own i64)) -> i64
  (while (or (< a end) (< b last))
    (let* ((u i64 (if (< a end) (bit-and (call-leaf get m a) 65535) 65536))
           (v i64 (if (< b last) (bit-and (call-leaf get m b) 65535) 65536))
           (key i64 (if (< u v) u v)) (go i64 1) (q i64 0))
      (if (= u v)
        (if (= (call-leaf get m a) (call-leaf get m b))
          (if (and (= step 16) (!= (shr (call-leaf get m a) 16) 0)) (set! go (- 1 (call-leaf same-text m r b a)))
            (if (= (call-leaf get m (+ a 4)) (call-leaf get m (+ b 4))) (set! go 0)))))
      (if (and (!= own 0) (or (= key 100) (= key 13))) (set! go (if (and (= own 2) (<= u v)) 1 0)))
      (if (!= go 0)
        (if (<= u v) (call-leaf put m r id a step)
          (progn
            (set! q (call-leaf op m r (if (= step 16) 7 10) (if (= step 16) 10 11) id))
            (call-leaf set m (+ q 3) (bit-or (shr id 16) (shl key 16)))
            (if (= step 8) (call-leaf set m (+ q 6) 0)))))
      (if (<= u v) (set! a (+ a step)))
      (if (<= v u) (set! b (+ b step)))))
  (return 0))

;; Emit the properties and then the bindings of the node at p that differ from the old one at o, or all if o is 0.
(def- props ((m (slice u8 mut)) (r (ptr u32 mut)) (p i64) (o i64)) -> i64
  (slice-sub n m p 144)
  (let* ((a i64 (+ (ptr-load-u32 r (offsetof Rec fresh)) (field-get Node extra n 0)))
         (u i64 (field-get Node counts n 0)) (id i64 (field-get Node id n 0))
         (end i64 (+ a (shl (bit-and u 65535) 4))) (last i64 (+ end (shl (shr u 16) 3)))
         (look i64 (field-get Node look n 0)))
    (if (= o 0)
      (while (< a last)
        (call-leaf put m r id a (if (< a end) 16 8))
        (set! a (+ a (if (< a end) 16 8))))
      (let* ((b i64 (+ (ptr-load-u32 r (offsetof Rec old)) (call-leaf get m (+ o 24))))
             (v i64 (call-leaf get m (+ o 28))) (mid i64 (+ b (shl (bit-and v 65535) 4))))
        (call-leaf merge m r id a end b mid 16 (if (= (bit-and look 255) 6) (+ (bit-and (shr look 8) 1) 1) 0))
        (call-leaf merge m r id end last mid (+ mid (shl (shr v 16) 3)) 8 0)))
    (return 0)))

;; Write the op at q, all 57 bytes but its tag, that shows the window of the lazy list at p, scrolled to y in generation
;; `gen`. The runtime uses this for a turn that only scrolls.
(def am_rec_s_window ((m (slice u8 mut)) (q i64) (p i64) (y i64) (gen i64)) -> i64
  ;; The words of a node that come first, five bits each: id, list, total, from, to, item_h and content.
  (let ((words i64 0xffa55a4542) (w i64 (+ q 1))
        (start i64 (* (call-leaf get m (+ p 80)) (sar (shl (call-leaf get m (+ p 72)) 32) 32))))
    (while (!= words 0)
      (call-leaf set m w (call-leaf get m (+ p (* (bit-and words 31) 4))))
      (set! w (+ w 4))
      (set! words (shr words 5)))
    (call-leaf set m w start)
    (call-leaf set m (+ q 37) (sar start 32))
    (call-leaf set m (+ q 41) y)
    (call-leaf set m (+ q 45) (sar y 32))
    (call-leaf set m (+ q 49) gen)
    (call-leaf set m (+ q 53) (call-leaf get m (+ p 96)))
    (return 0)))

;; Emit the window of a lazy list if it changed, and the offset of a list or scroll view after a jump. A full reset
;; restores every scroll view instead.
(def- scroll ((m (slice u8 mut)) (r (ptr u32 mut)) (p i64) (o i64) (full i64)) -> i64
  (slice-sub n m p 144)
  (let ((look i64 (field-get Node look n 0)) (tag i64 0) (from i64 1) (q i64 0))
    (if (!= (bit-and look 1024) 0) (set! tag 14))
    (if (!= full 0) (set! tag (if (= (bit-and look 255) 8) 15 0)))
    (if (= (bit-and look 255) 9)
      (progn
        (if (!= o 0)
          (progn
            ;; The words of a node to compare, five bits each: total, item_h, from, to, gen, jump, scroll,
            ;; content, h.
            (set! from 0x3bfedeb16ad251)
            (while (!= from 0)
              (if (!= (call-leaf get m (+ p (* (bit-and from 31) 4))) (call-leaf get m (+ o (* (bit-and from 31) 4))))
                  (break))
              (set! from (shr from 5)))))
        (if (!= from 0)
          (progn
            (set! q (call-leaf op m r 57 13 0))
            (call-leaf am_rec_s_window m q p (field-get Node scroll n 0) (field-get Node gen n 0))))))
    (if (!= tag 0)
      (progn
        (set! q (call-leaf op m r 17 tag (field-get Node id n 0)))
        (slice-sub qn m q 17)
        (put-u64! qn 5 (load-u64 n 104))
        (put-u32! qn 13 (field-get Node jump n 0))))
    (return 0)))

;; The id of node number `i` of the tree at `tree`, or 0 for number 0.
(def- id-of ((m (slice u8)) (tree i64) (i i64)) -> i64
  (return (if (= i 0) 0 (call-leaf get m (+ tree (- (* i 144) 72))))))

;; Emit the stack of screens of a tree, as one op with all its entries, which don't count as ops.
(def- stack ((m (slice u8 mut)) (r (ptr u32 mut)) (tree i64)) -> i64
  (let* ((i i64 (+ tree (call-leaf get m (+ tree 20)))) (n i64 (call-leaf get m (+ tree 16))) (end i64 (+ i (* n 16)))
         (q i64 (call-leaf op m r 2 3 0)))
    (ptr-put-u32! r (offsetof Rec ops) (bit-and (- (ptr-load-u32 r (offsetof Rec ops)) n) 0xffffffff))
    (put! m (+ q 1) (bit-and n 255))
    (while (< i end)
      ;; An entry has no tag: its id, its root, its kind, then the length of the title and the title.
      (let* ((info i64 (call-leaf get m (+ i 8))) (size i64 (shr info 16))
             (root i64 (call-leaf id-of m tree (call-leaf get m (+ i 4)))))
        (set! q (call-leaf op m r (+ size 11) 0 0))
        (call-leaf set m q (call-leaf get m i))
        (call-leaf set m (+ q 4) root)
        (call-leaf set m (+ q 7) (bit-or (bit-or (shr root 24) (shl (bit-and info 255) 8)) (shl size 16)))
        (if (<= (ptr-load-u32 r (offsetof Rec at)) (ptr-load-u32 r (offsetof Rec end)))
            (call-leaf copy m (+ q 11) (+ tree (call-leaf get m (+ i 12))) size)))
      (set! i (+ i 16)))
    (return 0)))

;; 1 if two trees show the same stack of screens: ids, roots, kinds and titles.
(def- same-stack ((m (slice u8)) (old i64) (fresh i64)) -> i64
  (let ((n i64 (call-leaf get m (+ old 16))) (a i64 (+ old (call-leaf get m (+ old 20))))
        (b i64 (+ fresh (call-leaf get m (+ fresh 20)))))
    (if (!= n (call-leaf get m (+ fresh 16))) (return 0))
    (while (!= n 0)
      (let ((u i64 (call-leaf get m (+ a 8))) (v i64 (call-leaf get m (+ b 8))))
        (if (or (!= (call-leaf get m a) (call-leaf get m b)) (!= (bit-and (bit-xor u v) 255) 0)
                (!= (call-leaf id-of m old (call-leaf get m (+ a 4)))
                    (call-leaf id-of m fresh (call-leaf get m (+ b 4))))
                (= (call-leaf same-bytes m (+ old (call-leaf get m (+ a 12))) (shr u 16)
                              (+ fresh (call-leaf get m (+ b 12))) (shr v 16)) 0))
            (return 0)))
      (set! a (+ a 16))
      (set! b (+ b 16))
      (set! n (- n 1)))
    (return 1)))

;; Emit the root and the stack of screens, each only if it changed.
(def- screens ((m (slice u8 mut)) (r (ptr u32 mut)) (old i64)) -> i64
  (let* ((fresh i64 (ptr-load-u32 r (offsetof Rec fresh)))
         (id i64 (call-leaf id-of m fresh (call-leaf get m (+ fresh 12)))) (was i64 0) (same i64 0))
    (if (!= old 0)
      (progn (set! was (call-leaf id-of m old (call-leaf get m (+ old 12))))
             (set! same (call-leaf same-stack m old fresh))))
    (if (!= id was) (call-leaf op m r 5 2 id))
    (if (= same 0) (call-leaf stack m r fresh))
    (return 0)))

;; Remove the old nodes without a new one from their parents, then destroy them, both in post-order.
(def- remove ((m (slice u8 mut)) (r (ptr u32 mut))) -> i64
  (let* ((old i64 (ptr-load-u32 r (offsetof Rec old))) (mem i64 (ptr-load-u32 r (offsetof Rec mem)))
         (order i64 (call-leaf walk m r old 1)) (end i64 (+ order (* (call-leaf get m (+ old 4)) 4))) (i i64 order)
         (tag i64 4))
    (if (< order 0) (return order))
    (ptr-put-u32! r (offsetof Rec mem) mem)
    (while (< tag 6)
      (let* ((k i64 (call-leaf get m i)) (p i64 (+ old (+ (* k 144) 64))) (up i64 0))
        (if (= (call-leaf get m (+ (ptr-load-u32 r (offsetof Rec inverse)) (+ (* k 4) 4))) 0)
          (if (= tag 5) (call-leaf op m r 5 5 (call-leaf get m (+ p 8)))
            (progn
              (set! up (call-leaf get m (+ p 12)))
              (if (!= up 0) (call-leaf set m (+ (call-leaf op m r 9 4 (call-leaf id-of m old up)) 5)
                                       (call-leaf get m (+ p 8))))))))
      (set! i (+ i 4))
      (if (>= i end) (progn (set! i order) (set! tag (+ tag 1)))))
    (return 0)))

;; For each node index from i up to `end`, emit the moves of its children and the inserts of the new ones, or of all if
;; `old` is 0.
(def- children ((m (slice u8 mut)) (r (ptr u32 mut)) (i i64) (end i64) (old i64)) -> i64
  (let ((fresh i64 (+ (ptr-load-u32 r (offsetof Rec fresh)) 64)))
    (while (< i end)
      (let* ((p i64 (+ fresh (* (load-u32 m i) 144))) (k i64 0) (last i64 0))
        (slice-sub n m p 144)
        (let* ((a i64 (+ fresh (* (field-get Node first n 0) 144))) (z i64 (+ a (* (field-get Node count n 0) 144)))
               (q i64 a))
          (if (and (!= old 0) (!= (ptr-load-u32 r (offsetof Rec moved)) 0) (!= (field-get Node link n 0) 0))
            (progn
              ;; Only plan moves if a survivor came before the last one in the old tree.
              (while (< q z)
                (let ((link i64 (load-u32 m (+ q 140))))
                  (if (!= link 0) (progn (if (< link last) (break)) (set! last link))))
                (set! q (+ q 144)))
              (if (< q z) (if (!= (call-leaf move m r p) 0) (return -7)))
              (set! q a)))
          (while (< q z)
            (slice-sub c m q 144)
            (if (or (= old 0) (= (field-get Node link c 0) 0))
              (put-u64! m (+ (call-leaf op m r 13 7 (field-get Node id n 0)) 5)
                        (bit-or (field-get Node id c 0) (shl k 32))))
            (set! k (+ k 1))
            (set! q (+ q 144)))))
      (set! i (+ i 4)))
    (return 0)))

;; Emit ops of one kind for the listed nodes: 0 properties and bindings, 1 frames, 2 scroll state.
(def- pass ((m (slice u8 mut)) (r (ptr u32 mut)) (old i64) (full i64) (kind i64)) -> i64
  (let* ((fresh i64 (ptr-load-u32 r (offsetof Rec fresh))) (i i64 (ptr-load-u32 r (offsetof Rec list)))
         (end i64 (+ i (ptr-load-u32 r (offsetof Rec listed)))))
    (while (< i end)
      (let* ((p i64 (+ fresh (+ (* (load-u32 m i) 144) 64)))
             (o i64 0))
        (slice-sub n m p 144)
        (if (and (!= old 0) (!= (field-get Node link n 0) 0))
            (set! o (+ old (- (* (field-get Node link n 0) 144) 80))))
        (cond
          ((= kind 0) (call-leaf props m r p o))
          ((= kind 1)
           (if (or (= o 0) (!= (load-u64 n 44) (load-u64 m (+ o 44)))
                   (!= (load-u64 n 52) (load-u64 m (+ o 52))))
             (let ((q i64 (call-leaf op m r 21 12 (field-get Node id n 0))))
               (slice-sub qn m q 21)
               (put-u64! qn 5 (load-u64 n 44))
               (put-u64! qn 13 (load-u64 n 52)))))
          (t
            (if (= (bit-and (field-get Node look n 0) 254) 8) (call-leaf scroll m r p o full)))))
      (set! i (+ i 4)))
    (return 0)))

;; Write the rest of the body of a patch in canonical order: root and screens, removals, moves and inserts, then by id
;; the properties, frames and scroll state. Return 0 or an error.
(def- emit ((m (slice u8 mut)) (r (ptr u32 mut)) (full i64)) -> i64
  (let* ((fresh i64 (ptr-load-u32 r (offsetof Rec fresh)))
         (old i64 (if (= full 0) (ptr-load-u32 r (offsetof Rec old)) 0)) (n i64 (call-leaf get m (+ fresh 4)))
         (i i64 (ptr-load-u32 r (offsetof Rec order))))
    (call-leaf screens m r old)
    (if (and (!= old 0) (!= (ptr-load-u32 r (offsetof Rec matched)) (call-leaf get m (+ old 4))))
      (let ((rc i64 (call-leaf remove m r)))
        (if (!= rc 0) (return rc))))
    ;; Every node but the roots is a child, and each costs one unit. The passes by id cost three for each node.
    (if (!= (call-leaf charge r
                       (- (- (* n 4) (call-leaf get m (+ fresh 16))) (if (= (call-leaf get m (+ fresh 12)) 0) 0 1))) 0)
                       (return -5))
    (if (!= i 0)
      (if (!= (call-leaf children m r i (+ i (* n 4)) old) 0) (return -7)))
    (if (!= (call-leaf sort m r (call-leaf get m (+ fresh 8))) 0) (return -7))
    (call-leaf pass m r old full 0)
    (call-leaf pass m r old full 1)
    (if (!= (ptr-load-u32 r (offsetof Rec scrolling)) 0) (call-leaf pass m r old full 2))
    (return 0)))

;; Write the header of a patch at p: "AMBP", version 1 and the flag of a full reset, its epoch, its sequence and how
;; many ops follow. The runtime uses this for a turn without a tree.
(def am_rec_s_header ((m (slice u8 mut)) (p i64) (full i64) (epoch i64) (seq i64) (ops i64)) -> i64
  (call-leaf set m p 0x50424d41)
  (call-leaf set m (+ p 4) (if (= full 0) 1 65537))
  (call-leaf set m (+ p 8) epoch)
  (call-leaf set m (+ p 12) seq)
  (call-leaf set m (+ p 16) ops)
  (return 0))

;; Number and settle the nodes and write a whole patch, apart from its header. Return 0, or 1 if an id, revision or
;; generation ran out, or an error. A patch that's too long is -8.
(def- attempt ((m (slice u8 mut)) (r (ptr u32 mut)) (full i64)) -> i64
  (ptr-put-u32! r (offsetof Rec at) (bit-and (+ (ptr-load-u32 r (offsetof Rec patch)) 20) 0xffffffff))
  (ptr-put-u32! r (offsetof Rec end)
                (bit-and (+ (ptr-load-u32 r (offsetof Rec patch)) (ptr-load-u32 r (offsetof Rec cap))) 0xffffffff))
  (ptr-put-u32! r (offsetof Rec ops) 0)
  (let ((mem i64 (ptr-load-u32 r (offsetof Rec mem))) (spent i64 (call-leaf number m r full)) (rc i64 0))
    (if (or (< spent 0) (and (= full 0) (!= spent 0))) (set! rc spent) (set! rc (call-leaf emit m r full)))
    (ptr-put-u32! r (offsetof Rec mem) mem)
    (if (!= rc 0) (return rc))
    (return (if (or (> (ptr-load-u32 r (offsetof Rec at)) (ptr-load-u32 r (offsetof Rec end)))
                    (> (ptr-load-u32 r (offsetof Rec ops)) 65536)) -8 0))))

;; Allocate the reverse links and the table, match the trees and index the staged ids and the old lists. The table holds
;; each new node at most twice, then the ids as well.
(def- link ((m (slice u8 mut)) (r (ptr u32 mut))) -> i64
  (let* ((old i64 (ptr-load-u32 r (offsetof Rec old)))
         (n i64 (call-leaf get m (+ (ptr-load-u32 r (offsetof Rec fresh)) 4)))
         (on i64 (if (= old 0) 0 (call-leaf get m (+ old 4)))) (rc i64 0)
         (inverse i64 (call-leaf alloc r (+ (* on 4) 4)))
         (slots i64 (shl 1
                         (- 64 (clz (+ (+ (* n 2) (if (> n on) n on)) (+ (ptr-load-u32 r (offsetof Rec staged)) 7))))))
         (table i64 (call-leaf alloc r (+ (* slots 4) 8))))
    (if (or (= inverse 0) (= table 0)) (return -7))
    (ptr-put-u32! r (offsetof Rec inverse) (bit-and inverse 0xffffffff))
    (ptr-put-u32! r (offsetof Rec table) (bit-and table 0xffffffff))
    (ptr-put-u32! r (offsetof Rec mask) (bit-and (- slots 1) 0xffffffff))
    (if (!= (call-leaf charge r n) 0) (return -5))
    (call-leaf clear m inverse (+ (- table inverse) (* slots 4)))
    (if (!= old 0) (call-leaf link-roots m r))
    (set! rc (call-leaf match m r n))
    (if (or (!= rc 0) (= old 0)) (return rc))
    (call-leaf index m r (ptr-load-u32 r (offsetof Rec scrolls)) (ptr-load-u32 r (offsetof Rec scrolls_end)) 32)
    (call-leaf index m r (ptr-load-u32 r (offsetof Rec views)) (ptr-load-u32 r (offsetof Rec views_end)) 16)
    (call-leaf index m r (+ (ptr-load-u32 r (offsetof Rec edits)) 4) (+ (ptr-load-u32 r (offsetof Rec edits_end)) 4) 24)
    (if (!= (ptr-load-u32 r (offsetof Rec scrolling)) 0)
        (call-leaf index m r (+ old 104) (+ old (+ (* on 144) 104)) 144))
    (return 0)))

;; Reconcile the staged tree with the committed one, if any, and write the patch between them, or a full reset if the
;; runtime asked for one, the sequence ran out or an incremental patch doesn't work out. `full` 2 instead recovers the
;; committed tree at `old`: copy it, renumber it and write its full reset. Return the length of the patch or an error.
(def am_rec_s_run ((m (slice u8 mut)) (r (ptr u32 mut))) -> i64
  (let ((full i64 (ptr-load-u32 r (offsetof Rec full))) (rc i64 1) (old i64 (ptr-load-u32 r (offsetof Rec old)))
        (sink i64 (call-leaf alloc r 64)))
    (if (= sink 0) (return -7))
    (ptr-put-u32! r (offsetof Rec sink) (bit-and sink 0xffffffff))
    (if (= full 2)
      (let ((back i64 (- (call-leaf get m (+ old 28)) (call-leaf get m (+ old 24)))))
        (call-leaf copy m (ptr-load-u32 r (offsetof Rec fresh)) old (+ (* (call-leaf get m (+ old 4)) 144) 64))
        (call-leaf copy m (+ (ptr-load-u32 r (offsetof Rec fresh)) back) (+ old back) (call-leaf get m (+ old 24)))
        (ptr-put-u32! r (offsetof Rec scrolling) 1))
      (progn
        (set! rc (call-leaf link m r))
        (if (!= rc 0) (return rc))
        ;; Fail unless a full reset of the new tree would fit, however short the patch. A bound settles that for most
        ;; trees: 40 bytes for a node's create, insert and frame, 57 more for one that scrolls, and at most 5/4 of what
        ;; the tree stores for the rest. For the others write a trial, unmetered. Under the UI profile a patch that's
        ;; too long is a shortage of memory.
        (let ((n i64 (call-leaf get m (+ (ptr-load-u32 r (offsetof Rec fresh)) 4)))
              (extra i64 (+ (call-leaf get m (+ (ptr-load-u32 r (offsetof Rec fresh)) 24)) 32))
              (work i64 (ptr-load-u32 r (offsetof Rec work))))
          (if (or (> (+ (+ (* n 40) (* (ptr-load-u32 r (offsetof Rec scrolling)) 57)) (+ extra (shr extra 2)))
                     (ptr-load-u32 r (offsetof Rec cap))) (> (+ (* n 4) (shr extra 3)) 65536))
            (progn
              (ptr-put-u32! r (offsetof Rec work) 0xffffffff)
              (set! rc (call-leaf attempt m r 1))
              (ptr-put-u32! r (offsetof Rec work) work)
              (if (!= rc 0)
                  (return (if (and (= rc -8) (!= (ptr-load-u32 r (offsetof Rec ui)) 0)
                                   (<= (ptr-load-u32 r (offsetof Rec ops)) 65536)) -7 rc))))))
        (set! rc 1)
        (if (or (= old 0) (>= (ptr-load-u32 r (offsetof Rec seq)) 0xfffffeff)) (set! full 1))))
    (if (= full 0)
      (progn
        (set! rc (call-leaf attempt m r 0))
        (if (and (< rc 0) (!= rc -8)) (return rc))
        (if (!= rc 0) (set! full 1))))
    (if (!= rc 0)
      (progn
        (if (>= (ptr-load-u32 r (offsetof Rec next_epoch)) 0xffffff00) (return -18))
        (set! rc (call-leaf attempt m r full))
        (if (!= rc 0) (return rc))))
    ;; Publish the epoch and the sequence.
    (if (!= full 0)
      (progn
        (ptr-put-u32! r (offsetof Rec epoch) (ptr-load-u32 r (offsetof Rec next_epoch)))
        (ptr-put-u32! r (offsetof Rec next_epoch) (bit-and (+ (ptr-load-u32 r (offsetof Rec next_epoch)) 1) 0xffffffff))
        (ptr-put-u32! r (offsetof Rec seq) 0)))
    (ptr-put-u32! r (offsetof Rec seq) (bit-and (+ (ptr-load-u32 r (offsetof Rec seq)) 1) 0xffffffff))
    (ptr-put-u32! r (offsetof Rec full) full)
    (call-leaf am_rec_s_header m (ptr-load-u32 r (offsetof Rec patch)) full (ptr-load-u32 r (offsetof Rec epoch))
               (ptr-load-u32 r (offsetof Rec seq)) (ptr-load-u32 r (offsetof Rec ops)))
    (return (- (ptr-load-u32 r (offsetof Rec at)) (ptr-load-u32 r (offsetof Rec patch))))))
