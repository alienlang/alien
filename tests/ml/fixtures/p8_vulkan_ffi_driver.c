/* Loads the real runtime library and tests Vulkan's host-owned tensor contract. */
#include "ext/ml/rt_ffi_api.h"
#include <dlfcn.h>
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

#define CHECK(p) do { if (!(p)) { fprintf(stderr, "FAIL line %d: %s\n", __LINE__, #p); exit(1); } } while (0)
#define LOAD(fn) \
    __typeof__(&alien_ml_ffi_##fn) fn; \
    do { \
        void *sym = dlsym(lib, "alien_ml_ffi_" #fn); \
        CHECK(sym); \
        _Static_assert(sizeof(fn) == sizeof(sym), "POSIX dlsym ABI"); \
        memcpy(&fn, &sym, sizeof(fn)); \
    } while (0)

int main(int argc, char **argv) {
    CHECK(argc == 3);
    void *lib = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
    if (!lib) fprintf(stderr, "%s\n", dlerror());
    CHECK(lib);
    LOAD(create);
    LOAD(last_error);
    LOAD(destroy);
    LOAD(rpc);
    if (strcmp(argv[2], "auto-without-vulkan") == 0) {
        RtFfiState *auto_st = create("auto", 1);
        char info[16384];
        uint64_t len = 0;
        CHECK(auto_st && rpc(auto_st, "V1 1 INFO", 9, info, sizeof(info)-1, &len) == RT_FFI_OK);
        info[len] = 0;
        CHECK(strstr(info, "backend=cpu ") || strstr(info, "backend=cuda "));
        CHECK(destroy(auto_st) == RT_FFI_OK);
        CHECK(dlclose(lib) == 0);
        puts("P8_FFI_AUTO_PASSED");
        return 0;
    }
    RtFfiState *st = create("vulkan", 1);
    if (!st) {
        CHECK(strstr(last_error(), "ERR_NO_VULKAN UNAVAILABLE:"));
        fprintf(stderr, "%s\n", last_error());
        CHECK(dlclose(lib) == 0);
        puts("P8_FFI_UNAVAILABLE");
        return 0;
    }
    CHECK(strcmp(argv[2], "allow-live") == 0);
    LOAD(upload_f32);
    LOAD(download_f32);
    LOAD(free);
    LOAD(dlpack_export);
    LOAD(dlpack_stats);
    pid_t pid = fork();
    CHECK(pid >= 0);
    if (pid == 0) {
        /* A child must exec rather than touching driver state copied at fork. */
        _exit(create("vulkan", 1) == NULL && strstr(last_error(), "inherited across fork") ? 0 : 1);
    }
    int child_status = 0;
    CHECK(waitpid(pid, &child_status, 0) == pid && WIFEXITED(child_status) && WEXITSTATUS(child_status) == 0);

    uint64_t x = 0, y = 0, n = 0;
    CHECK(upload_f32(st, (float[]){1, 2, 3}, 3, &x) == RT_FFI_OK);
    CHECK(upload_f32(st, (float[]){9, 9, 9}, 3, &y) == RT_FFI_OK);
    RtDLManagedTensor *pin = NULL;
    CHECK(dlpack_export(st, x, 1, NULL, &pin) == RT_FFI_OK);
    CHECK(pin->dl_tensor.device.device_type == RT_FFI_DEVICE_CPU);
    /* Mutate the CPU DLPack view after upload. GPU staging must see the change. */
    ((float *)pin->dl_tensor.data)[0] = -2.0f;
    char req[256], reply[16384];
    snprintf(req, sizeof(req), "V1 1 MTL_ADD %" PRIu64 " %" PRIu64 " %" PRIu64 " 2", x, x, y);
    CHECK(rpc(st, req, strlen(req), reply, sizeof(reply)-1, &n) == RT_FFI_OK);
    CHECK(n >= 3 && strncmp(reply, "OK ", 3) == 0);
    float out[3];
    int64_t numel = 0;
    CHECK(download_f32(st, y, out, 3, &numel) == RT_FFI_OK);
    CHECK(numel == 3 && out[0] == -4.0f && out[1] == 4.0f && out[2] == 9.0f);
    CHECK(free(st, y) == RT_FFI_OK && free(st, x) == RT_FFI_OK);
    CHECK(rpc(st, "V1 2 INFO", 9, reply, sizeof(reply)-1, &n) == RT_FFI_OK);
    reply[n] = 0;
    CHECK(strstr(reply, "backend=vulkan ") && strstr(reply, " active_handles=0 ") &&
          strstr(reply, " vulkan_active_handles=0 ") && strstr(reply, " vulkan_dispatches=1 "));
    CHECK(destroy(st) == RT_FFI_OK);
    CHECK(((const float *)pin->dl_tensor.data)[0] == -2.0f);
    pin->deleter(pin);
    int64_t exports, buffers, bytes;
    CHECK(dlpack_stats(&exports, &buffers, &bytes) == RT_FFI_OK);
    CHECK(exports == 0 && buffers == 0 && bytes == 0);
    CHECK(dlclose(lib) == 0);
    puts("P8_FFI_LIVE_PASSED");
    return 0;
}
