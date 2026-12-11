/**
 * Dedicated off-AudioWorklet Web Worker for AlienAudio DSP Studio v3.
 * Executes pure-Alien Wasm32 utility modules (`opus_audition.wasm` and `audio_export.wasm`,
 * zero Wasm imports, pure-Alien Wasm32 evidence class) strictly off the real-time audio thread.
 */

const MAX_EXPORT_SAMPLES = 2880000;
const MAX_PCM_BYTES = MAX_EXPORT_SAMPLES * 2;
const MAX_OPUS_FRAMES = 500;

let opusInstPromise = null;
let exportInstPromise = null;
let opusBase = 0;
let exportBase = 0;
let exportCap = 0;
let workQueue = Promise.resolve();

function ensureOpus() {
  if (!opusInstPromise) {
    opusInstPromise = (async () => {
      const resp = await fetch("./opus_audition.wasm");
      if (!resp.ok) throw new Error(`fetch opus_audition.wasm failed (${resp.status})`);
      const bytes = await resp.arrayBuffer();
      const { instance } = await WebAssembly.instantiate(bytes, {});
      return instance;
    })().catch((err) => {
      opusInstPromise = null;
      opusBase = 0;
      throw err;
    });
  }
  return opusInstPromise;
}

function ensureExport() {
  if (!exportInstPromise) {
    exportInstPromise = (async () => {
      const resp = await fetch("./audio_export.wasm");
      if (!resp.ok) throw new Error(`fetch audio_export.wasm failed (${resp.status})`);
      const bytes = await resp.arrayBuffer();
      const { instance } = await WebAssembly.instantiate(bytes, {});
      return instance;
    })().catch((err) => {
      exportInstPromise = null;
      exportBase = 0;
      exportCap = 0;
      throw err;
    });
  }
  return exportInstPromise;
}

function allocScratch(mem, minBytes) {
  const pages = Math.max(2, Math.ceil(minBytes / 65536));
  const basePage = mem.grow(pages);
  return basePage * 65536;
}

function requireIntRange(val, min, max, name) {
  const n = Number(val);
  if (!Number.isInteger(n) || n < min || n > max) {
    throw new Error(`invalid ${name}: ${val}`);
  }
  return n;
}

function requirePcmI16(buf) {
  if (!(buf instanceof ArrayBuffer)) {
    throw new Error("invalid pcmBuffer: expected ArrayBuffer");
  }
  if (buf.byteLength < 2 || (buf.byteLength & 1) !== 0 || buf.byteLength > MAX_PCM_BYTES) {
    throw new Error(`invalid pcmBuffer byteLength: ${buf.byteLength}`);
  }
  return new Int16Array(buf);
}

async function handleMessage(msg) {
  const id = msg.id || 0;
  try {
    if (msg.cmd === "opus_audition") {
      const channels = requireIntRange(msg.channels ?? 2, 1, 2, "channels");
      const bitrate = requireIntRange(msg.bitrate ?? 64000, 6000, 510000, "bitrate");
      const pcmI16 = requirePcmI16(msg.pcmBuffer);
      const frameSamples = 960;
      const stride = frameSamples * channels;
      const nFrames = Math.min(MAX_OPUS_FRAMES, Math.max(1, Math.floor(pcmI16.length / stride)));
      const inst = await ensureOpus();
      const ex = inst.exports;
      const mem = ex.memory;
      if (!opusBase) opusBase = allocScratch(mem, 65536);
      const inOff = opusBase;
      const outOff = opusBase + 16384;
      const initRc = Number(ex.opus_audition_init(BigInt(channels), BigInt(bitrate)));
      if (initRc !== 0) throw new Error(`opus_audition_init rc=${initRc}`);
      const outI16 = new Int16Array(nFrames * stride);
      let totalPktBytes = 0;
      const t0 = performance.now();
      for (let f = 0; f < nFrames; f++) {
        const inView = new Int16Array(mem.buffer, inOff, stride);
        const slice = pcmI16.subarray(f * stride, Math.min(pcmI16.length, (f + 1) * stride));
        if (slice.length < stride) inView.fill(0);
        inView.set(slice);
        const nb = Number(ex.opus_audition_frame(inOff, outOff, BigInt(frameSamples)));
        if (nb <= 0) throw new Error(`opus_audition_frame rc=${nb}`);
        totalPktBytes += nb;
        outI16.set(new Int16Array(mem.buffer, outOff, stride), f * stride);
      }
      const elapsedMs = performance.now() - t0;
      self.postMessage(
        {
          id,
          ok: true,
          cmd: "opus_audition",
          bitrate,
          channels,
          frames: nFrames,
          avgPktBytes: totalPktBytes / nFrames,
          totalPktBytes,
          elapsedMs,
          outBuffer: outI16.buffer,
        },
        [outI16.buffer],
      );
      return;
    }

    if (msg.cmd === "export_audio") {
      const fmt = msg.format === "flac" ? "flac" : "wav";
      const channels = requireIntRange(msg.channels ?? 2, 1, 2, "channels");
      const sampleRate = requireIntRange(msg.sampleRate ?? 48000, 8000, 192000, "sampleRate");
      const level = requireIntRange(msg.level ?? 5, 0, 8, "level");
      const pcmI16 = requirePcmI16(msg.pcmBuffer);
      if (pcmI16.length % channels !== 0) {
        throw new Error("pcmBuffer sample count not divisible by channels");
      }
      const inst = await ensureExport();
      const ex = inst.exports;
      const mem = ex.memory;
      const pcmBytes = pcmI16.byteLength;
      const outCap = pcmBytes + 65536;
      const needBytes = pcmBytes + outCap + 4096;
      if (exportCap < needBytes) {
        exportBase = allocScratch(mem, needBytes);
        exportCap = needBytes;
      }
      const inOff = exportBase;
      const outOff = exportBase + pcmBytes + 1024;
      new Uint8Array(mem.buffer, inOff, pcmBytes).set(new Uint8Array(pcmI16.buffer, pcmI16.byteOffset, pcmBytes));
      const t0 = performance.now();
      const encLen = fmt === "flac"
        ? Number(ex.audio_export_encode_flac(inOff, BigInt(pcmI16.length), BigInt(sampleRate), BigInt(channels), BigInt(level)))
        : Number(ex.audio_export_encode_wav(inOff, BigInt(pcmI16.length), BigInt(sampleRate), BigInt(channels)));
      if (!Number.isInteger(encLen) || encLen <= 0 || encLen > outCap) {
        throw new Error(`audio_export_encode_${fmt} rc=${encLen}`);
      }
      const copied = Number(ex.audio_export_copy_out(outOff, BigInt(outCap)));
      if (!Number.isInteger(copied) || copied !== encLen || copied <= 0 || copied > outCap) {
        throw new Error(`audio_export_copy_out mismatch copied=${copied} expected=${encLen}`);
      }
      const outBytes = new Uint8Array(copied);
      outBytes.set(new Uint8Array(mem.buffer, outOff, copied));
      const elapsedMs = performance.now() - t0;
      self.postMessage(
        { id, ok: true, cmd: "export_audio", format: fmt, bytes: copied, elapsedMs, fileBuffer: outBytes.buffer },
        [outBytes.buffer],
      );
      return;
    }

    throw new Error(`unknown worker command: ${msg.cmd}`);
  } catch (err) {
    self.postMessage({ id, ok: false, error: err && err.message ? err.message : String(err) });
  }
}

self.onmessage = (ev) => {
  const msg = ev && ev.data && typeof ev.data === "object" ? ev.data : {};
  workQueue = workQueue.then(() => handleMessage(msg));
};
