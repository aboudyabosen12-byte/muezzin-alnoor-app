package com.abdoehany.muezzin_alnoor

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.audiofx.LoudnessEnhancer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import java.io.File
import kotlin.math.roundToInt

/**
 * خدمة تشغيل الأذان الكامل في الخلفية — تطبيق «المؤذن» v3.0.0
 * - ربط صريح ومباشر بكل ملفات R.raw.* الـ ١٩ لضمان عمل جميع أصوات المؤذنين أوفلاين ١٠٠٪
 * - تعزيز صوت الأذان (STREAM_ALARM + LoudnessEnhancer) مع استعادة مستوى الصوت بعد الانتهاء
 * - تركيز صوتي حصري لإيقاف الراديو أو أي صوت آخر تلقائياً لحظة الأذان
 */
class AzanPlaybackService : Service() {

    private var mediaPlayer: MediaPlayer? = null
    private var loudnessEnhancer: LoudnessEnhancer? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var focusRequest: AudioFocusRequest? = null
    private var originalAlarmVolume: Int? = null
    private val handler = Handler(Looper.getMainLooper())
    private var rampStep = 0
    private var isPreview = false

    private val volumeRampRunnable = object : Runnable {
        override fun run() {
            val mp = mediaPlayer ?: return
            rampStep++
            val fraction = (rampStep / 10f).coerceIn(0.25f, 1.0f)
            runCatching { mp.setVolume(fraction, fraction) }
            if (rampStep < 10) {
                handler.postDelayed(this, 1000L)
            }
        }
    }

