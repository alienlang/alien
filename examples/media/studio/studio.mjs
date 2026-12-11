/**
 * Alien Mobile Media Studio -- Zero-dependency browser app powered by alien_media_full.wasm.
 * Exports pure helpers so e2e_test.mjs exercises the exact same sample, decode-fallback, and
 * pixel-conversion paths without requiring ./dist/index.mjs at module import time.
 */

// Frozen C11 / Wasm32 ABI constants (matching ext/media_mobile/web/index.mjs).
const AMM_ERR_UNSUPPORTED_FORMAT = 2;
const AMM_PIX_GRAY8 = 1;
const AMM_PIX_RGB8 = 2;
const AMM_PIX_RGBA8 = 3;
const AMM_FMT_PNG = 1;
const AMM_FMT_WEBP_LL = 2;
const AMM_FMT_WEBP_VP8 = 3;
const AMM_FMT_JPEG = 4;
const AMM_FMT_GIF = 5;
const AMM_FMT_BMP = 6;
const AMM_FMT_WEBP_ANIM = 7;

export const PROBE_FORMAT_NAMES = Object.freeze({
  [AMM_FMT_PNG]: 'PNG',
  [AMM_FMT_WEBP_LL]: 'WebP (VP8L)',
  [AMM_FMT_WEBP_VP8]: 'WebP (VP8)',
  [AMM_FMT_JPEG]: 'JPEG',
  [AMM_FMT_GIF]: 'GIF',
  [AMM_FMT_BMP]: 'BMP',
  [AMM_FMT_WEBP_ANIM]: 'WebP (Anim)',
});

export const THUMB_SCALES = Object.freeze([1, 2, 4, 8]);

export const CROP_PRESETS = Object.freeze([
  { id: 'full', name: 'Full Frame' },
  { id: 'center50', name: 'Center 50%' },
  { id: 'tl50', name: 'Top-Left 50%' },
  { id: 'br50', name: 'Bottom-Right 50%' },
]);

export const EXIF_LABELS = Object.freeze({
  1: '1 (Normal)',
  2: '2 (Flip H)',
  3: '3 (Rotate 180)',
  4: '4 (Flip V)',
  5: '5 (Transpose)',
  6: '6 (Rotate 90 CW)',
  7: '7 (Transverse)',
  8: '8 (Rotate 270 CW)',
});

export const PRESETS = Object.freeze([
  { id: 0, name: 'Original' },
  { id: 1, name: 'Warm Film' },
  { id: 2, name: 'Crisp Mono' },
  { id: 3, name: 'Vivid' },
  { id: 4, name: 'Vignette' },
  { id: 5, name: '3D LUT Cinema' },
]);

export const FORMAT_META = Object.freeze({
  [AMM_FMT_JPEG]: { name: 'JPEG', ext: 'jpg', mime: 'image/jpeg', lossy: true },
  [AMM_FMT_WEBP_VP8]: { name: 'WebP VP8', ext: 'webp', mime: 'image/webp', lossy: true },
  [AMM_FMT_WEBP_LL]: { name: 'WebP VP8L', ext: 'webp', mime: 'image/webp', lossy: false },
  [AMM_FMT_PNG]: { name: 'PNG', ext: 'png', mime: 'image/png', lossy: false },
});

/**
 * Validates positive integer image dimensions and RGBA/RGB/GRAY buffer byte length.
 */
function assertDimsAndBuf(buf, w, h, bpp, fnName) {
  if (!(buf instanceof Uint8Array)) {
    throw new TypeError(`${fnName}: pixel buffer must be a Uint8Array`);
  }
  if (!Number.isSafeInteger(w) || w <= 0 || !Number.isSafeInteger(h) || h <= 0) {
    throw new RangeError(`${fnName}: invalid dimensions ${w}x${h}`);
  }
  const need = w * h * bpp;
  if (buf.byteLength < need) {
    throw new RangeError(`${fnName}: buffer too small (${buf.byteLength} < ${need})`);
  }
}

/**
 * Builds a minimal valid little-endian TIFF IFD0 orientation payload.
 * @param {number} ori Orientation 1..8
 * @returns {Uint8Array}
 */
export function makeExifTiff(ori) {
  if (!Number.isInteger(ori) || ori < 1 || ori > 8) {
    throw new RangeError(`makeExifTiff: orientation must be an integer in 1..8 (got ${ori})`);
  }
  const b = new Uint8Array(26);
  const dv = new DataView(b.buffer);
  b[0] = 0x49;
  b[1] = 0x49;
  dv.setUint16(2, 42, true);
  dv.setUint32(4, 8, true);
  dv.setUint16(8, 1, true);
  dv.setUint16(10, 0x0112, true);
  dv.setUint16(12, 3, true);
  dv.setUint32(14, 1, true);
  dv.setUint16(18, ori, true);
  dv.setUint32(22, 0, true);
  return b;
}

/**
 * Injects an APP1 Exif segment right after the JPEG SOI marker (FF D8).
 * @param {Uint8Array} jpegBytes
 * @param {number} ori
 * @returns {Uint8Array}
 */
export function injectJpegExif(jpegBytes, ori) {
  if (!(jpegBytes instanceof Uint8Array) || jpegBytes.byteLength < 2 ||
      jpegBytes[0] !== 0xff || jpegBytes[1] !== 0xd8) {
    throw new RangeError('injectJpegExif: input must be a JPEG starting with SOI (FF D8)');
  }
  const tiff = makeExifTiff(ori);
  const segLen = 2 + 6 + tiff.length;
  const out = new Uint8Array(2 + 2 + segLen + (jpegBytes.length - 2));
  out[0] = 0xff;
  out[1] = 0xd8;
  out[2] = 0xff;
  out[3] = 0xe1;
  out[4] = (segLen >> 8) & 0xff;
  out[5] = segLen & 0xff;
  out.set([0x45, 0x78, 0x69, 0x66, 0x00, 0x00], 6);
  out.set(tiff, 12);
  out.set(jpegBytes.subarray(2), 12 + tiff.length);
  return out;
}

