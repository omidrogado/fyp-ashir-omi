import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../../ml/danger_sound_classifier.dart';

/// Shared PCM16 sliding-window audio processor and YAMNet hazard detector used
/// by both in-app call monitoring and the background foreground-service engine.
class PcmDangerDetector {
  static const int windowSize = YamnetDangerClassifier.requiredSampleCount;
  static const int hopSize = 7800;
  static const Duration cooldownDuration = Duration(seconds: 4);

  final DangerClassifier _classifier;
  final void Function(DangerDetection detection) _onDetected;
  final void Function(Object error)? _onError;
  final void Function()? _onLevelChanged;

  final List<double> _sampleBuffer = [];
  final Map<DangerType, DateTime> _lastTriggerByType = {};
  bool _isInferencing = false;
  int _samplesSinceLastRun = 0;
  double _currentAudioLevel = 0.0;

  PcmDangerDetector({
    required DangerClassifier classifier,
    required void Function(DangerDetection detection) onDetected,
    void Function(Object error)? onError,
    void Function()? onLevelChanged,
  })  : _classifier = classifier,
        _onDetected = onDetected,
        _onError = onError,
        _onLevelChanged = onLevelChanged;

  double get currentAudioLevel => _currentAudioLevel;

  Future<void> initialize() => _classifier.initialize();

  void reset() {
    _sampleBuffer.clear();
    _samplesSinceLastRun = 0;
    _currentAudioLevel = 0.0;
  }

  /// Processes little-endian 16-bit mono PCM bytes at 16 kHz and triggers
  /// YAMNet inference every [hopSize] samples once [windowSize] is filled.
  void processPcm16(Uint8List bytes) {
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

    if (_sampleBuffer.length > windowSize) {
      _sampleBuffer.removeRange(0, _sampleBuffer.length - windowSize);
    }

    _onLevelChanged?.call();

    if (_sampleBuffer.length == windowSize &&
        _samplesSinceLastRun >= hopSize &&
        !_isInferencing) {
      _samplesSinceLastRun = 0;
      _runInference(Float32List.fromList(_sampleBuffer));
    }
  }

  bool shouldEmit(DangerType type, {DateTime? now}) {
    final ts = now ?? DateTime.now();
    final last = _lastTriggerByType[type];
    if (last != null && ts.difference(last) < cooldownDuration) {
      return false;
    }
    _lastTriggerByType[type] = ts;
    return true;
  }

  Future<void> _runInference(Float32List window) async {
    _isInferencing = true;
    try {
      final detection = await _classifier.classify(window);
      if (detection != null && shouldEmit(detection.type)) {
        _onDetected(detection);
      }
    } catch (e) {
      _onError?.call(e);
    } finally {
      _isInferencing = false;
    }
  }
}

/// Entry logic invoked by the lightweight headless FlutterEngine inside
/// Android's `DangerMonitorService` so YAMNet runs even when the UI is closed.
Future<void> runDangerMonitorBackground() async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.lafzio.danger_bg');

  final detector = PcmDangerDetector(
    classifier: YamnetDangerClassifier(),
    onDetected: (detection) {
      channel.invokeMethod<void>('onDangerDetected', {
        'type': detection.type.name,
        'title': detection.type.title,
        'subtitle': detection.type.subtitle,
        'raw_label': detection.rawLabel,
        'confidence': detection.confidence,
        'timestamp_ms': detection.timestamp.millisecondsSinceEpoch,
      }).catchError((_) {});
    },
    onError: (err) {
      channel.invokeMethod<void>('onError', {'message': err.toString()}).catchError((_) {});
    },
  );

  await detector.initialize();

  channel.setMethodCallHandler((call) async {
    if (call.method == 'processPcm') {
      final bytes = call.arguments;
      if (bytes is Uint8List) {
        detector.processPcm16(bytes);
      }
    } else if (call.method == 'reset') {
      detector.reset();
    }
  });

  await channel.invokeMethod<void>('ready');
}
