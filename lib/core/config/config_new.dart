import 'package:shared_preferences/shared_preferences.dart';

class Config_new {
  static const String defaultBaseUrl = "http://192.168.1.164:8080";
  static const String _prefKey = 'backend_base_url';

  static String _baseUrl = defaultBaseUrl;

  static String get baseUrl => _baseUrl;
  static String get tallyApiUrl => "$_baseUrl/api/tally";

  static Future<void> loadSavedBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefKey);
    if (saved != null && saved.trim().isNotEmpty) {
      _baseUrl = _normalizeUrl(saved);
    }
  }

  static Future<void> setBaseUrl(String url) async {
    final normalized = _normalizeUrl(url);
    _baseUrl = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, normalized);
  }

  static Future<void> resetBaseUrl() async {
    _baseUrl = defaultBaseUrl;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKey);
  }

  static String _normalizeUrl(String url) {
    var trimmed = url.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }
}
