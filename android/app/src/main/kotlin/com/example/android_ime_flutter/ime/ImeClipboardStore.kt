package com.example.android_ime_flutter.ime

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID
import java.util.concurrent.CopyOnWriteArraySet

object ImeClipboardStore {
    private const val PREFS_NAME = "flutter_ime_clipboard"
    private const val KEY_CLIPS = "clipboard_items"
    private const val KEY_PHRASES = "quick_phrases"
    private const val KEY_PHRASES_INITIALIZED = "phrases_initialized"
    private const val MAX_CLIP_ITEMS = 50

    private val DEFAULT_PHRASES = listOf(
        "好的，收到！",
        "稍等一下，马上回复你",
        "辛苦了，谢谢！",
        "你好，请问有什么可以帮您？",
    )

    fun interface Listener {
        fun onClipboardUpdated(snapshot: Map<String, Any>)
    }

    private data class Entry(
        val id: String,
        val text: String,
        val timestamp: Long,
        val pinned: Boolean,
    ) {
        fun toMap(): Map<String, Any> = mapOf(
            "id" to id,
            "text" to text,
            "timestamp" to timestamp,
            "pinned" to pinned,
        )

        fun toJson(): JSONObject = JSONObject().apply {
            put("id", id)
            put("text", text)
            put("timestamp", timestamp)
            put("pinned", pinned)
        }
    }

    private val lock = Any()
    private val listeners = CopyOnWriteArraySet<Listener>()

    fun addListener(listener: Listener) {
        listeners.add(listener)
    }

    fun removeListener(listener: Listener) {
        listeners.remove(listener)
    }

    fun loadSnapshot(context: Context): Map<String, Any> = synchronized(lock) {
        val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        ensureDefaultPhrasesLocked(prefs)
        val clips = readEntriesLocked(prefs, KEY_CLIPS)
        val phrases = readEntriesLocked(prefs, KEY_PHRASES)
        buildSnapshotMap(clips, phrases)
    }

    fun addClip(context: Context, text: String): Map<String, Any> {
        if (text.isBlank()) return loadSnapshot(context)
        val snapshot = synchronized(lock) {
            val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            ensureDefaultPhrasesLocked(prefs)
            val current = readEntriesLocked(prefs, KEY_CLIPS).toMutableList()
            val existingIndex = current.indexOfFirst { it.text == text }
            val wasPinned = if (existingIndex >= 0) current.removeAt(existingIndex).pinned else false
            val entry = Entry(
                id = UUID.randomUUID().toString(),
                text = text,
                timestamp = System.currentTimeMillis(),
                pinned = wasPinned,
            )
            current.add(0, entry)
            val ordered = orderPinnedFirst(current)
            val trimmed = trimMaxClips(ordered)
            writeEntriesLocked(prefs, KEY_CLIPS, trimmed)
            buildSnapshotMap(trimmed, readEntriesLocked(prefs, KEY_PHRASES))
        }
        notifyListeners(snapshot)
        return snapshot
    }

    fun deleteClip(context: Context, id: String): Map<String, Any> {
        val snapshot = synchronized(lock) {
            val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            ensureDefaultPhrasesLocked(prefs)
            val updated = readEntriesLocked(prefs, KEY_CLIPS).filterNot { it.id == id }
            writeEntriesLocked(prefs, KEY_CLIPS, updated)
            buildSnapshotMap(updated, readEntriesLocked(prefs, KEY_PHRASES))
        }
        notifyListeners(snapshot)
        return snapshot
    }

    fun togglePinClip(context: Context, id: String): Map<String, Any> {
        val snapshot = synchronized(lock) {
            val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            ensureDefaultPhrasesLocked(prefs)
            val current = readEntriesLocked(prefs, KEY_CLIPS).map {
                if (it.id == id) it.copy(pinned = !it.pinned) else it
            }
            val ordered = orderPinnedFirst(current)
            writeEntriesLocked(prefs, KEY_CLIPS, ordered)
            buildSnapshotMap(ordered, readEntriesLocked(prefs, KEY_PHRASES))
        }
        notifyListeners(snapshot)
        return snapshot
    }

    fun clearClips(context: Context): Map<String, Any> {
        val snapshot = synchronized(lock) {
            val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            ensureDefaultPhrasesLocked(prefs)
            val current = readEntriesLocked(prefs, KEY_CLIPS)
            val hasUnpinned = current.any { !it.pinned }
            val remaining = if (hasUnpinned) current.filter { it.pinned } else emptyList()
            writeEntriesLocked(prefs, KEY_CLIPS, remaining)
            buildSnapshotMap(remaining, readEntriesLocked(prefs, KEY_PHRASES))
        }
        notifyListeners(snapshot)
        return snapshot
    }

