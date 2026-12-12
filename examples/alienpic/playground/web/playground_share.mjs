// examples/alienpic/playground/web/playground_share.mjs
// Zero-server, CSP & Trusted-Types safe workspace permalink codec (#pg1= / #pg1z=).
// Strictly bounded (<=32 KiB decoded UTF-8 JSON, <=24 KiB hash, zip-bomb stream cap),
// schema-validated (allowlisted tabs & keys only), and read-only on decode (never executes or mutates storage).

const TE = new TextEncoder();
const TD = new TextDecoder("utf-8", { fatal: true });

export const SHARE_MAX_HASH_CHARS = 24576;
export const SHARE_MAX_DECODED_BYTES = 32768;
export const SHARE_MAX_FIELD_BYTES = Object.freeze({
  ui: 28672,
  backend: 8192,
  aql: 4096,
  wh: 4096,
  ml: 4096,
});

const ALLOWED_TABS = new Set(["ui", "backend", "aql", "wh", "ml"]);
const ALLOWED_WS_MODES = new Set(["playground", "split", "os"]);
const ALLOWED_KEYS = new Set(["v", "tab", "ws", "ui", "backend", "aql", "wh", "ml"]);

function bytesToBase64Url(bytes) {
  let bin = "";
  const chunk = 0x4000;
  for (let i = 0; i < bytes.length; i += chunk) {
    bin += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

function base64UrlToBytes(b64u, maxBytes) {
  if (typeof b64u !== "string" || b64u.length === 0 || (b64u.length % 4) === 1 || !/^[A-Za-z0-9_-]+$/.test(b64u)) {
    throw new Error("Invalid base64url share payload");
  }
  const pad = (4 - (b64u.length % 4)) % 4;
  const std = b64u.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat(pad);
  const estLen = Math.floor((std.length * 3) / 4);
  if (estLen > maxBytes + 4) {
    throw new Error(`Share payload exceeds cap (${estLen} > ${maxBytes})`);
  }
  const bin = atob(std);
  if (bin.length > maxBytes) {
    throw new Error(`Share payload exceeds cap (${bin.length} > ${maxBytes})`);
  }
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

async function deflateRawBounded(bytes) {
  if (typeof CompressionStream !== "function") return null;
  try {
    const cs = new CompressionStream("deflate-raw");
    const writer = cs.writable.getWriter();
    let writeErr = null;
    const writeP = writer.write(bytes).then(() => writer.close()).catch((e) => { writeErr = e; });
    const reader = cs.readable.getReader();
    const chunks = [];
    let total = 0;
    while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > SHARE_MAX_DECODED_BYTES) {
        try { await reader.cancel(); } catch { /* ignore */ }
        await writeP;
        return null;
      }
      chunks.push(value);
    }
    await writeP;
    if (writeErr) return null;
    const out = new Uint8Array(total);
    let off = 0;
    for (const c of chunks) { out.set(c, off); off += c.byteLength; }
    return out;
  } catch {
    return null;
  }
}

async function inflateRawBounded(bytes, maxOutBytes) {
  if (typeof DecompressionStream !== "function") {
    throw new Error("DecompressionStream unavailable for #pg1z link");
  }
  const ds = new DecompressionStream("deflate-raw");
  const writer = ds.writable.getWriter();
  let writeErr = null;
  const writeP = writer.write(bytes).then(() => writer.close()).catch((e) => { writeErr = e; });
  const reader = ds.readable.getReader();
  const chunks = [];
  let total = 0;
  try {
    while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > maxOutBytes) {
        try { await reader.cancel(); } catch { /* ignore */ }
        await writeP;
        throw new Error(`Decompressed share payload exceeds ${maxOutBytes} B cap`);
      }
      chunks.push(value);
    }
    await writeP;
    if (writeErr) throw writeErr;
  } catch (err) {
    try { await reader.cancel(); } catch { /* ignore */ }
    await writeP;
    throw err;
  }
  const out = new Uint8Array(total);
  let off = 0;
  for (const c of chunks) { out.set(c, off); off += c.byteLength; }
  return out;
}

