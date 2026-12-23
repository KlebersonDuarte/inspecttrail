package dev.klebersonduarte.inspecttrail

import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.security.InvalidKeyException
import java.security.KeyFactory
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.PrivateKey
import java.security.Signature
import java.security.UnrecoverableKeyException
import java.security.spec.ECGenParameterSpec
import java.security.spec.X509EncodedKeySpec

/** Keys that never leave the protected hardware of the phone, one for each technician. */
class DeviceKey : MethodChannel.MethodCallHandler {
    private val store = KeyStore.getInstance(PROVIDER).apply { load(null) }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "model" -> result.success("${Build.MANUFACTURER} ${Build.MODEL}".trim())
                "publicKey" -> result.success(publicKey(alias(call)))
                "sign" -> result.success(
                    sign(alias(call), call.argument("publicKey")!!, call.argument("content")!!)
                )
                else -> result.notImplemented()
            }
        } catch (error: Exception) {
            result.error("key_unavailable", error.javaClass.simpleName, null)
        }
    }

    private fun alias(call: MethodCall) = "inspections-${call.argument<String>("technicianId")!!}"

    @Synchronized
    private fun publicKey(alias: String): ByteArray =
        (store.getCertificate(alias)?.publicKey ?: create(alias)).encoded

    private fun create(alias: String) =
        KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, PROVIDER).run {
            initialize(
                KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_SIGN)
                    .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                    .setDigests(KeyProperties.DIGEST_SHA256)
                    .build()
            )
            generateKeyPair().public
        }

    @Synchronized
    private fun sign(alias: String, publicKey: ByteArray, content: ByteArray): ByteArray {
        val signature = try {
            Signature.getInstance(ALGORITHM).run {
                initSign(store.getKey(alias, null) as PrivateKey)
                update(content)
                sign()
            }
        } catch (error: InvalidKeyException) {
            store.deleteEntry(alias)
            throw error
        } catch (error: UnrecoverableKeyException) {
            store.deleteEntry(alias)
            throw error
        }
        check(isSignedBy(publicKey, content, signature)) { "The key was replaced." }
        return signature
    }

    private fun isSignedBy(publicKey: ByteArray, content: ByteArray, signature: ByteArray) =
        Signature.getInstance(ALGORITHM).run {
            initVerify(KeyFactory.getInstance("EC").generatePublic(X509EncodedKeySpec(publicKey)))
            update(content)
            verify(signature)
        }

    companion object {
        private const val CHANNEL = "dev.klebersonduarte.inspecttrail/device_key"
        private const val PROVIDER = "AndroidKeyStore"
        private const val ALGORITHM = "SHA256withECDSA"

        fun register(messenger: BinaryMessenger) = MethodChannel(
            messenger,
            CHANNEL,
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        ).setMethodCallHandler(DeviceKey())
    }
}
