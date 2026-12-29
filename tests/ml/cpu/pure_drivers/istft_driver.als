;;; tests/ml/cpu/pure_drivers/istft_driver.als
;;; Calls the iSTFT kernels, then whole CPU_ISTFT_F64 operators, on random problems and compares the results with the sums that
;;; define them (istft_checks.als). Every buffer ends at a page without access, so one byte past it is a fault, and none is aligned
;;; to more than its elements need. m70_pr1_istft_aliens_test.aln joins base.als, this file and the C layouts it uses (k_NAME), and links it
;;; with the operator from ext/ml/rt_cpu_pr1_ops.h. There, the istft_ functions below replace the services of the runtime.

(extern-leaf c_mmap "mmap" ((a i64) (n i64) (prot i32) (flags i32) (fd i32) (off i64)) -> i64)
(extern-leaf c_mprotect "mprotect" ((a i64) (n i64) (prot i32)) -> i32)
(extern-leaf c_munmap "munmap" ((a i64) (n i64)) -> i32)
(extern-leaf c_page "getpagesize" () -> i32)
(extern-leaf c_cos "cos" ((x f64)) -> f64)
(extern-leaf c_sin "sin" ((x f64)) -> f64)
(extern-leaf c_acos "acos" ((x f64)) -> f64)
(extern-leaf pr1_energy "pr1_as_istft_energy" ((w i64) (wl i64) (tab i64) (tl i64) (hop i64) (nf i64) (bc i64) (cut f64)) -> i64)
(extern-leaf pr1_seam "pr1_as_istft_seam"
  ((d i64) (dl i64) (b i64) (bl i64) (tab i64) (tl i64) (n i64) (hop i64) (nf i64) (pos i64)) -> i64)
(extern-leaf pr1_inverse "pr1_as_istft_inv"
  ((tab i64) (tl i64) (d i64) (dl i64) (n i64) (hop i64) (nf i64) (pos i64) (len i64) (center i64) (wrap i64) (wmax f64)) -> i64)
(extern-leaf op_istft "c_rt_cfo_istft_f64" ((c i64)) -> i64)
(extern-leaf op_avx512 "c_rt_cfo_has_avx512" () -> i64)
(extern-leaf op_pool_run "c_rt_pool_run" ((pool i64) (nt i32) (task i64) (arg i64)) -> void)
(extern-leaf op_pool_destroy "c_rt_pool_destroy" ((pool i64)) -> void)

;; From istft_checks.als: the sums that define the results, comparisons that end the program when they fail, and requests.
(extern-leaf request "istft_request" ((toks i64) (n i64) (hop i64) (center i64) (req i64)) -> void)
(extern-leaf operator_failed "istft_operator_failed" ((msg i64)) -> void)
(extern-leaf bad_status "istft_bad_status" ((rc i64) (kernel i64)) -> void)
(extern-leaf check_energy "istft_check_energy" ((w i64) (tab i64) (n i64) (hop i64)) -> void)
(extern-leaf check_seam "istft_check_seam" ((d i64) (len i64) (b i64) (n i64) (hop i64) (nf i64) (pos i64)) -> void)
(extern-leaf check_inverse "istft_check_inverse" ((d i64) (len i64) (w i64) (n i64) (hop i64) (nf i64) (pos i64)) -> void)
(extern-leaf add_frame "istft_add_frame"
  ((re i64) (im i64) (w i64) (ws i64) (tw i64) (n i64) (at0 i64) (y i64) (e i64)) -> void)
(extern-leaf scale "istft_scale" ((p i64) (n i64) (x f64)) -> void)
(extern-leaf check_output "istft_check_output" ((d i64) (len i64) (y i64) (e i64) (trim i64) (ks f64) (kw f64)) -> void)

(static-i64 seed 7)
;; Settings of the operator call that runs: workers of its pool, whether it may use AVX-512, its tensors and its scratch.
(static-i64 workers 1)
(static-i64 vectors 0)
(static-i64 tensors 0)
(static-i64 scratch 0)
;; Live buffers: base and size of each mapping.
(static-buf maps 512)
(static-i64 live 0)

;; Random number from lo to hi.
(def- rnd ((lo i64) (hi i64)) -> i64
  (static-set! seed (bit-and (+ (* (static-get seed) 1664525) 1013904223) 0xffffffff))
  (return (+ lo (urem (shr (static-get seed) 8) (+ (- hi lo) 1)))))

