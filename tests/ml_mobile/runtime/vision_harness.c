/* Entry for rt_vision_diff.aln: ampk_vis_ws is static inline, so Alien cannot link to it. */
#include "ampk_rt_internal.h"

uint64_t ampk_wb_vis_ws_size(uint32_t s);
uint64_t ampk_wb_vis_ws_size(uint32_t s) {
    ampk_vis_ws_layout wl;
    ampk_vis_ws(s, &wl);
    return wl.size;
}
