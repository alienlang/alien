;;; tests/ml/runtime_leaves/w11_pure_drivers/io_quant.als -- Part 6 of the I/O step driver: the W4 quantizer plan, the
;;; kernel parameters of a quantized load, and slices loaded into a slot.

;; Arguments of the planner: tensors, sources, slot descriptors, scratch and program block. tn and sn are sizes in bytes.
(struct-layout Qp (ts u64) (tn u64) (src u64) (sn u64) (sd u64) (scr u64) (q u64))

;; Plan the load in p with dn bytes of slot descriptors.
(def- plan ((p i64) (dn i64)) -> i64
  (return (call-leaf stio_quant_plan (call-leaf cget p (offsetof Qp ts)) (call-leaf cget p (offsetof Qp tn))
                                     (call-leaf cget p (offsetof Qp src))
                     (call-leaf cget p (offsetof Qp sn)) (call-leaf cget p (offsetof Qp sd)) dn (call-leaf cget p (offsetof Qp scr)) 3224
                     (call-leaf cget p (offsetof Qp q)) 296)))

;; A plan with n zeroed tensors and sources and nd slot descriptors.
(def- new_plan ((n i64) (nd i64)) -> i64
  (let ((p i64 (call-leaf zalloc (sizeof Qp))) (tn i64 (* n (call-leaf csize (offsetof C RtStTensor))))
        (sn i64 (* n (call-leaf csize (offsetof C RtStQuantSrc)))))
    (call-leaf sto (+ p (offsetof Qp ts)) (call-leaf zalloc tn))
    (call-leaf sto (+ p (offsetof Qp tn)) tn)
    (call-leaf sto (+ p (offsetof Qp src)) (call-leaf zalloc sn))
    (call-leaf sto (+ p (offsetof Qp sn)) sn)
    (call-leaf sto (+ p (offsetof Qp sd)) (call-leaf words (* nd 5)))
    (call-leaf sto (+ p (offsetof Qp scr)) (call-leaf words 403))
    (call-leaf sto (+ p (offsetof Qp q)) (call-leaf words 37))
    (return p)))
;; Free a plan.
(def- free_plan ((p i64)) -> i64
  (call-leaf c_free (call-leaf cget p (offsetof Qp ts)))
  (call-leaf c_free (call-leaf cget p (offsetof Qp src)))
  (call-leaf c_free (call-leaf cget p (offsetof Qp sd)))
  (call-leaf c_free (call-leaf cget p (offsetof Qp scr)))
  (call-leaf c_free (call-leaf cget p (offsetof Qp q)))
  (return (call-leaf c_free p)))

;; Slot descriptor i: {id, device address, bytes, elements, flags | dtype}. Flag 256 is "on the device", 512 "read-only".
(def- set_desc ((sd i64) (i i64) (id i64) (dev i64) (size i64) (numel i64) (flags i64)) -> i64
  (let ((d i64 (+ sd (* i 40))))
    (call-leaf setw d 0 id)
    (call-leaf setw d 1 dev)
    (call-leaf setw d 2 size)
    (call-leaf setw d 3 numel)
    (return (call-leaf setw d 4 flags))))

;; The plan must return rc.
(def- expect_plan ((p i64) (dn i64) (rc i64) (what (slice u8))) -> i64
  (if (!= (call-leaf plan p dn) rc) (call-leaf fail what))
  (return 0))

;; A refused descriptor leaves the sizes that the error message reports: 256 words and 24 scales.
(def- expect_sizes ((p i64)) -> i64
  (let ((q i64 (call-leaf cget p (offsetof Qp q))))
    (if (not (and (= (call-leaf w q 0) 256) (= (call-leaf w q 1) 24))) (call-leaf fail (bytes "plan: wrong expected sizes in a refusal")))
    (return 0)))

