// ext/game/web/game_rollback_net.mjs -- 16-tick deterministic rollback engine (parity with
// Lean-verified lib/game/rollback.aln G-P5), lossy WAN simulator, and zero-server WebRTC P2P.
import { encodeAgin } from './alien_game_host.mjs';

export const RB_MAX_WINDOW = 16;

export function rbSlot(tick) {
  return (tick >>> 0) & (RB_MAX_WINDOW - 1);
}

export function rbTargetClamped(confirmedTick, currentTick, mispredTick) {
  const minWindow = Math.max(0, currentTick - RB_MAX_WINDOW);
  const floorTick = Math.max(confirmedTick, minWindow);
  return Math.max(floorTick, Math.min(currentTick, mispredTick));
}

export function hashBytes32(bytes) {
  if (!bytes || !bytes.length) return 0;
  let h = 0x811c9dc5;
  for (let i = 0; i < bytes.length; i++) {
    h ^= bytes[i];
    h = Math.imul(h, 0x01000193) >>> 0;
  }
  return h >>> 0;
}

export function sanitizeInput(raw) {
  const src = raw && typeof raw === 'object' ? raw : {};
  const px = Number(src.ptrX);
  const py = Number(src.ptrY);
  return {
    keysDown: (src.keysDown | 0) >>> 0,
    keysPressed: (src.keysPressed | 0) >>> 0,
    ptrX: Number.isFinite(px) ? Math.round(Math.max(-1e6, Math.min(1e6, px))) : 180,
    ptrY: Number.isFinite(py) ? Math.round(Math.max(-1e6, Math.min(1e6, py))) : 480,
    ptrFlags: (src.ptrFlags | 0) >>> 0,
  };
}

export function inputEqual(a, b) {
  if (!a || !b) return false;
  const ca = sanitizeInput(a);
  const cb = sanitizeInput(b);
  return (ca.keysDown === cb.keysDown) &&
         (ca.keysPressed === cb.keysPressed) &&
         (ca.ptrX === cb.ptrX) &&
         (ca.ptrY === cb.ptrY) &&
         (ca.ptrFlags === cb.ptrFlags);
}

export function combinePeerInputs(localIn, remoteIn) {
  // Deterministic symmetric blend so both peers compute identical AGIN frames for any tick.
  const l = sanitizeInput(localIn);
  const r = sanitizeInput(remoteIn);
  return {
    keysDown: (l.keysDown | r.keysDown) >>> 0,
    keysPressed: (l.keysPressed | r.keysPressed) >>> 0,
    ptrX: Math.round((l.ptrX + r.ptrX) * 0.5),
    ptrY: Math.round((l.ptrY + r.ptrY) * 0.5),
    ptrFlags: (l.ptrFlags | r.ptrFlags) >>> 0,
    vw: 360,
    vh: 640,
    touches: [],
  };
}

export class AlienRollbackSession {
  constructor(host, peerId = 0) {
    this.host = host;
    this.peerId = peerId;
    this.currentTick = 0;
    this.confirmedTick = 0;
    this.snapRing = new Array(RB_MAX_WINDOW).fill(null);
    this.snapTicks = new Int32Array(RB_MAX_WINDOW).fill(-1);
    this.localRing = new Array(RB_MAX_WINDOW).fill(null);
    this.remotePredRing = new Array(RB_MAX_WINDOW).fill(null);
    this.remoteAuth = new Map();
    this.highestRemoteTick = -1;
    this.lastKnownRemote = sanitizeInput(null);
    this.rollbackCount = 0;
    this.totalResimSteps = 0;
    this.maxResimSteps = 0;
    this.lastFrame = null;
    this.lastStateHash = 0;
    this._opChain = Promise.resolve();
  }

  _enqueue(fn) {
    const run = this._opChain.then(fn, fn);
    this._opChain = run.catch(() => {});
    return run;
  }

  captureBootSnapshot() {
    const snap = this.host.snapshot();
    if (snap) {
      this.snapRing[0] = snap;
      this.snapTicks[0] = 0;
      this.lastStateHash = hashBytes32(snap);
    }
  }

  stepLocal(localInput) {
    return this._enqueue(() => this._stepLocalImpl(localInput));
  }

  async _stepLocalImpl(localInput) {
    const t = this.currentTick;
    const slot = rbSlot(t);
    const snap = this.host.snapshot();
    if (snap) {
      this.snapRing[slot] = snap;
      this.snapTicks[slot] = t;
    }
    const cleanLocal = sanitizeInput(localInput);
    this.localRing[slot] = cleanLocal;

    const remoteForTick = this.remoteAuth.has(t)
      ? this.remoteAuth.get(t)
      : { ...this.lastKnownRemote, keysPressed: 0 };
    this.remotePredRing[slot] = remoteForTick;

    const combined = combinePeerInputs(cleanLocal, remoteForTick);
    this.lastFrame = await this.host.stepAndRender(combined, 16667);
    this.currentTick = t + 1;
    this._advanceConfirmed();
    const afterSnap = this.host.snapshot();
    if (afterSnap) this.lastStateHash = hashBytes32(afterSnap);
    return { tick: t, input: cleanLocal, frame: this.lastFrame };
  }

