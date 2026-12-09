// bench/touch/comparators/android-compose/AlienPicComposeActivity.kt
//
// Matched Jetpack Compose `AlienPic` 10,000-photo editorial comparator for
// head-to-head Android 15 (120 Hz) app-level shootouts against AlienTouch.
// Uses stock LazyColumn + graphicsLayer pinch-zoom + double-tap heart burst +
// world filter chips + Light/Dark theme switch.
package com.comparator.alienpic.compose

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.rememberTransformableState
import androidx.compose.foundation.gestures.transformable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private val WORLDS = listOf("All Worlds", "Europa", "Mars", "Kepler", "Titan", "Enceladus")

data class PhotoPost(val id: Int, val worldIdx: Int, val title: String, val likes: Int)

class AlienPicComposeActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val posts = List(10_000) { i ->
            PhotoPost(i, (i % 5) + 1, "${WORLDS[(i % 5) + 1]} Vista #$i", 400 + (i % 900))
        }
        setContent { AlienPicComposeScreen(posts) }
    }
}

@Composable
fun AlienPicComposeScreen(allPosts: List<PhotoPost>) {
    var dark by remember { mutableStateOf(false) }
    var worldFilter by remember { mutableStateOf(0) }
    var likedIds by remember { mutableStateOf(setOf<Int>()) }
    var zoom by remember { mutableStateOf(1.0f) }

    val bg = if (dark) Color(0xFF090C10) else Color(0xFFF2F5F9)
    val cardBg = if (dark) Color(0xFF131820) else Color.White
    val ink = if (dark) Color(0xFFF0F4F8) else Color(0xFF0F172A)

    val filtered = remember(worldFilter, allPosts) {
        if (worldFilter == 0) allPosts else allPosts.filter { it.worldIdx == worldFilter }
    }

    Column(modifier = Modifier.fillMaxSize().background(bg)) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 12.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text("AlienPic Compose", color = ink, fontSize = 20.sp, fontWeight = FontWeight.Bold)
            Text(
                if (dark) "Dark" else "Light",
                color = Color(0xFF0A84FF),
                modifier = Modifier.clickable { dark = !dark }.padding(6.dp)
            )
        }
        Row(modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 4.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            WORLDS.take(5).forEachIndexed { idx, label ->
                Surface(
                    shape = RoundedCornerShape(16.dp),
                    color = if (worldFilter == idx) Color(0xFF0A84FF) else cardBg,
                    modifier = Modifier.clickable { worldFilter = idx }
                ) {
                    Text(label, color = if (worldFilter == idx) Color.White else ink,
                         fontSize = 12.sp, modifier = Modifier.padding(horizontal = 12.dp, vertical = 6.dp))
                }
            }
        }
        LazyColumn(modifier = Modifier.fillMaxSize(), contentPadding = PaddingValues(12.dp),
                   verticalArrangement = Arrangement.spacedBy(12.dp)) {
            items(filtered, key = { it.id }) { post ->
                val isLiked = likedIds.contains(post.id)
                val txState = rememberTransformableState { zChange, _, _ ->
                    zoom = (zoom * zChange).coerceIn(1.0f, 4.0f)
                }
                Surface(shape = RoundedCornerShape(16.dp), color = cardBg, modifier = Modifier.fillMaxWidth()) {
                    Column(modifier = Modifier.padding(12.dp)) {
                        Box(
                            modifier = Modifier.fillMaxWidth().height(220.dp)
                                .background(Color(0xFF1E293B), RoundedCornerShape(12.dp))
                                .graphicsLayer(scaleX = zoom, scaleY = zoom)
                                .transformable(txState)
                                .pointerInput(post.id) {
                                    detectTapGestures(onDoubleTap = {
                                        likedIds = if (isLiked) likedIds - post.id else likedIds + post.id
                                    })
                                },
                            contentAlignment = Alignment.Center
                        ) {
                            Text("#${post.id} (${"%.1f".format(zoom)}x)", color = Color.White, fontSize = 15.sp)
                        }
                        Spacer(Modifier.height(8.dp))
                        Row(modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically) {
                            Text(post.title, color = ink, fontWeight = FontWeight.SemiBold)
                            Text(
                                "${if (isLiked) "♥" else "♡"} ${post.likes + if (isLiked) 1 else 0}",
                                color = if (isLiked) Color(0xFFE11D48) else ink,
                                modifier = Modifier.clickable {
                                    likedIds = if (isLiked) likedIds - post.id else likedIds + post.id
                                }
                            )
                        }
                    }
                }
            }
        }
    }
}
