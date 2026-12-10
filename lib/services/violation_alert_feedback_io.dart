import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Feedback getar & suara alarm saat pelanggaran ujian terdeteksi (Mobile/Desktop).
class ViolationAlertFeedback {
  static const _channel = MethodChannel('com.example.absensi/exam_lockdown');

  static Future<void> prime() async {}

  static Future<void> play() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod('playViolationAlert');
        return;
      } catch (e) {
        debugPrint('Android violation alarm fallback: $e');
      }
    }

    try {
      await SystemSound.play(SystemSoundType.alert);
      for (int i = 0; i < 3; i++) {
        await HapticFeedback.heavyImpact();
        if (i < 2) {
          await Future.delayed(const Duration(milliseconds: 250));
        }
      }
    } catch (e) {
      debugPrint('Violation haptic/sound fallback note: $e');
    }
  }
}
