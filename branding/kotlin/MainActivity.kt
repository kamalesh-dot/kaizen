package com.personal.life_tracker

import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onPause() {
        super.onPause()
        OrbitWidget.refresh(this)
    }
}
