import 'package:flutter/services.dart';

/// Calls the native helpers in MainActivity.kt: launch apps, bring Taskies to
/// the front, Keystore-backed secret storage and system speech recognition.
class NativeBridge {
  static const MethodChannel _channel = MethodChannel('com.emilshain.taskies/native');

  /// Set from `main()`; receives a character id ('josh' or 'hope') when the
  /// native activity asks the UI to open that chat.
  static void Function(String character)? onOpenChat;

  /// Dictation callbacks (set by the chat screen while it is visible).
  static void Function(String text)? onSpeechText;
  static void Function(String status)? onSpeechStatus;

  /// Registers the handler that receives calls from MainActivity.
  static void attach() {
    _channel.setMethodCallHandler((call) async {
      final args = call.arguments;
      if (call.method == 'openChat') {
        final raw = args is Map ? (args['character']?.toString() ?? 'josh') : 'josh';
        onOpenChat?.call(raw);
      } else if (call.method == 'onSpeechResult') {
        final text = args is Map ? (args['text']?.toString() ?? '') : '';
        if (text.isNotEmpty) onSpeechText?.call(text);
      } else if (call.method == 'onSpeechStatus') {
        final status = args is Map ? (args['status']?.toString() ?? '') : '';
        if (status.isNotEmpty) onSpeechStatus?.call(status);
      }
      return null;
    });
  }

  /// Launches an installed app by package name. Returns false if it is not installed.
  static Future<bool> openApp(String package) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openApp', {'package': package});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Brings the main Taskies activity to the front (used when a floating
  /// character is tapped while another app is open).
  static Future<void> bringToFront({String? character}) async {
    try {
      await _channel.invokeMethod('openMain', {'character': character});
    } catch (_) {
      // Not on Android (tests) or channel missing: nothing to do.
    }
  }

  /// Starts dictation with the Android speech recognizer.
  static Future<void> startSpeech() async {
    try {
      await _channel.invokeMethod('startSpeech');
    } catch (_) {
      onSpeechStatus?.call('unavailable');
    }
  }

  /// Stops dictation.
  static Future<void> stopSpeech() async {
    try {
      await _channel.invokeMethod('stopSpeech');
    } catch (_) {}
  }

  /// Reads an encrypted secret (returns '' if missing or unavailable).
  static Future<String> getSecret(String key) async {
    try {
      return await _channel.invokeMethod<String>('getSecret', {'key': key}) ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Encrypts and stores a secret; an empty value removes it.
  static Future<void> setSecret(String key, String value) async {
    try {
      await _channel.invokeMethod('setSecret', {'key': key, 'value': value});
    } catch (_) {}
  }
}
