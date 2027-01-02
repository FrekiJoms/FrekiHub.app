package com.frekihub.freki_hub

import android.app.*
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.IBinder
import android.util.Log
import io.github.d4viddf.hyperisland_kit.HyperAction
import io.github.d4viddf.hyperisland_kit.HyperIslandNotification
import io.github.d4viddf.hyperisland_kit.HyperPicture
import io.github.d4viddf.hyperisland_kit.models.TimerInfo
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

private const val SESSION_CHANNEL = "frekihub_timer"
private const val SESSION_NOTIFICATION_ID = 73
private const val ACTION_SESSION_NOTE = "com.frekihub.freki_hub.ACTION_SESSION_NOTE"
private const val EXTRA_NOTE_INPUT = "session_note"

class SessionService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val prefs = getSharedPreferences("session", MODE_PRIVATE)
        val id = intent?.getStringExtra("id") ?: prefs.getString("id", null) ?: return START_NOT_STICKY
        val started = intent?.getLongExtra("started", 0) ?: prefs.getLong("started", 0)
        if (started <= 0 || prefs.getString("pendingId", null) == id) {
            stopSelf()
            return START_NOT_STICKY
        }
        val kind = intent?.getStringExtra("kind") ?: prefs.getString("kind", "OJT") ?: "OJT"
        val note = intent?.getStringExtra("note") ?: prefs.getString("note", "") ?: ""
        prefs.edit().putString("id", id).putLong("started", started).putString("kind", kind).putString("note", note).commit()

        ensureChannel(this)
        val notification = buildNotification(this, id, started, kind, note)
        try {
            startForeground(SESSION_NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            Automation.prefs(this).edit().remove("timerDeliveryError").apply()
        } catch (error: Exception) {
            failedStart(this, id, error)
            stopSelf()
            return START_NOT_STICKY
        }
        return START_STICKY
    }

    companion object {
        private fun ensureChannel(context: Context) {
            val manager = context.getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(
                NotificationChannel(SESSION_CHANNEL, "Running session", NotificationManager.IMPORTANCE_LOW).apply {
                    description = "A quiet live timer for your active session"
                    setSound(null, null)
                    enableVibration(false)
                }
            )
        }

        private fun dailyTargetMinutes(context: Context): Int {
            return try {
                val snapshot = JSONObject(Automation.prefs(context).getString("snapshot", "{}") ?: "{}")
                val rawPolicy = snapshot.optString("settings.workHoursPolicy", "")
                if (rawPolicy.isBlank()) return 480
                val policy = JSONObject(rawPolicy)
                val standard = policy.optInt("standard", 480)
                if (standard in 30..1440) standard else 480
            } catch (_: Exception) {
                480
            }
        }

        private fun formatDurationCompact(minutes: Long): String {
            val safe = maxOf(0L, minutes)
            val h = safe / 60L
            val m = safe % 60L
            return if (h > 0 && m > 0) "${h}h ${m}m"
            else if (h > 0) "${h}h"
            else "${m}m"
        }

        fun buildNotification(
            context: Context,
            id: String,
            started: Long,
            kind: String,
            note: String
        ): Notification {
            val open = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val stop = PendingIntent.getActivity(
                context,
                1,
                Intent(context, SessionConfirmationActivity::class.java)
                    .setData(Uri.parse("frekihub://end-session/$id"))
                    .putExtra("sessionId", id)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val noteIntent = Intent(context, SessionActionReceiver::class.java)
                .setAction(ACTION_SESSION_NOTE)
                .setData(Uri.parse("frekihub://session-note/$id"))
                .putExtra("sessionId", id)
            val notePending = PendingIntent.getBroadcast(
                context,
                2,
                noteIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
            )

            val palette = NotificationIdentity.palette(context)
            val targetMin = dailyTargetMinutes(context)
            val elapsedMin = maxOf(0L, (System.currentTimeMillis() - started) / 60_000L)
            val progress = (elapsedMin.toFloat() / targetMin.toFloat()).coerceIn(0f, 1f)
            val isOvertime = elapsedMin > targetMin
            val activeAccent = if (isOvertime) palette.overtimeAccent else palette.accent
            val targetLabel = formatDurationCompact(targetMin.toLong())
            val elapsedLabel = formatDurationCompact(elapsedMin)

            val timeFormat = SimpleDateFormat("HH:mm", Locale.getDefault())
            val startedLabel = timeFormat.format(Date(started))
            val estEndLabel = timeFormat.format(Date(started + targetMin * 60_000L))
            val cleanKind = kind.trim().ifBlank { "OJT" }
            val cleanNote = note.trim()
            val title = if (cleanNote.isNotBlank()) "$cleanKind \u00B7 $cleanNote" else "$cleanKind session"
            val subText = if (isOvertime) "Overtime \u00B7 Target $targetLabel" else "Live \u00B7 Target $targetLabel"

            val badge = NotificationIdentity.sessionBadge(cleanKind, progress, isOvertime, activeAccent)
            val card = NotificationIdentity.sessionCard(
                context = context,
                kind = cleanKind,
                note = cleanNote,
                startedTime = startedLabel,
                estEndTime = estEndLabel,
                elapsedLabel = elapsedLabel,
                targetLabel = targetLabel,
                progress = progress,
                isOvertime = isOvertime,
                accent = activeAccent
            )

            val remoteInput = RemoteInput.Builder(EXTRA_NOTE_INPUT)
                .setLabel("What are you working on?")
                .build()
            val noteAction = Notification.Action.Builder(
                Icon.createWithResource(context, R.drawable.ic_notif_note),
                if (cleanNote.isBlank()) "Add note" else "Edit note",
                notePending
            ).addRemoteInput(remoteInput).build()

            val clockOutAction = Notification.Action.Builder(
                Icon.createWithResource(context, R.drawable.ic_notif_clock_out),
                "Clock out",
                stop
            ).build()

            val style = Notification.BigPictureStyle()
                .bigPicture(card)
                .bigLargeIcon(null as Icon?)
                .showBigPictureWhenCollapsed(false)
                .setBigContentTitle(title)
                .setSummaryText("Started $startedLabel \u00B7 Tap to open FrekiHub")

            val notification = Notification.Builder(context, SESSION_CHANNEL)
                .setSmallIcon(R.drawable.ic_session)
                .setColor(activeAccent)
                .setLargeIcon(badge)
                .setSubText(subText)
                .setContentTitle(title)
                .setContentText("Started $startedLabel \u00B7 Est. end $estEndLabel")
                .setStyle(style)
                .setWhen(started)
                .setUsesChronometer(true)
                .setChronometerCountDown(false)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setShowWhen(true)
                .setCategory(Notification.CATEGORY_PROGRESS)
                .setContentIntent(open)
                .addAction(noteAction)
                .addAction(clockOutAction)
                .build()

            addHyperIsland(context, notification, started, stop, "$cleanKind session")
            return notification
        }

        private fun addHyperIsland(
            context: Context,
            notification: Notification,
            started: Long,
            stop: PendingIntent,
            title: String
        ) {
            try {
                if (!HyperIslandNotification.isSupported(context)) return
                val clockOut = HyperAction("clock_out", "Clock out", null, stop, 1)
                val island = HyperIslandNotification.Builder(context, "frekihub_session", title)
                    .addPicture(HyperPicture("session", context, R.drawable.ic_session))
                    .addAction(clockOut)
                    .setChatInfo(
                        title = title,
                        pictureKey = "session",
                        timer = TimerInfo(1, started, started, started),
                        actionKeys = listOf("clock_out")
                    )
                    .setSmallIslandIcon("session")
                    .setBigIslandCountUp(started, "session", listOf("clock_out"))
                    .setIslandConfig(dismissible = false)
                // Attach to the same foreground notification so clock-out removes both.
                val extras = island.buildResourceBundle()
                extras.putString("miui.focus.param", island.buildJsonParam())
                notification.extras.putAll(extras)
            } catch (error: Exception) {
                Log.w("FrekiHub", "HyperIsland unavailable; using session notification", error)
            }
        }

        fun stopTimer(context: Context) {
            context.stopService(Intent(context, SessionService::class.java))
            context.getSystemService(NotificationManager::class.java).cancel(SESSION_NOTIFICATION_ID)
            Automation.prefs(context).edit().remove("timerDeliveryError").apply()
        }

        fun startSafely(context: Context, timer: Intent, id: String): Boolean {
            return try {
                context.startForegroundService(timer)
                true
            } catch (error: Exception) {
                failedStart(context, id, error)
                false
            }
        }

        private fun failedStart(context: Context, id: String, error: Exception) {
            Log.w("FrekiHub", "Session saved; foreground timer unavailable", error)
            val store = Automation.prefs(context)
            if (store.getString("timerDeliveryError", null) != id) {
                store.edit().putString("timerDeliveryError", id).commit()
                try {
                    Automation.emit(
                        context,
                        JSONObject().put("time", System.currentTimeMillis())
                            .put("action", "rule_toast")
                            .put("title", "Session saved. Open FrekiHub to restore the outside-app timer.")
                    )
                } catch (queueError: Exception) {
                    Log.w("FrekiHub", "Could not queue timer diagnostic", queueError)
                }
            }
            // An ordinary notification does not require background foreground-service access.
            // Its chronometer remains based on the persisted session start, never a new clock-in.
            try {
                if (context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
                ensureChannel(context)
                val manager = context.getSystemService(NotificationManager::class.java)
                val open = PendingIntent.getActivity(
                    context,
                    0,
                    Intent(context, MainActivity::class.java),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                val prefs = context.getSharedPreferences("session", MODE_PRIVATE)
                val started = prefs.getLong("started", 0)
                val kind = prefs.getString("kind", "OJT")?.trim().orEmpty().ifBlank { "OJT" }
                val palette = NotificationIdentity.palette(context)
                manager.notify(
                    SESSION_NOTIFICATION_ID,
                    Notification.Builder(context, SESSION_CHANNEL)
                        .setSmallIcon(R.drawable.ic_session)
                        .setColor(palette.accent)
                        .setLargeIcon(NotificationIdentity.sessionBadge(kind, 0f, false, palette.accent))
                        .setSubText("Timer needs restore")
                        .setContentTitle("$kind session")
                        .setContentText("Open FrekiHub to restore the outside-app timer")
                        .setWhen(started)
                        .setUsesChronometer(true)
                        .setOngoing(true)
                        .setOnlyAlertOnce(true)
                        .setCategory(Notification.CATEGORY_PROGRESS)
                        .setContentIntent(open)
                        .build()
                )
            } catch (fallback: Exception) {
                Log.w("FrekiHub", "Session fallback notification unavailable", fallback)
            }
        }

        /** Persist the confirmed end before stopping the timer; never end a newer session. */
        @Synchronized
        fun confirmEnd(context: Context, expectedId: String, note: String): Boolean {
            val prefs = context.getSharedPreferences("session", MODE_PRIVATE)
            if (prefs.getString("id", null) != expectedId || prefs.contains("pendingId")) return false
            val ended = System.currentTimeMillis()
            val config = Automation.config(context)
            val position = if (config.optBoolean("logging") && config.optBoolean("locationEnabled"))
                MapLocation.cached(context, ended)?.let { Automation.locationJson(context, it).toString() } else null
            if (!prefs.edit().putString("pendingId", expectedId)
                    .putLong("pendingEnd", ended).putString("pendingPosition", position)
                    .putString("pendingNote", note.trim()).remove("id").commit()
            ) return false
            Automation.prefs(context).edit().remove("activeRule").commit()
            stopTimer(context)
            return true
        }
    }
}

class SessionActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_SESSION_NOTE) return
        val reply = RemoteInput.getResultsFromIntent(intent)
            ?.getCharSequence(EXTRA_NOTE_INPUT)
            ?.toString()
            ?.trim() ?: return
        val sessionId = intent.getStringExtra("sessionId") ?: return
        val prefs = context.getSharedPreferences("session", Context.MODE_PRIVATE)
        if (prefs.getString("id", null) != sessionId || prefs.contains("pendingId")) return
        val started = prefs.getLong("started", 0L)
        if (started <= 0L) return
        val kind = prefs.getString("kind", "OJT") ?: "OJT"

        prefs.edit().putString("note", reply).commit()
        try {
            Automation.emit(
                context,
                JSONObject()
                    .put("action", "session_note")
                    .put("time", System.currentTimeMillis())
                    .put("sessionId", sessionId)
                    .put("note", reply)
            )
        } catch (error: Exception) {
            Log.w("FrekiHub", "Could not queue session note update", error)
        }

        try {
            val manager = context.getSystemService(NotificationManager::class.java)
            manager.notify(
                SESSION_NOTIFICATION_ID,
                SessionService.buildNotification(context, sessionId, started, kind, reply)
            )
        } catch (error: Exception) {
            Log.w("FrekiHub", "Could not refresh session notification", error)
        }
    }
}
