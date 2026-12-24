package com.alien.touch.sdk;

import android.animation.Animator;
import android.animation.AnimatorListenerAdapter;
import android.animation.ValueAnimator;
import android.content.Context;
import android.content.res.ColorStateList;
import android.graphics.Color;
import android.graphics.drawable.ColorDrawable;
import android.graphics.drawable.GradientDrawable;
import android.os.Handler;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewOutlineProvider;
import android.view.accessibility.AccessibilityNodeInfo;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.ProgressBar;
import android.widget.TextView;

import com.alien.touch.AlienAccessibility;
import com.alien.touch.AlienGestureClassifier;
import com.alien.touch.AlienViewBackend;
import com.alien.touch.AmProtocol;
import com.alien.touch.sdk.AndroidViewTypes.NodeRecord;
import com.alien.touch.sdk.AndroidViewTypes.PooledButton;
import com.alien.touch.sdk.AndroidViewTypes.PooledTextView;
import com.alien.touch.sdk.AndroidViewTypes.RoundRectOutlineProvider;
import com.alien.touch.sdk.AndroidViewTypes.TextFieldState;

import java.util.IdentityHashMap;

import static com.alien.touch.sdk.TextMeasureCache.B_LONG_PRESS;
import static com.alien.touch.sdk.TextMeasureCache.B_REFRESH;
import static com.alien.touch.sdk.TextMeasureCache.B_SWIPE;
import static java.lang.Float.floatToRawIntBits;
import static java.lang.Float.intBitsToFloat;

/**
 * Package-private Material 3 chrome styling, background/clip, compositor transform
 * animation, accessibility, and Wave 3 gesture wiring for AndroidViewBackend.
 *
 * Pure Material 3 token tables, ownership rules, background/clip state planning,
 * transform coalescing, and spring/ease curves run in Typed Alien-S (`am_sdk_leaf_s.aln`)
 * for all 11 supported roles: chrome:root, chrome:nav, chrome:tabbar, chrome:tab_active,
 * chrome:card, chrome:chip, chrome:chip_active, chrome:action_btn, chrome:fab,
 * chrome:glass_pill, and chrome:heart_burst.
 */
final class AndroidViewChromeStyle {

    private AndroidViewChromeStyle() {}

    /**
     * Tint (mode 0: M3 color + tintList), restore (1: the record's fg, else black, and a null tint) or apply the app fg
     * (2) to one view; am_sdk_s_m3_tint_plan picks the setters from mode | b2 TextView, b3 ImageView, b4
     * PooledTextView, b5 PooledButton, b6 record, b7 icon, b8 app fg, b9 color filter, b10 tint == tintList, b11 M3
     * tint, b12 tint == plain fg.
     */
    static void m3ViewColor(View c, NodeRecord r, int color, ColorStateList tintList, int mode) {
        ImageView iv = (c instanceof ImageView) ? (ImageView) c : null;
        ColorStateList cur = (iv != null) ? iv.getImageTintList() : null;
        int fg = (mode != 1) ? color : (r != null && r.hasFgColor) ? r.fgColorArgb : Color.BLACK;
        int in = mode | (c instanceof TextView ? 4 : 0) | (iv != null ? 8 : 0)
            | (c instanceof PooledTextView ? 16 : 0) | (c instanceof PooledButton ? 32 : 0) | (r != null ? 64 : 0)
            | (r != null && r.isIcon ? 128 : 0) | (r != null && r.hasFgColor ? 256 : 0)
            | (iv != null && iv.getColorFilter() != null ? 512 : 0);
        int act = m3Plan(in, cur, tintList, fg);
        if ((act & 1) != 0) {
            /* The tint is read after clearColorFilter (a custom ImageView may reset it there): re-plan if it moved. */
            iv.clearColorFilter();
            if (iv.getImageTintList() != cur) act = m3Plan(in, iv.getImageTintList(), tintList, fg) & ~1;
        }
        if ((act & 2) != 0) {
            ColorStateList t = ((act & 4) != 0) ? ColorStateList.valueOf(fg) : tintList;
            if (r != null) AndroidViewTypes.setNodeImageTint(r, t);
            else iv.setImageTintList(t);
        }
        if ((act & 8) != 0) ((PooledButton) c).resetDefaultColor();
        if ((act & 16) != 0) AndroidViewTypes.applyTypo(c, 12, fg, 0f);
        if ((act & 32) != 0) ((TextView) c).setTextColor(fg);
    }

