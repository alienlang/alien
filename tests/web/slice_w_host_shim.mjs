// Minimal DOM API stand-in used by Slice W when running the browser host in Node.
class FakeEl {
  constructor(doc, tag) {
    Object.assign(this, { ownerDocument: doc, tagName: tag.toUpperCase(), style: {}, children: [], parentNode: null, attrs: {}, dataset: {}, listeners: {}, _text: "", _scrollTop: 0, clientHeight: 0, scrollHeightOverride: null, anims: [], focusN: 0, blurN: 0, rmN: 0 });
  }
  get firstChild() { return this.children[0] || null; }
  get textContent() { return this._text + this.children.map((c) => c.textContent).join(""); }
  set textContent(v) { this.children.forEach((c) => (c.parentNode = null)); this.children = []; this._text = String(v); }
  appendChild(c) { c.remove(); c.parentNode = this; this.children.push(c); return c; }
  insertBefore(c, ref) { if (c === ref) return c; c.remove(); c.parentNode = this; const i = ref ? this.children.indexOf(ref) : -1; if (i < 0) this.children.push(c); else this.children.splice(i, 0, c); return c; }
  replaceChildren(...cs) { this.children.forEach((c) => (c.parentNode = null)); this.children = []; this._text = ""; for (const c of cs) this.appendChild(c); }
  remove() { if (this.parentNode) { this.rmN++; const p = this.parentNode; p.children = p.children.filter((x) => x !== this); this.parentNode = null; } }
  setAttribute(k, v) { this.attrs[k] = String(v); }
  getAttribute(k) { return k in this.attrs ? this.attrs[k] : null; }
  removeAttribute(k) { delete this.attrs[k]; }
  addEventListener(t, f, o) { (this.listeners[t] ||= []).push({ f, o }); }
  dispatch(t, ev = {}) { const e = ev.__raw ? ev : { type: t, isTrusted: true, eventPhase: 2, preventDefault() { this.defaultPrevented = true; }, stopPropagation() { this.stopped = true; }, ...ev }; for (const l of this.listeners[t] || []) l.f(e); return e; }
  getBoundingClientRect() { return { left: 0, top: 0, width: 0, height: 0 }; }
  get scrollHeight() { return this.scrollHeightOverride ?? (parseFloat(this.children[0]?.style.height) || 0); }
  get scrollTop() { return this._scrollTop; }
  set scrollTop(v) { this._scrollTop = Math.max(0, Math.min(v, Math.max(0, this.scrollHeight - this.clientHeight))); }
  animate(frames, opts) { const a = { frames, opts, playState: "running", cancel() { this.playState = "idle"; } }; this.anims.push(a); return a; }
  setPointerCapture(id) { this.captured = id; }
  click() { this.ownerDocument.clicked.push(this); }
  focus() { this.focusN++; }
  blur() { this.blurN++; }
  getContext() { return { font: "", measureText: (s) => ({ width: [...s].length * 8 }) }; }
}
export class FakeDoc {
  constructor() { this.clicked = []; this.body = new FakeEl(this, "body"); this.documentElement = new FakeEl(this, "html"); this.activeElement = null; }
  createElement(t) { return new FakeEl(this, t); }
  getElementById() { return null; }
}
