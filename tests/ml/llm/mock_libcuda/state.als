;;; tests/ml/llm/mock_libcuda/state.als -- Part 1 of the mock CUDA driver: C imports, state layout, memory access,
;;; counters and the `as_mock_*` getters and setters.
;;; alien_serve_mock_libcuda.aln joins state, track, emul, api and launch into one Typed Alien-S module.
;;; Typed Alien-S has no runtime, so `calloc` can be interposed: a hosted `export-c` function attaches the calling
;;; thread, which itself calls `calloc`.

(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_memalign "memalign" ((align i64) (n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_strlen "strlen" ((s i64)) -> i64)
(extern-leaf c_strcmp "strcmp" ((a i64) (b i64)) -> i64)
(extern-leaf c_strstr "strstr" ((s i64) (pat (slice u8))) -> i64)
(extern-leaf c_memmem "memmem" ((s i64) (n i64) (lit (slice u8))) -> i64)
(extern-leaf c_strdup "strdup" ((s i64)) -> i64)
(extern-leaf c_getenv "getenv" ((name (slice u8))) -> i64)
(extern-leaf c_fopen64 "fopen64" ((p i64) (m i64)) -> i64)
(extern-leaf c_lock "pthread_mutex_lock" ((m i64)) -> i64)
(extern-leaf c_unlock "pthread_mutex_unlock" ((m i64)) -> i64)
(extern-leaf c_key_create "pthread_key_create" ((k i64) (dtor i64)) -> i64)
(extern-leaf c_key_delete "pthread_key_delete" ((k i64)) -> i64)
(extern-leaf c_tls_get "pthread_getspecific" ((k i64)) -> i64)
(extern-leaf c_tls_set "pthread_setspecific" ((k i64) (v i64)) -> i64)
(extern-leaf c_expf "expf" ((x f32)) -> f32)
(extern-leaf c_cosf "cosf" ((x f32)) -> f32)
(extern-leaf c_sinf "sinf" ((x f32)) -> f32)
(extern-leaf c_fmaf "fmaf" ((x f32) (y f32) (z f32)) -> f32)

;; Scalar state. The mutex has 64 bytes: glibc needs 40 on x86-64 and 48 on AArch64, and all-zero bytes are a valid
;; unlocked one. `launches` to `l2_round` is what as_mock_reset_counts clears.
(struct-layout St
  (mu0 u64) (mu1 u64) (mu2 u64) (mu3 u64) (mu4 u64) (mu5 u64) (mu6 u64) (mu7 u64)
  (ctx_key u64) (stall_key u64) (stk_key u64)
  (allocs_hi u64) (nkerns u64) (nlibs u64) (pq_n u64) (sref_n u64) (shaz_n u64) (ldma_n u64) (kbusy_n u64)
  (mem_total u64) (mem_used u64) (live_host u64) (live_dev u64) (live_streams u64) (live_events u64)
  (live_graphs u64) (live_gexecs u64) (libs_loaded u64) (corrupt_fused u64) (cap_n u64) (cap_done u64)
  (watch_on u64) (watch_hits u64) (watch_v u64) (htod_n u64) (sm_maj u64) (sm_min u64) (dev_cnt u64)
  (fail_ev u64) (fail_dtoh u64) (l2_attr_p u64) (l2_attr_w u64) (l2_win_bytes u64) (can_peer u64)
  (fail_cap u64) (fail_glaunch u64) (sm90a_probe u64) (corrupt_u64 u64) (corrupt_peer u64)
  (corrupt_peer_off u64) (u64_flag u64) (u64_torn u64) (u64_obs u64) (u64_trans u64) (u64_r_st u64)
  (u64_w_st u64) (u64_r_buf u64) (u64_w_buf u64)
  (viol_dev u64) (viol_host u64) (viol_unpinned u64) (viol_busy u64) (viol_ldma u64) (viol_ctx u64)
  (viol_shaz u64)
  (gen u64) (nulprobe u64) (ldma_drop u64) (awq_arm u64) (seq u64) (calloc_sz u64) (calloc_sz2 u64)
  (calloc_n u64) (res32 u64) (unres u64) (cof u64) (cof_a u64) (cof_b u64) (range_unknown u64)
  (free_calls u64) (range_shift u64)
  (launches u64) (tma_enc u64) (hop_launches u64) (awq_launches u64) (bf16_f16 u64) (sk_reduce u64)
  (attn_launches u64) (casc_launches u64) (pref_max_gy u64) (rope_launches u64) (silu_launches u64)
  (fsm_launches u64) (spec_launches u64) (tp_launches u64) (pfx_launches u64) (graph_launches u64)
  (g_captures u64) (g_beg_calls u64) (l2_win_sets u64) (l2_resets u64) (l2_sets u64) (st_syncs u64)
  (peer_copies u64) (peer_seq u64) (tp_wait_gen u64) (m1_sm90a u64) (m1_indep u64) (m1_collab u64)
  (fsm_mask u64) (fsm_mask_act u64) (fused_live u64) (st_opens u64) (dotdot u64)
  (fail_g_beg u64) (fail_g_end u64) (fail_g_inst u64) (fail_g_launch u64) (fail_g_del u64) (fail_l2_win u64)
  (fail_l2_set u64) (skip_l2_set u64) (fail_l2_get u64) (skip_l2_get u64) (fail_l2_rst u64) (l2_round u64))

;; Table rows. `Kern` is followed by 64 parameter kind bytes and starts with an 80-byte name.
(struct-layout Alloc (ptr u64) (sz u64) (live u64) (ctx u64))
(struct-layout Pin (ptr u64) (sz u64) (live u64) (ctx u64) (invalidated u64))
(struct-layout Kern
  (name0 u64) (name1 u64) (name2 u64) (name3 u64) (name4 u64) (name5 u64) (name6 u64) (name7 u64) (name8 u64)
  (name9 u64) (smem u64) (optin u64) (lib u64) (np u64) (kinds u64))
(struct-layout Pend (dst u64) (src u64) (n u64) (d2h u64))
(struct-layout Sref (st u64) (ctx u64) (base u64) (sz u64) (seq u64))
(struct-layout Shaz (st u64) (ctx u64) (lo u64) (hi u64) (d2h u64) (seq u64))
(struct-layout Ldma (base u64) (sz u64) (ctx u64))
(struct-layout Kbusy (base u64) (sz u64))

;; ---- Memory access by address ----

;; Views of an address as typed pointers. Address 0 traps on use.
(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u16p ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))
(def- as_u8p ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- as_f32p ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))

