package com.example.android_ime_flutter.ime

import android.content.Context
import android.os.Build
import android.view.View
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityNodeProvider
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputConnection
import io.flutter.embedding.android.FlutterTextureView
import io.flutter.embedding.android.FlutterView

/**
 * Non-focusable FlutterView backed by FlutterTextureView so the IME window
 * never steals focus or opens an InputConnection of its own.
 *
 * Hardened against overlay tapjacking, Android ContentCapture/Autofill
 * inspection, and third-party AccessibilityService keystroke scraping.
 */
class ImeFlutterView(context: Context) : FlutterView(context, FlutterTextureView(context)) {
    @Volatile
    private var blockAccessibilityScrape: Boolean = true

    init {
        isFocusable = false
        isFocusableInTouchMode = false
        filterTouchesWhenObscured = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            importantForAutofill = View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            importantForContentCapture = View.IMPORTANT_FOR_CONTENT_CAPTURE_NO_EXCLUDE_DESCENDANTS
        }
        applyAccessibilityMode()
    }

    fun setBlockAccessibilityScrape(block: Boolean) {
        if (blockAccessibilityScrape == block) return
        blockAccessibilityScrape = block
        applyAccessibilityMode()
    }

    private fun applyAccessibilityMode() {
        importantForAccessibility = if (blockAccessibilityScrape) {
            View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        } else {
            View.IMPORTANT_FOR_ACCESSIBILITY_AUTO
        }
    }

    override fun onCheckIsTextEditor(): Boolean = false

    override fun onCreateInputConnection(outAttrs: EditorInfo): InputConnection? = null

    override fun dispatchPopulateAccessibilityEvent(event: AccessibilityEvent): Boolean {
        if (blockAccessibilityScrape) return true
        return super.dispatchPopulateAccessibilityEvent(event)
    }

    override fun sendAccessibilityEventUnchecked(event: AccessibilityEvent) {
        if (blockAccessibilityScrape) return
        super.sendAccessibilityEventUnchecked(event)
    }

    override fun onInitializeAccessibilityNodeInfo(info: AccessibilityNodeInfo) {
        super.onInitializeAccessibilityNodeInfo(info)
        if (blockAccessibilityScrape) {
            info.text = null
            info.contentDescription = null
            info.isVisibleToUser = false
        }
    }

    override fun getAccessibilityNodeProvider(): AccessibilityNodeProvider? {
        if (blockAccessibilityScrape) return null
        return super.getAccessibilityNodeProvider()
    }
}
