// bench/touch/comparators/android-compose/PulseFeedBasicTextActivity.kt
//
// Matched Compose Foundation BasicText control for examples/touch/pulse_feed.aln:
// 10,000 lazy 40 dp rows with 14 sp black BasicText inside MaterialTheme,
// omitting platform WindowInsets, root LTR, and viewport row-cap guards.
package com.comparator.pulsefeed.compose

import android.os.Bundle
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
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

class PulseFeedBasicTextActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme {
                PulseFeedBasicTextScreen()
            }
        }
    }
}

@Composable
fun PulseFeedBasicTextScreen() {
    LazyColumn(modifier = Modifier.fillMaxSize()) {
        items(count = 10_000, key = { idx -> idx }) { idx ->
            Box(
                modifier = Modifier.fillMaxWidth().height(40.dp),
                contentAlignment = Alignment.CenterStart
            ) {
                BasicText(
                    text = "Pulse $idx",
                    style = TextStyle(color = Color(0, 0, 0, 255), fontSize = 14.sp)
                )
            }
        }
    }
}
