package com.botjah.botjah_app

import android.content.Context
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    // Mesin Dart milik proses, bukan milik layar: tetap hidup saat aplikasi ditutup dari daftar aplikasi
    override fun provideFlutterEngine(context: Context): FlutterEngine = Otak.mesin(context, terlihat = true)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) ambil(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        ambil(intent)
    }

    private fun ambil(i: Intent?) {
        i?.getStringExtra(Otak.BUKA)?.let { Otak.buka(it) }
        i?.removeExtra(Otak.BUKA)
    }
}
