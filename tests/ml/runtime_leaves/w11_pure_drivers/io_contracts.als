;;; tests/ml/runtime_leaves/w11_pure_drivers/io_contracts.als -- Part 5 of the I/O step driver: leaf-level contracts with no
;;; driver (quantize windows, destinations, writer admission, eviction), hostile inputs, and random inputs for all leaves.

;; Leaves of ext/ml/kernels/rt_cuda_mods/rt_st_bulkio_leaves.aln. Each address is followed by its length in bytes.
(extern-leaf stio_quant ((tp i64) (tn i64) (h i64) (hn i64) (s i64) (sn i64) (q i64) (qn i64)) -> i64)
(extern-leaf stio_window ((tp i64) (tn i64) (h i64) (hn i64) (s i64) (sn i64) (q i64) (qn i64)) -> i64)
(extern-leaf stio_quant_plan ((tp i64) (tn i64) (s i64) (sn i64) (d i64) (dn i64) (x i64) (xn i64) (q i64) (qn i64)) -> i64)
(extern-leaf stio_load ((s i64) (sn i64) (tp i64) (tn i64) (q i64) (qn i64)) -> i64)
(extern-leaf stio_evict ((u i64) (un i64) (at i64)) -> i64)
(extern-leaf stio_tail ((n i64) (cap i64)) -> i64)
(extern-leaf stio_poison ((rc i64) (sent i64) (joined i64)) -> i64)
(extern-leaf stio_writer ((n i64) (nn i64) (e i64) (en i64) (p i64) (pn i64) (k i64) (kn i64) (g i64) (gn i64)) -> i64)
(extern-leaf stio_dma ((d i64) (dn i64) (m i64) (mn i64)) -> i64)
(extern-leaf stio_copy ((e i64) (en i64) (p i64) (pn i64) (s i64) (sn i64) (f i64) (fn i64) (h i64) (hn i64) (d i64) (dn i64)
                        (b i64) (bn i64) (m i64) (mn i64)) -> i64)
(extern-leaf stio_pipe ((e i64) (en i64) (p i64) (pn i64) (m i64) (mn i64)) -> i64)
(extern-leaf stio_fd ((m i64) (mn i64)) -> i64)
(extern-leaf stio_feed ((m i64) (mn i64)) -> i64)
(extern-leaf stio_part ((e i64) (en i64) (s i64) (sn i64) (m i64) (mn i64)) -> i64)
(extern-leaf stio_save ((e i64) (en i64) (s i64) (sn i64) (m i64) (mn i64)) -> i64)
(extern-leaf bio_as_build_dma_lists ((e i64) (en i64) (d i64) (dn i64) (frame i64) (up i64)) -> i64)

;; Inputs shared by the contracts: two tensors, two shards, two quantizer sources and a block of 40 words.
(struct-layout Cx (ts u64) (sh u64) (src u64) (r u64))

;; Read a word of a context record.
(def- cget ((c i64) (o i64)) -> i64 (return (call-leaf ld (+ c o))))

;; Size of two records of a C type.
(def- two ((k i64)) -> i64 (return (* 2 (call-leaf csize k))))
;; Size of the slot table. 32768 is RT_MAX_SLOTS.
(def- slots_size () -> i64 (return (* 32768 (call-leaf csize (offsetof C RtSlot)))))

;; Zeroed block of n words.
(def- words ((n i64)) -> i64 (return (call-leaf zalloc (shl n 3))))
;; Zero a step block of 40 words.
(def- clear40 ((r i64)) -> i64 (return (call-leaf c_memset r 0 320)))

;; Fill tensor record t with all other members zero.
(def- set_tensor ((tp i64) (dtype i64) (rank i64) (rows i64) (cols i64) (numel i64) (begin i64) (end i64)) -> i64
  (call-leaf c_memset tp 0 (call-leaf csize (offsetof C RtStTensor)))
  (call-leaf fset tp (offsetof C RtStTensor.dtype) dtype)
  (call-leaf fset tp (offsetof C RtStTensor.rank) rank)
  (call-leaf setw (call-leaf fat tp (offsetof C RtStTensor.shape)) 0 rows)
  (call-leaf setw (call-leaf fat tp (offsetof C RtStTensor.shape)) 1 cols)
  (call-leaf fset tp (offsetof C RtStTensor.numel) numel)
  (call-leaf fset tp (offsetof C RtStTensor.begin) begin)
  (return (call-leaf fset tp (offsetof C RtStTensor.end) end)))

