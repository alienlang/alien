// bench/touch/comparators/android-compose/PulseFeedBasicTextGuardedActivity.kt
//
// Guard-matched Compose Foundation BasicText control for examples/touch/pulse_feed.aln:
// adds the identical Android 15 SDK 35 platform WindowInsets listener, root physical LTR
// CompositionLocalProvider, AM_MAX_VIEWPORT_ROWS .layout viewport clamp, and
// propagateMinConstraints = true row container to PulseFeedBasicTextActivity.kt.
package com.comparator.pulsefeed.compose

import android.os.Build
import android.os.Bundle
import android.view.View
import android.view.WindowInsets
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.text.BasicText
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.Placeable
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

class PulseFeedBasicTextGuardedActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme {
                PulseFeedBasicTextGuardedScreen()
            }
        }
        val root = findViewById<View>(android.R.id.content)
        root.setOnApplyWindowInsetsListener { v, wi ->
            if (Build.VERSION.SDK_INT >= 30) {
                val i = wi.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                v.setPadding(i.left, i.top, i.right, i.bottom)
            } else {
                @Suppress("DEPRECATION")
                v.setPadding(wi.systemWindowInsetLeft, wi.systemWindowInsetTop, wi.systemWindowInsetRight, wi.systemWindowInsetBottom)
            }
            wi
        }
        root.requestApplyInsets()
    }
}

@Composable
fun PulseFeedBasicTextGuardedScreen() {
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        LazyColumn(
            modifier = Modifier.fillMaxSize().layout { m, c ->
                val p: Placeable?
                val h: Int
                val vh = if (c.hasBoundedHeight) kotlin.math.floor((c.maxHeight.toDouble() / density.toDouble()) * 16.0 + 0.5).toLong() else Long.MAX_VALUE
                val rp = 40.dp.roundToPx()
                if (vh > 163200L || rp <= 0) {
                    p = null
                    h = 0
                } else {
                    val cap = (255L * rp.toLong()).coerceAtMost(c.maxHeight.toLong()).toInt()
                    val mc = if (cap < c.maxHeight) Constraints(c.minWidth, c.maxWidth, c.minHeight.coerceAtMost(cap), cap) else c
                    p = m.measure(mc)
                    h = if (cap < c.maxHeight) c.maxHeight else p.height
                }
                layout(p?.width ?: 0, h) { p?.place(0, 0) }
            }
        ) {
            items(count = 10_000, key = { idx -> idx }) { idx ->
                Box(
                    modifier = Modifier.fillMaxWidth().height(40.dp),
                    propagateMinConstraints = true
                ) {
                    BasicText(
                        text = "Pulse $idx",
                        style = TextStyle(color = Color(0, 0, 0, 255), fontSize = 14.sp)
                    )
                }
            }
        }
    }
}
