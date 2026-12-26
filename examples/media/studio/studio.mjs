/**
 * Alien Mobile Media Studio -- Thin DOM/Canvas/File/Wasm32 mount shim.
 * Pixel, EXIF, and XMP work runs in zero-import studio_core.wasm (studio_core_wasm.aln). Decode plans, the output format
 * table, encode statistics, byte counts, and the frame readout come from the pure studio_view.aln behind its `sc_json`
 * export; upload, status, and error messages are written here. build_studio.aln serves this shim from one self-contained
 * <OUT_DIR> (index.html, studio.css, index.mjs, both .wasm files).
 */

const AMM_ERR_UNSUPPORTED_FORMAT = 2, AMM_PIX_GRAY8 = 1, AMM_PIX_RGB8 = 2, AMM_PIX_RGBA8 = 3;
const AMM_FMT_PNG = 1, AMM_FMT_WEBP_VP8 = 3, AMM_FMT_JPEG = 4;
const STUDIO_MAX_UPLOAD_BYTES = 16 * 1024 * 1024;
export const STUDIO_WASM_OPTS = { expectedProfile: 1, inCap: 64 * 1024 * 1024, outCap: 64 * 1024 * 1024 };
export const studioDecodeLimits = (autoOrient) => ({
  maxWidth: 4096, maxHeight: 4096, maxPixels: 16_777_216, maxBytes: 64 * 1024 * 1024,
  maxInputBytes: 16 * 1024 * 1024, maxOutputBytes: 64 * 1024 * 1024, autoOrient: Boolean(autoOrient),
});

const TE = new TextEncoder(), TD = new TextDecoder('utf-8', { ignoreBOM: true });
const CORE_EXPORTS = (
  'alien_lib_init alien_wasm_alloc alien_wasm_free sc_abi_version sc_inject_jpeg_exif sc_inject_jpeg_xmp sc_to_rgba8 '
  + 'sc_rgba_to_rgb8 sc_rgba_to_nv21 sc_preserve_alpha sc_gen_sample_rgba sc_sanitize_xmp sc_json'
).split(' ');
let _core = null;

function instantiateCore(src) {
  const mod = src instanceof WebAssembly.Module ? src : new WebAssembly.Module(src);
  if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('studio_core.wasm must have 0 host imports');
  const e = new WebAssembly.Instance(mod, {}).exports;
  if (!(e.memory instanceof WebAssembly.Memory)) throw new Error('studio_core.wasm missing memory');
  for (const sym of CORE_EXPORTS) if (typeof e[sym] !== 'function') throw new Error(`studio_core missing ${sym}`);
  const rc = e.alien_lib_init();
  if (rc !== 0 && rc !== 0n) throw new Error(`studio_core init failed (${rc})`);
  if (e.sc_abi_version() !== 2) throw new Error('studio_core ABI mismatch');
  return { mod, e };
}

export function initStudioCore(src) { _core = src ? instantiateCore(src) : null; return _core !== null; }

// Every i32 Wasm argument must be an exact i32 integer: ToInt32 would silently wrap it mod 2^32.
const isI32 = (v) => Number.isInteger(v) && v === (v | 0);
const assertU8 = (b, fn) => { if (!(b instanceof Uint8Array)) throw new TypeError(`${fn}: Uint8Array required`); };
function assertDims(buf, w, h, bpp, fn) {
  assertU8(buf, fn);
  if (!isI32(w) || !isI32(h) || w <= 0 || h <= 0 || buf.byteLength < w * h * bpp) throw new RangeError(`${fn}: invalid dims/buffer`);
}

/** Call core export `fn`(span and length of each of `bufs`, ...ints, output span, cap) and return a copy of its output.
 * Omit `cap` when `fn` has no output span and overwrites its first buffer; any other `cap` must be a positive size.
 * Every span is a live alien_wasm_alloc block re-checked against linear memory (see span-ok? in studio_core_wasm.aln).
 * A trapped instance is replaced and never reused. */
