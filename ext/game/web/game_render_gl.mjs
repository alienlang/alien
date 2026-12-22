// ext/game/web/game_render_gl.mjs -- Thin WebGL2 HDR-Bloom + 3D-Triangle + Instanced-SDF & Canvas2D AGDL v1 draw shell.
// WebGL2 AGDL decoding runs in Pure-Alien alien_games_web_core.wasm (every AlienGame requires Wasm32);
// when webCore is disabled/unavailable, AlienCompositeRenderer degrades cleanly to Canvas2D with O(n) radix depth sort.
import { agdlRecBytes, rgbaCss, webCore } from './game_share.mjs';

const BG_VS = `#version 300 es
precision highp float;
const vec2 POS[3] = vec2[3](vec2(-1.0,-1.0),vec2(3.0,-1.0),vec2(-1.0,3.0));
out vec2 vUv;
void main(){ vec2 p=POS[gl_VertexID]; vUv=p*0.5+0.5; gl_Position=vec4(p,0.0,1.0); }`;

const BG_FS = `#version 300 es
precision highp float;
in vec2 vUv; uniform vec4 uTop,uBot,uAccent,uGlow; uniform float uTime; out vec4 oColor;
void main(){
  float y=1.0-vUv.y; vec3 col=mix(uTop.rgb,uBot.rgb,smoothstep(0.0,1.0,y));
  float w1=sin(vUv.x*5.2+uTime*0.35+y*3.1)*0.5+0.5, w2=cos(vUv.x*8.4-uTime*0.25+y*5.5)*0.5+0.5;
  float band=exp(-pow((y-0.34-0.08*sin(vUv.x*3.5+uTime*0.2))*5.0,2.0));
  col+=uGlow.rgb*(band*w1*0.16)+uAccent.rgb*(pow(w1*w2,2.5)*(1.0-y*0.6)*0.09);
  float d=length((vUv-vec2(0.5,0.58))*vec2(1.0,1.35));
  oColor=vec4(col+uAccent.rgb*exp(-d*d*4.5)*0.07,1.0);
}`;

const INST_VS = `#version 300 es
precision highp float;
layout(location=0) in vec2 aQuad; layout(location=1) in vec4 aRect;
layout(location=2) in vec4 aColor; layout(location=3) in vec4 aExtra;
uniform vec2 uViewport; out vec2 vLocal,vHalf; out vec4 vColor; out float vShape,vInner;
void main(){
  vec2 s=aQuad*aRect.zw, r=vec2(s.x*aExtra.y-s.y*aExtra.z,s.x*aExtra.z+s.y*aExtra.y);
  vec2 ndc=((aRect.xy+r)/uViewport)*2.0-1.0; gl_Position=vec4(ndc.x,-ndc.y,0.0,1.0);
  vLocal=aQuad; vColor=aColor; vShape=aExtra.x; vInner=aExtra.w; vHalf=aRect.zw;
}`;

const INST_FS = `#version 300 es
precision highp float;
in vec2 vLocal,vHalf; in vec4 vColor; in float vShape,vInner; out vec4 oColor;
void main(){
  vec3 rgb=vColor.rgb; float a=vColor.a;
  if(vShape<0.5){
    if(vInner>0.01){ vec2 p=abs(vLocal)*vHalf; float rad=min(vInner,min(vHalf.x,vHalf.y));
      vec2 q=p-(vHalf-vec2(rad)); float d=length(max(q,0.0))+min(max(q.x,q.y),0.0)-rad;
      a*=1.0-smoothstep(-1.0,0.8,d); if(a<=0.002) discard; }
    rgb+=vec3(0.06)*max(0.0,-vLocal.y);
  }else if(vShape<1.5){
    float r=length(vLocal); if(r>1.0) discard; a*=smoothstep(1.0,0.84,r);
    rgb=mix(rgb,vec3(1.0),exp(-length(vLocal+vec2(0.28))*3.8)*0.28);
  }else if(vShape<2.5){
    float r=length(vLocal); if(r>1.0||r<vInner*0.85) discard;
    float mid=(1.0+vInner)*0.5, hw=max(0.04,(1.0-vInner)*0.5);
    rgb=mix(rgb,vec3(1.0),exp(-pow((r-mid)/(hw*0.42),2.0)*2.4)*0.55); a*=exp(-pow((r-mid)/hw,2.0)*1.8);
  }else if(vShape<3.5){
    float dy=abs(vLocal.y), ef=1.0-smoothstep(0.88,1.0,abs(vLocal.x));
    rgb=mix(rgb,vec3(1.0),exp(-dy*dy*20.0)*0.72); a*=exp(-dy*dy*4.2)*ef;
  }else{
    float r=length(vLocal); if(r>1.0) discard;
    rgb=mix(rgb,vec3(1.0),exp(-r*r*9.0)*0.65); a*=pow(1.0-r,2.1);
  }
  oColor=vec4(rgb,a);
}`;

const TRI_VS = `#version 300 es
precision highp float;
layout(location=0) in vec3 aPos; layout(location=1) in vec4 aColor; layout(location=2) in vec3 aBary;
uniform vec2 uViewport; out vec4 vColor; out vec3 vBary; out vec2 vScreen;
void main(){ vec2 ndc=(aPos.xy/uViewport)*2.0-1.0; gl_Position=vec4(ndc.x,-ndc.y,aPos.z,1.0); vColor=aColor; vBary=aBary; vScreen=aPos.xy/uViewport; }`;

