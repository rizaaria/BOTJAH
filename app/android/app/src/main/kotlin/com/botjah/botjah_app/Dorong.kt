package com.botjah.botjah_app

import android.os.Handler
import android.os.Looper
import android.util.Log
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Kiriman teman lewat Firebase Cloud Messaging. Isinya terenkripsi dan hanya bisa dibuka oleh kode Dart,
 * yang lalu menampilkan notifikasinya sendiri.
 */
class Dorong : FirebaseMessagingService() {
    override fun onMessageReceived(m: RemoteMessage) {
        val kunci = CountDownLatch(1)
        synchronized(antre) {
            antre.add(m.data["d"] ?: "")
            tunggu = kunci
        }
        utama.post {
            Otak.mesin(this)
            Otak.kabari("dorong") // bila Dart belum siap, diambil sendiri saat ia menyala
        }
        // HP dijaga tetap bangun sampai isinya diolah
        kunci.await(9, TimeUnit.SECONDS)
    }

    override fun onNewToken(t: String) {
        utama.post { Otak.kabari("alamat") }
    }

    companion object {
        private val utama = Handler(Looper.getMainLooper())
        private val antre = mutableListOf<String>()
        private var tunggu: CountDownLatch? = null

        fun ambil(): List<String> = synchronized(antre) { antre.toList().also { antre.clear() } }
        fun selesai() = synchronized(antre) { if (antre.isEmpty()) tunggu?.countDown() }

        /** null bila Firebase tidak dipasang atau HP tanpa Layanan Google Play. */
        fun alamat(hasil: (String?) -> Unit) {
            try {
                FirebaseMessaging.getInstance().token.addOnCompleteListener { hasil(if (it.isSuccessful) it.result else null) }
            } catch (e: Exception) {
                Log.w("BOTJAH", "Firebase belum siap", e)
                hasil(null)
            }
        }
    }
}
