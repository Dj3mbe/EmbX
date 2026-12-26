package com.bingekings.embx.androidtv

import android.app.Activity
import android.app.AlertDialog
import android.app.Application
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.annotation.RequiresApi
import android.widget.Toast
import org.json.JSONObject
import java.io.IOException
import java.lang.ref.WeakReference
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.URL
import java.net.UnknownHostException

/**
 * Checks this app's GitHub releases and offers a one-press update when a newer
 * build is the Latest release. The APK streams straight into PackageInstaller,
 * so no storage permission or FileProvider is needed; Android then shows its own
 * install confirmation.
 *
 * Builds are compared by the build code stamped into versionCode by CI, which is
 * also written into each release's notes as "code N".
 */
object EmbxUpdater {
    private const val REPO = "Dj3mbe/EmbX"
    private const val APK_NAME = "EmbX-tv.apk"
    private const val USER_AGENT = "EmbX-Updater"

    /** CI stamps codes from here up; anything lower is a local build. */
    private const val MIN_STAMPED_CODE = 210_000_000L

    private const val PREFS = "embx_updater"
    private const val KEY_DECLINED_AT = "declined_at"
    private const val KEY_CHECKED_AT = "checked_at"
    private const val QUIET_AFTER_DECLINE_MS = 12L * 60 * 60 * 1000
    private const val CHECK_INTERVAL_MS = 12L * 60 * 60 * 1000

    private const val DOWNLOAD_ATTEMPTS = 3
    private val RETRY_DELAYS_MS = longArrayOf(2_000, 5_000)

    @Volatile private var callbacksRegistered = false
    @Volatile private var promptShowing = false
    @Volatile private var checkInFlight = false
    @Volatile private var updateInFlight = false
    @Volatile private var firstCheckDone = false
    @Volatile private var resumeAfterPermission = false
    @Volatile private var mainActivity: WeakReference<Activity>? = null
    @Volatile private var currentCode = 0L

    /**
     * Call from the main Activity's onCreate. Checks now, and again when the app
     * returns to the front at most every 12 hours, because a Fire TV Stick rarely
     * restarts an app it keeps in memory.
     */
    fun checkOnLaunch(activity: Activity) {
        val code = installedVersionCode(activity)
        if (code < MIN_STAMPED_CODE) return
        currentCode = code
        mainActivity = WeakReference(activity)
        if (!callbacksRegistered) {
            callbacksRegistered = true
            activity.application.registerActivityLifecycleCallbacks(
                object : Application.ActivityLifecycleCallbacks {
                    override fun onActivityResumed(a: Activity) {
                        if (a === mainActivity?.get()) onResumed(a)
                    }

                    override fun onActivityCreated(a: Activity, savedInstanceState: Bundle?) {}
                    override fun onActivityStarted(a: Activity) {}
                    override fun onActivityPaused(a: Activity) {}
                    override fun onActivityStopped(a: Activity) {}
                    override fun onActivitySaveInstanceState(a: Activity, outState: Bundle) {}
                    override fun onActivityDestroyed(a: Activity) {}
                },
            )
        }
        maybeCheck(activity)
    }

    private fun onResumed(activity: Activity) {
        if (resumeAfterPermission && canInstall(activity)) {
            resumeAfterPermission = false
            startUpdate(activity)
            return
        }
        maybeCheck(activity)
    }

    private fun installedVersionCode(context: Context): Long = try {
        val info = context.packageManager.getPackageInfo(context.packageName, 0)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
    } catch (e: Exception) {
        0L
    }

    private fun maybeCheck(activity: Activity) {
        if (promptShowing || checkInFlight || updateInFlight) return
        val prefs = activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val now = System.currentTimeMillis()
        if (now - prefs.getLong(KEY_DECLINED_AT, 0L) < QUIET_AFTER_DECLINE_MS) return
        // The first check after the app starts always runs; returning to the
        // front waits for the interval.
        if (firstCheckDone && now - prefs.getLong(KEY_CHECKED_AT, 0L) < CHECK_INTERVAL_MS) return
        firstCheckDone = true
        checkInFlight = true
        val current = currentCode

        Thread {
            val latest = fetchLatest()
            checkInFlight = false
            // Only an answer counts as a check, so a failure retries next time.
            if (latest != null) {
                prefs.edit().putLong(KEY_CHECKED_AT, System.currentTimeMillis()).apply()
            }
            if (latest != null && latest.code > current) {
                activity.runOnUiThread {
                    if (isAlive(activity) && !promptShowing) showPrompt(activity, latest.label)
                }
            }
        }.start()
    }