;; Plain 64-bit load.
(def- ld ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))
;; Plain 64-bit store.
(def- sto ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))
;; Low 32 bits of a C int argument, sign-extended. Callers leave the upper half undefined.
(def- sx ((v i64)) -> i64 (return (sar (shl v 32) 32)))
;; Signed 32-bit load.
(def- ldi ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (sar (shl (ptr-load-u32 p z) 32) 32))))
;; 32-bit store of the low half of v.
(def- stoi ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
;; 16-bit load.
(def- ldh ((a i64)) -> i64
  (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf as_u16p a) (return (ptr-load-u16 p z))))
;; 16-bit store.
(def- stoh ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf as_u16p a) (ptr-put-u16! p z (bit-and v 65535)) (return 0)))
;; Byte load.
(def- ldb ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (return (ptr-load-u8 p z))))
;; Atomic load.
(def- lda ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (atomic-load-u64 p z))))
;; Atomic store.
(def- sta ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (atomic-store-u64! p z v) (return 0)))
;; Atomic add that returns the old value.
(def- xadd ((a i64) (d i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (atomic-xadd-u64! p z d))))
;; Atomic exchange.
(def- xchg ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (atomic-xchg-u64! p z v))))
;; Decrement a positive word. Returns 1 if it was positive.
(def- take ((a i64)) -> i64
  (let ((v i64 (call-leaf lda a)) (seen i64 0))
    (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a)
      (while (> v 0)
        (set! seen (atomic-cas-u64! p z v (- v 1)))
        (if (= seen v) (return 1))
        (set! v seen)))
    (return 0)))

