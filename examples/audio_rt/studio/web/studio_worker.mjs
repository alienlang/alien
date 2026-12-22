/**
 * Dedicated off-AudioWorklet Web Worker for AlienAudio DSP Studio v3.
 * Executes pure-Alien Wasm32 utility modules (`opus_audition.wasm`, `audio_export.wasm`, 0 imports).
 */
const MAX_PCM_BYTES = 2880000 * 2, MAX_OPUS_FRAMES = 500;
const mods = { opus: { p: null, base: 0, cap: 0 }, export: { p: null, base: 0, cap: 0 } };
let workQueue = Promise.resolve();

function ensureWasm(key, file) {
  const s = mods[key];
  if (!s.p) {
    s.p = (async () => {
      const r = await fetch(file);
      if (!r.ok) throw new Error(`fetch ${file} failed (${r.status})`);
      return (await WebAssembly.instantiate(await r.arrayBuffer(), {})).instance;
    })().catch((e) => { s.p = null; s.base = s.cap = 0; throw e; });
  }
  return s.p;
}

const growScratch = (mem, bytes) => mem.grow(Math.max(2, Math.ceil(bytes / 65536))) * 65536;
const reqInt = (v, lo, hi, nm) => { const n = Number(v); if (!Number.isInteger(n) || n < lo || n > hi) throw new Error(`invalid ${nm}: ${v}`); return n; };
const reqPcm = (b) => {
  if (!(b instanceof ArrayBuffer)) throw new Error("invalid pcmBuffer: expected ArrayBuffer");
  if (b.byteLength < 2 || (b.byteLength & 1) !== 0 || b.byteLength > MAX_PCM_BYTES) throw new Error(`invalid pcmBuffer byteLength: ${b.byteLength}`);
  return new Int16Array(b);
};

async function handleMessage(msg) {
  const id = msg.id || 0;
  try {
    if (msg.cmd === "opus_audition") {
      const ch = reqInt(msg.channels ?? 2, 1, 2, "channels"), br = reqInt(msg.bitrate ?? 64000, 6000, 510000, "bitrate"), pcm = reqPcm(msg.pcmBuffer);
      const fs = 960, stride = fs * ch, nf = Math.min(MAX_OPUS_FRAMES, Math.max(1, Math.floor(pcm.length / stride)));
      const { exports: ex } = await ensureWasm("opus", "./opus_audition.wasm"), mem = ex.memory;
      if (!mods.opus.base) mods.opus.base = growScratch(mem, 65536);
      const inOff = mods.opus.base, outOff = inOff + 16384;
      const rc = Number(ex.opus_audition_init(BigInt(ch), BigInt(br)));
      if (rc !== 0) throw new Error(`opus_audition_init rc=${rc}`);
      const out = new Int16Array(nf * stride); let tot = 0; const t0 = performance.now();
      for (let f = 0; f < nf; f++) {
        const iv = new Int16Array(mem.buffer, inOff, stride), sl = pcm.subarray(f * stride, Math.min(pcm.length, (f + 1) * stride));
        if (sl.length < stride) iv.fill(0);
        iv.set(sl);
        const nb = Number(ex.opus_audition_frame(inOff, outOff, BigInt(fs)));
        if (nb <= 0) throw new Error(`opus_audition_frame rc=${nb}`);
        tot += nb; out.set(new Int16Array(mem.buffer, outOff, stride), f * stride);
      }
      return self.postMessage({ id, ok: true, cmd: "opus_audition", bitrate: br, channels: ch, frames: nf, avgPktBytes: tot / nf, totalPktBytes: tot, elapsedMs: performance.now() - t0, outBuffer: out.buffer }, [out.buffer]);
    }
    if (msg.cmd === "export_audio") {
      const fmt = msg.format === "flac" ? "flac" : "wav", ch = reqInt(msg.channels ?? 2, 1, 2, "channels");
      const sr = reqInt(msg.sampleRate ?? 48000, 8000, 192000, "sampleRate"), lvl = reqInt(msg.level ?? 5, 0, 8, "level"), pcm = reqPcm(msg.pcmBuffer);
      if (pcm.length % ch !== 0) throw new Error("pcmBuffer sample count not divisible by channels");
      const { exports: ex } = await ensureWasm("export", "./audio_export.wasm"), mem = ex.memory;
      const pb = pcm.byteLength, oCap = pb + 65536, need = pb + oCap + 4096;
      if (mods.export.cap < need) { mods.export.base = growScratch(mem, need); mods.export.cap = need; }
      const inOff = mods.export.base, outOff = inOff + pb + 1024;
      new Uint8Array(mem.buffer, inOff, pb).set(new Uint8Array(pcm.buffer, pcm.byteOffset, pb));
      const t0 = performance.now();
      const len = fmt === "flac"
        ? Number(ex.audio_export_encode_flac(inOff, BigInt(pcm.length), BigInt(sr), BigInt(ch), BigInt(lvl)))
        : Number(ex.audio_export_encode_wav(inOff, BigInt(pcm.length), BigInt(sr), BigInt(ch)));
      if (!Number.isInteger(len) || len <= 0 || len > oCap) throw new Error(`audio_export_encode_${fmt} rc=${len}`);
      const copied = Number(ex.audio_export_copy_out(outOff, BigInt(oCap)));
      if (!Number.isInteger(copied) || copied !== len || copied <= 0 || copied > oCap) throw new Error(`audio_export_copy_out mismatch ${copied}!=${len}`);
      const out = new Uint8Array(copied); out.set(new Uint8Array(mem.buffer, outOff, copied));
      return self.postMessage({ id, ok: true, cmd: "export_audio", format: fmt, bytes: copied, elapsedMs: performance.now() - t0, fileBuffer: out.buffer }, [out.buffer]);
    }
    throw new Error(`unknown worker command: ${msg.cmd}`);
  } catch (err) {
    self.postMessage({ id, ok: false, error: err?.message || String(err) });
  }
}

self.onmessage = (ev) => { workQueue = workQueue.then(() => handleMessage(ev?.data && typeof ev.data === "object" ? ev.data : {})); };