;; A full load of two tensors into packed weights and scales: sizes, group geometry, and every refusal from -1 to -9.
(def- plan_full () -> i64
  (let* ((p i64 (call-leaf new_plan 2 3))
         (ts i64 (call-leaf cget p (offsetof Qp ts)))
         (src i64 (call-leaf cget p (offsetof Qp src)))
         (sd i64 (call-leaf cget p (offsetof Qp sd)))
         (q i64 (call-leaf cget p (offsetof Qp q)))
         (src1 i64 (+ src (call-leaf csize (offsetof C RtStQuantSrc)))))
    (call-leaf set_tensor ts 11 2 4 64 256 0 1024)
    (call-leaf set_tensor (+ ts (call-leaf csize (offsetof C RtStTensor))) 8 2 8 64 512 1024 2048)
    (call-leaf set_src src 0 0 4 0 64)
    (call-leaf set_src src1 1 0 8 0 64)
    (call-leaf set_desc sd 0 100 0x10000 1024 256 259)
    (call-leaf set_desc sd 1 200 0x20000 96 24 256)
    (call-leaf setw q 14 32)
    (call-leaf setw q 22 2)
    (call-leaf expect_plan p 120 0 (bytes "plan: refused a full load"))
    (if (not
          (and (= (call-leaf w q 0) 1024)
            (= (call-leaf w q 1) 384)
            (= (call-leaf w q 13) 64)
            (= (call-leaf w q 19) 12)
            (= (call-leaf w q 20) 64)
            (= (call-leaf w q 21) 128)
            (= (call-leaf w q 26) 256)))
      (call-leaf fail (bytes "plan: wrong sizes or group geometry")))
    (call-leaf set_desc sd 2 300 0x30000 384 96 259)
    (call-leaf expect_plan p 120 0 (bytes "plan: refused an explicit codes slot"))
    (if (!= (call-leaf w q 1) 0) (call-leaf fail (bytes "plan: allocates codes although a slot holds them")))
    (call-leaf setw q 14 16)
    (call-leaf expect_plan p 120 -1 (bytes "plan: accepted group size 16"))
    (call-leaf setw q 14 32)
    (call-leaf setw q 22 0)
    (call-leaf expect_plan p 120 -2 (bytes "plan: accepted a load without tensors"))
    (call-leaf setw q 22 2)
    (call-leaf fset ts (offsetof C RtStTensor.rank) 1)
    (call-leaf expect_plan p 120 -3 (bytes "plan: accepted a 1-D tensor"))
    (call-leaf fset ts (offsetof C RtStTensor.rank) 2)
    (call-leaf fset src1 (offsetof C RtStQuantSrc.nc) 128)
    (call-leaf expect_plan p 120 -4 (bytes "plan: accepted tensors with different K"))
    (call-leaf set_src src1 1 0 0x80000000 0 64)
    (call-leaf expect_plan p 120 -5 (bytes "plan: accepted 2^31 rows"))
    (call-leaf set_src src1 1 0 8 0 48)
    (call-leaf fset src (offsetof C RtStQuantSrc.nc) 48)
    (call-leaf expect_plan p 120 -6 (bytes "plan: accepted a K that isn't a multiple of the group size"))
    (call-leaf set_src src1 1 0 8 0 64)
    (call-leaf fset src (offsetof C RtStQuantSrc.nc) 64)
    (call-leaf setw sd 4 (bit-or 259 512))
    (call-leaf expect_plan p 120 -7 (bytes "plan: accepted a read-only packed slot"))
    (call-leaf expect_sizes p)
    (call-leaf setw sd 4 259)
    (call-leaf setw sd 3 999)
    (call-leaf expect_plan p 120 -8 (bytes "plan: accepted a packed slot of the wrong size"))
    (call-leaf expect_sizes p)
    (call-leaf setw sd 3 256)
    (call-leaf expect_plan p 80 -9 (bytes "plan: accepted two slot descriptors for a full load"))
    (return (call-leaf free_plan p))))

;; Arm the program block of p for a slice with groups of 32.
(def- arm_slice ((p i64)) -> i64
  (let ((q i64 (call-leaf cget p (offsetof Qp q))))
    (call-leaf c_memset q 0 296)
    (call-leaf setw q 14 32)
    (call-leaf setw q 22 1)
    (return (call-leaf setw q 27 1))))

