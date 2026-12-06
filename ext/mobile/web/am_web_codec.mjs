// Alien-UI v1 host codecs over the generated am_web_protocol.mjs IDs: profile admission, AMEV/AMBP/AMEF/AMMQ/AMMR, TRS (§2).
import * as AM from "./am_web_protocol.mjs";

export { AM };

const Q4MIN = AM.AM_Q4_COORD_MIN, Q4MAX = AM.AM_Q4_COORD_MAX;
const inQ4 = (v) => v >= Q4MIN && v <= Q4MAX;
const isI32 = (v) => Number.isInteger(v) && v >= -2147483648 && v <= 2147483647;

// Profile admission: generated predicates (NATIVE_EVENT binds at decode; the reconciler requires a NATIVE view).
export const viewCount = AM.amProfileViewCount, evAdmitted = AM.amProfileEventAdmitted, effAdmitted = AM.amProfileEffectAdmitted;
export const capMask = AM.amProfileCapMask, propIsI32 = AM.amProfilePropI32Admitted, propIsStr = AM.amProfilePropStrAdmitted;
export const evBindable = (p, k) => AM.amProfileEventBindable(p, p > 1 ? 12 : 0, k);
const RANGE = { 3: [16, 4096], 4: [100, 900], 5: [0, Q4MAX], 6: [0, Q4MAX], 8: [0, 255], 10: [0, 1], 11: [0, 1], 12: [0, 1],
  14: [0, 65535], 15: [0, 2], 17: [0, Q4MAX], 23: [16, 4096], 24: [Q4MIN, Q4MAX], 25: [Q4MIN, Q4MAX], 26: [-5760, 5760],
  27: [0, 10000], 28: [0, 3], 29: [0, 2] };
export const propValid = (p, id, v) => propIsI32(p, id) && isI32(v) && (!RANGE[id] || (v >= RANGE[id][0] && v <= RANGE[id][1]));
export const isKindId = (s) => typeof s === "string" && /^[a-z0-9._-]{1,64}$/.test(s);

const TE = new TextEncoder();
const TD = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
export const utf8 = (s) => TE.encode(s);
export function utf8Decode(b) {
  try { return TD.decode(b); } catch { return null; }
}
export const utf8Len = (s) => TE.encode(s).length;

export function trsInvert(w, h, txQ4, tyQ4, rotQ4, scaleQ8, px, py) {
  const r = (rotQ4 / 16) * Math.PI / 180, s = scaleQ8 / 256, c = Math.cos(r), n = Math.sin(r);
  const dx = px - w / 2 - txQ4 / 16, dy = py - h / 2 - tyQ4 / 16;
  return [w / 2 + (dx * c + dy * n) / s, h / 2 + (-dx * n + dy * c) / s];
}
export const cssTransform = (tx, ty, rot, sc) =>
  `translate3d(${tx / 16}px, ${ty / 16}px, 0) rotate(${rot / 16}deg) scale(${sc / 256})`;
export function packVel(vx, vy) {
  const c = (v) => Math.max(-32767, Math.min(32767, Math.round(v))) & 0xffff;
  return ((c(vx) << 16) | c(vy)) >>> 0;
}

export class AmInvalid extends Error {
  constructor(msg, status = -1) { super(msg); this.status = status; }
}
const fail = (m, st) => { throw new AmInvalid(m, st); };
export function reader(b, p = 0) {
  const v = new DataView(b.buffer, b.byteOffset, b.length);
  const at = (k) => { if (b.length - c.p < k) fail("truncated"); c.p += k; return c.p - k; };
  const c = { p, b, left: () => b.length - c.p,
    u8: () => b[at(1)], u16: () => v.getUint16(at(2), true), u32: () => v.getUint32(at(4), true),
    i32: () => v.getInt32(at(4), true), i64b: () => v.getBigInt64(at(8), true), i64: () => Number(c.i64b()),
    u64: () => v.getBigUint64(at(8), true), bytes: (l) => b.subarray(at(l), c.p),
    str: (l) => utf8Decode(c.bytes(l)) ?? fail("utf8", -24) };
  return c;
}
function writer(n) {
  const b = new Uint8Array(n), v = new DataView(b.buffer), w = { b, p: 0 };
  const at = (k) => (w.p += k) - k;
  Object.assign(w, { u8: (x) => (b[at(1)] = x), u16: (x) => v.setUint16(at(2), x, true), u32: (x) => v.setUint32(at(4), x >>> 0, true),
    i32: (x) => v.setInt32(at(4), x | 0, true), i64: (x) => v.setBigInt64(at(8), BigInt(x), true),
    u64: (x) => v.setBigUint64(at(8), BigInt(x), true), bytes: (x) => b.set(x, at(x.length)) });
  return w;
}
const header = (r, magic, what) => { if (r.u32() !== magic || r.u16() !== 1) fail(what + " header"); };
const done = (r, what) => { if (r.left()) fail(what + " trailing"); };

export function encodeEv(r) {
  const s = r.str == null ? new Uint8Array(0) : utf8(r.str), w = writer(44 + s.length);
  if (s.length > 65535) fail("str_len");
  [r.kind, 0].forEach(w.u8);
  w.u16(s.length);
  [r.target, r.handler, r.ts | 0].forEach(w.u32);
  w.i64(r.arg0 || 0);
  w.u32(r.arg1 || 0);
  w.i32(r.arg2 || 0);
  [r.arg3 || 0, r.arg4 || 0, r.aux || 0].forEach(w.u32);
  w.bytes(s);
  return w.b;
}
export function encodeEvBatch(flags, viewEpoch, frameSeq, recs) {
  const parts = recs.map(encodeEv), w = writer(parts.reduce((a, p) => a + p.length, 20));
  w.u32(AM.AM_MAGIC_AMEV);
  w.u16(1);
  w.u16(flags);
  [viewEpoch, frameSeq, recs.length].forEach(w.u32);
  parts.forEach(w.bytes);
  return w.b;
}

