;;; tests/ml/core/w23_pure_drivers/vk_chk.als -- A failing Vulkan create call must run once: RT_VK_CHK evaluates its call a
;;; single time, so a failed vkCreateBuffer can't create a second buffer that leaks. vk_probe_layout is the C boundary in
;;; m15_wave3_fs_leaves_test.aln, which includes ext/ml/rt_vulkan_ops.c. That test binds drv_vulkan_alloc to rt_vulkan_alloc,
;;; because Typed Alien-S reserves names that start with rt_. The exit status is 0 or 2, or 97 without memory.

(extern-leaf layout "vk_probe_layout" ((i i64)) -> i64)
(extern-leaf vk_alloc "drv_vulkan_alloc" ((c i64) (n i64) (h i64)) -> i64)
(extern-leaf c_strstr "strstr" ((s i64) (pat i64)) -> i64)

(static-i64 calls 0)

;; vkCreateBuffer. The first call fails with VkResult -2 but still writes a handle, and a later one succeeds.
(def- create_buffer ((dev i64) (info i64) (alloc i64) (out i64)) -> i64
  (static-set! calls (+ (static-get calls) 1))
  (call-leaf st out (if (= (static-get calls) 1) 0xcafe 0xbeef))
  (return (if (= (static-get calls) 1) -2 0)))
(const-ptr-table Hooks ((leaf-addr create_buffer)))

;; Layout entries: 0 the size of the context, then the offsets of device, maxStorageBufferRange (32 bits), vkCreateBuffer,
;; the first slot's buffer, active_handles (64 bits) and last_err.
(def vk_chk_main ((argc i64) (argv i64)) -> i64
  (let ((c i64 (call-leaf zeroed (call-leaf layout 0))) (h i64 (call-leaf q1 99)) (rc i64 0) (ok i64 0))
    (call-leaf st (+ c (call-leaf layout 1)) 1)
    (call-leaf sti (+ c (call-leaf layout 2)) 1048576)
    (call-leaf st (+ c (call-leaf layout 3)) (table-ref Hooks 0))
    (set! rc (call-leaf sx (call-leaf vk_alloc c 64 h)))
    ;; -3 is RT_VULKAN_ERR_OOM.
    (set! ok (if (and (= rc -3) (= (static-get calls) 1) (= (call-leaf ld h) 0) (= (call-leaf ld (+ c (call-leaf layout 4))) 0)
                      (= (call-leaf ld (+ c (call-leaf layout 5))) 0)
                      (!= (call-leaf c_strstr (+ c (call-leaf layout 6)) (call-leaf cstr (bytes "-2"))) 0)) 1 0))
    (call-leaf drop 0)
    (return (if (= ok 1) 0 2))))
