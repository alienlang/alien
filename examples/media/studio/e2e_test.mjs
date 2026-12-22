#!/usr/bin/env node
// Thin Node & Bun Wasm32 runner shim for Alien Mobile Media Studio E2E.
// Fixture synthesis, pixel parity, negative-bounds tests, and E2E assertions run in studio_core.wasm.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import * as st from './studio.mjs';

const dir = path.dirname(fileURLToPath(import.meta.url));
const dist = process.argv[2] ? path.resolve(process.argv[2]) : path.join(dir, 'dist');
const mediaWasm = path.join(dist, 'alien_media_full.wasm'), coreWasm = path.join(dist, 'studio_core.wasm');
assert.ok(fs.existsSync(mediaWasm) && fs.existsSync(coreWasm), `missing Wasm bundle in ${dist}; run build_studio.aln`);
const sdkPath = fs.existsSync(path.join(dist, 'index.mjs')) ? path.join(dist, 'index.mjs') : path.resolve(dir, '../../../ext/media_mobile/web/index.mjs');
const { AMM_PIX_RGBA8, AMM_FMT_PNG, AMM_FMT_WEBP_LL, AMM_FMT_WEBP_VP8, AMM_FMT_JPEG, AlienMediaWasm } = await import(pathToFileURL(sdkPath).href);
const mediaMod = new WebAssembly.Module(new Uint8Array(fs.readFileSync(mediaWasm)));
const coreMod = new WebAssembly.Module(new Uint8Array(fs.readFileSync(coreWasm)));
assert.equal(WebAssembly.Module.imports(mediaMod).length, 0, 'alien_media_full.wasm must have 0 imports');
assert.equal(WebAssembly.Module.imports(coreMod).length, 0, 'studio_core.wasm must have 0 imports');
st.initStudioCore(coreMod);
const media = new AlienMediaWasm(mediaMod, st.STUDIO_WASM_OPTS);
const throwsRange = (fn) => { try { fn(); return false; } catch (e) { return e instanceof RangeError; } };
const sb = (v, k) => { assert.equal(typeof v, 'boolean', `${k} must be a typed boolean`); return v; };
const CRC = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
const crc32 = (b) => { let c = ~0; for (const x of b) c = CRC[(c ^ x) & 255] ^ (c >>> 8); return ~c >>> 0; };
// Insert an uncompressed "XML:com.adobe.xmp" iTXt chunk right after IHDR of a valid PNG.
function pngWithXmp(png, xmp) {
  const body = new Uint8Array([...new TextEncoder().encode('XML:com.adobe.xmp'), 0, 0, 0, 0, 0, ...new TextEncoder().encode(xmp)]);
  const chunk = new Uint8Array(12 + body.length), dv = new DataView(chunk.buffer);
  dv.setUint32(0, body.length); chunk.set([105, 84, 88, 116], 4); chunk.set(body, 8); dv.setUint32(8 + body.length, crc32(chunk.subarray(4, 8 + body.length)));
  return new Uint8Array([...png.subarray(0, 33), ...chunk, ...png.subarray(33)]);
}

