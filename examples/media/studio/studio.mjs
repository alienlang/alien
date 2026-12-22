/**
 * Alien Mobile Media Studio -- Thin DOM/Canvas/File/Wasm32 mount shim.
 * All pure image/pixel/EXIF/XMP/geometry/formatting/validation logic runs in zero-import
 * studio_core.wasm (examples/media/studio/studio_core_wasm.aln) alongside alien_media_full.wasm.
 */

const AMM_ERR_UNSUPPORTED_FORMAT = 2, AMM_PIX_GRAY8 = 1, AMM_PIX_RGB8 = 2, AMM_PIX_RGBA8 = 3;
const AMM_FMT_PNG = 1, AMM_FMT_WEBP_LL = 2, AMM_FMT_WEBP_VP8 = 3, AMM_FMT_JPEG = 4, AMM_FMT_GIF = 5, AMM_FMT_BMP = 6, AMM_FMT_WEBP_ANIM = 7;

export const PROBE_FORMAT_NAMES = Object.freeze({ [AMM_FMT_PNG]: 'PNG', [AMM_FMT_WEBP_LL]: 'WebP (VP8L)', [AMM_FMT_WEBP_VP8]: 'WebP (VP8)', [AMM_FMT_JPEG]: 'JPEG', [AMM_FMT_GIF]: 'GIF', [AMM_FMT_BMP]: 'BMP', [AMM_FMT_WEBP_ANIM]: 'WebP (Anim)' });
export const THUMB_SCALES = Object.freeze([1, 2, 4, 8]);
export const CROP_PRESETS = Object.freeze([{ id: 'full', name: 'Full Frame' }, { id: 'center50', name: 'Center 50%' }, { id: 'tl50', name: 'Top-Left 50%' }, { id: 'br50', name: 'Bottom-Right 50%' }]);
export const EXIF_LABELS = Object.freeze({ 1: '1 (Normal)', 2: '2 (Flip H)', 3: '3 (Rotate 180)', 4: '4 (Flip V)', 5: '5 (Transpose)', 6: '6 (Rotate 90 CW)', 7: '7 (Transverse)', 8: '8 (Rotate 270 CW)' });
export const PRESETS = Object.freeze([{ id: 0, name: 'Original' }, { id: 1, name: 'Warm Film' }, { id: 2, name: 'Crisp Mono' }, { id: 3, name: 'Vivid' }, { id: 4, name: 'Vignette' }, { id: 5, name: '3D LUT Cinema' }]);
export const FORMAT_META = Object.freeze({
  [AMM_FMT_JPEG]: { name: 'JPEG', ext: 'jpg', mime: 'image/jpeg', lossy: true },
  [AMM_FMT_WEBP_VP8]: { name: 'WebP VP8', ext: 'webp', mime: 'image/webp', lossy: true },
  [AMM_FMT_WEBP_LL]: { name: 'WebP VP8L', ext: 'webp', mime: 'image/webp', lossy: false },
  [AMM_FMT_PNG]: { name: 'PNG', ext: 'png', mime: 'image/png', lossy: false },
});
export const STUDIO_MAX_UPLOAD_BYTES = 16 * 1024 * 1024;
export const STUDIO_WASM_OPTS = { expectedProfile: 1, inCap: 64 * 1024 * 1024, outCap: 64 * 1024 * 1024 };
export const studioDecodeLimits = (autoOrient) => ({
  maxWidth: 4096, maxHeight: 4096, maxPixels: 16_777_216, maxBytes: 64 * 1024 * 1024,
  maxInputBytes: 16 * 1024 * 1024, maxOutputBytes: 64 * 1024 * 1024, autoOrient: Boolean(autoOrient),
});

