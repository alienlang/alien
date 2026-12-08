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
import java.io.IOException;
import java.io.InputStream;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.nio.charset.StandardCharsets;

/**
 * Dev-only persistent AMDV v1 TCP push client for Android over adb reverse.
 * Reads little-endian 17-byte AMDV frames on a background thread and dispatches
 * payloads onto the Android main Looper without polling.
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

    private static final String LOOPBACK_HOST = "127.0.0.1";
    private static final String HUD_TAG = "alien_dev_error_hud";
    private static final int CONNECT_TIMEOUT_MS = 1500;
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
            if (rc == AmProtocol.AM_OK) {
                lastAmbc = ambc;
                clearErrorHud(hudRoot);
            } else {
                attachErrorHud(hudRoot, what + " seq " + seq + " failed (rc=" + rc + ")");
            }
        }

        @Override
        public void onFullAmbc(long seq, byte[] ambc) {
            finish(seq, ambc, host.hotReloadLive(ambc, flags), "reload");
        }

        @Override
        public void onDeltaAmdp(long seq, byte[] amdp) {
            byte[] base = lastAmbc;
            byte[] ambc = base == null ? null : AlienTouchHost.applyDeltaAmdp(base, amdp);
            if (ambc == null) {
                attachErrorHud(hudRoot, "delta seq " + seq + " does not apply to the current AMBC");
                return;
            }
            finish(seq, ambc, host.hotReloadLive(ambc, flags), "delta reload");
        }

        @Override
        public void onDiagError(long seq, String message) {
            attachErrorHud(hudRoot, message);
        }

        @Override
        public void onReplayAmbc(long seq, byte[] ambc) {
            finish(seq, ambc, dispatchReplay(host, ambc, flags), "gesture replay");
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

    private final int port;
    private final Listener listener;
    private final Handler mainHandler;
    private final Object lock = new Object();

    private Thread worker;
    private Socket activeSocket;
    private volatile boolean closed = false;

    public AlienDevPushClient(int port, Listener listener) {
        this(port, listener, new Handler(Looper.getMainLooper()));
    }

    public AlienDevPushClient(int port, Listener listener, Handler dispatchHandler) {
        if (port <= 0 || port > 65535) {
            throw new IllegalArgumentException("invalid port: " + port);
        }
        if (listener == null) {
            throw new IllegalArgumentException("listener must not be null");
        }
        if (dispatchHandler == null) {
            throw new IllegalArgumentException("dispatchHandler must not be null");
        }
        this.port = port;
        this.listener = listener;
        this.mainHandler = dispatchHandler;
    }

    /** Starts the background receive and auto-reconnect loop. */
    public void start() {
        synchronized (lock) {
            if (closed || worker != null) {
                return;
            }
            worker = new Thread(new Runnable() {
                @Override
                public void run() {
                    runLoop();
                }
            }, "alien-dev-push-" + port);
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
            if (closed) {
                return;
            }
            closed = true;
            toClose = activeSocket;
            activeSocket = null;
            toJoin = worker;
            lock.notifyAll();
        }
        closeQuietly(toClose);
        if (toJoin != null) {
            toJoin.interrupt();
            if (toJoin != Thread.currentThread()) {
                try {
                    toJoin.join(1500L);
                } catch (InterruptedException ignored) {
                    Thread.currentThread().interrupt();
                }
            }
        }
    }

    private void runLoop() {
        int backoffMs = INITIAL_BACKOFF_MS;
        while (!closed) {
            Socket sock = null;
            try {
                sock = new Socket();
                synchronized (lock) {
                    if (closed) {
                        closeQuietly(sock);
                        return;
                    }
                    activeSocket = sock;
                }
                sock.connect(new InetSocketAddress(LOOPBACK_HOST, port), CONNECT_TIMEOUT_MS);
                sock.setTcpNoDelay(true);
                backoffMs = INITIAL_BACKOFF_MS;
                InputStream in = new BufferedInputStream(sock.getInputStream(), 8192);
                while (!closed) {
                    Frame frame = readFrame(in);
                    if (frame == null) {
                        break;
                    }
                    dispatchFrame(frame);
                }
            } catch (IOException ignored) {
                // Reconnect with bounded backoff while client remains open.
            } finally {
                synchronized (lock) {
                    if (activeSocket == sock) {
                        activeSocket = null;
                    }
                }
                closeQuietly(sock);
            }
            if (closed) {
                break;
            }
            synchronized (lock) {
                if (closed) {
                    break;
                }
                try {
                    lock.wait(backoffMs);
                } catch (InterruptedException ignored) {
                    if (closed) {
                        break;
                    }
                }
            }
            backoffMs = Math.min(backoffMs * 2, MAX_BACKOFF_MS);
        }
    }

    private void dispatchFrame(final Frame frame) {
        if (frame.kind == KIND_PING || closed) {
            return;
        }
        mainHandler.post(new Runnable() {
            @Override
            public void run() {
                if (closed) {
                    return;
                }
                switch (frame.kind) {
                    case KIND_FULL_AMBC:
                        listener.onFullAmbc(frame.seq, frame.payload);
                        break;
                    case KIND_DELTA_AMDP:
                        listener.onDeltaAmdp(frame.seq, frame.payload);
                        break;
                    case KIND_DIAG_ERR:
                        listener.onDiagError(
                            frame.seq,
                            new String(frame.payload, StandardCharsets.UTF_8));
                        break;
                    case KIND_REPLAY_AMBC:
                        listener.onReplayAmbc(frame.seq, frame.payload);
                        break;
                    default:
                        break;
                }
            }
        });
    }

    /**
     * Reads one AMDV v1 frame from the stream, returning null on clean EOF
     * before the first header byte.
     */
    public static Frame readFrame(InputStream in) throws IOException {
        byte[] hdr = new byte[AMDV_HEADER_BYTES];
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