;; ---- Buffers ----

;; A buffer of n bytes before a page without access: zeros for kind 0, random doubles for 1, and bytes 0x5a for 2.
(def- make ((n i64) (kind i64)) -> i64
  (let* ((page i64 (call-leaf c_page)) (size i64 (* (udiv (+ n (- page 1)) page) page)) (k i64 (static-get live)) (i i64 0)
         (base i64 (call-leaf c_mmap 0 (+ size page) (bit-or (call-leaf k_prot_read) (call-leaf k_prot_write))
                              (bit-or (call-leaf k_map_private) (call-leaf k_map_anonymous)) -1 0))
         (p i64 (+ base (- size n))))
    (if (or (= base -1) (>= k 32)) (call-leaf c_exit 97))
    (if (!= (call-leaf c_mprotect (+ base size) page (call-leaf k_prot_none)) 0) (call-leaf c_exit 97))
    (put-u64! maps (* k 16) base)
    (put-u64! maps (+ (* k 16) 8) (+ size page))
    (static-set! live (+ k 1))
    (if (= kind 2) (call-leaf c_memset p 0x5a n))
    (while (and (= kind 1) (< i (shr n 3)))
      (call-leaf std p i (f64/ (i64->f64 (call-leaf rnd -1000 1000)) 97.0))
      (set! i (+ i 1)))
    (return p)))

;; Unmaps the buffers made since there were k of them.
(def- drop ((k i64)) -> void
  (while (> (static-get live) k)
    (static-set! live (- (static-get live) 1))
    (let ((i i64 (static-get live)))
      (if (or (< i 0) (>= i 32)) (call-leaf c_exit 97))
      (if (!= (call-leaf c_munmap (load-u64 maps (* i 16)) (load-u64 maps (+ (* i 16) 8))) 0) (call-leaf c_exit 97)))))

;; ---- The kernels alone ----

;; One random window and overlap: its energy tables, a seam of random frames, and the inverse energies.
(def- check_kernels () -> void
  (let* ((n i64 (call-leaf rnd 1 40)) (hop i64 (call-leaf rnd 1 n)) (nf i64 (call-leaf rnd 1 9)) (total i64 (+ (* (- nf 1) hop) n))
         (pos i64 (call-leaf rnd 0 (- total 1))) (len i64 (call-leaf rnd 1 (- total pos))) (i i64 0) (rc i64 0)
         (w i64 (call-leaf make (* n 8) 1)) (tab i64 (call-leaf make (* n 32) 2)) (d i64 (call-leaf make (* len 8) 2))
         (m i64 (call-leaf make (* nf 4) 2)) (b i64 (call-leaf make (* (* n nf) 8) 1)))
    (set! rc (call-leaf pr1_energy w (* n 8) tab (* n 32) hop nf 0 1.0e300))
    (if (!= rc 0) (call-leaf bad_status rc 2))
    (call-leaf check_energy w tab n hop)
    (while (< i nf) (call-leaf st32 m i (- (- nf 1) i)) (set! i (+ i 1)))
    (set! rc (call-leaf pr1_seam d (* len 8) b (* (* n nf) 8) m (* nf 4) n hop nf pos))
    (if (!= rc 0) (call-leaf bad_status rc 3))
    (call-leaf check_seam d len b n hop nf pos)
    (set! rc (call-leaf pr1_inverse tab (* n 32) d (* len 8) n hop nf pos len 1 0 1.0))
    (if (and (!= rc 0) (!= rc -3)) (call-leaf bad_status rc 4))
    (if (= rc 0) (call-leaf check_inverse d len w n hop nf pos))
    (call-leaf drop 0)))

;; ---- Services of the runtime ----

;; Tensor i of the call.
(def istft_ref ((c i64) (i i32) (out i64)) -> i64
  (if (or (< i 0) (> i 3)) (call-leaf c_exit 98))
  (call-leaf st64 out 0 (+ (static-get tensors) (* i (call-leaf k_sizeof_rtslot))))
  (return 1))

