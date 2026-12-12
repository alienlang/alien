#ifndef ALIEN_ML_RT_QDECODE_LOOP_H
#define ALIEN_ML_RT_QDECODE_LOOP_H
/* In-daemon greedy decoding over a captured static decode plan (ml.static_plan).
 *
 *   V1 <id> PLAN_DECODE_GREEDY <plan_id> <n_steps> <block_size> <meta_h> <n_kv> <kv_h...> <n_stop> [<stop_id>...]
 *
 * meta_h is the plan's i32 metadata [token, pos, page, offset, block_table...]. Each step replays the plan
 * through handle_plan_run (with every validation and the paged-KV undo of a normal PLAN_RUN), reads the
 * greedy probe [-argmax, logit sum] it returns, frees both plan outputs, and rewrites the metadata in place
 * for the next position (page = block_table[pos / block_size], offset = pos % block_size). The loop
 * stops after n_steps, at a stop id, when the probe is non-finite (the caller then samples that step from
 * full logits with an ordinary PLAN_RUN, since the metadata still names it), or when another step would
 * leave the block table. Replies "OK <id> <status> <count> <tok...>" with status 0 = all n_steps ran (the
 * last may fill the final context slot), 1 = stop id, 2 = non-finite probe, 3 = context full before
 * n_steps; a failing step replies with that step's error. The plan must return exactly [probe, logits].
 * Keeping the loop in the daemon removes every client round trip between decode steps. */

/* Fixed-size saved copy of the daemon's response-capture state (nested capture of PLAN_RUN replies). */
typedef struct {
    void *base;
    uint32_t off, cap;
    size_t pos;
    bool capture, overflow;
} RtQdCaptureSave;

/* Redirects send_all into buf, saving the outer capture state. */
static void rt_qd_capture_push(RtState *st, RtQdCaptureSave *sv, char *buf, size_t cap) {
    sv->base = st->shm_base;
    sv->off = st->shm_resp_off;
    sv->cap = st->shm_resp_cap;
    sv->pos = st->shm_resp_pos;
    sv->capture = st->shm_resp_capture;
    sv->overflow = st->shm_resp_overflow;
    st->shm_base = buf;
    st->shm_resp_off = 0;
    st->shm_resp_cap = (uint32_t)cap;
    st->shm_resp_pos = 0;
    st->shm_resp_capture = true;
    st->shm_resp_overflow = false;
}

/* Restores the outer capture state; returns the captured byte count (0 on overflow). */
static size_t rt_qd_capture_pop(RtState *st, const RtQdCaptureSave *sv) {
    size_t n = st->shm_resp_overflow ? 0 : st->shm_resp_pos;
    st->shm_base = sv->base;
    st->shm_resp_off = sv->off;
    st->shm_resp_cap = sv->cap;
    st->shm_resp_pos = sv->pos;
    st->shm_resp_capture = sv->capture;
    st->shm_resp_overflow = sv->overflow;
    return n;
}

