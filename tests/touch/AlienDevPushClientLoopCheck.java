import static com.alien.touch.sdk.AlienDevPushClient.*;

import android.os.Handler;
import com.alien.touch.sdk.AlienDevPushClient;
import java.io.Closeable;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.concurrent.TimeUnit;

/**
 * Tests AlienDevPushClient's connect loop against loopback listeners (stalled handshake
 * 5 s budget, refusal backoff, verified-frame backoff reset, and post-verify idle).
 */
public final class AlienDevPushClientLoopCheck {
    static final int REFUSE = 0, SILENT = 1, TRICKLE = 2, RELAY = 3;

    interface Cond { boolean holds(); }

    static void need(boolean ok, String what) {
        if (!ok) throw new AssertionError(what);
        System.out.println("ok " + what);
    }

    static boolean until(Cond c, long ms) throws InterruptedException {
        long end = System.nanoTime() + ms * 1000000L;
        for (;;) {
            for (Runnable r; (r = Handler.MAIN_QUEUE.poll()) != null;) r.run();
            if (c.holds()) return true;
            if (System.nanoTime() > end) return false;
            Thread.sleep(5);
        }
    }

    static String line(InputStream in) throws IOException {
        StringBuilder b = new StringBuilder();
        for (int c; (c = in.read()) >= 0 && c != '\n';) b.append((char) c);
        return b.toString();
    }

    static String cmd(Process p, String hdr, byte[]... parts) throws IOException {
        OutputStream o = p.getOutputStream();
        o.write(hdr.getBytes(StandardCharsets.US_ASCII));
        for (byte[] x : parts) o.write(x);
        o.flush();
        return line(p.getInputStream());
    }

    static void daemon(Runnable r) { Thread t = new Thread(r); t.setDaemon(true); t.start(); }
    static void closeQuietly(Closeable c) { try { c.close(); } catch (IOException ignored) {} }

    static byte[] hello() {
        byte[] h = new byte[17 + 44];
        System.arraycopy(encodeFrame(KIND_PING, 0L, new byte[0]), 0, h, 0, 17);
        h[4] = (byte) KIND_HELLO; h[13] = 44; h[17] = 2;
        for (int i = 21; i < h.length; i++) h[i] = (byte) i;
        return h;
    }

    static void trickle(Socket s) {
        byte[] h = hello(), full = encodeFrame(KIND_FULL_AMBC, 0L, new byte[0]);
        full[15] = 0x40;
        try {
            OutputStream out = s.getOutputStream();
            for (int i = 0;; i++) {
                out.write(i < h.length ? h[i] : i < h.length + 17 ? full[i - h.length] : 0);
                out.flush();
                Thread.sleep(100);
            }
        } catch (IOException | InterruptedException ignored) {}
    }

    static void pump(Socket from, Socket to) {
        daemon(() -> {
            byte[] b = new byte[8192];
            try {
                InputStream in = from.getInputStream(); OutputStream out = to.getOutputStream();
                for (int n; (n = in.read(b)) > 0;) out.write(b, 0, n);
            } catch (IOException ignored) {}
            closeQuietly(from); closeQuietly(to);
        });
    }

    static final class Recorder implements Listener {
        final List<String> got = Collections.synchronizedList(new ArrayList<String>());
        @Override public void onFullAmbc(long seq, byte[] ambc) { got.add("full/" + seq); }
        @Override public void onDeltaAmdp(long seq, byte[] amdp) { got.add("delta/" + seq); }
        @Override public void onDiagError(long seq, String msg) { got.add("diag/" + seq); }
        @Override public void onReplayAmbc(long seq, byte[] ambc) { got.add("replay/" + seq); }
    }

    static final class Peer implements Runnable {
        final ServerSocket server;
        final int hubPort;
        final List<Long> accepts = Collections.synchronizedList(new ArrayList<Long>());
        final List<Socket> socks = Collections.synchronizedList(new ArrayList<Socket>());
        volatile int mode;
        volatile Socket relayed;

        Peer(int mode, int hubPort) throws IOException {
            this.server = new ServerSocket(0, 50, InetAddress.getByName("127.0.0.1"));
            this.mode = mode; this.hubPort = hubPort; daemon(this);
        }

        int count() { return accepts.size(); }
        long gap(int i) { return (accepts.get(i + 1) - accepts.get(i)) / 1000000L; }

        String gaps() {
            StringBuilder b = new StringBuilder();
            for (int i = 0; i + 1 < count(); i++) b.append(i == 0 ? "" : ", ").append(gap(i));
            return b.append(" ms").toString();
        }

