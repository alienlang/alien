package android.os;

import java.util.concurrent.LinkedBlockingQueue;

/** Minimal compile/test stub for off-SDK JVM tests of AndroidWave3ImageLoader. */
public class Handler {
    public static final LinkedBlockingQueue<Runnable> MAIN_QUEUE = new LinkedBlockingQueue<Runnable>();

    public Handler(Looper looper) {}

    public boolean post(Runnable r) {
        MAIN_QUEUE.add(r);
        return true;
    }
}
