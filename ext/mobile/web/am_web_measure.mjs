// Host text measurement (§4.3.1): Canvas widths, grapheme wrap, Q4 ceil, pinned plans, env watchers.
import { AM, decodeAmmq, encodeAmmr } from "./am_web_codec.mjs";

export const AM_WEB_FONT_STACK = '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif';
export const fontCss = (sizeQ4, weight) => `${weight} ${sizeQ4 / 16}px ${AM_WEB_FONT_STACK}`;
export const lineHQ4 = (sizeQ4) => Math.ceil((sizeQ4 / 16) * 1.25 * 16);
export class TextMeasurer {
  constructor({ ctx, segmenter } = {}) {
    this.ctx = ctx;
    this.seg = segmenter !== undefined ? segmenter
      : typeof Intl !== "undefined" && Intl.Segmenter ? new Intl.Segmenter(undefined, { granularity: "grapheme" }) : null;
    this.recent = new Map(); // content key -> latest AMMQ plan
    this.pinned = new Map(); // node_id -> plan while mounted
  }
  wq4(s) { return Math.ceil(this.ctx.measureText(s).width * 16); }
  graphemes(s) { return this.seg ? Array.from(this.seg.segment(s), (x) => x.segment) : Array.from(s); }
  wrap(text, sizeQ4, weight, maxWQ4, maxLines = 0) {
    this.ctx.font = fontCss(sizeQ4, weight);
    const noWrap = maxWQ4 <= 0 || maxWQ4 >= AM.AM_Q4_COORD_MAX, lines = [];
    for (const para of text.split("\n")) {
      if (noWrap || this.wq4(para) <= maxWQ4) { lines.push(para); continue; }
      let line = "";
      for (const tok of para.split(/(?=\s)|(?<=\s)(?=\S)/)) {
        const cand = line + tok;
        if (this.wq4(cand) <= maxWQ4) { line = cand; continue; }
        if (line.trim()) { lines.push(line.trimEnd()); line = ""; }
        const t = line + (tok.trim() ? tok : "");
        if (!t) continue;
        if (this.wq4(t) <= maxWQ4) { line = t; continue; }
        for (const g of this.graphemes(t)) {
          if (line && this.wq4(line + g) > maxWQ4) { lines.push(line); line = ""; }
          line += g;
        }
      }
      lines.push(line.trimEnd());
    }
    if (maxLines > 0 && lines.length > maxLines) lines.length = maxLines;
    const lh = lineHQ4(sizeQ4);
    return { lines, wQ4: lines.reduce((m, l) => Math.max(m, this.wq4(l)), 0), hQ4: lines.length * lh, lineH: lh,
      maxWQ4, ckey: ckey(text, sizeQ4, weight, maxLines) };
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
  planFor(id, text, sizeQ4, weight, maxLines, frameWQ4) {
    const k = ckey(text, sizeQ4, weight, maxLines), pin = this.pinned.get(id);
    if (pin && pin.ckey === k && pin.wQ4 <= frameWQ4) return pin;
    const r = this.recent.get(k);
    const plan = r && r.wQ4 <= frameWQ4 && (r.maxWQ4 === frameWQ4 || r.lines.length === 1) ? r
      : this.wrap(text, sizeQ4, weight, frameWQ4, maxLines);
    this.pinned.set(id, plan);
    return plan;
  }
  unpin(id) { this.pinned.delete(id); }
  clear() { this.recent.clear(); this.pinned.clear(); }
}
const ckey = (t, s, w, m) => `${s}|${w}|${m}|${t}`;
export function renderPlan(el, plan) {
  el.textContent = plan.lines.map((l) => l || "\u200B").join("\n");
  Object.assign(el.style, { whiteSpace: "pre", overflow: "hidden", lineHeight: plan.lineH / 16 + "px" });
}
// document.fonts (ready + loadingdone) and a re-armed DPR matchMedia; returns a disposer.
export function watchMeasureEnv(onChange, { win = globalThis, doc = globalThis.document } = {}) {
  let mq, alive = true;
  const fire = (why) => alive && onChange(why), fonts = () => fire("fonts");
  const arm = () => {
    mq = win.matchMedia?.(`(resolution: ${win.devicePixelRatio || 1}dppx)`);
    mq?.addEventListener("change", () => { arm(); fire("dpr"); }, { once: true });
  };
  arm();
  doc?.fonts?.ready?.then(fonts);
  doc?.fonts?.addEventListener?.("loadingdone", fonts);
  return () => { alive = false; doc?.fonts?.removeEventListener?.("loadingdone", fonts); };
}
