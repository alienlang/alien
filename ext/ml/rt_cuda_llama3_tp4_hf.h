#ifndef ALIEN_ML_RT_CUDA_LLAMA3_TP4_HF_H
#define ALIEN_ML_RT_CUDA_LLAMA3_TP4_HF_H

/* rt_cuda_llama3_tp4_hf.h -- the HuggingFace config.json reader of the TP Llama-3 engine (rt_cuda_llama3_tp4.h includes
 * it right before its safetensors loader): the RtStLex JSON value readers, the Llama-3.1 / 3.3 rope_scaling block and
 * the model dimensions. Moved out of rt_cuda_llama3_tp4.h unchanged (W7 R2) to keep that file under the size cap. */

static bool rt_llama3_json_f64(RtStLex *lx, double *out) {
    rt_st_ws(lx);
    const uint8_t *start = lx->p;
    if (lx->p < lx->end && *lx->p == '-') lx->p++;
    if (lx->p >= lx->end || *lx->p < '0' || *lx->p > '9') return rt_st_fail(lx, "expected JSON number");
    if (*lx->p == '0') { lx->p++; }
    else { while (lx->p < lx->end && *lx->p >= '0' && *lx->p <= '9') lx->p++; }
    if (lx->p < lx->end && *lx->p == '.') {
        lx->p++;
        if (lx->p >= lx->end || *lx->p < '0' || *lx->p > '9') return rt_st_fail(lx, "bad JSON fraction");
        while (lx->p < lx->end && *lx->p >= '0' && *lx->p <= '9') lx->p++;
    }
    if (lx->p < lx->end && (*lx->p == 'e' || *lx->p == 'E')) {
        lx->p++;
        if (lx->p < lx->end && (*lx->p == '+' || *lx->p == '-')) lx->p++;
        if (lx->p >= lx->end || *lx->p < '0' || *lx->p > '9') return rt_st_fail(lx, "bad JSON exponent");
        while (lx->p < lx->end && *lx->p >= '0' && *lx->p <= '9') lx->p++;
    }
    size_t len = (size_t)(lx->p - start);
    if (len == 0 || len >= 64) return rt_st_fail(lx, "JSON number too long");
    char tmp[64];
    memcpy(tmp, start, len);
    tmp[len] = '\0';
    char *end = NULL;
    double v = strtod(tmp, &end);
    if (!end || *end != '\0' || !isfinite(v)) return rt_st_fail(lx, "non-finite JSON number");
    *out = v;
    return true;
}

static bool rt_llama3_json_i64(RtStLex *lx, int64_t *out) {
    double v = 0.0;
    if (!rt_llama3_json_f64(lx, &v)) return false;
    if (v < -9007199254740992.0 || v > 9007199254740992.0 || floor(v) != v)
        return rt_st_fail(lx, "expected integer JSON value");
    *out = (int64_t)v;
    return true;
}

static bool rt_llama3_json_bool(RtStLex *lx, bool *out) {
    rt_st_ws(lx);
    if (lx->end - lx->p >= 4 && memcmp(lx->p, "true", 4) == 0) { lx->p += 4; *out = true; return true; }
    if (lx->end - lx->p >= 5 && memcmp(lx->p, "false", 5) == 0) { lx->p += 5; *out = false; return true; }
    return rt_st_fail(lx, "expected JSON boolean");
}

