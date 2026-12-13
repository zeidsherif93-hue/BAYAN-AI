package com.bayanai.app

import android.content.Context
import org.json.JSONArray

/** Small, offline-only storage for recent texts and favorites. */
class AnalysisStore(context: Context) {
    private val prefs = context.getSharedPreferences("bayan_local_store", Context.MODE_PRIVATE)

    fun history(): List<String> = readList("history")
    fun favorites(): List<String> = readList("favorites")

    fun addHistory(text: String) {
        val values = (listOf(text) + history().filterNot { it == text }).take(50)
        writeList("history", values)
    }

    fun toggleFavorite(text: String): Boolean {
        val values = favorites().toMutableList()
        val added = if (text in values) {
            values.remove(text)
            false
        } else {
            values.add(0, text)
            true
        }
        writeList("favorites", values.take(100))
        return added
    }

    private fun readList(key: String): List<String> {
        val raw = prefs.getString(key, "[]") ?: "[]"
        return runCatching {
            val json = JSONArray(raw)
            List(json.length()) { index -> json.optString(index) }.filter { it.isNotBlank() }
        }.getOrDefault(emptyList())
    }

    private fun writeList(key: String, values: List<String>) {
        val json = JSONArray()
        values.forEach(json::put)
        prefs.edit().putString(key, json.toString()).apply()
    }
}