;; Fill quantizer source s: tensor idx, rows [r0, r0 + nr) and columns [c0, c0 + nc).
(def- set_src ((s i64) (idx i64) (r0 i64) (nr i64) (c0 i64) (nc i64)) -> i64
  (call-leaf fset s (offsetof C RtStQuantSrc.idx) idx)
  (call-leaf fset s (offsetof C RtStQuantSrc.r0) r0)
  (call-leaf fset s (offsetof C RtStQuantSrc.nr) nr)
  (call-leaf fset s (offsetof C RtStQuantSrc.c0) c0)
  (return (call-leaf fset s (offsetof C RtStQuantSrc.nc) nc)))

;; One step of the quantizer program over both sources, or over the first `n` bytes of them.
(def- quant_step ((c i64) (n i64)) -> i64
  (return (call-leaf stio_quant (call-leaf cget c (offsetof Cx ts)) (call-leaf two (offsetof C RtStTensor))
                     (call-leaf cget c (offsetof Cx sh)) (call-leaf two (offsetof C RtStShard))
                     (call-leaf cget c (offsetof Cx src)) n (call-leaf cget c (offsetof Cx r)) 320)))

;; Steps of the clean quantizer program as {op, q[1], detail}: upload 5 rows, quantize them, upload 3 rows of the other
;; tensor from another shard at half the width, quantize them behind the first 5 with dtype code 1, then pack.
(const-table quant-steps (array u64 15)
  (1 1612 1280  3 320 0x500000000  2 5100 3  3 192 0x300050001  4 777 0))

;; The program visits both windows in order, and in pieces of two rows when the staging holds no more.
(def- quant_programs ((c i64)) -> i64
  (let ((r i64 (call-leaf cget c (offsetof Cx r)))
        (n i64 (call-leaf two (offsetof C RtStQuantSrc)))
        (k i64 0)
        (rows i64 0)
        (op i64 0))
    (call-leaf setw r 13 64)
    (call-leaf setw r 14 32)
    (call-leaf setw r 22 2)
    (call-leaf setw r 26 777)
    (set! op (call-leaf quant_step c n))
    (while (> op 0)
      (let ((detail i64 (if (< op 3) (call-leaf w r 2)
                          (if (= op 3) (bit-or (bit-or (shl (call-leaf w r 12) 32) (shl (call-leaf w r 15) 16)) (call-leaf w r 9)) 0))))
        (if (>= k 5) (call-leaf fail (bytes "quantizer: too many steps")))
        (if (not
              (and (= op (table-ref quant-steps (* k 3)))
                (= (call-leaf w r 1) (table-ref quant-steps (+ (* k 3) 1)))
                (= detail (table-ref quant-steps (+ (* k 3) 2)))))
          (call-leaf fail (bytes "quantizer: wrong step"))))
      (set! k (+ k 1))
      (set! op (call-leaf quant_step c n)))
    (if (not
          (and (= op 0)
            (= k 5)
            (= (call-leaf w r 4) 64)
            (= (call-leaf w r 5) 64)))
      (call-leaf fail (bytes "quantizer: wrong end state")))
    (call-leaf clear40 r)
    (call-leaf setw r 13 64)
    (call-leaf setw r 14 32)
    (call-leaf setw r 22 1)
    (call-leaf setw r 23 2)
    (set! k 0)
    (set! op (call-leaf quant_step c n))
    (while (> op 0)
      (if (= op 3)
        (progn
          (if (!= (call-leaf w r 15) rows) (call-leaf fail (bytes "quantizer: a piece starts at the wrong row")))
          (set! rows (+ rows (call-leaf int (call-leaf w r 12))))))
      (set! k (+ k 1))
      (set! op (call-leaf quant_step c n)))
    (if (not (and (= op 0) (= k 6) (= rows 5)))
      (call-leaf fail (bytes "quantizer: wrong number of pieces or rows")))
    (return 0)))

;; Window of the first source, which must be refused.
(def- refuse_window ((c i64) (what (slice u8))) -> i64
  (if (!= (call-leaf stio_window (call-leaf cget c (offsetof Cx ts)) (call-leaf two (offsetof C RtStTensor))
                                 (call-leaf cget c (offsetof Cx sh))
                     (call-leaf two (offsetof C RtStShard)) (call-leaf cget c (offsetof Cx src)) (call-leaf csize (offsetof C RtStQuantSrc))
                     (call-leaf cget c (offsetof Cx r)) 48) -1)
    (call-leaf fail what))
  (return 0))
