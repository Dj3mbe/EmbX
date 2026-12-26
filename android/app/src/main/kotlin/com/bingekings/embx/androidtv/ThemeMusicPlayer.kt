package com.bingekings.embx.androidtv

import android.content.Context
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Plays detail-page theme music through Media3, which the video player already
 * ships, so it follows redirects (https to http included) that MediaPlayer
 * refuses. Dart keys each player by a token and sends volume on a 0 to 100
 * scale. "open" answers once sound starts, or with the reason it can't.
 */
class ThemeMusicPlayer(private val context: Context) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL = "embx/theme_music"
    }

    private class Track(val player: ExoPlayer, var pending: MethodChannel.Result?)

    private val tracks = mutableMapOf<Int, Track>()

    private val mediaSourceFactory by lazy {
        val http = DefaultHttpDataSource.Factory()
            .setAllowCrossProtocolRedirects(true)
            .setConnectTimeoutMs(8_000)
            .setReadTimeoutMs(8_000)
        DefaultMediaSourceFactory(DefaultDataSource.Factory(context, http))
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val token = call.argument<Int>("token")
        if (token == null) {
            result.error("bad_args", "Missing token", null)
            return
        }
        when (call.method) {
            "open" -> {
                open(token, call.argument<String>("url"), result)
                return
            }
            "setVolume" -> tracks[token]?.player?.volume =
                ((call.argument<Double>("volume") ?: 0.0) / 100.0).coerceIn(0.0, 1.0).toFloat()
            "setLoop" -> tracks[token]?.player?.repeatMode = Player.REPEAT_MODE_ONE
            "stop" -> release(token)
            else -> {
                result.notImplemented()
                return
            }
        }
        result.success(null)
    }

    private fun open(token: Int, url: String?, result: MethodChannel.Result) {
        release(token)
        if (url.isNullOrEmpty()) {
            result.error("no_url", "No theme url", null)
            return
        }
        val player = ExoPlayer.Builder(context)
            .setMediaSourceFactory(mediaSourceFactory)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(C.USAGE_MEDIA)
                    .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC)
                    .build(),
                false,
            )
            .build()
        val track = Track(player, result)
        tracks[token] = track
        player.volume = 0f
        player.addListener(object : Player.Listener {
            override fun onIsPlayingChanged(isPlaying: Boolean) {
                if (!isPlaying) return
                track.pending?.success(null)
                track.pending = null
            }

            override fun onPlayerError(error: PlaybackException) {
                val cause = error.cause?.message?.take(80) ?: error.errorCodeName
                track.pending?.error("failed", cause, null)
                track.pending = null
                release(token)
            }
        })
        player.setMediaItem(MediaItem.fromUri(url))
        player.playWhenReady = true
        player.prepare()
    }

    private fun release(token: Int) {
        val track = tracks.remove(token) ?: return
        track.pending?.error("stopped", "Stopped before it started", null)
        track.pending = null
        track.player.release()
    }

    fun releaseAll() {
        tracks.keys.toList().forEach(::release)
    }
}
