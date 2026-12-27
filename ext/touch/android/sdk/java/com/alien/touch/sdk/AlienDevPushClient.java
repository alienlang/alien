package com.alien.touch.sdk;

import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Handler;
import android.os.Looper;
import android.text.TextUtils;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.TextView;

import com.alien.touch.AlienTouchHost;
import com.alien.touch.AmProtocol;

import java.io.BufferedInputStream;
import java.io.Closeable;
import java.io.EOFException;
import java.io.FilterInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.net.SocketTimeoutException;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Arrays;
import java.util.function.IntConsumer;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

/**
 * Dev-only AMDV v2 TCP push client over adb reverse. The worker authenticates
 * with the key from touch_dev_daemon --key-out and verifies each HMAC tag before
 * dispatching to the main Looper. A bad tag or a 5 s wait for the first verified frame
 * drops the connection. A verified frame resets reconnect backoff. The client
 * resumes from the last received frame unless it requests a fresh image.
 */
public final class AlienDevPushClient implements Closeable {
    public static final int AMDV_MAGIC = 0x56444D41;
    public static final int AMDV_HEADER_BYTES = 17;
    public static final int AMDV_MAX_PAYLOAD_BYTES = 4 * 1024 * 1024;

    public static final int KIND_FULL_AMBC = 1;
    public static final int KIND_DELTA_AMDP = 2;
    public static final int KIND_DIAG_ERR = 3;
    public static final int KIND_REPLAY_AMBC = 4;
    public static final int KIND_PING = 5;
    public static final int KIND_HELLO = 6;
    public static final int KIND_AUTH = 7;
    public static final int AMDV_VERSION = 2;
    public static final int KEY_BYTES = 32;
    public static final int TAG_BYTES = 32;
    private static final int HELLO_BYTES = 44;
    private static final int AUTH_BYTES = 72;

    private static final String LOOPBACK_HOST = "127.0.0.1";
    private static final ThreadLocal<IntConsumer> RELOAD_RESULT = new ThreadLocal<>();
    private static final String HUD_TAG = "alien_dev_error_hud";
    private static final int CONNECT_TIMEOUT_MS = 1500;
    /* Budget from the connect to the first verified frame (HELLO, AUTH and the first catch-up frame). The hub
     * itself drops a client that has not authenticated within 2 s or caught up within 3 s. */
    private static final int HANDSHAKE_TIMEOUT_MS = 5000;
    private static final int INITIAL_BACKOFF_MS = 100;
    private static final int MAX_BACKOFF_MS = 2000;

    /** Callback interface invoked on the Android main Looper for each AMDV frame. */
    public interface Listener {
        void onFullAmbc(long seq, byte[] ambc);
        void onDeltaAmdp(long seq, byte[] amdp);
        void onDiagError(long seq, String message);
        void onReplayAmbc(long seq, byte[] ambc);
    }

    /**
     * Routes KIND_REPLAY_AMBC to the host's recorded gesture tape: replays the tape
     * against the new AMBC when it holds turns, otherwise falls back to a live reload.
     */
    public static int dispatchReplay(AlienTouchHost host, byte[] ambc, int flags) {
        if (host == null || ambc == null || ambc.length == 0) {
            return AmProtocol.AM_ERR_INVALID;
        }
        return host.gestureTapeCount() > 0
            ? host.hotReloadReplayTape(ambc, flags)
            : host.hotReloadLive(ambc, flags);
    }

    /**
     * Ready-made Listener binding every AMDV kind to a dev AlienTouchHost: FULL_AMBC
     * live-reloads, DELTA_AMDP patches the last applied AMBC, REPLAY_AMBC replays the
     * gesture tape (see dispatchReplay), and DIAG_ERR shows the non-destructive HUD.
     */
    public static class HostListener implements Listener {
        private final AlienTouchHost host;
        private final FrameLayout hudRoot;
        private final int flags;
        private byte[] lastAmbc;

        public HostListener(AlienTouchHost host, FrameLayout hudRoot, byte[] initialAmbc) {
            this(host, hudRoot, initialAmbc,
                AlienTouchHost.RELOAD_FLAG_DIFF | AlienTouchHost.RELOAD_FLAG_AUTO_MIGRATE);
        }

