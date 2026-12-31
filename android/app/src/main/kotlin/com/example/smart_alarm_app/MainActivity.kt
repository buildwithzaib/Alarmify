
package com.example.smart_alarm_app

import android.content.Intent
import android.os.Build
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val CHANNEL = "alarmify/hardware_buttons"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->

            when (call.method) {

                "startListening" -> {
                    result.success(true)
                }

                "closeAlarmActivity" -> {
                    finish()
                    result.success(true)
                }

                "startAlarmService" -> {

                    val soundName =
                        call.argument<String>("soundName")
                            ?: "digital_alarm"

                    val intent = Intent(
                        this,
                        AlarmService::class.java
                    ).apply {
                        action = AlarmService.ACTION_START
                        putExtra(
                            AlarmService.EXTRA_SOUND,
                            soundName
                        )
                    }

                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(intent)
                        } else {
                            startService(intent)
                        }

                        result.success(true)

                    } catch (e: Exception) {
                        result.error(
                            "ALARM_SERVICE_ERROR",
                            e.message,
                            null
                        )
                    }
                }

                "stopAlarmService" -> {
                    val intent = Intent(
                        this,
                        AlarmService::class.java
                    )

                    stopService(intent)
                    result.success(true)
                }

                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    override fun onKeyDown(
        keyCode: Int,
        event: KeyEvent?
    ): Boolean {

        if (
            keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
            keyCode == KeyEvent.KEYCODE_VOLUME_DOWN
        ) {
            flutterEngine?.dartExecutor?.binaryMessenger?.let { messenger ->
                MethodChannel(messenger, CHANNEL)
                    .invokeMethod("volumeButtonPressed", null)
            }

            return true
        }

        return super.onKeyDown(keyCode, event)
    }
}