static bool rt_llama3_parse_rope_scaling(RtStLex *lx, RtLlama3Model *m) {
    rt_st_ws(lx);
    if (lx->end - lx->p >= 4 && memcmp(lx->p, "null", 4) == 0) {
        lx->p += 4;
        return true;
    }
    if (!rt_st_expect(lx, '{', "rope_scaling must be an object or null")) return false;
    char rtype[64] = "";
    double factor = 8.0, low_f = 1.0, high_f = 4.0;
    int64_t orig_pos = 8192;
    if (rt_st_peek(lx, '}')) {
        lx->p++;
    } else {
        for (;;) {
            char *k = NULL;
            uint32_t klen = 0;
            if (!rt_st_string(lx, &k, &klen)) return false;
            if (!rt_st_expect(lx, ':', "expected ':' in rope_scaling")) { free(k); return false; }
            bool ok = true;
            if (strcmp(k, "rope_type") == 0 || strcmp(k, "type") == 0) {
                char *v = NULL;
                uint32_t vlen = 0;
                ok = rt_st_string(lx, &v, &vlen);
                if (ok) {
                    snprintf(rtype, sizeof(rtype), "%s", v);
                    free(v);
                }
            } else if (strcmp(k, "factor") == 0) {
                ok = rt_llama3_json_f64(lx, &factor);
            } else if (strcmp(k, "low_freq_factor") == 0) {
                ok = rt_llama3_json_f64(lx, &low_f);
            } else if (strcmp(k, "high_freq_factor") == 0) {
                ok = rt_llama3_json_f64(lx, &high_f);
            } else if (strcmp(k, "original_max_position_embeddings") == 0) {
                ok = rt_llama3_json_i64(lx, &orig_pos);
            } else {
                ok = rt_st_skip_json_val(lx, 0);
            }
            free(k);
            if (!ok) return false;
            if (rt_st_peek(lx, ',')) { lx->p++; continue; }
            if (!rt_st_expect(lx, '}', "expected '}' in rope_scaling")) return false;
            break;
        }
    }
    if (strcmp(rtype, "llama3") == 0) {
        if (!(factor >= 1.0) || !(low_f > 0.0) || !(high_f > low_f) || orig_pos < 1 || orig_pos > 1048576)
            return rt_st_fail(lx, "invalid llama3 rope_scaling parameters");
        m->rope_llama3 = true;
        m->rope_factor = factor;
        m->rope_low_freq = low_f;
        m->rope_high_freq = high_f;
        m->rope_orig_max_pos = (int)orig_pos;
    } else if (rtype[0] && strcmp(rtype, "default") != 0) {
        return rt_st_fail(lx, "unsupported rope_scaling type (only llama3 or null supported)");
    }
    return true;
}

