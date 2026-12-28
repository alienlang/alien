;;; Publication, discard, pass-2 op dispatch and array reserve bounds of lib/touch/am_ios_leaf_s.aln against the C they
;;; replaced, which is written out again here as the oracle. leaf_replay.aln compiles this after ios_uikit_cases.als.
;;; The oracle still calls the index and node lifecycle leaves, because the C did too. Each random scenario builds a live
;;; and a staged tree, copies the pair, runs the leaf on one and the oracle on the other, then compares both trees word for
;;; word and the child arrays each side would free. Child and text pointers are invented addresses that nothing reads, so a
;;; lost or double free is a plain difference.

;; A pair holds the live tree, then the staged tree 32 KiB later. Each tree keeps 32 nodes at 1024 and its id, field and
;; list indexes at 12288, 14336 and 16384. Scratch holds the generator and the scenario shape in its first words, the two
;; free lists at 1024 and 2048, the staged descriptors at 4096, an op at 8192, its meta words at 8448 and 8480, and a spare
;; tree for the oracle swap at 16384. Helpers take a byte address and a u32 word index.
(def- lw ((a i64) (w i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf pw a) (return (ptr-load-u32 p w))))
(def- sw ((a i64) (w i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf pw a) (ptr-put-u32! p w v) (return 0)))
(def- lq ((a i64) (w i64)) -> i64
  (let-mv ((p (ptr i64 mut)) (z i64)) (call-leaf pq (+ a (* 4 w))) (return (ptr-load-i64 p 0))))
(def- sq ((a i64) (w i64) (v i64)) -> i64
  (let-mv ((p (ptr i64 mut)) (z i64)) (call-leaf pq (+ a (* 4 w))) (ptr-put-i64! p 0 v) (return 0)))
(def- p32x2 ((a i64) (b i64)) -> (values (ptr u32 mut) (ptr u32 mut)) (return (values a b)))

;; Fill, copy and compare n bytes, a multiple of eight.
(def- fill8 ((a i64) (byte i64) (n i64)) -> i64
  (let* ((b2 i64 (bit-or byte (shl byte 8))) (b4 i64 (bit-or b2 (shl b2 16))) (v i64 (bit-or b4 (shl b4 32))) (i i64 0))
    (let-mv ((p (ptr i64 mut)) (z i64)) (call-leaf pq a)
      (while (< i (shr n 3)) (ptr-put-i64! p i v) (set! i (+ i 1)))))
  (return 0))
(def- copy8 ((d i64) (s i64) (n i64)) -> i64
  (let-mv ((p (ptr i64 mut)) (z i64)) (call-leaf pq d)
    (let-mv ((q (ptr i64 mut)) (y i64)) (call-leaf pq s)
      (let ((i i64 0)) (while (< i (shr n 3)) (ptr-put-i64! p i (ptr-load-i64 q i)) (set! i (+ i 1))))))
  (return 0))
(def- same8 ((a i64) (b i64) (n i64)) -> i64
  (let-mv ((p (ptr i64 mut)) (z i64)) (call-leaf pq a)
    (let-mv ((q (ptr i64 mut)) (y i64)) (call-leaf pq b)
      (let ((i i64 0))
        (while (< i (shr n 3)) (if (!= (ptr-load-i64 p i) (ptr-load-i64 q i)) (return 0)) (set! i (+ i 1))))))
  (return 1))

;; The leaves under test and the two the oracle shares, by address.
(def- leaf_publish ((live i64) (st i64) (mode i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (b (ptr u32 mut))) (call-leaf p32x2 live st)
    (return (call-leaf am_ios_s_tree_publish a b mode))))
(def- leaf_pass2 ((st i64) (op i64) (meta i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (b (ptr u32 mut))) (call-leaf p32x2 st op)
    (let-mv ((c (ptr i64 mut)) (z i64)) (call-leaf pq meta)
      (return (call-leaf am_ios_s_pass2_op a b c)))))
(def- node_life ((nodes i64) (ids i64) (a i64) (b i64) (mode i64)) -> i64
  (let-mv ((n (ptr u32 mut)) (e (ptr u32 mut))) (call-leaf p32x2 nodes ids)
    (let-mv ((src (ptr u32 mut)) (z i64)) (call-leaf pw 0)
      (return (call-leaf am_ios_s_node_life n e src a b mode)))))

;; Fields of a node, a node by slot, and the slot `i` of a list of i64 words.
(def- kind_of ((n i64)) -> i64 (return (bit-and (call-leaf lw n 4) 255)))
(def- owns_of ((n i64)) -> i64 (return (bit-and (shr (call-leaf lw n 18) 8) 255)))
(def- disown ((n i64)) -> i64 (return (call-leaf sw n 18 (bit-and (call-leaf lw n 18) 4294902015))))
(def- node_at ((tr i64) (i i64)) -> i64 (return (+ (call-leaf lq tr 2) (* i 320))))
(def- word ((s i64) (i i64)) -> i64 (return (call-leaf lq s (* 2 i))))
(def- word_set ((s i64) (i i64) (v i64)) -> i64 (return (call-leaf sq s (* 2 i) v)))

