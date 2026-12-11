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
    const val FMT_GIF: Int = 5
    const val FMT_BMP: Int = 6
    const val FMT_WEBP_ANIM: Int = 7

    data class DecodedImage(
        val pixels: ByteArray,
        val width: Int,
        val height: Int,
        val channels: Int,
        val pixelFormat: Int,
        val orientation: Int,
        val orientationApplied: Boolean,
    )

    data class ProbeInfo(
        val format: Int,
        val width: Int,
        val height: Int,
        val channels: Int,
        val bitDepth: Int,
        val interlaced: Boolean,
        val progressive: Boolean,
        val orientation: Int,
    )

    data class MediaMeta(
        val icc: ByteArray?,
        val exif: ByteArray?,
        val xmp: ByteArray?,
    ) {
        val hasIcc: Boolean get() = icc != null && icc.isNotEmpty()
        val hasExif: Boolean get() = exif != null && exif.isNotEmpty()
        val hasXmp: Boolean get() = xmp != null && xmp.isNotEmpty()
        val totalBytes: Int get() = (icc?.size ?: 0) + (exif?.size ?: 0) + (xmp?.size ?: 0)

        fun xmpUtf8OrNull(): String? {
            val bytes = xmp
            if (bytes == null || bytes.isEmpty()) return null
            return try {
                Charsets.UTF_8.newDecoder()
                    .onMalformedInput(java.nio.charset.CodingErrorAction.REPORT)
                    .onUnmappableCharacter(java.nio.charset.CodingErrorAction.REPORT)
                    .decode(java.nio.ByteBuffer.wrap(bytes))
                    .toString()
            } catch (_: java.nio.charset.CharacterCodingException) {
                null
            }
        }
    }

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

    fun probe(data: ByteArray): ProbeInfo {
        val info = IntArray(8)
        nativeProbe(data, info)
        return ProbeInfo(
            format = info[0],
            width = info[1],
            height = info[2],
            channels = info[3],
            bitDepth = info[4],
            interlaced = info[5] != 0,
            progressive = info[6] != 0,
            orientation = info[7],
        )
    }

    fun decodeRegion(
        data: ByteArray,
        x: Int,
        y: Int,
        width: Int,
        height: Int,
    ): DecodedImage {
        val meta = IntArray(6)
        val pixels = nativeDecodeRegion(data, x, y, width, height, meta)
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

    fun extractMeta(data: ByteArray): MediaMeta {
        val slots = nativeExtractMeta(data)
        return MediaMeta(
            icc = slots[0],
            exif = slots[1],
            xmp = slots[2],
        )
    }

    fun decodeThumbnail(
        data: ByteArray,
        maxWidth: Int,
        maxHeight: Int,
        autoOrient: Boolean = true,
    ): DecodedImage {
        val meta = IntArray(6)
        val pixels = nativeDecodeThumbnail(data, maxWidth, maxHeight, autoOrient, meta)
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
    @JvmStatic private external fun nativeProbe(
        data: ByteArray,
        outProbe8: IntArray,
    )
    @JvmStatic private external fun nativeDecodeRegion(
        data: ByteArray,
        x: Int,
        y: Int,
        w: Int,
        h: Int,
        outMeta6: IntArray,
    ): ByteArray
    @JvmStatic private external fun nativeExtractMeta(data: ByteArray): Array<ByteArray?>
    @JvmStatic private external fun nativeDecodeThumbnail(
        data: ByteArray,
        maxW: Int,
        maxH: Int,
        autoOrient: Boolean,
        outMeta6: IntArray,
    ): ByteArray
    @JvmStatic private external fun nativeShutdown(): Int
}
