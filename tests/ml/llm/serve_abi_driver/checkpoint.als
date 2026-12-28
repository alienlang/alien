;;; tests/ml/llm/serve_abi_driver/checkpoint.als -- Writes the model directories that the engines load: config.json,
;;; safetensors files with one or two shards, their index, and tokenizer.json. The ck_* flags select the variants.

(extern-leaf c_mkdir "mkdir" ((path c-ptr) (mode i64)) -> i64)

;; One tensor of a checkpoint. `pattern` is the 32-bit word that fills the data, `d1` is 0 for a vector, and `extra` counts
;; bytes that the header claims beyond the shape.
(struct-layout Tensor (name c-ptr) (dtype i64) (d0 i64) (d1 i64) (pattern i64) (extra i64))
;; Tensors in file order, and how many.
(struct-layout Repo (n i64) (rows c-ptr) (flags i64))

;; Data types by number: 0 F32, 1 I32, 2 F16, 3 BF16.
(def- put_dtype ((d c-ptr) (k i64)) -> i64
  (if (= k 0) (return (call-leaf put_lit d (bytes "F32"))))
  (if (= k 1) (return (call-leaf put_lit d (bytes "I32"))))
  (if (= k 2) (return (call-leaf put_lit d (bytes "F16"))))
  (return (call-leaf put_lit d (bytes "BF16"))))

;; Address of tensor i.
(def- tensor ((r c-ptr) (i i64)) -> c-ptr
  (return (+ (call-leaf i64_at (+ r (offsetof Repo rows)) 0) (* i (sizeof Tensor)))))
;; Member of a tensor by its offset.
(def- tget ((p c-ptr) (off i64)) -> i64 (return (call-leaf i64_at (+ p off) 0)))
;; Bytes of data, without the extra ones.
(def- tensor_bytes ((p c-ptr)) -> i64
  (let ((d1 i64 (call-leaf tget p (offsetof Tensor d1))))
    (return (* (* (call-leaf tget p (offsetof Tensor d0)) (if (= d1 0) 1 d1))
               (if (< (call-leaf tget p (offsetof Tensor dtype)) 2) 4 2)))))

;; Append a tensor. The repository keeps the name.
(def- add_tensor ((r c-ptr) (name c-ptr) (dtype i64) (d0 i64) (d1 i64) (pattern i64)) -> c-ptr
  (let* ((n i64 (call-leaf i64_at r 0)) (p c-ptr (call-leaf tensor r n)))
    (call-leaf put64 (+ p (offsetof Tensor name)) 0 name)
    (call-leaf put64 (+ p (offsetof Tensor dtype)) 0 dtype)
    (call-leaf put64 (+ p (offsetof Tensor d0)) 0 d0)
    (call-leaf put64 (+ p (offsetof Tensor d1)) 0 d1)
    (call-leaf put64 (+ p (offsetof Tensor pattern)) 0 pattern)
    (call-leaf put64 (+ p (offsetof Tensor extra)) 0 0)
    (call-leaf put64 r 0 (+ n 1))
    (return p)))

;; Whether the repository has flag f.
(def- flag ((r c-ptr) (f i64)) -> i64
  (return (if (!= (bit-and (call-leaf i64_at (+ r (offsetof Repo flags)) 0) f) 0) 1 0)))

;; Weight in BF16 whose bytes are all `fill`, or F16 ones in an F16 checkpoint.
(def- add_weight ((r c-ptr) (name c-ptr) (d0 i64) (d1 i64) (fill i64)) -> c-ptr
  (if (= (call-leaf flag r (call-leaf ck_f16)) 1) (return (call-leaf add_tensor r name 2 d0 d1 0x3c003c00)))
  (return (call-leaf add_tensor r name 3 d0 d1 (* fill 0x01010101))))

;; Name "model.layers.<layer>.<tail>".
(def- layer_name ((tail (slice u8)) (layer i64)) -> c-ptr
  (let* ((q c-ptr (call-leaf z tail)) (p c-ptr (call-leaf raw 96)))
    (call-leaf fmt2 p (bytes "model.layers.%d.%s") layer q)
    (return p)))
