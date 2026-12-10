package android.graphics;

/** Minimal compile/test stub for off-SDK JVM tests of AndroidWave3ImageLoader. */
public class Bitmap {
    public enum Config {
        ARGB_8888
    }

    private final int width;
    private final int height;
    private volatile boolean recycled;

    public Bitmap(int width, int height) {
        this.width = width;
        this.height = height;
    }

    public boolean isRecycled() {
        return recycled;
    }

    public void recycle() {
        recycled = true;
    }

    public int getWidth() {
        return width;
    }

    public int getHeight() {
        return height;
    }

    public static Bitmap createScaledBitmap(Bitmap src, int dstWidth, int dstHeight, boolean filter) {
        return new Bitmap(dstWidth, dstHeight);
    }
}