    private class LatestRelease(val code: Long, val label: String)

    private fun fetchLatest(): LatestRelease? = try {
        val conn = URL("https://api.github.com/repos/$REPO/releases/latest")
            .openConnection() as HttpURLConnection
        conn.connectTimeout = 8_000
        conn.readTimeout = 8_000
        conn.setRequestProperty("Accept", "application/vnd.github+json")
        conn.setRequestProperty("User-Agent", USER_AGENT)
        try {
            if (conn.responseCode != HttpURLConnection.HTTP_OK) {
                null
            } else {
                val json = JSONObject(conn.inputStream.bufferedReader().use { it.readText() })
                Regex("code (\\d+)").find(json.optString("body", ""))
                    ?.groupValues?.get(1)?.toLongOrNull()
                    ?.let { LatestRelease(it, json.optString("name", "").trim()) }
            }
        } finally {
            conn.disconnect()
        }
    } catch (e: Exception) {
        null
    }

    private fun showPrompt(activity: Activity, label: String) {
        val prefs = activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val decline = { prefs.edit().putLong(KEY_DECLINED_AT, System.currentTimeMillis()).apply() }
        promptShowing = true
        dialog(activity)
            .setTitle("Update available")
            .setMessage(
                if (label.isBlank()) {
                    "A newer version of EmbX is ready."
                } else {
                    "A newer version of EmbX is ready ($label)."
                },
            )
            .setPositiveButton("Update") { _, _ -> startUpdate(activity) }
            .setNegativeButton("Later") { _, _ -> decline() }
            .setOnCancelListener { decline() }
            .setOnDismissListener { promptShowing = false }
            .show()
            .getButton(AlertDialog.BUTTON_POSITIVE)
            ?.requestFocus()
    }

    private fun canInstall(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        return context.packageManager.canRequestPackageInstalls()
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun askForInstallPermission(activity: Activity) {
        dialog(activity)
            .setTitle("Allow EmbX to install updates")
            .setMessage(
                "Android needs your OK once before EmbX can update itself.\n\n" +
                    "Press Open settings, then turn on EmbX. The update continues " +
                    "when you come back.\n\nIf the screen doesn't open, go to " +
                    "Settings > Apps > Special app access > Install unknown apps > EmbX " +
                    "(on Fire TV: Settings > My Fire TV > Developer options > " +
                    "Install unknown apps > EmbX).",
            )
            .setPositiveButton("Open settings") { _, _ ->
                resumeAfterPermission = true
                try {
                    activity.startActivity(
                        Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:" + activity.packageName),
                        ),
                    )
                } catch (e: Exception) {
                    resumeAfterPermission = false
                    showError(activity, "This device's settings screen couldn't be opened. Use the path above.")
                }
            }
            .setNegativeButton("Cancel", null)
            .show()
    }

    private fun startUpdate(activity: Activity) {
        if (updateInFlight) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !canInstall(activity)) {
            askForInstallPermission(activity)
            return
        }
        updateInFlight = true
        installResultSeen = false
        val progress = dialog(activity)
            .setTitle("Updating EmbX")
            .setMessage("Downloading… 0%")
            .setCancelable(false)
            .create()
        progress.show()

