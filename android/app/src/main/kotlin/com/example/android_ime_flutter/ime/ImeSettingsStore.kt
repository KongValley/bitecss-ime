package com.example.android_ime_flutter.ime

import android.content.Context
import java.util.concurrent.CopyOnWriteArraySet

object ImeSettingsStore {
    private const val PREFS_NAME = "flutter_ime_prefs"
    private const val KEY_HEIGHT_MODE = "heightMode"
    private const val KEY_HAPTIC_ENABLED = "hapticEnabled"
    private const val KEY_HAPTIC_STRENGTH = "hapticStrength"
    private const val KEY_SOUND_ENABLED = "soundEnabled"
    private const val KEY_KEY_ANIMATION_ENABLED = "keyAnimationEnabled"
    private const val KEY_KEY_PREVIEW_ENABLED = "keyPreviewEnabled"
    private const val KEY_THEME_MODE = "themeMode"
    private const val KEY_SKIN = "skin"
    private const val KEY_DEFAULT_LANGUAGE = "defaultLanguage"
    private const val KEY_LAYOUT_MODE = "layoutMode"
    private const val KEY_CLIPBOARD_ENABLED = "clipboardEnabled"
    private const val KEY_BOTTOM_CLIPBOARD_BAR_ENABLED = "bottomClipboardBarEnabled"
    private const val KEY_TYPING_MEMORY_ENABLED = "typingMemoryEnabled"
    private const val KEY_HIDE_COMPOSING_TEXT = "hideComposingText"
    private const val KEY_SECURE_WINDOW_ENABLED = "secureWindowEnabled"
    private const val KEY_BLOCK_ACCESSIBILITY_SCRAPE = "blockAccessibilityScrape"
    private const val KEY_INCOGNITO_MODE = "incognitoMode"
    private const val KEY_HAND_MODE = "handMode"
    private const val KEY_HEIGHT_OFFSET = "heightOffset"
    private const val KEY_NUMBER_ROW = "numberRow"
    private const val KEY_EXPIRE_CLIPBOARD = "expireClipboard"

    fun interface Listener {
        fun onSettingsChanged(settings: Map<String, Any>)
    }

    private val listeners = CopyOnWriteArraySet<Listener>()

    fun addListener(listener: Listener) {
        listeners.add(listener)
    }

    fun removeListener(listener: Listener) {
        listeners.remove(listener)
    }

    fun load(context: Context): Map<String, Any> {
        val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return mapOf(
            KEY_HEIGHT_MODE to (prefs.getString(KEY_HEIGHT_MODE, "normal") ?: "normal"),
            KEY_HAPTIC_ENABLED to prefs.getBoolean(KEY_HAPTIC_ENABLED, true),
            KEY_HAPTIC_STRENGTH to (prefs.getString(KEY_HAPTIC_STRENGTH, "medium") ?: "medium"),
            KEY_SOUND_ENABLED to prefs.getBoolean(KEY_SOUND_ENABLED, true),
            KEY_KEY_ANIMATION_ENABLED to prefs.getBoolean(KEY_KEY_ANIMATION_ENABLED, true),
            KEY_KEY_PREVIEW_ENABLED to prefs.getBoolean(KEY_KEY_PREVIEW_ENABLED, true),
            KEY_THEME_MODE to (prefs.getString(KEY_THEME_MODE, "system") ?: "system"),
            KEY_SKIN to (prefs.getString(KEY_SKIN, "classic") ?: "classic"),
            KEY_DEFAULT_LANGUAGE to (prefs.getString(KEY_DEFAULT_LANGUAGE, "zh") ?: "zh"),
            KEY_LAYOUT_MODE to (prefs.getString(KEY_LAYOUT_MODE, "qwerty") ?: "qwerty"),
            KEY_CLIPBOARD_ENABLED to prefs.getBoolean(KEY_CLIPBOARD_ENABLED, true),
            KEY_BOTTOM_CLIPBOARD_BAR_ENABLED to prefs.getBoolean(KEY_BOTTOM_CLIPBOARD_BAR_ENABLED, false),
            KEY_TYPING_MEMORY_ENABLED to prefs.getBoolean(KEY_TYPING_MEMORY_ENABLED, true),
            KEY_HIDE_COMPOSING_TEXT to prefs.getBoolean(KEY_HIDE_COMPOSING_TEXT, true),
            KEY_SECURE_WINDOW_ENABLED to prefs.getBoolean(KEY_SECURE_WINDOW_ENABLED, true),
            KEY_BLOCK_ACCESSIBILITY_SCRAPE to prefs.getBoolean(KEY_BLOCK_ACCESSIBILITY_SCRAPE, true),
            KEY_INCOGNITO_MODE to prefs.getBoolean(KEY_INCOGNITO_MODE, false),
            KEY_HAND_MODE to (prefs.getString(KEY_HAND_MODE, "full") ?: "full"),
            KEY_HEIGHT_OFFSET to prefs.getInt(KEY_HEIGHT_OFFSET, 0),
            KEY_NUMBER_ROW to prefs.getBoolean(KEY_NUMBER_ROW, false),
            KEY_EXPIRE_CLIPBOARD to prefs.getBoolean(KEY_EXPIRE_CLIPBOARD, false),
        )
    }

