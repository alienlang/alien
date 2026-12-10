/* Integrates checked counter.aln with the C engine. No UIKit, ART, or timing claims. */
#include "am_runtime.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef AM_COUNTER_AOT
extern const AmAotVTable counter_vtable;
#endif
#ifdef AM_COUNTER_IOS_MOCK
#include "AMUIKitMockRuntime.h"
#endif

static void require(bool ok, const char *what) {
    if (ok) return;
    fprintf(stderr, "counter smoke: %s\n", what);
    exit(EXIT_FAILURE);
}

typedef struct {
    AmApp *app;
    uint32_t button;
} Host;

static size_t event_packet(Host *host, uint8_t *buf, size_t cap, bool tap) {
    uint32_t epoch = am_app_committed_view_epoch(host->app);
    int i = am_amev_write_header(buf, cap, 0, epoch, am_app_committed_frame_seq(host->app), 1);
    require(i > 0, "encode event header");
    AmEvRec event = {0};
    if (tap) {
        require(host->button != 0, "missing tap target");
        event.kind = AM_EV_TAP;
        event.target_node_id = host->button;
        event.handler_id = 1;
        event.arg3 = (int32_t)epoch;
    } else {
        event.kind = AM_EV_VIEWPORT;
        event.arg0 = 16;
        event.arg1 = 320 * 16;
        event.arg2 = 640 * 16;
        event.aux_seq = 1;
    }
    int bytes = am_amev_write_record(buf + i, cap - (size_t)i, &event);
    require(bytes > 0, "encode event record");
    return (size_t)i + (size_t)bytes;
}

/* Deterministic headless measurement, not a proxy for on-device font cost. */
static int answer(Host *host, AmPatchEnvelope *patch, AmMeasureEnvelope *m) {
    uint8_t reply[AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH];
    size_t pos = AM_AMMQ_HDR_SIZE;
    const uint8_t *req = m->ammq_bytes;
    require(m->ammq_len >= pos && memcmp(req, "AMMQ", 4) == 0, "AMMQ header");
    uint32_t count = am_rd_u32(req + 20);
    require(count > 0 && count <= AM_MAX_MEASURE_BATCH, "AMMQ count");
    require(am_ammr_write_header(reply, sizeof(reply), m->round, m->pending_token,
                                m->measure_env_gen, count) == AM_AMMR_HDR_SIZE, "AMMR header");
    for (uint32_t i = 0; i < count; ++i) {
        require(m->ammq_len - pos >= 20, "AMMQ record");
        uint16_t text_len = am_rd_u16(req + pos + 18);
        require(m->ammq_len - pos - 20 >= text_len, "AMMQ text extent");
        uint32_t cps = 0;
        for (uint16_t k = 0; k < text_len; ++k) cps += (req[pos + 20U + k] & 0xc0U) != 0x80U;
        int32_t size = am_rd_i32(req + pos + 8);
        uint8_t *res = reply + AM_AMMR_HDR_SIZE + 12U * i;
        am_wr_u32(res, am_rd_u32(req + pos));
        am_wr_i32(res + 4, (int32_t)((int64_t)cps * size / 2));
        am_wr_i32(res + 8, size * 5 / 4);
        pos += 20U + text_len;
    }
    require(pos == m->ammq_len, "AMMQ trailing bytes");
    return am_app_provide_measures(host->app, m->pending_token, reply,
                                   AM_AMMR_HDR_SIZE + 12U * count, patch, m);
}

static AmPatchEnvelope step(Host *host, bool tap) {
    uint8_t events[AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE];
    size_t len = event_packet(host, events, sizeof(events), tap);
    AmPatchEnvelope patch;
    AmMeasureEnvelope m;
    int rc = am_app_step(host->app, events, len, &patch, &m);
    for (unsigned rounds = 0; rc == AM_STATUS_MEASURE_PENDING && rounds < 16; ++rounds) {
        rc = answer(host, &patch, &m);
    }
    require(rc == AM_STATUS_PATCH_PENDING, "expected a staged patch");
    return patch;
}