;; Codes and scales of a slice: at most 32,768 rows and 16 MiB of staging at a time, and every refusal from -1 to -5.
(def- plan_slice () -> i64
  (let* ((p i64 (call-leaf new_plan 1 2))
         (ts i64 (call-leaf cget p (offsetof Qp ts)))
         (src i64 (call-leaf cget p (offsetof Qp src)))
         (sd i64 (call-leaf cget p (offsetof Qp sd)))
         (q i64 (call-leaf cget p (offsetof Qp q))))
    (call-leaf set_tensor ts 11 2 100000 128 12800000 0 0)
    (call-leaf set_src src 0 0 100000 0 128)
    (call-leaf set_desc sd 0 100 0x10000 6400000 1600000 259)
    (call-leaf set_desc sd 1 200 0x800000 1600000 400000 256)
    (call-leaf arm_slice p)
    (call-leaf expect_plan p 80 0 (bytes "slice plan: refused a large slice"))
    (if (not
          (and (= (call-leaf w q 23) 32768)
            (= (call-leaf w q 0) 16777216)
            (= (call-leaf w q 1) 0)
            (= (call-leaf w q 13) 128)))
      (call-leaf fail (bytes "slice plan: wrong piece or staging size")))
    (call-leaf set_src src 0 5 10 32 64)
    (call-leaf setw sd 3 80)
    (call-leaf setw sd 8 20)
    (call-leaf arm_slice p)
    (call-leaf expect_plan p 80 0 (bytes "slice plan: refused a small slice"))
    (if (not
          (and (= (call-leaf w q 23) 10)
            (= (call-leaf w q 0) 2560)
            (= (call-leaf w q 1) 0)
            (= (call-leaf w q 13) 64)))
      (call-leaf fail (bytes "slice plan: wrong size for a small slice")))
    (call-leaf setw q 14 16)
    (call-leaf expect_plan p 80 -1 (bytes "slice plan: accepted group size 16"))
    (call-leaf setw q 14 32)
    (call-leaf fset ts (offsetof C RtStTensor.rank) 3)
    (call-leaf expect_plan p 80 -2 (bytes "slice plan: accepted a 3-D tensor"))
    (call-leaf fset ts (offsetof C RtStTensor.rank) 2)
    (call-leaf fset src (offsetof C RtStQuantSrc.nc) 48)
    (call-leaf expect_plan p 80 -3 (bytes "slice plan: accepted a width that isn't a multiple of the group size"))
    (call-leaf fset src (offsetof C RtStQuantSrc.nc) 64)
    (call-leaf setw sd 4 (bit-or 259 512))
    (call-leaf expect_plan p 80 -4 (bytes "slice plan: accepted a read-only codes slot"))
    (call-leaf setw sd 4 259)
    (call-leaf setw sd 8 999)
    (call-leaf expect_plan p 80 -5 (bytes "slice plan: accepted a scales slot of the wrong size"))
    (return (call-leaf free_plan p))))

;; ---- Loads through the runtime ----

;; A SafeTensors file of 4,096 bytes with the tensors a and b, its session state, error buffers and four device buffers.
(struct-layout Fx (st u64) (file u64) (ts u64) (sh u64) (pool u64) (by u64) (names u64) (ec u64) (eb u64) (ref u64) (tmp u64) (map u64)
  (packed u64) (scales u64) (codes u64) (dst u64))

;; Describe tensor i of the file: one name byte at `name`, rows x cols elements of dtype in [begin, end).
(def- set_file_tensor ((x i64) (i i64) (name i64) (dtype i64) (rows i64) (cols i64) (begin i64) (end i64)) -> i64
  (let ((tp i64 (+ (call-leaf cget x (offsetof Fx ts)) (* i (call-leaf csize (offsetof C RtStTensor))))))
    (call-leaf set_tensor tp dtype 2 rows cols (* rows cols) begin end)
    (call-leaf fset tp (offsetof C RtStTensor.name) (+ (call-leaf cget x (offsetof Fx pool)) name))
    (return (call-leaf fset tp (offsetof C RtStTensor.name_len) 1))))

;; The open file record over the fixture's tables.
(def- new_file ((x i64)) -> i64
  (let ((f i64 (call-leaf zalloc (call-leaf csize (offsetof C RtStFile)))))
    (call-leaf fset f (offsetof C RtStFile.in_use) 1)
    (call-leaf fset f (offsetof C RtStFile.shards) (call-leaf cget x (offsetof Fx sh)))
    (call-leaf fset f (offsetof C RtStFile.nshards) 1)
    (call-leaf fset f (offsetof C RtStFile.tensors) (call-leaf cget x (offsetof Fx ts)))
    (call-leaf fset f (offsetof C RtStFile.n) 2)
    (call-leaf fset f (offsetof C RtStFile.by_name) (call-leaf cget x (offsetof Fx by)))
    (call-leaf fset f (offsetof C RtStFile.name_pool) (call-leaf cget x (offsetof Fx pool)))
    (call-leaf fset f (offsetof C RtStFile.name_pool_len) 5)
    (return f)))

;; Store a new zeroed block of n bytes in word o of the fixture and return it.
(def- keep ((x i64) (o i64) (n i64)) -> i64
  (let ((p i64 (call-leaf zalloc n)))
    (call-leaf sto (+ x o) p)
    (return p)))

