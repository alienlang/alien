;;; Recording Vulkan 1.1 loader and device for p3_freestanding_sdk_gaps_test.aln, in Typed Alien-S.
;;; The production adapter opens this library as its Vulkan loader, so it runs its own loader, device, pipeline,
;;; buffer, dispatch and teardown code. No shader runs. Handles are small tagged integers, device memory is a static
;;; arena, and each destroyed, bound, mapped or submitted handle must be live, or slot 7 counts a violation.
;;;
;;; State slots read by vkm_get:
;;; 0 physical devices, 1 fault stage, 2 call trace (one hex digit per stage), 3 live buffers, 4 live memories,
;;; 5 live maps, 6 live instances, 7 violations, 8 other live objects, 9 device scans, 10 shader modules built,
;;; 11 bindings written, 12 push constant bytes, 13 first push constant, 14 and 15 group counts, 16 all push
;;; constants w as h = h * 1000003 + w.
;;;
;;; Stages: 1 create buffer, 2 memory requirements, 3 allocate, 4 bind, 5 map, 6 unmap (as a fault: map returns
;;; NULL), 7 destroy buffer, 8 free memory, 9 reset descriptor pool, 10 allocate descriptor sets, 11 write
;;; descriptors, 12 dispatch, 13 submit, 14 wait, 15 reset fence.

(static-data st (array u64 17) (0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0) :mut)
;; Byte size of each live buffer. The table is one larger than the adapter's, for its dummy buffer.
(static-buf buf_size 32776 :align 8)
;; 1 for an allocated memory, 2 for a mapped one, in 64-byte cells of the arena.
(static-buf mem_live 4097)
(static-buf arena 262208 :align 64)
;; 1 for each live device, pool, fence, layout, module and pipeline handle.
(static-buf obj_live 256)

;; Views of a caller's address as typed pointers. Address 0 traps on use.
(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u8p ((a i64)) -> (values (ptr u8) i64) (return (values a 0)))

;; Reads a u64 field.
(def- ld ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))

;; Reads a u32 field.
(def- ldw ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (ptr-load-u32 p z))))

;; Reads one byte.
(def- ldb ((a i64)) -> i64
  (let-mv ((p (ptr u8)) (z i64)) (call-leaf as_u8p a) (return (ptr-load-u8 p z))))

;; Writes a u64 out-parameter and succeeds.
(def- sto ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))

;; Writes a u32 field and succeeds.
(def- stw ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (ptr-put-u32! p z v) (return 0)))

;; Adds to one counter.
(def- bump ((k i64) (d i64)) -> i64
  (table-set! st k (+ (table-ref st k) d))
  (return 0))

;; Appends a stage to the trace. Returns 1 if the test asked for a fault there.
(def- stage ((k i64)) -> i64
  (table-set! st 2 (bit-or (shl (table-ref st 2) 4) k))
  (return (if (= (table-ref st 1) k) 1 0)))

;; Index of a live buffer, or -1 with a violation. Buffer handles start at 65536.
(def- buf_index ((h i64)) -> i64
  (let ((i i64 (- h 65536)))
    (if (or (< i 0) (> i 4096)) (progn (call-leaf bump 7 1) (return -1)))
    (if (= (load-u64 buf_size (shl i 3)) 0) (progn (call-leaf bump 7 1) (return -1)))
    (return i)))

;; Index of a live memory, or -1 with a violation. Memory handles start at 131072.
(def- mem_index ((h i64)) -> i64
  (let ((i i64 (- h 131072)))
    (if (or (< i 0) (> i 4096)) (progn (call-leaf bump 7 1) (return -1)))
    (if (= (at mem_live i) 0) (progn (call-leaf bump 7 1) (return -1)))
    (return i)))

;; Hands out the lowest free object handle, from 257 up.
(def- obj_new () -> i64
  (let ((i i64 1))
    (while (< i 256)
      (if (= (at obj_live i) 0)
        (progn (put! obj_live i 1) (call-leaf bump 8 1) (return (+ i 256))))
      (set! i (+ i 1)))
    (call-leaf bump 7 1)
    (return 0)))

;; Returns 1 for a live object handle, else 0 with a violation.
(def- obj_ok ((h i64)) -> i64
  (let ((i i64 (- h 256)))
    (if (or (< i 1) (> i 255)) (progn (call-leaf bump 7 1) (return 0)))
    (if (= (at obj_live i) 0) (progn (call-leaf bump 7 1) (return 0)))
    (return 1)))

