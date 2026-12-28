// ext/game/web/game_render_gl.mjs -- Thin WebGL2 HDR-Bloom + 3D-Triangle + Instanced-SDF & Canvas2D AGDL v1 draw shell.
// Pure-Alien alien_games_web_core.wasm decodes frames for WebGL2 (lib/game/web_core_wasm.aln) and plans every
// Canvas2D, HUD and ghost draw call as a display list (lib/game/web_mods/web_canvas.aln). This file only replays them.
import { rgbaCss, webCore } from './game_share.mjs';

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
// Decode scratch bytes of ag_wc_gl_decode (2.3 MiB) and ag_wc_canvas_* (321 KiB, display list at C2D_LIST).
const GL_SCRATCH_BYTES = 2326656, C2D_SCRATCH_BYTES = 328768, C2D_LIST = 263232;
const INST_OFF = [65664, 458880], TRI_OFF = [852096, 1343616, 1835136];
const TD = new TextDecoder();
const unpackRgba = (u) => [((u >>> 24) & 255) / 255, ((u >>> 16) & 255) / 255, ((u >>> 8) & 255) / 255, (u & 255) / 255];
let glScratch = 0, c2dScratch = 0;

// Copy a frame view backed by webCore memory, which memory.grow detaches and bufPtr staging overwrites.
function detachSafeFrame(f) {
  if (!f?.dv || f.dv.buffer !== webCore?.ex.memory.buffer) return f;
  return { ...f, dv: new DataView(f.dv.buffer.slice(f.dv.byteOffset, f.dv.byteOffset + f.dv.byteLength)) };
}

// Stage frame bytes [0, end) at webCore.bufPtr and return the decode scratch of that path, or 0.
function wcStage(dv, end, glMode) {
  const wc = webCore;
  if (typeof wc?.ex.ag_wc_canvas_next !== 'function' || end < 40 || end > wc.bufCap) return 0;
  const src = detachSafeFrame({ dv }).dv, need = glMode ? GL_SCRATCH_BYTES : C2D_SCRATCH_BYTES;
  let ptr = glMode ? glScratch : c2dScratch;
  if (!ptr) {
    const p = wc.ex.alien_wasm_alloc(need) >>> 0;
    ptr = (p && !(p & 7) && p + need <= wc.ex.memory.buffer.byteLength) ? p : -1;
    if (glMode) glScratch = ptr; else c2dScratch = ptr;
  }
  if (ptr < 0) return 0;
  new Uint8Array(wc.ex.memory.buffer, wc.bufPtr, end).set(new Uint8Array(src.buffer, src.byteOffset, end));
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
      if (ghostFrame?.dv) { ctx.save(); ctx.globalAlpha = 0.36; replayAgdl(ctx, ghostFrame, GHOST); ctx.restore(); }
      replayAgdl(ctx, frame, HUD, audio, hapticsEnabled, lastSfxCommit); ctx.restore(); return;
    }
    fallbackRender2D(ctx, frame, audio, hapticsEnabled, lastSfxCommit);
    if (ghostFrame?.dv) { ctx.save(); ctx.scale(cw / (frame.vw || 360), ch / (frame.vh || 640)); ctx.globalAlpha = 0.36; replayAgdl(ctx, ghostFrame, GHOST); ctx.restore(); }
  }
  dispose() { this.gl?.dispose(); this.glCanvas?.remove(); this.gl = this.glCanvas = null; }
}

// Display-list ops 0-14 are these context methods; lib/game/web_mods/web_canvas.aln documents the rest.
const CTX_CALLS = ['beginPath', 'closePath', 'fill', 'stroke', 'save', 'restore', 'rotate', 'moveTo', 'lineTo',
  'translate', 'rect', 'fillRect', 'strokeRect', 'arc', 'ellipse'];
const FULL = 0, HUD = 1, GHOST = 2, ALIGN = ['left', 'center', 'right'];
const LIST = new Float64Array(8192); // a copy of the list part being replayed, which memory.grow cannot detach

