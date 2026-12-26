package com.bingekings.embx.androidtv

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller

/** Receives PackageInstaller results for [EmbxUpdater]. */
class EmbxUpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        EmbxUpdater.installResultSeen = true
        val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        when (status) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                @Suppress("DEPRECATION")
                val confirm = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
                if (confirm != null) EmbxUpdater.launchConfirm(context, confirm)
            }
            PackageInstaller.STATUS_SUCCESS, PackageInstaller.STATUS_FAILURE_ABORTED -> Unit
            else -> EmbxUpdater.showError(context, reason(status, intent))
        }
    }

    private fun reason(status: Int, intent: Intent): String {
        val detail = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)
        val summary = when (status) {
            PackageInstaller.STATUS_FAILURE_CONFLICT ->
                "Another EmbX signed with a different key is installed. Uninstall it, then install again."
            PackageInstaller.STATUS_FAILURE_STORAGE ->
                "There isn't enough free storage on this device."
            PackageInstaller.STATUS_FAILURE_INCOMPATIBLE ->
                "This update isn't compatible with this device."
            PackageInstaller.STATUS_FAILURE_INVALID ->
                "The downloaded file was damaged or incomplete."
            PackageInstaller.STATUS_FAILURE_BLOCKED ->
                "The device blocked the install."
            else -> "Android couldn't install the update."
        }
        return if (detail.isNullOrBlank()) summary else "$summary\n\n($detail)"
    }
}
