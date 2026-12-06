package android.graphics;

/** Minimal compile/test stub for off-SDK JVM tests of AndroidWave3ImageLoader. */
public class BitmapFactory {
    public static class Options {
        public boolean inJustDecodeBounds;
        public int outWidth;
        public int outHeight;
        public int inSampleSize;
        public Bitmap.Config inPreferredConfig;
        public boolean inMutable;
    }

    public static volatile int srcSide = 64;

    public static Bitmap decodeByteArray(byte[] data, int offset, int length, Options opts) {
        if (opts != null && opts.inJustDecodeBounds) {
            opts.outWidth = srcSide;
            opts.outHeight = srcSide;
            return null;
        }
        int sample = (opts != null && opts.inSampleSize > 0) ? opts.inSampleSize : 1;
        return new Bitmap(Math.max(1, srcSide / sample), Math.max(1, srcSide / sample));
    }
}
