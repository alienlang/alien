// ext/game/web/game_rollback_net.mjs -- Thin rollback netcode & WebRTC P2P shell delegating
// slot/target/FNV-1a math to shared Pure-Alien Wasm32 webCore (lib/game/rollback.aln + web_core.aln).
import * as hostMod from './alien_game_host.mjs';
const { encodeAgin } = hostMod;
const webCore = hostMod.webCore ?? null;

export const RB_MAX_WINDOW = 16;
const toU32 = (v) => (Number.isFinite(v) && v > 0 ? Math.min(0xffffffff, Math.floor(v)) >>> 0 : 0);

export function rbSlot(tick) {
  const u = toU32(tick);
  return webCore ? (webCore.ex.ag_wc_rb_slot(u | 0) >>> 0) : (u & (RB_MAX_WINDOW - 1));
}
export function rbTargetClamped(confirmed, current, mispred) {
  const conf = toU32(confirmed), cur = toU32(current), mis = toU32(mispred);
  if (webCore) return webCore.ex.ag_wc_rb_target(conf | 0, cur | 0, mis | 0) >>> 0;
  const minWin = cur > RB_MAX_WINDOW ? cur - RB_MAX_WINDOW : 0;
  const lo = Math.min(cur, Math.max(conf, minWin));
  return Math.max(lo, Math.min(cur, mis));
}
export function hashBytes32(bytes) {
  if (!bytes || !bytes.length) return 0;
  if (webCore && bytes.length <= webCore.bufCap) {
    new Uint8Array(webCore.ex.memory.buffer, webCore.bufPtr, bytes.length).set(bytes);
    return webCore.ex.ag_wc_fnv1a(webCore.bufPtr, bytes.length) >>> 0;
  }
  let h = 0x811c9dc5;
  for (let i = 0; i < bytes.length; i++) h = Math.imul(h ^ bytes[i], 0x01000193) >>> 0;
  return h >>> 0;
}
export function sanitizeInput(raw) {
  const s = raw && typeof raw === 'object' ? raw : {}, px = Number(s.ptrX), py = Number(s.ptrY);
  return {
    keysDown: (s.keysDown | 0) >>> 0, keysPressed: (s.keysPressed | 0) >>> 0,
    ptrX: Number.isFinite(px) ? Math.round(Math.max(-1e6, Math.min(1e6, px))) : 180,
    ptrY: Number.isFinite(py) ? Math.round(Math.max(-1e6, Math.min(1e6, py))) : 480,
    ptrFlags: (s.ptrFlags | 0) >>> 0,
  };
}
export function inputEqual(a, b) {
  if (!a || !b) return false;
  const ca = sanitizeInput(a), cb = sanitizeInput(b);
  return ca.keysDown === cb.keysDown && ca.keysPressed === cb.keysPressed &&
         ca.ptrX === cb.ptrX && ca.ptrY === cb.ptrY && ca.ptrFlags === cb.ptrFlags;
}
export function combinePeerInputs(localIn, remoteIn) {
  const l = sanitizeInput(localIn), r = sanitizeInput(remoteIn);
  return {
    keysDown: (l.keysDown | r.keysDown) >>> 0, keysPressed: (l.keysPressed | r.keysPressed) >>> 0,
    ptrX: Math.round((l.ptrX + r.ptrX) * 0.5), ptrY: Math.round((l.ptrY + r.ptrY) * 0.5),
    ptrFlags: (l.ptrFlags | r.ptrFlags) >>> 0, vw: 360, vh: 640, touches: [],
  };
}