;; Windows that must be refused: a row size that wraps, columns past the row, and a tensor index past the table.
(def- window_contracts ((c i64)) -> i64
  (let ((shape i64 (call-leaf fat (call-leaf cget c (offsetof Cx ts)) (offsetof C RtStTensor.shape)))
        (src i64 (call-leaf cget c (offsetof Cx src))))
    (call-leaf setw shape 1 0x4000000000000040)
    (call-leaf clear40 (call-leaf cget c (offsetof Cx r)))
    (call-leaf refuse_window c (bytes "window: row bytes overflow"))
    (call-leaf setw shape 1 64)
    (call-leaf fset src (offsetof C RtStQuantSrc.c0) 60)
    (call-leaf fset src (offsetof C RtStQuantSrc.nc) 5)
    (call-leaf refuse_window c (bytes "window: columns past the row end"))
    (call-leaf fset src (offsetof C RtStQuantSrc.idx) 2)
    (return (call-leaf refuse_window c (bytes "window: tensor index past the end")))))

;; Resolve a load of the first tensor. The words are {slice, handle, epoch, data offset, element or row, rows, column, columns}.
(def- load ((c i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64)) -> i64
  (let ((r i64 (call-leaf cget c (offsetof Cx r))))
    (call-leaf setw r 0 a0)
    (call-leaf setw r 1 a1)
    (call-leaf setw r 2 a2)
    (call-leaf setw r 3 a3)
    (call-leaf setw r 4 a4)
    (call-leaf setw r 5 a5)
    (call-leaf setw r 6 a6)
    (call-leaf setw r 7 a7)
    (return (call-leaf stio_load (call-leaf slot_at 0) (call-leaf slots_size) (call-leaf cget c (offsetof Cx ts))
                       (call-leaf csize (offsetof C RtStTensor)) r 72))))

;; Whole-tensor loads, slices, and each refusal: bad offset or window -3, stale handle -7, overflow -8, read-only -1,
;; optimizer state -7 and dtype -2. A load stamps the slot with the epoch, or with 1 for epoch 0, once the handle is valid.
(def- load_contracts ((c i64)) -> i64
  (let ((r i64 (call-leaf cget c (offsetof Cx r)))
        (s i64 (call-leaf set_slot 1 0 600 2400 1 0 0x9000)))
    (call-leaf fset (call-leaf cget c (offsetof Cx ts)) (offsetof C RtStTensor.numel) 512)
    (if (not
          (and (= (call-leaf load c 0 32769 0 1000 10 0 0 0) 0)
            (= (call-leaf w r 0) 1)
            (= (call-leaf w r 1) (+ 0x9000 40))
            (= (call-leaf w r 2) 1100)
            (= (call-leaf w r 3) 2048)
            (= (call-leaf w r 5) 1)
            (= (call-leaf w r 8) 512)
            (= (call-leaf fget s (offsetof C RtSlot.last_use_epoch)) 1)))
      (call-leaf fail (bytes "load: wrong plan for a whole tensor")))
    (if (not (and (= (call-leaf load c 0 32769 7 1000 89 0 0 0) -3) (= (call-leaf fget s (offsetof C RtSlot.last_use_epoch)) 7)))
      (call-leaf fail (bytes "load: accepted an offset past the slot, or didn't stamp it")))
    (if (!= (call-leaf load c 0 65537 7 1000 0 0 0 0) -7) (call-leaf fail (bytes "load: accepted a stale handle")))
    (if (!= (call-leaf load c 0 32769 7 -6 0 0 0 0) -8) (call-leaf fail (bytes "load: accepted a file offset that wraps")))
    (if (!= (call-leaf load c 0 32769 7 1000 0x7fffffffffffffff 0 0 0) -8)
      (call-leaf fail (bytes "load: accepted an element offset that wraps")))
    (if (not
          (and (= (call-leaf load c 1 32769 7 1000 2 3 5 20) 0)
            (= (call-leaf w r 1) 0x9000)
            (= (call-leaf w r 2) (+ 1100 512))
            (= (call-leaf w r 3) 3)
            (= (call-leaf w r 4) 256)
            (= (call-leaf w r 5) 20)
            (= (call-leaf w r 6) 80)
            (= (call-leaf w r 7) 0)))
      (call-leaf fail (bytes "load: wrong plan for a slice")))
    (if (!= (call-leaf load c 1 32769 7 1000 2 9 5 20) -3) (call-leaf fail (bytes "load: accepted a slice with rows past the tensor")))
    (call-leaf fset s (offsetof C RtSlot.is_readonly) 1)
    (if (!= (call-leaf load c 0 32769 7 1000 0 0 0 0) -1) (call-leaf fail (bytes "load: accepted a read-only slot")))
    (call-leaf fset s (offsetof C RtSlot.is_readonly) 0)
    (call-leaf fset s (offsetof C RtSlot.is_optim_state) 1)
    (if (!= (call-leaf load c 0 32769 7 1000 0 0 0 0) -7) (call-leaf fail (bytes "load: accepted an optimizer state slot")))
    (call-leaf fset s (offsetof C RtSlot.dtype) 2)
    (call-leaf fset s (offsetof C RtSlot.is_optim_state) 0)
    (if (!= (call-leaf load c 0 32769 7 1000 0 0 0 0) -2) (call-leaf fail (bytes "load: accepted an integer slot for float data")))
    (return 0)))

