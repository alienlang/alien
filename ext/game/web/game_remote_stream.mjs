// ext/game/web/game_remote_stream.mjs -- Thin WebCrypto Ed25519 AGMP1 remote stream verifier (parity with lib/game/agmp_remote.aln).
const TE = new TextEncoder();

function parseStrictU64(v) {
  const whole = typeof v === 'bigint' || Number.isSafeInteger(v) || (typeof v === 'string' && /^[0-9]{1,20}$/.test(v));
  const b = whole ? BigInt(v) : -1n;
  return b === BigInt.asUintN(64, b) ? b : null; // null if negative or longer than 64 bits
}

export function buildAgmp1CanonicalMsg(gameId, sessionId, seq, src) {
  const g = TE.encode(gameId), s = TE.encode(src), at = 10 + g.byteLength; // at: offset after game_id
  const out = new Uint8Array(at + 20 + s.byteLength), dv = new DataView(out.buffer);
  out.set(TE.encode('AGMP1\0')); dv.setUint32(6, g.byteLength, true); out.set(g, 10);
  dv.setBigUint64(at, sessionId, true); dv.setBigUint64(at + 8, seq, true); // both wrap to 64 bits
  dv.setUint32(at + 16, s.byteLength, true); out.set(s, at + 20);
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
