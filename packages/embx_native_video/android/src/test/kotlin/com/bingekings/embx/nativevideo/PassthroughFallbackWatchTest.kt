package com.bingekings.embx.nativevideo

import com.bingekings.embx.nativevideo.PassthroughFallbackWatch.Verdict
import org.junit.Assert.assertEquals
import org.junit.Test

class PassthroughFallbackWatchTest {

    private val watch = PassthroughFallbackWatch().apply { start(1_069_002L) }

    @Test
    fun `a rebuilt track that stays still falls back after three seconds`() {
        assertEquals(Verdict.WAIT, watch.check(1_069_002L, playing = true, nowMs = 0))
        assertEquals(Verdict.WAIT, watch.check(1_069_004L, playing = true, nowMs = 2_900))
        assertEquals(Verdict.FALL_BACK, watch.check(1_069_004L, playing = true, nowMs = 3_000))
    }

    @Test
    fun `a rebuilt track that plays is kept`() {
        assertEquals(Verdict.WAIT, watch.check(1_069_002L, playing = true, nowMs = 0))
        assertEquals(Verdict.MOVING, watch.check(1_069_600L, playing = true, nowMs = 3_500))
    }

    @Test
    fun `a pause or a rebuffer starts the wait over`() {
        watch.check(1_069_002L, playing = true, nowMs = 0)
        assertEquals(Verdict.WAIT, watch.check(1_069_002L, playing = false, nowMs = 2_500))
        assertEquals(Verdict.WAIT, watch.check(1_069_002L, playing = true, nowMs = 60_000))
        assertEquals(Verdict.WAIT, watch.check(1_069_002L, playing = true, nowMs = 62_900))
        assertEquals(Verdict.FALL_BACK, watch.check(1_069_002L, playing = true, nowMs = 63_000))
    }

    @Test
    fun `a seek away counts as moving`() {
        assertEquals(Verdict.MOVING, watch.check(900_000L, playing = true, nowMs = 100))
    }
}
