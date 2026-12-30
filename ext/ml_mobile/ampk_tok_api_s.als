;;; C ABI of the tokenizer: the pointer fields of ampk_tok_info and the error text. The leaves of tok_native.o do the
;;; work. They take every buffer as a base and a length and never see a stored pointer, so that unit needs no C calls.
;;; build_tok_api.aln compiles this file for each target and adds err_text, the NUL-terminated messages, and text_at, their
;;; address. A size_t and a stored pointer are usize, so one source serves LP64 and Wasm32. mlm_abi_check.aln compares the
;;; records and the prototypes with ampk_rt_internal.h and ampk.h.

;; ampk_prefix_info up to its META pointer, ampk_tok_info, ampk_model up to its role sizes, and ampk_err.
(struct-layout TokPrefix (table (array u64 71)) (meta usize))
(struct-layout TokInfo
  (sec usize) (sec_size u64)
  (family u32) (vocab u32) (merges u32) (ranges u32) (blob_bytes u32) (specials u32) (special_bytes u32)
  (tok_tab_off u64) (merge_off u64) (range_off u64) (blob_off u64)
  (trie usize) (trie_nodes u32) (has_user_defined u32)
  (vocab_idx usize) (vocab_idx_len u32) (byte_tok (array u32 256)))
(struct-layout TokModel
  (head (array u32 6)) (has_tok u32) (max_stack_used u32) (body (array u64 118)) (tok TokInfo)
  (sections (array usize 8)) (role_ptr (array usize 14)) (role_size (array u64 14)))
(struct-layout TokError (code u32) (message usize))
(struct-layout TokWord (word usize))

(extern-c validate ((meta c-ptr) (meta_n i64) (sec c-ptr) (sec_n i64) (rank c-ptr) (rank_n i64) (trie c-ptr)
                    (trie_n i64) (ctx c-ptr) (ctx_n i64)) -> i64 "ampk_tok_e9_validate")
(extern-c token-span ((ctx (ptr TokInfo)) (ctx_n i64) (sec c-ptr) (sec_n i64) (token i64)) -> i64 "ampk_tok_e9_token_span")
(extern-c build-index ((sec c-ptr) (sec_n i64) (ctx c-ptr) (ctx_n i64) (buf c-ptr) (buf_n i64)
                       (stack (slice u8 mut))) -> i64 "ampk_tok_e9_build_vocab_idx")
(extern-c check-args ((text u64) (size u64) (flags i64) (out u64) (cap i64) (family i64) (ranges i64)
                      (address_max u64)) -> i64 "ampk_view_tokenize_args")
(extern-c encode ((ctx (ptr TokInfo)) (ctx_n i64) (sec c-ptr) (sec_n i64) (trie c-ptr) (trie_n i64) (index c-ptr)
                  (index_n i64) (scratch c-ptr) (scratch_n i64) (text c-ptr) (text_n i64) (out c-ptr) (out_n i64)
                  (flags i64)) -> i64 "ampk_tok_s_encode")

;; Store code and the address of message line through e, unless it is null, and return code. Lines 1 to 23 are the results
;; of ampk_tok_e9_validate, and 24 to 30 those of ampk_view_tokenize_args plus 23. The messages are constant, so threads
;; that fail together share no memory that either one writes.
(def- fail ((e (ptr TokError mut)) (code i64) (line i64)) -> i32
  (if (ptr-null? e) (return code))
  (let ((p i64 0))
    (while (> line 1)
      (if (= (at err_text p) 0) (set! line (- line 1)))
      (set! p (+ p 1)))
    (field-put! TokError code e code)
    (field-put! TokError message e (+ (call-leaf text_at) p)))
  (return code))

;; Pass the pointers of a record to the leaves, which take them only as c-ptr parameters.
(def- validate_with ((meta c-ptr) (sec c-ptr) (sec_size i64) (rank c-ptr) (rank_size i64) (trie c-ptr) (trie_size i64)
                     (tok (ptr TokInfo mut))) -> i64
  (return (validate meta 512 sec sec_size rank rank_size trie trie_size (ptr-cast tok c-ptr) (sizeof TokInfo))))
(def- span_of ((tok (ptr TokInfo)) (sec c-ptr) (token i64)) -> i64
  (return (token-span tok (sizeof TokInfo) sec (field-get TokInfo sec_size tok) token)))
