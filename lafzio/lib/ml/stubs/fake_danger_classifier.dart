import 'dart:typed_data';
import '../danger_sound_classifier.dart';

class FakeDangerClassifier implements DangerClassifier {
  DangerType? _queuedType;

  void queueFakeHazard(DangerType type) {
    _queuedType = type;
  }

  @override
  Future<void> initialize() async {}

  @override
  Future<DangerDetection?> classify(Float32List samples) async {
    final type = _queuedType;
    if (type == null) return null;
    _queuedType = null;
    return DangerDetection(
      type: type,
      rawLabel: '${type.title} (Stub)',
      confidence: 0.94,
      timestamp: DateTime.now(),
    );
  }

  @override
  Future<void> dispose() async {}
}