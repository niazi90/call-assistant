package com.example.call_assistant

import android.app.*
import android.content.*
import android.os.Build
import android.telecom.TelecomManager
import android.telephony.SmsManager
import android.telephony.TelephonyManager
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

class CallReceiver : BroadcastReceiver() {
    @Suppress("DEPRECATION")
    override fun onReceive(context: Context, intent: Intent) {
        if (Build.VERSION.SDK_INT < 28) return
        val prefs = context.getSharedPreferences("calls", Context.MODE_PRIVATE)
        fun list(key: String) = JSONArray(prefs.getString(key, "[]"))

        // SMS ka nateeja
        if (intent.action == "SMS_SENT") {
            val h = list("history")
            for (i in 0 until h.length()) {
                val x = h.getJSONObject(i)
                if (x.getLong("time") == intent.getLongExtra("time", 0))
                    x.put("status", if (resultCode == Activity.RESULT_OK) "SMS sent" else "SMS failed")
            }
            prefs.edit().putString("history", h.toString()).apply()
            return
        }

        if (intent.action != TelephonyManager.ACTION_PHONE_STATE_CHANGED) return
        if (intent.getStringExtra(TelephonyManager.EXTRA_STATE) != TelephonyManager.EXTRA_STATE_RINGING) return
        val number = intent.getStringExtra(TelephonyManager.EXTRA_INCOMING_NUMBER) ?: return
        fun key(n: String) = n.filter { it.isDigit() }.takeLast(10)
        val vip = list("vip")
        for (i in 0 until vip.length())
            if (key(vip.getJSONObject(i).getString("number")) == key(number)) return

        val now = System.currentTimeMillis()
        val text = activeText(prefs, now) ?: return
        val old = list("history")
        for (i in 0 until old.length()) {
            val x = old.getJSONObject(i)
            if (key(x.getString("number")) == key(number) && now - x.getLong("time") < 5000) return
        }
        if (!context.getSystemService(TelecomManager::class.java).endCall()) return

        val last = prefs.getLong("last_" + key(number), 0)
        var status = "SMS limit (30 min)"
        if (now - last >= 30 * 60 * 1000) status = "Sending SMS"

        val history = JSONArray().put(JSONObject().put("number", number).put("time", now).put("status", status))
        for (i in 0 until minOf(old.length(), 99)) history.put(old.get(i))
        prefs.edit().putString("history", history.toString()).apply()

        if (now - last >= 30 * 60 * 1000) try {
            val done = PendingIntent.getBroadcast(context, now.toInt(),
                Intent(context, CallReceiver::class.java).setAction("SMS_SENT").putExtra("time", now),
                PendingIntent.FLAG_IMMUTABLE)
            val sms = SmsManager.getDefault()
            val parts = sms.divideMessage(text)
            sms.sendMultipartTextMessage(number, null, parts, ArrayList(parts.map { done }), null)
            prefs.edit().putLong("last_" + key(number), now).apply()
        } catch (e: Exception) { }

        notify(context, number)
    }

    private fun notify(context: Context, number: String) {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel("calls", "Declined calls", NotificationManager.IMPORTANCE_DEFAULT))
        val open = PendingIntent.getActivity(context, 0,
            Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        manager.notify(number.hashCode(), Notification.Builder(context, "calls")
            .setSmallIcon(R.drawable.ic_stat)
            .setContentTitle(if (context.getSharedPreferences("calls", Context.MODE_PRIVATE).getString("lang", "en") == "ur") "کال کاٹ دی گئی" else "Call declined")
            .setContentText(number)
            .setContentIntent(open)
            .setAutoCancel(true)
            .build())
    }

    private fun activeText(prefs: SharedPreferences, ms: Long): String? {
        if ((prefs.getString("busyUntil", null)?.toLongOrNull() ?: 0) > ms)
            return if (prefs.getString("lang", "en") == "ur") "میں ابھی مصروف ہوں، بعد میں کال کروں گا۔" else "I’m busy right now. I’ll call you back later."
        val rules = JSONArray(prefs.getString("rules", "[]"))
        val c = Calendar.getInstance()
        val now = c.get(Calendar.HOUR_OF_DAY) * 60 + c.get(Calendar.MINUTE)
        val today = (c.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
        for (i in 0 until rules.length()) {
            val r = rules.getJSONObject(i)
            val s = r.getInt("start")
            val e = r.getInt("end")
            val day = if (s > e && now < e) (today + 5) % 7 + 1 else today
            val days = r.optJSONArray("days")
            val dayOk = days == null || (0 until days.length()).any { days.getInt(it) == day }
            val inside = if (s <= e) now >= s && now < e else now >= s || now < e
            if (r.getBoolean("on") && dayOk && inside) return r.optString("sms", "I’m busy right now.")
        }
        return null
    }
}
