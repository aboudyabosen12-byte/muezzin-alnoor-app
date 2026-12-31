package com.abdoehany.muezzin_alnoor

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val overlayChannelName = "com.abdoehany.muezzin_alnoor/overlay"
    private val azanChannelName = "com.abdoehany.muezzin_alnoor/azan"
    private val radioChannelName = "com.abdoehany.muezzin_alnoor/radio"
    private var azanChannel: MethodChannel? = null
    private var radioChannel: MethodChannel? = null
    private var azanStateReceiver: BroadcastReceiver? = null
    private var radioStateReceiver: BroadcastReceiver? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // قناة المؤذن الكامل وأصوات الأذان والتنبيه قبل الصلاة
        val azanCh = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, azanChannelName)
        azanChannel = azanCh
        azanCh.setMethodCallHandler { call, result ->
            when (call.method) {
                "scheduleAzans" -> {
                    val masterEnabled = call.argument<Boolean>("masterEnabled") ?: true
                    val defaultRaw = call.argument<String>("defaultRaw") ?: "azan_abdelbaset"
                    val defaultMuezzinName = call.argument<String>("defaultMuezzinName") ?: "الشيخ عبد الباسط عبد الصمد"
                    val fajrRaw = call.argument<String>("fajrRaw") ?: "azan_fajr_makkah"
                    val fajrMuezzinName = call.argument<String>("fajrMuezzinName") ?: "أذان الفجر — الحرم المكي"
                    val respectSilent = call.argument<Boolean>("respectSilent") ?: false
                    val fajrGradual = call.argument<Boolean>("fajrGradual") ?: true
                    val vibrate = call.argument<Boolean>("vibrate") ?: true
                    val showScreen = call.argument<Boolean>("showScreen") ?: true
                    val bgStyle = call.argument<String>("bgStyle") ?: "auto"
                    val volumePercent = (call.argument<Int>("volumePercent") ?: 100).coerceIn(50, 100)
                    val loudBoost = call.argument<Boolean>("loudBoost") ?: true
                    val preEnabled = call.argument<Boolean>("preEnabled") ?: true
                    val preMinutes = (call.argument<Int>("preMinutes") ?: 10).coerceIn(5, 30)
                    val preAzanToneId = call.argument<String>("preAzanToneId") ?: "pre_azan_tone_takbeer"
                    val lat = call.argument<Double>("lat") ?: 30.0444
                    val lng = call.argument<Double>("lng") ?: 31.2357
                    val fajrAngle = call.argument<Double>("fajrAngle") ?: 19.5
                    val ishaAngle = call.argument<Double>("ishaAngle") ?: 17.5
                    val cityName = call.argument<String>("cityName") ?: "القاهرة، مصر"
                    val offsetsJson = call.argument<String>("offsetsJson") ?: "{}"
                    val modesJson = call.argument<String>("modesJson") ?: "{}"
                    val scheduleJson = call.argument<String>("scheduleJson") ?: "[]"

                    val prefs = getSharedPreferences(AzanAlarmReceiver.PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit()
                        .putBoolean(AzanAlarmReceiver.KEY_MASTER_ENABLED, masterEnabled)
                        .putString(AzanAlarmReceiver.KEY_DEFAULT_RAW, defaultRaw)
                        .putString(AzanAlarmReceiver.KEY_DEFAULT_MUEZZIN_NAME, defaultMuezzinName)
                        .putString(AzanAlarmReceiver.KEY_FAJR_RAW, fajrRaw)
                        .putString(AzanAlarmReceiver.KEY_FAJR_MUEZZIN_NAME, fajrMuezzinName)
                        .putBoolean(AzanAlarmReceiver.KEY_RESPECT_SILENT, respectSilent)
                        .putBoolean(AzanAlarmReceiver.KEY_FAJR_GRADUAL, fajrGradual)
                        .putBoolean(AzanAlarmReceiver.KEY_VIBRATE, vibrate)
                        .putBoolean(AzanAlarmReceiver.KEY_SHOW_SCREEN, showScreen)
                        .putString(AzanAlarmReceiver.KEY_BG_STYLE, bgStyle)
                        .putInt(AzanAlarmReceiver.KEY_VOLUME_PERCENT, volumePercent)
                        .putBoolean(AzanAlarmReceiver.KEY_LOUD_BOOST, loudBoost)
                        .putBoolean(AzanAlarmReceiver.KEY_PRE_ENABLED, preEnabled)
                        .putInt(AzanAlarmReceiver.KEY_PRE_MINUTES, preMinutes)
                        .putString(AzanAlarmReceiver.KEY_PRE_AZAN_TONE, preAzanToneId)
                        .putString(AzanAlarmReceiver.KEY_LAT, lat.toString())
                        .putString(AzanAlarmReceiver.KEY_LNG, lng.toString())
                        .putString(AzanAlarmReceiver.KEY_FAJR_ANGLE, fajrAngle.toString())
                        .putString(AzanAlarmReceiver.KEY_ISHA_ANGLE, ishaAngle.toString())
                        .putString(AzanAlarmReceiver.KEY_CITY_NAME, cityName)
                        .putString(AzanAlarmReceiver.KEY_OFFSETS_JSON, offsetsJson)
                        .putString(AzanAlarmReceiver.KEY_MODES_JSON, modesJson)
                        .putString(AzanAlarmReceiver.KEY_SCHEDULE_JSON, scheduleJson)
                        .apply()

                    if (masterEnabled) {
                        AzanAlarmReceiver.scheduleFromJson(this, scheduleJson)
                    } else {
                        AzanAlarmReceiver.cancelAll(this)
                    }
                    result.success(true)
                }
                "previewAzan" -> {
                    val rawName = call.argument<String>("rawName") ?: "azan_abdelbaset"
                    val customPath = call.argument<String>("customPath")
                    val muezzinName = call.argument<String>("muezzinName") ?: "الشيخ عبد الباسط عبد الصمد"
                    val prayerName = call.argument<String>("prayerName") ?: "الظهر"
                    val prayerKey = call.argument<String>("prayerKey") ?: "dhuhr"
                    val openScreen = call.argument<Boolean>("openScreen") ?: false
                    val mode = call.argument<String>("mode") ?: "full"
                    val prefs = getSharedPreferences(AzanAlarmReceiver.PREFS_NAME, Context.MODE_PRIVATE)
                    val bgStyle = call.argument<String>("bgStyle")
                        ?: prefs.getString(AzanAlarmReceiver.KEY_BG_STYLE, "auto")
                        ?: "auto"
                    val volumePercent = (call.argument<Int>("volumePercent")
                        ?: prefs.getInt(AzanAlarmReceiver.KEY_VOLUME_PERCENT, 100)).coerceIn(50, 100)
                    val loudBoost = call.argument<Boolean>("loudBoost")
                        ?: prefs.getBoolean(AzanAlarmReceiver.KEY_LOUD_BOOST, true)

                    AzanPlaybackService.start(this) {
                        putExtra(AzanPlaybackService.EXTRA_PRAYER_KEY, prayerKey)
                        putExtra(AzanPlaybackService.EXTRA_PRAYER_NAME, prayerName)
                        putExtra(AzanPlaybackService.EXTRA_MUEZZIN_NAME, muezzinName)
                        putExtra(AzanPlaybackService.EXTRA_RAW_NAME, rawName)
                        if (!customPath.isNullOrBlank()) {
                            putExtra(AzanPlaybackService.EXTRA_CUSTOM_PATH, customPath)
                        }
                        putExtra(AzanPlaybackService.EXTRA_MODE, mode)
                        putExtra(AzanPlaybackService.EXTRA_SHOW_SCREEN, openScreen)
                        putExtra(AzanPlaybackService.EXTRA_BG_STYLE, bgStyle)
                        putExtra(AzanPlaybackService.EXTRA_VOLUME_PERCENT, volumePercent)
                        putExtra(AzanPlaybackService.EXTRA_LOUD_BOOST, loudBoost)
                        putExtra(AzanPlaybackService.EXTRA_IS_PREVIEW, true)
                        putExtra(AzanPlaybackService.EXTRA_VIBRATE, false)
                    }
                    result.success(true)
                }
                "previewPreAzanTone" -> {
                    val toneId = call.argument<String>("toneId") ?: "pre_azan_tone_takbeer"
                    AzanAlarmReceiver.previewPreAzanTone(this, toneId)
                    result.success(true)
                }
                "stopAzan" -> {
                    AzanPlaybackService.stop(this)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // قناة الراديو المباشر في الخلفية وإشعار التحكم الكامل
        val radioCh = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, radioChannelName)
        radioChannel = radioCh
        radioCh.setMethodCallHandler { call, result ->
            when (call.method) {
                "play" -> {
                    val id = call.argument<String>("id") ?: ""
                    val name = call.argument<String>("name") ?: ""
                    val subtitle = call.argument<String>("subtitle") ?: "بث مباشر ٢٤ ساعة"
                    val url = call.argument<String>("url") ?: ""
                    val playlistJson = call.argument<String>("playlistJson") ?: ""
                    val volume = (call.argument<Double>("volume") ?: 0.85).toFloat()
                    RadioPlaybackService.dispatch(this, RadioPlaybackService.ACTION_PLAY) {
                        putExtra(RadioPlaybackService.EXTRA_STATION_ID, id)
                        putExtra(RadioPlaybackService.EXTRA_STATION_NAME, name)
                        putExtra(RadioPlaybackService.EXTRA_STATION_SUBTITLE, subtitle)
                        putExtra(RadioPlaybackService.EXTRA_STATION_URL, url)
                        putExtra(RadioPlaybackService.EXTRA_PLAYLIST_JSON, playlistJson)
                        putExtra(RadioPlaybackService.EXTRA_VOLUME, volume)
                    }
                    result.success(true)
                }
                "toggle" -> {
                    RadioPlaybackService.dispatch(this, RadioPlaybackService.ACTION_TOGGLE)
                    result.success(true)
                }
                "pause" -> {
                    RadioPlaybackService.dispatch(this, RadioPlaybackService.ACTION_PAUSE)
                    result.success(true)
                }
                "next" -> {
                    RadioPlaybackService.dispatch(this, RadioPlaybackService.ACTION_NEXT)
                    result.success(true)
                }
                "prev" -> {
                    RadioPlaybackService.dispatch(this, RadioPlaybackService.ACTION_PREV)
                    result.success(true)
                }
                "stop" -> {
                    RadioPlaybackService.dispatch(this, RadioPlaybackService.ACTION_STOP)
                    result.success(true)
                }
                "setVolume" -> {
                    val volume = (call.argument<Double>("volume") ?: 0.85).toFloat()
                    RadioPlaybackService.dispatch(this, RadioPlaybackService.ACTION_SET_VOLUME) {
                        putExtra(RadioPlaybackService.EXTRA_VOLUME, volume)
                    }
                    result.success(true)
                }
                "updatePlaylist" -> {
                    val playlistJson = call.argument<String>("playlistJson") ?: "[]"
                    RadioPlaybackService.dispatch(this, RadioPlaybackService.ACTION_UPDATE_PLAYLIST) {
                        putExtra(RadioPlaybackService.EXTRA_PLAYLIST_JSON, playlistJson)
                    }
                    result.success(true)
                }
                "getState" -> {
                    result.success(RadioPlaybackService.latestState)
                }
                else -> result.notImplemented()
            }
        }

        // استقبال تغيّر حالة الأذان لإيقاف الراديو تلقائياً في Flutter
        if (azanStateReceiver == null) {
            azanStateReceiver = object : BroadcastReceiver() {
                override fun onReceive(context: Context?, intent: Intent?) {
                    val playing = intent?.getBooleanExtra(AzanPlaybackService.EXTRA_PLAYING, false) ?: false
                    val prayerName = intent?.getStringExtra(AzanPlaybackService.EXTRA_PRAYER_NAME) ?: ""
                    azanChannel?.invokeMethod("onAzanState", mapOf("playing" to playing, "prayerName" to prayerName))
                }
            }
            ContextCompat.registerReceiver(
                this,
                azanStateReceiver,
                IntentFilter(AzanPlaybackService.ACTION_AZAN_STATE),
                ContextCompat.RECEIVER_NOT_EXPORTED
            )
        }

        // استقبال تغيّر حالة خدمة الراديو لمزامنة الواجهة مع أزرار الإشعار
        if (radioStateReceiver == null) {
            radioStateReceiver = object : BroadcastReceiver() {
                override fun onReceive(context: Context?, intent: Intent?) {
                    if (intent == null) return
                    val state = mapOf(
                        "active" to intent.getBooleanExtra("active", false),
                        "playing" to intent.getBooleanExtra("playing", false),
                        "buffering" to intent.getBooleanExtra("buffering", false),
                        "stationId" to (intent.getStringExtra("stationId") ?: ""),
                        "stationName" to (intent.getStringExtra("stationName") ?: ""),
                        "stationSubtitle" to (intent.getStringExtra("stationSubtitle") ?: ""),
                        "stationUrl" to (intent.getStringExtra("stationUrl") ?: ""),
                        "volume" to intent.getFloatExtra("volume", 0.85f).toDouble(),
                        "error" to (intent.getStringExtra("error") ?: "")
                    )
                    radioChannel?.invokeMethod("onRadioState", state)
                }
            }
            ContextCompat.registerReceiver(
                this,
                radioStateReceiver,
                IntentFilter(RadioPlaybackService.ACTION_RADIO_STATE),
                ContextCompat.RECEIVER_NOT_EXPORTED
            )
        }

        // قناة الأذكار العائمة والنغمات المخصصة وشاشة القفل
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, overlayChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "areNotificationsEnabled" -> {
                        result.success(DhikrAlertNotifier.areNotificationsEnabled(this))
                    }
                    "requestNotificationsPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 1007)
                        }
                        result.success(DhikrAlertNotifier.areNotificationsEnabled(this))
                    }
                    "openNotificationSettings" -> {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.parse("package:$packageName")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                        }
                        runCatching { startActivity(intent) }
                        result.success(true)
                    }
                    "canDrawOverlays" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            Settings.canDrawOverlays(this)
                        } else true
                        result.success(allowed)
                    }
                    "requestOverlayPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName")
                            ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                            runCatching { startActivity(intent) }
                        }
                        result.success(true)
                    }
                    "canUseFullScreenIntent" -> {
                        result.success(DhikrAlertNotifier.canUseFullScreenIntent(this))
                    }
                    "requestFullScreenIntentPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                Uri.parse("package:$packageName")
                            ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                            runCatching { startActivity(intent) }.onFailure {
                                runCatching {
                                    startActivity(
                                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                            putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                        }
                                    )
                                }
                            }
                        }
                        result.success(true)
                    }
                    "isIgnoringBatteryOptimizations" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                        val ok = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            pm.isIgnoringBatteryOptimizations(packageName)
                        } else true
                        result.success(ok)
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            val intent = Intent(
                                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                Uri.parse("package:$packageName")
                            ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                            runCatching { startActivity(intent) }.onFailure {
                                runCatching {
                                    startActivity(
                                        Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                        }
                                    )
                                }
                            }
                        }
                        result.success(true)
                    }
                    "canScheduleExactAlarms" -> {
                        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                        val ok = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            am.canScheduleExactAlarms()
                        } else true
                        result.success(ok)
                    }
                    "requestExactAlarmPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val intent = Intent(
                                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                Uri.parse("package:$packageName")
                            ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                            runCatching { startActivity(intent) }
                        }
                        result.success(true)
                    }
                    "previewDhikrTone" -> {
                        val toneId = call.argument<String>("toneId") ?: "breeze"
                        DhikrAlertNotifier.previewTone(this, toneId)
                        result.success(true)
                    }
                    "showOverlayNow" -> {
                        val text = call.argument<String>("text")
                            ?: DhikrAlertNotifier.pickRandomDhikr(this)
                        val prefs = getSharedPreferences(DhikrAlertNotifier.PREFS_NAME, Context.MODE_PRIVATE)
                        if (prefs.getBoolean(DhikrAlertNotifier.KEY_ALSO_SHOW_NOTIFICATION, true)) {
                            DhikrAlertNotifier.postPublicNotification(
                                context = this,
                                dhikrText = text,
                                sound = prefs.getBoolean(DhikrAlertNotifier.KEY_SOUND, true),
                                vibrate = prefs.getBoolean(DhikrAlertNotifier.KEY_VIBRATE, true),
                                toneId = prefs.getString(DhikrAlertNotifier.KEY_TONE_ID, "breeze") ?: "breeze",
                                withFullScreenIntent = false
                            )
                        }
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)) {
                            DhikrAlertNotifier.launchOverlay(
                                this,
                                text,
                                playFeedback = !prefs.getBoolean(DhikrAlertNotifier.KEY_ALSO_SHOW_NOTIFICATION, true)
                            )
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    "showOverlayDelayed" -> {
                        val seconds = call.argument<Int>("seconds") ?: 3
                        val text = call.argument<String>("text")
                            ?: DhikrAlertNotifier.pickRandomDhikr(this)
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)) {
                            DhikrOverlayAlarmReceiver.scheduleDelayedTest(this, seconds, text, forceLockScreen = false)
                            val prefs = getSharedPreferences(DhikrAlertNotifier.PREFS_NAME, Context.MODE_PRIVATE)
                            if (prefs.getBoolean(DhikrAlertNotifier.KEY_KEEP_ALIVE, true)) {
                                DhikrOverlayKeepAliveService.start(this, delayTestSeconds = seconds, forceLockScreen = false, testText = text)
                            }
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    "showLockScreenDelayed" -> {
                        val seconds = call.argument<Int>("seconds") ?: 5
                        val text = call.argument<String>("text")
                            ?: DhikrAlertNotifier.pickRandomDhikr(this)
                        DhikrOverlayAlarmReceiver.scheduleDelayedTest(this, seconds, text, forceLockScreen = true)
                        val prefs = getSharedPreferences(DhikrAlertNotifier.PREFS_NAME, Context.MODE_PRIVATE)
                        if (prefs.getBoolean(DhikrAlertNotifier.KEY_KEEP_ALIVE, true)) {
                            DhikrOverlayKeepAliveService.start(this, delayTestSeconds = seconds, forceLockScreen = true, testText = text)
                        }
                        result.success(true)
                    }
                    "setKeepAliveEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        val prefs = getSharedPreferences(DhikrAlertNotifier.PREFS_NAME, Context.MODE_PRIVATE)
                        prefs.edit().putBoolean(DhikrAlertNotifier.KEY_KEEP_ALIVE, enabled).apply()
                        val masterEnabled = prefs.getBoolean(DhikrAlertNotifier.KEY_ENABLED, true)
                        if (enabled && masterEnabled) DhikrOverlayKeepAliveService.start(this)
                        else DhikrOverlayKeepAliveService.stop(this)
                        result.success(true)
                    }
                    "isKeepAliveEnabled" -> {
                        val prefs = getSharedPreferences(DhikrAlertNotifier.PREFS_NAME, Context.MODE_PRIVATE)
                        result.success(prefs.getBoolean(DhikrAlertNotifier.KEY_KEEP_ALIVE, true))
                    }
                    "setLockScreenEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        val prefs = getSharedPreferences(DhikrAlertNotifier.PREFS_NAME, Context.MODE_PRIVATE)
                        prefs.edit().putBoolean(DhikrAlertNotifier.KEY_LOCK_SCREEN_ENABLED, enabled).apply()
                        result.success(true)
                    }
                    "isLockScreenEnabled" -> {
                        val prefs = getSharedPreferences(DhikrAlertNotifier.PREFS_NAME, Context.MODE_PRIVATE)
                        result.success(prefs.getBoolean(DhikrAlertNotifier.KEY_LOCK_SCREEN_ENABLED, true))
                    }
                    "scheduleOverlayAlerts" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        val interval = call.argument<Int>("intervalMinutes") ?: 15
                        val quietEnabled = call.argument<Boolean>("quietEnabled") ?: true
                        val quietStart = call.argument<Int>("quietStart") ?: 23
                        val quietEnd = call.argument<Int>("quietEnd") ?: 5
                        val sound = call.argument<Boolean>("sound") ?: true
                        val vibrate = call.argument<Boolean>("vibrate") ?: true
                        val lockScreenEnabled = call.argument<Boolean>("lockScreenEnabled") ?: true
                        val alsoShowNotification = call.argument<Boolean>("alsoShowNotification") ?: true
                        val toneId = call.argument<String>("toneId") ?: "breeze"
                        val overlayStyle = call.argument<String>("overlayStyle") ?: "emerald"
                        val overlayPosition = call.argument<String>("overlayPosition") ?: "top"
                        val overlayDurationSec = call.argument<Int>("overlayDurationSec") ?: 14
                        val overlayFontSize = call.argument<String>("overlayFontSize") ?: "medium"
                        val dhikrs = call.argument<List<String>>("dhikrs") ?: emptyList()

                        val prefs = getSharedPreferences(DhikrAlertNotifier.PREFS_NAME, Context.MODE_PRIVATE)
                        val keepAlive = prefs.getBoolean(DhikrAlertNotifier.KEY_KEEP_ALIVE, true)
                        prefs.edit()
                            .putBoolean(DhikrAlertNotifier.KEY_ENABLED, enabled)
                            .putInt(DhikrAlertNotifier.KEY_INTERVAL, interval)
                            .putBoolean(DhikrAlertNotifier.KEY_QUIET_ENABLED, quietEnabled)
                            .putInt(DhikrAlertNotifier.KEY_QUIET_START, quietStart)
                            .putInt(DhikrAlertNotifier.KEY_QUIET_END, quietEnd)
                            .putBoolean(DhikrAlertNotifier.KEY_SOUND, sound)
                            .putBoolean(DhikrAlertNotifier.KEY_VIBRATE, vibrate)
                            .putBoolean(DhikrAlertNotifier.KEY_LOCK_SCREEN_ENABLED, lockScreenEnabled)
                            .putBoolean(DhikrAlertNotifier.KEY_ALSO_SHOW_NOTIFICATION, alsoShowNotification)
                            .putString(DhikrAlertNotifier.KEY_TONE_ID, toneId)
                            .putString(DhikrAlertNotifier.KEY_OVERLAY_STYLE, overlayStyle)
                            .putString(DhikrAlertNotifier.KEY_OVERLAY_POSITION, overlayPosition)
                            .putInt(DhikrAlertNotifier.KEY_OVERLAY_DURATION_SEC, overlayDurationSec)
                            .putString(DhikrAlertNotifier.KEY_OVERLAY_FONT_SIZE, overlayFontSize)
                            .putStringSet(DhikrAlertNotifier.KEY_DHIKRS, dhikrs.toSet())
                            .apply()

                        if (enabled) {
                            DhikrOverlayAlarmReceiver.scheduleNext(this, interval)
                            if (keepAlive) DhikrOverlayKeepAliveService.start(this)
                        } else {
                            DhikrOverlayAlarmReceiver.cancel(this)
                            DhikrOverlayKeepAliveService.stop(this)
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        azanStateReceiver?.let {
            runCatching { unregisterReceiver(it) }
        }
        azanStateReceiver = null
        radioStateReceiver?.let {
            runCatching { unregisterReceiver(it) }
        }
        radioStateReceiver = null
        super.onDestroy()
    }
}
