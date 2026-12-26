package com.bingekings.embx.nativevideo

import kotlin.math.abs

/**
 * Follows a bitstream track rebuilt by [PassthroughSilenceRecovery] and says
 * when to give up on it. Some boxes hand back a replacement that never starts
 * either, and the picture waits on the audio clock for as long as it is kept.
 *
 * Only time spent playing counts, so a pause or a rebuffer starts the wait
 * over. The caller owns the clock, so a JVM test can drive it.
 */
class PassthroughFallbackWatch(
    private val stuckAfterMs: Long = 3_000L,
    private val movedMs: Long = 500L,
) {
    enum class Verdict { WAIT, MOVING, FALL_BACK }

    private var anchorMs = 0L
    private var stillSinceMs: Long? = null

    fun start(positionMs: Long) {
        anchorMs = positionMs
        stillSinceMs = null
    }

    fun check(positionMs: Long, playing: Boolean, nowMs: Long): Verdict {
        if (abs(positionMs - anchorMs) >= movedMs) return Verdict.MOVING
        if (!playing) {
            stillSinceMs = null
            return Verdict.WAIT
        }
        val since = stillSinceMs ?: nowMs.also { stillSinceMs = it }
        return if (nowMs - since >= stuckAfterMs) Verdict.FALL_BACK else Verdict.WAIT
    }
}