;; The least recently used of nine registered upload buffers is evicted, but not the caller's own (at its byte offset).
(def- evict_contracts () -> i64
  (let* ((size i64 (call-leaf csize (offsetof C RtBulkUlBuf))) (n i64 (* 32 size)) (u i64 (call-leaf zalloc n)) (i i64 0))
    (while (< i 9)
      (let ((e i64 (+ u (* i size))))
        (call-leaf fset e (offsetof C RtBulkUlBuf.arena.registered) 1)
        (call-leaf fset e (offsetof C RtBulkUlBuf.lru_tick) (- 20 i))
        (call-leaf fset e (offsetof C RtBulkUlBuf.active) 1))
      (set! i (+ i 1)))
    (if (not (and (= (call-leaf stio_evict u n 0) 8) (= (call-leaf stio_evict u n (* 8 size)) 7)))
      (call-leaf fail (bytes "evict: not the least recently used other buffer")))
    (call-leaf fset (+ u (* 4 size)) (offsetof C RtBulkUlBuf.active) 0)
    (if (!= (call-leaf stio_evict u n 0) -1) (call-leaf fail (bytes "evict: evicted below the limit of eight")))
    (return (call-leaf c_free u))))

;; Where a bulk frame starts in the SHM request ring, and when a failed copy poisons the session.
(def- tail_and_poison_contracts () -> i64
  (if (not
        (and (= (call-leaf stio_tail 262144 262280) 128)
          (= (call-leaf stio_tail 262144 262279) -1)
          (= (call-leaf stio_tail 262145 1048576) -1)
          (= (call-leaf stio_tail -1 1048576) -1)))
    (call-leaf fail (bytes "tail: wrong frame position or limit")))
  (if (not (and (= (call-leaf stio_poison 1 0 1) 0) (= (call-leaf stio_poison 801 0 1) 0)))
    (call-leaf fail (bytes "poison: a joined rejection poisoned the session")))
  (if (or (= (call-leaf stio_poison 999 0 1) 0)
        (= (call-leaf stio_poison 1 1 1) 0)
        (= (call-leaf stio_poison 1 0 0) 0)
        (= (call-leaf stio_poison 0 0 1) 0))
    (call-leaf fail (bytes "poison: a fatal, torn or unjoined copy left the session live")))
  (return 0))

;; Admit a tensor named "ab" to a writer whose entries are the n records at e. g is the state of five words.
(def- admit ((g i64) (e i64) (n i64)) -> i64
  (let ((name i64 (call-leaf alloc 2)) (r i64 0))
    (call-leaf put_text name (bytes "ab"))
    (set! r (call-leaf stio_writer 0 0 e n 0 0 name 2 g 40))
    (call-leaf c_free name)
    (return r)))

;; Capacities double from their minimum, and the header limit of 100 MiB counts the entry about to be added.
(def- writer_contracts () -> i64
  (let ((g i64 (call-leaf words 5)))
    (if (not
          (and (= (call-leaf admit g 0 0) 0)
            (= (call-leaf w g 0) 1024)
            (= (call-leaf w g 1) 128)
            (= (call-leaf w g 2) 64)
            (= (call-leaf w g 3) 52)
            (= (call-leaf w g 4) 3)))
      (call-leaf fail (bytes "writer: wrong plan for the first tensor")))
    (call-leaf setw g 3 (- 104857600 52))
    (if (!= (call-leaf admit g 0 0) 0) (call-leaf fail (bytes "writer: refused a header at the limit")))
    (call-leaf setw g 3 (- 104857600 51))
    (if (!= (call-leaf admit g 0 0) -3) (call-leaf fail (bytes "writer: accepted a header past the limit")))
    (return (call-leaf c_free g))))

;; ---- Hostile inputs: every leaf returns an error for a state that no step produces, and never traps ----