/**
 * Injects an APP1 XMP segment right after the JPEG SOI marker (FF D8).
 * @param {Uint8Array} jpegBytes
 * @param {string} xmpXml
 * @returns {Uint8Array}
 */
export function injectJpegXmp(jpegBytes, xmpXml) {
  if (!(jpegBytes instanceof Uint8Array) || jpegBytes.byteLength < 2 ||
      jpegBytes[0] !== 0xff || jpegBytes[1] !== 0xd8) {
    throw new RangeError('injectJpegXmp: input must be a JPEG starting with SOI (FF D8)');
  }
  const enc = new TextEncoder();
  const ns = enc.encode('http://ns.adobe.com/xap/1.0/\0');
  const payload = enc.encode(String(xmpXml));
  const segLen = 2 + ns.length + payload.length;
  if (segLen > 65535) {
    throw new RangeError('injectJpegXmp: XMP segment exceeds 65535 bytes');
  }
  const out = new Uint8Array(2 + 2 + segLen + (jpegBytes.length - 2));
  out[0] = 0xff;
  out[1] = 0xd8;
  out[2] = 0xff;
  out[3] = 0xe1;
  out[4] = (segLen >> 8) & 0xff;
  out[5] = segLen & 0xff;
  out.set(ns, 6);
  out.set(payload, 6 + ns.length);
  out.set(jpegBytes.subarray(2), 6 + ns.length + payload.length);
  return out;
}

/**
 * Computes thumbnail target bounds (maxW, maxH) from probed dimensions, scale divisor, and EXIF auto-orient.
 * @param {{ width: number, height: number, orientation: number }} probe
 * @param {number} scale
 * @param {boolean} autoOrient
 * @returns {{ maxW: number, maxH: number }}
 */
export function computeThumbnailBounds(probe, scale, autoOrient) {
  if (!probe || !Number.isSafeInteger(probe.width) || !Number.isSafeInteger(probe.height) ||
      probe.width <= 0 || probe.height <= 0) {
    throw new RangeError('computeThumbnailBounds: invalid probe dimensions');
  }
  if (!THUMB_SCALES.includes(scale)) {
    throw new RangeError(`computeThumbnailBounds: unsupported scale ${scale}`);
  }
  const swaps = Boolean(autoOrient) && probe.orientation >= 5 && probe.orientation <= 8;
  const dispW = swaps ? probe.height : probe.width;
  const dispH = swaps ? probe.width : probe.height;
  return {
    maxW: Math.max(1, Math.floor(dispW / scale)),
    maxH: Math.max(1, Math.floor(dispH / scale)),
  };
}

/**
 * Computes a stored-orientation crop rectangle for decodeRegion.
 * @param {number} width
 * @param {number} height
 * @param {string} cropId
 * @returns {{ x: number, y: number, w: number, h: number }}
 */
export function computeCropRect(width, height, cropId) {
  if (!Number.isSafeInteger(width) || width <= 0 || !Number.isSafeInteger(height) || height <= 0) {
    throw new RangeError(`computeCropRect: invalid dimensions ${width}x${height}`);
  }
  if (cropId === 'full') return { x: 0, y: 0, w: width, h: height };
  const w = Math.max(1, Math.floor(width / 2));
  const h = Math.max(1, Math.floor(height / 2));
  if (cropId === 'center50') {
    return { x: Math.floor((width - w) / 2), y: Math.floor((height - h) / 2), w, h };
  }
  if (cropId === 'tl50') {
    return { x: 0, y: 0, w, h };
  }
  if (cropId === 'br50') {
    return { x: width - w, y: height - h, w, h };
  }
  throw new RangeError(`computeCropRect: unsupported crop preset ${cropId}`);
}

/**
 * Formats a concise probe readout string from sdk.probe() output.
 * @param {{ format: number, width: number, height: number, channels: number, interlaced: boolean, progressive: boolean, orientation: number }} probe
 * @returns {{ pill: string, detail: string, formatName: string, hasAlpha: boolean, isAnimated: boolean }}
 */
export function formatProbeSummary(probe) {
  const formatName = PROBE_FORMAT_NAMES[probe.format] || `Fmt ${probe.format}`;
  const hasAlpha = probe.channels === 4 || probe.channels === 2;
  const isAnimated = probe.format === AMM_FMT_WEBP_ANIM || probe.format === AMM_FMT_GIF;
  const flags = [];
  if (hasAlpha) flags.push('Alpha');
  if (isAnimated) flags.push('Anim');
  if (probe.progressive) flags.push('Prog');
  if (probe.interlaced) flags.push('Interlaced');
  const flagStr = flags.length > 0 ? ` ${flags.join('/')}` : '';
  return {
    formatName,
    hasAlpha,
    isAnimated,
    pill: `Probe: ${formatName} ${probe.width}x${probe.height} ${probe.channels}ch${flagStr} EXIF-${probe.orientation}`,
    detail: `${formatName} ${probe.width}x${probe.height} (${probe.channels}ch${flagStr})`,
  };
}

/**
 * Sanitizes UTF-8 XMP text for safe textContent preview (strips control chars and bounds length).
 * @param {string | null | undefined} xmpText
 * @param {number} [maxChars=512]
 * @returns {string}
 */
export function sanitizeXmpPreview(xmpText, maxChars = 512) {
  if (typeof xmpText !== 'string' || xmpText.trim().length === 0) return 'None';
  const cleaned = xmpText.replace(/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/g, '').trim();
  if (cleaned.length === 0) return 'None';
  if (cleaned.length <= maxChars) return cleaned;
  return `${cleaned.slice(0, maxChars)}...`;
}

