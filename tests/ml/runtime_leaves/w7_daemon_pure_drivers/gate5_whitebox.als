;;; tests/ml/runtime_leaves/w7_daemon_pure_drivers/gate5_whitebox.als -- Gate 5 of m18_w7_rt_daemon_fs_test.aln:
;;; multi-table plan inputs that live outside the slot table, driven from Typed Alien-S.
;;;
;;; The production library is still compiled from ext/ml/alien_ml_rt_lib.c by the suite, exactly as it ships.
;;; The suite makes its one static builder global in that object, reads every structure offset and enum value
;;; out of the object's DWARF, and sends realloc through the wrapper below at link time, which is where the
;;; allocation failures come from. Nothing here copies production code or a production layout.

(extern-leaf multi_build "w7_multi_build" ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64) (a8 i64) (a9 i64)) -> i64)
(extern-leaf cmn_as_make_handle ((a0 i64) (a1 i64)) -> i64)
(extern-leaf w7_ffi_create "w7_ffi_create" ((a0 i64) (a1 i64)) -> i64)
(extern-leaf w7_ffi_destroy "w7_ffi_destroy" ((a0 i64)) -> i64)
(extern-leaf w7_ffi_rpc "w7_ffi_rpc" ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf w7_plan_run_ptrs "w7_plan_run_ptrs" ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64) (a7 i64)) -> i64)
(extern-leaf real_realloc "w7_real_realloc" ((p i64) (n i64)) -> i64)

(static-i64 realloc-calls 0)
(static-i64 realloc-fail 0)

;; The realloc the whole program links against. It fails the call the gate names, and counts the rest, so a
;; batch that grows twice is as visible as one that handles a failure badly.
(def w7_realloc_wrap ((p i64) (n i64)) -> i64
  (static-set! realloc-calls (+ (static-get realloc-calls) 1))
  (return (if (= (static-get realloc-calls) (static-get realloc-fail)) 0 (call-leaf real_realloc p n))))

;; Fail with the production error text beside the check number.
(def- ok ((cond i64) (id i64) (ec i64) (eb i64)) -> i64
  (if (= cond 0)
    (progn
      (call-leaf ewrite ec (call-leaf c_strlen ec))
      (call-leaf ewrite eb (call-leaf c_strlen eb))
      (call-leaf fail id)))
  (return 0))

;; Build one multi-table plan over synthetic inputs, clearing the error text first.
(def- build_plan ((st i64) (kind i64) (am i64) (inputs i64) (sz i64) (ec i64) (eb i64)) -> i64
  (let ((op i64 0) (r i64 0) (nm i64 0))
    (set! op (call-leaf c_calloc 1 (call-leaf sz_op)))
    (set! nm (call-leaf c_calloc 1 8))
    (call-leaf putlit nm (bytes "OP"))
    (call-leaf stoi (+ op (call-leaf op_kind)) kind)
    (call-leaf sto (+ op (call-leaf op_multi)) am)
    (call-leaf stob ec 0)
    (call-leaf stob eb 0)
    (set! r (call-leaf multi_build st op 0 0 inputs sz nm ec eb 256))
    (call-leaf c_free op)
    (call-leaf c_free nm)
    (return r)))

