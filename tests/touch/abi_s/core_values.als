;;; C test entry points for the canonical arena and tagged value layouts.

;; Unsigned subtraction rejects an address below base without stripping its tag.
(def am_t_arena_contains ((ar (ptr AmArena)) (p c-ptr) (n u64)) -> i32
  (if (ptr-null? ar) (return 0))
  (let ((base u64 (ptr-addr (field-get AmArena base ar)))
        (used u64 (field-get AmArena used ar)))
    (return (if (and (!= base 0) (u>= used n) (u<= (- (ptr-addr p) base) (- used n))) 1 0))))

;; Check the header, its provenance, and the complete payload before lending an object.
(def am_t_ptr_valid ((ar (ptr AmArena)) (p c-ptr) (tag u32)) -> i32
  (if (or (!= (bit-and (ptr-addr p) 7) 0) (= (call-leaf am_t_arena_contains ar p (sizeof AmObjHdr)) 0))
    (return 0))
  (let ((h (ptr AmObjHdr) (ptr-cast p (ptr AmObjHdr))))
    (if (or (!= (field-get AmObjHdr kind_tag h) (bit-and tag 255))
            (!= (field-get AmObjHdr arena_id h) (field-get AmArena arena_id ar)))
      (return 0))
    (return (call-leaf am_t_arena_contains ar p (+ (sizeof AmObjHdr) (field-get AmObjHdr payload_len h))))))

;; The pointer array reader supplies an address word; recover the canonical type.
(def- as-arena ((p c-ptr)) -> (ptr AmArena)
  (return (ptr-cast p (ptr AmArena))))

;; Recover the typed header only after provenance was checked.
(def- as-header ((p c-ptr)) -> (ptr AmObjHdr)
  (return (ptr-cast p (ptr AmObjHdr))))

;; Read the canonical struct field count after the fixed payload prefix was checked.
(def- struct-count ((p c-ptr)) -> u32
  (return (field-get AmStructObj field_count (ptr-cast p (ptr AmStructObj)))))

;; Like the header helper, the first arena containing the header owns the verdict.
(def- space-of ((c (ptr AmExecCtx)) (p c-ptr)) -> (ptr AmArena)
  (let ((i i64 0) (n i64 (field-get AmExecCtx nspaces c)))
    (while (< i n)
      (let ((ar (ptr AmArena) (call-leaf as-arena (field-at AmExecCtx spaces c i))))
        (if (!= (call-leaf am_t_arena_contains ar p (sizeof AmObjHdr)) 0) (return ar)))
      (set! i (+ i 1))))
  (return (null-ptr)))

;; Resolve the tag and enforce each payload's shape before publishing a borrowed address.
(def am_t_val_obj ((c (ptr AmExecCtx)) (v u64) (tag i32)) -> c-ptr
  (if (!= (bit-and v 7) tag) (return 0))
  (let* ((p c-ptr (bit-and v -8)) (ar (ptr AmArena) (call-leaf space-of c p)))
    (if (ptr-null? ar) (return 0))
    (if (= (call-leaf am_t_ptr_valid ar p (bit-and tag 7)) 0) (return 0))
    (let* ((h (ptr AmObjHdr) (call-leaf as-header p)) (n i64 (field-get AmObjHdr payload_len h)))
      (if (or (and (= tag 3) (!= (bit-and n 7) 0))
              (and (= tag 6) (!= n 16))
              (and (= tag 5) (< n (- (sizeof AmVNodeObj) (sizeof AmObjHdr)))))
        (return 0))
      (if (= tag 4)
        (progn
          (if (< n (- (sizeof AmStructObj) (sizeof AmObjHdr))) (return 0))
          (if (!= (+ (- (sizeof AmStructObj) (sizeof AmObjHdr)) (* (call-leaf struct-count p) 8)) n)
            (return 0))))
      (return p))))

;; Failed accessors leave both output words as the caller supplied them.
(def am_t_val_get_str ((c (ptr AmExecCtx)) (v u64) (bytes (ptr u64 mut)) (n (ptr u32 mut))) -> i32
  (let ((p c-ptr (call-leaf am_t_val_obj c v 2)))
    (if (ptr-null? p) (return 0))
    (ptr-put-u64! bytes 0 (+ (ptr-addr p) (sizeof AmObjHdr)))
    (ptr-put-u32! n 0 (field-get AmObjHdr payload_len (call-leaf as-header p)))
    (return 1)))

;; The validated vector payload consists of consecutive eight-byte values.
(def am_t_val_get_vec ((c (ptr AmExecCtx)) (v u64) (elems (ptr u64 mut)) (n (ptr u32 mut))) -> i32
  (let ((p c-ptr (call-leaf am_t_val_obj c v 3)))
    (if (ptr-null? p) (return 0))
    (ptr-put-u64! elems 0 (+ (ptr-addr p) (sizeof AmObjHdr)))
    (ptr-put-u32! n 0 (shr (field-get AmObjHdr payload_len (call-leaf as-header p)) 3))
    (return 1)))