;; Next xorshift32 value below `n`.
(def- rnd ((s i64) (n i64)) -> i64
  (let* ((a i64 (call-leaf word s 0)) (b i64 (bit-and (bit-xor a (shl a 13)) 4294967295)) (c i64 (bit-xor b (shr b 17)))
         (d i64 (bit-and (bit-xor c (shl c 5)) 4294967295)))
    (call-leaf word_set s 0 d)
    (return (mod (shr d 4) n))))

;; The C index helpers: a get, or a put or erase that keeps the count in step.
(def- index ((tr i64) (w i64) (op i64) (key i64) (val i64)) -> i64
  (let-mv ((e (ptr u32 mut)) (z i64)) (call-leaf pw (call-leaf lq tr w))
    (let ((r i64 (call-leaf am_ios_s_index_op e (+ (call-leaf lw tr (+ w 2)) (shl op 32)) key val)) (n i64 (call-leaf lw tr (+ w 3))))
      (if (and (> r 0) (= op 1)) (call-leaf sw tr (+ w 3) (+ n 1)))
      (if (and (> r 0) (= op 2)) (call-leaf sw tr (+ w 3) (- n 1)))
      (return r))))

;; Record one child array the C would have freed, including a null one. The leaf frees at discard and the C freed as it
;; went, so each list stays sorted.
(def- freed ((f i64) (v i64)) -> i64
  (let ((i i64 (call-leaf word f 0)))
    (call-leaf word_set f 0 (+ i 1))
    (while (and (> i 0) (> (call-leaf word f i) v))
      (call-leaf word_set f (+ i 1) (call-leaf word f i)) (set! i (- i 1)))
    (call-leaf word_set f (+ i 1) v))
  (return 0))

;; stage_discard as the C had it, dense zeroing and all.
(def- old_discard ((tr i64) (f i64)) -> i64
  (let ((cnt i64 (call-leaf lw tr 22)) (cap i64 (call-leaf lw tr 6)) (i i64 0))
    (if (and (>= cnt (shr cap 2)) (> cnt 0)) (call-leaf fill8 (call-leaf lq tr 4) 0 (* cap 8)))
    (while (< i cnt)
      (let* ((n i64 (call-leaf node_at tr i)) (id i64 (call-leaf lw n 0)) (k i64 (call-leaf kind_of n))
             (fk i64 (call-leaf lw n 5)) (lk i64 (call-leaf lw n 26)))
        (if (< cnt (shr cap 2)) (call-leaf index tr 4 2 id 0))
        (if (!= (call-leaf owns_of n) 0) (call-leaf freed f (call-leaf lq n 22)))
        (if (and (= k 6) (= (call-leaf index tr 8 0 fk 0) id)) (call-leaf index tr 8 2 fk 0))
        (if (and (= k 9) (= (call-leaf index tr 12 0 lk 0) id)) (call-leaf index tr 12 2 lk 0)))
      (set! i (+ i 1))))
  (call-leaf sw tr 22 0) (call-leaf sw tr 7 0) (call-leaf sw tr 24 0) (call-leaf sw tr 33 0) (call-leaf sq tr 0 0)
  (return 0))

;; tree_erase for the live node in slot `i`.
(def- old_erase ((tr i64) (f i64) (i i64)) -> i64
  (let* ((n i64 (call-leaf node_at tr i)) (k i64 (call-leaf kind_of n)) (rem i64 0))
    (if (= k 6) (call-leaf index tr 8 2 (call-leaf lw n 5) 0))
    (if (= k 9) (call-leaf index tr 12 2 (call-leaf lw n 26) 0))
    (call-leaf freed f (call-leaf lq n 22))
    (set! rem (call-leaf node_life (call-leaf lq tr 2) (call-leaf lq tr 4) i
                (+ (call-leaf lw tr 22) (shl (call-leaf lw tr 6) 32)) 3))
    (if (>= rem 0) (progn (call-leaf sw tr 22 rem) (call-leaf sw tr 7 rem))))
  (return 0))