;; ---- State block ----

;; Set the memory budget from AS_MOCK_MEM_TOTAL if it is a positive decimal integer.
(def- env_mem_total ((g i64)) -> i64
  (local-buf name 24)
  (slice-memcpy! name 0 (bytes "AS_MOCK_MEM_TOTAL") 0 17)
  (let ((e i64 (call-leaf c_getenv name)) (v i64 0) (c i64 0))
    (if (= e 0) (return 0))
    (set! c (call-leaf ldb e))
    (while (!= c 0)
      (if (or (< c 48) (> c 57)) (return 0))
      (set! v (+ (* v 10) (- c 48)))
      (set! e (+ e 1))
      (set! c (call-leaf ldb e)))
    (if (> v 0) (call-leaf sta (+ g (offsetof St mem_total)) v))
    (return 0)))

;; Free the context stack of a thread that exits with pushed contexts. The table holds its address for pthread_key_create.
(def- stk_exit ((p i64)) -> i64 (return (call-leaf c_free p)))
(const-ptr-table key-dtors ((leaf-addr stk_exit)))

;; Address of the state block, or 0 before the first call.
(static-i64 root-word 0 :atomic)

;; Address of the state block. The first call allocates it and sets every nonzero default.
;; Layout: scalars at 0, then the tables at the offsets of the at_* functions below.
(def- st () -> i64
  (let ((g i64 (static-atomic-load-acq root-word)) (won i64 0))
    (if (!= g 0) (return g))
    (set! g (call-leaf c_malloc 734336))
    (call-leaf c_memset g 0 734336)
    (call-leaf c_key_create (+ g (offsetof St ctx_key)) 0)
    (call-leaf c_key_create (+ g (offsetof St stall_key)) 0)
    (call-leaf c_key_create (+ g (offsetof St stk_key)) (table-ref key-dtors 0))
    (call-leaf sta (+ g (offsetof St mem_total)) 68719476736)
    (call-leaf sta (+ g (offsetof St sm_maj)) 8)
    (call-leaf sta (+ g (offsetof St dev_cnt)) 2)
    (call-leaf sta (+ g (offsetof St l2_attr_p)) 33554432)
    (call-leaf sta (+ g (offsetof St l2_attr_w)) 16777216)
    (call-leaf sta (+ g (offsetof St can_peer)) 1)
    (call-leaf sta (+ g (offsetof St sm90a_probe)) -1)
    (call-leaf sta (+ g (offsetof St range_unknown)) 500)
    (call-leaf env_mem_total g)
    (set! won (static-atomic-cas! root-word 0 g))
    (if (= won 0) (return g))
    ;; Another thread published its block first.
    (call-leaf c_key_delete (call-leaf ldi (+ g (offsetof St ctx_key))))
    (call-leaf c_key_delete (call-leaf ldi (+ g (offsetof St stall_key))))
    (call-leaf c_key_delete (call-leaf ldi (+ g (offsetof St stk_key))))
    (call-leaf c_free g)
    (return won)))

