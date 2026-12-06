// Test-only Alien-UI v1 conformance oracles mirroring the Wasm core: AMEV record validation and Q16 pinch math.
// Kept out of the shipped browser modules (none of them call these) so the 24 KiB core gzip budget holds.
import { AmInvalid, evAdmitted, reader, utf8Decode } from "../../ext/mobile/web/am_web_codec.mjs";
import { AM_Q4_COORD_MAX as Q4MAX, AM_Q4_COORD_MIN as Q4MIN } from "../../ext/mobile/web/am_web_protocol.mjs";

// Spec constant the generator does not emit: event ID 10 is a permanent hole in every wire profile.
export const PERMANENT_HOLE_FORBIDDEN = 10;
export const STR_EVENTS = new Set([4, 9, 18]);
const I59MIN = -(1n << 58n), I59MAX = (1n << 58n) - 1n;
const inQ4 = (v) => v >= Q4MIN && v <= Q4MAX;
const isI32 = (v) => Number.isInteger(v) && v >= -2147483648 && v <= 2147483647;
const fail = (m, st) => { throw new AmInvalid(m, st); };

// Frozen round(cos(k deg) * 65536), k = 0..90 (>= 0.0046 from rounding ties); checksum fails closed on drift.
export const COS_Q16 = Object.freeze(Array.from({ length: 91 }, (_, k) => Math.round(Math.cos((k * Math.PI) / 180) * 65536)));
if (COS_Q16.reduce((a, v, k) => a + v * (k + 1), 0) !== 126575869) throw new Error("COS_Q16 drift");
export function cosDeg(k) {
  if (k <= 90) return COS_Q16[k];
  if (k <= 180) return -COS_Q16[180 - k];
  if (k <= 270) return -COS_Q16[k - 180];
  return COS_Q16[360 - k];
}
export const sinDeg = (k) => cosDeg((k + 270) % 360);
const tdiv = (a, b) => a / b; // BigInt division truncates toward zero
const interp = (a, b, f) => a + Number(tdiv(BigInt(b - a) * BigInt(f), 16n));
export function rotQ16(rotQ4) {
  const a = ((rotQ4 % 5760) + 5760) % 5760, d = Math.floor(a / 16), f = a % 16, d1 = (d + 1) % 360;
  return { cos: interp(cosDeg(d), cosDeg(d1), f), sin: interp(sinDeg(d), sinDeg(d1), f) };
}
const clampB = (v, lo, hi) => (v < lo ? lo : v > hi ? hi : v);
export function pinchTranslateDelta(t0x, t0y, s0, rot0, scaleQ8, minS, maxS, f0x, f0y, dfx, dfy, wQ4, hQ4) {
  const B = BigInt;
  let lo = clampB(minS, 16, 4096), hi = clampB(maxS, 16, 4096);
  if (lo > hi) [lo, hi] = [hi, lo];
  const sEff = clampB(Number(tdiv(B(s0) * B(scaleQ8), 256n)), lo, hi);
  const ds = B(s0 - sEff), S0 = B(s0);
  const ux = tdiv(2n * S0 * B(dfx) + ds * (2n * B(f0x) - B(wQ4)), 256n);
  const uy = tdiv(2n * S0 * B(dfy) + ds * (2n * B(f0y) - B(hQ4)), 256n);
  const { cos, sin } = rotQ16(rot0), C = B(cos), S = B(sin);
  const dtx = Number(tdiv(ux * C - uy * S, 131072n)), dty = Number(tdiv(ux * S + uy * C, 131072n));
  return { s_eff: sEff, tx_q4: clampB(t0x + dtx, Q4MIN, Q4MAX), ty_q4: clampB(t0y + dty, Q4MIN, Q4MAX),
    dtx_q4: dtx, dty_q4: dty, cos_q16: cos, sin_q16: sin };
}
export function trsMap(w, h, txQ4, tyQ4, rotQ4, scaleQ8, x, y) {
  const r = (rotQ4 / 16) * Math.PI / 180, s = scaleQ8 / 256, c = Math.cos(r), n = Math.sin(r);
  const dx = (x - w / 2) * s, dy = (y - h / 2) * s;
  return [w / 2 + txQ4 / 16 + dx * c - dy * n, h / 2 + tyQ4 / 16 + dx * n + dy * c];
}

export const pinchFx = (u) => u | 0;

export const panVx = (u) => (u >>> 16) << 16 >> 16;
export const panVy = (u) => (u & 0xffff) << 16 >> 16;
export const rgba = (r, g, b, a) => ((r & 255) << 24) | ((g & 255) << 16) | ((b & 255) << 8) | (a & 255);


export function decodeEv(b, profile, off = 0) {
  try {
    const c = reader(b, off), k = c.u8(), pad = c.u8(), sl = c.u16();
    const r = { kind: k, target: c.u32(), handler: c.u32(), ts: c.u32() }, a0 = c.i64b();
    Object.assign(r, { arg0: Number(a0), arg1: c.u32(), arg2: c.i32(), arg3: c.u32(), arg4: c.u32(), aux: c.u32(), str: null });
    const tail = c.bytes(sl), str = STR_EVENTS.has(k);
    if (pad || !evAdmitted(profile, k) || a0 < I59MIN || a0 > I59MAX || (sl && !str) || (profile === 2 && sl > 4096)) fail("rec");
    const t = utf8Decode(tail) ?? fail("utf8", -24);
    if (str) r.str = t;
    if (k !== 1 && k !== 6 && r.aux) fail("aux");
    const a1 = r.arg1 | 0, live = r.target && r.handler, ph = r.arg4 <= 3;
    const ok = {
      1: r.arg0 >= 16 && r.arg0 <= 128 && a1 >= 0 && r.arg2 >= 0 && (r.arg3 | 0) >= 0 && (r.arg4 | 0) >= 0
        && r.aux >= 1 && r.aux < 0xffffff00 && !r.target && !r.handler,
      5: r.arg1 <= 1, 6: a1 >= 0,
      15: live && ph && r.arg0 >= 16 && r.arg0 <= 4096 && inQ4(a1) && inQ4(r.arg2),
      16: live && ph && inQ4(r.arg0) && inQ4(r.arg2),
      17: live && !r.arg1 && !r.arg4 && inQ4(r.arg0) && inQ4(r.arg2),
      18: live && !r.arg4 && isI32(r.arg0) && !t.includes("\0"),
    }[k];
    if (ok !== undefined && !ok) fail("args");
    return { status: 0, rec: r, next: c.p };
  } catch (e) {
    if (!(e instanceof AmInvalid)) throw e;
    return { status: e.status, rec: null, next: off };
  }
}

