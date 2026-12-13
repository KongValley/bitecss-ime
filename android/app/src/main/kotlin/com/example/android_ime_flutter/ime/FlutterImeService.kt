package com.example.android_ime_flutter.ime

import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Intent
import android.content.res.Configuration
import android.inputmethodservice.InputMethodService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.text.InputType
import android.util.TypedValue
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.FrameLayout
import com.example.android_ime_flutter.MainActivity
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.text.BreakIterator
import kotlin.math.abs
import kotlin.math.roundToInt

class FlutterImeService : InputMethodService(), MethodChannel.MethodCallHandler {
    companion object {
        private const val CHANNEL_NAME = "android_ime_flutter/ime"
        private const val DART_ENTRYPOINT = "imeMain"
        private const val REFRESH_IDLE_MS = 1500L
        private val editorActions = setOf(
            "commitText", "setComposingText", "finishComposingText", "deleteSurroundingText",
            "performEnterAction", "moveCursor", "contextMenuAction", "recordTypingSelection",
            "recordRecentEmoji",
        )
    }

    private var flutterEngine: FlutterEngine? = null
    private var methodChannel: MethodChannel? = null
    private var containerView: FrameLayout? = null
    private var imeFlutterView: ImeFlutterView? = null

    private var hasComposingText = false
    private var sessionId = 0L
    private var lastSelfEditUptimeMs = 0L
    private var currentEditorInfo: EditorInfo? = null
    private var keyboardHeightPx = 0
    private var bottomInsetPx = 0
    private var leftInsetPx = 0
    private var rightInsetPx = 0
    private var currentBackdropColor: Int = 0xFFF0F2F7.toInt()
    private var currentBackdropDark: Boolean = false
    private var cachedSettings: Map<String, Any> = emptyMap()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var typingRefreshRate = 0f
    private val releaseRefreshRate = Runnable { setTypingRefreshRate(0f) }
    private var clipboardManager: ClipboardManager? = null

    private val settingsListener = ImeSettingsStore.Listener { updated ->
        mainHandler.post {
            cachedSettings = updated
            updateKeyboardHeightFromSettings(updated)
            applyPrivacyProtections(updated)
            methodChannel?.invokeMethod("onSettingsChanged", updated)
        }
    }

    private val clipboardStoreListener = ImeClipboardStore.Listener { snapshot ->
        mainHandler.post {
            methodChannel?.invokeMethod("onClipboardUpdated", snapshot)
        }
    }

    private val typingMemoryStoreListener = ImeTypingMemoryStore.Listener { snapshot ->
        mainHandler.post {
            methodChannel?.invokeMethod("onTypingMemoryUpdated", snapshot)
        }
    }

    private val primaryClipChangedListener = ClipboardManager.OnPrimaryClipChangedListener {
        capturePrimaryClip()
    }

    override fun onCreate() {
        super.onCreate()

        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationComplete(applicationContext, null)

        val engine = FlutterEngine(this, null, false)
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler(this)

        flutterEngine = engine
        methodChannel = channel

        val entrypoint = DartExecutor.DartEntrypoint(loader.findAppBundlePath(), DART_ENTRYPOINT)
        engine.dartExecutor.executeDartEntrypoint(entrypoint)

        ImeSettingsStore.addListener(settingsListener)
        ImeClipboardStore.addListener(clipboardStoreListener)
        ImeTypingMemoryStore.addListener(typingMemoryStoreListener)
        clipboardManager = (getSystemService(CLIPBOARD_SERVICE) as? ClipboardManager)?.also {
            it.addPrimaryClipChangedListener(primaryClipChangedListener)
        }
        cachedSettings = ImeSettingsStore.load(this)
        updateKeyboardHeightFromSettings(cachedSettings)
    }

    override fun onEvaluateFullscreenMode(): Boolean = false