;; ---- Loader and physical device ----

;; vkEnumerateInstanceVersion: Vulkan 1.1.
(def- inst_version ((out i64)) -> i64 (return (call-leaf stw out 4198400)))

;; vkCreateInstance.
(def- inst_create ((info i64) (alloc i64) (out i64)) -> i64
  (call-leaf bump 6 1)
  (return (call-leaf sto out 1)))

;; vkDestroyInstance.
(def- inst_destroy ((inst i64) (alloc i64)) -> i64 (return (call-leaf bump 6 -1)))

;; vkEnumeratePhysicalDevices: slot 0 devices, all with handle 1.
(def- phys_list ((inst i64) (count i64) (out i64)) -> i64
  (call-leaf bump 9 1)
  (if (!= (table-ref st 0) 0) (call-leaf sto out 1))
  (return (call-leaf stw count (table-ref st 0))))

;; vkGetPhysicalDeviceProperties fills the fields the adapter reads: version, type, name and compute limits.
(def- phys_props ((dev i64) (out i64)) -> i64
  (call-leaf stw out 4198400)
  (call-leaf stw (+ out 16) 2)
  (call-leaf sto (+ out 20) 0x7869662074736f48)
  (call-leaf stw (+ out 28) 0x65727574)
  (call-leaf stw (+ out 324) 1048576)
  (call-leaf stw (+ out 328) 128)
  (call-leaf stw (+ out 332) 8192)
  (call-leaf stw (+ out 512) 32768)
  (call-leaf stw (+ out 516) 65535)
  (call-leaf stw (+ out 520) 65535)
  (call-leaf stw (+ out 524) 65535)
  (call-leaf stw (+ out 528) 256)
  (call-leaf stw (+ out 532) 256)
  (return (call-leaf stw (+ out 536) 256)))

;; vkGetPhysicalDeviceQueueFamilyProperties: one compute family with one queue.
(def- phys_queues ((dev i64) (count i64) (out i64)) -> i64
  (if (!= out 0) (progn (call-leaf stw out 2) (call-leaf stw (+ out 4) 1)))
  (return (call-leaf stw count 1)))

;; vkGetPhysicalDeviceMemoryProperties: one host-visible, host-coherent type.
(def- phys_memory ((dev i64) (out i64)) -> i64
  (call-leaf stw (+ out 4) 6)
  (return (call-leaf stw out 1)))

;; vkEnumerateDeviceExtensionProperties: none.
(def- phys_exts ((dev i64) (layer i64) (count i64) (out i64)) -> i64 (return (call-leaf stw count 0)))

;; ---- Objects other than buffers and memory ----

;; Every (device, info, allocator, out) create call, including vkCreateDevice.
(def- make_obj ((dev i64) (info i64) (alloc i64) (out i64)) -> i64
  (return (call-leaf sto out (call-leaf obj_new))))

;; vkCreateShaderModule also needs a whole-word SPIR-V module with its magic number.
(def- make_shader ((dev i64) (info i64) (alloc i64) (out i64)) -> i64
  (let ((n i64 (call-leaf ld (+ info 24))))
    (if (or (< n 20) (!= (bit-and n 3) 0) (!= (call-leaf ldw (call-leaf ld (+ info 32))) 0x07230203))
      (call-leaf bump 7 1)))
  (call-leaf bump 10 1)
  (return (call-leaf sto out (call-leaf obj_new))))

;; vkCreateComputePipelines needs a live shader module and a live pipeline layout.
(def- make_pipeline ((dev i64) (cache i64) (n i64) (info i64) (alloc i64) (out i64)) -> i64
  (call-leaf obj_ok (call-leaf ld (+ info 48)))
  (call-leaf obj_ok (call-leaf ld (+ info 72)))
  (return (call-leaf sto out (call-leaf obj_new))))

;; Every (device, handle, allocator) destroy call.
(def- drop_obj ((dev i64) (h i64) (alloc i64)) -> i64
  (if (= (call-leaf obj_ok h) 1)
    (progn (put! obj_live (- h 256) 0) (call-leaf bump 8 -1)))
  (return 0))

;; vkDestroyDevice.
(def- drop_device ((dev i64) (alloc i64)) -> i64 (return (call-leaf drop_obj 0 dev 0)))