    /** am_sdk_s_m3_tint_plan over the view facts `in` plus the tint facts of `cur` (b10..b12). */
    private static int m3Plan(int in, ColorStateList cur, ColorStateList tintList, int fg) {
        return (int) TextMeasureCache.scalarOp(1, in | (cur == tintList ? 1024 : 0)
            | (cur == AndroidViewTypes.M3_TINT_DARK || cur == AndroidViewTypes.M3_TINT_LIGHT ? 2048 : 0)
            | (cur != null && !cur.isStateful() && cur.getDefaultColor() == fg ? 4096 : 0), 0, 0, 0, 0);
    }

    /** Modes: 0 publish, 1 restore root, 2 restore child. Actions: 0 prune, 1 tint snapshot, 2 restore live. */
    static int walkPlan(int mode, int role) {
        long plan = TextMeasureCache.scalarOp(6, 10, mode, role, 0, 0);
        if (plan != (mode == 0 ? 257 : 258) && (plan != 256 || mode == 1)) {
            throw new UnsatisfiedLinkError("Invalid SDK chrome walk");
        }
        return (int) plan - 256;
    }

    /** Restore the app-authored fgColorArgb (or default), skipping surviving nested tinted chrome. */
    static void clearM3ChildTints(View v, IdentityHashMap<View, NodeRecord> index) {
        walkChrome(v, 0, null, index, null, walkPlan(1, 0), null, 0L);
    }

    /** Inherit the plan through plain children; restores replan. Stops once owner is superseded. */
    static void walkChrome(View v, int color, ColorStateList tint, IdentityHashMap<View, NodeRecord> index,
                           IdentityHashMap<View, Boolean> visited, int action, NodeRecord owner, long seq) {
        if (action == 0 || v == null || (owner != null && owner.roleSeq != seq)
                || (visited != null && visited.put(v, Boolean.TRUE) != null)) {
            return;
        }
        if (v instanceof TextView || v instanceof ImageView) {
            m3ViewColor(v, index == null ? null : index.get(v), color, tint, action - 1);
        } else if (v instanceof ViewGroup) {
            ViewGroup group = (ViewGroup) v;
            int limit = action == 1 ? group.getChildCount() : -1;
            for (int i = 0; i < (limit < 0 ? group.getChildCount() : limit); i++) {
                View child = group.getChildAt(i);
                NodeRecord rec = action == 2 ? (index == null ? null : index.get(child)) : null;
                int next = rec == null || rec.chromeRoleId() == 0 ? action : walkPlan(2, rec.chromeRoleId());
                walkChrome(child, color, tint, index, visited, next, owner, seq);
            }
        }
    }

    static void restoreAppChromeProps(NodeRecord rec, int oldId) {
        if ((TextMeasureCache.chromeApply(rec.state, -1, oldId, 0f, new long[3]) & 16) == 0) return;
        View v = rec.view;
        boolean appZ = rec.hasFlag(TextMeasureCache.NF_HAS_APP_Z);
        v.setElevation(v instanceof PooledButton ? ((PooledButton) v).defaultElevation : 0f);
        if (appZ) v.setZ((float) rec.state[TextMeasureCache.NS_APP_Z]);
        updateZDirty(rec);
    }