;; Start a session on an sm_80 device whose quantizer is kernel 73 and packer kernel 74, with the file open.
(def- new_fixture () -> i64
  (let ((x i64 (call-leaf zalloc (sizeof Fx))) (st i64 0) (s i64 0) (tp i64 (call-leaf temp_file)) (p i64 0))
    (call-leaf reset 0 0)
    (set! st (call-leaf session))
    (call-leaf put_text (call-leaf fat st (offsetof C RtState.sm_arch)) (bytes "sm_80"))
    (call-leaf fset st (offsetof C RtState.cu.w4t_mod) 2)
    (call-leaf fset st (offsetof C RtState.cu.fn_w4t_pack) 74)
    (set! s (call-leaf keep x (offsetof Fx st) (call-leaf csize (offsetof C RtStState))))
    (call-leaf fset s (offsetof C RtStState.pinned_tried) 1)
    (call-leaf fset s (offsetof C RtStState.mod) 1)
    (call-leaf fset s (offsetof C RtStState.fn_quant) 73)
    (call-leaf fill_want (call-leaf keep x (offsetof Fx ref) 4096) 4096 41 3)
    (call-leaf fill_file (call-leaf fd_of tp) (call-leaf cget x (offsetof Fx ref)) 4096)
    (call-leaf sto (+ x (offsetof Fx tmp)) tp)
    (call-leaf sto (+ x (offsetof Fx map)) (call-leaf map_file (call-leaf fd_of tp) 4096 1))
    (call-leaf sto (+ x (offsetof Fx sh)) (call-leaf new_shard (call-leaf fd_of tp) (call-leaf cget x (offsetof Fx map)) 4096 0))
    (set! p (call-leaf keep x (offsetof Fx pool) 5))
    (call-leaf stob p 97)
    (call-leaf stob (+ p 2) 98)
    (call-leaf keep x (offsetof Fx ts) (call-leaf two (offsetof C RtStTensor)))
    (call-leaf set_file_tensor x 0 0 11 4 64 0 1024)
    (call-leaf set_file_tensor x 1 2 8 8 64 1024 2048)
    (call-leaf stow (+ (call-leaf keep x (offsetof Fx by) 8) 4) 1)
    (set! p (call-leaf keep x (offsetof Fx names) 16))
    (call-leaf setw p 0 (call-leaf cstr (bytes "a")))
    (call-leaf setw p 1 (call-leaf cstr (bytes "b")))
    (call-leaf keep x (offsetof Fx ec) 64)
    (call-leaf keep x (offsetof Fx eb) 256)
    (call-leaf keep x (offsetof Fx packed) 2048)
    (call-leaf keep x (offsetof Fx scales) 512)
    (call-leaf keep x (offsetof Fx codes) 1024)
    (call-leaf keep x (offsetof Fx dst) 512)
    (call-leaf sto (+ x (offsetof Fx file)) (call-leaf new_file x))
    (return x)))

;; End that session. The runtime parks freed device blocks in its pool, so drain the pool first.
(def- free_fixture ((x i64)) -> i64
  (let ((o i64 0) (names i64 (call-leaf cget x (offsetof Fx names))))
    (call-leaf p_pool_drain (call-leaf session) 0 0 1)
    (call-leaf c_munmap (call-leaf cget x (offsetof Fx map)) 4096)
    (call-leaf c_fclose (call-leaf cget x (offsetof Fx tmp)))
    (call-leaf c_free (call-leaf w names 0))
    (call-leaf c_free (call-leaf w names 1))
    (while (< o (sizeof Fx))
      (if (and (!= o (offsetof Fx map)) (!= o (offsetof Fx tmp))) (call-leaf c_free (call-leaf ld (+ x o))))
      (set! o (+ o 8)))
    (call-leaf c_free x)
    (return (call-leaf done 0))))

