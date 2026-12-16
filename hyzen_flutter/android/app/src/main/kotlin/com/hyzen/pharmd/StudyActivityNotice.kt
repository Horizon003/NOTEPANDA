package com.hyzen.pharmd

import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.os.Bundle
import androidx.core.app.NotificationCompat

/** The system ticks the clock. A capped timeout removes it after process death. */
internal class StudyActivityNotice(private val activity: Activity) {
    private val manager = requireNotNull(activity.getSystemService(NotificationManager::class.java))
    private val channel = "study_live"
    private val id = -701

    fun hide() = manager.cancel(id)

    fun show(seconds: Long) {
        if (!manager.areNotificationsEnabled() || activity.isFinishing || activity.isDestroyed) return
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(
                channel, "Live study timer", NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
            })
        }
        val launch = Intent(activity, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val open = PendingIntent.getActivity(activity, id, launch,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val notice = NotificationCompat.Builder(activity, channel)
            .setSmallIcon(activity.resources.getIdentifier("ic_study_notification", "drawable", activity.packageName))
            .setContentTitle("Study in progress")
            .setContentText("NotePanda · Focus time")
            .setContentIntent(open)
            .setCategory(NotificationCompat.CATEGORY_STOPWATCH)
            .setOngoing(true).setOnlyAlertOnce(true)
            .setWhen(System.currentTimeMillis() - seconds * 1000)
            .setShowWhen(true).setUsesChronometer(true)
            .setTimeoutAfter(75000)
        if (Build.VERSION.SDK_INT >= 36) {
            notice.addExtras(Bundle().apply { putBoolean("android.requestPromotedOngoing", true) })
        }
        try {
            manager.notify(id, notice.build())
        } catch (_: SecurityException) {
            // Permission was revoked during the session. Local tracking continues.
        }
    }
}
