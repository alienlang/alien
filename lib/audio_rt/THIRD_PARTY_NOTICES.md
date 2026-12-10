# Third-Party Notices (`lib/audio_rt/`)

This directory contains pure Alien ADSP IR ports of selected WebRTC voice-processing routines, ported from the pinned upstream `webrtc-audio-processing` 1.3 release (`webrtc-audio-processing-1.3.tar.gz`, SHA-256 `95552fc17faa0202133707bbb3727e8c2cf64d4266fe31bfdb2298d769c1db75`).

## Ported Modules and Upstream Paths

- `lib/audio_rt/nodes_vad_resamp.aln`:
  - `webrtc/common_audio/vad/vad_sp.c` (`WebRtcVad_Downsampling`)
  - `webrtc/common_audio/signal_processing/resample_48khz.c` (`WebRtcSpl_Resample48khzTo8khz`)
  - `webrtc/common_audio/signal_processing/resample_by_2_internal.c` (`WebRtcSpl_DownBy2ShortToInt`, `WebRtcSpl_LPBy2IntToInt`, `WebRtcSpl_DownBy2IntToShort`)
  - `webrtc/common_audio/signal_processing/resample_fractional.c` (`WebRtcSpl_Resample48khzTo32khz`)
- `lib/audio_rt/nodes_vad.aln`:
  - `webrtc/common_audio/vad/vad_core.c`, `vad_core.h`, `vad_filterbank.c`, `vad_gmm.c`, `vad_sp.c`, `webrtc_vad.c`
  - `webrtc/common_audio/signal_processing/energy.c`, `get_scaling_square.c`, `division_operations.c`, `include/spl_inl.h`
- `lib/audio_rt/nodes_ns_bands.aln`:
  - `webrtc/modules/audio_processing/splitting_filter.cc`
  - `webrtc/modules/audio_processing/three_band_filter_bank.h`, `three_band_filter_bank.cc`
  - `webrtc/common_audio/signal_processing/splitting_filter.c`
- `lib/audio_rt/nodes_ns_model.aln` and `lib/audio_rt/nodes_ns.aln`:
  - `webrtc/modules/audio_processing/ns/fast_math.cc`, `histograms.h`, `histograms.cc`, `noise_estimator.cc`, `noise_suppressor.h`, `noise_suppressor.cc`, `ns_common.h`, `prior_signal_model.h`, `prior_signal_model.cc`, `prior_signal_model_estimator.cc`, `quantile_noise_estimator.h`, `quantile_noise_estimator.cc`, `signal_model.cc`, `signal_model_estimator.h`, `signal_model_estimator.cc`, `speech_probability_estimator.h`, `speech_probability_estimator.cc`, `suppression_params.cc`, `wiener_filter.cc`
- `lib/audio_rt/nodes_agc.aln`:
  - `webrtc/modules/audio_processing/agc2/adaptive_agc.cc`, `adaptive_digital_gain_applier.cc`, `adaptive_mode_level_estimator.cc`, `agc2_common.h`, `biquad_filter.cc`, `down_sampler.cc`, `fixed_digital_level_estimator.cc`, `gain_applier.cc`, `interpolated_gain_curve.h`, `interpolated_gain_curve.cc`, `limiter.cc`, `noise_level_estimator.cc`, `noise_spectrum_estimator.cc`, `saturation_protector.cc`, `signal_classifier.cc`

## Upstream License (BSD-3-Clause)

```text
Copyright (c) 2011, The WebRTC project authors. All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are
met:

  * Redistributions of source code must retain the above copyright
    notice, this list of conditions and the following disclaimer.

  * Redistributions in binary form must reproduce the above copyright
    notice, this list of conditions and the following disclaimer in
    the documentation and/or other materials provided with the
    distribution.

  * Neither the name of Google nor the names of its contributors may
    be used to endorse or promote products derived from this software
    without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
"AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

## WebRTC Additional IP Rights Grant (Patents)

```text
Additional IP Rights Grant (Patents)

"This implementation" means the copyrightable works distributed by
Google as part of the WebRTC code package.

Google hereby grants to you a perpetual, worldwide, non-exclusive,
no-charge, irrevocable (except as stated in this section) patent
license to make, have made, use, offer to sell, sell, import,
transfer, and otherwise run, modify and propagate the contents of this
implementation of the WebRTC code package, where such license applies
only to those patent claims, both currently owned by Google and
acquired in the future, licensable by Google that are necessarily
infringed by this implementation of the WebRTC code package. This
grant does not include claims that would be infringed only as a
consequence of further modification of this implementation. If you or
your agent or exclusive licensee institute or order or agree to the
institution of patent litigation against any entity (including a
cross-claim or counterclaim in a lawsuit) alleging that this
implementation of the WebRTC code package or any code incorporated
within this implementation of the WebRTC code package constitutes
direct or contributory patent infringement, or inducement of patent
infringement, then any patent rights granted to you under this License
for this implementation of the WebRTC code package shall terminate as
of the date such litigation is filed.
```
