;;; Exact-size uninitialized host allocations, kept outside modules containing mutable state or callback addresses.
(extern-leaf malloc ((n u64)) -> u64)
(extern-leaf free ((p u64)) -> void)

;; Preserve addresses as unsigned full-width words at the host boundary.
(def host_alloc ((n u64)) -> u64 (return (call-leaf malloc n)))
(def host_free ((p u64)) -> void (call-leaf free p))
;; Pointer reconstruction is confined to the module that owns the memory access.
(def- word_ptr ((p u64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- dword_ptr ((p u64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
;; One cell per allocation makes Memcheck observe unwritten output and exact boundaries.
(def host_load ((p u64)) -> u64
  (let-mv ((q (ptr u64 mut)) (unused i64)) (call-leaf word_ptr p) (return (ptr-load-u64 q 0))))
(def host_store ((p u64) (v u64)) -> void
  (let-mv ((q (ptr u64 mut)) (unused i64)) (call-leaf word_ptr p) (ptr-put-u64! q 0 v)))
(def host_load32 ((p u64)) -> i64
  (let-mv ((q (ptr u32 mut)) (unused i64)) (call-leaf dword_ptr p) (return (ptr-load-u32 q 0))))