export function core(fn, bufs, ints = [], cap) {
  if (!_core) throw new Error('studio_core.wasm not initialized');
  bufs = [...bufs]; ints = [...ints]; // dense copies: every check sees array holes, and Wasm gets the checked values
  bufs.forEach((b) => assertU8(b, fn));
  if (!ints.every(isI32)) throw new RangeError(`${fn}: invalid integer argument`);
  const { mod, e } = _core, spans = [];
  const alloc = (n) => {
    if (!Number.isSafeInteger(n) || n <= 0 || n > 0x7fffffff) throw new RangeError(`${fn}: invalid buffer size ${n}`);
    const p = Number(e.alien_wasm_alloc(n)) >>> 0;
    if (!p) throw new Error(`${fn}: alien_wasm_alloc(${n}) returned null`);
    if (p + n > e.memory.buffer.byteLength) throw new RangeError(`${fn}: span exceeds linear memory`);
    spans.push([p, n]);
    return p;
  };
  const free = () => { while (spans.length) e.alien_wasm_free(...spans.pop()); };
  try {
    const inPlace = cap === undefined && bufs.length > 0, ptrs = bufs.map((b) => alloc(Math.max(1, b.byteLength)));
    const out = inPlace ? ptrs[0] : alloc(cap);
    bufs.forEach((b, i) => new Uint8Array(e.memory.buffer, ptrs[i], b.byteLength).set(b));
    const rc = e[fn](...bufs.flatMap((b, i) => [ptrs[i], b.byteLength]), ...ints, ...(inPlace ? [] : [out, cap]));
    if (!(rc >= 0 && rc <= (inPlace ? bufs[0].byteLength : cap))) throw new RangeError(`${fn}: rejected (rc=${rc})`);
    const res = new Uint8Array(e.memory.buffer, out, rc).slice();
    free();
    return res;
  } catch (err) {
    let trapped = err instanceof WebAssembly.RuntimeError;
    if (!trapped) try { free(); } catch { trapped = true; }
    if (trapped) { _core = null; try { _core = instantiateCore(mod); } catch {} }
    throw err;
  }
}

const VIEW = { bytes: 0, plan: 1, frame: 2, format: 3, encode: 4 };
/** Answer one pure studio query (see studio-json in studio_view.aln). */
export const studioJson = (kind, q) => JSON.parse(TD.decode(core('sc_json', [TE.encode(JSON.stringify(q))], [VIEW[kind]], 4096)));
/** Byte count text of `n`, or '0 B' when `n` is not a finite number. */
export const fmtBytes = (n) => studioJson('bytes', { n: typeof n === 'number' ? n : null }).s;

