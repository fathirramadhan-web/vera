package com.example.vera

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

/**
 * Menjadwalkan ulang pengingat harian setelah reboot, pembaruan aplikasi,
 * atau perubahan waktu/zona waktu. Jadwal disimpan di SharedPreferences
 * oleh side Dart (`vera_reminders`), berisi daftar `id|judul` dipisah `\n`.
 */
class BootReceiver : BroadcastReceiver() {
    companion object {
        const val CHANNEL_ID = "vera_reminders"
        const val PREFS = "FlutterSharedPreferences"
        const val KEY_REMINDERS = "flutter.vera_reminders"
        const val REMINDER_HOUR = 8
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> rescheduleAll(context)
        }
    }

    private fun rescheduleAll(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val lines = prefs.getString(KEY_REMINDERS, "") ?: return
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (line in lines.split('\n')) {
            if (line.isBlank()) continue
            val sep = line.indexOf('|')
            if (sep < 0) continue
            val id = line.substring(0, sep).toIntOrNull() ?: continue
            val title = line.substring(sep + 1)
            schedule(context, manager, id, title)
        }
    }

    private fun schedule(context: Context, manager: AlarmManager, id: Int, title: String) {
        val channel = NotificationChannel(CHANNEL_ID, "Pengingat VERA", NotificationManager.IMPORTANCE_DEFAULT)
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)

        val show = Intent(context, ShowReceiver::class.java).apply {
            action = "com.example.vera.SHOW"
            putExtra("id", id)
            putExtra("title", title)
        }
        val showPending = PendingIntent.getBroadcast(
            context, id, show, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, REMINDER_HOUR)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
        }
        manager.setInexactRepeating(AlarmManager.RTC_WAKEUP, cal.timeInMillis,
            AlarmManager.INTERVAL_DAY, showPending)
    }
}

/** Menampilkan notifikasi saat alarm berbunyi. */
class ShowReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", 0)
        val title = intent.getStringExtra("title") ?: return
        // Pengingat bisa sudah selesai/dihapus: batalkan tampil bila tidak ada di daftar.
        val lines = context.getSharedPreferences(BootReceiver.PREFS, Context.MODE_PRIVATE)
            .getString(BootReceiver.KEY_REMINDERS, "") ?: ""
        if (lines.split('\n').none { it.startsWith("$id|") }) return
        val channel = NotificationChannel(
            BootReceiver.CHANNEL_ID, "Pengingat VERA",
            NotificationManager.IMPORTANCE_DEFAULT)
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        val notification = Notification.Builder(context, BootReceiver.CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_notification_overlay)
            .setContentTitle("VERA: $title")
            .setContentText("Cek catatan kendaraanmu di VERA.")
            .setAutoCancel(true)
            .build()
        context.getSystemService(NotificationManager::class.java).notify(id, notification)
    }
}
