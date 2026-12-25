package com.alien.touch.sdk;

import com.alien.touch.AlienViewBackend.MeasuredSize;

import java.nio.charset.StandardCharsets;
import java.util.Arrays;

/**
 * Bounded four-way cache keyed by the original text and primitive font/constraint fields, plus the package-private JNI
 * bridge to freestanding Typed Alien-S SDK leaves ({@code ext/touch/android/sdk/am_sdk_leaf_s.aln}). The SDK is
 * native-only (zero Java fallbacks, unlike {@code ext/touch/android/src/main/java/com/alien/touch/}).
 */
final class TextMeasureCache {
    private static final int WAYS = 4;
    private static final int BUCKETS = 256;
    private static final int CAPACITY = WAYS * BUCKETS;

    static final int NODE_WORDS = 36;
    static final int DIRTY_GROUP_CLIP = 1 << 9;
    static final int TCACHE_WORDS = 3328;

    static final int NS_KIND = 0;
    static final int NS_FLAGS = 1;
    static final int NS_CHROME_ROLE = 2;
    static final int NS_APP_Z = 17;
    static final int NS_SCALE_Q8 = 18;
    static final int NS_ANIM_DUR = 22;
    static final int NS_ANIM_CURVE = 23;
    static final int NS_FRAME_W = 24;
    static final int NS_FRAME_H = 25;
    static final int NS_SHEET_DETENT = 27;
    static final int NS_A11Y_TRAITS = 31;

    static final long NF_HAS_RAD = 8L;
    static final long NF_HAS_APP_Z = 256L;
    static final long NF_HAS_INIT_FRAME = 512L;
    static final long NF_HAS_ANIM_TARGET = 1024L;
    static final long NF_HAS_NAV_TRANS = 2048L;
    static final long NF_ENABLED = 4096L;
    static final long NF_HAS_BOUND_TAP = 8192L;
    static final long NF_HAS_BOUND_TOGGLE = 16384L;
    static final long NF_HAS_IMAGE_FIT = 32768L;
    static final long NF_BG_DIRTY = 65536L;
    static final long NF_REFRESHING = 131072L;
    static final long NF_HAS_SYNTH_CHILD = 262144L;
    static final long NF_HAS_BUNDLED_ASSET = 524288L;
    static final long NF_IMAGE_DIRTY = 1048576L;
    static final long NF_IMAGE_PINNED = 2097152L;
    static final long NF_NATIVE_MOUNTED = 4194304L;

    /* AlienScrollView host state words (am_sdk_s_scroll_host_op documents the full 14-word layout). */
    static final int SCROLL_WORDS = 14;
    static final int SS_FLAGS = 0;
    static final int SS_GEN = 1;
    static final int SS_COMMITTED_Y = 6;
    static final int SS_LAST_Y = 11;
    static final long SF_LAZY = 1L;
    static final long SF_LAST_TIME = 32L;
    static final long SF_PENDING_PHYS = 64L;

    /* NodeRecord.binds (am_sdk_s_gesture_op): [0..4] touch FSM, then (handler, view epoch) at these words. */
    static final int BIND_WORDS = 13;
    static final int B_LONG_PRESS = 5;
    static final int B_SWIPE = 7;
    static final int B_REFRESH = 9;
    static final int B_DISMISS = 11;

    static {
        loadNative();
        // Probe IMAGE_FIT on scratch state: require both valid (256) and apply-fit (128) before using this DSO.
        if (styleOp(new long[NODE_WORDS], 18, 1, 1f, new long[2]) != 384) {
            throw new UnsatisfiedLinkError("Incompatible SDK style plan");
        }
        // INPUT_TYPE default preserves multiline: require the valid bit, action 16 and exact payload.
        if (scalarOp(6, 9, 30, 0, 131072, 0) != (272L << 32 | 131073L)) {
            throw new UnsatisfiedLinkError("Incompatible SDK text plan");
        }
        // A lone swipe installs touch; the checked timer must tag even an unarmed reply.
        long[] binds = new long[BIND_WORDS];
        if (gestureOp(binds, 6, 11, 1, 1, 0, 1, null) != 258 || gestureOp(binds, 8, 0, 0, 0, 0, 0, null) != 256) {
            throw new UnsatisfiedLinkError("Incompatible SDK bind plan");
        }
        long[] group = new long[NODE_WORDS];
        group[NS_FLAGS] = NF_HAS_RAD;
        group[9] = Float.floatToRawIntBits(1f);
        if (gestureOp(binds, 6, 18, 1, 1, 0, 1, null) != 266
                || imgAssetOp(utf8("folder/name"), 4, 0, 0, 0, null) != 1
                || bgClipPlan(group, DIRTY_GROUP_CLIP, 1, new long[5]) != 1) {
            throw new UnsatisfiedLinkError("Incompatible SDK native, asset or clip plan");
        }
        // A nested active tab must prune its subtree, not restore it or return an untagged zero.
        if (scalarOp(6, 10, 2, 4, 0, 0) != 256) {
            throw new UnsatisfiedLinkError("Incompatible SDK chrome walk");
        }
        if (poolTypoOp(new long[10], 17, 1, 1, 1) != 274 || scalarOp(6, 11, 15, 0, 0, 0) != 257) {
            throw new UnsatisfiedLinkError("Incompatible SDK pool plan");
        }
        if (poolTypoOp(new long[13], 18, 0, 0, 0) != 0x400200) {
            throw new UnsatisfiedLinkError("Incompatible SDK animation plan");
        }
        if (scalarOp(6, 13, 3, 0, 0, 0) != 258) {
            throw new UnsatisfiedLinkError("Incompatible SDK decoration plan");
        }
    }