;; Event counters by kind, 17 words.
(def- at_trace ((i i64)) -> i64 (return (+ (+ (call-leaf st) 4096) (shl i 3))))
;; Remaining injected failures by kind, 32 words.
(def- at_inj ((k i64)) -> i64 (return (+ (+ (call-leaf st) 4352) (shl (bit-and k 31) 3))))
;; Calls to let through before an injected failure, 32 words.
(def- at_skip ((k i64)) -> i64 (return (+ (+ (call-leaf st) 4608) (shl (bit-and k 31) 3))))
;; Hashes of the last 16 uploads.
(def- at_ring ((i i64)) -> i64 (return (+ (+ (call-leaf st) 4864) (shl (bit-and i 15) 3))))
;; PTX text of each loaded library, 16 words.
(def- at_lib ((i i64)) -> i64 (return (+ (+ (call-leaf st) 4992) (shl i 3))))
;; Captured upload, 4096 bytes.
(def- at_cap () -> i64 (return (+ (call-leaf st) 5120)))
;; Primary-context reference counts, 1024 words.
(def- at_ref ((d i64)) -> i64 (return (+ (+ (call-leaf st) 9216) (shl d 3))))
;; Persisting L2 limits, 1024 words.
(def- at_l2 ((d i64)) -> i64 (return (+ (+ (call-leaf st) 17408) (shl d 3))))
;; Device allocations, 8192 rows.
(def- at_alloc ((i i64)) -> i64 (return (+ (+ (call-leaf st) 25600) (* i (sizeof Alloc)))))
;; Pinned host buffers, 512 rows.
(def- at_pin ((i i64)) -> i64 (return (+ (+ (call-leaf st) 287744) (* i (sizeof Pin)))))
;; Kernels, 256 rows of 176 bytes.
(def- at_kern ((i i64)) -> i64 (return (+ (+ (call-leaf st) 308224) (* i 176))))
;; Queued asynchronous copies, 256 rows.
(def- at_pend ((i i64)) -> i64 (return (+ (+ (call-leaf st) 353280) (* i (sizeof Pend)))))
;; Buffers that a stream still uses, 4096 rows.
(def- at_sref ((i i64)) -> i64 (return (+ (+ (call-leaf st) 361472) (* i (sizeof Sref)))))
;; Staging ranges in flight, 256 rows.
(def- at_shaz ((i i64)) -> i64 (return (+ (+ (call-leaf st) 525312) (* i (sizeof Shaz)))))
;; Allocations with pending legacy-stream DMA, 8192 rows.
(def- at_ldma ((i i64)) -> i64 (return (+ (+ (call-leaf st) 537600) (* i (sizeof Ldma)))))
;; Allocations that an enqueued kernel still reads, 8 rows.
(def- at_kbusy ((i i64)) -> i64 (return (+ (+ (call-leaf st) 734208) (* i (sizeof Kbusy)))))

;; Read, write, or add 1 to a scalar of St by its offset.
(def- get ((o i64)) -> i64 (return (call-leaf lda (+ (call-leaf st) o))))
(def- put ((o i64) (v i64)) -> i64 (return (call-leaf sta (+ (call-leaf st) o) v)))
(def- hit ((o i64)) -> i64 (return (call-leaf xadd (+ (call-leaf st) o) 1)))
(def- drop ((o i64)) -> i64 (return (call-leaf xadd (+ (call-leaf st) o) -1)))
(def- take_at ((o i64)) -> i64 (return (call-leaf take (+ (call-leaf st) o))))
;; Take and release the mutex, which guards the tables and the u64_* words.
(def- lock () -> i64 (return (call-leaf c_lock (call-leaf st))))
(def- unlock () -> i64 (return (call-leaf c_unlock (call-leaf st))))
;; Current context of the calling thread.
(def- ctx () -> i64 (return (call-leaf c_tls_get (call-leaf ldi (+ (call-leaf st) (offsetof St ctx_key))))))
(def- set_ctx ((c i64)) -> i64
  (return (call-leaf c_tls_set (call-leaf ldi (+ (call-leaf st) (offsetof St ctx_key))) c)))
;; Context stack of the calling thread: a count and 16 entries, or 0 while it is empty.
(def- stk () -> i64 (return (call-leaf c_tls_get (call-leaf ldi (+ (call-leaf st) (offsetof St stk_key))))))
(def- set_stk ((p i64)) -> i64
  (return (call-leaf c_tls_set (call-leaf ldi (+ (call-leaf st) (offsetof St stk_key))) p)))

;; ---- Failure injection ----

