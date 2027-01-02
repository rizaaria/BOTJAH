package com.botjah.botjah_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log

/** Menjaga aplikasi tetap hidup supaya kiriman teman dan BOTJAH masuk saat layarnya ditutup. */
class JagaService : Service() {
    override fun onBind(i: Intent?): IBinder? = null

    override fun onStartCommand(i: Intent?, flags: Int, id: Int): Int {
        Otak.mesin(this) // membuat saluran notifikasi lebih dulu
        val n = Otak.dasar(this, Otak.JAGA, null)
            .setContentTitle(Otak.kata(this, "BOTJAH siap menerima kiriman", "BOTJAH is ready to receive"))
            .setOngoing(true)
            .setShowWhen(false)
            .build()
        try {
            if (Build.VERSION.SDK_INT >= 29) startForeground(1, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE) else startForeground(1, n)
        } catch (e: Exception) {
            Log.w("BOTJAH", "Layanan ditolak sistem", e)
            stopSelf()
            return START_NOT_STICKY
        }
        hidup = true
        jadwal(this)
        return START_STICKY
    }

    override fun onDestroy() {
        hidup = false
        if (!Otak.harusJaga(this)) alarm(this).cancel(denyut(this))
        super.onDestroy()
    }

    companion object {
        var hidup = false
        private const val JEDA = 9 * 60 * 1000L
        private fun alarm(c: Context) = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        private fun denyut(c: Context) = PendingIntent.getBroadcast(c, 1, Intent(c, Bangun::class.java).setAction("denyut"), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)

        /** Saat HP tidur nyenyak timer Dart berhenti, jadi sambungan dicek lewat alarm (tidak presisi, tanpa izin khusus). */
        fun jadwal(c: Context) = alarm(c).setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, SystemClock.elapsedRealtime() + JEDA, denyut(c))
    }
}

/** Menyala lagi sesudah HP dihidupkan ulang atau aplikasi diperbarui, dan denyut berkala. */
class Bangun : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        Pengingat.dari(i.action)?.let { return it.ingatkan(c) }
        if (i.action != "denyut") Otak.berkalaUlang(c)
        if (i.action != "denyut") Beranda.segarkan(c)
        if (i.action != "denyut") Pengingat.jadwalSemua(c) // HP menyala ulang, aplikasi diperbarui, atau jam HP diubah
        if (i.action == Intent.ACTION_TIME_CHANGED || i.action == Intent.ACTION_TIMEZONE_CHANGED) return
        if (!Otak.harusJaga(c)) return
        if (i.action == "denyut") {
            (c.getSystemService(Context.POWER_SERVICE) as PowerManager).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "botjah:denyut").acquire(15_000)
            if (JagaService.hidup) Otak.denyut()
            JagaService.jadwal(c)
        }
        if (!JagaService.hidup) Otak.jaga(c, true)
    }
}