;; Quantizer states with a huge source count, or that resume past the last source or without rows or a group size.
(def- hostile_quant ((c i64)) -> i64
  (let ((q i64 (call-leaf cget c (offsetof Cx r))) (one i64 (call-leaf csize (offsetof C RtStQuantSrc))))
    (call-leaf clear40 q)
    (call-leaf setw q 22 -1)
    (if (!= (call-leaf quant_step c 0) -1) (call-leaf fail (bytes "quantizer: accepted a source count that wraps")))
    (call-leaf clear40 q)
    (call-leaf setw q 6 3)
    (call-leaf setw q 22 1)
    (call-leaf setw q 24 5)
    (if (!= (call-leaf quant_step c one) -1) (call-leaf fail (bytes "quantizer: accepted a resume past the last source")))
    (call-leaf clear40 q)
    (call-leaf setw q 6 3)
    (if (!= (call-leaf quant_step c 0) -1) (call-leaf fail (bytes "quantizer: accepted a resume without sources")))
    (call-leaf clear40 q)
    (call-leaf setw q 6 1)
    (call-leaf setw q 12 4)
    (call-leaf setw q 13 64)
    (call-leaf setw q 22 1)
    (if (!= (call-leaf quant_step c one) -1) (call-leaf fail (bytes "quantizer: accepted group size 0")))
    (return 0)))

;; The planner refuses slice mode without a source and a source array of odd length.
(def- hostile_plan ((c i64)) -> i64
  (let ((q i64 (call-leaf cget c (offsetof Cx r))) (ts i64 (call-leaf cget c (offsetof Cx ts)))
        (tn i64 (call-leaf two (offsetof C RtStTensor)))
        (z i64 (call-leaf zalloc 64)) (sd i64 (call-leaf words 15)) (scr i64 (call-leaf words 403)))
    (call-leaf clear40 q)
    (call-leaf setw q 27 1)
    (if (!= (call-leaf stio_quant_plan ts tn z 0 sd 120 scr 3224 q 320) -9)
      (call-leaf fail (bytes "planner: accepted a slice without a source")))
    (if (!= (call-leaf stio_quant_plan ts tn z 7 sd 120 scr 3224 q 320) -9) (call-leaf fail (bytes "planner: accepted 7 bytes of sources")))
    (call-leaf c_free z)
    (call-leaf c_free sd)
    (return (call-leaf c_free scr))))

;; States that the copy program never stores.
(const-table bad-states (array u64 6) (5 6 8 9 10 11))
;; Ring slot offsets that it never stores.
(const-table bad-slots (array u64 6) (0 48 97 480 1000 0xffffffffffffffff))

;; Run one step of a copy of 16 bytes at offset 40 into a frame of `fn` bytes, which must end with "invalid batch".
(def- refuse_copy ((e i64) (fb i64) (fn i64) (dl i64) (pblk i64) (m i64)) -> i64
  (if (not (and (= (call-leaf stio_copy e (call-leaf csize (offsetof C RtBulkEntry)) (call-leaf stage)
                              (call-leaf csize (offsetof C RtBulkStage)) (call-leaf slot_at 0) (call-leaf slots_size) fb fn fb 64 dl
                              (call-leaf csize (offsetof C RtBulkDmaLists)) pblk 4112 m 320) 0)
                (= (call-leaf w m 34) 9)))
    (call-leaf fail (bytes "copy: accepted a forged state, ring slot or frame")))
  (return 0))

;; Oversized DMA lists, forged copy states, and a frame shorter than its entry.
(def- hostile_copy () -> i64
  (let ((dn i64 (call-leaf csize (offsetof C RtBulkDmaLists))) (dl i64 (call-leaf zalloc (call-leaf csize (offsetof C RtBulkDmaLists))))
        (m i64 (call-leaf words 40)) (e i64 (call-leaf zalloc (call-leaf csize (offsetof C RtBulkEntry)))) (pblk i64 (call-leaf words 514))
        (fb i64 (call-leaf zalloc 64)) (i i64 0))
    (call-leaf fset dl (offsetof C RtBulkDmaLists.count) 1000)
    (call-leaf setw m 7 6)
    (call-leaf setw m 20 300)
    (if (not (and (= (call-leaf stio_dma dl dn m 320) 0) (= (call-leaf w m 8) 1)))
      (call-leaf fail (bytes "DMA: accepted 1,000 list entries")))
    (call-leaf fset e (offsetof C RtBulkEntry.bytes) 16)
    (call-leaf fset e (offsetof C RtBulkEntry.off) 40)
    (while (< i 36)
      (call-leaf clear40 m)
      (call-leaf setw m 6 (table-ref bad-states (udiv i 6)))
      (call-leaf setw m 21 16)
      (call-leaf setw m 36 (table-ref bad-slots (urem i 6)))
      (call-leaf refuse_copy e fb 64 dl pblk m)
      (set! i (+ i 1)))
    (call-leaf clear40 m)
    (call-leaf setw m 21 16)
    (call-leaf refuse_copy e fb 4 dl pblk m)
    (call-leaf c_free dl)
    (call-leaf c_free m)
    (call-leaf c_free e)
    (call-leaf c_free pblk)
    (return (call-leaf c_free fb))))

