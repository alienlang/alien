/*
 * bench/mobile/am_napi_minimal.h -- Minimal self-contained N-API v8 C ABI
 * declarations needed by the Alien-Mobile JS+C11 boundary proxy addon.
 *
 * Declares the small subset of standard Node-API symbols we require, so the
 * addon compiles with `clang -shared -fPIC -O2 -Iext/mobile/core` against the
 * live Node process (libnode.so) at runtime without any npm / node-gyp
 * download. Verified against Node v24 (N-API version 10) on Linux x86-64.
 *
 * Status types follow upstream node_api.h exactly. Values and sizes are taken
 * from the Node 24 headers (node_api_types.h, js_native_api_types.h). We only
 * declare what the addon actually uses.
 */
#ifndef ALIEN_MOBILE_NAPI_MINIMAL_H
#define ALIEN_MOBILE_NAPI_MINIMAL_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct napi_env__      *napi_env;
typedef struct napi_value__    *napi_value;
typedef struct napi_ref__      *napi_ref;
typedef struct napi_handle_scope__ *napi_handle_scope;
typedef struct napi_escapable_handle_scope__ *napi_escapable_handle_scope;
typedef struct napi_callback_info__ *napi_callback_info;
typedef struct napi_deferred__ *napi_deferred;

typedef enum {
    napi_ok = 0,
    napi_invalid_arg,
    napi_object_expected,
    napi_string_expected,
    napi_name_expected,
    napi_function_expected,
    napi_number_expected,
    napi_boolean_expected,
    napi_array_expected,
    napi_generic_failure,
    napi_pending_exception,
    napi_cancelled,
    napi_escape_called_twice,
    napi_handle_scope_mismatch,
    napi_callback_scope_mismatch,
    napi_queue_full,
    napi_closing,
    napi_bigint_expected,
    napi_date_expected,
    napi_arraybuffer_expected,
    napi_detachable_arraybuffer_expected,
    napi_would_deadlock,
    napi_no_external_buffers_allowed,
    napi_cannot_run_js
} napi_status;

typedef enum {
    napi_undefined = 0,
    napi_null,
    napi_boolean,
    napi_number,
    napi_string,
    napi_symbol,
    napi_object,
    napi_function,
    napi_external,
    napi_bigint
} napi_valuetype;

typedef napi_value (*napi_callback)(napi_env env, napi_callback_info info);
typedef void (*napi_finalize)(napi_env env, void *finalize_data, void *finalize_hint);

typedef struct {
    const char    *utf8name;
    napi_value     name;
    napi_callback  method;
    napi_callback  getter;
    napi_callback  setter;
    napi_value     value;
    uint32_t       attributes;
    void          *data;
} napi_property_descriptor;

#define NAPI_AUTO_LENGTH ((size_t)-1)

typedef struct {
    int32_t nm_version;
    uint32_t nm_flags;
    const char *nm_filename;
    napi_value (*nm_register_func)(napi_env env, napi_value exports);
    const char *nm_modname;
    void *nm_priv;
    void *reserved[4];
} napi_module;

/* -------------------------------------------------------------------- */
/* Minimal runtime-resolved subset of N-API we actually call.           */
/* -------------------------------------------------------------------- */

napi_status napi_get_cb_info(napi_env env, napi_callback_info cbinfo,
                             size_t *argc, napi_value *argv,
                             napi_value *this_arg, void **data);
napi_status napi_typeof(napi_env env, napi_value value, napi_valuetype *result);
napi_status napi_get_value_uint32(napi_env env, napi_value value, uint32_t *result);
napi_status napi_get_value_int64(napi_env env, napi_value value, int64_t *result);
napi_status napi_get_value_bool(napi_env env, napi_value value, bool *result);
napi_status napi_get_value_double(napi_env env, napi_value value, double *result);
napi_status napi_get_value_string_utf8(napi_env env, napi_value value,
                                       char *buf, size_t bufsize, size_t *result);
napi_status napi_create_int32(napi_env env, int32_t value, napi_value *result);
napi_status napi_create_uint32(napi_env env, uint32_t value, napi_value *result);
napi_status napi_call_function(napi_env env, napi_value recv, napi_value func,
                               size_t argc, const napi_value *argv,
                               napi_value *result);
napi_status napi_create_int64(napi_env env, int64_t value, napi_value *result);
napi_status napi_create_double(napi_env env, double value, napi_value *result);
napi_status napi_create_string_utf8(napi_env env, const char *str, size_t length,
                                    napi_value *result);
napi_status napi_get_boolean(napi_env env, bool value, napi_value *result);
napi_status napi_get_undefined(napi_env env, napi_value *result);
napi_status napi_get_null(napi_env env, napi_value *result);
napi_status napi_create_object(napi_env env, napi_value *result);
napi_status napi_create_array(napi_env env, napi_value *result);
napi_status napi_create_array_with_length(napi_env env, size_t length, napi_value *result);
napi_status napi_get_array_length(napi_env env, napi_value value, uint32_t *result);
napi_status napi_set_named_property(napi_env env, napi_value object,
                                    const char *utf8name, napi_value value);
napi_status napi_get_named_property(napi_env env, napi_value object,
                                    const char *utf8name, napi_value *result);
napi_status napi_set_element(napi_env env, napi_value object, uint32_t index,
                             napi_value value);
napi_status napi_get_element(napi_env env, napi_value object, uint32_t index,
                             napi_value *result);
napi_status napi_create_function(napi_env env, const char *utf8name, size_t length,
                                 napi_callback cb, void *data, napi_value *result);
napi_status napi_define_properties(napi_env env, napi_value object,
                                   size_t property_count,
                                   const napi_property_descriptor *properties);
napi_status napi_throw_error(napi_env env, const char *code, const char *msg);
napi_status napi_create_buffer_copy(napi_env env, size_t length, const void *data,
                                    void **result_data, napi_value *result);
napi_status napi_get_buffer_info(napi_env env, napi_value value, void **data,
                                 size_t *length);
napi_status napi_is_buffer(napi_env env, napi_value value, bool *result);
napi_status napi_create_external(napi_env env, void *data, napi_finalize finalize_cb,
                                 void *finalize_hint, napi_value *result);
napi_status napi_get_value_external(napi_env env, napi_value value, void **result);

/* BigInt accessors (Node >= 10.4). Required for uint64_t handles like
 * pending_token that can exceed 2^53 - 1. */
napi_status napi_create_bigint_uint64(napi_env env, uint64_t value,
                                      napi_value *result);
napi_status napi_get_value_bigint_uint64(napi_env env, napi_value value,
                                         uint64_t *result, bool *lossless);

void napi_module_register(napi_module *mod);

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_MOBILE_NAPI_MINIMAL_H */
