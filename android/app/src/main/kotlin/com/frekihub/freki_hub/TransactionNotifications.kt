package com.frekihub.freki_hub

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.drawable.Icon

object TransactionNotifications {
    private const val CHANNEL = "frekihub_transactions"
    private const val GROUP_KEY = "frekihub_transactions_group"
    private const val SUMMARY_ID = 9200
    private const val NOTIFICATION_ID = 92

    fun allowed(context: Context): Boolean {
        if (context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
        val manager = context.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return false
        return manager.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE
    }

    fun post(context: Context, receipt: Map<*, *>): Boolean {
        if (!allowed(context)) return false
        val id = receipt["id"] as? String ?: return false
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL, "Saved transactions", NotificationManager.IMPORTANCE_DEFAULT).apply {
                description = "Confirmation after detected Finance entries are saved"
            }
        )
        val open = PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            Intent(context, MainActivity::class.java)
                .putExtra("openPage", "budget")
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val palette = NotificationIdentity.palette(context)
        val isIncome = receipt["kind"] == "income"
        val kindLabel = if (isIncome) "Income" else "Expense"
        val accent = if (isIncome) palette.incomeAccent else palette.expenseAccent
        val rawAmount = receipt["amount"] as? String ?: ""
        val signed = NotificationIdentity.signedAmount(rawAmount, isIncome)
        val merchant = (receipt["merchant"] as? String)?.trim().orEmpty().ifBlank { kindLabel }
        val category = (receipt["category"] as? String)?.trim().orEmpty()
        val source = (receipt["source"] as? String)?.trim().orEmpty().ifBlank { "Finance" }
        val date = (receipt["date"] as? String)?.trim().orEmpty()
        val location = (receipt["location"] as? String)?.trim().orEmpty()
        val reference = (receipt["reference"] as? String)?.trim().orEmpty()
        val whenTime = (receipt["time"] as? Number)?.toLong() ?: System.currentTimeMillis()

        val hasCategory = category.isNotBlank() && !category.equals("Other", ignoreCase = true)
        val subText = if (hasCategory) "$source \u00B7 $category" else "Finance \u00B7 $kindLabel"
        val contentTitle = NotificationIdentity.boldPrefix(signed, " \u00B7 $merchant")
        val contentText = if (date.isNotBlank()) "Saved via $source \u00B7 $date" else "Saved via $source"
        val summaryLine = buildList {
            add(source)
            if (location.isNotBlank() && !location.equals("Location unavailable", ignoreCase = true)) {
                add(location)
            }
            if (reference.isNotBlank()) add("Ref $reference")
        }.joinToString(" \u00B7 ")

        val badge = NotificationIdentity.transactionBadge(isIncome, merchant, source, accent)
        val privacyBadge = NotificationIdentity.transactionPrivacyBadge(palette.accent)
        val card = NotificationIdentity.transactionCard(
            context = context,
            isIncome = isIncome,
            signedAmount = signed,
            merchant = merchant,
            category = category,
            source = source,
            date = date,
            location = location,
            reference = reference,
            accent = accent,
            brandLabel = "FREKIHUB"
        )

        val publicVersion = Notification.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_transaction)
            .setColor(palette.accent)
            .setLargeIcon(privacyBadge)
            .setContentTitle("Transaction saved")
            .setContentText("New entry added to FrekiHub Finance")
            .build()

        val style = Notification.BigPictureStyle()
            .bigPicture(card)
            .bigLargeIcon(null as Icon?)
            .showBigPictureWhenCollapsed(false)
            .setBigContentTitle(contentTitle)
            .setSummaryText(summaryLine)

        val openAction = Notification.Action.Builder(
            Icon.createWithResource(context, R.drawable.ic_notif_open),
            "View Finance",
            open
        ).build()

        val notification = Notification.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_transaction)
            .setColor(accent)
            .setLargeIcon(badge)
            .setSubText(subText)
            .setContentTitle(contentTitle)
            .setContentText(contentText)
            .setStyle(style)
            .setWhen(whenTime)
            .setShowWhen(true)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setGroup(GROUP_KEY)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setPublicVersion(publicVersion)
            .setCategory(Notification.CATEGORY_STATUS)
            .addAction(openAction)
            .setContentIntent(open)
            .build()

        manager.notify(id, NOTIFICATION_ID, notification)
        updateGroupSummary(context, manager, open, palette.accent)
        return true
    }

    private fun updateGroupSummary(
        context: Context,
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
            .setBigContentTitle("${active.size} transactions saved")
            .setSummaryText("FrekiHub Finance")
        for (item in active.take(5)) {
            val line = item.notification.extras.getCharSequence(Notification.EXTRA_TITLE)
            if (!line.isNullOrBlank()) inbox.addLine(line)
        }
        if (active.size > 5) {
            inbox.addLine("+${active.size - 5} more saved")
        }

        val summary = Notification.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_transaction)
            .setColor(accent)
            .setLargeIcon(NotificationIdentity.transactionPrivacyBadge(accent))
            .setContentTitle("${active.size} transactions saved")
            .setContentText("Added to FrekiHub Finance")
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
