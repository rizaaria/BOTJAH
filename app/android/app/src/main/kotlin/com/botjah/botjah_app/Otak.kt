package com.botjah.botjah_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/** Satu mesin Dart untuk layar dan layanan latar belakang, plus jembatan notifikasi ke lib/services/notif.dart. */
object Otak {
    const val BUKA = "buka"
    private const val KIRIMAN = "kiriman"
    const val JAGA = "jaga"
    const val INGAT = "minum" // id saluran lama, dipakai juga untuk makan
    private var mesin: FlutterEngine? = null
    private var kanal: MethodChannel? = null
    private var dibuka: String? = null
    private var tanpaLayar = false

    fun mesin(c: Context, terlihat: Boolean = false): FlutterEngine {
        mesin?.let { return it }
        val app = c.applicationContext
        tanpaLayar = !terlihat
        buatSaluran(app)
        val e = FlutterEngine(app)
        kanal = MethodChannel(e.dartExecutor.binaryMessenger, "botjah/notif").apply {
            setMethodCallHandler { m, r ->
                when (m.method) {
                    "siap" -> {
                        r.success(mapOf("tanpaLayar" to tanpaLayar, "buka" to dibuka))
                        dibuka = null
                    }
                    "firebase" -> r.success(mapOf("kunci" to app.getString(R.string.google_api_key), "proyek" to app.getString(R.string.project_id), "web" to app.getString(R.string.default_web_client_id)))
                    "alamat" -> Dorong.alamat { r.success(it) }
                    "ambil" -> r.success(Dorong.ambil())
                    "selesai" -> {
                        Dorong.selesai()
                        r.success(null)
                    }
                    "jaga" -> r.success(jaga(app, m.arguments == true))
                    "berkala" -> {
                        berkala(app, m.arguments == true)
                        r.success(null)
                    }
                    "ucapkan" -> Suara.buat(app, m.argument("teks") ?: "", m.argument("bahasa") ?: "id", m.argument<Double>("laju") ?: 1.0, m.argument("suara")) { r.success(it) }
                    "daftarSuara" -> Suara.daftar(app, m.arguments as? String ?: "id") { r.success(it) }
                    "pasangSuara" -> r.success(Suara.pasang(app))
                    "tampil" -> {
                        tampil(app, m.argument("tag") ?: "", m.argument("judul") ?: "", m.argument("isi") ?: "")
                        r.success(null)
                    }
                    "ingatkan" -> {
                        Pengingat.dari(m.argument("apa"))?.simpan(app, m.argument<List<Int>>("jam") ?: emptyList(), m.argument("jumlah") ?: 0, m.argument("hari") ?: "")
                        r.success(null)
                    }
                    "bahasa" -> {
                        simpanan(app).edit().putBoolean("inggris", m.arguments == "en").apply()
                        buatSaluran(app)
                        Beranda.segarkan(app)
                        r.success(null)
                    }
                    "tautan" -> r.success(
                        try {
                            app.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(m.arguments as String)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                            true
                        } catch (e: Exception) { // tidak ada browser
                            false
                        }
                    )
                    "fotoBaca" -> r.success(Foto.baca(app))
                    "fotoPilih" -> Foto.pilih { r.success(it) }
                    "fotoHapus" -> {
                        Foto.hapus(app)
                        r.success(null)
                    }
                    "beranda" -> {
                        Beranda.simpan(app, m.argument("nama") ?: "", m.argument("level") ?: "", m.argument("makan") ?: -1, m.argument("minum") ?: -1)
                        r.success(null)
                    }
                    "pasangBeranda" -> r.success(Beranda.pasang(app))
                    "hapus" -> {
                        manajer(app).cancel(m.arguments as? String, 2)
                        r.success(null)
                    }
                    else -> r.notImplemented()
                }
            }
        }
        mesin = e
        e.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        return e
    }

    fun kabari(apa: String) { kanal?.invokeMethod(apa, null) }
    fun denyut() { kanal?.invokeMethod("denyut", null) }

    fun buka(tag: String) {
        dibuka = tag
        kanal?.invokeMethod("buka", tag, object : MethodChannel.Result {
            override fun success(r: Any?) { dibuka = null }
            override fun error(a: String, b: String?, c: Any?) {}
            override fun notImplemented() {} // Dart belum siap: diambil lewat "siap"
        })
    }

    // ── Layanan ──
    private fun simpanan(c: Context) = c.getSharedPreferences("botjah_native", Context.MODE_PRIVATE)
    fun kata(c: Context, id: String, en: String) = if (simpanan(c).getBoolean("inggris", false)) en else id
    fun harusJaga(c: Context) = simpanan(c).getBoolean("seketika", false)

    /** "jaga" adalah simpanan aplikasi sebelum 1.7: notifikasi menyala. */
    fun berkala(c: Context, on: Boolean) {
        simpanan(c).edit().putBoolean("berkala", on).apply()
        CekService.atur(c, on)
    }

    fun berkalaUlang(c: Context) = CekService.atur(c, simpanan(c).let { it.getBoolean("berkala", it.getBoolean("jaga", false)) })

    fun jaga(c: Context, on: Boolean): Boolean {
        simpanan(c).edit().putBoolean("seketika", on).apply()
        val i = Intent(c, JagaService::class.java)
        if (!on) {
            c.stopService(i)
            return true
        }
        return try {
            if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i) else c.startService(i)
            true
        } catch (e: Exception) { // Android menolak menyalakan layanan dari latar belakang
            Log.w("BOTJAH", "Layanan belum bisa dinyalakan", e)
            false
        }
    }

    // ── Notifikasi ──
    fun manajer(c: Context) = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    /** DEFAULT: berbunyi dan masuk bilah notifikasi, tanpa jendela melayang di atas layar. */
    private fun buatSaluran(c: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        manajer(c).createNotificationChannels(
            listOf(
                NotificationChannel(KIRIMAN, kata(c, "Pelukan, pesan, dan suara", "Hugs, messages, and voice"), NotificationManager.IMPORTANCE_DEFAULT),
                NotificationChannel(INGAT, kata(c, "Pengingat makan dan minum", "Food and water reminders"), NotificationManager.IMPORTANCE_DEFAULT),
                NotificationChannel(JAGA, kata(c, "Tetap terhubung", "Stay connected"), NotificationManager.IMPORTANCE_MIN).apply { setShowBadge(false) },
            )
        )
    }

    fun dasar(c: Context, saluran: String, tag: String?): Notification.Builder {
        val i = Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        if (tag != null) i.putExtra(BUKA, tag)
        @Suppress("DEPRECATION")
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c, saluran) else Notification.Builder(c)
        return b.setSmallIcon(R.drawable.ic_notif)
            .setColor(0xFF4A3DB8.toInt())
            .setContentIntent(PendingIntent.getActivity(c, tag?.hashCode() ?: 0, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
    }

    fun tampil(c: Context, tag: String, judul: String, isi: String, saluran: String = KIRIMAN) {
        buatSaluran(c) // pengingat bisa muncul tanpa mesin Dart
        val b = dasar(c, saluran, tag)
            .setContentTitle(judul)
            .setContentText(isi)
            .setStyle(Notification.BigTextStyle().bigText(isi))
            .setCategory(if (saluran == INGAT) Notification.CATEGORY_REMINDER else Notification.CATEGORY_MESSAGE)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setAutoCancel(true)
        @Suppress("DEPRECATION")
        if (Build.VERSION.SDK_INT < 26) b.setPriority(Notification.PRIORITY_DEFAULT).setDefaults(Notification.DEFAULT_ALL)
        manajer(c).notify(tag, 2, b.build())
    }
}