    private val alarmFocusListener = AudioManager.OnAudioFocusChangeListener { }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopAzanAndFinish()
            return START_NOT_STICKY
        }

        val prefs = getSharedPreferences(AzanAlarmReceiver.PREFS_NAME, Context.MODE_PRIVATE)
        val prayerKey = intent?.getStringExtra(EXTRA_PRAYER_KEY) ?: "dhuhr"
        val prayerName = intent?.getStringExtra(EXTRA_PRAYER_NAME) ?: "الظهر"
        val prayerTime = intent?.getStringExtra(EXTRA_PRAYER_TIME) ?: ""
        val cityName = intent?.getStringExtra(EXTRA_CITY_NAME) ?: "القاهرة"
        val muezzinName = intent?.getStringExtra(EXTRA_MUEZZIN_NAME) ?: "الشيخ عبد الباسط عبد الصمد"
        val rawName = intent?.getStringExtra(EXTRA_RAW_NAME) ?: "azan_abdelbaset"
        val customPath = intent?.getStringExtra(EXTRA_CUSTOM_PATH)
        val mode = intent?.getStringExtra(EXTRA_MODE) ?: "full"
        val respectSilent = intent?.getBooleanExtra(EXTRA_RESPECT_SILENT, false) ?: false
        val gradualVolume = intent?.getBooleanExtra(EXTRA_GRADUAL_VOLUME, false) ?: false
        val vibrateEnabled = intent?.getBooleanExtra(EXTRA_VIBRATE, true) ?: true
        val showScreen = intent?.getBooleanExtra(EXTRA_SHOW_SCREEN, true) ?: true
        val volumePercent = (if (intent?.hasExtra(EXTRA_VOLUME_PERCENT) == true) {
            intent.getIntExtra(EXTRA_VOLUME_PERCENT, 100)
        } else {
            prefs.getInt(AzanAlarmReceiver.KEY_VOLUME_PERCENT, 100)
        }).coerceIn(50, 100)
        val loudBoost = if (intent?.hasExtra(EXTRA_LOUD_BOOST) == true) {
            intent.getBooleanExtra(EXTRA_LOUD_BOOST, true)
        } else {
            prefs.getBoolean(AzanAlarmReceiver.KEY_LOUD_BOOST, true)
        }
        val bgStyle = intent?.getStringExtra(EXTRA_BG_STYLE)
            ?: prefs.getString(AzanAlarmReceiver.KEY_BG_STYLE, "auto")
            ?: "auto"
        isPreview = intent?.getBooleanExtra(EXTRA_IS_PREVIEW, false) ?: false

        // إبلاغ خدمة الراديو والتطبيق بإيقاف الراديو فوراً عند بدء الأذان
        sendBroadcast(Intent(ACTION_AZAN_STATE).apply {
            setPackage(packageName)
            putExtra(EXTRA_PLAYING, true)
            putExtra(EXTRA_PRAYER_NAME, prayerName)
        })

        ensureChannel()
        val notif = buildAzanNotification(prayerKey, prayerName, prayerTime, cityName, muezzinName, bgStyle)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(NOTIF_ID, notif)
        }

        if (vibrateEnabled && mode != "silent") {
            triggerAzanVibration()
        }

        if (showScreen) {
            val screenIntent = Intent(this, AzanScreenActivity::class.java).apply {
                putExtra(EXTRA_PRAYER_KEY, prayerKey)
                putExtra(EXTRA_PRAYER_NAME, prayerName)
                putExtra(EXTRA_PRAYER_TIME, prayerTime)
                putExtra(EXTRA_CITY_NAME, cityName)
                putExtra(EXTRA_MUEZZIN_NAME, muezzinName)
                putExtra(EXTRA_BG_STYLE, bgStyle)
                putExtra(EXTRA_IS_PREVIEW, isPreview)
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_NO_USER_ACTION
                )
            }
            runCatching { startActivity(screenIntent) }
        }

        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val isPhoneSilent = audioManager.ringerMode != AudioManager.RINGER_MODE_NORMAL
        val shouldPlayAudio = (mode == "full" || mode == "short") && !(respectSilent && isPhoneSilent && !isPreview)

        if (!shouldPlayAudio) {
            handler.postDelayed({ stopAzanAndFinish() }, 6_000L)
            return START_NOT_STICKY
        }

        acquireWakeLock()
        boostAlarmStream(audioManager, volumePercent)
        requestAlarmAudioFocus(audioManager)
        playAudio(
            rawName = if (mode == "short") "azan_pre_alert" else rawName,
            customPath = if (mode == "short") null else customPath,
            gradual = gradualVolume && mode == "full" && !isPreview,
            loudBoost = loudBoost
        )
        return START_NOT_STICKY
    }

    private fun boostAlarmStream(audioManager: AudioManager, volumePercent: Int) {
        runCatching {
            val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            if (maxVol <= 0) return
            if (originalAlarmVolume == null) {
                originalAlarmVolume = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
            }
            val target = (maxVol * volumePercent / 100f).roundToInt().coerceIn(1, maxVol)
            audioManager.setStreamVolume(AudioManager.STREAM_ALARM, target, 0)
        }
    }

    private fun restoreAlarmStream() {
        val saved = originalAlarmVolume ?: return
        originalAlarmVolume = null
        runCatching {
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            audioManager.setStreamVolume(AudioManager.STREAM_ALARM, saved, 0)
        }
    }

    private fun requestAlarmAudioFocus(audioManager: AudioManager) {
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE)
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                            .build()
                    )
                    .setOnAudioFocusChangeListener(alarmFocusListener, handler)
                    .build()
                focusRequest = req
                audioManager.requestAudioFocus(req)
            } else {
                @Suppress("DEPRECATION")
                audioManager.requestAudioFocus(
                    alarmFocusListener,
                    AudioManager.STREAM_ALARM,
                    AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE
                )
            }
        }
    }

    private fun abandonAlarmAudioFocus() {
        runCatching {
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                focusRequest?.let { audioManager.abandonAudioFocusRequest(it) }
                focusRequest = null
            } else {
                @Suppress("DEPRECATION")
                audioManager.abandonAudioFocus(alarmFocusListener)
            }
        }
    }

    private fun attachLoudnessBoost(player: MediaPlayer, enabled: Boolean) {
        runCatching {
            loudnessEnhancer?.release()
            loudnessEnhancer = null
        }
        if (!enabled) return
        runCatching {
            loudnessEnhancer = LoudnessEnhancer(player.audioSessionId).apply {
                setTargetGain(700) // +7 dB تعزيز نقي وواضح لصوت الأذان
                setEnabled(true)
            }
        }
    }

    private fun playAudio(rawName: String, customPath: String?, gradual: Boolean, loudBoost: Boolean) {
        releasePlayer()
        handler.removeCallbacks(volumeRampRunnable)

        val player = MediaPlayer()
        mediaPlayer = player

        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
        player.setAudioAttributes(attrs)
        player.setWakeMode(this, PowerManager.PARTIAL_WAKE_LOCK)

        val ok = runCatching {
            val customFile = customPath?.takeIf { it.isNotBlank() }?.let { File(it) }
            if (customFile != null && customFile.exists() && customFile.length() > 10_000) {
                player.setDataSource(customFile.absolutePath)
            } else {
                val resId = resolveRawResId(rawName)
                val afd = resources.openRawResourceFd(resId)
                if (afd != null) {
                    player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                    afd.close()
                } else {
                    val uri = Uri.parse("android.resource://$packageName/$resId")
                    player.setDataSource(this, uri)
                }
            }
            player.setOnCompletionListener { stopAzanAndFinish() }
            player.setOnErrorListener { _, _, _ ->
                stopAzanAndFinish()
                true
            }
            player.prepare()
            attachLoudnessBoost(player, loudBoost)
            if (gradual) {
                rampStep = 1
                player.setVolume(0.25f, 0.25f)
                handler.postDelayed(volumeRampRunnable, 1000L)
            } else {
                player.setVolume(1.0f, 1.0f)
            }
            player.start()
            true
        }.getOrDefault(false)

        if (!ok) {
            runCatching {
                player.reset()
                player.setAudioAttributes(attrs)
                val resId = resolveRawResId(rawName)
                val uri = Uri.parse("android.resource://$packageName/$resId")
                player.setDataSource(this, uri)
                player.setOnCompletionListener { stopAzanAndFinish() }
                player.prepare()
                attachLoudnessBoost(player, loudBoost)
                player.setVolume(1.0f, 1.0f)
                player.start()
            }.onFailure {
                runCatching {
                    player.reset()
                    player.setAudioAttributes(attrs)
                    val fallbackUri = Uri.parse("android.resource://$packageName/${R.raw.azan_abdelbaset}")
                    player.setDataSource(this, fallbackUri)
                    player.setOnCompletionListener { stopAzanAndFinish() }
                    player.prepare()
                    attachLoudnessBoost(player, loudBoost)
                    player.start()
                }.onFailure {
                    stopAzanAndFinish()
                }
            }
        }
    }

    /**
     * ربط مباشر وصريح بكل ملفات الأذان الـ ١٩ ونغمات ما قبل الأذان داخل res/raw
     * يمنع R8 / shrinkResources من حذف أي ملف صوتي نهائياً
     */
    private fun resolveRawResId(name: String): Int {
        return when (name.replace(".mp3", "").replace(".wav", "").trim().lowercase()) {
            "azan_abdelbaset", "abdelbaset" -> R.raw.azan_abdelbaset
            "azan_minshawi", "minshawi" -> R.raw.azan_minshawi
            "azan_makkah", "makkah" -> R.raw.azan_makkah
            "azan_madinah", "madinah" -> R.raw.azan_madinah
            "azan_afasy", "afasy" -> R.raw.azan_afasy
            "azan_qatami", "qatami" -> R.raw.azan_qatami
            "azan_aqsa", "aqsa" -> R.raw.azan_aqsa
            "azan_mustafa_ismail", "mustafa_ismail" -> R.raw.azan_mustafa_ismail
            "azan_nuinaa", "nuinaa" -> R.raw.azan_nuinaa
            "azan_hadrawi", "hadrawi" -> R.raw.azan_hadrawi
            "azan_naqshbandi", "naqshbandi" -> R.raw.azan_naqshbandi
            "azan_naif_feda", "naif_feda" -> R.raw.azan_naif_feda
            "azan_raml", "raml" -> R.raw.azan_raml
            "azan_albani", "albani" -> R.raw.azan_albani
            "azan_fajr_makkah", "fajr_makkah" -> R.raw.azan_fajr_makkah
            "azan_fajr_cairo", "fajr_cairo" -> R.raw.azan_fajr_cairo
            "azan_fajr_madinah", "fajr_madinah" -> R.raw.azan_fajr_madinah
            "azan_fajr_kuwait", "fajr_kuwait" -> R.raw.azan_fajr_kuwait
            "azan_fajr_algeria", "fajr_algeria" -> R.raw.azan_fajr_algeria
            "azan_pre_alert", "pre_alert" -> R.raw.azan_pre_alert
            "pre_azan_tone_takbeer", "takbeer" -> R.raw.pre_azan_tone_takbeer
            "pre_azan_tone_chime", "chime" -> R.raw.pre_azan_tone_chime
            "pre_azan_tone_dawn", "dawn" -> R.raw.pre_azan_tone_dawn
            "pre_azan_tone_soft", "soft" -> R.raw.pre_azan_tone_soft
            else -> R.raw.azan_abdelbaset
        }
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                val ch = NotificationChannel(
                    CHANNEL_ID,
                    "الأذان الكامل ومواقيت الصلاة",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "تشغيل الأذان في موعد كل صلاة وعرض شاشة الأذان"
                    setSound(null, null)
                    enableVibration(false)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                    setBypassDnd(true)
                }
                nm.createNotificationChannel(ch)
            }
        }
    }

    private fun buildAzanNotification(
        prayerKey: String,
        prayerName: String,
        prayerTime: String,
        cityName: String,
        muezzinName: String,
        bgStyle: String
    ): Notification {
        val stopIntent = Intent(this, AzanPlaybackService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPi = PendingIntent.getService(
            this,
            9101,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val openIntent = Intent(this, AzanScreenActivity::class.java).apply {
            putExtra(EXTRA_PRAYER_KEY, prayerKey)
            putExtra(EXTRA_PRAYER_NAME, prayerName)
            putExtra(EXTRA_PRAYER_TIME, prayerTime)
            putExtra(EXTRA_CITY_NAME, cityName)
            putExtra(EXTRA_MUEZZIN_NAME, muezzinName)
            putExtra(EXTRA_BG_STYLE, bgStyle)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val openPi = PendingIntent.getActivity(
            this,
            9102,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(if (isPreview) "۞ معاينة أذان $prayerName" else "۞ حان الآن موعد أذان $prayerName")
            .setContentText("$muezzinName${if (prayerTime.isNotBlank()) " • $prayerTime" else ""}")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setContentIntent(openPi)
            .setFullScreenIntent(openPi, !isPreview)
            .addAction(0, "■ إيقاف الأذان", stopPi)
            .build()
    }

    private fun triggerAzanVibration() {
        runCatching {
            val pattern = longArrayOf(0, 350, 180, 350, 180, 450)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator.vibrate(VibrationEffect.createWaveform(pattern, -1))
            } else {
                @Suppress("DEPRECATION")
                val v = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    v.vibrate(VibrationEffect.createWaveform(pattern, -1))
                } else {
                    @Suppress("DEPRECATION")
                    v.vibrate(pattern, -1)
                }
            }
        }
    }

    private fun acquireWakeLock() {
        runCatching {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            if (wakeLock?.isHeld != true) {
                wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "muezzin:azan_playback").apply {
                    setReferenceCounted(false)
                    acquire(4 * 60_000L)
                }
            }
        }
    }

    private fun releasePlayer() {
        runCatching {
            loudnessEnhancer?.release()
        }
        loudnessEnhancer = null
        runCatching {
            mediaPlayer?.stop()
        }
        runCatching {
            mediaPlayer?.release()
        }
        mediaPlayer = null
    }

    private fun stopAzanAndFinish() {
        handler.removeCallbacksAndMessages(null)
        releasePlayer()
        abandonAlarmAudioFocus()
        restoreAlarmStream()
        runCatching {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        }
        wakeLock = null

        sendBroadcast(Intent(ACTION_AZAN_STATE).apply {
            setPackage(packageName)
            putExtra(EXTRA_PLAYING, false)
        })
        runCatching {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(NOTIF_ID)
        }
        runCatching { stopForeground(STOP_FOREGROUND_REMOVE) }
        stopSelf()
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        releasePlayer()
        abandonAlarmAudioFocus()
        restoreAlarmStream()
        runCatching {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        }
        wakeLock = null
        super.onDestroy()
    }

    companion object {
        const val CHANNEL_ID = "muezzin_azan_alarm_channel"
        private const val NOTIF_ID = 9100
        const val ACTION_STOP = "com.abdoehany.muezzin_alnoor.STOP_AZAN"
        const val ACTION_AZAN_STATE = "com.abdoehany.muezzin_alnoor.AZAN_STATE"
        const val EXTRA_PLAYING = "extra_playing"
        const val EXTRA_PRAYER_KEY = "extra_prayer_key"
        const val EXTRA_PRAYER_NAME = "extra_prayer_name"
        const val EXTRA_PRAYER_TIME = "extra_prayer_time"
        const val EXTRA_CITY_NAME = "extra_city_name"
        const val EXTRA_MUEZZIN_NAME = "extra_muezzin_name"
        const val EXTRA_RAW_NAME = "extra_raw_name"
        const val EXTRA_CUSTOM_PATH = "extra_custom_path"
        const val EXTRA_MODE = "extra_mode"
        const val EXTRA_RESPECT_SILENT = "extra_respect_silent"
        const val EXTRA_GRADUAL_VOLUME = "extra_gradual_volume"
        const val EXTRA_VIBRATE = "extra_vibrate"
        const val EXTRA_SHOW_SCREEN = "extra_show_screen"
        const val EXTRA_IS_PREVIEW = "extra_is_preview"
        const val EXTRA_BG_STYLE = "extra_bg_style"
        const val EXTRA_VOLUME_PERCENT = "extra_volume_percent"
        const val EXTRA_LOUD_BOOST = "extra_loud_boost"

        fun start(context: Context, intentExtras: Intent.() -> Unit) {
            val intent = Intent(context, AzanPlaybackService::class.java).apply(intentExtras)
            runCatching {
                ContextCompat.startForegroundService(context, intent)
            }
        }

        fun stop(context: Context) {
            runCatching {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.cancel(NOTIF_ID)
            }
            runCatching {
                context.stopService(Intent(context, AzanPlaybackService::class.java))
            }
            runCatching {
                context.sendBroadcast(Intent(ACTION_AZAN_STATE).apply {
                    setPackage(context.packageName)
                    putExtra(EXTRA_PLAYING, false)
                })
            }
        }
    }
}
