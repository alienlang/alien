# Third-Party Notices (`lib/audio_rt/`)

This directory contains pure Alien ADSP IR ports of selected WebRTC voice-processing routines, ported from the pinned upstream `webrtc-audio-processing` 1.3 release (`webrtc-audio-processing-1.3.tar.gz`, SHA-256 `95552fc17faa0202133707bbb3727e8c2cf64d4266fe31bfdb2298d769c1db75`).

## Ported Modules and Upstream Paths

- `lib/audio_rt/nodes_mods/nodes_vad_resamp.aln`:
  - `webrtc/common_audio/vad/vad_sp.c` (`WebRtcVad_Downsampling`)
  - `webrtc/common_audio/signal_processing/resample_48khz.c` (`WebRtcSpl_Resample48khzTo8khz`)
  - `webrtc/common_audio/signal_processing/resample_by_2_internal.c` (`WebRtcSpl_DownBy2ShortToInt`, `WebRtcSpl_LPBy2IntToInt`, `WebRtcSpl_DownBy2IntToShort`)
  - `webrtc/common_audio/signal_processing/resample_fractional.c` (`WebRtcSpl_Resample48khzTo32khz`)
- `lib/audio_rt/nodes_mods/nodes_vad.aln`:
  - `webrtc/common_audio/vad/vad_core.c`, `vad_core.h`, `vad_filterbank.c`, `vad_gmm.c`, `vad_sp.c`, `webrtc_vad.c`
  - `webrtc/common_audio/signal_processing/energy.c`, `get_scaling_square.c`, `division_operations.c`, `include/spl_inl.h`
- `lib/audio_rt/nodes_mods/nodes_ns_bands.aln`:
  - `webrtc/modules/audio_processing/splitting_filter.cc`
  - `webrtc/modules/audio_processing/three_band_filter_bank.h`, `three_band_filter_bank.cc`
  - `webrtc/common_audio/signal_processing/splitting_filter.c`
- `lib/audio_rt/nodes_mods/nodes_ns_model.aln` and `lib/audio_rt/nodes_mods/nodes_ns.aln`:
  - `webrtc/modules/audio_processing/ns/fast_math.cc`, `histograms.h`, `histograms.cc`, `noise_estimator.cc`, `noise_suppressor.h`, `noise_suppressor.cc`, `ns_common.h`, `prior_signal_model.h`, `prior_signal_model.cc`, `prior_signal_model_estimator.cc`, `quantile_noise_estimator.h`, `quantile_noise_estimator.cc`, `signal_model.cc`, `signal_model_estimator.h`, `signal_model_estimator.cc`, `speech_probability_estimator.h`, `speech_probability_estimator.cc`, `suppression_params.cc`, `wiener_filter.cc`
- `lib/audio_rt/nodes_mods/nodes_agc.aln`:
  - `webrtc/modules/audio_processing/agc2/adaptive_agc.cc`, `adaptive_digital_gain_applier.cc`, `adaptive_mode_level_estimator.cc`, `agc2_common.h`, `biquad_filter.cc`, `down_sampler.cc`, `fixed_digital_level_estimator.cc`, `gain_applier.cc`, `interpolated_gain_curve.h`, `interpolated_gain_curve.cc`, `limiter.cc`, `noise_level_estimator.cc`, `noise_spectrum_estimator.cc`, `saturation_protector.cc`, `signal_classifier.cc`
- `lib/audio_rt/nodes_mods/nodes_rnn_vad_fft.aln`, `lib/audio_rt/nodes_mods/nodes_rnn_vad_weights.aln`, and `lib/audio_rt/nodes_mods/nodes_rnn_vad.aln`:
  - `webrtc/modules/audio_processing/agc2/rnn_vad/{common,features_extraction,lp_residual,pitch_search,pitch_search_internal,auto_correlation,spectral_features,spectral_features_internal,rnn}.{h,cc}`, `pitch_info.h`, `ring_buffer.h`, `sequence_buffer.h`, `symmetric_matrix_buffer.h`
  - `webrtc/modules/audio_processing/agc2/vad_with_level.cc`, `webrtc/modules/audio_processing/high_pass_filter.{h,cc}`, `webrtc/modules/audio_processing/utility/cascaded_biquad_filter.{h,cc}`
  - `webrtc/common_audio/resampler/sinc_resampler.{h,cc}` and `push_sinc_resampler.{h,cc}`
  - `webrtc/third_party/rnnoise/src/rnn_vad_weights.{h,cc}`, `webrtc/third_party/rnnoise/COPYING`, and `webrtc/third_party/rnnoise/src/rnn_activations.h`
  - `webrtc/third_party/pffft/{src/pffft.{h,c},LICENSE}` (FFT/autocorrelation structure follows `auto_correlation.cc`; linked by the upstream comparator build)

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

## RNNoise License (`webrtc/third_party/rnnoise/COPYING`)