;; vkGetDeviceQueue.
(def- get_queue ((dev i64) (family i64) (index i64) (out i64)) -> i64 (return (call-leaf sto out 2)))

;; vkAllocateCommandBuffers. The pool owns the buffer, so nothing destroys it.
(def- make_cmd ((dev i64) (info i64) (out i64)) -> i64 (return (call-leaf sto out 3)))

;; Calls that only succeed: device idle, and the command buffer calls that carry nothing the test checks.
(def- succeed ((a i64)) -> i64 (return 0))

;; ---- Buffers and memory ----

;; vkCreateBuffer keeps the requested size, which must be nonzero and fit a 64-byte arena cell.
(def- buf_create ((dev i64) (info i64) (alloc i64) (out i64)) -> i64
  (if (= (call-leaf stage 1) 1) (return -2))
  (let ((n i64 (call-leaf ld (+ info 24))) (i i64 0))
    (if (or (< n 1) (> n 64)) (progn (call-leaf bump 7 1) (return -2)))
    (while (<= i 4096)
      (if (= (load-u64 buf_size (shl i 3)) 0)
        (progn (put-u64! buf_size (shl i 3) n) (call-leaf bump 3 1) (return (call-leaf sto out (+ i 65536)))))
      (set! i (+ i 1)))
    (call-leaf bump 7 1)
    (return -2)))

;; vkGetBufferMemoryRequirements. Its fault leaves no usable memory type.
(def- buf_reqs ((dev i64) (h i64) (out i64)) -> i64
  (let ((fault i64 (call-leaf stage 2)) (i i64 (call-leaf buf_index h)))
    (if (>= i 0) (call-leaf sto out (load-u64 buf_size (shl i 3))))
    (return (call-leaf stw (+ out 16) (- 1 fault)))))

;; vkDestroyBuffer.
(def- buf_destroy ((dev i64) (h i64) (alloc i64)) -> i64
  (call-leaf stage 7)
  (let ((i i64 (call-leaf buf_index h)))
    (if (>= i 0) (progn (put-u64! buf_size (shl i 3) 0) (call-leaf bump 3 -1)))
    (return 0)))

;; vkAllocateMemory hands out the lowest free arena cell.
(def- mem_alloc ((dev i64) (info i64) (alloc i64) (out i64)) -> i64
  (if (= (call-leaf stage 3) 1) (return -2))
  (if (u> (call-leaf ld (+ info 16)) 64) (progn (call-leaf bump 7 1) (return -2)))
  (let ((i i64 0))
    (while (<= i 4096)
      (if (= (at mem_live i) 0)
        (progn (put! mem_live i 1) (call-leaf bump 4 1) (return (call-leaf sto out (+ i 131072)))))
      (set! i (+ i 1)))
    (call-leaf bump 7 1)
    (return -2)))

;; vkBindBufferMemory.
(def- mem_bind ((dev i64) (b i64) (m i64) (off i64)) -> i64
  (call-leaf buf_index b)
  (call-leaf mem_index m)
  (return (if (= (call-leaf stage 4) 1) -2 0)))

;; Base address of the arena, for the host mapping.
(static-data arena_at (array u64 1) ((static-addr arena)) :ro)

;; vkMapMemory. Fault 5 is an error, fault 6 a success that returns NULL.
(def- mem_map ((dev i64) (m i64) (off i64) (n i64) (flags i64) (out i64)) -> i64
  (if (= (call-leaf stage 5) 1) (return -2))
  (if (= (table-ref st 1) 6) (return (call-leaf sto out 0)))
  (let ((i i64 (call-leaf mem_index m)))
    (if (< i 0) (return -2))
    (if (= (at mem_live i) 2) (call-leaf bump 7 1))
    (put! mem_live i 2)
    (call-leaf bump 5 1)
    (return (call-leaf sto out (+ (table-ref arena_at 0) (shl i 6))))))

;; vkUnmapMemory needs a mapped memory.
(def- mem_unmap ((dev i64) (m i64)) -> i64
  (call-leaf stage 6)
  (let ((i i64 (call-leaf mem_index m)))
    (if (< i 0) (return 0))
    (if (!= (at mem_live i) 2) (progn (call-leaf bump 7 1) (return 0)))
    (put! mem_live i 1)
    (return (call-leaf bump 5 -1))))

