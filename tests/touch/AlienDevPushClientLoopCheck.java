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
 * AlienDevPushClient's own connect loop against loopback listeners this check controls, run by
 * tests/touch/test_touch_cli.aln with the android.os stubs of tests/touch/wave3_loader_test ahead of
 * android.jar (the stub Handler queues posted frames for this thread to run):
 *   java AlienDevPushClientLoopCheck TOOL DIR
 * A listener that stalls the handshake, silent after part of a HELLO or trickling one byte at a time,
 * loses the client once the 5 s budget runs out; refused connections back off; only a verified frame
 * restarts the backoff; and a verified connection may then idle past the budget.
 */
public final class AlienDevPushClientLoopCheck {
    static final int REFUSE = 0;
    static final int SILENT = 1;
    static final int TRICKLE = 2;
    static final int RELAY = 3;

    interface Cond {
        boolean holds();
    }

    static void need(boolean ok, String what) {
        if (!ok) {
            throw new AssertionError(what);
        }
        System.out.println("ok " + what);
    }

    /** Waits up to `ms` for `c`, running the frames the clients posted to the stub main queue meanwhile. */
    static boolean until(Cond c, long ms) throws InterruptedException {
        long end = System.nanoTime() + ms * 1000000L;
        for (;;) {
            for (Runnable r; (r = Handler.MAIN_QUEUE.poll()) != null;) {
                r.run();
            }
            if (c.holds()) {
                return true;
            }
            if (System.nanoTime() > end) {
                return false;
            }
            Thread.sleep(5);
        }
    }

    static String line(InputStream in) throws IOException {
        StringBuilder b = new StringBuilder();
        for (int c; (c = in.read()) >= 0 && c != '\n';) {
            b.append((char) c);
        }
        return b.toString();
    }

    static String cmd(Process p, String hdr, byte[]... parts) throws IOException {
        OutputStream o = p.getOutputStream();
        o.write(hdr.getBytes(StandardCharsets.US_ASCII));
        for (byte[] x : parts) {
            o.write(x);
        }
        o.flush();
        return line(p.getInputStream());
    }

    static void daemon(Runnable r) {
        Thread t = new Thread(r);
        t.setDaemon(true);
        t.start();
    }

    static void closeQuietly(Closeable c) {
        try {
            c.close();
        } catch (IOException ignored) {
            // teardown
        }
    }

    /** A well-formed v2 HELLO; the client cannot tell it from the hub's until a frame tag fails. */
    static byte[] hello() {
        byte[] h = new byte[17 + 44];
        System.arraycopy(AlienDevPushClient.encodeFrame(AlienDevPushClient.KIND_PING, 0L, new byte[0]), 0, h, 0, 17);
        h[4] = (byte) AlienDevPushClient.KIND_HELLO;
        h[13] = 44;
        h[17] = 2;
        for (int i = 21; i < h.length; i++) {
            h[i] = (byte) i;
        }
        return h;
    }

    /** One byte per 100 ms: a HELLO (6.1 s), then a FULL header announcing 4 MiB, then zeros. */
    static void trickle(Socket s) {
        byte[] h = hello();
        byte[] full = AlienDevPushClient.encodeFrame(AlienDevPushClient.KIND_FULL_AMBC, 0L, new byte[0]);
        full[15] = 0x40;
        try {
            OutputStream out = s.getOutputStream();
            for (int i = 0;; i++) {
                out.write(i < h.length ? h[i] : i < h.length + 17 ? full[i - h.length] : 0);
                out.flush();
                Thread.sleep(100);
            }
        } catch (IOException | InterruptedException e) {
            // the client dropped the connection
        }
    }

    static void pump(final Socket from, final Socket to) {
        daemon(() -> {
            byte[] b = new byte[8192];
            try {
                InputStream in = from.getInputStream();
                OutputStream out = to.getOutputStream();
                for (int n; (n = in.read(b)) > 0;) {
                    out.write(b, 0, n);
                }
            } catch (IOException e) {
                // either side closed
            }
            closeQuietly(from);
            closeQuietly(to);
        });
    }

    /** Frames one client received, in order, as kind/seq. */
    static final class Recorder implements AlienDevPushClient.Listener {
        final List<String> got = Collections.synchronizedList(new ArrayList<String>());

        @Override
        public void onFullAmbc(long seq, byte[] ambc) {
            got.add("full/" + seq);
        }

        @Override
        public void onDeltaAmdp(long seq, byte[] amdp) {
            got.add("delta/" + seq);
        }

        @Override
        public void onDiagError(long seq, String message) {
            got.add("diag/" + seq);
        }

        @Override
        public void onReplayAmbc(long seq, byte[] ambc) {
            got.add("replay/" + seq);
        }
    }

    /** A loopback listener that records each connection and serves it in the mode current at its accept. */
    static final class Peer implements Runnable {
        final ServerSocket server;
        final int hubPort;
        final List<Long> accepts = Collections.synchronizedList(new ArrayList<Long>());
        final List<Socket> socks = Collections.synchronizedList(new ArrayList<Socket>());
        volatile int mode;
        volatile Socket relayed;

        Peer(int mode, int hubPort) throws IOException {
            this.server = new ServerSocket(0, 50, InetAddress.getByName("127.0.0.1"));
            this.mode = mode;
            this.hubPort = hubPort;
            daemon(this);
        }

        int count() {
            return accepts.size();
        }