;; Kinds: 0 restore the caller's context, 1 synchronize, 2 clear block tables, 3 enqueue, 4 launch, 5 clear FSM state,
;; 6 enter a primary context, 7 synchronize the NULL stream, 8 free, 9 synchronous upload, 10 allocate, 11 retain,
;; 12 release, 13 address range, 14 create a stream, 15 free a host buffer, 16 destroy a stream, 17 destroy an event,
;; 18 load sm_90a code, 22 synchronize after the sm_90a probe, 24 and 25 instantiate a graph (with and without a handle).
;; A failed call changes nothing. Returns 1 if this call of kind k must fail.
(def- inj ((k i64)) -> i64
  (if (= (call-leaf take (call-leaf at_skip k)) 1) (return 0))
  (return (call-leaf take (call-leaf at_inj k))))

;; Fail the next n calls of kind k.
(def as_mock_inject ((k i64) (n i64)) -> i64
  (call-leaf sta (call-leaf at_skip k) 0)
  (return (call-leaf sta (call-leaf at_inj k) (call-leaf sx n))))
;; Let `skip` calls of kind k through, then fail the next n.
(def as_mock_inject_skip ((k i64) (skip i64) (n i64)) -> i64
  (call-leaf sta (call-leaf at_skip k) (call-leaf sx skip))
  (return (call-leaf sta (call-leaf at_inj k) (call-leaf sx n))))

;; ---- Counters that tests read ----