    @SuppressWarnings("restricted")
    private static void loadNative() {
        String explicit = System.getProperty("alien.sdk.leaf.lib");
        if (explicit != null && !explicit.isEmpty()) {
            System.load(explicit);
            return;
        }
        try {
            // If the host already loaded the full SDK DSO (e.g. via AlienJniBridge.loadLibraryPath),
            // JNI symbols are already bound to this ClassLoader; skip redundant System.loadLibrary.
            chromeRoleId("");
            return;
        } catch (UnsatisfiedLinkError ignored) {
            // Not yet loaded into this ClassLoader; fall through to standard SDK library lookup.
        }
        System.loadLibrary("alien_touch_jni");
    }

    static native boolean isSimpleLtr(String s);

    static native int chromeRoleId(String role);

    static native long scalarOp(int fn, long a0, long a1, long a2, long a3, long a4);

    static native int stateOp(int fn, long[] st, long a0, long a1, long a2, long a3,
                              long a4, long a5, long[] out);

    static native int planOp(int fn, int op, long a0, long a1, long a2, long a3,
                             long a4, long a5, long a6, long a7, long[] out);

    static native int modalDiff(long[] prev, int prevN, long[] curr, int currN,
                                int targetHasNavTrans, long activeRoot, long[] out);

    static native int imgAssetOp(byte[] data, int op, int a0, int a1, int a2, long[] out);

    static native int xformApply(float tx, float ty, float rot, float sc, float cx, float cy,
                                 float crot, float csx, float csy, int dirty);

    static native int compositorPlan(long[] st, float density, float cx, float cy, float crot,
                                     float csx, float csy, int inFlags, long[] out);

    static native int viewportOp(long[] vp, int op, int w, int h, int flags, float density, long[] out);

    static native int childFramePlan(int x, int y, int w, int h, int lpX, int lpY, int lpW, int lpH,
                                     int measW, int measH, int boundsW, int boundsH, int flags);

    static native int benchStats(long[] samples, int n, long[] out);

    static native int scrollHostOp(long[] ss, int op, long a0, long a1, long a2, long a3, long a4, long a5,
                                   long a6, long a7, long a8, float density, long[] out);

    static long scalarPlan(int op, long a0, long a1, float density) {
        return scalarOp(6, op, a0, a1, Float.floatToRawIntBits(density), 0);
    }

    static long colorMathOp(int op, long a0, long a1) {
        return scalarOp(2, op, a0, a1, 0, 0);
    }

    static float animEaseF32(int curve, float u) {
        int bits = (int) scalarOp(4, curve, Float.floatToRawIntBits(u), 0, 0, 0);
        return Float.intBitsToFloat(bits);
    }

    static int nodeReset(long[] st, int kind) {
        return stateOp(1, st, kind, 0, 0, 0, 0, 0, null);
    }

    static int chromeApply(long[] st, int roleId, int isDark, float density, long[] out) {
        return stateOp(2, st, roleId, isDark, Float.floatToRawIntBits(density), 0, 0, 0, out);
    }

    static int bgClipPlan(long[] st, int dirty, int inFlags, long[] out) {
        return stateOp(3, st, dirty, inFlags, 0, 0, 0, 0, out);
    }

    /** Tag raw density bits for style dispatch; bit 8 validates the returned host actions even on dedup. */
    static int styleOp(long[] st, int propId, int val, float density, long[] out) {
        long tagged = 0x100000000L | Integer.toUnsignedLong(Float.floatToRawIntBits(density));
        return stateOp(4, st, propId, val, tagged, 0, 0, 0, out);
    }

    static int propIntOp(long[] st, int propId, int val, int extra, long[] out) {
        return stateOp(4, st, propId, val, extra, 0, 0, 0, out);
    }