export class AlienRollbackSession {
  constructor(host, peerId = 0) {
    this.host = host; this.peerId = peerId; this.currentTick = 0; this.confirmedTick = 0;
    this.pruneFloor = 0; this.expiredGaps = 0; this.desynced = false; this._failedTick = Infinity;
    this.snapRing = new Array(RB_MAX_WINDOW).fill(null);
    this.snapTicks = new Uint32Array(RB_MAX_WINDOW); this.snapValid = new Uint8Array(RB_MAX_WINDOW);
    this.localRing = new Array(RB_MAX_WINDOW).fill(null); this.remotePredRing = new Array(RB_MAX_WINDOW).fill(null);
    this.remoteAuth = new Map(); this._pruneCursor = 0; this._lastPrunedAuth = sanitizeInput(null);
    this.highestRemoteTick = -1; this.lastKnownRemote = sanitizeInput(null);
    this.rollbackCount = 0; this.totalResimSteps = 0; this.maxResimSteps = 0;
    this.lastFrame = null; this.lastStateHash = 0; this._opChain = Promise.resolve();
  }
  _enqueue(fn) { const run = this._opChain.then(fn, fn); this._opChain = run.catch(() => {}); return run; }
  captureBootSnapshot() {
    const snap = this.host.snapshot();
    if (snap) { this.snapRing[0] = snap; this.snapTicks[0] = 0; this.snapValid[0] = 1; this.lastStateHash = hashBytes32(snap); }
  }
  stepLocal(localInput) { return this._enqueue(() => this._stepLocalImpl(localInput)); }
  async _stepLocalImpl(localInput) {
    const t = this.currentTick, slot = rbSlot(t), snap = this.host.snapshot();
    if (snap) { this.snapRing[slot] = snap; this.snapTicks[slot] = t >>> 0; this.snapValid[slot] = 1; }
    const clean = sanitizeInput(localInput); this.localRing[slot] = clean;
    const rem = this.remoteAuth.has(t) ? this.remoteAuth.get(t) : { ...this.lastKnownRemote, keysPressed: 0 };
    this.remotePredRing[slot] = rem;
    this.lastFrame = await this.host.stepAndRender(combinePeerInputs(clean, rem), 16667);
    this.currentTick = t + 1; this._advanceConfirmed(); this._pruneOldAuth();
    const after = this.host.snapshot(); if (after) this.lastStateHash = hashBytes32(after);
    return { tick: t, input: clean, frame: this.lastFrame };
  }
  receiveRemoteBundle(bundle) { return this._enqueue(() => this._receiveRemoteBundleImpl(bundle)); }
  async _receiveRemoteBundleImpl(bundle) {
    if (!Array.isArray(bundle) || !bundle.length) return 0;
    let earliest = -1;
    const minKeep = Math.max(0, this.currentTick - RB_MAX_WINDOW);
    for (let bi = 0; bi < Math.min(bundle.length, RB_MAX_WINDOW * 2); bi++) {
      const pkt = bundle[bi];
      if (!pkt || !Number.isInteger(pkt.tick) || pkt.tick < 0 || !pkt.input || typeof pkt.input !== 'object') continue;
      const t = pkt.tick; if (t < minKeep || t > this.currentTick + RB_MAX_WINDOW || this.remoteAuth.has(t)) continue;
      const clean = sanitizeInput(pkt.input);
      this.remoteAuth.set(t, clean);
      if (t > this.highestRemoteTick) { this.highestRemoteTick = t; this.lastKnownRemote = clean; }
      if (t < this.currentTick && !inputEqual(this.remotePredRing[rbSlot(t)], clean)) {
        if (earliest < 0 || t < earliest) earliest = t;
      }
    }
    this._pruneOldAuth();
    if (earliest < 0) { this._advanceConfirmed(); return 0; }
    const target = rbTargetClamped(this.confirmedTick, this.currentTick, earliest), tSlot = rbSlot(target), snap = this.snapRing[tSlot];
    if (!snap || !this.snapValid[tSlot] || this.snapTicks[tSlot] !== (target >>> 0) || this.host.restore(snap) !== 0) {
      this.desynced = true;
      if (target < this._failedTick) this._failedTick = target;
      this._advanceConfirmed();
      return 0;
    }
    let steps = 0, lastRem = this._lastPrunedAuth;
    for (let pt = target - 1; pt >= Math.max(0, target - RB_MAX_WINDOW); pt--) {
      if (this.remoteAuth.has(pt)) { lastRem = this.remoteAuth.get(pt); break; }
    }
    for (let rt = target; rt < this.currentTick; rt++) {
      const s = rbSlot(rt), curSnap = this.host.snapshot();
      if (curSnap) { this.snapRing[s] = curSnap; this.snapTicks[s] = rt >>> 0; this.snapValid[s] = 1; }
      const loc = this.localRing[s] || sanitizeInput(null);
      const rem = this.remoteAuth.has(rt) ? (lastRem = this.remoteAuth.get(rt)) : { ...lastRem, keysPressed: 0 };
      this.remotePredRing[s] = rem;
      const combined = combinePeerInputs(loc, rem);
      let usedFast = false;
      if (rt + 1 < this.currentTick && this.host.slabs && this.host.ex) {
        try {
          const ib = encodeAgin(combined), sl = this.host.slabs.ensure('rb_in', Math.max(128, ib.byteLength));
          new Uint8Array(this.host.ex.memory.buffer, sl.ptr, ib.byteLength).set(ib);
          usedFast = this.host.ex.ag_step(sl.ptr, ib.byteLength, 0, 0, 16667) >= 0;
        } catch (_) { usedFast = false; }
      }
      if (!usedFast) this.lastFrame = await this.host.stepAndRender(combined, 16667);
      steps++;
    }
    this.rollbackCount++; this.totalResimSteps += steps;
    if (steps > this.maxResimSteps) this.maxResimSteps = steps;
    this._advanceConfirmed(); this._pruneOldAuth();
    const after = this.host.snapshot(); if (after) this.lastStateHash = hashBytes32(after);
    return steps;
  }
  _advanceConfirmed() {
    while (this.confirmedTick < this.currentTick && this.confirmedTick < this._failedTick && this.remoteAuth.has(this.confirmedTick)) this.confirmedTick++;
  }
  _pruneOldAuth() {
    this.pruneFloor = this.currentTick > RB_MAX_WINDOW ? this.currentTick - RB_MAX_WINDOW : 0;
    while (this._pruneCursor < this.pruneFloor) {
      const k = this._pruneCursor++;
      const v = this.remoteAuth.get(k);
      if (v) { this._lastPrunedAuth = v; this.remoteAuth.delete(k); }
      else if (k >= this.confirmedTick) { this.expiredGaps++; this.desynced = true; }
    }
    if (this.remoteAuth.size > RB_MAX_WINDOW * 2) {
      for (const k of this.remoteAuth.keys()) if (k < this.pruneFloor) this.remoteAuth.delete(k);
    }
  }
}