(def as_mock_trace ((i i64)) -> i64 (return (call-leaf lda (call-leaf at_trace (call-leaf sx i)))))
(def as_mock_live_streams () -> i64 (return (call-leaf get (offsetof St live_streams))))
(def as_mock_live_events () -> i64 (return (call-leaf get (offsetof St live_events))))
(def as_mock_live_graphs () -> i64 (return (call-leaf get (offsetof St live_graphs))))
(def as_mock_live_gexecs () -> i64 (return (call-leaf get (offsetof St live_gexecs))))
(def as_mock_live_dev () -> i64 (return (call-leaf get (offsetof St live_dev))))
(def as_mock_live_host () -> i64 (return (call-leaf get (offsetof St live_host))))
(def as_mock_mem_total () -> i64 (return (call-leaf get (offsetof St mem_total))))
(def as_mock_mem_used () -> i64 (return (call-leaf get (offsetof St mem_used))))
(def as_mock_graph_launches () -> i64 (return (call-leaf get (offsetof St graph_launches))))
(def as_mock_g_launches () -> i64 (return (call-leaf get (offsetof St graph_launches))))
(def as_mock_g_captures () -> i64 (return (call-leaf get (offsetof St g_captures))))
(def as_mock_g_beg_calls () -> i64 (return (call-leaf get (offsetof St g_beg_calls))))
(def as_mock_l2_win_sets () -> i64 (return (call-leaf get (offsetof St l2_win_sets))))
(def as_mock_l2_resets () -> i64 (return (call-leaf get (offsetof St l2_resets))))
(def as_mock_l2_set_calls () -> i64 (return (call-leaf get (offsetof St l2_sets))))
(def as_mock_l2_win_bytes () -> i64 (return (call-leaf get (offsetof St l2_win_bytes))))
(def as_mock_l2_limit () -> i64 (return (call-leaf lda (call-leaf at_l2 0))))
(def as_mock_peer_limit () -> i64 (return (call-leaf lda (call-leaf at_l2 1))))
(def as_mock_st_syncs () -> i64 (return (call-leaf get (offsetof St st_syncs))))
(def as_mock_peer_copies () -> i64 (return (call-leaf get (offsetof St peer_copies))))
(def as_mock_m1_sm90a () -> i64 (return (call-leaf get (offsetof St m1_sm90a))))
(def as_mock_m1_indep () -> i64 (return (call-leaf get (offsetof St m1_indep))))
(def as_mock_m1_collab () -> i64 (return (call-leaf get (offsetof St m1_collab))))
(def as_mock_tp_embed_wait_gen () -> i64 (return (call-leaf get (offsetof St tp_wait_gen))))
(def as_mock_pfx_launches () -> i64 (return (call-leaf get (offsetof St pfx_launches))))
(def as_mock_fsm_mask () -> i64 (return (call-leaf get (offsetof St fsm_mask))))
(def as_mock_fsm_mask_act () -> i64 (return (call-leaf get (offsetof St fsm_mask_act))))
(def as_mock_fused_live () -> i64 (return (call-leaf get (offsetof St fused_live))))
(def as_mock_st_opens () -> i64 (return (call-leaf get (offsetof St st_opens))))
(def as_mock_dotdot () -> i64 (return (call-leaf get (offsetof St dotdot))))
(def as_mock_nulprobe () -> i64 (return (call-leaf get (offsetof St nulprobe))))
(def as_mock_gen () -> i64 (return (call-leaf get (offsetof St gen))))
(def as_mock_watch_hits () -> i64 (return (call-leaf get (offsetof St watch_hits))))
(def as_mock_launches () -> i64 (return (call-leaf get (offsetof St launches))))
(def as_mock_tma_enc () -> i64 (return (call-leaf get (offsetof St tma_enc))))
(def as_mock_hop_launches () -> i64 (return (call-leaf get (offsetof St hop_launches))))
(def as_mock_awq_launches () -> i64 (return (call-leaf get (offsetof St awq_launches))))
(def as_mock_bf16_f16 () -> i64 (return (call-leaf get (offsetof St bf16_f16))))
(def as_mock_sk_reduce () -> i64 (return (call-leaf get (offsetof St sk_reduce))))
(def as_mock_attn_launches () -> i64 (return (call-leaf get (offsetof St attn_launches))))
(def as_mock_casc_launches () -> i64 (return (call-leaf get (offsetof St casc_launches))))
(def as_mock_pref_max_gy () -> i64 (return (call-leaf get (offsetof St pref_max_gy))))
(def as_mock_rope_launches () -> i64 (return (call-leaf get (offsetof St rope_launches))))
(def as_mock_silu_launches () -> i64 (return (call-leaf get (offsetof St silu_launches))))
(def as_mock_fsm_launches () -> i64 (return (call-leaf get (offsetof St fsm_launches))))
(def as_mock_spec_launches () -> i64 (return (call-leaf get (offsetof St spec_launches))))
(def as_mock_tp_launches () -> i64 (return (call-leaf get (offsetof St tp_launches))))
(def as_mock_libs_loaded () -> i64 (return (call-leaf get (offsetof St libs_loaded))))
(def as_mock_free_calls () -> i64 (return (call-leaf get (offsetof St free_calls))))
(def as_mock_unreserved_allocs () -> i64 (return (call-leaf get (offsetof St unres))))
;; References to the primary context of device d, or -1 for a bad ordinal.
(def as_mock_ctx_ref ((d i64)) -> i64
  (let ((i i64 (call-leaf sx d)))
    (return (if (and (>= i 0) (< i 1024)) (call-leaf ld (call-leaf at_ref i)) -1))))
;; Hash of the upload `back` places before the last one, or 0.
(def as_mock_htod_hash ((back i64)) -> i64
  (let ((n i64 (call-leaf get (offsetof St htod_n))) (b i64 (call-leaf sx back)))
    (return (if (and (< b n) (< b 16)) (call-leaf ld (call-leaf at_ring (- (- n 1) b))) 0))))

;; Violation counters by cause. `busy`: freed while a kernel or legacy-stream DMA still used the buffer. `ldma`: launched
;; on a non-blocking stream over pending legacy-stream DMA. `ctx`: last reference dropped while the context was current.
;; `shaz`: one staging buffer used by two streams.
(def as_mock_freed_busy () -> i64 (return (call-leaf get (offsetof St viol_busy))))
(def as_mock_viol_ldma () -> i64 (return (call-leaf get (offsetof St viol_ldma))))
(def as_mock_viol_ctx () -> i64 (return (call-leaf get (offsetof St viol_ctx))))
(def as_mock_viol_shaz () -> i64 (return (call-leaf get (offsetof St viol_shaz))))
;; Sum of all violations.
(def as_mock_violations () -> i64
  (let ((o i64 (offsetof St viol_dev)) (n i64 0))
    (while (<= o (offsetof St viol_shaz))
      (set! n (+ n (call-leaf get o)))
      (set! o (+ o 8)))
    (return n)))
