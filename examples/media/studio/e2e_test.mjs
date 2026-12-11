#!/usr/bin/env node
/**
 * Automated Node & Bun E2E test for Alien Mobile Media Studio.
 * Verifies compiled examples/media/studio/dist/alien_media_full.wasm loads with 0 imports,
 * decodes all 3 built-in samples, swaps dimensions on EXIF Orientation=6 toggle, runs all
 * 6 Wasm32 cameraGrade presets, and re-encodes to JPEG, WebP VP8, WebP VP8L, and PNG.
 */
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  AMM_PIX_RGBA8,
  AMM_FMT_PNG,
  AMM_FMT_WEBP_LL,
  AMM_FMT_WEBP_VP8,
  AMM_FMT_JPEG,
  AlienMediaWasm,
} from './dist/index.mjs';
import {
  generateBuiltinSamples,
  applyCameraPreset,
  encodeRgbaFrame,
  injectJpegExif,
  injectJpegXmp,
  computeThumbnailBounds,
  computeCropRect,
  formatProbeSummary,
  sanitizeXmpPreview,
  rgbaToNv21,
  rgbaToRgb8,
  toRgba8,
  PRESETS,
  CROP_PRESETS,
  STUDIO_WASM_OPTS,
  studioDecodeLimits,
} from './studio.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const distDir = process.argv[2] ? path.resolve(process.argv[2]) : path.join(__dirname, 'dist');
const wasmPath = path.join(distDir, 'alien_media_full.wasm');
assert.ok(fs.existsSync(wasmPath), `missing ${wasmPath}; run build_studio.aln first`);

const wasmBytes = new Uint8Array(fs.readFileSync(wasmPath));
const mod = new WebAssembly.Module(wasmBytes);
assert.equal(WebAssembly.Module.imports(mod).length, 0, 'Wasm32 module must have 0 host imports');

