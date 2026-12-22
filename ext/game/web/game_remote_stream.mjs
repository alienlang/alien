// ext/game/web/game_remote_stream.mjs -- Thin WebCrypto Ed25519 AGMP1 remote stream verifier (parity with lib/game/agmp_remote.aln).
const TE = new TextEncoder(), MAX_U64 = (1n << 64n) - 1n;

function parseStrictU64(v) {
  if (typeof v === 'bigint') return v >= 0n && v <= MAX_U64 ? v : null;
  if (typeof v === 'number') return Number.isSafeInteger(v) && v >= 0 ? BigInt(v) : null;
  if (typeof v === 'string' && /^[0-9]{1,20}$/.test(v)) { const b = BigInt(v); return b >= 0n && b <= MAX_U64 ? b : null; }
  return null;
}

export function buildAgmp1CanonicalMsg(gameId, sessionId, seq, src) {
  const g = TE.encode(gameId), s = TE.encode(src);
  const out = new Uint8Array(30 + g.byteLength + s.byteLength), dv = new DataView(out.buffer);
  out.set([0x41, 0x47, 0x4D, 0x50, 0x31, 0x00], 0);
  let o = 6;
  dv.setUint32(o, g.byteLength, true); o += 4; out.set(g, o); o += g.byteLength;
  dv.setBigUint64(o, BigInt.asUintN(64, sessionId), true); o += 8;
  dv.setBigUint64(o, BigInt.asUintN(64, seq), true); o += 8;
  dv.setUint32(o, s.byteLength, true); out.set(s, o + 4);
  return out;
}

export class Agmp1StreamGate {
  constructor(gameId, cryptoKeyEd25519, sessionIdBigInt = null) {
    this.gameId = gameId; this.pubKey = cryptoKeyEd25519; this.lastAcceptedSeq = 0n;
    if (sessionIdBigInt !== null) {
      const p = parseStrictU64(sessionIdBigInt);
      if (p === null || p === 0n) throw new RangeError('Agmp1StreamGate: sessionId must be a positive uint64');
      this.clientSessionId = p;
    } else {
      const r = new Uint8Array(8); let sid = 0n;
      while (sid === 0n) { globalThis.crypto.getRandomValues(r); sid = new DataView(r.buffer).getBigUint64(0, true); }
      this.clientSessionId = sid;
    }
  }
  async verifyEnvelope(env) {
    if (!env || typeof env !== 'object') return { ok: false, reason: 'malformed-envelope' };
    if (env.game_id !== this.gameId) return { ok: false, reason: 'game-id-mismatch' };
    if (typeof env.src !== 'string' || !env.src.length) return { ok: false, reason: 'src-size-limit' };
    const sb = TE.encode(env.src);
    if (!sb.byteLength || sb.byteLength > 16384) return { ok: false, reason: 'src-size-limit' };
    const sid = parseStrictU64(env.session_id), seq = parseStrictU64(env.seq);
    if (sid === null || seq === null) return { ok: false, reason: 'bad-int64' };
    if (sid === 0n || sid !== this.clientSessionId) return { ok: false, reason: 'session-id-mismatch' };
    if (seq <= this.lastAcceptedSeq) return { ok: false, reason: 'replay-or-stale-seq' };
    if (!(env.sig instanceof Uint8Array) || env.sig.byteLength !== 64) return { ok: false, reason: 'bad-sig-len' };
    if (!this.pubKey || !globalThis.crypto?.subtle) return { ok: false, reason: 'ed25519-unavailable' };
    let valid = false;
    try { valid = await globalThis.crypto.subtle.verify({ name: 'Ed25519' }, this.pubKey, env.sig, buildAgmp1CanonicalMsg(this.gameId, sid, seq, env.src)); }
    catch (_) { return { ok: false, reason: 'ed25519-verify-error' }; }
    if (!valid) return { ok: false, reason: 'invalid-ed25519-signature' };
    if (seq <= this.lastAcceptedSeq) return { ok: false, reason: 'replay-or-stale-seq' };
    this.lastAcceptedSeq = seq;
    return { ok: true, seq, src: env.src };
  }
}