;; Zero the scalars from offset a to offset b.
(def- clear_span ((a i64) (b i64)) -> i64
  (while (<= a b)
    (call-leaf put a 0)
    (set! a (+ a 8)))
  (return 0))
(def as_mock_clear_violations () -> i64
  (return (call-leaf clear_span (offsetof St viol_dev) (offsetof St viol_shaz))))

;; ---- Settings ----

(def as_mock_set_peer_limit ((v i64)) -> i64 (return (call-leaf sta (call-leaf at_l2 1) v)))
(def as_mock_set_l2_limit ((v i64)) -> i64 (return (call-leaf sta (call-leaf at_l2 0) v)))
(def as_mock_set_l2_round ((g i64)) -> i64 (return (call-leaf put (offsetof St l2_round) g)))
(def as_mock_set_mem_total ((v i64)) -> i64 (return (call-leaf put (offsetof St mem_total) v)))
(def as_mock_set_l2_reset_fail ((n i64)) -> i64 (return (call-leaf put (offsetof St fail_l2_rst) (call-leaf sx n))))
(def as_mock_set_corrupt_u64 ((v i64)) -> i64 (return (call-leaf put (offsetof St corrupt_u64) (call-leaf sx v))))
(def as_mock_set_corrupt_peer_off ((v i64)) -> i64
  (return (call-leaf put (offsetof St corrupt_peer_off) (call-leaf sx v))))
(def as_mock_set_corrupt_fused ((v i64)) -> i64 (return (call-leaf put (offsetof St corrupt_fused) (call-leaf sx v))))
(def as_mock_set_can_peer ((v i64)) -> i64 (return (call-leaf put (offsetof St can_peer) (call-leaf sx v))))
(def as_mock_set_fail_cap ((v i64)) -> i64 (return (call-leaf put (offsetof St fail_cap) (call-leaf sx v))))
(def as_mock_set_fail_glaunch ((v i64)) -> i64 (return (call-leaf put (offsetof St fail_glaunch) (call-leaf sx v))))
(def as_mock_set_sm90a_probe ((v i64)) -> i64 (return (call-leaf put (offsetof St sm90a_probe) (call-leaf sx v))))
(def as_mock_set_dev_cnt ((n i64)) -> i64 (return (call-leaf put (offsetof St dev_cnt) (call-leaf sx n))))
(def as_mock_set_fail_ev ((v i64)) -> i64 (return (call-leaf put (offsetof St fail_ev) (call-leaf sx v))))
(def as_mock_set_fail_dtoh ((v i64)) -> i64 (return (call-leaf put (offsetof St fail_dtoh) (call-leaf sx v))))
;; Result of an address-range query for an unknown pointer: 500 (default) or 1. The CUDA documentation lists both.
(def as_mock_set_range_unknown ((rc i64)) -> i64 (return (call-leaf put (offsetof St range_unknown) (call-leaf sx rc))))
;; Make an address-range query answer with a base n bytes below the pointer, as if it lay inside another allocation.
(def as_mock_range_shift ((n i64)) -> i64 (return (call-leaf put (offsetof St range_shift) (call-leaf sx n))))
;; Make a synchronization of the NULL stream drain nothing.
(def as_mock_null_sync_drop ((v i64)) -> i64 (return (call-leaf put (offsetof St ldma_drop) (call-leaf sx v))))
;; Make the first k_awq_repack mark its three inputs busy and the next n synchronizations fail.
(def as_mock_arm_awq_busy ((n i64)) -> i64 (return (call-leaf put (offsetof St awq_arm) (call-leaf sx n))))
;; Stream queries of the calling thread report "not ready": 2 for streams of device 1, 3 for the NULL stream.
(def as_mock_stall ((mode i64)) -> i64
  (return (call-leaf c_tls_set (call-leaf ldi (+ (call-leaf st) (offsetof St stall_key))) (call-leaf sx mode))))
