package com.botjah.botjah_app

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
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

    /** Suara yang siap dipakai untuk satu bahasa, yang mutunya paling baik di depan. */
    private fun suara(t: TextToSpeech, bahasa: String): List<Voice> = try {
        t.voices.orEmpty().filter {
            val l = it.locale
            (if (bahasa == "en") l.isO3Language == "eng" && l.country == "US" else l.isO3Language == "ind") &&
                TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty() && !it.name.endsWith("-language")
        }.sortedWith(compareBy({ it.isNetworkConnectionRequired }, { -it.quality }, { it.name }))
    } catch (_: Exception) { // sebagian mesin melempar kesalahan di sini
        emptyList()
    }

    /** [{id, internet}] dari mesin bawaan dan Google. id = mesin|nama suara. */
    fun daftar(konteks: Context, bahasa: String, balas: (List<Map<String, Any>>) -> Unit) {
        val c = konteks.applicationContext
        nyalakan(c, null) { bawaan ->
            val awal = bawaan?.defaultEngine ?: ""
            fun isi(t: TextToSpeech?, nama: String) = if (t == null) emptyList() else suara(t, bahasa).map { mapOf("id" to "$nama|${it.name}", "internet" to it.isNetworkConnectionRequired) }
            if (awal == GOOGLE || GOOGLE !in terpasang(c)) return@nyalakan balas(isi(bawaan, awal).take(12))
            nyalakan(c, GOOGLE) { balas((isi(it, GOOGLE) + isi(bawaan, awal)).take(12)) }
        }
    }

    private fun coba(c: Context, nama: String?, teks: String, bahasa: String, laju: Double, pilihan: String?, balas: (ByteArray?) -> Unit) = nyalakan(c, nama) { t ->
        if (t == null || t.setLanguage(if (bahasa == "en") Locale.US else Locale("id", "ID")) < TextToSpeech.LANG_AVAILABLE) return@nyalakan balas(null)
        val ada = suara(t, bahasa)
        val v = if (pilihan == null) ada.firstOrNull { !it.isNetworkConnectionRequired } else ada.firstOrNull { it.name == pilihan } ?: return@nyalakan balas(null)
        if (v != null) t.voice = v
        // Nadanya dinaikkan di speech.dart dengan memutar lebih cepat; dari mesin suaranya terdengar seperti robot
        t.setPitch(1.0f)
        t.setSpeechRate(laju.toFloat())
        val id = "botjah_suara_${nomor++}"
        val f = File(c.cacheDir, "$id.wav")
        tunggu[id] = { ok ->
            val isi = try { if (ok) f.readBytes() else null } catch (e: Exception) { null }
            f.delete()
            balas(if (isi != null && isi.size > 1000) isi else null)
        }
        if (t.synthesizeToFile(teks, Bundle(), f, id) != TextToSpeech.SUCCESS) selesai(id, false)
        // Mesin yang diam saja tidak boleh menahan giliran mesin berikutnya
        utama.postDelayed({ selesai(id, false) }, if (v?.isNetworkConnectionRequired == true) 10_000 else 20_000)
    }

    /** null bila tidak ada satu pun mesin di HP ini yang bisa bahasa itu. */
    fun buat(konteks: Context, teks: String, bahasa: String, laju: Double, pilihan: String?, balas: (ByteArray?) -> Unit) {
        val c = konteks.applicationContext
        fun urut(sisa: List<String?>) {
            if (sisa.isEmpty()) {
                Log.w("BOTJAH", "Tidak ada suara untuk $bahasa")
                return balas(null)
            }
            coba(c, sisa[0], teks, bahasa, laju, null) { isi ->
                if (isi == null) urut(sisa.drop(1)) else {
                    cocok[bahasa] = sisa[0]
                    balas(isi)
                }
            }
        }
        nyalakan(c, null) { bawaan ->
            val semua = terpasang(c).filter { it != bawaan?.defaultEngine }.sortedBy { it != GOOGLE }
            val daftar = listOf<String?>(null) + semua
            val lanjut = { urut(if (bahasa in cocok && cocok[bahasa] in daftar) listOf(cocok[bahasa]) + daftar.filter { it != cocok[bahasa] } else daftar) }
            val m = pilihan?.substringBefore('|')
            // Suara pilihan dulu; bila gagal, misalnya butuh internet, pakai yang ada
            if (m == null || (m != bawaan?.defaultEngine && m !in semua)) lanjut()
            else coba(c, if (m == bawaan?.defaultEngine) null else m, teks, bahasa, laju, pilihan.substringAfter('|')) { isi -> if (isi != null) balas(isi) else lanjut() }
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
