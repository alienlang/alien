;;; bench/touch/napi/am_napi_decode.als -- Turns the wire form of a JS VNode tree into engine values for the Node addon.
;;;
;;; Little-endian node: kind, has_style, prop_count, bind_count, has_extra, pad (u8 each), child_count (u16), key (i64),
;;; then 17 i32 style words if has_style, prop_count properties (id u16, is_str u8, pad u8, then an i32 or a u16 length
;;; and its bytes), bind_count bindings (event u8, handler u32), an extra list (count u8, then i64 words) if has_extra,
;;; and child_count nodes. js_boundary_bench.js writes it.
;;;
;;; The engine calls and their order are those of the recursive C decoder this replaces, so arena use is the same. Every
;;; failure is -1, the only code the engine callbacks reported. An integer n is the engine value n << 3 and nil is 1.
;;;
;;; The caller owns two buffers, zeroed once for each tree: `work`, the seven VNode arguments with 17 words of scratch after
;;; them, and `err`, the engine's i32 error code. They come over the C ABI because --verify-ir can't follow a leaf's own stack
;;; buffer through helpers that spill its address.

(extern-c mk-str ((ctx c-ptr) (p c-ptr) (n u32) (err (ptr u8 mut))) -> u64 "am_rt_mk_str")
(extern-c mk-pair ((ctx c-ptr) (a u64) (b u64) (err (ptr u8 mut))) -> u64 "am_rt_mk_pair")
(extern-c mk-vec ((ctx c-ptr) (p (ptr u8)) (n u32) (err (ptr u8 mut))) -> u64 "am_rt_mk_vec")
(extern-c mk-node ((ctx c-ptr) (p (ptr u8)) (n u32) (err (ptr u8 mut))) -> u64 "am_rt_mk_vnode")
(extern-c alloc ((size u64)) -> c-ptr "malloc")
(extern-c release ((p c-ptr)) -> void "free")
(extern-c copy ((dest (ptr u8 mut)) (src (ptr u8)) (n u64)) -> c-ptr "memcpy")

;; Decode one property at `pos`; returns the position after it, or -1, and its (id . value) pair.
(def- node-prop ((ctx c-ptr) (wire (slice u8)) (pos i64)) -> (values i64 u64)
  (if (> pos (- (len wire) 4)) (return (values -1 1)))
  (let ((head i64 (load-u32 wire pos)) (value u64 1))
    (set! pos (+ pos 4))
    (local-buf err 4)
    (if (= (bit-and head 0xff0000) 0)
      (progn
        (if (> pos (- (len wire) 4)) (return (values -1 1)))
        (set! value (shl (load-i32 wire pos) 3))
        (set! pos (+ pos 4)))
      (progn
        (if (> pos (- (len wire) 2)) (return (values -1 1)))
        (let ((n i64 (load-u16 wire pos)) (p c-ptr (null-ptr c-ptr)))
          (set! pos (+ pos 2))
          (if (> n (- (len wire) pos)) (return (values -1 1)))
          (set! p (+ (slice-addr wire) pos))
          (set! value (mk-str ctx p n err))
          (set! pos (+ pos n))
          (if (!= (load-u32 err 0) 0) (return (values -1 1))))))
    (set! value (mk-pair ctx (shl (bit-and head 0xffff) 3) value err))
    (return (values (if (= (load-u32 err 0) 0) pos -1) value))))

;; Decode `count` properties into a vector; returns the position after them, or -1, and the vector. The caller has checked
;; that there are at most 64: with the check here, the compiler would drop the bounds check of the store, and --verify-ir
;; could no longer prove it.
(def- many-props ((ctx c-ptr) (wire (slice u8)) (pos i64) (count i64)) -> (values i64 u64)
  (local-buf vals 512)
  (let ((i i64 0))
    (while (< i count)
      (let-mv ((next i64) (value u64)) (call-leaf node-prop ctx wire pos)
        (if (< next 0) (return (values -1 1)))
        (put-u64! vals (* i 8) value)
        (set! pos next))
      (set! i (+ i 1))))
  (local-buf err 4)
  (let ((props u64 (mk-vec ctx vals count err)))
    (return (values (if (= (load-u32 err 0) 0) pos -1) props))))