;; One staged node into the live tree: appended and indexed when it was created, copied over its old self when not.
(def- old_merge ((live i64) (n i64) (f i64)) -> i64
  (let ((k i64 (call-leaf kind_of n)) (id i64 (call-leaf lw n 0)) (d i64 0))
    (if (= k 13) (return 0))
    (if (> (call-leaf lw n 11) 0)
      (progn
        (set! d (call-leaf lw live 22))
        (call-leaf sw live 22 (+ d 1)) (call-leaf index live 4 1 id (+ d 1))
        (if (= k 6) (call-leaf index live 8 1 (call-leaf lw n 5) id))
        (if (= k 9) (call-leaf index live 12 1 (call-leaf lw n 26) id)))
      (progn
        (set! d (- (call-leaf index live 4 0 id 0) 1))
        (if (!= (call-leaf owns_of n) 0) (call-leaf freed f (call-leaf lq (call-leaf node_at live d) 22)))))
    (call-leaf copy8 (call-leaf node_at live d) n 320)
    (call-leaf node_life (call-leaf node_at live d) 0 0 0 2)
    (call-leaf disown n))
  (return 0))

;; stage_publish and the discard after it. A tree with no base swaps whole with the live one.
(def- old_publish ((s i64) (live i64) (st i64) (f i64)) -> i64
  (let ((i i64 0) (cnt i64 (call-leaf lw st 22)) (tmp i64 (+ s 16384)))
    (if (= (call-leaf lq st 0) 0)
      (let ((nc i64 (call-leaf node_life (call-leaf lq st 2) (call-leaf lq st 4) cnt (call-leaf lw st 6) 4)))
        (if (>= nc 0) (progn (call-leaf sw st 22 nc) (call-leaf sw st 7 nc)))
        (call-leaf copy8 tmp live 160) (call-leaf copy8 live st 160) (call-leaf copy8 st tmp 160))
      (progn
        (while (< i cnt)
          (let ((n i64 (call-leaf node_at st i)))
            (if (= (call-leaf kind_of n) 13)
              (let ((sl i64 (call-leaf index live 4 0 (call-leaf lw n 0) 0)))
                (if (> sl 0) (call-leaf old_erase live f (- sl 1))))))
          (set! i (+ i 1)))
        (set! i 0)
        (while (< i cnt) (call-leaf old_merge live (call-leaf node_at st i) f) (set! i (+ i 1)))
        (set! i 24)
        (while (<= i 33) (call-leaf sw live i (call-leaf lw st i)) (set! i (+ i 1)))))
    (call-leaf old_discard st f))
  (return 0))

;; The shipped wrapper: C frees whatever the stage owns, then the leaf empties it.
(def- new_discard ((st i64) (f i64)) -> i64
  (let ((i i64 0) (cnt i64 (call-leaf lw st 22)))
    (while (< i cnt)
      (let ((n i64 (call-leaf node_at st i))) (if (!= (call-leaf owns_of n) 0) (call-leaf freed f (call-leaf lq n 22))))
      (set! i (+ i 1))))
  (return (call-leaf leaf_publish 0 st 0)))

;; Point a tree at its own arrays.
(def- own_arrays ((tr i64)) -> i64
  (call-leaf sq tr 2 (+ tr 1024)) (call-leaf sq tr 4 (+ tr 12288))
  (call-leaf sq tr 8 (+ tr 14336)) (call-leaf sq tr 12 (+ tr 16384))
  (return 0))

;; An empty tree with its arrays in place and `idcap` id buckets. Nodes start as a byte pattern, so a short copy shows.
(def- fresh ((tr i64) (idcap i64)) -> i64
  (call-leaf fill8 tr 0 160) (call-leaf fill8 (+ tr 1024) 165 10240) (call-leaf fill8 (+ tr 12288) 0 6144)
  (call-leaf own_arrays tr)
  (call-leaf sw tr 6 idcap) (call-leaf sw tr 10 32) (call-leaf sw tr 14 32) (call-leaf sw tr 23 24) (call-leaf sw tr 38 4294967295)
  (return 0))

;; One node with plausible fields. Field and list keys derive from the id, so claims never collide by accident.
(def- node_fill ((s i64) (n i64) (id i64) (k i64) (created i64) (kid i64)) -> i64
  (call-leaf fill8 n (bit-and (+ (* id 31) (call-leaf rnd s 251)) 255) 320)
  (call-leaf sw n 0 id) (call-leaf sw n 1 (call-leaf rnd s 1000)) (call-leaf sw n 2 (call-leaf rnd s 9))
  (call-leaf sw n 3 (+ 4 (call-leaf rnd s 30)))
  (let* ((role i64 (+ 1 (call-leaf rnd s 4))) (high i64 (+ 1 (call-leaf rnd s 20))))
    (call-leaf sw n 4 (+ k (+ (shl role 8) (shl high 16)))))
  (call-leaf sw n 5 (+ 1000 id)) (call-leaf sw n 11 created) (call-leaf sw n 12 (call-leaf rnd s 40))
  (call-leaf sw n 13 (+ 1 (call-leaf rnd s 100000))) (call-leaf sw n 17 (call-leaf rnd s 100000))
  (let* ((a i64 (call-leaf rnd s 2)) (c i64 (call-leaf rnd s 2)) (d i64 (call-leaf rnd s 2)))
    (call-leaf sw n 18 (+ (+ a 256) (+ (shl c 16) (shl d 24)))))
  (let* ((a i64 (call-leaf rnd s 2)) (b i64 (call-leaf rnd s 2)) (c i64 (call-leaf rnd s 2)) (d i64 (call-leaf rnd s 2)))
    (call-leaf sw n 19 (+ (+ a (shl b 8)) (+ (shl c 16) (shl d 24)))))
  (call-leaf sq n 22 kid) (call-leaf sq n 24 (+ 2097152 (* id 16)))
  (call-leaf sw n 26 (+ 2000 id)) (call-leaf sw n 40 (+ 1 (call-leaf rnd s 100000))) (call-leaf sw n 41 (+ 1 (call-leaf rnd s 100000)))
  (call-leaf sw n 42 (call-leaf rnd s 1000000000)) (call-leaf sw n 43 (call-leaf rnd s 256))
  (return 0))