    /**
     * Apply M3 chrome role styling via Typed Alien-S (8dp/16dp radii and 1dp/0.75dp outlines are derived
     * from density in float32/float64 math inside the leaf); returns true when background/clip needs flushing.
     */
    static boolean applyChromeRole(NodeRecord rec, int roleId, boolean isDarkSurface, long lightPlan, long darkPlan,
                                   float density, AndroidViewBackend host,
                                   IdentityHashMap<View, NodeRecord> viewIndex,
                                   IdentityHashMap<View, Boolean> visited) {
        long[] out = new long[3];
        int act = TextMeasureCache.chromeApply(rec.state, roleId, isDarkSurface ? 1 : 0, density, out);
        if ((act & 2) != 0) {
            host.applyThemePlan(out[2] != 0L, out[2] != 0L ? darkPlan : lightPlan);
        }
        if ((act & 4) != 0) {
            walkChrome(rec.view, (int) out[1], out[2] != 0L ? AndroidViewTypes.M3_TINT_DARK
                : AndroidViewTypes.M3_TINT_LIGHT, viewIndex, visited, 1, rec, rec.roleSeq);
        }
        if ((act & 8) != 0) {
            rec.view.setElevation((out[0] * 0.25f) * density);
            updateZDirty(rec);
        }
        return (act & 1) != 0;
    }

    static void updateZDirty(NodeRecord rec) {
        rec.setDirty(AndroidViewTypes.DIRTY_Z, AndroidViewTypes.zChanged(rec.view));
    }

    static void applyRoundedClip(NodeRecord rec, AndroidViewTypes.ViewPool pool) {
        ViewOutlineProvider existing = rec.view.getOutlineProvider();
        int inFlags = 1
            | (rec.view instanceof ImageView ? 4 : 0)
            | (existing instanceof RoundRectOutlineProvider ? 16 : 0);
        long[] out = rec.bgClipOut;
        int act = TextMeasureCache.bgClipPlan(rec.state, rec.dirtyFlags, inFlags, out);
        if (act == 0) {
            return;
        }
        rec.dirtyFlags = (int) out[0];
        float rad = Float.intBitsToFloat((int) out[1]);
        if (act == 1) {
            if (existing instanceof RoundRectOutlineProvider) {
                ((RoundRectOutlineProvider) existing).radius = rad;
                rec.view.invalidateOutline();
            } else {
                RoundRectOutlineProvider provider = (pool != null)
                    ? pool.obtainOutlineProvider(rad) : new RoundRectOutlineProvider(rad);
                rec.view.setOutlineProvider(provider);
            }
            rec.view.setClipToOutline(true);
        } else {
            if (act == 2 || act == 3) {
                rec.view.setOutlineProvider(act == 2 ? ViewOutlineProvider.BOUNDS : ViewOutlineProvider.BACKGROUND);
                rec.view.setClipToOutline(act == 2);
            }
            if (pool != null && existing instanceof RoundRectOutlineProvider) {
                pool.recycleOutlineProvider((RoundRectOutlineProvider) existing);
            }
        }
    }

    static void applyBackground(NodeRecord rec, AndroidViewTypes.ViewPool pool) {
        int inFlags = (rec.bgDrawable != null ? 2 : 0)
            | (rec.view instanceof ImageView ? 4 : 0)
            | ((rec.view instanceof PooledButton && ((PooledButton) rec.view).defaultBackground != null) ? 8 : 0);
        long[] out = rec.bgClipOut;
        int act = TextMeasureCache.bgClipPlan(rec.state, rec.dirtyFlags, inFlags, out);
        rec.dirtyFlags = (int) out[0];
        int bgColor = (int) out[1];
        float rad = Float.intBitsToFloat((int) out[2]);
        int bw = (int) out[3];
        int bc = (int) out[4];
        if (act == 1 || act == 2) {
            GradientDrawable old = rec.bgDrawable;
            rec.bgDrawable = null;
            /* Act 2 is the solid fast path (no radius or border): setBackgroundColor instead of GradientDrawable. */
            /* Never mutate a PooledButton's themed ColorDrawable defaultBackground in place. */
            Object defBg = rec.view instanceof PooledButton ? ((PooledButton) rec.view).defaultBackground : null;
            if (act == 1 || (defBg instanceof ColorDrawable && rec.view.getBackground() == defBg)) {
                rec.view.setBackground(null);
            }
            if (act == 2) rec.view.setBackgroundColor(bgColor);
            if (pool != null) pool.recycleBgDrawable(old);
        } else if (act == 3) {
            GradientDrawable d = rec.bgDrawable;
            boolean newlyBound = (d == null);
            if (newlyBound) {
                d = (pool != null) ? pool.obtainBgDrawable() : new GradientDrawable();
                rec.bgDrawable = d;
            }
            d.setColor(bgColor);
            d.setCornerRadius(rad);
            d.setStroke(bw, bc);
            if (newlyBound) {
                rec.view.setBackground(d);
            } else {
                rec.view.invalidate();
            }
        }
        applyRoundedClip(rec, pool);
    }

