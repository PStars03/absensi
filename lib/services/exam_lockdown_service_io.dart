import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

typedef ExamViolationCallback = void Function(String violationType);
typedef FullscreenStateCallback = void Function(bool isFullscreen);

/// Implementasi Strict Lockdown untuk Mobile (Android/iOS) & Desktop.
class ExamLockdownService with WidgetsBindingObserver {
  static const _channel = MethodChannel('com.example.absensi/exam_lockdown');

  ExamViolationCallback? _onViolation;
  bool _isActive = false;
  DateTime? _lastViolationAt;
  DateTime? _enteredAt;

  static bool get isFullscreenSupported => true;

  Future<void> enterLockdown({
    required bool strictMode,
    required ExamViolationCallback onViolation,
    FullscreenStateCallback? onFullscreenChanged,
  }) async {
    _onViolation = onViolation;
    _isActive = strictMode;
    _enteredAt = DateTime.now();
    onFullscreenChanged?.call(true);

    if (strictMode) {
      WidgetsBinding.instance.addObserver(this);
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          await _channel.invokeMethod('enableSecureMode', {'enable': true});
          await _channel.invokeMethod('startLockTask');
          Future.delayed(const Duration(seconds: 3), () async {
            if (!_isActive) return;
            try {
              await _channel.invokeMethod('armViolationAlarm', {'arm': true});
            } catch (_) {}
          });
        } catch (e) {
          debugPrint('ExamLockdown Android channel note: $e');
        }
      }
    }
  }

  Future<void> requestFullscreenOnly() async {}

  Future<void> exitLockdown() async {
    _isActive = false;
    _onViolation = null;
    WidgetsBinding.instance.removeObserver(this);

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod('armViolationAlarm', {'arm': false});
        await _channel.invokeMethod('enableSecureMode', {'enable': false});
        await _channel.invokeMethod('stopLockTask');
      } catch (e) {
        debugPrint('ExamLockdown exit note: $e');
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isActive) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      final now = DateTime.now();
      if (_enteredAt != null &&
          now.difference(_enteredAt!).inMilliseconds < 3000) {
        return;
      }
      if (_lastViolationAt != null &&
          now.difference(_lastViolationAt!).inMilliseconds < 1500) {
        return;
      }
      _lastViolationAt = now;
      _onViolation?.call('app_switch');
    }
  }
}