const TRI_FS = `#version 300 es
precision highp float;
in vec4 vColor; in vec3 vBary; in vec2 vScreen; uniform vec2 uLightPos; uniform vec3 uLightCol; out vec4 oColor;
void main(){
  float rim=1.0-smoothstep(0.0,0.065,min(min(vBary.x,vBary.y),vBary.z));
  float d=length((vScreen-uLightPos)*vec2(1.0,1.35));
  vec3 lit=vColor.rgb+uLightCol*(exp(-d*d*5.2)*0.28);
  oColor=vec4(min(vec3(1.0),mix(lit,min(vec3(1.0),lit*1.45+vec3(0.14)),rim*0.34)),vColor.a);
}`;

const BLUR_FS = `#version 300 es
precision highp float;
in vec2 vUv; uniform sampler2D uTex; uniform vec2 uDir; uniform float uThresh; out vec4 oColor;
vec3 th(vec3 c){ if(uThresh<=0.0) return c; float l=dot(c,vec3(0.2126,0.7152,0.0722)); return c*smoothstep(uThresh,uThresh+0.35,l); }
void main(){
  const float W[5]=float[5](0.227027,0.1945946,0.1216216,0.054054,0.016216);
  vec3 sum=th(texture(uTex,vUv).rgb)*W[0];
  for(int i=1;i<5;i++){ vec2 o=uDir*float(i); sum+=(th(texture(uTex,vUv+o).rgb)+th(texture(uTex,vUv-o).rgb))*W[i]; }
  oColor=vec4(sum,1.0);
}`;

const COMP_FS = `#version 300 es
precision highp float;
in vec2 vUv; uniform sampler2D uScene,uBloom; uniform float uBloomStrength; out vec4 oColor;
void main(){
  vec3 c=texture(uScene,vUv).rgb+texture(uBloom,vUv).rgb*uBloomStrength;
  vec2 d=vUv*2.0-1.0; c*=clamp(1.0-dot(d,d)*0.14,0.78,1.0);
  c=(c*(2.51*c+0.03))/(c*(2.43*c+0.59)+0.14); oColor=vec4(clamp(c,0.0,1.0),1.0);
}`;

const MAX_INSTANCES = 8192, FLOATS_PER_INST = 12, MAX_TRI_VERTS = 12288, FLOATS_PER_TRIV = 10;
// Shared decode scratch sizes (bytes) for ag_wc_gl_decode (2.3 MiB) and ag_wc_c2d_order (263 KiB).
const GL_SCRATCH_BYTES = 2326656, C2D_SCRATCH_BYTES = 263168, INST_OFF = [65664, 458880], TRI_OFF = [852096, 1343616, 1835136];
const TD = new TextDecoder(), RADIX_CNT = new Uint32Array(256);
const unpackRgba = (u) => [((u >>> 24) & 255) / 255, ((u >>> 16) & 255) / 255, ((u >>> 8) & 255) / 255, (u & 255) / 255];
let glScratch = 0, c2dScratch = 0;

function eachAgdlRec(dv, end, fn, cc = 1 << 30) {
  for (let i = 0, off = 40, hdr, rec; i < cc && off + 4 <= end && (rec = agdlRecBytes(hdr = dv.getUint32(off, true))) > 0 && off + rec <= end; i++, off += rec) {
    fn(off, hdr & 255, (hdr >>> 8) & 255, (hdr >>> 16) & 65535);
  }
}

// Snapshot any frame views backed by webCore Wasm memory so memory.grow or bufPtr staging cannot detach or clobber them.
function detachSafeFrame(f) {
  const b0 = webCore?.ex?.memory?.buffer;
  if (!f?.dv || !b0) return f;
  const dA = f.dv.buffer === b0, yA = f.bytes?.buffer === b0;
  if (!dA && !yA) return f;
  const dc = dA ? new Uint8Array(f.dv.buffer, f.dv.byteOffset, f.dv.byteLength).slice() : null;
  const yc = !yA ? f.bytes : (dc && f.bytes.byteOffset === f.dv.byteOffset && f.bytes.byteLength === f.dv.byteLength) ? dc : new Uint8Array(f.bytes.buffer, f.bytes.byteOffset, f.bytes.byteLength).slice();
  return { ...f, dv: dc ? new DataView(dc.buffer) : f.dv, bytes: yc };
}

// Stage frame bytes [0, end) into webCore input slab (pre-copying if dv aliases Wasm memory before growth).
function wcStage(dv, end, glMode) {
  const wc = webCore, fn = glMode ? 'ag_wc_gl_decode' : 'ag_wc_c2d_order';
  if (!wc || typeof wc.ex[fn] !== 'function' || end < 40 || end > wc.bufCap) return 0;
  let ptr = glMode ? glScratch : (c2dScratch || (glScratch > 0 ? glScratch : 0));
  if (ptr < 0) return 0;
  const src = dv.buffer === wc.ex.memory.buffer ? new Uint8Array(dv.buffer, dv.byteOffset, end).slice() : new Uint8Array(dv.buffer, dv.byteOffset, end);
  if (!ptr) {
    const need = glMode ? GL_SCRATCH_BYTES : C2D_SCRATCH_BYTES, p = wc.ex.alien_wasm_alloc(need) >>> 0;
    ptr = (p && !(p & 3) && p + need <= wc.ex.memory.buffer.byteLength) ? p : -1;
    if (glMode) glScratch = ptr; else c2dScratch = ptr;
    if (ptr < 0) return 0;
  }
  new Uint8Array(wc.ex.memory.buffer, wc.bufPtr, end).set(src);
  return ptr;
}

