package id.irfan.xerafarm

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject

/** Notifikasi lokal XeraFarm: AlarmManager + NotificationManager, tanpa server. */
object XeraNotifications {
    private const val CHANNEL_ID = "xerafarm_pengingat"
    private const val PREFS = "xerafarm_notifications"
    private const val KEY_ITEMS = "items_json"

    fun ensureChannel(ctx: Context) {
        if (Build.VERSION.SDK_INT >= 26) {
            val mgr = ctx.getSystemService(NotificationManager::class.java)
            if (mgr.getNotificationChannel(CHANNEL_ID) == null) {
                mgr.createNotificationChannel(
                    NotificationChannel(
                        CHANNEL_ID,
                        "Pengingat XeraFarm",
                        NotificationManager.IMPORTANCE_DEFAULT
                    ).apply {
                        description = "Jadwal vaksin, obat, dan stok menipis"
                    }
                )
            }
        }
    }

    fun show(ctx: Context, id: Int, title: String, body: String) {
        ensureChannel(ctx)
        val open = PendingIntent.getActivity(
            ctx, id,
            Intent(ctx, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val notif = NotificationCompat.Builder(ctx, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setContentIntent(open)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .build()
        val mgr = ctx.getSystemService(NotificationManager::class.java)
        try {
            mgr.notify(id, notif)
        } catch (_: SecurityException) {
            // Izin notifikasi belum diberikan.
        }
    }

    private fun pendingIntent(ctx: Context, id: Int, title: String, body: String): PendingIntent {
        val intent = Intent(ctx, XeraAlarmReceiver::class.java).apply {
            putExtra("id", id)
            putExtra("title", title)
            putExtra("body", body)
        }
        return PendingIntent.getBroadcast(
            ctx, id, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    /** Ganti seluruh jadwal. items: daftar map id/title/body/atMillis dari Dart. */
    fun scheduleAll(ctx: Context, items: List<Map<String, Any?>>) {
        ensureChannel(ctx)
        val prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        // Batalkan jadwal lama.
        val old = try {
            JSONArray(prefs.getString(KEY_ITEMS, "[]"))
        } catch (_: Exception) {
            JSONArray()
        }
        val alarm = ctx.getSystemService(AlarmManager::class.java)
        for (i in 0 until old.length()) {
            val o = old.optJSONObject(i) ?: continue
            alarm.cancel(pendingIntent(ctx, o.optInt("nid"), "", ""))
        }
        val now = System.currentTimeMillis()
        val saved = JSONArray()
        for (item in items) {
            val at = (item["atMillis"] as? Number)?.toLong() ?: continue
            if (at <= now) continue
            val title = item["title"]?.toString() ?: "XeraFarm"
            val body = item["body"]?.toString() ?: ""
            val nid = (item["id"]?.toString() ?: title).hashCode() and 0x3fffffff
            // Inexact window: tidak butuh izin exact alarm, hemat baterai.
            alarm.setWindow(
                AlarmManager.RTC_WAKEUP, at, 10 * 60 * 1000L,
                pendingIntent(ctx, nid, title, body)
            )
            saved.put(
                JSONObject()
                    .put("nid", nid)
                    .put("title", title)
                    .put("body", body)
                    .put("atMillis", at)
            )
        }
        prefs.edit().putString(KEY_ITEMS, saved.toString()).apply()
    }

    fun rescheduleFromPrefs(ctx: Context) {
        val prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val arr = try {
            JSONArray(prefs.getString(KEY_ITEMS, "[]"))
        } catch (_: Exception) {
            JSONArray()
        }
        val items = mutableListOf<Map<String, Any?>>()
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            items.add(
                mapOf(
                    "id" to o.optInt("nid").toString(),
                    "title" to o.optString("title"),
                    "body" to o.optString("body"),
                    "atMillis" to o.optLong("atMillis")
                )
            )
        }
        // scheduleAll membatalkan dari prefs lalu memasang ulang; id numerik
        // yang sama menghasilkan nid berbeda, jadi pasang manual di sini.
        ensureChannel(ctx)
        val alarm = ctx.getSystemService(AlarmManager::class.java)
        val now = System.currentTimeMillis()
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            val at = o.optLong("atMillis")
            if (at <= now) continue
            alarm.setWindow(
                AlarmManager.RTC_WAKEUP, at, 10 * 60 * 1000L,
                pendingIntent(ctx, o.optInt("nid"), o.optString("title"), o.optString("body"))
            )
        }
    }
}

class XeraAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        XeraNotifications.show(
            ctx,
            intent.getIntExtra("id", 1),
            intent.getStringExtra("title") ?: "XeraFarm",
            intent.getStringExtra("body") ?: ""
        )
    }
}

class XeraBootReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            XeraNotifications.rescheduleFromPrefs(ctx)
        }
    }
}
