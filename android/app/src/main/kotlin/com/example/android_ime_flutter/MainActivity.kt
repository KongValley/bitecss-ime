package com.example.android_ime_flutter

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import android.view.inputmethod.InputMethodManager
import com.example.android_ime_flutter.ime.FlutterImeService
import com.example.android_ime_flutter.ime.ImeClipboardStore
import com.example.android_ime_flutter.ime.ImeFeedbackPlayer
import com.example.android_ime_flutter.ime.ImeSettingsStore
import com.example.android_ime_flutter.ime.ImeTypingMemoryStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_NAME = "android_ime_flutter/app"
    }

    private var methodChannel: MethodChannel? = null

    // The keyboard can change settings while this app is open (the 26 / 9-key
    // switch on its toolbar), so push every change to the Dart side.
    private val settingsListener = ImeSettingsStore.Listener { updated ->
        runOnUiThread {
            applyWindowSecurity(updated)
            methodChannel?.invokeMethod("onSettingsChanged", updated)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        applyWindowSecurity(ImeSettingsStore.load(this))
    }

    private fun applyWindowSecurity(settings: Map<String, Any>) {
        val secureWindow = (settings["secureWindowEnabled"] as? Boolean) ?: true
        if (secureWindow) {
            window?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window?.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        window?.decorView?.filterTouchesWhenObscured = secureWindow
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            runCatching {
                window?.setHideOverlayWindows(secureWindow)
            }
        }
    }

    private val typingMemoryListener = ImeTypingMemoryStore.Listener { snapshot ->
        runOnUiThread {
            methodChannel?.invokeMethod("onTypingMemoryUpdated", snapshot)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        methodChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getImeStatus" -> {
                    result.success(readImeStatus())
                }
                "openImeSettings" -> {
                    val intent = Intent(Settings.ACTION_INPUT_METHOD_SETTINGS).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(true)
                }
                "showImePicker" -> {
                    val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
                    imm?.showInputMethodPicker()
                    result.success(true)
                }
                "getSettings" -> {
                    result.success(ImeSettingsStore.load(this))
                }
                "saveSettings" -> {
                    @Suppress("UNCHECKED_CAST")
                    val values = (call.arguments as? Map<String, Any?>) ?: emptyMap()
                    result.success(ImeSettingsStore.save(this, values))
                }
                "previewFeedback" -> {
                    val type = call.argument<String>("type") ?: "standard"
                    ImeFeedbackPlayer.play(
                        this,
                        window?.decorView,
                        type,
                        ImeSettingsStore.load(this),
                    )
                    result.success(true)
                }
                "getClipboardData" -> {
                    result.success(ImeClipboardStore.loadSnapshot(this))
                }
                "addPhrase" -> {
                    val text = call.argument<String>("text") ?: ""
                    result.success(ImeClipboardStore.addPhrase(this, text))
                }
                "deletePhrase" -> {
                    val id = call.argument<String>("id") ?: ""
                    result.success(ImeClipboardStore.deletePhrase(this, id))
                }
                "togglePinPhrase" -> {
                    val id = call.argument<String>("id") ?: ""
                    result.success(ImeClipboardStore.togglePinPhrase(this, id))
                }
                "deleteClipboardItem" -> {
                    val id = call.argument<String>("id") ?: ""
                    result.success(ImeClipboardStore.deleteClip(this, id))
                }
                "clearClipboardHistory" -> {
                    result.success(ImeClipboardStore.clearClips(this))
                }
                "getTypingMemory" -> {
                    result.success(ImeTypingMemoryStore.loadSnapshot(this))
                }
                "deleteTypingMemoryEntry" -> {
                    val pinyinKey = call.argument<String>("pinyinKey") ?: ""
                    val text = call.argument<String>("text") ?: ""
                    result.success(
                        ImeTypingMemoryStore.deleteEntry(
                            context = this,
                            pinyinKey = pinyinKey,
                            text = text,
                            excludeListener = typingMemoryListener,
                        )
                    )
                }
                "clearTypingMemory" -> {
                    result.success(
                        ImeTypingMemoryStore.clearAll(
                            context = this,
                            excludeListener = typingMemoryListener,
                        )
                    )
                }
                else -> result.notImplemented()
            }
        }
        ImeSettingsStore.addListener(settingsListener)
        ImeTypingMemoryStore.addListener(typingMemoryListener)
    }

    override fun onDestroy() {
        ImeSettingsStore.removeListener(settingsListener)
        ImeTypingMemoryStore.removeListener(typingMemoryListener)
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        super.onDestroy()
    }

    private fun readImeStatus(): Map<String, Any> {
        val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
        val expectedComponent = ComponentName(this, FlutterImeService::class.java)
        val isEnabled = imm?.enabledInputMethodList?.any {
            it.component == expectedComponent
        } ?: false

        val defaultIme = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.DEFAULT_INPUT_METHOD
        )
        val isSelected = !defaultIme.isNullOrEmpty() &&
            ComponentName.unflattenFromString(defaultIme) == expectedComponent

        return mapOf(
            "isEnabled" to isEnabled,
            "isSelected" to isSelected,
            "imeId" to expectedComponent.flattenToShortString(),
        )
    }
}
