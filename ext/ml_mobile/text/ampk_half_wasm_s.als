;;; Binary16 kernels of the AMPK text operators on Wasm32. build_text.aln appends this file to ampk_ops_text_s.als.
;;; Without lane shifts and 32-bit lane sums, Typed Alien-S takes about twice as long to widen binary16 in V8 as the C
;;; intrinsics, so both leaves ask ampk_ops_text.c for its kernel.

;; Ask for the dots that the job describes.
(def- half_dots ((_wa i64) (_ps i64) (_g i64) (_m i64) (_n i64) (_ya i64) (_os i64)) -> i64 (return 35))

;; Ask for weighted sums of lanes values from the KV rows at va that otherwise match the job. Weights are at sca, 256 bytes
;; apart per query like the sums.
(def- half_sums ((j (slice u8 mut)) (va i64) (_step i64) (sca i64) (_tlen i64) (_qc i64) (lanes i64) (_ta i64)) -> i64
  (if (!= (len j) (+ (offsetof Job a) (+ (* 16 (sizeof Cell)) 2208))) (return 1))
  (field-put! Job p j 0 va) (field-put! Job q j 0 sca) (field-put! Job nb j 0 lanes)
  (return 36))