;; Name stem followed by tail.
(def- with_tail ((tail (slice u8)) (stem c-ptr)) -> c-ptr
  (let* ((q c-ptr (call-leaf z tail)) (p c-ptr (call-leaf raw 128)))
    (call-leaf fmt2 p (bytes "%s%s") stem q)
    (return p)))

;; Projection k of a layer: 4-bit AWQ codes, zero points and scales, or one plain weight.
(def- add_projection ((r c-ptr) (awq i64) (stem c-ptr) (first i64) (n i64) (k i64)) -> i64
  (let ((name c-ptr 0) (p c-ptr 0))
    (if (= awq 0)
      (progn
        (set! p (if (and (= first 1) (= (call-leaf flag r (call-leaf ck_oversize)) 1))
                  (call-leaf add_tensor r (call-leaf with_tail (bytes ".weight") stem) 3 n k 0x3c3c3c3c)
                  (call-leaf add_weight r (call-leaf with_tail (bytes ".weight") stem) n k 0x3c)))
        (if (and (= first 1) (= (call-leaf flag r (call-leaf ck_oversize)) 1))
          (call-leaf put64 (+ p (offsetof Tensor extra)) 0 16))
        (return 0)))
    (call-leaf add_tensor r (call-leaf with_tail (bytes ".qweight") stem) 1 k (/ n 8) 0x22222222)
    (call-leaf add_tensor r (call-leaf with_tail (bytes ".qzeros") stem) 1 (/ k 128) (/ n 8) 0)
    (set! name (call-leaf with_tail (bytes ".scales") stem))
    (cond
      ((= (call-leaf flag r (call-leaf ck_awq_f16s)) 1)
       (call-leaf add_tensor r name 2 (/ k 128) n
           (if (= (call-leaf flag r (call-leaf ck_bad_scale)) 1) 0x6ce26ce2 0x38003800)))
      ((= (call-leaf flag r (call-leaf ck_awq_bf16s)) 1) (call-leaf add_tensor r name 3 (/ k 128) n 0x3f003f00))
      (else (call-leaf add_tensor r name 0 (/ k 128) n 0x3f000000)))
    (return 0)))

;; Tensors of one layer: hidden size 128, query width 512, key and value width 256.
(def- add_layer ((r c-ptr) (layer i64) (awq i64) (qk_norm i64) (ffn i64)) -> i64
  (let ((first i64 (if (= layer 0) 1 0)))
    (call-leaf add_weight r (call-leaf layer_name (bytes "input_layernorm.weight") layer) 128 0 0x3f)
    (if (and (= first 1) (= (call-leaf flag r (call-leaf ck_bad_dtype)) 1))
      (call-leaf add_tensor r (call-leaf layer_name (bytes "post_attention_layernorm.weight") layer) 1 128 0 0x01010101)
      (call-leaf add_weight r (call-leaf layer_name (bytes "post_attention_layernorm.weight") layer) 128 0 0x3f))
    (if (!= qk_norm 0)
      (progn
        (call-leaf add_weight r (call-leaf layer_name (bytes "self_attn.q_norm.weight") layer) 128 0 0x3f)
        (call-leaf add_weight r (call-leaf layer_name (bytes "self_attn.k_norm.weight") layer) 128 0 0x3f)))
    (call-leaf add_projection r awq (call-leaf layer_name (bytes "self_attn.q_proj") layer) first 512 128)
    (call-leaf add_projection r awq (call-leaf layer_name (bytes "self_attn.k_proj") layer) 0 256 128)
    (call-leaf add_projection r awq (call-leaf layer_name (bytes "self_attn.v_proj") layer) 0 256 128)
    (call-leaf add_projection r awq (call-leaf layer_name (bytes "self_attn.o_proj") layer) 0 128 512)
    (call-leaf add_projection r awq (call-leaf layer_name (bytes "mlp.gate_proj") layer) 0 ffn 128)
    (call-leaf add_projection r awq (call-leaf layer_name (bytes "mlp.up_proj") layer) 0 ffn 128)
    (return (call-leaf add_projection r awq (call-leaf layer_name (bytes "mlp.down_proj") layer) 0 128 ffn))))

