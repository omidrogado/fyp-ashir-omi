import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/permission_service.dart';
import '../../ml/danger_sound_classifier.dart';
import 'pcm_danger_detector.dart';

/// Coordinates on-device YAMNet danger-sound monitoring, persistent Android
/// background foreground-service listening, lock-screen alerts, and haptic cues.
class DangerAlertService extends ChangeNotifier {
  static const _kBgEnabled = 'danger_bg_enabled';
  static const Duration _autoDismissDuration = Duration(seconds: 6);
  static const MethodChannel _dangerChannel = MethodChannel('com.lafzio.danger');

  final DangerClassifier _classifier;
  final PermissionService _permissionService;
  AudioRecorder? _recorder;
  final Future<void> Function({required String title, required String body})
      _onNotify;
  late final PcmDangerDetector _detector;

  final List<DangerDetection> _history = [];
  StreamSubscription<Uint8List>? _audioSub;
  Timer? _autoDismissTimer;

  bool _isMonitoring = false;
  bool _inCallMode = false;
  bool _backgroundEnabled = false;
  bool _hasPendingAlertLaunch = false;
  String? _errorMessage;
  DangerDetection? _activeAlert;
  DangerDetection? _lockScreenAlert;

  DangerAlertService({
    DangerClassifier? classifier,
    PermissionService? permissionService,
    Future<void> Function({required String title, required String body})? onNotify,
  })  : _classifier = classifier ?? YamnetDangerClassifier(),
        _permissionService = permissionService ?? PermissionService(),
        _onNotify = onNotify ?? NotificationService.instance.showDangerAlert {
    _detector = PcmDangerDetector(
      classifier: _classifier,
      onDetected: (d) => _handleDetection(d, bypassCooldown: true),
      onError: (e) {
        _errorMessage = e.toString();
        notifyListeners();
      },
      onLevelChanged: notifyListeners,
    );
  }

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  bool get isMonitoring => _isMonitoring;
  bool get inCallMode => _inCallMode;
  bool get backgroundEnabled => _backgroundEnabled;
  bool get hasPendingAlertLaunch => _hasPendingAlertLaunch;
  double get currentAudioLevel => _detector.currentAudioLevel;
  String? get errorMessage => _errorMessage;
  DangerDetection? get activeAlert => _activeAlert;
  DangerDetection? get lockScreenAlert => _lockScreenAlert;
  List<DangerDetection> get history => List.unmodifiable(_history);

  Future<void> init() async {
    _setupNativeChannel();
    final prefs = await SharedPreferences.getInstance();
    _backgroundEnabled = prefs.getBool(_kBgEnabled) ?? false;

    if (_isAndroid) {
      await _checkPendingDangerAlert();
      await syncWithNative();
    }

    if (_backgroundEnabled && await _permissionService.hasMicrophonePermission()) {
      await _startBackgroundOrUiMonitor();
    }
  }

  void _setupNativeChannel() {
    if (!_isAndroid) return;
    _dangerChannel.setMethodCallHandler((call) async {
      if (call.method == 'onDangerEvent' && call.arguments is Map) {
        final detection = _parseDetection(
          Map<Object?, Object?>.from(call.arguments as Map),
        );
        final fromLockOrBg =
            (call.arguments as Map)['from_lock_or_bg'] == true;
        _recordNativeDetection(detection, fullScreen: fromLockOrBg);
      } else if (call.method == 'onBackgroundStateChanged') {
        final enabled = call.arguments == true;
        _backgroundEnabled = enabled;
        if (!enabled && !_inCallMode) {
          _isMonitoring = false;
        }
        notifyListeners();
      }
    });
  }

  Future<void> _checkPendingDangerAlert() async {
    try {
      _hasPendingAlertLaunch =
          await _dangerChannel.invokeMethod<bool>('hasPendingDangerAlert') ??
              false;
      if (_hasPendingAlertLaunch) {
        final raw = await _dangerChannel
            .invokeMapMethod<Object?, Object?>('getPendingDangerAlert');
        if (raw != null) {
          _lockScreenAlert = _parseDetection(raw);
          _insertHistory(_lockScreenAlert!);
          notifyListeners();
        }
      }
    } on MissingPluginException {
      _hasPendingAlertLaunch = false;
    } catch (_) {}
  }