// Strips control chars, trims the JS String.prototype.trim Unicode whitespace set, and truncates to maxChars Unicode
// scalars + '...' (scalar-safe: sanitizeXmpPreview('\u{1F600}AB', 2) === '\u{1F600}A...'); accepts XMP up to 1 MiB.
export function sanitizeXmpPreview(xmpText, maxChars = 512) {
  if (typeof xmpText !== 'string' || !xmpText.length) return 'None';
  if (!isI32(maxChars)) throw new RangeError('sanitizeXmpPreview: invalid maxChars');
  const raw = TE.encode(xmpText);
  return TD.decode(core('sc_sanitize_xmp', [raw], [maxChars], Math.max(64, Math.min(raw.byteLength, maxChars * 4) + 16)));
}
// Metadata drawer XMP preview that can never throw, so preview formatting never blanks a valid rendered image.
export function safeXmpPreview(meta) {
  try { return meta?.totalBytes ? sanitizeXmpPreview(meta.xmpText) : 'None'; } catch { return 'Preview unavailable'; }
}
export function toRgba8(decoded) {
  if (!decoded || typeof decoded !== 'object') throw new TypeError('toRgba8: decoded frame required');
  const { pixels, width, height, pixelFormat } = decoded;
  const bpp = pixelFormat === AMM_PIX_GRAY8 ? 1 : pixelFormat === AMM_PIX_RGB8 ? 3 : pixelFormat === AMM_PIX_RGBA8 ? 4 : 0;
  if (!bpp) throw new RangeError(`toRgba8: unsupported pixelFormat ${pixelFormat}`);
  assertDims(pixels, width, height, bpp, 'toRgba8');
  return pixelFormat === AMM_PIX_RGBA8 ? pixels
    : core('sc_to_rgba8', [pixels], [width, height, pixelFormat], width * height * 4);
}
export function encodeRgbaFrame(media, rgba, w, h, fmt, quality) {
  const lossy = isI32(fmt) && studioJson('format', { fmt })?.lossy;
  if (lossy) assertDims(rgba, w, h, 4, 'encodeRgbaFrame');
  const px = lossy ? core('sc_rgba_to_rgb8', [rgba], [w, h], w * h * 3) : rgba;
  return media.encode(px, w, h, lossy ? AMM_PIX_RGB8 : AMM_PIX_RGBA8, fmt, quality, studioDecodeLimits(false));
}
export function generateBuiltinSamples(media) {
  const sample = (id, w, h, fmt, q) => encodeRgbaFrame(media, core('sc_gen_sample_rgba', [], [id], w * h * 4), w, h, fmt, q);
  const jpg = sample(0, 192, 128, AMM_FMT_JPEG, 88), exif = core('sc_inject_jpeg_exif', [jpg], [6], jpg.byteLength + 36);
  const xmp = TE.encode('<x:xmpmeta xmlns:x="adobe:ns:meta/">Alien Mobile Media Studio v2 (EXIF-6 Portrait)</x:xmpmeta>');
  return {
    exif6: { name: 'portrait-exif6.jpg', bytes: core('sc_inject_jpeg_xmp', [exif, xmp], [], exif.byteLength + 33 + xmp.byteLength) },
    sticker: { name: 'alpha-sticker.png', bytes: sample(1, 160, 160, AMM_FMT_PNG, 90) },
    webp: { name: 'gradient-photo.webp', bytes: sample(2, 192, 144, AMM_FMT_WEBP_VP8, 84) },
  };
}
export function applyCameraPreset(media, rgba, w, h, presetId) {
  assertDims(rgba, w, h, 4, 'applyCameraPreset');
  if (!isI32(presetId)) throw new RangeError('applyCameraPreset: invalid presetId');
  if (presetId < 0 || presetId > 5) throw new RangeError(`applyCameraPreset: bad presetId ${presetId}`);
  if (presetId === 0) return rgba;
  const uvStride = ((w + 1) >> 1) * 2, nv21 = core('sc_rgba_to_nv21', [rgba], [w, h], h * w + ((h + 1) >> 1) * uvStride);
  return core('sc_preserve_alpha', [media.cameraGrade(nv21, w, h, w, uvStride, w, h, presetId, 42), rgba]);
}

/** Decode `bytes` as the core planned it (full, thumbnail, or region), falling back to a full decode when the format has
 * no such path; `q` is the frame query without the grade and source fields that frameTexts adds. `autoOrient` is read for
 * its truth value and a `crop` that is not a string means the full frame, but `thumbScale` must be an i32. A lone
 * surrogate in `crop` becomes U+FFFD, because the core refuses JSON that holds one. */
