package android.content.res;

import java.io.ByteArrayInputStream;
import java.io.InputStream;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CountDownLatch;

/** Minimal compile/test stub for off-SDK JVM tests of AndroidWave3ImageLoader. */
public class Resources {
    public static final ConcurrentHashMap<String, Integer> ids = new ConcurrentHashMap<>();
    public static final ConcurrentHashMap<Integer, String> names = new ConcurrentHashMap<>();
    public static final ConcurrentHashMap<String, CountDownLatch> gates = new ConcurrentHashMap<>();
    public static final ConcurrentHashMap<String, CountDownLatch> entered = new ConcurrentHashMap<>();
    public static final ConcurrentHashMap<String, Integer> opens = new ConcurrentHashMap<>();

    public static void reset() { ids.clear(); names.clear(); gates.clear(); entered.clear(); opens.clear(); }

    public int getIdentifier(String name, String type, String pkg) {
        synchronized (ids) {
            Integer id = ids.get(name);
            if (id == null) { id = ids.size() + 1; ids.put(name, id); names.put(id, name); }
            return id;
        }
    }

    public InputStream openRawResource(int id) {
        String name = names.get(id);
        opens.merge(name, 1, Integer::sum);
        CountDownLatch ent = entered.get(name), gate = gates.get(name);
        if (ent != null) ent.countDown();
        try { if (gate != null) gate.await(); }
        catch (InterruptedException e) { Thread.currentThread().interrupt(); throw new RuntimeException(e); }
        return new ByteArrayInputStream(new byte[]{-1, (byte) 0xD8, -1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0});
    }
}
