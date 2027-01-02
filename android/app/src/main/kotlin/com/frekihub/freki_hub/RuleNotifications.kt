package com.frekihub.freki_hub

import android.Manifest
import android.app.*
import android.content.*
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.net.Uri
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/** Persistent, single-occurrence alarms. Repeating schedules use the next local day. */
object RuleNotifications {
    private const val CHANNEL = "frekihub_rule_reminders"
    private const val GROUP_KEY = "frekihub_reminders_group"
    private const val NOTIFICATION_ID = 93
    private const val SUMMARY_ID = 9300
    internal const val ACTION_SNOOZE = "com.frekihub.freki_hub.ACTION_SNOOZE_REMINDER"
    internal const val ACTION_DELIVER_SNOOZE = "com.frekihub.freki_hub.ACTION_DELIVER_SNOOZE"
    private const val SNOOZE_MS = 15L * 60L * 1000L

    private fun prefs(c: Context) = c.getSharedPreferences("rule_notifications", Context.MODE_PRIVATE)
    fun exactAllowed(c: Context) = c.getSystemService(AlarmManager::class.java).canScheduleExactAlarms()
    fun count(c: Context) = prefs(c).all.values.count {
        val s = JSONObject(it as String)
        s.optInt("limit") == -1 || s.optInt("sent") < s.optInt("limit")
    }
    private fun operation(c: Context, key: String, due: Long, token: String) = PendingIntent.getBroadcast(c, 0,
        Intent(c, RuleNotificationReceiver::class.java).setData(Uri.Builder().scheme("frekihub").authority("reminder").appendPath(key).build())
            .putExtra("key", key).putExtra("due", due).putExtra("token", token),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    fun nextTime(time: String, after: Long): Long = nextTime(time, after, intArrayOf(1, 2, 3, 4, 5, 6, 7))

    fun nextTime(time: String, after: Long, days: IntArray): Long {
        require(days.isNotEmpty() && days.all { it in 1..7 })
        val parts = time.split(":")
        for (offset in 0..7) {
            val date = Calendar.getInstance().apply {
                timeInMillis = after
                add(Calendar.DAY_OF_YEAR, offset)
                set(Calendar.HOUR_OF_DAY, parts[0].toInt()); set(Calendar.MINUTE, parts[1].toInt())
                set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            }
            val day = (date.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
            if (day in days && date.timeInMillis > after) return date.timeInMillis
        }
        error("No eligible weekday occurrence")
    }

    private fun days(definition: JSONObject): IntArray {
        val selected = definition.optJSONArray("days") ?: return intArrayOf(1, 2, 3, 4, 5, 6, 7)
        return IntArray(selected.length()) { selected.getInt(it) }
    }
    private fun nextTime(definition: JSONObject, after: Long) = nextTime(definition.getString("time"), after, days(definition))
    private fun repeats(definition: JSONObject) = definition.optBoolean("daily") || definition.has("days")

    private fun arm(c: Context, key: String, state: JSONObject) {
        if (state.getInt("limit") != -1 && state.getInt("sent") >= state.getInt("limit")) return
        val alarm = c.getSystemService(AlarmManager::class.java)
        val intent = operation(c, key, state.getLong("due"), state.getString("token"))
        if (exactAllowed(c)) {
            try { alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, state.getLong("due"), intent); return }
            catch (_: SecurityException) { /* Access may be revoked between checking and scheduling. */ }
        }
        alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, state.getLong("due"), intent)
    }

    @Synchronized fun sync(c: Context, restore: Boolean = false) {
        val storage = prefs(c)
        val wanted = mutableSetOf<String>()
        val rules = Automation.config(c).optJSONArray("rules")
        if (rules != null) for (r in 0 until rules.length()) {
            val rule = rules.getJSONObject(r)
            if (!rule.optBoolean("enabled", true)) continue
            val schedules = rule.optJSONObject("program")?.optJSONArray("schedules") ?: continue
            for (n in 0 until minOf(schedules.length(), 16)) {
                val definition = schedules.getJSONObject(n)
                val key = rule.getString("id") + ":" + definition.getString("name")
                wanted.add(key)
                // Source changes also restart the delivery counter; context refreshes never do.
                val fingerprint = rule.optString("source") + definition.toString()
                val old = storage.getString(key, null)?.let { JSONObject(it) }
                val state = if (old?.optString("fingerprint") == fingerprint) JSONObject(old.toString()) else JSONObject()
                    .put("fingerprint", fingerprint).put("token", java.util.UUID.randomUUID().toString())
                    .put("definition", definition).put("limit", definition.getInt("count")).put("sent", 0)
                    .put("due", nextTime(definition, System.currentTimeMillis()))
                val modeChanged = !state.has("exact") || state.optBoolean("exact") != exactAllowed(c)
                state.put("exact", exactAllowed(c))
                if (restore) state.put("due", nextTime(definition, System.currentTimeMillis()))
                if (old == null || old.toString() != state.toString()) storage.edit().putString(key, state.toString()).commit()
                if (restore || modeChanged || old == null || old.optString("fingerprint") != fingerprint) arm(c, key, state)
            }
        }
        for (key in storage.all.keys - wanted) {
            val state = JSONObject(storage.getString(key, "{}")!!)
            val intent = operation(c, key, state.optLong("due"), state.optString("token"))
            c.getSystemService(AlarmManager::class.java).cancel(intent)
            intent.cancel()
            storage.edit().remove(key).commit()
        }
    }