;; The output, which is tensor 0. The operator must ask for exactly its doubles, and not for zeros, which it would overwrite.
(def istft_alloc ((c i64) (dtype i32) (n i64) (zero i64) (out i64)) -> i64
  (let ((s i64 (static-get tensors)))
    (call-leaf st64 out 0 s)
    (return (if (and (= (bit-and zero 255) 0) (= dtype (call-leaf k_dt_f64))
                     (= n (call-leaf ld64 (+ s (call-leaf k_rtslot_numel)) 0))) 1 0))))

;; Scratch of n bytes that starts as NaN.
(def istft_scratch ((st i64) (n i64)) -> i64
  (call-leaf c_free (static-get scratch))
  (static-set! scratch (call-leaf raw n))
  (return (call-leaf c_memset (static-get scratch) 255 n)))

;; Whether the call may use AVX-512, and the number of workers of a new pool.
(def istft_avx512 () -> i64
  (if (= (static-get vectors) 0) (return 0))
  (return (bit-and (call-leaf op_avx512) 255)))
(def istft_threads ((pool i64)) -> i32 (return (static-get workers)))

;; Runs the task on the threads of the pool, of which the operator must not want more than there are.
(def istft_pool_run ((pool i64) (nt i32) (task i64) (arg i64)) -> void
  (if (> nt (call-leaf lds32 (+ pool (call-leaf k_rtpool_nthreads)) 0)) (call-leaf c_exit 99))
  (call-leaf op_pool_run pool nt task arg))

;; ---- The whole operator ----

;; Describes tensor i of slots: n doubles at p.
(def- describe ((slots i64) (i i64) (n i64) (p i64)) -> void
  (let ((s i64 (+ slots (* i (call-leaf k_sizeof_rtslot)))))
    (call-leaf st32 (+ s (call-leaf k_rtslot_dtype)) 0 (call-leaf k_dt_f64))
    (call-leaf st64 (+ s (call-leaf k_rtslot_numel)) 0 n)
    (call-leaf st64 (+ s (call-leaf k_rtslot_host_ptr)) 0 p)))

;; Runs the request toks on slots in a new session with a pool of nt workers.
(def- run ((toks i64) (slots i64) (nt i64) (avx512 i64)) -> void
  (let* ((st i64 (call-leaf zeros (call-leaf k_sizeof_rtstate))) (c i64 (call-leaf zeros (call-leaf k_sizeof_rtcfoctx)))
         (code i64 (call-leaf marked 64)) (msg i64 (call-leaf marked 256)) (ok i64 0))
    (call-leaf st64 (+ c (call-leaf k_rtcfoctx_st)) 0 st)
    (call-leaf st64 (+ c (call-leaf k_rtcfoctx_toks)) 0 toks)
    (call-leaf st32 (+ c (call-leaf k_rtcfoctx_ntoks)) 0 8)
    (call-leaf st64 (+ c (call-leaf k_rtcfoctx_errcode)) 0 code)
    (call-leaf st64 (+ c (call-leaf k_rtcfoctx_errbuf)) 0 msg)
    (call-leaf st64 (+ c (call-leaf k_rtcfoctx_errsz)) 0 256)
    (call-leaf st8 msg 0 0)
    (static-set! workers nt)
    (static-set! vectors avx512)
    (static-set! tensors slots)
    (set! ok (bit-and (call-leaf op_istft c) 255))
    (if (= ok 0)
      (progn
        (call-leaf st8 msg 255 0)
        (call-leaf operator_failed msg)))
    (call-leaf op_pool_destroy (+ st (call-leaf k_rtstate_pool)))
    (call-leaf c_free (static-get scratch))
    (static-set! scratch 0)
    (call-leaf c_free (call-leaf ld64 (+ st (call-leaf k_rtstate_istft_tw_buf)) 0))
    (call-leaf c_free st) (call-leaf c_free c) (call-leaf c_free code) (call-leaf c_free msg)))

