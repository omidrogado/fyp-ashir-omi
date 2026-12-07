import 'package:flutter/services.dart';

/// Plays Lafzio's bundled message tone and looping incoming-call ringtone via Android MediaPlayer.
class SoundService {
  SoundService._();

  static const _channel = MethodChannel('com.lafzio.sounds');

  static Future<void> playMessageTone() async {
    try {
      await _channel.invokeMethod<void>('playMessageTone');
    } on MissingPluginException {
      // Ignored in unit tests / non-Android targets
    }
  }

  static Future<void> startRingtone() async {
    try {
      await _channel.invokeMethod<void>('startRingtone');
    } on MissingPluginException {
      // Ignored in unit tests / non-Android targets
    }
  }

  static Future<void> stopRingtone() async {
    try {
      await _channel.invokeMethod<void>('stopRingtone');
    } on MissingPluginException {
      // Ignored in unit tests / non-Android targets
    }
  }
}