/**
 * Normalizes decoded GRAY8/RGB8/RGBA8 pixels into a contiguous RGBA8 Uint8Array.
 * @param {{ pixels: Uint8Array, width: number, height: number, pixelFormat: number }} decoded
 * @returns {Uint8Array}
 */
export function toRgba8(decoded) {
  if (!decoded || typeof decoded !== 'object') {
    throw new TypeError('toRgba8: decoded frame object is required');
  }
  const { pixels, width, height, pixelFormat } = decoded;
  const count = width * height;
  if (pixelFormat === AMM_PIX_RGBA8) {
    assertDimsAndBuf(pixels, width, height, 4, 'toRgba8');
    return pixels;
  }
  if (pixelFormat === AMM_PIX_RGB8) {
    assertDimsAndBuf(pixels, width, height, 3, 'toRgba8');
    const out = new Uint8Array(count * 4);
    for (let i = 0, j = 0; i < count; i++, j += 4) {
      const k = i * 3;
      out[j] = pixels[k];
      out[j + 1] = pixels[k + 1];
      out[j + 2] = pixels[k + 2];
      out[j + 3] = 255;
    }
    return out;
  }
  if (pixelFormat === AMM_PIX_GRAY8) {
    assertDimsAndBuf(pixels, width, height, 1, 'toRgba8');
    const out = new Uint8Array(count * 4);
    for (let i = 0, j = 0; i < count; i++, j += 4) {
      const g = pixels[i];
      out[j] = g;
      out[j + 1] = g;
      out[j + 2] = g;
      out[j + 3] = 255;
    }
    return out;
  }
  throw new RangeError(`toRgba8: unsupported pixelFormat ${pixelFormat}`);
}

/**
 * Converts RGBA8 to BT.601 NV21 (Y plane followed by interleaved VU chroma plane).
 * Supports both even and odd image dimensions matching amm_wasm_camera_grade layout.
 * @param {Uint8Array} rgba
 * @param {number} w
 * @param {number} h
 * @returns {{ nv21: Uint8Array, yStride: number, uvStride: number }}
 */
export function rgbaToNv21(rgba, w, h) {
  assertDimsAndBuf(rgba, w, h, 4, 'rgbaToNv21');
  const uvW = (w + 1) >> 1;
  const uvH = (h + 1) >> 1;
  const yStride = w;
  const uvStride = uvW * 2;
  const yBytes = h * yStride;
  const uvBytes = uvH * uvStride;
  const nv21 = new Uint8Array(yBytes + uvBytes);

  for (let y = 0; y < h; y++) {
    const rowOff = y * w;
    for (let x = 0; x < w; x++) {
      const p = (rowOff + x) * 4;
      const r = rgba[p];
      const g = rgba[p + 1];
      const b = rgba[p + 2];
      const yv = ((66 * r + 129 * g + 25 * b + 128) >> 8) + 16;
      nv21[rowOff + x] = yv < 0 ? 0 : yv > 255 ? 255 : yv;
    }
  }

  for (let cy = 0; cy < uvH; cy++) {
    const y0 = cy * 2;
    const y1 = Math.min(y0 + 1, h - 1);
    for (let cx = 0; cx < uvW; cx++) {
      const x0 = cx * 2;
      const x1 = Math.min(x0 + 1, w - 1);
      const p00 = (y0 * w + x0) * 4;
      const p01 = (y0 * w + x1) * 4;
      const p10 = (y1 * w + x0) * 4;
      const p11 = (y1 * w + x1) * 4;
      const r = (rgba[p00] + rgba[p01] + rgba[p10] + rgba[p11] + 2) >> 2;
      const g = (rgba[p00 + 1] + rgba[p01 + 1] + rgba[p10 + 1] + rgba[p11 + 1] + 2) >> 2;
      const b = (rgba[p00 + 2] + rgba[p01 + 2] + rgba[p10 + 2] + rgba[p11 + 2] + 2) >> 2;
      const u = ((-38 * r - 74 * g + 112 * b + 128) >> 8) + 128;
      const v = ((112 * r - 94 * g - 18 * b + 128) >> 8) + 128;
      const dst = yBytes + cy * uvStride + cx * 2;
      nv21[dst] = v < 0 ? 0 : v > 255 ? 255 : v;
      nv21[dst + 1] = u < 0 ? 0 : u > 255 ? 255 : u;
    }
  }

  return { nv21, yStride, uvStride };
}

/**
 * Generates a 192x128 scene stored sideways (90 deg CCW) so EXIF-6 (Rotate 90 CW)
 * restores an upright 128x192 portrait sunset + mountain + sky badge.
 */
function makePortraitSidewaysRgba() {
  const sw = 192;
  const sh = 128;
  const buf = new Uint8Array(sw * sh * 4);
  // Upright coordinates (ux in 0..127, uy in 0..191) map to stored (sx = uy, sy = 127 - ux)
  // so that Rotate 90 CW (EXIF-6) restores (ux, uy) upright.
  for (let uy = 0; uy < 192; uy++) {
    for (let ux = 0; ux < 128; ux++) {
      let r = 18;
      let g = 34;
      let b = 76;
      // Sunset sky gradient
      if (uy < 118) {
        const t = uy / 118;
        r = Math.round(24 + 218 * t * t);
        g = Math.round(48 + 110 * t);
        b = Math.round(112 + 40 * (1 - t));
      } else {
        // Foreground lake reflection
        const t = (uy - 118) / 74;
        r = Math.round(38 + 30 * (1 - t));
        g = Math.round(62 + 24 * (1 - t));
        b = Math.round(98 - 25 * t);
      }
      // Bright sun disc in upper-right
      const dx = ux - 86;
      const dy = uy - 54;
      if (dx * dx + dy * dy <= 18 * 18) {
        r = 255;
        g = 228;
        b = 124;
      }
      // Mountain silhouette
      const ridge = 118 - Math.max(0, 48 - Math.abs(ux - 44)) - Math.max(0, 34 - Math.abs(ux - 96));
      if (uy >= ridge && uy < 118) {
        r = 28;
        g = 42;
        b = 68;
      }
      // Crisp cyan UP chevron near top center so orientation is unmistakable
      const adx = Math.abs(ux - 64);
      if (uy >= 14 && uy <= 28 && adx <= (uy - 14) && adx >= (uy - 19)) {
        r = 56;
        g = 216;
        b = 252;
      }
      const sx = uy;
      const sy = 127 - ux;
      const idx = (sy * sw + sx) * 4;
      buf[idx] = r;
      buf[idx + 1] = g;
      buf[idx + 2] = b;
      buf[idx + 3] = 255;
    }
  }
  return { pixels: buf, width: sw, height: sh };
}