    override fun onCreateInputView(): View {
        imeFlutterView?.detachFromFlutterEngine()

        val engine = flutterEngine
        val flutterView = ImeFlutterView(this)
        if (engine != null) {
            flutterView.attachToFlutterEngine(engine)
        }
        imeFlutterView = flutterView

        val currentSettings = ImeSettingsStore.load(this)
        cachedSettings = currentSettings
        updateKeyboardHeightFromSettings(currentSettings)

        val blockAccessibility =
            (currentSettings["blockAccessibilityScrape"] as? Boolean) ?: true
        flutterView.setBlockAccessibilityScrape(blockAccessibility)

        val container = object : FrameLayout(this) {
            override fun dispatchTouchEvent(event: MotionEvent): Boolean {
                when (event.actionMasked) {
                    MotionEvent.ACTION_DOWN -> {
                        mainHandler.removeCallbacks(releaseRefreshRate)
                        setTypingRefreshRate(typingRefreshRate)
                    }
                    MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> scheduleRefreshRelease()
                }
                return super.dispatchTouchEvent(event)
            }

            override fun onRequestSendAccessibilityEvent(
                child: View,
                event: AccessibilityEvent,
            ): Boolean {
                val blocked = (cachedSettings["blockAccessibilityScrape"] as? Boolean) ?: true
                if (blocked) return false
                return super.onRequestSendAccessibilityEvent(child, event)
            }
        }
        container.filterTouchesWhenObscured = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            container.importantForAutofill = View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            container.importantForContentCapture =
                View.IMPORTANT_FOR_CONTENT_CAPTURE_NO_EXCLUDE_DESCENDANTS
        }
        container.importantForAccessibility = if (blockAccessibility) {
            View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        } else {
            View.IMPORTANT_FOR_ACCESSIBILITY_AUTO
        }
        container.setBackgroundColor(currentBackdropColor)
        container.layoutParams = ViewGroup.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            keyboardHeightPx + bottomInsetPx
        )

        flutterView.layoutParams = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            keyboardHeightPx
        )
        container.addView(flutterView)

        container.setOnApplyWindowInsetsListener { view, insets ->
            val left: Int
            val right: Int
            val bottom: Int
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val mask = WindowInsets.Type.navigationBars() or WindowInsets.Type.displayCutout()
                val barInsets = insets.getInsets(mask)
                left = barInsets.left
                right = barInsets.right
                bottom = barInsets.bottom
            } else {
                @Suppress("DEPRECATION")
                left = insets.systemWindowInsetLeft
                @Suppress("DEPRECATION")
                right = insets.systemWindowInsetRight
                @Suppress("DEPRECATION")
                bottom = insets.systemWindowInsetBottom
            }

            leftInsetPx = left
            rightInsetPx = right
            bottomInsetPx = bottom
            view.setPadding(leftInsetPx, 0, rightInsetPx, bottomInsetPx)
            applyContainerSize()

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                WindowInsets.CONSUMED
            } else {
                @Suppress("DEPRECATION")
                insets.consumeSystemWindowInsets()
            }
        }

        container.addOnAttachStateChangeListener(object : View.OnAttachStateChangeListener {
            override fun onViewAttachedToWindow(v: View) {
                v.requestApplyInsets()
                applySystemBarAppearance()
                applyPrivacyProtections(cachedSettings)
            }

            override fun onViewDetachedFromWindow(v: View) = Unit
        })

        containerView = container
        return container
    }

    override fun onStartInput(attribute: EditorInfo?, restarting: Boolean) {
        super.onStartInput(attribute, restarting)
        sessionId++
        hasComposingText = false
        currentEditorInfo = attribute
        methodChannel?.invokeMethod("onStartInput", buildEditorPayload(attribute))
    }

    override fun onStartInputView(info: EditorInfo?, restarting: Boolean) {
        super.onStartInputView(info, restarting)
        sessionId++
        currentEditorInfo = info
        val settings = ImeSettingsStore.load(this)
        cachedSettings = settings
        updateKeyboardHeightFromSettings(settings)
        applyPrivacyProtections(settings)
        flutterEngine?.lifecycleChannel?.appIsResumed()

        val payload = buildEditorPayload(info).toMutableMap()
        payload["settings"] = settings
        payload["isDarkTheme"] = isSystemDarkTheme()
        payload["isLandscape"] = isLandscapeMode()
        methodChannel?.invokeMethod("onStartInputView", payload)
    }

    override fun onWindowShown() {
        super.onWindowShown()
        updateTypingRefreshRate()
        flutterEngine?.lifecycleChannel?.appIsResumed()
        applySystemBarAppearance()
        applyPrivacyProtections(cachedSettings)
    }

    override fun onFinishInputView(finishingInput: Boolean) {
        sessionId++
        if (hasComposingText) {
            currentInputConnection?.finishComposingText()
            hasComposingText = false
        }
        methodChannel?.invokeMethod("onFinishInputView", null)
        flutterEngine?.lifecycleChannel?.appIsInactive()
        flutterEngine?.lifecycleChannel?.appIsPaused()
        super.onFinishInputView(finishingInput)
    }

    override fun onFinishInput() {
        sessionId++
        currentEditorInfo = null
        super.onFinishInput()
    }

    override fun onWindowHidden() {
        mainHandler.removeCallbacks(releaseRefreshRate)
        setTypingRefreshRate(0f)
        typingRefreshRate = 0f
        flutterEngine?.lifecycleChannel?.appIsInactive()
        flutterEngine?.lifecycleChannel?.appIsPaused()
        super.onWindowHidden()
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (isInputViewShown) updateTypingRefreshRate()
        val settings = ImeSettingsStore.load(this)
        cachedSettings = settings
        updateKeyboardHeightFromSettings(settings)
        methodChannel?.invokeMethod(
            "onConfigChanged",
            mapOf(
                "isDarkTheme" to isSystemDarkTheme(newConfig),
                "isLandscape" to (newConfig.orientation == Configuration.ORIENTATION_LANDSCAPE),
            )
        )
    }

    override fun onUpdateSelection(
        oldSelStart: Int,
        oldSelEnd: Int,
        newSelStart: Int,
        newSelEnd: Int,
        candidatesStart: Int,
        candidatesEnd: Int
    ) {
        super.onUpdateSelection(
            oldSelStart,
            oldSelEnd,
            newSelStart,
            newSelEnd,
            candidatesStart,
            candidatesEnd
        )
        if (!hasComposingText) {
            val selectionChanged = oldSelStart != newSelStart || oldSelEnd != newSelEnd
            val outsideRecentSelfEdit =
                SystemClock.uptimeMillis() - lastSelfEditUptimeMs > 180L
            if (selectionChanged && outsideRecentSelfEdit) {
                methodChannel?.invokeMethod("onSelectionReset", null)
            }
            return
        }

        val composingLost = candidatesStart == -1 && candidatesEnd == -1
        val cursorOutsideComposing =
            newSelStart < candidatesStart || newSelEnd > candidatesEnd || newSelStart != newSelEnd
        if (composingLost || cursorOutsideComposing) {
            hasComposingText = false
            methodChannel?.invokeMethod("onSelectionReset", null)
        }
    }

    override fun onDestroy() {
        mainHandler.removeCallbacks(releaseRefreshRate)
        ImeSettingsStore.removeListener(settingsListener)
        ImeClipboardStore.removeListener(clipboardStoreListener)
        ImeTypingMemoryStore.removeListener(typingMemoryStoreListener)
        clipboardManager?.removePrimaryClipChangedListener(primaryClipChangedListener)
        clipboardManager = null
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        imeFlutterView?.detachFromFlutterEngine()
        imeFlutterView = null
        containerView = null
        flutterEngine?.destroy()
        flutterEngine = null
        super.onDestroy()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method in editorActions &&
            (currentEditorInfo == null || call.argument<Number>("sessionId")?.toLong() != sessionId)
        ) {
            result.success(false)
            return
        }
        if (call.method == "recordTypingSelection" || call.method == "recordRecentEmoji") {
            if (isCurrentEditorPrivate() || cachedSettings["incognitoMode"] == true ||
                cachedSettings["typingMemoryEnabled"] != true
            ) {
                result.success(false)
                return
            }
        }
        when (call.method) {
            "commitText" -> {
                val text = call.argument<String>("text") ?: ""
                val newCursorPosition = call.argument<Int>("newCursorPosition") ?: 1
                lastSelfEditUptimeMs = SystemClock.uptimeMillis()
                val accepted = currentInputConnection?.commitText(text, newCursorPosition) == true
                if (accepted) hasComposingText = false
                result.success(accepted)
            }
            "setComposingText" -> {
                val text = call.argument<String>("text") ?: ""
                val newCursorPosition = call.argument<Int>("newCursorPosition") ?: 1
                lastSelfEditUptimeMs = SystemClock.uptimeMillis()
                val accepted = currentInputConnection?.setComposingText(text, newCursorPosition) == true
                if (accepted) hasComposingText = text.isNotEmpty()
                result.success(accepted)
            }
            "finishComposingText" -> {
                hasComposingText = false
                lastSelfEditUptimeMs = SystemClock.uptimeMillis()
                currentInputConnection?.finishComposingText()
                result.success(true)
            }
            "deleteSurroundingText" -> {
                val beforeLength = call.argument<Int>("beforeLength") ?: 1
                val afterLength = call.argument<Int>("afterLength") ?: 0
                lastSelfEditUptimeMs = SystemClock.uptimeMillis()
                handleDeleteSurroundingText(beforeLength, afterLength)
                result.success(true)
            }
            "performEnterAction" -> {
                lastSelfEditUptimeMs = SystemClock.uptimeMillis()
                handlePerformEnterAction()
                result.success(true)
            }
            "moveCursor" -> {
                val delta = call.argument<Int>("delta") ?: 0
                handleMoveCursor(delta)
                result.success(true)
            }
            "contextMenuAction" -> {
                val action = call.argument<String>("action") ?: ""
                handleContextMenuAction(action)
                result.success(true)
            }
            "hideKeyboard" -> {
                requestHideSelf(0)
                result.success(true)
            }
            "showInputMethodPicker" -> {
                val imm = getSystemService(INPUT_METHOD_SERVICE) as? InputMethodManager
                imm?.showInputMethodPicker()
                result.success(true)
            }
            "switchToNextInputMethod" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    val switched = switchToNextInputMethod(false)
                    if (!switched) {
                        val imm = getSystemService(INPUT_METHOD_SERVICE) as? InputMethodManager
                        imm?.showInputMethodPicker()
                    }
                } else {
                    val imm = getSystemService(INPUT_METHOD_SERVICE) as? InputMethodManager
                    imm?.showInputMethodPicker()
                }
                result.success(true)
            }
            "keyFeedback" -> {
                val type = call.argument<String>("type") ?: "standard"
                val settings = cachedSettings.ifEmpty {
                    ImeSettingsStore.load(this).also { cachedSettings = it }
                }
                ImeFeedbackPlayer.play(this, imeFlutterView, type, settings)
                result.success(true)
            }
            "hapticFeedback" -> {
                val settings = cachedSettings.ifEmpty {
                    ImeSettingsStore.load(this).also { cachedSettings = it }
                }
                ImeFeedbackPlayer.play(this, imeFlutterView, "standard", settings)
                result.success(true)
            }
            "updateKeyboardHeight" -> {
                val heightDp = (call.argument<Number>("heightDp")?.toFloat()) ?: 338f
                keyboardHeightPx = dpToPx(heightDp)
                applyContainerSize()
                result.success(true)
            }
            "updateSystemBarColor" -> {
                val color = (call.argument<Number>("color")?.toInt()) ?: currentBackdropColor
                val isDark = call.argument<Boolean>("isDark") ?: false
                currentBackdropColor = color
                currentBackdropDark = isDark
                containerView?.setBackgroundColor(color)
                applySystemBarAppearance()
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
            "openSettings" -> {
                requestHideSelf(0)
                val intent = Intent(this, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(intent)
                result.success(true)
            }
            else -> ImeDataChannel.dispatch(this, call, result, typingMemoryStoreListener, fromKeyboard = true)
        }
    }

    private fun capturePrimaryClip() {
        runCatching {
            val settings = ImeSettingsStore.load(this)
            if (settings["clipboardEnabled"] != true) return
            if (settings["incognitoMode"] == true) return
            if (isCurrentEditorPrivate()) return
            val manager = clipboardManager ?: return
            val clip = manager.primaryClip ?: return
            if (clip.itemCount <= 0) return
            if (clip.description.extras?.getBoolean(ClipDescription.EXTRA_IS_SENSITIVE, false) == true) return
            val text = clip.getItemAt(0).text?.toString() ?: return
            if (text.length > 8192 || text.isBlank()) return
            val app = applicationContext
            ImeDataChannel.worker.execute {
                if (!ImeSecureCrypto.isLikelySensitiveSecret(text)) {
                    runCatching { ImeClipboardStore.addClip(app, text) }
                }
            }
        }
    }

    private fun isCurrentEditorPrivate(): Boolean {
        val info = currentEditorInfo ?: return false
        val inputType = info.inputType
        val inputClass = inputType and InputType.TYPE_MASK_CLASS
        val variation = inputType and InputType.TYPE_MASK_VARIATION
        val isPassword = (inputClass == InputType.TYPE_CLASS_TEXT && (
            variation == InputType.TYPE_TEXT_VARIATION_PASSWORD ||
                variation == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD ||
                variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD
            )) || (inputClass == InputType.TYPE_CLASS_NUMBER &&
            variation == InputType.TYPE_NUMBER_VARIATION_PASSWORD)
        val noLearning = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            (info.imeOptions and EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING) != 0
        return isPassword || noLearning
    }

    private fun applyPrivacyProtections(settings: Map<String, Any>) {
        val secureWindow = (settings["secureWindowEnabled"] as? Boolean) ?: true
        val blockAccessibility = (settings["blockAccessibilityScrape"] as? Boolean) ?: true

        imeFlutterView?.setBlockAccessibilityScrape(blockAccessibility)
        imeFlutterView?.filterTouchesWhenObscured = true
        containerView?.filterTouchesWhenObscured = true
        containerView?.importantForAccessibility = if (blockAccessibility) {
            View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        } else {
            View.IMPORTANT_FOR_ACCESSIBILITY_AUTO
        }

        val dialogWindow = window?.window ?: return
        if (secureWindow) {
            dialogWindow.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            dialogWindow.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            runCatching {
                dialogWindow.setHideOverlayWindows(secureWindow)
            }
        }
    }

    private fun handleDeleteSurroundingText(beforeLength: Int, afterLength: Int) {
        val ic = currentInputConnection ?: return
        val selected = ic.getSelectedText(0)
        if (!selected.isNullOrEmpty()) {
            ic.commitText("", 1)
            return
        }
        if (beforeLength == 1 && afterLength == 0) {
            val textBefore = ic.getTextBeforeCursor(16, 0)
            if (!textBefore.isNullOrEmpty()) {
                val str = textBefore.toString()
                val iterator = BreakIterator.getCharacterInstance()
                iterator.setText(str)
                val end = iterator.last()
                val start = iterator.previous()
                val deleteCount = if (start != BreakIterator.DONE && end > start) {
                    end - start
                } else {
                    1
                }
                ic.deleteSurroundingText(deleteCount, 0)
                return
            }
        }
        ic.deleteSurroundingText(beforeLength, afterLength)
    }

    private fun handlePerformEnterAction() {
        val ic = currentInputConnection ?: return
        val info = currentInputEditorInfo
        if (info == null) {
            sendDownUpKeyEvents(KeyEvent.KEYCODE_ENTER)
            return
        }

        val noEnterAction = (info.imeOptions and EditorInfo.IME_FLAG_NO_ENTER_ACTION) != 0
        val isMultiline = (info.inputType and InputType.TYPE_MASK_CLASS) == InputType.TYPE_CLASS_TEXT &&
            (info.inputType and InputType.TYPE_TEXT_FLAG_MULTI_LINE) != 0
        val action = info.imeOptions and EditorInfo.IME_MASK_ACTION

        if (noEnterAction) {
            ic.commitText("\n", 1)
            return
        }

        when (action) {
            EditorInfo.IME_ACTION_SEARCH,
            EditorInfo.IME_ACTION_GO,
            EditorInfo.IME_ACTION_SEND,
            EditorInfo.IME_ACTION_NEXT,
            EditorInfo.IME_ACTION_DONE,
            EditorInfo.IME_ACTION_PREVIOUS -> ic.performEditorAction(action)
            else -> {
                if (isMultiline) {
                    ic.commitText("\n", 1)
                } else {
                    sendDownUpKeyEvents(KeyEvent.KEYCODE_ENTER)
                }
            }
        }
    }

    private fun handleMoveCursor(delta: Int) {
        if (delta == 0) return
        val keyCode = if (delta < 0) KeyEvent.KEYCODE_DPAD_LEFT else KeyEvent.KEYCODE_DPAD_RIGHT
        val steps = abs(delta).coerceAtMost(32)
        repeat(steps) {
            sendDownUpKeyEvents(keyCode)
        }
    }

    private fun handleContextMenuAction(action: String) {
        val ic = currentInputConnection ?: return
        val id = when (action) {
            "selectAll" -> android.R.id.selectAll
            "copy" -> android.R.id.copy
            "cut" -> android.R.id.cut
            "paste" -> android.R.id.paste
            else -> return
        }
        ic.performContextMenuAction(id)
    }

    private fun buildEditorPayload(info: EditorInfo?): Map<String, Any> {
        if (info == null) {
            return mapOf(
                "sessionId" to sessionId,
                "isPassword" to false,
                "isNumber" to false,
                "isEmail" to false,
                "isUri" to false,
                "isMultiline" to false,
                "autoCap" to false,
                "noPersonalizedLearning" to false,
                "imeAction" to "newline",
            )
        }

        val inputType = info.inputType
        val inputClass = inputType and InputType.TYPE_MASK_CLASS
        val variation = inputType and InputType.TYPE_MASK_VARIATION

        val isNumber = inputClass == InputType.TYPE_CLASS_NUMBER ||
            inputClass == InputType.TYPE_CLASS_PHONE ||
            inputClass == InputType.TYPE_CLASS_DATETIME

        val isPassword = (inputClass == InputType.TYPE_CLASS_TEXT && (
            variation == InputType.TYPE_TEXT_VARIATION_PASSWORD ||
                variation == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD ||
                variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD
            )) || (inputClass == InputType.TYPE_CLASS_NUMBER &&
            variation == InputType.TYPE_NUMBER_VARIATION_PASSWORD)

        val isEmail = inputClass == InputType.TYPE_CLASS_TEXT && (
            variation == InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS ||
                variation == InputType.TYPE_TEXT_VARIATION_WEB_EMAIL_ADDRESS
            )

        val isUri = inputClass == InputType.TYPE_CLASS_TEXT &&
            variation == InputType.TYPE_TEXT_VARIATION_URI

        val isMultiline = inputClass == InputType.TYPE_CLASS_TEXT &&
            (inputType and InputType.TYPE_TEXT_FLAG_MULTI_LINE) != 0

        val autoCap = inputClass == InputType.TYPE_CLASS_TEXT && (inputType and (
            InputType.TYPE_TEXT_FLAG_CAP_CHARACTERS or
                InputType.TYPE_TEXT_FLAG_CAP_WORDS or
                InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
            )) != 0

        val noEnterAction = (info.imeOptions and EditorInfo.IME_FLAG_NO_ENTER_ACTION) != 0
        val action = info.imeOptions and EditorInfo.IME_MASK_ACTION
        val imeAction = if (noEnterAction) {
            "newline"
        } else {
            when (action) {
                EditorInfo.IME_ACTION_SEARCH -> "search"
                EditorInfo.IME_ACTION_GO -> "go"
                EditorInfo.IME_ACTION_SEND -> "send"
                EditorInfo.IME_ACTION_NEXT -> "next"
                EditorInfo.IME_ACTION_DONE -> "done"
                EditorInfo.IME_ACTION_PREVIOUS -> "previous"
                else -> "newline"
            }
        }

        val noPersonalizedLearning = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            (info.imeOptions and EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING) != 0

        return mapOf(
            "sessionId" to sessionId,
            "isPassword" to isPassword,
            "isNumber" to isNumber,
            "isEmail" to isEmail,
            "isUri" to isUri,
            "isMultiline" to isMultiline,
            "autoCap" to autoCap,
            "noPersonalizedLearning" to noPersonalizedLearning,
            "imeAction" to imeAction,
        )
    }

    private fun updateKeyboardHeightFromSettings(settings: Map<String, Any>) {
        val heightMode = (settings["heightMode"] as? String) ?: "normal"
        val bottomClipboardBarEnabled =
            (settings["bottomClipboardBarEnabled"] as? Boolean) ?: false
        val heightDp = ImeSettingsStore.keyboardHeightDp(
            heightMode,
            isLandscapeMode(),
            bottomClipboardBarEnabled,
            settings["heightOffset"] as? Int ?: 0,
            settings["numberRow"] == true,
        )
        keyboardHeightPx = dpToPx(heightDp.toFloat())
        applyContainerSize()
    }

    private fun applyContainerSize() {
        val container = containerView ?: return
        val flutterView = imeFlutterView ?: return

        val viewParams = flutterView.layoutParams ?: FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            keyboardHeightPx
        )
        if (viewParams.height != keyboardHeightPx) {
            viewParams.height = keyboardHeightPx
            flutterView.layoutParams = viewParams
        }

        val totalHeight = keyboardHeightPx + bottomInsetPx
        val containerParams = container.layoutParams ?: ViewGroup.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            totalHeight
        )
        if (containerParams.height != totalHeight) {
            containerParams.height = totalHeight
            container.layoutParams = containerParams
        }
    }

    @Suppress("DEPRECATION")
    private fun updateTypingRefreshRate() {
        // onWindowShown may precede attachment. Use the IME window's display.
        val display = window?.window?.windowManager?.defaultDisplay ?: return
        val current = display.mode
        typingRefreshRate = display.supportedModes
            .filter { it.physicalWidth == current.physicalWidth &&
                it.physicalHeight == current.physicalHeight && it.refreshRate > 60.5f }
            .minByOrNull { abs(it.refreshRate - 120f) }?.refreshRate ?: 0f
        setTypingRefreshRate(typingRefreshRate)
        scheduleRefreshRelease()
    }

    private fun scheduleRefreshRelease() {
        mainHandler.removeCallbacks(releaseRefreshRate)
        if (typingRefreshRate > 0f) {
            mainHandler.postDelayed(releaseRefreshRate, REFRESH_IDLE_MS)
        }
    }

    private fun setTypingRefreshRate(rate: Float) {
        val imeWindow = window?.window ?: return
        val attributes = imeWindow.attributes
        if (attributes.preferredRefreshRate != rate) {
            attributes.preferredRefreshRate = rate
            imeWindow.attributes = attributes
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            imeFlutterView?.requestedFrameRate = rate
        }
    }

    private fun applySystemBarAppearance() {
        val dialogWindow = window?.window ?: return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            @Suppress("DEPRECATION")
            dialogWindow.navigationBarColor = currentBackdropColor
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val appearance = if (currentBackdropDark) {
                0
            } else {
                WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS
            }
            dialogWindow.insetsController?.setSystemBarsAppearance(
                appearance,
                WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS
            )
        }
    }

    private fun isSystemDarkTheme(config: Configuration = resources.configuration): Boolean {
        val nightMask = config.uiMode and Configuration.UI_MODE_NIGHT_MASK
        return nightMask == Configuration.UI_MODE_NIGHT_YES
    }

    private fun isLandscapeMode(config: Configuration = resources.configuration): Boolean {
        return config.orientation == Configuration.ORIENTATION_LANDSCAPE
    }

    private fun dpToPx(dp: Float): Int {
        return TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            dp,
            resources.displayMetrics
        ).roundToInt()
    }
}
