/* ext/audio_rt/linux/adsp_rt_interpose.h -- RT-safety callback scope hooks for the Linux LD_PRELOAD
 * interposer (docs/ALIEN-AUDIO-DSP-DESIGN.md section 6.7).
 *
 * When libadsp_rt_interpose.so is preloaded via LD_PRELOAD, any call to an intercepted allocation,
 * lock, sleep, or I/O function while the calling thread's callback depth is > 0 logs an
 * async-signal-safe diagnostic to stderr and calls abort().
 */
#ifndef ADSP_RT_INTERPOSE_H
#define ADSP_RT_INTERPOSE_H

#ifdef __cplusplus
extern "C" {
#endif

void adsp_rt_enter_callback(void);
void adsp_rt_leave_callback(void);
int adsp_rt_in_callback(void);

#ifdef __cplusplus
}
#endif

#endif /* ADSP_RT_INTERPOSE_H */
