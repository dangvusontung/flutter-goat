package com.example.goat_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File
import java.io.IOException

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        val channel = MethodChannel(messenger, "goat/pitch-log", StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue())
        val file = File(filesDir, "pitch-play.jsonl")
        channel.setMethodCallHandler { call, result ->
            val line = call.arguments as? String
            if (call.method != "append" || line == null) {
                result.notImplemented()
            } else {
                try {
                    val previous = File(filesDir, "pitch-play.previous.jsonl")
                    if (file.length() >= 1024 * 1024 && !file.renameTo(previous)) {
                        throw IOException("Cannot rotate pitch log")
                    }
                    file.appendText(line + "\n")
                    result.success(null)
                } catch (error: IOException) {
                    result.error("write", error.message, null)
                }
            }
        }
    }
}