;; Fill node `n` with a kind weighted toward the fields and lists that claim an index entry, name it in slot `i`, and
;; claim its key. Every fourth node has no children, and the others own an invented array at `kid`.
(const-table KIND_DRAW (array i64 8) (1 4 6 9 8 12 6 9))
(def- node_new ((s i64) (n i64) (id i64) (kid i64)) -> i64
  (let* ((k i64 (at KIND_DRAW (call-leaf rnd s 8))) (created i64 (+ 1 (call-leaf rnd s 30))) (none i64 (call-leaf rnd s 4)))
    (return (call-leaf node_fill s n id k created (if (= none 0) 0 kid)))))
(def- claim ((tr i64) (n i64)) -> i64
  (if (= (call-leaf kind_of n) 6) (call-leaf index tr 8 1 (call-leaf lw n 5) (call-leaf lw n 0)))
  (if (= (call-leaf kind_of n) 9) (call-leaf index tr 12 1 (call-leaf lw n 26) (call-leaf lw n 0)))
  (return 0))

;; `n` committed nodes with ids from `base`.
(def- build_live ((s i64) (tr i64) (n i64) (base i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((id i64 (+ base (* i 37))) (none i64 (call-leaf rnd s 4)) (k i64 (at KIND_DRAW (call-leaf rnd s 8)))
             (created i64 (+ 1 (call-leaf rnd s 30))) (d i64 (call-leaf node_at tr i)))
        (call-leaf node_fill s d id k created (if (= none 0) 0 (+ 1048576 (* id 64))))
        (call-leaf index tr 4 1 id (+ i 1)) (call-leaf claim tr d))
      (set! i (+ i 1))))
  (call-leaf sw tr 22 n)
  (return 0))

;; Roots, modal stack and the step words, left distinct so a swap or a copy has to carry all of them.
(def- dress ((s i64) (tr i64) (tag i64)) -> i64
  (call-leaf sw tr 24 (call-leaf rnd s 100000)) (call-leaf sw tr 25 (call-leaf rnd s 100000)) (call-leaf sw tr 26 (call-leaf rnd s 100000))
  (call-leaf sw tr 32 (call-leaf rnd s 100000)) (call-leaf sw tr 33 (call-leaf rnd s 9)) (call-leaf sw tr 34 (call-leaf rnd s 6))
  (call-leaf sw tr 35 (call-leaf rnd s 40)) (call-leaf sw tr 36 (+ 40 (call-leaf rnd s 40))) (call-leaf sw tr 37 (call-leaf rnd s 40))
  (call-leaf sw tr 39 tag)
  (return 0))

;; Stale entries no node claims. A dense discard has to clear them with the rest, and a sparse one has to keep them.
(def- stale ((s i64) (tr i64)) -> i64
  (let ((n i64 (call-leaf rnd s 3)) (i i64 0))
    (while (< i n)
      (call-leaf index tr 4 1 (+ (+ 900000 (* i 7919)) (call-leaf rnd s 100)) 1) (set! i (+ i 1))))
  (return 0))

;; Descriptors say what to stage (1 tombstone, 2 existing, 3 new) and which live node or new ordinal it means. Decide each
;; live node's fate, then queue `extra` new ones. Returns how many descriptors there are.
(def- decide ((s i64) (n i64) (extra i64)) -> i64
  (let ((i i64 0)
        (total i64 0)
        (type i64 0)
        (r i64 0))
    (while (< i (+ n extra))
      (set! type 3)
      (if (< i n)
        (progn
          (set! r (call-leaf rnd s 10))
          (set! type
            (cond
              ((< r 3) 0)
              ((< r 5) 1)
              (t 2)))))
      (if (> type 0)
        (progn
          (call-leaf word_set (+ s (+ 4096 (* total 32))) 0 type)
          (call-leaf word_set (+ s (+ 4096 (* total 32))) 1 (if (< i n) i (- i n)))
          (set! total (+ total 1))))
      (set! i (+ i 1)))
    (return total)))