    fun save(context: Context, values: Map<String, Any?>): Map<String, Any> {
        val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val editor = prefs.edit()
        (values[KEY_HEIGHT_MODE] as? String)?.let {
            if (it == "compact" || it == "normal" || it == "tall") {
                editor.putString(KEY_HEIGHT_MODE, it)
            }
        }
        (values[KEY_HAPTIC_ENABLED] as? Boolean)?.let {
            editor.putBoolean(KEY_HAPTIC_ENABLED, it)
        }
        (values[KEY_HAPTIC_STRENGTH] as? String)?.let {
            if (it == "light" || it == "medium" || it == "strong") {
                editor.putString(KEY_HAPTIC_STRENGTH, it)
            }
        }
        (values[KEY_SOUND_ENABLED] as? Boolean)?.let {
            editor.putBoolean(KEY_SOUND_ENABLED, it)
        }
        (values[KEY_KEY_ANIMATION_ENABLED] as? Boolean)?.let {
            editor.putBoolean(KEY_KEY_ANIMATION_ENABLED, it)
        }
        (values[KEY_KEY_PREVIEW_ENABLED] as? Boolean)?.let {
            editor.putBoolean(KEY_KEY_PREVIEW_ENABLED, it)
        }
        (values[KEY_THEME_MODE] as? String)?.let {
            if (it == "system" || it == "light" || it == "dark") {
                editor.putString(KEY_THEME_MODE, it)
            }
        }
        (values[KEY_SKIN] as? String)?.let {
            if (it == "classic" || it == "pixel" || it == "yahei") {
                editor.putString(KEY_SKIN, it)
            }
        }
        (values[KEY_DEFAULT_LANGUAGE] as? String)?.let {
            if (it == "zh" || it == "en") {
                editor.putString(KEY_DEFAULT_LANGUAGE, it)
            }
        }
        (values[KEY_LAYOUT_MODE] as? String)?.let {
            if (it == "qwerty" || it == "nineKey") {
                editor.putString(KEY_LAYOUT_MODE, it)
            }
        }
        (values[KEY_CLIPBOARD_ENABLED] as? Boolean)?.let {
            editor.putBoolean(KEY_CLIPBOARD_ENABLED, it)
        }
        (values[KEY_BOTTOM_CLIPBOARD_BAR_ENABLED] as? Boolean)?.let {
            editor.putBoolean(KEY_BOTTOM_CLIPBOARD_BAR_ENABLED, it)
        }
        (values[KEY_TYPING_MEMORY_ENABLED] as? Boolean)?.let {
            editor.putBoolean(KEY_TYPING_MEMORY_ENABLED, it)
        }
        (values[KEY_HIDE_COMPOSING_TEXT] as? Boolean)?.let {
            editor.putBoolean(KEY_HIDE_COMPOSING_TEXT, it)
        }
        (values[KEY_SECURE_WINDOW_ENABLED] as? Boolean)?.let {
            editor.putBoolean(KEY_SECURE_WINDOW_ENABLED, it)
        }
        (values[KEY_BLOCK_ACCESSIBILITY_SCRAPE] as? Boolean)?.let {
            editor.putBoolean(KEY_BLOCK_ACCESSIBILITY_SCRAPE, it)
        }
        (values[KEY_INCOGNITO_MODE] as? Boolean)?.let {
            editor.putBoolean(KEY_INCOGNITO_MODE, it)
        }
        (values[KEY_HAND_MODE] as? String)?.let {
            if (it in setOf("full", "left", "right")) editor.putString(KEY_HAND_MODE, it)
        }
        (values[KEY_HEIGHT_OFFSET] as? Number)?.let {
            editor.putInt(KEY_HEIGHT_OFFSET, it.toInt().coerceIn(-24, 36))
        }
        (values[KEY_NUMBER_ROW] as? Boolean)?.let { editor.putBoolean(KEY_NUMBER_ROW, it) }
        (values[KEY_EXPIRE_CLIPBOARD] as? Boolean)?.let { editor.putBoolean(KEY_EXPIRE_CLIPBOARD, it) }
        editor.apply()

        val updated = load(context)
        listeners.forEach { it.onSettingsChanged(updated) }
        return updated
    }

    fun keyboardHeightDp(
        heightMode: String,
        isLandscape: Boolean,
        bottomClipboardBarEnabled: Boolean = false,
        heightOffset: Int = 0,
        numberRow: Boolean = false,
    ): Int {
        val extraBottom = if (bottomClipboardBarEnabled) {
            if (isLandscape) 34 else 40
        } else {
            0
        }
        val base = if (isLandscape) {
            when (heightMode) {
                "compact" -> 236
                "tall" -> 276
                else -> 256
            }
        } else {
            when (heightMode) {
                "compact" -> 274
                "tall" -> 326
                else -> 298
            }
        }
        val extraKeys = if (isLandscape) 0 else heightOffset.coerceIn(-24, 36) + if (numberRow) 42 else 0
        return base + extraBottom + extraKeys
    }
}
