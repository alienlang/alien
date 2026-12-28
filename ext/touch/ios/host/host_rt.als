;;; ext/touch/ios/host/host_rt.als -- Messages, classes, strings and log lines.
;;;
;;; - A message to 0 does nothing and returns 0. A field of our own record at 0 traps, and a trap ends the app: test records.
;;; - A method implementation takes i64 and f64 only. Narrow arguments arrive with undefined upper bits: mask a u32 with
;;;   (bit-and x 4294967295), an int with (sar (shl x 32) 32), a BOOL with (bit-and x 255). An i64 result serves void, BOOL, int
;;;   and pointer methods alike.
;;; - A CGPoint or CGRect argument is its doubles, and a larger struct an address: arm64 only, never an x86-64 simulator.

;; ---- Messages ----

(def- send ((o i64) (sel i64)) -> i64 (return (msg o sel 0 0 0 0 0.0 0.0 0.0 0.0)))
(def- send-1 ((o i64) (sel i64) (a i64)) -> i64 (return (msg o sel a 0 0 0 0.0 0.0 0.0 0.0)))
(def- send-2 ((o i64) (sel i64) (a i64) (b i64)) -> i64 (return (msg o sel a b 0 0 0.0 0.0 0.0 0.0)))
(def- send-3 ((o i64) (sel i64) (a i64) (b i64) (c i64)) -> i64 (return (msg o sel a b c 0 0.0 0.0 0.0 0.0)))
(def- send-f ((o i64) (sel i64) (x f64)) -> i64 (return (msg o sel 0 0 0 0 x 0.0 0.0 0.0)))
(def- send-f2 ((o i64) (sel i64) (x f64) (y f64)) -> i64 (return (msg o sel 0 0 0 0 x y 0.0 0.0)))
(def- send-f4 ((o i64) (sel i64) (x f64) (y f64) (w f64) (h f64)) -> i64 (return (msg o sel 0 0 0 0 x y w h)))

;; Other shapes: a struct with one typed function pointer, laid over the word that holds objc_msgSend. h is the table or a state.
(struct-layout SendGetF (free0 i64) (f (c-fn ((o i64) (sel i64)) -> f64)))
(struct-layout SendF32 (f (c-fn ((o i64) (sel i64) (x f32)) -> i64)))
(struct-layout SendF32x3 (f (c-fn ((o i64) (sel i64) (x f32) (y f32) (z f32)) -> i64)))
(def- get-f ((h c-ptr) (o i64) (sel i64)) -> f64
  (if (= o 0) (return 0.0))
  (return (call-fn-ptr (field-get SendGetF f (ptr-cast h (ptr SendGetF))) o sel)))
(def- send-f32 ((h c-ptr) (o i64) (sel i64) (x f32)) -> i64
  (return (call-fn-ptr (field-get SendF32 f (ptr-cast h (ptr SendF32))) o sel x)))
(def- send-f32x3 ((h c-ptr) (o i64) (sel i64) (x f32) (y f32) (z f32)) -> i64
  (return (call-fn-ptr (field-get SendF32x3 f (ptr-cast h (ptr SendF32x3))) o sel x y z)))

;; ---- Addresses ----

(def- to-words ((p c-ptr)) -> (ptr i64 mut) (return (ptr-cast p (ptr i64 mut))))
(def- to-host ((p c-ptr)) -> (ptr Host mut) (return (ptr-cast p (ptr Host mut))))
(def- to-node ((p c-ptr)) -> (ptr Node mut) (return (ptr-cast p (ptr Node mut))))
(def- to-cells ((p c-ptr)) -> (ptr Cells mut) (return (ptr-cast p (ptr Cells mut))))
(def- to-context ((p c-ptr)) -> (ptr Context mut) (return (ptr-cast p (ptr Context mut))))
(def- load-word ((p i64)) -> i64 (if (= p 0) (return 0)) (return (ptr-load-i64 (call-leaf to-words p) 0)))

;; ---- Tables of our own functions ----

;; Each part keeps its method implementations and callbacks in a struct of typed function pointers, allocated once and kept in its
;; `..._calls` word of the table. The methods come first, in the order of their names.
;; - A leaf-addr is not an integer. A store into a typed field and a load with call-word make it one, for class_addMethod or a block.
;; - The compiler rejects a cycle of calls, and counts a leaf-addr as a call. Work that schedules itself again takes its own address
;;   from the table.
(def- call-word ((calls i64) (offset i64)) -> i64 (if (= calls 0) (return 0)) (return (call-leaf load-word (+ calls offset))))

