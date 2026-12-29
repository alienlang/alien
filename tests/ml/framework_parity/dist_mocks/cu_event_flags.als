;;; Adds cuEventRecordWithFlags to the mock CUDA library of ext/ml/mock_libcuda.c, which has no such function. The runtime
;;; admits a distributed graph only when the driver has it.

(extern-leaf event_record "cuEventRecord" ((event u64) (stream u64)) -> i32)

(def event_record_flags ((event u64) (stream u64) (flags u32)) -> i32 (attrs (link-name "cuEventRecordWithFlags"))
  (return (call-leaf event_record event stream)))
