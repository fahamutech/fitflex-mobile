package com.fitflexafrica.mobile

import android.content.Context
import com.android.installreferrer.api.InstallReferrerClient
import com.android.installreferrer.api.InstallReferrerStateListener
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

// Campaign attribution (ACQUISITION_INSTALL_REFERRER): asks Google Play for
// the "referrer" text of the link this install came from. Only that text is
// passed on: no click or install times, no device identifier. It is never
// logged. Answers { status: "ok", referrer } or { status: "unavailable" }
// (no Play Store, an old one, or the service did not answer); never an error.
object InstallReferrerReader {
    fun read(context: Context, result: MethodChannel.Result) {
        val answered = AtomicBoolean(false)

        fun answer(status: String, referrer: String?) {
            if (!answered.compareAndSet(false, true)) return
            try {
                result.success(mapOf("status" to status, "referrer" to referrer))
            } catch (e: Exception) {
                // The engine has gone: nobody is waiting for the answer.
            }
        }

        val client = try {
            InstallReferrerClient.newBuilder(context.applicationContext).build()
        } catch (e: Exception) {
            answer("unavailable", null)
            return
        }

        fun close() {
            try {
                client.endConnection()
            } catch (e: Exception) {
                // Already closed.
            }
        }

        try {
            client.startConnection(object : InstallReferrerStateListener {
                override fun onInstallReferrerSetupFinished(responseCode: Int) {
                    try {
                        if (responseCode == InstallReferrerClient.InstallReferrerResponse.OK) {
                            val details = client.installReferrer
                            val referrer: String? = details?.installReferrer
                            answer("ok", referrer ?: "")
                        } else {
                            answer("unavailable", null)
                        }
                    } catch (e: Exception) {
                        answer("unavailable", null)
                    } finally {
                        close()
                    }
                }

                override fun onInstallReferrerServiceDisconnected() {
                    answer("unavailable", null)
                }
            })
        } catch (e: Exception) {
            answer("unavailable", null)
            close()
        }
    }
}
