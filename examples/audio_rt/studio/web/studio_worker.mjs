/**
 * Dedicated off-AudioWorklet Web Worker for AlienAudio DSP Studio v3.
 * Executes pure-Alien Wasm32 utility modules (`opus_audition.wasm` and `audio_export.wasm`,
 * zero Wasm imports, pure-Alien Wasm32 evidence class) strictly off the real-time audio thread.
 */

let opusInst = null;
let exportInst = null;

async function ensureOpus() {
  if (opusInst) return opusInst;
  const resp = await fetch("./opus_audition.wasm");
  if (!resp.ok) throw new Error(`fetch opus_audition.wasm failed (${resp.status})`);
  const bytes = await resp.arrayBuffer();
  const { instance } = await WebAssembly.instantiate(bytes, {});
  opusInst = instance;
  return opusInst;
}

async function ensureExport() {
  if (exportInst) return exportInst;
  const resp = await fetch("./audio_export.wasm");
  if (!resp.ok) throw new Error(`fetch audio_export.wasm failed (${resp.status})`);
  const bytes = await resp.arrayBuffer();
  const { instance } = await WebAssembly.instantiate(bytes, {});
  exportInst = instance;
  return exportInst;
}

function allocScratch(mem, minBytes) {
  const pages = Math.max(2, Math.ceil(minBytes / 65536));
  const basePage = mem.grow(pages);
  return basePage * 65536;
}

let opusBase = 0;
let exportBase = 0;
let exportCap = 0;

self.onmessage = async (ev) => {
  const msg = ev.data || {};
  const id = msg.id || 0;
  try {
    if (msg.cmd === "opus_audition") {
      const inst = await ensureOpus();
      const ex = inst.exports;
      const mem = ex.memory;
      const channels = Number(msg.channels || 2);
      const bitrate = Number(msg.bitrate || 64000);
      const pcmI16 = new Int16Array(msg.pcmBuffer);
      const frameSamples = 960;
      const stride = frameSamples * channels;
      const nFrames = Math.max(1, Math.floor(pcmI16.length / stride));
      if (!opusBase) opusBase = allocScratch(mem, 65536);
      const inOff = opusBase;
      const outOff = opusBase + 16384;
      const initRc = Number(ex.opus_audition_init(BigInt(channels), BigInt(bitrate)));
      if (initRc !== 0) throw new Error(`opus_audition_init rc=${initRc}`);
      const outI16 = new Int16Array(nFrames * stride);
      let totalPktBytes = 0;
      const t0 = performance.now();
      for (let f = 0; f < nFrames; f++) {
        new Int16Array(mem.buffer, inOff, stride).set(pcmI16.subarray(f * stride, (f + 1) * stride));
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
      const inst = await ensureExport();
      const ex = inst.exports;
      const mem = ex.memory;
      const fmt = msg.format === "flac" ? "flac" : "wav";
      const channels = Number(msg.channels || 2);
      const sampleRate = Number(msg.sampleRate || 48000);
      const level = Number(msg.level ?? 5);
      const pcmI16 = new Int16Array(msg.pcmBuffer);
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
      if (encLen <= 0) throw new Error(`audio_export_encode_${fmt} rc=${encLen}`);
      const copied = Number(ex.audio_export_copy_out(outOff, BigInt(outCap)));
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
};