;; Plan inputs may be synthetic slots outside the state's table, and a lookup stamps the slot's CUDA epoch.
(def- whitebox ((ec i64) (eb i64)) -> i64
  (let ((st i64 0)
        (far i64 0)
        (inputs i64 0)
        (rf i64 0)
        (dm i64 0)
        (am i64 0)
        (cu i64 0)
        (i i64 0)
        (j i64 0)
        (d i64 0)
        (p i64 0)
        (s i64 0)
        (slot5 i64 0))
    (set! st (call-leaf c_calloc 1 (call-leaf sz_state)))
    (set! far (call-leaf c_calloc 4 (call-leaf sz_slot)))
    (set! inputs (call-leaf c_calloc 4 8))
    (set! rf (call-leaf c_calloc 10 (call-leaf sz_ref)))
    (set! dm (call-leaf c_calloc 10 8))
    (set! am (call-leaf c_calloc 1 (call-leaf sz_multi)))
    (call-leaf ok (if (and (!= st 0) (!= far 0)) 1 0) 901 ec eb)
    (while (< i 10)
      (call-leaf ws dm i (call-leaf fld_i (bytes "4~8~3~2~0~4~8~3~2~0") i 0))
      (set! i (+ i 1)))
    (call-leaf stoi (+ am (call-leaf am_k)) 1)
    (call-leaf sto (+ am (call-leaf am_refs)) rf)
    (call-leaf sto (+ am (call-leaf am_dims)) dm)
    (while (< cu 2)
      (call-leaf stob (+ st (call-leaf st_is_cuda)) cu)
      (call-leaf sto (+ st (call-leaf st_comp_epoch)) 9)
      (set! i 0)
      (while (< i 4)
        (set! p (* 1048576 (+ i 1)))
        (set! s (+ far (* i (call-leaf sz_slot))))
        (call-leaf c_memset s 0 (call-leaf sz_slot))
        (call-leaf stob (+ s (call-leaf sl_in_use)) 1)
        (call-leaf stoi (+ s (call-leaf sl_dtype))
          (if (or (= i 1) (= i 2)) (call-leaf dt_i64) (call-leaf dt_f32)))
        (call-leaf sto (+ s (call-leaf sl_numel)) (call-leaf fld_i (bytes "32~3~3~16") i 0))
        (call-leaf sto (+ s (call-leaf sl_nbytes)) 256)
        (call-leaf stob (+ s (call-leaf sl_is_cuda)) cu)
        (call-leaf sto (+ s (call-leaf sl_host)) p)
        (call-leaf sto (+ s (call-leaf sl_dev)) p)
        (call-leaf ws inputs i s)
        (let ((q i64 (+ rf (* (call-leaf fld_i (bytes "0~1~2~4") i 0) (call-leaf sz_ref)))))
          (call-leaf c_memset q 0 (call-leaf sz_ref))
          (call-leaf stoi (+ q (call-leaf rf_kind)) (call-leaf ref_input))
          (call-leaf stoi (+ q (call-leaf rf_idx)) i))
        (set! i (+ i 1)))
      (set! d (call-leaf build_plan st (call-leaf pop_emb) am inputs (call-leaf sz_desc) ec eb))
      (call-leaf ok
        (if (and (!= d 0)
              (= (call-leaf ld (+ d (call-leaf de_p0))) 1048576)
              (= (call-leaf ld (+ d (call-leaf de_p_out))) 4194304)
              (= (call-leaf ld (+ d (call-leaf de_v))) 4)
              (= (call-leaf ld (+ d (call-leaf de_l))) 3)
              (= (call-leaf ld (+ d (call-leaf de_rsv))) 256))
          1
          0)
        902
        ec
        eb)
      (call-leaf c_free d)
      ;; Table 0 is invalid and the builder stops there, so table 1's live handle keeps its epoch.
      (set! slot5 (+ (+ st (call-leaf st_slots)) (* 5 (call-leaf sz_slot))))
      (call-leaf c_memcpy slot5 far (call-leaf sz_slot))
      (call-leaf sto (+ slot5 (call-leaf sl_gen)) 3)
      (call-leaf sto (+ slot5 (call-leaf sl_epoch)) 1)
      (call-leaf stoi (+ am (call-leaf am_k)) 2)
      (set! j 0)
      (while (< j 5)
        (let ((q i64 (+ rf (* (+ 5 j) (call-leaf sz_ref)))))
          (call-leaf c_memset q 0 (call-leaf sz_ref))
          (call-leaf stoi (+ q (call-leaf rf_kind))
            (if (= j 3) (call-leaf ref_none) (call-leaf ref_handle)))
          (call-leaf sto (+ q (call-leaf rf_handle)) (call-leaf cmn_as_make_handle 5 3)))
        (set! j (+ j 1)))
      (call-leaf whitebox_refusals st am inputs far rf ec eb cu slot5)
      (call-leaf stoi (+ am (call-leaf am_k)) 1)
      (set! cu (+ cu 1)))
    (call-leaf c_free far)
    (call-leaf c_free st)
    (call-leaf c_free inputs)
    (call-leaf c_free rf)
    (call-leaf c_free dm)
    (call-leaf c_free am)
    (return 0)))

