import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// جسر الاتصال مع محرك الأذان التلقائي الدائم في Android (v3.0.0)
class AzanBridge {
  AzanBridge._() {
    if (_supported) {
      _channel.setMethodCallHandler(_handleCall);
    }
  }

  static final AzanBridge instance = AzanBridge._();
  static const MethodChannel _channel =
      MethodChannel('com.abdoehany.muezzin_alnoor/azan');

  final StreamController<bool> _azanPlayingCtrl =
      StreamController<bool>.broadcast();
  Stream<bool> get azanPlayingStream => _azanPlayingCtrl.stream;

  bool get _supported => !kIsWeb && Platform.isAndroid;

  Future<dynamic> _handleCall(MethodCall call) async {
    if (call.method == 'onAzanState') {
      final args = call.arguments as Map<dynamic, dynamic>?;
      final playing = (args?['playing'] as bool?) ?? false;
      _azanPlayingCtrl.add(playing);
    }
  }

  Future<void> scheduleAzans({
    required bool masterEnabled,
    required String defaultRaw,
    required String defaultMuezzinName,
    required String fajrRaw,
    required String fajrMuezzinName,
    required bool respectSilent,
    required bool fajrGradual,
    required bool vibrate,
    required bool showScreen,
    String bgStyle = 'auto',
    int volumePercent = 100,
    bool loudBoost = true,
    bool preEnabled = true,
    int preMinutes = 10,
    String preAzanToneId = 'pre_azan_tone_takbeer',
    double lat = 30.0444,
    double lng = 31.2357,
    double fajrAngle = 19.5,
    double ishaAngle = 17.5,
    String cityName = 'القاهرة، مصر',
    Map<String, int> offsets = const {},
    Map<String, String> modes = const {},
    required List<Map<String, dynamic>> alarms,
  }) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('scheduleAzans', {
        'masterEnabled': masterEnabled,
        'defaultRaw': defaultRaw,
        'defaultMuezzinName': defaultMuezzinName,
        'fajrRaw': fajrRaw,
        'fajrMuezzinName': fajrMuezzinName,
        'respectSilent': respectSilent,
        'fajrGradual': fajrGradual,
        'vibrate': vibrate,
        'showScreen': showScreen,
        'bgStyle': bgStyle,
        'volumePercent': volumePercent,
        'loudBoost': loudBoost,
        'preEnabled': preEnabled,
        'preMinutes': preMinutes,
        'preAzanToneId': preAzanToneId,
        'lat': lat,
        'lng': lng,
        'fajrAngle': fajrAngle,
        'ishaAngle': ishaAngle,
        'cityName': cityName,
        'offsetsJson': jsonEncode(offsets),
        'modesJson': jsonEncode(modes),
        'scheduleJson': jsonEncode(alarms),
      });
    } catch (_) {}
  }

  Future<void> previewAzan({
    required String rawName,
    String? customPath,
    required String muezzinName,
    required String prayerName,
    String prayerKey = 'dhuhr',
    bool openScreen = false,
    String mode = 'full',
    String bgStyle = 'auto',
    int volumePercent = 100,
    bool loudBoost = true,
  }) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('previewAzan', {
        'rawName': rawName,
        'customPath': customPath,
        'muezzinName': muezzinName,
        'prayerName': prayerName,
        'prayerKey': prayerKey,
        'openScreen': openScreen,
        'mode': mode,
        'bgStyle': bgStyle,
        'volumePercent': volumePercent,
        'loudBoost': loudBoost,
      });
    } catch (_) {}
  }

  Future<void> previewPreAzanTone(String toneId) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('previewPreAzanTone', {
        'toneId': toneId,
      });
    } catch (_) {}
  }

  Future<void> stopAzan() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('stopAzan');
    } catch (_) {}
  }
}
