// examples/alienpic/playground/web/playground_share.mjs
// Thin browser CompressionStream/DecompressionStream wrapper around Pure-Alien pg_share_codec.aln.

import { pgB64uDecode, pgB64uEncode, pgCoreCall } from "./playground_core_bridge.mjs";
import { readStreamBounded } from "./playground_wasm_rt.mjs";

const TE = new TextEncoder();
const TD = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });

export const SHARE_MAX_DECODED_BYTES = 32768;

/** Bytes run through a deflate-raw (De)CompressionStream; more than SHARE_MAX_DECODED_BYTES of output throws. */
const deflateRaw = async (Ctor, bytes) => readStreamBounded(new Blob([bytes]).stream().pipeThrough(new Ctor("deflate-raw")),
  SHARE_MAX_DECODED_BYTES, `Decompressed share payload exceeds ${SHARE_MAX_DECODED_BYTES} B cap`);

/** Encode a validated workspace snapshot into a compact #pg1= / #pg1z= URL fragment. */
export async function encodeShareHash(snapshot) {
  const vr = pgCoreCall("share_validate", { raw: { v: 1, ...snapshot } });
  if (!vr.ok) throw new Error(vr.error);
  const rawBytes = TE.encode(vr.json);
  const deflated = await deflateRaw(globalThis.CompressionStream, rawBytes).catch(() => null); // else sent raw
  const useZ = Boolean(deflated && deflated.byteLength + 1 < rawBytes.byteLength);
  const fh = pgCoreCall("share_format_hash", { compressed: useZ, b64u: pgB64uEncode(useZ ? deflated : rawBytes) });
  if (!fh.ok) throw new Error(fh.error);
  return fh.hash;
}

/** Decode and strictly validate a #pg1= / #pg1z= URL fragment; returns null if absent. */
export async function decodeShareHash(hashStr) {
  if (typeof hashStr !== "string") return null;
  const ph = pgCoreCall("share_parse_hash", { hash: hashStr });
  if (!ph.ok) throw new Error(ph.error);
  if (!ph.present) return null;
  const rawBin = pgB64uDecode(ph.payload, SHARE_MAX_DECODED_BYTES);
  let jsonBytes = rawBin;
  if (ph.compressed) {
    if (typeof DecompressionStream !== "function") throw new Error("DecompressionStream unavailable for #pg1z link");
    jsonBytes = await deflateRaw(DecompressionStream, rawBin);
  }
  if (jsonBytes.byteLength > SHARE_MAX_DECODED_BYTES) throw new Error(`Decoded share payload exceeds ${SHARE_MAX_DECODED_BYTES} B cap`);
  const vr = pgCoreCall("share_validate", { raw: JSON.parse(TD.decode(jsonBytes)) });
  if (!vr.ok) throw new Error(vr.error);
  return vr.clean;
}