const TE = new TextEncoder(), TD = new TextDecoder('utf-8', { ignoreBOM: true });
const CORE_EXPORTS = (
  'alien_lib_init alien_wasm_alloc alien_wasm_free sc_abi_version sc_make_exif_tiff sc_inject_jpeg_exif ' +
  'sc_inject_jpeg_xmp sc_to_rgba8 sc_rgba_to_rgb8 sc_rgba_to_nv21 sc_preserve_alpha sc_fill_rgba ' +
  'sc_gen_sample_rgba sc_gen_fixture_bytes sc_preset_digest sc_check_magic sc_compute_thumb_bounds ' +
  'sc_compute_crop_rect sc_format_bytes sc_format_encode_stats sc_format_probe_summary sc_format_exif_readout ' +
  'sc_format_decode_mode sc_format_frame_vm sc_sanitize_xmp sc_e2e_validate_json sc_self_test sc_self_test_mem'
).split(' ');

let _core = null, _liveAllocs = 0;

function instantiateCore(src) {
  const mod = src instanceof WebAssembly.Module ? src : new WebAssembly.Module(src);
  if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('studio_core.wasm must have 0 host imports');
  const e = new WebAssembly.Instance(mod, {}).exports;
  if (!(e.memory instanceof WebAssembly.Memory)) throw new Error('studio_core.wasm missing memory');
  for (const sym of CORE_EXPORTS) if (typeof e[sym] !== 'function') throw new Error(`studio_core missing ${sym}`);
  const rc = e.alien_lib_init();
  if (rc !== 0 && rc !== 0n) throw new Error(`studio_core init failed (${rc})`);
  if (e.sc_abi_version() !== 1) throw new Error('studio_core ABI mismatch');
  return { mod, e };
}

export function initStudioCore(src) { _core = src ? instantiateCore(src) : null; _liveAllocs = 0; return _core !== null; }
export const disposeStudioCore = () => { _core = null; };
export const getCoreAllocBalance = () => _liveAllocs;

function getCore() {
  if (_core) return _core;
  const proc = globalThis.process;
  if (proc?.getBuiltinModule) {
    const fs = proc.getBuiltinModule('node:fs'), url = proc.getBuiltinModule('node:url'), path = proc.getBuiltinModule('node:path');
    const p = path.join(path.dirname(url.fileURLToPath(import.meta.url)), 'dist', 'studio_core.wasm');
    if (fs.existsSync(p)) { _core = instantiateCore(new Uint8Array(fs.readFileSync(p))); return _core; }
  }
  throw new Error('studio_core.wasm not initialized');
}

// Wasm32 span contract (see span-ok? in studio_core_wasm.aln): every pointer passed to studio_core is a live
// alien_wasm_alloc span with ptr > 0 && ptr + n <= memory.buffer.byteLength, re-checked here before use.
function withBuf(c, byteCount, fn) {
  if (!Number.isSafeInteger(byteCount) || byteCount <= 0 || byteCount > 0x7fffffff) throw new RangeError(`invalid buffer size ${byteCount}`);
  const ptr = Number(c.e.alien_wasm_alloc(byteCount)) >>> 0;
  if (!ptr) throw new Error(`studio_core alien_wasm_alloc(${byteCount}) returned null`);
  _liveAllocs += 1;
  try {
    if (ptr + byteCount > c.e.memory.buffer.byteLength) throw new RangeError('studio_core span exceeds linear memory');
    return fn(ptr);
  } finally { try { c.e.alien_wasm_free(ptr, byteCount); } finally { _liveAllocs -= 1; } }
}

function coreRun(fn) {
  const c = getCore();
  try { return fn(c); } catch (err) {
    if (err instanceof WebAssembly.RuntimeError) {
      const mod = c.mod; _core = null;
      try { _core = instantiateCore(mod); } catch { _core = null; }
    }
    throw err;
  }
}

function readOut(c, op, oc, rc, label) {
  if (typeof rc !== 'number' || rc < 0 || rc > oc) throw new RangeError(`${label}: rejected (rc=${rc})`);
  return new Uint8Array(c.e.memory.buffer, op, rc).slice();
}