export function decodeStudioSource(media, bytes, opts = {}) {
  const autoOrient = Boolean(opts.autoOrient), crop = typeof opts.crop === 'string' ? TD.decode(TE.encode(opts.crop)) : 'full';
  const { thumbScale: scale = 1 } = opts;
  if (!isI32(scale)) throw new RangeError('decodeStudioSource: invalid thumbScale');
  const probe = media.probe(bytes), { mode, a } = studioJson('plan', { probe, scale, autoOrient, crop });
  const full = () => media.decode(bytes, studioDecodeLimits(autoOrient));
  let meta = null, decoded, fellBack = 0;
  try { meta = media.extractMeta(bytes); } catch {}
  let t0 = performance.now();
  try {
    decoded = mode === 1 ? media.decodeThumbnail(bytes, ...a, { autoOrient }) : mode === 3 ? media.decodeRegion(bytes, ...a) : full();
  } catch (e) {
    if (!mode || e?.code !== AMM_ERR_UNSUPPORTED_FORMAT) throw e;
    t0 = performance.now(); decoded = full(); fellBack = 1;
  }
  const decMs = performance.now() - t0, { pixels, ...dec } = decoded, [x = 0, y = 0] = a;
  return { meta, decoded, q: { probe, dec, mode: mode + fellBack, x, y, scale, crop, decMs } };
}

/** Every text of the frame readout, keyed by element id. */
export function frameTexts({ meta, q }, { name, bytes }, preset, gradeMs) {
  const [exif, icc, xmp] = [meta?.exif, meta?.icc, meta?.xmp].map((b) => b?.byteLength ?? 0);
  const t = studioJson('frame', { ...q, src: bytes.byteLength, preset, gradeMs, total: meta?.totalBytes ?? 0, exif, icc, xmp });
  return { ...t, 'meta-source': name + t['meta-source'], 'meta-xmp-preview': safeXmpPreview(meta) };
}

const fmtErr = (e) => (e?.message?.trim() ? e.message : typeof e?.code === 'number' ? `AMM error ${e.code}` : String(e || 'Unknown Wasm32 media error'));

