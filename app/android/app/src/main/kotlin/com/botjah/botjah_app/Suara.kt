package com.botjah.botjah_app

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log
import java.io.File
import java.util.Locale

/**
 * Suara BOTJAH dari mesin text-to-speech di HP. Hasilnya berkas WAV, tidak diputar di sini.
 * Mesin bawaan sebagian merek tidak bisa bahasa Indonesia, jadi semua mesin yang terpasang dicoba, mulai dari bawaan lalu Google.
 */
object Suara {
    private const val GOOGLE = "com.google.android.tts"
    private val utama = Handler(Looper.getMainLooper())

    private class Mesin(val nama: String?) {
        var tts: TextToSpeech? = null
        var siap: Boolean? = null // null: masih dinyalakan
        val antre = mutableListOf<(Boolean) -> Unit>()
    }

    private val mesin = mutableMapOf<String?, Mesin>() // null = bawaan HP
    private val cocok = mutableMapOf<String, String?>() // bahasa -> mesin yang terakhir berhasil
    private val tunggu = mutableMapOf<String, (Boolean) -> Unit>()
    private var nomor = 0

    private fun nyalakan(c: Context, nama: String?, lanjut: (TextToSpeech?) -> Unit) {
        val m = mesin.getOrPut(nama) { Mesin(nama) }
        m.siap?.let { return lanjut(if (it) m.tts else null) }
        m.antre.add { lanjut(if (it) m.tts else null) }
        if (m.tts != null) return
        fun beres(ok: Boolean) {
            if (m.siap != null) return
            m.siap = ok
            if (!ok) {
                mesin.remove(nama) // dicoba lagi lain kali
                try { m.tts?.shutdown() } catch (_: Exception) {}
            }
            m.antre.toList().also { m.antre.clear() }.forEach { it(ok) }
        }
        val dengar = TextToSpeech.OnInitListener { s -> utama.post { beres(s == TextToSpeech.SUCCESS) } }
        m.tts = if (nama == null) TextToSpeech(c, dengar) else TextToSpeech(c, dengar, nama)
        utama.postDelayed({ beres(false) }, 5000)
        m.tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(id: String) {}
            override fun onDone(id: String) = selesai(id, true)
            @Deprecated("Deprecated in Java")
            override fun onError(id: String) = selesai(id, false)
            override fun onStop(id: String, interrupted: Boolean) = selesai(id, false)
        })
    }

    private fun selesai(id: String, ok: Boolean) {
        utama.post { tunggu.remove(id)?.invoke(ok) }
    }

    private fun coba(c: Context, nama: String?, teks: String, bahasa: String, balas: (ByteArray?) -> Unit) = nyalakan(c, nama) { t ->
        if (t == null || t.setLanguage(if (bahasa == "en") Locale.US else Locale("id", "ID")) < TextToSpeech.LANG_AVAILABLE) return@nyalakan balas(null)
        t.setPitch(1.35f)
        t.setSpeechRate(1.0f)
        val id = "botjah_suara_${nomor++}"
        val f = File(c.cacheDir, "$id.wav")
        tunggu[id] = { ok ->
            val isi = try { if (ok) f.readBytes() else null } catch (e: Exception) { null }
            f.delete()
            balas(if (isi != null && isi.size > 1000) isi else null)
        }
        if (t.synthesizeToFile(teks, Bundle(), f, id) != TextToSpeech.SUCCESS) selesai(id, false)
        // Mesin yang diam saja tidak boleh menahan giliran mesin berikutnya
        utama.postDelayed({ selesai(id, false) }, 12_000)
    }

    /** null bila tidak ada satu pun mesin di HP ini yang bisa bahasa itu. */
    fun buat(konteks: Context, teks: String, bahasa: String, balas: (ByteArray?) -> Unit) {
        val c = konteks.applicationContext
        fun urut(sisa: List<String?>) {
            if (sisa.isEmpty()) {
                Log.w("BOTJAH", "Tidak ada suara untuk $bahasa")
                return balas(null)
            }
            coba(c, sisa[0], teks, bahasa) { isi ->
                if (isi == null) urut(sisa.drop(1)) else {
                    cocok[bahasa] = sisa[0]
                    balas(isi)
                }
            }
        }
        nyalakan(c, null) { bawaan ->
            val semua = terpasang(c).filter { it != bawaan?.defaultEngine }.sortedBy { it != GOOGLE }
            val daftar = listOf<String?>(null) + semua
            urut(if (bahasa in cocok && cocok[bahasa] in daftar) listOf(cocok[bahasa]) + daftar.filter { it != cocok[bahasa] } else daftar)
        }
    }

    private fun terpasang(c: Context) = c.packageManager.queryIntentServices(Intent(TextToSpeech.Engine.INTENT_ACTION_TTS_SERVICE), 0).map { it.serviceInfo.packageName }.distinct()

    /** Membuka halaman unduh suara Google, atau Play Store bila mesinnya belum ada. */
    fun pasang(c: Context): Boolean {
        cocok.clear()
        val toko = "details?id=$GOOGLE"
        val cara = listOfNotNull(
            if (GOOGLE in terpasang(c)) Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA).setPackage(GOOGLE) else null,
            Intent(Intent.ACTION_VIEW, Uri.parse("market://$toko")),
            Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/$toko")),
        )
        return cara.any {
            try {
                c.startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                true
            } catch (e: Exception) {
                false
            }
        }
    }
}
