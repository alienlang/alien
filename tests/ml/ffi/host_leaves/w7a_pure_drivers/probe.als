;;; tests/ml/ffi/host_leaves/w7a_pure_drivers/probe.als -- Live production Parquet header checks for
;;; m18_w7a_parquet_dynemb_fs_test.aln.
;;;
;;; These checks used to stub the runtime around rt_parquet_ops.h. They now call the real statics in the
;;; production object, and the dispatcher writes its reply to a socket this driver reads, which is stronger
;;; than capturing a stub's globals. One function takes a 72-byte view by value and Typed Alien-S has no
;;; by-value record parameter, so that single call goes through the suite's small ABI bridge.

(extern-leaf pq_dispatch_x "w7a_pq_dispatch" ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i64)
(extern-leaf pq_error_x "w7a_pq_error" ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i64)
(extern-leaf pq_step_x "w7a_pq_step" ((a0 i64) (a1 i64) (a2 i64)) -> i64)
(extern-leaf pq_open_x "w7a_pq_open_ref" ((a0 i64) (a1 i64) (a2 i64)) -> i64)
(extern-leaf pq_destroy_x "w7a_pq_destroy" ((a0 i64)) -> i64)
(extern-leaf pq_cleanup_x "w7a_pq_cleanup" () -> i64)
(extern-leaf pq_cleanup_owner_x "w7a_pq_cleanup_owner" ((a0 i64)) -> i64)
(extern-leaf emit_bridge "w7a_emit_bridge" ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (a6 i64)) -> i64)
(extern-leaf host_o_directory "w7a_o_directory" () -> i64)

;; Call the dense emitter with its view by value, through the bridge.
(def- emit_dense ((ty i64) (view i64) (proj i64) (start i64) (n i64) (out i64) (stride i64)) -> i64
  (return (bit-and (call-leaf emit_bridge ty view proj start n out stride) 255)))

;; One view over a data span.
(def- view_of ((data i64) (n i64) (count i64)) -> i64
  (let ((v i64 (call-leaf zbuf 72)))
    (call-leaf sto v data)
    (call-leaf sto (+ v 8) n)
    (call-leaf stoi (+ v 48) 8)
    (call-leaf sto (+ v 56) count)
    (return v)))

;; One projection.
(def- project_of ((mode i64)) -> i64
  (let ((p i64 (call-leaf zbuf 104)))
    (call-leaf stoi (+ p (call-leaf pj_mode)) mode)
    (return p)))

;; A null view at zero rows, hardware casts bit for bit, the float limit, and a prepared projection.
(def- test_dense () -> i64
  (let ((dp i64 (call-leaf project_of (call-leaf pp_dense))) (fo i64 (call-leaf buf 48))
        (i32v i64 (call-leaf buf 16)) (i64v i64 (call-leaf buf 32)) (f64v i64 (call-leaf buf 40))
        (i i64 0) (q i64 (call-leaf buf 4)))
    (call-leaf ck (call-leaf emit_dense (call-leaf pq_i32) (call-leaf view_of 0 0 0) dp 0 0 0 1) 811)
    (call-leaf ck (call-leaf emit_dense (call-leaf pq_i64) (call-leaf view_of 0 0 0) dp 0 0 0 1) 812)
    (call-leaf ck (call-leaf emit_dense (call-leaf pq_f64) (call-leaf view_of 0 0 0) dp 0 0 0 1) 813)
    (call-leaf qs i32v 0 -2147483648)
    (call-leaf qs i32v 1 -17)
    (call-leaf qs i32v 3 2147483647)
    (call-leaf ck (call-leaf emit_dense (call-leaf pq_i32) (call-leaf view_of i32v 16 4) dp 0 4 fo 3) 814)
    (while (< i 4)
      (call-leaf stof q (i64->f32 (call-leaf q i32v i)))
      (call-leaf ck (call-leaf eqw (call-leaf c_memcmp (+ fo (shl (* i 3) 2)) q 4) 0) 815)
      (set! i (+ i 1)))
    (call-leaf ws i64v 0 -9223372036854775808)
    (call-leaf ws i64v 1 -1)
    (call-leaf ws i64v 2 16777217)
    (call-leaf ws i64v 3 9223372036854775807)
    (call-leaf ck (call-leaf emit_dense (call-leaf pq_i64) (call-leaf view_of i64v 32 4) dp 0 4 fo 2) 816)
    (set! i 0)
    (while (< i 4)
      (call-leaf stof q (i64->f32 (call-leaf w i64v i)))
      (call-leaf ck (call-leaf eqw (call-leaf c_memcmp (+ fo (shl (* i 2) 2)) q 4) 0) 817)
      (set! i (+ i 1)))
    (call-leaf dense_floats dp fo f64v i32v)
    (return 0)))

