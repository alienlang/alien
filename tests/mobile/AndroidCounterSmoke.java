package com.alien.mobile;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Paths;

/** Exercises the Android C bridge on a desktop JVM, not ART or android.view. */
public final class AndroidCounterSmoke {
    private static void check(boolean success, String label) {
        if (!success) throw new AssertionError(label);
    }

    private static ByteBuffer little(byte[] data) {
        return ByteBuffer.wrap(data).order(ByteOrder.LITTLE_ENDIAN);
    }

    private static int u16(ByteBuffer b) {
        return Short.toUnsignedInt(b.getShort());
    }

    private static void magic(ByteBuffer b, String expected) {
        byte[] bytes = new byte[4];
        b.get(bytes);
        check(expected.equals(new String(bytes, StandardCharsets.US_ASCII)), "expected " + expected);
        check(u16(b) == 1, "wire version");
    }

    private static byte[] events(int count, int epoch, int button) {
        boolean tap = count > 0;
        ByteBuffer b = little(new byte[64]);
        b.put(new byte[]{'A', 'M', 'E', 'V'}).putShort((short) 1).putShort((short) 0);
        b.putInt(epoch).putInt(count).putInt(1);
        b.put((byte) (tap ? 2 : 1)).put((byte) 0).putShort((short) 0);
        b.putInt(tap ? button : 0).putInt(tap ? 1 : 0).putInt(count);
        b.putLong(tap ? 0L : 16L).putInt(tap ? 0 : 320 * 16).putInt(tap ? 0 : 640 * 16);
        b.putInt(tap ? epoch : 0).putInt(0).putInt(tap ? 0 : 1);
        check(!b.hasRemaining(), "AMEV extent");
        return b.array();
    }

    private static byte[] answer(AlienJniBridge.StepResponse request) {
        ByteBuffer q = little(request.payload);
        magic(q, "AMMQ");
        int round = u16(q);
        long token = q.getLong();
        int env = q.getInt();
        int n = q.getInt();
        check(token == request.pendingToken && Integer.toUnsignedLong(env) == request.measureEnvGen &&
              round == request.round && n > 0 && n <= 256,
              "AMMQ metadata");
        ByteBuffer r = little(new byte[24 + 12 * n]);
        r.put(new byte[]{'A', 'M', 'M', 'R'}).putShort((short) 1).putShort((short) round);
        r.putLong(token).putInt(env).putInt(n);
        for (int i = 0; i < n; ++i) {
            int id = q.getInt();
            q.getInt(); // font id and weight
            int size = q.getInt();
            q.getInt(); // width hint; this headless measurer does not wrap
            q.getShort(); // max lines
            byte[] utf8 = new byte[u16(q)];
            q.get(utf8);
            String text = new String(utf8, StandardCharsets.UTF_8);
            r.putInt(id).putInt(text.codePointCount(0, text.length()) * size / 2).putInt(size * 5 / 4);
        }
        check(!q.hasRemaining() && !r.hasRemaining(), "AMMQ/R extents");
        return r.array();
    }

    private static int checkPatch(byte[] patch, int n, int button) {
        ByteBuffer b = little(patch);
        magic(b, "AMBP");
        check(u16(b) == (n == 0 ? 1 : 0), "full reset flag");
        check(b.getInt() == 1 && b.getInt() == n + 1, "epoch/frame");
        int ops = b.getInt();
        boolean found = false;
        for (int i = 0; i < ops; ++i) {
            int op = Byte.toUnsignedInt(b.get());
            switch (op) {
                case 1: check(n == 0, "tap created a widget"); b.getInt(); b.get(); break;
                case 2: b.getInt(); break;
                case 3: check(b.get() == 0, "unexpected navigation"); break;
                case 7: check(n == 0, "tap reparented a widget"); b.position(b.position() + 12); break;
                case 8: b.position(b.position() + 10); break;
                case 9: {
                    b.getInt();
                    int prop = u16(b);
                    byte[] text = new byte[u16(b)];
                    b.get(text);
                    found |= prop == 100 && ("Count: " + n).equals(new String(text, StandardCharsets.UTF_8));
                    break;
                }
                case 11: {
                    int id = b.getInt();
                    int ev = Byte.toUnsignedInt(b.get());
                    int handler = b.getInt();
                    if (ev == 2 && handler == 1) button = id;
                    break;
                }
                case 12: b.position(b.position() + 20); break;
                default: throw new AssertionError("unexpected op in counter patch: " + op);
            }
        }
        check(found && !b.hasRemaining() && button != 0, "counter output or button missing at frame " + n);
        return button;
    }

