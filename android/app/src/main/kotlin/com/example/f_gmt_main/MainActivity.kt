package com.example.f_gmt_main

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

/**
 * 화면이 꺼지고 켜지고 잠금이 풀리는 것을 Dart 로 알린다.
 *
 * Flutter 의 앱 생명주기만으로는 "앱을 떠난 것"과 "화면이 꺼진 것"이 똑같이 paused 로
 * 보여서 구분할 수 없다. 전달하는 글자는 "off"(화면 꺼짐), "on"(화면 켜짐),
 * "present"(잠금 해제) 세 가지다. 권한은 필요 없다.
 */
class MainActivity : FlutterActivity() {
    private var receiver: BroadcastReceiver? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
    }
}
