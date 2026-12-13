package org.moonfin.androidtv

import android.media.AudioAttributes
import android.media.MediaPlayer
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Plays detail-page theme music through Android's MediaPlayer, so it needs no
 * extra player library. Dart keys each player by a token and sends volume on a
 * 0 to 100 scale.
 */
class ThemeMusicPlayer : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL = "embx/theme_music"
    }

    private class Track(val player: MediaPlayer, var volume: Float = 0f)

    private val tracks = mutableMapOf<Int, Track>()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val token = call.argument<Int>("token")
        if (token == null) {
            result.error("bad_args", "Missing token", null)
            return
        }
        when (call.method) {
            "open" -> open(token, call.argument<String>("url"))
            "setVolume" -> setVolume(token, call.argument<Double>("volume") ?: 0.0)
            "setLoop" -> tracks[token]?.player?.isLooping = true
            "stop" -> release(token)
            else -> {
                result.notImplemented()
                return
            }
        }
        result.success(null)
    }

    private fun open(token: Int, url: String?) {
        release(token)
        if (url.isNullOrEmpty()) return
        val player = MediaPlayer()
        val track = Track(player)
        tracks[token] = track
        try {
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build(),
            )
            player.setVolume(track.volume, track.volume)
            player.setOnPreparedListener { if (tracks[token] === track) it.start() }
            player.setOnErrorListener { _, _, _ ->
                release(token)
                true
            }
            player.setDataSource(url)
            player.prepareAsync()
        } catch (e: Exception) {
            release(token)
        }
    }

    private fun setVolume(token: Int, volume: Double) {
        val track = tracks[token] ?: return
        track.volume = (volume / 100.0).coerceIn(0.0, 1.0).toFloat()
        runCatching { track.player.setVolume(track.volume, track.volume) }
    }

    private fun release(token: Int) {
        val track = tracks.remove(token) ?: return
        runCatching { track.player.reset() }
        track.player.release()
    }

    fun releaseAll() {
        tracks.keys.toList().forEach(::release)
    }
}
