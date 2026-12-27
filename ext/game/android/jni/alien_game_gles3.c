/* ext/game/android/jni/alien_game_gles3.c -- Thin C11 OpenGL ES 3.0 boundary shim.
 * Pure CPU AGDL v1 validation, NDC/Z-buffer math, and vertex tessellation live in
 * freestanding Typed Alien-S (ext/game/native/ag_agdl_s.aln).
 */
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#ifdef __ANDROID__
#include <GLES3/gl3.h>
#endif

#if defined(__BYTE_ORDER__) && (__BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__)
#error "alien_game_gles3.c requires a little-endian host matching AGDL v1 and Typed Alien-S GlesSt"
#endif

#ifndef AG_GLES3_MAX_VERTS
#define AG_GLES3_MAX_VERTS 49152u
#endif
#if AG_GLES3_MAX_VERTS != 49152u
#error "AG_GLES3_MAX_VERTS must equal 49152u to match ext/game/native/ag_agdl_s.aln"
#endif

typedef struct { float x, y, z, r, g, b, a; } AgGlesVert;

typedef struct AgGlesRenderer {
    float lx, ly, lr, lg, lb, enabled;
    float clear_r, clear_g, clear_b;
    uint32_t depth_count, alpha_count, add_count, last_sfx_id;
    AgGlesVert *verts; /* contiguous [depth | alpha | add], each AG_GLES3_MAX_VERTS */
#ifdef __ANDROID__
    GLuint prog, vao, vbo;
    GLint u_light_pos, u_light_col, u_light_en;
#endif
} AgGlesRenderer;

_Static_assert(sizeof(float) == 4, "IEEE-754 binary32 float required");
_Static_assert(sizeof(int16_t) == 2, "16-bit PCM int16_t required");
_Static_assert(sizeof(AgGlesVert) == 28, "AgGlesVert must be packed 28 bytes");
_Static_assert(offsetof(AgGlesRenderer, lx) == 0, "GlesSt lx offset mismatch");
_Static_assert(offsetof(AgGlesRenderer, enabled) == 20, "GlesSt enabled offset mismatch");
_Static_assert(offsetof(AgGlesRenderer, clear_r) == 24, "GlesSt clear_r offset mismatch");
_Static_assert(offsetof(AgGlesRenderer, depth_count) == 36, "GlesSt depth_count offset mismatch");
_Static_assert(offsetof(AgGlesRenderer, last_sfx_id) == 48, "GlesSt last_sfx_id offset mismatch");
_Static_assert(offsetof(AgGlesRenderer, last_sfx_id) + sizeof(uint32_t) == 52, "GlesSt prefix must be 52 bytes");
_Static_assert(sizeof(void *) != 8 || offsetof(AgGlesRenderer, verts) == 56, "verts pointer must sit at offset 56 on LP64");

__attribute__((visibility("hidden")))
extern int64_t ag_agdl_parse_gles3(const uint8_t *dl, int64_t dl_len,
                                   uint8_t *st, int64_t st_len,
                                   uint8_t *verts, int64_t verts_len);

#define AG_HIDDEN __attribute__((visibility("hidden")))

AG_HIDDEN size_t ag_gles3_struct_size(void) { return sizeof(AgGlesRenderer); }

AG_HIDDEN int ag_gles3_init_cpu(AgGlesRenderer *ren) {
    if (!ren) return -1;
    memset(ren, 0, sizeof(*ren));
    ren->verts = (AgGlesVert *)calloc((size_t)(3u * AG_GLES3_MAX_VERTS), sizeof(AgGlesVert));
    return ren->verts ? 0 : -1;
}

AG_HIDDEN void ag_gles3_destroy_cpu(AgGlesRenderer *ren) {
    if (!ren) return;
    free(ren->verts);
    memset(ren, 0, sizeof(*ren));
}

AG_HIDDEN int ag_gles3_parse_agdl(AgGlesRenderer *ren, const uint8_t *dl, uint32_t len) {
    if (!ren || !dl || !ren->verts) return -1;
    _Alignas(8) uint8_t st[160];
    int64_t rc = ag_agdl_parse_gles3(dl, (int64_t)len, st, (int64_t)sizeof(st),
                                     (uint8_t *)ren->verts,
                                     (int64_t)(3u * AG_GLES3_MAX_VERTS * sizeof(AgGlesVert)));
    if (rc >= 0) memcpy(ren, st, 52u);
    return (int)rc;
}

#ifdef __ANDROID__
static const char *kVsSrc =
    "#version 300 es\n"
    "layout(location=0) in vec3 aPos; layout(location=1) in vec4 aCol;\n"
    "out vec2 vNdc; out vec4 vCol;\n"
    "void main(){ gl_Position=vec4(aPos,1.0); vNdc=aPos.xy; vCol=aCol; }\n";

static const char *kFsSrc =
    "#version 300 es\n"
    "precision mediump float;\n"
    "in vec2 vNdc; in vec4 vCol;\n"
    "uniform vec2 uLightPos; uniform vec3 uLightCol; uniform float uLightEn;\n"
    "out vec4 oCol;\n"
    "void main(){ vec3 c=vCol.rgb; if(uLightEn>0.5){ vec2 d=vNdc-uLightPos;"
    " c=min(vec3(1.0),c+uLightCol*(0.42/(1.0+3.2*dot(d,d)))); } oCol=vec4(c,vCol.a); }\n";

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