    static int xformOp(long[] st, int op, int a0, int a1, int a2, int a3, int a4, long[] out) {
        return stateOp(5, st, op, a0, a1, a2, a3, a4, out);
    }

    static int poolTypoOp(long[] buf, int op, int idx, int a0, int a1) {
        return stateOp(6, buf, op, idx, a0, a1, 0, 0, null);
    }

    /** Live: reset 0, bind 6, checked motion 7 and timer 8. Raw FSM ops 1..5 keep their original ABI. */
    static int gestureOp(long[] g, int op, long a0, long a1, long a2, long a3, long a4, long[] out) {
        return stateOp(7, g, op, a0, a1, a2, a3, a4, out);
    }

    static int clipPlan(long[] st, int value, int outlineDirty) {
        return stateOp(8, st, value, outlineDirty, 0, 0, 0, 0, null);
    }

    /** am_sdk_s_asset_op: bundled-asset buckets + image flags / commit marks (op 0..11, density: op 6 only). */
    static int assetOp(long[] st, int op, int a0, int a1, float density) {
        return stateOp(9, st, op, a0, a1, Float.floatToRawIntBits(density), 0, 0, null);
    }

    /** am_sdk_s_alpha_plan: b0 cancel, b1 setAlpha, b2 animate for out[0] ms; bits 3.. = new dirty flags. */
    static int alphaPlan(long[] st, float target, float current, int flags, int dirty, long[] out) {
        return stateOp(10, st, Float.floatToRawIntBits(target), Float.floatToRawIntBits(current), flags, dirty, 0, 0,
            out);
    }

    /** am_sdk_s_text_rev_op on TextFieldState.rev: 0..2 (text, rev) pairing, 3 bind, 4 PROP_ENABLED, 5 IME action. */
    static int textRevOp(long[] tr, int op, long a0, long a1, long a2) {
        return stateOp(11, tr, op, a0, a1, a2, 0, 0, null);
    }

    static int surfaceOp(long[] sf, int op, int w, int h, long base, long origin) {
        return stateOp(12, sf, op, w, h, base, origin, 0, null);
    }

    static int layoutOp(int op, long a0, long a1, long a2, long a3,
                        long a4, long a5, long a6, long a7, long[] out) {
        return planOp(1, op, a0, a1, a2, a3, a4, a5, a6, a7, out);
    }

    static int modalGeom(int op, long a0, long a1, long a2, long a3, long[] out) {
        return planOp(2, op, a0, a1, a2, a3, 0, 0, 0, 0, out);
    }

    static byte[] utf8(String s) {
        return (s != null) ? s.getBytes(StandardCharsets.UTF_8) : null;
    }

    private final long[] state = new long[TCACHE_WORDS];
    private final String[] texts = new String[CAPACITY];
    private final MeasuredSize[] sizes = new MeasuredSize[CAPACITY];

    /** One-line {@code measureText} gate: printable ASCII, {@code 0xA0..0x024F} but not soft hyphen {@code 0x00AD}, and
     * punctuation {@code 0x2010..0x2027} (stops before U+2028/U+2029 and bidi U+202A..U+202E). Null is not simple. */
    static boolean isSimpleSingleLineLtr(String s) {
        return (s != null) && isSimpleLtr(s);
    }

    static int hash(int fontId, int sizeAndWeight, int width, int maxLines, String text) {
        return (int) scalarOp(0, fontId, sizeAndWeight, width, maxLines, text.hashCode());
    }

    MeasuredSize get(int hash, int fontId, int sizeAndWeight, int width, int maxLines, String text) {
        int mask = stateOp(0, state, 0, hash, fontId, sizeAndWeight, width, maxLines, null);
        if (mask <= 0) {
            return null;
        }
        int start = (hash & (BUCKETS - 1)) * WAYS;
        for (int w = 0; w < WAYS; w++) {
            if ((mask & (1 << w)) == 0) {
                continue;
            }
            String cached = texts[start + w];
            if (cached != null && (cached == text || text.equals(cached))) {
                return sizes[start + w];
            }
        }
        return null;
    }

    /** Round-robin replacement within the bucket keeps even adversarial lookups bounded. */
    void put(int hash, int fontId, int sizeAndWeight, int width, int maxLines,
             String text, MeasuredSize size) {
        int slot = stateOp(0, state, 1, hash, fontId, sizeAndWeight, width, maxLines, null);
        if (slot >= 0) {
            texts[slot] = text;
            sizes[slot] = size;
        }
    }

    void clear() {
        Arrays.fill(state, 0L);
        Arrays.fill(texts, null);
        Arrays.fill(sizes, null);
    }
}