  /// Syncs persisted alerts and background toggle state when returning to app.
  Future<void> syncWithNative() async {
    if (!_isAndroid) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      _backgroundEnabled = prefs.getBool(_kBgEnabled) ?? _backgroundEnabled;

      final running = await _dangerChannel
              .invokeMethod<bool>('isBackgroundMonitorRunning') ??
          false;
      if (_backgroundEnabled && running) {
        _isMonitoring = true;
      } else if (!_backgroundEnabled && !_inCallMode) {
        _isMonitoring = false;
      }

      final rawList =
          await _dangerChannel.invokeListMethod<Object?>('getDangerHistory');
      if (rawList != null) {
        for (final item in rawList.reversed) {
          if (item is Map) {
            _insertHistory(_parseDetection(Map<Object?, Object?>.from(item)));
          }
        }
      }
      notifyListeners();
    } on MissingPluginException {
      // Ignored in tests
    } catch (_) {}
  }

  Future<bool> _startBackgroundOrUiMonitor() async {
    if (_isAndroid) {
      await _stopUiRecorderOnly();
      try {
        final started = await _dangerChannel
                .invokeMethod<bool>('startBackgroundMonitor') ??
            false;
        _isMonitoring = started;
        if (!started) {
          _errorMessage = 'Could not start background sound monitoring.';
        }
        notifyListeners();
        return started;
      } on MissingPluginException {
        return startMonitoring(inCall: false);
      } catch (e) {
        _errorMessage = e.toString();
        notifyListeners();
        return false;
      }
    }
    return startMonitoring(inCall: false);
  }

  Future<void> _stopNativeBackgroundMonitor() async {
    if (!_isAndroid) return;
    try {
      await _dangerChannel.invokeMethod<void>('stopBackgroundMonitor');
    } on MissingPluginException {
      // Ignored in tests
    } catch (_) {}
  }

  Future<bool> startMonitoring({bool inCall = false}) async {
    _errorMessage = null;
    if (inCall) {
      _inCallMode = true;
    }

    final granted = await _permissionService.requestMicrophonePermission();
    if (!granted) {
      _errorMessage = 'Microphone permission denied.';
      notifyListeners();
      return false;
    }

    // If native foreground service is already running for 24/7 mode, avoid
    // opening a competing AudioRecorder in the UI isolate.
    if (_isAndroid && _backgroundEnabled && _isMonitoring) {
      notifyListeners();
      return true;
    }

    if (_isMonitoring) {
      notifyListeners();
      return true;
    }

    try {
      await _detector.initialize();
      _recorder ??= AudioRecorder();
      final stream = await _recorder!.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: YamnetDangerClassifier.sampleRate,
          numChannels: 1,
        ),
      );

      _detector.reset();
      _isMonitoring = true;

      _audioSub = stream.listen(
        processExternalPcm16,
        onError: (Object error) {
          _errorMessage = error.toString();
          stopMonitoring(force: true);
        },
      );

      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isMonitoring = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> _stopUiRecorderOnly() async {
    await _audioSub?.cancel();
    _audioSub = null;
    final recorder = _recorder;
    if (recorder != null && await recorder.isRecording()) {
      await recorder.stop();
    }
    _detector.reset();
  }

  Future<void> stopMonitoring({bool force = false}) async {
    if (!force && _inCallMode) {
      return;
    }
    await _stopUiRecorderOnly();
    if (!(_isAndroid && _backgroundEnabled)) {
      _isMonitoring = false;
    }
    notifyListeners();
  }

  Future<void> setCallMode(bool active) async {
    _inCallMode = active;
    if (active) {
      if (_isAndroid && _backgroundEnabled && _isMonitoring) {
        notifyListeners();
        return;
      }
      await startMonitoring(inCall: true);
    } else if (!_backgroundEnabled) {
      await stopMonitoring(force: true);
    } else {
      notifyListeners();
    }
  }

  Future<void> setBackgroundEnabled(bool enabled) async {
    _backgroundEnabled = enabled;
    _errorMessage = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kBgEnabled, enabled);
    if (enabled) {
      final granted = await _permissionService.requestMicrophonePermission();
      if (!granted) {
        _errorMessage = 'Microphone permission denied.';
        notifyListeners();
        return;
      }
      await _startBackgroundOrUiMonitor();
    } else {
      await _stopNativeBackgroundMonitor();
      if (!_inCallMode) {
        _isMonitoring = false;
        await stopMonitoring(force: true);
      } else {
        notifyListeners();
      }
    }
  }

  void processExternalPcm16(Uint8List bytes) {
    _detector.processPcm16(bytes);
  }

  void simulateHazard(DangerType type) {
    _handleDetection(
      DangerDetection(
        type: type,
        rawLabel: '${type.title} (Simulated)',
        confidence: 0.96,
        timestamp: DateTime.now(),
      ),
      bypassCooldown: true,
    );
  }

  void _recordNativeDetection(
    DangerDetection detection, {
    required bool fullScreen,
  }) {
    _insertHistory(detection);
    if (fullScreen) {
      _lockScreenAlert = detection;
    } else {
      _activeAlert = detection;
      HapticFeedback.heavyImpact();
      _autoDismissTimer?.cancel();
      _autoDismissTimer = Timer(_autoDismissDuration, dismissAlert);
    }
    notifyListeners();
  }

  void _handleDetection(
    DangerDetection detection, {
    bool bypassCooldown = false,
  }) {
    if (!bypassCooldown && !_detector.shouldEmit(detection.type)) {
      return;
    }

    _insertHistory(detection);
    _activeAlert = detection;

    HapticFeedback.heavyImpact();
    _onNotify(
      title: 'Danger Sound: ${detection.type.title}',
      body:
          '${detection.rawLabel} · ${detection.matchStrengthLabel} · ${detection.type.subtitle}. Check your surroundings.',
    );
    if (_isAndroid) {
      _dangerChannel.invokeMethod<void>('appendDangerHistory', {
        'type': detection.type.name,
        'raw_label': detection.rawLabel,
        'confidence': detection.confidence,
        'timestamp_ms': detection.timestamp.millisecondsSinceEpoch,
      }).catchError((_) {});
    }

    _autoDismissTimer?.cancel();
    _autoDismissTimer = Timer(_autoDismissDuration, dismissAlert);
    notifyListeners();
  }

  void _insertHistory(DangerDetection detection) {
    final duplicate = _history.any(
      (e) =>
          e.type == detection.type &&
          e.timestamp.millisecondsSinceEpoch ==
              detection.timestamp.millisecondsSinceEpoch,
    );
    if (duplicate) return;
    _history.insert(0, detection);
    _history.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    if (_history.length > 25) {
      _history.removeRange(25, _history.length);
    }
  }

  DangerDetection _parseDetection(Map<Object?, Object?> raw) {
    final typeName = raw['type']?.toString() ?? 'siren';
    final type = DangerType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => DangerType.siren,
    );
    final label = raw['raw_label']?.toString() ?? type.title;
    final conf = (raw['confidence'] as num?)?.toDouble() ?? 0.9;
    final tsMs = (raw['timestamp_ms'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    return DangerDetection(
      type: type,
      rawLabel: label,
      confidence: conf,
      timestamp: DateTime.fromMillisecondsSinceEpoch(tsMs),
    );
  }

  void dismissAlert() {
    _autoDismissTimer?.cancel();
    _activeAlert = null;
    notifyListeners();
  }

  void dismissLockScreenAlert() {
    _hasPendingAlertLaunch = false;
    _lockScreenAlert = null;
    if (_isAndroid) {
      _dangerChannel
          .invokeMethod<void>('setDangerLockMode', {'active': false}).catchError((_) {});
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _audioSub?.cancel();
    _recorder?.dispose();
    _classifier.dispose();
    super.dispose();
  }
}