/**
 * Generates a 160x160 transparent RGBA sticker with smooth anti-aliased alpha ring.
 */
function makeAlphaStickerRgba() {
  const w = 160;
  const h = 160;
  const buf = new Uint8Array(w * h * 4);
  const cx = 80;
  const cy = 80;
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const dx = x - cx;
      const dy = y - cy;
      const dist = Math.hypot(dx, dy);
      const idx = (y * w + x) * 4;
      if (dist > 70) {
        buf[idx + 3] = 0;
        continue;
      }
      const edgeAlpha = dist > 66 ? Math.round(((70 - dist) / 4) * 255) : 255;
      if (dist > 56) {
        // Emerald outer ring
        buf[idx] = 52;
        buf[idx + 1] = 211;
        buf[idx + 2] = 153;
        buf[idx + 3] = edgeAlpha;
      } else {
        // Vibrant cyan-to-violet badge interior with geometric star diamond
        const t = (x + y) / (w + h);
        const diamond = Math.abs(dx) + Math.abs(dy) < 30;
        buf[idx] = diamond ? 250 : Math.round(30 + 140 * t);
        buf[idx + 1] = diamond ? 245 : Math.round(180 - 70 * t);
        buf[idx + 2] = diamond ? 170 : Math.round(248 - 30 * t);
        buf[idx + 3] = edgeAlpha;
      }
    }
  }
  return { pixels: buf, width: w, height: h };
}

/**
 * Generates a 192x144 colorful landscape gradient photo for WebP VP8 sample.
 */
function makeGradientPhotoRgba() {
  const w = 192;
  const h = 144;
  const buf = new Uint8Array(w * h * 4);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const tx = x / (w - 1);
      const ty = y / (h - 1);
      let r = Math.round(28 + 210 * tx * (1 - ty * 0.45));
      let g = Math.round(68 + 145 * (1 - Math.abs(tx - 0.5) * 1.4) * (1 - ty * 0.3));
      let b = Math.round(190 - 110 * tx + 55 * ty);
      // Geometric rolling hills + horizon band
      const hill = 94 + Math.round(14 * Math.sin(x * 0.055) + 8 * Math.cos(x * 0.11));
      if (y >= hill) {
        r = Math.round(18 + 38 * (1 - ty));
        g = Math.round(92 + 65 * (1 - ty));
        b = Math.round(78 + 40 * tx);
      }
      const idx = (y * w + x) * 4;
      buf[idx] = r;
      buf[idx + 1] = g;
      buf[idx + 2] = b;
      buf[idx + 3] = 255;
    }
  }
  return { pixels: buf, width: w, height: h };
}

/**
 * Strips alpha from RGBA8 into contiguous RGB8 (for JPEG and WebP VP8 encoders).
 * @param {Uint8Array} rgba
 * @param {number} w
 * @param {number} h
 * @returns {Uint8Array}
 */
export function rgbaToRgb8(rgba, w, h) {
  assertDimsAndBuf(rgba, w, h, 4, 'rgbaToRgb8');
  const count = w * h;
  const out = new Uint8Array(count * 3);
  for (let i = 0, j = 0; i < count; i++, j += 4) {
    const k = i * 3;
    out[k] = rgba[j];
    out[k + 1] = rgba[j + 1];
    out[k + 2] = rgba[j + 2];
  }
  return out;
}

/**
 * Encodes an RGBA8 frame to JPEG/WebP-VP8 (via RGB8) or PNG/WebP-VP8L (via RGBA8).
 * @param {AlienMediaWasm} media
 * @param {Uint8Array} rgba
 * @param {number} width
 * @param {number} height
 * @param {number} dstFormat
 * @param {number} quality
 * @returns {Uint8Array}
 */
export function encodeRgbaFrame(media, rgba, width, height, dstFormat, quality) {
  const limits = studioDecodeLimits(false);
  if (dstFormat === AMM_FMT_JPEG || dstFormat === AMM_FMT_WEBP_VP8) {
    const rgb = rgbaToRgb8(rgba, width, height);
    return media.encode(rgb, width, height, AMM_PIX_RGB8, dstFormat, quality, limits);
  }
  return media.encode(rgba, width, height, AMM_PIX_RGBA8, dstFormat, quality, limits);
}

/**
 * Generates all 3 built-in samples using the live Wasm32 encoder itself.
 * @param {AlienMediaWasm} media
 */
export function generateBuiltinSamples(media) {
  const p = makePortraitSidewaysRgba();
  const rawJpeg = encodeRgbaFrame(media, p.pixels, p.width, p.height, AMM_FMT_JPEG, 88);
  const exif6Jpeg = injectJpegXmp(
    injectJpegExif(rawJpeg, 6),
    '<x:xmpmeta xmlns:x="adobe:ns:meta/">Alien Mobile Media Studio v2 (EXIF-6 Portrait)</x:xmpmeta>',
  );

  const s = makeAlphaStickerRgba();
  const stickerPng = encodeRgbaFrame(media, s.pixels, s.width, s.height, AMM_FMT_PNG, 90);

  const g = makeGradientPhotoRgba();
  const gradWebp = encodeRgbaFrame(media, g.pixels, g.width, g.height, AMM_FMT_WEBP_VP8, 84);

  return {
    exif6: { name: 'portrait-exif6.jpg', format: 'JPEG (EXIF-6)', bytes: exif6Jpeg },
    sticker: { name: 'alpha-sticker.png', format: 'PNG (RGBA)', bytes: stickerPng },
    webp: { name: 'gradient-photo.webp', format: 'WebP (VP8)', bytes: gradWebp },
  };
}

