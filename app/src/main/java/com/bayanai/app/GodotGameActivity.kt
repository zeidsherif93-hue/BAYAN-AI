package com.crashops.game

import android.os.Bundle
import android.view.View
import android.widget.FrameLayout
import androidx.fragment.app.FragmentActivity
import org.godotengine.godot.Godot
import org.godotengine.godot.GodotFragment
import org.godotengine.godot.GodotHost
import org.godotengine.godot.plugin.GodotPlugin

/**
 * Hosts the embedded Godot scene inside the existing Crash Ops Android application.
 * The app keeps one Godot engine instance in this Activity/process.
 */
class GodotGameActivity : FragmentActivity(), GodotHost {
    private var godotFragment: GodotFragment? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val container = FrameLayout(this).apply {
            id = View.generateViewId()
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        }
        setContentView(container)

        val existing = supportFragmentManager.findFragmentById(container.id)
        if (existing is GodotFragment) {
            godotFragment = existing
        } else {
            godotFragment = GodotFragment()
            supportFragmentManager.beginTransaction()
                .replace(container.id, godotFragment!!)
                .commitNowAllowingStateLoss()
        }
    }

    override fun getActivity() = this

    override fun getGodot(): Godot? = godotFragment?.godot

    override fun getHostPlugins(godot: Godot): Set<GodotPlugin> = emptySet()
}