;; All tensors of a model with vocabulary 256.
(def- build_repo ((layers i64) (awq i64) (qk_norm i64) (ffn i64) (flags i64)) -> c-ptr
  (let ((r c-ptr (call-leaf zeroed (sizeof Repo))) (i i64 0))
    (call-leaf put64 (+ r (offsetof Repo rows)) 0 (call-leaf raw (* (+ 3 (* layers 25)) (sizeof Tensor))))
    (call-leaf put64 (+ r (offsetof Repo flags)) 0 flags)
    (call-leaf add_weight r (call-leaf z (bytes "model.embed_tokens.weight")) 256
        (if (= (call-leaf flag r (call-leaf ck_bad_shape)) 1) 129 128) 0x3c)
    (call-leaf add_weight r (call-leaf z (bytes "model.norm.weight")) 128 0 0x3f)
    (if (= (call-leaf flag r (call-leaf ck_no_lm)) 0)
      (call-leaf add_weight r (call-leaf z (bytes "lm_head.weight")) 256 128 0x3c))
    (while (< i layers)
      (call-leaf add_layer r i awq qk_norm ffn)
      (set! i (+ i 1)))
    (return r)))

;; Write a whole file. Returns 0, or -1 on an error.
(def- save ((path c-ptr) (p c-ptr) (n i64)) -> i64
  (let* ((fd i64 (call-leaf int (call-leaf c_creat path 420))) (ok i64 0))
    (if (< fd 0) (return -1))
    (set! ok (call-leaf write_all fd p n))
    (if (!= (call-leaf int (call-leaf c_close fd)) 0) (return -1))
    (return (if (= ok 1) 0 -1))))
;; Write a file that holds the text s.
(def- save_text ((s (slice u8)) (path c-ptr)) -> i64
  (let* ((n i64 (len s)) (p c-ptr (call-leaf exact s)) (rc i64 (call-leaf save path p n)))
    (call-leaf release_last)
    (return rc)))
;; Append one NUL byte to a file. Returns 1, or 0 if it can't be opened or written.
(def- append_nul ((path c-ptr)) -> i64
  (let* ((fd i64 (call-leaf int (call-leaf c_open path 1))) (b c-ptr (call-leaf c_malloc 1)) (ok i64 0))
    (if (< fd 0) (return 0))
    (call-leaf put8 b 0 0)
    (call-leaf c_lseek fd 0 2)
    (set! ok (call-leaf write_all fd b 1))
    (call-leaf c_close fd)
    (call-leaf c_free b)
    (return ok)))
(extern-leaf c_lseek "lseek" ((fd i64) (off i64) (whence i64)) -> i64)

;; Header entry of tensor p, whose data starts at `off`. Returns its length.
(def- put_header_entry ((d c-ptr) (p c-ptr) (off i64)) -> i64
  (let* ((n i64 (call-leaf fmt1 d (bytes "\"%s\":{\"dtype\":\"") (call-leaf tget p (offsetof Tensor name))))
         (d1 i64 (call-leaf tget p (offsetof Tensor d1))))
    (set! n (+ n (call-leaf put_dtype (+ d n) (call-leaf tget p (offsetof Tensor dtype)))))
    (set! n (+ n (call-leaf fmt1 (+ d n) (bytes "\",\"shape\":[%d") (call-leaf tget p (offsetof Tensor d0)))))
    (if (!= d1 0) (set! n (+ n (call-leaf fmt1 (+ d n) (bytes ",%d") d1))))
    (return (+ n (call-leaf fmt2 (+ d n) (bytes "],\"data_offsets\":[%d,%d]}") off
                     (+ (+ off (call-leaf tensor_bytes p)) (call-leaf tget p (offsetof Tensor extra))))))))

;; Data of tensor p at d, with zeros for the extra bytes. Returns the length.
(def- put_data ((d c-ptr) (p c-ptr)) -> i64
  (let* ((n i64 (call-leaf tensor_bytes p)) (extra i64 (call-leaf tget p (offsetof Tensor extra)))
         (pattern i64 (call-leaf tget p (offsetof Tensor pattern))) (i i64 0))
    (while (< i (shr n 2))
      (call-leaf put32 d i pattern)
      (set! i (+ i 1)))
    (call-leaf c_memset (+ d n) 0 extra)
    (return (+ n extra))))

