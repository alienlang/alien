// ext/game/web/game_remote_stream.mjs -- Opt-in authenticated AGMP1 remote stream verifier.
// Enforces client-minted 64-bit client_session_id, strict monotonic seq > lastAcceptedSeq,
// game_id binding, <= 16 KiB source cap, and Ed25519 signature verification BEFORE compiling.

const TE = new TextEncoder();
const MAX_U64 = (1n << 64n) - 1n;

function parseStrictU64(val) {
  if (typeof val === 'bigint') {
    return (val >= 0n && val <= MAX_U64) ? val : null;
  }
  if (typeof val === 'number') {
    if (!Number.isSafeInteger(val) || val < 0) return null;
    return BigInt(val);
  }
  if (typeof val === 'string') {
    if (!/^[0-9]{1,20}$/.test(val)) return null;
    const b = BigInt(val);
    return (b >= 0n && b <= MAX_U64) ? b : null;
  }
  return null;
}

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
      const parsed = parseStrictU64(sessionIdBigInt);
      if (parsed === null || parsed === 0n) {
        throw new RangeError('Agmp1StreamGate: sessionId must be a positive uint64');
      }
      this.clientSessionId = parsed;
    } else {
      const r = new Uint8Array(8);
      let sid = 0n;
      while (sid === 0n) {
        globalThis.crypto.getRandomValues(r);
        sid = new DataView(r.buffer).getBigUint64(0, true);
      }
      this.clientSessionId = sid;
    }
    this.lastAcceptedSeq = 0n;
  }

  async verifyEnvelope(env) {
    if (!env || typeof env !== 'object') return { ok: false, reason: 'malformed-envelope' };
    if (env.game_id !== this.gameId) return { ok: false, reason: 'game-id-mismatch' };
    if (typeof env.src !== 'string' || env.src.length === 0) {
      return { ok: false, reason: 'src-size-limit' };
    }
    const srcBytes = TE.encode(env.src);
    if (srcBytes.byteLength === 0 || srcBytes.byteLength > 16384) {
      return { ok: false, reason: 'src-size-limit' };
    }
    const sid = parseStrictU64(env.session_id);
    const seq = parseStrictU64(env.seq);
    if (sid === null || seq === null) {
      return { ok: false, reason: 'bad-int64' };
    }
    if (sid === 0n || sid !== this.clientSessionId) return { ok: false, reason: 'session-id-mismatch' };
    if (seq <= this.lastAcceptedSeq) return { ok: false, reason: 'replay-or-stale-seq' };
    const sig = env.sig instanceof Uint8Array ? env.sig : null;
    if (!sig || sig.byteLength !== 64) return { ok: false, reason: 'bad-sig-len' };
    if (!this.pubKey || !globalThis.crypto || !globalThis.crypto.subtle) {
      return { ok: false, reason: 'ed25519-unavailable' };
    }
    const msg = buildAgmp1CanonicalMsg(this.gameId, sid, seq, env.src);
    let valid = false;
    try {
      valid = await globalThis.crypto.subtle.verify({ name: 'Ed25519' }, this.pubKey, sig, msg);
    } catch (_) {
      return { ok: false, reason: 'ed25519-verify-error' };
    }
    if (!valid) return { ok: false, reason: 'invalid-ed25519-signature' };
    // Atomic post-await re-check prevents concurrent duplicate replay & out-of-order watermark rollback.
    if (seq <= this.lastAcceptedSeq) return { ok: false, reason: 'replay-or-stale-seq' };
    this.lastAcceptedSeq = seq;
    return { ok: true, seq, src: env.src };
  }
}
