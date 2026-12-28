;;; Counts what the driver passes to each exported function of an Android leaf that takes or returns an address. The linker
;;; sends every such call of the driver to a forwarder (--wrap), which tagged_probe.aln appends to this file. So the counts
;;; stand for calls that reach the symbol of the leaf, whatever the source of the driver says.

(static-i64 rows 0) ; a table with three words per function: calls, parameters that held a 0xb4 address, and 0xb4 results

;; Count into the zeroed table at this address from now on.
(def tagged_probe_open ((table i64)) -> i64
  (static-set! rows table)
  (return 0))

;; The row of function i.
(def- row-of ((i i64)) -> (values (ptr i64 mut) i64) (return (values (+ (static-get rows) (* i 24)) 0)))

;; 1 if the top byte of v is 0xb4, and 0 otherwise.
(def- tagged ((v i64)) -> i64 (return (if (= (shr v 56) 180) 1 0)))

;; One more call of function i, whose parameters in mask held a 0xb4 address.
(def- entered ((i i64) (mask i64)) -> i64
  (let-mv ((row (ptr i64 mut)) (none i64)) (call-leaf row-of i)
    (ptr-put-i64! row 0 (+ (ptr-load-i64 row 0) 1))
    (ptr-put-i64! row 1 (bit-or (ptr-load-i64 row 1) mask)))
  (return 0))

;; Note the result r of function i and give it back.
(def- left ((i i64) (r i64)) -> i64
  (let-mv ((row (ptr i64 mut)) (none i64)) (call-leaf row-of i)
    (ptr-put-i64! row 2 (+ (ptr-load-i64 row 2) (call-leaf tagged r))))
  (return r))