(def- index_with ((stack (slice u8 mut)) (tok (ptr TokInfo mut)) (sec c-ptr) (buf c-ptr) (size i64)) -> i64
  (return (build-index sec (field-get TokInfo sec_size tok) (ptr-cast tok c-ptr) (sizeof TokInfo) buf size stack)))
(def- encode_with ((tok (ptr TokInfo)) (sec c-ptr) (trie c-ptr) (index c-ptr) (scratch c-ptr) (src c-ptr) (size i64)
                   (out c-ptr) (cap i64) (flags i64)) -> i64
  (return (encode tok (sizeof TokInfo) sec (field-get TokInfo sec_size tok) trie (* 16 (field-get TokInfo trie_nodes tok))
                  index (* 4 (field-get TokInfo vocab_idx_len tok)) scratch 1572864 src size out (* 4 cap) flags)))

;; Validate the TOKENIZER section into tok, whose pointers are set only on success.
(def ampk_validate_tokenizer ((pi (ptr TokPrefix)) (sec c-ptr) (sec_size u64) (rank c-ptr) (rank_size u64) (trie c-ptr)
                              (trie_size u64) (tok (ptr TokInfo mut)) (e (ptr TokError mut))) -> i32
  (let ((rc i64 (call-leaf validate_with (if (ptr-null? pi) 0 (field-get TokPrefix meta pi)) sec sec_size rank rank_size
                           trie trie_size tok)))
    (if (!= rc 0) (return (call-leaf fail e 2 rc)))
    (field-put! TokInfo sec tok sec)
    (field-put! TokInfo trie tok (if (= (field-get TokInfo trie_nodes tok) 0) 0 trie))
    (return 0)))

;; The bytes of one token, inside the section.
(def ampk_token_bytes ((m (ptr TokModel)) (token i32) (bytes (ptr TokWord mut)) (size (ptr TokWord mut))) -> i32
  (attrs (visibility default))
  (if (or (ptr-null? m) (ptr-null? bytes) (ptr-null? size)) (return 1))
  (if (= (field-get TokModel has_tok m) 0) (return 4))
  (let* ((tok (ptr TokInfo) (ptr-field TokModel tok m)) (sec i64 (field-get TokInfo sec tok))
         (span i64 (call-leaf span_of tok sec token)))
    (if (< span 0) (return 1))
    (field-put! TokWord word bytes (+ sec (bit-and span 4294967295)))
    (field-put! TokWord word size (shr span 32))
    (return 0)))

;; Index the ordinary tokens in buf, or leave the index null when the leaf skips it.
(def ampk_tok_build_vocab_idx ((tok (ptr TokInfo mut)) (buf c-ptr) (size u64)) -> void
  (local-buf stack 384)
  (if (not (ptr-null? tok))
    (field-put! TokInfo vocab_idx tok
      (if (< (call-leaf index_with stack tok (field-get TokInfo sec tok) buf size) 0) 0 buf))))

;; Encode size bytes of src into at most cap ids. AMPK_ROLE_TOKENIZER_SCRATCH is role 12 of the model, and
;; AMPK_TOKENIZER_SCRATCH_BYTES is 1572864: 24 bytes for each of up to 65536 input bytes.
(def ampk_tokenize ((m (ptr TokModel mut)) (src c-ptr) (size usize) (flags u32) (out c-ptr) (cap i32)
                    (out_n (ptr i32 mut)) (e (ptr TokError mut))) -> i32
  (attrs (visibility default))
  (if (or (ptr-null? m) (ptr-null? out_n)) (return (call-leaf fail e 1 31)))
  (let* ((tok (ptr TokInfo) (ptr-field TokModel tok m)) (scratch i64 (field-at TokModel role_ptr m 12))
         (rc i64 (check-args src size flags out cap (if (= (field-get TokModel has_tok m) 0) 0 (field-get TokInfo family tok))
                             (field-get TokInfo ranges tok) (if (= (sizeof TokWord) 8) -1 4294967295))))
    (if (!= rc 0) (return (call-leaf fail e (if (= rc 4) 4 1) (+ rc 23))))
    (if (or (= scratch 0) (u< (field-at TokModel role_size m 12) 1572864)) (return (call-leaf fail e 8 32)))
    (let ((n i64 (call-leaf encode_with tok (field-get TokInfo sec tok) (field-get TokInfo trie tok)
                            (field-get TokInfo vocab_idx tok) scratch src size out cap flags)))
      (if (< n 0) (return (call-leaf fail e 1 33)))
      (ptr-put-i32! out_n 0 n)
      (return 0))))
