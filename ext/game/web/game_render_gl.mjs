// ext/game/web/game_render_gl.mjs -- Zero-dependency WebGL2 instanced AGDL v1 geometry layer.
// Renders rects, rotated lines/beams, circles, glow rings (with exact inner radius), and starfields
// in one instanced draw call; text overlays stay on Canvas2D (or a paired overlay canvas).

const VS_SRC = `#version 300 es
precision highp float;
layout(location=0) in vec2 aQuad;
layout(location=1) in vec4 aRect;     // cx, cy, hw, hh
layout(location=2) in vec4 aColor;    // r, g, b, a
layout(location=3) in vec4 aExtra;    // shape (0=rect,1=circle,2=ring), cosR, sinR, innerRatio
uniform vec2 uViewport;
out vec2 vLocal;
out vec4 vColor;
out float vShape;
out float vInner;
void main() {
  vec2 scaled = aQuad * aRect.zw;
  vec2 rot = vec2(scaled.x * aExtra.y - scaled.y * aExtra.z, scaled.x * aExtra.z + scaled.y * aExtra.y);
  vec2 pos = aRect.xy + rot;
  vec2 ndc = (pos / uViewport) * 2.0 - 1.0;
  gl_Position = vec4(ndc.x, -ndc.y, 0.0, 1.0);
  vLocal = aQuad;
  vColor = aColor;
  vShape = aExtra.x;
  vInner = aExtra.w;
}`;

const FS_SRC = `#version 300 es
precision highp float;
in vec2 vLocal;
in vec4 vColor;
in float vShape;
in float vInner;
out vec4 oColor;
void main() {
  float a = vColor.a;
  if (vShape > 0.5) {
    float r = length(vLocal);
    if (r > 1.0) discard;
    if (vShape > 1.5) {
      if (r < vInner) discard;
      a *= smoothstep(1.0, 0.92, r) * smoothstep(vInner, min(0.99, vInner + 0.08), r);
    } else {
      a *= smoothstep(1.0, 0.86, r);
    }
  }
  oColor = vec4(vColor.rgb, a);
}`;

const MAX_INSTANCES = 8192;
const FLOATS_PER_INST = 12; // cx, cy, hw, hh, r, g, b, a, shape, cosR, sinR, innerRatio

export class AlienWebGL2Renderer {
  constructor(canvas) {
    this.canvas = canvas;
    this.gl = null;
    this.prog = null;
    this.vao = null;
    this.qBuf = null;
    this.instBuf = null;
    this.uViewport = null;
    this.data = new Float32Array(MAX_INSTANCES * FLOATS_PER_INST);
    this.count = 0;
    this.ready = false;
    this.contextLost = false;
    this._onLost = (e) => { e.preventDefault?.(); this.contextLost = true; this.ready = false; };
    this._onRestored = () => { this.contextLost = false; this._init(); };
    this._init();
  }