    static void applyEditTextValueSuppressed(EditText et, TextFieldState st, String target) {
        String current = et.getText().toString();
        if (target.equals(current)) {
            return;
        }
        long[] out = new long[2];
        /* planOp 3 runs the am_sdk_s_xform_op 1 selection clamp on a native scratch node (no Java node copy). */
        int atEnd = TextMeasureCache.planOp(3, 1, current.length(), et.getSelectionStart(), et.getSelectionEnd(),
            target.length(), 0L, 0L, 0L, 0L, out);
        final int ns = (int) out[0];
        final int ne = (int) out[1];
        final boolean prevSuppress = st.suppressCallback;
        st.suppressCallback = true;
        try {
            et.clearComposingText();
            et.setText(target);
            if (atEnd != 0) {
                et.setSelection(ns);
            } else {
                et.setSelection(ns, ne);
            }
        } finally {
            st.suppressCallback = prevSuppress;
        }
    }

    /**
     * Stage one half of a programmatic (text, rev) pair (op 0 = rev, 1 = text staged in st.pendingText); once paired,
     * am_sdk_s_text_rev_op rejects a stale (<) or echo (==) rev and applies a newer one as the watermark.
     */
    static void stageTextPair(EditText et, TextFieldState st, int op, long rev) {
        int r = TextMeasureCache.textRevOp(st.rev, op, rev, 0L, 0L);
        if (r <= 0) return;
        String incomingText = st.pendingText;
        st.pendingText = null;
        if (r != 2) return;
        st.committedText = incomingText;
        applyEditTextValueSuppressed(et, st, incomingText);
    }

    static void cancelAlphaAnimation(NodeRecord rec) {
        if (rec.alphaEndAction != null) {
            rec.alphaEndAction = null;
            rec.view.animate().cancel();
        }
    }

    static void cancelTransformAnimation(NodeRecord rec) {
        if (rec.transformAnimator != null) {
            rec.transformAnimator.cancel();
            rec.transformAnimator = null;
        }
        rec.setFlag(TextMeasureCache.NF_HAS_ANIM_TARGET, false);
    }

    /** Feedback and app transforms share cancellation and incarnation fences, independent of View.animate() alpha. */
    static void startFeedbackScale(NodeRecord rec, float fromScale, long durationMs) {
        if (rec == null || rec.view == null || !ValueAnimator.areAnimatorsEnabled()) return;
        cancelTransformAnimation(rec);
        runTransform(rec, fromScale, durationMs, null);
    }

