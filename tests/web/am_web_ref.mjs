// Thin test-only AMEV wire decoder helper for slice_w_host_test.aln / slice_w_host_shim.mjs FakeCore (pure Q16/TRS oracles moved to am_web_ref_test.aln).
import { AmInvalid, evAdmitted, reader, utf8Decode } from "../../ext/touch/web/am_web_codec.mjs";
import { AM_Q4_COORD_MAX as Q4MAX, AM_Q4_COORD_MIN as Q4MIN } from "../../ext/touch/web/am_web_protocol.mjs";

export const PERMANENT_HOLE_FORBIDDEN = 10;
export const STR_EVENTS = new Set([4, 9, 18]);
const I59MIN = -(1n << 58n), I59MAX = (1n << 58n) - 1n;
const inQ4 = (v) => v >= Q4MIN && v <= Q4MAX;
const isI32 = (v) => Number.isInteger(v) && v >= -2147483648 && v <= 2147483647;
const fail = (m, st) => { throw new AmInvalid(m, st); };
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
  } catch (e) { if (!(e instanceof AmInvalid)) throw e; return { status: e.status, rec: null, next: off }; }
}