        @Override public void run() {
            try {
                for (;;) {
                    Socket s = server.accept(); int m = mode;
                    accepts.add(System.nanoTime()); socks.add(s);
                    if (m == REFUSE) s.close();
                    else if (m == SILENT) s.getOutputStream().write(hello(), 0, 30);
                    else if (m == TRICKLE) daemon(() -> trickle(s));
                    else {
                        Socket up = new Socket("127.0.0.1", hubPort);
                        socks.add(up); relayed = s; pump(s, up); pump(up, s);
                    }
                }
            } catch (IOException ignored) {}
        }

        void close() {
            closeQuietly(server);
            synchronized (socks) { for (Socket s : socks) closeQuietly(s); }
        }
    }

    public static void main(String[] args) throws Exception {
        String tool = args[0], keyPath = args[1] + "/loop.key";
        Process hub = new ProcessBuilder(tool, "push-hub", "0", "--key-out", keyPath)
            .redirectError(ProcessBuilder.Redirect.INHERIT).start();
        String ready = line(hub.getInputStream());
        need(ready.startsWith("LISTEN "), "hub ready");
        int hubPort = Integer.parseInt(ready.substring(7).trim());
        byte[] key = Files.readAllBytes(Paths.get(keyPath));
        need(cmd(hub, "S 0 3\n", new byte[]{1, 2, 3}).equals("OK 0 0"), "seed epoch-0 image");

        Peer silent = new Peer(SILENT, hubPort), trickler = new Peer(TRICKLE, hubPort);
        Peer refuse = new Peer(REFUSE, hubPort), idle = new Peer(RELAY, hubPort);
        Recorder viaRefuse = new Recorder(), viaIdle = new Recorder();
        AlienDevPushClient[] clients = {
            new AlienDevPushClient(silent.server.getLocalPort(), key, new Recorder()),
            new AlienDevPushClient(trickler.server.getLocalPort(), key, new Recorder()),
            new AlienDevPushClient(refuse.server.getLocalPort(), key, viaRefuse),
            new AlienDevPushClient(idle.server.getLocalPort(), key, viaIdle),
        };
        for (AlienDevPushClient c : clients) c.start();

        need(until(() -> viaIdle.got.contains("full/0"), 3000), "relayed client gets epoch-0 image");
        long verifiedAt = System.nanoTime();

        need(until(() -> refuse.count() >= 4, 4000), "refused client keeps reconnecting");
        refuse.mode = RELAY;
        need(until(() -> refuse.count() >= 5 && viaRefuse.got.contains("full/0"), 4000), "fifth connection reaches hub");
        need(refuse.gap(2) >= 300 && refuse.gap(3) >= 600, "refused connections back off: " + refuse.gaps());
        refuse.mode = REFUSE;
        long dropAt = System.nanoTime();
        closeQuietly(refuse.relayed);
        need(until(() -> refuse.count() >= 6, 3000), "client reconnects after drop");
        long afterDrop = (refuse.accepts.get(5) - dropAt) / 1000000L;
        need(afterDrop <= 1000, "verified frame restarts backoff (" + afterDrop + " ms)");

        need(until(() -> silent.count() >= 2 && trickler.count() >= 2, 9000), "stalling listeners lose client");
        need(silent.gap(0) >= 4000 && silent.gap(0) <= 8000, "silent listener budget (" + silent.gap(0) + " ms)");
        need(trickler.gap(0) >= 4000 && trickler.gap(0) <= 8000, "trickle listener budget (" + trickler.gap(0) + " ms)");

        need(until(() -> System.nanoTime() - verifiedAt > 6000000000L, 7000), "verified client idles past budget");
        need(cmd(hub, "P 2 1 2 4\n", new byte[]{9, 9}, new byte[]{1, 2, 3, 4}).startsWith("OK 1 "), "delta 1 reaches 1 client");
        need(until(() -> viaIdle.got.contains("delta/1"), 3000) && idle.count() == 1, "idle verified connection gets frames");

        for (AlienDevPushClient c : clients) c.close();
        silent.close(); trickler.close(); refuse.close(); idle.close();
        hub.getOutputStream().write("Q\n".getBytes(StandardCharsets.US_ASCII));
        hub.getOutputStream().flush();
        need(hub.waitFor(5, TimeUnit.SECONDS) && hub.exitValue() == 0, "hub stops on Q");
        System.out.println("PASS_AMDV_JVM_LOOP");
    }
}