export class SimulatedNetworkLink {
  constructor({ latencyTicks = 4, jitterTicks = 2, lossPct = 10, seed = 20261210 } = {}) {
    this.latencyTicks = latencyTicks; this.jitterTicks = jitterTicks; this.lossPct = lossPct;
    this.rng = seed >>> 0; this.queue = []; this.sentHistory = []; this.packetsSent = 0; this.packetsDropped = 0;
  }
  _nextRand() { this.rng = (Math.imul(this.rng, 1664525) + 1013904223) >>> 0; return (this.rng & 0xffff) / 65536; }
  send(tick, input, nowTick) {
    this.sentHistory.push({ tick, input });
    if (this.sentHistory.length > RB_MAX_WINDOW) this.sentHistory.shift();
    this.packetsSent++;
    if (this._nextRand() * 100 < this.lossPct) { this.packetsDropped++; return false; }
    const jit = this.jitterTicks > 0 ? Math.floor(this._nextRand() * (this.jitterTicks + 1)) : 0;
    const bundle = this.sentHistory.map((x) => ({ tick: x.tick, input: { ...x.input } }));
    this.queue.push({ deliverAt: nowTick + Math.max(0, this.latencyTicks) + jit, bundle });
    return true;
  }
  deliver(nowTick) {
    const ready = [], remain = [];
    for (const item of this.queue) (item.deliverAt <= nowTick ? ready.push(item.bundle) : remain.push(item));
    this.queue = remain; return ready;
  }
  flushAll() {
    const all = this.queue.map((x) => x.bundle); this.queue = [];
    if (this.sentHistory.length) all.push(this.sentHistory.slice(-RB_MAX_WINDOW));
    return all;
  }
}

export class AlienZeroServerWebRtcPeer {
  constructor(onBundle, onState) { this.pc = null; this.dc = null; this.onBundle = onBundle; this.onState = onState || (() => {}); }
  _bindChannel(dc) {
    this.dc = dc;
    dc.onopen = () => this.onState('P2P Connected (Zero-Server WebRTC)');
    dc.onclose = () => this.onState('P2P Closed');
    dc.onmessage = (ev) => {
      if (typeof ev.data !== 'string' || ev.data.length > 16384) return;
      try { const msg = JSON.parse(ev.data); if (Array.isArray(msg)) this.onBundle(msg); } catch (_) {}
    };
  }
  _waitIce() {
    return new Promise((resolve) => {
      if (!this.pc || this.pc.iceGatheringState === 'complete') return resolve();
      const done = () => { if (!this.pc || this.pc.iceGatheringState === 'complete') { this.pc?.removeEventListener('icegatheringstatechange', done); resolve(); } };
      this.pc.addEventListener('icegatheringstatechange', done); setTimeout(resolve, 1800);
    });
  }
  async createOfferToken() {
    this.pc = new RTCPeerConnection({ iceServers: [] });
    this._bindChannel(this.pc.createDataChannel('alien-rb', { ordered: false, maxRetransmits: 0 }));
    await this.pc.setLocalDescription(await this.pc.createOffer()); await this._waitIce();
    return btoa(JSON.stringify(this.pc.localDescription));
  }
  async acceptOfferAndCreateAnswer(offerToken) {
    this.pc = new RTCPeerConnection({ iceServers: [] });
    this.pc.ondatachannel = (ev) => this._bindChannel(ev.channel);
    await this.pc.setRemoteDescription(JSON.parse(atob(offerToken.trim())));
    await this.pc.setLocalDescription(await this.pc.createAnswer()); await this._waitIce();
    return btoa(JSON.stringify(this.pc.localDescription));
  }
  async acceptAnswer(answerToken) {
    if (!this.pc) throw new Error('Create offer first');
    await this.pc.setRemoteDescription(JSON.parse(atob(answerToken.trim())));
  }
  sendBundle(bundle) {
    if (this.dc?.readyState === 'open') { try { this.dc.send(JSON.stringify(bundle)); return true; } catch (_) {} }
    return false;
  }
}