export class AlienWebGL2Renderer {
  constructor(canvas, opts = {}) {
    this.canvas = canvas; this.bloomEnabled = opts.bloom !== false;
    this.bloomStrength = Number.isFinite(opts.bloomStrength) ? opts.bloomStrength : 0.72;
    this.gl = this.bgProg = this.instProg = this.triProg = this.blurProg = this.compProg = null;
    this.vao = this.triVao = this.emptyVao = this.qBuf = this.instBuf = this.triBuf = null;
    this.ready = this.contextLost = this._listenersBound = false;
    this._resetFboRefs();
    try { this.reducedMotion = !!window?.matchMedia?.('(prefers-reduced-motion: reduce)')?.matches; } catch (_) { this.reducedMotion = false; }
    this._onLost = (e) => { e.preventDefault?.(); this.contextLost = true; this.ready = false; this._resetFboRefs(); };
    this._onRestored = () => { this.contextLost = false; this._resetFboRefs(); this._init(); };
    this._init();
  }

  _resetFboRefs() {
    this.sceneFbo = this.blurFboA = this.blurFboB = this.sceneTex = this.blurTexA = this.blurTexB = this.sceneDepthRb = null;
    this.fboW = this.fboH = 0; this.fboReady = false;
  }

  _compile(gl, type, src) {
    const sh = gl.createShader(type); gl.shaderSource(sh, src); gl.compileShader(sh);
    if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) { gl.deleteShader(sh); return null; }
    return sh;
  }

  _link(gl, vsSrc, fsSrc) {
    const vs = this._compile(gl, gl.VERTEX_SHADER, vsSrc), fs = this._compile(gl, gl.FRAGMENT_SHADER, fsSrc);
    if (!vs || !fs) { if (vs) gl.deleteShader(vs); if (fs) gl.deleteShader(fs); return null; }
    const p = gl.createProgram(); gl.attachShader(p, vs); gl.attachShader(p, fs); gl.linkProgram(p);
    gl.deleteShader(vs); gl.deleteShader(fs);
    if (!gl.getProgramParameter(p, gl.LINK_STATUS)) { gl.deleteProgram(p); return null; }
    return p;
  }

  _makeFbo(gl, w, h, withDepth = false) {
    const tex = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, tex);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
    for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
    const fbo = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
    gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, tex, 0);
    let depthRb = null;
    if (withDepth) {
      depthRb = gl.createRenderbuffer(); gl.bindRenderbuffer(gl.RENDERBUFFER, depthRb);
      gl.renderbufferStorage(gl.RENDERBUFFER, gl.DEPTH_COMPONENT16, w, h);
      gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.RENDERBUFFER, depthRb);
      gl.bindRenderbuffer(gl.RENDERBUFFER, null);
    }
    const ok = gl.checkFramebufferStatus(gl.FRAMEBUFFER) === gl.FRAMEBUFFER_COMPLETE;
    gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.bindTexture(gl.TEXTURE_2D, null);
    if (!ok) { if (depthRb) gl.deleteRenderbuffer(depthRb); gl.deleteFramebuffer(fbo); gl.deleteTexture(tex); return null; }
    return { fbo, tex, depthRb };
  }

  _freeFbos() {
    const gl = this.gl; if (!gl) return;
    if (this.sceneDepthRb) gl.deleteRenderbuffer(this.sceneDepthRb);
    for (const f of [this.sceneFbo, this.blurFboA, this.blurFboB]) if (f) gl.deleteFramebuffer(f);
    for (const t of [this.sceneTex, this.blurTexA, this.blurTexB]) if (t) gl.deleteTexture(t);
    this._resetFboRefs();
  }

  _ensureFbos(w, h) {
    if (!this.bloomEnabled || !this.gl || w < 16 || h < 16) return false;
    if (this.fboReady && this.fboW === w && this.fboH === h) return true;
    this._freeFbos();
    const gl = this.gl, hw = Math.max(8, w >> 1), hh = Math.max(8, h >> 1);
    const s = this._makeFbo(gl, w, h, true), a = s ? this._makeFbo(gl, hw, hh) : null, b = a ? this._makeFbo(gl, hw, hh) : null;
    if (!s || !a || !b) {
      for (const x of [s, a, b]) if (x) { if (x.depthRb) gl.deleteRenderbuffer(x.depthRb); gl.deleteFramebuffer(x.fbo); gl.deleteTexture(x.tex); }
      return false;
    }
    this.sceneFbo = s.fbo; this.sceneTex = s.tex; this.sceneDepthRb = s.depthRb;
    this.blurFboA = a.fbo; this.blurTexA = a.tex; this.blurFboB = b.fbo; this.blurTexB = b.tex;
    this.fboW = w; this.fboH = h; this.fboReady = true; return true;
  }

  _init() {
    if (!this.canvas?.getContext) return;
    this._resetFboRefs();
    let gl = null;
    try { gl = this.canvas.getContext('webgl2', { alpha: false, depth: true, antialias: true, powerPreference: 'high-performance' }); } catch (_) {}
    if (!gl) return;
    const bgProg = this._link(gl, BG_VS, BG_FS), instProg = this._link(gl, INST_VS, INST_FS);
    const triProg = this._link(gl, TRI_VS, TRI_FS), blurProg = this._link(gl, BG_VS, BLUR_FS), compProg = this._link(gl, BG_VS, COMP_FS);
    if (!bgProg || !instProg || !triProg || !blurProg || !compProg) {
      for (const p of [bgProg, instProg, triProg, blurProg, compProg]) if (p) gl.deleteProgram(p);
      return;
    }
    const emptyVao = gl.createVertexArray(), vao = gl.createVertexArray();
    gl.bindVertexArray(vao);
    const qBuf = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, qBuf);
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1,-1,1,-1,-1,1,1,-1,1,1,-1,1]), gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
    const instBuf = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, instBuf);
    gl.bufferData(gl.ARRAY_BUFFER, MAX_INSTANCES * FLOATS_PER_INST * 4, gl.DYNAMIC_DRAW);
    for (let i = 1; i <= 3; i++) { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, 4, gl.FLOAT, false, FLOATS_PER_INST * 4, (i - 1) * 16); gl.vertexAttribDivisor(i, 1); }
    const triVao = gl.createVertexArray(); gl.bindVertexArray(triVao);
    const triBuf = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, triBuf);
    gl.bufferData(gl.ARRAY_BUFFER, MAX_TRI_VERTS * FLOATS_PER_TRIV * 4, gl.DYNAMIC_DRAW);
    const ts = FLOATS_PER_TRIV * 4;
    gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 3, gl.FLOAT, false, ts, 0);
    gl.enableVertexAttribArray(1); gl.vertexAttribPointer(1, 4, gl.FLOAT, false, ts, 12);
    gl.enableVertexAttribArray(2); gl.vertexAttribPointer(2, 3, gl.FLOAT, false, ts, 28);
    gl.bindVertexArray(null);
    Object.assign(this, { gl, bgProg, instProg, triProg, blurProg, compProg, vao, triVao, emptyVao, qBuf, instBuf, triBuf });
    const U = (p, n) => gl.getUniformLocation(p, n);
    this.uBgTop = U(bgProg,'uTop'); this.uBgBot = U(bgProg,'uBot'); this.uBgAccent = U(bgProg,'uAccent');
    this.uBgGlow = U(bgProg,'uGlow'); this.uBgTime = U(bgProg,'uTime'); this.uViewport = U(instProg,'uViewport');
    this.uTriViewport = U(triProg,'uViewport'); this.uTriLightPos = U(triProg,'uLightPos'); this.uTriLightCol = U(triProg,'uLightCol');
    this.uBlurTex = U(blurProg,'uTex'); this.uBlurDir = U(blurProg,'uDir'); this.uBlurThresh = U(blurProg,'uThresh');
    this.uCompScene = U(compProg,'uScene'); this.uCompBloom = U(compProg,'uBloom'); this.uCompStrength = U(compProg,'uBloomStrength');
    if (!this._listenersBound) {
      this.canvas.addEventListener?.('webglcontextlost', this._onLost);
      this.canvas.addEventListener?.('webglcontextrestored', this._onRestored);
      this._listenersBound = true;
    }
    this.ready = true;
  }

  dispose() {
    this.ready = false;
    if (this._listenersBound) {
      this.canvas?.removeEventListener?.('webglcontextlost', this._onLost);
      this.canvas?.removeEventListener?.('webglcontextrestored', this._onRestored);
      this._listenersBound = false;
    }
    this._freeFbos();
    if (this.gl) {
      const gl = this.gl;
      for (const v of [this.vao, this.triVao, this.emptyVao]) if (v) gl.deleteVertexArray(v);
      for (const b of [this.qBuf, this.instBuf, this.triBuf]) if (b) gl.deleteBuffer(b);
      for (const p of [this.bgProg, this.instProg, this.triProg, this.blurProg, this.compProg]) if (p) gl.deleteProgram(p);
    }
    this.vao = this.triVao = this.emptyVao = this.qBuf = this.instBuf = this.triBuf = null;
    this.bgProg = this.instProg = this.triProg = this.blurProg = this.compProg = this.gl = null;
  }

  _drawTriPass(gl, arr, cnt, vw, vh, mode, L) {
    if (cnt <= 0) return;
    if (mode === 'depth') { gl.clearDepth(1.0); gl.clear(gl.DEPTH_BUFFER_BIT); gl.enable(gl.DEPTH_TEST); gl.depthMask(true); gl.depthFunc(gl.LEQUAL); gl.disable(gl.BLEND); }
    else gl.blendFunc(gl.SRC_ALPHA, mode === 'add' ? gl.ONE : gl.ONE_MINUS_SRC_ALPHA);
    gl.useProgram(this.triProg); gl.uniform2f(this.uTriViewport, vw, vh);
    gl.uniform2f(this.uTriLightPos, L[11], L[12]); gl.uniform3f(this.uTriLightCol, L[13], L[14], L[15]);
    gl.bindVertexArray(this.triVao); gl.bindBuffer(gl.ARRAY_BUFFER, this.triBuf);
    gl.bufferSubData(gl.ARRAY_BUFFER, 0, arr);
    gl.drawArrays(gl.TRIANGLES, 0, cnt);
    if (mode === 'depth') { gl.disable(gl.DEPTH_TEST); gl.enable(gl.BLEND); }
  }

  _drawInstPass(gl, arr, cnt, vw, vh, add) {
    if (cnt <= 0) return;
    gl.blendFunc(gl.SRC_ALPHA, add ? gl.ONE : gl.ONE_MINUS_SRC_ALPHA);
    gl.useProgram(this.instProg); gl.uniform2f(this.uViewport, vw, vh);
    gl.bindVertexArray(this.vao); gl.bindBuffer(gl.ARRAY_BUFFER, this.instBuf);
    gl.bufferSubData(gl.ARRAY_BUFFER, 0, arr);
    gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, cnt);
  }

  renderAgdl(frame) {
    if (!this.ready || this.contextLost || !frame?.dv) return false;
    const dv = frame.dv, end = Math.min(frame.totalBytes | 0, dv.byteLength), vw = frame.vw || 360, vh = frame.vh || 640;
    const sc = wcStage(dv, end, true), gl = this.gl;
    if (!sc || webCore.ex.ag_wc_gl_decode(webCore.bufPtr, end, sc, vw, vh) !== 0) return false;
    const buf = webCore.ex.memory.buffer, H = new Uint32Array(buf, sc, 32), L = new Float32Array(buf, sc, 32), M = new Float32Array(buf);
    for (let k = 0, R = new Uint32Array(buf, sc + 128, H[16]); k < R.length; k++) {
      const i = (sc + R[k]) >>> 2, rot = M[i]; M[i] = Math.cos(rot); M[i + 1] = Math.sin(rot);
    }
    const inst = (p) => new Float32Array(buf, sc + INST_OFF[p], H[p] * FLOATS_PER_INST);
    const tris = (p) => new Float32Array(buf, sc + TRI_OFF[p], H[2 + p] * FLOATS_PER_TRIV);
    const hasTheme = H[5] !== 0, clearRgba = H[6];
    const cw = this.canvas.width | 0, ch = this.canvas.height | 0, useBloom = this._ensureFbos(cw, ch);
    gl.bindFramebuffer(gl.FRAMEBUFFER, useBloom ? this.sceneFbo : null); gl.viewport(0, 0, cw, ch);
    if (hasTheme) {
      gl.disable(gl.BLEND); gl.useProgram(this.bgProg);
      gl.uniform4fv(this.uBgTop, unpackRgba(H[7])); gl.uniform4fv(this.uBgBot, unpackRgba(H[8]));
      gl.uniform4fv(this.uBgAccent, unpackRgba(H[9])); gl.uniform4fv(this.uBgGlow, unpackRgba(H[10]));
      gl.uniform1f(this.uBgTime, (frame.tick || 0) * 0.01667);
      gl.bindVertexArray(this.emptyVao); gl.drawArrays(gl.TRIANGLES, 0, 3);
    } else { const c = unpackRgba(clearRgba); gl.clearColor(c[0], c[1], c[2], 1.0); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT); }
    gl.enable(gl.BLEND);
    this._drawTriPass(gl, tris(1), H[3], vw, vh, 'depth', L);
    this._drawTriPass(gl, tris(0), H[2], vw, vh, 'alpha', L);
    this._drawInstPass(gl, inst(0), H[0], vw, vh, false);
    this._drawTriPass(gl, tris(2), H[4], vw, vh, 'add', L);
    this._drawInstPass(gl, inst(1), H[1], vw, vh, true);
    if (useBloom) {
      const hw = Math.max(8, cw >> 1), hh = Math.max(8, ch >> 1);
      gl.disable(gl.BLEND); gl.bindVertexArray(this.emptyVao); gl.useProgram(this.blurProg); gl.uniform1i(this.uBlurTex, 0);
      gl.bindFramebuffer(gl.FRAMEBUFFER, this.blurFboA); gl.viewport(0, 0, hw, hh);
      gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, this.sceneTex);
      gl.uniform2f(this.uBlurDir, 1.8/hw, 0); gl.uniform1f(this.uBlurThresh, 0.34); gl.drawArrays(gl.TRIANGLES, 0, 3);
      gl.bindFramebuffer(gl.FRAMEBUFFER, this.blurFboB); gl.bindTexture(gl.TEXTURE_2D, this.blurTexA);
      gl.uniform2f(this.uBlurDir, 0, 1.8/hh); gl.uniform1f(this.uBlurThresh, 0); gl.drawArrays(gl.TRIANGLES, 0, 3);
      gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.viewport(0, 0, cw, ch); gl.useProgram(this.compProg);
      gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, this.sceneTex); gl.uniform1i(this.uCompScene, 0);
      gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, this.blurTexB); gl.uniform1i(this.uCompBloom, 1);
      gl.uniform1f(this.uCompStrength, this.reducedMotion ? this.bloomStrength * 0.45 : this.bloomStrength);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
    }
    gl.bindVertexArray(null); return true;
  }
}

