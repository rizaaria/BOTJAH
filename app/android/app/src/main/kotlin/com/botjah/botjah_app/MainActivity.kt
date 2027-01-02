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
        Foto.layar = this
        if (savedInstanceState == null) ambil(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        ambil(intent)
    }

    @Deprecated("Cara lama, tapi satu-satunya tanpa pustaka tambahan")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == Foto.KODE) return Foto.hasil(this, if (resultCode == RESULT_OK) data?.data else null)
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        if (Foto.layar === this) Foto.layar = null
        super.onDestroy()
    }

    private fun ambil(i: Intent?) {
        i?.getStringExtra(Otak.BUKA)?.let { Otak.buka(it) }
        i?.removeExtra(Otak.BUKA)
    }
}
