package dev.alien.media

/** Android 15 Kotlin wrapper over libalien_media_jni.so (zero-pin JNI bridge). */
object AlienMedia {
    init { System.loadLibrary("alien_media_jni") }

    const val PIX_GRAY8: Int = 1
    const val PIX_RGB8: Int = 2
    const val PIX_RGBA8: Int = 3

    const val FMT_PNG: Int = 1
    const val FMT_WEBP_LL: Int = 2
    const val FMT_WEBP_VP8: Int = 3
    const val FMT_JPEG: Int = 4
    const val FMT_GIF: Int = 5
    const val FMT_BMP: Int = 6
    const val FMT_WEBP_ANIM: Int = 7

    data class DecodedImage(
        val pixels: ByteArray, val width: Int, val height: Int, val channels: Int,
        val pixelFormat: Int, val orientation: Int, val orientationApplied: Boolean,
    )

    enum class ThumbnailSource { MAIN_IMAGE, EMBEDDED_PREVIEW }
    data class Thumbnail(val image: DecodedImage, val source: ThumbnailSource)

    data class ProbeInfo(
        val format: Int, val width: Int, val height: Int, val channels: Int,
        val bitDepth: Int, val interlaced: Boolean, val progressive: Boolean, val orientation: Int,
    )

    data class MediaMeta(val icc: ByteArray?, val exif: ByteArray?, val xmp: ByteArray?) {
        val hasIcc: Boolean get() = icc != null && icc.isNotEmpty()
        val hasExif: Boolean get() = exif != null && exif.isNotEmpty()
        val hasXmp: Boolean get() = xmp != null && xmp.isNotEmpty()
        val totalBytes: Int get() = (icc?.size ?: 0) + (exif?.size ?: 0) + (xmp?.size ?: 0)

        fun xmpUtf8OrNull(): String? = try {
            xmp?.takeUnless { it.isEmpty() }?.decodeToString(throwOnInvalidSequence = true)
        } catch (_: java.nio.charset.CharacterCodingException) { null }
    }

    private fun toImage(pixels: ByteArray, m: IntArray) =
        DecodedImage(pixels, m[0], m[1], m[2], m[3], m[4], m[5] != 0)

    /** A native call gives null or 0 and no exception when the runtime could not run it (out of memory or stack). */
    private fun <T : Any> attached(result: T?): T =
        checkNotNull(result) { "amm_error=8: amm: the runtime could not run this call (out of memory or stack)" }

    /** Runs a native image call that fills the six metadata ints of a DecodedImage. */
    private fun image(call: (IntArray) -> ByteArray?): DecodedImage {
        val m = IntArray(6)
        return toImage(attached(call(m)), m)
    }

    fun abiVersion(): Int = attached(nativeAbiVersion().takeIf { it != 0 })
    fun exifOrientation(data: ByteArray): Int = attached(nativeExifOrientation(data).takeIf { it != 0 })

    /**
     * Stops the decoder for the rest of the process and returns 0. Loading the library again with dlclose
     * and dlopen does not restart it. When the runtime could not run this call (out of memory or stack), it stops
     * nothing and returns 8 here, not an exception.
     */
    fun shutdown(): Int = nativeShutdown()

    fun decode(data: ByteArray, autoOrient: Boolean = true): DecodedImage =
        image { nativeDecode(data, autoOrient, it) }

    fun encode(pixels: ByteArray, width: Int, height: Int, pixelFormat: Int, format: Int, quality: Int = 75): ByteArray =
        attached(nativeEncode(pixels, width, height, pixelFormat, format, quality))

    fun probe(data: ByteArray): ProbeInfo {
        val info = IntArray(8)
        nativeProbe(data, info)
        attached(info[0].takeIf { it != 0 })
        return ProbeInfo(info[0], info[1], info[2], info[3], info[4],
                         info[5] != 0, info[6] != 0, info[7])
    }

    fun decodeRegion(data: ByteArray, x: Int, y: Int, width: Int, height: Int): DecodedImage =
        image { nativeDecodeRegion(data, x, y, width, height, it) }

    fun extractMeta(data: ByteArray): MediaMeta {
        val slots = attached(nativeExtractMeta(data))
        return MediaMeta(icc = slots[0], exif = slots[1], xmp = slots[2])
    }

    fun decodeThumbnail(data: ByteArray, maxWidth: Int, maxHeight: Int, autoOrient: Boolean = true): DecodedImage =
        image { nativeDecodeThumbnail(data, maxWidth, maxHeight, autoOrient, it) }

    /** The embedded preview can show different content from the main image. */
    fun decodeThumbnail(
        data: ByteArray, maxWidth: Int, maxHeight: Int, preferEmbeddedPreview: Boolean, autoOrient: Boolean,
    ): Thumbnail {
        val metadata = IntArray(7)
        val pixels = nativeDecodeThumbnailEx(data, maxWidth, maxHeight, autoOrient, preferEmbeddedPreview, metadata)
        return Thumbnail(toImage(attached(pixels), metadata), ThumbnailSource.entries[metadata[6]])
    }

    @JvmStatic private external fun nativeAbiVersion(): Int
    @JvmStatic private external fun nativeExifOrientation(data: ByteArray): Int
    @JvmStatic private external fun nativeDecode(data: ByteArray, autoOrient: Boolean, outMeta6: IntArray): ByteArray?
    @JvmStatic private external fun nativeEncode(pixels: ByteArray, w: Int, h: Int, pixFmt: Int, dstFmt: Int, quality: Int): ByteArray?
    @JvmStatic private external fun nativeProbe(data: ByteArray, outProbe8: IntArray)
    @JvmStatic private external fun nativeDecodeRegion(data: ByteArray, x: Int, y: Int, w: Int, h: Int, outMeta6: IntArray): ByteArray?
    @JvmStatic private external fun nativeExtractMeta(data: ByteArray): Array<ByteArray?>?
    @JvmStatic private external fun nativeDecodeThumbnail(data: ByteArray, maxW: Int, maxH: Int, autoOrient: Boolean, outMeta6: IntArray): ByteArray?
    @JvmStatic private external fun nativeDecodeThumbnailEx(
        data: ByteArray, maxW: Int, maxH: Int, autoOrient: Boolean, preferPreview: Boolean, outMeta7: IntArray,
    ): ByteArray?
    @JvmStatic private external fun nativeShutdown(): Int
}