;; A save with a slot table of one slot, and one that resumes with a staging buffer of size 0.
(def- hostile_save () -> i64
  (let ((n i64 (call-leaf csize (offsetof C RtStWriterRec))) (rec i64 (call-leaf zalloc (call-leaf csize (offsetof C RtStWriterRec))))
        (one i64 (call-leaf csize (offsetof C RtSlot))) (short_table i64 (call-leaf zalloc (call-leaf csize (offsetof C RtSlot))))
        (m i64 (call-leaf words 40)))
    (call-leaf fset rec (offsetof C RtStWriterRec.handle) 32769)
    (if (!= (call-leaf stio_save rec n short_table one m 320) 0) (call-leaf fail (bytes "save: accepted a slot table of one slot")))
    (call-leaf clear40 m)
    (call-leaf setw m 26 0x1000)
    (if (not (and (= (call-leaf stio_save rec n (call-leaf slot_at 0) (call-leaf slots_size) m 320) 0) (= (call-leaf w m 34) 2)))
      (call-leaf fail (bytes "save: accepted a staging buffer of size 0")))
    (call-leaf c_free rec)
    (call-leaf c_free short_table)
    (return (call-leaf c_free m))))

;; Set a writer state to {0, 0, entries, header bytes, name bytes}.
(def- set_writer ((g i64) (entries i64) (header i64) (names i64)) -> i64
  (call-leaf c_memset g 0 40)
  (call-leaf setw g 2 entries)
  (call-leaf setw g 3 header)
  (return (call-leaf setw g 4 names)))

;; Header and name totals that wrap or pass their limit, and the last entry counts before and at the limit of 65,536.
(def- hostile_writer () -> i64
  (let ((g i64 (call-leaf words 5)) (size i64 (call-leaf csize (offsetof C RtStWriterRec))) (es i64 0))
    (call-leaf set_writer g 0 -11 0)
    (if (!= (call-leaf admit g 0 0) -3) (call-leaf fail (bytes "writer: accepted a header size that wraps")))
    (call-leaf setw g 3 104857601)
    (if (!= (call-leaf admit g 0 0) -3) (call-leaf fail (bytes "writer: accepted a header past 100 MiB")))
    (call-leaf setw g 3 0)
    (call-leaf setw g 4 -3)
    (if (!= (call-leaf admit g 0 0) -4) (call-leaf fail (bytes "writer: accepted a name total that wraps")))
    (call-leaf setw g 4 1073741825)
    (if (!= (call-leaf admit g 0 0) -4) (call-leaf fail (bytes "writer: accepted names past 1 GiB")))
    (set! es (call-leaf zalloc (* 65536 size)))
    (call-leaf set_writer g 40000 0 0)
    (if (not (and (= (call-leaf admit g es (* 40000 size)) 0) (= (call-leaf w g 2) 65536)))
      (call-leaf fail (bytes "writer: wrong capacity for 40,001 entries")))
    (call-leaf set_writer g 0 0 0)
    (if (not (and (= (call-leaf admit g es (* 65535 size)) 0) (= (call-leaf w g 2) 65536)))
      (call-leaf fail (bytes "writer: refused entry 65,536")))
    (call-leaf set_writer g 0 0 0)
    (if (!= (call-leaf admit g es (* 65536 size)) -2) (call-leaf fail (bytes "writer: accepted entry 65,537")))
    (call-leaf c_free es)
    (return (call-leaf c_free g))))

;; ---- Random inputs ----

;; Buffers a, b, d and e of 16,500 bytes and the step block c of 6,200, the generator state x and the digest h.
(struct-layout Fz (a u64) (b u64) (d u64) (e u64) (c u64) (x u64) (h u64))
;; Lengths that the random calls pass: negative, too short, exact and long.
(const-table fuzz-sizes (array i64 11) (-1 0 7 56 88 112 320 528 4112 6168 14336))

;; Fold a value into a digest.
(def- fold ((h i64) (v i64)) -> i64
  (let ((x i64 (* (bit-xor h v) 1099511628211)))
    (return (bit-xor x (shr x 29)))))
;; Fold the n words at p into a digest.
(def- fold_words ((h i64) (p i64) (n i64)) -> i64
  (let ((i i64 0))
    (let-mv ((b (ptr u64 mut)) (z i64)) (call-leaf as_u64p p)
      (while (< i n)
        (set! h (call-leaf fold h (ptr-load-u64 b i)))
        (set! i (+ i 1))))
    (return h)))

