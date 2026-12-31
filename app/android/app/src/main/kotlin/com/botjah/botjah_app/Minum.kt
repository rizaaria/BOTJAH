package com.botjah.botjah_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/** Pengingat minum. Dijadwalkan lewat Android, jadi tetap muncul saat aplikasi ditutup. Bisa telat beberapa menit saat HP tidur. */
object Minum {
    const val AKSI = "minum"
    private const val TARGET = 8
    private fun simpanan(c: Context) = c.getSharedPreferences("botjah_native", Context.MODE_PRIVATE)
    private fun hariIni() = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    /** jam: menit sejak tengah malam, kosong = mati. gelas: yang sudah diminum pada tanggal hari. */
    fun simpan(c: Context, jam: List<Int>, gelas: Int, hari: String) {
        simpanan(c).edit().putString("minum_jam", jam.joinToString(",")).putInt("minum_gelas", gelas).putString("minum_hari", hari).apply()
        jadwal(c)
    }

    fun jadwal(c: Context) {
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(c, 2, Intent(c, Bangun::class.java).setAction(AKSI), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val jam = (simpanan(c).getString("minum_jam", "") ?: "").split(",").mapNotNull { it.toIntOrNull() }
        val kini = System.currentTimeMillis()
        val lanjut = jam.map { m ->
            Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, m / 60)
                set(Calendar.MINUTE, m % 60)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                if (timeInMillis <= kini) add(Calendar.DAY_OF_MONTH, 1)
            }.timeInMillis
        }.minOrNull()
        if (lanjut == null) am.cancel(pi) else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, lanjut, pi)
    }

    fun ingatkan(c: Context) {
        val s = simpanan(c)
        val gelas = if (s.getString("minum_hari", "") == hariIni()) s.getInt("minum_gelas", 0) else 0
        if (!s.getString("minum_jam", "").isNullOrEmpty() && gelas < TARGET) {
            Otak.tampil(c, "minum", "Waktunya minum", if (gelas == 0) "Yuk, gelas pertamamu hari ini!" else "Kamu sudah minum $gelas dari $TARGET gelas.", Otak.MINUM)
        }
        jadwal(c)
    }
}
