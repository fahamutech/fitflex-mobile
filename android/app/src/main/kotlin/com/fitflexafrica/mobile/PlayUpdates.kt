package com.fitflexafrica.mobile

import android.app.Activity
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.model.ActivityResult
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.plugin.common.MethodChannel

// Update notice (APP_UPDATES=play): asks Google Play whether this person can
// have a newer build, and runs Play's own full-screen update. Any failure,
// such as a copy that did not come from Play, is "nothing newer" or "not
// started"; never an error.
object PlayUpdates {
    // The newer build's versionCode, or null. An update that was started and
    // left half way counts as newer, so the person can go on with it.
    fun newerBuild(activity: Activity, result: MethodChannel.Result) {
        try {
            AppUpdateManagerFactory.create(activity).appUpdateInfo.addOnCompleteListener { task ->
                val info = if (task.isSuccessful) task.result else null
                val newer = info != null && isNewer(info.updateAvailability())
                result.success(if (newer) info?.availableVersionCode() else null)
            }
        } catch (e: Exception) {
            result.success(null)
        }
    }

    // True when Play's screen was shown, also if the person then backed out.
    // Play restarts the app itself once the update is in.
    fun start(activity: Activity, result: MethodChannel.Result) {
        try {
            val manager = AppUpdateManagerFactory.create(activity)
            val options = AppUpdateOptions.newBuilder(AppUpdateType.IMMEDIATE).build()
            manager.appUpdateInfo
                .onSuccessTask { info -> manager.startUpdateFlow(info, activity, options) }
                .addOnCompleteListener { task ->
                    result.success(
                        task.isSuccessful && task.result != ActivityResult.RESULT_IN_APP_UPDATE_FAILED,
                    )
                }
        } catch (e: Exception) {
            result.success(false)
        }
    }

    private fun isNewer(availability: Int) =
        availability == UpdateAvailability.UPDATE_AVAILABLE ||
            availability == UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS
}