;; Frames nf transforms of n samples every hop with a random window of ws taps, scalar and with AVX-512, by one worker and by nt.
;; big 1 scales the window and the spectrum by 2^600, big 2 only the spectrum.
(def- check_operator ((n i64) (hop i64) (nf i64) (ws i64) (center i64) (nt i64) (big i64)) -> void
  (let* ((nb i64 (+ (shr n 1) 1)) (total i64 (+ (* (- nf 1) hop) n)) (trim i64 (if (= center 1) (shr n 1) 0))
         (len i64 (- total (* 2 trim))) (req i64 0)
         (ks f64 (if (= big 0) 1.0 (bits->f64 0x6570000000000000))) (kw f64 (if (= big 1) ks 1.0)) (i i64 0)
         (slots i64 (call-leaf zeros (* 4 (call-leaf k_sizeof_rtslot)))) (toks i64 (call-leaf raw 256))
           (turn f64 (f64* 2.0 (call-leaf c_acos -1.0))))
    (if (= (call-leaf rnd 0 1) 1) (set! req (call-leaf rnd 1 len)))
    (let* ((re i64 (call-leaf make (* (* nf nb) 8) 1)) (im i64 (call-leaf make (* (* nf nb) 8) 1))
           (w i64 (call-leaf make (* ws 8) 0))
           (y i64 (call-leaf make (* total 8) 0)) (e i64 (call-leaf make (* total 8) 0)) (tw i64 (call-leaf make (* n 16) 0)))
      (if (!= req 0) (set! len req))
      (while (< i ws) (call-leaf std w i (f64/ (i64->f64 (call-leaf rnd 50 150)) 64.0)) (set! i (+ i 1)))
      (set! i 0)
      (while (< i n)
        (let ((a f64 (f64/ (f64* turn (i64->f64 i)) (i64->f64 n))))
          (call-leaf std tw (* 2 i) (call-leaf c_cos a))
          (call-leaf std tw (+ (* 2 i) 1) (call-leaf c_sin a)))
        (set! i (+ i 1)))
      (set! i 0)
      (while (< i nf)
        (call-leaf add_frame (+ re (* (* i nb) 8)) (+ im (* (* i nb) 8)) w ws tw n (* i hop) y e)
        (set! i (+ i 1)))
      (call-leaf scale re (* nf nb) ks)
      (call-leaf scale im (* nf nb) ks)
      (call-leaf scale w ws kw)
      (call-leaf describe slots 1 (* nf nb) re)
      (call-leaf describe slots 2 (* nf nb) im)
      (call-leaf describe slots 3 ws w)
      (call-leaf request toks n hop center req)
      (set! i 0)
      (while (< i 4)
        (let ((d i64 (call-leaf make (* len 8) 2)))
          (call-leaf describe slots 0 len d)
          (call-leaf run toks slots (if (>= i 2) nt 1) (bit-and i 1))
          (call-leaf check_output d len y e trim ks kw))
        (call-leaf drop 6)
        (set! i (+ i 1))))
    (call-leaf drop 0)
    (call-leaf c_free slots) (call-leaf c_free toks)))

;; A random operator call: transforms of 2^lo to 2^hi samples, fmin to fmax frames (one more when a short signal is centered), and
;; wmin to wmax workers. center -1 draws it. The hop of a long signal is at least a quarter of the transform.
(def- random_operator ((lo i64) (hi i64) (short i64) (center i64) (fmin i64) (fmax i64) (wmin i64) (wmax i64) (big i64)) -> void
  (let* ((n i64 (shl 1 (call-leaf rnd lo hi))) (hop i64 (call-leaf rnd (if (= short 1) 1 (shr n 2)) n)) (c i64 center) (nt i64 0)
         (ws i64 n))
    (if (< c 0) (set! c (call-leaf rnd 0 1)))
    (set! nt (call-leaf rnd wmin wmax))
    (if (= c 1) (set! ws (call-leaf rnd hop n)))
    (call-leaf check_operator n hop (call-leaf rnd (+ fmin (if (= short 1) c 0)) fmax) ws c nt big)))

(def driver_main ((argc i64) (argv i64)) -> i64
  (let ((i i64 0) (p i64 (call-leaf raw 32)))
    (while (< i 3000) (call-leaf check_kernels) (set! i (+ i 1)))
    (set! i 0)
    (while (< i 300) (call-leaf random_operator 1 6 1 -1 1 20 1 4 (urem i 3)) (set! i (+ i 1)))
    ;; Long enough to split frames and output between workers.
    (set! i 0)
    (while (< i 8) (call-leaf random_operator 5 6 0 (bit-and i 1) 520 560 2 5 0) (set! i (+ i 1)))
    (call-leaf line 1 p (call-leaf txt p (bytes "ISTFT_CALLS_OK")))
    (call-leaf c_free p)
    (return 0)))
