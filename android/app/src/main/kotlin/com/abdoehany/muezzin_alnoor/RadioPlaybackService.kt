package com.abdoehany.muezzin_alnoor

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject

/**
 * خدمة البث الإذاعي المباشر في الخلفية — تطبيق «المؤذن»
 * - تستمر في العمل حتى بعد الخروج من التطبيق أو إطفاء الشاشة
 * - إشعار تحكم كامل: السابق • تشغيل/إيقاف مؤقت • التالي • إغلاق
 * - إعادة اتصال تلقائية عند انقطاع شبكة الجوال (3G/4G/5G)
 * - تتوقف مؤقتاً وتلقائياً لحظة بدء الأذان
 */
class RadioPlaybackService : Service() {

    data class StationItem(
        val id: String,
        val name: String,
        val subtitle: String,
        val url: String
    )

    private var mediaPlayer: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var wifiLock: WifiManager.WifiLock? = null
    private var focusRequest: AudioFocusRequest? = null
    private var azanReceiver: BroadcastReceiver? = null
    private val handler = Handler(Looper.getMainLooper())

    private var playlist: List<StationItem> = emptyList()
    private var currentIndex: Int = 0
    private var currentStation: StationItem? = null
    private var volume: Float = 0.85f
    private var isPlaying: Boolean = false
    private var isBuffering: Boolean = false
    private var isActive: Boolean = false
    private var userWantsPlay: Boolean = false
    private var retryCount: Int = 0
    private var lastError: String? = null
    private var pausedByFocusLoss: Boolean = false

    private val reconnectRunnable = Runnable {
        if (userWantsPlay && currentStation != null) {
            startStream(currentStation!!)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        loadStateFromPrefs()
        ensureChannel()
        registerAzanListener()
    }

    private fun registerAzanListener() {
        if (azanReceiver != null) return
        azanReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                val azanPlaying = intent?.getBooleanExtra(AzanPlaybackService.EXTRA_PLAYING, false) ?: false
                if (azanPlaying && (isPlaying || isBuffering)) {
                    pausePlayback(clearError = true)
                }
            }
        }
        ContextCompat.registerReceiver(
            this,
            azanReceiver,
            IntentFilter(AzanPlaybackService.ACTION_AZAN_STATE),
            ContextCompat.RECEIVER_NOT_EXPORTED
        )
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action ?: ACTION_TOGGLE
        loadStateFromPrefsIfNeeded()

