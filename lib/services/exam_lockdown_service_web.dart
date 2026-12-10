import 'dart:js_interop';
import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;
import 'violation_alert_feedback.dart';

typedef ExamViolationCallback = void Function(String violationType);
typedef FullscreenStateCallback = void Function(bool isFullscreen);

/// Implementasi Strict Lockdown untuk Browser Web (Fullscreen API, Visibility/Blur, Anti-Copy/DevTools).
class ExamLockdownService {
  ExamViolationCallback? _onViolation;
  FullscreenStateCallback? _onFullscreenChanged;
  bool _isActive = false;
  bool _enteredFullscreenOnce = false;
  DateTime? _lastViolationAt;

  JSFunction? _visibilityListener;
  JSFunction? _blurListener;
  JSFunction? _fullscreenListener;
  JSFunction? _contextMenuListener;
  JSFunction? _copyListener;
  JSFunction? _cutListener;
  JSFunction? _pasteListener;
  JSFunction? _keyDownListener;

  static bool get isFullscreenSupported {
    try {
      return web.document.fullscreenEnabled;
    } catch (_) {
      return true;
    }
  }

  void _emitViolation(String type) {
    if (!_isActive) return;
    final now = DateTime.now();
    if (_lastViolationAt != null &&
        now.difference(_lastViolationAt!).inMilliseconds < 1200) {
      return;
    }
    _lastViolationAt = now;
    _onViolation?.call(type);
  }

  Future<void> enterLockdown({
    required bool strictMode,
    required ExamViolationCallback onViolation,
    FullscreenStateCallback? onFullscreenChanged,
  }) async {
    _onViolation = onViolation;
    _onFullscreenChanged = onFullscreenChanged;
    _isActive = strictMode;
    _enteredFullscreenOnce = false;

    if (!strictMode) {
      onFullscreenChanged?.call(true);
      return;
    }

    await ViolationAlertFeedback.prime();
    await requestFullscreenOnly();
    _attachListeners();
  }

  Future<void> requestFullscreenOnly() async {
    try {
      final elem = web.document.documentElement;
      if (elem != null && web.document.fullscreenElement == null) {
        await elem.requestFullscreen().toDart;
      }
      _enteredFullscreenOnce = web.document.fullscreenElement != null;
      _onFullscreenChanged?.call(_enteredFullscreenOnce);
    } catch (e) {
      debugPrint('Fullscreen request note: $e');
      _onFullscreenChanged?.call(web.document.fullscreenElement != null);
    }
  }

  void _attachListeners() {
    _detachListeners();

    _visibilityListener = ((web.Event _) {
      if (web.document.hidden) {
        _emitViolation('tab_switch');
      }
    }).toJS;
    web.document.addEventListener('visibilitychange', _visibilityListener);

    _blurListener = ((web.Event _) {
      _emitViolation('tab_switch');
    }).toJS;
    web.window.addEventListener('blur', _blurListener);

    _fullscreenListener = ((web.Event _) {
      final isFs = web.document.fullscreenElement != null;
      _onFullscreenChanged?.call(isFs);
      if (isFs) {
        _enteredFullscreenOnce = true;
      } else if (_enteredFullscreenOnce) {
        _emitViolation('exit_fullscreen');
      }
    }).toJS;
    web.document.addEventListener('fullscreenchange', _fullscreenListener);

    _contextMenuListener = ((web.Event e) {
      e.preventDefault();
    }).toJS;
    web.document.addEventListener('contextmenu', _contextMenuListener);

    _copyListener = ((web.Event e) {
      e.preventDefault();
    }).toJS;
    web.document.addEventListener('copy', _copyListener);

    _cutListener = ((web.Event e) {
      e.preventDefault();
    }).toJS;
    web.document.addEventListener('cut', _cutListener);

    _pasteListener = ((web.Event e) {
      e.preventDefault();
    }).toJS;
    web.document.addEventListener('paste', _pasteListener);

    _keyDownListener = ((web.Event e) {
      final ke = e as web.KeyboardEvent;
      final key = ke.key.toLowerCase();
      final ctrl = ke.ctrlKey || ke.metaKey;

      if (key == 'f12' || (ctrl && ke.shiftKey && (key == 'i' || key == 'j' || key == 'c'))) {
        ke.preventDefault();
        _emitViolation('devtools');
        return;
      }

      if (key == 'printscreen') {
        ke.preventDefault();
        _emitViolation('screenshot');
        return;
      }

      if (ctrl && (key == 'c' || key == 'v' || key == 'x' || key == 'p' || key == 'u' || key == 's')) {
        ke.preventDefault();
        if (key == 'p') {
          _emitViolation('screenshot');
        }
      }
    }).toJS;
    web.document.addEventListener('keydown', _keyDownListener);
  }

  void _detachListeners() {
    if (_visibilityListener != null) {
      web.document.removeEventListener('visibilitychange', _visibilityListener);
      _visibilityListener = null;
    }
    if (_blurListener != null) {
      web.window.removeEventListener('blur', _blurListener);
      _blurListener = null;
    }
    if (_fullscreenListener != null) {
      web.document.removeEventListener('fullscreenchange', _fullscreenListener);
      _fullscreenListener = null;
    }
    if (_contextMenuListener != null) {
      web.document.removeEventListener('contextmenu', _contextMenuListener);
      _contextMenuListener = null;
    }
    if (_copyListener != null) {
      web.document.removeEventListener('copy', _copyListener);
      _copyListener = null;
    }
    if (_cutListener != null) {
      web.document.removeEventListener('cut', _cutListener);
      _cutListener = null;
    }
    if (_pasteListener != null) {
      web.document.removeEventListener('paste', _pasteListener);
      _pasteListener = null;
    }
    if (_keyDownListener != null) {
      web.document.removeEventListener('keydown', _keyDownListener);
      _keyDownListener = null;
    }
  }

  Future<void> exitLockdown() async {
    _isActive = false;
    _onViolation = null;
    _onFullscreenChanged = null;
    _detachListeners();
    try {
      if (web.document.fullscreenElement != null) {
        await web.document.exitFullscreen().toDart;
      }
    } catch (_) {}
  }
}
