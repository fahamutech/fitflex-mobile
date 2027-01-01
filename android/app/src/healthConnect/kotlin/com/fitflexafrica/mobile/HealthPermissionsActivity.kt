package com.fitflexafrica.mobile

import android.app.Activity
import android.app.AlertDialog
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Bundle

// Opened by Android from the Health Connect permission screen ("why does this
// app need it?"): what FitFlex reads and why, with the privacy policy. The
// policy must be the one given in the Play Console.
class HealthPermissionsActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        AlertDialog.Builder(this)
            .setTitle(R.string.health_why_title)
            .setMessage(R.string.health_why_body)
            .setPositiveButton(R.string.health_why_policy) { _, _ ->
                try {
                    startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(getString(R.string.health_policy_url))))
                } catch (e: ActivityNotFoundException) {
                    // No browser on this phone: the text above still says it.
                }
            }
            .setNegativeButton(R.string.health_why_close, null)
            .setOnDismissListener { finish() }
            .show()
    }
}