const OPS = [, "id kind:8", "id", , "parent child", "id", "parent child index", "parent child index", "id prop:16 val:i",
  "id prop:16 str:s", "id prop:16", "id ev:8 handler", "id x:i y:i w:i h:i",
  "id list total first end itemH:i contentH:l origin:l restore:l scrollGen jump", "id target:l jump", "id target:l jump"];
const RD = { 8: "u8", 16: "u16", i: "i32", l: "i64", undefined: "u32" };
export function decodeAmbp(b, profile) {
  if (b.length < 20 || b.length > 4194304) fail("ambp size");
  const r = reader(b);
  header(r, AM.AM_MAGIC_AMBP, "ambp");
  const flags = r.u16(), viewEpoch = r.u32(), frameSeq = r.u32(), n = r.u32(), ops = [];
  if (flags & ~1 || n > 65536) fail("ambp flags");
  for (let i = 0; i < n; i++) {
    const op = r.u8(), o = { op }, L = OPS[op];
    if (op === 3) {
      const d = r.u8();
      o.entries = [];
      for (let j = 0; j < d; j++) {
        const e = { screen: r.u32(), root: r.u32(), pres: r.u8() };
        e.title = r.str(r.u16());
        if (d > 8 || e.pres < 1 || e.pres > 3 || !e.root || o.entries.some((x) => x.screen === e.screen || x.root === e.root)) fail("present");
        o.entries.push(e);
      }
    } else if (!L) fail("opcode");
    else for (const f of L.split(" ")) { const [k, t] = f.split(":"); o[k] = t === "s" ? r.str(r.u16()) : r[RD[t]](); }
    const bad = {
      1: o.kind >= viewCount(profile), 2: false, 3: false,
      4: !o.parent || !o.child || o.parent === o.child || o.index >= 65536,
      8: !propValid(profile, o.prop, o.val), 9: !propIsStr(profile, o.prop), 10: !propIsI32(profile, o.prop) && !propIsStr(profile, o.prop),
      11: !evBindable(profile, o.ev), 12: !inQ4(o.x) || !inQ4(o.y) || o.w < 0 || o.h < 0,
      13: o.total > 16777216 || o.itemH < 16 || o.itemH > 65536 || o.first > o.end || o.end > o.total || o.end - o.first > 256
        || o.contentH !== o.total * o.itemH || o.origin !== o.first * o.itemH || o.restore < 0 || o.restore > o.contentH
        || o.scrollGen >= 0xffffff00 || !o.list,
      14: o.target < 0,
    }[op === 6 || op === 7 ? 4 : op === 15 ? 14 : op];
    if (bad || ("id" in o && !o.id && op !== 2)) fail("ambp op " + op);
    ops.push(o);
  }
  done(r, "ambp");
  return { flags, reset: (flags & 1) === 1, viewEpoch, frameSeq, ops };
}

export function decodeAmef(b) {
  if (b.length < 16 || b.length > 262144) fail("amef size");
  const r = reader(b);
  header(r, AM.AM_MAGIC_AMEF, "amef");
  const flags = r.u16(), codeEpoch = r.u32(), n = r.u32(), effects = [];
  if (flags || n > 256) fail("amef count");
  for (let i = 0; i < n; i++) {
    const id = r.u32(), kind = r.u8();
    if (r.u8()) fail("amef pad");
    effects.push({ id, kind, payload: r.bytes(r.u16()).slice() });
  }
  done(r, "amef");
  return { codeEpoch, effects };
}
export function parseNativePayload(bytes) {
  const b = typeof bytes === "string" ? utf8(bytes) : bytes, lf = b.indexOf(10), body = b.subarray(lf + 1);
  if (lf < 0 || body.length > 8192 || body.includes(0)) return { status: -1 };
  const bs = utf8Decode(body), sid = utf8Decode(b.subarray(0, lf));
  if (bs === null) return { status: -24 };
  return isKindId(sid) ? { status: 0, service: sid, body: bs } : { status: -1 };
}
export function decodeAmmq(b) {
  const r = reader(b);
  header(r, AM.AM_MAGIC_AMMQ, "ammq");
  const q = { round: r.u16(), token: r.u64(), envGen: r.u32(), reqs: [] }, n = r.u32();
  if (n > 512) fail("ammq count");
  for (let i = 0; i < n; i++) {
    const m = { id: r.u32(), font: r.u16(), weight: r.u16(), sizeQ4: r.i32(), maxWQ4: r.i32(), maxLines: r.u16() };
    m.text = r.str(r.u16());
    q.reqs.push(m);
  }
  done(r, "ammq");
  return q;
}
export function encodeAmmr(round, token, envGen, res) {
  const w = writer(24 + 12 * res.length);
  w.u32(AM.AM_MAGIC_AMMR);
  [1, round].forEach(w.u16);
  w.u64(token);
  [envGen, res.length].forEach(w.u32);
  for (const x of res) { w.u32(x.id); w.i32(x.w); w.i32(x.h); }
  return w.b;
}
