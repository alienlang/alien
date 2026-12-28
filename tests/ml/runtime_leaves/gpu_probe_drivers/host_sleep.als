;;; The function that busy_stream.aln and fake_cuda_driver.aln give to cuLaunchHostFunc, a CUhostFn: void (*)(void *).

(extern-leaf c_usleep "usleep" ((us i64)) -> i64)

;; Sleeps for as many microseconds as the pointer says.
(def host_sleep ((us c-ptr)) -> void
  (call-leaf c_usleep us)
  (return))
