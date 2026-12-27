package com.alien.touch.sdk;

import android.animation.Animator;
import android.animation.AnimatorListenerAdapter;
import android.animation.ValueAnimator;
import android.app.Dialog;
import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.os.Build;
import android.view.Gravity;
import android.view.KeyEvent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.ScrollView;
import android.window.OnBackInvokedCallback;
import android.window.OnBackInvokedDispatcher;

import com.alien.touch.AlienNavTransition;
import com.alien.touch.AlienViewBackend;
import com.alien.touch.AlienViewBackend.PresentationEntry;
import com.alien.touch.AmProtocol;
import com.alien.touch.sdk.AndroidViewTypes.NodeRecord;

import java.util.ArrayList;
import java.util.List;

/** Modal stack, bottom-sheet Dialog and navigation transition overlay controller for AndroidViewBackend. */
final class AndroidViewModalPresenter {

    private static final PresentationEntry[] EMPTY_PRESENTATIONS = new PresentationEntry[0];

    private final Context context;
    private final FrameLayout rootContainer;
    private final FrameLayout mainLayer;
    private final FrameLayout modalLayer;
    private final FrameLayout transitionOverlayLayer;
    private final AndroidViewBackend host;

    /** Shown sheets. TouchKitAndroidAdapter reads this List by reflection. */
    private final List<Dialog> activeSheetDialogs = new ArrayList<>();
    /** The OnBackInvokedCallback of each shown sheet; empty below Android 13. */
    private final List<Object> sheetBackCallbacks = new ArrayList<>();
    private PresentationEntry[] activePresentations = EMPTY_PRESENTATIONS;
    private AlienNavTransition.TransitionPlan pendingTransitionPlan = AlienNavTransition.TransitionPlan.SNAP_NONE;
    private Bitmap pendingTransitionBitmap;
    private ValueAnimator activeTransitionAnimator;
    private long pendingFocusRootId = 0L;
    private boolean suppressNextTransition = true;

    AndroidViewModalPresenter(Context context, FrameLayout rootContainer,
                              FrameLayout mainLayer, FrameLayout modalLayer,
                              FrameLayout transitionOverlayLayer, AndroidViewBackend host) {
        this.context = context;
        this.rootContainer = rootContainer;
        this.mainLayer = mainLayer;
        this.modalLayer = modalLayer;
        this.transitionOverlayLayer = transitionOverlayLayer;
        this.host = host;
    }

    int getCurrentModalDepth() {
        return activePresentations.length;
    }

    long consumePendingFocusRootId() {
        long id = pendingFocusRootId;
        pendingFocusRootId = 0L;
        return id;
    }

    void cancelNavTransitionOverlay() {
        if (activeTransitionAnimator != null) {
            ValueAnimator a = activeTransitionAnimator;
            activeTransitionAnimator = null;
            a.cancel();
        }
        dropPendingTransition();
        transitionOverlayLayer.removeAllViews();
        transitionOverlayLayer.setVisibility(View.GONE);
    }

    /* An abort drops only candidate-staged work: a transition a nested publish already launched keeps animating. */
    void onCandidateAborted() {
        dropPendingTransition();
        pendingFocusRootId = 0L;
    }

    private void dropPendingTransition() {
        if (pendingTransitionBitmap != null && !pendingTransitionBitmap.isRecycled()) {
            pendingTransitionBitmap.recycle();
        }
        pendingTransitionBitmap = null;
        pendingTransitionPlan = AlienNavTransition.TransitionPlan.SNAP_NONE;
    }

    private void dispatchDismiss(long rootNodeId, int depth) {
        AlienViewBackend.DismissModalListener l = host.dismissModalListener();
        /* No node binds it: the epoch is that of the screen. */
        if (l != null) l.onDismissModal(rootNodeId, 0L, depth, host.liveViewEpoch());
    }

    boolean handleBackPressed() {
        if (activePresentations.length == 0) return false;
        int topIdx = activePresentations.length - 1;
        dispatchDismiss(activePresentations[topIdx].rootNodeId, topIdx);
        return true;
    }