export class AlienCompositeRenderer {
  constructor(hudCanvas, opts = {}) {
    this.hudCanvas = hudCanvas; this.hudCtx = hudCanvas.getContext('2d'); this.glCanvas = null; this.gl = null;
    if (opts.webgl2 !== false && typeof webCore?.ex?.ag_wc_gl_decode === 'function' && typeof document !== 'undefined' && hudCanvas.parentElement) {
      try {
        const parent = hudCanvas.parentElement;
        if (getComputedStyle(parent).position === 'static') parent.style.position = 'relative';
        const glc = document.createElement('canvas'); glc.width = hudCanvas.width; glc.height = hudCanvas.height;
        glc.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;pointer-events:none;border-radius:inherit;z-index:0;';
        hudCanvas.style.position = 'relative'; hudCanvas.style.zIndex = '1'; hudCanvas.style.background = 'transparent';
        parent.insertBefore(glc, hudCanvas);
        const r = new AlienWebGL2Renderer(glc, opts);
        if (r.ready) { this.glCanvas = glc; this.gl = r; } else glc.remove();
      } catch (_) { this.gl = null; }
    }
  }
  get usingWebGL2() { return !!(this.gl && this.gl.ready && !this.gl.contextLost); }
  syncSize(w, h) {
    if (this.hudCanvas.width !== w || this.hudCanvas.height !== h) { this.hudCanvas.width = w; this.hudCanvas.height = h; }
    if (this.glCanvas && (this.glCanvas.width !== w || this.glCanvas.height !== h)) { this.glCanvas.width = w; this.glCanvas.height = h; }
  }
  render(frame, fallbackRender2D, audio = null, hapticsEnabled = true, lastSfxCommit = { seq: -1 }, ghostFrame = null) {
    if (!frame?.dv) return;
    frame = detachSafeFrame(frame); ghostFrame = detachSafeFrame(ghostFrame);
    this.syncSize(this.hudCanvas.width, this.hudCanvas.height);
    const ctx = this.hudCtx, cw = this.hudCanvas.width, ch = this.hudCanvas.height;
    if (this.usingWebGL2 && this.gl.renderAgdl(frame)) {
      ctx.clearRect(0, 0, cw, ch); ctx.save(); ctx.scale(cw / (frame.vw || 360), ch / (frame.vh || 640));
      if (ghostFrame?.dv) { ctx.save(); ctx.globalAlpha = 0.36; renderGhostOverlay2D(ctx, ghostFrame); ctx.restore(); }
      renderAgdlHudAndEvents(ctx, frame, audio, hapticsEnabled, lastSfxCommit); ctx.restore(); return;
    }
    fallbackRender2D(ctx, frame, audio, hapticsEnabled, lastSfxCommit);
    if (ghostFrame?.dv) { ctx.save(); ctx.scale(cw / (frame.vw || 360), ch / (frame.vh || 640)); ctx.globalAlpha = 0.36; renderGhostOverlay2D(ctx, ghostFrame); ctx.restore(); }
  }
  dispose() { this.gl?.dispose(); this.glCanvas?.remove(); this.gl = this.glCanvas = null; }
}

