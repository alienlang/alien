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

    interface ThemeSyncCallback {
        void onRootTheme(boolean dark);
    }

    interface GestureHost {
        int pxToQ4(int px);
        Handler uiHandler();
        AmProtocol.LongObjMap<NodeRecord> nodes();
        AlienViewBackend.LongPressListener longPressListener();
        AlienViewBackend.SwipeListener swipeListener();
        AlienViewBackend.RefreshListener refreshListener();
    }

    private static NodeRecord findRecordByView(IdentityHashMap<View, NodeRecord> viewIndex, View target) {
        if (viewIndex == null || target == null) {
            return null;
        }
        return viewIndex.get(target);
    }

    private static void tintM3View(View c, int color, ColorStateList tintList,
                                   IdentityHashMap<View, NodeRecord> viewIndex) {
        if (c instanceof PooledTextView) {
            ((PooledTextView) c).applyColor(color);
        } else if (c instanceof PooledButton) {
            ((PooledButton) c).applyColor(color);
        } else if (c instanceof TextView) {
            TextView tv = (TextView) c;
            ColorStateList cur = tv.getTextColors();
            /* Replace stateful ColorStateLists too so enabled/pressed states cannot override the M3 tint. */
            if (cur == null || cur.isStateful() || cur.getDefaultColor() != color) {
                tv.setTextColor(color);
            }
        } else if (c instanceof ImageView) {
            NodeRecord childRec = findRecordByView(viewIndex, c);
            if (childRec == null || childRec.isIcon) {
                ImageView iv = (ImageView) c;
                if (iv.getColorFilter() != null) {
                    iv.clearColorFilter();
                }
                if (iv.getImageTintList() != tintList) {
                    if (childRec != null) {
                        AndroidViewTypes.setNodeImageTint(childRec, tintList);
                    } else {
                        iv.setImageTintList(tintList);
                    }
                }
            }
        }
    }

    private static IdentityHashMap<View, NodeRecord> indexNodesByView(AmProtocol.LongObjMap<NodeRecord> nodes) {
        IdentityHashMap<View, NodeRecord> index = new IdentityHashMap<View, NodeRecord>();
        if (nodes == null) {
            return index;
        }
        int cap = nodes.capacity();
        for (int i = 0; i < cap; i++) {
            if (!nodes.isSlotOccupied(i)) {
                continue;
            }
            NodeRecord rec = nodes.valueAt(i);
            if (rec != null && rec.view != null) {
                index.put(rec.view, rec);
            }
        }
        return index;
    }

    static void tintM3Children(View v, int color, ColorStateList tintList,
                               AmProtocol.LongObjMap<NodeRecord> nodes) {
        tintM3Children(v, color, tintList, indexNodesByView(nodes), null);
    }

    static void tintM3Children(View v, int color, ColorStateList tintList,
                               IdentityHashMap<View, NodeRecord> viewIndex) {
        tintM3Children(v, color, tintList, viewIndex, null);
    }

    static void tintM3Children(View v, int color, ColorStateList tintList,
                               IdentityHashMap<View, NodeRecord> viewIndex,
                               IdentityHashMap<View, Boolean> visited) {
        if (v == null || (visited != null && visited.put(v, Boolean.TRUE) != null)) {
            return;
        }
        if (v instanceof TextView || v instanceof ImageView) {
            tintM3View(v, color, tintList, viewIndex);
            return;
        }
        if (v instanceof ViewGroup) {
            ViewGroup vg = (ViewGroup) v;
            for (int i = 0, n = vg.getChildCount(); i < n; i++) {
                tintM3Children(vg.getChildAt(i), color, tintList, viewIndex, visited);
            }
        }
    }

    private static void restoreM3ViewColor(View c, NodeRecord childRec) {
        if (c instanceof ImageView) {
            ImageView iv = (ImageView) c;
            if (childRec != null && childRec.isIcon && childRec.hasFgColor) {
                AndroidViewTypes.setNodeImageTint(childRec, ColorStateList.valueOf(childRec.fgColorArgb));
            } else {
                ColorStateList cur = iv.getImageTintList();
                if (cur == AndroidViewTypes.M3_TINT_DARK || cur == AndroidViewTypes.M3_TINT_LIGHT) {
                    if (childRec != null) {
                        AndroidViewTypes.setNodeImageTint(childRec, null);
                    } else {
                        iv.setImageTintList(null);
                    }
                }
            }
        } else if (c instanceof PooledTextView) {
            ((PooledTextView) c).applyColor(
                (childRec != null && childRec.hasFgColor) ? childRec.fgColorArgb : Color.BLACK);
        } else if (c instanceof PooledButton) {
            if (childRec != null && childRec.hasFgColor) {
                ((PooledButton) c).applyColor(childRec.fgColorArgb);
            } else {
                ((PooledButton) c).resetDefaultColor();
            }
        } else if (c instanceof TextView) {
            ((TextView) c).setTextColor(
                (childRec != null && childRec.hasFgColor) ? childRec.fgColorArgb : Color.BLACK);
        }
    }

    static void clearM3ChildTints(View v, AmProtocol.LongObjMap<NodeRecord> nodes) {
        clearM3ChildTints(v, indexNodesByView(nodes));
    }

    static void clearM3ChildTints(View v, IdentityHashMap<View, NodeRecord> viewIndex) {
        if (v instanceof TextView || v instanceof ImageView) {
            restoreM3ViewColor(v, findRecordByView(viewIndex, v));
            return;
        }
        if (!(v instanceof ViewGroup)) {
            return;
        }
        /* Restore child TextView/ImageView overwritten by tintM3Children back to its own
         * app-authored fgColorArgb (or default) while skipping surviving nested tinted chrome. */
        ViewGroup vg = (ViewGroup) v;
        for (int i = 0; i < vg.getChildCount(); i++) {
            View c = vg.getChildAt(i);
            NodeRecord childRec = findRecordByView(viewIndex, c);
            if (childRec != null && AndroidViewTypes.isTintedChromeRole(childRec.chromeRole)) {
                continue;
            }
            restoreM3ViewColor(c, childRec);
            if (c instanceof ViewGroup) {
                clearM3ChildTints(c, viewIndex);
            }
        }
    }

    static boolean chromeOwnsElevation(String role) {
        return (TextMeasureCache.chromeFlags(TextMeasureCache.chromeRoleId(role)) & 8) != 0;
    }

    static boolean chromeOwnsRadius(String role) {
        return (TextMeasureCache.chromeFlags(TextMeasureCache.chromeRoleId(role)) & 2) != 0;
    }

    static boolean chromeOwnsBorder(String role) {
        return (TextMeasureCache.chromeFlags(TextMeasureCache.chromeRoleId(role)) & 4) != 0;
    }

    static void restoreAppChromeProps(NodeRecord rec, String oldRole) {
        int oldId = TextMeasureCache.chromeRoleId(oldRole);
        long[] out = new long[3];
        int act = TextMeasureCache.chromeApply(rec.state, -1, oldId, 0, 0, 0, 0, out);
        if ((act & 16) != 0) {
            View v = rec.view;
            float defElev = (v instanceof PooledButton) ? ((PooledButton) v).defaultElevation : 0f;
            if (rec.hasFlag(TextMeasureCache.NF_HAS_APP_Z)) {
                v.setElevation(defElev);
                v.setZ((float) rec.state[TextMeasureCache.NS_APP_Z]);
                updateZDirty(rec);
            } else {
                setChromeElevation(rec, defElev);
            }
        }
    }

    /** Apply M3 chrome role styling via Typed Alien-S; returns true when background/clip needs flushing. */
    static boolean applyChromeRole(NodeRecord rec, String role, boolean isDarkSurface,
                                   float density, ThemeSyncCallback themeSync,
                                   IdentityHashMap<View, NodeRecord> viewIndex) {
        rec.chromeRole = role;
        int roleId = TextMeasureCache.chromeRoleId(role);
        int rad8 = Float.floatToRawIntBits(8f * density);
        int rad16 = Float.floatToRawIntBits(16f * density);
        int bw1 = Math.max(1, (int) Math.round(1.0 * density));
        int bw075 = Math.max(1, (int) Math.round(0.75 * density));
        long[] out = new long[3];
        int act = TextMeasureCache.chromeApply(
            rec.state, roleId, isDarkSurface ? 1 : 0, rad8, rad16, bw1, bw075, out);
        if ((act & 2) != 0) {
            themeSync.onRootTheme(out[2] != 0L);
        }
        if ((act & 4) != 0) {
            tintM3Children(rec.view, (int) out[1],
                out[2] != 0L ? AndroidViewTypes.M3_TINT_DARK : AndroidViewTypes.M3_TINT_LIGHT, viewIndex);
        }
        if ((act & 8) != 0) {
            setChromeElevation(rec, (out[0] * 0.25f) * density);
        }
        return (act & 1) != 0;
    }

    static void setChromeElevation(NodeRecord rec, float elevation) {
        rec.view.setElevation(elevation);
        updateZDirty(rec);
    }

    static void updateZDirty(NodeRecord rec) {
        View v = rec.view;
        PooledButton button = v instanceof PooledButton ? (PooledButton) v : null;
        rec.setDirty(AndroidViewTypes.DIRTY_Z,
            v.getElevation() != (button != null ? button.defaultElevation : 0f)
            || v.getTranslationZ() != (button != null ? button.defaultTranslationZ : 0f));
    }

    static boolean usesRoundedClip(NodeRecord rec) {
        return rec.view instanceof ImageView
            || (TextMeasureCache.chromeFlags(rec.chromeRoleId()) & 32) != 0;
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
            if (act == 2) {
                rec.view.setOutlineProvider(ViewOutlineProvider.BOUNDS);
                rec.view.setClipToOutline(true);
            } else if (act == 3) {
                rec.view.setOutlineProvider(ViewOutlineProvider.BACKGROUND);
                rec.view.setClipToOutline(false);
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
        if (act == 1) {
            GradientDrawable old = rec.bgDrawable;
            rec.bgDrawable = null;
            rec.view.setBackground(null);
            if (old != null && pool != null) {
                pool.recycleBgDrawable(old);
            }
        } else if (act == 2) {
            /* Solid background fast path (no radius or border): use setBackgroundColor instead of GradientDrawable. */
            GradientDrawable old = rec.bgDrawable;
            rec.bgDrawable = null;
            /* Never mutate a PooledButton's themed ColorDrawable defaultBackground in place. */
            if (rec.view instanceof PooledButton) {
                android.graphics.drawable.Drawable defBg = ((PooledButton) rec.view).defaultBackground;
                if (defBg instanceof ColorDrawable && rec.view.getBackground() == defBg) {
                    rec.view.setBackground(null);
                }
            }
            rec.view.setBackgroundColor(bgColor);
            if (old != null && pool != null) {
                pool.recycleBgDrawable(old);
            }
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
        long[] scratch = new long[TextMeasureCache.NODE_WORDS];
        long[] out = new long[2];
        int atEnd = TextMeasureCache.xformOp(
            scratch, 1, current.length(), et.getSelectionStart(), et.getSelectionEnd(),
            target.length(), 0, out);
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

    static void flushPendingTextPair(EditText et, TextFieldState st) {
        if (!st.hasPendingText || !st.hasPendingRev) return;
        long incomingRev = st.pendingRev;
        String incomingText = st.pendingText;
        st.hasPendingText = false;
        st.pendingText = null;
        st.hasPendingRev = false;
        if (incomingRev <= st.maxSeenRev) return; /* Reject stale (<) or echo (==) programmatic write. */
        st.maxSeenRev = incomingRev;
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

    /**
     * Launch a short tactile or alert scale-pop tracked in rec.transformAnimator so
     * cancelTransformAnimation() on app transform writes, retirement, reset, or pool
     * recycling always stops it cleanly without touching View.animate() (shared with opacity).
     */
    static void startFeedbackScale(final NodeRecord rec, final float fromScale, long durationMs) {
        if (rec == null || rec.view == null || !ValueAnimator.areAnimatorsEnabled()) return;
        cancelTransformAnimation(rec);
        final View targetView = rec.view;
        final long expectedInc = rec.incarnation;
        rec.dirtyFlags |= AndroidViewTypes.DIRTY_SCALE;
        targetView.setScaleX(fromScale);
        targetView.setScaleY(fromScale);
        final ValueAnimator va = ValueAnimator.ofFloat(fromScale, 1.0f);
        va.setDuration(durationMs);
        va.setInterpolator(new android.view.animation.DecelerateInterpolator(1.6f));
        va.addUpdateListener(new ValueAnimator.AnimatorUpdateListener() {
            @Override
            public void onAnimationUpdate(ValueAnimator animation) {
                if (rec.incarnation != expectedInc || rec.view != targetView
                        || rec.transformAnimator != va) {
                    return;
                }
                float s = (Float) animation.getAnimatedValue();
                targetView.setScaleX(s);
                targetView.setScaleY(s);
            }
        });
        va.addListener(new AnimatorListenerAdapter() {
            @Override
            public void onAnimationEnd(Animator animation) {
                if (rec.transformAnimator == va) {
                    rec.transformAnimator = null;
                    if (rec.incarnation == expectedInc && rec.view == targetView) {
                        rec.setDirty(AndroidViewTypes.DIRTY_SCALE,
                            rec.state[TextMeasureCache.NS_SCALE_Q8] != 256L);
                    }
                }
            }
            @Override
            public void onAnimationCancel(Animator animation) {
                if (rec.transformAnimator == va) rec.transformAnimator = null;
            }
        });
        rec.transformAnimator = va;
        va.start();
    }

    static void applyTransformValues(NodeRecord rec, float tx, float ty, float rotation, float scale) {
        View v = rec.view;
        int dirty = rec.dirtyFlags;
        if ((tx != 0f || (dirty & AndroidViewTypes.DIRTY_TRANSLATE_X) != 0) && v.getTranslationX() != tx) {
            v.setTranslationX(tx);
        }
        if ((ty != 0f || (dirty & AndroidViewTypes.DIRTY_TRANSLATE_Y) != 0) && v.getTranslationY() != ty) {
            v.setTranslationY(ty);
        }
        if ((rotation != 0f || (dirty & AndroidViewTypes.DIRTY_ROTATION) != 0) && v.getRotation() != rotation) {
            v.setRotation(rotation);
        }
        if ((scale != 1f || (dirty & AndroidViewTypes.DIRTY_SCALE) != 0)
                && (v.getScaleX() != scale || v.getScaleY() != scale)) {
            v.setScaleX(scale);
            v.setScaleY(scale);
        }
        rec.setDirty(AndroidViewTypes.DIRTY_TRANSLATE_X, tx != 0f);
        rec.setDirty(AndroidViewTypes.DIRTY_TRANSLATE_Y, ty != 0f);
        rec.setDirty(AndroidViewTypes.DIRTY_ROTATION, rotation != 0f);
        rec.setDirty(AndroidViewTypes.DIRTY_SCALE, scale != 1f);
    }

    static void applyCompositorTransform(final NodeRecord rec, float density) {
        final View v = rec.view;
        final float targetTx = (rec.state[TextMeasureCache.NS_TX_Q4] / 16.0f) * density;
        final float targetTy = (rec.state[TextMeasureCache.NS_TY_Q4] / 16.0f) * density;
        final float targetRot = rec.state[TextMeasureCache.NS_ROT_Q4] / 16.0f;
        final float targetScale = rec.state[TextMeasureCache.NS_SCALE_Q8] / 256.0f;
        boolean matches = v.getTranslationX() == targetTx && v.getTranslationY() == targetTy
            && v.getRotation() == targetRot && v.getScaleX() == targetScale && v.getScaleY() == targetScale;
        int inFlags = (rec.transformAnimator != null ? 1 : 0)
            | (ValueAnimator.areAnimatorsEnabled() ? 2 : 0)
            | (matches ? 4 : 0)
            | ((rec.dirtyFlags & AndroidViewTypes.DIRTY_PIVOT) != 0 ? 8 : 0);
        /* Live 120 Hz pinch/pan/scroll zero-alloc fast path (animDurationMs <= 0),
         * lazy centered pivot on first non-identity scale/rotate, and same-endpoint
         * animation coalescing are planned in am_sdk_s_xform_op. */
        int act = TextMeasureCache.xformOp(rec.state, 0,
            Float.floatToRawIntBits(targetTx), Float.floatToRawIntBits(targetTy),
            Float.floatToRawIntBits(targetRot), Float.floatToRawIntBits(targetScale),
            inFlags, null);
        if ((act & 1) != 0) {
            int wPx = Math.max(0, Math.round((rec.state[TextMeasureCache.NS_FRAME_W] / 16.0f) * density));
            int hPx = Math.max(0, Math.round((rec.state[TextMeasureCache.NS_FRAME_H] / 16.0f) * density));
            v.setPivotX(wPx * 0.5f);
            v.setPivotY(hPx * 0.5f);
            rec.dirtyFlags |= AndroidViewTypes.DIRTY_PIVOT;
        }
        if ((act & 2) != 0) {
            cancelTransformAnimation(rec);
        }
        if ((act & 4) != 0) {
            applyTransformValues(rec, targetTx, targetTy, targetRot, targetScale);
            return;
        }
        if ((act & 8) == 0) {
            return;
        }
        rec.setFlag(TextMeasureCache.NF_HAS_ANIM_TARGET, true);
        final float sTx = v.getTranslationX();
        final float sTy = v.getTranslationY();
        final float sRot = v.getRotation();
        final float sSc = v.getScaleX();
        final int curve = (int) rec.state[TextMeasureCache.NS_ANIM_CURVE];
        ValueAnimator va = ValueAnimator.ofFloat(0f, 1f);
        va.setDuration((int) rec.state[TextMeasureCache.NS_ANIM_DUR]);
        va.addUpdateListener(new ValueAnimator.AnimatorUpdateListener() {
            @Override
            public void onAnimationUpdate(ValueAnimator anim) {
                if (rec.transformAnimator != anim) {
                    return;
                }
                float u = ((Float) anim.getAnimatedValue()).floatValue();
                float e = TextMeasureCache.animEaseF32(curve, u);
                applyTransformValues(rec, sTx + (targetTx - sTx) * e,
                    sTy + (targetTy - sTy) * e, sRot + (targetRot - sRot) * e,
                    sSc + (targetScale - sSc) * e);
            }
        });
        va.addListener(new AnimatorListenerAdapter() {
            @Override
            public void onAnimationEnd(Animator animation) {
                if (rec.transformAnimator == animation) {
                    rec.transformAnimator = null;
                    rec.setFlag(TextMeasureCache.NF_HAS_ANIM_TARGET, false);
                }
            }
        });
        rec.transformAnimator = va;
        va.start();
    }

    static void applyWave3Accessibility(int profile, NodeRecord rec) {
        if (profile != AmProtocol.PROFILE_WAVE3_V1 || rec == null) return;
        final AlienAccessibility.Semantics sem = AlienAccessibility.resolve(
            rec.kind, rec.a11yLabel, rec.a11yRole,
            (int) rec.state[TextMeasureCache.NS_A11Y_TRAITS],
            rec.hasFlag(TextMeasureCache.NF_ENABLED));
        View target = AndroidViewTypes.semanticView(rec);
        if (sem.hidden) {
            rec.view.setContentDescription(null);
            rec.view.setAccessibilityDelegate(null);
            if (rec.scrollView != null) {
                rec.scrollView.setContentDescription(null);
                rec.scrollView.setAccessibilityDelegate(null);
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
            rec.view.setContentDescription(null);
            rec.view.setAccessibilityDelegate(null);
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

    static void cancelLongPress(Handler uiHandler, NodeRecord rec) {
        if (rec.pendingLongPressRunnable != null) {
            uiHandler.removeCallbacks(rec.pendingLongPressRunnable);
            rec.pendingLongPressRunnable = null;
        }
    }

    static void updateWave3GestureTouchListener(final long id, final NodeRecord rec, final GestureHost host) {
        final Handler uiHandler = host.uiHandler();
        cancelLongPress(uiHandler, rec);
        View touchTarget = AndroidViewTypes.semanticView(rec);
        boolean needTouch = (rec.longPressHandlerId != 0L
            || rec.swipeHandlerId != 0L
            || rec.refreshHandlerId != 0L);
        if (!needTouch) {
            if (rec.gestureListener != null) {
                rec.gestureListener = null;
                touchTarget.setOnTouchListener(null);
            }
            return;
        }
        final long[] ts = new long[]{-1L, 0L, 0L, 0L, 0L};
        final long[] fsmOut = new long[1];

        rec.gestureListener = new View.OnTouchListener() {
            @Override
            public boolean onTouch(View v, MotionEvent ev) {
                // A listener retained across unbind/destroy must not observe a reused record.
                if (rec.gestureListener != this) return false;
                int action = ev.getActionMasked();
                if (action == MotionEvent.ACTION_DOWN) {
                    int act = TextMeasureCache.touchFsmOp(ts, 0, ev.getPointerId(0), ev.getEventTime(),
                        host.pxToQ4(Math.round(ev.getRawX())), host.pxToQ4(Math.round(ev.getRawY())),
                        (rec.longPressHandlerId != 0L && rec.hasFlag(TextMeasureCache.NF_ENABLED)) ? 1 : 0, fsmOut);
                    if ((act & 1) != 0) cancelLongPress(uiHandler, rec);
                    if ((act & 2) != 0) {
                        final Runnable lpTask = new Runnable() {
                            @Override
                            public void run() {
                                if (rec.pendingLongPressRunnable != this) return;
                                rec.pendingLongPressRunnable = null;
                                AlienViewBackend.LongPressListener lp = host.longPressListener();
                                if (host.nodes().get(id) == rec && rec.longPressHandlerId != 0L && lp != null
                                        && TextMeasureCache.touchFsmOp(ts, 3, 0, 0L, 0L, 0L, 0, fsmOut) != 0) {
                                    lp.onLongPress(id, rec.longPressHandlerId, rec.longPressViewEpoch);
                                }
                            }
                        };
                        rec.pendingLongPressRunnable = lpTask;
                        uiHandler.postDelayed(lpTask, AlienGestureClassifier.LONG_PRESS_MIN_MS);
                    }
                    return false;
                }
                if (action == MotionEvent.ACTION_POINTER_DOWN || action == MotionEvent.ACTION_CANCEL) {
                    TextMeasureCache.touchFsmOp(ts, 1, 0, 0L, 0L, 0L, 0, fsmOut);
                    cancelLongPress(uiHandler, rec);
                    return false;
                }
                if (ev.findPointerIndex((int) ts[0]) < 0) return false;
                long curXQ4 = host.pxToQ4(Math.round(ev.getRawX()));
                long curYQ4 = host.pxToQ4(Math.round(ev.getRawY()));
                int act = TextMeasureCache.touchFsmOp(ts, 2, 0, ev.getEventTime(), curXQ4, curYQ4,
                    action == MotionEvent.ACTION_UP ? 1 : 0, fsmOut);
                if ((act & 1) != 0) cancelLongPress(uiHandler, rec);
                if ((act & 4) != 0) return true;
                if ((act & 8) == 0) return false;
                boolean enabled = rec.hasFlag(TextMeasureCache.NF_ENABLED);
                AlienGestureClassifier.Sample s0 = new AlienGestureClassifier.Sample(
                    0, ts[2], ts[3], ts[1], false, false);
                AlienGestureClassifier.Sample s1 = new AlienGestureClassifier.Sample(
                    0, curXQ4, curYQ4, ev.getEventTime(), true, false);
                AlienGestureClassifier.Binding lpB = (rec.longPressHandlerId != 0L && fsmOut[0] == 0L)
                    ? new AlienGestureClassifier.Binding(
                        id, rec.longPressHandlerId, rec.longPressViewEpoch, 0L, enabled, true) : null;
                AlienGestureClassifier.Binding swB = (rec.swipeHandlerId != 0L)
                    ? new AlienGestureClassifier.Binding(
                        id, rec.swipeHandlerId, rec.swipeViewEpoch, 0L, enabled, true) : null;
                AlienGestureClassifier.Binding rfB = (rec.refreshHandlerId != 0L)
                    ? new AlienGestureClassifier.Binding(
                        id, rec.refreshHandlerId, rec.refreshViewEpoch, 0L, enabled, true) : null;
                long logicalY = (rec.scrollView != null) ? rec.scrollView.committedLogicalScrollYQ4 : 0L;
                AlienGestureClassifier.NativeScrollAxis axis = (rec.scrollView != null)
                    ? AlienGestureClassifier.NativeScrollAxis.VERTICAL : AlienGestureClassifier.NativeScrollAxis.NONE;
                AlienGestureClassifier.Result res = AlienGestureClassifier.classify(
                    new AlienGestureClassifier.Sample[]{s0, s1}, lpB, swB, rfB,
                    axis, logicalY, rec.hasFlag(TextMeasureCache.NF_REFRESHING));
                if (res.kind == AlienGestureClassifier.Kind.LONG_PRESS && host.longPressListener() != null) {
                    host.longPressListener().onLongPress(id, rec.longPressHandlerId, rec.longPressViewEpoch);
                    return true;
                }
                if (res.kind == AlienGestureClassifier.Kind.REFRESH && host.refreshListener() != null) {
                    host.refreshListener().onRefresh(id, rec.refreshHandlerId, (int) res.arg0, rec.refreshViewEpoch);
                    return true;
                }
                if (res.kind == AlienGestureClassifier.Kind.SWIPE && host.swipeListener() != null) {
                    host.swipeListener().onSwipe(id, rec.swipeHandlerId, res.direction,
                        (int) res.arg0, (int) res.arg2, (int) res.elapsedMs, rec.swipeViewEpoch);
                    return true;
                }
                return false;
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
