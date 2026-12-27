package com.abdoehany.muezzin_alnoor

import android.app.Activity
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import androidx.core.content.ContextCompat
import androidx.core.content.res.ResourcesCompat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * شاشة الأذان الملكية الكاملة — تطبيق «المؤذن»
 * - خلفيات حقيقية فائقة الجمال للكعبة المشرفة، المسجد النبوي، المسجد الأقصى، ومسجد القاهرة التاريخي
 * - زر ضخم وواضح لـ «إيقاف الأذان» + زر «غفوة ٥ دقائق» + زر «فتح التطبيق»
 * - ساعة رقمية حية + دعاء ما بعد الأذان داخل بطاقة زجاجية أنيقة
 */
class AzanScreenActivity : Activity() {

    private val handler = Handler(Looper.getMainLooper())
    private var clockView: TextView? = null
    private var stateReceiver: BroadcastReceiver? = null
    private var isPreview = false

    private val clockRunnable = object : Runnable {
        override fun run() {
            val sdf = SimpleDateFormat("hh:mm", Locale.getDefault())
            clockView?.text = sdf.format(Date())
            handler.postDelayed(this, 10_000L)
        }
    }

    private fun dp(v: Int): Int =
        TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            v.toFloat(),
            resources.displayMetrics
        ).toInt()

    private fun resolveBackground(bgStyle: String, prayerKey: String): Pair<Int, String> {
        val chosen = if (bgStyle == "auto") {
            when (prayerKey) {
                "fajr" -> "fajr"
                "dhuhr" -> "aqsa"
                "asr" -> "madinah"
                "maghrib" -> "makkah"
                "isha" -> "makkah"
                else -> "makkah"
            }
        } else {
            bgStyle
        }
        return when (chosen) {
            "madinah" -> R.drawable.azan_bg_madinah to "المسجد النبوي الشريف • المدينة المنورة"
            "aqsa" -> R.drawable.azan_bg_aqsa to "المسجد الأقصى المبارك • القدس الشريف"
            "fajr" -> R.drawable.azan_bg_fajr to "مسجد القاهرة التاريخي • وقت الفجر"
            else -> R.drawable.azan_bg_makkah to "الكعبة المشرفة • المسجد الحرام"
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            km.requestDismissKeyguard(this, null)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        val prayerKey = intent?.getStringExtra(AzanPlaybackService.EXTRA_PRAYER_KEY) ?: "dhuhr"
        val prayerName = intent?.getStringExtra(AzanPlaybackService.EXTRA_PRAYER_NAME) ?: "الظهر"
        val prayerTime = intent?.getStringExtra(AzanPlaybackService.EXTRA_PRAYER_TIME) ?: ""
        val cityName = intent?.getStringExtra(AzanPlaybackService.EXTRA_CITY_NAME) ?: ""
        val muezzinName = intent?.getStringExtra(AzanPlaybackService.EXTRA_MUEZZIN_NAME) ?: ""
        val bgStyle = intent?.getStringExtra(AzanPlaybackService.EXTRA_BG_STYLE) ?: "auto"
        isPreview = intent?.getBooleanExtra(AzanPlaybackService.EXTRA_IS_PREVIEW, false) ?: false

        val (bgResId, mosqueLabel) = resolveBackground(bgStyle, prayerKey)
        val cairoFont = runCatching { ResourcesCompat.getFont(this, R.font.cairo_ui) }.getOrNull()
        val amiriFont = runCatching { ResourcesCompat.getFont(this, R.font.amiri_bold) }.getOrNull()

        val root = FrameLayout(this)

        // 1. صورة المسجد / الكعبة بملء الشاشة مع تكبير هادئ
        val bgImage = ImageView(this).apply {
            setImageResource(bgResId)
            scaleType = ImageView.ScaleType.CENTER_CROP
            scaleX = 1.08f
            scaleY = 1.08f
        }
        root.addView(
            bgImage,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        bgImage.animate()
            .scaleX(1.0f)
            .scaleY(1.0f)
            .setDuration(18_000L)
            .setInterpolator(DecelerateInterpolator())
            .start()

        // 2. طبقة تدرج زمردية ليلية شفافة لإبراز جمال الصورة مع وضوح تام للنص العربي
        val scrim = View(this).apply {
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(
                    Color.parseColor("#B8041A14"),
                    Color.parseColor("#5206241B"),
                    Color.parseColor("#9C041A14"),
                    Color.parseColor("#EE03140F")
                )
            )
        }
        root.addView(
            scrim,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )

        // 3. المحتوى داخل ScrollView لضمان التناسق على كل مقاسات الشاشات
        val scroll = ScrollView(this).apply {
            isFillViewport = true
            isVerticalScrollBarEnabled = false
        }

        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            setPadding(dp(22), dp(34), dp(22), dp(28))
        }

        // شارة اسم المسجد / الكعبة في الأعلى
        val placeBadge = TextView(this).apply {
            text = "۞  $mosqueLabel"
            textSize = 11.5f
            setTextColor(Color.parseColor("#F5DF98"))
            if (cairoFont != null) typeface = cairoFont
            gravity = Gravity.CENTER
            setPadding(dp(14), dp(6), dp(14), dp(6))
            background = GradientDrawable().apply {
                cornerRadius = dp(20).toFloat()
                setColor(Color.parseColor("#75031711"))
                setStroke(dp(1), Color.parseColor("#88ECD07A"))
            }
        }
        content.addView(
            placeBadge,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { bottomMargin = dp(18) }
        )

        // ساعة رقمية حية أنيقة
        val liveClock = TextView(this).apply {
            text = SimpleDateFormat("hh:mm", Locale.getDefault()).format(Date())
            textSize = 54f
            setTextColor(Color.WHITE)
            if (cairoFont != null) typeface = cairoFont
            gravity = Gravity.CENTER
            setShadowLayer(12f, 0f, 4f, Color.parseColor("#AA000000"))
        }
        clockView = liveClock
        content.addView(liveClock)

        val subHeader = TextView(this).apply {
            text = if (isPreview) "معاينة شاشة الأذان • المؤذن" else "حان الآن موعد الأذان"
            textSize = 15f
            setTextColor(Color.parseColor("#ECD07A"))
            if (cairoFont != null) typeface = cairoFont
            gravity = Gravity.CENTER
            setPadding(0, dp(2), 0, dp(2))
        }
        content.addView(subHeader)

        val titleView = TextView(this).apply {
            text = "أذان $prayerName"
            textSize = 44f
            setTextColor(Color.WHITE)
            if (amiriFont != null) typeface = amiriFont
            gravity = Gravity.CENTER
            setShadowLayer(14f, 0f, 4f, Color.parseColor("#CC000000"))
            setPadding(0, dp(2), 0, dp(2))
        }
        content.addView(titleView)

        if (prayerKey == "fajr") {
            val fajrNote = TextView(this).apply {
                text = "«الصَّلَاةُ خَيْرٌ مِنَ النَّوْمِ»"
                textSize = 20f
                setTextColor(Color.parseColor("#FFE494"))
                if (amiriFont != null) typeface = amiriFont
                gravity = Gravity.CENTER
                setShadowLayer(10f, 0f, 2f, Color.parseColor("#AA000000"))
                setPadding(0, dp(4), 0, dp(4))
            }
            content.addView(fajrNote)
        }

        val metaText = listOfNotNull(
            prayerTime.takeIf { it.isNotBlank() },
            cityName.takeIf { it.isNotBlank() }
        ).joinToString("  •  ")
        if (metaText.isNotBlank()) {
            content.addView(TextView(this).apply {
                text = metaText
                textSize = 14.5f
                setTextColor(Color.parseColor("#E8F3EE"))
                if (cairoFont != null) typeface = cairoFont
                gravity = Gravity.CENTER
                setShadowLayer(8f, 0f, 2f, Color.parseColor("#AA000000"))
            })
        }

        if (muezzinName.isNotBlank()) {
            val muezzinPill = TextView(this).apply {
                text = "بصوت: $muezzinName"
                textSize = 12.5f
                setTextColor(Color.parseColor("#F5DF98"))
                if (cairoFont != null) typeface = cairoFont
                setPadding(dp(16), dp(6), dp(16), dp(6))
                background = GradientDrawable().apply {
                    cornerRadius = dp(20).toFloat()
                    setColor(Color.parseColor("#75031711"))
                    setStroke(dp(1), Color.parseColor("#77ECD07A"))
                }
            }
            content.addView(
                muezzinPill,
                LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply { topMargin = dp(10) }
            )
        }

        // مسافة مرنة تدفع الدعاء والأزرار للأسفل لتظهر الكعبة/المسجد بوضوح تام في المنتصف!
        content.addView(
            View(this),
            LinearLayout.LayoutParams(1, 0, 1f).apply {
                topMargin = dp(28)
            }
        )

        // 4. بطاقة دعاء ما بعد الأذان الزجاجية
        val duaCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(14), dp(18), dp(14))
            background = GradientDrawable().apply {
                cornerRadius = dp(22).toFloat()
                setColor(Color.parseColor("#A8031711"))
                setStroke(dp(1), Color.parseColor("#88ECD07A"))
            }
        }
        duaCard.addView(TextView(this).apply {
            text = "دعاء بعد الأذان"
            textSize = 12f
            setTextColor(Color.parseColor("#ECD07A"))
            if (cairoFont != null) typeface = cairoFont
            gravity = Gravity.CENTER
        })
        duaCard.addView(TextView(this).apply {
            text = "اللَّهُمَّ رَبَّ هَٰذِهِ الدَّعْوَةِ التَّامَّةِ، وَالصَّلَاةِ الْقَائِمَةِ، آتِ مُحَمَّدًا الْوَسِيلَةَ وَالْفَضِيلَةَ، وَابْعَثْهُ مَقَامًا مَحْمُودًا الَّذِي وَعَدْتَهُ."
            textSize = 16.5f
            setTextColor(Color.WHITE)
            if (amiriFont != null) typeface = amiriFont
            gravity = Gravity.CENTER
            setLineSpacing(dp(4).toFloat(), 1.24f)
            setPadding(0, dp(6), 0, 0)
        })
        content.addView(
            duaCard,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { bottomMargin = dp(18) }
        )

        // 5. زر «إيقاف الأذان» الضخم والواضح (أحمر قاني فاخر بإطار ذهبي)
        val stopBtn = TextView(this).apply {
            text = "■   إيقاف الأذان"
            textSize = 18.5f
            setTextColor(Color.WHITE)
            if (cairoFont != null) typeface = cairoFont
            gravity = Gravity.CENTER
            setPadding(dp(36), dp(15), dp(36), dp(15))
            elevation = dp(10).toFloat()
            background = GradientDrawable(
                GradientDrawable.Orientation.LEFT_RIGHT,
                intArrayOf(
                    Color.parseColor("#8E1E22"),
                    Color.parseColor("#C22B30"),
                    Color.parseColor("#8E1E22")
                )
            ).apply {
                cornerRadius = dp(30).toFloat()
                setStroke(dp(2), Color.parseColor("#ECD07A"))
            }
            setOnClickListener {
                AzanPlaybackService.stop(this@AzanScreenActivity)
                Toast.makeText(this@AzanScreenActivity, "تم إيقاف الأذان", Toast.LENGTH_SHORT).show()
                finish()
            }
        }
        content.addView(
            stopBtn,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { bottomMargin = dp(10) }
        )

        // 6. صف أزرار ثانوية: غفوة ٥ دقائق + فتح تطبيق المؤذن
        val secRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
        }

        val snoozeBtn = TextView(this).apply {
            text = "غفوة ٥ دقائق"
            textSize = 13.5f
            setTextColor(Color.parseColor("#F5DF98"))
            if (cairoFont != null) typeface = cairoFont
            gravity = Gravity.CENTER
            setPadding(dp(14), dp(11), dp(14), dp(11))
            background = GradientDrawable().apply {
                cornerRadius = dp(24).toFloat()
                setColor(Color.parseColor("#80031711"))
                setStroke(dp(1), Color.parseColor("#77ECD07A"))
            }
            setOnClickListener {
                AzanPlaybackService.stop(this@AzanScreenActivity)
                AzanAlarmReceiver.scheduleSnooze(this@AzanScreenActivity, prayerName, 5)
                Toast.makeText(this@AzanScreenActivity, "سيُذكّرك التطبيق بعد ٥ دقائق", Toast.LENGTH_SHORT).show()
                finish()
            }
        }
        secRow.addView(
            snoozeBtn,
            LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        )

        secRow.addView(View(this), LinearLayout.LayoutParams(dp(10), 1))

        val openBtn = TextView(this).apply {
            text = "فتح تطبيق المؤذن"
            textSize = 13.5f
            setTextColor(Color.WHITE)
            if (cairoFont != null) typeface = cairoFont
            gravity = Gravity.CENTER
            setPadding(dp(14), dp(11), dp(14), dp(11))
            background = GradientDrawable().apply {
                cornerRadius = dp(24).toFloat()
                setColor(Color.parseColor("#55FFFFFF"))
                setStroke(dp(1), Color.parseColor("#88FFFFFF"))
            }
            setOnClickListener {
                startActivity(
                    Intent(this@AzanScreenActivity, MainActivity::class.java).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    }
                )
                finish()
            }
        }
        secRow.addView(
            openBtn,
            LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        )

        content.addView(
            secRow,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
        )

        scroll.addView(content)
        root.addView(
            scroll,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        setContentView(root)

        handler.postDelayed(clockRunnable, 10_000L)

        // إغلاق الشاشة تلقائياً إذا انتهى الأذان أو تم إيقافه من الإشعار
        stateReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                val playing = intent?.getBooleanExtra(AzanPlaybackService.EXTRA_PLAYING, true) ?: true
                if (!playing && !isFinishing) {
                    finish()
                }
            }
        }
        ContextCompat.registerReceiver(
            this,
            stateReceiver,
            IntentFilter(AzanPlaybackService.ACTION_AZAN_STATE),
            ContextCompat.RECEIVER_NOT_EXPORTED
        )
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        stateReceiver?.let {
            runCatching { unregisterReceiver(it) }
        }
        stateReceiver = null
        super.onDestroy()
    }
}