;; The float cases and the prepared projection. The configuration is an anonymous union, so DWARF gives
;; its members offset zero; the union itself follows the bucket count.
(def- dense_floats ((dp i64) (fo i64) (f64v i64) (i32v i64)) -> i64
  (let ((ovf i64 (call-leaf buf 8))
        (pp i64 (call-leaf project_of (call-leaf pp_prep)))
        (cfg i64 0))
    (call-leaf stod (+ f64v 8) -0.0)
    (call-leaf stod (+ f64v 16) 3.4028234663852886e38)
    (call-leaf sto (+ f64v 24) 9218868437227405312)
    (call-leaf sto (+ f64v 32) 9221120237041090560)
    (call-leaf ck (call-leaf emit_dense (call-leaf pq_f64) (call-leaf view_of f64v 40 5) dp 0 5 fo 1) 821)
    (call-leaf ck
      (if (and (= (call-leaf ldu (+ fo 8)) 2139095039)
            (= (call-leaf ldu (+ fo 12)) 2139095040)
            (= (f32-eq (call-leaf ldf (+ fo 16)) (call-leaf ldf (+ fo 16))) 0))
        1
        0)
      822)
    (call-leaf stod ovf 6.805646932770577e38)
    (call-leaf ck (if (= (call-leaf emit_dense (call-leaf pq_f64) (call-leaf view_of ovf 8 1) dp 0 1 fo 1) 0) 1 0) 823)
    (set! cfg (+ (+ pp (call-leaf pj_buckets)) 8))
    (call-leaf stod (+ cfg 8) -10.0)
    (call-leaf stod (+ cfg 16) 10.0)
    (call-leaf stod (+ cfg 24) 1.0)
    (call-leaf stod (+ cfg 32) 2.0)
    (call-leaf stob (+ cfg 41) 1)
    (call-leaf ck (call-leaf emit_dense (call-leaf pq_i32) (call-leaf view_of i32v 16 4) pp 1 2 fo 1) 824)
    (call-leaf ck (if (and (= (call-leaf ldu fo) 3232759808)
                           (= (call-leaf ldu (+ fo 4)) 3204448256)) 1 0) 825)
    (return 0)))