;; Refill the first 6,200 bytes of every buffer with random words of random magnitude, about a quarter of them 0 in a.
(def- fuzz_fill ((z i64)) -> i64
  (let ((x i64 (call-leaf cget z (offsetof Fz x))) (i i64 0) (a i64 (call-leaf cget z (offsetof Fz a)))
        (b i64 (call-leaf cget z (offsetof Fz b)))
        (d i64 (call-leaf cget z (offsetof Fz d))) (e i64 (call-leaf cget z (offsetof Fz e))) (c i64 (call-leaf cget z (offsetof Fz c))))
    (while (< i 775)
      (set! x (bit-xor x (shl x 13)))
      (set! x (bit-xor x (shr x 7)))
      (set! x (bit-xor x (shl x 17)))
      (call-leaf setw a i (if (= (bit-and x 3) 0) 0 (shr x (bit-and x 63))))
      (call-leaf setw b i (shr x (bit-and (shr x 8) 63)))
      (call-leaf setw d i (shr x (bit-and (shr x 16) 63)))
      (call-leaf setw e i (shr x (bit-and (shr x 24) 63)))
      (call-leaf setw c i x)
      (set! i (+ i 1)))
    (call-leaf sto (+ z (offsetof Fz x)) x)
    (return x)))

;; Give the step block a result of 0 on three iterations of four, a state and sub-state in range, and on one iteration
;; each the ring flag, a small source count and a valid slice flag.
(def- fuzz_shape ((c i64) (x i64) (it i64)) -> i64
  (let ((k i64 (bit-and it 3)))
    (if (!= k 0) (call-leaf setw c 5 0))
    (call-leaf setw c 6 (urem (shr x 24) 30))
    (call-leaf setw c 7 (urem (shr x 30) 12))
    (if (= k 1) (call-leaf setw c 21 (bit-or (bit-and x 255) 16)))
    (if (= k 2) (call-leaf setw c 22 (urem (shr x 36) 70)))
    (if (= k 3) (call-leaf setw c 27 (bit-and (shr x 40) 1)))
    (return 0)))

;; Random size: entry (x >> s) mod n of the size table.
(def- fuzz_size ((x i64) (s i64) (n i64)) -> i64 (return (table-ref fuzz-sizes (urem (shr x s) n))))

;; Call every leaf once. The slot table is the live one on three iterations of four, else random bytes. Folds every
;; result, then every byte that a leaf may have written.
(def- fuzz_calls ((z i64) (x i64) (it i64)) -> i64
  (let ((a i64 (call-leaf cget z (offsetof Fz a))) (b i64 (call-leaf cget z (offsetof Fz b))) (d i64 (call-leaf cget z (offsetof Fz d)))
        (e i64 (call-leaf cget z (offsetof Fz e))) (c i64 (call-leaf cget z (offsetof Fz c))) (h i64 (call-leaf cget z (offsetof Fz h)))
        (l1 i64 (call-leaf fuzz_size x 0 11)) (l2 i64 (call-leaf fuzz_size x 8 11)) (l4 i64 (call-leaf fuzz_size x 20 11))
        (l5 i64 (call-leaf fuzz_size x 28 11)) (l3 i64 (if (= (bit-and it 1) 1) 320 (call-leaf fuzz_size x 16 9)))
        (s i64 (if (= (bit-and it 3) 0) (call-leaf cget z (offsetof Fz d)) (call-leaf slot_at 0))) (sn i64 0))
    (set! sn (if (= (bit-and it 3) 0) l4 (call-leaf slots_size)))
    (set! h (call-leaf fold h (call-leaf stio_evict a l1 x)))
    (set! h (call-leaf fold h (call-leaf stio_tail x (shr x 16))))
    (set! h (call-leaf fold h (call-leaf stio_poison x (shr x 8) (shr x 16))))
    (set! h (call-leaf fold h (call-leaf stio_dma a l1 c l3)))
    (set! h (call-leaf fold h (call-leaf stio_copy a l1 b l2 s sn d l4 e l5 a l1 b l2 c l3)))
    (set! h (call-leaf fold h (call-leaf stio_pipe a l1 b l2 c l3)))
    (set! h (call-leaf fold h (call-leaf stio_fd c l3)))
    (set! h (call-leaf fold h (call-leaf stio_feed c l3)))
    (set! h (call-leaf fold h (call-leaf stio_part a l1 s sn c l3)))
    (set! h (call-leaf fold h (call-leaf stio_save a l1 s sn c l3)))
    (set! h (call-leaf fold h (call-leaf stio_window a l1 b l2 d l4 c l3)))
    (set! h (call-leaf fold h (call-leaf stio_quant a l1 b l2 d l4 c l3)))
    (set! h (call-leaf fold h (call-leaf stio_quant_plan a l1 d l4 b l2 e l5 c l3)))
    (set! h (call-leaf fold h (call-leaf stio_load s sn a l1 c l3)))
    (set! h (call-leaf fold h (call-leaf stio_writer a l1 b l2 d l4 e l5 c l3)))
    (set! h (call-leaf fold_words h a 1792))
    (set! h (call-leaf fold_words h b 1792))
    (set! h (call-leaf fold_words h e 1792))
    (set! h (call-leaf fold_words h c 514))
    (return (call-leaf sto (+ z (offsetof Fz h)) h))))

