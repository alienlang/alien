;;; The AOT-only half of the runtime. A build that joins this file has no bytecode loader
;;; and no interpreter, so its objects carry no am_vm_ or am_bc_ symbol at all, and code
;;; that is not AOT simply does not run.

;; Run one operation, which only an AOT module can answer here.
(def- engine-run ((app i64) (outv i64) (slot-addr i64) (op i64) (a i64) (b i64) (c i64)) -> (values i64 i64)
  (if (= (call-leaf get8 slot-addr (offsetof AmCodeSlot is_aot)) 0) (return (values -1 outv)))
  (let-mv ((x i64) (y i64)) (call-leaf vtable app outv slot-addr op a b c) (return (values x y))))

;; Bytecode is denied, not merely absent: the caller hears why.
(def- rt-vm-load ((app i64) (slot i64) (buf (ptr u8)) (n i64)) -> i64 (return -23))