static bool rt_llama3_parse_hf_config(RtLlama3Call c, RtLlama3Model *m, const char *dir, bool *out_tied) {
    *out_tied = false;
    char path[PATH_MAX];
    int len = snprintf(path, sizeof(path), "%s/config.json", dir);
    if (len < 0 || (size_t)len >= sizeof(path))
        return rt_llama3_error(c, "ERR_INVALID_ARG", "HF config.json path too long");
    /* Same confinement as SAFETENSORS_OPEN (rt_path_guard.h, persist-asan): allowed roots, no "..", no symlinks below
     * the root, fixed open-failure message. */
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(c.st, path, false, &ref, &pcode, &pmsg)) return rt_llama3_error(c, pcode, pmsg);
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) return rt_llama3_error(c, "ERR_IO", RT_PG_MSG_OPEN);
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < 2 || sb.st_size > 4 * 1024 * 1024) {
        close(fd);
        return rt_llama3_error(c, "ERR_INVALID_ARG", "invalid HF config.json file");
    }
    size_t fsize = (size_t)sb.st_size;
    uint8_t *buf = (uint8_t *)malloc(fsize);
    if (!buf) {
        close(fd);
        return rt_llama3_error(c, "ERR_OOM", "cannot allocate HF config.json buffer");
    }
    bool rd_ok = rt_llama3_read(c, fd, buf, fsize);
    close(fd);
    if (!rd_ok) {
        free(buf);
        return false;
    }

    int64_t layers = -1, dim = -1, heads = -1, kv = -1, ffn = -1, vocab = -1, head_dim = -1;
    double theta = 500000.0, eps = 1e-5;
    bool tied = false, attn_bias = false, mlp_bias = false;
    char model_type[64] = "llama", hidden_act[64] = "silu";

    RtStLex lx;
    memset(&lx, 0, sizeof(lx));
    lx.p = buf;
    lx.end = buf + fsize;
    bool ok = rt_st_expect(&lx, '{', "config.json must start with '{'");
    if (ok && rt_st_peek(&lx, '}')) {
        lx.p++;
    } else if (ok) {
        for (;;) {
            char *k = NULL;
            uint32_t klen = 0;
            if (!rt_st_string(&lx, &k, &klen)) { ok = false; break; }
            if (!rt_st_expect(&lx, ':', "expected ':' in config.json")) { free(k); ok = false; break; }
            if (strcmp(k, "num_hidden_layers") == 0) ok = rt_llama3_json_i64(&lx, &layers);
            else if (strcmp(k, "hidden_size") == 0) ok = rt_llama3_json_i64(&lx, &dim);
            else if (strcmp(k, "num_attention_heads") == 0) ok = rt_llama3_json_i64(&lx, &heads);
            else if (strcmp(k, "num_key_value_heads") == 0) ok = rt_llama3_json_i64(&lx, &kv);
            else if (strcmp(k, "intermediate_size") == 0) ok = rt_llama3_json_i64(&lx, &ffn);
            else if (strcmp(k, "vocab_size") == 0) ok = rt_llama3_json_i64(&lx, &vocab);
            else if (strcmp(k, "head_dim") == 0) ok = rt_llama3_json_i64(&lx, &head_dim);
            else if (strcmp(k, "rope_theta") == 0) ok = rt_llama3_json_f64(&lx, &theta);
            else if (strcmp(k, "rms_norm_eps") == 0) ok = rt_llama3_json_f64(&lx, &eps);
            else if (strcmp(k, "tie_word_embeddings") == 0) ok = rt_llama3_json_bool(&lx, &tied);
            else if (strcmp(k, "attention_bias") == 0) ok = rt_llama3_json_bool(&lx, &attn_bias);
            else if (strcmp(k, "mlp_bias") == 0) ok = rt_llama3_json_bool(&lx, &mlp_bias);
            else if (strcmp(k, "model_type") == 0) {
                char *v = NULL; uint32_t vl = 0;
                ok = rt_st_string(&lx, &v, &vl);
                if (ok) { snprintf(model_type, sizeof(model_type), "%s", v); free(v); }
            } else if (strcmp(k, "hidden_act") == 0) {
                char *v = NULL; uint32_t vl = 0;
                ok = rt_st_string(&lx, &v, &vl);
                if (ok) { snprintf(hidden_act, sizeof(hidden_act), "%s", v); free(v); }
            } else if (strcmp(k, "rope_scaling") == 0) {
                ok = rt_llama3_parse_rope_scaling(&lx, m);
            } else {
                ok = rt_st_skip_json_val(&lx, 0);
            }
            free(k);
            if (!ok) break;
            if (rt_st_peek(&lx, ',')) { lx.p++; continue; }
            if (!rt_st_expect(&lx, '}', "expected '}' in config.json")) { ok = false; break; }
            break;
        }
    }
    if (ok) {
        rt_st_ws(&lx);
        if (lx.p != lx.end) ok = rt_st_fail(&lx, "trailing bytes in config.json");
    }
    free(buf);
    if (!ok) {
        strcpy(c.code, "ERR_INVALID_ARG");
        snprintf(c.message, c.capacity, "HF config.json: %.200s", lx.err[0] ? lx.err : "parse error");
        return false;
    }
    if (kv < 0) kv = heads;
    if (layers != m->shape.layers * (m->pp ? m->pp_world : 1) || dim != m->shape.dim || heads != m->shape.heads || kv != m->shape.kv ||
        ffn != m->shape.ffn || vocab != m->shape.vocab || (head_dim > 0 && head_dim != m->shape.dh))
        return rt_llama3_error(c, "ERR_INVALID_ARG", "HF config.json dimensions do not match requested Llama-3 shape");
    if (strcmp(model_type, "llama") != 0 || strcmp(hidden_act, "silu") != 0 || attn_bias || mlp_bias ||
        !(theta > 1.0) || !(eps > 0.0) || !isfinite(theta) || !isfinite(eps))
        return rt_llama3_error(c, "ERR_INVALID_ARG", "HF config.json requires Llama SiLU, no bias, valid theta/eps");
    m->rope_theta = theta;
    m->rms_eps = (float)eps;
    *out_tied = tied;
    if (m->rope_llama3) {
        snprintf(m->rope_desc, sizeof(m->rope_desc), "llama3(f=%.1f,lo=%.1f,hi=%.1f,orig=%d)",
                 m->rope_factor, m->rope_low_freq, m->rope_high_freq, m->rope_orig_max_pos);
    } else {
        snprintf(m->rope_desc, sizeof(m->rope_desc), "unscaled(theta=%.0f)", m->rope_theta);
    }
    return true;
}

#endif /* ALIEN_ML_RT_CUDA_LLAMA3_TP4_HF_H */
