package com.botjah.botjah_app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.RemoteViews
import java.util.TimeZone

/** Widget BOTJAH di layar depan HP. Lapar dan hausnya dihitung di sini, jadi tetap benar saat aplikasi ditutup. */
class Beranda : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) = ids.forEach { m.updateAppWidget(it, gambar(c)) }

    companion object {
        // Sama dengan Progress di lib/services/progress.dart
        private const val MAKAN = 6 * 60
        private const val MINUM = 3 * 60
        private const val RENDAH = .25

        private fun simpanan(c: Context) = c.getSharedPreferences("botjah_native", Context.MODE_PRIVATE)

        /** nama kosong: belum ada BOTJAH di HP ini. makan dan minum: Progress.lastAt, -1 bila belum pernah. */
        fun simpan(c: Context, nama: String, level: String, makan: Int, minum: Int) {
            simpanan(c).edit().putString("w_nama", nama).putString("w_level", level).putInt("w_makan", makan).putInt("w_minum", minum).apply()
            segarkan(c)
        }

        fun segarkan(c: Context) {
            val m = AppWidgetManager.getInstance(c) ?: return
            val ids = m.getAppWidgetIds(ComponentName(c, Beranda::class.java))
            if (ids.isNotEmpty()) m.updateAppWidget(ids, gambar(c))
        }

        /** Menawarkan pemasangan. false: HP atau launcher-nya tidak bisa, pasang dari layar depan. */
        fun pasang(c: Context): Boolean {
            if (Build.VERSION.SDK_INT < 26) return false
            val m = AppWidgetManager.getInstance(c) ?: return false
            return m.isRequestPinAppWidgetSupported && m.requestPinAppWidget(ComponentName(c, Beranda::class.java), null, null)
        }

        /** Menit antara jam 6 dan 22 sejak 1970, waktu setempat. */
        private fun bangun(setempat: Long): Int = (setempat / 86400000L * 960 + ((setempat % 86400000L) / 60000L - 360).coerceIn(0, 960)).toInt()
        private fun isi(kini: Int, akhir: Int, lama: Int) = if (akhir < 0) .5 else (1 - (kini - akhir).toDouble() / lama).coerceIn(0.0, 1.0)

        private fun gambar(c: Context): RemoteViews {
            val s = simpanan(c)
            val t = System.currentTimeMillis().let { it + TimeZone.getDefault().getOffset(it) }
            val jam = (t % 86400000L / 3600000L).toInt()
            val kenyang = isi(bangun(t), s.getInt("w_makan", -1), MAKAN)
            val segar = isi(bangun(t), s.getInt("w_minum", -1), MINUM)
            val nama = s.getString("w_nama", "") ?: ""
            val (muka, kata) = when {
                nama.isEmpty() -> R.drawable.w_senang to Otak.kata(c, "Ketuk untuk berkenalan", "Tap to meet me")
                jam >= 22 || jam < 6 -> R.drawable.w_tidur to Otak.kata(c, "Sedang tidur", "Sleeping")
                kenyang < RENDAH -> R.drawable.w_lapar to Otak.kata(c, "Lapar. Sudah makan?", "Hungry. Have you eaten?")
                segar < RENDAH -> R.drawable.w_haus to Otak.kata(c, "Haus. Minum, yuk!", "Thirsty. Let's drink!")
                kenyang > .5 && segar > .5 -> R.drawable.w_senang to Otak.kata(c, "Lagi senang", "Happy")
                else -> R.drawable.w_santai to Otak.kata(c, "Lagi santai", "Relaxed")
            }
            val i = Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            return RemoteViews(c.packageName, R.layout.beranda).apply {
                setImageViewResource(R.id.w_muka, muka)
                setTextViewText(R.id.w_nama, nama.ifEmpty { "BOTJAH" })
                setTextViewText(R.id.w_kata, kata)
                setTextViewText(R.id.w_level, s.getString("w_level", ""))
                setProgressBar(R.id.w_makan, 100, (kenyang * 100).toInt(), false)
                setProgressBar(R.id.w_minum, 100, (segar * 100).toInt(), false)
                setContentDescription(R.id.w_makan, Otak.kata(c, "Kenyang", "Fullness"))
                setContentDescription(R.id.w_minum, Otak.kata(c, "Segar", "Hydration"))
                setOnClickPendingIntent(R.id.w_semua, PendingIntent.getActivity(c, 9, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
            }
        }
    }
}
