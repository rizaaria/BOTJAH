package com.botjah.botjah_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/** Pengingat minum dan makan. Dijadwalkan lewat Android, jadi tetap muncul saat aplikasi ditutup. Bisa telat beberapa menit saat HP tidur. */
class Pengingat private constructor(private val nama: String, private val kode: Int, private val target: Int) {
    companion object {
        private val semua = listOf(Pengingat("minum", 2, 8), Pengingat("makan", 3, 3))
        fun dari(nama: String?) = semua.firstOrNull { it.nama == nama }
        fun jadwalSemua(c: Context) = semua.forEach { it.jadwal(c) }
        private fun simpanan(c: Context) = c.getSharedPreferences("botjah_native", Context.MODE_PRIVATE)
        private fun hariIni() = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
    }

    /** jam: menit sejak tengah malam, kosong = mati. jumlah: yang sudah dicatat pada tanggal hari. */
    fun simpan(c: Context, jam: List<Int>, jumlah: Int, hari: String) {
        simpanan(c).edit().putString("${nama}_jam", jam.joinToString(",")).putInt("${nama}_gelas", jumlah).putString("${nama}_hari", hari).apply()
        jadwal(c)
    }

    private fun jadwal(c: Context) {
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(c, kode, Intent(c, Bangun::class.java).setAction(nama), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val jam = (simpanan(c).getString("${nama}_jam", "") ?: "").split(",").mapNotNull { it.toIntOrNull() }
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
        val n = if (s.getString("${nama}_hari", "") == hariIni()) s.getInt("${nama}_gelas", 0) else 0
        if (!s.getString("${nama}_jam", "").isNullOrEmpty() && n < target) {
            val minum = nama == "minum"
            val judul = if (minum) Otak.kata(c, "Waktunya minum", "Time to drink") else Otak.kata(c, "Waktunya makan", "Time to eat")
            val isi = when {
                minum && n == 0 -> Otak.kata(c, "Yuk, gelas pertamamu hari ini!", "Time for your first glass today!")
                minum -> Otak.kata(c, "Kamu sudah minum $n dari $target gelas.", "You had $n of $target glasses.")
                n == 0 -> Otak.kata(c, "Yuk makan, BOTJAH juga lapar!", "Let's eat, BOTJAH is hungry too!")
                else -> Otak.kata(c, "Kamu sudah makan $n dari $target kali.", "You had $n of $target meals.")
            }
            Otak.tampil(c, nama, judul, isi, Otak.INGAT)
        }
        jadwal(c)
    }
}
