package com.example.android_ime_flutter.ime

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.concurrent.CopyOnWriteArraySet
import java.util.concurrent.Executors

object ImeTypingMemoryStore {
    private const val FILE_NAME = "typing_memory_v1.json"
    private const val MAX_ENTRIES = 1000
    private const val MAX_BIGRAMS = 500
    private const val MAX_RECENT_EMOJIS = 24

    fun interface Listener {
        fun onTypingMemoryUpdated(snapshot: Map<String, Any>)
    }

    private data class WordEntry(
        val pinyinKey: String,
        val text: String,
        val count: Int,
        val lastUsed: Long,
        val isUserPhrase: Boolean,
    ) {
        val id: String get() = "$pinyinKey|$text"

        fun toMap(): Map<String, Any> = mapOf(
            "pinyinKey" to pinyinKey,
            "text" to text,
            "count" to count,
            "lastUsed" to lastUsed,
            "isUserPhrase" to isUserPhrase,
        )

        fun toJson(): JSONObject = JSONObject().apply {
            put("pinyinKey", pinyinKey)
            put("text", text)
            put("count", count)
            put("lastUsed", lastUsed)
            put("isUserPhrase", isUserPhrase)
        }
    }

    private data class BigramEntry(
        val prevText: String,
        val nextText: String,
        val count: Int,
        val lastUsed: Long,
    ) {
        val id: String get() = "$prevText|$nextText"

        fun toMap(): Map<String, Any> = mapOf(
            "prevText" to prevText,
            "nextText" to nextText,
            "count" to count,
            "lastUsed" to lastUsed,
        )

        fun toJson(): JSONObject = JSONObject().apply {
            put("prevText", prevText)
            put("nextText", nextText)
            put("count", count)
            put("lastUsed", lastUsed)
        }
    }

    private class MemoryState(
        val entries: LinkedHashMap<String, WordEntry> = LinkedHashMap(),
        val bigrams: LinkedHashMap<String, BigramEntry> = LinkedHashMap(),
        val recentEmojis: MutableList<String> = mutableListOf(),
    )

    private val lock = Any()
    private val listeners = CopyOnWriteArraySet<Listener>()
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private var cachedState: MemoryState? = null

    fun addListener(listener: Listener) {
        listeners.add(listener)
    }

    fun removeListener(listener: Listener) {
        listeners.remove(listener)
    }

    fun loadSnapshot(context: Context): Map<String, Any> = synchronized(lock) {
        val state = ensureLoadedLocked(context)
        buildSnapshotMapLocked(state)
    }

    fun recordSelection(
        context: Context,
        pinyinKey: String,
        text: String,
        isUserPhrase: Boolean,
        previousText: String?,
        timestampMs: Long,
        excludeListener: Listener? = null,
    ): Map<String, Any> {
        val cleanKey = pinyinKey.trim().lowercase()
        val cleanText = text.trim()
        if (cleanKey.isEmpty() || cleanText.isEmpty()) {
            return loadSnapshot(context)
        }
        val now = if (timestampMs > 0L) timestampMs else System.currentTimeMillis()
        val snapshot: Map<String, Any>
        val serialized: String
        synchronized(lock) {
            val state = ensureLoadedLocked(context)
            val id = "$cleanKey|$cleanText"
            val existing = state.entries[id]
            state.entries[id] = WordEntry(
                pinyinKey = cleanKey,
                text = cleanText,
                count = (existing?.count ?: 0) + 1,
                lastUsed = maxOf(existing?.lastUsed ?: 0L, now),
                isUserPhrase = (existing?.isUserPhrase ?: false) || isUserPhrase,
            )
            trimEntriesLocked(state)

            val cleanPrev = previousText?.trim()
            if (!cleanPrev.isNullOrEmpty() && isValidBigramToken(cleanPrev) && isValidBigramToken(cleanText)) {
                val bigramId = "$cleanPrev|$cleanText"
                val existingBigram = state.bigrams[bigramId]
                state.bigrams[bigramId] = BigramEntry(
                    prevText = cleanPrev,
                    nextText = cleanText,
                    count = (existingBigram?.count ?: 0) + 1,
                    lastUsed = maxOf(existingBigram?.lastUsed ?: 0L, now),
                )
                trimBigramsLocked(state)
            }

            snapshot = buildSnapshotMapLocked(state)
            serialized = serializeStateLocked(state)
        }
        schedulePersist(context, serialized)
        notifyListeners(snapshot, excludeListener)
        return snapshot
    }

