;;; Freestanding Vulkan job dispatch: stages a job's host slices, runs one op, and frees every handle.
;;; Typed Alien-S reserves the rt_ symbol prefix, so the leaf calls and exports vkdisp_ names and
;;; each link binds them to the rt_vulkan_* symbols of rt_vulkan_ops.c and rt_vulkan_dispatch.h.

(struct-layout VkInput (data c-ptr) (bytes usize) (present u8))
(struct-layout VkCopy3D (n0 u32) (n1 u32) (n2 u32) (src_off u64) (src_s0 u64) (src_s1 u64)
  (dst_off u64) (dst_s0 u64) (dst_s1 u64))
(struct-layout VkJob (op u32) (in0 VkInput) (in1 VkInput) (in2 VkInput) (out c-ptr) (out_bytes usize)
  (m u32) (n u32) (k u32) (ta u8) (tb u8) (eps f32) (g u32) (b u32) (h u32) (h_kv u32) (kv_cap u32)
  (scale f32) (copy VkCopy3D))

(extern-c job-check ((op i64) (has-out i64) (out-bytes i64) (n i64)) -> i64 "vkops_job_check")
(extern-c vk-alloc ((ctx i64) (n u64) (out (ptr u64 mut))) -> i32 "vkdisp_alloc")
(extern-c vk-free ((ctx i64) (h u64)) -> i32 "vkdisp_free")
(extern-c vk-upload ((ctx i64) (h u64) (src c-ptr) (n u64)) -> i32 "vkdisp_upload")
(extern-c vk-download ((ctx i64) (h u64) (dst c-ptr) (n u64)) -> i32 "vkdisp_download")
(extern-c vk-add ((ctx i64) (a u64) (b u64) (c u64) (n u32)) -> i32 "vkdisp_add_f32")
(extern-c vk-swiglu ((ctx i64) (a u64) (b u64) (c u64) (n u32)) -> i32 "vkdisp_swiglu_f32")
(extern-c vk-rmsnorm ((ctx i64) (x u64) (w u64) (y u64) (rows u32) (d u32) (eps f32)) -> i32 "vkdisp_rmsnorm_f32")
(extern-c vk-softmax ((ctx i64) (x u64) (y u64) (rows u32) (d u32)) -> i32 "vkdisp_softmax_f32")
(extern-c vk-rope ((ctx i64) (x u64) (c u64) (s u64) (y u64) (rows u32) (sp u32) (d u32) (bwd u32)) -> i32 "vkdisp_rope_f32")
(extern-c vk-gemm ((ctx i64) (a u64) (b u64) (c u64) (m u32) (n u32) (k u32) (ta u32) (tb u32)) -> i32 "vkdisp_gemm_f32")
(extern-c vk-gemv ((ctx i64) (a u64) (b u64) (y u64) (n u32) (k u32) (tb u32)) -> i32 "vkdisp_gemv_f32")
(extern-c vk-q8 ((ctx i64) (a u64) (w u64) (s u64) (y u64) (n u32) (k u32)) -> i32 "vkdisp_q8_0_gemv")
(extern-c vk-embed ((ctx i64) (tbl u64) (ids u64) (o u64) (tc u32) (d u32) (v u32) (kind u32)) -> i32 "vkdisp_embed_f32")
(extern-c vk-q4 ((ctx i64) (a u64) (w u64) (s u64) (y u64) (n u32) (k u32) (g u32)) -> i32 "vkdisp_q4_g32_gemv")
(extern-c vk-sdpa ((ctx i64) (q u64) (k u64) (v u64) (o u64) (b u32) (h u32) (hkv u32) (sq u32) (sk u32)
                   (cap u32) (d u32) (scale f32) (causal u32)) -> i32 "vkdisp_sdpa_f32")
(extern-c vk-f32f16 ((ctx i64) (x u64) (y u64) (n u32)) -> i32 "vkdisp_cast_f32_to_f16")
(extern-c vk-f16f32 ((ctx i64) (x u64) (y u64) (n u32)) -> i32 "vkdisp_cast_f16_to_f32")
(extern-c vk-copy ((ctx i64) (s u64) (d u64) (c (ptr VkCopy3D))) -> i32 "vkdisp_copy_strided_f32")
(extern-c vk-q4gemm ((ctx i64) (a u64) (w u64) (s u64) (c u64) (m u32) (n u32) (k u32) (g u32)) -> i32 "vkdisp_q4_g32_gemm")

