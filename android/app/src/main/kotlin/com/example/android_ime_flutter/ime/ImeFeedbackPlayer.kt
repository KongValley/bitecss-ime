package com.example.android_ime_flutter.ime

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.view.HapticFeedbackConstants
import android.view.View

/**
 * Plays differentiated haptic and system key-click audio feedback for IME keys.
 *
 * Uses [VibrationEffect] when the device has a vibrator so strength levels
 * (`light` / `medium` / `strong`) produce noticeably different tactile feels,
 * falling back cleanly to [View.performHapticFeedback] when unavailable.
 */
object ImeFeedbackPlayer {
    private data class HapticProfile(val durationMs: Long, val amplitude: Int)

    fun play(
        context: Context,
        view: View?,
        type: String,
        settings: Map<String, Any>,
    ) {
        val hapticEnabled = settings["hapticEnabled"] == true
        val strength = (settings["hapticStrength"] as? String) ?: "medium"
        val soundEnabled = settings["soundEnabled"] == true

        if (hapticEnabled) {
            playHaptic(context, view, type, strength)
        }
        if (soundEnabled && type != "cursorTick") {
            playSound(context, type)
        }
    }

    private fun playHaptic(
        context: Context,
        view: View?,
        type: String,
        strength: String,
    ) {
        val vibrated = runCatching {
            val vibrator = resolveVibrator(context)
            if (vibrator == null || !vibrator.hasVibrator()) return@runCatching false

            val profile = profileFor(type, strength)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val primitive = when (type) {
                    "cursorTick" -> VibrationEffect.Composition.PRIMITIVE_TICK
                    else -> VibrationEffect.Composition.PRIMITIVE_CLICK
                }
                val effect = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
                    vibrator.arePrimitivesSupported(primitive).firstOrNull() == true
                ) {
                    VibrationEffect.startComposition()
                        .addPrimitive(
                            primitive,
                            (profile.amplitude / 255f).coerceIn(0.15f, 1f),
                        )
                        .compose()
                } else {
                    val amplitude = if (vibrator.hasAmplitudeControl()) {
                        profile.amplitude.coerceIn(1, 255)
                    } else {
                        VibrationEffect.DEFAULT_AMPLITUDE
                    }
                    VibrationEffect.createOneShot(profile.durationMs, amplitude)
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    val attrs = VibrationAttributes.Builder()
                        .setUsage(VibrationAttributes.USAGE_TOUCH)
                        .build()
                    vibrator.vibrate(effect, attrs)
                } else {
                    @Suppress("DEPRECATION")
                    val audioAttrs = AudioAttributes.Builder()
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                        .build()
                    @Suppress("DEPRECATION")
                    vibrator.vibrate(effect, audioAttrs)
                }
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(profile.durationMs)
            }
            true
        }.getOrDefault(false)

        if (!vibrated) {
            val constant = when (type) {
                "longPress" -> HapticFeedbackConstants.LONG_PRESS
                "cursorTick" -> HapticFeedbackConstants.CLOCK_TICK
                else -> HapticFeedbackConstants.KEYBOARD_TAP
            }
            view?.performHapticFeedback(constant)
        }
    }

    private fun playSound(context: Context, type: String) {
        runCatching {
            val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                ?: return
            val effect = when (type) {
                "delete" -> AudioManager.FX_KEYPRESS_DELETE
                "space" -> AudioManager.FX_KEYPRESS_SPACEBAR
                "return" -> AudioManager.FX_KEYPRESS_RETURN
                "function", "longPress" -> AudioManager.FX_KEY_CLICK
                else -> AudioManager.FX_KEYPRESS_STANDARD
            }
            audioManager.playSoundEffect(effect)
        }
    }

    private fun resolveVibrator(context: Context): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val manager = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            manager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun profileFor(type: String, strength: String): HapticProfile {
        return when (type) {
            "cursorTick" -> when (strength) {
                "light" -> HapticProfile(6L, 38)
                "strong" -> HapticProfile(11L, 84)
                else -> HapticProfile(8L, 56)
            }
            "delete", "space", "function" -> when (strength) {
                "light" -> HapticProfile(11L, 62)
                "strong" -> HapticProfile(24L, 175)
                else -> HapticProfile(16L, 112)
            }
            "return", "longPress" -> when (strength) {
                "light" -> HapticProfile(14L, 80)
                "strong" -> HapticProfile(30L, 210)
                else -> HapticProfile(22L, 138)
            }
            else -> when (strength) {
                "light" -> HapticProfile(10L, 55)
                "strong" -> HapticProfile(22L, 160)
                else -> HapticProfile(15L, 98)
            }
        }
    }
}