    fun recordRecentEmoji(
        context: Context,
        emoji: String,
        excludeListener: Listener? = null,
    ): Map<String, Any> {
        val clean = emoji.trim()
        if (clean.isEmpty()) return loadSnapshot(context)
        val snapshot: Map<String, Any>
        val serialized: String
        synchronized(lock) {
            val state = ensureLoadedLocked(context)
            state.recentEmojis.remove(clean)
            state.recentEmojis.add(0, clean)
            while (state.recentEmojis.size > MAX_RECENT_EMOJIS) {
                state.recentEmojis.removeAt(state.recentEmojis.lastIndex)
            }
            snapshot = buildSnapshotMapLocked(state)
            serialized = serializeStateLocked(state)
        }
        schedulePersist(context, serialized)
        notifyListeners(snapshot, excludeListener)
        return snapshot
    }

    fun deleteEntry(
        context: Context,
        pinyinKey: String,
        text: String,
        excludeListener: Listener? = null,
    ): Map<String, Any> {
        val cleanKey = pinyinKey.trim().lowercase()
        val cleanText = text.trim()
        if (cleanKey.isEmpty() || cleanText.isEmpty()) {
            return loadSnapshot(context)
        }
        val snapshot: Map<String, Any>
        val serialized: String
        synchronized(lock) {
            val state = ensureLoadedLocked(context)
            state.entries.remove("$cleanKey|$cleanText")
            val stillHasText = state.entries.values.any { it.text == cleanText }
            if (!stillHasText) {
                val toRemove = state.bigrams.entries
                    .filter { it.value.prevText == cleanText || it.value.nextText == cleanText }
                    .map { it.key }
                for (key in toRemove) {
                    state.bigrams.remove(key)
                }
            }
            snapshot = buildSnapshotMapLocked(state)
            serialized = serializeStateLocked(state)
        }
        schedulePersist(context, serialized)
        notifyListeners(snapshot, excludeListener)
        return snapshot
    }

    fun clearAll(
        context: Context,
        excludeListener: Listener? = null,
    ): Map<String, Any> {
        val snapshot: Map<String, Any>
        val serialized: String
        synchronized(lock) {
            val state = ensureLoadedLocked(context)
            state.entries.clear()
            state.bigrams.clear()
            state.recentEmojis.clear()
            snapshot = buildSnapshotMapLocked(state)
            serialized = serializeStateLocked(state)
        }
        schedulePersist(context, serialized)
        notifyListeners(snapshot, excludeListener)
        return snapshot
    }

    private fun ensureLoadedLocked(context: Context): MemoryState {
        cachedState?.let { return it }
        val state = readFromDisk(context.applicationContext)
        cachedState = state
        return state
    }

    private fun readFromDisk(appContext: Context): MemoryState {
        val state = MemoryState()
        val file = File(appContext.filesDir, FILE_NAME)
        if (!file.exists()) return state
        runCatching {
            val stored = file.readText(Charsets.UTF_8)
            if (stored.isBlank()) return@runCatching
            val raw = ImeSecureCrypto.decrypt(stored) ?: return@runCatching
            if (raw.isBlank()) return@runCatching
            val root = JSONObject(raw)

            val entriesArr = root.optJSONArray("entries")
            if (entriesArr != null) {
                for (i in 0 until entriesArr.length()) {
                    val obj = entriesArr.optJSONObject(i) ?: continue
                    val pinyinKey = obj.optString("pinyinKey").trim().lowercase()
                    val text = obj.optString("text").trim()
                    if (pinyinKey.isEmpty() || text.isEmpty()) continue
                    val entry = WordEntry(
                        pinyinKey = pinyinKey,
                        text = text,
                        count = obj.optInt("count", 1).coerceAtLeast(1),
                        lastUsed = obj.optLong("lastUsed", 0L),
                        isUserPhrase = obj.optBoolean("isUserPhrase", false),
                    )
                    state.entries[entry.id] = entry
                }
            }

            val bigramsArr = root.optJSONArray("bigrams")
            if (bigramsArr != null) {
                for (i in 0 until bigramsArr.length()) {
                    val obj = bigramsArr.optJSONObject(i) ?: continue
                    val prevText = obj.optString("prevText").trim()
                    val nextText = obj.optString("nextText").trim()
                    if (prevText.isEmpty() || nextText.isEmpty()) continue
                    val bigram = BigramEntry(
                        prevText = prevText,
                        nextText = nextText,
                        count = obj.optInt("count", 1).coerceAtLeast(1),
                        lastUsed = obj.optLong("lastUsed", 0L),
                    )
                    state.bigrams[bigram.id] = bigram
                }
            }

            val emojisArr = root.optJSONArray("recentEmojis")
            if (emojisArr != null) {
                for (i in 0 until emojisArr.length()) {
                    val emoji = emojisArr.optString(i).trim()
                    if (emoji.isNotEmpty() && !state.recentEmojis.contains(emoji)) {
                        state.recentEmojis.add(emoji)
                        if (state.recentEmojis.size >= MAX_RECENT_EMOJIS) break
                    }
                }
            }
        }
        trimEntriesLocked(state)
        trimBigramsLocked(state)
        return state
    }

