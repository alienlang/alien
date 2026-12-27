/* bench/touch/app_only_host.c -- The smallest honest host for a generated
 * AlienTouch AOT module, used by the benchmark size and link-time rows.
 *
 * It creates an app, registers the module linked beside it, and commits the
 * first frame from the shared mount packet in app_host_common.h, which is
 * also where its text-measure policy lives. That is the least a program can
 * do and still be the app: every engine path a first frame needs stays
 * reachable, while scripts, traces, migration, effects inspection and
 * assertions do not. Those belong to the parity oracle, and a size row must
 * not measure them. The Swift counterpart in clean_aot_kit.aln sends the
 * same packet, and a test pins the frame this host commits against the one
 * the oracle's packet and policy produce. */
#include "app_host_common.h"

extern const AmAotVTable app_vtable;

int main(void) {
    AmApp *app = am_app_create_with_config_profile(AM_PROFILE_UI_V1, 63U, &AM_SLAB_MAX);
    if (app == NULL) return 1;
    uint8_t evbuf[AM_AMEV_HDR_SIZE + 2U * AM_AMEV_REC_HDR_SIZE];
    size_t n = app_mount_packet(evbuf, sizeof(evbuf));
    /* Success means one thing only: a nonempty patch reached commit and commit
     * accepted it. AM_OK from the step or measure path staged no frame at all,
     * so app_run_turn fails it exactly as it fails an empty patch. */
    bool committed = n > 0 && am_app_register_aot(app, &app_vtable) == AM_OK &&
                     app_run_turn(app, evbuf, n, NULL, NULL);
    am_app_destroy(app);
    return committed ? 0 : 1;
}