        public HostListener(AlienTouchHost host, FrameLayout hudRoot, byte[] initialAmbc, int flags) {
            if (host == null) {
                throw new IllegalArgumentException("host must not be null");
            }
            this.host = host;
            this.hudRoot = hudRoot;
            this.lastAmbc = initialAmbc;
            this.flags = flags;
        }

        /** Last AMBC the host accepted; the base for the next DELTA_AMDP frame. */
        public byte[] lastAmbc() {
            return lastAmbc;
        }

        private void finish(long seq, byte[] ambc, int rc, String what) {
            IntConsumer result = RELOAD_RESULT.get();
            if (result != null && !host.isClosed()) result.accept(rc);
            if (rc == AmProtocol.AM_OK) {
                lastAmbc = ambc;
                clearErrorHud(hudRoot);
            } else {
                attachErrorHud(hudRoot, what + " seq " + seq + " failed (rc=" + rc + ")");
            }
        }

        @Override
        public void onFullAmbc(long seq, byte[] ambc) {
            if (!host.isClosed()) finish(seq, ambc, host.hotReloadLive(ambc, flags), "reload");
        }

        @Override
        public void onDeltaAmdp(long seq, byte[] amdp) {
            if (host.isClosed()) return;
            int rc = host.hotReloadDeltaAmdp(lastAmbc, amdp, flags, ambc -> lastAmbc = ambc);
            finish(seq, lastAmbc, rc, "delta reload");
        }

        @Override
        public void onDiagError(long seq, String message) {
            attachErrorHud(hudRoot, message);
        }

        @Override
        public void onReplayAmbc(long seq, byte[] ambc) {
            if (!host.isClosed()) finish(seq, ambc, dispatchReplay(host, ambc, flags), "gesture replay");
        }
    }

    /** Decoded AMDV v1 binary frame. */
    public static final class Frame {
        public final int kind;
        public final long seq;
        public final byte[] payload;

        public Frame(int kind, long seq, byte[] payload) {
            this.kind = kind;
            this.seq = seq;
            this.payload = payload;
        }
    }

    /**
     * One authenticated AMDV v2 connection. The handshake answers the hub's HELLO with
     * HMAC(key, "AMDV2 auth" || hub nonce || client nonce || session id || resume seq);
     * every later frame must carry HMAC(Kc, counter || header || SHA-256(payload)) with
     * Kc = HMAC(key, "AMDV2 conn" || hub nonce || client nonce), so frames from another
     * connection, out of order or replayed fail too.
     */
    public static final class Session {
        /** The hub's session id from HELLO; a resume point is only meaningful within it. */
        public final byte[] sessionId;
        private final byte[] frameKey;
        private long counter;

        private Session(byte[] sessionId, byte[] frameKey) {
            this.sessionId = sessionId;
            this.frameKey = frameKey;
        }

        /**
         * Reads HELLO and writes AUTH. {@code syncedSessionId} is the session the client
         * already holds frames from (null when it holds none) and {@code resumeSeq} the last
         * frame it received there; the hub replays what follows or sends its newest image.
         */
        public static Session handshake(InputStream in, OutputStream out, byte[] key, byte[] syncedSessionId,
                                        long resumeSeq, SecureRandom rng) throws IOException {
            byte[] hello = new byte[AMDV_HEADER_BYTES + HELLO_BYTES];
            readFully(in, hello, 0, hello.length);
            if (readI32LE(hello, 0) != AMDV_MAGIC || (hello[4] & 0xFF) != KIND_HELLO
                || readI32LE(hello, 13) != HELLO_BYTES || readI32LE(hello, AMDV_HEADER_BYTES) != AMDV_VERSION) {
                throw new IOException("peer is not an AMDV v2 push hub");
            }
            byte[] sid = Arrays.copyOfRange(hello, 21, 29);
            byte[] nonceH = Arrays.copyOfRange(hello, 29, 61);
            byte[] nonceC = new byte[32];
            rng.nextBytes(nonceC);
            byte[] prev = syncedSessionId == null ? new byte[8] : syncedSessionId;
            long resume = syncedSessionId == null ? 0L : resumeSeq;
            byte[] auth = new byte[AMDV_HEADER_BYTES + AUTH_BYTES];
            writeI32LE(auth, 0, AMDV_MAGIC);
            auth[4] = (byte) KIND_AUTH;
            writeI64LE(auth, 5, resume);
            writeI32LE(auth, 13, AUTH_BYTES);
            System.arraycopy(nonceC, 0, auth, 17, 32);
            System.arraycopy(prev, 0, auth, 49, 8);
            System.arraycopy(authMac(key, nonceH, nonceC, prev, resume), 0, auth, 57, 32);
            out.write(auth);
            out.flush();
            return new Session(sid, connKey(key, nonceH, nonceC));
        }