    private fun trimEntriesLocked(state: MemoryState) {
        if (state.entries.size <= MAX_ENTRIES) return
        val sorted = state.entries.values.sortedWith(
            compareByDescending<WordEntry> { it.count * 10 + if (it.isUserPhrase) 20 else 0 }
                .thenByDescending { it.lastUsed }
        )
        state.entries.clear()
        for (entry in sorted.take(MAX_ENTRIES)) {
            state.entries[entry.id] = entry
        }
    }

    private fun trimBigramsLocked(state: MemoryState) {
        if (state.bigrams.size <= MAX_BIGRAMS) return
        val sorted = state.bigrams.values.sortedWith(
            compareByDescending<BigramEntry> { it.count }
                .thenByDescending { it.lastUsed }
        )
        state.bigrams.clear()
        for (bigram in sorted.take(MAX_BIGRAMS)) {
            state.bigrams[bigram.id] = bigram
        }
    }

    private fun isValidBigramToken(token: String): Boolean {
        val codePointCount = token.codePointCount(0, token.length)
        if (codePointCount < 1 || codePointCount > 4) return false
        var offset = 0
        while (offset < token.length) {
            val cp = token.codePointAt(offset)
            if (cp < 0x4E00 || cp > 0x9FA5) return false
            offset += Character.charCount(cp)
        }
        return true
    }

    private fun buildSnapshotMapLocked(state: MemoryState): Map<String, Any> {
        val sortedEntries = state.entries.values.sortedWith(
            compareByDescending<WordEntry> { it.count }
                .thenByDescending { it.lastUsed }
        )
        val sortedBigrams = state.bigrams.values.sortedWith(
            compareByDescending<BigramEntry> { it.count }
                .thenByDescending { it.lastUsed }
        )
        return mapOf(
            "entries" to sortedEntries.map { it.toMap() },
            "bigrams" to sortedBigrams.map { it.toMap() },
            "recentEmojis" to state.recentEmojis.toList(),
        )
    }

    private fun serializeStateLocked(state: MemoryState): String {
        val root = JSONObject()
        val entriesArr = JSONArray()
        for (entry in state.entries.values) {
            entriesArr.put(entry.toJson())
        }
        root.put("entries", entriesArr)

        val bigramsArr = JSONArray()
        for (bigram in state.bigrams.values) {
            bigramsArr.put(bigram.toJson())
        }
        root.put("bigrams", bigramsArr)

        val emojisArr = JSONArray()
        for (emoji in state.recentEmojis) {
            emojisArr.put(emoji)
        }
        root.put("recentEmojis", emojisArr)
        return root.toString()
    }

    private fun schedulePersist(context: Context, serialized: String) {
        val appContext = context.applicationContext
        ioExecutor.execute {
            runCatching {
                val encrypted = ImeSecureCrypto.encrypt(serialized)
                val target = File(appContext.filesDir, FILE_NAME)
                val temp = File(appContext.filesDir, "$FILE_NAME.tmp")
                temp.writeText(encrypted, Charsets.UTF_8)
                if (!temp.renameTo(target)) {
                    target.writeText(encrypted, Charsets.UTF_8)
                    temp.delete()
                }
            }
        }
    }

    private fun notifyListeners(snapshot: Map<String, Any>, exclude: Listener?) {
        listeners.forEach { listener ->
            if (listener !== exclude) {
                listener.onTypingMemoryUpdated(snapshot)
            }
        }
    }
}
