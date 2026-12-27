package com.abdoehany.muezzin_alnoor

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

/**
 * مستقبل التنبيهات الدقيق لإظهار الذكر العائم فوق التطبيقات أو على شاشة القفل
 * يعتمد على DhikrAlertNotifier لمنع التكرار وإيقاظ شاشة القفل بأمان
 */
class DhikrOverlayAlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val directText = intent.getStringExtra(EXTRA_DIRECT_TEXT)
        val forceLockTest = intent.getBooleanExtra(EXTRA_FORCE_LOCK_TEST, false)

        val action = intent.action
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            action == "android.intent.action.QUICKBOOT_POWERON" ||
            action == "com.htc.intent.action.QUICKBOOT_POWERON"
        ) {
            if (prefs.getBoolean(KEY_ENABLED, true)) {
                val intervalMinutes = prefs.getInt(KEY_INTERVAL, 15).coerceIn(1, 240)
                scheduleNext(context, intervalMinutes)
                if (prefs.getBoolean(KEY_KEEP_ALIVE, true)) {
                    DhikrOverlayKeepAliveService.start(context)
                }
            }
            return
        }

        if (directText == null) {
            val enabled = prefs.getBoolean(KEY_ENABLED, true)
            if (!enabled) return
            val intervalMinutes = prefs.getInt(KEY_INTERVAL, 15).coerceIn(1, 240)
            scheduleNext(context, intervalMinutes)
            if (prefs.getBoolean(KEY_KEEP_ALIVE, true)) {
                DhikrOverlayKeepAliveService.start(context)
            }

            // احترام ساعات الهدوء الليلية للتنبيهات الدورية
            if (prefs.getBoolean(KEY_QUIET_ENABLED, true)) {
                val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
                val start = prefs.getInt(KEY_QUIET_START, 23)
                val end = prefs.getInt(KEY_QUIET_END, 5)
                val isQuiet = if (start < end) (hour in start until end) else (hour >= start || hour < end)
                if (isQuiet) return
            }
        }

        DhikrAlertNotifier.dispatch(
            context = context,
            dhikrText = directText,
            isTest = directText != null,
            forceLockScreen = forceLockTest
        )
    }

    companion object {
        const val PREFS_NAME = DhikrAlertNotifier.PREFS_NAME
        const val KEY_ENABLED = DhikrAlertNotifier.KEY_ENABLED
        const val KEY_KEEP_ALIVE = DhikrAlertNotifier.KEY_KEEP_ALIVE
        const val KEY_INTERVAL = DhikrAlertNotifier.KEY_INTERVAL
        const val KEY_QUIET_ENABLED = DhikrAlertNotifier.KEY_QUIET_ENABLED
        const val KEY_QUIET_START = DhikrAlertNotifier.KEY_QUIET_START
        const val KEY_QUIET_END = DhikrAlertNotifier.KEY_QUIET_END
        const val KEY_DHIKRS = DhikrAlertNotifier.KEY_DHIKRS
        const val EXTRA_DIRECT_TEXT = "extra_direct_text"
        const val EXTRA_FORCE_LOCK_TEST = "extra_force_lock_test"
        private const val REQUEST_CODE = 7711
        private const val DELAY_TEST_REQUEST_CODE = 7719
        private const val LOCK_TEST_REQUEST_CODE = 7725

        private val defaultDhikrs = listOf(
            "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ",
            "اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ عَلَى نَبِيِّنَا مُحَمَّدٍ ﷺ",
            "أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ",
            "لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ الْعَلِيِّ الْعَظِيمِ",
            "سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَلَا إِلَٰهَ إِلَّا اللَّهُ، وَاللَّهُ أَكْبَرُ",
            "لَا إِلَٰهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ",
            "يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ، أَصْلِحْ لِي شَأْنِي كُلَّهُ وَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ",
            "حَسْبِيَ اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ عَلَيْهِ تَوَكَّلْتُ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ",
            "رَبِّ اغْفِرْ لِي وَتُبْ عَلَيَّ إِنَّكَ أَنْتَ التَّوَّابُ الرَّحِيمُ",
            "اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي",
            "اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ وَشُكْرِكَ وَحُسْنِ عِبَادَتِكَ",
            "بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ",
            "رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ ﷺ نَبِيًّا",
            "لَا إِلَٰهَ إِلَّا أَنْتَ سُبْحَانَكَ إِنِّي كُنْتُ مِنَ الظَّالِمِينَ",
            "اللَّهُمَّ إِنِّي أَسْأَلُكَ الْهُدَى وَالتُّقَى وَالْعَفَافَ وَالْغِنَى",
            "رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ",
            "اللَّهُمَّ إِنِّي أَسْأَلُكَ عِلْمًا نَافِعًا، وَرِزْقًا طَيِّبًا، وَعَمَلًا مُتَقَبَّلًا",
            "يَا مُقَلِّبَ الْقُلُوبِ ثَبِّتْ قَلْبِي عَلَى دِينِكَ",
            "اللَّهُمَّ اشْرَحْ لِي صَدْرِي وَيَسِّرْ لِي أَمْرِي",
            "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ عَدَدَ خَلْقِهِ، وَرِضَا نَفْسِهِ، وَزِنَةَ عَرْشِهِ، وَمِدَادَ كَلِمَاتِهِ",
            "اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْهَمِّ وَالْحَزَنِ، وَالْعَجْزِ وَالْكَسَلِ",
            "رَبِّ اشْرَحْ لِي صَدْرِي وَيَسِّرْ لِي أَمْرِي",
            "اللَّهُمَّ اجْعَلْ قَلْبِي مُطْمَئِنًّا بِذِكْرِكَ",
            "اللَّهُمَّ إِنِّي أَسْأَلُكَ الْجَنَّةَ وَأَعُوذُ بِكَ مِنَ النَّارِ",
            "رَبَّنَا هَبْ لَنَا مِنْ أَزْوَاجِنَا وَذُرِّيَّاتِنَا قُرَّةَ أَعْيُنٍ",
            "رَبِّ زِدْنِي عِلْمًا وَارْزُقْنِي فَهْمًا",
            "اللَّهُمَّ بَارِكْ لَنَا فِي رِزْقِنَا وَأَوْقَاتِنَا وَأَهْلِنَا",
            "أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ الَّذِي لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ وَأَتُوبُ إِلَيْهِ",
            "اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ كَمَا صَلَّيْتَ عَلَى إِبْرَاهِيمَ",
            "الْحَمْدُ لِلَّهِ حَمْدًا كَثِيرًا طَيِّبًا مُبَارَكًا فِيهِ"
        )

        fun getDhikrPool(context: Context): List<String> {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val savedSet = prefs.getStringSet(KEY_DHIKRS, null)
            return if (savedSet != null && savedSet.isNotEmpty()) savedSet.toList() else defaultDhikrs
        }

        fun launchOverlay(context: Context, text: String) {
            DhikrAlertNotifier.launchOverlay(context, text, playFeedback = false)
        }

        fun scheduleNext(context: Context, intervalMinutes: Int) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, DhikrOverlayAlarmReceiver::class.java)
            val pi = PendingIntent.getBroadcast(
                context,
                REQUEST_CODE,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val triggerAt = System.currentTimeMillis() + intervalMinutes.coerceIn(1, 240) * 60_000L
            scheduleAlarmSafe(am, triggerAt, pi)
        }

        fun scheduleDelayedTest(
            context: Context,
            seconds: Int,
            text: String,
            forceLockScreen: Boolean = false
        ) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, DhikrOverlayAlarmReceiver::class.java).apply {
                putExtra(EXTRA_DIRECT_TEXT, text)
                putExtra(EXTRA_FORCE_LOCK_TEST, forceLockScreen)
            }
            val pi = PendingIntent.getBroadcast(
                context,
                if (forceLockScreen) LOCK_TEST_REQUEST_CODE else DELAY_TEST_REQUEST_CODE,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val triggerAt = System.currentTimeMillis() + seconds.coerceIn(1, 30) * 1000L
            scheduleAlarmSafe(am, triggerAt, pi)
        }

        private fun scheduleAlarmSafe(am: AlarmManager, triggerAt: Long, pi: PendingIntent) {
            val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                am.canScheduleExactAlarms()
            } else {
                true
            }
            if (canExact) {
                runCatching {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                }.onFailure {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                }
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
            }
        }

        fun cancel(context: Context) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, DhikrOverlayAlarmReceiver::class.java)
            val pi = PendingIntent.getBroadcast(
                context,
                REQUEST_CODE,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            am.cancel(pi)
        }
    }
}