;; Quantize the first nn tensors into the slots of the handles h0, h1 and h2 (0: none), or rows [1, 3) and columns
;; [0, 64) of the first one if `window` is 1. Forgets the kernel parameters of earlier loads.
(def- quant_load ((x i64) (nn i64) (h0 i64) (h1 i64) (h2 i64) (window i64) (flag i64)) -> i64
  (let ((hs i64 (call-leaf words (if (= window 1) 2 3))) (win i64 (if (= window 1) (call-leaf words 4) 0)) (ok i64 0))
    (call-leaf clear_launches)
    (call-leaf put (offsetof Io quant_flag) flag)
    (call-leaf setw hs 0 h0)
    (call-leaf setw hs 1 h1)
    (if (= window 0) (call-leaf setw hs 2 h2))
    (if (= window 1)
      (progn
        (call-leaf setw win 0 1)
        (call-leaf setw win 1 2)
        (call-leaf setw win 3 64)))
    (set! ok (call-leaf bool8 (call-leaf p_quant_w4 (call-leaf session) (call-leaf cget x (offsetof Fx st))
                                                    (call-leaf cget x (offsetof Fx file))
                                         (call-leaf cget x (offsetof Fx names)) nn hs 32 win (call-leaf cget x (offsetof Fx ec))
                                         (call-leaf cget x (offsetof Fx eb)) 256)))
    (call-leaf c_free hs)
    (call-leaf c_free win)
    (return ok)))

;; Parameter i of quantizer launch k.
(def- quant_arg ((k i64) (i i64)) -> i64 (return (call-leaf w (call-leaf get (offsetof Io quants)) (+ (* k 9) i))))
;; Parameter i of the last packer launch.
(def- pack_arg ((i i64)) -> i64 (return (call-leaf w (call-leaf get (offsetof Io packs)) i)))

;; Which buffers and shapes the kernels get: scales come from the scales slot, codes from a temporary, an explicit slot or
;; the slice slot, and a raised non-finite flag fails the load.
(def- quant_loads ((x i64)) -> i64
  (let ((packed i64 (call-leaf cget x (offsetof Fx packed)))
        (scales i64 (call-leaf cget x (offsetof Fx scales)))
        (codes i64 (call-leaf cget x (offsetof Fx codes))))
    (call-leaf set_slot 1 3 256 1024 1 0 packed)
    (call-leaf set_slot 2 0 24 96 1 0 scales)
    (call-leaf set_slot 3 3 96 384 1 0 codes)
    (if (= (call-leaf quant_load x 2 32769 32770 0 0 0) 0) (call-leaf fail (bytes "quantized load failed")))
    (if (not (and (= (call-leaf get (offsetof Io quant_n)) 2) (= (call-leaf get (offsetof Io pack_n)) 1)))
      (call-leaf fail (bytes "quantized load: wrong number of kernel launches")))
    (if (not
          (and (= (call-leaf quant_arg 0 3) scales)
            (= (call-leaf quant_arg 1 3) scales)
            (!= (call-leaf quant_arg 0 3) packed)))
      (call-leaf fail (bytes "quantized load: scales go to the wrong slot")))
    (if (not
          (and (= (call-leaf quant_arg 0 1) 0)
            (= (call-leaf quant_arg 1 1) 1)
            (= (call-leaf quant_arg 0 4) 4)
            (= (call-leaf quant_arg 1 4) 8)
            (= (call-leaf quant_arg 0 7) 0)
            (= (call-leaf quant_arg 1 7) 4)))
      (call-leaf fail (bytes "quantized load: wrong dtype code, rows or row offset")))
    (if (not
          (and (= (call-leaf pack_arg 1) packed)
            (= (call-leaf pack_arg 2) 12)
            (= (call-leaf pack_arg 3) 64)
            (= (call-leaf pack_arg 4) 128)))
      (call-leaf fail (bytes "quantized load: wrong packer parameters")))
    (if (= (call-leaf quant_load x 2 32769 32770 32771 0 0) 0) (call-leaf fail (bytes "quantized load with explicit codes failed")))
    (if (not
          (and (= (call-leaf quant_arg 0 2) codes)
            (= (call-leaf quant_arg 0 3) scales)
            (= (call-leaf pack_arg 0) codes)
            (= (call-leaf pack_arg 1) packed)))
      (call-leaf fail (bytes "quantized load: codes don't go through their slot")))
    (call-leaf set_slot 4 3 16 64 1 0 codes)
    (call-leaf set_slot 5 0 4 16 1 0 scales)
    (if (= (call-leaf quant_load x 1 32772 32773 0 1 0) 0) (call-leaf fail (bytes "quantized slice failed")))
    (if (not
          (and (= (call-leaf get (offsetof Io quant_n)) 1)
            (= (call-leaf get (offsetof Io pack_n)) 0)
            (= (call-leaf quant_arg 0 2) codes)
            (= (call-leaf quant_arg 0 3) scales)
            (= (call-leaf quant_arg 0 4) 2)
            (= (call-leaf quant_arg 0 5) 64)))
      (call-leaf fail (bytes "quantized slice: wrong kernel parameters")))
    (if (not (and (= (call-leaf quant_load x 1 32772 32773 0 1 1) 0)
                  (= (call-leaf is (call-leaf cget x (offsetof Fx ec)) (bytes "ERR_INVALID_ARG")) 1)))
      (call-leaf fail (bytes "quantized slice: non-finite weights went unnoticed")))
    (return 0)))

