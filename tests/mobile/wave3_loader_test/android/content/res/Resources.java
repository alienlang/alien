package android.content.res;

import java.io.ByteArrayInputStream;
import java.io.InputStream;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CountDownLatch;

/** Minimal compile/test stub for off-SDK JVM tests of AndroidWave3ImageLoader. */
public class Resources {
    public static final ConcurrentHashMap<String, Integer> ids = new ConcurrentHashMap<String, Integer>();
    public static final ConcurrentHashMap<Integer, String> names = new ConcurrentHashMap<Integer, String>();
    public static final ConcurrentHashMap<String, CountDownLatch> gates =
        new ConcurrentHashMap<String, CountDownLatch>();
    public static final ConcurrentHashMap<String, CountDownLatch> entered =
        new ConcurrentHashMap<String, CountDownLatch>();
    public static final ConcurrentHashMap<String, Integer> opens =
        new ConcurrentHashMap<String, Integer>();

    public static void reset() {
        ids.clear();
        names.clear();
        gates.clear();
        entered.clear();
        opens.clear();
    }

    public int getIdentifier(String name, String type, String pkg) {
        Integer existing = ids.get(name);
        if (existing != null) {
            return existing.intValue();
        }
        synchronized (ids) {
            existing = ids.get(name);
            if (existing != null) {
                return existing.intValue();
            }
            int next = ids.size() + 1;
            ids.put(name, Integer.valueOf(next));
            names.put(Integer.valueOf(next), name);
            return next;
        }
    }

    public InputStream openRawResource(int id) {
        String name = names.get(Integer.valueOf(id));
        if (name != null) {
            opens.merge(name, Integer.valueOf(1), Integer::sum);
            CountDownLatch ent = entered.get(name);
            if (ent != null) {
                ent.countDown();
            }
            CountDownLatch gate = gates.get(name);
            if (gate != null) {
                try {
                    gate.await();
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                    throw new RuntimeException(e);
                }
            }
        }
        byte[] jpeg = new byte[16];
        jpeg[0] = (byte) 0xFF;
        jpeg[1] = (byte) 0xD8;
        jpeg[2] = (byte) 0xFF;
        return new ByteArrayInputStream(jpeg);
    }
}
