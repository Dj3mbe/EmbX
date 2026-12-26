package com.bingekings.embx.androidtv

import android.view.KeyEvent
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class HeldDpadPolicyTest {
    @Test
    fun `every second repeat of a held key passes`() {
        val policy = HeldDpadPolicy()
        assertFalse(policy.drops(KeyEvent.KEYCODE_DPAD_DOWN, 0, 1000))
        val dropped = (1..6).map { policy.drops(KeyEvent.KEYCODE_DPAD_DOWN, it, 1350L + it * 50) }
        assertEquals(listOf(false, true, false, true, false, true), dropped)
    }

    @Test
    fun `quick single presses all pass`() {
        val policy = HeldDpadPolicy()
        assertFalse(policy.drops(KeyEvent.KEYCODE_DPAD_UP, 0, 1000))
        assertFalse(policy.drops(KeyEvent.KEYCODE_DPAD_UP, 0, 1040))
    }

    @Test
    fun `other held keys are left alone`() {
        val policy = HeldDpadPolicy()
        assertFalse(policy.drops(KeyEvent.KEYCODE_DPAD_RIGHT, 1, 1000))
        assertFalse(policy.drops(KeyEvent.KEYCODE_DPAD_RIGHT, 2, 1050))
    }
}