    private static void runTransform(NodeRecord rec, float from, long duration, long[] init) {
        View v = rec.view;
        long inc = rec.incarnation;
        int curve = (int) rec.state[TextMeasureCache.NS_ANIM_CURVE];
        // Native writes only reach scratch, never the immutable starts and targets.
        long[] frame = init == null ? null : new long[13];
        ValueAnimator va = ValueAnimator.ofFloat(from, 1f);
        va.setDuration(duration);
        if (frame == null) {
            rec.dirtyFlags |= AndroidViewTypes.DIRTY_SCALE;
            AndroidViewTypes.setScale(v, from);
            va.setInterpolator(new android.view.animation.DecelerateInterpolator(1.6f));
        }
        va.addUpdateListener(anim -> {
            if (rec.transformAnimator != anim || rec.incarnation != inc || rec.view != v) return;
            float u = (Float) anim.getAnimatedValue();
            if (frame == null) {
                AndroidViewTypes.setScale(v, u);
                return;
            }
            System.arraycopy(init, 0, frame, 0, 8);
            float tx = v.getTranslationX(), ty = v.getTranslationY(), rot = v.getRotation();
            float sx = v.getScaleX(), sy = v.getScaleY();
            frame[8] = floatToRawIntBits(tx);
            frame[9] = floatToRawIntBits(ty);
            frame[10] = floatToRawIntBits(rot);
            frame[11] = floatToRawIntBits(sx);
            frame[12] = floatToRawIntBits(sy);
            int dirty = rec.dirtyFlags;
            int m = TextMeasureCache.poolTypoOp(frame, 18, curve, floatToRawIntBits(u), dirty);
            float x = intBitsToFloat((int) frame[8]), y = intBitsToFloat((int) frame[9]);
            float r = intBitsToFloat((int) frame[10]), s = intBitsToFloat((int) frame[11]);
            int next = (x != 0f ? AndroidViewTypes.DIRTY_TRANSLATE_X : 0)
                | (y != 0f ? AndroidViewTypes.DIRTY_TRANSLATE_Y : 0)
                | (r != 0f ? AndroidViewTypes.DIRTY_ROTATION : 0) | (s != 1f ? AndroidViewTypes.DIRTY_SCALE : 0);
            int moved = (tx != x ? 1 : 0) | (ty != y ? 2 : 0) | (rot != r ? 4 : 0) | (sx != s || sy != s ? 8 : 0);
            // Exact dirty bits and setters, before any write.
            if ((m & ~0x3fffff) != 0x400000 || ((m >>> 4) & 0x3ffff) != (dirty & ~0x3c | next)
                    || (m & 15) != ((dirty | next) >>> 2 & moved)
                    || ((frame[8] | frame[9] | frame[10] | frame[11]) >>> 32) != 0) {
                throw new UnsatisfiedLinkError("Invalid SDK animation frame");
            }
            setTransformValues(rec, m & 0x3fffff, x, y, r, s);
        });
        va.addListener(new AnimatorListenerAdapter() {
            @Override public void onAnimationCancel(Animator a) {
                if (frame == null && rec.transformAnimator == a) rec.transformAnimator = null;
            }
            @Override public void onAnimationEnd(Animator a) {
                if (rec.transformAnimator != a || rec.incarnation != inc || rec.view != v) return;
                rec.transformAnimator = null;
                if (frame != null) rec.setFlag(TextMeasureCache.NF_HAS_ANIM_TARGET, false);
                else rec.setDirty(AndroidViewTypes.DIRTY_SCALE, rec.state[TextMeasureCache.NS_SCALE_Q8] != 256L);
            }
        });
        rec.transformAnimator = va;
        va.start();
    }

    private static void setTransformValues(NodeRecord rec, int m, float tx, float ty, float rot, float sc) {
        View v = rec.view;
        if ((m & 1) != 0) v.setTranslationX(tx);
        if ((m & 2) != 0) v.setTranslationY(ty);
        if ((m & 4) != 0) v.setRotation(rot);
        if ((m & 8) != 0) AndroidViewTypes.setScale(v, sc);
        rec.dirtyFlags = m >>> 4;
    }

