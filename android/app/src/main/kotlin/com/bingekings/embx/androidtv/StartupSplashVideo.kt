package com.bingekings.embx.androidtv

import android.app.Activity
import android.media.MediaCodecInfo.VideoCapabilities
import android.media.MediaCodecList
import android.media.MediaFormat
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer

/**
 * BK's startup splash (Silo's StartupSplashVideo): a four second video over
 * the app while Flutter starts and Home loads underneath, so the wait is the
 * splash rather than after it. It stays until both the video has played and
 * Dart says the first screen is ready ([finish]), then fades out; [CAP_MS]
 * ends it whatever happens, so a stalled start never hides the app.
 *
 * Drawn in a SurfaceView, as BK's is: the box puts its frames on screen by
 * itself, so the video runs smoothly while Flutter keeps the main thread busy.
 * The launch window is plain dark, as BK's is, and the video fades the logo in
 * at the launch logo's size, so the start-up wait never reads as a still.
 */
class StartupSplashVideo(private val activity: Activity) {
    companion object {
        const val CHANNEL = "embx/splash"
        private const val CAP_MS = 8_000L
        private const val FADE_MS = 300L
    }

    private val handler = Handler(Looper.getMainLooper())
    private var root: FrameLayout? = null
    private var surface: SurfaceView? = null
    private var cover: View? = null
    private var player: ExoPlayer? = null
    private var played = false
    private var ready = false

    /**
     * Builds the player and starts loading the video. Called before
     * super.onCreate, so the file is read while Flutter's engine starts.
     */
    fun prepare() {
        val res = if (decodesAvc1080p60()) R.raw.embx_splash_hd else R.raw.embx_splash
        player = ExoPlayer.Builder(activity).build().apply {
            volume = 0f
            setMediaItem(MediaItem.fromUri(Uri.parse("android.resource://${activity.packageName}/$res")))
            addListener(object : Player.Listener {
                // Held on the first frame until it is on screen, so the logo's
                // fade-in is never played out before the view can show it.
                override fun onRenderedFirstFrame() {
                    if (root != null) cover?.visibility = View.GONE
                    playWhenReady = true
                }

                override fun onPlaybackStateChanged(playbackState: Int) {
                    if (playbackState == Player.STATE_ENDED) onPlayed()
                }

                override fun onPlayerError(error: PlaybackException) = onPlayed()
            })
            prepare()
        }
    }

    /** Lays the video over the app, once the content view exists. */
    fun show() {
        // Above Flutter's own surface, still under the window's views.
        val video = SurfaceView(activity).apply { setZOrderMediaOverlay(true) }
        // Plain dark like the launch window, which the video opens on. It hides
        // the surface until the first frame, and again to fade out: a surface
        // can't fade with its view on older boxes.
        val dark = View(activity).apply {
            background = activity.getDrawable(R.drawable.launch_background)
        }
        val frame = FitFrame(activity).apply {
            background = activity.getDrawable(R.drawable.launch_background)
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
            addView(video, FrameLayout.LayoutParams(0, 0, Gravity.CENTER))
            addView(
                dark,
                FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.MATCH_PARENT,
                ),
            )
        }
        activity.addContentView(
            frame,
            ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT),
        )
        root = frame
        surface = video
        cover = dark
        player?.setVideoSurfaceView(video)
        handler.postDelayed(::end, CAP_MS)
    }

    /** Dart's first screen is drawn. */
    fun finish() {
        ready = true
        if (played) end()
    }

    private fun onPlayed() {
        played = true
        if (ready) end()
    }

    private fun end() {
        handler.removeCallbacksAndMessages(null)
        val view = root ?: return
        root = null
        cover?.visibility = View.VISIBLE
        // Two frames on, the cover is on screen and the surface can go unseen.
        view.postOnAnimation {
            view.postOnAnimation {
                surface?.let(view::removeView)
                view.animate().alpha(0f).setDuration(FADE_MS).withEndAction {
                    (view.parent as? ViewGroup)?.removeView(view)
                    release()
                }.start()
            }
        }
    }

    fun release() {
        handler.removeCallbacksAndMessages(null)
        player?.release()
        player = null
        surface = null
        cover = null
        (root?.parent as? ViewGroup)?.removeView(root)
        root = null
    }

    /**
     * Whether a decoder claims 1080p60 AVC, else the 720p30 copy plays: weak
     * TV sticks accept a stream they can't keep up with and draw it garbled.
     * Hardware decoders are preferred where the platform can tell.
     */
    private fun decodesAvc1080p60(): Boolean = runCatching {
        val decoders = MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos.filterNot { it.isEncoder }
        val preferred = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            decoders.filter { it.isHardwareAccelerated }.ifEmpty { decoders }
        } else {
            decoders
        }
        preferred.any { info ->
            runCatching { info.getCapabilitiesForType(MediaFormat.MIMETYPE_VIDEO_AVC) }
                .getOrNull()?.videoCapabilities?.coversHd() == true
        }
    }.getOrDefault(false)

    private fun VideoCapabilities.coversHd(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val points = supportedPerformancePoints
            if (!points.isNullOrEmpty()) {
                val target = VideoCapabilities.PerformancePoint(1920, 1080, 60)
                return points.any { it.covers(target) }
            }
        }
        return areSizeAndRateSupported(1920, 1080, 60.0)
    }

    /** Holds its one child at 16:9, as large as fits, centred. */
    private class FitFrame(activity: Activity) : FrameLayout(activity) {
        override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
            val width = MeasureSpec.getSize(widthMeasureSpec)
            val height = MeasureSpec.getSize(heightMeasureSpec)
            val fitWidth = minOf(width, height * 16 / 9)
            val fitHeight = fitWidth * 9 / 16
            getChildAt(0)?.layoutParams?.let {
                it.width = fitWidth
                it.height = fitHeight
            }
            super.onMeasure(widthMeasureSpec, heightMeasureSpec)
        }
    }
}