    @Synchronized fun deliver(c: Context, intent: Intent) {
        // Check the current enabled rules even if configuration changed as the alarm arrived.
        sync(c)
        val key = intent.getStringExtra("key") ?: return
        val storage = prefs(c)
        val state = storage.getString(key, null)?.let { JSONObject(it) } ?: return
        val due = state.getLong("due")
        if (due != intent.getLongExtra("due", -1) || state.getString("token") != intent.getStringExtra("token") || System.currentTimeMillis() < due) return
        if (state.getInt("limit") != -1 && state.getInt("sent") >= state.getInt("limit")) return
        val definition = state.getJSONObject("definition")
        val today = (Calendar.getInstance().get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
        if (today !in days(definition)) {
            // An inexact alarm delayed into an excluded day must not consume a repeat.
            state.put("due", nextTime(definition, System.currentTimeMillis()))
            storage.edit().putString(key, state.toString()).commit()
            arm(c, key, state)
            return
        }
        val scheduleName = definition.getString("name")
        val delivered = post(c, definition.getString("title"), definition.getString("body"), "rule:$key:$due", scheduleName)
        if (delivered) {
            state.put("sent", state.getInt("sent") + 1)
            Automation.emit(c, JSONObject().put("action", "scheduled_notification").put("time", System.currentTimeMillis())
                .put("title", "Sent reminder: " + definition.getString("title")).put("schedule", scheduleName))
        }
        // Skip missed occurrences instead of sending a burst. Denied permission consumes no repeat count.
        if (repeats(definition) || !delivered) {
            state.put("due", nextTime(definition, maxOf(System.currentTimeMillis(), due)))
        }
        storage.edit().putString(key, state.toString()).commit()
        if (repeats(definition) || !delivered) arm(c, key, state)
    }

    internal fun scheduleSnooze(c: Context, intent: Intent) {
        val tag = intent.getStringExtra("tag") ?: return
        val title = intent.getStringExtra("title") ?: return
        val body = intent.getStringExtra("body") ?: return
        val scheduleName = intent.getStringExtra("scheduleName")

        c.getSystemService(NotificationManager::class.java).cancel(tag, NOTIFICATION_ID)

        val due = System.currentTimeMillis() + SNOOZE_MS
        val deliverIntent = Intent(c, RuleNotificationReceiver::class.java)
            .setAction(ACTION_DELIVER_SNOOZE)
            .setData(Uri.Builder().scheme("frekihub").authority("reminder-snooze").appendPath(tag).build())
            .putExtra("tag", tag)
            .putExtra("title", title)
            .putExtra("body", body)
            .putExtra("scheduleName", scheduleName)
        val pending = PendingIntent.getBroadcast(
            c,
            0,
            deliverIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val alarm = c.getSystemService(AlarmManager::class.java)
        if (exactAllowed(c)) {
            try { alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, due, pending); return }
            catch (_: SecurityException) { }
        }
        alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, due, pending)
    }

    fun post(c: Context, title: String, body: String, tag: String, scheduleName: String? = null): Boolean {
        val manager = c.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel(CHANNEL, "Rule reminders", NotificationManager.IMPORTANCE_DEFAULT))
        val allowed = (c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) &&
            manager.areNotificationsEnabled() && (manager.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)
        if (!allowed) return false

