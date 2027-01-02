package com.frekihub.freki_hub

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.text.Layout
import android.text.SpannableString
import android.text.Spanned
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils
import android.text.style.StyleSpan
import org.json.JSONObject
import kotlin.math.max
import kotlin.math.min

/**
 * Shared visual identity, theme-synced accent resolution, squircle emblems,
 * and artwork-backed BigPictureStyle card compositors for Android notifications.
 */
object NotificationIdentity {
    private const val CARD_W = 960
    private const val CARD_H = 440
    private const val BADGE_SIZE = 128

    data class Palette(
        val uiStyle: String,
        val accent: Int,
        val incomeAccent: Int = Color.parseColor("#10B981"),
        val expenseAccent: Int = Color.parseColor("#FB7185"),
        val overtimeAccent: Int = Color.parseColor("#F59E0B"),
        val reminderAccent: Int = Color.parseColor("#F59E0B"),
        val surfaceDark: Int = Color.parseColor("#11151B"),
        val surfaceDeep: Int = Color.parseColor("#0B0D12"),
        val textPrimary: Int = Color.parseColor("#F8FAFC"),
        val textSecondary: Int = Color.parseColor("#CBD5E1"),
        val textMuted: Int = Color.parseColor("#94A3B8")
    )

    fun palette(context: Context): Palette {
        val uiStyle = try {
            val raw = Automation.prefs(context).getString("snapshot", "{}") ?: "{}"
            JSONObject(raw).optString("settings.uiStyle", "obsidian").trim().lowercase()
        } catch (_: Exception) {
            "obsidian"
        }
        val accent = when (uiStyle) {
            "cupertino" -> Color.parseColor("#0A84FF")
            "atelier" -> Color.parseColor("#E67E51")
            "liquid_glass", "liquidglass" -> Color.parseColor("#38BDF8")
            else -> Color.parseColor("#10B981")
        }
        return Palette(uiStyle = uiStyle, accent = accent)
    }

    fun signedAmount(amount: String, isIncome: Boolean): String {
        val trimmed = amount.trim()
        val stripped = when {
            trimmed.startsWith("+") || trimmed.startsWith("-") || trimmed.startsWith("\u2212") ->
                trimmed.substring(1).trim()
            else -> trimmed
        }
        return if (isIncome) "+$stripped" else "\u2212$stripped"
    }

    fun boldPrefix(prefix: String, rest: String): SpannableString {
        return SpannableString(prefix + rest).apply {
            setSpan(StyleSpan(Typeface.BOLD), 0, prefix.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }
    }

    fun withAlpha(color: Int, alpha: Int): Int {
        return Color.argb(alpha.coerceIn(0, 255), Color.red(color), Color.green(color), Color.blue(color))
    }

    private fun monogram(merchant: String, source: String): String {
        val candidate = merchant.trim().ifBlank { source.trim() }.ifBlank { "F" }
        val firstAlnum = candidate.firstOrNull { it.isLetterOrDigit() } ?: candidate.first()
        return firstAlnum.uppercaseChar().toString()
    }

    private fun drawSquircleBase(canvas: Canvas, size: Float, accent: Int) {
        val rect = RectF(2f, 2f, size - 2f, size - 2f)
        val radius = size * 0.26f

        // Deep obsidian glass fill.
        val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, size, size,
                intArrayOf(Color.parseColor("#1A202B"), Color.parseColor("#0C0F14")),
                null,
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRoundRect(rect, radius, radius, fillPaint)

        // Subtle semantic radial glow in lower-right corner.
        val glowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                size * 0.78f, size * 0.78f, size * 0.72f,
                intArrayOf(withAlpha(accent, 92), withAlpha(accent, 0)),
                null,
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRoundRect(rect, radius, radius, glowPaint)

        // Crisp hairline border with soft accent tint.
        val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 2.2f
            color = withAlpha(accent, 115)
        }
        canvas.drawRoundRect(rect, radius, radius, borderPaint)
    }