;; vkFreeMemory needs an unmapped memory.
(def- mem_free ((dev i64) (m i64) (alloc i64)) -> i64
  (call-leaf stage 8)
  (let ((i i64 (call-leaf mem_index m)))
    (if (< i 0) (return 0))
    (if (= (at mem_live i) 2) (call-leaf bump 7 1))
    (put! mem_live i 0)
    (return (call-leaf bump 4 -1))))

;; ---- Dispatch ----

;; vkResetDescriptorPool. The fault is VK_ERROR_DEVICE_LOST.
(def- pool_reset ((dev i64) (pool i64) (flags i64)) -> i64
  (call-leaf obj_ok pool)
  (return (if (= (call-leaf stage 9) 1) -4 0)))

;; vkAllocateDescriptorSets. The fault is VK_ERROR_OUT_OF_POOL_MEMORY.
(def- sets_alloc ((dev i64) (info i64) (out i64)) -> i64
  (call-leaf obj_ok (call-leaf ld (+ info 16)))
  (call-leaf obj_ok (call-leaf ld (call-leaf ld (+ info 32))))
  (if (= (call-leaf stage 10) 1) (return -1000069000))
  (return (call-leaf sto out 4)))

;; vkUpdateDescriptorSets: each 64-byte write must bind a live buffer at its own index.
(def- sets_write ((dev i64) (n i64) (writes i64) (ncopy i64) (copies i64)) -> i64
  (call-leaf stage 11)
  (let ((i i64 0) (m i64 (bit-and n 0xffffffff)))
    (table-set! st 11 m)
    (while (< i m)
      (let ((w i64 (+ writes (shl i 6))))
        (call-leaf buf_index (call-leaf ld (call-leaf ld (+ w 48))))
        (if (!= (call-leaf ldw (+ w 24)) i) (call-leaf bump 7 1)))
      (set! i (+ i 1)))
    (return 0)))

;; vkCmdBindPipeline.
(def- cmd_pipeline ((cmd i64) (point i64) (pipe i64)) -> i64
  (call-leaf obj_ok pipe)
  (return 0))

;; vkCmdPushConstants records the block size, its first word and a hash of all words.
(def- cmd_push ((cmd i64) (layout i64) (stages i64) (off i64) (n i64) (data i64)) -> i64
  (call-leaf obj_ok layout)
  (table-set! st 12 (bit-and n 0xffffffff))
  (table-set! st 13 (call-leaf ldw data))
  (let ((i i64 0) (h i64 0))
    (while (< (+ i 3) (bit-and n 0xffffffff))
      (set! h (+ (* h 1000003) (call-leaf ldw (+ data i))))
      (set! i (+ i 4)))
    (table-set! st 16 h))
  (return 0))

;; vkCmdDispatch records the group counts.
(def- cmd_dispatch ((cmd i64) (x i64) (y i64) (z i64)) -> i64
  (call-leaf stage 12)
  (table-set! st 14 (bit-and x 0xffffffff))
  (table-set! st 15 (bit-and y 0xffffffff))
  (return 0))

;; vkQueueSubmit. The fault is VK_ERROR_DEVICE_LOST.
(def- queue_submit ((q i64) (n i64) (info i64) (fence i64)) -> i64
  (call-leaf obj_ok fence)
  (return (if (= (call-leaf stage 13) 1) -4 0)))

;; vkWaitForFences. The fault is VK_TIMEOUT.
(def- fence_wait ((dev i64) (n i64) (fences i64) (all i64) (ns i64)) -> i64
  (call-leaf obj_ok (call-leaf ld fences))
  (return (if (= (call-leaf stage 14) 1) 2 0)))

;; vkResetFences.
(def- fence_reset ((dev i64) (n i64) (fences i64)) -> i64
  (call-leaf obj_ok (call-leaf ld fences))
  (return (if (= (call-leaf stage 15) 1) -2 0)))

;; ---- Entry point lookup ----

