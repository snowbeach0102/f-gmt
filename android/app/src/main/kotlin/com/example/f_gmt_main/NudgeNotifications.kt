package com.example.f_gmt_main

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build

/**
 * 공부 중 알림(포그라운드 서비스용)과 질문 알림을 만들고 띄운다.
 * 문구는 Dart 쪽(`NudgeScheduler`)이 정해서 넘겨 준다.
 */
object NudgeNotifications {
    const val SERVICE_CHANNEL = "study_session"
    const val NUDGE_CHANNEL = "nudge"
    const val SERVICE_NOTIFICATION_ID = 1001
    private const val NUDGE_NOTIFICATION_ID = 1002

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(SERVICE_CHANNEL, "공부 중", NotificationManager.IMPORTANCE_LOW).apply {
                description = "공부하는 동안 앱이 멈추지 않도록 보여 주는 알림이에요."
                setShowBadge(false)
            }
        )
        manager.createNotificationChannel(
            NotificationChannel(NUDGE_CHANNEL, "이탈 질문", NotificationManager.IMPORTANCE_DEFAULT).apply {
                description = "앱을 떠난 지 오래되면 계획에 있던 일인지 물어봐요."
            }
        )
    }

    /** 알림을 누르면 앱이 앞으로 온다. */
    private fun openAppIntent(context: Context): PendingIntent {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
        return PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    fun build(context: Context, channel: String, title: String, body: String, ongoing: Boolean): Notification {
        val builder =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(context, channel)
            else Notification.Builder(context)
        builder
            .setSmallIcon(R.drawable.ic_stat_study)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(openAppIntent(context))
            .setOngoing(ongoing)
            .setAutoCancel(!ongoing)
        if (!ongoing) builder.setCategory(Notification.CATEGORY_REMINDER)
        return builder.build()
    }

    /** 안드로이드 13 이상은 알림 권한을 허용해야 알림이 보인다. */
    fun hasPermission(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED

    fun show(context: Context, title: String, body: String) {
        ensureChannels(context)
        if (!hasPermission(context)) return
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.notify(NUDGE_NOTIFICATION_ID, build(context, NUDGE_CHANNEL, title, body, ongoing = false))
    }

    fun cancel(context: Context) {
        context.getSystemService(NotificationManager::class.java).cancel(NUDGE_NOTIFICATION_ID)
    }
}
