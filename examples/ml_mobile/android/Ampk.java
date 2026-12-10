package com.alienlang.ampk;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;

/**
 * Zero-copy Android JNI wrapper for libampk.so (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 7.2).
 * All bulk transfers use caller-owned direct ByteBuffers in native byte order; paths cross JNI as
 * standard UTF-8 direct ByteBuffers (supporting supplementary Unicode characters cleanly); no raw
 * executor pointers are ever exposed to Java.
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
        if (path == null || path.isEmpty()) {
            throw new IllegalArgumentException("Model path must be non-empty");
        }
        byte[] utf8 = path.getBytes(StandardCharsets.UTF_8);
        for (byte b : utf8) {
            if (b == 0) {
                throw new IllegalArgumentException("Model path must not contain NUL bytes");
            }
        }
        ByteBuffer pathBuf = ByteBuffer.allocateDirect(utf8.length);
        pathBuf.put(utf8);
        long h = nativeOpenPath(pathBuf, utf8.length, threads, weightsMode, memoryCeiling,
                                disablePinning, disableAvailCheck);
        if (h <= 0L) {
            throw new IllegalStateException("ampk openPath failed: " + nativeLastError());
        }
        return new Ampk(h);
    }

    private static void requireDirect(ByteBuffer buf, boolean needWritable, boolean needNativeOrder) {
        if (buf == null || !buf.isDirect()) {
            throw new IllegalArgumentException("ByteBuffer must be non-null and direct");
        }
        if (needWritable && buf.isReadOnly()) {
            throw new IllegalArgumentException("Destination ByteBuffer must be writable");
        }
        if (needNativeOrder && buf.order() != ByteOrder.nativeOrder()) {
            throw new IllegalArgumentException("Multi-byte ByteBuffer must use ByteOrder.nativeOrder()");
        }
    }

    @Override
    public synchronized void close() {
        if (handle > 0L) {
            int rc = nativeClose(handle);
            if (rc != 0) {
                throw new IllegalStateException("ampk close failed (rc=" + rc + "): " + nativeLastError());
            }
            handle = 0L;
        }
    }

    public synchronized int tokenize(ByteBuffer utf8Direct, int len, int flags, ByteBuffer outI32Direct) {
        if (len > 0) {
            requireDirect(utf8Direct, false, false);
        }
        requireDirect(outI32Direct, true, true);
        return nativeTokenize(handle, utf8Direct, len, flags, outI32Direct);
    }

    public synchronized int prefill(ByteBuffer tokensI32Direct, int count) {
        requireDirect(tokensI32Direct, false, true);
        return nativePrefill(handle, tokensI32Direct, count);
    }

    public synchronized int sample(double temp, int topK, double topP, double minP, double repPen, long seed) {
        return nativeSample(handle, temp, topK, topP, minP, repPen, seed);
    }

    public synchronized int append(int token) {
        return nativeAppend(handle, token);
    }

    public synchronized int decode(double temp, int topK, double topP, double minP, double repPen, long seed) {
        return nativeDecode(handle, temp, topK, topP, minP, repPen, seed);
    }

    public synchronized int reset(int keepPos) {
        return nativeReset(handle, keepPos);
    }

    /** Copies current logits into caller-owned direct ByteBuffer (native byte order); returns vocab or -err. */
    public synchronized int copyLogits(ByteBuffer dstF32Direct) {
        requireDirect(dstF32Direct, true, true);
        return nativeCopyLogits(handle, dstF32Direct);
    }

    public synchronized int tokenBytes(int token, ByteBuffer dstDirect) {
        requireDirect(dstDirect, true, false);
        return nativeTokenBytes(handle, token, dstDirect);
    }

    /** Embeds RGB8 direct ByteBuffer into caller-owned direct float32 ByteBuffer; returns dim or -err. */
    public synchronized int imageEmbed(ByteBuffer rgbDirect, int width, int height, int stride,
                                       ByteBuffer dstF32Direct) {
        requireDirect(rgbDirect, false, false);
        requireDirect(dstF32Direct, true, true);
        return nativeImageEmbed(handle, rgbDirect, width, height, stride, dstF32Direct);
    }

    /**
     * Encodes {@code nSamples} 16 kHz float32 samples from a direct ByteBuffer in native byte order (Whisper);
     * returns 0 or an AMPK error code.
     */
    public synchronized int audioEncode(ByteBuffer pcmF32Direct, int nSamples) {
        requireDirect(pcmF32Direct, false, true);
        return nativeAudioEncode(handle, pcmF32Direct, nSamples);
    }

    /**
     * Runs one 512-sample Silero VAD step from a direct native-order float32 ByteBuffer and writes the speech
     * probability into {@code outProbF32Direct} (only on success); returns 0 or an AMPK error code.
     */
    public synchronized int vadStep(ByteBuffer pcm512F32Direct, ByteBuffer outProbF32Direct) {
        requireDirect(pcm512F32Direct, false, true);
        requireDirect(outProbF32Direct, true, true);
        return nativeVadStep(handle, pcm512F32Direct, outProbF32Direct);
    }

    /** Resets the Silero VAD recurrent state; returns 0 or an AMPK error code. */
    public synchronized int vadReset() {
        return nativeVadReset(handle);
    }

    public static String lastError() {
        return nativeLastError();
    }

    private static native long nativeOpenPath(ByteBuffer pathUtf8Direct, int pathLen, int threads,
                                              int weightsMode, long memoryCeiling,
                                              int disablePinning, int disableAvailCheck);
    private static native int nativeClose(long handle);
    private static native int nativeTokenize(long handle, ByteBuffer utf8Direct, int len, int flags,
                                             ByteBuffer outI32Direct);
    private static native int nativePrefill(long handle, ByteBuffer tokensI32Direct, int count);
    private static native int nativeSample(long handle, double temp, int topK, double topP,
                                           double minP, double repPen, long seed);
    private static native int nativeAppend(long handle, int token);
    private static native int nativeDecode(long handle, double temp, int topK, double topP,
                                           double minP, double repPen, long seed);
    private static native int nativeReset(long handle, int keepPos);
    private static native int nativeCopyLogits(long handle, ByteBuffer dstF32Direct);
    private static native int nativeTokenBytes(long handle, int token, ByteBuffer dstDirect);
    private static native int nativeImageEmbed(long handle, ByteBuffer rgbDirect, int width, int height,
                                               int stride, ByteBuffer dstF32Direct);
    private static native int nativeAudioEncode(long handle, ByteBuffer pcmF32Direct, int nSamples);
    private static native int nativeVadStep(long handle, ByteBuffer pcm512F32Direct, ByteBuffer outProbF32Direct);
    private static native int nativeVadReset(long handle);
    private static native String nativeLastError();
}