;; Write the safetensors file with the tensors whose number is `shard` modulo `shards`.
(def- write_shard ((path c-ptr) (r c-ptr) (shard i64) (shards i64)) -> i64
  (let* ((m i64 (call-leaf mark)) (count i64 (call-leaf i64_at r 0)) (i i64 shard) (off i64 0) (n i64 0)
         (head c-ptr (call-leaf raw (+ 16 (* count 256)))) (all c-ptr 0) (at i64 0) (rc i64 0))
    (call-leaf put8 head 0 123)
    (set! n 1)
    (while (< i count)
      (if (!= off 0) (set! n (+ n (call-leaf put_lit (+ head n) (bytes ",")))))
      (set! n (+ n (call-leaf put_header_entry (+ head n) (call-leaf tensor r i) off)))
      (set! off (+ (+ off (call-leaf tensor_bytes (call-leaf tensor r i)))
                   (call-leaf tget (call-leaf tensor r i) (offsetof Tensor extra))))
      (set! i (+ i shards)))
    (call-leaf put8 head n 125)
    (set! n (+ n 1))
    (set! all (call-leaf raw (+ (+ 8 n) off)))
    ;; The header has any length, so the data that follows it is built in an aligned block and copied.
    (call-leaf put64 all 0 n)
    (call-leaf c_memcpy (+ all 8) head n)
    (set! at (+ 8 n))
    (set! i shard)
    (while (< i count)
      (let* ((k i64 (call-leaf mark)) (p c-ptr (call-leaf tensor r i))
             (size i64 (+ (call-leaf tensor_bytes p) (call-leaf tget p (offsetof Tensor extra)))) (d c-ptr (call-leaf raw size)))
        (call-leaf put_data d p)
        (call-leaf c_memcpy (+ all at) d size)
        (set! at (+ at size))
        (call-leaf release k))
      (set! i (+ i shards)))
    (set! rc (call-leaf save path all at))
    (call-leaf release m)
    (return rc)))

;; Write model.safetensors.index.json. The first shard name leaves the directory (mode 1) or holds an escaped NUL (mode 2).
(def- write_index ((dir c-ptr) (r c-ptr) (mode i64)) -> i64
  (let* ((m i64 (call-leaf mark)) (count i64 (call-leaf i64_at r 0)) (d c-ptr (call-leaf raw (+ 64 (* count 160))))
         (n i64 (call-leaf put_lit d (bytes "{\"metadata\":{},\"weight_map\":{"))) (i i64 0) (rc i64 0))
    (while (< i count)
      (set! n (+ n (call-leaf fmt2 (+ d n) (bytes "%,\"%s\":\"") i
                       (call-leaf tget (call-leaf tensor r i) (offsetof Tensor name)))))
      (set! n (+ n (cond ((and (= mode 1) (= i 0)) (call-leaf put_lit (+ d n) (bytes "../evil.safetensors")))
                         ((and (= mode 2) (= i 0)) (call-leaf put_lit (+ d n) (bytes "nulprobe\\u0000b.safetensors")))
                         (else (call-leaf fmt1 (+ d n) (bytes "model-0000%d-of-00002.safetensors") (+ (bit-and i 1) 1))))))
      (set! n (+ n (call-leaf put_lit (+ d n) (bytes "\""))))
      (set! i (+ i 1)))
    (set! n (+ n (call-leaf put_lit (+ d n) (bytes "}}\n"))))
    (set! rc (call-leaf save (call-leaf join (bytes "/model.safetensors.index.json") dir) d n))
    (call-leaf release m)
    (return rc)))

;; Whether the byte-level tokenizer shows byte b as itself.
(def- printable ((b i64)) -> i64
  (return (if (or (and (>= b 33) (<= b 126)) (and (>= b 161) (<= b 172)) (and (>= b 174) (<= b 255))) 1 0)))

;; Append the UTF-8 character that stands for byte b in a byte-level vocabulary and return its length.
(def- put_byte_char ((d c-ptr) (b i64)) -> i64
  (let ((cp i64 b) (x i64 0))
    (if (= (call-leaf printable b) 0)
      (progn
        (set! cp 256)
        (while (< x b)
          (if (= (call-leaf printable x) 0) (set! cp (+ cp 1)))
          (set! x (+ x 1)))))
    (if (< cp 128)
      (progn
        (call-leaf put8 d 0 cp)
        (return 1)))
    (call-leaf put8 d 0 (bit-or 192 (shr cp 6)))
    (call-leaf put8 d 1 (bit-or 128 (bit-and cp 63)))
    (return 2)))

