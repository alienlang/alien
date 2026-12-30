;;; The freestanding half of the runtime's allocation. There is no allocator, so an app
;;; starts in caller memory and destroy has nothing to give back: owns_slab is never set
;;; here, because only the hosted allocator sets it.

;; No allocator, so no app this way.
(def- rt-create ((profile i64) (mask i64) (cfg (ptr u8) :borrowed) (addr i64)) -> (ptr u8 mut) (return (null-ptr (ptr u8 mut))))

;; Caller memory stays the caller's.
(def- rt-slab-free ((app i64)) -> void (return))