    void detachModalLayer() {
        AndroidViewBackend.hideIme(modalLayer);
        int count = modalLayer.getChildCount();
        for (int i = 0; i < count; i++) {
            View child = modalLayer.getChildAt(i);
            if (child instanceof ViewGroup) ((ViewGroup) child).removeAllViews();
        }
        for (int i = 0; Build.VERSION.SDK_INT >= 33 && i < sheetBackCallbacks.size(); i++) {
            activeSheetDialogs.get(i).getOnBackInvokedDispatcher().unregisterOnBackInvokedCallback(
                (OnBackInvokedCallback) sheetBackCallbacks.get(i));
        }
        sheetBackCallbacks.clear();
        for (Dialog dlg : activeSheetDialogs) {
            AndroidViewBackend.hideIme(dlg.getCurrentFocus());
            try { dlg.dismiss(); } catch (RuntimeException ignored) {}
        }
        activeSheetDialogs.clear();
        modalLayer.removeAllViews();
    }

    void clearModalStack() {
        detachModalLayer();
        modalLayer.setVisibility(View.GONE);
        activePresentations = EMPTY_PRESENTATIONS;
        suppressNextTransition = true;
    }

    void onCommitPublished() {
        suppressNextTransition = false;
    }

    private static long[] packEntries(PresentationEntry[] entries) {
        long[] buf = new long[entries.length * 3];
        for (int i = 0; i < entries.length; i++) {
            buf[i * 3] = entries[i].presKind;
            buf[i * 3 + 1] = entries[i].screenId;
            buf[i * 3 + 2] = entries[i].rootNodeId;
        }
        return buf;
    }

    private AlienNavTransition.TransitionPlan defaultSlideIfUnset(PresentationEntry[] entries,
                                                                  AlienNavTransition.TransitionPlan transition) {
        if (suppressNextTransition || (transition != null && transition.isAnimated())
                || entries == null || !ValueAnimator.areAnimatorsEnabled()) {
            return transition;
        }
        PresentationEntry[] prev = activePresentations;
        if (entries.length != prev.length + 1 && prev.length != entries.length + 1) {
            return transition;
        }
        long[] out = new long[2];
        int kind = TextMeasureCache.modalDiff(
            packEntries(prev), prev.length, packEntries(entries), entries.length, 0, host.getActiveRootId(), out);
        /* The pushed (out[1]) or popped (out[0]) screen root opts out with its own nav transition prop. */
        NodeRecord rec = (kind != 0) ? host.node(kind == 1 ? out[1] : out[0]) : null;
        if (kind == 0 || (rec != null && rec.hasFlag(TextMeasureCache.NF_HAS_NAV_TRANS))) {
            return transition;
        }
        return new AlienNavTransition.TransitionPlan(kind == 1 ? AlienNavTransition.Kind.PUSH
            : AlienNavTransition.Kind.POP, AlienNavTransition.STYLE_SLIDE, out[0], out[1]);
    }

    void presentStackWithTransition(PresentationEntry[] entries,
                                    AlienNavTransition.TransitionPlan transition) {
        cancelNavTransitionOverlay();
        AlienNavTransition.TransitionPlan effective = defaultSlideIfUnset(entries, transition);
        boolean animated = (effective != null && effective.isAnimated()
            && ValueAnimator.areAnimatorsEnabled());
        if (animated) {
            NodeRecord outRec = (effective.outgoingRootId != 0L) ? host.node(effective.outgoingRootId) : null;
            View outgoing = (outRec != null) ? outRec.view : null;
            if (outgoing != null) {
                int w = outgoing.getWidth();
                int h = outgoing.getHeight();
                if (AlienNavTransition.canAllocateOverlay(w, h)) {
                    try {
                        Bitmap snap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
                        Canvas c = new Canvas(snap);
                        outgoing.draw(c);
                        pendingTransitionBitmap = snap;
                        pendingTransitionPlan = effective;
                    } catch (RuntimeException | OutOfMemoryError ignored) {
                        /* No snapshot, no animation. */
                    }
                }
            }
        }
        presentStackEntries(entries);
        updateCoveredLayerAccessibility(entries);
        pendingFocusRootId = (entries != null && entries.length > 0)
            ? entries[entries.length - 1].rootNodeId : host.getActiveRootId();
    }

