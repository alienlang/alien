// ext/game/web/game_rollback_net.mjs -- Thin rollback netcode & WebRTC P2P shell. Input merging, frame-sync
// rings and the confirmed/prune/desync state machine run in Pure-Alien (lib/game/rollback_session.aln
// inside alien_games_web_core.wasm); this shell owns JS input coercion, the host, snapshots and transport.
import * as hostMod from './alien_game_host.mjs';
const { encodeAgin } = hostMod;
// The rollback kernel has no JS twin: give a slow first core load a longer second try before failing closed.
const core = hostMod.webCore ?? await import('./game_share.mjs').then((m) => m.loadWebCoreWith({ timeoutMs: 15000 })).catch(() => null);
function wc() {
  if (typeof core?.ex?.ag_wc_rbs_init !== 'function') throw new Error('AlienGames rollback requires a current alien_games_web_core.wasm');
  return core;
}

export const RB_MAX_WINDOW = 16;
const RB_MAX_TICK = 0xfffffffe;
const ST_WORDS = 648; // rbs-words in lib/game/rollback_session.aln
const toU32 = (v) => (Number.isFinite(v) && v > 0 ? Math.min(0xffffffff, Math.floor(v)) >>> 0 : 0);

// webCore staging buffer layout: [session state | local or remote input | merged input].
const inPtr = (i) => wc().bufPtr + ST_WORDS * 4 + i * 20; // 5 words per record
const readInput = (w) => ({ keysDown: w[0] >>> 0, keysPressed: w[1] >>> 0, ptrX: w[2], ptrY: w[3], ptrFlags: w[4] >>> 0 });
const readAt = (p) => readInput(new Int32Array(core.ex.memory.buffer, p, 5));
export function sanitizeInput(raw) {
  const s = raw && typeof raw === 'object' ? raw : {}, px = Number(s.ptrX), py = Number(s.ptrY);
  return {
    keysDown: (s.keysDown | 0) >>> 0, keysPressed: (s.keysPressed | 0) >>> 0,
    ptrX: Number.isFinite(px) ? Math.round(Math.max(-1e6, Math.min(1e6, px))) : 180,
    ptrY: Number.isFinite(py) ? Math.round(Math.max(-1e6, Math.min(1e6, py))) : 480,
    ptrFlags: (s.ptrFlags | 0) >>> 0,
  };
}
function packInput(s) { // s is a sanitizeInput record, read from the caller exactly once
  const p = inPtr(0);
  new Int32Array(core.ex.memory.buffer, p, 5).set([s.keysDown, s.keysPressed, s.ptrX, s.ptrY, s.ptrFlags]);
  return p;
}
const mergedAt = (p) => ({ ...readAt(p), vw: 360, vh: 640, touches: [] });
// Stage a session state block, run one kernel step and copy the block back (synchronous, so peers never interleave).
function step(st, name, ...args) {
  const { ex, bufPtr } = wc();
  new Int32Array(ex.memory.buffer, bufPtr, ST_WORDS).set(st);
  const rc = ex[name](bufPtr, ...args);
  st.set(new Int32Array(ex.memory.buffer, bufPtr, ST_WORDS));
  return rc;
}

