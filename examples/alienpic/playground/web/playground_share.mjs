// examples/alienpic/playground/web/playground_share.mjs
// Thin browser CompressionStream/DecompressionStream wrapper around Pure-Alien pg_share_codec.aln.

import { pgB64uDecode, pgB64uEncode, pgCoreCall } from "./playground_core_bridge.mjs";

const TE = new TextEncoder();
const TD = new TextDecoder("utf-8", { fatal: true });

export const SHARE_MAX_HASH_CHARS = 24576;
export const SHARE_MAX_DECODED_BYTES = 32768;
export const SHARE_MAX_FIELD_BYTES = Object.freeze({ ui: 28672, backend: 8192, aql: 4096, wh: 4096, ml: 4096 });

async function transformStreamBounded(Ctor, bytes, maxOutBytes, throwOnCap) {
  let s, writer, reader;
  try {
    s = new Ctor("deflate-raw");
    writer = s.writable.getWriter();
    reader = s.readable.getReader();
  } catch (err) {
    if (throwOnCap) throw err;
    return null;
  }
  let writeErr = null;
  const writeP = writer.write(bytes).then(() => writer.close()).catch((e) => { writeErr = e; });
  const chunks = [];
  let total = 0;
  try {
    for (;;) {
      const { value, done } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > maxOutBytes) {
        try { await reader.cancel(); } catch { /* ignore */ }
        await writeP;
        if (throwOnCap) throw new Error(`Decompressed share payload exceeds ${maxOutBytes} B cap`);
        return null;
      }
      chunks.push(value);
    }
    await writeP;
    if (writeErr) {
      if (throwOnCap) throw writeErr;
      return null;
    }
  } catch (err) {
    try { await reader.cancel(); } catch { /* ignore */ }
    await writeP;
    if (throwOnCap) throw err;
    return null;
  }
  const out = new Uint8Array(total);
  let off = 0;
  for (const c of chunks) { out.set(c, off); off += c.byteLength; }
  return out;
}

/** Encode a validated workspace snapshot into a compact `#pg1=` or `#pg1z=` URL fragment. */
export async function encodeShareHash(snapshot) {
  const vr = pgCoreCall("share_validate", { raw: { v: 1, ...snapshot } });
  if (!vr.ok) throw new Error(vr.error);
  const rawBytes = TE.encode(vr.json);
  const deflated = typeof CompressionStream === "function"
    ? await transformStreamBounded(CompressionStream, rawBytes, SHARE_MAX_DECODED_BYTES, false)
    : null;
  const useZ = Boolean(deflated && deflated.byteLength + 1 < rawBytes.byteLength);
  const b64u = pgB64uEncode(useZ ? deflated : rawBytes);
  const fh = pgCoreCall("share_format_hash", { compressed: useZ, b64u });
  if (!fh.ok) throw new Error(fh.error);
  return fh.hash;
}

/** Decode and strictly validate a `#pg1=` or `#pg1z=` URL fragment; returns null if absent. */
export async function decodeShareHash(hashStr) {
  if (typeof hashStr !== "string") return null;
  const ph = pgCoreCall("share_parse_hash", { hash: hashStr });
  if (!ph.ok) throw new Error(ph.error);
  if (!ph.present) return null;
  const rawBin = pgB64uDecode(ph.payload, SHARE_MAX_DECODED_BYTES);
  let jsonBytes = rawBin;
  if (ph.compressed) {
    if (typeof DecompressionStream !== "function") throw new Error("DecompressionStream unavailable for #pg1z link");
    jsonBytes = await transformStreamBounded(DecompressionStream, rawBin, SHARE_MAX_DECODED_BYTES, true);
  }
  if (jsonBytes.byteLength > SHARE_MAX_DECODED_BYTES) {
    throw new Error(`Decoded share payload exceeds ${SHARE_MAX_DECODED_BYTES} B cap`);
  }
  const vr = pgCoreCall("share_validate", { raw: JSON.parse(TD.decode(jsonBytes)) });
  if (!vr.ok) throw new Error(vr.error);
  return vr.clean;
}
