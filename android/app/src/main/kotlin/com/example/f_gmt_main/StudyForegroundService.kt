package com.example.f_gmt_main

import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * 공부하는 동안 켜 두는 포그라운드 서비스.
 *
 * "공부 중" 알림을 띄워 두면 앱이 백그라운드로 가도 안드로이드가 앱을 멈추지 않는다.
 * 앱이 멈추면 화면 꺼짐·잠금 해제 신호와 질문 알림 타이머가 제때 오지 않는다.
 * 일은 Dart 쪽이 하고, 이 서비스는 알림을 띄워 앱을 살려 두는 일만 한다.
 */
class StudyForegroundService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "공부 중"
        val body = intent?.getStringExtra(EXTRA_BODY) ?: ""
        NudgeNotifications.ensureChannels(this)
        val notification = NudgeNotifications.build(
            this, NudgeNotifications.SERVICE_CHANNEL, title, body, ongoing = true,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NudgeNotifications.SERVICE_NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NudgeNotifications.SERVICE_NOTIFICATION_ID, notification)
        }
        // 앱이 죽으면 서비스도 되살리지 않는다. 공부 세션은 앱이 열려 있을 때만 의미가 있다.
        return START_NOT_STICKY
    }

    companion object {
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
    }
}
