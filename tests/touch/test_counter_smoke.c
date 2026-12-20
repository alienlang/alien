/* Integrates checked counter.aln with the C engine. */
#include "test_touch_bc_helper.h"

#ifdef AM_COUNTER_AOT
extern const AmAotVTable counter_vtable;
#endif
#ifdef AM_COUNTER_IOS_MOCK
#include "AMUIKitMockRuntime.h"
#endif

typedef struct { AmApp *app; uint32_t button; } Host;

static AmPatchEnvelope step_host(Host *host, bool tap) {
    Ev e;
    uint32_t ep = am_app_committed_view_epoch(host->app);
    ev_begin(&e, 0, ep, am_app_committed_frame_seq(host->app));
    if (tap) { REQUIRE(host->button != 0); ev_ui(&e, AM_EV_TAP, host->button, 1, 0, 0, ep); }
    else ev_viewport(&e, 16, 320 * 16, 640 * 16, 1);
    AmPatchEnvelope patch; AmMeasureEnvelope m;
    int rc = am_app_step(host->app, e.buf, e.len, &patch, &m);
    for (unsigned rounds = 0; rc == AM_STATUS_MEASURE_PENDING && rounds < 16; ++rounds) {
        uint8_t reply[AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH];
        const uint8_t *req = m.ammq_bytes;
        REQUIRE(m.ammq_len >= AM_AMMQ_HDR_SIZE && memcmp(req, "AMMQ", 4) == 0);
        uint32_t cnt = am_rd_u32(req + 20);
        REQUIRE(cnt > 0 && cnt <= AM_MAX_MEASURE_BATCH);
        REQUIRE(am_ammr_write_header(reply, sizeof(reply), m.round, m.pending_token, m.measure_env_gen, cnt) == (int)AM_AMMR_HDR_SIZE);
        size_t pos = AM_AMMQ_HDR_SIZE;
        for (uint32_t i = 0; i < cnt; ++i) {
            REQUIRE(m.ammq_len - pos >= 20);
            uint16_t tl = am_rd_u16(req + pos + 18);
            REQUIRE(m.ammq_len - pos - 20 >= tl);
            uint32_t cps = 0;
            for (uint16_t k = 0; k < tl; ++k) cps += (req[pos + 20U + k] & 0xc0U) != 0x80U;
            int32_t sz = am_rd_i32(req + pos + 8);
            uint8_t *res = reply + AM_AMMR_HDR_SIZE + 12U * i;
            am_wr_u32(res, am_rd_u32(req + pos));
            am_wr_i32(res + 4, (int32_t)((int64_t)cps * sz / 2));
            am_wr_i32(res + 8, sz * 5 / 4);
            pos += 20U + tl;
        }
        REQUIRE(pos == m.ammq_len);
        rc = am_app_provide_measures(host->app, m.pending_token, reply, AM_AMMR_HDR_SIZE + 12U * cnt, &patch, &m);
    }
    REQUIRE(rc == AM_STATUS_PATCH_PENDING);
    return patch;
}

static void expect_patch(Host *host, const AmPatchEnvelope *patch, unsigned n) {
    uint16_t flags; uint32_t epoch, seq, ops;
    size_t pos = AM_AMBP_HDR_SIZE;
    REQUIRE(am_ambp_parse_header(patch->patch_bytes, patch->patch_len, &flags, &epoch, &seq, &ops) == AM_OK);
    REQUIRE(flags == (n == 0 ? AMBP_FLAG_FULL_RESET : 0) && seq == n + 1);
    char label[32]; int clen = snprintf(label, sizeof(label), "Count: %u", n);
    bool saw = false;
    for (uint32_t i = 0; i < ops; ++i) {
        AmBpOp op;
        REQUIRE(am_ambp_next_op(patch->patch_bytes, patch->patch_len, &pos, &op) == AM_OK);
        if (op.op == AM_BP_BIND_EVENT && op.a == AM_EV_TAP && op.b == 1) host->button = op.node_id;
        if (op.op == AM_BP_SET_PROP_STR && op.prop_id == AM_PROP_TEXT && op.str_len == (uint16_t)clen &&
            memcmp(op.str, label, op.str_len) == 0) saw = true;
        if (n != 0) REQUIRE(op.op != AM_BP_CREATE && op.op != AM_BP_DESTROY && op.op != AM_BP_INSERT_CHILD);
    }
    REQUIRE(saw && pos == patch->patch_len && host->button != 0);
}

int main(int argc, char **argv) {
    REQUIRE(argc == 2);
    size_t len = 0; uint8_t *bc = am_test_slurp(argv[1], 4096U, &len);
    REQUIRE(bc && len > 0);
    Host vm = {am_app_create(0), 0};
    REQUIRE(vm.app && am_app_load_bytecode(vm.app, bc, len) == AM_OK);
#ifdef AM_COUNTER_AOT
    Host aot = {am_app_create(0), 0};
    REQUIRE(aot.app && am_app_register_aot(aot.app, &counter_vtable) == AM_OK);
#endif
    for (unsigned count = 0; count <= 12; ++count) {
        AmPatchEnvelope patch = step_host(&vm, count != 0);
        expect_patch(&vm, &patch, count);
#ifdef AM_COUNTER_AOT
        AmPatchEnvelope peer = step_host(&aot, count != 0);
        expect_patch(&aot, &peer, count);
        REQUIRE(peer.patch_len == patch.patch_len && memcmp(peer.patch_bytes, patch.patch_bytes, peer.patch_len) == 0);
        REQUIRE(am_app_commit(aot.app, peer.pending_token) == AM_OK);
#endif
        REQUIRE(am_app_commit(vm.app, patch.pending_token) == AM_OK);
    }
    am_app_destroy(vm.app);
#ifdef AM_COUNTER_IOS_MOCK
    {
        AmMockUIKit mock; am_mock_uikit_init(&mock); AMUIKitOps cb = am_mock_uikit_ops();
        AmIosHost *host = am_ios_host_create(0, &cb, &mock);
        REQUIRE(host && am_ios_host_load_bytecode(host, bc, len) == AM_OK &&
                am_ios_host_send_viewport(host, 320 * 16, 640 * 16, 0, 0, 16) == AM_OK);
        const AmMockView *root = am_mock_uikit_find(&mock, mock.root_id);
        REQUIRE(root && root->kind == AM_VIEW_VSTACK && root->child_count == 2);
        uint32_t text = root->children[0], button = root->children[1];
        for (unsigned n = 0; n <= 12; ++n) {
            const AmMockView *lbl = am_mock_uikit_find(&mock, text), *btn = am_mock_uikit_find(&mock, button);
            char exp[32]; int bytes = snprintf(exp, sizeof(exp), "Count: %u", n);
            REQUIRE(lbl && lbl->text_len == (uint16_t)bytes && memcmp(lbl->text, exp, (size_t)bytes) == 0);
            REQUIRE(btn && btn->tap_handler_id == 1 && mock.live_count == 3);
            if (n < 12) REQUIRE(am_ios_host_send_tap(host, button, btn->tap_handler_id, btn->tap_view_epoch, n + 1) == AM_OK);
        }
        am_ios_host_destroy(host);
        puts("[PASS] iOS C11 adapter through a headless UIKit mock: boot and 12 taps");
    }
#endif
    free(bc);
#ifdef AM_COUNTER_AOT
    am_app_destroy(aot.app);
    puts("[PASS] checked Alien counter: 13 byte-identical VM and AOT patches");
#else
    puts("[PASS] checked Alien counter: boot and 12 taps in the VM");
#endif
    return EXIT_SUCCESS;
}