/**
 * Applies a Wasm32 camera grade preset (0..5) to RGBA8 pixels, preserving source alpha.
 * @param {AlienMediaWasm} media
 * @param {Uint8Array} rgba
 * @param {number} width
 * @param {number} height
 * @param {number} presetId
 * @returns {Uint8Array}
 */
export function applyCameraPreset(media, rgba, width, height, presetId) {
  assertDimsAndBuf(rgba, width, height, 4, 'applyCameraPreset');
  if (!Number.isInteger(presetId) || presetId < 0 || presetId > 5) {
    throw new RangeError(`applyCameraPreset: presetId must be an integer in 0..5 (got ${presetId})`);
  }
  if (presetId === 0) return rgba;
  const { nv21, yStride, uvStride } = rgbaToNv21(rgba, width, height);
  const graded = media.cameraGrade(nv21, width, height, yStride, uvStride, width, height, presetId, 42);
  // Preserve original alpha channel so transparent PNG stickers stay crisp.
  for (let i = 3; i < graded.length; i += 4) {
    graded[i] = rgba[i];
  }
  return graded;
}

function fmtBytes(n) {
  if (n < 1024) return `${n} B`;
  if (n < 1024 * 1024) return `${(n / 1024).toFixed(1)} KiB`;
  return `${(n / (1024 * 1024)).toFixed(2)} MiB`;
}

export const STUDIO_MAX_UPLOAD_BYTES = 16 * 1024 * 1024;

export const STUDIO_WASM_OPTS = {
  expectedProfile: 1,
  inCap: 64 * 1024 * 1024,
  outCap: 64 * 1024 * 1024,
};

export function studioDecodeLimits(autoOrient) {
  return {
    maxWidth: 4096,
    maxHeight: 4096,
    maxPixels: 16_777_216,
    maxBytes: 64 * 1024 * 1024,
    maxInputBytes: 16 * 1024 * 1024,
    maxOutputBytes: 64 * 1024 * 1024,
    autoOrient: Boolean(autoOrient),
  };
}

/**
 * Formats EXIF orientation readouts, preserving probed EXIF orientation in stored-orientation
 * region-crop mode so the EXIF readout never contradicts the probe pill.
 * @param {{ orientation: number }} probe
 * @param {{ orientation: number, orientationApplied: boolean }} decoded
 * @param {boolean} isRegionCrop
 * @returns {{ displayOrientation: number, metaExif: string, exifDetail: string }}
 */
export function formatExifReadout(probe, decoded, isRegionCrop) {
  const useStoredProbe = Boolean(isRegionCrop) && Boolean(probe) && probe.orientation > 1;
  const displayOrientation = useStoredProbe ? probe.orientation : decoded.orientation;
  const oriLabel = EXIF_LABELS[displayOrientation] || String(displayOrientation);
  if (useStoredProbe) {
    return {
      displayOrientation,
      metaExif: `${oriLabel} (Stored orientation)`,
      exifDetail: `Detected orientation: ${oriLabel} | Applied: No (Stored orientation)`,
    };
  }
  const applied = Boolean(decoded.orientationApplied);
  return {
    displayOrientation,
    metaExif: `${oriLabel}${applied ? ' [Applied]' : ' [Raw]'}`,
    exifDetail: `Detected orientation: ${oriLabel} | Applied: ${applied ? 'Yes' : 'No'}`,
  };
}

/**
 * Runs the Studio probe -> extractMeta -> decode/thumbnail/region pipeline with graceful
 * fallbacks for formats whose metadata, thumbnail, or ROI paths are unsupported (e.g. GIF/BMP).
 * @param {object} media AlienMediaWasm instance
 * @param {Uint8Array} bytes
 * @param {{ autoOrient?: boolean, thumbScale?: number, crop?: string }} [opts]
 */
