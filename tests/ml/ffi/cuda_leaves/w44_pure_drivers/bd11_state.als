;;; State that the BD11 driver shares with the fake CUDA functions, which C calls without a user pointer.

(static-buf state 262144 :align 64)
(static-data addrs (array u64 1) ((static-addr state)) :ro)
(def bd11_state () -> i64 (return (table-ref addrs 0)))
