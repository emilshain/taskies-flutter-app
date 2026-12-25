import 'native_bridge.dart';

/// Stores the user's Gemini API key in Android Keystore-backed storage
/// (AES-GCM encryption in MainActivity, value stored in private shared prefs).
class SecureKeys {
  static const String _geminiKey = 'gemini_api_key';

  Future<String> readGeminiKey() async {
    try {
      return await NativeBridge.getSecret(_geminiKey);
    } catch (_) {
      return '';
    }
  }

  Future<void> saveGeminiKey(String value) async {
    try {
      await NativeBridge.setSecret(_geminiKey, value.trim());
    } catch (_) {
      // Never let a broken keystore block saving other settings.
    }
  }
}