;; Decode everything but the children of the node at `pos` into the arguments in `work`. Returns the position after it, or
;; -1, and its child count.
(def- node-args ((work (slice u8 mut)) (err (slice u8 mut)) (ctx c-ptr) (wire (slice u8)) (pos i64)) -> (values i64 i64)
  (if (or (> pos (- (len wire) 16)) (!= (len work) 192) (!= (len err) 4)) (return (values -1 0)))
  (slice-sub node wire pos 16)
  (slice-sub vals work 56 136)
  (let ((head i64 (load-u64 node 0)))
    (put-u64! work 0 (shl (bit-and head 255) 3))
    (put-u64! work 8 (shl (load-u64 node 8) 3))
    (put-u64! work 16 1)
    (put-u64! work 24 1)
    (put-u64! work 32 1)
    (put-u64! work 40 1)
    (put-u64! work 48 1)
    (set! pos (+ pos 16))
    (if (!= (bit-and head 0xff00) 0)
      (progn
        (if (> pos (- (len wire) 68)) (return (values -1 0)))
        (slice-sub words wire pos 68)
        (put-u64! vals 0 (shl (load-i32 words 0) 3))
        (put-u64! vals 8 (shl (load-i32 words 4) 3))
        (put-u64! vals 16 (shl (load-i32 words 8) 3))
        (put-u64! vals 24 (shl (load-i32 words 12) 3))
        (put-u64! vals 32 (shl (load-i32 words 16) 3))
        (put-u64! vals 40 (shl (load-i32 words 20) 3))
        (put-u64! vals 48 (shl (load-i32 words 24) 3))
        (put-u64! vals 56 (shl (load-i32 words 28) 3))
        (put-u64! vals 64 (shl (load-i32 words 32) 3))
        (put-u64! vals 72 (shl (load-i32 words 36) 3))
        (put-u64! vals 80 (shl (load-i32 words 40) 3))
        (put-u64! vals 88 (shl (load-i32 words 44) 3))
        (put-u64! vals 96 (shl (load-i32 words 48) 3))
        (put-u64! vals 104 (shl (load-i32 words 52) 3))
        (put-u64! vals 112 (shl (load-i32 words 56) 3))
        (put-u64! vals 120 (shl (load-i32 words 60) 3))
        (put-u64! vals 128 (shl (load-i32 words 64) 3))
        (put-u64! work 40 (mk-vec ctx vals 17 err))
        (if (!= (load-u32 err 0) 0) (return (values -1 0)))
        (set! pos (+ pos 68))))
    (let ((props i64 (bit-and (shr head 16) 255)))
      (cond
        ((= props 1)
         (let-mv ((next i64) (value u64)) (call-leaf node-prop ctx wire pos)
           (if (< next 0) (return (values -1 0)))
           (put-u64! vals 0 value)
           (set! pos next))
         (put-u64! work 16 (mk-vec ctx vals 1 err))
         (if (!= (load-u32 err 0) 0) (return (values -1 0))))
        ((> props 64) (return (values -1 0)))
        ((!= props 0)
         (let-mv ((next i64) (value u64)) (call-leaf many-props ctx wire pos props)
           (if (< next 0) (return (values -1 0)))
           (put-u64! work 16 value)
           (set! pos next)))))
    (let ((binds i64 (bit-and (shr head 24) 255)))
      (if (!= binds 0)
        (let ((i i64 0))
          (if (> binds 16) (return (values -1 0)))
          (while (< i binds)
            (if (> pos (- (len wire) 5)) (return (values -1 0)))
            (put-u64! vals (* i 8) (mk-pair ctx (shl (at wire pos) 3) (shl (load-u32 wire (+ pos 1)) 3) err))
            (if (!= (load-u32 err 0) 0) (return (values -1 0)))
            (set! i (+ i 1))
            (set! pos (+ pos 5)))
          (put-u64! work 24 (mk-vec ctx vals binds err))
          (if (!= (load-u32 err 0) 0) (return (values -1 0))))))
    (if (!= (bit-and (shr head 32) 255) 0)
      (progn
        (if (>= pos (len wire)) (return (values -1 0)))
        (let ((n i64 (at wire pos)) (i i64 0))
          (set! pos (+ pos 1))
          (if (or (> n 8) (> pos (- (len wire) (* n 8)))) (return (values -1 0)))
          (while (< i n)
            (put-u64! vals (* i 8) (shl (load-u64 wire pos) 3))
            (set! i (+ i 1))
            (set! pos (+ pos 8)))
          (put-u64! work 48 (mk-vec ctx vals n err))
          (if (!= (load-u32 err 0) 0) (return (values -1 0))))))
    (return (values pos (shr head 48)))))