    static void applyCompositorTransform(final NodeRecord rec, float density) {
        final View v = rec.view;
        long[] xo = rec.xformOut;
        int inFlags = (rec.transformAnimator != null ? 1 : 0)
            | (ValueAnimator.areAnimatorsEnabled() ? 2 : 0)
            | (rec.dirtyFlags << 4);
        // One call plans targets [0..3], lazy pivot [4..5], setters and dirty bits, without allocating.
        int act = TextMeasureCache.compositorPlan(rec.state, density, v.getTranslationX(), v.getTranslationY(),
            v.getRotation(), v.getScaleX(), v.getScaleY(), inFlags, xo);
        // Snapshot: setters and cancel callbacks may reenter.
        float tx = intBitsToFloat((int) xo[0]), ty = intBitsToFloat((int) xo[1]);
        float rot = intBitsToFloat((int) xo[2]), sc = intBitsToFloat((int) xo[3]);
        if ((act & 1) != 0) {
            v.setPivotX(xo[4] * 0.5f);
            v.setPivotY(xo[5] * 0.5f);
            rec.dirtyFlags |= AndroidViewTypes.DIRTY_PIVOT;
        }
        if ((act & 2) != 0) cancelTransformAnimation(rec);
        if ((act & 4) != 0) setTransformValues(rec, act >>> 4, tx, ty, rot, sc);
        if ((act & 8) == 0) return;
        rec.setFlag(TextMeasureCache.NF_HAS_ANIM_TARGET, true);
        // Immutable starts [0..3] and targets [4..7].
        long[] init = {floatToRawIntBits(v.getTranslationX()), floatToRawIntBits(v.getTranslationY()),
            floatToRawIntBits(v.getRotation()), floatToRawIntBits(v.getScaleX()), floatToRawIntBits(tx),
            floatToRawIntBits(ty), floatToRawIntBits(rot), floatToRawIntBits(sc)};
        runTransform(rec, 0f, (int) rec.state[TextMeasureCache.NS_ANIM_DUR], init);
    }

