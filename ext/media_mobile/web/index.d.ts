export declare const AMM_OK: 0;
export declare const AMM_ERR_INVALID_ARG: 1;
export declare const AMM_ERR_UNSUPPORTED_FORMAT: 2;
export declare const AMM_ERR_LIMIT_EXCEEDED: 3;
export declare const AMM_ERR_CORRUPT_INPUT: 4;
export declare const AMM_ERR_OOM: 5;
export declare const AMM_ERR_ENCODE_FAILED: 6;
export declare const AMM_ERR_PROFILE_DISABLED: 7;
export declare const AMM_ERR_TRAPPED: 8;
export declare const AMM_ERR_SHUTDOWN: 9;

export declare const AMM_PIX_GRAY8: 1;
export declare const AMM_PIX_RGB8: 2;
export declare const AMM_PIX_RGBA8: 3;

export declare const AMM_FMT_PNG: 1;
export declare const AMM_FMT_WEBP_LL: 2;
export declare const AMM_FMT_WEBP_VP8: 3;
export declare const AMM_FMT_JPEG: 4;
export declare const AMM_FMT_GIF: 5;
export declare const AMM_FMT_BMP: 6;
export declare const AMM_FMT_WEBP_ANIM: 7;

export declare const WASM_EXCHANGE_IN_BYTES: number;
export declare const WASM_EXCHANGE_OUT_BYTES: number;
export declare const WASM_EXCHANGE_MAX_BYTES: number;
export declare const RUNTIME_EXPORTS: readonly string[];
export declare const DECODE_EXPORTS: readonly string[];
export declare const FULL_W12_EXPORTS: readonly string[];
export declare const FULL_EXPORTS: readonly string[];

export interface WasmLimits {
  maxWidth: number;
  maxHeight: number;
  maxPixels: number | bigint;
  maxBytes: number | bigint;
  maxFrames: number;
  maxInputBytes: number;
  maxOutputBytes: number;
  autoOrient: boolean;
}

export interface DecodedImage {
  pixels: Uint8Array;
  width: number;
  height: number;
  channels: number;
  pixelFormat: number;
  orientation: number;
  orientationApplied: boolean;
}

export interface MediaProbe {
  format: number;
  width: number;
  height: number;
  channels: number;
  bitDepth: number;
  interlaced: boolean;
  progressive: boolean;
  orientation: number;
}

export interface MediaMeta {
  icc: Uint8Array | null;
  exif: Uint8Array | null;
  xmp: Uint8Array | null;
  readonly hasIcc: boolean;
  readonly hasExif: boolean;
  readonly hasXmp: boolean;
  readonly totalBytes: number;
  readonly xmpText: string | null;
}

export interface WasmOptions {
  expectedProfile?: 0 | 1;
  inCap?: number;
  outCap?: number;
}

export declare class AlienMediaError extends Error {
  readonly code: number;
  constructor(code: number, message: string);
}

export declare function defaultWasmLimits(): WasmLimits;
export declare function encodeWireLimits(limits?: Partial<WasmLimits>): Uint8Array;

export declare class AlienMediaWasm {
  constructor(wasmSource: WebAssembly.Module | Uint8Array | ArrayBuffer, options?: WasmOptions);
  readonly profileLevel: number;
  readonly trapped: boolean;
  readonly disposed: boolean;
  readonly memoryByteLength: number;
  exifOrientation(data: Uint8Array): number;
  decode(data: Uint8Array, limits?: Partial<WasmLimits>): DecodedImage;
  encode(
    pixels: Uint8Array,
    width: number,
    height: number,
    pixelFormat: number,
    dstFormat: number,
    quality?: number,
    limits?: Partial<WasmLimits>,
  ): Uint8Array;
  cameraGrade(
    nv21: Uint8Array,
    srcW: number,
    srcH: number,
    yStride: number,
    uvStride: number,
    dstW: number,
    dstH: number,
    presetId: number,
    frameSeed: number,
  ): Uint8Array;
  probe(data: Uint8Array): MediaProbe;
  decodeRegion(data: Uint8Array, rx: number, ry: number, rw: number, rh: number): DecodedImage;
  decodeThumbnail(
    data: Uint8Array,
    maxW: number,
    maxH: number,
    options?: { autoOrient?: boolean; preferEmbeddedPreview?: boolean },
  ): DecodedImage & { source: 'main-image' | 'embedded-preview' };
  extractMeta(data: Uint8Array): MediaMeta;
  dispose(): void;
}