/* Check actual opcode record boundaries and the counter label in a matched turn. */
static void expect_patch(Host *host, const AmPatchEnvelope *patch, unsigned n) {
    const uint8_t *b = patch->patch_bytes;
    size_t len = patch->patch_len, pos = AM_AMBP_HDR_SIZE;
    uint16_t flags;
    uint32_t epoch, seq, ops;
    require(am_ambp_parse_header(b, len, &flags, &epoch, &seq, &ops) == AM_OK, "AMBP header");
    require(flags == (n == 0 ? AMBP_FLAG_FULL_RESET : 0), "unexpected reset");
    require(seq == n + 1, "unexpected frame sequence");
    char label[32];
    int count_len = snprintf(label, sizeof(label), "Count: %u", n);
    bool saw_count = false;
    for (uint32_t i = 0; i < ops; ++i) {
        AmBpOp op;
        require(am_ambp_next_op(b, len, &pos, &op) == AM_OK, "malformed patch op");
        if (op.op == AM_BP_BIND_EVENT && op.a == AM_EV_TAP && op.b == 1) host->button = op.node_id;
        if (op.op == AM_BP_SET_PROP_STR && op.prop_id == AM_PROP_TEXT &&
            op.str_len == (uint16_t)count_len && memcmp(op.str, label, op.str_len) == 0) saw_count = true;
        if (n != 0) {
            require(op.op != AM_BP_CREATE && op.op != AM_BP_DESTROY && op.op != AM_BP_INSERT_CHILD,
                    "a tap remounted a widget");
        }
    }
    if (!saw_count || pos != len || host->button == 0) {
        fprintf(stderr, "frame %u: count=%d button=%u consumed=%zu/%zu ops=%u\n",
                n, saw_count, host->button, pos, len, ops);
        require(false, "counter output or button missing");
    }
}

#ifdef AM_COUNTER_IOS_MOCK
/* Verify that adapter-applied native mock records, not just patches, reflect the same taps. */
static void ios_counter(const uint8_t *bc, size_t len) {
    AmMockUIKit mock;
    am_mock_uikit_init(&mock);
    AMUIKitOps callbacks = am_mock_uikit_ops();
    AmIosHost *host = am_ios_host_create(0, &callbacks, &mock);
    require(host != NULL && am_ios_host_load_bytecode(host, bc, len) == AM_OK, "iOS load");
    require(am_ios_host_send_viewport(host, 320 * 16, 640 * 16, 0, 0, 16) == AM_OK, "iOS mount");
    const AmMockView *root = am_mock_uikit_find(&mock, mock.root_id);
    require(root && root->kind == AM_VIEW_VSTACK && root->child_count == 2, "iOS root children");
    uint32_t text = root->children[0], button = root->children[1];
    for (unsigned n = 0; n <= 12; ++n) {
        const AmMockView *label = am_mock_uikit_find(&mock, text);
        const AmMockView *btn = am_mock_uikit_find(&mock, button);
        char expected[32];
        int bytes = snprintf(expected, sizeof(expected), "Count: %u", n);
        require(label && label->text_len == (uint16_t)bytes && memcmp(label->text, expected, (size_t)bytes) == 0,
                "iOS counter label");
        require(btn && btn->tap_handler_id == 1 && mock.live_count == 3, "iOS tap binding or widget identity");
        if (n < 12) {
            require(am_ios_host_send_tap(host, button, btn->tap_handler_id, btn->tap_view_epoch, n + 1) == AM_OK,
                    "iOS tap transaction");
        }
    }
    am_ios_host_destroy(host);
    puts("[PASS] iOS C11 adapter through a headless UIKit mock: boot and 12 taps");
}
#endif

int main(int argc, char **argv) {
    require(argc == 2, "usage: test_counter_smoke COUNTER.ambc");
    FILE *f = fopen(argv[1], "rb");
    require(f != NULL, "open bytecode");
    uint8_t bc[4096];
    size_t len = fread(bc, 1, sizeof(bc), f);
    require(len > 0 && feof(f) && !ferror(f), "read counter bytecode");
    require(fclose(f) == 0, "close bytecode");
    Host vm = {am_app_create(0), 0};
    require(vm.app != NULL && am_app_load_bytecode(vm.app, bc, len) == AM_OK, "load bytecode");
#ifdef AM_COUNTER_AOT
    Host aot = {am_app_create(0), 0};
    require(aot.app != NULL && am_app_register_aot(aot.app, &counter_vtable) == AM_OK, "register AOT");
#endif
    for (unsigned count = 0; count <= 12; ++count) {
        AmPatchEnvelope patch = step(&vm, count != 0);
        expect_patch(&vm, &patch, count);
#ifdef AM_COUNTER_AOT
        AmPatchEnvelope peer = step(&aot, count != 0);
        expect_patch(&aot, &peer, count);
        require(peer.patch_len == patch.patch_len && memcmp(peer.patch_bytes, patch.patch_bytes,
                peer.patch_len) == 0, "VM and AOT patches diverged");
        require(am_app_commit(aot.app, peer.pending_token) == AM_OK, "commit AOT patch");
#endif
        require(am_app_commit(vm.app, patch.pending_token) == AM_OK, "commit bytecode patch");
    }
    am_app_destroy(vm.app);
#ifdef AM_COUNTER_IOS_MOCK
    ios_counter(bc, len);
#endif
#ifdef AM_COUNTER_AOT
    am_app_destroy(aot.app);
    puts("[PASS] checked Alien counter: 13 byte-identical VM and AOT patches");
#else
    puts("[PASS] checked Alien counter: boot and 12 taps in the VM");
#endif
    return EXIT_SUCCESS;
}
