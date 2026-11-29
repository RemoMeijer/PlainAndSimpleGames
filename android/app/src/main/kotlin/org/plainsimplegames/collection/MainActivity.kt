package org.plainsimplegames.collection

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Storage channel (ARCHITECTURE.md §7): returns the app's private folder.
        // Backups of it are switched off in the manifest.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "plainsimplegames/storage")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "directory" -> result.success(filesDir.absolutePath)
                    else -> result.notImplemented()
                }
            }
    }
}