;; Gives a leaf the bytes of an NSData as a slice. slot is the address of a table word that holds a leaf of type SliceWork, such as
;; (+ calls (offsetof ImageCalls on_bytes)). Object 0 gives an empty slice.
(struct-layout SliceWork (f (c-fn ((x i64) (y i64) (s (slice u8))) -> i64)))
(struct-layout WordsWork (f (c-fn ((x i64) (y i64) (p i64) (n i64)) -> i64)))
(def- to-words-work ((p c-ptr)) -> (ptr WordsWork) (return (ptr-cast p (ptr WordsWork))))
(def- with-data ((h (ptr Host)) (slot i64) (x i64) (y i64) (data i64)) -> i64
  (if (= slot 0) (return -1))
  (let ((p i64 (call-leaf send data (field-get Host bytes h))) (n i64 (call-leaf send data (field-get Host length h))))
    (if (= p 0) (set! n 0))
    (return (call-fn-ptr (field-get WordsWork f (call-leaf to-words-work slot)) x y p n))))

;; Adds n methods. names holds a selector and its type encoding for each, with a space after each word, because a string literal
;; has no escape for a zero byte. imps holds their addresses in the same order. 0, or -1 for a bad list. A method that the class already has
;; stays, since a category of the app gave it, and a category wins.
;; The copy loop is here and not in a leaf of its own, since --verify-ir follows a stack buffer only within one leaf.
(def- add-methods ((c i64) (imps (ptr i64)) (names (slice u8)) (n i64)) -> i64
  (if (= c 0) (return -1))
  (local-buf name 128)
  (local-buf types 64)
  (let ((i i64 0) (at0 i64 0) (k i64 0) (second i64 0))
    (while (< at0 (len names))
      (let ((ch i64 (at names at0)))
        (if (or (= i n) (>= k (if (= second 0) 128 64))) (return (if (and (= i n) (= ch 0)) 0 -1)))
        (if (= ch 32) (set! ch 0))
        (if (= second 0) (put! name k ch) (put! types k ch))
        (set! k (+ k 1))
        (if (= ch 0)
          (progn
            (if (= second 1) (c_add_method c (c_sel name) (ptr-load-i64 imps i) types))
            (set! i (+ i second)) (set! second (- 1 second)) (set! k 0))))
      (set! at0 (+ at0 1)))
    (return -1)))

;; Sends to the implementation above class c, which is the class that owns the calling method, with at most one argument.
(def- send-super ((o i64) (c i64) (sel i64) (a i64)) -> i64
  (alloca-fixed info Super
    (field-put! Super receiver info o)
    (field-put! Super class info (c_superclass c))
    (return (c_super info sel a))))

;; ---- Strings, all at +1 ----

;; A constant: (c_string 0 name 134217984) for (const-cstr name "text").

;; An NSString of UTF-8 bytes, without a leading byte order mark. Bad text gives an empty string. 0 only without memory.
(def- string-of ((h (ptr Host)) (s (slice u8))) -> i64
  (let ((o i64 (c_string_bytes 0 s 134217984 1)))
    (if (= o 0) (return (call-leaf send (call-leaf send (field-get Host class_nsstring h) (field-get Host alloc h)) (field-get Host init h))))
    (return o)))

;; ---- Log lines ----

(const-cstr log-text-format "%@")
(const-cstr log-number-format "%@: %d")
;; Logs an NSString and releases it.
(def- log-line ((line i64)) -> i64
  (let ((f i64 (c_string 0 log-text-format 134217984)))
    (if (and (!= f 0) (!= line 0)) (c_log f line))
    (c_release f) (c_release line)
    (return 0)))
;; Logs "what: number" and releases what, such as (c_string 0 name 134217984).
(def- log-number ((what i64) (x i64)) -> i64
  (let ((f i64 (c_string 0 log-number-format 134217984)))
    (if (and (!= f 0) (!= what 0)) (c_log_number f what x))
    (c_release f) (c_release what)
    (return 0)))

;; What a function answers before its port is written: one log line, and AM_IOS_ERR_UNSUPPORTED from an operation. what is a new
;; string. A test of a finished part requires that no such line appears. Delete both with their last use.
(def- stub-code ((what i64)) -> i64 (call-leaf log-line what) (return -100))
(def- stub-zero ((what i64)) -> i64 (call-leaf log-line what) (return 0))