const media = new AlienMediaWasm(mod, STUDIO_WASM_OPTS);
try {
  // 1. Generate built-in studio samples via live Wasm32 encoder
  const samples = generateBuiltinSamples(media);
  assert.ok(samples.exif6.bytes.byteLength > 200, 'EXIF-6 JPEG sample too small');
  assert.ok(samples.sticker.bytes.byteLength > 200, 'Alpha Sticker PNG sample too small');
  assert.ok(samples.webp.bytes.byteLength > 200, 'Gradient Photo WebP sample too small');

  // 2. Verify EXIF orientation detection and dimension swap on Orientation=6 toggle
  const detectedOri = media.exifOrientation(samples.exif6.bytes);
  assert.equal(detectedOri, 6, 'EXIF-6 JPEG must report orientation 6');

  const rawExif = media.decode(samples.exif6.bytes, { autoOrient: false });
  assert.equal(rawExif.width, 192, 'raw EXIF-6 width must be 192');
  assert.equal(rawExif.height, 128, 'raw EXIF-6 height must be 128');
  assert.equal(rawExif.orientation, 6);
  assert.equal(rawExif.orientationApplied, false);

  const orientedExif = media.decode(samples.exif6.bytes, { autoOrient: true });
  assert.equal(orientedExif.width, 128, 'auto-oriented EXIF-6 width must swap to 128');
  assert.equal(orientedExif.height, 192, 'auto-oriented EXIF-6 height must swap to 192');
  assert.equal(orientedExif.orientation, 6);
  assert.equal(orientedExif.orientationApplied, true);

  // 3. Verify Alpha Sticker PNG preserves transparent corner alpha and opaque center
  const decSticker = media.decode(samples.sticker.bytes, { autoOrient: true });
  assert.equal(decSticker.width, 160);
  assert.equal(decSticker.height, 160);
  const stickerRgba = toRgba8(decSticker);
  assert.equal(stickerRgba[3], 0, 'sticker corner pixel must be transparent');
  assert.equal(stickerRgba[(80 * 160 + 80) * 4 + 3], 255, 'sticker center pixel must be opaque');

  // 4. Verify Gradient Photo WebP decodes cleanly
  const decWebp = media.decode(samples.webp.bytes, { autoOrient: true });
  assert.equal(decWebp.width, 192);
  assert.equal(decWebp.height, 144);

  // 4b. Verify Studio v2 probe() across all 3 built-in samples
  const probeExif = media.probe(samples.exif6.bytes);
  assert.equal(probeExif.format, AMM_FMT_JPEG);
  assert.equal(probeExif.width, 192);
  assert.equal(probeExif.height, 128);
  assert.equal(probeExif.orientation, 6);
  const probeExifSum = formatProbeSummary(probeExif);
  assert.ok(probeExifSum.pill.includes('JPEG'), 'probe pill must include JPEG');
  assert.ok(probeExifSum.pill.includes('EXIF-6'), 'probe pill must include EXIF-6');

  const probeSticker = media.probe(samples.sticker.bytes);
  assert.equal(probeSticker.format, AMM_FMT_PNG);
  assert.equal(probeSticker.channels, 4);
  assert.equal(formatProbeSummary(probeSticker).hasAlpha, true);

  const probeWebp = media.probe(samples.webp.bytes);
  assert.equal(probeWebp.format, AMM_FMT_WEBP_VP8);
  assert.equal(probeWebp.width, 192);
  assert.equal(probeWebp.height, 144);

  // 4c. Verify Studio v2 decodeThumbnail() across 1/2, 1/4, 1/8 scales (with EXIF-6 auto-orient)
  for (const scale of [2, 4, 8]) {
    const bAuto = computeThumbnailBounds(probeExif, scale, true);
    const thAuto = media.decodeThumbnail(samples.exif6.bytes, bAuto.maxW, bAuto.maxH, { autoOrient: true });
    assert.ok(thAuto.width <= bAuto.maxW && thAuto.height <= bAuto.maxH, `1/${scale} thumb exceeded bounds`);
    assert.ok(thAuto.width > 0 && thAuto.height > 0, `1/${scale} thumb empty`);
    assert.equal(thAuto.orientation, 6);
    assert.equal(thAuto.orientationApplied, true);
    assert.ok(thAuto.height > thAuto.width, `1/${scale} auto-oriented EXIF-6 thumb must be portrait`);

    const thPng = media.decodeThumbnail(samples.sticker.bytes, Math.floor(160 / scale), Math.floor(160 / scale));
    assert.equal(thPng.width, Math.floor(160 / scale));
    assert.equal(thPng.height, Math.floor(160 / scale));
  }

  // 4d. Verify Studio v2 decodeRegion() across all crop presets on JPEG and PNG
  for (const preset of CROP_PRESETS) {
    const jRect = computeCropRect(probeExif.width, probeExif.height, preset.id);
    const jCrop = media.decodeRegion(samples.exif6.bytes, jRect.x, jRect.y, jRect.w, jRect.h);
    assert.equal(jCrop.width, jRect.w, `JPEG crop ${preset.id} width mismatch`);
    assert.equal(jCrop.height, jRect.h, `JPEG crop ${preset.id} height mismatch`);

    const pRect = computeCropRect(probeSticker.width, probeSticker.height, preset.id);
    const pCrop = media.decodeRegion(samples.sticker.bytes, pRect.x, pRect.y, pRect.w, pRect.h);
    assert.equal(pCrop.width, pRect.w, `PNG crop ${preset.id} width mismatch`);
    assert.equal(pCrop.height, pRect.h, `PNG crop ${preset.id} height mismatch`);
  }

  // 4e. Verify Studio v2 extractMeta() with typed metadata properties & sanitized XMP preview
  const exifMeta = media.extractMeta(samples.exif6.bytes);
  assert.equal(exifMeta.hasExif, true);
  assert.equal(exifMeta.hasXmp, true);
  assert.equal(exifMeta.hasIcc, false);
  assert.equal(exifMeta.totalBytes, exifMeta.exif.byteLength + exifMeta.xmp.byteLength);
  assert.ok(exifMeta.xmpText && exifMeta.xmpText.includes('Alien Mobile Media Studio v2'));
  assert.equal(sanitizeXmpPreview('\x00  <x:xmpmeta/>\x07 '), '<x:xmpmeta/>');
  assert.equal(sanitizeXmpPreview(null), 'None');

  const stickerMeta = media.extractMeta(samples.sticker.bytes);
  assert.equal(stickerMeta.hasExif, false);
  assert.equal(stickerMeta.hasIcc, false);
  assert.equal(stickerMeta.hasXmp, false);
  assert.equal(stickerMeta.totalBytes, 0);
  assert.equal(stickerMeta.xmpText, null);

  // 5. Verify all 6 Wasm32 camera presets run and produce distinct graded pixels
  const baseRgba = toRgba8(orientedExif);
  const presetDigests = new Set();
  for (const preset of PRESETS) {
    const graded = applyCameraPreset(media, baseRgba, orientedExif.width, orientedExif.height, preset.id);
    assert.equal(graded.byteLength, orientedExif.width * orientedExif.height * 4);
    let sum = 0;
    for (let i = 0; i < graded.length; i += 17) sum = (sum + graded[i] * ((i % 251) + 1)) >>> 0;
    presetDigests.add(sum);
  }
  assert.ok(presetDigests.size >= 5, `expected distinct camera preset outputs, got ${presetDigests.size}`);

  // 6. Verify live Wasm32 multi-format re-encoding + magic headers + decode round-trip
  const gradedCinema = applyCameraPreset(media, baseRgba, orientedExif.width, orientedExif.height, 5);
  const formats = [
    { id: AMM_FMT_JPEG, name: 'JPEG', check: (b) => b[0] === 0xff && b[1] === 0xd8 },
    { id: AMM_FMT_WEBP_VP8, name: 'WebP VP8', check: (b) => b[0] === 0x52 && b[1] === 0x49 && b[8] === 0x57 },
    { id: AMM_FMT_WEBP_LL, name: 'WebP VP8L', check: (b) => b[0] === 0x52 && b[1] === 0x49 && b[8] === 0x57 },
    { id: AMM_FMT_PNG, name: 'PNG', check: (b) => b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47 },
  ];

  const report = [];
  for (const fmt of formats) {
    const out = encodeRgbaFrame(media, gradedCinema, orientedExif.width, orientedExif.height, fmt.id, 80);
    assert.ok(out.byteLength > 64, `${fmt.name} encoded output unexpectedly small`);
    assert.ok(fmt.check(out), `${fmt.name} magic header check failed`);
    const roundTrip = media.decode(out, { autoOrient: true });
    assert.equal(roundTrip.width, orientedExif.width, `${fmt.name} round-trip width mismatch`);
    assert.equal(roundTrip.height, orientedExif.height, `${fmt.name} round-trip height mismatch`);
    report.push(`${fmt.name}=${out.byteLength}B`);
  }

  // 7. Verify large 5 MP phone-scale photo (2560x1920, 19.66 MiB RGBA8) across JPEG, PNG, and cameraGrade
  //    on the same Wasm32 instance without trapping or exceeding exchange buffers.
  const lw = 2560;
  const lh = 1920;
  const bigRgba = new Uint8Array(lw * lh * 4);
  for (let i = 0; i < bigRgba.length; i += 4) {
    bigRgba[i] = 64;
    bigRgba[i + 1] = 128;
    bigRgba[i + 2] = 192;
    bigRgba[i + 3] = 255;
  }
  const bigJpg = encodeRgbaFrame(media, bigRgba, lw, lh, AMM_FMT_JPEG, 75);
  const bigDec = media.decode(bigJpg, studioDecodeLimits(true));
  assert.equal(bigDec.width, lw, 'large phone-scale JPEG width mismatch');
  assert.equal(bigDec.height, lh, 'large phone-scale JPEG height mismatch');

  const bigPng = encodeRgbaFrame(media, bigRgba, lw, lh, AMM_FMT_PNG, 80);
  const bigPngDec = media.decode(bigPng, studioDecodeLimits(true));
  assert.equal(bigPngDec.width, lw, '5 MP phone-scale PNG width mismatch');
  assert.equal(bigPngDec.height, lh, '5 MP phone-scale PNG height mismatch');

  const gradedBig = applyCameraPreset(media, bigRgba, lw, lh, 1);
  assert.equal(gradedBig.byteLength, lw * lh * 4, '5 MP phone-scale cameraGrade byte length mismatch');

  // 8. Negative validation guards on pure Studio helpers (malformed SOI, orientation, pixelFormat, truncated buffers)
  assert.throws(() => injectJpegExif(new Uint8Array([0x00, 0x01]), 6), RangeError);
  assert.throws(() => injectJpegExif(new Uint8Array([0xff, 0xd8, 0xff, 0xd9]), 9), RangeError);
  assert.throws(() => injectJpegXmp(new Uint8Array([0x00, 0x01]), '<x/>'), RangeError);
  assert.throws(() => computeThumbnailBounds(probeExif, 3, true), RangeError);
  assert.throws(() => computeCropRect(160, 160, 'unknown'), RangeError);
  assert.throws(
    () => toRgba8({ pixels: new Uint8Array(16), width: 2, height: 2, pixelFormat: 99 }),
    RangeError,
  );
  assert.throws(
    () => toRgba8({ pixels: new Uint8Array(4), width: 2, height: 2, pixelFormat: AMM_PIX_RGBA8 }),
    RangeError,
  );
  assert.throws(() => rgbaToRgb8(new Uint8Array(4), 2, 2), RangeError);
  assert.throws(() => rgbaToNv21(new Uint8Array(4), 2, 2), RangeError);
  assert.throws(() => applyCameraPreset(media, new Uint8Array(16), 2, 2, 6), RangeError);

  const rtName = typeof Bun !== 'undefined' ? `Bun ${Bun.version}` : `Node ${process.version}`;
  console.log(
    `[PASS] Mobile Media Studio v2 E2E (${rtName}): 0-import Wasm32, probe, thumbnails (1/2,1/4,1/8), ` +
      `region crop, extractMeta (EXIF+XMP), EXIF-6 swap 192x128->128x192, ` +
      `2560x1920 5MP JPEG+PNG+Grade, helper guards, 6 presets, 4 encoders (${report.join(', ')})`,
  );
} finally {
  media.dispose();
}