```text
Copyright (c) 2017, Mozilla
Copyright (c) 2007-2017, Jean-Marc Valin
Copyright (c) 2005-2017, Xiph.Org Foundation
Copyright (c) 2003-2004, Mark Borgerding

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions
are met:

- Redistributions of source code must retain the above copyright
notice, this list of conditions and the following disclaimer.

- Redistributions in binary form must reproduce the above copyright
notice, this list of conditions and the following disclaimer in the
documentation and/or other materials provided with the distribution.

- Neither the name of the Xiph.Org Foundation nor the names of its
contributors may be used to endorse or promote products derived from
this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
``AS IS'' AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
A PARTICULAR PURPOSE ARE DISCLAIMED.  IN NO EVENT SHALL THE FOUNDATION
OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

## RNNoise Activations License (`webrtc/third_party/rnnoise/src/rnn_activations.h`)

```text
Copyright (c) 2008-2011 Octasic Inc.
              2012-2017 Jean-Marc Valin

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions
are met:

- Redistributions of source code must retain the above copyright
notice, this list of conditions and the following disclaimer.

- Redistributions in binary form must reproduce the above copyright
notice, this list of conditions and the following disclaimer in the
documentation and/or other materials provided with the distribution.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
``AS IS'' AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
A PARTICULAR PURPOSE ARE DISCLAIMED.  IN NO EVENT SHALL THE FOUNDATION OR
CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO,
PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR
PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING
NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

## PFFFT / FFTPACK License (`webrtc/third_party/pffft/LICENSE`)

```text
Copyright (c) 2013  Julien Pommier ( pommier@modartt.com )

Based on original fortran 77 code from FFTPACKv4 from NETLIB,
authored by Dr Paul Swarztrauber of NCAR, in 1985.

As confirmed by the NCAR fftpack software curators, the following
FFTPACKv5 license applies to FFTPACKv4 sources. My changes are
released under the same terms.

FFTPACK license:

http://www.cisl.ucar.edu/css/software/fftpack5/ftpk.html

Copyright (c) 2004 the University Corporation for Atmospheric
Research ("UCAR"). All rights reserved. Developed by NCAR's
Computational and Information Systems Laboratory, UCAR,
www.cisl.ucar.edu.

Redistribution and use of the Software in source and binary forms,
with or without modification, is permitted provided that the
following conditions are met:

- Neither the names of NCAR's Computational and Information Systems
Laboratory, the University Corporation for Atmospheric Research,
nor the names of its sponsors or contributors may be used to
endorse or promote products derived from this Software without
specific prior written permission.

- Redistributions of source code must retain the above copyright
notices, this list of conditions, and the disclaimer below.

- Redistributions in binary form must reproduce the above copyright
notice, this list of conditions, and the disclaimer below in the
documentation and/or other materials provided with the
distribution.

THIS SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING, BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
NONINFRINGEMENT. IN NO EVENT SHALL THE CONTRIBUTORS OR COPYRIGHT
HOLDERS BE LIABLE FOR ANY CLAIM, INDIRECT, INCIDENTAL, SPECIAL,
EXEMPLARY, OR CONSEQUENTIAL DAMAGES OR OTHER LIABILITY, WHETHER IN AN
ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS WITH THE
SOFTWARE.
```

## Opus Reference Codec License (`libopus 1.5.2`, `COPYING`)

```text
Copyright 2001-2011 Xiph.Org, Skype Limited, Octasic,
                    Jean-Marc Valin, Timothy B. Terriberry,
                    CSIRO, Gregory Maxwell, Mark Borgerding,
                    Erik de Castro Lopo

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions
are met:

- Redistributions of source code must retain the above copyright
notice, this list of conditions and the following disclaimer.

- Redistributions in binary form must reproduce the above copyright
notice, this list of conditions and the following disclaimer in the
documentation and/or other materials provided with the distribution.

- Neither the name of Internet Society, IETF or IETF Trust, nor the
names of specific contributors, may be used to endorse or promote
products derived from this software without specific prior written
permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
``AS IS'' AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER
OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO,
PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR
PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING
NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

## RNNoise v0.1.1 License (`xiph/rnnoise`, commit `1cbdbcf1283499bbb2230a6b0f126eb9b236defd`, `COPYING`)

```text
Copyright (c) 2017-2018 Mozilla
Copyright (c) 2017-2018 Jean-Marc Valin

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions
are met:

- Redistributions of source code must retain the above copyright
notice, this list of conditions and the following disclaimer.

- Redistributions in binary form must reproduce the above copyright
notice, this list of conditions and the following disclaimer in the
documentation and/or other materials provided with the distribution.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
``AS IS'' AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
A PARTICULAR PURPOSE ARE DISCLAIMED.  IN NO EVENT SHALL THE FOUNDATION OR
CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO,
PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR
PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING
NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```
