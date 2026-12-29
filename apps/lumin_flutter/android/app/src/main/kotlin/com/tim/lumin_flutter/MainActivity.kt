package com.tim.lumin_flutter

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import android.view.View
import android.widget.VideoView
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL

class MainActivity : FlutterActivity() {
    companion object {
        private const val PORT = 2292
        private const val REQ_MEDIA_PERMS = 1001
        private const val REQ_PICK_FILES = 1002
        private const val CHANNEL = "com.tim.lumin/native"
    }

    private var engineProcess: Process? = null
    private var pendingPickResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= 29) {
            window.isNavigationBarContrastEnforced = false
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        flutterEngine.platformViewsController.registry.registerViewFactory(
            "com.tim.lumin/video_player",
            NativeVideoViewFactory(messenger)
        )

        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "ensureBackend" -> {
                    requestMediaPermissionsIfNeeded()
                    startEngineAndWait(result)
                }
                "pickFiles" -> {
                    if (pendingPickResult != null) {
                        result.success(emptyList<String>())
                        return@setMethodCallHandler
                    }
                    pendingPickResult = result
                    val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                        putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/*", "video/*"))
                        putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                    }
                    startActivityForResult(Intent.createChooser(intent, "选择照片或视频"), REQ_PICK_FILES)
                }
                "openUrl" -> {
                    val url = call.argument<String>("url")
                    if (!url.isNullOrBlank()) {
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                        } catch (_: Exception) {}
                    }
                    result.success(null)
                }
                "authenticateBiometrics" -> result.success(true)
                else -> result.notImplemented()
            }
        }
    }

    private fun requestMediaPermissionsIfNeeded() {
        val needed = mutableListOf<String>()
        if (Build.VERSION.SDK_INT >= 33) {
            if (checkSelfPermission(Manifest.permission.READ_MEDIA_IMAGES) != PackageManager.PERMISSION_GRANTED) {
                needed.add(Manifest.permission.READ_MEDIA_IMAGES)
            }
            if (checkSelfPermission(Manifest.permission.READ_MEDIA_VIDEO) != PackageManager.PERMISSION_GRANTED) {
                needed.add(Manifest.permission.READ_MEDIA_VIDEO)
            }
            if (checkSelfPermission(Manifest.permission.ACCESS_MEDIA_LOCATION) != PackageManager.PERMISSION_GRANTED) {
                needed.add(Manifest.permission.ACCESS_MEDIA_LOCATION)
            }
        } else {
            if (checkSelfPermission(Manifest.permission.READ_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED) {
                needed.add(Manifest.permission.READ_EXTERNAL_STORAGE)
            }
        }
        if (needed.isNotEmpty()) {
            requestPermissions(needed.toTypedArray(), REQ_MEDIA_PERMS)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_MEDIA_PERMS) {
            Thread {
                try {
                    val conn = URL("http://127.0.0.1:$PORT/api/scan").openConnection() as HttpURLConnection
                    conn.requestMethod = "POST"
                    conn.connectTimeout = 2000
                    conn.readTimeout = 2000
                    conn.responseCode
                    conn.disconnect()
                } catch (_: Exception) {}
            }.start()
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQ_PICK_FILES) return
        val cb = pendingPickResult ?: return
        pendingPickResult = null
        if (resultCode != RESULT_OK || data == null) {
            cb.success(emptyList<String>())
            return
        }
        Thread {
            val outPaths = mutableListOf<String>()
            val pickDir = File(cacheDir, "picked").apply { mkdirs() }
            val clip = data.clipData
            if (clip != null) {
                for (i in 0 until clip.itemCount) {
                    copyUriToFile(clip.getItemAt(i).uri, pickDir)?.let { outPaths.add(it.absolutePath) }
                }
            } else {
                data.data?.let { uri ->
                    copyUriToFile(uri, pickDir)?.let { outPaths.add(it.absolutePath) }
                }
            }
            runOnUiThread { cb.success(outPaths) }
        }.start()
    }

    private fun copyUriToFile(uri: Uri, dir: File): File? {
        return try {
            var name = "media_${System.currentTimeMillis()}"
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0 && cursor.moveToFirst()) {
                    val n = cursor.getString(idx)
                    if (!n.isNullOrBlank()) name = n
                }
            }
            val dest = File(dir, name)
            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(dest).use { output ->
                    input.copyTo(output)
                }
            }
            dest
        } catch (_: Exception) {
            null
        }
    }

    private fun startEngineAndWait(result: MethodChannel.Result) {
        Thread {
            try {
                val dataDir = File(filesDir, "data").apply { mkdirs() }
                val uiDir = File(filesDir, "ui").apply { mkdirs() }

                if (!checkHealth()) {
                    val bin = File(applicationInfo.nativeLibraryDir, "liblumin.so")
                    if (bin.exists()) {
                        bin.setExecutable(true, false)
                        val pb = ProcessBuilder(bin.absolutePath)
                        val env = pb.environment()
                        env["LUMIN_PORT"] = PORT.toString()
                        env["LUMIN_DATA_DIR"] = dataDir.absolutePath
                        env["LUMIN_UI_DIR"] = uiDir.absolutePath
                        env["LUMIN_DEFAULT_SCAN_DIR"] = "/storage/emulated/0/DCIM:/storage/emulated/0/Pictures"
                        env["LUMIN_DEVICE_NAME"] = Build.MODEL ?: "Android"
                        env["LUMIN_AUTO_SCAN"] = "true"
                        pb.redirectErrorStream(true)
                        engineProcess = pb.start()
                    }
                }

                for (i in 0 until 40) {
                    if (checkHealth()) break
                    Thread.sleep(150)
                }
            } catch (_: Exception) {}
            runOnUiThread { result.success(PORT) }
        }.start()
    }

    private fun checkHealth(): Boolean {
        return try {
            val conn = URL("http://127.0.0.1:$PORT/api/health").openConnection() as HttpURLConnection
            conn.connectTimeout = 500
            conn.readTimeout = 500
            val code = conn.responseCode
            conn.disconnect()
            code == 200
        } catch (_: Exception) {
            false
        }
    }

    override fun onDestroy() {
        engineProcess?.destroy()
        engineProcess = null
        super.onDestroy()
    }
}

private class NativeVideoViewFactory(
    private val messenger: BinaryMessenger
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        @Suppress("UNCHECKED_CAST")
        val params = args as? Map<String, Any?>
        return NativeVideoPlatformView(context, messenger, viewId, params)
    }
}

private class NativeVideoPlatformView(
    context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
    params: Map<String, Any?>?
) : PlatformView, MethodChannel.MethodCallHandler {
    private val videoView = VideoView(context)
    private val channel = MethodChannel(messenger, "com.tim.lumin/video_player_$viewId")
    private var mediaPlayer: MediaPlayer? = null
    private var isLoop = (params?.get("loop") as? Boolean) ?: false
    private var isMuted = (params?.get("muted") as? Boolean) ?: false
    private var rate = (params?.get("rate") as? Number)?.toFloat() ?: 1.0f
    private var isPlaying = false

    init {
        channel.setMethodCallHandler(this)
        videoView.setOnPreparedListener { mp ->
            mediaPlayer = mp
            mp.isLooping = isLoop
            val vol = if (isMuted) 0f else 1f
            mp.setVolume(vol, vol)
            if (Build.VERSION.SDK_INT >= 23) {
                try {
                    mp.playbackParams = mp.playbackParams.setSpeed(rate)
                } catch (_: Exception) {}
            }
            if (isPlaying) {
                videoView.start()
            }
        }
        val url = params?.get("url") as? String
        val autoPlay = (params?.get("autoPlay") as? Boolean) ?: false
        if (!url.isNullOrBlank()) {
            loadUrl(url, autoPlay)
        }
    }

    private fun loadUrl(url: String, autoPlay: Boolean) {
        isPlaying = autoPlay
        videoView.setVideoURI(Uri.parse(url))
        if (autoPlay) videoView.start()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "loadUrl" -> {
                val url = call.argument<String>("url") ?: ""
                isLoop = call.argument<Boolean>("loop") ?: isLoop
                isMuted = call.argument<Boolean>("muted") ?: isMuted
                rate = call.argument<Double>("rate")?.toFloat() ?: rate
                val autoPlay = call.argument<Boolean>("autoPlay") ?: false
                if (url.isNotBlank()) loadUrl(url, autoPlay)
                result.success(null)
            }
            "play" -> {
                isPlaying = true
                videoView.start()
                result.success(null)
            }
            "pause" -> {
                isPlaying = false
                videoView.pause()
                result.success(null)
            }
            "seek" -> {
                val pos = call.argument<Number>("positionMs")?.toInt() ?: 0
                videoView.seekTo(pos)
                result.success(null)
            }
            "setRate" -> {
                rate = call.argument<Number>("rate")?.toFloat() ?: 1.0f
                if (Build.VERSION.SDK_INT >= 23) {
                    try {
                        mediaPlayer?.let { it.playbackParams = it.playbackParams.setSpeed(rate) }
                    } catch (_: Exception) {}
                }
                result.success(null)
            }
            "setMuted" -> {
                isMuted = call.argument<Boolean>("muted") ?: false
                val vol = if (isMuted) 0f else 1f
                mediaPlayer?.setVolume(vol, vol)
                result.success(null)
            }
            "setLoop" -> {
                isLoop = call.argument<Boolean>("loop") ?: false
                mediaPlayer?.isLooping = isLoop
                result.success(null)
            }
            "getState" -> {
                result.success(
                    mapOf(
                        "positionMs" to videoView.currentPosition,
                        "durationMs" to videoView.duration.coerceAtLeast(0),
                        "playing" to videoView.isPlaying,
                        "rate" to rate.toDouble(),
                        "muted" to isMuted,
                    )
                )
            }
            "dispose" -> {
                videoView.stopPlayback()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    override fun getView(): View = videoView

    override fun dispose() {
        channel.setMethodCallHandler(null)
        videoView.stopPlayback()
        mediaPlayer = null
    }
}
