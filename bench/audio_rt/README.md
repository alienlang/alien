# `bench/audio_rt/` - Real-Time Audio DSP Benchmarks and Reproducers

Benchmark suites and reproducers for `audio_rt` (see `docs/ALIEN-AUDIO-DSP-DESIGN.md`):

- [`probe/`](probe/README.md): section 3.2 reproducer measuring thread-attach page faults, per-call `rt_ffi_box_f64` nursery boxing, and trampoline syscalls on ordinary Alien `--lib` FFI objects.

Cross-target C++/JUCE/Oboe/WebRTC comparator benchmarks land in Waves 2-6.
