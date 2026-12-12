package com.example.android_ime_flutter.ime

import android.content.Context
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

object ImeDataChannel {
    val worker = Executors.newSingleThreadScheduledExecutor()

    fun dispatch(
        context: Context,
        call: MethodCall,
        result: MethodChannel.Result,
        listener: ImeTypingMemoryStore.Listener,
        fromKeyboard: Boolean = false,
    ) {
        val app = context.applicationContext
        worker.execute {
            try {
                val value = when (call.method) {
                    "getClipboardData" -> ImeClipboardStore.loadSnapshot(app)
                    "deleteClipboardItem" -> ImeClipboardStore.deleteClip(app, call.string("id"))
                    "togglePinClipboardItem" -> ImeClipboardStore.togglePinClip(app, call.string("id"))
                    "clearClipboardHistory" -> ImeClipboardStore.clearClips(app)
                    "addPhrase" -> ImeClipboardStore.addPhrase(app, call.string("text"))
                    "deletePhrase" -> ImeClipboardStore.deletePhrase(app, call.string("id"))
                    "togglePinPhrase" -> ImeClipboardStore.togglePinPhrase(app, call.string("id"))
                    "getTypingMemory" -> ImeTypingMemoryStore.loadSnapshot(app)
                    "recordTypingSelection" -> {
                        check(fromKeyboard)
                        ImeTypingMemoryStore.recordSelection(
                            app, call.string("pinyinKey"), call.string("text"),
                            call.argument<Boolean>("isUserPhrase") == true,
                            call.argument<String>("previousText"),
                            call.argument<Number>("timestampMs")?.toLong() ?: System.currentTimeMillis(),
                            listener,
                        )
                        true
                    }
                    "recordRecentEmoji" -> {
                        check(fromKeyboard)
                        ImeTypingMemoryStore.recordRecentEmoji(app, call.string("emoji"), listener)
                        true
                    }
                    "deleteTypingMemoryEntry" -> ImeTypingMemoryStore.deleteEntry(
                        app, call.string("pinyinKey"), call.string("text"), listener,
                    )
                    "clearTypingMemory" -> ImeTypingMemoryStore.clearAll(app, listener)
                    else -> return@execute result.notImplemented()
                }
                result.success(value)
            } catch (failure: Exception) {
                result.error("storage_unavailable", "Local data unavailable", null)
            }
        }
    }

    private fun MethodCall.string(name: String) = argument<String>(name).orEmpty()
}