// Replay list part L. Sound and buzz entries are only added to events: their callbacks may enter the core again.
function replayList(ctx, L, events) {
  let blend = '', fill = 0; // fill: list index of the color that fillStyle holds, or 0
  for (let i = 0, a, op, n; i < L.length; i = a + n) {
    op = L[i] >> 4; n = L[i] & 15; a = i + 1;
    if (op < CTX_CALLS.length) {
      const call = CTX_CALLS[op];
      if (op === 5) fill = 0;
      if (n === 0) ctx[call]();
      else if (n === 1) ctx[call](L[a]);
      else if (n === 2) ctx[call](L[a], L[a + 1]);
      else if (n === 4) ctx[call](L[a], L[a + 1], L[a + 2], L[a + 3]);
      else if (n === 5) ctx[call](L[a], L[a + 1], L[a + 2], L[a + 3], L[a + 4]);
      else ctx[call](L[a], L[a + 1], L[a + 2], L[a + 3], L[a + 4], L[a + 5], L[a + 6]);
    } else if (op === 25) {
      ctx.beginPath(); ctx.moveTo(L[a], L[a + 1]); ctx.lineTo(L[a + 2], L[a + 3]); ctx.lineTo(L[a + 4], L[a + 5]); ctx.closePath();
    } else if (op === 15) {
      if (fill && !L[a] && L[fill + 1] === L[a + 1] && L[fill + 2] === L[a + 2] && L[fill + 3] === L[a + 3]) continue;
      const c = L[a + 1], css = `rgba(${(c >>> 24) & 255},${(c >>> 16) & 255},${(c >>> 8) & 255},${L[a + 2].toFixed(L[a + 3])})`;
      if (L[a]) ctx.strokeStyle = css; else { ctx.fillStyle = css; fill = a; }
    } else if (op === 16) ctx.lineWidth = L[a];
    else if (op === 17) {
      if (L[a]) { blend = ctx.globalCompositeOperation; ctx.globalCompositeOperation = 'lighter'; } else ctx.globalCompositeOperation = blend;
    } else if (op === 18 || op === 19) {
      const g = op === 18 ? ctx.createLinearGradient(0, 0, 0, L[a]) : ctx.createRadialGradient(L[a], L[a + 1], L[a + 2], L[a + 3], L[a + 4], L[a + 5]);
      g.addColorStop(0, rgbaCss(L[a + n - 2])); g.addColorStop(1, rgbaCss(L[a + n - 1])); ctx.fillStyle = g; fill = 0;
    } else if (op === 20) {
      if (typeof ctx.roundRect === 'function') ctx.roundRect(L[a], L[a + 1], L[a + 2], L[a + 3], L[a + 4]);
      else ctx.rect(L[a], L[a + 1], L[a + 2], L[a + 3]);
    } else if (op === 21) {
      ctx.font = L[a] ? `700 ${L[a + 1].toFixed(1)}px "SF Pro Display",-apple-system,system-ui,sans-serif` : `700 ${L[a + 1]}px ui-monospace,SFMono-Regular,Menlo,monospace`;
      ctx.textAlign = ALIGN[L[a + 2]] || 'left'; ctx.textBaseline = L[a] ? 'middle' : 'alphabetic';
    } else if (op === 22) ctx.fillText(TD.decode(new Uint8Array(webCore.ex.memory.buffer, webCore.bufPtr + L[a], L[a + 1])), L[a + 2], L[a + 3]);
    else events?.push(L.slice(a, a + n));
  }
}

function replayAgdl(ctx, frame, mode, audio = null, hapticsEnabled = false, lastSfxCommit = { seq: -1 }) {
  const { dv, cmdCount, vw, vh, commitSeq } = frame, end = Math.min(frame.totalBytes | 0, dv.byteLength), sc = wcStage(dv, end, false);
  if (!sc) return;
  const { ex, bufPtr } = webCore, events = commitSeq !== lastSfxCommit.seq ? [] : null;
  lastSfxCommit.seq = commitSeq;
  ex.ag_wc_canvas_plan(bufPtr, end, mode === FULL ? cmdCount : 1 << 30, mode, sc);
  for (let n; (n = ex.ag_wc_canvas_next(bufPtr, sc, mode, vw, vh)) > 0;) {
    LIST.set(new Float64Array(ex.memory.buffer, sc + C2D_LIST, n));
    replayList(ctx, LIST.subarray(0, n), events);
  }
  for (const e of events ?? []) {
    if (e.length === 4) audio?.trigger(e[0], e[1], e[2], e[3]);
    else if (hapticsEnabled) { try { navigator.vibrate(e[0]); } catch (_) {} }
  }
}

export function renderAgdlToCanvas2D(ctx, frame, audio = null, hapticsEnabled = true, lastSfxCommit = { seq: -1 }) {
  if (frame?.dv) replayAgdl(ctx, frame, FULL, audio, hapticsEnabled, lastSfxCommit);
}
