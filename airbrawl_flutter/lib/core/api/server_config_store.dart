import 'package:shared_preferences/shared_preferences.dart';

/// Persists the optional Server URL override (mobile/desktop LAN testing) and
/// anonymous AirBrawl session token on device.
class ServerConfigStore {
  static const String _urlKey = 'airbrawl_server_url_override_v1';
  static const String _tokenKey = 'airbrawl_player_token_v1';

  Future<String?> loadServerUrlOverride() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_urlKey)?.trim();
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  Future<void> saveServerUrlOverride(String? url) async {
    final prefs = await SharedPreferences.getInstance();
    final clean = url?.trim();
    if (clean == null || clean.isEmpty) {
      await prefs.remove(_urlKey);
    } else {
      await prefs.setString(_urlKey, clean);
    }
  }

  Future<String?> loadPlayerToken() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_tokenKey)?.trim();
    return (raw == null || raw.isEmpty) ? null : raw;
  }

  Future<void> savePlayerToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  Future<void> clearPlayerToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }
}
