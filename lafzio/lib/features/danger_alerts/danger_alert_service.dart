import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/permission_service.dart';
import '../../ml/danger_sound_classifier.dart';

/// Coordinates on-device YAMNet danger-sound monitoring, instant Android
/// notifications, haptic alerts, and call-time mandatory protection.
class DangerAlertService extends ChangeNotifier {
  static const _kBgEnabled = 'danger_bg_enabled';
  static const int _windowSize = YamnetDangerClassifier.requiredSampleCount;
  static const int _hopSize = 7800;
  static const Duration _cooldownDuration = Duration(seconds: 4);
  static const Duration _autoDismissDuration = Duration(seconds: 6);

  final DangerClassifier _classifier;
  final PermissionService _permissionService;
  AudioRecorder? _recorder;
  final Future<void> Function({required String title, required String body})
      _onNotify;

  final List<double> _sampleBuffer = [];
  final List<DangerDetection> _history = [];
  final Map<DangerType, DateTime> _lastTriggerByType = {};

  StreamSubscription<Uint8List>? _audioSub;
  Timer? _autoDismissTimer;

  bool _isMonitoring = false;
  bool _inCallMode = false;
  bool _backgroundEnabled = false;
  bool _isInferencing = false;
  int _samplesSinceLastRun = 0;
  double _currentAudioLevel = 0.0;
  String? _errorMessage;
  DangerDetection? _activeAlert;

  DangerAlertService({
    DangerClassifier? classifier,
    PermissionService? permissionService,
    Future<void> Function({required String title, required String body})? onNotify,
  })  : _classifier = classifier ?? YamnetDangerClassifier(),
        _permissionService = permissionService ?? PermissionService(),
        _onNotify = onNotify ?? NotificationService.instance.showDangerAlert;

  bool get isMonitoring => _isMonitoring;
  bool get inCallMode => _inCallMode;
  bool get backgroundEnabled => _backgroundEnabled;
  double get currentAudioLevel => _currentAudioLevel;
  String? get errorMessage => _errorMessage;
  DangerDetection? get activeAlert => _activeAlert;
  List<DangerDetection> get history => List.unmodifiable(_history);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _backgroundEnabled = prefs.getBool(_kBgEnabled) ?? false;
    if (_backgroundEnabled && await _permissionService.hasMicrophonePermission()) {
      await startMonitoring(inCall: false);
    }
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

    if (_isMonitoring) {
      notifyListeners();
      return true;
    }

    try {
      await _classifier.initialize();
      _recorder ??= AudioRecorder();
      final stream = await _recorder!.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: YamnetDangerClassifier.sampleRate,
          numChannels: 1,
        ),
      );

      _sampleBuffer.clear();
      _samplesSinceLastRun = 0;
      _isMonitoring = true;

      _audioSub = stream.listen(
        _onPcmBytes,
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

  Future<void> stopMonitoring({bool force = false}) async {
    if (!force && _inCallMode) {
      return;
    }
    await _audioSub?.cancel();
    _audioSub = null;
    final recorder = _recorder;
    if (recorder != null && await recorder.isRecording()) {
      await recorder.stop();
    }
    _isMonitoring = false;
    _currentAudioLevel = 0.0;
    _sampleBuffer.clear();
    notifyListeners();
  }

  Future<void> setCallMode(bool active) async {
    _inCallMode = active;
    if (active) {
      await startMonitoring(inCall: true);
    } else if (!_backgroundEnabled) {
      await stopMonitoring(force: true);
    } else {
      notifyListeners();
    }
  }

  Future<void> setBackgroundEnabled(bool enabled) async {
    _backgroundEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kBgEnabled, enabled);
    if (enabled) {
      await startMonitoring(inCall: false);
    } else if (!_inCallMode) {
      await stopMonitoring(force: true);
    } else {
      notifyListeners();
    }
  }

  void _onPcmBytes(Uint8List bytes) {
    processExternalPcm16(bytes);
  }

  void processExternalPcm16(Uint8List bytes) {
    final byteData = ByteData.sublistView(bytes);
    final int sampleCount = bytes.lengthInBytes ~/ 2;
    if (sampleCount == 0) return;

    double sumSquares = 0.0;
    for (int i = 0; i < sampleCount; i++) {
      final int int16Sample = byteData.getInt16(i * 2, Endian.little);
      final double normalized = int16Sample / 32768.0;
      _sampleBuffer.add(normalized);
      sumSquares += normalized * normalized;
    }

    _currentAudioLevel = sqrt(sumSquares / sampleCount).clamp(0.0, 1.0);
    _samplesSinceLastRun += sampleCount;

    if (_sampleBuffer.length > _windowSize) {
      _sampleBuffer.removeRange(0, _sampleBuffer.length - _windowSize);
    }

    notifyListeners();

    if (_sampleBuffer.length == _windowSize &&
        _samplesSinceLastRun >= _hopSize &&
        !_isInferencing) {
      _samplesSinceLastRun = 0;
      _runInference(Float32List.fromList(_sampleBuffer));
    }
  }

  Future<void> _runInference(Float32List window) async {
    _isInferencing = true;
    try {
      final detection = await _classifier.classify(window);
      if (detection != null) {
        _handleDetection(detection);
      }
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    } finally {
      _isInferencing = false;
    }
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

  void _handleDetection(
    DangerDetection detection, {
    bool bypassCooldown = false,
  }) {
    final now = DateTime.now();
    final last = _lastTriggerByType[detection.type];
    if (!bypassCooldown &&
        last != null &&
        now.difference(last) < _cooldownDuration) {
      return;
    }

    _lastTriggerByType[detection.type] = now;
    _activeAlert = detection;
    _history.insert(0, detection);
    if (_history.length > 25) {
      _history.removeLast();
    }

    HapticFeedback.heavyImpact();
    _onNotify(
      title: 'Danger Sound: ${detection.type.title}',
      body:
          '${detection.rawLabel} (${(detection.confidence * 100).round()}%) · ${detection.type.subtitle}',
    );

    _autoDismissTimer?.cancel();
    _autoDismissTimer = Timer(_autoDismissDuration, dismissAlert);
    notifyListeners();
  }

  void dismissAlert() {
    _autoDismissTimer?.cancel();
    _activeAlert = null;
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