    private static void checkMountedCounter(byte[] bytecode, int slabTier) {
        HeadlessAndroidBackend backend = new HeadlessAndroidBackend();
        try (AlienMobileHost host = (slabTier < 0)
                ? new AlienMobileHost(0, backend)
                : new AlienMobileHost(0, backend, slabTier)) {
            check(host.loadBytecode(bytecode) == 0, "Android host load");
            check(host.sendViewport(16, 320 * 16, 640 * 16, 0, 0) == 0, "Android host mount");
            HeadlessAndroidBackend.HeadlessNode root = backend.getNode(backend.getRootId());
            check(root != null && root.kind == AmProtocol.VIEW_VSTACK && root.children.size() == 2,
                  "Android host hierarchy");
            long label = root.children.get(0), button = root.children.get(1);
            for (int i = 0; i <= 12; ++i) {
                check(("Count: " + i).equals(backend.getNode(label).getText()), "Android host label at frame " + i);
                check(backend.getNodesView().size() == 3, "Android host remounted a widget");
                if (i < 12) check(backend.simulateTap(button), "Android host tap binding");
            }
            check(host.sendViewport(32, 320 * 16, 640 * 16, 0, 0) == 0, "Android display-scale change");
            check("Count: 12".equals(backend.getNode(label).getText()), "viewport change lost the counter");
        }
        check(backend.getNodesView().isEmpty(), "Android close left widgets mounted");
    }

    private static void checkCompactTierJni(byte[] bytecode) {
        int[] tiers = new int[] {
            AlienJniBridge.SLAB_TIER_COMPACT,
            AlienJniBridge.SLAB_TIER_FEED,
            99 /* unknown tier falls back to SLAB_TIER_MAX */
        };
        for (int tier : tiers) {
            long h = AlienJniBridge.nativeCreateWithTier(0, tier);
            check(h != 0, "nativeCreateWithTier failed for tier " + tier);
            try {
                check(AlienJniBridge.nativeLoadBytecode(h, bytecode) == 0,
                      "load counter bytecode on tier " + tier);
                int epoch = (int) AlienJniBridge.nativeCommittedViewEpoch(h);
                AlienJniBridge.StepResponse patch = AlienJniBridge.step(h, events(0, epoch, 0));
                for (int r = 0; patch.status == 1 && r < 16; ++r) {
                    patch = AlienJniBridge.provideMeasures(h, patch.pendingToken, answer(patch));
                }
                check(patch.status == 2 && patch.payload != null, "staged patch on tier " + tier);
                checkPatch(patch.payload, 0, 0);
                check(AlienJniBridge.nativeCommit(h, patch.pendingToken) == 0, "commit on tier " + tier);
            } finally {
                check(AlienJniBridge.nativeDestroy(h) == 0, "destroy on tier " + tier);
            }
        }
    }

    public static void main(String[] argv) throws Exception {
        check(argv.length == 1, "usage: AndroidCounterSmoke COUNTER.ambc");
        byte[] bytecode = Files.readAllBytes(Paths.get(argv[0]));
        AlienJniBridge.loadLibrary();
        long handle = AlienJniBridge.nativeCreate(0);
        check(handle != 0, "native create");
        try {
            check(AlienJniBridge.nativeLoadBytecode(handle, bytecode) == 0, "load counter bytecode");
            int button = 0;
            for (int i = 0; i <= 12; ++i) {
                int epoch = (int) AlienJniBridge.nativeCommittedViewEpoch(handle);
                AlienJniBridge.StepResponse patch = AlienJniBridge.step(handle, events(i, epoch, button));
                for (int r = 0; patch.status == 1 && r < 16; ++r) {
                    patch = AlienJniBridge.provideMeasures(handle, patch.pendingToken, answer(patch));
                }
                check(patch.status == 2 && patch.payload != null, "staged patch " + patch.status);
                button = checkPatch(patch.payload, i, button);
                check(AlienJniBridge.nativeCommit(handle, patch.pendingToken) == 0, "commit");
            }
        } finally {
            check(AlienJniBridge.nativeDestroy(handle) == 0, "destroy");
        }
        checkCompactTierJni(bytecode);
        checkMountedCounter(bytecode, -1);
        checkMountedCounter(bytecode, AlienJniBridge.SLAB_TIER_COMPACT);
        System.out.println("[PASS] Android JNI bridge and headless reconciler: boot and 12 taps (MAX + COMPACT/FEED tiers)");
    }
}