;; Stage an existing node, which may own a private child array or still borrow the live one.
(def- stage_old ((s i64) (st i64) (n i64) (slot i64)) -> i64
  (call-leaf sw n 11 0) (call-leaf sw n 1 (call-leaf rnd s 1000)) (call-leaf sw n 7 (call-leaf rnd s 100000)) (call-leaf sw n 12 (call-leaf rnd s 40))
  (let* ((a i64 (call-leaf rnd s 2)) (b i64 (call-leaf rnd s 2)) (c i64 (call-leaf rnd s 2)))
    (call-leaf sw n 19 (+ a (+ (shl b 8) (shl c 16)))))
  (if (= (call-leaf rnd s 2) 0) (call-leaf disown n)
    (call-leaf sq n 22 (+ (+ 3000000 (* slot 64)) (call-leaf word s 5))))
  (call-leaf index st 4 1 (call-leaf lw n 0) (+ slot 1))
  ;; A claim the staged node does not hold, so discard cannot just drop the key it carries.
  (if (= (call-leaf rnd s 3) 0)
    (progn
      (if (= (call-leaf kind_of n) 6) (call-leaf index st 8 1 (call-leaf lw n 5) 999999))
      (if (= (call-leaf kind_of n) 9) (call-leaf index st 12 1 (call-leaf lw n 26) 999999))))
  (return 0))

;; A tombstone keeps its keys but loses its children.
(def- bury ((n i64)) -> i64
  (call-leaf sw n 4 (+ (bit-and (call-leaf lw n 4) 4294967040) 13)) (call-leaf sq n 22 0) (call-leaf disown n)
  (return 0))

;; Stage descriptor `d` into slot `slot`, the way pass 1 leaves it. A new node claims its field or list in the stage.
(def- stage_one ((s i64) (live i64) (st i64) (d i64) (slot i64)) -> i64
  (let ((type i64 (call-leaf word d 0)) (ref i64 (call-leaf word d 1)) (n i64 (call-leaf node_at st slot)))
    (if (= type 3)
      (let ((id i64 (+ (+ 500000 (* ref 53)) (call-leaf word s 5))))
        (call-leaf node_new s n id (+ (+ 4000000 (* slot 64)) (call-leaf word s 5)))
        (if (= (call-leaf rnd s 3) 0) (call-leaf disown n))
        (call-leaf index st 4 1 id (+ slot 1)) (call-leaf claim st n))
      (progn
        (call-leaf copy8 n (call-leaf node_at live ref) 320)
        (if (= type 2) (call-leaf stage_old s st n slot)
          (progn (call-leaf bury n) (call-leaf index st 4 1 (call-leaf lw n 0) (+ slot 1)))))))
  (return 0))

;; Mirror the live arrays into the stage, as tree_sync does before an overlay call.
(def- sync ((live i64) (st i64)) -> i64
  (call-leaf copy8 (+ st 64) (+ live 16) 16) (call-leaf sq st 20 (call-leaf lq live 2))
  (return 0))

;; A live tree and an overlay stage over it, sized so publication has the room C reserves for it. Descriptors are staged
;; rotated and sometimes reversed, so tombstones and new nodes land in any order.
(const-table ID_CAPS (array i64 3) (32 64 128))
(def- scenario_overlay ((s i64) (live i64)) -> i64
  (let* ((st i64 (+ live 32768)) (n i64 (call-leaf rnd s 13)) (base i64 (+ 1 (call-leaf rnd s 10000))) (extra i64 (call-leaf rnd s 6)) (total i64 0))
    (call-leaf word_set s 5 (call-leaf rnd s 1000))
    (call-leaf fresh live 64) (call-leaf fresh st (at ID_CAPS (call-leaf rnd s 3)))
    (call-leaf build_live s live n base) (call-leaf dress s live 111)
    (set! total (call-leaf decide s n extra))
    (call-leaf sq st 0 live)
    (if (> total 0)
      (let* ((off i64 (call-leaf rnd s total)) (rev i64 (call-leaf rnd s 2)) (k i64 0))
        (while (< k total)
          (let ((j i64 (mod (+ off k) total)))
            (call-leaf stage_one s live st (+ s (+ 4096 (* 32 (if (= rev 0) (- (- total 1) j) j)))) k))
          (set! k (+ k 1)))))
    (call-leaf sw st 22 total) (call-leaf stale s st) (call-leaf dress s st 222) (call-leaf sync live st))
  (return 0))