AG_HIDDEN int ag_gles3_init_gl(AgGlesRenderer *ren) {
    if (!ren) return -1;
    GLuint vs = compile_sh(GL_VERTEX_SHADER, kVsSrc), fs = compile_sh(GL_FRAGMENT_SHADER, kFsSrc);
    if (!vs || !fs) { if (vs) glDeleteShader(vs); if (fs) glDeleteShader(fs); return -1; }
    GLuint prog = glCreateProgram();
    if (!prog) { glDeleteShader(vs); glDeleteShader(fs); return -1; }
    glAttachShader(prog, vs); glAttachShader(prog, fs); glLinkProgram(prog);
    glDeleteShader(vs); glDeleteShader(fs);
    GLint linked = 0;
    glGetProgramiv(prog, GL_LINK_STATUS, &linked);
    if (!linked) { glDeleteProgram(prog); return -1; }
    ren->prog = prog;
    ren->u_light_pos = glGetUniformLocation(prog, "uLightPos");
    ren->u_light_col = glGetUniformLocation(prog, "uLightCol");
    ren->u_light_en  = glGetUniformLocation(prog, "uLightEn");
    glGenVertexArrays(1, &ren->vao); glGenBuffers(1, &ren->vbo);
    glBindVertexArray(ren->vao); glBindBuffer(GL_ARRAY_BUFFER, ren->vbo);
    glBufferData(GL_ARRAY_BUFFER, (GLsizeiptr)(AG_GLES3_MAX_VERTS * sizeof(AgGlesVert)), NULL, GL_STREAM_DRAW);
    glEnableVertexAttribArray(0);
    glVertexAttribPointer(0, 3, GL_FLOAT, GL_FALSE, (GLsizei)sizeof(AgGlesVert), (const void *)0);
    glEnableVertexAttribArray(1);
    glVertexAttribPointer(1, 4, GL_FLOAT, GL_FALSE, (GLsizei)sizeof(AgGlesVert), (const void *)(3 * sizeof(float)));
    glBindVertexArray(0);
    return 0;
}

AG_HIDDEN void ag_gles3_destroy_gl(AgGlesRenderer *ren) {
    if (!ren) return;
    if (ren->vbo) { glDeleteBuffers(1, &ren->vbo); ren->vbo = 0; }
    if (ren->vao) { glDeleteVertexArrays(1, &ren->vao); ren->vao = 0; }
    if (ren->prog) { glDeleteProgram(ren->prog); ren->prog = 0; }
}

typedef struct { uint32_t offset, count; } AgGlesBatch;
_Static_assert(sizeof(AgGlesBatch) == 8, "AgGlesBatch must match the Typed Alien-S upload plan");
AG_HIDDEN extern int64_t ag_agdl_batch_plan(const uint8_t *st, int64_t st_len, uint8_t *plan, int64_t plan_len);

AG_HIDDEN void ag_gles3_draw_gl(AgGlesRenderer *ren, int vw, int vh) {
    if (!ren || !ren->prog || !ren->verts || vw <= 0 || vh <= 0) return;
    AgGlesBatch batches[3];
    int64_t passes = ag_agdl_batch_plan((const uint8_t *)ren, 52, (uint8_t *)batches, sizeof(batches));
    if (passes > 3) passes = 3;
    glViewport(0, 0, vw, vh);
    glClearColor(ren->clear_r, ren->clear_g, ren->clear_b, 1.0f);
    glClearDepthf(1.0f);
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
    glUseProgram(ren->prog); glBindVertexArray(ren->vao); glBindBuffer(GL_ARRAY_BUFFER, ren->vbo);
    for (int pass = 0; pass < passes; ++pass) {
        AgGlesBatch batch = batches[pass];
        if (batch.count == 0) continue;
        if (pass == 0) {
            glEnable(GL_DEPTH_TEST);
            glDepthMask(GL_TRUE);
            glDepthFunc(GL_LEQUAL);
            glDisable(GL_BLEND);
            glUniform2f(ren->u_light_pos, ren->lx, ren->ly);
            glUniform3f(ren->u_light_col, ren->lr, ren->lg, ren->lb);
        } else {
            glDisable(GL_DEPTH_TEST);
            glEnable(GL_BLEND);
            glBlendFunc(GL_SRC_ALPHA, pass == 1 ? GL_ONE_MINUS_SRC_ALPHA : GL_ONE);
        }
        glUniform1f(ren->u_light_en, pass == 0 ? ren->enabled : 0.0f);
        glBufferSubData(GL_ARRAY_BUFFER, 0, (GLsizeiptr)(batch.count * sizeof(AgGlesVert)),
                        (const uint8_t *)ren->verts + batch.offset);
        glDrawArrays(GL_TRIANGLES, 0, (GLsizei)batch.count);
        if (pass == 0) glDisable(GL_DEPTH_TEST);
    }
    glBindVertexArray(0);
}
#endif
