package com.fitflexafrica.mobile

import android.app.Activity
import io.flutter.plugin.common.BinaryMessenger

// Builds without HEALTH_CONNECT (the default): nothing is registered, and the
// app carries no Health Connect library and no health permission. The real
// one is in src/healthConnect.
@Suppress("UNUSED_PARAMETER")
class HealthConnectBridge(activity: Activity, messenger: BinaryMessenger) {
    fun onPermissionResult(requestCode: Int): Boolean = false

    fun close() {}
}