;; A stage with no base, tombstones included, over whatever the live tree held.
(def- scenario_fresh ((s i64) (live i64)) -> i64
  (let* ((st i64 (+ live 32768)) (n i64 (call-leaf rnd s 13)) (cnt i64 (call-leaf rnd s 15)) (i i64 0))
    (call-leaf word_set s 5 (call-leaf rnd s 1000))
    (call-leaf fresh live (at ID_CAPS (call-leaf rnd s 3))) (call-leaf fresh st (at ID_CAPS (call-leaf rnd s 3)))
    (call-leaf build_live s live n (+ 1 (call-leaf rnd s 10000))) (call-leaf stale s live) (call-leaf dress s live 111)
    (while (< i cnt)
      (let ((id i64 (+ (+ 700000 (* i 41)) (call-leaf word s 5))) (d i64 (call-leaf node_at st i)))
        (call-leaf node_new s d id (+ (+ 5000000 (* i 64)) (call-leaf word s 5)))
        (call-leaf index st 4 1 id (+ i 1)) (call-leaf claim st d)
        (if (< (call-leaf rnd s 10) 3) (call-leaf bury d)))
      (set! i (+ i 1)))
    (call-leaf sw st 22 cnt) (call-leaf dress s st 222))
  (return 0))

;; 1 when tree `a` of pair `pa` equals tree `b` of pair `pb`: every scalar, where each pointer points within its pair, the
;; indexes, and the nodes when `nodes` is set.
(const-table TREE_WORDS (array i64 26) (6 7 10 11 14 15 18 19 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39))
(const-table TREE_PTRS (array i64 7) (0 2 4 8 12 16 20))
(def- same_tree ((pa i64) (pb i64) (off i64) (nodes i64)) -> i64
  (let ((a i64 (+ pa off)) (b i64 (+ pb off)) (i i64 0))
    (while (< i 26)
      (if (!= (call-leaf lw a (at TREE_WORDS i)) (call-leaf lw b (at TREE_WORDS i))) (return 0))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i 7)
      (let ((x i64 (call-leaf lq a (at TREE_PTRS i))) (y i64 (call-leaf lq b (at TREE_PTRS i))))
        (if (!= (if (= x 0) -1 (- x pa)) (if (= y 0) -1 (- y pb))) (return 0)))
      (set! i (+ i 1)))
    (if (and (= nodes 1) (= (call-leaf same8 (+ a 1024) (+ b 1024) 10240) 0)) (return 0))
    (return (call-leaf same8 (+ a 12288) (+ b 12288) 6144))))

;; Copy the scenario at `pa`, run both sides, and require the same trees (check `state`) and freed arrays (check `frees`).
;; Mode 0 discards the stage, and mode 1 publishes it first.
(def- one_tree ((s i64) (pa i64) (mode i64) (state i64) (frees i64)) -> i64
  (let* ((pb i64 (+ pa 65536)) (sa i64 (+ pa 32768)) (sb i64 (+ pb 32768)) (fa i64 (+ s 1024)) (fb i64 (+ s 2048))
         (based i64 (if (= (call-leaf lq sa 0) 0) 0 1)))
    (call-leaf copy8 pb pa 65536) (call-leaf own_arrays pb) (call-leaf own_arrays sb)
    (if (= based 1) (progn (call-leaf sq sb 0 pb) (call-leaf sync pb sb)))
    (call-leaf word_set fa 0 0) (call-leaf word_set fb 0 0)
    (if (= mode 1)
      (progn
        (if (!= (call-leaf leaf_publish pa sa 1) 0) (return state))
        (call-leaf old_publish s pb sb fb))
      (call-leaf old_discard sb fb))
    (call-leaf new_discard sa fa)
    (if (= (call-leaf same8 fa fb (* 8 (+ 1 (call-leaf word fb 0)))) 0) (return frees))
    ;; A published overlay leaves its retired arrays parked in the dead stage slots, where the C left the arrays it had
    ;; already freed. The free list above is what pins those slots, and nothing reads them again.
    (if (= (call-leaf same_tree pa pb 0 1) 0) (return state))
    (if (= (call-leaf same_tree pa pb 32768 (if (and (= mode 1) (= based 1)) 0 1)) 0) (return state)))
  (return 0))

;; The overlay lookup: a staged tombstone hides its live node, so there is no falling back to it.
(def- find_node ((live i64) (st i64) (id i64)) -> i64
  (let ((sl i64 (call-leaf index st 4 0 id 0)))
    (if (> sl 0)
      (let ((n i64 (call-leaf node_at st (- sl 1)))) (return (if (= (call-leaf kind_of n) 13) 0 n))))
    (set! sl (call-leaf index live 4 0 id 0))
    (return (if (> sl 0) (call-leaf node_at live (- sl 1)) 0))))

