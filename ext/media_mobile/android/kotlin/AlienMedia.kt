package dev.alien.media

/**
 * Android 15 Kotlin wrapper over libalien_media_jni.so (zero-pin JNI bridge).
 */
object AlienMedia {
    init {
        System.loadLibrary("alien_media_jni")
    }

    const val PIX_GRAY8: Int = 1
    const val PIX_RGB8: Int = 2
    const val PIX_RGBA8: Int = 3

    const val FMT_PNG: Int = 1
    const val FMT_WEBP_LL: Int = 2
    const val FMT_WEBP_VP8: Int = 3
    const val FMT_JPEG: Int = 4

    data class DecodedImage(
        val pixels: ByteArray,
        val width: Int,
        val height: Int,
        val channels: Int,
        val pixelFormat: Int,
        val orientation: Int,
        val orientationApplied: Boolean,
    )

    fun abiVersion(): Int = nativeAbiVersion()

    fun exifOrientation(data: ByteArray): Int = nativeExifOrientation(data)

    fun decode(data: ByteArray, autoOrient: Boolean = true): DecodedImage {
        val meta = IntArray(6)
        val pixels = nativeDecode(data, autoOrient, meta)
        return DecodedImage(
            pixels = pixels,
            width = meta[0],
            height = meta[1],
            channels = meta[2],
            pixelFormat = meta[3],
            orientation = meta[4],
            orientationApplied = meta[5] != 0,
        )
    }

    fun encode(
        pixels: ByteArray,
        width: Int,
        height: Int,
        pixelFormat: Int,
        format: Int,
        quality: Int = 75,
    ): ByteArray = nativeEncode(pixels, width, height, pixelFormat, format, quality)

    fun shutdown(): Int = nativeShutdown()

    @JvmStatic private external fun nativeAbiVersion(): Int
    @JvmStatic private external fun nativeExifOrientation(data: ByteArray): Int
    @JvmStatic private external fun nativeDecode(
        data: ByteArray,
        autoOrient: Boolean,
        outMeta6: IntArray,
    ): ByteArray
    @JvmStatic private external fun nativeEncode(
        pixels: ByteArray,
        w: Int,
        h: Int,
        pixFmt: Int,
        dstFmt: Int,
        quality: Int,
    ): ByteArray
    @JvmStatic private external fun nativeShutdown(): Int
}
