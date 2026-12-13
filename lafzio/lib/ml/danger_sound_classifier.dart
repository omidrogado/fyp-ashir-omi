import 'dart:typed_data';
import 'package:tflite_flutter/tflite_flutter.dart';

enum DangerType {
  siren,
  fireAlarm,
  glassBreak,
  carHorn,
  scream,
}

extension DangerTypeInfo on DangerType {
  String get title {
    switch (this) {
      case DangerType.siren:
        return 'Siren Detected';
      case DangerType.fireAlarm:
        return 'Fire / Smoke Alarm';
      case DangerType.glassBreak:
        return 'Glass Breaking';
      case DangerType.carHorn:
        return 'Car Horn';
      case DangerType.scream:
        return 'Scream Detected';
    }
  }

  String get subtitle {
    switch (this) {
      case DangerType.siren:
        return 'Emergency vehicle or civil siren nearby';
      case DangerType.fireAlarm:
        return 'High-pitched alarm or smoke detector';
      case DangerType.glassBreak:
        return 'Sharp glass shatter sound nearby';
      case DangerType.carHorn:
        return 'Loud vehicle horn detected near you';
      case DangerType.scream:
        return 'Loud distress vocalization detected';
    }
  }
}

class DangerDetection {
  final DangerType type;
  final String rawLabel;
  final double confidence;
  final DateTime timestamp;

  const DangerDetection({
    required this.type,
    required this.rawLabel,
    required this.confidence,
    required this.timestamp,
  });

  String get matchStrengthLabel =>
      confidence >= 0.60 ? 'Strong match' : 'Possible match';
}

abstract class DangerClassifier {
  Future<void> initialize();
  Future<DangerDetection?> classify(Float32List samples);
  Future<void> dispose();
}

class _HazardLabel {
  final DangerType type;
  final String label;
  const _HazardLabel(this.type, this.label);
}

class YamnetDangerClassifier implements DangerClassifier {
  static const int requiredSampleCount = 15600;
  static const int sampleRate = 16000;
  static const String modelAssetPath = 'assets/models/yamnet.tflite';

  final double confidenceThreshold;

  Interpreter? _interpreter;
  IsolateInterpreter? _isolateInterpreter;
  bool _isInitialized = false;

  static const Map<int, _HazardLabel> _hazardIndices = {
    11: _HazardLabel(DangerType.scream, 'Screaming'),
    302: _HazardLabel(DangerType.carHorn, 'Vehicle Horn'),
    312: _HazardLabel(DangerType.carHorn, 'Air / Truck Horn'),
    316: _HazardLabel(DangerType.siren, 'Emergency Vehicle'),
    317: _HazardLabel(DangerType.siren, 'Police Siren'),
    318: _HazardLabel(DangerType.siren, 'Ambulance Siren'),
    319: _HazardLabel(DangerType.siren, 'Fire Engine Siren'),
    382: _HazardLabel(DangerType.fireAlarm, 'Alarm'),
    390: _HazardLabel(DangerType.siren, 'Siren'),
    391: _HazardLabel(DangerType.siren, 'Civil Defense Siren'),
    393: _HazardLabel(DangerType.fireAlarm, 'Smoke Detector'),
    394: _HazardLabel(DangerType.fireAlarm, 'Fire Alarm'),
    435: _HazardLabel(DangerType.glassBreak, 'Glass'),
    437: _HazardLabel(DangerType.glassBreak, 'Glass Shatter'),
  };

  YamnetDangerClassifier({this.confidenceThreshold = 0.28});

  @override
  Future<void> initialize() async {
    if (_isInitialized) return;
    _interpreter = await Interpreter.fromAsset(modelAssetPath);
    _interpreter!.allocateTensors();
    _isolateInterpreter = await IsolateInterpreter.create(
      address: _interpreter!.address,
    );
    _isInitialized = true;
  }

  @override
  Future<DangerDetection?> classify(Float32List samples) async {
    if (!_isInitialized || _interpreter == null || _isolateInterpreter == null) {
      throw StateError('YamnetDangerClassifier must be initialized before use.');
    }

    final Float32List fixedWindow = Float32List(requiredSampleCount);
    final int copyLength = samples.length < requiredSampleCount
        ? samples.length
        : requiredSampleCount;
    for (int i = 0; i < copyLength; i++) {
      fixedWindow[i] = samples[i];
    }

    final inputShape = _interpreter!.getInputTensor(0).shape;
    final Object inputTensor = inputShape.length == 2
        ? [fixedWindow.toList()]
        : fixedWindow.toList();

    final outputTensors = _interpreter!.getOutputTensors();
    final Map<int, Object> outputs = {};
    int scoresTensorIndex = 0;

    for (int i = 0; i < outputTensors.length; i++) {
      final shape = outputTensors[i].shape;
      final totalElements = shape.fold<int>(1, (a, b) => a * b);
      outputs[i] = List<double>.filled(totalElements, 0.0).reshape(shape);
      if (shape.isNotEmpty && shape.last == 521) {
        scoresTensorIndex = i;
      }
    }

    await _isolateInterpreter!.runForMultipleInputs([inputTensor], outputs);

    final scoresShape = outputTensors[scoresTensorIndex].shape;
    final List<double> averagedScores = _extractScores(
      outputs[scoresTensorIndex]!,
      scoresShape,
    );

    DangerDetection? topHazard;
    for (final entry in _hazardIndices.entries) {
      final idx = entry.key;
      if (idx >= averagedScores.length) continue;
      final score = averagedScores[idx];
      if (score >= confidenceThreshold) {
        if (topHazard == null || score > topHazard.confidence) {
          topHazard = DangerDetection(
            type: entry.value.type,
            rawLabel: entry.value.label,
            confidence: score,
            timestamp: DateTime.now(),
          );
        }
      }
    }

    return topHazard;
  }

  List<double> _extractScores(Object rawOutput, List<int> shape) {
    if (shape.length == 1) {
      return (rawOutput as List).cast<double>();
    }
    final rows = rawOutput as List;
    if (rows.isEmpty) {
      return List<double>.filled(521, 0.0);
    }
    final int classCount = shape.last;
    final List<double> meanScores = List<double>.filled(classCount, 0.0);
    for (final row in rows) {
      final list = (row as List).cast<double>();
      for (int c = 0; c < classCount; c++) {
        meanScores[c] += list[c];
      }
    }
    for (int c = 0; c < classCount; c++) {
      meanScores[c] /= rows.length;
    }
    return meanScores;
  }

  @override
  Future<void> dispose() async {
    await _isolateInterpreter?.close();
    _interpreter?.close();
    _isolateInterpreter = null;
    _interpreter = null;
    _isInitialized = false;
  }
}