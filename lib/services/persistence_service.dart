import 'package:shared_preferences/shared_preferences.dart';

class PersistenceService {
  static const _favoritesKey = 'favorites';
  static const _lastSongUriKey = 'last_song_uri';
  static const _lastPositionKey = 'last_position_ms';
  static const _shuffleKey = 'shuffle_enabled';
  static const _repeatKey = 'repeat_mode_index';

  Future<Set<String>> loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_favoritesKey)?.toSet() ?? {};
  }

  Future<void> saveFavorites(Set<String> favorites) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favoritesKey, favorites.toList());
  }

  Future<void> saveLastState({
    String? songUri,
    int? positionMs,
    bool? shuffleEnabled,
    int? repeatModeIndex,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (songUri != null) await prefs.setString(_lastSongUriKey, songUri);
    if (positionMs != null) await prefs.setInt(_lastPositionKey, positionMs);
    if (shuffleEnabled != null) await prefs.setBool(_shuffleKey, shuffleEnabled);
    if (repeatModeIndex != null) await prefs.setInt(_repeatKey, repeatModeIndex);
  }

  Future<Map<String, dynamic>> loadLastState() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'songUri': prefs.getString(_lastSongUriKey),
      'positionMs': prefs.getInt(_lastPositionKey) ?? 0,
      'shuffleEnabled': prefs.getBool(_shuffleKey) ?? false,
      'repeatModeIndex': prefs.getInt(_repeatKey) ?? 0,
    };
  }
}