function withIn(c, buf, fn) {
  return withBuf(c, Math.max(1, buf.byteLength), (p) => {
    if (buf.byteLength > 0) new Uint8Array(c.e.memory.buffer, p, buf.byteLength).set(buf);
    return fn(p, buf.byteLength);
  });
}
const coreOut = (cap, call, lbl) => coreRun((c) => withBuf(c, cap, (op) => readOut(c, op, cap, call(c.e, op, cap), lbl)));
const coreOutJson = (cap, call, lbl) => JSON.parse(TD.decode(coreOut(cap, call, lbl)));
const coreInOut = (buf, cap, call, lbl) => coreRun((c) => withIn(c, buf, (ip, il) =>
  withBuf(c, cap, (op) => readOut(c, op, cap, call(c.e, ip, il, op, cap), lbl))));
const coreIn2Out = (b1, b2, cap, call, lbl) => coreRun((c) => withIn(c, b1, (p1, l1) =>
  withIn(c, b2, (p2, l2) => withBuf(c, cap, (op) => readOut(c, op, cap, call(c.e, p1, l1, p2, l2, op, cap), lbl)))));
const coreInScalar = (buf, call, lbl) => {
  assertU8(buf, lbl);
  return coreRun((c) => withIn(c, buf, (ip, il) => call(c.e, ip, il)));
};
const u32Le = (b, off) => new DataView(b.buffer, b.byteOffset, b.byteLength).getUint32(off, true);

const assertU8 = (b, fn) => { if (!(b instanceof Uint8Array)) throw new TypeError(`${fn}: Uint8Array required`); };
// Every i32 Wasm argument must be an in-range integer; never let JS ToInt32 silently wrap mod 2^32.
const assertInt = (v, fn, k) => { if (!Number.isInteger(v) || v < -0x80000000 || v > 0x7fffffff) throw new RangeError(`${fn}: invalid ${k}`); };
const assertBool = (v, fn, k) => { if (typeof v !== 'boolean') throw new TypeError(`${fn}: ${k} must be a boolean`); };
const assertObj = (v, fn, k) => { if (!v || typeof v !== 'object') throw new TypeError(`${fn}: ${k} object required`); };
function assertDims(buf, w, h, bpp, fn) {
  assertU8(buf, fn); assertInt(w, fn, 'width'); assertInt(h, fn, 'height');
  if (w <= 0 || h <= 0 || buf.byteLength < w * h * bpp) throw new RangeError(`${fn}: invalid dims/buffer`);
}