export function decodeStudioSource(media, bytes, opts = {}) {
  const autoOrient = Boolean(opts.autoOrient);
  const thumbScale = Number.isInteger(opts.thumbScale) ? opts.thumbScale : 1;
  const crop = typeof opts.crop === 'string' ? opts.crop : 'full';

  const probe = media.probe(bytes);
  const probeSummary = formatProbeSummary(probe);

  let meta = null;
  try {
    meta = media.extractMeta(bytes);
  } catch (_) {
    meta = null;
  }

  let decoded;
  let decodeMs;
  let modeLabel = 'Full';
  let statusPrefix = 'Decode';
  let thumbDetail = 'Scale: Full (1:1 native decode)';
  let cropDetail = 'Crop: Full Frame';
  let isRegionCrop = false;
  let thumbFallback = false;
  let cropFallback = false;

  if (thumbScale > 1) {
    const bounds = computeThumbnailBounds(probe, thumbScale, autoOrient);
    const t0 = performance.now();
    try {
      decoded = media.decodeThumbnail(bytes, bounds.maxW, bounds.maxH, { autoOrient });
      decodeMs = performance.now() - t0;
      modeLabel = `Thumb 1/${thumbScale}`;
      statusPrefix = `Thumb 1/${thumbScale} (${decoded.width}x${decoded.height})`;
      thumbDetail = `Scale 1/${thumbScale}: ${decoded.width}x${decoded.height} in ${decodeMs.toFixed(1)} ms`;
    } catch (thumbErr) {
      if (thumbErr && thumbErr.code === AMM_ERR_UNSUPPORTED_FORMAT) {
        const tFallback = performance.now();
        decoded = media.decode(bytes, studioDecodeLimits(autoOrient));
        decodeMs = performance.now() - tFallback;
        thumbFallback = true;
        modeLabel = 'Full (Thumb N/A)';
        statusPrefix = 'Decode (Thumb N/A)';
        thumbDetail = 'Thumbnail decode unsupported for this format; showing full frame';
      } else {
        throw thumbErr;
      }
    }
  } else if (crop !== 'full') {
    const rect = computeCropRect(probe.width, probe.height, crop);
    const t0 = performance.now();
    try {
      decoded = media.decodeRegion(bytes, rect.x, rect.y, rect.w, rect.h);
      decodeMs = performance.now() - t0;
      isRegionCrop = true;
      const cropName = CROP_PRESETS.find((c) => c.id === crop)?.name ?? crop;
      modeLabel = `${cropName} (Stored orientation)`;
      statusPrefix = `Crop (${rect.x},${rect.y} ${decoded.width}x${decoded.height})`;
      cropDetail = `ROI (${rect.x}, ${rect.y}) ${decoded.width}x${decoded.height} (Stored orientation) in ${decodeMs.toFixed(1)} ms`;
    } catch (cropErr) {
      if (cropErr && cropErr.code === AMM_ERR_UNSUPPORTED_FORMAT) {
        const tFallback = performance.now();
        decoded = media.decode(bytes, studioDecodeLimits(autoOrient));
        decodeMs = performance.now() - tFallback;
        cropFallback = true;
        modeLabel = 'Full (ROI N/A)';
        cropDetail = 'Region decode supports JPEG/PNG/WebP; showing full frame';
      } else {
        throw cropErr;
      }
    }
  } else {
    const t0 = performance.now();
    decoded = media.decode(bytes, studioDecodeLimits(autoOrient));
    decodeMs = performance.now() - t0;
  }

  const exifReadout = formatExifReadout(probe, decoded, isRegionCrop);
  return {
    probe,
    probeSummary,
    meta,
    decoded,
    decodeMs,
    modeLabel,
    statusPrefix,
    thumbDetail,
    cropDetail,
    isRegionCrop,
    thumbFallback,
    cropFallback,
    exifReadout,
  };
}

function fmtErr(err) {
  if (err && typeof err.message === 'string' && err.message.trim().length > 0) {
    return err.message;
  }
  if (err && typeof err.code === 'number') {
    return `AMM error ${err.code}`;
  }
  return String(err || 'Unknown Wasm32 media error');
}

