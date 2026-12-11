// ext/touch/android/compose/AlienComposeBridge.kt
// Opt-in Jetpack Compose escape hatch for AM_VIEW_NATIVE (ALIEN-UI-DESIGN §5.2).
// Lean Android View builds need not include Compose or Material dependencies.

package com.alien.touch.compose

import android.content.Context
import android.os.Looper
import android.view.View
import androidx.compose.runtime.Composable
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.ViewCompositionStrategy
import androidx.lifecycle.findViewTreeLifecycleOwner
import androidx.savedstate.findViewTreeSavedStateRegistryOwner
import com.alien.touch.AlienNativeRegistries

object AlienComposeBridge {
    /**
     * Guarded emitter delegate cleared before disposeComposition() so DisposableEffect.onDispose
     * cannot emit for a destroyed view. Background coroutines racing with destroy are best-effort.
     */
    private class DisarmableEmitter(
        @Volatile private var target: AlienNativeRegistries.NativeEventEmitter?
    ) : AlienNativeRegistries.NativeEventEmitter {
        override fun emit(code: Int, arg1: Long, arg2: Int, payload: String?) {
            target?.emit(code, arg1, arg2, payload)
        }

        fun disarm() {
            target = null
        }
    }

    private class MountedEntry(
        val state: MutableState<String>,
        val emitter: DisarmableEmitter
    )

    private fun requireMainThread(op: String) {
        check(Looper.myLooper() == Looper.getMainLooper()) {
            "AlienComposeBridge.$op must run on the Android main thread"
        }
    }

    /**
     * Register an opt-in Jetpack Compose view factory for [kind] on [registry].
     * Enforces Android main-thread confinement, asserts ViewTreeLifecycleOwner and
     * ViewTreeSavedStateRegistryOwner attachment on [hostRoot], disarms event emission
     * before disposeComposition(), and cleans up composition explicitly on destroy().
     */
    fun register(
        context: Context,
        hostRoot: View,
        registry: AlienNativeRegistries.ViewRegistry<View>,
        kind: String,
        content: @Composable (config: String, emit: AlienNativeRegistries.NativeEventEmitter) -> Unit
    ) {
        registry.register(kind, object : AlienNativeRegistries.NativeViewFactory<View> {
            private val mounted = HashMap<View, MountedEntry>()

            override fun create(
                k: String,
                initialConfig: String,
                emitter: AlienNativeRegistries.NativeEventEmitter
            ): View {
                requireMainThread("create")
                check(hostRoot.findViewTreeLifecycleOwner() != null) {
                    "AlienComposeBridge requires ViewTreeLifecycleOwner attached on host root"
                }
                check(hostRoot.findViewTreeSavedStateRegistryOwner() != null) {
                    "AlienComposeBridge requires ViewTreeSavedStateRegistryOwner attached on host root"
                }
                val state = mutableStateOf(initialConfig)
                val guardedEmitter = DisarmableEmitter(emitter)
                val cv = ComposeView(context)
                cv.setViewCompositionStrategy(
                    ViewCompositionStrategy.DisposeOnDetachedFromWindowOrReleasedFromPool
                )
                cv.setContent {
                    content(state.value, guardedEmitter)
                }
                mounted[cv] = MountedEntry(state, guardedEmitter)
                return cv
            }

            override fun updateConfig(view: View, config: String) {
                requireMainThread("updateConfig")
                mounted[view]?.state?.value = config
            }

            override fun destroy(view: View) {
                requireMainThread("destroy")
                val entry = mounted.remove(view)
                // Disarm before disposeComposition() so DisposableEffect.onDispose cannot emit post-destroy.
                entry?.emitter?.disarm()
                if (view is ComposeView) {
                    view.disposeComposition()
                }
            }
        })
    }
}