(extern-leaf pg_resolve "w7a_pg_resolve" ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
(extern-leaf pg_release "w7a_pg_release" ((a0 i64)) -> i64)

;; Read one reply from the socket, which is where the real dispatcher writes it.
(def- reply_of ((fds i64) (out i64)) -> i64
  (let ((n i64 (call-leaf c_read (call-leaf q fds 0) out 511)))
    (if (< n 0) (set! n 0))
    (call-leaf stob (+ out n) 0)
    (return n)))

;; Dispatch against a real state, and the metadata limit's error text.
(def- test_dispatch () -> i64
  (let ((st i64 (call-leaf c_calloc 1 (call-leaf sz_state))) (c1 i64 (call-leaf buf 32))
        (fds i64 (call-leaf buf 8)) (out i64 (call-leaf buf 512)))
    (call-leaf ck (call-leaf eqw (call-leaf c_socketpair 1 1 0 fds) 0) 831)
    (call-leaf putlit c1 (bytes "999"))
    (call-leaf ck (if (= (bit-and (call-leaf pq_dispatch_x st (call-leaf q fds 1) 1
                           (call-leaf dup (bytes "NOT_A_PQ_VERB")) c1) 255) 0) 1 0) 832)
    (call-leaf stob (+ st (call-leaf st_is_cuda)) 1)
    (call-leaf ck (bit-and (call-leaf pq_dispatch_x st (call-leaf q fds 1) 2
                    (call-leaf dup (bytes "PARQUET_CLOSE")) c1) 255) 833)
    (call-leaf reply_of fds out)
    (call-leaf ck (call-leaf has out (bytes "ERR_UNSUPPORTED")) 834)
    (call-leaf stob (+ st (call-leaf st_is_cuda)) 0)
    (call-leaf ck (bit-and (call-leaf pq_dispatch_x st (call-leaf q fds 1) 3
                    (call-leaf dup (bytes "PARQUET_CLOSE")) c1) 255) 835)
    (call-leaf reply_of fds out)
    (call-leaf ck (call-leaf has out (bytes "ERR_STALE_HANDLE")) 836)
    (call-leaf pq_error_x (call-leaf q fds 1) 9 12 0 1)
    (call-leaf reply_of fds out)
    (call-leaf ck (if (and (= (call-leaf has out (bytes "ERR_UNSUPPORTED")) 1)
                           (= (call-leaf has out (bytes "64 MiB")) 1)) 1 0) 837)
    (call-leaf c_close (call-leaf q fds 0))
    (call-leaf c_close (call-leaf q fds 1))
    (call-leaf test_reader st)
    (call-leaf c_free st)
    (return 0)))

;; An overlapping fill shift, and a corrupted Arrow block length the opener must refuse.
(def- test_reader ((st i64)) -> i64
  (let ((tpath i64 (call-leaf buf 128)) (ref i64 (call-leaf c_malloc 16384)) (fd i64 0) (i i64 0)
        (pr i64 (call-leaf c_calloc 1 (call-leaf sz_reader))) (w i64 (call-leaf c_calloc 1 (call-leaf sz_work))))
    (call-leaf add_u tpath (call-leaf add_lit tpath 0 (bytes "/tmp/w7a_pb_")) (call-leaf c_getpid))
    (call-leaf add_lit tpath (call-leaf c_strlen tpath) (bytes ".bin"))
    (while (< i 16384)
      (call-leaf stob (+ ref i) (bit-and (+ (* i 37) 13) 255))
      (set! i (+ i 1)))
    (set! fd (call-leaf c_open tpath 578 384))
    (call-leaf ck (if (>= fd 0) 1 0) 841)
    (call-leaf ck (call-leaf eqw (call-leaf c_write fd ref 16384) 16384) 842)
    (call-leaf stoi (+ pr (call-leaf rd_fd)) fd)
    (call-leaf sto (+ pr (call-leaf rd_file_size)) 16384)
    (call-leaf sto (+ pr (call-leaf rd_cached)) -1)
    (call-leaf sto (+ w (call-leaf wk_buf)) 1)
    (call-leaf sto (+ w (call-leaf wk_n)) 4096)
    (call-leaf ck (call-leaf fill_ok pr w ref 4096) 843)
    (call-leaf sto (+ w (call-leaf wk_skip)) 1000)
    (call-leaf sto (+ w (call-leaf wk_keep)) 3096)
    (call-leaf sto (+ w (call-leaf wk_at)) 4096)
    (call-leaf sto (+ w (call-leaf wk_n)) 1000)
    (call-leaf ck (call-leaf fill_ok pr w (+ ref 1000) 4096) 844)
    (call-leaf sto (+ w (call-leaf wk_skip)) 0)
    (call-leaf sto (+ w (call-leaf wk_keep)) 0)
    (call-leaf sto (+ w (call-leaf wk_at)) 16000)
    (call-leaf sto (+ w (call-leaf wk_n)) 384)
    (call-leaf ck (call-leaf fill_ok pr w (+ ref 16000) 384) 845)
    (call-leaf sto (+ w (call-leaf wk_n)) 385)
    (call-leaf ck (call-leaf eqw (call-leaf pq_step_x pr w (call-leaf pq_fill)) (call-leaf pq_invalid)) 846)
    (call-leaf pq_destroy_x pr)
    (call-leaf c_unlink tpath)
    (call-leaf c_free ref)
    (call-leaf c_free pr)
    (call-leaf c_free w)
    (call-leaf test_open_bad st)
    (return 0)))

;; One fill step and the bytes it should hold.
(def- fill_ok ((pr i64) (w i64) (want i64) (n i64)) -> i64
  (let ((b i64 (+ (+ pr (call-leaf rd_buf)) (call-leaf sz_pqbuf))))
    (return
      (if (and
            (= (call-leaf pq_step_x pr w (call-leaf pq_fill)) (call-leaf pq_ok))
            (= (call-leaf ld (+ b 8)) n)
            (= (call-leaf c_memcmp (call-leaf ld b) want n) 0))
        1
        0))))

;; Resolve a path through the real guard.
(def- resolve_of ((st i64) (path i64) (ref i64)) -> i64
  (let ((code i64 (call-leaf c_calloc 1 8)) (msg i64 (call-leaf c_calloc 1 8)) (rc i64 0))
    (set! rc (call-leaf pg_resolve st path 0 ref code msg))
    (call-leaf c_free code)
    (call-leaf c_free msg)
    (return (bit-and rc 255))))

;; A corrupted Arrow block length, refused when the file opens.
(def- test_open_bad ((st i64)) -> i64
  (let ((ref i64 (call-leaf c_calloc 1 (call-leaf sz_pathref)))
        (ar i64 (call-leaf c_calloc 1 (call-leaf sz_reader))) (sw i64 (call-leaf c_calloc 1 6400))
        (fsz i64 0) (bl i64 0) (cp i64 0) (path i64 (call-leaf buf 128)) (fd i64 0))
    (call-leaf stoi (+ st (call-leaf st_dir_fd))
      (call-leaf c_open (call-leaf dup (bytes ".")) (call-leaf host_o_directory) 0))
    (call-leaf ck (call-leaf resolve_of st (call-leaf dup (bytes "tests/data/arrow/ints.arrow")) ref) 851)
    (call-leaf stoi (+ ar (call-leaf rd_fd)) -1)
    (call-leaf sto (+ ar (call-leaf rd_cached)) -1)
    (call-leaf ck (call-leaf eqw (call-leaf pq_open_x ar 1 ref) (call-leaf pq_ok)) 852)
    (call-leaf pg_release ref)
    (call-leaf ck (if (and (= (call-leaf pqa_as_arrow_parse_footer
                                 (call-leaf ld (+ ar (call-leaf rd_buf)))
                                 (call-leaf ld (+ (+ ar (call-leaf rd_buf)) 8)) sw 6400) 0)
                           (>= (call-leaf w sw 3) 24)) 1 0) 853)
    (set! fsz (call-leaf ld (+ ar (call-leaf rd_file_size))))
    (set! bl (+ (+ (call-leaf ld (+ ar (call-leaf rd_data_end))) (call-leaf w sw 2)) 16))
    (set! cp (call-leaf c_malloc fsz))
    (call-leaf ck (call-leaf eqw (call-leaf c_pread (call-leaf ldi (+ ar (call-leaf rd_fd))) cp fsz 0) fsz) 854)
    (call-leaf pq_destroy_x ar)
    (call-leaf sto (+ cp bl) (+ (call-leaf ld (+ cp bl)) 8))
    (call-leaf add_u path (call-leaf add_lit path 0 (bytes "/tmp/w7a_bad_arw_")) (call-leaf c_getpid))
    (call-leaf add_lit path (call-leaf c_strlen path) (bytes ".arrow"))
    (set! fd (call-leaf c_open path 577 384))
    (call-leaf ck (if (>= fd 0) 1 0) 855)
    (call-leaf ck (call-leaf eqw (call-leaf c_write fd cp fsz) fsz) 856)
    (call-leaf c_close fd)
    (call-leaf ck (call-leaf resolve_of st path ref) 857)
    (call-leaf c_memset ar 0 (call-leaf sz_reader))
    (call-leaf stoi (+ ar (call-leaf rd_fd)) -1)
    (call-leaf sto (+ ar (call-leaf rd_cached)) -1)
    (call-leaf ck (call-leaf eqw (call-leaf pq_open_x ar 1 ref) (call-leaf pq_invalid)) 858)
    (call-leaf pg_release ref)
    (call-leaf c_unlink path)
    (call-leaf c_free cp)
    (call-leaf c_free ref)
    (call-leaf c_free ar)
    (call-leaf c_free sw)
    (return 0)))

;; The whole probe.
(def probe_entry ((argc i64) (argv i64)) -> i64
  (call-leaf test_dense)
  (call-leaf test_dispatch)
  (call-leaf pq_cleanup_owner_x 0)
  (call-leaf pq_cleanup_x)
  (call-leaf free_all)
  (call-leaf say (bytes "W7A_HDR_PROBE_OK"))
  (return 0))