;; Runs the job's op over staged handles. Op numbers match RtVulkanOp in rt_vulkan_dispatch.h.
;; vkops_job_check does not reject unknown ops before staging, to keep the C error precedence, so
;; an op outside 0..14 reaches this fallthrough after staging and returns -2 with every handle freed.
;; The embed kind stays u32 like the job field, so a value above i32 range forwards its bits to the
;; adapter's bad-kind check instead of trapping here.
(def- run-op ((ctx i64) (j (ptr VkJob)) (h0 u64) (h1 u64) (h2 u64) (dst u64)) -> i32
  (let ((op i64 (field-get VkJob op j)))
    (cond
      ((= op 0) (return (vk-add ctx h0 h1 dst (field-get VkJob n j))))
      ((= op 1) (return (vk-swiglu ctx h0 h1 dst (field-get VkJob n j))))
      ((= op 2) (return (vk-rmsnorm ctx h0 h1 dst (field-get VkJob m j) (field-get VkJob n j) (bits->f32 (field-get VkJob eps j)))))
      ((= op 3) (return (vk-softmax ctx h0 dst (field-get VkJob m j) (field-get VkJob n j))))
      ((= op 4) (return (vk-rope ctx h0 h1 h2 dst (field-get VkJob m j) (field-get VkJob k j) (field-get VkJob n j) (field-get VkJob tb j))))
      ((= op 5) (return (vk-gemm ctx h0 h1 dst (field-get VkJob m j) (field-get VkJob n j) (field-get VkJob k j)
                                 (field-get VkJob ta j) (field-get VkJob tb j))))
      ((= op 6) (return (vk-gemv ctx h0 h1 dst (field-get VkJob n j) (field-get VkJob k j) (field-get VkJob tb j))))
      ((= op 7) (return (vk-q8 ctx h0 h1 h2 dst (field-get VkJob n j) (field-get VkJob k j))))
      ((= op 8) (return (vk-embed ctx h0 h1 dst (field-get VkJob m j) (field-get VkJob n j) (field-get VkJob k j) (field-get VkJob g j))))
      ((= op 9) (return (vk-q4 ctx h0 h1 h2 dst (field-get VkJob n j) (field-get VkJob k j) (field-get VkJob g j))))
      ((= op 10) (return (vk-sdpa ctx h0 h1 h2 dst (field-get VkJob b j) (field-get VkJob h j) (field-get VkJob h_kv j)
                                  (field-get VkJob m j) (field-get VkJob n j) (field-get VkJob kv_cap j) (field-get VkJob k j)
                                  (bits->f32 (field-get VkJob scale j)) (field-get VkJob tb j))))
      ((= op 11) (return (vk-f32f16 ctx h0 dst (field-get VkJob n j))))
      ((= op 12) (return (vk-f16f32 ctx h0 dst (field-get VkJob n j))))
      ((= op 13) (return (vk-copy ctx h0 dst (ptr-field VkJob copy j))))
      ((= op 14) (return (vk-q4gemm ctx h0 h1 h2 dst (field-get VkJob m j) (field-get VkJob n j) (field-get VkJob k j) (field-get VkJob g j))))
      (t (return -2)))))

;; Stages one present input, or answers the prior status untouched when the input is absent.
(def- stage ((ctx i64) (status i64) (inp (ptr VkInput)) (out (ptr u64 mut) :borrowed)) -> i64
  (if (or (!= status 0) (= (field-get VkInput present inp) 0))
    (return status)
    (let ((st i64 (vk-alloc ctx (field-get VkInput bytes inp) out)))
      (if (= st 0)
        (return (vk-upload ctx (ptr-load-u64 out 0) (field-get VkInput data inp) (field-get VkInput bytes inp)))
        (return st)))))

;; Submits one job synchronously; the host output changes only on success. Every handle stays
;; private to the job, and a separate destination leaves an in-place original intact on failure.
(def vkdisp_run_job ((ctx i64) (job c-ptr)) -> i32
  (if (or (= ctx 0) (= job 0)) (return -2))
  (let* ((j (ptr VkJob) (ptr-cast job (ptr VkJob)))
         (jc i64 (job-check (field-get VkJob op j) (if (= (field-get VkJob out j) 0) 0 1)
                            (field-get VkJob out_bytes j) (field-get VkJob n j))))
    (if (and (!= jc 0) (!= jc 2)) (return (if (< jc 0) jc 0)))
    (let ((h0 u64 0) (h1 u64 0) (h2 u64 0) (dst u64 0) (status i64 0))
      (set! status (call-leaf stage ctx status (ptr-field VkJob in0 j) (slot-addr h0)))
      (set! status (call-leaf stage ctx status (ptr-field VkJob in1 j) (slot-addr h1)))
      (set! status (call-leaf stage ctx status (ptr-field VkJob in2 j) (slot-addr h2)))
      (if (= status 0) (set! status (vk-alloc ctx (field-get VkJob out_bytes j) (slot-addr dst))))
      ;; A strided copy, and an odd-n FP16 cast with trailing bytes, overwrites only part of the
      ;; destination. Seeding it first keeps the untouched elements as the caller left them.
      (if (and (= status 0) (= jc 2))
        (set! status (vk-upload ctx dst (field-get VkJob out j) (field-get VkJob out_bytes j))))
      (if (= status 0) (set! status (call-leaf run-op ctx j h0 h1 h2 dst)))
      (if (= status 0) (set! status (vk-download ctx dst (field-get VkJob out j) (field-get VkJob out_bytes j))))
      (if (!= dst 0) (vk-free ctx dst))
      (if (!= h0 0) (vk-free ctx h0))
      (if (!= h1 0) (vk-free ctx h1))
      (if (!= h2 0) (vk-free ctx h2))
      (return status))))