        /** Next verified frame, or null on clean EOF before a header; throws on a bad tag. */
        public Frame readFrame(InputStream in) throws IOException {
            byte[] hdr = new byte[AMDV_HEADER_BYTES];
            Frame frame = AlienDevPushClient.readFrame(in, hdr);
            if (frame == null) {
                return null;
            }
            byte[] tag = new byte[TAG_BYTES];
            readFully(in, tag, 0, TAG_BYTES);
            if (!MessageDigest.isEqual(tag, frameTag(frameKey, counter, hdr, frame.payload))) {
                throw new IOException("AMDV frame tag mismatch");
            }
            counter++;
            return frame;
        }
    }

    /** AUTH proof under the session key. */
    public static byte[] authMac(byte[] key, byte[] nonceH, byte[] nonceC, byte[] sessionId, long resumeSeq) {
        byte[] seq = new byte[8];
        writeI64LE(seq, 0, resumeSeq);
        return hmac(key, "AMDV2 auth".getBytes(StandardCharsets.US_ASCII), nonceH, nonceC, sessionId, seq);
    }

    /** Per-connection frame key. */
    public static byte[] connKey(byte[] key, byte[] nonceH, byte[] nonceC) {
        return hmac(key, "AMDV2 conn".getBytes(StandardCharsets.US_ASCII), nonceH, nonceC);
    }

    /** Tag of the {@code counter}-th frame on a connection. */
    public static byte[] frameTag(byte[] frameKey, long counter, byte[] header, byte[] payload) {
        byte[] ctr = new byte[8];
        writeI64LE(ctr, 0, counter);
        try {
            return hmac(frameKey, ctr, header, MessageDigest.getInstance("SHA-256").digest(payload));
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException("SHA-256 unavailable", e);
        }
    }

