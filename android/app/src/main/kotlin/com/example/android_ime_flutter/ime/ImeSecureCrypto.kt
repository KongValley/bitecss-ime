package com.example.android_ime_flutter.ime

import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Hardware-backed Android Keystore AES-256-GCM encryption for local IME data
 * (typing preference memory and clipboard/phrase records), plus heuristics to
 * avoid storing obvious credentials or API secrets.
 */
object ImeSecureCrypto {
    private const val KEYSTORE_PROVIDER = "AndroidKeyStore"
    private const val KEY_ALIAS = "bitecss_ime_local_aes256_v1"
    private const val TRANSFORMATION = "AES/GCM/NoPadding"
    private const val PREFIX = "ENC1:"
    private const val GCM_TAG_BITS = 128

    private val lock = Any()

    private val secretPatterns = listOf(
        Regex("^\\s*[0-9]{4,8}\\s*$"),
        Regex("(?i)(验证码|动态码|校验码|一次性密码|verification code|one.time password|\\bOTP\\b)"),
        Regex("-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----"),
        Regex("\\b(?:sk-[A-Za-z0-9_-]{20,}|ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16})\\b"),
        Regex("\\beyJ[A-Za-z0-9_-]{10,}\\.eyJ[A-Za-z0-9_-]{10,}\\.[A-Za-z0-9_-]{10,}\\b"),
        Regex("(?i)\\bBearer\\s+[A-Za-z0-9._~+/-]{20,}=*\\b"),
    )

    fun isLikelySensitiveSecret(text: String): Boolean {
        if (text.isBlank()) return false
        return secretPatterns.any { it.containsMatchIn(text) }
    }

    fun encrypt(plaintext: String): String =
        runCatching {
            val key = checkNotNull(getOrCreateKey())
            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.ENCRYPT_MODE, key)
            val iv = cipher.iv
            val cipherBytes = cipher.doFinal(plaintext.toByteArray(Charsets.UTF_8))
            val combined = ByteArray(1 + iv.size + cipherBytes.size)
            combined[0] = iv.size.toByte()
            System.arraycopy(iv, 0, combined, 1, iv.size)
            System.arraycopy(cipherBytes, 0, combined, 1 + iv.size, cipherBytes.size)
            PREFIX + Base64.encodeToString(combined, Base64.NO_WRAP)
        }.getOrElse { throw IllegalStateException("Local encryption unavailable", it) }

    fun decrypt(stored: String): String {
        if (!stored.startsWith(PREFIX)) {
            // Legacy plaintext JSON — transparently readable and re-encrypted on next write.
            return stored
        }
        return runCatching {
            val key = checkNotNull(getOrCreateKey())
            val combined = Base64.decode(stored.substring(PREFIX.length), Base64.NO_WRAP)
            require(combined.size >= 2)
            val ivLen = combined[0].toInt() and 0xFF
            require(ivLen >= 12 && combined.size > 1 + ivLen)
            val iv = combined.copyOfRange(1, 1 + ivLen)
            val cipherBytes = combined.copyOfRange(1 + ivLen, combined.size)
            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(GCM_TAG_BITS, iv))
            String(cipher.doFinal(cipherBytes), Charsets.UTF_8)
        }.getOrElse { throw IllegalStateException("Local decryption unavailable", it) }
    }

    private fun getOrCreateKey(): SecretKey? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return null
        synchronized(lock) {
            val keyStore = KeyStore.getInstance(KEYSTORE_PROVIDER).apply { load(null) }
            (keyStore.getKey(KEY_ALIAS, null) as? SecretKey)?.let { return it }
            val generator = KeyGenerator.getInstance(
                KeyProperties.KEY_ALGORITHM_AES,
                KEYSTORE_PROVIDER,
            )
            val spec = KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .setRandomizedEncryptionRequired(true)
                .build()
            generator.init(spec)
            return generator.generateKey()
        }
    }
}