function validateSnapshotObject(raw) {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) {
    throw new Error("Share payload must be a JSON object");
  }
  for (const k of Object.keys(raw)) {
    if (!ALLOWED_KEYS.has(k)) throw new Error(`Unknown share key rejected: ${k}`);
  }
  if (raw.v !== 1) throw new Error(`Unsupported share schema version: ${raw.v}`);
  const clean = { v: 1 };
  if (raw.tab !== undefined) {
    if (typeof raw.tab !== "string" || !ALLOWED_TABS.has(raw.tab)) {
      throw new Error(`Invalid share tab: ${raw.tab}`);
    }
    clean.tab = raw.tab;
  }
  if (raw.ws !== undefined) {
    if (typeof raw.ws !== "string" || !ALLOWED_WS_MODES.has(raw.ws)) {
      throw new Error(`Invalid share workspace mode: ${raw.ws}`);
    }
    clean.ws = raw.ws;
  }
  for (const field of ["ui", "backend", "aql", "wh", "ml"]) {
    if (Object.prototype.hasOwnProperty.call(raw, field) && raw[field] !== undefined) {
      if (typeof raw[field] !== "string") {
        throw new Error(`Share field ${field} must be a string`);
      }
      const blen = TE.encode(raw[field]).byteLength;
      if (blen > SHARE_MAX_FIELD_BYTES[field]) {
        throw new Error(`Share field ${field} exceeds ${SHARE_MAX_FIELD_BYTES[field]} B cap`);
      }
      clean[field] = raw[field];
    }
  }
  return clean;
}

/** Encode a validated workspace snapshot into a compact `#pg1=` or `#pg1z=` URL fragment. */
export async function encodeShareHash(snapshot) {
  const clean = validateSnapshotObject({ v: 1, ...snapshot });
  const rawBytes = TE.encode(JSON.stringify(clean));
  if (rawBytes.byteLength > SHARE_MAX_DECODED_BYTES) {
    throw new Error(`Workspace snapshot exceeds ${SHARE_MAX_DECODED_BYTES} B share cap`);
  }
  const deflated = await deflateRawBounded(rawBytes);
  const useZ = deflated && deflated.byteLength + 1 < rawBytes.byteLength;
  const hash = useZ ? `#pg1z=${bytesToBase64Url(deflated)}` : `#pg1=${bytesToBase64Url(rawBytes)}`;
  if (hash.length > SHARE_MAX_HASH_CHARS) {
    throw new Error(`Encoded share hash exceeds ${SHARE_MAX_HASH_CHARS} char cap`);
  }
  return hash;
}

/** Decode and strictly validate a `#pg1=` or `#pg1z=` URL fragment; returns null if absent. */
export async function decodeShareHash(hashStr) {
  if (typeof hashStr !== "string") return null;
  const trimmed = hashStr.trim();
  if (!trimmed.startsWith("#pg1=") && !trimmed.startsWith("#pg1z=")) return null;
  if (trimmed.length > SHARE_MAX_HASH_CHARS) {
    throw new Error(`Share hash exceeds ${SHARE_MAX_HASH_CHARS} char cap`);
  }
  const compressed = trimmed.startsWith("#pg1z=");
  const payload = trimmed.slice(compressed ? 6 : 5);
  const rawBin = base64UrlToBytes(payload, SHARE_MAX_DECODED_BYTES);
  const jsonBytes = compressed ? await inflateRawBounded(rawBin, SHARE_MAX_DECODED_BYTES) : rawBin;
  if (jsonBytes.byteLength > SHARE_MAX_DECODED_BYTES) {
    throw new Error(`Decoded share payload exceeds ${SHARE_MAX_DECODED_BYTES} B cap`);
  }
  const parsed = JSON.parse(TD.decode(jsonBytes));
  return validateSnapshotObject(parsed);
}