export function makeExifTiff(ori) {
  assertInt(ori, 'makeExifTiff', 'ori');
  return coreOut(26, (e, op, oc) => e.sc_make_exif_tiff(ori, op, oc), 'makeExifTiff');
}
export function injectJpegExif(jpegBytes, ori) {
  assertU8(jpegBytes, 'injectJpegExif'); assertInt(ori, 'injectJpegExif', 'ori');
  if (jpegBytes.byteLength < 2) throw new RangeError('injectJpegExif: truncated JPEG');
  return coreInOut(jpegBytes, jpegBytes.byteLength + 36, (e, ip, il, op, oc) => e.sc_inject_jpeg_exif(ip, il, ori, op, oc), 'injectJpegExif');
}
export function injectJpegXmp(jpegBytes, xmpXml) {
  assertU8(jpegBytes, 'injectJpegXmp');
  if (typeof xmpXml !== 'string') throw new TypeError('injectJpegXmp: xmpXml must be a string');
  if (jpegBytes.byteLength < 2) throw new RangeError('injectJpegXmp: truncated JPEG');
  const xmp = TE.encode(xmpXml);
  return coreIn2Out(jpegBytes, xmp, jpegBytes.byteLength + 33 + xmp.byteLength,
    (e, ip, il, xp, xl, op, oc) => e.sc_inject_jpeg_xmp(ip, il, xp, xl, op, oc), 'injectJpegXmp');
}
export function computeThumbnailBounds(probe, scale, autoOrient) {
  if (!probe || typeof probe !== 'object') throw new RangeError('computeThumbnailBounds: invalid probe');
  assertInt(probe.width, 'computeThumbnailBounds', 'w'); assertInt(probe.height, 'computeThumbnailBounds', 'h');
  assertInt(scale, 'computeThumbnailBounds', 'scale'); assertInt(probe.orientation, 'computeThumbnailBounds', 'orientation');
  const ori = probe.orientation;
  const b = coreOut(8, (e, op, oc) => e.sc_compute_thumb_bounds(probe.width, probe.height, ori, scale, autoOrient ? 1 : 0, op, oc), 'computeThumbnailBounds');
  return { maxW: u32Le(b, 0), maxH: u32Le(b, 4) };
}
export function computeCropRect(width, height, cropId) {
  assertInt(width, 'computeCropRect', 'w'); assertInt(height, 'computeCropRect', 'h');
  if (typeof cropId !== 'string' || !cropId.length) throw new RangeError(`computeCropRect: bad preset ${cropId}`);
  const b = coreInOut(TE.encode(cropId), 16, (e, cp, cl, op, oc) => e.sc_compute_crop_rect(width, height, cp, cl, op, oc), 'computeCropRect');
  return { x: u32Le(b, 0), y: u32Le(b, 4), w: u32Le(b, 8), h: u32Le(b, 12) };
}
export function formatProbeSummary(p) {
  const fn = 'formatProbeSummary';
  assertObj(p, fn, 'probe'); for (const k of ['format', 'width', 'height', 'channels', 'orientation']) assertInt(p[k], fn, k);
  assertBool(p.progressive, fn, 'progressive'); assertBool(p.interlaced, fn, 'interlaced');
  return coreOutJson(512, (e, op, oc) => e.sc_format_probe_summary(p.format, p.width, p.height, p.channels,
    (p.progressive ? 1 : 0) | (p.interlaced ? 2 : 0), p.orientation, op, oc), fn);
}
export function formatExifReadout(p, d, isRoi) {
  const fn = 'formatExifReadout';
  assertObj(p, fn, 'probe'); assertObj(d, fn, 'decoded'); assertInt(p.orientation, fn, 'probe.orientation');
  assertInt(d.orientation, fn, 'decoded.orientation'); assertBool(d.orientationApplied, fn, 'orientationApplied'); assertBool(isRoi, fn, 'isRoi');
  return coreOutJson(512, (e, op, oc) => e.sc_format_exif_readout(p.orientation, d.orientation, d.orientationApplied ? 1 : 0, isRoi ? 1 : 0, op, oc), fn);
}
// Matches base JS fmtBytes for every finite n (String(n) B below 1 KiB, KiB 1dp, MiB 2dp); non-finite n shows '0 B'.
export const fmtBytes = (n) => (typeof n === 'number' && Number.isFinite(n))
  ? TD.decode(coreOut(64, (e, op, oc) => e.sc_format_bytes(n, op, oc), 'fmtBytes')) : '0 B';
export const formatEncodeStats = (rawB, encB, ms) => coreOutJson(256, (e, op, oc) =>
  e.sc_format_encode_stats(rawB, encB, ms, op, oc), 'formatEncodeStats');
