package com.bingekings.embx.androidtv

import android.view.KeyEvent

/**
 * Slows a held Up or Down on a TV. Android repeats a held key about 20 times a
 * second, too fast to follow down a list, so repeats closer together than
 * [MIN_INTERVAL_MS] are dropped. Single presses are never touched.
 */
internal class HeldDpadPolicy {
    private var lastPassed = 0L

    fun drops(event: KeyEvent, isTelevision: Boolean): Boolean =
        isTelevision &&
            event.action == KeyEvent.ACTION_DOWN &&
            drops(event.keyCode, event.repeatCount, event.eventTime)

    fun drops(keyCode: Int, repeatCount: Int, eventTime: Long): Boolean {
        if (keyCode != KeyEvent.KEYCODE_DPAD_UP && keyCode != KeyEvent.KEYCODE_DPAD_DOWN) return false
        if (repeatCount > 0 && eventTime - lastPassed < MIN_INTERVAL_MS) return true
        lastPassed = eventTime
        return false
    }

    companion object {
        // Just under two of Android's 50 ms repeats, so every second one passes.
        const val MIN_INTERVAL_MS = 90L
    }
}