;; Write tokenizer.json: single bytes with their own number, twelve UTF-8 bytes from 128, and five JSON pieces from 200.
(def- write_tokenizer ((dir c-ptr)) -> i64
  (let* ((m i64 (call-leaf mark)) (d c-ptr (call-leaf raw 4096))
         (high c-ptr (call-leaf i32s (bytes "128 143 144 159 160 191 195 169 224 237 240 244")))
         (n i64 (call-leaf put_lit d (bytes "{\"version\":\"1.0\",\"added_tokens\":[],\"model\":{\"type\":\"BPE\",\"vocab\":{\"")))
         (b i64 33) (rc i64 0))
    (set! n (+ n (call-leaf put_byte_char (+ d n) 32)))
    (set! n (+ n (call-leaf put_lit (+ d n) (bytes "\":32"))))
    (while (<= b 126)
      (set! n (+ n (call-leaf put_lit (+ d n) (bytes ",\""))))
      (if (or (= b 34) (= b 92)) (set! n (+ n (call-leaf put_lit (+ d n) (bytes "\\")))))
      (call-leaf put8 d n b)
      (set! n (+ (+ n 1) (call-leaf fmt1 (+ d (+ n 1)) (bytes "\":%d") b)))
      (set! b (+ b 1)))
    (set! b 0)
    (while (< b 12)
      (set! n (+ n (call-leaf put_lit (+ d n) (bytes ",\""))))
      (set! n (+ n (call-leaf put_byte_char (+ d n) (call-leaf i32_at high b))))
      (set! n (+ n (call-leaf fmt1 (+ d n) (bytes "\":%d") (+ 128 b))))
      (set! b (+ b 1)))
    (set! n (+ n (call-leaf put_lit (+ d n)
                     (bytes ",\"true\":200,\"false\":201,\"{\\\"\":202,\"null\":203,\"\\\":\":204},\"merges\":[]}}\n"))))
    (set! rc (call-leaf save (call-leaf join (bytes "/tokenizer.json") dir) d n))
    (call-leaf release m)
    (return rc)))

;; Append the rope_scaling member that the flags of r ask for and return its length.
(def- put_rope ((d c-ptr) (r c-ptr)) -> i64
  (if (= (call-leaf flag r (call-leaf ck_rope_l3)) 1)
    (return (call-leaf put_lit d (bytes ",\"rope_scaling\":{\"rope_type\":\"llama3\",\"factor\":8.0,\"low_freq_factor\":1.0,\"high_freq_factor\":4.0,\"original_max_position_embeddings\":8192}"))))
  (if (= (call-leaf flag r (call-leaf ck_rope_bad)) 1)
    (return (call-leaf put_lit d (bytes ",\"rope_scaling\":{\"rope_type\":\"yarn\",\"factor\":2.0}"))))
  (if (= (call-leaf flag r (call-leaf ck_rope_null)) 1)
    (return (call-leaf put_lit d (bytes ",\"rope_scaling\":null"))))
  (if (= (call-leaf flag r (call-leaf ck_rope_part)) 1)
    (return (call-leaf put_lit d (bytes ",\"rope_scaling\":{\"rope_type\":\"llama3\",\"factor\":8.0}"))))
  (if (= (call-leaf flag r (call-leaf ck_rope_untyped)) 1)
    (return (call-leaf put_lit d (bytes ",\"rope_scaling\":{\"factor\":8.0,\"low_freq_factor\":1.0,\"high_freq_factor\":4.0,\"original_max_position_embeddings\":8192}"))))
  (if (= (call-leaf flag r (call-leaf ck_rope_conflict)) 1)
    (return (call-leaf put_lit d (bytes ",\"rope_scaling\":{\"rope_type\":\"llama3\",\"type\":\"yarn\",\"factor\":8.0,\"low_freq_factor\":1.0,\"high_freq_factor\":4.0,\"original_max_position_embeddings\":8192}"))))
  (if (= (call-leaf flag r (call-leaf ck_rope_same_type)) 1)
    (return (call-leaf put_lit d (bytes ",\"rope_scaling\":{\"rope_type\":\"llama3\",\"type\":\"llama3\",\"factor\":8.0,\"low_freq_factor\":1.0,\"high_freq_factor\":4.0,\"original_max_position_embeddings\":8192}"))))
  (if (= (call-leaf flag r (call-leaf ck_rope_default_dangling)) 1)
    (return (call-leaf put_lit d (bytes ",\"rope_scaling\":{\"rope_type\":\"default\",\"factor\":8.0}"))))
  (return 0))