// Strips control chars, trims the JS String.prototype.trim Unicode whitespace set, and truncates to maxChars Unicode
// scalars + '...' (scalar-safe: sanitizeXmpPreview('\u{1F600}AB', 2) === '\u{1F600}A...'); accepts XMP up to 1 MiB.
export function sanitizeXmpPreview(xmpText, maxChars = 512) {
  if (typeof xmpText !== 'string' || !xmpText.length) return 'None';
  assertInt(maxChars, 'sanitizeXmpPreview', 'maxChars');
  const raw = TE.encode(xmpText), cap = Math.max(64, Math.min(raw.byteLength, maxChars * 4) + 16);
  return TD.decode(coreInOut(raw, cap, (e, ip, il, op, oc) => e.sc_sanitize_xmp(ip, il, maxChars, op, oc), 'sanitizeXmpPreview'));
}
// Metadata drawer XMP preview that can never throw, so preview formatting never blanks a valid rendered image.
export function safeXmpPreview(meta) {
  try { return meta?.totalBytes ? sanitizeXmpPreview(meta.xmpText) : 'None'; } catch (_) { return 'Preview unavailable'; }
}
export function toRgba8(decoded) {
  if (!decoded || typeof decoded !== 'object') throw new TypeError('toRgba8: decoded frame required');
  const { pixels, width, height, pixelFormat } = decoded;
  const bpp = pixelFormat === AMM_PIX_GRAY8 ? 1 : pixelFormat === AMM_PIX_RGB8 ? 3 : pixelFormat === AMM_PIX_RGBA8 ? 4 : 0;
  if (!bpp) throw new RangeError(`toRgba8: unsupported pixelFormat ${pixelFormat}`);
  assertDims(pixels, width, height, bpp, 'toRgba8');
  return pixelFormat === AMM_PIX_RGBA8 ? pixels
    : coreInOut(pixels, width * height * 4, (e, ip, il, op, oc) => e.sc_to_rgba8(ip, il, width, height, pixelFormat, op, oc), 'toRgba8');
}
export function rgbaToRgb8(rgba, w, h) {
  assertDims(rgba, w, h, 4, 'rgbaToRgb8');
  return coreInOut(rgba, w * h * 3, (e, ip, il, op, oc) => e.sc_rgba_to_rgb8(ip, il, w, h, op, oc), 'rgbaToRgb8');
}
export function rgbaToNv21(rgba, w, h) {
  assertDims(rgba, w, h, 4, 'rgbaToNv21');
  const uvW = (w + 1) >> 1, uvH = (h + 1) >> 1, yStride = w, uvStride = uvW * 2;
  const nv21 = coreInOut(rgba, h * yStride + uvH * uvStride, (e, ip, il, op, oc) => e.sc_rgba_to_nv21(ip, il, w, h, op, oc), 'rgbaToNv21');
  return { nv21, yStride, uvStride };
}
export function encodeRgbaFrame(media, rgba, w, h, dstFormat, quality) {
  const lim = studioDecodeLimits(false);
  return (dstFormat === AMM_FMT_JPEG || dstFormat === AMM_FMT_WEBP_VP8)
    ? media.encode(rgbaToRgb8(rgba, w, h), w, h, AMM_PIX_RGB8, dstFormat, quality, lim)
    : media.encode(rgba, w, h, AMM_PIX_RGBA8, dstFormat, quality, lim);
}
const genSample = (id, sz) => coreOut(sz, (e, op, oc) => e.sc_gen_sample_rgba(id, op, oc), 'genSample');
export function generateBuiltinSamples(media) {
  const rawJpg = encodeRgbaFrame(media, genSample(0, 192 * 128 * 4), 192, 128, AMM_FMT_JPEG, 88);
  const exif6 = injectJpegXmp(injectJpegExif(rawJpg, 6), '<x:xmpmeta xmlns:x="adobe:ns:meta/">Alien Mobile Media Studio v2 (EXIF-6 Portrait)</x:xmpmeta>');
  return {
    exif6: { name: 'portrait-exif6.jpg', format: 'JPEG (EXIF-6)', bytes: exif6 },
    sticker: { name: 'alpha-sticker.png', format: 'PNG (RGBA)', bytes: encodeRgbaFrame(media, genSample(1, 160 * 160 * 4), 160, 160, AMM_FMT_PNG, 90) },
    webp: { name: 'gradient-photo.webp', format: 'WebP (VP8)', bytes: encodeRgbaFrame(media, genSample(2, 192 * 144 * 4), 192, 144, AMM_FMT_WEBP_VP8, 84) },
  };
}
export function applyCameraPreset(media, rgba, w, h, presetId) {
  assertDims(rgba, w, h, 4, 'applyCameraPreset'); assertInt(presetId, 'applyCameraPreset', 'presetId');
  if (presetId < 0 || presetId > 5) throw new RangeError(`applyCameraPreset: bad presetId ${presetId}`);
  if (presetId === 0) return rgba;
  const { nv21, yStride, uvStride } = rgbaToNv21(rgba, w, h);
  const graded = media.cameraGrade(nv21, w, h, yStride, uvStride, w, h, presetId, 42);
  return coreRun((c) => withIn(c, graded, (dp, dl) => withIn(c, rgba, (sp, sl) =>
    readOut(c, dp, dl, c.e.sc_preserve_alpha(dp, dl, sp, sl), 'preserveAlpha'))));
}
export const genFixtureBytes = (id) => { assertInt(id, 'genFixtureBytes', 'id'); return coreOut(256, (e, op, oc) => e.sc_gen_fixture_bytes(id, op, oc), 'genFixtureBytes'); };
export function fillRgba(w, h, r, g, b, a) {
  for (const [k, v] of Object.entries({ w, h, r, g, b, a })) assertInt(v, 'fillRgba', k);
  if (w <= 0 || h <= 0) throw new RangeError('fillRgba: invalid dims');
  return coreOut(w * h * 4, (e, op, oc) => e.sc_fill_rgba(op, oc, w, h, r, g, b, a), 'fillRgba');
}
export const checkMagic = (buf, fmtId) => { assertInt(fmtId, 'checkMagic', 'fmtId'); return coreInScalar(buf, (e, ip, il) => e.sc_check_magic(ip, il, fmtId), 'checkMagic') === 1; };
export const presetDigest = (buf) => {
  const d = coreInScalar(buf, (e, ip, il) => e.sc_preset_digest(ip, il), 'presetDigest');
  if (d < 0n) throw new RangeError(`presetDigest failed (${d})`);
  return Number(d);
};
export const runCoreSelfTest = () => coreRun((c) => {
  const r1 = c.e.sc_self_test();
  return r1 < 0 ? r1 : withBuf(c, 4096, (sp) => c.e.sc_self_test_mem(sp, 4096));
});
export const validateE2eJson = (obs) => coreRun((c) => withIn(c, TE.encode(JSON.stringify(obs)), (ip, il) =>
  withBuf(c, 2048, (op) => {
    const rc = c.e.sc_e2e_validate_json(ip, il, op, 2048);
    if (rc < 0) throw new Error(rc < -1 ? TD.decode(new Uint8Array(c.e.memory.buffer, op, -rc)) : `E2E error ${rc}`);
    return TD.decode(new Uint8Array(c.e.memory.buffer, op, rc));
  })));

