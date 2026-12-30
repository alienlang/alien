
;;; Records of C as plain bytes, so that one null check covers every field.
(struct-layout RunModelBytes (b (array u8 3792))) ; @native
(struct-layout RunPrefixBytes (b (array u8 576)))
(struct-layout RunErrBytes (b (array u8 16))) ; @native
(struct-layout RunModelBytes (b (array u8 3656))) ; @wasm32
(struct-layout RunErrBytes (b (array u8 8))) ; @wasm32
