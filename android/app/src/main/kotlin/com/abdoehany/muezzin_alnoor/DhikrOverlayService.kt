package com.abdoehany.muezzin_alnoor

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ValueAnimator
import android.app.Service
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
import android.view.animation.OvershootInterpolator
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import androidx.core.content.res.ResourcesCompat
import kotlin.math.abs

/**
 * بطاقة الذكر العائمة الاحترافية الجديدة كلياً (الإصدار 7.0)
 * - 4 ثيمات فاخرة قابلة للتخصيص: زمردي ملكي، أوبسيديان ليلي، عاجي مصحفي، أزرق لازوردي
 * - 3 مواقع على الشاشة: أعلى / منتصف / أسفل
 * - شريط تقدم ذهبي متحرك يتوقف عند لمس البطاقة
 * - أزرار تفاعلية مباشرة: سبّح (+1 مع عدّاد حي)، ذكر آخر، نسخ، وإغلاق (✕)
 * - سحب ناعم للأسفل أو الجانب للإخفاء الفوري
 */
class DhikrOverlayService : Service() {

    private data class CardTheme(
        val gradColors: IntArray,
        val borderColor: Int,
        val titleColor: Int,
        val textColor: Int,
        val mutedColor: Int,
        val pillBg: Int,
        val accentBtnBg: Int,
        val accentBtnText: Int,
        val progressTrack: Int,
        val progressFill: Int
    )

