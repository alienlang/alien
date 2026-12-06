// bench/mobile/comparators/android-native/PulseFeedActivity.kt
//
// Standalone Android Kotlin `pulse_feed` comparator for the docs/EXP-MOBILE.md
// §9 matched device benchmark (Pixel 120 Hz). Uses the stock RecyclerView
// adapter + ViewHolder pattern over the same 10,000-row virtualized feed +
// header + filter switch + search EditText + row-tap bump counter.
//
// This file is a source-only scaffold. It is NOT built by the Linux prototype
// benchmark runner; see build_android.aln for the Android Studio / Gradle
// command-line build + emulator run path producing real device numbers.

package com.alien.mobile.comparators.pulsefeed

import android.app.Activity
import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.Switch
import android.widget.TextView
import androidx.recyclerview.widget.LinearLayoutManager
import androidx.recyclerview.widget.RecyclerView

data class PulseFeedState(var bumped: Long = 0L, var filterOn: Boolean = true, var query: String = "")

class PulseAdapter(private val state: PulseFeedState) :
        RecyclerView.Adapter<PulseAdapter.Holder>() {
    class Holder(v: View) : RecyclerView.ViewHolder(v) {
        val text: TextView = v as TextView
    }
    override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): Holder {
        val tv = TextView(parent.context).apply {
            layoutParams = ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 112)
            setPadding(24, 16, 24, 16)
        }
        return Holder(tv)
    }
    override fun getItemCount(): Int = 10_000
    override fun onBindViewHolder(h: Holder, idx: Int) {
        h.text.text = if (idx == 0) "Likes: ${state.bumped}" else "Pulse $idx"
        h.text.setOnClickListener {
            if (idx == 0) {
                state.bumped += 1
                notifyItemChanged(0)
            }
        }
    }
}

class PulseFeedActivity : Activity() {
    private val state = PulseFeedState()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val header = TextView(this).apply { text = "Pulse Feed (${state.bumped} likes)" }
        val toggle = Switch(this).apply {
            isChecked = state.filterOn
            setOnCheckedChangeListener { _, v -> state.filterOn = v }
        }
        val query = EditText(this).apply { hint = "Search" }
        val list = RecyclerView(this).apply {
            layoutManager = LinearLayoutManager(this@PulseFeedActivity)
            adapter = PulseAdapter(state)
        }
        root.addView(header)
        root.addView(toggle)
        root.addView(query)
        root.addView(list)
        setContentView(root)
    }
}