function initStudioDom() {
  const $ = (id) => document.getElementById(id), canvas = $('preview-canvas'), ctx = canvas.getContext('2d');
  const setTexts = (m) => { for (const [id, v] of Object.entries(m)) $(id).textContent = v; };
  const sampleBtns = [...document.querySelectorAll('.sample-btn')], presetBtns = [...document.querySelectorAll('.preset-btn')];
  const thumbBtns = [...document.querySelectorAll('.thumb-btn')], cropBtns = [...document.querySelectorAll('.crop-btn')];
  let MediaCtor = null, wasmMod = null, wasmSize = 0, media = null, samples = null, bootPromise = null, ready = false;
  let curSrc = null, curDec = null, curRgba = null, curPreset = 0, curScale = 1, curCrop = 'full', lastEnc = null, dlUrl = null, loadSeq = 0;
  let readoutErr = ''; // why the readout of the current frame is missing; shown until the next frame

  const setErr = (m) => { $('error-banner').textContent = m; $('error-banner').hidden = !m; };
  const revokeDl = () => { if (dlUrl) { URL.revokeObjectURL(dlUrl); dlUrl = null; } };
  const setPill = (t, cls) => { $('wasm-status').textContent = t; $('wasm-status').className = `pill ${cls}`; };

  function ensureMedia() {
    if (media && !media.disposed && !media.trapped) return media;
    if (!wasmMod || !MediaCtor) return null;
    if (media) try { media.dispose(); } catch (_) {}
    media = new MediaCtor(wasmMod, STUDIO_WASM_OPTS);
    if (ready) setPill(`Wasm32 Ready (${fmtBytes(wasmSize)}, 0 imports)`, 'pill-ready');
    return media;
  }

  // Drop every partially booted piece so the next ensureBooted() re-fetches, re-instantiates, and regenerates samples.
  function resetBoot() {
    ready = false; bootPromise = null; samples = null; wasmMod = null; MediaCtor = null; wasmSize = 0;
    if (media) { try { media.dispose(); } catch (_) {} media = null; }
    initStudioCore(null);
  }

  // Readiness is published only after both Wasm modules load AND the built-in samples are generated.
  async function ensureBooted() {
    if (ready && _core) return ensureMedia();
    if (ready) resetBoot(); // studio_core trap recovery failed: re-boot from scratch
    if (!bootPromise) {
      bootPromise = (async () => {
        const [sdk, mResp, cResp] = await Promise.all([import('./index.mjs'), fetch('./alien_media_full.wasm'), fetch('./studio_core.wasm')]);
        if (!mResp.ok) throw new Error(`HTTP ${mResp.status} loading ./alien_media_full.wasm`);
        if (!cResp.ok) throw new Error(`HTTP ${cResp.status} loading ./studio_core.wasm`);
        const [mB, cB] = await Promise.all([mResp.arrayBuffer(), cResp.arrayBuffer()]);
        initStudioCore(new Uint8Array(cB)); MediaCtor = sdk.AlienMediaWasm;
        wasmSize = mB.byteLength + cB.byteLength; wasmMod = new WebAssembly.Module(new Uint8Array(mB));
        const m = ensureMedia(); samples = generateBuiltinSamples(m); ready = true;
        setPill(`Wasm32 Ready (${fmtBytes(wasmSize)}, 0 imports)`, 'pill-ready'); setErr('');
        return m;
      })().catch((err) => { resetBoot(); setPill('Wasm32 Load Failed', 'pill-error'); setErr(fmtErr(err)); return null; });
    }
    return bootPromise;
  }

  const resetTexts = () => { for (const el of document.querySelectorAll('[data-reset]')) el.textContent = el.dataset.reset; };
  function resetPreview() {
    curDec = curRgba = lastEnc = null; $('download-btn').disabled = true; revokeDl();
    canvas.width = canvas.height = 1; ctx.clearRect(0, 0, 1, 1);
    resetTexts();
  }

  function runEncode() {
    if (!curDec || !curRgba) return;
    setErr(readoutErr);
    try {
      const m = ensureMedia(), fmt = Number($('encode-format').value), quality = Number($('quality-slider').value);
      if (!m) return;
      const meta = studioJson('format', { fmt }), { width: w, height: h } = curDec;
      if (!meta) throw new Error(`Unsupported output format: ${fmt}`);
      $('quality-row').style.opacity = meta.lossy ? '1' : '0.5'; $('quality-slider').disabled = !meta.lossy;
      const t0 = performance.now(), bytes = encodeRgbaFrame(m, curRgba, w, h, fmt, quality);
      const texts = studioJson('encode', { raw: w * h * 4, enc: bytes.byteLength, ms: performance.now() - t0 });
      lastEnc = { bytes, meta };
      setTexts(texts); $('download-btn').disabled = false;
    } catch (err) {
      lastEnc = null; $('download-btn').disabled = true;
      setTexts({ 'enc-bytes': '--', 'enc-ratio': '--', 'enc-time': '--' }); setErr(fmtErr(err));
    }
  }

  function renderFrame() {
    if (!curSrc) return;
    readoutErr = ''; setErr('');
    try {
      const m = ensureMedia();
      if (!m) return;
      const res = decodeStudioSource(m, curSrc.bytes, { autoOrient: Boolean($('auto-orient-toggle').checked), thumbScale: curScale, crop: curCrop });
      const { width: w, height: h } = res.decoded, rgba = toRgba8(res.decoded), t1 = performance.now();
      const graded = applyCameraPreset(m, rgba, w, h, curPreset), gradeMs = performance.now() - t1;
      curDec = res.decoded; curRgba = graded; canvas.width = w; canvas.height = h;
      ctx.putImageData(new ImageData(new Uint8ClampedArray(graded), w, h), 0, 0);
      // The readout is formatted after the image is on screen, so it can never blank a valid frame.
      try {
        setTexts(frameTexts(res, curSrc, curPreset, gradeMs));
      } catch (err) { resetTexts(); readoutErr = `Metadata readout unavailable: ${fmtErr(err)}`; }
      runEncode();
    } catch (err) {
      resetPreview(); if (media && (media.trapped || media.disposed)) try { ensureMedia(); } catch (_) {} setErr(fmtErr(err));
    }
  }

  async function selectSample(key) {
    if (!await ensureBooted() || !samples?.[key]) return;
    loadSeq += 1; sampleBtns.forEach((b) => b.classList.toggle('active', b.dataset.sample === key));
    curSrc = samples[key]; renderFrame();
  }

  async function loadUserFile(file) {
    if (!file || !await ensureBooted()) return;
    const seq = ++loadSeq; sampleBtns.forEach((b) => b.classList.remove('active'));
    if (file.size === 0 || file.size > STUDIO_MAX_UPLOAD_BYTES) {
      curSrc = null; resetPreview();
      return setErr(file.size === 0 ? 'Selected file is empty (0 B).' : `File (${fmtBytes(file.size)}) exceeds ${fmtBytes(STUDIO_MAX_UPLOAD_BYTES)} limit.`);
    }
    try {
      const buf = new Uint8Array(await file.arrayBuffer());
      if (seq === loadSeq) { curSrc = { name: file.name || 'uploaded-image', bytes: buf }; renderFrame(); }
    } catch (err) { if (seq === loadSeq) { resetPreview(); setErr(`Failed to read file: ${fmtErr(err)}`); } }
  }

  const syncModes = () => {
    thumbBtns.forEach((b) => b.classList.toggle('active', Number(b.dataset.scale) === curScale));
    cropBtns.forEach((b) => b.classList.toggle('active', b.dataset.crop === curCrop));
  };
  const on = (id, ev, fn) => $(id).addEventListener(ev, fn);
  sampleBtns.forEach((b) => b.addEventListener('click', () => selectSample(b.dataset.sample)));
  presetBtns.forEach((b) => b.addEventListener('click', () => { curPreset = Number(b.dataset.preset); presetBtns.forEach((x) => x.classList.toggle('active', x === b)); renderFrame(); }));
  thumbBtns.forEach((b) => b.addEventListener('click', () => { curScale = Number(b.dataset.scale); if (curScale > 1) curCrop = 'full'; syncModes(); renderFrame(); }));
  cropBtns.forEach((b) => b.addEventListener('click', () => { curCrop = b.dataset.crop || 'full'; if (curCrop !== 'full') curScale = 1; syncModes(); renderFrame(); }));
  on('auto-orient-toggle', 'change', renderFrame); on('encode-format', 'change', runEncode);
  on('quality-slider', 'input', () => { $('quality-value').textContent = $('quality-slider').value; });
  on('quality-slider', 'change', runEncode); on('encode-btn', 'click', runEncode);
  on('download-btn', 'click', () => {
    if (!lastEnc) return;
    revokeDl(); dlUrl = URL.createObjectURL(new Blob([lastEnc.bytes], { type: lastEnc.meta.mime }));
    const a = Object.assign(document.createElement('a'), { href: dlUrl, download: `alien-studio-output.${lastEnc.meta.ext}` });
    document.body.appendChild(a); a.click(); a.remove();
  });
  on('file-input', 'change', (ev) => { if (ev.target.files?.[0]) loadUserFile(ev.target.files[0]); ev.target.value = ''; });
  const dz = $('drop-zone');
  for (const [ev, add] of [['dragenter', 1], ['dragover', 1], ['dragleave', 0], ['drop', 0]]) {
    dz.addEventListener(ev, (e) => { e.preventDefault(); dz.classList.toggle('drag-active', Boolean(add)); if (ev === 'drop' && e.dataTransfer?.files?.[0]) loadUserFile(e.dataTransfer.files[0]); });
  }
  window.addEventListener('pageshow', (e) => { if (e.persisted && wasmMod) try { ensureMedia(); } catch (err) { setErr(fmtErr(err)); } });
  window.addEventListener('pagehide', () => { revokeDl(); if (media) { try { media.dispose(); } catch (_) {} media = null; } });
  selectSample('exif6');
}

if (typeof document !== 'undefined') initStudioDom();
