/* AMPK WebAssembly browser/Node/Bun loader (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.9 and 7.11).
 * Pure ASCII, zero dependencies. Feature-detects SIMD128 vs Relaxed SIMD via WebAssembly.validate,
 * strictly parses and gates the module's initial memory extent before instantiation, enforces the
 * caller's ceiling across opens, drives two-stage async open in <= 8 MiB chunks, and runs zero-grow inference. */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.AmpkWasm = factory();
}(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';
  const PAGE = 65536, PREFIX = 1152, STAGE_MAX = 8 * 1024 * 1024, GIB = 1024 * 1024 * 1024;
  const ERR_ARG = 1, ERR_FORMAT = 2, ERR_MEMORY = 3, ERR_UNSUP = 4;
  const IMAGE_MAX_EDGE = 4096, IMAGE_MAX_STRIDE = 1048576;
  const SIMD_PROBE = new Uint8Array([
    0x00,0x61,0x73,0x6d,0x01,0x00,0x00,0x00,0x01,0x07,0x01,0x60,0x02,0x7b,0x7b,0x01,
    0x7b,0x03,0x02,0x01,0x00,0x0a,0x0b,0x01,0x09,0x00,0x20,0x00,0x20,0x01,0xfd,0x9c,0x01,0x0b,
  ]);
  const RELAXED_PROBE = new Uint8Array([
    0x00,0x61,0x73,0x6d,0x01,0x00,0x00,0x00,0x01,0x08,0x01,0x60,0x03,0x7b,0x7b,0x7b,
    0x01,0x7b,0x03,0x02,0x01,0x00,0x0a,0x0d,0x01,0x0b,0x00,0x20,0x00,0x20,0x01,0x20,
    0x02,0xfd,0x93,0x02,0x0b,
  ]);
  const enc = new TextEncoder(), dec = new TextDecoder();

  function makeErr(code, msg) {
    const e = new Error('AMPK error ' + code + (msg ? ': ' + msg : ''));
    e.code = code;
    return e;
  }

  function validateCeiling(v) {
    if (typeof v !== 'number' || !Number.isFinite(v) || v <= 0 || !Number.isSafeInteger(Math.floor(v))) {
      throw makeErr(ERR_ARG, 'memoryCeiling must be a positive finite integer');
    }
    return Math.floor(v);
  }

  function detectWasmTier() {
    if (typeof WebAssembly !== 'object' || typeof WebAssembly.validate !== 'function') return 'none';
    if (WebAssembly.validate(RELAXED_PROBE)) return 'relaxed';
    if (WebAssembly.validate(SIMD_PROBE)) return 'simd128';
    return 'none';
  }

  function defaultCeilingBytes(nav) {
    const n = nav !== undefined ? nav : (typeof navigator !== 'undefined' ? navigator : null);
    const dm = n && typeof n.deviceMemory === 'number' ? n.deviceMemory : NaN;
    if (Number.isFinite(dm) && dm > 0) return Math.min(Math.floor((dm / 2) * GIB), 4 * GIB);
    return GIB;
  }

  /* Strict pre-instantiation Wasm binary Memory section parser (Section 7.9):
   * requires Wasm v1 header, zero imported memories, and exactly one defined wasm32 non-shared memory. */
  function parseInitialMemoryBytes(bytes) {
    const u = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
    if (u.length < 8 || u[0] !== 0 || u[1] !== 0x61 || u[2] !== 0x73 || u[3] !== 0x6d ||
        u[4] !== 1 || u[5] !== 0 || u[6] !== 0 || u[7] !== 0) {
      throw makeErr(ERR_FORMAT, 'invalid wasm v1 header');
    }
    let p = 8;
    const uleb = (lim) => {
      let v = 0, s = 0;
      for (let i = 0; i < 5; i++) {
        if (p >= lim) throw makeErr(ERR_FORMAT, 'truncated wasm leb128');
        const b = u[p++];
        if (i === 4 && (b & 0xf0) !== 0) throw makeErr(ERR_FORMAT, 'wasm uleb32 overflow');
        v |= (b & 0x7f) << s;
        if ((b & 0x80) === 0) return v >>> 0;
        s += 7;
      }
      throw makeErr(ERR_FORMAT, 'bad wasm leb128');
    };
    const skipStr = (lim) => {
      const n = uleb(lim);
      if (p + n > lim) throw makeErr(ERR_FORMAT, 'truncated wasm name');
      p += n;
    };
    let foundMem = false, initPages = 0;
    while (p < u.length) {
      const id = u[p++], sz = uleb(u.length), end = p + sz;
      if (end > u.length) throw makeErr(ERR_FORMAT, 'truncated wasm section');
      if (id === 2) {
        const cnt = uleb(end);
        for (let i = 0; i < cnt; i++) {
          skipStr(end);
          skipStr(end);
          if (p >= end) throw makeErr(ERR_FORMAT, 'truncated import');
          const kind = u[p++];
          if (kind === 0) uleb(end);
          else if (kind === 1) { p++; const fl = uleb(end); uleb(end); if (fl & 1) uleb(end); }
          else if (kind === 2) throw makeErr(ERR_UNSUP, 'imported wasm memory unsupported');
          else if (kind === 3) { p += 2; }
          else throw makeErr(ERR_FORMAT, 'unknown import kind');
          if (p > end) throw makeErr(ERR_FORMAT, 'import overran section');
        }
      } else if (id === 5) {
        if (foundMem) throw makeErr(ERR_FORMAT, 'duplicate memory section');
        const cnt = uleb(end);
        if (cnt !== 1) throw makeErr(ERR_UNSUP, 'expected exactly one wasm32 memory');
        const flags = uleb(end);
        if (flags !== 0 && flags !== 1) throw makeErr(ERR_UNSUP, 'unsupported wasm memory flags');
        initPages = uleb(end);
        if (flags === 1) uleb(end);
        if (p !== end) throw makeErr(ERR_FORMAT, 'trailing bytes in memory section');
        foundMem = true;
      }
      p = end;
    }
    if (!foundMem) throw makeErr(ERR_FORMAT, 'missing wasm memory section');
    return initPages * PAGE;
  }

  function cstr(mem, ptr) {
    if (!ptr) return '';
    const u = new Uint8Array(mem.buffer);
    let e = ptr;
    while (e < u.length && u[e] !== 0) e++;
    return dec.decode(u.subarray(ptr, e));
  }

  async function toBytes(src) {
    if (src instanceof Uint8Array) return src;
    if (src instanceof ArrayBuffer) return new Uint8Array(src);
    if (typeof src === 'string') {
      const r = await fetch(src);
      if (!r.ok) throw makeErr(ERR_FORMAT, 'fetch failed: ' + r.status);
      return new Uint8Array(await r.arrayBuffer());
    }
    throw makeErr(ERR_ARG, 'unsupported wasm source');
  }

  class AmpkInstance {
    constructor(inst, tier, ceiling) {
      this._i = inst;
      this.e = inst.exports;
      this.tier = tier;
      this._ceiling = ceiling;
      this._m = 0;
      this._ctl = this.e.ampk_wasm_ctl_buf(0);
      this._stage = this.e.ampk_wasm_stage();
    }
    _dv() { return new DataView(this.e.memory.buffer); }
    _u8() { return new Uint8Array(this.e.memory.buffer); }
    _errMsg() { return cstr(this.e.memory, this._dv().getUint32(this._ctl + 68, true)); }
    _resolveCeiling(o) {
      if (!o || o.memoryCeiling === undefined) return this._ceiling;
      const c = validateCeiling(o.memoryCeiling);
      if (c > this._ceiling) throw makeErr(ERR_MEMORY, 'open memoryCeiling exceeds instance ceiling');
      return c;
    }
    _writeOpts(o, rawCeil) {
      const dv = this._dv(), base = this._ctl;
      this._u8().fill(0, base, base + 56);
      const ceilNum = rawCeil !== undefined ? rawCeil : this._resolveCeiling(o);
      dv.setUint32(base + 0, 0, true);
      dv.setUint32(base + 4, (o && o.maxCtx) >>> 0, true);
      dv.setUint32(base + 8, 1, true);
      dv.setUint32(base + 12, (o && o.backend) >>> 0, true);
      dv.setBigUint64(base + 16, BigInt(ceilNum), true);
      const margin = (o && o.marginBytes !== undefined) ? Math.max(0, Math.floor(o.marginBytes)) : 0;
      if (!Number.isFinite(margin) || !Number.isSafeInteger(margin)) throw makeErr(ERR_ARG, 'invalid marginBytes');
      dv.setBigUint64(base + 24, BigInt(margin), true);
      dv.setUint32(base + 32, (o && o.disableAvailCheck) ? 1 : 0, true);
      dv.setUint32(base + 36, (o && o.disableThreadPinning) ? 1 : 0, true);
      dv.setUint32(base + 40, (o && o.maxInput) >>> 0, true);
      if (o && o.forceTier !== undefined && o.forceTier !== null) {
        if (typeof o.forceTier !== 'string') throw makeErr(ERR_ARG, 'forceTier must be string');
        const fb = enc.encode(o.forceTier);
        if (fb.length > 128 || fb.includes(0)) throw makeErr(ERR_ARG, 'forceTier exceeds 128 bytes or contains NUL');
        const fp = base + 288;
        this._u8().set(fb, fp);
        this._u8()[fp + fb.length] = 0;
        dv.setUint32(base + 44, fp, true);
      }
      if (o && o.metalProfilePolicy !== undefined) {
        if (typeof o.metalProfilePolicy !== 'number' || !Number.isInteger(o.metalProfilePolicy) ||
            o.metalProfilePolicy < 0 || o.metalProfilePolicy > 0xFFFFFFFF) {
          throw makeErr(ERR_ARG, 'invalid metalProfilePolicy');
        }
        dv.setUint32(base + 48, o.metalProfilePolicy >>> 0, true);
      }
      return base;
    }
    initialExtent() { return Number(this.e.ampk_wasm_initial_extent()); }
    retainedBytes() { return Number(this.e.ampk_wasm_retained_bytes()); }
    memoryBytes() { return this.e.memory.buffer.byteLength; }
    metalActiveProfile() { return this.e.ampk_metal_active_profile ? this.e.ampk_metal_active_profile(this._m) : 0; }

    budgetPrefix(prefixBytes, fileSize, opts) {
      if (prefixBytes.length !== PREFIX) throw makeErr(ERR_ARG, 'prefix must be 1152 bytes');
      this._u8().set(prefixBytes, this._stage);
      const op = this._writeOpts(opts || {});
      const bp = this._ctl + 128, ep = this._ctl + 64;
      const rc = this.e.ampk_wasm_budget_prefix(this._stage, PREFIX, BigInt(fileSize), op, bp, ep);
      if (rc !== 0) throw makeErr(rc, this._errMsg());
      const dv = this._dv();
      return {
        totalBytes: Number(dv.getBigUint64(bp + 0, true)),
        ownedBytes: Number(dv.getBigUint64(bp + 8, true)),
        slabBytes: Number(dv.getBigUint64(bp + 40, true)),
        effCtx: dv.getUint32(bp + 64, true),
        effThreads: dv.getUint32(bp + 68, true),
        wasmInitialExtent: Number(dv.getBigUint64(bp + 72, true)),
        wasmRetainedBytes: Number(dv.getBigUint64(bp + 80, true)),
      };
    }

    async open(source, opts) {
      const reader = normalizeSource(source);
      const fsize = reader.size;
      const prefix = await reader.readAt(0, PREFIX);
      if (prefix.length !== PREFIX) throw makeErr(ERR_FORMAT, 'short prefix');
      this._u8().set(prefix, this._stage);
      const op = this._writeOpts(opts || {});
      const rp = this._ctl + 512, gp = this._ctl + 224, ep = this._ctl + 64;
      const rc = this.e.ampk_wasm_open_begin(this._stage, PREFIX, BigInt(fsize), op, rp, gp, ep);
      if (rc !== 0) throw makeErr(rc, this._errMsg());
      const dv0 = this._dv();
      const gen = dv0.getUint32(gp, true);
      const count = dv0.getUint32(rp, true);
      const reqs = [];
      for (let i = 0; i < count; i++) {
        const b = rp + 8 + i * 24;
        reqs.push({
          id: dv0.getUint32(b, true),
          stage: dv0.getUint32(b + 4, true),
          offset: Number(dv0.getBigUint64(b + 8, true)),
          length: Number(dv0.getBigUint64(b + 16, true)),
        });
      }
      try {
        for (let pass = 0; pass < 2; pass++) {
          for (const q of reqs) {
            const isStruct = q.stage === 1;
            if ((pass === 0 && !isStruct) || (pass === 1 && isStruct)) continue;
            for (let pos = 0; pos < q.length;) {
              const want = Math.min(STAGE_MAX, q.length - pos);
              const chunk = await reader.readAt(q.offset + pos, want);
              if (chunk.length !== want) throw makeErr(ERR_FORMAT, 'short chunk');
              this._u8().set(chunk, this._stage);
              const wrc = this.e.ampk_wasm_open_write(gen, q.id, pos, want, ep);
              if (wrc !== 0) throw makeErr(wrc, this._errMsg());
              pos += want;
            }
          }
        }
        const finalLen = await reader.finalSize();
        const mp = this._ctl + 228;
        const frc = this.e.ampk_wasm_open_finish(gen, BigInt(finalLen), mp, ep);
        if (frc !== 0) throw makeErr(frc, this._errMsg());
        this._m = this._dv().getUint32(mp, true);
        return this;
      } catch (err) {
        this.e.ampk_wasm_open_abort(gen);
        throw err;
      }
    }

    tokenize(text, parseSpecial) {
      const tb = text instanceof Uint8Array ? text : enc.encode(String(text));
      if (tb.length > 65536) throw makeErr(ERR_ARG, 'input exceeds 65536 bytes');
      const inPtr = this._stage, outPtr = this._stage + 65536, np = this._ctl + 232, ep = this._ctl + 64;
      this._u8().set(tb, inPtr);
      const rc = this.e.ampk_tokenize(this._m, inPtr, tb.length, parseSpecial ? 1 : 0, outPtr, 65536, np, ep);
      if (rc !== 0) throw makeErr(rc, this._errMsg());
      const n = this._dv().getInt32(np, true);
      return new Int32Array(this.e.memory.buffer, outPtr, n).slice();
    }

    tokenBytes(id) {
      const pp = this._ctl + 236, lp = this._ctl + 240;
      const rc = this.e.ampk_token_bytes(this._m, id | 0, pp, lp);
      if (rc !== 0) throw makeErr(rc, 'bad token id');
      const dv = this._dv();
      const ptr = dv.getUint32(pp, true), len = dv.getUint32(lp, true);
      return this._u8().slice(ptr, ptr + len);
    }

    prefill(tokens) {
      const n = tokens.length;
      if (n * 4 > STAGE_MAX) throw makeErr(ERR_ARG, 'too many tokens');
      const ptr = this._stage, ep = this._ctl + 64;
      const dst = new Int32Array(this.e.memory.buffer, ptr, n);
      for (let i = 0; i < n; i++) dst[i] = tokens[i] | 0;
      const rc = this.e.ampk_prefill(this._m, ptr, n, ep);
      if (rc !== 0) throw makeErr(rc, this._errMsg());
    }

    append(token) {
      const rc = this.e.ampk_append(this._m, token | 0, this._ctl + 64);
      if (rc !== 0) throw makeErr(rc, this._errMsg());
    }

    _writeSamp(s) {
      const dv = this._dv(), b = this._ctl + 80;
      dv.setFloat64(b + 0, s && s.temperature !== undefined ? s.temperature : 0, true);
      dv.setInt32(b + 8, s && s.topK !== undefined ? (s.topK | 0) : 0, true);
      dv.setFloat64(b + 16, s && s.topP !== undefined ? s.topP : 1.0, true);
      dv.setFloat64(b + 24, s && s.minP !== undefined ? s.minP : 0.0, true);
      dv.setFloat64(b + 32, s && s.repetitionPenalty !== undefined ? s.repetitionPenalty : 1.0, true);
      dv.setBigUint64(b + 40, BigInt(s && s.seed !== undefined ? s.seed : 0), true);
      return b;
    }

    sample(s) {
      const tp = this._ctl + 244, ep = this._ctl + 64;
      const rc = this.e.ampk_sample(this._m, this._writeSamp(s), tp, ep);
      if (rc !== 0) throw makeErr(rc, this._errMsg());
      return this._dv().getInt32(tp, true);
    }

    decode(s) {
      const tp = this._ctl + 244, ep = this._ctl + 64;
      const rc = this.e.ampk_decode(this._m, this._writeSamp(s), tp, ep);
      if (rc !== 0) throw makeErr(rc, this._errMsg());
      return this._dv().getInt32(tp, true);
    }

    logits() {
      const vp = this._ctl + 248;
      const ptr = this.e.ampk_logits(this._m, vp);
      const n = this._dv().getInt32(vp, true);
      return ptr ? new Float32Array(this.e.memory.buffer, ptr, n) : null;
    }

    reset(keepPos) {
      const rc = this.e.ampk_reset(this._m, (keepPos || 0) | 0, this._ctl + 64);
      if (rc !== 0) throw makeErr(rc, this._errMsg());
    }

    _speechExport(name) {
      // Text-only modules ship without the speech exports: report AMPK_ERR_UNSUPPORTED, never a TypeError.
      const fn = this.e[name];
      if (typeof fn !== 'function') throw makeErr(ERR_UNSUP, 'wasm module lacks speech export ' + name);
      return fn;
    }

    audioEncode(pcm) {
      const enc = this._speechExport('ampk_audio_encode');
      const f = pcm instanceof Float32Array ? pcm : new Float32Array(pcm);
      const n = f.length;
      if (n * 4 > STAGE_MAX) throw makeErr(ERR_ARG, 'PCM input exceeds staging buffer');
      const ptr = this._stage, ep = this._ctl + 64;
      if (n > 0) new Float32Array(this.e.memory.buffer, ptr, n).set(f);
      const rc = enc(this._m, n > 0 ? ptr : 0, n | 0, ep);
      if (rc !== 0) throw makeErr(rc, this._errMsg());
    }

    vadStep(pcm512) {
      const step = this._speechExport('ampk_vad_step');
      const f = pcm512 instanceof Float32Array ? pcm512 : new Float32Array(pcm512);
      if (f.length !== 512) throw makeErr(ERR_ARG, 'vadStep requires 512 samples');
      const ptr = this._stage, pp = this._ctl + 252, ep = this._ctl + 64;
      new Float32Array(this.e.memory.buffer, ptr, 512).set(f);
      const rc = step(this._m, ptr, pp, ep);
      if (rc !== 0) throw makeErr(rc, this._errMsg());
      return this._dv().getFloat32(pp, true);
    }

    vadReset() {
      const rc = this._speechExport('ampk_vad_reset')(this._m, this._ctl + 64);
      if (rc !== 0) throw makeErr(rc, this._errMsg());
    }

    /* Embeds an RGB8 image (rows `stride` bytes apart) through the image-ingress buffer (Section 7.2), checking in
     * ampk_image_embed's order: no open model is AMPK_ERR_ARG; a module without the vision exports, a non-vision
     * model or a model without an ingress buffer is AMPK_ERR_UNSUPPORTED; then `rgb` must be a Uint8Array or
     * Uint8ClampedArray, width and height safe integers in 1 .. max_input (the open's effective edge limit),
     * stride a safe integer in 3 * width .. 2^20, and `rgb` at least (height - 1) * stride + 3 * width bytes long.
     * Every check runs on the caller's original values before any byte reaches the ingress buffer. Rows are
     * repacked tightly and the embedding is returned as a copy. */
    imageEmbed(rgb, width, height, stride) {
      if (!this._m) throw makeErr(ERR_ARG, 'no open model');
      const fn = this.e.ampk_image_embed, ingFn = this.e.ampk_wasm_image_ingress;
      if (typeof fn !== 'function' || typeof ingFn !== 'function') {
        throw makeErr(ERR_UNSUP, 'wasm module lacks vision export ampk_image_embed');
      }
      const cp = this._ctl + 264, op = this._ctl + 256, dp = this._ctl + 260, ep = this._ctl + 64;
      const ing = ingFn(cp) >>> 0;
      const cap = ing ? this._dv().getUint32(cp, true) >>> 0 : 0;
      if (!ing || cap === 0) throw makeErr(ERR_UNSUP, 'model has no image-ingress buffer');
      if (!(rgb instanceof Uint8Array || rgb instanceof Uint8ClampedArray)) {
        throw makeErr(ERR_ARG, 'rgb must be a Uint8Array or Uint8ClampedArray');
      }
      // The ingress buffer holds 3 * max_input^2 bytes, so max_input is its exact integer root.
      let maxEdge = Math.floor(Math.sqrt(cap / 3));
      while (maxEdge > 0 && 3 * maxEdge * maxEdge > cap) maxEdge--;
      while (3 * (maxEdge + 1) * (maxEdge + 1) <= cap) maxEdge++;
      if (maxEdge > IMAGE_MAX_EDGE) maxEdge = IMAGE_MAX_EDGE;
      const st = stride === undefined ? 3 * width : stride;
      if (!Number.isSafeInteger(width) || !Number.isSafeInteger(height) || !Number.isSafeInteger(st) ||
          width < 1 || height < 1 || width > maxEdge || height > maxEdge ||
          st < 3 * width || st > IMAGE_MAX_STRIDE || rgb.length < (height - 1) * st + 3 * width) {
        throw makeErr(ERR_ARG, 'invalid image size, stride or short buffer (max_input ' + maxEdge + ')');
      }
      const w = width, h = height, tight = 3 * w * h;
      const mem = this._u8();
      for (let y = 0; y < h; y++) mem.set(rgb.subarray(y * st, y * st + 3 * w), ing + y * 3 * w);
      const rc = fn(this._m, ing, tight, w, h, 3 * w, op, dp, ep);
      if (rc !== 0) throw makeErr(rc, this._errMsg());
      const dv = this._dv();
      const ptr = dv.getUint32(op, true), n = dv.getInt32(dp, true);
      return new Float32Array(this.e.memory.buffer, ptr, n).slice();
    }

    close() {
      if (this._m) {
        this.e.ampk_close(this._m);
        this._m = 0;
      }
    }
  }

  function normalizeSource(src) {
    if (src && typeof src.readAt === 'function' && typeof src.size === 'number') {
      if (typeof src.finalSize !== 'function') {
        throw makeErr(ERR_ARG, 'custom source requires finalSize() to verify final byte length');
      }
      return src;
    }
    if (src instanceof Uint8Array || src instanceof ArrayBuffer) {
      const u = src instanceof Uint8Array ? src : new Uint8Array(src);
      return { size: u.length, readAt: async (o, l) => u.subarray(o, o + l), finalSize: async () => u.length };
    }
    if (typeof Blob !== 'undefined' && src instanceof Blob) {
      return {
        size: src.size,
        readAt: async (o, l) => new Uint8Array(await src.slice(o, o + l).arrayBuffer()),
        finalSize: async () => src.size,
      };
    }
    throw makeErr(ERR_ARG, 'unsupported package source');
  }

  async function instantiate(modules, opts) {
    const tier = (opts && opts.forceModule) || detectWasmTier();
    if (tier === 'none') throw makeErr(ERR_UNSUP, 'WebAssembly SIMD128 unsupported');
    const chosen = (tier === 'relaxed' && modules.relaxed) ? 'relaxed' : 'simd128';
    const src = chosen === 'relaxed' ? modules.relaxed : modules.simd128;
    if (!src) throw makeErr(ERR_ARG, 'missing wasm module for tier ' + chosen);
    const bytes = await toBytes(src);
    const ceil = validateCeiling(opts && opts.memoryCeiling !== undefined ? opts.memoryCeiling : defaultCeilingBytes());
    const initExt = parseInitialMemoryBytes(bytes);
    if (initExt > ceil) throw makeErr(ERR_MEMORY, 'initial wasm extent exceeds ceiling');
    const res = await WebAssembly.instantiate(bytes, (opts && opts.imports) || {});
    const inst = res.instance || res;
    return new AmpkInstance(inst, chosen === 'relaxed' ? 'wasm_relaxed' : 'wasm_simd128', ceil);
  }

  return { detectWasmTier, defaultCeilingBytes, parseInitialMemoryBytes, instantiate, AmpkInstance };
}));