  _compile(gl, type, src) {
    const sh = gl.createShader(type);
    gl.shaderSource(sh, src);
    gl.compileShader(sh);
    if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) {
      gl.deleteShader(sh);
      return null;
    }
    return sh;
  }

  _init() {
    if (!this.canvas || typeof this.canvas.getContext !== 'function') return;
    let gl = null;
    try { gl = this.canvas.getContext('webgl2', { alpha: false, antialias: true, powerPreference: 'high-performance' }); }
    catch (_) { gl = null; }
    if (!gl) return;
    const vs = this._compile(gl, gl.VERTEX_SHADER, VS_SRC);
    const fs = this._compile(gl, gl.FRAGMENT_SHADER, FS_SRC);
    if (!vs || !fs) {
      if (vs) gl.deleteShader(vs);
      if (fs) gl.deleteShader(fs);
      return;
    }
    const prog = gl.createProgram();
    gl.attachShader(prog, vs);
    gl.attachShader(prog, fs);
    gl.linkProgram(prog);
    gl.deleteShader(vs);
    gl.deleteShader(fs);
    if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) {
      gl.deleteProgram(prog);
      return;
    }

    const vao = gl.createVertexArray();
    gl.bindVertexArray(vao);
    const quad = new Float32Array([-1, -1, 1, -1, -1, 1, 1, -1, 1, 1, -1, 1]);
    const qBuf = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, qBuf);
    gl.bufferData(gl.ARRAY_BUFFER, quad, gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);

    const instBuf = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, instBuf);
    gl.bufferData(gl.ARRAY_BUFFER, this.data.byteLength, gl.DYNAMIC_DRAW);
    const stride = FLOATS_PER_INST * 4;
    gl.enableVertexAttribArray(1);
    gl.vertexAttribPointer(1, 4, gl.FLOAT, false, stride, 0);
    gl.vertexAttribDivisor(1, 1);
    gl.enableVertexAttribArray(2);
    gl.vertexAttribPointer(2, 4, gl.FLOAT, false, stride, 16);
    gl.vertexAttribDivisor(2, 1);
    gl.enableVertexAttribArray(3);
    gl.vertexAttribPointer(3, 4, gl.FLOAT, false, stride, 32);
    gl.vertexAttribDivisor(3, 1);
    gl.bindVertexArray(null);

    this.gl = gl;
    this.prog = prog;
    this.vao = vao;
    this.qBuf = qBuf;
    this.instBuf = instBuf;
    this.uViewport = gl.getUniformLocation(prog, 'uViewport');
    this.canvas.addEventListener?.('webglcontextlost', this._onLost);
    this.canvas.addEventListener?.('webglcontextrestored', this._onRestored);
    this.ready = true;
  }

  dispose() {
    this.ready = false;
    this.canvas?.removeEventListener?.('webglcontextlost', this._onLost);
    this.canvas?.removeEventListener?.('webglcontextrestored', this._onRestored);
    if (this.gl) {
      if (this.vao) this.gl.deleteVertexArray(this.vao);
      if (this.qBuf) this.gl.deleteBuffer(this.qBuf);
      if (this.instBuf) this.gl.deleteBuffer(this.instBuf);
      if (this.prog) this.gl.deleteProgram(this.prog);
    }
    this.vao = null; this.qBuf = null; this.instBuf = null; this.prog = null; this.gl = null;
  }

  _push(cx, cy, hw, hh, rgba, shape, cosR = 1, sinR = 0, innerRatio = 0.72) {
    if (this.count >= MAX_INSTANCES) return;
    const o = this.count * FLOATS_PER_INST;
    const d = this.data;
    d[o] = cx; d[o + 1] = cy; d[o + 2] = hw; d[o + 3] = hh;
    d[o + 4] = ((rgba >>> 24) & 255) / 255;
    d[o + 5] = ((rgba >>> 16) & 255) / 255;
    d[o + 6] = ((rgba >>> 8) & 255) / 255;
    d[o + 7] = (rgba & 255) / 255;
    d[o + 8] = shape; d[o + 9] = cosR; d[o + 10] = sinR; d[o + 11] = innerRatio;
    this.count++;
  }

  renderAgdl(frame) {
    if (!this.ready || this.contextLost || !frame || !frame.dv) return false;
    const gl = this.gl;
    const dv = frame.dv;
    const end = Math.min(frame.totalBytes | 0, dv.byteLength);
    if (end < 40) return false;
    this.count = 0;
    let clearRgba = 0x080D1AFF;
    let off = 40;
    while (off + 8 <= end) {
      const hdr = dv.getUint32(off, true);
      const op = hdr & 255;
      if (op === 1) {
        clearRgba = dv.getUint32(off + 4, true); off += 8;
      } else if (op === 2) {
        if (off + 28 > end) break;
        const x = dv.getFloat32(off + 4, true), y = dv.getFloat32(off + 8, true);
        const w = dv.getFloat32(off + 12, true), h = dv.getFloat32(off + 16, true);
        const rgba = dv.getUint32(off + 20, true);
        this._push(x + w * 0.5, y + h * 0.5, w * 0.5, h * 0.5, rgba, 0);
        off += 28;
      } else if (op === 3) {
        if (off + 24 > end) break;
        const cx = dv.getFloat32(off + 4, true), cy = dv.getFloat32(off + 8, true);
        const r = dv.getFloat32(off + 12, true), rgba = dv.getUint32(off + 16, true);
        this._push(cx, cy, r, r, rgba, 1);
        off += 24;
      } else if (op === 4) {
        if (off + 28 > end) break;
        const x0 = dv.getFloat32(off + 4, true), y0 = dv.getFloat32(off + 8, true);
        const x1 = dv.getFloat32(off + 12, true), y1 = dv.getFloat32(off + 16, true);
        const w = Math.max(1.5, dv.getFloat32(off + 20, true)), rgba = dv.getUint32(off + 24, true);
        const dx = x1 - x0, dy = y1 - y0;
        const len = Math.hypot(dx, dy);
        if (len > 1e-4) {
          this._push((x0 + x1) * 0.5, (y0 + y1) * 0.5, len * 0.5, w * 0.5, rgba, 0, dx / len, dy / len);
        }
        off += 28;
      } else if (op === 5) {
        if (off + 32 > end) break; off += 32;
      } else if (op === 6) {
        const tlen = (hdr >>> 16) & 65535;
        const rec = 24 + ((tlen + 3) & ~3);
        if (off + rec > end) break;
        off += rec;
      } else if (op === 7) {
        if (off + 20 > end) break;
        const stars = Math.min(256, (hdr >>> 16) & 65535);
        let seed = dv.getUint32(off + 4, true) || 1337;
        const scroll = dv.getFloat32(off + 8, true), rgba = dv.getUint32(off + 16, true);
        const vw = frame.vw || 360, vh = frame.vh || 640;
        for (let s = 0; s < stars; s++) {
          seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
          const sx = ((seed >>> 8) % (vw * 10)) * 0.1;
          seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
          const sy = ((((seed >>> 8) % (vh * 10)) * 0.1) + scroll) % vh;
          this._push(sx, sy, 1.2, 1.2, rgba, 1);
        }
        off += 20;
      } else if (op === 8) {
        if (off + 28 > end) break;
        const cx = dv.getFloat32(off + 4, true), cy = dv.getFloat32(off + 8, true);
        const rIn = dv.getFloat32(off + 12, true), rOut = dv.getFloat32(off + 16, true);
        const rgba = dv.getUint32(off + 20, true);
        const ratio = rOut > 1e-4 ? Math.max(0.05, Math.min(0.95, rIn / rOut)) : 0.72;
        this._push(cx, cy, rOut, rOut, rgba, 2, 1, 0, ratio);
        off += 28;
      } else if (op === 9) {
        if (off + 36 > end) break;
        const cx = dv.getFloat32(off + 4, true), cy = dv.getFloat32(off + 8, true);
        const w = dv.getFloat32(off + 12, true), h = dv.getFloat32(off + 16, true);
        const rot = dv.getFloat32(off + 20, true), rgba = dv.getUint32(off + 24, true);
        this._push(cx, cy, w * 0.5, h * 0.5, rgba, 1, Math.cos(rot), Math.sin(rot));
        off += 36;
      } else if (op === 10) {
        if (off + 20 > end) break; off += 20;
      } else if (op === 11) {
        if (off + 12 > end) break; off += 12;
      } else if (op === 12) {
        if (off + 16 > end) break; off += 16;
      } else break;
    }

    gl.viewport(0, 0, this.canvas.width, this.canvas.height);
    gl.clearColor(((clearRgba >>> 24) & 255) / 255, ((clearRgba >>> 16) & 255) / 255, ((clearRgba >>> 8) & 255) / 255, 1.0);
    gl.clear(gl.COLOR_BUFFER_BIT);
    if (this.count > 0) {
      gl.enable(gl.BLEND);
      gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);
      gl.useProgram(this.prog);
      gl.uniform2f(this.uViewport, frame.vw || 360, frame.vh || 640);
      gl.bindVertexArray(this.vao);
      gl.bindBuffer(gl.ARRAY_BUFFER, this.instBuf);
      gl.bufferSubData(gl.ARRAY_BUFFER, 0, this.data.subarray(0, this.count * FLOATS_PER_INST));
      gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, this.count);
      gl.bindVertexArray(null);
    }
    return true;
  }
}