function initStudioDom() {
  const statusEl = document.getElementById('wasm-status');
  const probeBadgeEl = document.getElementById('probe-badge');
  const latencyEl = document.getElementById('latency-badge');
  const canvas = document.getElementById('preview-canvas');
  const ctx = canvas.getContext('2d');
  const dropZone = document.getElementById('drop-zone');
  const fileInput = document.getElementById('file-input');
  const autoOrientEl = document.getElementById('auto-orient-toggle');
  const exifDetailEl = document.getElementById('exif-detail');
  const thumbDetailEl = document.getElementById('thumb-detail');
  const cropDetailEl = document.getElementById('crop-detail');
  const metaSourceEl = document.getElementById('meta-source');
  const metaProbeEl = document.getElementById('meta-probe');
  const metaDimsEl = document.getElementById('meta-dims');
  const metaExifEl = document.getElementById('meta-exif');
  const metaModeEl = document.getElementById('meta-mode');
  const metaGradeEl = document.getElementById('meta-grade');
  const metaSummaryBadgeEl = document.getElementById('meta-summary-badge');
  const metaExifBytesEl = document.getElementById('meta-exif-bytes');
  const metaIccBytesEl = document.getElementById('meta-icc-bytes');
  const metaXmpBytesEl = document.getElementById('meta-xmp-bytes');
  const metaXmpPreviewEl = document.getElementById('meta-xmp-preview');
  const formatEl = document.getElementById('encode-format');
  const qualityRowEl = document.getElementById('quality-row');
  const qualitySliderEl = document.getElementById('quality-slider');
  const qualityValueEl = document.getElementById('quality-value');
  const encodeBtn = document.getElementById('encode-btn');
  const downloadBtn = document.getElementById('download-btn');
  const encBytesEl = document.getElementById('enc-bytes');
  const encRatioEl = document.getElementById('enc-ratio');
  const encTimeEl = document.getElementById('enc-time');
  const errorBannerEl = document.getElementById('error-banner');
  const sampleBtns = Array.from(document.querySelectorAll('.sample-btn'));
  const presetBtns = Array.from(document.querySelectorAll('.preset-btn'));
  const thumbBtns = Array.from(document.querySelectorAll('.thumb-btn'));
  const cropBtns = Array.from(document.querySelectorAll('.crop-btn'));

  let AlienMediaWasmCtor = null;
  let wasmModule = null;
  let wasmByteLength = 0;
  let media = null;
  let samples = null;
  let currentSource = null;
  let currentDecoded = null;
  let currentGradedRgba = null;
  let currentPreset = 0;
  let currentThumbScale = 1;
  let currentCrop = 'full';
  let lastEncoded = null;
  let lastDownloadUrl = null;
  let loadSeq = 0;

  function ensureMedia() {
    if (media && !media.disposed && !media.trapped) return media;
    if (!wasmModule || !AlienMediaWasmCtor) return null;
    if (media) {
      try { media.dispose(); } catch (_) { /* ignore */ }
    }
    media = new AlienMediaWasmCtor(wasmModule, STUDIO_WASM_OPTS);
    statusEl.textContent = `Wasm32 Ready (${fmtBytes(wasmByteLength)}, 0 imports)`;
    statusEl.className = 'pill pill-ready';
    return media;
  }

  function clearEncodeStats() {
    encBytesEl.textContent = '--';
    encRatioEl.textContent = '--';
    encTimeEl.textContent = '--';
  }

  function resetPreviewState() {
    currentDecoded = null;
    currentGradedRgba = null;
    lastEncoded = null;
    downloadBtn.disabled = true;
    revokeDownloadUrl();
    canvas.width = 1;
    canvas.height = 1;
    ctx.clearRect(0, 0, 1, 1);
    metaSourceEl.textContent = '--';
    metaProbeEl.textContent = '--';
    metaDimsEl.textContent = '--';
    metaExifEl.textContent = '--';
    metaModeEl.textContent = '--';
    metaGradeEl.textContent = '--';
    exifDetailEl.textContent = 'Detected orientation: --';
    thumbDetailEl.textContent = 'Scale: Full (1:1 native decode)';
    cropDetailEl.textContent = 'Crop: Full Frame';
    probeBadgeEl.textContent = 'Probe: --';
    latencyEl.textContent = 'Decode: -- ms';
    metaSummaryBadgeEl.textContent = 'None';
    metaExifBytesEl.textContent = 'None';
    metaIccBytesEl.textContent = 'None';
    metaXmpBytesEl.textContent = 'None';
    metaXmpPreviewEl.textContent = 'None';
    clearEncodeStats();
  }

  function showError(msg) {
    errorBannerEl.textContent = msg;
    errorBannerEl.hidden = false;
  }

  function clearError() {
    errorBannerEl.hidden = true;
    errorBannerEl.textContent = '';
  }

  function revokeDownloadUrl() {
    if (lastDownloadUrl) {
      URL.revokeObjectURL(lastDownloadUrl);
      lastDownloadUrl = null;
    }
  }

  function recoverIfTrapped() {
    if (media && (media.trapped || media.disposed)) {
      try {
        ensureMedia();
      } catch (_) {
        statusEl.textContent = 'Wasm32 Trapped';
        statusEl.className = 'pill pill-error';
      }
    }
  }

  function syncModeButtons() {
    thumbBtns.forEach((b) => b.classList.toggle('active', Number(b.dataset.scale) === currentThumbScale));
    cropBtns.forEach((b) => b.classList.toggle('active', b.dataset.crop === currentCrop));
  }

  function updateMetadataInspector(meta) {
    if (!meta || meta.totalBytes === 0) {
      metaSummaryBadgeEl.textContent = 'None';
      metaExifBytesEl.textContent = 'None';
      metaIccBytesEl.textContent = 'None';
      metaXmpBytesEl.textContent = 'None';
      metaXmpPreviewEl.textContent = 'None';
      return;
    }
    metaSummaryBadgeEl.textContent = fmtBytes(meta.totalBytes);
    metaExifBytesEl.textContent = meta.hasExif ? fmtBytes(meta.exif.byteLength) : 'None';
    metaIccBytesEl.textContent = meta.hasIcc ? fmtBytes(meta.icc.byteLength) : 'None';
    metaXmpBytesEl.textContent = meta.hasXmp ? fmtBytes(meta.xmp.byteLength) : 'None';
    metaXmpPreviewEl.textContent = sanitizeXmpPreview(meta.xmpText);
  }

  function renderActiveFrame() {
    if (!currentSource) return;
    clearError();
    try {
      const m = ensureMedia();
      if (!m) return;
      const autoOrient = Boolean(autoOrientEl.checked);
      const res = decodeStudioSource(m, currentSource.bytes, {
        autoOrient,
        thumbScale: currentThumbScale,
        crop: currentCrop,
      });

      probeBadgeEl.textContent = res.probeSummary.pill;
      metaProbeEl.textContent = res.probeSummary.detail;
      updateMetadataInspector(res.meta);
      thumbDetailEl.textContent = res.thumbDetail;
      cropDetailEl.textContent = res.cropDetail;

      const { decoded, decodeMs, modeLabel, statusPrefix, exifReadout } = res;
      const rgba = toRgba8(decoded);

      const t1 = performance.now();
      const graded = applyCameraPreset(m, rgba, decoded.width, decoded.height, currentPreset);
      const gradeMs = performance.now() - t1;

      currentDecoded = decoded;
      currentGradedRgba = graded;

      canvas.width = decoded.width;
      canvas.height = decoded.height;
      const imgData = new ImageData(new Uint8ClampedArray(graded), decoded.width, decoded.height);
      ctx.putImageData(imgData, 0, 0);

      const presetName = PRESETS[currentPreset]?.name ?? 'Original';
      metaSourceEl.textContent = `${currentSource.name} (${fmtBytes(currentSource.bytes.byteLength)})`;
      metaDimsEl.textContent = `${decoded.width} x ${decoded.height}`;
      metaExifEl.textContent = exifReadout.metaExif;
      metaModeEl.textContent = modeLabel;
      metaGradeEl.textContent = `${presetName} (${gradeMs.toFixed(1)} ms)`;
      exifDetailEl.textContent = exifReadout.exifDetail;
      latencyEl.textContent = `${statusPrefix}: ${decodeMs.toFixed(1)} ms | Grade: ${gradeMs.toFixed(1)} ms`;

      runEncode();
    } catch (err) {
      resetPreviewState();
      recoverIfTrapped();
      showError(fmtErr(err));
    }
  }

  function runEncode() {
    if (!currentDecoded || !currentGradedRgba) return;
    clearError();
    try {
      const m = ensureMedia();
      if (!m) return;
      const dstFmt = Number(formatEl.value);
      const meta = FORMAT_META[dstFmt];
      if (!meta) throw new Error(`Unsupported output format: ${formatEl.value}`);
      const quality = Number(qualitySliderEl.value);
      qualityRowEl.style.opacity = meta.lossy ? '1' : '0.5';
      qualitySliderEl.disabled = !meta.lossy;

      const t0 = performance.now();
      const encoded = encodeRgbaFrame(
        m,
        currentGradedRgba,
        currentDecoded.width,
        currentDecoded.height,
        dstFmt,
        quality,
      );
      const encMs = performance.now() - t0;
      const rawBytes = currentDecoded.width * currentDecoded.height * 4;
      const ratio = (rawBytes / Math.max(1, encoded.byteLength)).toFixed(1);

      lastEncoded = { bytes: encoded, meta };
      encBytesEl.textContent = fmtBytes(encoded.byteLength);
      encRatioEl.textContent = `${ratio}x smaller`;
      encTimeEl.textContent = `${encMs.toFixed(1)} ms`;
      downloadBtn.disabled = false;
    } catch (err) {
      lastEncoded = null;
      downloadBtn.disabled = true;
      clearEncodeStats();
      recoverIfTrapped();
      showError(fmtErr(err));
    }
  }

  function selectSample(key) {
    if (!samples || !samples[key]) return;
    loadSeq += 1;
    sampleBtns.forEach((b) => b.classList.toggle('active', b.dataset.sample === key));
    currentSource = samples[key];
    renderActiveFrame();
  }

  function loadUserFile(file) {
    if (!file) return;
    const seq = ++loadSeq;
    sampleBtns.forEach((b) => b.classList.remove('active'));
    if (file.size === 0) {
      currentSource = null;
      resetPreviewState();
      showError('Selected file is empty (0 B).');
      return;
    }
    if (file.size > STUDIO_MAX_UPLOAD_BYTES) {
      currentSource = null;
      resetPreviewState();
      showError(`Selected file (${fmtBytes(file.size)}) exceeds the ${fmtBytes(STUDIO_MAX_UPLOAD_BYTES)} Studio input limit.`);
      return;
    }
    file.arrayBuffer().then((buf) => {
      if (seq !== loadSeq) return;
      currentSource = {
        name: file.name || 'uploaded-image',
        format: file.type || 'Custom',
        bytes: new Uint8Array(buf),
      };
      renderActiveFrame();
    }).catch((err) => {
      if (seq !== loadSeq) return;
      resetPreviewState();
      showError(`Failed to read file: ${err?.message ?? String(err)}`);
    });
  }

  sampleBtns.forEach((btn) => {
    btn.addEventListener('click', () => selectSample(btn.dataset.sample));
  });

  presetBtns.forEach((btn) => {
    btn.addEventListener('click', () => {
      currentPreset = Number(btn.dataset.preset);
      presetBtns.forEach((b) => b.classList.toggle('active', b === btn));
      renderActiveFrame();
    });
  });

  thumbBtns.forEach((btn) => {
    btn.addEventListener('click', () => {
      currentThumbScale = Number(btn.dataset.scale);
      if (currentThumbScale > 1) currentCrop = 'full';
      syncModeButtons();
      renderActiveFrame();
    });
  });

  cropBtns.forEach((btn) => {
    btn.addEventListener('click', () => {
      currentCrop = btn.dataset.crop || 'full';
      if (currentCrop !== 'full') currentThumbScale = 1;
      syncModeButtons();
      renderActiveFrame();
    });
  });

  autoOrientEl.addEventListener('change', () => renderActiveFrame());
  formatEl.addEventListener('change', () => runEncode());
  qualitySliderEl.addEventListener('input', () => {
    qualityValueEl.textContent = qualitySliderEl.value;
  });
  qualitySliderEl.addEventListener('change', () => runEncode());
  encodeBtn.addEventListener('click', () => runEncode());

  downloadBtn.addEventListener('click', () => {
    if (!lastEncoded) return;
    revokeDownloadUrl();
    const blob = new Blob([lastEncoded.bytes], { type: lastEncoded.meta.mime });
    lastDownloadUrl = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = lastDownloadUrl;
    a.download = `alien-studio-output.${lastEncoded.meta.ext}`;
    document.body.appendChild(a);
    a.click();
    a.remove();
  });

  fileInput.addEventListener('change', (ev) => {
    const file = ev.target.files?.[0];
    if (file) loadUserFile(file);
    fileInput.value = '';
  });

  ['dragenter', 'dragover'].forEach((evt) => {
    dropZone.addEventListener(evt, (ev) => {
      ev.preventDefault();
      dropZone.classList.add('drag-active');
    });
  });

  ['dragleave', 'drop'].forEach((evt) => {
    dropZone.addEventListener(evt, (ev) => {
      ev.preventDefault();
      dropZone.classList.remove('drag-active');
    });
  });

  dropZone.addEventListener('drop', (ev) => {
    const file = ev.dataTransfer?.files?.[0];
    if (file) loadUserFile(file);
  });

  window.addEventListener('pageshow', (ev) => {
    if (ev.persisted && wasmModule) {
      try {
        ensureMedia();
      } catch (err) {
        statusEl.textContent = 'Wasm32 Trapped';
        statusEl.className = 'pill pill-error';
        showError(fmtErr(err));
      }
    }
  });

  window.addEventListener('pagehide', () => {
    revokeDownloadUrl();
    if (media) {
      try { media.dispose(); } catch (_) { /* ignore */ }
      media = null;
    }
  });

  (async () => {
    try {
      const sdkMod = await import('./dist/index.mjs');
      AlienMediaWasmCtor = sdkMod.AlienMediaWasm;
      const resp = await fetch('./dist/alien_media_full.wasm');
      if (!resp.ok) {
        throw new Error(`HTTP ${resp.status} loading ./dist/alien_media_full.wasm (run build_studio.aln first)`);
      }
      const wasmBytes = new Uint8Array(await resp.arrayBuffer());
      wasmByteLength = wasmBytes.byteLength;
      wasmModule = new WebAssembly.Module(wasmBytes);
      const m = ensureMedia();

      samples = generateBuiltinSamples(m);
      selectSample('exif6');
    } catch (err) {
      statusEl.textContent = 'Wasm32 Load Failed';
      statusEl.className = 'pill pill-error';
      showError(fmtErr(err));
    }
  })();
}

if (typeof document !== 'undefined') {
  initStudioDom();
}