  receiveRemoteBundle(bundle) {
    return this._enqueue(() => this._receiveRemoteBundleImpl(bundle));
  }

  async _receiveRemoteBundleImpl(bundle) {
    if (!Array.isArray(bundle) || bundle.length === 0) return 0;
    let earliestMispred = -1;
    const cap = Math.min(bundle.length, RB_MAX_WINDOW * 2);
    for (let bi = 0; bi < cap; bi++) {
      const pkt = bundle[bi];
      if (!pkt || !Number.isInteger(pkt.tick) || pkt.tick < 0 || !pkt.input || typeof pkt.input !== 'object') continue;
      const t = pkt.tick;
      if (t > this.currentTick + RB_MAX_WINDOW) continue;
      const clean = sanitizeInput(pkt.input);
      if (!this.remoteAuth.has(t)) {
        this.remoteAuth.set(t, clean);
        if (t > this.highestRemoteTick) {
          this.highestRemoteTick = t;
          this.lastKnownRemote = clean;
        }
        if (t < this.currentTick && t >= Math.max(0, this.currentTick - RB_MAX_WINDOW)) {
          const pred = this.remotePredRing[rbSlot(t)];
          if (!inputEqual(pred, clean)) {
            if (earliestMispred < 0 || t < earliestMispred) earliestMispred = t;
          }
        }
      }
    }
    this._pruneOldAuth();
    if (earliestMispred < 0) {
      this._advanceConfirmed();
      return 0;
    }

    const target = rbTargetClamped(this.confirmedTick, this.currentTick, earliestMispred);
    const tSlot = rbSlot(target);
    const snap = this.snapRing[tSlot];
    if (!snap || this.snapTicks[tSlot] !== target) {
      this._advanceConfirmed();
      return 0;
    }

    const rc = this.host.restore(snap);
    if (rc !== 0) return 0;

    let steps = 0;
    let lastRemote = sanitizeInput(null);
    for (let pt = target - 1; pt >= Math.max(0, target - RB_MAX_WINDOW); pt--) {
      if (this.remoteAuth.has(pt)) {
        lastRemote = this.remoteAuth.get(pt);
        break;
      }
    }
    for (let rt = target; rt < this.currentTick; rt++) {
      const s = rbSlot(rt);
      const curSnap = this.host.snapshot();
      if (curSnap) {
        this.snapRing[s] = curSnap;
        this.snapTicks[s] = rt;
      }
      const loc = this.localRing[s] || sanitizeInput(null);
      const rem = this.remoteAuth.has(rt) ? this.remoteAuth.get(rt) : { ...lastRemote, keysPressed: 0 };
      if (this.remoteAuth.has(rt)) lastRemote = rem;
      this.remotePredRing[s] = rem;
      const combined = combinePeerInputs(loc, rem);
      let usedFast = false;
      if (rt + 1 < this.currentTick && this.host.slabs && this.host.ex) {
        // Fast headless resimulation tick: skip AGDL draw-list generation until final tick, checking rc fail-closed.
        try {
          const inBytes = encodeAgin(combined);
          const inSlab = this.host.slabs.ensure('rb_in', Math.max(128, inBytes.byteLength));
          new Uint8Array(this.host.ex.memory.buffer, inSlab.ptr, inBytes.byteLength).set(inBytes);
          const stepRc = this.host.ex.ag_step(inSlab.ptr, inBytes.byteLength, 0, 0, 16667);
          if (stepRc >= 0) usedFast = true;
        } catch (_) {
          usedFast = false;
        }
      }
      if (!usedFast) {
        this.lastFrame = await this.host.stepAndRender(combined, 16667);
      }
      steps++;
    }
    this.rollbackCount++;
    this.totalResimSteps += steps;
    if (steps > this.maxResimSteps) this.maxResimSteps = steps;
    this._advanceConfirmed();
    const afterSnap = this.host.snapshot();
    if (afterSnap) this.lastStateHash = hashBytes32(afterSnap);
    return steps;
  }

  _advanceConfirmed() {
    while (this.confirmedTick < this.currentTick && this.remoteAuth.has(this.confirmedTick)) {
      this.confirmedTick++;
    }
  }

