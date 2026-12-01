package com.example.f_gmt_main

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * 화면이 꺼지고 켜지고 잠금이 풀리는 것을 Dart 로 알린다.
 *
 * Flutter 의 앱 생명주기만으로는 "앱을 떠난 것"과 "화면이 꺼진 것"이 똑같이 paused 로
 * 보여서 구분할 수 없다. 전달하는 글자는 "off"(화면 꺼짐), "on"(화면 켜짐),
 * "present"(잠금 해제) 세 가지다. 권한은 필요 없다.
 */
class MainActivity : FlutterActivity() {
    private var receiver: BroadcastReceiver? = null

    /** 알림 권한 요청의 결과를 기다리는 Dart 호출. */
    private var pendingPermission: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        configureNudgeChannel(flutterEngine)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    unregister()
                    val screenReceiver = object : BroadcastReceiver() {
                        override fun onReceive(context: Context, intent: Intent) {
                            when (intent.action) {
                                Intent.ACTION_SCREEN_OFF -> events.success("off")
                                Intent.ACTION_SCREEN_ON -> events.success("on")
                                Intent.ACTION_USER_PRESENT -> events.success("present")
                            }
                        }
                    }
                    val filter = IntentFilter().apply {
                        addAction(Intent.ACTION_SCREEN_OFF)
                        addAction(Intent.ACTION_SCREEN_ON)
                        addAction(Intent.ACTION_USER_PRESENT)
                    }
                    registerReceiver(screenReceiver, filter)
                    receiver = screenReceiver
                }

                override fun onCancel(arguments: Any?) {
                    unregister()
                }
            })
    }

    /**
     * 공부 중 알림(포그라운드 서비스)과 질문 알림을 Dart 가 부를 수 있게 한다.
     * 서비스는 앱이 앞에 있을 때(공부 시작 버튼) 시작해야 안드로이드가 허락한다.
     */
    private fun configureNudgeChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NUDGE_CHANNEL)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "startService" -> {
                            val intent = Intent(this, StudyForegroundService::class.java).apply {
                                putExtra(StudyForegroundService.EXTRA_TITLE, call.argument<String>("title"))
                                putExtra(StudyForegroundService.EXTRA_BODY, call.argument<String>("body"))
                            }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }
                            result.success(null)
                        }
                        "stopService" -> {
                            stopService(Intent(this, StudyForegroundService::class.java))
                            result.success(null)
                        }
                        "show" -> {
                            NudgeNotifications.show(
                                this,
                                call.argument<String>("title") ?: "",
                                call.argument<String>("body") ?: "",
                            )
                            result.success(null)
                        }
                        "cancel" -> {
                            NudgeNotifications.cancel(this)
                            result.success(null)
                        }
                        "requestPermission" -> requestNotificationPermission(result)
                        "hasOverlayPermission" -> result.success(Settings.canDrawOverlays(this))
                        "openOverlaySettings" -> {
                            // 이 앱의 '다른 앱 위에 표시' 설정으로 바로 간다. 허용은 사용자가 직접 한다.
                            startActivity(
                                Intent(
                                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                    Uri.parse("package:$packageName"),
                                )
                            )
                            result.success(null)
                        }
                        "bringToFront" -> {
                            // 다른 앱을 쓰는 중에도 이 앱을 앞으로 가져온다. '다른 앱 위에 표시'
                            // 권한이 있어야 안드로이드가 백그라운드에서의 화면 전환을 허락한다.
                            val launch = packageManager.getLaunchIntentForPackage(packageName)?.apply {
                                addFlags(
                                    Intent.FLAG_ACTIVITY_NEW_TASK or
                                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                                )
                            }
                            if (launch != null) startActivity(launch)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    // 백그라운드에서 서비스를 시작하는 것을 막는 등. 앱은 멈추지 않고 Dart 가 알아서 넘어간다.
                    result.error("nudge_failed", e.message, null)
                }
            }
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (NudgeNotifications.hasPermission(this)) {
            result.success(true)
            return
        }
        // 이미 묻고 있는 중이면 앞의 요청에 답을 몰아 준다.
        pendingPermission?.success(false)
        pendingPermission = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_NOTIFICATIONS)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermission?.success(granted)
            pendingPermission = null
        }
    }

    private fun unregister() {
        receiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: IllegalArgumentException) {
                // 이미 해제됨
            }
        }
        receiver = null
    }

    override fun onDestroy() {
        unregister()
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL = "f_gmt/screen_events"
        private const val NUDGE_CHANNEL = "f_gmt/nudge"
        private const val REQUEST_NOTIFICATIONS = 4242
    }
}