export function decodeStudioSource(media, bytes, opts = {}) {
  const autoOrient = Boolean(opts.autoOrient), scale = opts.thumbScale === undefined ? 1 : opts.thumbScale;
  assertInt(scale, 'decodeStudioSource', 'thumbScale');
  const crop = typeof opts.crop === 'string' ? opts.crop : 'full', probe = media.probe(bytes), probeSummary = formatProbeSummary(probe);
  let meta = null, decoded, decodeMs, mode = 0, rx = 0, ry = 0, isRegionCrop = false, thumbFallback = false, cropFallback = false;
  try { meta = media.extractMeta(bytes); } catch (_) {}
  const decFull = () => { const t0 = performance.now(); decoded = media.decode(bytes, studioDecodeLimits(autoOrient)); decodeMs = performance.now() - t0; };
  if (scale > 1) {
    const b = computeThumbnailBounds(probe, scale, autoOrient), t0 = performance.now();
    try { decoded = media.decodeThumbnail(bytes, b.maxW, b.maxH, { autoOrient }); decodeMs = performance.now() - t0; mode = 1; }
    catch (e) { if (e?.code !== AMM_ERR_UNSUPPORTED_FORMAT) throw e; decFull(); thumbFallback = true; mode = 2; }
  } else if (crop !== 'full') {
    const r = computeCropRect(probe.width, probe.height, crop), t0 = performance.now();
    try { decoded = media.decodeRegion(bytes, r.x, r.y, r.w, r.h); decodeMs = performance.now() - t0; rx = r.x; ry = r.y; isRegionCrop = true; mode = 3; }
    catch (e) { if (e?.code !== AMM_ERR_UNSUPPORTED_FORMAT) throw e; decFull(); cropFallback = true; mode = 4; }
  } else decFull();
  const labels = JSON.parse(TD.decode(coreInOut(TE.encode(crop), 512,
    (e, cp, cl, op, oc) => e.sc_format_decode_mode(mode, scale, rx, ry, decoded.width, decoded.height, cp, cl, decodeMs, op, oc), 'formatDecodeMode')));
  return { probe, probeSummary, meta, decoded, decodeMs, ...labels, isRegionCrop, thumbFallback, cropFallback, exifReadout: formatExifReadout(probe, decoded, isRegionCrop) };
}

