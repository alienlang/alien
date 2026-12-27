package android.graphics;

/** Minimal compile/test stub for off-SDK JVM tests of AndroidWave3ImageLoader. */
public class BitmapFactory {
    public static class Options {
        public boolean inJustDecodeBounds, inMutable;
        public int outWidth, outHeight, inSampleSize;
        public Bitmap.Config inPreferredConfig;
    }

    public static volatile int srcSide = 64;
    public static volatile Bitmap last;
    public static volatile java.util.function.Consumer<String> hook = stage -> {}; /* may throw */

    public static Bitmap decodeByteArray(byte[] data, int offset, int length, Options opts) {
        if (opts.inJustDecodeBounds) { opts.outWidth = srcSide; opts.outHeight = srcSide; return null; }
        hook.accept("decode");
        int side = Math.max(1, srcSide / Math.max(1, opts.inSampleSize));
        return last = new Bitmap(side, side);
    }
}