    fun addPhrase(context: Context, text: String): Map<String, Any> {
        val clean = text.trim()
        if (clean.isEmpty()) return loadSnapshot(context)
        val snapshot = synchronized(lock) {
            val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            ensureDefaultPhrasesLocked(prefs)
            val current = readEntriesLocked(prefs, KEY_PHRASES).toMutableList()
            val existingIndex = current.indexOfFirst { it.text == clean }
            val wasPinned = if (existingIndex >= 0) current.removeAt(existingIndex).pinned else false
            current.add(
                0,
                Entry(
                    id = UUID.randomUUID().toString(),
                    text = clean,
                    timestamp = System.currentTimeMillis(),
                    pinned = wasPinned,
                ),
            )
            val ordered = orderPinnedFirst(current)
            writeEntriesLocked(prefs, KEY_PHRASES, ordered)
            buildSnapshotMap(readEntriesLocked(prefs, KEY_CLIPS), ordered)
        }
        notifyListeners(snapshot)
        return snapshot
    }

    fun deletePhrase(context: Context, id: String): Map<String, Any> {
        val snapshot = synchronized(lock) {
            val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            ensureDefaultPhrasesLocked(prefs)
            val updated = readEntriesLocked(prefs, KEY_PHRASES).filterNot { it.id == id }
            writeEntriesLocked(prefs, KEY_PHRASES, updated)
            buildSnapshotMap(readEntriesLocked(prefs, KEY_CLIPS), updated)
        }
        notifyListeners(snapshot)
        return snapshot
    }

    fun togglePinPhrase(context: Context, id: String): Map<String, Any> {
        val snapshot = synchronized(lock) {
            val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            ensureDefaultPhrasesLocked(prefs)
            val current = readEntriesLocked(prefs, KEY_PHRASES).map {
                if (it.id == id) it.copy(pinned = !it.pinned) else it
            }
            val ordered = orderPinnedFirst(current)
            writeEntriesLocked(prefs, KEY_PHRASES, ordered)
            buildSnapshotMap(readEntriesLocked(prefs, KEY_CLIPS), ordered)
        }
        notifyListeners(snapshot)
        return snapshot
    }

    private fun ensureDefaultPhrasesLocked(prefs: android.content.SharedPreferences) {
        if (prefs.getBoolean(KEY_PHRASES_INITIALIZED, false)) return
        val now = System.currentTimeMillis()
        val seeded = DEFAULT_PHRASES.mapIndexed { index, phrase ->
            Entry(
                id = UUID.randomUUID().toString(),
                text = phrase,
                timestamp = now - index,
                pinned = false,
            )
        }
        writeEntriesLocked(prefs, KEY_PHRASES, seeded)
        prefs.edit().putBoolean(KEY_PHRASES_INITIALIZED, true).apply()
    }

    private fun readEntriesLocked(
        prefs: android.content.SharedPreferences,
        key: String,
    ): List<Entry> {
        val stored = prefs.getString(key, null) ?: return emptyList()
        val raw = ImeSecureCrypto.decrypt(stored) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            buildList(arr.length()) {
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    val id = obj.optString("id")
                    val text = obj.optString("text")
                    if (id.isEmpty() || text.isEmpty()) continue
                    add(
                        Entry(
                            id = id,
                            text = text,
                            timestamp = obj.optLong("timestamp", 0L),
                            pinned = obj.optBoolean("pinned", false),
                        ),
                    )
                }
            }
        }.getOrDefault(emptyList())
    }

    private fun writeEntriesLocked(
        prefs: android.content.SharedPreferences,
        key: String,
        entries: List<Entry>,
    ) {
        val arr = JSONArray()
        for (entry in entries) {
            arr.put(entry.toJson())
        }
        val encrypted = ImeSecureCrypto.encrypt(arr.toString())
        prefs.edit().putString(key, encrypted).apply()
    }

    private fun orderPinnedFirst(entries: List<Entry>): List<Entry> {
        val pinned = entries.filter { it.pinned }
        val unpinned = entries.filterNot { it.pinned }
        return pinned + unpinned
    }

    private fun trimMaxClips(entries: List<Entry>): List<Entry> {
        if (entries.size <= MAX_CLIP_ITEMS) return entries
        val pinned = entries.filter { it.pinned }
        val unpinned = entries.filterNot { it.pinned }
        val allowedUnpinned = (MAX_CLIP_ITEMS - pinned.size).coerceAtLeast(0)
        return pinned + unpinned.take(allowedUnpinned)
    }

    private fun buildSnapshotMap(
        clips: List<Entry>,
        phrases: List<Entry>,
    ): Map<String, Any> = mapOf(
        "clipboardItems" to clips.map { it.toMap() },
        "phrases" to phrases.map { it.toMap() },
    )

    private fun notifyListeners(snapshot: Map<String, Any>) {
        listeners.forEach { it.onClipboardUpdated(snapshot) }
    }
}
