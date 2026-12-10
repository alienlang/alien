// examples/alien_os/desktop/web/desktop_worklet.mjs -- Audited digest-pinned credit-driven PCM AudioWorklet.
// Implements Section 10.1 item 5:
//   - Single window of UI_PCM_WORKLET_CREDITS = 8 blocks across the sole live or retiring acquisition.
//   - Drops locally when out of credit; never emits a 9th concurrent block.
//   - Posted blocks retain their credit until main-thread ingestion/disposal (Opus M8); ordered
//     retirement abandons only unspent credits and emits `retire_ack` on the same port once all
//     posted blocks have been accounted for. Replacement requires BOTH `retire_ack` AND resolved
//     `AudioContext.close()` (failing closed permanently on rejected close).

export const UI_PCM_WORKLET_CREDITS = 8;

// Pure credit & retirement state machine (shared between real AudioWorkletProcessor and Node E2E tests).
export class WorkletCreditController {
  constructor(epoch = 1, maxCredits = UI_PCM_WORKLET_CREDITS) {
    this.epoch = epoch;
    this.maxCredits = maxCredits;
    this.available = maxCredits;
    this.inFlight = 0;
    this.droppedLocal = 0;
    this.retiring = false;
    this.retiredAcked = false;
    this.contextClosed = false;
    this.permanentlyHeld = false;
  }

  // Acquire one credit to post a 48 kHz mono 960-frame PCM block; returns false (local drop) when exhausted.
  tryConsumeCredit() {
    if (this.retiring || this.permanentlyHeld || this.available <= 0) {
      this.droppedLocal++;
      return false;
    }
    this.available--;
    this.inFlight++;
    return true;
  }

  // Return one credit to the pool after main-thread ingestion or disposal for the matching epoch.
  releaseCredit(epoch) {
    if (epoch !== this.epoch || this.inFlight <= 0) return false;
    this.inFlight--;
    if (!this.retiring && !this.permanentlyHeld) {
      this.available = Math.min(this.maxCredits, this.available + 1);
    }
    return true;
  }

  // Begin mandatory stop & ordered retirement: stops accepting new credits immediately;
  // posted blocks remain accounted in inFlight until main-thread ingestion/disposal settles them.
  beginRetire() {
    this.retiring = true;
    this.available = 0;
    return { epoch: this.epoch, remainingInFlight: this.inFlight };
  }

  // Emit ordered retirement acknowledgment once after all posted blocks have been ingested/disposed (Opus M8).
  completeWorkletRetire() {
    if (!this.retiring) return { ok: false, detail: 'not retiring' };
    if (this.retiredAcked) return { ok: false, detail: 'already retired' };
    if (this.inFlight > 0) return { ok: false, detail: `unsettled posted blocks: ${this.inFlight}` };
    this.retiredAcked = true;
    return { ok: true, type: 'retire_ack', epoch: this.epoch };
  }

  // Record AudioContext.close() settlement (rejected close holds the slot permanently, failing closed).
  onContextClose(resolvedOk) {
    if (!this.retiring || this.permanentlyHeld) return false;
    if (!resolvedOk) {
      this.permanentlyHeld = true;
      return false;
    }
    this.contextClosed = true;
    return true;
  }

  // True iff a replacement acquisition is permitted (retire_ack + context close + zero unsettled posted blocks).
  canStartReplacement() {
    return this.retiring && this.inFlight === 0 && this.retiredAcked && this.contextClosed && !this.permanentlyHeld;
  }
}

// Register real AudioWorkletProcessor when evaluated inside an AudioWorkletGlobalScope.
if (typeof AudioWorkletProcessor !== 'undefined' && typeof registerProcessor === 'function') {
  class AlienPcmCaptureProcessor extends AudioWorkletProcessor {
    constructor(options) {
      super();
      const epoch = options?.processorOptions?.epoch ?? 1;
      this.ctrl = new WorkletCreditController(epoch, UI_PCM_WORKLET_CREDITS);
      this.buf = new Int16Array(960);
      this.fill = 0;
      this.port.onmessage = (ev) => {
        const m = ev.data;
        if (!m || typeof m !== 'object') return;
        if (m.type === 'return_credit') {
          this.ctrl.releaseCredit(m.epoch);
          if (this.ctrl.retiring && !this.ctrl.retiredAcked && this.ctrl.inFlight === 0) {
            this.port.postMessage(this.ctrl.completeWorkletRetire());
          }
        } else if (m.type === 'retire') {
          this.ctrl.beginRetire();
          if (!this.ctrl.retiredAcked && this.ctrl.inFlight === 0) {
            this.port.postMessage(this.ctrl.completeWorkletRetire());
          }
        }
      };
    }

    process(inputs) {
      if (this.ctrl.retiring) return false;
      const ch0 = inputs?.[0]?.[0];
      if (!ch0 || ch0.length === 0) return true;
      for (let i = 0; i < ch0.length; i++) {
        const s = Math.max(-1, Math.min(1, ch0[i]));
        this.buf[this.fill++] = (s * 32767) | 0;
        if (this.fill === 960) {
          this.fill = 0;
          if (this.ctrl.tryConsumeCredit()) {
            const out = new Int16Array(this.buf);
            this.port.postMessage({ type: 'pcm_block', epoch: this.ctrl.epoch, pcm: out.buffer }, [out.buffer]);
          }
        }
      }
      return true;
    }
  }
  registerProcessor('alien-pcm-capture', AlienPcmCaptureProcessor);

  // Bounded optional chime synthesizer processor wired through ui_audio_play / host_audio_chime.
  class AlienChimeSynthProcessor extends AudioWorkletProcessor {
    constructor() {
      super();
      this.remaining = 0;
      this.total = 1;
      this.phase = 0;
      this.freq = 660;
      this.port.onmessage = (ev) => {
        const m = ev.data;
        if (!m || typeof m !== 'object') return;
        if (m.type === 'chime') {
          const hz = Number.isFinite(m.freqHz) ? Math.max(220, Math.min(2000, m.freqHz)) : 660;
          const ms = Number.isFinite(m.durationMs) ? Math.max(20, Math.min(500, m.durationMs)) : 140;
          this.freq = hz;
          this.total = Math.max(1, Math.floor((sampleRate * ms) / 1000));
          this.remaining = this.total;
          this.phase = 0;
        } else if (m.type === 'stop') {
          this.remaining = 0;
        }
      };
    }

    process(_inputs, outputs) {
      const ch0 = outputs?.[0]?.[0];
      if (!ch0) return true;
      if (this.remaining <= 0) {
        ch0.fill(0);
        return true;
      }
      const inc = (2 * Math.PI * this.freq) / sampleRate;
      for (let i = 0; i < ch0.length; i++) {
        if (this.remaining <= 0) {
          ch0[i] = 0;
        } else {
          const env = Math.min(1, this.remaining / Math.max(1, this.total * 0.35));
          ch0[i] = Math.sin(this.phase) * 0.12 * env;
          this.phase += inc;
          this.remaining--;
        }
      }
      return true;
    }
  }
  registerProcessor('alien-chime-synth', AlienChimeSynthProcessor);
}