(def as_mock_set_sm ((maj i64) (min i64)) -> i64
  (call-leaf put (offsetof St sm_maj) (call-leaf sx maj))
  (return (call-leaf put (offsetof St sm_min) (call-leaf sx min))))
(def as_mock_set_l2_attr ((p i64) (w i64)) -> i64
  (call-leaf put (offsetof St l2_attr_p) (call-leaf sx p))
  (return (call-leaf put (offsetof St l2_attr_w) (call-leaf sx w))))
(def as_mock_set_l2_set_fail ((skip i64) (n i64)) -> i64
  (call-leaf put (offsetof St skip_l2_set) (call-leaf sx skip))
  (return (call-leaf put (offsetof St fail_l2_set) (call-leaf sx n))))
(def as_mock_set_l2_fail ((n i64)) -> i64 (return (call-leaf as_mock_set_l2_set_fail 0 n)))
(def as_mock_set_l2_get_fail ((skip i64) (n i64)) -> i64
  (call-leaf put (offsetof St skip_l2_get) (call-leaf sx skip))
  (return (call-leaf put (offsetof St fail_l2_get) (call-leaf sx n))))
;; Failures of graph capture (begin, end), instantiation, launch and destruction, and of the L2 window attribute.
(def as_mock_set_g_fails ((beg i64) (end i64) (inst i64) (lnch i64) (del i64) (win i64)) -> i64
  (call-leaf put (offsetof St fail_g_beg) (call-leaf sx beg))
  (call-leaf put (offsetof St fail_g_end) (call-leaf sx end))
  (call-leaf put (offsetof St fail_g_inst) (call-leaf sx inst))
  (call-leaf put (offsetof St fail_g_launch) (call-leaf sx lnch))
  (call-leaf put (offsetof St fail_g_del) (call-leaf sx del))
  (return (call-leaf put (offsetof St fail_l2_win) (call-leaf sx win))))
;; Corrupt one byte of the v-th peer copy from now on.
(def as_mock_set_corrupt_peer ((v i64)) -> i64
  (call-leaf put (offsetof St corrupt_peer) (call-leaf sx v))
  (return (call-leaf put (offsetof St peer_seq) 0)))
;; Zero the launch counters, the graph and L2 failures and the L2 limits.
(def as_mock_reset_counts () -> i64
  (let ((i i64 0))
    (while (< i 17) (call-leaf sta (call-leaf at_trace i) 0) (set! i (+ i 1)))
    (call-leaf clear_span (offsetof St launches) (offsetof St l2_round))
    (call-leaf put (offsetof St l2_attr_p) 33554432)
    (call-leaf put (offsetof St l2_attr_w) 16777216)
    (set! i 0)
    (while (< i 1024) (call-leaf sta (call-leaf at_l2 i) 0) (set! i (+ i 1)))
    (return 0)))
;; Keep a copy of the next upload of exactly n bytes, up to 4096.
(def as_mock_capture ((n i64)) -> i64
  (call-leaf put (offsetof St cap_done) 0)
  (return (call-leaf put (offsetof St cap_n) (call-leaf sx n))))
;; Copy the captured upload to `out`. Returns 1 if there is one.
(def as_mock_capture_get ((out i64) (n i64)) -> i64
  (let ((k i64 (call-leaf sx n)))
    (if (or (= (call-leaf get (offsetof St cap_done)) 0) (> k 4096)) (return 0))
    (call-leaf c_memcpy out (call-leaf at_cap) k)
    (return 1)))
;; Count uploaded 16-bit words equal to the low half of v.
(def as_mock_watch ((v i64)) -> i64
  (call-leaf put (offsetof St watch_v) (bit-and v 65535))
  (call-leaf put (offsetof St watch_hits) 0)
  (return (call-leaf put (offsetof St watch_on) 1)))