;; The switch the C ran before it called a callback, written as the leaf's three answers and its bind words.
(def- old_pass2 ((live i64) (st i64) (op i64) (i i64) (want i64)) -> i64
  (let ((k i64 (bit-and (call-leaf lw op 0) 255)) (next i64 (bit-and (+ i 1) 4294967295)) (a i64 (call-leaf lw op 2)))
    (call-leaf word_set want 1 0) (call-leaf word_set want 2 0) (call-leaf word_set want 3 0)
    (if (or (= k 3) (= k 13) (= k 14) (= k 15)) (return 1))
    (if (and (or (= k 8) (= k 9)) (> a 0))
      (let ((n i64 (call-leaf node_at st (- a 1))))
        (return (if (and (= (call-leaf kind_of n) 6) (> next (call-leaf lw n 11))) 1 0))))
    (if (and (= k 11) (= a 6))
      (let ((n i64 (call-leaf find_node live st (call-leaf lw op 1))))
        (if (and (!= n 0) (>= next (call-leaf lw n 11)))
          (progn
            (call-leaf word_set want 1 (call-leaf lq n 42))
            (if (= (call-leaf kind_of n) 9)
              (progn (call-leaf word_set want 2 (call-leaf lw n 40)) (call-leaf word_set want 3 (call-leaf lw n 41)))
              (call-leaf word_set want 3 (call-leaf lw n 13)))))))
    (return (if (and (>= k 1) (<= k 12)) 0 -1))))

;; One op over the current scenario: any opcode, a property slot in range, and an index that often sits on a create
;; boundary or wraps past the end of the patch.
(const-table BIND_EVENTS (array i64 5) (6 6 2 18 4294967295))
(def- one_op ((s i64) (live i64)) -> i64
  (let* ((st i64 (+ live 32768))
         (op i64 (+ s 8192))
         (meta i64 (+ s 8448))
         (want i64 (+ s 8480))
         (k i64 (call-leaf rnd s 19))
         (cnt i64 (call-leaf lw st 22))
         (staged i64 0)
         (id i64 0)
         (i i64 0))
    (call-leaf fill8 op 0 136)
    (call-leaf sw op 0 k)
    (if (> cnt 0) (set! staged (if (< (call-leaf rnd s 3) 2) 1 0)))
    (cond
      ((= staged 1)
       (set! id (call-leaf lw (call-leaf node_at st (call-leaf rnd s cnt)) 0)))
      ((> (call-leaf lw live 22) 0)
       (set! id (call-leaf lw (call-leaf node_at live (call-leaf rnd s (call-leaf lw live 22))) 0)))
      (t (set! id (+ 800000 (call-leaf rnd s 1000)))))
    (call-leaf sw op 1 id)
    (cond
      ((or (= k 8) (= k 9)) (call-leaf sw op 2 (call-leaf rnd s (+ cnt 1))))
      ((= k 11) (call-leaf sw op 2 (at BIND_EVENTS (call-leaf rnd s 5))))
      (t (call-leaf sw op 2 (call-leaf rnd s 100000))))
    (call-leaf sw op 3 (call-leaf rnd s 100000))
    (call-leaf sw op 5 (call-leaf rnd s 120))
    (if (= (call-leaf rnd s 12) 0) (set! i 4294967295)
      (progn
        (set! staged 0)
        (if (> cnt 0) (set! staged (if (< (call-leaf rnd s 2) 1) 1 0)))
        (if (= staged 1) (set! i (call-leaf lw (call-leaf node_at st (call-leaf rnd s cnt)) 11)) (set! i (call-leaf rnd s 40)))))
    (call-leaf word_set meta 0 i)
    (call-leaf word_set meta 1 77)
    (call-leaf word_set meta 2 78)
    (call-leaf word_set meta 3 79)
    (call-leaf word_set want 0 i)
    (let* ((got i64 (call-leaf leaf_pass2 st op meta)) (exp i64 (call-leaf old_pass2 live st op i want)))
      (if (or (!= got exp) (= (call-leaf same8 meta want 32) 0)) (return (if (= k 11) 184 183)))))
  (return 0))