;; Hostile lengths and registers across all 15 stio_* leaves, 4,000 times. Returns the digest of everything they returned
;; or wrote, the live slot table included.
(def- fuzz_leaves () -> i64
  (let ((z i64 (call-leaf zalloc (sizeof Fz))) (it i64 0) (o i64 0) (h i64 0))
    (while (< o (offsetof Fz c))
      (call-leaf sto (+ z o) (call-leaf zalloc 16500))
      (set! o (+ o 8)))
    (call-leaf sto (+ z (offsetof Fz c)) (call-leaf zalloc 6200))
    (call-leaf sto (+ z (offsetof Fz x)) 88172645463325252)
    (call-leaf sto (+ z (offsetof Fz h)) 1469598103934665603)
    (while (< it 4000)
      (let ((x i64 (call-leaf fuzz_fill z)))
        (call-leaf fuzz_shape (call-leaf cget z (offsetof Fz c)) x it)
        (call-leaf fuzz_calls z x it))
      (set! it (+ it 1)))
    (set! h (call-leaf fold_words (call-leaf cget z (offsetof Fz h)) (call-leaf slot_at 0) (shr (call-leaf slots_size) 3)))
    (while (> o 0)
      (call-leaf c_free (call-leaf ld (+ z o)))
      (set! o (- o 8)))
    (call-leaf c_free (call-leaf ld z))
    (call-leaf c_free z)
    (return h)))

;; Every leaf-level check.
(def- leaf_contracts () -> i64
  (let ((c i64 (call-leaf zalloc (sizeof Cx))) (tn i64 (call-leaf two (offsetof C RtStTensor)))
        (sn i64 (call-leaf two (offsetof C RtStShard)))
        (ts i64 0) (sh i64 0) (src i64 0))
    (call-leaf reset 0 0)
    (set! ts (call-leaf zalloc tn))
    (set! sh (call-leaf zalloc sn))
    (set! src (call-leaf zalloc (call-leaf two (offsetof C RtStQuantSrc))))
    (call-leaf sto (+ c (offsetof Cx ts)) ts)
    (call-leaf sto (+ c (offsetof Cx sh)) sh)
    (call-leaf sto (+ c (offsetof Cx src)) src)
    (call-leaf sto (+ c (offsetof Cx r)) (call-leaf words 40))
    (call-leaf set_tensor ts 11 2 8 64 0 100 2148)
    (call-leaf set_tensor (+ ts (shr tn 1)) 8 2 8 64 0 100 2148)
    (call-leaf fset (+ ts (shr tn 1)) (offsetof C RtStTensor.shard) 1)
    (call-leaf fset sh (offsetof C RtStShard.data_off) 1000)
    (call-leaf fset (+ sh (shr sn 1)) (offsetof C RtStShard.data_off) 5000)
    (call-leaf set_src src 0 2 5 0 64)
    (call-leaf set_src (+ src (call-leaf csize (offsetof C RtStQuantSrc))) 1 0 3 32 32)
    (call-leaf quant_programs c)
    (call-leaf window_contracts c)
    (call-leaf load_contracts c)
    (call-leaf evict_contracts)
    (call-leaf tail_and_poison_contracts)
    (call-leaf writer_contracts)
    (call-leaf hostile_quant c)
    (call-leaf hostile_plan c)
    (call-leaf hostile_copy)
    (call-leaf hostile_save)
    (call-leaf hostile_writer)
    (call-leaf c_free ts)
    (call-leaf c_free sh)
    (call-leaf c_free src)
    (call-leaf c_free (call-leaf cget c (offsetof Cx r)))
    (call-leaf c_free c)
    (call-leaf digest (bytes "random leaf inputs") 0 (call-leaf fuzz_leaves))
    (return (call-leaf done 0))))
