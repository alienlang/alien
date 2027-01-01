;;; Fault injection in front of the Pure-Alien mock NCCL DSO (ext/ml/rt_aln/ffi/mock_libnccl_dso.aln), for tests/ml/gpu/plan/m39_plan_optim_prof_test.aln. The build renames
;;; ncclGroupEnd of the mock to mock_base_ncclGroupEnd, and the one here takes its place.

(extern-leaf base_group_end "mock_base_ncclGroupEnd" () -> i32)
;; The slice passes its address and then its length, which getenv ignores.
(extern-leaf c_getenv "getenv" ((name (slice u8))) -> c-ptr)
(extern-leaf c_access "access" ((path c-ptr) (mode i32)) -> i32)
(const-cstr fault-var "M39_FAIL_GROUP_END")

;; Returns ncclInternalError without ending the group while the file named by M39_FAIL_GROUP_END exists.
(def group_end_or_fail () -> i32 (attrs (link-name "ncclGroupEnd"))
  (let ((path i64 (call-leaf c_getenv fault-var)))
    (if (!= path 0)
      (if (= (call-leaf c_access path 0) 0) (return 3)))
    (return (call-leaf base_group_end))))
