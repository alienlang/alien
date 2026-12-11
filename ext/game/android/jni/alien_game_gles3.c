/* ext/game/android/jni/alien_game_gles3.c -- Freestanding C11 OpenGL ES 3.0 AGDL v1 renderer
 * with 16-bit hardware Z-buffer (op=5 aux16), dynamic point lighting, and additive HDR glow.
 */
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#ifdef __ANDROID__
#include <GLES3/gl3.h>
#endif

#ifndef AG_GLES3_MAX_VERTS
#define AG_GLES3_MAX_VERTS 49152
#endif

typedef struct {
    float x, y, z, r, g, b, a;
} AgGlesVert;

typedef struct {
    float lx, ly, lr, lg, lb, enabled;
    float clear_r, clear_g, clear_b;
    uint32_t depth_count;
    uint32_t alpha_count;
    uint32_t add_count;
    uint32_t last_sfx_id;
    AgGlesVert *depth_verts;
    AgGlesVert *alpha_verts;
    AgGlesVert *add_verts;
#ifdef __ANDROID__
    GLuint prog;
    GLuint vao;
    GLuint vbo;
    GLint u_light_pos;
    GLint u_light_col;
    GLint u_light_en;
#endif
} AgGlesRenderer;

static uint32_t rd_u32_le(const uint8_t *p) {
    return ((uint32_t)p[0]) | ((uint32_t)p[1] << 8)
         | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static float rd_f32_le(const uint8_t *p) {
    uint32_t u = rd_u32_le(p);
    float f = 0.0f;
    memcpy(&f, &u, sizeof(f));
    return f;
}

static void unpack_rgba(uint32_t u, float out[4]) {
    out[0] = (float)((u >> 24) & 255u) / 255.0f;
    out[1] = (float)((u >> 16) & 255u) / 255.0f;
    out[2] = (float)((u >> 8) & 255u) / 255.0f;
    out[3] = (float)(u & 255u) / 255.0f;
}

static void push_tri(AgGlesRenderer *ren, int additive,
                     float x0, float y0, float x1, float y1, float x2, float y2,
                     const float c[4], float fw, float fh, uint32_t z16) {
    if (c[3] <= 0.004f || !isfinite(fw) || !isfinite(fh) || fw < 1.0f || fh < 1.0f) return;
    if (!isfinite(x0) || !isfinite(y0) || !isfinite(x1) || !isfinite(y1) || !isfinite(x2) || !isfinite(y2)) return;
    int is_depth = (!additive && z16 > 0u && c[3] >= 0.985f);
    AgGlesVert *dst = additive ? ren->add_verts : (is_depth ? ren->depth_verts : ren->alpha_verts);
    uint32_t *cnt = additive ? &ren->add_count : (is_depth ? &ren->depth_count : &ren->alpha_count);
    if (!dst || *cnt + 3u > AG_GLES3_MAX_VERTS) return;
    float z = is_depth ? (((float)(z16 > 65535u ? 65535u : z16) / 65535.0f) * 1.92f - 0.96f) : 0.0f;
    float xs[3] = { (x0 / fw) * 2.0f - 1.0f, (x1 / fw) * 2.0f - 1.0f, (x2 / fw) * 2.0f - 1.0f };
    float ys[3] = { 1.0f - (y0 / fh) * 2.0f, 1.0f - (y1 / fh) * 2.0f, 1.0f - (y2 / fh) * 2.0f };
    for (int k = 0; k < 3; k++) {
        if (!isfinite(xs[k]) || !isfinite(ys[k])) return;
    }
    for (int k = 0; k < 3; k++) {
        AgGlesVert *v = &dst[(*cnt)++];
        v->x = xs[k]; v->y = ys[k]; v->z = z;
        v->r = c[0]; v->g = c[1]; v->b = c[2]; v->a = c[3];
    }
}

static void push_quad(AgGlesRenderer *ren, int additive,
                      float x0, float y0, float x1, float y1,
                      float x2, float y2, float x3, float y3,
                      const float c[4], float fw, float fh) {
    push_tri(ren, additive, x0, y0, x1, y1, x2, y2, c, fw, fh, 0u);
    push_tri(ren, additive, x0, y0, x2, y2, x3, y3, c, fw, fh, 0u);
}

static void push_disc(AgGlesRenderer *ren, int additive, float cx, float cy, float r,
                      int segs, const float c[4], float fw, float fh) {
    if (segs <= 0 || !isfinite(cx) || !isfinite(cy) || !isfinite(r) || r <= 0.0f) return;
    float step = 6.28318530718f / (float)segs;
    for (int k = 0; k < segs; k++) {
        float a0 = (float)k * step, a1 = (float)(k + 1) * step;
        push_tri(ren, additive, cx, cy,
                 cx + cosf(a0) * r, cy + sinf(a0) * r,
                 cx + cosf(a1) * r, cy + sinf(a1) * r, c, fw, fh, 0u);
    }
}

size_t ag_gles3_struct_size(void) { return sizeof(AgGlesRenderer); }

int ag_gles3_init_cpu(AgGlesRenderer *ren) {
    if (!ren) return -1;
    memset(ren, 0, sizeof(*ren));
    ren->depth_verts = (AgGlesVert *)calloc(AG_GLES3_MAX_VERTS, sizeof(AgGlesVert));
    ren->alpha_verts = (AgGlesVert *)calloc(AG_GLES3_MAX_VERTS, sizeof(AgGlesVert));
    ren->add_verts   = (AgGlesVert *)calloc(AG_GLES3_MAX_VERTS, sizeof(AgGlesVert));
    if (!ren->depth_verts || !ren->alpha_verts || !ren->add_verts) {
        free(ren->depth_verts); free(ren->alpha_verts); free(ren->add_verts);
        memset(ren, 0, sizeof(*ren));
        return -1;
    }
    return 0;
}

void ag_gles3_destroy_cpu(AgGlesRenderer *ren) {
    if (!ren) return;
    free(ren->depth_verts); free(ren->alpha_verts); free(ren->add_verts);
    memset(ren, 0, sizeof(*ren));
}

int ag_gles3_parse_agdl(AgGlesRenderer *ren, const uint8_t *dl, uint32_t len) {
    if (!ren || !dl || len < 40u || len > 524288u) return -1;
    if (rd_u32_le(dl) != 0x4C444741u) return -2; /* "AGDL" */
    uint32_t ver_flags = rd_u32_le(dl + 4);
    if ((ver_flags & 65535u) != 1u || ((ver_flags >> 16) & 65535u) != 0u) return -2;
    uint32_t total = rd_u32_le(dl + 12);
    if (total < 40u || total > len || (total & 3u) != 0u) return -3;
    uint32_t cmd_count = rd_u32_le(dl + 8);
    if (cmd_count > 4096u) cmd_count = 4096u;
    uint32_t raw_w = rd_u32_le(dl + 16), raw_h = rd_u32_le(dl + 20);
    if (raw_w == 0u || raw_w > 8192u) raw_w = 1u;
    if (raw_h == 0u || raw_h > 8192u) raw_h = 1u;
    float fw = (float)raw_w;
    float fh = (float)raw_h;

    ren->depth_count = 0u; ren->alpha_count = 0u; ren->add_count = 0u;
    ren->last_sfx_id = 0u; ren->enabled = 0.0f;
    ren->lx = 0.0f; ren->ly = 0.0f; ren->lr = 0.0f; ren->lg = 0.0f; ren->lb = 0.0f;
    ren->clear_r = 0.03f; ren->clear_g = 0.05f; ren->clear_b = 0.12f;

    float best_r = 0.0f;
    uint32_t off = 40u;
    for (uint32_t i = 0u; i < cmd_count; i++) {
        if (off + 4u > total) break;
        uint32_t hdr = rd_u32_le(dl + off);
        uint32_t op = hdr & 255u;
        uint32_t a = (hdr >> 8) & 255u;
        uint32_t b = (hdr >> 16) & 65535u;
        int additive = (a & 1u) != 0u;

        if (op == 1u) {
            if (off + 8u > total) break;
            float c[4]; unpack_rgba(rd_u32_le(dl + off + 4), c);
            ren->clear_r = c[0]; ren->clear_g = c[1]; ren->clear_b = c[2];
            off += 8u;
        } else if (op == 2u) {
            if (off + 28u > total) break;
            float x = rd_f32_le(dl + off + 4), y = rd_f32_le(dl + off + 8);
            float w = rd_f32_le(dl + off + 12), h = rd_f32_le(dl + off + 16);
            float c[4]; unpack_rgba(rd_u32_le(dl + off + 20), c);
            if (isfinite(x) && isfinite(y) && isfinite(w) && isfinite(h) && w >= 0.0f && h >= 0.0f) {
                push_quad(ren, additive, x, y, x + w, y, x + w, y + h, x, y + h, c, fw, fh);
            }
            off += 28u;
        } else if (op == 3u) {
            if (off + 24u > total) break;
            float cx = rd_f32_le(dl + off + 4), cy = rd_f32_le(dl + off + 8);
            float r = rd_f32_le(dl + off + 12);
            float c[4]; unpack_rgba(rd_u32_le(dl + off + 16), c);
            if (isfinite(cx) && isfinite(cy) && isfinite(r)) {
                if (r < 1.0f) r = 1.0f;
                push_disc(ren, additive, cx, cy, r, 12, c, fw, fh);
            }
            off += 24u;
        } else if (op == 4u) {
            if (off + 28u > total) break;
            float x0 = rd_f32_le(dl + off + 4), y0 = rd_f32_le(dl + off + 8);
            float x1 = rd_f32_le(dl + off + 12), y1 = rd_f32_le(dl + off + 16);
            float lw = rd_f32_le(dl + off + 20);
            float c[4]; unpack_rgba(rd_u32_le(dl + off + 24), c);
            if (isfinite(x0) && isfinite(y0) && isfinite(x1) && isfinite(y1) && isfinite(lw)) {
                if (lw < 1.0f) lw = 1.0f;
                float dx = x1 - x0, dy = y1 - y0, l = hypotf(dx, dy);
                if (isfinite(l) && l >= 0.001f) {
                    float nx = (-dy / l) * (lw * 0.5f), ny = (dx / l) * (lw * 0.5f);
                    push_quad(ren, additive, x0 - nx, y0 - ny, x1 - nx, y1 - ny,
                              x1 + nx, y1 + ny, x0 + nx, y0 + ny, c, fw, fh);
                }
            }
            off += 28u;
        } else if (op == 5u) {
            if (off + 32u > total) break;
            float c[4]; unpack_rgba(rd_u32_le(dl + off + 28), c);
            push_tri(ren, additive,
                     rd_f32_le(dl + off + 4), rd_f32_le(dl + off + 8),
                     rd_f32_le(dl + off + 12), rd_f32_le(dl + off + 16),
                     rd_f32_le(dl + off + 20), rd_f32_le(dl + off + 24), c, fw, fh, b);
            off += 32u;
        } else if (op == 6u) {
            if (b > 128u) break;
            uint32_t rec = 24u + ((b + 3u) & ~3u);
            if (off + rec > total) break;
            off += rec;
        } else if (op == 7u) {
            if (off + 20u > total) break;
            off += 20u;
        } else if (op == 8u) {
            if (off + 28u > total) break;
            float cx = rd_f32_le(dl + off + 4), cy = rd_f32_le(dl + off + 8);
            float ro = rd_f32_le(dl + off + 16);
            float c[4]; unpack_rgba(rd_u32_le(dl + off + 20), c);
            if (isfinite(cx) && isfinite(cy) && isfinite(ro)) {
                if (ro < 2.0f) ro = 2.0f;
                float lx = (cx / fw) * 2.0f - 1.0f;
                float ly = 1.0f - (cy / fh) * 2.0f;
                if (ro > best_r && isfinite(lx) && isfinite(ly)) {
                    best_r = ro;
                    ren->lx = lx; ren->ly = ly;
                    ren->lr = c[0]; ren->lg = c[1]; ren->lb = c[2]; ren->enabled = 1.0f;
                }
                float halo[4] = { c[0], c[1], c[2], c[3] * 0.30f };
                push_disc(ren, 1, cx, cy, ro, 14, halo, fw, fh);
            }
            off += 28u;
        } else if (op == 9u) { if (off + 36u > total) break; off += 36u; }
        else if (op == 10u) {
            if (off + 20u > total) break;
            if (a > 0u) ren->last_sfx_id = a;
            off += 20u;
        } else if (op == 11u) { if (off + 12u > total) break; off += 12u; }
        else if (op == 12u) { if (off + 20u > total) break; off += 20u; }
        else break;
    }
    return (int)(ren->depth_count + ren->alpha_count + ren->add_count);
}

#ifdef __ANDROID__
static const char *kVsSrc =
    "#version 300 es\n"
    "layout(location=0) in vec3 aPos;\n"
    "layout(location=1) in vec4 aCol;\n"
    "out vec2 vNdc; out vec4 vCol;\n"
    "void main(){ gl_Position=vec4(aPos,1.0); vNdc=aPos.xy; vCol=aCol; }\n";

static const char *kFsSrc =
    "#version 300 es\n"
    "precision mediump float;\n"
    "in vec2 vNdc; in vec4 vCol;\n"
    "uniform vec2 uLightPos; uniform vec3 uLightCol; uniform float uLightEn;\n"
    "out vec4 oCol;\n"
    "void main(){\n"
    "  vec3 c=vCol.rgb;\n"
    "  if(uLightEn>0.5){ vec2 d=vNdc-uLightPos; float att=1.0/(1.0+3.2*dot(d,d)); c=min(vec3(1.0),c+uLightCol*(0.42*att)); }\n"
    "  oCol=vec4(c,vCol.a);\n"
    "}\n";

static GLuint compile_sh(GLenum type, const char *src) {
    GLuint s = glCreateShader(type);
    if (!s) return 0;
    glShaderSource(s, 1, &src, NULL);
    glCompileShader(s);
    GLint ok = 0;
    glGetShaderiv(s, GL_COMPILE_STATUS, &ok);
    if (!ok) { glDeleteShader(s); return 0; }
    return s;
}

int ag_gles3_init_gl(AgGlesRenderer *ren) {
    if (!ren) return -1;
    GLuint vs = compile_sh(GL_VERTEX_SHADER, kVsSrc);
    GLuint fs = compile_sh(GL_FRAGMENT_SHADER, kFsSrc);
    if (!vs || !fs) {
        if (vs) glDeleteShader(vs);
        if (fs) glDeleteShader(fs);
        return -1;
    }
    GLuint prog = glCreateProgram();
    if (!prog) { glDeleteShader(vs); glDeleteShader(fs); return -1; }
    glAttachShader(prog, vs); glAttachShader(prog, fs);
    glLinkProgram(prog);
    glDeleteShader(vs); glDeleteShader(fs);
    GLint linked = 0;
    glGetProgramiv(prog, GL_LINK_STATUS, &linked);
    if (!linked) { glDeleteProgram(prog); return -1; }
    ren->prog = prog;
    ren->u_light_pos = glGetUniformLocation(ren->prog, "uLightPos");
    ren->u_light_col = glGetUniformLocation(ren->prog, "uLightCol");
    ren->u_light_en  = glGetUniformLocation(ren->prog, "uLightEn");
    glGenVertexArrays(1, &ren->vao);
    glGenBuffers(1, &ren->vbo);
    glBindVertexArray(ren->vao);
    glBindBuffer(GL_ARRAY_BUFFER, ren->vbo);
    glBufferData(GL_ARRAY_BUFFER, (GLsizeiptr)(AG_GLES3_MAX_VERTS * sizeof(AgGlesVert)), NULL, GL_STREAM_DRAW);
    glEnableVertexAttribArray(0);
    glVertexAttribPointer(0, 3, GL_FLOAT, GL_FALSE, (GLsizei)sizeof(AgGlesVert), (const void *)0);
    glEnableVertexAttribArray(1);
    glVertexAttribPointer(1, 4, GL_FLOAT, GL_FALSE, (GLsizei)sizeof(AgGlesVert), (const void *)(3 * sizeof(float)));
    glBindVertexArray(0);
    return 0;
}

void ag_gles3_destroy_gl(AgGlesRenderer *ren) {
    if (!ren) return;
    if (ren->vbo) { glDeleteBuffers(1, &ren->vbo); ren->vbo = 0; }
    if (ren->vao) { glDeleteVertexArrays(1, &ren->vao); ren->vao = 0; }
    if (ren->prog) { glDeleteProgram(ren->prog); ren->prog = 0; }
}

void ag_gles3_draw_gl(AgGlesRenderer *ren, int vw, int vh) {
    if (!ren || !ren->prog || vw <= 0 || vh <= 0) return;
    glViewport(0, 0, vw, vh);
    glClearColor(ren->clear_r, ren->clear_g, ren->clear_b, 1.0f);
    glClearDepthf(1.0f);
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
    glUseProgram(ren->prog);
    glBindVertexArray(ren->vao);
    glBindBuffer(GL_ARRAY_BUFFER, ren->vbo);

    /* Pass 1: Opaque 3D triangles with hardware Z-buffer + dynamic point light */
    if (ren->depth_count > 0u) {
        glEnable(GL_DEPTH_TEST); glDepthMask(GL_TRUE); glDepthFunc(GL_LEQUAL); glDisable(GL_BLEND);
        glUniform2f(ren->u_light_pos, ren->lx, ren->ly);
        glUniform3f(ren->u_light_col, ren->lr, ren->lg, ren->lb);
        glUniform1f(ren->u_light_en, ren->enabled);
        glBufferSubData(GL_ARRAY_BUFFER, 0, (GLsizeiptr)(ren->depth_count * sizeof(AgGlesVert)), ren->depth_verts);
        glDrawArrays(GL_TRIANGLES, 0, (GLsizei)ren->depth_count);
        glDisable(GL_DEPTH_TEST);
    }
    /* Pass 2: Translucent & 2D overlays on top of Z-buffered geometry */
    if (ren->alpha_count > 0u) {
        glDisable(GL_DEPTH_TEST); glEnable(GL_BLEND); glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
        glUniform1f(ren->u_light_en, 0.0f);
        glBufferSubData(GL_ARRAY_BUFFER, 0, (GLsizeiptr)(ren->alpha_count * sizeof(AgGlesVert)), ren->alpha_verts);
        glDrawArrays(GL_TRIANGLES, 0, (GLsizei)ren->alpha_count);
    }
    /* Pass 3: Additive HDR glow */
    if (ren->add_count > 0u) {
        glDisable(GL_DEPTH_TEST); glEnable(GL_BLEND); glBlendFunc(GL_SRC_ALPHA, GL_ONE);
        glUniform1f(ren->u_light_en, 0.0f);
        glBufferSubData(GL_ARRAY_BUFFER, 0, (GLsizeiptr)(ren->add_count * sizeof(AgGlesVert)), ren->add_verts);
        glDrawArrays(GL_TRIANGLES, 0, (GLsizei)ren->add_count);
    }
    glBindVertexArray(0);
}
#endif