    private static byte[] hmac(byte[] key, byte[]... parts) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(key, "HmacSHA256"));
            for (byte[] part : parts) {
                mac.update(part);
            }
            return mac.doFinal();
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException("HmacSHA256 unavailable", e);
        }
    }

    private final int port;
    private final byte[] key;
    private final Listener listener;
    private final Handler mainHandler;
    private final Object lock = new Object();
    private final SecureRandom rng = new SecureRandom();

    private Thread worker;
    private Socket activeSocket;
    private volatile boolean closed = false;
    /* The lock guards resume and request state. A full request invalidates queued frames. */
    private byte[] syncedSessionId;
    private long lastSeq;
    private byte[] requestSid;
    private long requestSeq;
    private volatile int generation;

    public AlienDevPushClient(int port, byte[] key, Listener listener) {
        this(port, key, listener, new Handler(Looper.getMainLooper()));
    }

    public AlienDevPushClient(int port, byte[] key, Listener listener, Handler dispatchHandler) {
        if (port <= 0 || port > 65535) {
            throw new IllegalArgumentException("invalid port: " + port);
        }
        if (key == null || key.length != KEY_BYTES) {
            throw new IllegalArgumentException("push key must be " + KEY_BYTES + " bytes");
        }
        if (listener == null) {
            throw new IllegalArgumentException("listener must not be null");
        }
        if (dispatchHandler == null) {
            throw new IllegalArgumentException("dispatchHandler must not be null");
        }
        this.port = port;
        this.key = key.clone();
        this.listener = listener;
        this.mainHandler = dispatchHandler;
    }

    /** Starts the background receive and auto-reconnect loop. */
    public void start() {
        synchronized (lock) {
            if (closed || worker != null) return;
            worker = new Thread(this::runLoop, "alien-dev-push-" + port);
            worker.setDaemon(true);
            worker.start();
        }
    }

    /** Stops the client, closes any active socket, and terminates the worker thread. */
    @Override
    public void close() {
        Socket toClose;
        Thread toJoin;
        synchronized (lock) {
            if (closed) return;
            closed = true;
            toClose = activeSocket;
            activeSocket = null;
            toJoin = worker;
            lock.notifyAll();
        }
        closeQuietly(toClose);
        if (toJoin == null) return;
        toJoin.interrupt();
        if (toJoin == Thread.currentThread()) return;
        try {
            toJoin.join(1500L);
        } catch (InterruptedException ignored) {
            Thread.currentThread().interrupt();
        }
    }

    private void runLoop() {
        int backoffMs = INITIAL_BACKOFF_MS;
        while (!closed) {
            Socket sock = null;
            int connected = generation;
            try {
                sock = new Socket();
                byte[] resumeSession;
                long resumeSeq;
                synchronized (lock) {
                    if (closed) return;
                    activeSocket = sock;
                    resumeSession = syncedSessionId;
                    resumeSeq = lastSeq;
                    connected = generation;
                }
                sock.connect(new InetSocketAddress(LOOPBACK_HOST, port), CONNECT_TIMEOUT_MS);
                sock.setTcpNoDelay(true);
                HandshakeDeadline deadline = new HandshakeDeadline(sock, HANDSHAKE_TIMEOUT_MS);
                InputStream in = new BufferedInputStream(deadline, 8192);
                Session session = Session.handshake(in, sock.getOutputStream(), key, resumeSession, resumeSeq, rng);
                while (!closed) {
                    Frame frame = session.readFrame(in);
                    if (frame == null) break;
                    if (deadline.armed()) {
                        // Only a verified frame resets backoff.
                        deadline.disarm();
                        backoffMs = INITIAL_BACKOFF_MS;
                    }
                    if (frame.kind == KIND_PING) continue;
                    synchronized (lock) {
                        if (closed || connected != generation) break;
                        syncedSessionId = session.sessionId;
                        lastSeq = frame.seq;
                    }
                    dispatchFrame(frame, connected, session);
                }
            } catch (IOException ignored) {
                // Reconnect with bounded backoff while client remains open.
            } finally {
                synchronized (lock) {
                    activeSocket = null;
                }
                closeQuietly(sock);
            }
            long retryAt = System.nanoTime() + backoffMs * 1_000_000L;
            synchronized (lock) {
                try {
                    long remaining;
                    while (!closed && connected == generation && (remaining = retryAt - System.nanoTime()) > 0)
                        lock.wait(remaining / 1_000_000L, (int) (remaining % 1_000_000L));
                } catch (InterruptedException ignored) {
                    // The loop exits if closed.
                }
            }
            backoffMs = Math.min(backoffMs * 2, MAX_BACKOFF_MS);
        }
    }

    /**
     * Socket input with one deadline for everything read before the first verified frame: each read
     * may block only for the time left, so a peer that sends nothing, or one byte at a time, gives up
     * the connection when the budget runs out. disarm() lifts it once the peer has proven the key.
     */
    private static final class HandshakeDeadline extends FilterInputStream {
        private final Socket sock;
        private final long deadlineNs;
        private boolean armed = true;

        HandshakeDeadline(Socket sock, int budgetMs) throws IOException {
            super(sock.getInputStream());
            this.sock = sock;
            this.deadlineNs = System.nanoTime() + budgetMs * 1000000L;
        }

        boolean armed() {
            return armed;
        }

        void disarm() throws IOException {
            armed = false;
            sock.setSoTimeout(0);
        }

        private void bound() throws IOException {
            if (!armed) {
                return;
            }
            long leftMs = (deadlineNs - System.nanoTime()) / 1000000L;
            if (leftMs <= 0) {
                throw new SocketTimeoutException("no verified AMDV frame within " + HANDSHAKE_TIMEOUT_MS + " ms");
            }
            sock.setSoTimeout((int) leftMs);
        }

        @Override
        public int read() throws IOException {
            bound();
            return super.read();
        }

        @Override
        public int read(byte[] b, int off, int len) throws IOException {
            bound();
            return super.read(b, off, len);
        }
    }

    private void requestFull(int connected, byte[] sid, long seq) {
        synchronized (lock) {
            if (closed || connected != generation
                    || (Arrays.equals(sid, requestSid) && Long.compareUnsigned(seq, requestSeq) <= 0)) return;
            requestSid = sid; requestSeq = seq;
            syncedSessionId = null; lastSeq = 0;
            generation++;
            closeQuietly(activeSocket);
            lock.notifyAll();
        }
    }

    private void dispatchFrame(Frame frame, int connected, Session session) {
        mainHandler.post(() -> {
            if (closed || connected != generation) return;
            if (frame.kind == KIND_DIAG_ERR) {
                listener.onDiagError(frame.seq, new String(frame.payload, StandardCharsets.UTF_8));
                return;
            }
            boolean delta = frame.kind == KIND_DELTA_AMDP;
            RELOAD_RESULT.set(rc -> {
                if (delta && (rc == AmProtocol.AM_ERR_VERIFY || rc == AmProtocol.AM_ERR_MEASURE_ENV))
                    requestFull(connected, session.sessionId, frame.seq);
            });
            try {
                if (delta) listener.onDeltaAmdp(frame.seq, frame.payload);
                else if (frame.kind == KIND_FULL_AMBC) listener.onFullAmbc(frame.seq, frame.payload);
                else listener.onReplayAmbc(frame.seq, frame.payload);
            } finally {
                RELOAD_RESULT.remove();
            }
        });
    }

    /**
     * Reads one AMDV frame header and payload (no tag) from the stream, returning
     * null on clean EOF before the first header byte. The client itself only reads
     * through {@link Session#readFrame}, which also verifies the tag.
     */
    public static Frame readFrame(InputStream in) throws IOException {
        return readFrame(in, new byte[AMDV_HEADER_BYTES]);
    }

    private static Frame readFrame(InputStream in, byte[] hdr) throws IOException {
        int first = in.read();
        if (first < 0) {
            return null;
        }
        hdr[0] = (byte) first;
        readFully(in, hdr, 1, AMDV_HEADER_BYTES - 1);
        int magic = readI32LE(hdr, 0);
        if (magic != AMDV_MAGIC) {
            throw new IOException("invalid AMDV magic: 0x" + Integer.toHexString(magic));
        }
        int kind = hdr[4] & 0xFF;
        if (kind < KIND_FULL_AMBC || kind > KIND_PING) {
            throw new IOException("invalid AMDV kind: " + kind);
        }
        long seq = readI64LE(hdr, 5);
        int payloadLen = readI32LE(hdr, 13);
        if (payloadLen < 0 || payloadLen > AMDV_MAX_PAYLOAD_BYTES) {
            throw new IOException("AMDV payload length out of bounds: " + payloadLen);
        }
        byte[] payload = new byte[payloadLen];
        if (payloadLen > 0) {
            readFully(in, payload, 0, payloadLen);
        }
        return new Frame(kind, seq, payload);
    }

    /** Encodes a single AMDV v1 little-endian binary frame. */
    public static byte[] encodeFrame(int kind, long seq, byte[] payload) {
        if (kind < KIND_FULL_AMBC || kind > KIND_PING) {
            throw new IllegalArgumentException("invalid AMDV kind: " + kind);
        }
        byte[] body = (payload == null) ? new byte[0] : payload;
        if (body.length > AMDV_MAX_PAYLOAD_BYTES) {
            throw new IllegalArgumentException("AMDV payload exceeds 4 MiB");
        }
        byte[] out = new byte[AMDV_HEADER_BYTES + body.length];
        writeI32LE(out, 0, AMDV_MAGIC);
        out[4] = (byte) kind;
        writeI64LE(out, 5, seq);
        writeI32LE(out, 13, body.length);
        if (body.length > 0) {
            System.arraycopy(body, 0, out, AMDV_HEADER_BYTES, body.length);
        }
        return out;
    }

    /**
     * Renders or updates a non-destructive translucent dark-red diagnostic pill at
     * the top of the root FrameLayout without mutating the app's view hierarchy.
     */
    public static void attachErrorHud(FrameLayout root, String message) {
        if (root == null) {
            return;
        }
        String text = "AlienTouch Error: " + (message == null ? "" : message);
        View existing = root.findViewWithTag(HUD_TAG);
        if (existing instanceof TextView) {
            ((TextView) existing).setText(text);
            existing.bringToFront();
            return;
        }
        TextView hud = new TextView(root.getContext());
        hud.setTag(HUD_TAG);
        hud.setText(text);
        hud.setTextColor(Color.WHITE);
        hud.setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f);
        hud.setTypeface(Typeface.MONOSPACE);
        hud.setMaxLines(4);
        hud.setEllipsize(TextUtils.TruncateAt.END);
        int padH = dp(root, 14);
        int padV = dp(root, 10);
        hud.setPadding(padH, padV, padH, padV);

        GradientDrawable bg = new GradientDrawable();
        bg.setColor(Color.argb(232, 136, 20, 28));
        bg.setCornerRadius(dp(root, 12));
        bg.setStroke(dp(root, 1), Color.argb(220, 255, 138, 128));
        hud.setBackground(bg);
        hud.setElevation(dp(root, 12));
        hud.setClickable(false);
        hud.setFocusable(false);

        FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
            Gravity.TOP | Gravity.CENTER_HORIZONTAL);
        int side = dp(root, 12);
        lp.setMargins(side, dp(root, 36), side, 0);
        root.addView(hud, lp);
    }

    /** Removes the diagnostic HUD pill immediately without touching app views. */
    public static void clearErrorHud(FrameLayout root) {
        if (root == null) {
            return;
        }
        View existing = root.findViewWithTag(HUD_TAG);
        if (existing != null) {
            root.removeView(existing);
        }
    }

    private static int dp(View view, int value) {
        return Math.round(TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value,
            view.getResources().getDisplayMetrics()));
    }

    private static void readFully(InputStream in, byte[] buf, int off, int len) throws IOException {
        int remaining = len;
        int pos = off;
        while (remaining > 0) {
            int n = in.read(buf, pos, remaining);
            if (n < 0) {
                throw new EOFException("truncated AMDV frame");
            }
            pos += n;
            remaining -= n;
        }
    }

    private static int readI32LE(byte[] b, int off) {
        return (b[off] & 0xFF)
            | ((b[off + 1] & 0xFF) << 8)
            | ((b[off + 2] & 0xFF) << 16)
            | ((b[off + 3] & 0xFF) << 24);
    }

    private static long readI64LE(byte[] b, int off) {
        long lo = readI32LE(b, off) & 0xFFFFFFFFL;
        long hi = readI32LE(b, off + 4) & 0xFFFFFFFFL;
        return lo | (hi << 32);
    }

    private static void writeI32LE(byte[] b, int off, int v) {
        b[off] = (byte) (v & 0xFF);
        b[off + 1] = (byte) ((v >>> 8) & 0xFF);
        b[off + 2] = (byte) ((v >>> 16) & 0xFF);
        b[off + 3] = (byte) ((v >>> 24) & 0xFF);
    }

    private static void writeI64LE(byte[] b, int off, long v) {
        writeI32LE(b, off, (int) (v & 0xFFFFFFFFL));
        writeI32LE(b, off + 4, (int) (v >>> 32));
    }

    private static void closeQuietly(Socket sock) {
        if (sock != null) {
            try {
                sock.close();
            } catch (IOException ignored) {
                // Ignore close error on teardown.
            }
        }
    }
}
