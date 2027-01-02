package com.botjah.botjah_app

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.util.Log
import java.io.File
import kotlin.concurrent.thread

/** Foto pengguna sebagai latar. Pemilih foto milik Android, jadi tidak perlu izin galeri. Salinan kecilnya hanya di HP ini, tidak ikut cadangan. */
object Foto {
    const val KODE = 71
    private const val SISI = 1280
    var layar: Activity? = null
    private var tunggu: ((Any?) -> Unit)? = null
    private fun berkas(c: Context) = File(c.noBackupFilesDir, "latar.jpg")

    fun baca(c: Context): ByteArray? = try { berkas(c).takeIf { it.exists() }?.readBytes() } catch (e: Exception) { null }
    fun hapus(c: Context) { berkas(c).delete() }

    /** Hasil: byte JPEG, "batal", atau null bila gagal. */
    fun pilih(selesai: (Any?) -> Unit) {
        val a = layar ?: return selesai(null)
        tunggu?.invoke("batal")
        tunggu = selesai
        val galeri = Intent(Intent.ACTION_GET_CONTENT).setType("image/*").addCategory(Intent.CATEGORY_OPENABLE)
        for (i in listOfNotNull(if (Build.VERSION.SDK_INT >= 33) Intent(MediaStore.ACTION_PICK_IMAGES) else null, galeri)) {
            try {
                @Suppress("DEPRECATION")
                a.startActivityForResult(i, KODE)
                return
            } catch (e: Exception) {
                Log.w("BOTJAH", "Pemilih foto tidak ada", e)
            }
        }
        jawab(null)
    }

    fun hasil(c: Context, uri: Uri?) {
        if (uri == null) return jawab("batal")
        val app = c.applicationContext
        thread {
            val b = try { salin(app, uri) } catch (e: Throwable) { // termasuk kehabisan memori di HP lama
                Log.w("BOTJAH", "Foto tidak terbaca", e)
                null
            }
            Handler(Looper.getMainLooper()).post { jawab(b) }
        }
    }

    private fun jawab(v: Any?) {
        val t = tunggu
        tunggu = null
        t?.invoke(v)
    }

    private fun salin(c: Context, uri: Uri): ByteArray? {
        fun buka() = c.contentResolver.openInputStream(uri)
        val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        buka()?.use { BitmapFactory.decodeStream(it, null, o) }
        if (o.outWidth <= 0 || o.outHeight <= 0) return null
        var n = 1
        while (maxOf(o.outWidth, o.outHeight) / (n * 2) >= SISI) n *= 2
        val asal = buka()?.use { BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inSampleSize = n }) } ?: return null
        val putar = try {
            when (buka()?.use { ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1) }) {
                ExifInterface.ORIENTATION_ROTATE_90 -> 90f
                ExifInterface.ORIENTATION_ROTATE_180 -> 180f
                ExifInterface.ORIENTATION_ROTATE_270 -> 270f
                else -> 0f
            }
        } catch (e: Exception) { 0f }
        val k = minOf(1f, SISI.toFloat() / maxOf(asal.width, asal.height))
        val jadi = Bitmap.createBitmap(asal, 0, 0, asal.width, asal.height, Matrix().apply { setScale(k, k); postRotate(putar) }, true)
        val f = berkas(c)
        val baru = File(f.path + ".baru")
        baru.outputStream().use { jadi.compress(Bitmap.CompressFormat.JPEG, 85, it) } // lokasi dan data kamera tidak ikut tersalin
        if (!baru.renameTo(f)) return null
        return f.readBytes()
    }
}
