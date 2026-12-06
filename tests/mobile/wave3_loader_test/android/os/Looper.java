package android.os;

/** Minimal compile/test stub for off-SDK JVM tests of AndroidWave3ImageLoader. */
public class Looper {
    private static final Looper MAIN = new Looper();

    public static Looper getMainLooper() {
        return MAIN;
    }
}