;; Entry point names in the order of entry_at, each ending in a space or a newline.
(const-bytes entry_names "vkGetDeviceProcAddr vkEnumerateInstanceVersion vkCreateInstance vkDestroyInstance vkEnumeratePhysicalDevices
vkGetPhysicalDeviceProperties vkGetPhysicalDeviceQueueFamilyProperties vkGetPhysicalDeviceMemoryProperties
vkEnumerateDeviceExtensionProperties vkCreateDevice vkDestroyDevice vkGetDeviceQueue vkDeviceWaitIdle
vkCreateBuffer vkDestroyBuffer vkGetBufferMemoryRequirements vkAllocateMemory vkFreeMemory vkBindBufferMemory
vkMapMemory vkUnmapMemory vkCreateShaderModule vkDestroyShaderModule vkCreateDescriptorSetLayout
vkDestroyDescriptorSetLayout vkCreatePipelineLayout vkDestroyPipelineLayout vkCreateComputePipelines
vkDestroyPipeline vkCreateDescriptorPool vkDestroyDescriptorPool vkResetDescriptorPool vkAllocateDescriptorSets
vkUpdateDescriptorSets vkCreateCommandPool vkDestroyCommandPool vkAllocateCommandBuffers vkBeginCommandBuffer
vkEndCommandBuffer vkResetCommandBuffer vkCmdBindPipeline vkCmdBindDescriptorSets vkCmdPushConstants
vkCmdDispatch vkCmdPipelineBarrier vkQueueSubmit vkCreateFence vkDestroyFence vkWaitForFences vkResetFences
")

;; Leaf behind each name.
(static-data entry_at (array u64 50)
  ((leaf-addr find_entry) (leaf-addr inst_version) (leaf-addr inst_create) (leaf-addr inst_destroy)
   (leaf-addr phys_list) (leaf-addr phys_props) (leaf-addr phys_queues) (leaf-addr phys_memory) (leaf-addr phys_exts)
   (leaf-addr make_obj) (leaf-addr drop_device) (leaf-addr get_queue) (leaf-addr succeed)
   (leaf-addr buf_create) (leaf-addr buf_destroy) (leaf-addr buf_reqs) (leaf-addr mem_alloc) (leaf-addr mem_free)
   (leaf-addr mem_bind) (leaf-addr mem_map) (leaf-addr mem_unmap)
   (leaf-addr make_shader) (leaf-addr drop_obj) (leaf-addr make_obj) (leaf-addr drop_obj) (leaf-addr make_obj)
   (leaf-addr drop_obj) (leaf-addr make_pipeline) (leaf-addr drop_obj) (leaf-addr make_obj) (leaf-addr drop_obj)
   (leaf-addr pool_reset) (leaf-addr sets_alloc) (leaf-addr sets_write)
   (leaf-addr make_obj) (leaf-addr drop_obj) (leaf-addr make_cmd) (leaf-addr succeed) (leaf-addr succeed)
   (leaf-addr succeed) (leaf-addr cmd_pipeline) (leaf-addr succeed) (leaf-addr cmd_push) (leaf-addr cmd_dispatch)
   (leaf-addr succeed) (leaf-addr queue_submit) (leaf-addr make_obj) (leaf-addr drop_obj) (leaf-addr fence_wait)
   (leaf-addr fence_reset))
  :ro)

;; Resolves an exact entry point name for an instance or a device. Unknown names, such as the optional
;; vkEnumerateInstanceExtensionProperties, resolve to NULL.
(def- find_entry ((owner i64) (name i64)) -> i64
  (let ((i i64 0) (k i64 0) (j i64 0) (same i64 1))
    (while (< i (len entry_names))
      (let ((c i64 (at entry_names i)))
        (if (<= c 32)
          (progn
            (if (and (= same 1) (= (call-leaf ldb (+ name j)) 0)) (return (table-ref entry_at k)))
            (set! k (+ k 1))
            (set! j 0)
            (set! same 1))
          (progn
            (if (= same 1) (if (!= (call-leaf ldb (+ name j)) c) (set! same 0)))
            (set! j (+ j 1)))))
      (set! i (+ i 1)))
    (return 0)))

;; The one symbol the adapter looks up in a Vulkan loader.
(def vk_get_instance_proc_addr ((inst i64) (name i64)) -> i64
  (attrs (link-name "vkGetInstanceProcAddr"))
  (return (call-leaf find_entry inst name)))

;; ---- Test controls ----

;; Reads one state slot.
(def vkm_get ((k i64)) -> u64 (return (table-ref st k)))

;; Sets the number of physical devices the loader reports.
(def vkm_devices ((n i64)) -> i64 (table-set! st 0 n) (return 0))

;; Selects the stage that fails, or 0 for none, and starts a new trace.
(def vkm_fault ((k i64)) -> i64 (table-set! st 1 k) (table-set! st 2 0) (return 0))