        val palette = NotificationIdentity.palette(c)
        val open = PendingIntent.getActivity(
            c,
            NOTIFICATION_ID,
            Intent(c, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val snoozeIntent = Intent(c, RuleNotificationReceiver::class.java)
            .setAction(ACTION_SNOOZE)
            .setData(Uri.Builder().scheme("frekihub").authority("snooze").appendPath(tag).build())
            .putExtra("tag", tag)
            .putExtra("title", title)
            .putExtra("body", body)
            .putExtra("scheduleName", scheduleName)
        val snoozePending = PendingIntent.getBroadcast(
            c,
            0,
            snoozeIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val snoozeAction = Notification.Action.Builder(
            Icon.createWithResource(c, R.drawable.ic_notif_snooze),
            "Snooze 15m",
            snoozePending
        ).build()
        val openAction = Notification.Action.Builder(
            Icon.createWithResource(c, R.drawable.ic_notif_open),
            "Open",
            open
        ).build()

        val subText = if (!scheduleName.isNullOrBlank()) "Rule \u00B7 $scheduleName" else "Automation reminder"
        val badge = NotificationIdentity.reminderBadge(palette.reminderAccent)
        val timeLabel = SimpleDateFormat("h:mm a", Locale.getDefault()).format(Date())

        val publicVersion = Notification.Builder(c, CHANNEL)
            .setSmallIcon(R.drawable.ic_rule_reminder)
            .setColor(palette.accent)
            .setLargeIcon(badge)
            .setContentTitle("FrekiHub reminder")
            .setContentText("Scheduled automation reminder")
            .build()

        val builder = Notification.Builder(c, CHANNEL)
            .setSmallIcon(R.drawable.ic_rule_reminder)
            .setColor(palette.accent)
            .setLargeIcon(badge)
            .setSubText(subText)
            .setContentTitle(title)
            .setContentText(body)
            .setContentIntent(open)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setGroup(GROUP_KEY)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setPublicVersion(publicVersion)
            .addAction(snoozeAction)
            .addAction(openAction)

        if (body.length <= 180 && body.lines().size <= 4) {
            val card = NotificationIdentity.reminderCard(
                context = c,
                title = title,
                body = body,
                scheduleName = scheduleName,
                timeLabel = timeLabel,
                accent = palette.reminderAccent
            )
            builder.setStyle(
                Notification.BigPictureStyle()
                    .bigPicture(card)
                    .bigLargeIcon(null as Icon?)
                    .showBigPictureWhenCollapsed(false)
                    .setBigContentTitle(title)
                    .setSummaryText(body)
            )
        } else {
            builder.setStyle(Notification.BigTextStyle().bigText(body))
        }

        return try {
            manager.notify(tag, NOTIFICATION_ID, builder.build())
            updateGroupSummary(c, manager, open, palette.accent)
            true
        } catch (_: SecurityException) {
            false
        }
    }

    private fun updateGroupSummary(
        c: Context,
        manager: NotificationManager,
        open: PendingIntent,
        accent: Int
    ) {
        val active = try {
            manager.activeNotifications
                .filter { it.notification.channelId == CHANNEL && it.id != SUMMARY_ID }
                .sortedByDescending { it.postTime }
        } catch (_: Exception) {
            return
        }
        if (active.size < 2) return

        val inbox = Notification.InboxStyle()
            .setBigContentTitle("${active.size} automation reminders")
            .setSummaryText("FrekiHub")
        for (item in active.take(5)) {
            val line = item.notification.extras.getCharSequence(Notification.EXTRA_TITLE)
            if (!line.isNullOrBlank()) inbox.addLine(line)
        }
        if (active.size > 5) {
            inbox.addLine("+${active.size - 5} more reminders")
        }

        val summary = Notification.Builder(c, CHANNEL)
            .setSmallIcon(R.drawable.ic_rule_reminder)
            .setColor(accent)
            .setLargeIcon(NotificationIdentity.reminderBadge(accent))
            .setContentTitle("${active.size} reminders")
            .setContentText("Scheduled automations from FrekiHub")
            .setStyle(inbox)
            .setGroup(GROUP_KEY)
            .setGroupSummary(true)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(open)
            .build()
        manager.notify(SUMMARY_ID, summary)
    }
}

class RuleNotificationReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            RuleNotifications.ACTION_SNOOZE -> RuleNotifications.scheduleSnooze(context, intent)
            RuleNotifications.ACTION_DELIVER_SNOOZE -> {
                val tag = intent.getStringExtra("tag") ?: return
                val title = intent.getStringExtra("title") ?: return
                val body = intent.getStringExtra("body") ?: return
                val scheduleName = intent.getStringExtra("scheduleName")
                RuleNotifications.post(context, title, body, "$tag:snooze", scheduleName)
            }
            else -> RuleNotifications.deliver(context, intent)
        }
    }
}