;; Write config.json.
(def- write_config ((dir c-ptr) (r c-ptr) (qwen3 i64) (layers i64) (awq i64) (ffn i64)) -> i64
  (let* ((m i64 (call-leaf mark)) (d c-ptr (call-leaf raw 2048)) (n i64 (call-leaf put_lit d (bytes "{\"model_type\":"))) (rc i64 0))
    (set! n (+ n (if (!= qwen3 0) (call-leaf put_lit (+ d n) (bytes "\"qwen3\"")) (call-leaf put_lit (+ d n) (bytes "\"llama\"")))))
    (set! n (+ n (call-leaf fmt2 (+ d n)
                     (bytes ",\"hidden_size\":128,\"intermediate_size\":%d,\"num_hidden_layers\":%d,\"num_attention_heads\":4,")
                     ffn layers)))
    (set! n (+ n (call-leaf put_lit (+ d n)
                     (bytes "\"num_key_value_heads\":2,\"head_dim\":128,\"vocab_size\":256,\"max_position_embeddings\":4096,"))))
    (set! n (+ n (call-leaf put_lit (+ d n)
                     (bytes "\"rms_norm_eps\":1e-5,\"rope_theta\":500000.0,\"eos_token_id\":[254,255]"))))
    (if (!= awq 0)
      (set! n (+ n (call-leaf put_lit (+ d n) (bytes ",\"quantization_config\":{\"quant_method\":\"awq\",\"bits\":4,\"group_size\":128,\"version\":\"gemm\",\"zero_point\":true}")))))
    (if (= (call-leaf flag r (call-leaf ck_tie)) 1)
      (set! n (+ n (call-leaf put_lit (+ d n) (bytes ",\"tie_word_embeddings\":true")))))
    (if (= (call-leaf flag r (call-leaf ck_tie_false)) 1)
      (set! n (+ n (call-leaf put_lit (+ d n) (bytes ",\"tie_word_embeddings\":false")))))
    (set! n (+ n (call-leaf put_rope (+ d n) r)))
    (set! n (+ n (call-leaf put_lit (+ d n) (bytes "}\n"))))
    (set! rc (call-leaf save (call-leaf join (bytes "/config.json") dir) d n))
    (call-leaf release m)
    (return rc)))

;; Write a model directory. Returns 0 if every file was written.
(def- write_ckpt ((dir c-ptr) (qwen3 i64) (layers i64) (awq i64) (qk_norm i64) (ffn i64) (flags i64)) -> i64
  (let* ((m i64 (call-leaf mark)) (r c-ptr (call-leaf build_repo layers awq qk_norm ffn flags)) (rc i64 0)
         (split i64 (bit-or (bit-or (call-leaf ck_shard) (call-leaf ck_traversal)) (call-leaf ck_nulname))))
    (call-leaf c_mkdir dir 493)
    (set! rc (call-leaf write_config dir r qwen3 layers awq ffn))
    (if (!= (bit-and flags split) 0)
      (progn
        (set! rc (bit-or rc (call-leaf write_shard (call-leaf join (bytes "/model-00001-of-00002.safetensors") dir) r 0 2)))
        (set! rc (bit-or rc (call-leaf write_shard (call-leaf join (bytes "/model-00002-of-00002.safetensors") dir) r 1 2)))
        (set! rc (bit-or rc (call-leaf write_index dir r (cond ((= (call-leaf flag r (call-leaf ck_traversal)) 1) 1)
                                                               ((= (call-leaf flag r (call-leaf ck_nulname)) 1) 2)
                                                               (else 0))))))
      (set! rc (bit-or rc (call-leaf write_shard (call-leaf join (bytes "/model.safetensors") dir) r 0 1))))
    (if (= (call-leaf flag r (call-leaf ck_tokenizer)) 1) (set! rc (bit-or rc (call-leaf write_tokenizer dir))))
    (call-leaf release m)
    (return rc)))
