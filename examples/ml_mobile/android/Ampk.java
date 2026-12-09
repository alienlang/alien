package com.alienlang.ampk;

import java.nio.ByteBuffer;

/**
 * Zero-copy Android JNI wrapper for libampk.so (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 7.2).
 * All bulk inputs/outputs cross JNI via direct ByteBuffers so no Java array is copied per step.
 */
public final class Ampk implements AutoCloseable {
    public static final int WEIGHTS_COPY = 0;
    public static final int WEIGHTS_MAP = 1;
    public static final int TOK_PARSE_SPECIAL = 1;

    static {
        System.loadLibrary("ampk");
    }

    private long handle;

    private Ampk(long handle) {
        this.handle = handle;
    }

    public static Ampk openPath(String path, int threads, int weightsMode, long memoryCeiling,
                                int disablePinning, int disableAvailCheck) {
        long h = nativeOpenPath(path, threads, weightsMode, memoryCeiling, disablePinning, disableAvailCheck);
        if (h <= 0L) {
            throw new IllegalStateException("ampk openPath failed: " + nativeLastError());
        }
        return new Ampk(h);
    }

    @Override
    public void close() {
        if (handle > 0L) {
            nativeClose(handle);
            handle = 0L;
        }
    }

    public int tokenize(ByteBuffer utf8Direct, int len, int flags, ByteBuffer outI32Direct) {
        return nativeTokenize(handle, utf8Direct, len, flags, outI32Direct);
    }

    public int prefill(ByteBuffer tokensI32Direct, int count) {
        return nativePrefill(handle, tokensI32Direct, count);
    }

    public int sample(float temp, int topK, float topP, float minP, float repPen, long seed) {
        return nativeSample(handle, temp, topK, topP, minP, repPen, seed);
    }

    public int append(int token) {
        return nativeAppend(handle, token);
    }

    public int decode(float temp, int topK, float topP, float minP, float repPen, long seed) {
        return nativeDecode(handle, temp, topK, topP, minP, repPen, seed);
    }

    public int reset(int keepPos) {
        return nativeReset(handle, keepPos);
    }

    public ByteBuffer logitsView() {
        return nativeLogitsView(handle);
    }

    public int tokenBytes(int token, ByteBuffer dstDirect) {
        return nativeTokenBytes(handle, token, dstDirect);
    }

    public ByteBuffer imageEmbed(ByteBuffer rgbDirect, int width, int height, int stride) {
        return nativeImageEmbed(handle, rgbDirect, width, height, stride);
    }

    public static String lastError() {
        return nativeLastError();
    }

    private static native long nativeOpenPath(String path, int threads, int weightsMode,
                                              long memoryCeiling, int disablePinning, int disableAvailCheck);
    private static native int nativeClose(long handle);
    private static native int nativeTokenize(long handle, ByteBuffer utf8Direct, int len, int flags,
                                             ByteBuffer outI32Direct);
    private static native int nativePrefill(long handle, ByteBuffer tokensI32Direct, int count);
    private static native int nativeSample(long handle, float temp, int topK, float topP,
                                           float minP, float repPen, long seed);
    private static native int nativeAppend(long handle, int token);
    private static native int nativeDecode(long handle, float temp, int topK, float topP,
                                           float minP, float repPen, long seed);
    private static native int nativeReset(long handle, int keepPos);
    private static native ByteBuffer nativeLogitsView(long handle);
    private static native int nativeTokenBytes(long handle, int token, ByteBuffer dstDirect);
    private static native ByteBuffer nativeImageEmbed(long handle, ByteBuffer rgbDirect,
                                                      int width, int height, int stride);
    private static native String nativeLastError();
}
