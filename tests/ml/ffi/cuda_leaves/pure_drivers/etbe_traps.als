;;; tests/ml/ffi/cuda_leaves/pure_drivers/etbe_traps.als -- Rejected requests with FP traps on, for hosts with glibc, the only
;;; C library that can turn them on.

(extern-leaf c_feenable "feenableexcept" ((mask i64)) -> i64)
(extern-leaf c_fedisable "fedisableexcept" ((mask i64)) -> i64)

;; Run the request at c with traps for invalid operations, division by zero, overflow and underflow. It must be refused. Frees c.
(def- reject ((c i64)) -> i64
  (let ((pay i64 (call-leaf alloc 512)) (ec i64 (call-leaf alloc 64)) (eb i64 (call-leaf alloc 256)) (r i64 0)
        (st i64 (call-leaf gget (offsetof G st))))
    (call-leaf fresh)
    (call-leaf gset (offsetof G calls) 0) (call-leaf gset (offsetof G fail) 0) (call-leaf gset (offsetof G ns) 0)
    (if (= (call-leaf etb_ensure_mod st ec eb 256) 0) (call-leaf die (bytes "no module for the FP trap checks")))
    (call-leaf gset (offsetof G next) c)
    (if (= (call-leaf next_req) 0) (call-leaf die (bytes "empty request in the FP trap checks")))
    (call-leaf c_feclear (call-leaf fe_all))
    (call-leaf c_feenable (bit-or (bit-or (call-leaf fe_invalid) (call-leaf fe_divbyzero)) (bit-or (call-leaf fe_overflow) (call-leaf fe_underflow))))
    (set! r (call-leaf c_int (call-leaf etb_dispatch st (call-leaf tok 2) (call-leaf gat (offsetof G toks)) (call-leaf nt) pay 512 ec eb 256)))
    (call-leaf c_fedisable (call-leaf fe_all))
    (if (!= r -1) (progn (call-leaf complain c) (call-leaf die (bytes " was accepted"))))
    (call-leaf etb_shutdown st)
    (call-leaf c_free c) (call-leaf c_free pay) (call-leaf c_free ec)
    (return (call-leaf c_free eb))))

;; A rejected request must not trap: no float is compared, narrowed or divided before the checks in front of it.
(def- test_fp_traps () -> i64
  (call-leaf gset (offsetof G quiet) 1)
  (call-leaf reject (call-leaf cstr (bytes "ETBE_INIT_TABLES $f16 0 300 16 9 1e39")))
  (call-leaf reject (call-leaf cstr (bytes "ETBE_INIT_TABLES 999 0 300 16 9 1e-46")))
  (call-leaf reject (call-leaf cstr (bytes "ETBE_SCALE_INPLACE 999 1e39")))
  (call-leaf reject (call-leaf cstr (bytes "ETBE_SCALE_INPLACE $f8 nan")))
  (call-leaf reject (call-leaf cstr (bytes "ETBE_BWD_UPDATE $b19200 $f300 $l16 $i16 $i16 $f16 $f1024 $i16 $i16 2 2 64 4 1 1 1 1e-46 1e-300 1e39")))
  (call-leaf reject (call-leaf cstr (bytes "ETBE_BWD_UPDATE $b19200 $f300 $l16 $i16 $i16 $f16 $b1024 $i16 $i16 2 2 64 4 1 1 1 1e39 -1e39 0")))
  (call-leaf reject (call-leaf cstr (bytes "ETBE_LN_RES_FWD $f1024 0 $f64 $f64 0 $f1023 $f16 $f16 16 64 1e-46")))
  (call-leaf reject (call-leaf cstr (bytes "ETBE_LN_RES_FWD $f1024 0 $f64 $f64 0 $f1024 $f16 $f16 16 64 -1e39")))
  (call-leaf reject (call-leaf cstr (bytes "ETBE_SHARD_PACK_VAR $f40 $f39 2 5 4 0 2 2,2 0,2 0,20 1e39")))
  (call-leaf reject (call-leaf cstr (bytes "ETBE_SHARD_PACK_VAR $f40 $i40 2 5 4 0 2 2,2 0,2 0,20 1e-46")))
  (call-leaf reject (call-leaf cstr (bytes "ETBE_SHARD_PACK_VAR $f40 $f40 2 5 4 0 2 2,2 0,2 0 1e39")))
  (return (call-leaf gset (offsetof G quiet) 0)))