;; The invalid first table, the invalid second table that does stamp the epoch, and the stale handle.
(def- whitebox_refusals ((st i64) (am i64) (inputs i64) (far i64) (rf i64) (ec i64) (eb i64)
                         (cu i64) (slot5 i64)) -> i64
  (let ((s1 i64 (+ far (call-leaf sz_slot)))
        (q i64 0))
    (call-leaf stoi (+ s1 (call-leaf sl_dtype)) (call-leaf dt_f32))
    (call-leaf ok
      (if (and
            (= (call-leaf build_plan st (call-leaf pop_emb) am inputs 128 ec eb) 0)
            (= (call-leaf eq_lit ec (bytes "ERR_INVALID_ARG")) 1)
            (= (call-leaf eq_lit eb (bytes "invalid OP table 0")) 1)
            (= (call-leaf ld (+ slot5 (call-leaf sl_epoch))) 1))
        1
        0)
      903
      ec
      eb)
    (call-leaf stoi (+ s1 (call-leaf sl_dtype)) (call-leaf dt_i64))
    (call-leaf ok
      (if (and
            (= (call-leaf build_plan st (call-leaf pop_emb) am inputs 128 ec eb) 0)
            (= (call-leaf eq_lit eb (bytes "invalid OP table 1")) 1)
            (= (call-leaf ld (+ slot5 (call-leaf sl_epoch))) (if (!= cu 0) 9 1)))
        1
        0)
      904
      ec
      eb)
    (set! q (+ rf (* 6 (call-leaf sz_ref))))
    (call-leaf sto (+ q (call-leaf rf_handle)) (+ (call-leaf ld (+ q (call-leaf rf_handle))) 1))
    (set! q (+ rf (* 5 (call-leaf sz_ref))))
    (call-leaf sto (+ q (call-leaf rf_handle)) (+ (call-leaf ld (+ q (call-leaf rf_handle))) 32768))
    (call-leaf ok
      (if (and
            (= (call-leaf build_plan st (call-leaf pop_emb) am inputs 128 ec eb) 0)
            (= (call-leaf eq_lit ec (bytes "ERR_STALE_HANDLE")) 1)
            (= (call-leaf eq_lit eb (bytes "stale OP handle")) 1))
        1
        0)
      905
      ec
      eb)
    (return 0)))

;; Create one inline plan through the public RPC and return its id.
(def- mk_plan ((st i64) (body i64) (ec i64) (eb i64)) -> i64
  (let ((l i64 0) (r i64 0) (n i64 0) (cp i64 0) (id i64 0))
    (set! l (call-leaf c_calloc 1 512))
    (set! r (call-leaf c_malloc 512))
    (set! n (call-leaf c_malloc 8))
    (set! cp (call-leaf add_str l (call-leaf add_lit l 0 (bytes "V1 1 PLAN_CREATE_INLINE ")) body))
    (call-leaf ok (if (= (call-leaf w7_ffi_rpc st l cp r 511 n) 0) 1 0) 911 ec eb)
    (call-leaf stob (+ r (call-leaf ld n)) 0)
    (set! id (call-leaf handle1 r (bytes "OK 1 ") 912))
    (call-leaf c_free l) (call-leaf c_free r) (call-leaf c_free n)
    (return id)))

