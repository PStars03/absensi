import 'dart:js_interop';
import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

/// Feedback getar & suara alarm Web (Web Audio API + Navigator Vibrate API).
class ViolationAlertFeedback {
  static web.AudioContext? _ctx;

  static Future<void> prime() async {
    try {
      _ctx ??= web.AudioContext();
      await _ctx!.resume().toDart;
    } catch (e) {
      debugPrint('AudioContext prime note: $e');
    }
  }

  static Future<void> play() async {
    try {
      final pattern = [400, 150, 400, 150, 600]
          .map((ms) => ms.toJS)
          .toList()
          .toJS;
      web.window.navigator.vibrate(pattern);
    } catch (_) {}

    try {
      final ctx = _ctx ??= web.AudioContext();
      if (ctx.state == 'suspended') {
        await ctx.resume().toDart;
      }
      final baseTime = ctx.currentTime;
      for (int i = 0; i < 3; i++) {
        final t = baseTime + (i * 0.35);
        final osc = ctx.createOscillator();
        osc.type = 'square';
        osc.frequency.value = 880;
        final gain = ctx.createGain();
        gain.gain.value = 0.25;
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.start(t);
        osc.stop(t + 0.25);
      }
    } catch (e) {
      debugPrint('Web Audio violation alarm note: $e');
    }
  }
}
