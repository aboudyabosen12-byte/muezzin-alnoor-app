package com.abdoehany.muezzin_alnoor

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.UserManager
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.TimeZone
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.acos
import kotlin.math.asin
import kotlin.math.atan
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.sin
import kotlin.math.tan

/**
 * مستقبل منبهات الأذان والتذكير المسبق — تطبيق «المؤذن» v3.0.0
 * - يعمل تلقائياً للأبد عبر إعادة جدولة ذاتية لـ ٧ أيام باستخدام الحساب الفلكي داخل Kotlin
 * - يعمل بعد إعادة تشغيل الجهاز، تغيير الوقت/المنطقة الزمنية، أو تحديث التطبيق
 * - نغمات مخصصة منفصلة لتنبيه ما قبل الأذان (قبل ١٠ دقائق افتراضياً) بقناة مستقلة لكل نغمة
 */
class AzanAlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        if (action == Intent.ACTION_LOCKED_BOOT_COMPLETED) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                val um = context.getSystemService(Context.USER_SERVICE) as? UserManager
                if (um != null && !um.isUserUnlocked) return
            }
            rescheduleFromSaved(context)
            return
        }
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            action == Intent.ACTION_TIME_CHANGED ||
            action == Intent.ACTION_TIMEZONE_CHANGED ||
            action == "android.intent.action.QUICKBOOT_POWERON" ||
            action == "com.htc.intent.action.QUICKBOOT_POWERON"
        ) {
            rescheduleFromSaved(context)
            return
        }

        val kind = intent.getStringExtra(EXTRA_KIND) ?: KIND_AZAN
        if (kind == KIND_DAILY_REFRESH) {
            rescheduleFromSaved(context)
            return
        }

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val masterEnabled = prefs.getBoolean(KEY_MASTER_ENABLED, true)
        if (!masterEnabled) return

        val prayerKey = intent.getStringExtra(EXTRA_PRAYER_KEY) ?: "dhuhr"
        val prayerName = intent.getStringExtra(EXTRA_PRAYER_NAME) ?: "الظهر"
        val prayerTime = intent.getStringExtra(EXTRA_PRAYER_TIME) ?: ""
        val cityName = intent.getStringExtra(EXTRA_CITY_NAME)
            ?: prefs.getString(KEY_CITY_NAME, "القاهرة، مصر")
            ?: "القاهرة، مصر"
        val preMinutes = intent.getIntExtra(EXTRA_PRE_MINUTES, prefs.getInt(KEY_PRE_MINUTES, 10))
        val preToneId = intent.getStringExtra(EXTRA_PRE_TONE_ID)
            ?: prefs.getString(KEY_PRE_AZAN_TONE, "pre_azan_tone_takbeer")
            ?: "pre_azan_tone_takbeer"

        if (kind == KIND_PRE_AZAN) {
            postPreAzanNotification(context, prayerName, prayerTime, preMinutes, preToneId)
            return
        }

        // إعادة جدولة تلقائية للأيام السبعة القادمة مع كل أذان لضمان عمله للأبد!
        runCatching { rescheduleFromSaved(context) }

        val rawName = intent.getStringExtra(EXTRA_RAW_NAME)
            ?: prefs.getString(KEY_DEFAULT_RAW, "azan_abdelbaset")
            ?: "azan_abdelbaset"
        val customPath = intent.getStringExtra(EXTRA_CUSTOM_PATH)
        val muezzinName = intent.getStringExtra(EXTRA_MUEZZIN_NAME)
            ?: prefs.getString(KEY_DEFAULT_MUEZZIN_NAME, "الشيخ عبد الباسط عبد الصمد")
            ?: "الشيخ عبد الباسط عبد الصمد"
        val mode = intent.getStringExtra(EXTRA_MODE) ?: "full"
        val respectSilent = prefs.getBoolean(KEY_RESPECT_SILENT, false)
        val gradual = prayerKey == "fajr" && prefs.getBoolean(KEY_FAJR_GRADUAL, true)
        val vibrate = prefs.getBoolean(KEY_VIBRATE, true)
        val showScreen = prefs.getBoolean(KEY_SHOW_SCREEN, true)
        val bgStyle = prefs.getString(KEY_BG_STYLE, "auto") ?: "auto"
        val volumePercent = prefs.getInt(KEY_VOLUME_PERCENT, 100).coerceIn(50, 100)
        val loudBoost = prefs.getBoolean(KEY_LOUD_BOOST, true)

        AzanPlaybackService.start(context) {
            putExtra(AzanPlaybackService.EXTRA_PRAYER_KEY, prayerKey)
            putExtra(AzanPlaybackService.EXTRA_PRAYER_NAME, prayerName)
            putExtra(AzanPlaybackService.EXTRA_PRAYER_TIME, prayerTime)
            putExtra(AzanPlaybackService.EXTRA_CITY_NAME, cityName)
            putExtra(AzanPlaybackService.EXTRA_MUEZZIN_NAME, muezzinName)
            putExtra(AzanPlaybackService.EXTRA_RAW_NAME, rawName)
            if (!customPath.isNullOrBlank()) {
                putExtra(AzanPlaybackService.EXTRA_CUSTOM_PATH, customPath)
            }
            putExtra(AzanPlaybackService.EXTRA_MODE, mode)
            putExtra(AzanPlaybackService.EXTRA_RESPECT_SILENT, respectSilent)
            putExtra(AzanPlaybackService.EXTRA_GRADUAL_VOLUME, gradual)
            putExtra(AzanPlaybackService.EXTRA_VIBRATE, vibrate)
            putExtra(AzanPlaybackService.EXTRA_SHOW_SCREEN, showScreen)
            putExtra(AzanPlaybackService.EXTRA_BG_STYLE, bgStyle)
            putExtra(AzanPlaybackService.EXTRA_VOLUME_PERCENT, volumePercent)
            putExtra(AzanPlaybackService.EXTRA_LOUD_BOOST, loudBoost)
            putExtra(AzanPlaybackService.EXTRA_IS_PREVIEW, false)
        }
    }

    companion object {
        const val PREFS_NAME = "muezzin_azan_prefs"
        const val KEY_MASTER_ENABLED = "master_enabled"
        const val KEY_DEFAULT_RAW = "default_raw"
        const val KEY_DEFAULT_MUEZZIN_NAME = "default_muezzin_name"
        const val KEY_FAJR_RAW = "fajr_raw"
        const val KEY_FAJR_MUEZZIN_NAME = "fajr_muezzin_name"
        const val KEY_RESPECT_SILENT = "respect_silent"
        const val KEY_FAJR_GRADUAL = "fajr_gradual"
        const val KEY_VIBRATE = "vibrate"
        const val KEY_SHOW_SCREEN = "show_screen"
        const val KEY_BG_STYLE = "bg_style"
        const val KEY_VOLUME_PERCENT = "volume_percent"
        const val KEY_LOUD_BOOST = "loud_boost"
        const val KEY_PRE_ENABLED = "pre_enabled"
        const val KEY_PRE_MINUTES = "pre_minutes"
        const val KEY_PRE_AZAN_TONE = "pre_azan_tone"
        const val KEY_LAT = "calc_lat"
        const val KEY_LNG = "calc_lng"
        const val KEY_FAJR_ANGLE = "calc_fajr_angle"
        const val KEY_ISHA_ANGLE = "calc_isha_angle"
        const val KEY_CITY_NAME = "calc_city_name"
        const val KEY_OFFSETS_JSON = "calc_offsets_json"
        const val KEY_MODES_JSON = "calc_modes_json"
        const val KEY_SCHEDULE_JSON = "schedule_json"

        const val EXTRA_KIND = "extra_kind"
        const val KIND_AZAN = "azan"
        const val KIND_PRE_AZAN = "pre_azan"
        const val KIND_DAILY_REFRESH = "daily_refresh"
        const val EXTRA_PRAYER_KEY = "extra_prayer_key"
        const val EXTRA_PRAYER_NAME = "extra_prayer_name"
        const val EXTRA_PRAYER_TIME = "extra_prayer_time"
        const val EXTRA_CITY_NAME = "extra_city_name"
        const val EXTRA_MUEZZIN_NAME = "extra_muezzin_name"
        const val EXTRA_RAW_NAME = "extra_raw_name"
        const val EXTRA_CUSTOM_PATH = "extra_custom_path"
        const val EXTRA_MODE = "extra_mode"
        const val EXTRA_PRE_MINUTES = "extra_pre_minutes"
        const val EXTRA_PRE_TONE_ID = "extra_pre_tone_id"

        private const val PRE_CHANNEL_PREFIX = "muezzin_pre_azan_"
        private const val BASE_REQUEST_CODE = 8200
        private const val MAX_REQUEST_SLOTS = 80
        private const val REQ_DAILY_REFRESH = 8299

        @Volatile
        private var previewPlayer: MediaPlayer? = null

        private fun resolvePreAzanToneUri(context: Context, toneId: String): Uri? {
            return when (toneId) {
                "none" -> null
                "system" -> RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                "pre_azan_tone_chime", "chime" ->
                    Uri.parse("android.resource://${context.packageName}/${R.raw.pre_azan_tone_chime}")
                "pre_azan_tone_dawn", "dawn" ->
                    Uri.parse("android.resource://${context.packageName}/${R.raw.pre_azan_tone_dawn}")
                "pre_azan_tone_soft", "soft" ->
                    Uri.parse("android.resource://${context.packageName}/${R.raw.pre_azan_tone_soft}")
                "azan_pre_alert", "classic" ->
                    Uri.parse("android.resource://${context.packageName}/${R.raw.azan_pre_alert}")
                else ->
                    Uri.parse("android.resource://${context.packageName}/${R.raw.pre_azan_tone_takbeer}")
            }
        }

        fun previewPreAzanTone(context: Context, toneId: String) {
            runCatching {
                previewPlayer?.stop()
                previewPlayer?.release()
                previewPlayer = null
            }
            val uri = resolvePreAzanToneUri(context, toneId) ?: return
            runCatching {
                val mp = MediaPlayer().apply {
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    setDataSource(context, uri)
                    setOnCompletionListener {
                        runCatching { it.release() }
                        if (previewPlayer === it) previewPlayer = null
                    }
                    prepare()
                    setVolume(1.0f, 1.0f)
                    start()
                }
                previewPlayer = mp
            }
        }

        fun postPreAzanNotification(
            context: Context,
            prayerName: String,
            prayerTime: String,
            minutesBefore: Int,
            toneId: String = "pre_azan_tone_takbeer"
        ) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channelId = "$PRE_CHANNEL_PREFIX$toneId"
            val soundUri = resolvePreAzanToneUri(context, toneId)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                if (nm.getNotificationChannel(channelId) == null) {
                    val ch = NotificationChannel(
                        channelId,
                        "تذكير ما قبل الأذان ($minutesBefore د)",
                        NotificationManager.IMPORTANCE_HIGH
                    ).apply {
                        description = "تنبيه بنغمة مخصصة قبل موعد كل صلاة"
                        if (soundUri != null) {
                            setSound(
                                soundUri,
                                AudioAttributes.Builder()
                                    .setUsage(AudioAttributes.USAGE_ALARM)
                                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                    .build()
                            )
                        } else {
                            setSound(null, null)
                        }
                        enableVibration(true)
                        lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                        setBypassDnd(true)
                    }
                    nm.createNotificationChannel(ch)
                }
            }
            val openPi = PendingIntent.getActivity(
                context,
                9200,
                Intent(context, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val builder = NotificationCompat.Builder(context, channelId)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("۞ اقترب موعد صلاة $prayerName")
                .setContentText("تبقى $minutesBefore دقائق على الأذان ($prayerTime) — استعد للوضوء والصلاة")
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_REMINDER)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setAutoCancel(true)
                .setContentIntent(openPi)
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O && soundUri != null) {
                builder.setSound(soundUri)
            }
            runCatching { nm.notify(9201, builder.build()) }
        }

        fun scheduleSnooze(context: Context, prayerName: String, minutes: Int) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val toneId = prefs.getString(KEY_PRE_AZAN_TONE, "pre_azan_tone_takbeer") ?: "pre_azan_tone_takbeer"
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, AzanAlarmReceiver::class.java).apply {
                putExtra(EXTRA_KIND, KIND_PRE_AZAN)
                putExtra(EXTRA_PRAYER_NAME, prayerName)
                putExtra(EXTRA_PRAYER_TIME, "تذكير بعد الغفوة")
                putExtra(EXTRA_PRE_MINUTES, minutes)
                putExtra(EXTRA_PRE_TONE_ID, toneId)
            }
            val pi = PendingIntent.getBroadcast(
                context,
                9299,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val triggerAt = System.currentTimeMillis() + minutes.coerceIn(1, 30) * 60_000L
            scheduleExact(am, triggerAt, pi, isAlarmClock = true, context = context)
        }

        fun cancelAll(context: Context) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            for (i in 0 until MAX_REQUEST_SLOTS) {
                val pi = PendingIntent.getBroadcast(
                    context,
                    BASE_REQUEST_CODE + i,
                    Intent(context, AzanAlarmReceiver::class.java),
                    PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
                )
                if (pi != null) {
                    am.cancel(pi)
                    pi.cancel()
                }
            }
            val refreshPi = PendingIntent.getBroadcast(
                context,
                REQ_DAILY_REFRESH,
                Intent(context, AzanAlarmReceiver::class.java),
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (refreshPi != null) {
                am.cancel(refreshPi)
                refreshPi.cancel()
            }
        }

        fun scheduleFromJson(context: Context, jsonStr: String) {
            cancelAll(context)
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val preToneId = prefs.getString(KEY_PRE_AZAN_TONE, "pre_azan_tone_takbeer") ?: "pre_azan_tone_takbeer"
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val now = System.currentTimeMillis()
            val arr = runCatching { JSONArray(jsonStr) }.getOrNull() ?: JSONArray()
            var slot = 0

            for (i in 0 until arr.length()) {
                if (slot >= MAX_REQUEST_SLOTS) break
                val obj: JSONObject = arr.optJSONObject(i) ?: continue
                val triggerMs = obj.optLong("triggerMs", 0L)
                if (triggerMs <= now + 1000L) continue

                val kind = obj.optString("kind", KIND_AZAN)
                val intent = Intent(context, AzanAlarmReceiver::class.java).apply {
                    putExtra(EXTRA_KIND, kind)
                    putExtra(EXTRA_PRAYER_KEY, obj.optString("prayerKey", "dhuhr"))
                    putExtra(EXTRA_PRAYER_NAME, obj.optString("prayerName", "الظهر"))
                    putExtra(EXTRA_PRAYER_TIME, obj.optString("prayerTime", ""))
                    putExtra(EXTRA_CITY_NAME, obj.optString("cityName", ""))
                    putExtra(EXTRA_MUEZZIN_NAME, obj.optString("muezzinName", ""))
                    putExtra(EXTRA_RAW_NAME, obj.optString("rawName", "azan_abdelbaset"))
                    putExtra(EXTRA_CUSTOM_PATH, obj.optString("customPath", ""))
                    putExtra(EXTRA_MODE, obj.optString("mode", "full"))
                    putExtra(EXTRA_PRE_MINUTES, obj.optInt("preMinutes", 10))
                    putExtra(EXTRA_PRE_TONE_ID, obj.optString("preToneId", preToneId))
                }
                val pi = PendingIntent.getBroadcast(
                    context,
                    BASE_REQUEST_CODE + slot,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                slot++
                scheduleExact(am, triggerMs, pi, isAlarmClock = (kind == KIND_AZAN), context = context)
            }

            scheduleDailyRefresh(context, am)
        }

        /**
         * إعادة جدولة ذاتية للأيام السبعة القادمة بالحساب الفلكي داخل Kotlin
         * تعمل للأبد حتى لو لم يفتح المستخدم التطبيق لشهور!
         */
        fun rescheduleFromSaved(context: Context) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            if (!prefs.getBoolean(KEY_MASTER_ENABLED, true)) return

            if (prefs.contains(KEY_LAT) && prefs.contains(KEY_LNG)) {
                val lat = prefs.getString(KEY_LAT, "30.0444")?.toDoubleOrNull() ?: 30.0444
                val lng = prefs.getString(KEY_LNG, "31.2357")?.toDoubleOrNull() ?: 31.2357
                val fajrAngle = prefs.getString(KEY_FAJR_ANGLE, "19.5")?.toDoubleOrNull() ?: 19.5
                val ishaAngle = prefs.getString(KEY_ISHA_ANGLE, "17.5")?.toDoubleOrNull() ?: 17.5
                val cityName = prefs.getString(KEY_CITY_NAME, "القاهرة، مصر") ?: "القاهرة، مصر"
                val defRaw = prefs.getString(KEY_DEFAULT_RAW, "azan_abdelbaset") ?: "azan_abdelbaset"
                val defName = prefs.getString(KEY_DEFAULT_MUEZZIN_NAME, "الشيخ عبد الباسط عبد الصمد")
                    ?: "الشيخ عبد الباسط عبد الصمد"
                val fajrRaw = prefs.getString(KEY_FAJR_RAW, "azan_fajr_makkah") ?: "azan_fajr_makkah"
                val fajrName = prefs.getString(KEY_FAJR_MUEZZIN_NAME, "أذان الفجر — الحرم المكي")
                    ?: "أذان الفجر — الحرم المكي"
                val preEnabled = prefs.getBoolean(KEY_PRE_ENABLED, true)
                val preMinutes = prefs.getInt(KEY_PRE_MINUTES, 10).coerceIn(5, 30)
                val preToneId = prefs.getString(KEY_PRE_AZAN_TONE, "pre_azan_tone_takbeer")
                    ?: "pre_azan_tone_takbeer"
                val offsets = runCatching { JSONObject(prefs.getString(KEY_OFFSETS_JSON, "{}") ?: "{}") }
                    .getOrDefault(JSONObject())
                val modes = runCatching { JSONObject(prefs.getString(KEY_MODES_JSON, "{}") ?: "{}") }
                    .getOrDefault(JSONObject())

                val arr = buildSevenDayScheduleJson(
                    lat = lat,
                    lng = lng,
                    fajrAngle = fajrAngle,
                    ishaAngle = ishaAngle,
                    cityName = cityName,
                    defRaw = defRaw,
                    defName = defName,
                    fajrRaw = fajrRaw,
                    fajrName = fajrName,
                    preEnabled = preEnabled,
                    preMinutes = preMinutes,
                    preToneId = preToneId,
                    offsets = offsets,
                    modes = modes
                )
                if (arr.length() > 0) {
                    scheduleFromJson(context, arr.toString())
                    return
                }
            }

            val json = prefs.getString(KEY_SCHEDULE_JSON, null) ?: return
            scheduleFromJson(context, json)
        }

        private fun scheduleDailyRefresh(context: Context, am: AlarmManager) {
            val cal = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 5)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val intent = Intent(context, AzanAlarmReceiver::class.java).apply {
                putExtra(EXTRA_KIND, KIND_DAILY_REFRESH)
            }
            val pi = PendingIntent.getBroadcast(
                context,
                REQ_DAILY_REFRESH,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            scheduleExact(am, cal.timeInMillis, pi, isAlarmClock = false, context = context)
        }

        private fun buildSevenDayScheduleJson(
            lat: Double,
            lng: Double,
            fajrAngle: Double,
            ishaAngle: Double,
            cityName: String,
            defRaw: String,
            defName: String,
            fajrRaw: String,
            fajrName: String,
            preEnabled: Boolean,
            preMinutes: Int,
            preToneId: String,
            offsets: JSONObject,
            modes: JSONObject
        ): JSONArray {
            val now = System.currentTimeMillis()
            val arr = JSONArray()
            val baseCal = Calendar.getInstance()

            val prayerMeta = listOf(
                Triple("fajr", "الفجر", true),
                Triple("dhuhr", "الظهر", false),
                Triple("asr", "العصر", false),
                Triple("maghrib", "المغرب", false),
                Triple("isha", "العشاء", false)
            )

            for (dayOffset in 0 until 7) {
                val cal = (baseCal.clone() as Calendar).apply {
                    add(Calendar.DAY_OF_YEAR, dayOffset)
                }
                val year = cal.get(Calendar.YEAR)
                val month = cal.get(Calendar.MONTH) + 1
                val day = cal.get(Calendar.DAY_OF_MONTH)
                val utcOffset = TimeZone.getDefault().getOffset(cal.timeInMillis) / 3_600_000.0
                val times = calculatePrayerTimes(year, month, day, lat, lng, utcOffset, fajrAngle, ishaAngle)

                for ((key, name, isFajr) in prayerMeta) {
                    val mode = modes.optString(key, "full")
                    if (mode == "silent") continue
                    val offMin = offsets.optInt(key, 0)
                    val baseMs = times[key] ?: continue
                    val triggerMs = baseMs + offMin * 60_000L
                    val timeStr = formatArabicTime(triggerMs)

                    if (triggerMs > now + 1000L) {
                        arr.put(JSONObject().apply {
                            put("kind", KIND_AZAN)
                            put("triggerMs", triggerMs)
                            put("prayerKey", key)
                            put("prayerName", name)
                            put("prayerTime", timeStr)
                            put("cityName", cityName)
                            put("muezzinName", if (isFajr) fajrName else defName)
                            put("rawName", if (isFajr) fajrRaw else defRaw)
                            put("customPath", "")
                            put("mode", mode)
                        })
                    }
                    if (preEnabled) {
                        val preMs = triggerMs - preMinutes * 60_000L
                        if (preMs > now + 1000L) {
                            arr.put(JSONObject().apply {
                                put("kind", KIND_PRE_AZAN)
                                put("triggerMs", preMs)
                                put("prayerKey", key)
                                put("prayerName", name)
                                put("prayerTime", timeStr)
                                put("cityName", cityName)
                                put("preMinutes", preMinutes)
                                put("preToneId", preToneId)
                            })
                        }
                    }
                }
            }
            return arr
        }

        private fun formatArabicTime(ms: Long): String {
            val c = Calendar.getInstance().apply { timeInMillis = ms }
            val h24 = c.get(Calendar.HOUR_OF_DAY)
            val m = c.get(Calendar.MINUTE)
            val suffix = if (h24 >= 12) "م" else "ص"
            val h12 = if (h24 == 0) 12 else if (h24 > 12) h24 - 12 else h24
            return "${toArabicDigits(h12.toString())}:${toArabicDigits(m.toString().padStart(2, '0'))} $suffix"
        }

        private fun toArabicDigits(s: String): String {
            val ar = charArrayOf('٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩')
            val out = StringBuilder(s.length)
            for (ch in s) {
                if (ch in '0'..'9') out.append(ar[ch - '0']) else out.append(ch)
            }
            return out.toString()
        }

        private fun calculatePrayerTimes(
            year: Int,
            month: Int,
            day: Int,
            lat: Double,
            lng: Double,
            utcOffset: Double,
            fajrAngle: Double,
            ishaAngle: Double
        ): Map<String, Long> {
            val jd = julianDay(year, month, day)
            val d = jd - 2451545.0
            val g = fixAngle(357.529 + 0.98560028 * d)
            val q = fixAngle(280.459 + 0.98564736 * d)
            val l = fixAngle(q + 1.915 * sind(g) + 0.020 * sind(2 * g))
            val e = 23.439 - 0.00000036 * d
            val ra = atan2d(cosd(e) * sind(l), cosd(l)) / 15.0
            val decl = asind(sind(e) * sind(l))
            var eqt = q / 15.0 - fixHour(ra)
            if (eqt > 12.0) eqt -= 24.0
            if (eqt < -12.0) eqt += 24.0

            val dhuhr = 12.0 + utcOffset - lng / 15.0 - eqt
            val sunset = dhuhr + hourAngle(0.833, lat, decl) / 15.0
            val fajr = dhuhr - hourAngle(fajrAngle, lat, decl) / 15.0
            val isha = dhuhr + hourAngle(ishaAngle, lat, decl) / 15.0
            val asrAngle = -acotd(1.0 + tand(abs(lat - decl)))
            val asr = dhuhr + hourAngle(asrAngle, lat, decl) / 15.0

            fun toMs(hours: Double): Long {
                val norm = fixHour(hours)
                val h = floor(norm).toInt()
                val m = Math.round((norm - h) * 60.0).toInt()
                val cal = Calendar.getInstance().apply {
                    set(Calendar.YEAR, year)
                    set(Calendar.MONTH, month - 1)
                    set(Calendar.DAY_OF_MONTH, day)
                    if (m >= 60) {
                        set(Calendar.HOUR_OF_DAY, (h + 1) % 24)
                        set(Calendar.MINUTE, 0)
                    } else {
                        set(Calendar.HOUR_OF_DAY, h)
                        set(Calendar.MINUTE, m)
                    }
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }
                return cal.timeInMillis
            }

            return mapOf(
                "fajr" to toMs(fajr),
                "dhuhr" to toMs(dhuhr),
                "asr" to toMs(asr),
                "maghrib" to toMs(sunset),
                "isha" to toMs(isha)
            )
        }

        private fun julianDay(y0: Int, m0: Int, d: Int): Double {
            var y = y0
            var m = m0
            if (m <= 2) {
                y -= 1
                m += 12
            }
            val a = floor(y / 100.0)
            val b = 2 - a + floor(a / 4.0)
            return floor(365.25 * (y + 4716)) + floor(30.6001 * (m + 1)) + d + b - 1524.5
        }

        private fun hourAngle(angle: Double, lat: Double, decl: Double): Double {
            val num = -sind(angle) - sind(lat) * sind(decl)
            val den = cosd(lat) * cosd(decl)
            val cosH = (num / den).coerceIn(-1.0, 1.0)
            return acosd(cosH)
        }

        private fun deg2rad(d: Double) = d * PI / 180.0
        private fun rad2deg(r: Double) = r * 180.0 / PI
        private fun sind(d: Double) = sin(deg2rad(d))
        private fun cosd(d: Double) = cos(deg2rad(d))
        private fun tand(d: Double) = tan(deg2rad(d))
        private fun asind(x: Double) = rad2deg(asin(x.coerceIn(-1.0, 1.0)))
        private fun acosd(x: Double) = rad2deg(acos(x.coerceIn(-1.0, 1.0)))
        private fun atan2d(y: Double, x: Double) = rad2deg(atan2(y, x))
        private fun acotd(x: Double) = rad2deg(atan(1.0 / x))
        private fun fixAngle(a: Double) = a - 360.0 * floor(a / 360.0)
        private fun fixHour(h: Double) = h - 24.0 * floor(h / 24.0)

        private fun scheduleExact(
            am: AlarmManager,
            triggerMs: Long,
            pi: PendingIntent,
            isAlarmClock: Boolean,
            context: Context
        ) {
            val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                am.canScheduleExactAlarms()
            } else {
                true
            }
            if (isAlarmClock && canExact) {
                val showIntent = PendingIntent.getActivity(
                    context,
                    9250,
                    Intent(context, MainActivity::class.java),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                runCatching {
                    am.setAlarmClock(AlarmManager.AlarmClockInfo(triggerMs, showIntent), pi)
                    return
                }
            }
            if (canExact) {
                runCatching {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMs, pi)
                    return
                }
            }
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMs, pi)
        }
    }
}