    private void updateCoveredLayerAccessibility(PresentationEntry[] entries) {
        if (host.profile() != AmProtocol.PROFILE_WAVE3_V1) return;
        boolean covered = (entries != null && entries.length > 0);
        mainLayer.setImportantForAccessibility(covered
            ? View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
            : View.IMPORTANT_FOR_ACCESSIBILITY_AUTO);
        int modalChildren = modalLayer.getChildCount();
        for (int i = 0; i < modalChildren; i++) {
            View child = modalLayer.getChildAt(i);
            boolean top = (i == modalChildren - 1);
            child.setImportantForAccessibility(top
                ? View.IMPORTANT_FOR_ACCESSIBILITY_AUTO
                : View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS);
        }
    }

    void presentStackEntries(PresentationEntry[] entries) {
        int prevDepth = activePresentations.length;
        detachModalLayer();
        if (entries == null || entries.length == 0) {
            activePresentations = EMPTY_PRESENTATIONS;
            modalLayer.setVisibility(View.GONE);
            return;
        }
        activePresentations = entries.clone();
        modalLayer.setVisibility(View.VISIBLE);
        for (int i = 0; i < entries.length; i++) {
            final PresentationEntry entry = entries[i];
            final int depth = i;
            final Runnable dismiss = () -> dispatchDismiss(entry.rootNodeId, depth);
            FrameLayout scrim = new FrameLayout(context);
            scrim.setBackgroundColor(entry.presKind == AmProtocol.PRES_NAV
                ? Color.WHITE : 0x66000000);
            scrim.setClickable(true);
            scrim.setOnClickListener(v -> {
                if (entry.presKind != AmProtocol.PRES_NAV) dismiss.run();
            });
            NodeRecord screenRec = host.node(entry.rootNodeId);
            if (entry.presKind == AmProtocol.PRES_SHEET && screenRec != null) {
                /* Pure-View bottom-sheet Dialog (zero Material dep, ALIEN-UI-DESIGN s2.2.G):
                 * wraps sheet root in ScrollView for 100% reachability at medium & large detents
                 * and intercepts Back/scrim without pre-dismissing. */
                final View screenRoot = screenRec.view;
                AndroidViewTypes.detach(screenRoot);
                final Dialog dlg = new Dialog(context, android.R.style.Theme_Translucent_NoTitleBar);
                FrameLayout sheetScrim = new FrameLayout(context);
                sheetScrim.setBackgroundColor(0x66000000);
                sheetScrim.setOnClickListener(v -> dismiss.run());
                ScrollView sheetScroll = new ScrollView(context);
                sheetScroll.setBackgroundColor(Color.WHITE);
                sheetScroll.addView(screenRoot);
                long[] sg = new long[3];
                TextMeasureCache.modalGeom(1, screenRec.state[TextMeasureCache.NS_SHEET_DETENT],
                    rootContainer.getHeight(), host.q4ToPx(AmProtocol.AM_SHEET_TOP_MARGIN_Q4), 0, sg);
                FrameLayout.LayoutParams slp = new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, (int) sg[0], Gravity.BOTTOM);
                if (sg[1] > 0L) slp.topMargin = (int) sg[1];
                sheetScrim.addView(sheetScroll, slp);
                dlg.setContentView(sheetScrim);
                dlg.setCancelable(false);
                dlg.setOnKeyListener((di, keyCode, event) -> {
                    if (keyCode == KeyEvent.KEYCODE_BACK && event.getAction() == KeyEvent.ACTION_UP) {
                        dismiss.run();
                        return true;
                    }
                    return false;
                });
                dlg.show();
                activeSheetDialogs.add(dlg);
                /* With enableOnBackInvokedCallback the window gets this and no KEYCODE_BACK.
                 * After show(): a failed show leaves nothing behind. */
                if (Build.VERSION.SDK_INT >= 33) {
                    OnBackInvokedCallback back = dismiss::run;
                    dlg.getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
                        OnBackInvokedDispatcher.PRIORITY_DEFAULT, back);
                    sheetBackCallbacks.add(back);
                }
                if (!suppressNextTransition && i == entries.length - 1 && entries.length > prevDepth
                        && ValueAnimator.areAnimatorsEnabled()) {
                    sheetScroll.setTranslationY(sg[2] * 0.5f);
                    sheetScrim.setAlpha(0f);
                    sheetScrim.animate().alpha(1f).setDuration(220L).start();
                    sheetScroll.animate().translationY(0f).setDuration(280L).start();
                }
                continue;
            }
            if (screenRec != null) {
                View screenRoot = screenRec.view;
                AndroidViewTypes.detach(screenRoot);
                scrim.addView(screenRoot);
                if (!suppressNextTransition && entry.presKind == AmProtocol.PRES_ALERT
                        && i == entries.length - 1 && entries.length > prevDepth
                        && ValueAnimator.areAnimatorsEnabled()
                        && TextMeasureCache.xformOp(screenRec.state, 2,
                            screenRec.transformAnimator != null ? 1 : 0, 1, 0, 0, 0, null) != 0) {
                    scrim.setAlpha(0f);
                    scrim.animate().alpha(1f).setDuration(200L).start();
                    AndroidViewChromeStyle.startFeedbackScale(screenRec, 0.92f, 200L);
                }
            }
            modalLayer.addView(scrim, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        }
    }

    void launchPendingNavTransitionOverlay() {
        final Bitmap snap = pendingTransitionBitmap;
        final AlienNavTransition.TransitionPlan plan = pendingTransitionPlan;
        pendingTransitionBitmap = null;
        pendingTransitionPlan = AlienNavTransition.TransitionPlan.SNAP_NONE;
        if (snap == null || snap.isRecycled() || plan == null || !plan.isAnimated()
                || !ValueAnimator.areAnimatorsEnabled()) {
            if (snap != null && !snap.isRecycled()) snap.recycle();
            return;
        }
        final ImageView overlay = new ImageView(context);
        overlay.setImageBitmap(snap);
        overlay.setScaleType(ImageView.ScaleType.FIT_XY);
        overlay.setClickable(false);
        overlay.setFocusable(false);
        overlay.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        transitionOverlayLayer.removeAllViews();
        transitionOverlayLayer.addView(overlay, new FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        transitionOverlayLayer.setVisibility(View.VISIBLE);

        final float widthPx = (float) rootContainer.getWidth();
        long[] ng = new long[4];
        TextMeasureCache.modalGeom(0, plan.style == AlienNavTransition.STYLE_SLIDE ? 1 : 0,
            plan.style == AlienNavTransition.STYLE_FADE ? 1 : 0,
            plan.kind == AlienNavTransition.Kind.PUSH ? 1 : 0, 0, ng);
        final float shiftPx = (ng[0] / 100.0f) * widthPx;
        final float enterStartPx = (ng[1] / 100.0f) * widthPx;
        final boolean fadeAlpha = ng[3] != 0L;
        final View enteringTarget = (modalLayer.getVisibility() == View.VISIBLE && modalLayer.getChildCount() > 0)
            ? modalLayer.getChildAt(modalLayer.getChildCount() - 1) : mainLayer;
        if (enteringTarget != null) {
            if (enterStartPx != 0f) enteringTarget.setTranslationX(enterStartPx);
            if (fadeAlpha) enteringTarget.setAlpha(0.0f);
        }
        ValueAnimator va = ValueAnimator.ofFloat(0f, 1f);
        va.setDuration(ng[2]);
        va.addUpdateListener(anim -> {
            float raw = ((Float) anim.getAnimatedValue()).floatValue();
            /* Smooth cubic decelerate matching Material 3 Emphasized feel (evaluated in Typed Alien-S). */
            float u = TextMeasureCache.animEaseF32(10, raw);
            overlay.setAlpha(1.0f - u);
            if (shiftPx != 0f) overlay.setTranslationX(shiftPx * u);
            if (enteringTarget != null) {
                if (enterStartPx != 0f) enteringTarget.setTranslationX(enterStartPx * (1.0f - u));
                if (fadeAlpha) enteringTarget.setAlpha(u);
            }
        });
        va.addListener(new AnimatorListenerAdapter() {
            @Override
            public void onAnimationEnd(Animator animation) {
                if (activeTransitionAnimator == animation) {
                    activeTransitionAnimator = null;
                }
                if (enteringTarget != null) {
                    enteringTarget.setTranslationX(0f);
                    enteringTarget.setAlpha(1.0f);
                }
                transitionOverlayLayer.removeAllViews();
                transitionOverlayLayer.setVisibility(View.GONE);
                overlay.setImageDrawable(null);
                if (!snap.isRecycled()) {
                    snap.recycle();
                }
            }
        });
        activeTransitionAnimator = va;
        va.start();
    }
}
