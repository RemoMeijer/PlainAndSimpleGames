package org.plainsimplegames.collection

import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

class MainActivity : FlutterActivity() {
    private var soundPool: SoundPool? = null

    /** SoundPool ids by file name, e.g. "place_1.wav". */
    private val sounds = HashMap<String, Int>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Storage channel (docs/ARCHITECTURE.md §7): returns the app's private folder.
        // Backups of it are switched off in the manifest.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "plainsimplegames/storage")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "directory" -> result.success(filesDir.absolutePath)
                    else -> result.notImplemented()
                }
            }

        // Sound channel (docs/look.md §11): every clip in assets/sounds/ is loaded now (SoundPool
        // decodes in the background), and "play" starts one. A clip that isn't loaded (yet) is
        // skipped: a sound is never worth an error in the game.
        val pool = SoundPool.Builder()
            .setMaxStreams(4)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_GAME)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            .build()
        soundPool = pool
        // The clips last a second at most, so the volume keys mostly find no stream playing, and
        // some Android builds then change the ringer. A game's keys should change its own sound.
        volumeControlStream = AudioManager.STREAM_MUSIC
        val folder = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset("assets/sounds")
        val names = try {
            assets.list(folder).orEmpty()
        } catch (e: IOException) {
            Log.w("plainsimplegames", "sounds not listed", e)
            emptyArray()
        }
        for (name in names) {
            // One file failing must not cost the others, so each is loaded on its own.
            try {
                // WAVs are stored uncompressed in the APK, so they can be opened as a file.
                assets.openFd("$folder/$name").use { sounds[name] = pool.load(it, 1) }
            } catch (e: IOException) {
                Log.w("plainsimplegames", "sound $name not loaded", e)
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "plainsimplegames/sound")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> {
                        sounds[call.arguments as? String]?.let { pool.play(it, 1f, 1f, 1, 0, 1f) }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        soundPool?.release()
        soundPool = null
        sounds.clear()
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
