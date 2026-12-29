;;; ext/ml_mobile/ampk_tok_s.als -- Special-token split and literal passes of ampk_tokenize.
;;; The build joins leaves/ampk_tok_e9_s.als (TokCtx, trie, BPE), leaves/ampk_tokenize_view_s.als (piece scanner) and
;;; this file into tok_native.o. TokCtx carries every offset and count, so the pointers of ampk_tok_info arrive as slices
;;; and all seven buffers fit in one call. Sub-slices come from those slices only, which Wasm32 needs.

;; Append the tokens of literal text to out[0..cnt), one scanner piece at a time. Returns the new count or -1.
(def- tok_literal ((ctx (slice u8)) (sec (slice u8)) (vidx (slice u8)) (scratch (slice u8 mut))
                   (text (slice u8)) (out (slice u8 mut)) (cnt i64) (wo i64)) -> i64
  (if (or (< (len ctx) (sizeof TokCtx)) (u> (len text) 65536)) (return -1))
  (let ((off i64 (field-get TokCtx range_off ctx 0)) (bytes i64 (* 12 (field-get TokCtx ranges ctx 0)))
        (family i64 (field-get TokCtx family ctx 0)) (pos i64 0))
    (if (or (< (len sec) 0) (u> off (len sec)) (u> bytes (- (len sec) off))) (return -1))
    (slice-sub ranges sec off bytes)
    (while (u< pos (len text))
      (slice-sub rest text pos (- (len text) pos))
      (let ((n i64 (call-leaf ampk_view_piece rest ranges family)))
        (if (or (= n 0) (u> n (len rest))) (return -1))
        (slice-sub piece rest 0 n)
        (set! cnt (call-leaf tok_encode_bpe_piece sec vidx ctx scratch piece out cnt wo))
        (if (< cnt 0) (return -1))
        (set! pos (+ pos n))))
    (return cnt)))

;; Encode text into out and return the token count, or -1 when out is too small. A token covers at least one byte, so
;; only an out with fewer slots than text has bytes can overflow. It gets a counting pass first and stays unwritten.
;; Bit 0 of flags matches all special tokens. User-defined ones always match.
(def ampk_tok_s_encode ((ctx (slice u8)) (sec (slice u8)) (trie (slice u8)) (vidx (slice u8))
                        (scratch (slice u8 mut)) (text (slice u8)) (out (slice u8 mut)) (flags i64)) -> i64
  (if (or (slice-null? ctx) (< (len ctx) (sizeof TokCtx)) (u> (len text) 65536)) (return -1))
  (let* ((cap i64 (shr (len out) 2)) (end i64 (len text)) (wo i64 (if (< cap end) 0 1))
         (parse i64 (if (= (field-get TokCtx specials ctx 0) 0) 0 (bit-and flags 1)))
         (scan i64 (bit-or parse (field-get TokCtx has_user_defined ctx 0))))
    (while (= 1 1)
      (let ((cnt i64 0) (lit i64 0))
        (while (u< lit end)
          (let ((hit i64 (if (= scan 0) end lit)) (m i64 -1))
            (while (u< hit end)
              (set! m (call-leaf tok_trie_longest trie (field-get TokCtx trie_nodes ctx 0) text hit end parse))
              (if (>= m 0) (break))
              (set! hit (+ hit 1)))
            (if (u> hit end) (return -1))
            (slice-sub part text lit (- hit lit))
            (set! cnt (call-leaf tok_literal ctx sec vidx scratch part out cnt wo))
            (set! lit hit)
            (if (and (>= cnt 0) (>= m 0))
              (progn
                (set! cnt (call-leaf tok_emit out cnt cap wo (bit-and m 4294967295)))
                (set! lit (+ hit (shr m 32)))))
            (if (< cnt 0) (return -1))))
        (if (!= wo 0) (return cnt))
        (set! wo 1)))))
