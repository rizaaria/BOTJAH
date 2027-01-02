package com.botjah.botjah_app

import android.content.Context
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log
import java.io.File
import java.util.Locale

/** Suara BOTJAH dari mesin text-to-speech bawaan HP. Hasilnya berkas WAV, tidak diputar di sini. */
object Suara {
    private val utama = Handler(Looper.getMainLooper())
    private var mesin: TextToSpeech? = null
    private var siap = false
    private val antre = mutableListOf<(Boolean) -> Unit>()
    private val tunggu = mutableMapOf<String, (ByteArray?) -> Unit>()
    private var nomor = 0

    private fun dengan(c: Context, lanjut: (Boolean) -> Unit) {
        if (siap) return lanjut(true)
        antre.add(lanjut)
        if (mesin != null) return
        mesin = TextToSpeech(c.applicationContext) { s ->
            utama.post {
                siap = s == TextToSpeech.SUCCESS
                if (!siap) mesin = null // dicoba lagi lain kali
                antre.toList().also { antre.clear() }.forEach { it(siap) }
            }
        }
        mesin?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(id: String) {}
            override fun onDone(id: String) = selesai(id, true)
            @Deprecated("Deprecated in Java")
            override fun onError(id: String) = selesai(id, false)
            override fun onStop(id: String, interrupted: Boolean) = selesai(id, false)
        })
    }

    private fun berkas(c: Context, id: String) = File(c.cacheDir, "$id.wav")
    private var konteks: Context? = null

    private fun selesai(id: String, ok: Boolean) {
        utama.post {
            val balas = tunggu.remove(id) ?: return@post
            val f = berkas(konteks!!, id)
            balas(try { if (ok) f.readBytes() else null } catch (e: Exception) { null })
            f.delete()
        }
    }

    /** null bila HP tidak punya suara untuk bahasa itu. */
    fun buat(c: Context, teks: String, bahasa: String, balas: (ByteArray?) -> Unit) {
        konteks = c.applicationContext
        dengan(c) { ok ->
            val t = mesin
            if (!ok || t == null || t.setLanguage(if (bahasa == "en") Locale.US else Locale("id", "ID")) < TextToSpeech.LANG_AVAILABLE) {
                Log.w("BOTJAH", "Tidak ada suara untuk $bahasa")
                return@dengan balas(null)
            }
            t.setPitch(1.35f)
            t.setSpeechRate(1.0f)
            val id = "botjah_suara_${nomor++}"
            tunggu[id] = balas
            if (t.synthesizeToFile(teks, Bundle(), berkas(c, id), id) != TextToSpeech.SUCCESS) selesai(id, false)
        }
    }
}