export function renderAgdlHudAndEvents(ctx, frame, audio = null, hapticsEnabled = true, lastSfxCommit = { seq: -1 }) {
  const { dv, bytes, totalBytes, commitSeq } = frame, emit = commitSeq !== lastSfxCommit.seq;
  if (emit) lastSfxCommit.seq = commitSeq;
  eachAgdlRec(dv, Math.min(totalBytes | 0, dv.byteLength), (off, op, a, b) => {
    if (op === 6) {
      const x = dv.getFloat32(off+4,true), y = dv.getFloat32(off+8,true), rs = dv.getFloat32(off+12,true);
      if (Number.isFinite(x) && Number.isFinite(y)) {
        const txt = TD.decode(bytes.subarray(off + 24, off + 24 + b));
        ctx.font = `700 ${(Number.isFinite(rs) ? Math.max(8, Math.min(256, rs)) : 12).toFixed(1)}px "SF Pro Display",-apple-system,system-ui,sans-serif`;
        ctx.textAlign = a === 1 ? 'center' : a === 2 ? 'right' : 'left'; ctx.textBaseline = 'middle';
        ctx.fillStyle = 'rgba(4,8,18,0.65)'; ctx.fillText(txt, x + 1, y + 1.5);
        ctx.fillStyle = rgbaCss(dv.getUint32(off+16,true)); ctx.fillText(txt, x, y);
      }
    } else if (op === 10 && emit && audio) {
      audio.trigger(a, dv.getFloat32(off+4,true), dv.getFloat32(off+8,true), dv.getFloat32(off+12,true));
    } else if (op === 11 && emit && hapticsEnabled && typeof navigator !== 'undefined' && typeof navigator.vibrate === 'function') {
      try { navigator.vibrate(Math.min(80, Math.max(4, b))); } catch (_) {}
    }
  });
}