;; One raw-pointer argument.
(def- dl_arg ((dst i64) (p i64) (n i64) (ty i64)) -> i64
  (call-leaf c_memset dst 0 (call-leaf sz_dlarg))
  (call-leaf sto (+ dst (call-leaf da_ptr)) p)
  (call-leaf sto (+ dst (call-leaf da_numel)) n)
  (call-leaf stoi (+ dst (call-leaf da_dtype)) ty)
  (return 0))

;; One short RPC whose reply carries one handle.
(def- ffi_handle ((st i64) (req i64) (id i64) (ec i64) (eb i64)) -> i64
  (let ((r i64 0) (n i64 0) (v i64 0))
    (set! r (call-leaf c_malloc 256))
    (set! n (call-leaf c_malloc 8))
    (call-leaf ok (if (= (call-leaf w7_ffi_rpc st req (call-leaf c_strlen req) r 255 n) 0) 1 0) id ec eb)
    (call-leaf stob (+ r (call-leaf ld n)) 0)
    (set! v (call-leaf handle1 r (bytes "OK 1 ") id))
    (call-leaf c_free r) (call-leaf c_free n)
    (return v)))

;; The same operations through the public raw-pointer API.
(def- public_api ((ec i64) (eb i64)) -> i64
  (let ((st i64 0)
        (w i64 0)
        (g i64 0)
        (o16 i64 0)
        (o32 i64 0)
        (v i64 0)
        (of i64 0)
        (i i64 0)
        (i1 i64 0)
        (r1 i64 0)
        (r2 i64 0)
        (p i64 0)
        (hw i64 0)
        (ha i64 0)
        (body i64 0)
        (i3 i64 0)
        (r i64 0)
        (n i64 0)
        (cp i64 0))
    (set! st (call-leaf w7_ffi_create (call-leaf dup (bytes "cpu")) 2))
    (call-leaf ok (if (!= st 0) 1 0) 921 ec eb)
    (set! w (call-leaf buf 128))
    (set! g (call-leaf buf 128))
    (set! o16 (call-leaf buf 64))
    (set! o32 (call-leaf buf 128))
    (set! v (call-leaf zbuf 24))
    (set! of (call-leaf zbuf 24))
    (set! body (call-leaf buf 256))
    (set! r (call-leaf buf 256))
    (set! n (call-leaf buf 8))
    (call-leaf ws v 1 1)
    (call-leaf ws v 2 2)
    (call-leaf ws of 1 2)
    (call-leaf ws of 2 3)
    (while (< i 32)
      (call-leaf stof (+ w (shl i 2)) (i64->f32 i))
      (call-leaf stof (+ g (shl i 2)) 0.5)
      (set! i (+ i 1)))
    (set! i1 (call-leaf zbuf (* 3 (call-leaf sz_dlarg))))
    (set! r1 (call-leaf zbuf (call-leaf sz_dlarg)))
    (set! r2 (call-leaf zbuf (call-leaf sz_dlarg)))
    (set! i3 (call-leaf zbuf (call-leaf sz_dlarg)))
    (call-leaf dl_arg i1 w 32 0)
    (call-leaf dl_arg (+ i1 (call-leaf sz_dlarg)) v 3 4)
    (call-leaf dl_arg (+ i1 (* 2 (call-leaf sz_dlarg))) of 3 4)
    (call-leaf dl_arg r1 o16 16 0)
    (call-leaf dl_arg r2 o32 32 0)
    (set! p (call-leaf mk_plan st
               (call-leaf dup (bytes "INPUTS 3;OUTPUTS 1 0;NOPS 2;ALLOC f32 16 UNINIT;EMB_BAG_MULTI 1 sum p:0 p:1 p:2 none r:0 4 8 3 2"))
               ec eb))
    (call-leaf ok (if (= (call-leaf w7_plan_run_ptrs st p 0 3 i1 1 r1 0) 0) 1 0) 922 ec eb)
    (set! i 0)
    (while (< i 8)
      (call-leaf ok
        (if (and (= (f32-eq (call-leaf ldf (+ o16 (shl i 2))) (i64->f32 (+ 8 (* 2 i)))) 1)
                 (= (f32-eq (call-leaf ldf (+ o16 (shl (+ 8 i) 2))) (i64->f32 (+ 16 i))) 1)) 1 0)
        923 ec eb)
      (set! i (+ i 1)))
    (set! p (call-leaf mk_plan st
               (call-leaf dup (bytes "INPUTS 3;OUTPUTS 1 0;NOPS 2;ALLOC f32 32 UNINIT;EMB_BAG_BWD_MULTI 1 sum p:0 p:1 p:2 none r:0 4 8 3 2"))
               ec eb))
    (call-leaf sto (+ i1 (call-leaf da_numel)) 16)
    (call-leaf ok (if (= (call-leaf w7_plan_run_ptrs st p 0 3 i1 1 r2 0) 0) 1 0) 924 ec eb)
    (set! i 0)
    (while (< i 8)
      (call-leaf ok
        (if (and
              (= (f32-eq (call-leaf ldf (+ o32 (shl i 2))) (call-leaf ldf (+ w (shl i 2)))) 1)
              (= (f32-eq (call-leaf ldf (+ o32 (shl (+ 8 i) 2))) (call-leaf ldf (+ w (shl i 2)))) 1)
              (= (f32-eq (call-leaf ldf (+ o32 (shl (+ 16 i) 2))) (call-leaf ldf (+ w (shl (+ 8 i) 2)))) 1)
              (= (f32-eq (call-leaf ldf (+ o32 (shl (+ 24 i) 2))) 0.0) 1))
          1
          0)
        925
        ec
        eb)
      (set! i (+ i 1)))
    (set! hw (call-leaf ffi_handle st (call-leaf dup (bytes "V1 1 FILL f32 32 1.0")) 926 ec eb))
    (set! ha (call-leaf ffi_handle st (call-leaf dup (bytes "V1 1 FILL f32 4 0.0")) 927 ec eb))
    (set! cp (call-leaf add_u body
                (call-leaf add_lit body 0 (bytes "INPUTS 1;OUTPUTS 1 0;NOPS 2;FILL f32 16 3.0;ROWWISE_ADAGRAD_MULTI none 0.1 1e-8 0.0 0 1 h:")) hw))
    (set! cp (call-leaf add_u body (call-leaf add_lit body cp (bytes " p:0 h:")) ha))
    (call-leaf add_lit body cp (bytes " 4 8"))
    (set! p (call-leaf mk_plan st body ec eb))
    (call-leaf dl_arg i3 g 32 0)
    (call-leaf ok (if (= (call-leaf w7_plan_run_ptrs st p 0 1 i3 1 r1 0) 0) 1 0) 928 ec eb)
    (set! cp (call-leaf add_u body (call-leaf add_lit body 0 (bytes "V1 1 DOWNLOAD_INLINE ")) ha))
    (call-leaf ok (if (= (call-leaf w7_ffi_rpc st body cp r 255 n) 0) 1 0) 929 ec eb)
    (call-leaf stob (+ r (call-leaf ld n)) 0)
    (call-leaf ok (call-leaf pre_lit r (bytes "OK 1 INLINE 16 0000803e")) 930 ec eb)
    (call-leaf w7_ffi_destroy st)
    (return 0)))