export function rbSlot(tick) { return wc().ex.ag_wc_rb_slot(toU32(tick) | 0) >>> 0; }
export function rbTargetClamped(confirmed, current, mispred) {
  return wc().ex.ag_wc_rb_target(toU32(confirmed) | 0, toU32(current) | 0, toU32(mispred) | 0) >>> 0;
}
export function hashBytes32(bytes) {
  if (!bytes || !bytes.length) return 0;
  const { ex, bufPtr, bufCap } = wc();
  if (bytes.length > bufCap) { let h = 0x811c9dc5; for (let i = 0; i < bytes.length; i++) h = Math.imul(h ^ bytes[i], 0x01000193) >>> 0; return h; }
  new Uint8Array(ex.memory.buffer, bufPtr, bytes.length).set(bytes);
  return ex.ag_wc_fnv1a(bufPtr, bytes.length) >>> 0;
}
export class AlienRollbackSession {
  constructor(host, peerId = 0) {
    this.host = host; this.peerId = peerId; this.st = new Int32Array(ST_WORDS); step(this.st, 'ag_wc_rbs_init');
    this.snapRing = new Array(RB_MAX_WINDOW).fill(null);
    this.snapTicks = new Uint32Array(RB_MAX_WINDOW); this.snapValid = new Uint8Array(RB_MAX_WINDOW);
    this.rollbackCount = 0; this.totalResimSteps = 0; this.maxResimSteps = 0;
    this.lastFrame = null; this.lastStateHash = 0; this._opChain = Promise.resolve();
  }
  get desynced() { return this.st[4] !== 0; }
  get highestRemoteTick() { return this.st[7] === -1 ? -1 : this.st[7] >>> 0; }
  get remoteAuth() { return { size: this.st[8] }; }
  get lastKnownRemote() { return readInput(this.st.subarray(9, 14)); }
  _enqueue(fn) { const run = this._opChain.then(fn, fn); this._opChain = run.catch(() => {}); return run; }
  _saveSnap(tick) {
    const slot = rbSlot(tick), snap = this.host.snapshot();
    if (snap) { this.snapRing[slot] = snap; this.snapTicks[slot] = tick >>> 0; this.snapValid[slot] = 1; }
    return snap;
  }
  _rehash() { const snap = this.host.snapshot(); if (snap) this.lastStateHash = hashBytes32(snap); }
  captureBootSnapshot() {
    const snap = this._saveSnap(0);
    if (snap) this.lastStateHash = hashBytes32(snap);
  }
  stepLocal(localInput) { return this._enqueue(() => this._stepLocalImpl(localInput)); }
  async _stepLocalImpl(localInput) {
    const t = this.currentTick;
    if (t >= RB_MAX_TICK) throw new RangeError('rollback tick space exhausted'); // before touching the snapshot ring
    this._saveSnap(t);
    const input = sanitizeInput(localInput);
    step(this.st, 'ag_wc_rbs_begin', packInput(input), inPtr(1));
    this.lastFrame = await this.host.stepAndRender(mergedAt(inPtr(1)), 16667);
    step(this.st, 'ag_wc_rbs_end');
    this._rehash();
    return { tick: t, input, frame: this.lastFrame };
  }
  receiveRemoteBundle(bundle) { return this._enqueue(() => this._receiveRemoteBundleImpl(bundle)); }
  async _receiveRemoteBundleImpl(bundle) {
    if (!Array.isArray(bundle) || !bundle.length) return 0;
    let earliest = -1;
    for (let bi = 0; bi < Math.min(bundle.length, RB_MAX_WINDOW * 2); bi++) {
      const pkt = bundle[bi];
      if (!pkt || !Number.isInteger(pkt.tick) || pkt.tick < 0 || pkt.tick > RB_MAX_TICK || !pkt.input || typeof pkt.input !== 'object') continue;
      const t = pkt.tick;
      let remote;
      try { remote = sanitizeInput(pkt.input); } catch (_) { continue; } // a hostile packet must not drop its bundle
      if (step(this.st, 'ag_wc_rbs_accept', t | 0, packInput(remote)) === 1 && (earliest < 0 || t < earliest)) earliest = t;
    }
    step(this.st, 'ag_wc_rbs_prune');
    if (earliest < 0) { step(this.st, 'ag_wc_rbs_advance'); return 0; }
    const target = rbTargetClamped(this.confirmedTick, this.currentTick, earliest), tSlot = rbSlot(target), snap = this.snapRing[tSlot];
    if (!snap || !this.snapValid[tSlot] || this.snapTicks[tSlot] !== (target >>> 0) || this.host.restore(snap) !== 0) {
      step(this.st, 'ag_wc_rbs_fail', target | 0);
      return 0;
    }
    step(this.st, 'ag_wc_rbs_rewind', target | 0);
    let steps = 0;
    for (let rt = target; rt < this.currentTick; rt++) {
      this._saveSnap(rt);
      step(this.st, 'ag_wc_rbs_resim', rt | 0, inPtr(1));
      const combined = mergedAt(inPtr(1));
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
    step(this.st, 'ag_wc_rbs_advance'); step(this.st, 'ag_wc_rbs_prune');
    this._rehash();
    return steps;
  }
}
// Unsigned 32-bit session counters stored in the state block.
for (const [name, i] of [['currentTick', 0], ['confirmedTick', 1], ['pruneFloor', 2], ['expiredGaps', 3], ['_pruneCursor', 6]]) {
  Object.defineProperty(AlienRollbackSession.prototype, name, { get() { return this.st[i] >>> 0; }, set(v) { this.st[i] = v; } });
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