export function renderGhostOverlay2D(ctx, frame) {
  const { dv, totalBytes } = frame, end = Math.min(totalBytes | 0, dv.byteLength);
  ctx.strokeStyle = '#38BDF8'; ctx.fillStyle = 'rgba(56,189,248,0.28)'; ctx.lineWidth = 1.6;
  eachAgdlRec(dv, end, (off, op) => {
    if (op === 3) {
      const r = dv.getFloat32(off+12,true);
      if (r >= 6 && r <= 26) { ctx.beginPath(); ctx.arc(dv.getFloat32(off+4,true), dv.getFloat32(off+8,true), r, 0, Math.PI*2); ctx.stroke(); }
    } else if (op === 5) {
      ctx.beginPath(); ctx.moveTo(dv.getFloat32(off+4,true), dv.getFloat32(off+8,true));
      ctx.lineTo(dv.getFloat32(off+12,true), dv.getFloat32(off+16,true));
      ctx.lineTo(dv.getFloat32(off+20,true), dv.getFloat32(off+24,true)); ctx.closePath(); ctx.stroke();
    } else if (op === 9) {
      const w = dv.getFloat32(off+12,true), h = dv.getFloat32(off+16,true);
      ctx.strokeRect(dv.getFloat32(off+4,true) - w*0.5, dv.getFloat32(off+8,true) - h*0.5, w, h);
    }
  });
}

// Canvas2D draw order: stream order with opaque non-additive z16 > 0 triangle batches stably sorted
// far-to-near (O(n) radix in web_core_wasm.aln, or O(n) 2-pass LSD radix fallback when webCore is absent).
function canvasOrder(dv, end, cc) {
  const sc = wcStage(dv, end, false);
  if (sc) { const n = webCore.ex.ag_wc_c2d_order(webCore.bufPtr, end, cc, sc) >>> 0; return new Uint32Array(webCore.ex.memory.buffer, sc, n).slice(); }
  const out = [], run = [];
  const flush = () => {
    const n = run.length; if (!n) return;
    if (n <= 64) {
      for (let i = 1; i < n; i++) { const v = run[i], kv = dv.getUint32(v, true) >>> 16; let j = i - 1; while (j >= 0 && (dv.getUint32(run[j], true) >>> 16) < kv) { run[j + 1] = run[j]; j--; } run[j + 1] = v; }
      for (let k = 0; k < n; k++) out.push(run[k]);
    } else {
      const a = new Uint32Array(run), b = new Uint32Array(n), pass = (src, dst, sh) => {
        RADIX_CNT.fill(0);
        for (let i = 0; i < n; i++) RADIX_CNT[((65535 - (dv.getUint32(src[i], true) >>> 16)) >>> sh) & 255]++;
        for (let i = 0, s = 0; i < 256; i++) { const c = RADIX_CNT[i]; RADIX_CNT[i] = s; s += c; }
        for (let i = 0; i < n; i++) dst[RADIX_CNT[((65535 - (dv.getUint32(src[i], true) >>> 16)) >>> sh) & 255]++] = src[i];
      };
      pass(a, b, 0); pass(b, a, 8);
      for (let k = 0; k < n; k++) out.push(a[k]);
    }
    run.length = 0;
  };
  eachAgdlRec(dv, end, (off, op, a, b) => {
    if (op === 5 && b > 0 && !(a & 1) && [4, 8, 12, 16, 20, 24].some((k) => !Number.isFinite(dv.getFloat32(off + k, true)))) return;
    if (op === 5 && b > 0 && !(a & 1) && (dv.getUint32(off + 28, true) & 255) >= 252) run.push(off); else { flush(); out.push(off); }
  }, cc);
  flush(); return out;
}

