package com.fitflexafrica.mobile

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.util.Log
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.DistanceRecord
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.request.AggregateGroupByPeriodRequest
import androidx.health.connect.client.request.AggregateRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.time.Duration
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.Period
import java.time.ZoneId
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

// Health Connect (HEALTH_CONNECT=true builds only): reads the steps, distance
// and workouts that watch apps saved on this phone. It only reads, only while
// FitFlex is open, and passes on what is there: nothing is filled in.
//
// Health Connect needs Android 9. Below that every call answers
// "unavailable", before any of its classes are touched.
class HealthConnectBridge(private val activity: Activity, messenger: BinaryMessenger) {
    private val scope = MainScope()
    private val channel = MethodChannel(messenger, "fitflex/health_connect")
    private var asking: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(status())
                "hasAccess" -> answer(result, false) { granted().isNotEmpty() }
                "requestAccess" -> requestAccess(result)
                "openSettings" -> result.success(openSettings())
                "days" -> answer(result, null) { days(LocalDate.parse(call.argument<String>("from"))) }
                "workouts" -> answer(result, null) { workouts(LocalDate.parse(call.argument<String>("from"))) }
                else -> result.notImplemented()
            }
        }
    }

    fun close() {
        channel.setMethodCallHandler(null)
        scope.cancel()
    }

    // ── Access ──────────────────────────────────────────────────────────────

    private fun status(): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return "unavailable"
        return when (HealthConnectClient.getSdkStatus(activity)) {
            HealthConnectClient.SDK_AVAILABLE -> "available"
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> "needs_update"
            else -> "unavailable"
        }
    }

    private fun client() = HealthConnectClient.getOrCreate(activity)

    private suspend fun granted(): Set<String> {
        if (status() != "available") return emptySet()
        return client().permissionController.getGrantedPermissions().intersect(permissions())
    }

    private fun requestAccess(result: MethodChannel.Result) {
        if (status() != "available" || asking != null) {
            result.success(false)
            return
        }
        asking = result
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                // Part of Android from 14: ordinary runtime permissions.
                activity.requestPermissions(permissions().toTypedArray(), REQUEST_CODE)
            } else {
                val contract = PermissionController.createRequestPermissionResultContract()
                @Suppress("DEPRECATION")
                activity.startActivityForResult(contract.createIntent(activity, permissions()), REQUEST_CODE)
            }
        } catch (e: ActivityNotFoundException) {
            asking = null
            result.success(false)
        }
    }

    // Called by MainActivity when a permission screen closes. What counts is
    // what is granted now, not what the screen reported.
    fun onPermissionResult(requestCode: Int): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val result = asking ?: return true
        asking = null
        answer(result, false) { granted().isNotEmpty() }
        return true
    }

    private fun openSettings(): Boolean {
        val intent = when (status()) {
            "available" -> Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS)
            "needs_update" -> Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$PROVIDER"))
                .setPackage("com.android.vending")
            else -> return false
        }
        return try {
            activity.startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    // ── Readings ────────────────────────────────────────────────────────────

    // Each local day's steps and distance since [from]. Health Connect's own
    // totals, which count steps seen by two apps once.
    private suspend fun days(from: LocalDate): List<Map<String, Any?>> {
        val granted = granted()
        if (STEPS !in granted) return emptyList()
        return client().aggregateGroupByPeriod(
            AggregateGroupByPeriodRequest(
                metrics = buildSet {
                    add(StepsRecord.COUNT_TOTAL)
                    if (DISTANCE in granted) add(DistanceRecord.DISTANCE_TOTAL)
                },
                timeRangeFilter = TimeRangeFilter.between(from.atStartOfDay(), LocalDateTime.now()),
                timeRangeSlicer = Period.ofDays(1),
            ),
        ).map { day ->
            mapOf(
                "day" to day.startTime.toLocalDate().toString(),
                "steps" to day.result[StepsRecord.COUNT_TOTAL],
                "distanceKm" to day.result[DistanceRecord.DISTANCE_TOTAL]?.inKilometers,
            )
        }
    }

    private suspend fun workouts(from: LocalDate): List<Map<String, Any?>> {
        val granted = granted()
        if (EXERCISE !in granted) return emptyList()
        val since = TimeRangeFilter.after(from.atStartOfDay(ZoneId.systemDefault()).toInstant())
        val sessions = mutableListOf<ExerciseSessionRecord>()
        var page: String? = null
        do {
            val response = client().readRecords(
                ReadRecordsRequest(ExerciseSessionRecord::class, since, pageToken = page),
            )
            sessions += response.records
            page = response.pageToken
        } while (!page.isNullOrEmpty())
        return sessions.map { s ->
            mapOf(
                "id" to s.metadata.id,
                "type" to HealthConnectTypes.activityType(s.exerciseType),
                "start" to s.startTime.toEpochMilli(),
                "minutes" to Duration.between(s.startTime, s.endTime).toMillis() / 60_000.0,
                "distanceKm" to if (DISTANCE in granted) distanceOf(s) else null,
                "app" to s.metadata.dataOrigin.packageName,
            )
        }
    }

    // What the workout's own app measured while it lasted.
    private suspend fun distanceOf(s: ExerciseSessionRecord): Double? =
        client().aggregate(
            AggregateRequest(
                metrics = setOf(DistanceRecord.DISTANCE_TOTAL),
                timeRangeFilter = TimeRangeFilter.between(s.startTime, s.endTime),
                dataOriginFilter = setOf(s.metadata.dataOrigin),
            ),
        )[DistanceRecord.DISTANCE_TOTAL]?.inKilometers

    // Permission withdrawn meanwhile, Health Connect busy or updating: [failed]
    // now, and the next pass reads again.
    private fun answer(result: MethodChannel.Result, failed: Any?, read: suspend () -> Any?) {
        scope.launch {
            val value = try {
                read()
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                Log.w("HealthConnect", "could not read", e)
                failed
            }
            result.success(value)
        }
    }

    private companion object {
        const val REQUEST_CODE = 4711
        const val PROVIDER = "com.google.android.apps.healthdata"
        val STEPS = HealthPermission.getReadPermission(StepsRecord::class)
        val DISTANCE = HealthPermission.getReadPermission(DistanceRecord::class)
        val EXERCISE = HealthPermission.getReadPermission(ExerciseSessionRecord::class)

        // Keep in step with src/healthConnect/AndroidManifest.xml.
        fun permissions() = setOf(STEPS, DISTANCE, EXERCISE)
    }
}
