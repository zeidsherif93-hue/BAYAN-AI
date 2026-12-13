package com.bayanai.app

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/** Offline-only storage and portable backup for recent texts and favorites. */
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

    fun clearHistory() = writeList("history", emptyList())
    fun clearFavorites() = writeList("favorites", emptyList())

    fun exportBackup(): String {
        return JSONObject().apply {
            put("app", "BAYAN AI")
            put("formatVersion", 1)
            put("history", JSONArray(history()))
            put("favorites", JSONArray(favorites()))
        }.toString(2)
    }

    fun importBackup(raw: String): Boolean {
        return runCatching {
            val root = JSONObject(raw)
            require(root.optString("app") == "BAYAN AI")
            require(root.optInt("formatVersion", -1) == 1)
            val importedHistory = root.optJSONArray("history") ?: JSONArray()
            val importedFavorites = root.optJSONArray("favorites") ?: JSONArray()
            fun values(array: JSONArray, limit: Int): List<String> =
                (0 until array.length()).map { array.optString(it).trim() }
                    .filter { it.isNotEmpty() }.distinct().take(limit)
            writeList("history", values(importedHistory, 50))
            writeList("favorites", values(importedFavorites, 100))
            true
        }.getOrDefault(false)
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
        values.forEach { value -> json.put(value) }
        prefs.edit().putString(key, json.toString()).apply()
    }
}
