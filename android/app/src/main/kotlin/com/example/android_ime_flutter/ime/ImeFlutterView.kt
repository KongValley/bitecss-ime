package com.example.android_ime_flutter.ime

import android.content.Context
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputConnection
import io.flutter.embedding.android.FlutterTextureView
import io.flutter.embedding.android.FlutterView

/**
 * Non-focusable FlutterView backed by FlutterTextureView so the IME window
 * never steals focus or opens an InputConnection of its own.
 */
class ImeFlutterView(context: Context) : FlutterView(context, FlutterTextureView(context)) {
    init {
        isFocusable = false
        isFocusableInTouchMode = false
    }

    override fun onCheckIsTextEditor(): Boolean = false

    override fun onCreateInputConnection(outAttrs: EditorInfo): InputConnection? = null
}