        when (action) {
            ACTION_PLAY -> {
                intent?.getStringExtra(EXTRA_PLAYLIST_JSON)?.takeIf { it.isNotBlank() }?.let {
                    saveAndParsePlaylist(it)
                }
                val id = intent?.getStringExtra(EXTRA_STATION_ID)
                val name = intent?.getStringExtra(EXTRA_STATION_NAME)
                val subtitle = intent?.getStringExtra(EXTRA_STATION_SUBTITLE) ?: "بث مباشر ٢٤ ساعة"
                val url = intent?.getStringExtra(EXTRA_STATION_URL)
                if (intent?.hasExtra(EXTRA_VOLUME) == true) {
                    volume = intent.getFloatExtra(EXTRA_VOLUME, volume).coerceIn(0f, 1f)
                    saveVolume(volume)
                }
                if (!url.isNullOrBlank() && !name.isNullOrBlank()) {
                    val item = StationItem(
                        id = id ?: url,
                        name = name,
                        subtitle = subtitle,
                        url = url
                    )
                    val found = playlist.indexOfFirst { it.id == item.id || it.url == item.url }
                    if (found >= 0) currentIndex = found
                    playStation(item)
                } else {
                    val target = currentStation ?: playlist.firstOrNull()
                    if (target != null) playStation(target) else stopCompletely()
                }
            }
            ACTION_TOGGLE -> {
                if (isPlaying || isBuffering) {
                    pausePlayback(clearError = true)
                } else {
                    val target = currentStation ?: playlist.getOrNull(currentIndex) ?: playlist.firstOrNull()
                    if (target != null) playStation(target) else stopCompletely()
                }
            }
            ACTION_PAUSE -> pausePlayback(clearError = true)
            ACTION_NEXT -> {
                if (playlist.isEmpty()) {
                    stopCompletely()
                } else {
                    val idx = if (currentStation == null) -1 else playlist.indexOfFirst { it.id == currentStation!!.id }
                    currentIndex = (idx + 1) % playlist.size
                    playStation(playlist[currentIndex])
                }
            }
            ACTION_PREV -> {
                if (playlist.isEmpty()) {
                    stopCompletely()
                } else {
                    val idx = if (currentStation == null) 0 else playlist.indexOfFirst { it.id == currentStation!!.id }
                    currentIndex = (idx - 1 + playlist.size) % playlist.size
                    playStation(playlist[currentIndex])
                }
            }
            ACTION_STOP -> stopCompletely()
            ACTION_SET_VOLUME -> {
                volume = intent?.getFloatExtra(EXTRA_VOLUME, volume)?.coerceIn(0f, 1f) ?: volume
                saveVolume(volume)
                runCatching { mediaPlayer?.setVolume(volume, volume) }
                broadcastState()
            }
            ACTION_UPDATE_PLAYLIST -> {
                intent?.getStringExtra(EXTRA_PLAYLIST_JSON)?.takeIf { it.isNotBlank() }?.let {
                    saveAndParsePlaylist(it)
                }
            }
        }
        return START_NOT_STICKY
    }

    private fun playStation(station: StationItem) {
        handler.removeCallbacks(reconnectRunnable)
        currentStation = station
        saveCurrentStation(station)
        isActive = true
        userWantsPlay = true
        isBuffering = true
        isPlaying = false
        lastError = null
        retryCount = 0
        pausedByFocusLoss = false

        promoteForeground()
        broadcastState()
        startStream(station)
    }

    private fun startStream(station: StationItem) {
        releasePlayer()
        acquireLocks()
        requestAudioFocus()

        val player = MediaPlayer()
        mediaPlayer = player

        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
        player.setAudioAttributes(attrs)
        player.setWakeMode(this, PowerManager.PARTIAL_WAKE_LOCK)

        runCatching {
            player.setDataSource(station.url)
            player.setOnPreparedListener { mp ->
                if (!userWantsPlay || currentStation?.url != station.url) {
                    runCatching { mp.stop() }
                    return@setOnPreparedListener
                }
                runCatching {
                    mp.setVolume(volume, volume)
                    mp.start()
                    isPlaying = true
                    isBuffering = false
                    lastError = null
                    retryCount = 0
                    updateNotification()
                    broadcastState()
                }.onFailure {
                    handleStreamFailure()
                }
            }
            player.setOnInfoListener { _, what, _ ->
                when (what) {
                    MediaPlayer.MEDIA_INFO_BUFFERING_START -> {
                        if (userWantsPlay) {
                            isBuffering = true
                            updateNotification()
                            broadcastState()
                        }
                    }
                    MediaPlayer.MEDIA_INFO_BUFFERING_END -> {
                        isBuffering = false
                        updateNotification()
                        broadcastState()
                    }
                }
                false
            }
            player.setOnCompletionListener {
                if (userWantsPlay) {
                    handleStreamFailure()
                }
            }
            player.setOnErrorListener { _, _, _ ->
                if (userWantsPlay) {
                    handleStreamFailure()
                }
                true
            }
            player.prepareAsync()
        }.onFailure {
            handleStreamFailure()
        }
    }

    private fun handleStreamFailure() {
        releasePlayer()
        if (!userWantsPlay) {
            isPlaying = false
            isBuffering = false
            updateNotification()
            broadcastState()
            return
        }
        if (retryCount < 4) {
            retryCount++
            isPlaying = false
            isBuffering = true
            lastError = "جاري إعادة الاتصال بالبث... ($retryCount/4)"
            updateNotification()
            broadcastState()
            handler.removeCallbacks(reconnectRunnable)
            handler.postDelayed(reconnectRunnable, 3000L * retryCount)
        } else {
            isPlaying = false
            isBuffering = false
            userWantsPlay = false
            lastError = "تعذر الاتصال بالبث حالياً. تأكد من اتصال شبكة الجوال أو Wi-Fi."
            releaseLocks()
            abandonAudioFocus()
            updateNotification()
            broadcastState()
        }
    }

    private fun pausePlayback(clearError: Boolean) {
        handler.removeCallbacks(reconnectRunnable)
        userWantsPlay = false
        pausedByFocusLoss = false
        isPlaying = false
        isBuffering = false
        if (clearError) lastError = null
        releasePlayer()
        releaseLocks()
        abandonAudioFocus()
        if (isActive && currentStation != null) {
            updateNotification()
        }
        broadcastState()
    }

    private fun stopCompletely() {
        handler.removeCallbacks(reconnectRunnable)
        userWantsPlay = false
        pausedByFocusLoss = false
        isPlaying = false
        isBuffering = false
        isActive = false
        lastError = null
        releasePlayer()
        releaseLocks()
        abandonAudioFocus()
        runCatching {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(NOTIF_ID)
        }
        broadcastState()
        runCatching { stopForeground(STOP_FOREGROUND_REMOVE) }
        stopSelf()
    }

    private fun promoteForeground() {
        ensureChannel()
        val notif = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            runCatching {
                startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            }.onFailure {
                startForeground(NOTIF_ID, notif)
            }
        } else {
            startForeground(NOTIF_ID, notif)
        }
    }

    private fun updateNotification() {
        if (!isActive) return
        ensureChannel()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        runCatching { nm.notify(NOTIF_ID, buildNotification()) }
    }

    private fun buildNotification(): Notification {
        val st = currentStation
        val title = st?.name ?: "إذاعات القرآن المباشرة"
        val subtitle = when {
            isBuffering -> lastError ?: "جاري الاتصال بالبث المباشر..."
            isPlaying -> "بث مباشر • يعمل في الخلفية"
            lastError != null -> lastError!!
            else -> "متوقف مؤقتاً • اضغط للتشغيل"
        }

        val openPi = PendingIntent.getActivity(
            this,
            9301,
            Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val prevPi = servicePi(ACTION_PREV, 9302)
        val togglePi = servicePi(ACTION_TOGGLE, 9303)
        val nextPi = servicePi(ACTION_NEXT, 9304)
        val stopPi = servicePi(ACTION_STOP, 9305)

        val toggleLabel = if (isPlaying || isBuffering) "إيقاف مؤقت" else "تشغيل"
        val toggleIcon = if (isPlaying || isBuffering) {
            android.R.drawable.ic_media_pause
        } else {
            android.R.drawable.ic_media_play
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(subtitle)
            .setSubText("المؤذن • الراديو")
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_TRANSPORT)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(isPlaying || isBuffering)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setContentIntent(openPi)
            .setDeleteIntent(stopPi)
            .addAction(android.R.drawable.ic_media_previous, "السابق", prevPi)
            .addAction(toggleIcon, toggleLabel, togglePi)
            .addAction(android.R.drawable.ic_media_next, "التالي", nextPi)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "إغلاق", stopPi)
            .build()
    }

    private fun servicePi(action: String, reqCode: Int): PendingIntent {
        val intent = Intent(this, RadioPlaybackService::class.java).apply {
            this.action = action
        }
        return PendingIntent.getService(
            this,
            reqCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                val ch = NotificationChannel(
                    CHANNEL_ID,
                    "تشغيل إذاعات القرآن المباشرة",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "شريط تحكم الراديو في الخلفية وإشعار التبديل والإيقاف"
                    setSound(null, null)
                    enableVibration(false)
                    setShowBadge(false)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                }
                nm.createNotificationChannel(ch)
            }
        }
    }

    private val focusChangeListener = AudioManager.OnAudioFocusChangeListener { focusChange ->
        when (focusChange) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                if (isPlaying || isBuffering) pausePlayback(clearError = true)
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                if (isPlaying || isBuffering) {
                    pausedByFocusLoss = true
                    releasePlayer()
                    isPlaying = false
                    isBuffering = false
                    updateNotification()
                    broadcastState()
                }
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                runCatching { mediaPlayer?.setVolume(volume * 0.25f, volume * 0.25f) }
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                if (pausedByFocusLoss && userWantsPlay && currentStation != null) {
                    pausedByFocusLoss = false
                    startStream(currentStation!!)
                } else {
                    runCatching { mediaPlayer?.setVolume(volume, volume) }
                }
            }
        }
    }

    private fun requestAudioFocus() {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_MEDIA)
                            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                            .build()
                    )
                    .setAcceptsDelayedFocusGain(true)
                    .setOnAudioFocusChangeListener(focusChangeListener, handler)
                    .build()
                focusRequest = req
                am.requestAudioFocus(req)
            } else {
                @Suppress("DEPRECATION")
                am.requestAudioFocus(
                    focusChangeListener,
                    AudioManager.STREAM_MUSIC,
                    AudioManager.AUDIOFOCUS_GAIN
                )
            }
        }
    }

    private fun abandonAudioFocus() {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                focusRequest?.let { am.abandonAudioFocusRequest(it) }
                focusRequest = null
            } else {
                @Suppress("DEPRECATION")
                am.abandonAudioFocus(focusChangeListener)
            }
        }
    }

    private fun acquireLocks() {
        runCatching {
            if (wakeLock?.isHeld != true) {
                val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "muezzin:radio_playback").apply {
                    setReferenceCounted(false)
                    acquire(6 * 60 * 60_000L)
                }
            }
        }
        runCatching {
            if (wifiLock?.isHeld != true) {
                val wm = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    WifiManager.WIFI_MODE_FULL_LOW_LATENCY
                } else {
                    @Suppress("DEPRECATION")
                    WifiManager.WIFI_MODE_FULL_HIGH_PERF
                }
                wifiLock = wm.createWifiLock(mode, "muezzin:radio_wifi").apply {
                    setReferenceCounted(false)
                    acquire()
                }
            }
        }
    }

    private fun releaseLocks() {
        runCatching { if (wakeLock?.isHeld == true) wakeLock?.release() }
        wakeLock = null
        runCatching { if (wifiLock?.isHeld == true) wifiLock?.release() }
        wifiLock = null
    }

    private fun releasePlayer() {
        val mp = mediaPlayer
        mediaPlayer = null
        if (mp != null) {
            runCatching { mp.setOnPreparedListener(null) }
            runCatching { mp.setOnErrorListener(null) }
            runCatching { mp.setOnCompletionListener(null) }
            runCatching { mp.setOnInfoListener(null) }
            runCatching { if (mp.isPlaying) mp.stop() }
            runCatching { mp.release() }
        }
    }

    private fun broadcastState() {
        val st = currentStation
        latestState = mapOf(
            "active" to isActive,
            "playing" to isPlaying,
            "buffering" to isBuffering,
            "stationId" to (st?.id ?: ""),
            "stationName" to (st?.name ?: ""),
            "stationSubtitle" to (st?.subtitle ?: ""),
            "stationUrl" to (st?.url ?: ""),
            "volume" to volume.toDouble(),
            "error" to (lastError ?: "")
        )
        sendBroadcast(Intent(ACTION_RADIO_STATE).apply {
            setPackage(packageName)
            putExtra("active", isActive)
            putExtra("playing", isPlaying)
            putExtra("buffering", isBuffering)
            putExtra("stationId", st?.id ?: "")
            putExtra("stationName", st?.name ?: "")
            putExtra("stationSubtitle", st?.subtitle ?: "")
            putExtra("stationUrl", st?.url ?: "")
            putExtra("volume", volume)
            putExtra("error", lastError ?: "")
        })
    }

    private fun saveAndParsePlaylist(jsonStr: String) {
        val parsed = parsePlaylist(jsonStr)
        if (parsed.isNotEmpty()) {
            playlist = parsed
            getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_PLAYLIST_JSON, jsonStr)
                .apply()
        }
    }

    private fun saveCurrentStation(station: StationItem) {
        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_LAST_ID, station.id)
            .putString(KEY_LAST_NAME, station.name)
            .putString(KEY_LAST_SUBTITLE, station.subtitle)
            .putString(KEY_LAST_URL, station.url)
            .apply()
    }

    private fun saveVolume(v: Float) {
        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putFloat(KEY_VOLUME, v)
            .apply()
    }

    private fun loadStateFromPrefs() {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        volume = prefs.getFloat(KEY_VOLUME, 0.85f).coerceIn(0f, 1f)
        val raw = prefs.getString(KEY_PLAYLIST_JSON, null)
        if (!raw.isNullOrBlank()) {
            playlist = parsePlaylist(raw)
        }
        val lastUrl = prefs.getString(KEY_LAST_URL, null)
        val lastName = prefs.getString(KEY_LAST_NAME, null)
        if (!lastUrl.isNullOrBlank() && !lastName.isNullOrBlank()) {
            currentStation = StationItem(
                id = prefs.getString(KEY_LAST_ID, lastUrl) ?: lastUrl,
                name = lastName,
                subtitle = prefs.getString(KEY_LAST_SUBTITLE, "بث مباشر ٢٤ ساعة") ?: "بث مباشر ٢٤ ساعة",
                url = lastUrl
            )
            val idx = playlist.indexOfFirst { it.id == currentStation?.id || it.url == lastUrl }
            if (idx >= 0) currentIndex = idx
        }
    }

    private fun loadStateFromPrefsIfNeeded() {
        if (playlist.isEmpty() || currentStation == null) {
            loadStateFromPrefs()
        }
    }

    private fun parsePlaylist(jsonStr: String): List<StationItem> {
        val arr = runCatching { JSONArray(jsonStr) }.getOrNull() ?: return emptyList()
        val list = mutableListOf<StationItem>()
        for (i in 0 until arr.length()) {
            val obj: JSONObject = arr.optJSONObject(i) ?: continue
            val url = obj.optString("url", "")
            val name = obj.optString("name", "")
            if (url.startsWith("https://") && name.isNotBlank()) {
                list.add(
                    StationItem(
                        id = obj.optString("id", url),
                        name = name,
                        subtitle = obj.optString("subtitle", "بث مباشر ٢٤ ساعة"),
                        url = url
                    )
                )
            }
        }
        return list
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        azanReceiver?.let { runCatching { unregisterReceiver(it) } }
        azanReceiver = null
        releasePlayer()
        releaseLocks()
        abandonAudioFocus()
        isPlaying = false
        isBuffering = false
        isActive = false
        broadcastState()
        super.onDestroy()
    }

    companion object {
        const val CHANNEL_ID = "muezzin_radio_playback_channel"
        private const val NOTIF_ID = 9300
        private const val PREFS_NAME = "muezzin_radio_prefs"
        private const val KEY_PLAYLIST_JSON = "playlist_json"
        private const val KEY_LAST_ID = "last_id"
        private const val KEY_LAST_NAME = "last_name"
        private const val KEY_LAST_SUBTITLE = "last_subtitle"
        private const val KEY_LAST_URL = "last_url"
        private const val KEY_VOLUME = "volume"

        const val ACTION_PLAY = "com.abdoehany.muezzin_alnoor.RADIO_PLAY"
        const val ACTION_TOGGLE = "com.abdoehany.muezzin_alnoor.RADIO_TOGGLE"
        const val ACTION_PAUSE = "com.abdoehany.muezzin_alnoor.RADIO_PAUSE"
        const val ACTION_NEXT = "com.abdoehany.muezzin_alnoor.RADIO_NEXT"
        const val ACTION_PREV = "com.abdoehany.muezzin_alnoor.RADIO_PREV"
        const val ACTION_STOP = "com.abdoehany.muezzin_alnoor.RADIO_STOP"
        const val ACTION_SET_VOLUME = "com.abdoehany.muezzin_alnoor.RADIO_SET_VOLUME"
        const val ACTION_UPDATE_PLAYLIST = "com.abdoehany.muezzin_alnoor.RADIO_UPDATE_PLAYLIST"
        const val ACTION_RADIO_STATE = "com.abdoehany.muezzin_alnoor.RADIO_STATE"

        const val EXTRA_STATION_ID = "extra_station_id"
        const val EXTRA_STATION_NAME = "extra_station_name"
        const val EXTRA_STATION_SUBTITLE = "extra_station_subtitle"
        const val EXTRA_STATION_URL = "extra_station_url"
        const val EXTRA_PLAYLIST_JSON = "extra_playlist_json"
        const val EXTRA_VOLUME = "extra_volume"

        @Volatile
        var latestState: Map<String, Any> = mapOf(
            "active" to false,
            "playing" to false,
            "buffering" to false,
            "stationId" to "",
            "stationName" to "",
            "stationSubtitle" to "",
            "stationUrl" to "",
            "volume" to 0.85,
            "error" to ""
        )

        fun dispatch(context: Context, action: String, extras: (Intent.() -> Unit)? = null) {
            val intent = Intent(context, RadioPlaybackService::class.java).apply {
                this.action = action
                extras?.invoke(this)
            }
            if (action == ACTION_PLAY || action == ACTION_NEXT || action == ACTION_PREV) {
                runCatching { ContextCompat.startForegroundService(context, intent) }
            } else {
                runCatching { context.startService(intent) }
            }
        }
    }
}
