/* The C boundary of the SIMD-disabled VP8 oracle (Addendum Section 9).
 *
 * bench/media/vp8_portable_oracle.aln does the work through typed FFI, and this file keeps the two things that need
 * a C compiler: the VP8GetCPUInfo global libwebp calls through, and the layout of the public structs the Alien side
 * addresses by offset. Every field that side touches is asserted here, so a library upgrade which moves one fails
 * the build rather than quietly reading the wrong bytes.
 */
#include <stddef.h>
#include <stdint.h>
#include "webp/decode.h"
#include "webp/demux.h"

extern void *VP8GetCPUInfo;

/* Called before any libwebp call, so the decoder takes its portable path on every host. */
void media_vp8_disable_cpu_info(void) { VP8GetCPUInfo = NULL; }

_Static_assert(sizeof(WebPDecoderConfig) == 240, "WebP config size");
_Static_assert(offsetof(WebPDecoderConfig, output) == 40, "WebP output");
_Static_assert(offsetof(WebPDecoderConfig, options) == 160, "WebP options");
_Static_assert(offsetof(WebPDecBuffer, colorspace) == 0, "WebP colorspace");
_Static_assert(offsetof(WebPDecBuffer, width) == 4 && offsetof(WebPDecBuffer, height) == 8, "WebP geometry");
_Static_assert(offsetof(WebPDecBuffer, u) == 16 && offsetof(WebPRGBABuffer, rgba) == 0, "WebP raster");
_Static_assert(offsetof(WebPDecoderOptions, no_fancy_upsampling) == 4, "WebP upsampling");
_Static_assert(offsetof(WebPDecoderOptions, dithering_strength) == 44, "WebP dithering");
_Static_assert(offsetof(WebPDecoderOptions, alpha_dithering_strength) == 52, "WebP alpha dithering");
_Static_assert(sizeof(WebPBitstreamFeatures) == 40 && sizeof(WebPDecBuffer) == 120, "WebP feature and buffer sizes");
_Static_assert(sizeof(WebPRGBABuffer) == 24 && sizeof(WebPDecoderOptions) == 76, "WebP buffer and option sizes");
_Static_assert(offsetof(WebPAnimInfo, bgcolor) == 12, "canvas background");
_Static_assert(MODE_RGBA == 1 && VP8_STATUS_OK == 0, "WebP constants");
_Static_assert(WEBP_DECODER_ABI_VERSION == 528 && WEBP_DEMUX_ABI_VERSION == 263, "WebP ABI versions");
_Static_assert(sizeof(WebPAnimDecoderOptions) == 36, "animation options size");
_Static_assert(offsetof(WebPAnimDecoderOptions, color_mode) == 0, "animation color mode");
_Static_assert(offsetof(WebPAnimDecoderOptions, use_threads) == 4, "animation threads");
_Static_assert(sizeof(WebPAnimInfo) == 36, "animation info size");
_Static_assert(offsetof(WebPAnimInfo, canvas_width) == 0, "canvas width");
_Static_assert(offsetof(WebPAnimInfo, canvas_height) == 4, "canvas height");
_Static_assert(offsetof(WebPAnimInfo, loop_count) == 8, "loop count");
_Static_assert(offsetof(WebPAnimInfo, frame_count) == 16, "frame count");
_Static_assert(sizeof(WebPData) == 16 && offsetof(WebPData, bytes) == 0, "WebP data");
_Static_assert(offsetof(WebPData, size) == 8, "WebP data size");
