package com.hyzen.pharmd

import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.core.app.NotificationCompat
import io.flutter.FlutterInjector

/** Standard templates keep timers eligible for Android 16 Live Updates.
 * System UI chooses whether to promote the chip and which artwork to show. */
internal class StudyActivityNotice(private val activity: Activity) {
    private val manager = requireNotNull(activity.getSystemService(NotificationManager::class.java))
    private val id = -701
    @Volatile private var avatar: Bitmap? = null

    fun loadAvatar() {
        runCatching {
            val key = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset("assets/mascot/coach.png")
            val sheet = activity.assets.open(key).use {
                BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inSampleSize = 4 })
            } ?: return
            avatar = Bitmap.createBitmap(sheet, 0, 0, sheet.width / 3, sheet.height / 2)
            sheet.recycle()
        }
    }

    fun hide() = manager.cancel(id)

    fun promotionAvailable(): Boolean = Build.VERSION.SDK_INT >= 36 &&
        runCatching { manager.areNotificationsEnabled() && manager.canPostPromotedNotifications() }.getOrDefault(false)

    fun settings(): Boolean {
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
        if (Build.VERSION.SDK_INT >= 36) {
            val promotion = Intent("android.settings.APP_NOTIFICATION_PROMOTION_SETTINGS")
                .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
            if (runCatching { activity.startActivity(promotion) }.isSuccess) return true
        }
        return runCatching { activity.startActivity(intent) }.isSuccess
    }

    fun show(seconds: Long) {
        post(id, "Study in progress", System.currentTimeMillis() - seconds * 1000, null)
    }

    fun countdown(key: Int, title: String, due: Long, route: String): Boolean {
        if (Build.VERSION.SDK_INT < 36 || due <= System.currentTimeMillis()) return false
        return post(key, title, due, route)
    }

    private fun post(key: Int, title: String, timestamp: Long, route: String?): Boolean {
        if (!manager.areNotificationsEnabled() || activity.isDestroyed) return false
        val countdown = route != null
        val channel = if (countdown) "notepanda_countdowns_v1" else "study_live"
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(
                channel, if (countdown) "Live countdowns" else "Live study timer",
                if (countdown) NotificationManager.IMPORTANCE_LOW else NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
            })
        }
        val launch = Intent(activity, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        if (countdown) {
            // Same tap contract as flutter_local_notifications.
            launch.setAction("SELECT_NOTIFICATION").putExtra("payload", route).putExtra("notificationId", key)
        }
        val open = PendingIntent.getActivity(activity, key, launch,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val notice = NotificationCompat.Builder(activity, channel)
            .setSmallIcon(activity.resources.getIdentifier("ic_study_notification", "drawable", activity.packageName))
            .setContentTitle(title)
            .setContentText(if (countdown) "NotePanda · Time remaining" else "NotePanda · Focus time")
            .setColor(0xFFFFDA53.toInt())
            .setContentIntent(open)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setCategory(NotificationCompat.CATEGORY_STOPWATCH)
            .setOngoing(true).setOnlyAlertOnce(true)
            .setWhen(timestamp).setChronometerCountDown(countdown)
            .setShowWhen(true).setUsesChronometer(true)
            .setTimeoutAfter(if (countdown) (timestamp-System.currentTimeMillis()).coerceAtLeast(1L) else 75000L)
        avatar?.let { notice.setLargeIcon(it) }
        // AndroidX uses this extra for promotion. SDK 36's platform Builder
        // does not expose the corresponding compat setter.
        return try {
            if (promotionAvailable()) {
                notice.addExtras(Bundle().apply { putBoolean("android.requestPromotedOngoing", true) })
            }
            manager.notify(key, notice.build())
            true
        } catch (_: SecurityException) {
            false
        }
    }
}