try {
  const sm = st.generateBuiltinSamples(media), raw = media.decode(sm.exif6.bytes, { autoOrient: false });
  const ori = media.decode(sm.exif6.bytes, { autoOrient: true }), stk = media.decode(sm.sticker.bytes, { autoOrient: true });
  const stkRgba = st.toRgba8(stk), wbp = media.decode(sm.webp.bytes, { autoOrient: true });
  const pE = media.probe(sm.exif6.bytes), pS = media.probe(sm.sticker.bytes), pW = media.probe(sm.webp.bytes);

  let thumbsOk = 0, cropsOk = 0, encodersOk = 0;
  for (const s of [2, 4, 8]) {
    const b = st.computeThumbnailBounds(pE, s, true), th = media.decodeThumbnail(sm.exif6.bytes, b.maxW, b.maxH, { autoOrient: true });
    const tp = media.decodeThumbnail(sm.sticker.bytes, Math.floor(160 / s), Math.floor(160 / s));
    if (th.width <= b.maxW && th.height <= b.maxH && th.width > 0 && th.orientation === 6 && th.orientationApplied === true &&
        th.height > th.width && tp.width === Math.floor(160 / s) && tp.height === Math.floor(160 / s)) thumbsOk++;
  }
  for (const c of st.CROP_PRESETS) {
    const jr = st.computeCropRect(pE.width, pE.height, c.id), jc = media.decodeRegion(sm.exif6.bytes, jr.x, jr.y, jr.w, jr.h);
    const pr = st.computeCropRect(pS.width, pS.height, c.id), pc = media.decodeRegion(sm.sticker.bytes, pr.x, pr.y, pr.w, pr.h);
    if (jc.width === jr.w && jc.height === jr.h && pc.width === pr.w && pc.height === pr.h) cropsOk++;
  }

  const em = media.extractMeta(sm.exif6.bytes), sMeta = media.extractMeta(sm.sticker.bytes);
  const gifB = st.genFixtureBytes(0), bmpB = st.genFixtureBytes(1);
  const gF = st.decodeStudioSource(media, gifB, { autoOrient: true }), gR = st.toRgba8(gF.decoded);
  const bF = st.decodeStudioSource(media, bmpB, { autoOrient: true }), bR = st.toRgba8(bF.decoded);
  const gT = st.decodeStudioSource(media, gifB, { autoOrient: true, thumbScale: 2 }), bT = st.decodeStudioSource(media, bmpB, { autoOrient: true, thumbScale: 2 });
  const wC = st.decodeStudioSource(media, sm.webp.bytes, { autoOrient: true, crop: 'center50' });
  const gC = st.decodeStudioSource(media, gifB, { autoOrient: true, crop: 'center50' }), bC = st.decodeStudioSource(media, bmpB, { autoOrient: true, crop: 'center50' });
  const cE = st.decodeStudioSource(media, sm.exif6.bytes, { autoOrient: true, crop: 'center50' });

  const base = st.toRgba8(ori), graded = st.PRESETS.map((p) => st.applyCameraPreset(media, base, ori.width, ori.height, p.id));
  const digests = new Set(graded.map((g) => st.presetDigest(g))), presetLenOk = graded.filter((g) => g.byteLength === ori.width * ori.height * 4).length;
  const xmpPng = pngWithXmp(st.encodeRgbaFrame(media, st.fillRgba(8, 8, 200, 40, 90, 255), 8, 8, AMM_FMT_PNG, 90),
    `<x:xmpmeta xmlns:x="adobe:ns:meta/">${'Alien Studio XMP '.repeat(18200)}</x:xmpmeta>`);
  const xS = st.decodeStudioSource(media, xmpPng, { autoOrient: true }), bigXmpPreview = st.safeXmpPreview(xS.meta);
  const ce = new WebAssembly.Instance(coreMod, {}).exports, pa = (ce.alien_lib_init(), Number(ce.alien_wasm_alloc(16)) >>> 0);
  new Uint8Array(ce.memory.buffer, pa, 16).set([...Array(16).keys()]);
  const preserveAlphaOverlap = ce.sc_preserve_alpha(pa + 4, 8, pa, 8);
  const preserveAlphaOverlapUneq = ce.sc_preserve_alpha(pa + 8, 8, pa, 16);
  const preserveAlphaUntouched = new Uint8Array(ce.memory.buffer, pa, 16).every((x, i) => x === i);
  ce.alien_wasm_free(pa, 16);
  const cin = st.applyCameraPreset(media, base, ori.width, ori.height, 5), encRep = [];
  for (const [id, nm] of [[AMM_FMT_JPEG, 'JPEG'], [AMM_FMT_WEBP_VP8, 'WebP VP8'], [AMM_FMT_WEBP_LL, 'WebP VP8L'], [AMM_FMT_PNG, 'PNG']]) {
    const out = st.encodeRgbaFrame(media, cin, ori.width, ori.height, id, 80), rt = media.decode(out, { autoOrient: true });
    if (out.byteLength > 64 && st.checkMagic(out, id) && rt.width === ori.width && rt.height === ori.height) encodersOk++;
    encRep.push(`${nm}=${out.byteLength}B`);
  }

  const big = st.fillRgba(2560, 1920, 64, 128, 192, 255);
  const bigJ = media.decode(st.encodeRgbaFrame(media, big, 2560, 1920, AMM_FMT_JPEG, 75), st.studioDecodeLimits(true));
  const bigP = media.decode(st.encodeRgbaFrame(media, big, 2560, 1920, AMM_FMT_PNG, 80), st.studioDecodeLimits(true));
  const bigG = st.applyCameraPreset(media, big, 2560, 1920, 1);
  const negGuardsPassed = [
    () => st.injectJpegExif(new Uint8Array([0, 1]), 6), () => st.injectJpegExif(new Uint8Array([255, 216, 255, 217]), 9),
    () => st.injectJpegXmp(new Uint8Array([0, 1]), '<x/>'), () => st.computeThumbnailBounds(pE, 3, true),
    () => st.computeCropRect(160, 160, 'unknown'), () => st.toRgba8({ pixels: new Uint8Array(16), width: 2, height: 2, pixelFormat: 99 }),
    () => st.toRgba8({ pixels: new Uint8Array(4), width: 2, height: 2, pixelFormat: AMM_PIX_RGBA8 }),
    () => st.rgbaToRgb8(new Uint8Array(4), 2, 2), () => st.rgbaToNv21(new Uint8Array(4), 2, 2),
    () => st.applyCameraPreset(media, new Uint8Array(16), 2, 2, 6), () => st.makeExifTiff(4294967302), () => st.makeExifTiff(6.5),
    () => st.computeThumbnailBounds(pE, 4294967298, true), () => st.formatProbeSummary({ ...pE, orientation: undefined }),
    () => st.formatProbeSummary({ ...pE, orientation: '6' }), () => st.formatExifReadout({}, { orientation: 1, orientationApplied: false }, true),
  ].filter(throwsRange).length;

  console.log(st.validateE2eJson({
    runtime: typeof Bun !== 'undefined' ? `Bun ${Bun.version}` : `Node ${process.version}`, encReport: encRep.join(', '),
    exif6Bytes: sm.exif6.bytes.byteLength, stickerBytes: sm.sticker.bytes.byteLength, webpBytes: sm.webp.bytes.byteLength,
    detectedOri: media.exifOrientation(sm.exif6.bytes), rawW: raw.width, rawH: raw.height, rawOri: raw.orientation, rawApplied: sb(raw.orientationApplied, 'rawApplied'),
    oriW: ori.width, oriH: ori.height, oriOri: ori.orientation, oriApplied: sb(ori.orientationApplied, 'oriApplied'), stickerW: stk.width, stickerH: stk.height,
    stickerCornerA: stkRgba[3], stickerCenterA: stkRgba[(80 * 160 + 80) * 4 + 3], webpW: wbp.width, webpH: wbp.height,
    probeExifFmt: pE.format, probeExifW: pE.width, probeExifH: pE.height, probeExifOri: pE.orientation, probeExifPill: st.formatProbeSummary(pE).pill,
    probeStickerFmt: pS.format, probeStickerCh: pS.channels, probeStickerAlpha: st.formatProbeSummary(pS).hasAlpha,
    probeWebpFmt: pW.format, probeWebpW: pW.width, probeWebpH: pW.height, thumbsOk, cropsOk, metaHasExif: em.hasExif, metaHasXmp: em.hasXmp,
    metaHasIcc: em.hasIcc, metaTotal: em.totalBytes, metaExifLen: em.exif.byteLength, metaXmpLen: em.xmp.byteLength, metaXmpText: em.xmpText || '',
    sanitizedCtrl: st.sanitizeXmpPreview('\x00  <x:xmpmeta/>\x07 '), sanitizedNull: st.sanitizeXmpPreview(null),
    sanitizedNbsp: st.sanitizeXmpPreview('\u00a0'), sanitizedEmoji: st.sanitizeXmpPreview('\u{1F600}AB', 2),
    bigXmpHas: xS.meta?.hasXmp, bigXmpLen: xS.meta?.xmp.byteLength, bigXmpW: xS.decoded.width, bigXmpH: xS.decoded.height,
    bigXmpPreviewLen: bigXmpPreview.length, bigXmpPreview, hugeXmpPreview: st.safeXmpPreview({ totalBytes: 1, xmpText: 'x'.repeat(1048577) }),
    stickerMetaAny: !(sMeta.hasExif === false && sMeta.hasIcc === false && sMeta.hasXmp === false && sMeta.totalBytes === 0 && sMeta.xmpText === null),
    gifFmt: gF.probe.format, gifMetaNull: gF.meta === null, gifW: gF.decoded.width, gifH: gF.decoded.height, gifR: gR[0], gifG: gR[1], gifB: gR[2],
    gifThumbFb: gT.thumbFallback, gifThumbMode: gT.modeLabel, gifThumbDetail: gT.thumbDetail,
    gifThumbW: gT.decoded.width, gifThumbH: gT.decoded.height, gifCropFb: gC.cropFallback, gifCropDetail: gC.cropDetail,
    bmpFmt: bF.probe.format, bmpMetaNull: bF.meta === null, bmpW: bF.decoded.width, bmpH: bF.decoded.height, bmpR: bR[0], bmpG: bR[1], bmpB: bR[2],
    bmpThumbFb: bT.thumbFallback, bmpThumbMode: bT.modeLabel, bmpThumbDetail: bT.thumbDetail,
    bmpThumbW: bT.decoded.width, bmpThumbH: bT.decoded.height, bmpCropFb: bC.cropFallback, bmpCropW: bC.decoded.width, bmpCropH: bC.decoded.height, webpCropOk: wC.isRegionCrop, webpCropFb: wC.cropFallback,
    webpCropW: wC.decoded.width, webpCropH: wC.decoded.height, cropExif6IsRoi: cE.isRegionCrop, cropExif6DecOri: cE.decoded.orientation,
    cropExif6DispOri: cE.exifReadout.displayOrientation, cropExif6Meta: cE.exifReadout.metaExif, cropExif6Mode: cE.modeLabel, cropExif6Detail: cE.exifReadout.exifDetail,
    directReadoutDispOri: st.formatExifReadout({ orientation: 6 }, { orientation: 1, orientationApplied: false }, true).displayOrientation,
    directReadoutMeta: st.formatExifReadout({ orientation: 6 }, { orientation: 1, orientationApplied: false }, true).metaExif,
    presetDistinct: digests.size, presetLenOk, preserveAlphaOverlap, preserveAlphaOverlapUneq, preserveAlphaUntouched, encodersOk, bigJpgW: bigJ.width, bigJpgH: bigJ.height, bigPngW: bigP.width, bigPngH: bigP.height,
    bigGradeLen: bigG.byteLength, negGuardsPassed, coreSelfTestOk: st.runCoreSelfTest() > 0 ? 1 : 0, leakedAllocs: st.getCoreAllocBalance(),
  }));
} finally { media.dispose(); st.disposeStudioCore(); }