        /** Milliseconds from connection i to connection i + 1. */
        long gap(int i) {
            return (accepts.get(i + 1) - accepts.get(i)) / 1000000L;
        }

        String gaps() {
            StringBuilder b = new StringBuilder();
            for (int i = 0; i + 1 < count(); i++) {
                b.append(i == 0 ? "" : ", ").append(gap(i));
            }
            return b.append(" ms").toString();
        }

        @Override
        public void run() {
            try {
                for (;;) {
                    final Socket s = server.accept();
                    int m = mode;
                    accepts.add(System.nanoTime());
                    socks.add(s);
                    if (m == REFUSE) {
                        s.close();
                    } else if (m == SILENT) {
                        s.getOutputStream().write(hello(), 0, 30);
                    } else if (m == TRICKLE) {
                        daemon(() -> trickle(s));
                    } else {
                        Socket up = new Socket("127.0.0.1", hubPort);
                        socks.add(up);
                        relayed = s;
                        pump(s, up);
                        pump(up, s);
                    }
                }
            } catch (IOException e) {
                // listener closed
            }
        }

        void close() {
            closeQuietly(server);
            synchronized (socks) {
                for (Socket s : socks) {
                    closeQuietly(s);
                }
            }
        }
    }

    public static void main(String[] args) throws Exception {
        String tool = args[0];
        String keyPath = args[1] + "/loop.key";
        Process hub = new ProcessBuilder(tool, "push-hub", "0", "--key-out", keyPath)
            .redirectError(ProcessBuilder.Redirect.INHERIT).start();
        String ready = line(hub.getInputStream());
        need(ready.startsWith("LISTEN "), "hub ready");
        int hubPort = Integer.parseInt(ready.substring(7).trim());
        byte[] key = Files.readAllBytes(Paths.get(keyPath));
        need(cmd(hub, "S 0 3\n", new byte[]{1, 2, 3}).equals("OK 0 0"), "seed the epoch-0 image");

        final Peer silent = new Peer(SILENT, hubPort);
        final Peer trickler = new Peer(TRICKLE, hubPort);
        final Peer refuse = new Peer(REFUSE, hubPort);
        final Peer idle = new Peer(RELAY, hubPort);
        final Recorder viaRefuse = new Recorder();
        final Recorder viaIdle = new Recorder();
        AlienDevPushClient[] clients = {
            new AlienDevPushClient(silent.server.getLocalPort(), key, new Recorder()),
            new AlienDevPushClient(trickler.server.getLocalPort(), key, new Recorder()),
            new AlienDevPushClient(refuse.server.getLocalPort(), key, viaRefuse),
            new AlienDevPushClient(idle.server.getLocalPort(), key, viaIdle),
        };
        for (AlienDevPushClient c : clients) {
            c.start();
        }

        need(until(() -> viaIdle.got.contains("full/0"), 3000), "a relayed client gets the epoch-0 image");
        final long verifiedAt = System.nanoTime();

        // Refused connections back off (100, 200, 400 then 800 ms); the fifth reaches the hub.
        need(until(() -> refuse.count() >= 4, 4000), "a refused client keeps reconnecting");
        refuse.mode = RELAY;
        need(until(() -> refuse.count() >= 5 && viaRefuse.got.contains("full/0"), 4000), "its fifth connection reaches the hub");
        need(refuse.gap(2) >= 300 && refuse.gap(3) >= 600, "refused connections back off: " + refuse.gaps());
        // That connection's verified frame restarted the backoff: the reconnect after the drop takes ~100 ms, not 1.6 s.
        refuse.mode = REFUSE;
        final long dropAt = System.nanoTime();
        closeQuietly(refuse.relayed);
        need(until(() -> refuse.count() >= 6, 3000), "the client reconnects after the drop");
        long afterDrop = (refuse.accepts.get(5) - dropAt) / 1000000L;
        need(afterDrop <= 1000, "a verified frame restarts the backoff (" + afterDrop + " ms after the drop)");

        need(until(() -> silent.count() >= 2 && trickler.count() >= 2, 9000), "both stalling listeners lose the client");
        need(silent.gap(0) >= 4000 && silent.gap(0) <= 8000,
            "a listener silent after 30 bytes of HELLO holds the client only for the 5 s budget (" + silent.gap(0) + " ms)");
        need(trickler.gap(0) >= 4000 && trickler.gap(0) <= 8000,
            "a listener trickling bytes holds the client only for the 5 s budget (" + trickler.gap(0) + " ms)");

        need(until(() -> System.nanoTime() - verifiedAt > 6000000000L, 7000), "the verified client idles past the budget");
        need(cmd(hub, "P 2 1 2 4\n", new byte[]{9, 9}, new byte[]{1, 2, 3, 4}).startsWith("OK 1 "), "delta 1 reaches 1 client");
        need(until(() -> viaIdle.got.contains("delta/1"), 3000) && idle.count() == 1,
            "a verified connection idles past the budget and still gets frames, never reconnecting");

        for (AlienDevPushClient c : clients) {
            c.close();
        }
        silent.close();
        trickler.close();
        refuse.close();
        idle.close();
        hub.getOutputStream().write("Q\n".getBytes(StandardCharsets.US_ASCII));
        hub.getOutputStream().flush();
        need(hub.waitFor(5, TimeUnit.SECONDS) && hub.exitValue() == 0, "hub stops on Q");
        System.out.println("PASS_AMDV_JVM_LOOP");
    }
}