;; One batch, with the realloc counter reset so its growth is its own.
(def- batch_once ((st i64) (l i64) (r i64) (ec i64) (eb i64)) -> i64
  (let ((n i64 0))
    (set! n (call-leaf c_malloc 8))
    (static-set! realloc-calls 0)
    (call-leaf ok (if (= (call-leaf w7_ffi_rpc st l (call-leaf c_strlen l) r 255 n) 0) 1 0) 941 ec eb)
    (call-leaf stob (+ r (call-leaf ld n)) 0)
    (call-leaf c_free n)
    (return (call-leaf pre_lit r (bytes "OK 1 ")))))

;; Every growth step of the batch workspace fails once. Each reply names its step, and a batch of the old
;; size then runs without growing.
(def- batch_oom ((ec i64) (eb i64)) -> i64
  (let ((big i64 0) (r i64 0) (seen i64 0) (n i64 0) (i i64 0) (small i64 0) (done i64 0)
        (f i64 1) (st i64 0) (m i64 0) (j i64 0))
    (set! big (call-leaf buf 8192))
    (set! r (call-leaf buf 256))
    (set! seen (call-leaf zbuf 512))
    (set! small (call-leaf dup (bytes "V1 1 BATCH_INLINE DONATE 0;OUTPUTS 1 1;NOPS 2;FILL f32 4 1.0;EW_BINARY add r:0 r:0")))
    (set! n (call-leaf add_lit big 0 (bytes "V1 1 BATCH_INLINE DONATE 0;OUTPUTS 1 299;NOPS 300")))
    (while (< i 300)
      (set! n (call-leaf add_lit big n (bytes ";ALLOC u8 1")))
      (set! i (+ i 1)))
    (while (= done 0)
      (set! st (call-leaf w7_ffi_create (call-leaf dup (bytes "cpu")) 1))
      (call-leaf ok (if (and (!= st 0) (< f 20)) 1 0) 942 ec eb)
      (static-set! realloc-fail 0)
      (call-leaf ok (call-leaf batch_once st small r ec eb) 943 ec eb)
      (call-leaf ok
        (if (and (!= (call-leaf batch_once st small r ec eb) 0) (= (static-get realloc-calls) 0)) 1 0)
        944 ec eb)
      (static-set! realloc-fail f)
      (set! done (call-leaf batch_once st big r ec eb))
      (if (= done 0)
        (progn
          (set! m (call-leaf c_strstr r (call-leaf dup (bytes " ERR_OOM "))))
          (call-leaf ok (if (and (!= m 0) (= (call-leaf pre_lit r (bytes "ERR 1 0 ")) 1)) 1 0) 945 ec eb)
          (set! m (+ m 9))
          (set! j 0)
          (while (and (!= (call-leaf ldb (+ m j)) 10) (!= (call-leaf ldb (+ m j)) 0)) (set! j (+ j 1)))
          (call-leaf stob (+ m j) 0)
          (if (= (call-leaf c_strstr seen m) 0)
            (let ((cp i64 (call-leaf add_str seen (call-leaf c_strlen seen) m)))
              (call-leaf add_lit seen cp (bytes "|"))))))
      (static-set! realloc-fail 0)
      (call-leaf ok
        (if (and (!= (call-leaf batch_once st small r ec eb) 0) (= (static-get realloc-calls) 0)) 1 0)
        946 ec eb)
      (call-leaf ok (call-leaf batch_once st big r ec eb) 947 ec eb)
      (call-leaf ok
        (if (and (!= (call-leaf batch_once st big r ec eb) 0) (= (static-get realloc-calls) 0)) 1 0)
        948 ec eb)
      (call-leaf w7_ffi_destroy st)
      (set! f (+ f 1)))
    (if (= (call-leaf eq_lit seen (bytes "OOM allocating batch line table|OOM allocating out_regs|OOM allocating batch op_toks|OOM allocating batch tables|")) 0)
      (call-leaf fail_s 949 seen))
    (return 0)))

;; The white-box, raw-pointer and allocation-failure legs.
(def gate5_entry ((argc i64) (argv i64)) -> i64
  (let ((ec i64 0) (eb i64 0))
    (set! ec (call-leaf zbuf 64))
    (set! eb (call-leaf zbuf 256))
    (call-leaf whitebox ec eb)
    (call-leaf public_api ec eb)
    (call-leaf batch_oom ec eb)
    (call-leaf free_all)
    (call-leaf say (bytes "W7_RT_GATE5_OK"))
    (return 0)))