const fmtErr = (e) => (e?.message?.trim() ? e.message : typeof e?.code === 'number' ? `AMM error ${e.code}` : String(e || 'Unknown Wasm32 media error'));

function initStudioDom() {
  const $ = (id) => document.getElementById(id), canvas = $('preview-canvas'), ctx = canvas.getContext('2d');
  const setTexts = (m) => { for (const [id, v] of Object.entries(m)) $(id).textContent = v; };
  const sampleBtns = [...document.querySelectorAll('.sample-btn')], presetBtns = [...document.querySelectorAll('.preset-btn')];
  const thumbBtns = [...document.querySelectorAll('.thumb-btn')], cropBtns = [...document.querySelectorAll('.crop-btn')];
  let MediaCtor = null, wasmMod = null, wasmSize = 0, media = null, samples = null, bootPromise = null, ready = false;
  let curSrc = null, curDec = null, curRgba = null, curPreset = 0, curScale = 1, curCrop = 'full', lastEnc = null, dlUrl = null, loadSeq = 0;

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
    disposeStudioCore();
  }

  // Readiness is published only after both Wasm modules load AND the built-in samples are generated.
  async function ensureBooted() {
    if (ready && _core) return ensureMedia();
    if (ready) resetBoot(); // studio_core trap recovery failed: re-boot from scratch
    if (!bootPromise) {
      bootPromise = (async () => {
        const [sdk, mResp, cResp] = await Promise.all([import('./dist/index.mjs'), fetch('./dist/alien_media_full.wasm'), fetch('./dist/studio_core.wasm')]);
        if (!mResp.ok) throw new Error(`HTTP ${mResp.status} loading ./dist/alien_media_full.wasm`);
        if (!cResp.ok) throw new Error(`HTTP ${cResp.status} loading ./dist/studio_core.wasm`);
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

  function resetPreview() {
    curDec = curRgba = lastEnc = null; $('download-btn').disabled = true; revokeDl();
    canvas.width = canvas.height = 1; ctx.clearRect(0, 0, 1, 1);
    setTexts({
      'meta-source': '--', 'meta-probe': '--', 'meta-dims': '--', 'meta-exif': '--', 'meta-mode': '--', 'meta-grade': '--',
      'meta-summary-badge': 'None', 'meta-exif-bytes': 'None', 'meta-icc-bytes': 'None', 'meta-xmp-bytes': 'None', 'meta-xmp-preview': 'None',
      'exif-detail': 'Detected orientation: --', 'thumb-detail': 'Scale: Full (1:1 native decode)', 'crop-detail': 'Crop: Full Frame',
      'probe-badge': 'Probe: --', 'latency-badge': 'Decode: -- ms', 'enc-bytes': '--', 'enc-ratio': '--', 'enc-time': '--',
    });
  }

  function runEncode() {
    if (!curDec || !curRgba) return;
    setErr('');
    try {
      const m = ensureMedia(), dstFmt = Number($('encode-format').value), meta = FORMAT_META[dstFmt];
      if (!m) return;
      if (!meta) throw new Error(`Unsupported output format: ${dstFmt}`);
      $('quality-row').style.opacity = meta.lossy ? '1' : '0.5'; $('quality-slider').disabled = !meta.lossy;
      const t0 = performance.now(), enc = encodeRgbaFrame(m, curRgba, curDec.width, curDec.height, dstFmt, Number($('quality-slider').value));
      const st = formatEncodeStats(curDec.width * curDec.height * 4, enc.byteLength, performance.now() - t0);
      lastEnc = { bytes: enc, meta };
      setTexts({ 'enc-bytes': st.size, 'enc-ratio': st.ratio, 'enc-time': st.time }); $('download-btn').disabled = false;
    } catch (err) {
      lastEnc = null; $('download-btn').disabled = true;
      setTexts({ 'enc-bytes': '--', 'enc-ratio': '--', 'enc-time': '--' }); setErr(fmtErr(err));
    }
  }

  function renderFrame() {
    if (!curSrc) return;
    setErr('');
    try {
      const m = ensureMedia();
      if (!m) return;
      const res = decodeStudioSource(m, curSrc.bytes, { autoOrient: Boolean($('auto-orient-toggle').checked), thumbScale: curScale, crop: curCrop });
      const rgba = toRgba8(res.decoded), t1 = performance.now();
      const graded = applyCameraPreset(m, rgba, res.decoded.width, res.decoded.height, curPreset), gradeMs = performance.now() - t1, mt = res.meta;
      curDec = res.decoded; curRgba = graded; canvas.width = curDec.width; canvas.height = curDec.height;
      ctx.putImageData(new ImageData(new Uint8ClampedArray(graded), curDec.width, curDec.height), 0, 0);
      setTexts({
        'probe-badge': res.probeSummary.pill, 'meta-probe': res.probeSummary.detail, 'thumb-detail': res.thumbDetail, 'crop-detail': res.cropDetail,
        'meta-exif': res.exifReadout.metaExif, 'meta-mode': res.modeLabel, 'exif-detail': res.exifReadout.exifDetail, 'meta-xmp-preview': safeXmpPreview(mt),
      });
      // Metadata/telemetry formatting runs after the image is on screen, so it can never blank a valid frame.
      try {
        const vm = coreOutJson(512, (e, op, oc) => e.sc_format_frame_vm(
          curSrc.bytes.byteLength, res.decoded.width, res.decoded.height, curPreset, mt?.totalBytes || 0,
          mt?.hasExif ? mt.exif.byteLength : 0, mt?.hasIcc ? mt.icc.byteLength : 0, mt?.hasXmp ? mt.xmp.byteLength : 0,
          res.decodeMs, gradeMs, op, oc), 'formatFrameVm');
        setTexts({
          'meta-summary-badge': vm.metaSummary, 'meta-exif-bytes': vm.metaExifBytes, 'meta-icc-bytes': vm.metaIccBytes, 'meta-xmp-bytes': vm.metaXmpBytes,
          'meta-source': `${curSrc.name} (${vm.srcSize})`, 'meta-dims': vm.dims, 'meta-grade': vm.grade,
          'latency-badge': `${res.statusPrefix}: ${vm.decMs} ms | Grade: ${vm.gradeMs} ms`,
        });
      } catch (err) { setErr(`Metadata readout unavailable: ${fmtErr(err)}`); }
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
      if (seq === loadSeq) { curSrc = { name: file.name || 'uploaded-image', format: file.type || 'Custom', bytes: buf }; renderFrame(); }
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
