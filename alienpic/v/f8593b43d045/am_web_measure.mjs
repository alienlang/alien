import { AM, decodeAmmq, encodeAmmr } from "./am_web_codec.mjs";
export const AM_WEB_FONT_STACK = '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif';
export const fontCss = (q, w) => `${w} ${q / 16}px ${AM_WEB_FONT_STACK}`;
export const lineHQ4 = (q) => Math.ceil((q / 16) * 1.25 * 16);
export class TextMeasurer {
constructor({ ctx, segmenter } = {}) {
this.ctx = ctx;
this.seg = segmenter !== undefined ? segmenter : typeof Intl !== "undefined" && Intl.Segmenter ? new Intl.Segmenter(undefined, { granularity: "grapheme" }) : null;
this.recent = new Map(); this.pinned = new Map();
}
wq4(s) { return Math.ceil(this.ctx.measureText(s).width * 16); }
graphemes(s) { return this.seg ? Array.from(this.seg.segment(s), (x) => x.segment) : Array.from(s); }
wrap(text, q, w, maxW, maxL = 0) {
this.ctx.font = fontCss(q, w);
const no = maxW <= 0 || maxW >= AM.AM_Q4_COORD_MAX, ls = [];
for (const para of text.split("\n")) {
if (no || this.wq4(para) <= maxW) { ls.push(para); continue; }
let ln = "";
for (const tok of para.split(/(?=\s)|(?<=\s)(?=\S)/)) {
const c = ln + tok;
if (this.wq4(c) <= maxW) { ln = c; continue; }
if (ln.trim()) { ls.push(ln.trimEnd()); ln = ""; }
const t = ln + (tok.trim() ? tok : "");
if (!t) continue;
if (this.wq4(t) <= maxW) { ln = t; continue; }
for (const g of this.graphemes(t)) { if (ln && this.wq4(ln + g) > maxW) { ls.push(ln); ln = ""; } ln += g; }
}
ls.push(ln.trimEnd());
}
if (maxL > 0 && ls.length > maxL) ls.length = maxL;
const lh = lineHQ4(q);
return { lines: ls, wQ4: ls.reduce((m, l) => Math.max(m, this.wq4(l)), 0), hQ4: ls.length * lh, lineH: lh, maxWQ4: maxW, ckey: `${q}|${w}|${maxL}|${text}` };
}
measureAmmq(ammq, envGen) {
const q = decodeAmmq(ammq);
if (this.recent.size > 4096) this.recent.clear();
return encodeAmmr(q.round, q.token, envGen, q.reqs.map((r) => {
const p = this.wrap(r.text, r.sizeQ4, r.weight, r.maxWQ4, r.maxLines);
this.recent.set(p.ckey, p);
return { id: r.id, w: p.wQ4, h: p.hQ4 };
}));
}
planFor(id, text, q, w, maxL, fw) {
const k = `${q}|${w}|${maxL}|${text}`, pin = this.pinned.get(id);
if (pin && pin.ckey === k && pin.wQ4 <= fw) return pin;
const r = this.recent.get(k);
const plan = r && r.wQ4 <= fw && (r.maxWQ4 === fw || r.lines.length === 1) ? r : this.wrap(text, q, w, fw, maxL);
this.pinned.set(id, plan);
return plan;
}
unpin(id) { this.pinned.delete(id); }
clear() { this.recent.clear(); this.pinned.clear(); }
}
export function renderPlan(el, plan) {
el.textContent = plan.lines.map((l) => l || "\u200B").join("\n");
Object.assign(el.style, { whiteSpace: "pre", overflow: "hidden", lineHeight: plan.lineH / 16 + "px" });
}
export function watchMeasureEnv(onChange, { win = globalThis, doc = globalThis.document } = {}) {
let mq, on = 1;
const f = (why) => on && onChange(why), fn = () => f("fonts");
const arm = () => { mq = win.matchMedia?.(`(resolution: ${win.devicePixelRatio || 1}dppx)`); mq?.addEventListener("change", () => { arm(); f("dpr"); }, { once: true }); };
arm(); doc?.fonts?.ready?.then(fn); doc?.fonts?.addEventListener?.("loadingdone", fn);
return () => { on = 0; doc?.fonts?.removeEventListener?.("loadingdone", fn); };
}
