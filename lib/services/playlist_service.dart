import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/playlist.dart';

class PlaylistService {
  static const _key = 'playlists_v1';

  final ValueNotifier<List<Playlist>> playlists = ValueNotifier([]);

  PlaylistService() {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      playlists.value = Playlist.listFromJson(raw);
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, Playlist.listToJson(playlists.value));
  }

  bool isNameValid(String name, {String? excludeId}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    return !playlists.value.any(
      (p) => p.name.toLowerCase() == trimmed.toLowerCase() && p.id != excludeId,
    );
  }

  Future<Playlist> create(String name) async {
    final playlist = Playlist(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name.trim(),
      songUris: [],
      createdAt: DateTime.now(),
    );
    playlists.value = [...playlists.value, playlist];
    await _save();
    return playlist;
  }

  Future<void> rename(String id, String newName) async {
    playlists.value = playlists.value
        .map((p) => p.id == id ? p.copyWith(name: newName.trim()) : p)
        .toList();
    await _save();
  }

  Future<void> delete(String id) async {
    playlists.value = playlists.value.where((p) => p.id != id).toList();
    await _save();
  }

  /// Returns false if the song is already in the playlist.
  Future<bool> addSong(String playlistId, String uri) async {
    final playlist = playlists.value.firstWhere((p) => p.id == playlistId);
    if (playlist.songUris.contains(uri)) return false;
    final updated = playlist.copyWith(songUris: [...playlist.songUris, uri]);
    playlists.value = playlists.value
        .map((p) => p.id == playlistId ? updated : p)
        .toList();
    await _save();
    return true;
  }

  Future<void> removeSong(String playlistId, String uri) async {
    final playlist = playlists.value.firstWhere((p) => p.id == playlistId);
    final updated = playlist.copyWith(
      songUris: playlist.songUris.where((u) => u != uri).toList(),
    );
    playlists.value = playlists.value
        .map((p) => p.id == playlistId ? updated : p)
        .toList();
    await _save();
  }

  void dispose() {
    playlists.dispose();
  }
}
