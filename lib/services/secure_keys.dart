import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stores the user's Gemini API key in Android Keystore-backed secure storage.
class SecureKeys {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _geminiKey = 'taskies_gemini_api_key';

  Future<String> readGeminiKey() async {
    try {
      return await _storage.read(key: _geminiKey) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> saveGeminiKey(String value) async {
    try {
      final v = value.trim();
      if (v.isEmpty) {
        await _storage.delete(key: _geminiKey);
      } else {
        await _storage.write(key: _geminiKey, value: v);
      }
    } catch (_) {
      // Secure storage can fail on a broken keystore; the app still works for this session.
    }
  }
}