  _pruneOldAuth() {
    const cutoff = Math.max(0, this.confirmedTick - 32);
    for (const k of this.remoteAuth.keys()) {
      if (k < cutoff) this.remoteAuth.delete(k);
    }
  }
}

export class SimulatedNetworkLink {
  constructor({ latencyTicks = 4, jitterTicks = 2, lossPct = 10, seed = 20261210 } = {}) {
    this.latencyTicks = latencyTicks;
    this.jitterTicks = jitterTicks;
    this.lossPct = lossPct;
    this.rng = seed >>> 0;
    this.queue = [];
    this.sentHistory = [];
    this.packetsSent = 0;
    this.packetsDropped = 0;
  }

  _nextRand() {
    this.rng = (Math.imul(this.rng, 1664525) + 1013904223) >>> 0;
    return (this.rng & 0xffff) / 65536;
  }

  send(tick, input, nowTick) {
    this.sentHistory.push({ tick, input });
    if (this.sentHistory.length > RB_MAX_WINDOW) this.sentHistory.shift();
    this.packetsSent++;
    if (this._nextRand() * 100 < this.lossPct) {
      this.packetsDropped++;
      return false;
    }
    const jitter = this.jitterTicks > 0 ? Math.floor(this._nextRand() * (this.jitterTicks + 1)) : 0;
    const deliverAt = nowTick + Math.max(0, this.latencyTicks) + jitter;
    // Redundant GGPO-style sliding window bundle (full 16-tick rollback window) recovers cleanly from bursts of packet loss!
    const bundle = this.sentHistory.slice(-RB_MAX_WINDOW).map((x) => ({ tick: x.tick, input: { ...x.input } }));
    this.queue.push({ deliverAt, bundle });
    return true;
  }

  deliver(nowTick) {
    const ready = [];
    const remain = [];
    for (const item of this.queue) {
      if (item.deliverAt <= nowTick) ready.push(item.bundle);
      else remain.push(item);
    }
    this.queue = remain;
    return ready;
  }

  flushAll() {
    const all = this.queue.map((x) => x.bundle);
    this.queue = [];
    if (this.sentHistory.length > 0) all.push(this.sentHistory.slice(-RB_MAX_WINDOW));
    return all;
  }
}

// Zero-server copy-paste WebRTC DataChannel peer (no signaling server required)
export class AlienZeroServerWebRtcPeer {
  constructor(onBundle, onState) {
    this.pc = null;
    this.dc = null;
    this.onBundle = onBundle;
    this.onState = onState || (() => {});
  }

  _bindChannel(dc) {
    this.dc = dc;
    dc.onopen = () => this.onState('P2P Connected (Zero-Server WebRTC)');
    dc.onclose = () => this.onState('P2P Closed');
    dc.onmessage = (ev) => {
      if (typeof ev.data !== 'string' || ev.data.length > 16384) return;
      try {
        const msg = JSON.parse(ev.data);
        if (Array.isArray(msg)) this.onBundle(msg);
      } catch (_) {}
    };
  }

  _waitIce() {
    return new Promise((resolve) => {
      if (!this.pc || this.pc.iceGatheringState === 'complete') return resolve();
      const done = () => {
        if (!this.pc || this.pc.iceGatheringState === 'complete') {
          this.pc?.removeEventListener('icegatheringstatechange', done);
          resolve();
        }
      };
      this.pc.addEventListener('icegatheringstatechange', done);
      setTimeout(resolve, 1800);
    });
  }

  async createOfferToken() {
    this.pc = new RTCPeerConnection({ iceServers: [] });
    this._bindChannel(this.pc.createDataChannel('alien-rb', { ordered: false, maxRetransmits: 0 }));
    const offer = await this.pc.createOffer();
    await this.pc.setLocalDescription(offer);
    await this._waitIce();
    return btoa(JSON.stringify(this.pc.localDescription));
  }

  async acceptOfferAndCreateAnswer(offerToken) {
    this.pc = new RTCPeerConnection({ iceServers: [] });
    this.pc.ondatachannel = (ev) => this._bindChannel(ev.channel);
    await this.pc.setRemoteDescription(JSON.parse(atob(offerToken.trim())));
    const ans = await this.pc.createAnswer();
    await this.pc.setLocalDescription(ans);
    await this._waitIce();
    return btoa(JSON.stringify(this.pc.localDescription));
  }

  async acceptAnswer(answerToken) {
    if (!this.pc) throw new Error('Create offer first');
    await this.pc.setRemoteDescription(JSON.parse(atob(answerToken.trim())));
  }

  sendBundle(bundle) {
    if (this.dc && this.dc.readyState === 'open') {
      try { this.dc.send(JSON.stringify(bundle)); return true; } catch (_) {}
    }
    return false;
  }
}
