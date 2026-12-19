/* Controllable GPU-free mock CUDA/cuBLASLt hooks for AlienVLM host whitebox verification. */
#ifndef ALIEN_VLM_CUDA_MOCKS_H
#define ALIEN_VLM_CUDA_MOCKS_H

#include <stddef.h>
#include <stdint.h>
#include "cuda.h"

#ifdef __cplusplus
extern "C" {
#endif

extern CUcontext g_vlm_mock_ctx;
extern int g_vlm_mock_fail_h2d;
extern int g_vlm_mock_fail_dev_props;
extern int g_vlm_mock_eintr_left;

/* Synthetic VMM range simulation for vlm_validate_span granule-wrap and access tests. */
extern int g_vlm_mock_vmm_active;
extern CUdeviceptr g_vlm_mock_vmm_base;
extern size_t g_vlm_mock_vmm_size;
extern size_t g_vlm_mock_vmm_gran;
extern unsigned long long g_vlm_mock_vmm_access_start;
extern unsigned long long g_vlm_mock_vmm_access_next;
extern int g_vlm_mock_vmm_access_calls;

void vlm_mock_reset(void);

#ifdef __cplusplus
}
#endif
#endif
