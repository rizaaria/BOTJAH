package com.botjah.botjah_app

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.os.Handler
import android.os.Looper

/** Mengecek kiriman kira-kira tiap 15 menit tanpa notifikasi tetap. Saat HP tidur, Android bisa menundanya. */
class CekService : JobService() {
    private val utama = Handler(Looper.getMainLooper())
    private var akhir: Runnable? = null

    override fun onStartJob(p: JobParameters): Boolean {
        Otak.mesin(this)
        Otak.denyut()
        // Cukup untuk menyambung, menerima, dan membalas tanda terima
        akhir = Runnable { jobFinished(p, false) }.also { utama.postDelayed(it, 40_000) }
        return true
    }

    override fun onStopJob(p: JobParameters): Boolean {
        akhir?.let { utama.removeCallbacks(it) }
        return false
    }

    companion object {
        private const val ID = 7
        fun atur(c: Context, on: Boolean) {
            val s = c.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
            if (!on) return s.cancel(ID)
            if (s.allPendingJobs.any { it.id == ID }) return
            s.schedule(
                JobInfo.Builder(ID, ComponentName(c, CekService::class.java))
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setPeriodic(15 * 60 * 1000L)
                    .setPersisted(true)
                    .build()
            )
        }
    }
}