;; Both reserve plans of one request, against the arithmetic index_reserve and children_write used to do. The need often
;; sits on a boundary of the capacity.
(const-table CAP_DRAW (array i64 11) (0 1 2 3 4 16 32 1024 65536 2147483648 4294967295))
(const-table NEED_DRAW (array i64 8) (0 1 65535 65536 65537 2147483647 2147483648 4294967295))
(def- one_reserve ((s i64)) -> i64
  (let* ((cap i64 (at CAP_DRAW (call-leaf rnd s 11)))
         (need i64 0)
         (owns i64 0)
         (exp i64 0)
         (n i64 0)
         (c i64 0))
    (cond
      ((= (call-leaf rnd s 4) 0)
       (set! need (+ (- (shr cap 1) 1) (call-leaf rnd s 3))))
      ((= (call-leaf rnd s 4) 0)
       (set! need (+ (- cap 1) (call-leaf rnd s 3))))
      ((= (call-leaf rnd s 6) 0)
       (set! need (at NEED_DRAW (call-leaf rnd s 8))))
      (t (set! need (call-leaf rnd s 200000))))
    (set! owns (call-leaf rnd s 2))
    (set! c (call-leaf am_ios_s_grow_cap cap (* need 2) 16 2147483648 8))
    (set! exp (if (> c 0) (+ c 4294967296) -1))
    (if (<= need (shr cap 1)) (set! exp 0))
    (if (or (< need 0) (> need 2147483647)) (set! exp -1))
    (if (!= (call-leaf am_ios_s_reserve_plan cap need 0) exp) (return 181))
    (set! n (bit-and need 4294967295))
    (set! c (call-leaf am_ios_s_grow_cap cap n 4 65536 4))
    (set! exp (if (> c 0) (+ c 4294967296) -1))
    (if (<= n cap) (set! exp (if (= owns 1) 0 (+ cap 4294967296))))
    (if (!= (call-leaf am_ios_s_reserve_plan cap (+ n (shl owns 32)) 1) exp) (return 182)))
  (return 0))

;; Refusals the C could not reach but a leaf still has to survive, then the exact edges of both reserve modes: rows of
;; (capacity need mode result).
(const-table RESERVE_EDGES (array i64 68)
  (16 8 2 -1  -1 8 0 -1  4294967296 8 0 -1  16 -1 0 -1
   16 8 0 0  16 9 0 4294967328  0 0 0 0  0 1 0 4294967312  0 1073741824 0 6442450944  0 1073741825 0 -1
   0 0 1 4294967296  0 4294967296 1 0  4 4 1 4294967300  4 4294967300 1 0  4 4294967301 1 4294967304
   0 65536 1 4295032832  0 65537 1 -1))
(def- publish_edges ((s i64) (live i64)) -> i64
  (let ((st i64 (+ live 32768))
        (op i64 (+ s 8192))
        (meta i64 (+ s 8448))
        (i i64 0))
    (call-leaf scenario_overlay s live)
    (call-leaf fill8 op 0 136)
    (call-leaf word_set meta 0 0)
    (if (or (!= (call-leaf leaf_publish 0 0 0) -1) (!= (call-leaf leaf_publish 0 st 1) -1)
            (!= (call-leaf leaf_publish live st 2) -1) (!= (call-leaf leaf_publish live st -1) -1)
            (!= (call-leaf leaf_pass2 0 op meta) -1) (!= (call-leaf leaf_pass2 live 0 meta) -1)
            (!= (call-leaf leaf_pass2 live op 0) -1)) (return 189))
    (while (< i 68)
      (if (!= (call-leaf am_ios_s_reserve_plan (at RESERVE_EDGES i) (at RESERVE_EDGES (+ i 1)) (at RESERVE_EDGES (+ i 2)))
              (at RESERVE_EDGES (+ i 3)))
        (return
          (cond
            ((< i 16) 189)
            ((< i 40) 181)
            (t 182))))
      (set! i (+ i 4)))
    ;; A property slot past the stage was an out-of-bounds read in C. The leaf refuses it instead.
    (call-leaf sw op 0 8)
    (call-leaf sw op 2 (+ (call-leaf lw st 22) 1))
    (if (!= (call-leaf leaf_pass2 st op meta) -1) (return 183)))
  (return 0))

;; 4,000 reserve requests, 5,000 ops over 500 overlays, then 1,500 discards, 2,500 overlay and 1,000 whole-tree
;; publications. Checks 181..188 are the reserve modes, properties, binds, discards, overlay frees, overlay and whole trees.
(def- t_publish ((m i64)) -> i64
  (let ((s i64 (+ m 131072))
        (i i64 0)
        (k i64 0)
        (r i64 0))
    (call-leaf fill8 m 0 163840)
    (call-leaf word_set s 0 305419896)
    (set! r (call-leaf publish_edges s m))
    (while (and (= r 0) (< i 4000)) (set! r (call-leaf one_reserve s)) (set! i (+ i 1)))
    (set! i 0)
    (while (and (= r 0) (< i 500))
      (call-leaf scenario_overlay s m)
      (set! k 0)
      (while (and (= r 0) (< k 10)) (set! r (call-leaf one_op s m)) (set! k (+ k 1)))
      (set! i (+ i 1)))
    (set! i 0)
    (while (and (= r 0) (< i 5000))
      (if (< i 4000) (call-leaf scenario_overlay s m) (call-leaf scenario_fresh s m))
      (set! r
        (call-leaf one_tree
          s
          m
          (if (< i 1500) 0 1)
          (cond
            ((< i 1500) 185)
            ((< i 4000) 187)
            (t 188))
          (cond
            ((< i 1500) 185)
            ((< i 4000) 186)
            (t 188))))
      (set! i (+ i 1)))
    (return r)))
