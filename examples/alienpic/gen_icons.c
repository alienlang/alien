/* examples/alienpic/gen_icons.c -- Deterministic square AlienPic app icons
 * (192x192 & 512x512 for Web PWA manifest; 1024x1024 for iOS AppIcon).
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <zlib.h>

static void wr_be32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v >> 24); p[1] = (uint8_t)(v >> 16);
    p[2] = (uint8_t)(v >> 8);  p[3] = (uint8_t)v;
}

static int wr_chunk(FILE *f, const char tag[4], const uint8_t *data, uint32_t len) {
    uint8_t hdr[8], crc_b[4];
    wr_be32(hdr, len);
    memcpy(hdr + 4, tag, 4);
    uLong crc = crc32(0L, Z_NULL, 0);
    crc = crc32(crc, (const Bytef *)tag, 4);
    if (len > 0) crc = crc32(crc, data, len);
    wr_be32(crc_b, (uint32_t)crc);
    return fwrite(hdr, 1, 8, f) == 8 && (len == 0 || fwrite(data, 1, len, f) == len) &&
           fwrite(crc_b, 1, 4, f) == 4;
}

static int write_icon(const char *path, int sz) {
    size_t row = 1U + (size_t)sz * 3U;
    size_t raw_len = row * (size_t)sz;
    uint8_t *raw = (uint8_t *)malloc(raw_len);
    if (!raw) return 1;
    float inv = 2.0f / (float)sz;
    for (int y = 0; y < sz; ++y) {
        uint8_t *p = raw + (size_t)y * row;
        *p++ = 0;
        float ny = (float)y * inv - 1.0f;
        for (int x = 0; x < sz; ++x) {
            float nx = (float)x * inv - 1.0f;
            float r = sqrtf(nx * nx + ny * ny);
            /* Deep cosmic navy gradient */
            float bg_t = 0.5f * (1.0f - ny);
            float cr = 11.0f + 16.0f * bg_t;
            float cg = 17.0f + 28.0f * bg_t;
            float cb = 32.0f + 46.0f * bg_t;
            /* Glowing teal orbital ring */
            float ring = fabsf(r - 0.62f);
            float glow = expf(-ring * ring * 65.0f);
            cr += 18.0f * glow; cg += 196.0f * glow; cb += 186.0f * glow;
            /* Stylized glowing alien eyes (slanted ellipses) */
            float ex = fabsf(nx) - 0.22f, ey = ny + 0.04f;
            float rx = ex * 0.90f - ey * 0.43f, ry = ex * 0.43f + ey * 0.90f;
            float eye = (rx * rx) / 0.022f + (ry * ry) / 0.009f;
            if (eye < 1.0f) {
                float e = 1.0f - eye;
                cr += 80.0f * e; cg += 245.0f * e; cb += 220.0f * e;
            }
            p[0] = (uint8_t)(cr > 255.0f ? 255 : cr);
            p[1] = (uint8_t)(cg > 255.0f ? 255 : cg);
            p[2] = (uint8_t)(cb > 255.0f ? 255 : cb);
            p += 3;
        }
    }
    uLongf zlen = compressBound((uLong)raw_len);
    uint8_t *zbuf = (uint8_t *)malloc((size_t)zlen);
    int ok = 0;
    if (zbuf && compress2(zbuf, &zlen, raw, (uLong)raw_len, Z_BEST_COMPRESSION) == Z_OK) {
        FILE *f = fopen(path, "wb");
        if (f) {
            static const uint8_t sig[8] = {137, 80, 78, 71, 13, 10, 26, 10};
            uint8_t ihdr[13] = {0};
            wr_be32(ihdr, (uint32_t)sz);
            wr_be32(ihdr + 4, (uint32_t)sz);
            ihdr[8] = 8; ihdr[9] = 2;
            ok = fwrite(sig, 1, 8, f) == 8 && wr_chunk(f, "IHDR", ihdr, 13) &&
                 wr_chunk(f, "IDAT", zbuf, (uint32_t)zlen) && wr_chunk(f, "IEND", NULL, 0);
            fclose(f);
        }
    }
    free(zbuf);
    free(raw);
    return ok ? 0 : 1;
}

int main(int argc, char **argv) {
    if (argc < 2) return 2;
    char p[512];
    int sizes[3] = {192, 512, 1024};
    int n = (argc >= 3 && strcmp(argv[2], "--ios") == 0) ? 3 : 2;
    for (int i = (n == 3 ? 2 : 0); i < n; ++i) {
        int wr = snprintf(p, sizeof(p), "%s/icon-%d.png", argv[1], sizes[i]);
        if (wr <= 0 || (size_t)wr >= sizeof(p) || write_icon(p, sizes[i]) != 0) return 1;
    }
    return 0;
}
