// ext/game/web/game_remote_stream.mjs -- Opt-in authenticated AGMP1 remote stream verifier.
// Enforces client-minted 64-bit client_session_id, strict monotonic seq > lastAcceptedSeq,
// game_id binding, <= 16 KiB source cap, and Ed25519 signature verification BEFORE compiling.

const TE = new TextEncoder();

export function buildAgmp1CanonicalMsg(gameId, sessionIdBigInt, seqBigInt, src) {
  const gBytes = TE.encode(gameId);
  const sBytes = TE.encode(src);
  const out = new Uint8Array(6 + 4 + gBytes.byteLength + 8 + 8 + 4 + sBytes.byteLength);
  const dv = new DataView(out.buffer);
  out[0] = 0x41; out[1] = 0x47; out[2] = 0x4D; out[3] = 0x50; out[4] = 0x31; out[5] = 0x00; // "AGMP1\0"
  let o = 6;
  dv.setUint32(o, gBytes.byteLength, true); o += 4;
  out.set(gBytes, o); o += gBytes.byteLength;
  dv.setBigUint64(o, BigInt.asUintN(64, sessionIdBigInt), true); o += 8;
  dv.setBigUint64(o, BigInt.asUintN(64, seqBigInt), true); o += 8;
  dv.setUint32(o, sBytes.byteLength, true); o += 4;
  out.set(sBytes, o);
  return out;
}

export class Agmp1StreamGate {
  constructor(gameId, cryptoKeyEd25519, sessionIdBigInt = null) {
    this.gameId = gameId;
    this.pubKey = cryptoKeyEd25519;
    if (sessionIdBigInt !== null) {
      this.clientSessionId = BigInt.asUintN(64, BigInt(sessionIdBigInt));
    } else {
      const r = new Uint8Array(8);
      globalThis.crypto.getRandomValues(r);
      this.clientSessionId = new DataView(r.buffer).getBigUint64(0, true);
    }
    this.lastAcceptedSeq = 0n;
  }

  async verifyEnvelope(env) {
    if (!env || typeof env !== 'object') return { ok: false, reason: 'malformed-envelope' };
    if (env.game_id !== this.gameId) return { ok: false, reason: 'game-id-mismatch' };
    if (typeof env.src !== 'string' || env.src.length === 0 || env.src.length > 16384) {
      return { ok: false, reason: 'src-size-limit' };
    }
    let sid, seq;
    try {
      sid = BigInt.asUintN(64, BigInt(env.session_id));
      seq = BigInt.asUintN(64, BigInt(env.seq));
    } catch (_) {
      return { ok: false, reason: 'bad-int64' };
    }
    if (sid !== this.clientSessionId) return { ok: false, reason: 'session-id-mismatch' };
    if (seq <= this.lastAcceptedSeq) return { ok: false, reason: 'replay-or-stale-seq' };
    const sig = env.sig instanceof Uint8Array ? env.sig : null;
    if (!sig || sig.byteLength !== 64) return { ok: false, reason: 'bad-sig-len' };
    if (!this.pubKey || !globalThis.crypto || !globalThis.crypto.subtle) {
      return { ok: false, reason: 'ed25519-unavailable' };
    }
    const msg = buildAgmp1CanonicalMsg(this.gameId, sid, seq, env.src);
    const valid = await globalThis.crypto.subtle.verify({ name: 'Ed25519' }, this.pubKey, sig, msg);
    if (!valid) return { ok: false, reason: 'invalid-ed25519-signature' };
    this.lastAcceptedSeq = seq;
    return { ok: true, seq, src: env.src };
  }
}