;; Decode the `count` children of a root whose own arguments are in `work`. `frames` holds nine words for each open
;; parent: its arguments, its child count, and how many of its own parent's children were still missing. `done` stacks the
;; finished values, so the children of a parent are always its top `count` words. Returns 0 or -1, and the root's value.
(def- decode-children ((work (slice u8 mut)) (err (slice u8 mut)) (ctx c-ptr) (wire (slice u8)) (pos i64) (count i64)
                       (frames c-ptr) (done (ptr u64 mut))) -> (values i64 u64)
  (if (or (!= (len work) 192) (!= (len err) 4)) (return (values -1 0)))
  (slice-sub args work 0 56)
  (let ((depth i64 0) (left i64 0) (top i64 0) (frame c-ptr (null-ptr c-ptr)))
    (set! frame (ptr-addr frames))
    (while (>= pos 0)
      (if (!= count 0)
        (progn
          ;; Open a parent. A child may sit at depth 256 at most, and each open parent used 16 bytes of `wire`.
          (if (= depth 256) (return (values -1 0)))
          (copy (ptr-cast frame (ptr u8 mut)) work 56)
          (let ((f (ptr u64 mut) (ptr-cast frame (ptr u64 mut))))
            (ptr-put-u64! f 7 count)
            (ptr-put-u64! f 8 left))
          (set! left count)
          (set! depth (+ depth 1))
          (set! frame (+ (ptr-addr frame) 72)))
        (let ((value u64 (mk-node ctx args 7 err)))
          (if (!= (load-u32 err 0) 0) (return (values -1 0)))
          (ptr-put-u64! done top value)
          (set! top (+ top 1))
          (set! left (- left 1))
          (while (= left 0)
            ;; Close every parent that has all its children.
            (set! frame (- (ptr-addr frame) 72))
            (let ((f (ptr u64) (ptr-cast frame (ptr u64))) (kids c-ptr (null-ptr c-ptr)))
              (let ((n i64 (ptr-load-u64 f 7)))
                (copy work (ptr-cast frame (ptr u8)) 56)
                (set! left (- (ptr-load-u64 f 8) 1))
                (set! top (- top n))
                (set! kids (+ (ptr-addr done) (* top 8)))
                (put-u64! work 32 (mk-vec ctx (ptr-cast kids (ptr u8)) n err))))
            (if (!= (load-u32 err 0) 0) (return (values -1 0)))
            (set! value (mk-node ctx args 7 err))
            (if (!= (load-u32 err 0) 0) (return (values -1 0)))
            (set! depth (- depth 1))
            (if (= depth 0)
              (progn
                (if (!= pos (len wire)) (return (values -1 0)))
                (return (values 0 value))))
            (ptr-put-u64! done top value)
            (set! top (+ top 1)))))
      (let-mv ((next i64) (children i64)) (call-leaf node-args work err ctx wire pos)
        (set! pos next)
        (set! count children)))
    (return (values -1 0))))

;; Decode the one tree that fills all `n` bytes at `data` and store its value in `out`; returns 0 or -1. The result is i64
;; because --verify-ir can't read the dump of a module that has both an i32 and a pointer made from a c-ptr.
(def am_napi_decode ((work (slice u8 mut)) (err (slice u8 mut)) (ctx c-ptr) (data c-ptr) (n u64) (out (ptr u64 mut))) -> i64
  (if (or (ptr-null? data) (u< n 16) (u> n 0x7fffffffffffffff) (!= (len work) 192) (!= (len err) 4)) (return -1))
  (let ((wire (slice u8) (slice-from-addr (ptr-addr data) n)))
    (let-mv ((pos i64) (count i64)) (call-leaf node-args work err ctx wire 0)
      (if (< pos 0) (return -1))
      (if (= count 0)
        (progn
          (slice-sub args work 0 56)
          (let ((value u64 (mk-node ctx args 7 err)))
            (if (or (!= (load-u32 err 0) 0) (!= pos n)) (return -1))
            (ptr-put-u64! out 0 value)
            (return 0))))
      ;; A node takes at least 16 bytes, which bounds the open parents and the finished values.
      (let* ((nodes i64 (shr n 4)) (size i64 (* 72 (if (< nodes 256) nodes 256)))
             (frames c-ptr (alloc (+ size (* nodes 8)))) (done c-ptr (null-ptr c-ptr)))
        (if (ptr-null? frames) (return -1))
        (set! done (+ (ptr-addr frames) size))
        (let-mv ((rc i64) (value u64)) (call-leaf decode-children work err ctx wire pos count frames
                                         (ptr-cast done (ptr u64 mut)))
          (release frames)
          (if (= rc 0) (ptr-put-u64! out 0 value))
          (return rc))))))