;; Load rows [row, row + rows) and columns [col, col + cols) of tensor a into slot 6.
(def- slice_load ((x i64) (row i64) (rows i64) (col i64) (cols i64)) -> i64
  (let* ((a i64 (call-leaf words 5)) (ok i64 0))
    (call-leaf setw a 0 32774)
    (call-leaf setw a 1 row)
    (call-leaf setw a 2 rows)
    (call-leaf setw a 3 col)
    (call-leaf setw a 4 cols)
    (set! ok (call-leaf bool8 (call-leaf p_load_slice (call-leaf session) (call-leaf cget x (offsetof Fx st))
                                                      (call-leaf cget x (offsetof Fx file))
                                         (call-leaf w (call-leaf cget x (offsetof Fx names)) 0) a
                                         (call-leaf cget x (offsetof Fx ec)) (call-leaf cget x (offsetof Fx eb)) 256)))
    (call-leaf c_free a)
    (call-leaf land_all)
    (return ok)))

;; Slices of an 8 x 16 tensor of 4-byte elements: some columns, whole rows, and rows of which nothing is copied, which
;; are zeroed. Bytes past the slice stay as they were.
(def- slice_loads ((x i64)) -> i64
  (let ((dst i64 (call-leaf cget x (offsetof Fx dst))) (src i64 (+ (call-leaf cget x (offsetof Fx ref)) 128)) (row i64 0) (s i64 0))
    (call-leaf set_file_tensor x 0 0 11 8 16 128 640)
    (call-leaf c_memset dst 0xCC 512)
    (set! s (call-leaf set_slot 6 0 12 48 1 0 dst))
    (if (= (call-leaf slice_load x 2 3 5 4) 0) (call-leaf fail (bytes "slice load failed")))
    (while (< row 3)
      (if (= (call-leaf same (+ dst (* row 16)) (+ (+ src (* (+ 2 row) 64)) 20) 16) 0)
        (call-leaf fail (bytes "slice load: stride and column are mixed up")))
      (set! row (+ row 1)))
    (if (= (call-leaf all_bytes (+ dst 48) 464 0xCC) 0) (call-leaf fail (bytes "slice load: wrote past the slice")))
    (call-leaf fset s (offsetof C RtSlot.numel) 64)
    (call-leaf fset s (offsetof C RtSlot.nbytes) 256)
    (call-leaf c_memset dst 0xCC 512)
    (if (= (call-leaf slice_load x 1 4 0 16) 0) (call-leaf fail (bytes "slice load of whole rows failed")))
    (if (not (and (= (call-leaf same dst (+ src 64) 256) 1) (= (call-leaf all_bytes (+ dst 256) 256 0xCC) 1)))
      (call-leaf fail (bytes "slice load: wrong whole rows")))
    (call-leaf c_memset dst 0x5A 128)
    (if (= (call-leaf bool8 (call-leaf p_st_rows (call-leaf session) (call-leaf cget x (offsetof Fx st))
                                                 (call-leaf cget x (offsetof Fx sh)) 0 4 64 0 0 32
                                       dst (call-leaf cget x (offsetof Fx ec)) (call-leaf cget x (offsetof Fx eb)) 256)) 0)
      (call-leaf fail (bytes "upload of empty rows failed")))
    (call-leaf land_all)
    (if (not (and (= (call-leaf all_bytes dst 128 0) 1) (= (call-leaf all_bytes (+ dst 256) 256 0xCC) 1)))
      (call-leaf fail (bytes "upload of empty rows: padding isn't zero")))
    (return 0)))

;; Every quantizer and slice check.
(def- quant_checks () -> i64
  (call-leaf plan_full)
  (call-leaf plan_slice)
  (let ((x i64 (call-leaf new_fixture)))
    (call-leaf quant_loads x)
    (call-leaf slice_loads x)
    (call-leaf free_fixture x))
  (return (call-leaf checkpoint (bytes "quantized loads and slices") 1)))