    private var windowManager: WindowManager? = null
    private var overlayView: View? = null
    private var progressAnimator: ValueAnimator? = null
    private val handler = Handler(Looper.getMainLooper())
    private val autoDismissRunnable = Runnable { dismissOverlay(slideDown = true, slideX = 0f) }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureForegroundNotification()
        val text = intent?.getStringExtra(EXTRA_DHIKR_TEXT)
            ?: DhikrAlertNotifier.pickRandomDhikr(this)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            runCatching { stopForeground(STOP_FOREGROUND_REMOVE) }
            stopSelf()
            return START_NOT_STICKY
        }

        val prefs = getSharedPreferences(DhikrAlertNotifier.PREFS_NAME, Context.MODE_PRIVATE)
        val playFeedback = intent?.getBooleanExtra(EXTRA_PLAY_FEEDBACK, false) ?: false
        if (playFeedback) {
            DhikrAlertNotifier.playSoftFeedback(
                this,
                sound = prefs.getBoolean(DhikrAlertNotifier.KEY_SOUND, true),
                vibrate = prefs.getBoolean(DhikrAlertNotifier.KEY_VIBRATE, true),
                toneId = prefs.getString(DhikrAlertNotifier.KEY_TONE_ID, "breeze") ?: "breeze"
            )
        }

        showFloatingCard(text)
        return START_NOT_STICKY
    }

    private fun ensureForegroundNotification() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
        val chId = "muezzin_floating_card_silent"
        if (nm.getNotificationChannel(chId) == null) {
            nm.createNotificationChannel(
                android.app.NotificationChannel(
                    chId,
                    "البطاقة العائمة للأذكار",
                    android.app.NotificationManager.IMPORTANCE_MIN
                ).apply {
                    description = "قناة صامتة لعرض بطاقة الذكر فوق التطبيقات الأخرى"
                    setShowBadge(false)
                    setSound(null, null)
                    enableVibration(false)
                }
            )
        }
        val notif = androidx.core.app.NotificationCompat.Builder(this, chId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("المؤذن • ذكر عائم")
            .setContentText("يظهر الآن فوق التطبيقات")
            .setPriority(androidx.core.app.NotificationCompat.PRIORITY_MIN)
            .setSilent(true)
            .setOngoing(true)
            .build()
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(7741, notif, android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            } else {
                startForeground(7741, notif)
            }
        }
    }

    private fun dp(value: Int): Int =
        TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            resources.displayMetrics
        ).toInt()

    private fun themeFor(style: String): CardTheme = when (style) {
        "kaaba" -> CardTheme(
            gradColors = intArrayOf(
                Color.parseColor("#181510"),
                Color.parseColor("#0D0B08"),
                Color.parseColor("#050403")
            ),
            borderColor = Color.parseColor("#F0C85A"),
            titleColor = Color.parseColor("#FFE082"),
            textColor = Color.parseColor("#FFFDF5"),
            mutedColor = Color.parseColor("#C7B997"),
            pillBg = Color.parseColor("#2AFFFFFF"),
            accentBtnBg = Color.parseColor("#E6BC4C"),
            accentBtnText = Color.parseColor("#161104"),
            progressTrack = Color.parseColor("#30FFFFFF"),
            progressFill = Color.parseColor("#FFE082")
        )
        "nabawi" -> CardTheme(
            gradColors = intArrayOf(
                Color.parseColor("#106B50"),
                Color.parseColor("#0A4A37"),
                Color.parseColor("#05281E")
            ),
            borderColor = Color.parseColor("#90E0C0"),
            titleColor = Color.parseColor("#B9F5DC"),
            textColor = Color.parseColor("#FFFFFF"),
            mutedColor = Color.parseColor("#BCE0D1"),
            pillBg = Color.parseColor("#28FFFFFF"),
            accentBtnBg = Color.parseColor("#E6C567"),
            accentBtnText = Color.parseColor("#06291E"),
            progressTrack = Color.parseColor("#33FFFFFF"),
            progressFill = Color.parseColor("#90E0C0")
        )
        "obsidian" -> CardTheme(
            gradColors = intArrayOf(
                Color.parseColor("#1B1E21"),
                Color.parseColor("#101214"),
                Color.parseColor("#08090A")
            ),
            borderColor = Color.parseColor("#D4AF5A"),
            titleColor = Color.parseColor("#F0D47E"),
            textColor = Color.parseColor("#FAF8F2"),
            mutedColor = Color.parseColor("#B8B2A2"),
            pillBg = Color.parseColor("#26FFFFFF"),
            accentBtnBg = Color.parseColor("#D8B14A"),
            accentBtnText = Color.parseColor("#141106"),
            progressTrack = Color.parseColor("#30FFFFFF"),
            progressFill = Color.parseColor("#ECD07A")
        )
        "ivory" -> CardTheme(
            gradColors = intArrayOf(
                Color.parseColor("#FFFDF7"),
                Color.parseColor("#F7F0DF"),
                Color.parseColor("#EFE4C9")
            ),
            borderColor = Color.parseColor("#0D614A"),
            titleColor = Color.parseColor("#0A4F3C"),
            textColor = Color.parseColor("#132A22"),
            mutedColor = Color.parseColor("#4D665C"),
            pillBg = Color.parseColor("#180D614A"),
            accentBtnBg = Color.parseColor("#0D614A"),
            accentBtnText = Color.parseColor("#FFFDF7"),
            progressTrack = Color.parseColor("#220D614A"),
            progressFill = Color.parseColor("#C29422")
        )
        "midnight" -> CardTheme(
            gradColors = intArrayOf(
                Color.parseColor("#142C56"),
                Color.parseColor("#0D1E3D"),
                Color.parseColor("#071124")
            ),
            borderColor = Color.parseColor("#DEC068"),
            titleColor = Color.parseColor("#ECD07A"),
            textColor = Color.parseColor("#F4F8FF"),
            mutedColor = Color.parseColor("#AEBFD8"),
            pillBg = Color.parseColor("#22FFFFFF"),
            accentBtnBg = Color.parseColor("#E3C05E"),
            accentBtnText = Color.parseColor("#0B162C"),
            progressTrack = Color.parseColor("#28FFFFFF"),
            progressFill = Color.parseColor("#E3C05E")
        )
        "amber" -> CardTheme(
            gradColors = intArrayOf(
                Color.parseColor("#5C3515"),
                Color.parseColor("#3B200B"),
                Color.parseColor("#211105")
            ),
            borderColor = Color.parseColor("#F0B865"),
            titleColor = Color.parseColor("#FFD28E"),
            textColor = Color.parseColor("#FFF8EE"),
            mutedColor = Color.parseColor("#D8BDA0"),
            pillBg = Color.parseColor("#26FFFFFF"),
            accentBtnBg = Color.parseColor("#F0B865"),
            accentBtnText = Color.parseColor("#241204"),
            progressTrack = Color.parseColor("#30FFFFFF"),
            progressFill = Color.parseColor("#FFD28E")
        )
        "rose" -> CardTheme(
            gradColors = intArrayOf(
                Color.parseColor("#5B2336"),
                Color.parseColor("#3A1522"),
                Color.parseColor("#200B13")
            ),
            borderColor = Color.parseColor("#E9B2BE"),
            titleColor = Color.parseColor("#F9D2DC"),
            textColor = Color.parseColor("#FFF5F8"),
            mutedColor = Color.parseColor("#D8B4BE"),
            pillBg = Color.parseColor("#26FFFFFF"),
            accentBtnBg = Color.parseColor("#E9B2BE"),
            accentBtnText = Color.parseColor("#2A0E18"),
            progressTrack = Color.parseColor("#30FFFFFF"),
            progressFill = Color.parseColor("#F9D2DC")
        )
        else -> CardTheme( // emerald royal default
            gradColors = intArrayOf(
                Color.parseColor("#0E6E54"),
                Color.parseColor("#084534"),
                Color.parseColor("#04261D")
            ),
            borderColor = Color.parseColor("#E5C467"),
            titleColor = Color.parseColor("#F2D782"),
            textColor = Color.parseColor("#FFFFFF"),
            mutedColor = Color.parseColor("#C4DBD2"),
            pillBg = Color.parseColor("#26FFFFFF"),
            accentBtnBg = Color.parseColor("#E5C467"),
            accentBtnText = Color.parseColor("#07261D"),
            progressTrack = Color.parseColor("#33FFFFFF"),
            progressFill = Color.parseColor("#F2D782")
        )
    }

    private fun showFloatingCard(initialDhikr: String) {
        removeViewImmediately()
        handler.removeCallbacks(autoDismissRunnable)
        progressAnimator?.cancel()

        val prefs = getSharedPreferences(DhikrAlertNotifier.PREFS_NAME, Context.MODE_PRIVATE)
        val styleId = prefs.getString(DhikrAlertNotifier.KEY_OVERLAY_STYLE, "emerald") ?: "emerald"
        val position = prefs.getString(DhikrAlertNotifier.KEY_OVERLAY_POSITION, "top") ?: "top"
        val durationSec = prefs.getInt(DhikrAlertNotifier.KEY_OVERLAY_DURATION_SEC, 14).coerceIn(6, 40)
        val fontSizePref = prefs.getString(DhikrAlertNotifier.KEY_OVERLAY_FONT_SIZE, "medium") ?: "medium"
        val autoDismissMs = durationSec * 1000L

        val textSp = when (fontSizePref) {
            "small" -> 17.5f
            "large" -> 23.5f
            else -> 20.5f
        }
        val theme = themeFor(styleId)
        val cairoFont = runCatching { ResourcesCompat.getFont(this, R.font.cairo_ui) }.getOrNull()
        val amiriFont = runCatching { ResourcesCompat.getFont(this, R.font.amiri_bold) }.getOrNull()

        var currentText = initialDhikr
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager

        // إطار خارجي لاحتواء الظل والحواف النظيفة مع شريط التقدم
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            clipToOutline = true
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                theme.gradColors
            ).apply {
                cornerRadius = dp(24).toFloat()
                setStroke(dp(2), theme.borderColor)
            }
            elevation = dp(18).toFloat()
        }

        val inner = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(10), dp(16), dp(12))
            gravity = Gravity.CENTER_HORIZONTAL
        }

        // مقبض سحب أنيق
        val handle = View(this).apply {
            background = GradientDrawable().apply {
                cornerRadius = dp(3).toFloat()
                setColor(theme.borderColor)
                alpha = 160
            }
        }
        inner.addView(
            handle,
            LinearLayout.LayoutParams(dp(42), dp(3)).apply { bottomMargin = dp(10) }
        )

        // الصف العلوي: شارة الهلال + عنوان الذكر + زر إغلاق دائري ناعم
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
        }

        val badge = TextView(this).apply {
            text = "۞"
            textSize = 15f
            setTextColor(theme.titleColor)
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(theme.pillBg)
                setStroke(dp(1), theme.borderColor)
            }
        }
        header.addView(badge, LinearLayout.LayoutParams(dp(30), dp(30)))

        val titleWrap = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(10), 0, dp(10), 0)
        }
        titleWrap.addView(TextView(this).apply {
            text = "ذكّر قلبك بالله"
            textSize = 13f
            setTextColor(theme.titleColor)
            if (cairoFont != null) typeface = cairoFont
        })
        titleWrap.addView(TextView(this).apply {
            text = "المؤذن • اسحب للإخفاء"
            textSize = 9.5f
            setTextColor(theme.mutedColor)
            if (cairoFont != null) typeface = cairoFont
        })
        header.addView(titleWrap, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))

        val closeBtn = TextView(this).apply {
            text = "✕"
            textSize = 14.5f
            setTextColor(theme.textColor)
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(theme.pillBg)
            }
            setOnClickListener { dismissOverlay(slideDown = false, slideX = 0f) }
        }
        header.addView(closeBtn, LinearLayout.LayoutParams(dp(32), dp(32)))

        inner.addView(
            header,
            LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT)
        )

        // خط زخرفي رفيع يتوسطه رمز صغير
        val dividerRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val lineLeft = View(this).apply {
            background = GradientDrawable(
                GradientDrawable.Orientation.LEFT_RIGHT,
                intArrayOf(Color.TRANSPARENT, theme.borderColor)
            )
        }
        val diamond = TextView(this).apply {
            text = "◆"
            textSize = 8f
            setTextColor(theme.titleColor)
            setPadding(dp(6), 0, dp(6), 0)
        }
        val lineRight = View(this).apply {
            background = GradientDrawable(
                GradientDrawable.Orientation.LEFT_RIGHT,
                intArrayOf(theme.borderColor, Color.TRANSPARENT)
            )
        }
        dividerRow.addView(lineLeft, LinearLayout.LayoutParams(0, dp(1), 1f))
        dividerRow.addView(diamond)
        dividerRow.addView(lineRight, LinearLayout.LayoutParams(0, dp(1), 1f))
        inner.addView(
            dividerRow,
            LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT)
                .apply { topMargin = dp(8); bottomMargin = dp(4) }
        )

        // نص الذكر الرئيسي بخط Amiri Bold
        val dhikrView = TextView(this).apply {
            text = currentText
            setTextColor(theme.textColor)
            textSize = textSp
            if (amiriFont != null) typeface = amiriFont
            gravity = Gravity.CENTER
            textDirection = View.TEXT_DIRECTION_RTL
            setLineSpacing(dp(4).toFloat(), 1.22f)
            setPadding(dp(4), dp(8), dp(4), dp(12))
        }
        inner.addView(
            dhikrView,
            LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT)
        )

        // شريط الأزرار التفاعلية: سبّح +1 | التالي | نسخ
        val actionsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
        }

        val initialCount = prefs.getInt(DhikrAlertNotifier.KEY_OVERLAY_TASBIH_COUNT, 0)
        val tasbihBtn = TextView(this).apply {
            text = "سبّح  •  $initialCount"
            textSize = 12f
            setTextColor(theme.accentBtnText)
            if (cairoFont != null) typeface = cairoFont
            gravity = Gravity.CENTER
            setPadding(dp(16), dp(7), dp(16), dp(7))
            background = GradientDrawable().apply {
                cornerRadius = dp(18).toFloat()
                setColor(theme.accentBtnBg)
            }
            setOnClickListener {
                val next = prefs.getInt(DhikrAlertNotifier.KEY_OVERLAY_TASBIH_COUNT, 0) + 1
                prefs.edit().putInt(DhikrAlertNotifier.KEY_OVERLAY_TASBIH_COUNT, next).apply()
                text = "سبّح  •  $next"
                animate().scaleX(1.06f).scaleY(1.06f).setDuration(90).withEndAction {
                    animate().scaleX(1f).scaleY(1f).setDuration(90).start()
                }.start()
                restartDismissTimer(autoDismissMs)
            }
        }
        actionsRow.addView(tasbihBtn)

        actionsRow.addView(View(this), LinearLayout.LayoutParams(dp(8), 1))

        val nextBtn = TextView(this).apply {
            text = "ذكر آخر"
            textSize = 11.5f
            setTextColor(theme.textColor)
            if (cairoFont != null) typeface = cairoFont
            gravity = Gravity.CENTER
            setPadding(dp(13), dp(7), dp(13), dp(7))
            background = GradientDrawable().apply {
                cornerRadius = dp(18).toFloat()
                setColor(theme.pillBg)
            }
            setOnClickListener {
                currentText = DhikrAlertNotifier.pickRandomDhikr(this@DhikrOverlayService)
                dhikrView.animate().alpha(0f).setDuration(120).withEndAction {
                    dhikrView.text = currentText
                    dhikrView.animate().alpha(1f).setDuration(180).start()
                }.start()
                restartDismissTimer(autoDismissMs)
            }
        }
        actionsRow.addView(nextBtn)

        actionsRow.addView(View(this), LinearLayout.LayoutParams(0, 1, 1f))

        val copyBtn = TextView(this).apply {
            text = "نسخ"
            textSize = 11.5f
            setTextColor(theme.textColor)
            if (cairoFont != null) typeface = cairoFont
            gravity = Gravity.CENTER
            setPadding(dp(13), dp(7), dp(13), dp(7))
            background = GradientDrawable().apply {
                cornerRadius = dp(18).toFloat()
                setColor(theme.pillBg)
            }
            setOnClickListener {
                val cm = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                cm.setPrimaryClip(ClipData.newPlainText("dhikr", currentText))
                Toast.makeText(this@DhikrOverlayService, "تم نسخ الذكر ✓", Toast.LENGTH_SHORT).show()
            }
        }
        actionsRow.addView(copyBtn)

        inner.addView(
            actionsRow,
            LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT)
        )

        card.addView(inner)

        // شريط تقدم ذهبي رفيع أسفل البطاقة يوضح الوقت المتبقي قبل الإخفاء
        val progressTrack = FrameLayout(this).apply {
            setBackgroundColor(theme.progressTrack)
        }
        val progressBar = View(this).apply {
            setBackgroundColor(theme.progressFill)
        }
        progressTrack.addView(
            progressBar,
            FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT)
        )
        card.addView(
            progressTrack,
            LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(4))
        )

        val layoutType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val (gravityFlags, yOffset) = when (position) {
            "center" -> (Gravity.CENTER) to 0
            "bottom" -> (Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL) to dp(92)
            else -> (Gravity.TOP or Gravity.CENTER_HORIZONTAL) to dp(42)
        }

        val cardWidth = (resources.displayMetrics.widthPixels - dp(24)).coerceAtMost(dp(440))
        val params = WindowManager.LayoutParams(
            cardWidth,
            WindowManager.LayoutParams.WRAP_CONTENT,
            layoutType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = gravityFlags
            y = yOffset
        }

        // سحب سلس للأسفل أو يميناً/يساراً مع إيقاف المؤقت أثناء الإمساك
        var startRawX = 0f
        var startRawY = 0f
        var deltaX = 0f
        var deltaY = 0f
        card.setOnTouchListener { v, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    startRawX = event.rawX
                    startRawY = event.rawY
                    deltaX = 0f
                    deltaY = 0f
                    handler.removeCallbacks(autoDismissRunnable)
                    progressAnimator?.pause()
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    deltaX = event.rawX - startRawX
                    deltaY = (event.rawY - startRawY).coerceAtLeast(-dp(24).toFloat())
                    v.translationX = deltaX * 0.72f
                    v.translationY = deltaY
                    val dist = maxOf(deltaY.coerceAtLeast(0f), abs(deltaX) * 0.65f)
                    v.alpha = (1f - (dist / dp(180).toFloat()).coerceIn(0f, 0.75f))
                    true
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    when {
                        deltaY > dp(56) -> dismissOverlay(slideDown = true, slideX = 0f)
                        abs(deltaX) > dp(100) -> dismissOverlay(
                            slideDown = false,
                            slideX = if (deltaX > 0) dp(420).toFloat() else -dp(420).toFloat()
                        )
                        else -> {
                            v.animate().translationX(0f).translationY(0f).alpha(1f).setDuration(180).start()
                            progressAnimator?.resume()
                            handler.postDelayed(autoDismissRunnable, (autoDismissMs * 0.6).toLong())
                        }
                    }
                    true
                }
                else -> false
            }
        }

        overlayView = card
        card.alpha = 0f
        card.scaleX = 0.94f
        card.scaleY = 0.94f
        card.translationY = if (position == "bottom") dp(48).toFloat() else -dp(48).toFloat()

        try {
            windowManager?.addView(card, params)
            card.animate()
                .alpha(1f)
                .scaleX(1f)
                .scaleY(1f)
                .translationY(0f)
                .setInterpolator(OvershootInterpolator(0.75f))
                .setDuration(320)
                .start()

            // تشغيل شريط التقدم الذهبي
            card.post {
                startProgressAnim(progressBar, cardWidth, autoDismissMs)
            }
            handler.postDelayed(autoDismissRunnable, autoDismissMs)
        } catch (_: Exception) {
            stopSelf()
        }
    }

    private fun startProgressAnim(bar: View, fullWidth: Int, durationMs: Long) {
        progressAnimator?.cancel()
        bar.layoutParams.width = fullWidth
        bar.requestLayout()
        progressAnimator = ValueAnimator.ofInt(fullWidth, 0).apply {
            duration = durationMs
            interpolator = DecelerateInterpolator(0.6f)
            addUpdateListener { anim ->
                bar.layoutParams.width = anim.animatedValue as Int
                bar.requestLayout()
            }
            start()
        }
    }

    private fun restartDismissTimer(durationMs: Long) {
        handler.removeCallbacks(autoDismissRunnable)
        handler.postDelayed(autoDismissRunnable, durationMs)
    }

    private fun dismissOverlay(slideDown: Boolean, slideX: Float) {
        handler.removeCallbacks(autoDismissRunnable)
        progressAnimator?.cancel()
        val view = overlayView ?: run {
            stopSelf()
            return
        }
        val targetY = when {
            slideX != 0f -> view.translationY
            slideDown -> dp(200).toFloat()
            else -> -dp(80).toFloat()
        }
        view.animate()
            .translationX(slideX)
            .translationY(targetY)
            .alpha(0f)
            .scaleX(0.95f)
            .scaleY(0.95f)
            .setDuration(220)
            .setListener(object : AnimatorListenerAdapter() {
                override fun onAnimationEnd(animation: Animator) {
                    removeViewImmediately()
                    stopSelf()
                }
            })
            .start()
    }

    private fun removeViewImmediately() {
        progressAnimator?.cancel()
        progressAnimator = null
        overlayView?.let {
            runCatching { windowManager?.removeView(it) }
        }
        overlayView = null
    }

    override fun onDestroy() {
        handler.removeCallbacks(autoDismissRunnable)
        removeViewImmediately()
        runCatching { stopForeground(STOP_FOREGROUND_REMOVE) }
        super.onDestroy()
    }

    companion object {
        const val EXTRA_DHIKR_TEXT = "extra_dhikr_text"
        const val EXTRA_PLAY_FEEDBACK = "extra_play_feedback"
    }
}