    /** Dark-glass squircle with bold merchant monogram + semantic direction chevron. */
    fun transactionBadge(isIncome: Boolean, merchant: String, source: String, accent: Int): Bitmap {
        val bitmap = Bitmap.createBitmap(BADGE_SIZE, BADGE_SIZE, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val s = BADGE_SIZE.toFloat()
        drawSquircleBase(canvas, s, accent)

        val letter = monogram(merchant, source)
        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#F8FAFC")
            textSize = 54f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            textAlign = Paint.Align.CENTER
        }
        val textY = s * 0.56f - (textPaint.descent() + textPaint.ascent()) / 2f
        canvas.drawText(letter, s * 0.45f, textY, textPaint)

        // Small semantic polarity pill (↗ expense / ↙ income) in upper-right corner.
        val cx = s * 0.76f
        val cy = s * 0.28f
        val r = 17f
        val chipFill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = withAlpha(accent, 52)
        }
        canvas.drawCircle(cx, cy, r, chipFill)
        val chipStroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 2f
            color = withAlpha(accent, 190)
        }
        canvas.drawCircle(cx, cy, r, chipStroke)

        val arrowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = accent
            style = Paint.Style.STROKE
            strokeWidth = 3.2f
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        val path = Path()
        if (isIncome) {
            // Down-left arrow (↙)
            path.moveTo(cx + 5.5f, cy - 5.5f)
            path.lineTo(cx - 5.5f, cy + 5.5f)
            path.moveTo(cx - 5.5f, cy - 1.5f)
            path.lineTo(cx - 5.5f, cy + 5.5f)
            path.lineTo(cx + 1.5f, cy + 5.5f)
        } else {
            // Up-right arrow (↗)
            path.moveTo(cx - 5.5f, cy + 5.5f)
            path.lineTo(cx + 5.5f, cy - 5.5f)
            path.moveTo(cx - 1.5f, cy - 5.5f)
            path.lineTo(cx + 5.5f, cy - 5.5f)
            path.lineTo(cx + 5.5f, cy + 1.5f)
        }
        canvas.drawPath(path, arrowPaint)
        return bitmap
    }

    /** Privacy-safe lock-screen squircle badge revealing zero transaction data. */
    fun transactionPrivacyBadge(accent: Int): Bitmap {
        val bitmap = Bitmap.createBitmap(BADGE_SIZE, BADGE_SIZE, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val s = BADGE_SIZE.toFloat()
        drawSquircleBase(canvas, s, accent)

        val ringPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 4.5f
            color = withAlpha(accent, 210)
        }
        canvas.drawCircle(s / 2f, s / 2f, 28f, ringPaint)

        val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#F8FAFC")
        }
        canvas.drawCircle(s / 2f, s / 2f, 8f, dotPaint)
        return bitmap
    }

    /** Dark-glass squircle with circular shift-progress ring and short session kind label. */
    fun sessionBadge(kind: String, progress: Float, isOvertime: Boolean, accent: Int): Bitmap {
        val bitmap = Bitmap.createBitmap(BADGE_SIZE, BADGE_SIZE, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val s = BADGE_SIZE.toFloat()
        drawSquircleBase(canvas, s, accent)

        val arcInset = 20f
        val arcRect = RectF(arcInset, arcInset, s - arcInset, s - arcInset)
        val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 7.5f
            strokeCap = Paint.Cap.ROUND
            color = withAlpha(Color.WHITE, 40)
        }
        canvas.drawArc(arcRect, 0f, 360f, false, trackPaint)

        val sweep = if (isOvertime) 360f else (progress.coerceIn(0.05f, 1f) * 360f)
        val progPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 7.5f
            strokeCap = Paint.Cap.ROUND
            color = accent
        }
        canvas.drawArc(arcRect, -90f, sweep, false, progPaint)

        val code = (if (isOvertime) "OT" else kind.trim().ifBlank { "OJT" }).uppercase().take(3)
        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#F8FAFC")
            textSize = if (code.length <= 2) 30f else 24f
            typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
            textAlign = Paint.Align.CENTER
            letterSpacing = 0.04f
        }
        val textY = s / 2f - (textPaint.descent() + textPaint.ascent()) / 2f
        canvas.drawText(code, s / 2f, textY, textPaint)
        return bitmap
    }

    /** Dark-glass squircle with glowing geometric automation spark emblem. */
    fun reminderBadge(accent: Int): Bitmap {
        val bitmap = Bitmap.createBitmap(BADGE_SIZE, BADGE_SIZE, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val s = BADGE_SIZE.toFloat()
        drawSquircleBase(canvas, s, accent)

        val cx = s / 2f
        val cy = s / 2f
        val outer = 34f
        val inner = 11f
        val path = Path().apply {
            moveTo(cx, cy - outer)
            quadTo(cx + inner * 0.4f, cy - inner * 0.4f, cx + outer, cy)
            quadTo(cx + inner * 0.4f, cy + inner * 0.4f, cx, cy + outer)
            quadTo(cx - inner * 0.4f, cy + inner * 0.4f, cx - outer, cy)
            quadTo(cx - inner * 0.4f, cy - inner * 0.4f, cx, cy - outer)
            close()
        }
        val sparkPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                cx - outer, cy - outer, cx + outer, cy + outer,
                intArrayOf(Color.parseColor("#FDE68A"), accent),
                null,
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawPath(path, sparkPaint)

        val corePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#FFFBEB")
        }
        canvas.drawCircle(cx, cy, 5.5f, corePaint)
        return bitmap
    }

    /** Load and center-crop a generated backdrop drawable with a crisp dark legibility scrim. */
    private fun loadArtBackdrop(
        context: Context,
        resId: Int,
        fallbackStart: Int,
        fallbackEnd: Int,
        accent: Int
    ): Bitmap {
        val target = Bitmap.createBitmap(CARD_W, CARD_H, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(target)

        // Fallback gradient first in case drawable decoding ever fails.
        canvas.drawRect(
            0f, 0f, CARD_W.toFloat(), CARD_H.toFloat(),
            Paint().apply {
                shader = LinearGradient(
                    0f, 0f, CARD_W.toFloat(), CARD_H.toFloat(),
                    intArrayOf(fallbackStart, fallbackEnd),
                    null,
                    Shader.TileMode.CLAMP
                )
            }
        )

        var decoded: Bitmap? = null
        try {
            val opts = BitmapFactory.Options().apply {
                inScaled = false
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
            decoded = BitmapFactory.decodeResource(context.resources, resId, opts)
            if (decoded != null && decoded.width > 0 && decoded.height > 0) {
                val srcRatio = decoded.width.toFloat() / decoded.height.toFloat()
                val dstRatio = CARD_W.toFloat() / CARD_H.toFloat()
                val srcRect = if (srcRatio > dstRatio) {
                    val cropW = (decoded.height * dstRatio).toInt().coerceAtMost(decoded.width)
                    val x = (decoded.width - cropW) / 2
                    Rect(x, 0, x + cropW, decoded.height)
                } else {
                    val cropH = (decoded.width / dstRatio).toInt().coerceAtMost(decoded.height)
                    val y = (decoded.height - cropH) / 2
                    Rect(0, y, decoded.width, y + cropH)
                }
                val dstRect = Rect(0, 0, CARD_W, CARD_H)
                val imgPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
                canvas.drawBitmap(decoded, srcRect, dstRect, imgPaint)
            }
        } catch (_: Exception) {
            // Keep gradient fallback cleanly.
        } finally {
            decoded?.recycle()
        }

        // Left-weighted dark scrim so white typography always keeps >= 10:1 contrast
        // while preserving the luminous generated glass refraction on the right 35%.
        val scrimPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, CARD_W.toFloat(), 0f,
                intArrayOf(
                    Color.argb(228, 9, 12, 16),
                    Color.argb(196, 9, 12, 16),
                    Color.argb(115, 9, 12, 16),
                    Color.argb(36, 9, 12, 16)
                ),
                floatArrayOf(0f, 0.45f, 0.72f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRect(0f, 0f, CARD_W.toFloat(), CARD_H.toFloat(), scrimPaint)

        // Subtle vertical vignette for grounded bottom strip legibility.
        val vScrim = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, 0f, CARD_H.toFloat(),
                intArrayOf(
                    Color.argb(60, 0, 0, 0),
                    Color.argb(0, 0, 0, 0),
                    Color.argb(145, 5, 7, 10)
                ),
                floatArrayOf(0f, 0.45f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRect(0f, 0f, CARD_W.toFloat(), CARD_H.toFloat(), vScrim)

        // Subtle top specular hairline matching FrekiHub card glass language.
        val hairline = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, CARD_W.toFloat(), 0f,
                intArrayOf(withAlpha(accent, 120), withAlpha(Color.WHITE, 46), withAlpha(accent, 10)),
                floatArrayOf(0f, 0.55f, 1f),
                Shader.TileMode.CLAMP
            )
            strokeWidth = 2.5f
        }
        canvas.drawLine(0f, 1.5f, CARD_W.toFloat(), 1.5f, hairline)
        return target
    }

    private fun drawPill(
        canvas: Canvas,
        label: String,
        xRight: Float,
        yTop: Float,
        accent: Int,
        fillAlpha: Int = 46,
        strokeAlpha: Int = 135,
        textColor: Int = accent,
        textSizePx: Float = 20f
    ): Float {
        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textColor
            textSize = textSizePx
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            letterSpacing = 0.08f
        }
        val padH = 20f
        val pillH = textSizePx + 18f
        val pillW = textPaint.measureText(label) + padH * 2f
        val rect = RectF(xRight - pillW, yTop, xRight, yTop + pillH)
        canvas.drawRoundRect(
            rect, pillH / 2f, pillH / 2f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = withAlpha(accent, fillAlpha) }
        )
        canvas.drawRoundRect(
            rect, pillH / 2f, pillH / 2f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 1.6f
                color = withAlpha(accent, strokeAlpha)
            }
        )
        val baseline = rect.centerY() - (textPaint.descent() + textPaint.ascent()) / 2f
        canvas.drawText(label, rect.left + padH, baseline, textPaint)
        return pillW
    }

    private fun drawLeftPill(
        canvas: Canvas,
        label: String,
        xLeft: Float,
        yTop: Float,
        fillColor: Int,
        strokeColor: Int,
        textColor: Int,
        textSizePx: Float = 20f
    ): Float {
        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textColor
            textSize = textSizePx
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val padH = 18f
        val pillH = textSizePx + 16f
        val pillW = textPaint.measureText(label) + padH * 2f
        val rect = RectF(xLeft, yTop, xLeft + pillW, yTop + pillH)
        canvas.drawRoundRect(
            rect, pillH / 2f, pillH / 2f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = fillColor }
        )
        canvas.drawRoundRect(
            rect, pillH / 2f, pillH / 2f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 1.5f
                color = strokeColor
            }
        )
        val baseline = rect.centerY() - (textPaint.descent() + textPaint.ascent()) / 2f
        canvas.drawText(label, rect.left + padH, baseline, textPaint)
        return pillW
    }

    /** Artwork-backed BigPictureStyle receipt card for saved Finance entries. */
    fun transactionCard(
        context: Context,
        isIncome: Boolean,
        signedAmount: String,
        merchant: String,
        category: String,
        source: String,
        date: String,
        location: String,
        reference: String,
        accent: Int,
        brandLabel: String = "FREKIHUB"
    ): Bitmap {
        val resId = if (isIncome) R.drawable.notif_art_income else R.drawable.notif_art_expense
        val fallbackEnd = if (isIncome) Color.parseColor("#0D261F") else Color.parseColor("#2A1219")
        val bitmap = loadArtBackdrop(context, resId, Color.parseColor("#0B0D12"), fallbackEnd, accent)
        val canvas = Canvas(bitmap)

        val padX = 52f
        val maxW = CARD_W - padX * 2f

        // Top eyebrow label + semantic badge pill.
        val eyebrowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#94A3B8")
            textSize = 21f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            letterSpacing = 0.14f
        }
        canvas.drawText("$brandLabel \u00B7 FINANCE", padX, 74f, eyebrowPaint)
        drawPill(
            canvas,
            label = if (isIncome) "INCOME" else "EXPENSE",
            xRight = CARD_W - padX,
            yTop = 48f,
            accent = accent,
            fillAlpha = 48,
            strokeAlpha = 140,
            textColor = accent,
            textSizePx = 19f
        )

        // Hero tabular amount with automatic scale-down so long numbers never clip.
        val heroMaxW = maxW * 0.84f
        var heroSize = 88f
        val amountPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#F8FAFC")
            textSize = heroSize
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            fontFeatureSettings = "tnum"
        }
        while (heroSize > 48f && amountPaint.measureText(signedAmount) > heroMaxW) {
            heroSize -= 4f
            amountPaint.textSize = heroSize
        }
        canvas.drawText(signedAmount, padX, 206f, amountPaint)

        // Counterparty row + optional category chip.
        val hasCategory = category.isNotBlank() && !category.equals("Other", ignoreCase = true)
        val merchantMaxW = if (hasCategory) maxW * 0.62f else maxW * 0.88f
        val merchantPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#E2E8F0")
            textSize = 34f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val merchantLabel = TextUtils.ellipsize(
            merchant.ifBlank { if (isIncome) "Income" else "Expense" },
            merchantPaint,
            merchantMaxW,
            TextUtils.TruncateAt.END
        ).toString()
        canvas.drawText(merchantLabel, padX, 268f, merchantPaint)

        if (hasCategory) {
            val mWidth = merchantPaint.measureText(merchantLabel)
            val chipX = padX + mWidth + 18f
            val catPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { textSize = 19f }
            val estChipW = catPaint.measureText(category.take(18)) + 36f
            if (chipX + estChipW <= CARD_W - padX) {
                drawLeftPill(
                    canvas,
                    label = category.take(18),
                    xLeft = chipX,
                    yTop = 238f,
                    fillColor = Color.argb(44, 255, 255, 255),
                    strokeColor = Color.argb(66, 255, 255, 255),
                    textColor = Color.parseColor("#E2E8F0"),
                    textSizePx = 19f
                )
            }
        }

        // Hairline divider above receipt metadata strip.
        val divPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(36, 255, 255, 255)
            strokeWidth = 1.5f
        }
        canvas.drawLine(padX, 314f, CARD_W - padX, 314f, divPaint)

        // Bottom metadata lines.
        val metaPrimary = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#CBD5E1")
            textSize = 23f
        }
        val sourceLine = TextUtils.ellipsize(
            listOf(source, date).filter { it.isNotBlank() }.joinToString("  \u00B7  "),
            metaPrimary,
            maxW,
            TextUtils.TruncateAt.END
        ).toString()
        canvas.drawText(sourceLine, padX, 356f, metaPrimary)

        val secondaryParts = buildList {
            if (location.isNotBlank() && !location.equals("Location unavailable", ignoreCase = true)) {
                add(location)
            }
            if (reference.isNotBlank()) add("Ref $reference")
        }
        if (secondaryParts.isNotEmpty()) {
            val metaSub = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#94A3B8")
                textSize = 20f
                fontFeatureSettings = "tnum"
            }
            val subLine = TextUtils.ellipsize(
                secondaryParts.joinToString("  \u00B7  "),
                metaSub,
                maxW,
                TextUtils.TruncateAt.END
            ).toString()
            canvas.drawText(subLine, padX, 394f, metaSub)
        }
        return bitmap
    }

    /** Artwork-backed BigPictureStyle card for live running sessions. */
    fun sessionCard(
        context: Context,
        kind: String,
        note: String,
        startedTime: String,
        estEndTime: String?,
        elapsedLabel: String,
        targetLabel: String,
        progress: Float,
        isOvertime: Boolean,
        accent: Int
    ): Bitmap {
        val bitmap = loadArtBackdrop(
            context,
            R.drawable.notif_art_session,
            Color.parseColor("#0D1117"),
            Color.parseColor("#14212C"),
            accent
        )
        val canvas = Canvas(bitmap)
        val padX = 52f
        val maxW = CARD_W - padX * 2f

        val eyebrowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#94A3B8")
            textSize = 21f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            letterSpacing = 0.14f
        }
        canvas.drawText("FREKIHUB \u00B7 LIVE SESSION", padX, 74f, eyebrowPaint)

        val badgeLabel = if (isOvertime) "OVERTIME" else kind.trim().ifBlank { "OJT" }.uppercase().take(12)
        drawPill(
            canvas,
            label = badgeLabel,
            xRight = CARD_W - padX,
            yTop = 48f,
            accent = accent,
            fillAlpha = 50,
            strokeAlpha = 150,
            textColor = accent,
            textSizePx = 19f
        )

        // Session heading (note or active shift label).
        val heading = note.trim().ifBlank { "$kind active shift" }
        val headingPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#F8FAFC")
            textSize = 46f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val headingLayout = StaticLayout.Builder
            .obtain(heading, 0, heading.length, headingPaint, (maxW * 0.78f).toInt())
            .setAlignment(Layout.Alignment.ALIGN_NORMAL)
            .setMaxLines(2)
            .setEllipsize(TextUtils.TruncateAt.END)
            .setLineSpacing(4f, 1.0f)
            .build()
        canvas.save()
        canvas.translate(padX, 118f)
        headingLayout.draw(canvas)
        canvas.restore()

        val subtitle = if (!estEndTime.isNullOrBlank()) {
            "Clocked in $startedTime  \u00B7  Est. end $estEndTime"
        } else {
            "Clocked in $startedTime"
        }
        val subPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#CBD5E1")
            textSize = 24f
            fontFeatureSettings = "tnum"
        }
        val subY = min(286f, 134f + headingLayout.height + 24f)
        canvas.drawText(subtitle, padX, subY, subPaint)

        // Horizontal shift progress bar & right-aligned target summary.
        val barTop = 342f
        val barH = 16f
        val statusText = if (isOvertime) "$elapsedLabel \u00B7 OT" else "$elapsedLabel / $targetLabel"
        val statusPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (isOvertime) accent else Color.parseColor("#E2E8F0")
            textSize = 23f
            typeface = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
            textAlign = Paint.Align.RIGHT
        }
        val statusW = max(180f, statusPaint.measureText(statusText) + 28f)
        val barW = maxW - statusW
        val trackRect = RectF(padX, barTop, padX + barW, barTop + barH)
        canvas.drawRoundRect(
            trackRect, barH / 2f, barH / 2f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(46, 255, 255, 255) }
        )

        val clamped = if (isOvertime) 1f else progress.coerceIn(0.03f, 1f)
        val fillRect = RectF(padX, barTop, padX + barW * clamped, barTop + barH)
        val lighterAccent = Color.argb(
            255,
            min(255, Color.red(accent) + 42),
            min(255, Color.green(accent) + 42),
            min(255, Color.blue(accent) + 42)
        )
        canvas.drawRoundRect(
            fillRect, barH / 2f, barH / 2f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(
                    fillRect.left, 0f, fillRect.right, 0f,
                    intArrayOf(accent, lighterAccent),
                    null,
                    Shader.TileMode.CLAMP
                )
            }
        )

        val statusBaseline = trackRect.centerY() - (statusPaint.descent() + statusPaint.ascent()) / 2f
        canvas.drawText(statusText, CARD_W - padX, statusBaseline, statusPaint)

        // Subtle footer metadata caption.
        val footPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#94A3B8")
            textSize = 19f
        }
        val footText = if (isOvertime) {
            "Past ${targetLabel} standard target \u00B7 Logging overtime"
        } else {
            val pct = (progress.coerceIn(0f, 1f) * 100f).toInt()
            "$pct% of daily $targetLabel target"
        }
        canvas.drawText(footText, padX, 396f, footPaint)
        return bitmap
    }

    /** Artwork-backed BigPictureStyle card for automation rule reminders. */
    fun reminderCard(
        context: Context,
        title: String,
        body: String,
        scheduleName: String?,
        timeLabel: String,
        accent: Int
    ): Bitmap {
        val bitmap = loadArtBackdrop(
            context,
            R.drawable.notif_art_reminder,
            Color.parseColor("#111013"),
            Color.parseColor("#241B14"),
            accent
        )
        val canvas = Canvas(bitmap)
        val padX = 52f
        val maxW = CARD_W - padX * 2f

        val eyebrowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#94A3B8")
            textSize = 21f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            letterSpacing = 0.14f
        }
        canvas.drawText("FREKIHUB \u00B7 AUTOMATION", padX, 74f, eyebrowPaint)

        val pillText = scheduleName?.trim()?.takeIf { it.isNotEmpty() }?.uppercase()?.take(18) ?: "REMINDER"
        drawPill(
            canvas,
            label = pillText,
            xRight = CARD_W - padX,
            yTop = 48f,
            accent = accent,
            fillAlpha = 48,
            strokeAlpha = 145,
            textColor = accent,
            textSizePx = 19f
        )

        val titlePaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#F8FAFC")
            textSize = 44f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val titleLayout = StaticLayout.Builder
            .obtain(title.ifBlank { "Reminder" }, 0, title.ifBlank { "Reminder" }.length, titlePaint, (maxW * 0.8f).toInt())
            .setAlignment(Layout.Alignment.ALIGN_NORMAL)
            .setMaxLines(2)
            .setEllipsize(TextUtils.TruncateAt.END)
            .setLineSpacing(4f, 1.0f)
            .build()
        canvas.save()
        canvas.translate(padX, 118f)
        titleLayout.draw(canvas)
        canvas.restore()

        val bodyTop = min(240f, 118f + titleLayout.height + 16f)
        val bodyPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#CBD5E1")
            textSize = 27f
        }
        val bodyLayout = StaticLayout.Builder
            .obtain(body, 0, body.length, bodyPaint, (maxW * 0.8f).toInt())
            .setAlignment(Layout.Alignment.ALIGN_NORMAL)
            .setMaxLines(3)
            .setEllipsize(TextUtils.TruncateAt.END)
            .setLineSpacing(5f, 1.0f)
            .build()
        canvas.save()
        canvas.translate(padX, bodyTop)
        bodyLayout.draw(canvas)
        canvas.restore()

        val divPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(34, 255, 255, 255)
            strokeWidth = 1.5f
        }
        canvas.drawLine(padX, 344f, CARD_W - padX, 344f, divPaint)

        val footPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#94A3B8")
            textSize = 20f
            fontFeatureSettings = "tnum"
        }
        canvas.drawText("Triggered $timeLabel", padX, 386f, footPaint)
        return bitmap
    }
}
