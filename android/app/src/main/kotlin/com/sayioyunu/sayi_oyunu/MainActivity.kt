package com.sayioyunu.sayi_oyunu

import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {

    private val CHANNEL = "com.sayioyunu/audio"
    private lateinit var soundPool: SoundPool
    private var lastSoundId = 0

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        soundPool = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            SoundPool.Builder().setMaxStreams(8).setAudioAttributes(attrs).build()
        } else {
            @Suppress("DEPRECATION")
            SoundPool(8, AudioManager.STREAM_MUSIC, 0)
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "init" -> result.success(null)
                    "play" -> {
                        try {
                            val bytes = call.argument<ByteArray>("bytes")!!
                            // Geçici dosyaya yaz
                            val tmp = File.createTempFile("snd_", ".wav", cacheDir)
                            FileOutputStream(tmp).use { it.write(bytes) }
                            val sid = soundPool.load(tmp.absolutePath, 1)
                            soundPool.setOnLoadCompleteListener { pool, sampleId, status ->
                                if (status == 0) pool.play(sampleId, 0.8f, 0.8f, 1, 0, 1f)
                                tmp.delete()
                            }
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("PLAY_ERROR", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        soundPool.release()
        super.onDestroy()
    }
}