/* Runs the greedy loop described above and sends its single reply. */
static void rt_qd_plan_decode_greedy(RtState *st, int fd, uint64_t req_id, char **toks, int ntoks) {
    int64_t n_steps = 0, bs = 0, n_kv = 0, n_stop = 0;
    uint64_t meta_h = 0;
    if (ntoks < 9 || !rt_parse_i64(toks[4], &n_steps) || !rt_parse_i64(toks[5], &bs) || !rt_parse_u64(toks[6], &meta_h) ||
        !rt_parse_i64(toks[7], &n_kv) || n_steps < 1 || n_steps > 1000000 || bs < 1 || bs > INT32_MAX || n_kv < 0 ||
        n_kv > RT_PLAN_MAX_IO - 1 || ntoks < 9 + (int)n_kv || !rt_parse_i64(toks[8 + n_kv], &n_stop) || n_stop < 0 ||
        n_stop > 64 || ntoks != 9 + (int)n_kv + (int)n_stop) {
        send_err(fd, req_id, 0, "ERR_PARSE", "PLAN_DECODE_GREEDY <plan> <n> <block_size> <meta> <n_kv> <kv...> <n_stop> <ids...>");
        return;
    }
    if (g_wire_st != st || st->is_cuda) {
        send_err(fd, req_id, 0, "ERR_UNSUPPORTED", "PLAN_DECODE_GREEDY needs the CPU dispatcher");
        return;
    }
    int64_t plan_id = 0;
    const RtCompiledPlan *plan = rt_parse_i64(toks[3], &plan_id) ? rt_plan_lookup(st, plan_id) : NULL;
    if (!plan || plan->n_outputs != 2) {
        send_err(fd, req_id, 0, "ERR_INVALID_ARG", "PLAN_DECODE_GREEDY needs a live plan returning [probe, logits]");
        return;
    }
    int64_t stops[64];
    for (int64_t i = 0; i < n_stop; ++i)
        if (!rt_parse_i64(toks[9 + n_kv + i], &stops[i])) {
            send_err(fd, req_id, 0, "ERR_PARSE", "bad PLAN_DECODE_GREEDY stop id");
            return;
        }
    /* PLAN_RUN tokens: V1 id PLAN_RUN plan ni meta kv... 0 */
    static char *ptoks[RT_PLAN_MAX_IO + 8];
    char ni_buf[24];
    snprintf(ni_buf, sizeof(ni_buf), "%" PRId64, n_kv + 1);
    ptoks[0] = toks[0];
    ptoks[1] = toks[1];
    ptoks[2] = (char *)"PLAN_RUN";
    ptoks[3] = toks[3];
    ptoks[4] = ni_buf;
    ptoks[5] = toks[6];
    for (int64_t i = 0; i < n_kv; ++i) ptoks[6 + i] = toks[8 + i];
    ptoks[6 + n_kv] = (char *)"0";
    int pn = 7 + (int)n_kv;
    char *out = (char *)malloc((size_t)n_steps * 12u + 32u);
    if (!out) {
        send_err(fd, req_id, 0, "OOM", "PLAN_DECODE_GREEDY reply buffer");
        return;
    }
    size_t olen = 0;
    int64_t count = 0;
    int status = 0;
    char resp[1024];
    for (int64_t step = 0; step < n_steps; ++step) {
        RtSlot *meta = rt_lookup_handle(st, meta_h);
        if (!meta || meta->dtype != DT_I32 || meta->numel < 5 || meta->is_cuda || !meta->host_ptr) {
            free(out);
            send_err(fd, req_id, 0, "ERR_STALE_HANDLE", "PLAN_DECODE_GREEDY metadata must be live i32 [>= 5]");
            return;
        }
        if (meta->is_mmap || meta->is_kv_pool) {
            free(out);
            send_err(fd, req_id, 0, "ERR_INVALID_ARG", "PLAN_DECODE_GREEDY metadata cannot be mmap or kv_pool");
            return;
        }
        RtQdCaptureSave sv;
        rt_qd_capture_push(st, &sv, resp, sizeof(resp) - 1);
        handle_plan_run(st, fd, req_id, ptoks, pn);
        size_t rn = rt_qd_capture_pop(st, &sv);
        resp[rn] = '\0';
        size_t keep = rn;
        while (keep > 0 && (resp[keep - 1] == '\n' || resp[keep - 1] == '\r')) resp[--keep] = '\0';
        uint64_t hp = 0, hl = 0;
        static char *rt[RT_PLAN_MAX_IO + 4];
        int nt = keep > 0 && strncmp(resp, "OK ", 3) == 0 ? split_ws(resp, rt, RT_PLAN_MAX_IO + 3) : 0;
        if (nt != 4 || !rt_parse_u64(rt[2], &hp) || !rt_parse_u64(rt[3], &hl)) {
            for (int i = 2; i < nt; ++i) { /* never leave a published output behind */
                uint64_t h = 0;
                if (rt_parse_u64(rt[i], &h) && rt_lookup_handle(st, h)) rt_free_slot_idx(st, rt_handle_slot(h));
            }
            free(out);
            if (keep > 0 && strncmp(resp, "ERR", 3) == 0) {
                resp[keep] = '\n';
                (void)send_all(fd, resp, keep + 1); /* the failing step's own error line */
            } else {
                send_err(fd, req_id, 0, "ERR_INTERNAL", "PLAN_DECODE_GREEDY: plan must return [probe, logits]");
            }
            return;
        }
        RtSlot *ps = rt_lookup_handle(st, hp);
        float v0 = NAN, v1 = NAN;
        if (ps && ps->dtype == DT_F32 && ps->numel == 2 && ps->host_ptr) {
            v0 = ((const float *)ps->host_ptr)[0];
            v1 = ((const float *)ps->host_ptr)[1];
        }
        if (rt_lookup_handle(st, hp)) rt_free_slot_idx(st, rt_handle_slot(hp));
        if (rt_lookup_handle(st, hl)) rt_free_slot_idx(st, rt_handle_slot(hl));
        if (!isfinite(v0) || !isfinite(v1) || v0 > 0.0f || v0 < -16777216.0f) {
            status = 2;
            break;
        }
        int64_t tok = (int64_t)(-v0);
        int w = snprintf(out + olen, 13, " %" PRId64, tok);
        if (w > 0 && w < 13) olen += (size_t)w;
        count++;
        bool stop = false;
        for (int64_t i = 0; i < n_stop; ++i) stop = stop || stops[i] == tok;
        if (stop) {
            status = 1;
            break;
        }
        if (step + 1 == n_steps) break; /* all steps ran, even if the last one filled the context */
        int32_t *m = (int32_t *)meta->host_ptr;
        int64_t pos = (int64_t)m[1] + 1, width = meta->numel - 4;
        if (pos < 1 || pos > INT32_MAX || pos / bs >= width) {
            status = 3;
            break;
        }
        m[0] = (int32_t)tok;
        m[1] = (int32_t)pos;
        m[2] = m[4 + pos / bs];
        m[3] = (int32_t)(pos % bs);
    }
    out[olen] = '\0';
    size_t plen = olen + 48u;
    char *payload = (char *)malloc(plen);
    if (!payload) {
        free(out);
        send_err(fd, req_id, 0, "OOM", "PLAN_DECODE_GREEDY reply buffer");
        return;
    }
    snprintf(payload, plen, "%d %" PRId64 "%s", status, count, out);
    send_ok(fd, req_id, payload);
    free(payload);
    free(out);
}

#endif /* ALIEN_ML_RT_QDECODE_LOOP_H */