    static void applyWave3Accessibility(int profile, NodeRecord rec) {
        if (profile != AmProtocol.PROFILE_WAVE3_V1 || rec == null) return;
        final AlienAccessibility.Semantics sem = AlienAccessibility.resolve(
            rec.kind, rec.a11yLabel, rec.a11yRole,
            (int) rec.state[TextMeasureCache.NS_A11Y_TRAITS],
            rec.hasFlag(TextMeasureCache.NF_ENABLED));
        View target = AndroidViewTypes.semanticView(rec);
        if (sem.hidden) {
            clearSemantics(rec.view);
            if (rec.scrollView != null) {
                clearSemantics(rec.scrollView);
                rec.scrollView.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS);
            }
            /* Hide the entire host (scroll container, overlay spinner, and descendants) in one step. */
            rec.view.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS);
            rec.setDirty(AndroidViewTypes.DIRTY_DESCRIPTION | AndroidViewTypes.DIRTY_A11Y_DELEGATE, false);
            rec.dirtyFlags |= AndroidViewTypes.DIRTY_A11Y_IMPORTANCE;
            return;
        }
        if (rec.scrollView != null) {
            /* Keep the FrameLayout overlay host transparent so TalkBack binds label/role to AlienScrollView. */
            clearSemantics(rec.view);
            rec.view.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        }
        boolean stop = AlienAccessibility.isAccessibilityStop(
            rec.kind, sem,
            rec.hasFlag(TextMeasureCache.NF_HAS_BOUND_TAP),
            rec.hasFlag(TextMeasureCache.NF_HAS_BOUND_TOGGLE));
        target.setImportantForAccessibility(stop
            ? View.IMPORTANT_FOR_ACCESSIBILITY_YES
            : View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        target.setContentDescription(sem.name);
        rec.setDirty(AndroidViewTypes.DIRTY_DESCRIPTION, sem.name != null);
        rec.dirtyFlags |= AndroidViewTypes.DIRTY_A11Y_IMPORTANCE | AndroidViewTypes.DIRTY_A11Y_DELEGATE;
        final String className = AlienAccessibility.androidClassNameFor(sem.role);
        target.setAccessibilityDelegate(new View.AccessibilityDelegate() {
            @Override
            public void onInitializeAccessibilityNodeInfo(View host, AccessibilityNodeInfo info) {
                super.onInitializeAccessibilityNodeInfo(host, info);
                if (sem.name != null) info.setContentDescription(sem.name);
                if (className != null) info.setClassName(className);
                info.setHeading(sem.heading);
                info.setSelected(sem.selected);
                info.setEnabled(sem.enabled);
            }
        });
    }

    private static void clearSemantics(View v) {
        v.setContentDescription(null);
        v.setAccessibilityDelegate(null);
    }

    static void cancelLongPress(Handler uiHandler, NodeRecord rec) {
        if (rec.pendingLongPressRunnable != null) {
            uiHandler.removeCallbacks(rec.pendingLongPressRunnable);
            rec.pendingLongPressRunnable = null;
        }
    }

    /** Is act legal for action (-1: timer) from g to scratch w? act = FSM bits | kind << 3. */
    private static boolean legalMotion(
        int action, int act, long facts, long sy, int pid, long time, long[] g, long[] w, long[] out) {
        if (action == MotionEvent.ACTION_DOWN) {
            return act == ((facts & 2) != 0 && g[B_LONG_PRESS] != 0 ? 3 : 1) && w[0] == pid && w[1] == time
                && w[2] == (int) w[2] && w[3] == (int) w[3] && w[4] == 0;
        }
        if (w[1] != g[1] || w[2] != g[2] || w[3] != g[3]) return false;
        if (action < 0) {
            boolean armed = g[B_LONG_PRESS] != 0 && (g[4] & 7) == 0 && g[0] != -1;
            return act == (armed ? 1 : 0) && w[0] == g[0] && w[4] == (armed ? 2 : g[4]);
        }
        if (action == MotionEvent.ACTION_CANCEL || action == MotionEvent.ACTION_POINTER_DOWN) {
            return act == 1 && w[0] == -1 && w[4] == (g[4] | 4);
        }
        if ((facts & 1) == 0) return act == 0 && w[0] == g[0] && w[4] == g[4];
        if (action != MotionEvent.ACTION_UP) return (act & ~1) == 0 && w[0] == g[0] && w[4] == (g[4] | act);
        if (w[0] != -1 || w[4] != g[4] && w[4] != (g[4] | 1)) return false;
        if ((g[4] & 2) != 0) return act == 5;
        if (act == 1 || (g[4] & 4) != 0 || (facts & 19) != 19) return act == 1;
        if (act == 9) return w[4] == 0 && g[B_LONG_PRESS] != 0;
        if (act == 25) return w[4] == 1 && g[B_REFRESH] != 0 && (facts & 8) == 0 && sy == 0
            && out[1] >= 1024 && out[1] <= 536870911;
        // A vertical scroll owner admits only LEFT / RIGHT swipes.
        return act == 17 && w[4] == 1 && g[B_SWIPE] != 0 && out[0] >= 1 && out[0] <= ((facts & 4) != 0 ? 2 : 4)
            && out[3] >= 1 && out[3] <= 500 && (out[1] + 536870912L | out[2] + 536870912L) >>> 30 == 0;
    }

    /** needTouch = a LONG_PRESS / SWIPE / REFRESH handler is bound; the FSM and classifier run in Typed Alien-S. */
    static void updateWave3GestureTouchListener(final long id, final NodeRecord rec, boolean needTouch,
                                                final AndroidViewBackend host) {
        final Handler uiHandler = host.uiHandler();
        cancelLongPress(uiHandler, rec);
        View touchTarget = AndroidViewTypes.semanticView(rec);
        if (!needTouch) {
            if (rec.gestureListener != null) {
                rec.gestureListener = null;
                touchTarget.setOnTouchListener(null);
            }
            return;
        }
        final long[] g = rec.binds;
        final long[] work = new long[g.length];
        final long[] out = new long[4];
        rec.gestureListener = new View.OnTouchListener() {
            @Override public boolean onTouch(View v, MotionEvent ev) {
                // A listener retained across unbind/destroy must not observe a reused record.
                if (rec.gestureListener != this) return false;
                AndroidViewTypes.AlienScrollView sv = rec.scrollView;
                int action = ev.getActionMasked();
                long facts = (long) floatToRawIntBits(host.getDensity()) << 32 | (long) ev.getPointerId(0) << 16
                    | action << 8 | 128 | (g[0] >= 0 && ev.findPointerIndex((int) g[0]) >= 0 ? 1 : 0)
                    | (rec.hasFlag(TextMeasureCache.NF_ENABLED) ? 2 : 0) | (sv != null ? 4 : 0)
                    | (rec.hasFlag(TextMeasureCache.NF_REFRESHING) ? 8 : 0) | (id != 0 ? 16 : 0);
                System.arraycopy(g, 0, work, 0, g.length);
                long sy = sv == null ? 0 : sv.ss[TextMeasureCache.SS_COMMITTED_Y];
                int act = TextMeasureCache.gestureOp(work, 4, ev.getEventTime(), floatToRawIntBits(ev.getRawX()),
                    floatToRawIntBits(ev.getRawY()), facts, sy, out) - 256;
                if (!legalMotion(action, act, facts, sy, ev.getPointerId(0), ev.getEventTime(), g, work, out)) {
                    throw new UnsatisfiedLinkError("Invalid SDK motion plan");
                }
                System.arraycopy(work, 0, g, 0, 5); // not handler/epochs
                if (act != 0) cancelLongPress(uiHandler, rec);
                if (act == 3) {
                    rec.pendingLongPressRunnable = new Runnable() {
                        @Override public void run() {
                            if (rec.pendingLongPressRunnable != this) return;
                            AlienViewBackend.LongPressListener lp = host.longPressListener();
                            if (lp == null || host.node(id) != rec) {
                                rec.pendingLongPressRunnable = null;
                                return;
                            }
                            System.arraycopy(g, 0, work, 0, g.length);
                            int fire = TextMeasureCache.gestureOp(work, 5, 0, 0, 0, 0, 0, null);
                            if (!legalMotion(-1, fire, 0, 0, 0, 0, g, work, null)) {
                                throw new UnsatisfiedLinkError("Invalid SDK timer plan");
                            }
                            rec.pendingLongPressRunnable = null; // only after validation
                            if (fire == 0) return;
                            g[4] = work[4];
                            lp.onLongPress(id, g[B_LONG_PRESS], g[B_LONG_PRESS + 1]);
                        }
                    };
                    uiHandler.postDelayed(rec.pendingLongPressRunnable, AlienGestureClassifier.LONG_PRESS_MIN_MS);
                } else if (act == 9 && host.longPressListener() != null) {
                    host.longPressListener().onLongPress(id, g[B_LONG_PRESS], g[B_LONG_PRESS + 1]);
                    return true;
                } else if (act == 17 && host.swipeListener() != null) {
                    host.swipeListener().onSwipe(id, g[B_SWIPE], (int) out[0], (int) out[1], (int) out[2],
                        (int) out[3], g[B_SWIPE + 1]);
                    return true;
                } else if (act == 25 && host.refreshListener() != null) {
                    host.refreshListener().onRefresh(id, g[B_REFRESH], (int) out[1], g[B_REFRESH + 1]);
                    return true;
                }
                return act == 5;
            }
        };
        touchTarget.setOnTouchListener(rec.gestureListener);
    }

    static void updateRefreshSpinner(Context context, NodeRecord rec, int spinnerSizePx) {
        if (rec == null || rec.scrollView == null || !(rec.view instanceof FrameLayout)) return;
        FrameLayout host = (FrameLayout) rec.view;
        if (rec.hasFlag(TextMeasureCache.NF_REFRESHING)) {
            if (rec.refreshSpinner == null) {
                ProgressBar pb = new ProgressBar(context);
                pb.setIndeterminate(true);
                FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(spinnerSizePx, spinnerSizePx,
                    Gravity.TOP | Gravity.CENTER_HORIZONTAL);
                host.addView(pb, lp);
                rec.refreshSpinner = pb;
            }
            rec.refreshSpinner.setVisibility(View.VISIBLE);
        } else if (rec.refreshSpinner != null) {
            rec.refreshSpinner.setVisibility(View.GONE);
        }
    }
}