        Thread {
            var failure: String? = null
            for (attempt in 1..DOWNLOAD_ATTEMPTS) {
                failure = downloadAndCommit(activity) { pct ->
                    activity.runOnUiThread { progress.setMessage("Downloading… $pct%") }
                }
                val attemptFailure = failure ?: break
                if (attempt == DOWNLOAD_ATTEMPTS) break
                val wait = RETRY_DELAYS_MS[attempt - 1]
                activity.runOnUiThread {
                    progress.setMessage("$attemptFailure\nTrying again (${attempt + 1} of $DOWNLOAD_ATTEMPTS)…")
                }
                Thread.sleep(wait)
            }
            val reason = failure
            activity.runOnUiThread {
                progress.dismiss()
                updateInFlight = false
                if (reason != null) {
                    showError(activity, reason, retry = { startUpdate(activity) })
                } else {
                    activity.window.decorView.postDelayed({
                        if (!installResultSeen && isAlive(activity)) {
                            showError(
                                activity,
                                "Android didn't open the installer. Check that Install unknown apps " +
                                    "is on for EmbX, then try again.",
                                retry = { startUpdate(activity) },
                            )
                        }
                    }, 25_000L)
                }
            }
        }.start()
    }

    /** Streams the APK into a PackageInstaller session. Returns why it failed, or null. */
    private fun downloadAndCommit(activity: Activity, onProgress: (Int) -> Unit): String? {
        val installer = activity.packageManager.packageInstaller
        var sessionId = -1
        var conn: HttpURLConnection? = null
        return try {
            val c = URL("https://github.com/$REPO/releases/latest/download/$APK_NAME")
                .openConnection() as HttpURLConnection
            conn = c
            c.instanceFollowRedirects = true
            c.connectTimeout = 15_000
            c.readTimeout = 30_000
            c.setRequestProperty("User-Agent", USER_AGENT)
            val status = c.responseCode
            if (status != HttpURLConnection.HTTP_OK) {
                return "The download server answered HTTP $status."
            }
            val total = c.contentLengthLong
            val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
            if (total > 0) params.setSize(total)
            sessionId = installer.createSession(params)
            installer.openSession(sessionId).use { session ->
                session.openWrite("embx-update.apk", 0, if (total > 0) total else -1).use { out ->
                    c.inputStream.use { input ->
                        val buffer = ByteArray(64 * 1024)
                        var done = 0L
                        var lastPct = -1
                        while (true) {
                            val n = input.read(buffer)
                            if (n < 0) break
                            out.write(buffer, 0, n)
                            done += n
                            if (total > 0) {
                                val pct = (done * 100 / total).toInt()
                                if (pct >= lastPct + 5) {
                                    lastPct = pct
                                    onProgress(pct)
                                }
                            }
                        }
                        if (total > 0 && done < total) {
                            throw IOException("The download stopped at ${done * 100 / total}%.")
                        }
                    }
                    session.fsync(out)
                }
                var flags = PendingIntent.FLAG_UPDATE_CURRENT
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) flags = flags or PendingIntent.FLAG_MUTABLE
                val pending = PendingIntent.getBroadcast(
                    activity,
                    sessionId,
                    Intent(activity, EmbxUpdateReceiver::class.java),
                    flags,
                )
                session.commit(pending.intentSender)
            }
            null
        } catch (e: Exception) {
            if (sessionId >= 0) runCatching { installer.abandonSession(sessionId) }
            reasonFor(e)
        } finally {
            conn?.disconnect()
        }
    }

    private fun reasonFor(e: Exception): String = when {
        e is UnknownHostException -> "No internet connection, or GitHub couldn't be reached."
        e is SocketTimeoutException -> "The download timed out."
        e.message?.contains("ENOSPC") == true || e.message?.contains("No space", ignoreCase = true) == true ->
            "There isn't enough free storage on this device."
        e is IOException && e.message?.startsWith("The download stopped") == true -> e.message!!
        else -> "The download failed (${e.javaClass.simpleName}${e.message?.let { ": $it" } ?: ""})."
    }

    // Set by [EmbxUpdateReceiver] when Android reports back on an install.
    @Volatile var installResultSeen = false

    /**
     * Opens Android's install confirmation from the app's own screen when it can,
     * which is more reliable on Fire TV than starting it from the receiver.
     */
    fun launchConfirm(context: Context, confirm: Intent) {
        val screen = mainActivity?.get()
        try {
            if (screen != null && isAlive(screen)) {
                screen.startActivity(confirm)
            } else {
                confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.startActivity(confirm)
            }
        } catch (e: Exception) {
            showError(context, "Android's installer couldn't be opened (${e.javaClass.simpleName}).")
        }
    }

    /** Shows [message] as a dialog on the app's screen, or a toast if it's gone. */
    fun showError(context: Context, message: String, retry: (() -> Unit)? = null) {
        val screen = mainActivity?.get()
        if (screen == null || !isAlive(screen)) {
            Toast.makeText(context, "Update failed: $message", Toast.LENGTH_LONG).show()
            return
        }
        screen.runOnUiThread {
            val builder = dialog(screen)
                .setTitle("Update failed")
                .setMessage(message)
                .setNegativeButton("Close", null)
            if (retry != null) builder.setPositiveButton("Try again") { _, _ -> retry() }
            builder.show()
        }
    }

    private fun isAlive(activity: Activity) = !activity.isFinishing && !activity.isDestroyed

    private fun dialog(activity: Activity) =
        AlertDialog.Builder(activity, android.R.style.Theme_DeviceDefault_Dialog_Alert)
}