export function renderAgdlToCanvas2D(ctx, frame, audio = null, hapticsEnabled = true, lastSfxCommit = { seq: -1 }) {
  if (!frame?.dv) return;
  frame = detachSafeFrame(frame);
  const { dv, bytes, cmdCount, vw, vh, commitSeq } = frame, end = Math.min(frame.totalBytes | 0, dv.byteLength);
  if (end < 40) return;
  const emit = commitSeq !== lastSfxCommit.seq; if (emit) lastSfxCommit.seq = commitSeq;
  const order = canvasOrder(dv, end, cmdCount > 0 ? Math.min(Math.ceil(cmdCount), 1 << 30) : 0);
  let themeBg = null, lastCol = -1, lastCss = '';
  for (let i = 0; i < order.length; i++) {
    const off = order[i], hdr = dv.getUint32(off, true), op = hdr & 255, a = (hdr >>> 8) & 255, b = (hdr >>> 16) & 65535;
    if (op === 12) themeBg = { top: rgbaCss(dv.getUint32(off+4,true)), bot: rgbaCss(dv.getUint32(off+8,true)) };
    else if (op === 1) {
      if (themeBg) { const g = ctx.createLinearGradient(0,0,0,vh); g.addColorStop(0,themeBg.top); g.addColorStop(1,themeBg.bot); ctx.fillStyle = g; }
      else ctx.fillStyle = rgbaCss(dv.getUint32(off+4,true));
      ctx.fillRect(0, 0, vw, vh);
    } else if (op === 7) {
      const stars = Math.min(256, b), sy0 = dv.getFloat32(off+8,true), px = dv.getFloat32(off+12,true), tint = dv.getUint32(off+16,true);
      let s = (dv.getUint32(off+4,true) || 0x13579bdf) >>> 0;
      if (Number.isFinite(vw) && Number.isFinite(vh) && vw > 0 && vh > 0 && Number.isFinite(sy0) && Number.isFinite(px)) {
        const tr=(tint>>>24)&255, tg=(tint>>>16)&255, tb=(tint>>>8)&255;
        for (let k = 0; k < stars; k++) {
          s^=(s<<13)>>>0; s^=(s>>>17); s^=(s<<5)>>>0; const sx = (s&0xffff)/65536*vw;
          s^=(s<<13)>>>0; s^=(s>>>17); s^=(s<<5)>>>0; const d = 0.35+((s&255)/255)*0.95, sy = ((((s>>>8)&0xffff)/65536*vh)+sy0*d*px)%vh;
          ctx.fillStyle = (k&3)===0 ? `rgba(${tr},${tg},${tb},${(0.35+d*0.35).toFixed(2)})` : `rgba(220,248,255,${(0.2+d*0.45).toFixed(2)})`;
          ctx.fillRect(sx, sy<0?sy+vh:sy, d>1?1.8:1.1, d>1?1.8:1.1);
        }
      }
    } else if (op === 2) {
      const x=dv.getFloat32(off+4,true), y=dv.getFloat32(off+8,true), w=dv.getFloat32(off+12,true), h=dv.getFloat32(off+16,true);
      if (Number.isFinite(x)&&Number.isFinite(y)&&Number.isFinite(w)&&Number.isFinite(h)) {
        const fill=dv.getUint32(off+20,true), st=dv.getUint32(off+24,true), rad=b/16;
        ctx.beginPath();
        if (rad>0&&w>0&&h>0&&typeof ctx.roundRect==='function') ctx.roundRect(x,y,w,h,Math.max(0,Math.min(rad,w*0.5,h*0.5)));
        else ctx.rect(x,y,Math.max(0,w),Math.max(0,h));
        if (fill&255) { ctx.fillStyle = rgbaCss(fill); ctx.fill(); }
        if (st&255) { ctx.strokeStyle = rgbaCss(st); ctx.lineWidth = 1.25; ctx.stroke(); }
      }
    } else if (op === 3) {
      const cx=dv.getFloat32(off+4,true), cy=dv.getFloat32(off+8,true), rr=dv.getFloat32(off+12,true);
      if (Number.isFinite(cx)&&Number.isFinite(cy)&&Number.isFinite(rr)) {
        const fill=dv.getUint32(off+16,true), st=dv.getUint32(off+20,true), prev=ctx.globalCompositeOperation;
        if (a&1) ctx.globalCompositeOperation = 'lighter';
        ctx.beginPath(); ctx.arc(cx,cy,Math.max(0.5,rr),0,Math.PI*2);
        if (fill&255) { ctx.fillStyle = rgbaCss(fill); ctx.fill(); }
        if (st&255) { ctx.strokeStyle = rgbaCss(st); ctx.lineWidth = 1.25; ctx.stroke(); }
        if (a&1) ctx.globalCompositeOperation = prev;
      }
    } else if (op === 4) {
      const x0=dv.getFloat32(off+4,true), y0=dv.getFloat32(off+8,true), x1=dv.getFloat32(off+12,true), y1=dv.getFloat32(off+16,true), lw=dv.getFloat32(off+20,true);
      if (Number.isFinite(x0)&&Number.isFinite(y0)&&Number.isFinite(x1)&&Number.isFinite(y1)&&Number.isFinite(lw)) {
        const prev=ctx.globalCompositeOperation; if (a&1) ctx.globalCompositeOperation='lighter';
        ctx.beginPath(); ctx.moveTo(x0,y0); ctx.lineTo(x1,y1); ctx.lineWidth=Math.max(0.5,lw); ctx.strokeStyle=rgbaCss(dv.getUint32(off+24,true)); ctx.stroke();
        if (a&1) ctx.globalCompositeOperation = prev;
      }
    } else if (op === 5) {
      const x0=dv.getFloat32(off+4,true), y0=dv.getFloat32(off+8,true), x1=dv.getFloat32(off+12,true), y1=dv.getFloat32(off+16,true), x2=dv.getFloat32(off+20,true), y2=dv.getFloat32(off+24,true), col=dv.getUint32(off+28,true);
      if (Number.isFinite(x0)&&Number.isFinite(y0)&&Number.isFinite(x1)&&Number.isFinite(y1)&&Number.isFinite(x2)&&Number.isFinite(y2)) {
        const prev=ctx.globalCompositeOperation; if (a&1) ctx.globalCompositeOperation='lighter';
        ctx.beginPath(); ctx.moveTo(x0,y0); ctx.lineTo(x1,y1); ctx.lineTo(x2,y2); ctx.closePath();
        if (col !== lastCol) { lastCol = col; lastCss = rgbaCss(col); } ctx.fillStyle = lastCss; ctx.fill();
        if (a&1) ctx.globalCompositeOperation = prev;
      }
    } else if (op === 6) {
      const x=dv.getFloat32(off+4,true), y=dv.getFloat32(off+8,true), sz=dv.getFloat32(off+12,true);
      if (Number.isFinite(x)&&Number.isFinite(y)&&Number.isFinite(sz)) {
        ctx.font = `700 ${Math.max(9,Math.min(256,sz))}px ui-monospace,SFMono-Regular,Menlo,monospace`;
        ctx.textAlign = a===1?'center':a===2?'right':'left'; ctx.textBaseline = 'alphabetic';
        ctx.fillStyle = rgbaCss(dv.getUint32(off+16,true)); ctx.fillText(TD.decode(bytes.subarray(off+24,off+24+b)), x, y);
      }
    } else if (op === 8) {
      const cx=dv.getFloat32(off+4,true), cy=dv.getFloat32(off+8,true), ri=dv.getFloat32(off+12,true), ro=dv.getFloat32(off+16,true);
      if (Number.isFinite(cx)&&Number.isFinite(cy)&&Number.isFinite(ri)&&Number.isFinite(ro)) {
        const rIn=Math.max(0.5,ri), rOut=Math.max(rIn+0.5,ro), g=ctx.createRadialGradient(cx,cy,rIn*0.25,cx,cy,rOut);
        g.addColorStop(0,rgbaCss(dv.getUint32(off+20,true))); g.addColorStop(1,rgbaCss(dv.getUint32(off+24,true)));
        ctx.fillStyle=g; ctx.beginPath(); ctx.arc(cx,cy,rOut,0,Math.PI*2); ctx.fill();
      }
    } else if (op === 9) {
      const cx=dv.getFloat32(off+4,true), cy=dv.getFloat32(off+8,true), w=dv.getFloat32(off+12,true), h=dv.getFloat32(off+16,true), rot=dv.getFloat32(off+20,true), acc=dv.getUint32(off+24,true), glw=dv.getUint32(off+28,true);
      if (Number.isFinite(cx)&&Number.isFinite(cy)&&Number.isFinite(w)&&Number.isFinite(h)&&Number.isFinite(rot)&&w>0&&h>0) {
        ctx.save(); ctx.translate(cx,cy); if (rot) ctx.rotate(rot);
        const gt=ctx.createRadialGradient(0,h*0.3,Math.min(2,w*0.2),0,h*0.45,Math.max(0.5,w*0.42));
        gt.addColorStop(0,rgbaCss((glw&0xffffff00)|180)); gt.addColorStop(1,'rgba(0,0,0,0)');
        ctx.fillStyle=gt; ctx.beginPath(); ctx.ellipse(0,h*0.32,w*0.44,h*0.45,0,0,Math.PI*2); ctx.fill();
        ctx.beginPath(); ctx.ellipse(0,2,w*0.5,h*0.42,0,0,Math.PI*2); ctx.fillStyle='#11222c'; ctx.fill();
        ctx.lineWidth=2; ctx.strokeStyle=rgbaCss(acc); ctx.stroke();
        ctx.beginPath(); ctx.ellipse(0,-3,w*0.23,h*0.36,0,Math.PI,Math.PI*2); ctx.fillStyle=rgbaCss((glw&0xffffff00)|200); ctx.fill();
        ctx.fillStyle='#ffffff';
        for (const lx of [-0.34,-0.17,0,0.17,0.34]) { ctx.beginPath(); ctx.arc(w*lx,2,2.1,0,Math.PI*2); ctx.fill(); }
        ctx.restore();
      }
    } else if (op === 10 && emit && audio) audio.trigger(a, dv.getFloat32(off+4,true), dv.getFloat32(off+8,true), dv.getFloat32(off+12,true));
    else if (op === 11 && emit && hapticsEnabled && typeof navigator !== 'undefined' && typeof navigator.vibrate === 'function') { try { navigator.vibrate(Math.max(4,Math.min(60,b))); } catch (_) {} }
  }
}
