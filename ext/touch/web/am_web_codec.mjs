import * as AM from "./am_web_protocol.mjs";
export { AM };
const Q4MIN = AM.AM_Q4_COORD_MIN, Q4MAX = AM.AM_Q4_COORD_MAX;
const q4 = (v, m = Q4MIN) => v >= m && v <= Q4MAX;
export const cl = (v, a, b) => (v > a ? (v < b ? v : b) : a);
export const nf = (v) => (v - v === 0 ? +v : 0);
const isI32 = (v) => typeof v === "number" && (v | 0) === v, fin = (v) => Math.round(nf(v));
export const viewCount = AM.amProfileViewCount, propIsI32 = AM.amProfilePropI32Admitted, propIsStr = AM.amProfilePropStrAdmitted;
export const evAdmitted = AM.amProfileEventAdmitted;
export const effAdmitted = AM.amProfileEffectAdmitted;
export const capMask = AM.amProfileCapMask;
export const evBindable = (p, k) => AM.amProfileEventBindable(p, p > 1 ? 12 : 0, k);
const R = { 3: [16, 4096], 4: [100, 900], 5: [0, Q4MAX], 6: [0, Q4MAX], 8: [0, 255], 10: [0, 1], 11: [0, 1], 12: [0, 1],
14: [0, 65535], 15: [0, 2], 17: [0, Q4MAX], 19: [0, 256], 20: [0, 1], 21: [0, 2], 22: [0, 7], 23: [16, 4096],
24: [Q4MIN, Q4MAX], 25: [Q4MIN, Q4MAX], 26: [-5760, 5760], 27: [0, 10000], 28: [0, 3], 29: [0, 2], 30: [0, 4], 31: [0, 4], 32: [0, 1] };
export const propValid = (p, id, v) => propIsI32(p, id) && isI32(v) && (!R[id] || (v >= R[id][0] && v <= R[id][1]));
export const isKindId = (s) => typeof s === "string" && /^[a-z0-9._-]{1,64}$/.test(s);
const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
export const utf8 = (s) => TE.encode(s), utf8Len = (s) => utf8(s).length;
export function capUtf8(s, n = 65535) { const b = utf8(s); if (b.length <= n) return s; while (n && (s = utf8Decode(b.subarray(0, n))) === null) n--; return s || ""; }
export function utf8Decode(b) { try { return TD.decode(b); } catch { return null; } }
export function trsInvert(w, h, tx, ty, rot, sc, px, py) {
const r = (rot / 16) * Math.PI / 180, s = sc / 256, c = Math.cos(r), n = Math.sin(r), dx = px - w / 2 - tx / 16, dy = py - h / 2 - ty / 16;
return s > 0 ? [w / 2 + (dx * c + dy * n) / s, h / 2 + (-dx * n + dy * c) / s] : [w / 2, h / 2];
}
export const cssTransform = (tx, ty, rot, sc) => `translate3d(${tx / 16}px, ${ty / 16}px, 0) rotate(${rot / 16}deg) scale(${sc / 256})`;
export function packVel(vx, vy) { const c = (v) => cl(fin(v), -32767, 32767) & 0xffff; return ((c(vx) << 16) | c(vy)) >>> 0; }
export class AmInvalid extends Error { constructor(m, st = -1) { super(m); this.status = st; } }
const fail = (m, st) => { throw new AmInvalid(m, st); };
export function reader(b, p = 0) {
const v = new DataView(b.buffer, b.byteOffset, b.length), at = (k) => { if (b.length - c.p < k) fail("tr"); c.p += k; return c.p - k; };
const c = { p, b, left: () => b.length - c.p, u8: () => b[at(1)], u16: () => v.getUint16(at(2), 1), u32: () => v.getUint32(at(4), 1),
i32: () => v.getInt32(at(4), 1), i64b: () => v.getBigInt64(at(8), 1), i64: () => Number(c.i64b()), u64: () => v.getBigUint64(at(8), 1),
bytes: (l) => b.subarray(at(l), c.p), str: (l) => utf8Decode(c.bytes(l)) ?? fail("utf8", -24) };
return c;
}
function writer(n) {
const b = new Uint8Array(n), v = new DataView(b.buffer), at = (k) => (w.p += k) - k;
const w = { b, p: 0, u8: (x) => (b[at(1)] = x), u16: (x) => v.setUint16(at(2), x, 1), u32: (x) => v.setUint32(at(4), x >>> 0, 1),
i32: (x) => v.setInt32(at(4), x | 0, 1), i64: (x) => v.setBigInt64(at(8), BigInt(x), 1), u64: (x) => v.setBigUint64(at(8), BigInt(x), 1),
bytes: (x) => b.set(x, at(x.length)) };
return w;
}
const header = (r, m) => { if (r.u32() !== m || r.u16() !== 1) fail("h"); };
const done = (r) => { if (r.left()) fail("t"); };
export function encodeEv(r) {
const s = utf8(r.str ?? ""), w = writer(44 + s.length);
if (s.length > 65535) fail("str_len");
w.u8(r.kind); w.u8(0); w.u16(s.length);
[r.target, r.handler, r.ts].forEach(w.u32);
w.i64(typeof r.arg0 === "bigint" ? r.arg0 : fin(r.arg0)); w.u32(r.arg1); w.i32(r.arg2);
[r.arg3, r.arg4, r.aux].forEach(w.u32);
w.bytes(s); return w.b;
}
export function encodeEvBatch(f, e, q, rs) {
const ps = rs.map(encodeEv), w = writer(ps.reduce((a, p) => a + p.length, 20));
w.u32(AM.AM_MAGIC_AMEV); w.u16(1); w.u16(f); [e, q, rs.length].forEach(w.u32); ps.forEach(w.bytes); return w.b;
}
const OPS = [, "id kind:8", "id", , "parent child", "id", "parent child index", "parent child index", "id prop:16 val:i",
"id prop:16 str:s", "id prop:16", "id ev:8 handler", "id x:i y:i w:i h:i",
"id list total first end itemH:i contentH:l origin:l restore:l scrollGen jump", "id target:l jump", "id target:l jump"];
const RD = { 8: "u8", 16: "u16", i: "i32", l: "i64", undefined: "u32" };
export function decodeAmbp(b, p) {
if (b.length < 20 || b.length > 4194304) fail("sz");
const r = reader(b); header(r, AM.AM_MAGIC_AMBP);
const flags = r.u16(), viewEpoch = r.u32(), frameSeq = r.u32(), n = r.u32(), ops = [];
if (flags & ~1 || n > 65536) fail("fl");
for (let i = 0; i < n; i++) {
const op = r.u8(), o = { op }, L = OPS[op];
if (op === 3) {
const d = r.u8(); if (d > 8) fail("pr");
o.entries = [];
for (let j = 0; j < d; j++) {
const e = { screen: r.u32(), root: r.u32(), pres: r.u8(), title: r.str(r.u16()) };
if (e.pres < 1 || e.pres > 3 || !e.root || o.entries.some((x) => x.screen === e.screen || x.root === e.root)) fail("pr");
o.entries.push(e);
}
} else if (!L) fail("op");
else for (const f of L.split(" ")) { const [k, t] = f.split(":"); o[k] = t === "s" ? r.str(r.u16()) : r[RD[t]](); }
const bad = {
1: o.kind >= viewCount(p), 4: !o.parent || !o.child || o.parent === o.child || o.index >= 65536,
8: !propValid(p, o.prop, o.val), 9: !propIsStr(p, o.prop), 10: !propIsI32(p, o.prop) && !propIsStr(p, o.prop),
11: !evBindable(p, o.ev), 12: !q4(o.x) || !q4(o.y) || !q4(o.w, 0) || !q4(o.h, 0),
13: o.total > 16777216 || o.itemH < 16 || o.itemH > 65536 || o.first > o.end || o.end > o.total || o.end - o.first > 256
|| o.contentH !== o.total * o.itemH || o.origin !== o.first * o.itemH || o.restore < 0 || o.restore > o.contentH || o.scrollGen >= 0xffffff00 || !o.list,
14: o.target < 0,
}[op === 6 || op === 7 ? 4 : op === 15 ? 14 : op];
if (bad || ("id" in o && !o.id && op !== 2)) fail(op);
ops.push(o);
}
done(r); return { flags, reset: (flags & 1) === 1, viewEpoch, frameSeq, ops };
}
export function decodeAmef(b) {
if (b.length < 16 || b.length > 262144) fail("sz");
const r = reader(b); header(r, AM.AM_MAGIC_AMEF);
const flags = r.u16(), codeEpoch = r.u32(), n = r.u32(), effects = [];
if (flags || n > 256) fail("fl");
for (let i = 0; i < n; i++) {
const id = r.u32(), kind = r.u8();
if (!id) fail("id");
if (r.u8()) fail("pad");
effects.push({ id, kind, payload: r.bytes(r.u16()).slice() });
}
done(r); return { codeEpoch, effects };
}
export function parseNativePayload(bytes) {
const b = typeof bytes === "string" ? utf8(bytes) : bytes, lf = b.indexOf(10), body = b.subarray(lf + 1);
if (lf < 0 || body.length > 8192 || body.includes(0)) return { status: -1 };
const bs = utf8Decode(body), sid = utf8Decode(b.subarray(0, lf));
return bs === null ? { status: -24 } : isKindId(sid) ? { status: 0, service: sid, body: bs } : { status: -1 };
}
export function decodeAmmq(b) {
const r = reader(b); header(r, AM.AM_MAGIC_AMMQ);
const q = { round: r.u16(), token: r.u64(), envGen: r.u32(), reqs: [] }, n = r.u32();
if (n > 512) fail("n");
for (let i = 0; i < n; i++) q.reqs.push({ id: r.u32(), font: r.u16(), weight: r.u16(), sizeQ4: r.i32(), maxWQ4: r.i32(), maxLines: r.u16(), text: r.str(r.u16()) });
done(r); return q;
}
export function encodeAmmr(round, token, envGen, res) {
const w = writer(24 + 12 * res.length);
w.u32(AM.AM_MAGIC_AMMR); w.u16(1); w.u16(round); w.u64(token); w.u32(envGen); w.u32(res.length);
for (const x of res) { w.u32(x.id); w.i32(x.w); w.i32(x.h); }
return w.b;
}
