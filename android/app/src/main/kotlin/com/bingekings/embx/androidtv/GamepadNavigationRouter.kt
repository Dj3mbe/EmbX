package com.bingekings.embx.androidtv

import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent

/**
 * Lets a controller move focus in the UI. Pad buttons and the d-pad reach
 * Flutter as real key events, so only the analog stick and a hat d-pad, which
 * arrive as motion events, are turned into directions here.
 */
internal class GamepadNavigationRouter(
    private val onNavigate: (axis: String, direction: String) -> Unit,
) {
    // Off until Dart says otherwise, matching the preference default, so a pad
    // can't drive the UI in the moments before the flag arrives.
    private var navigationEnabled = false
    private var navX = 0
    private var navY = 0

    fun setNavigationEnabled(enabled: Boolean) {
        navigationEnabled = enabled
        // Stick moves go untracked while off, so the first one after turning
        // back on has to read as a change.
        navX = 0
        navY = 0
    }

    /**
     * True when this key is a pad button driving the UI while the user has
     * turned that off. Only the codes Android reserves for pad buttons count,
     * so a remote can't be caught by it whatever it reports itself as, and a
     * pad's d-pad keeps working like any other d-pad.
     */
    fun blocksNavigation(event: KeyEvent): Boolean =
        !navigationEnabled && KeyEvent.isGamepadButton(event.keyCode)

    /**
     * A DualSense or Xbox pad reports its d-pad as a hat. The gamepads plugin
     * consumes every pad motion event, so Android never turns the hat into
     * d-pad keys and it has to be read here.
     */
    fun onMotionEvent(event: MotionEvent) {
        if (!navigationEnabled || !isJoystickMove(event)) return
        updateNavigation("h", axisDirection(event, MotionEvent.AXIS_HAT_X, MotionEvent.AXIS_X), navX) { navX = it }
        updateNavigation("v", axisDirection(event, MotionEvent.AXIS_HAT_Y, MotionEvent.AXIS_Y), navY) { navY = it }
    }

    private fun updateNavigation(axis: String, next: Int, previous: Int, setDirection: (Int) -> Unit) {
        if (next == previous) return
        setDirection(next)
        onNavigate(
            axis,
            when (next) {
                -1 -> if (axis == "h") "left" else "up"
                1 -> if (axis == "h") "right" else "down"
                else -> "none"
            },
        )
    }

    private fun isJoystickMove(event: MotionEvent): Boolean =
        event.source and InputDevice.SOURCE_JOYSTICK == InputDevice.SOURCE_JOYSTICK &&
            event.action == MotionEvent.ACTION_MOVE

    private fun axisDirection(event: MotionEvent, hatAxis: Int, stickAxis: Int): Int =
        direction(event.getAxisValue(hatAxis)).takeIf { it != 0 }
            ?: direction(event.getAxisValue(stickAxis))

    private fun direction(value: Float): Int = when {
        value <= -AXIS_PRESS_THRESHOLD -> -1
        value >= AXIS_PRESS_THRESHOLD -> 1
        else -> 0
    }

    private companion object {
        const val AXIS_PRESS_THRESHOLD = 0.5f
    }
}
