package com.alien.touch;

import static com.alien.touch.AlienJniBridge.*;
import static com.alien.touch.AndroidPulseFeedSmoke.*;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Paths;

/** Exercises the Android C bridge on a desktop JVM, not ART or android.view. */
public final class AndroidCounterSmoke {
    private static ByteBuffer little(byte[] data) { return ByteBuffer.wrap(data).order(ByteOrder.LITTLE_ENDIAN); }
    private static int u16(ByteBuffer b) { return Short.toUnsignedInt(b.getShort()); }

    private static void magic(ByteBuffer b, String expected) {
        byte[] bytes = new byte[4]; b.get(bytes);
        check(expected.equals(new String(bytes, StandardCharsets.US_ASCII)) && u16(b) == 1, "hdr " + expected);
    }

    private static byte[] events(int count, int epoch, int button) {
        boolean tap = count > 0;
        ByteBuffer b = little(new byte[64]);
        b.put(new byte[]{'A', 'M', 'E', 'V'}).putShort((short) 1).putShort((short) 0)
         .putInt(epoch).putInt(count).putInt(1)
         .put((byte) (tap ? 2 : 1)).put((byte) 0).putShort((short) 0)
         .putInt(tap ? button : 0).putInt(tap ? 1 : 0).putInt(count)
         .putLong(tap ? 0L : 16L).putInt(tap ? 0 : 320 * 16).putInt(tap ? 0 : 640 * 16)
         .putInt(tap ? epoch : 0).putInt(0).putInt(tap ? 0 : 1);
        check(!b.hasRemaining(), "AMEV extent");
        return b.array();
    }

    private static byte[] answer(StepResponse req) {
        ByteBuffer q = little(req.payload); magic(q, "AMMQ");
        int round = u16(q); long token = q.getLong(); int env = q.getInt(), n = q.getInt();
        check(token == req.pendingToken && Integer.toUnsignedLong(env) == req.measureEnvGen
            && round == req.round && n > 0 && n <= 256, "AMMQ metadata");
        ByteBuffer r = little(new byte[24 + 12 * n]);
        r.put(new byte[]{'A', 'M', 'M', 'R'}).putShort((short) 1).putShort((short) round)
         .putLong(token).putInt(env).putInt(n);
        for (int i = 0; i < n; ++i) {
            int id = q.getInt(); q.getInt(); int size = q.getInt(); q.getInt(); q.getShort();
            byte[] utf8 = new byte[u16(q)]; q.get(utf8);
            String text = new String(utf8, StandardCharsets.UTF_8);
            r.putInt(id).putInt(text.codePointCount(0, text.length()) * size / 2).putInt(size * 5 / 4);
        }
        check(!q.hasRemaining() && !r.hasRemaining(), "AMMQ/R extents");
        return r.array();
    }

    private static int checkPatch(byte[] patch, int n, int button) {
        ByteBuffer b = little(patch); magic(b, "AMBP");
        check(u16(b) == (n == 0 ? 1 : 0) && b.getInt() == 1 && b.getInt() == n + 1, "AMBP header");
        int ops = b.getInt(); boolean found = false;
        for (int i = 0; i < ops; ++i) {
            int op = Byte.toUnsignedInt(b.get());
            switch (op) {
                case 1: check(n == 0, "tap created widget"); b.getInt(); b.get(); break;
                case 2: b.getInt(); break;
                case 3: check(b.get() == 0, "unexpected nav"); break;
                case 7: check(n == 0, "tap reparented widget"); b.position(b.position() + 12); break;
                case 8: b.position(b.position() + 10); break;
                case 9: {
                    b.getInt(); int prop = u16(b); byte[] text = new byte[u16(b)]; b.get(text);
                    found |= prop == 100 && ("Count: " + n).equals(new String(text, StandardCharsets.UTF_8));
                    break;
                }
                case 11: {
                    int id = b.getInt(), ev = Byte.toUnsignedInt(b.get()), handler = b.getInt();
                    if (ev == 2 && handler == 1) button = id;
                    break;
                }
                case 12: b.position(b.position() + 20); break;
                default: throw new AssertionError("unexpected op in counter patch: " + op);
            }
        }
        check(found && !b.hasRemaining() && button != 0, "counter output/button missing @" + n);
        return button;
    }

    private static int stepAndCommit(long h, int n, int button, String tag) {
        int epoch = (int) nativeCommittedViewEpoch(h);
        StepResponse patch = step(h, events(n, epoch, button));
        for (int r = 0; patch.status == 1 && r < 16; ++r) patch = provideMeasures(h, patch.pendingToken, answer(patch));
        check(patch.status == 2 && patch.payload != null, "staged patch " + tag + " st=" + patch.status);
        button = checkPatch(patch.payload, n, button);
        check(nativeCommit(h, patch.pendingToken) == 0, "commit " + tag);
        return button;
    }

    public static void main(String[] argv) throws Exception {
        check(argv.length == 1, "usage: AndroidCounterSmoke COUNTER.ambc");
        byte[] bytecode = Files.readAllBytes(Paths.get(argv[0]));
        loadLibrary();
        long handle = nativeCreate(0); check(handle != 0, "native create");
        try {
            check(nativeLoadBytecode(handle, bytecode) == 0, "load counter bytecode");
            int button = 0;
            for (int i = 0; i <= 12; ++i) button = stepAndCommit(handle, i, button, "frame " + i);
        } finally { check(nativeDestroy(handle) == 0, "destroy"); }
        for (int tier : new int[]{SLAB_TIER_COMPACT, SLAB_TIER_FEED, 99}) {
            long h = nativeCreateWithTier(0, tier); check(h != 0, "create tier " + tier);
            try {
                check(nativeLoadBytecode(h, bytecode) == 0, "load tier " + tier);
                stepAndCommit(h, 0, 0, "tier " + tier);
            } finally { check(nativeDestroy(h) == 0, "destroy tier " + tier); }
        }
        verifyMountedCounter(bytecode, -1, true);
        verifyMountedCounter(bytecode, SLAB_TIER_COMPACT, true);
        System.out.println("[PASS] Android JNI bridge and headless reconciler: boot and 12 taps (MAX + COMPACT/FEED tiers)");
    }
}
