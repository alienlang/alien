// ext/mobile/android/compose/AlienComposeBridge.kt
// Opt-in Jetpack Compose escape hatch for AM_VIEW_NATIVE (ALIEN-UI-DESIGN §5.2).
// Lean Android View builds need not include Compose or Material dependencies.

package com.alien.mobile.compose

import android.content.Context
import android.view.View
import androidx.compose.runtime.Composable
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.ViewCompositionStrategy
import androidx.lifecycle.findViewTreeLifecycleOwner
import androidx.savedstate.findViewTreeSavedStateRegistryOwner
import com.alien.mobile.AlienNativeRegistries

object AlienComposeBridge {
    /**
     * Register an opt-in Jetpack Compose view factory for [kind] on [registry].
     * Asserts ViewTreeLifecycleOwner and ViewTreeSavedStateRegistryOwner attachment
     * on [hostRoot] before mounting, configures DisposeOnDetachedFromWindowOrReleasedFromPool,
     * and disposes composition explicitly on destroy().
     */
    fun register(
        context: Context,
        hostRoot: View,
        registry: AlienNativeRegistries.ViewRegistry<View>,
        kind: String,
        content: @Composable (config: String, emit: AlienNativeRegistries.NativeEventEmitter) -> Unit
    ) {
        registry.register(kind, object : AlienNativeRegistries.NativeViewFactory<View> {
            private val states = HashMap<View, MutableState<String>>()

            override fun create(
                k: String,
                initialConfig: String,
                emitter: AlienNativeRegistries.NativeEventEmitter
            ): View {
                check(hostRoot.findViewTreeLifecycleOwner() != null) {
                    "AlienComposeBridge requires ViewTreeLifecycleOwner attached on host root"
                }
                check(hostRoot.findViewTreeSavedStateRegistryOwner() != null) {
                    "AlienComposeBridge requires ViewTreeSavedStateRegistryOwner attached on host root"
                }
                val state = mutableStateOf(initialConfig)
                val cv = ComposeView(context)
                cv.setViewCompositionStrategy(
                    ViewCompositionStrategy.DisposeOnDetachedFromWindowOrReleasedFromPool
                )
                cv.setContent {
                    content(state.value, emitter)
                }
                states[cv] = state
                return cv
            }

            override fun updateConfig(view: View, config: String) {
                states[view]?.value = config
            }

            override fun destroy(view: View) {
                states.remove(view)
                if (view is ComposeView) {
                    view.disposeComposition()
                }
            }
        })
    }
}
