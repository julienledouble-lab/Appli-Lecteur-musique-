import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path/path.dart' as p;
import '../models/song.dart';
import 'persistence_service.dart';

enum RepeatMode { off, all, one }

class AudioService {
  final AudioPlayer _player = AudioPlayer();
  final PersistenceService _persistence = PersistenceService();
  final Random _random = Random();

  List<Song> _playlist = [];
  int _currentIndex = -1;

  final ValueNotifier<Song?> currentSong = ValueNotifier(null);
  final ValueNotifier<bool> shuffleEnabled = ValueNotifier(false);
  final ValueNotifier<RepeatMode> repeatMode = ValueNotifier(RepeatMode.off);
  final ValueNotifier<Set<String>> favorites = ValueNotifier({});
  final ValueNotifier<Duration?> sleepRemaining = ValueNotifier(null);

  Timer? _sleepTimer;
  Timer? _sleepCountdown;
  Timer? _positionSaveTimer;
  StreamSubscription? _playerStateSubscription;
  bool _wasPlaying = false;

  AudioPlayer get player => _player;
  List<Song> get playlist => List.unmodifiable(_playlist);
  int get currentIndex => _currentIndex;

  AudioService() {
    _playerStateSubscription = _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _onSongCompleted();
      }
      // Sauvegarde quand la lecture passe en pause
      if (_wasPlaying && !state.playing &&
          state.processingState == ProcessingState.ready &&
          _currentIndex >= 0) {
        _saveState();
      }
      _wasPlaying = state.playing;
    });
    // Sauvegarde de position toutes les 15 secondes pendant la lecture
    _positionSaveTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_player.playing && _currentIndex >= 0) _saveState();
    });
    _loadPersistedSettings();
  }

  Future<void> _loadPersistedSettings() async {
    final state = await _persistence.loadLastState();
    shuffleEnabled.value = state['shuffleEnabled'] as bool? ?? false;
    final repeatIndex = state['repeatModeIndex'] as int? ?? 0;
    repeatMode.value = RepeatMode.values[repeatIndex.clamp(0, RepeatMode.values.length - 1)];
    favorites.value = await _persistence.loadFavorites();
  }

  Future<bool> requestPermissions() async {
    final audio = await Permission.audio.request();
    if (audio.isGranted) return true;
    final storage = await Permission.storage.request();
    return storage.isGranted;
  }

  Future<List<Song>> loadSongs() async {
    final granted = await requestPermissions();
    if (!granted) {
      debugPrint('[JuniusMusic] Permissions refusées');
      return [];
    }

    const extensions = {'.mp3', '.wav', '.m4a', '.aac', '.flac', '.ogg'};
    final songs = <Song>[];
    final seen = <String>{};

    final scanPaths = [
      '/storage/emulated/0/Music',
      '/storage/emulated/0/Download',
      '/storage/emulated/0/Documents',
      '/sdcard/Music',
      '/sdcard/Download',
    ];

    for (final dirPath in scanPaths) {
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        debugPrint('[JuniusMusic] Absent: $dirPath');
        continue;
      }
      debugPrint('[JuniusMusic] Scan: $dirPath');
      try {
        await for (final entity in dir.list(recursive: true, followLinks: false)) {
          if (entity is File && !seen.contains(entity.path)) {
            final ext = p.extension(entity.path).toLowerCase();
            if (extensions.contains(ext)) {
              seen.add(entity.path);
              songs.add(Song(
                id: entity.path.hashCode,
                title: p.basenameWithoutExtension(entity.path),
                artist: 'Artiste inconnu',
                album: 'Album inconnu',
                uri: entity.path,
                duration: 0,
              ));
            }
          }
        }
      } catch (e) {
        debugPrint('[JuniusMusic] Erreur scan $dirPath: $e');
      }
    }

    songs.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    debugPrint('[JuniusMusic] ${songs.length} fichiers audio trouvés');
    _playlist = songs;
    return songs;
  }

  Future<void> playAt(int index) async {
    if (index < 0 || index >= _playlist.length) return;
    final song = _playlist[index];
    if (song.uri == null) return;
    try {
      await _player.setFilePath(song.uri!);
      await _player.play();
      _currentIndex = index;
      currentSong.value = song;
      _saveState();
      debugPrint('[JuniusMusic] Lecture: ${song.title}');
    } catch (e) {
      debugPrint('[JuniusMusic] Erreur lecture "${song.title}": $e');
      rethrow;
    }
  }

  void _onSongCompleted() {
    if (_playlist.isEmpty) return;
    switch (repeatMode.value) {
      case RepeatMode.one:
        playAt(_currentIndex);
      case RepeatMode.all:
        if (shuffleEnabled.value) {
          _playRandom();
        } else {
          playAt((_currentIndex + 1) % _playlist.length);
        }
      case RepeatMode.off:
        if (shuffleEnabled.value) {
          _playRandom();
        } else if (_currentIndex < _playlist.length - 1) {
          playAt(_currentIndex + 1);
        } else {
          debugPrint('[JuniusMusic] Fin de la liste.');
        }
    }
  }

  void _playRandom() {
    if (_playlist.isEmpty) return;
    if (_playlist.length == 1) {
      playAt(0);
      return;
    }
    int next;
    do {
      next = _random.nextInt(_playlist.length);
    } while (next == _currentIndex);
    playAt(next);
  }

  void playNext() {
    if (_playlist.isEmpty) return;
    if (shuffleEnabled.value) {
      _playRandom();
    } else if (_currentIndex < _playlist.length - 1) {
      playAt(_currentIndex + 1);
    }
  }

  void playPrevious() {
    if (_currentIndex > 0) playAt(_currentIndex - 1);
  }

  void toggleShuffle() {
    shuffleEnabled.value = !shuffleEnabled.value;
    _saveState();
  }

  void cycleRepeatMode() {
    const modes = RepeatMode.values;
    repeatMode.value = modes[(repeatMode.value.index + 1) % modes.length];
    _saveState();
  }

  // --- Favoris ---

  bool isFavorite(Song song) => favorites.value.contains(song.uri);

  void toggleFavorite(Song song) {
    if (song.uri == null) return;
    final updated = Set<String>.from(favorites.value);
    if (updated.contains(song.uri)) {
      updated.remove(song.uri);
    } else {
      updated.add(song.uri!);
    }
    favorites.value = updated;
    _persistence.saveFavorites(updated);
  }

  // --- Sleep timer ---

  void setSleepTimer(Duration duration) {
    _sleepTimer?.cancel();
    _sleepCountdown?.cancel();

    final endTime = DateTime.now().add(duration);
    sleepRemaining.value = duration;

    _sleepCountdown = Timer.periodic(const Duration(seconds: 1), (_) {
      final remaining = endTime.difference(DateTime.now());
      if (remaining.isNegative) {
        sleepRemaining.value = Duration.zero;
        _sleepCountdown?.cancel();
      } else {
        sleepRemaining.value = remaining;
      }
    });

    _sleepTimer = Timer(duration, () {
      _player.pause();
      sleepRemaining.value = null;
      _sleepCountdown?.cancel();
    });
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepCountdown?.cancel();
    sleepRemaining.value = null;
  }

  // --- Contrôles ---

  Future<void> togglePlayPause() async {
    _player.playing ? await _player.pause() : await _player.play();
  }

  Future<void> seekTo(Duration position) async {
    await _player.seek(position);
  }

  Future<void> seekRelative(Duration offset) async {
    final total = _player.duration;
    if (total == null || total == Duration.zero) return;
    final targetMs = (_player.position.inMilliseconds + offset.inMilliseconds)
        .clamp(0, total.inMilliseconds);
    await _player.seek(Duration(milliseconds: targetMs));
  }

  // --- Persistance ---

  void _saveState() {
    _persistence.saveLastState(
      songUri: currentSong.value?.uri,
      positionMs: _player.position.inMilliseconds,
      shuffleEnabled: shuffleEnabled.value,
      repeatModeIndex: repeatMode.value.index,
    );
  }

  void setQueue(List<Song> songs) {
    _playlist = List<Song>.from(songs);
    _currentIndex = -1;
  }

  Future<Map<String, dynamic>> getLastState() => _persistence.loadLastState();

  void dispose() {
    _playerStateSubscription?.cancel();
    _positionSaveTimer?.cancel();
    _sleepTimer?.cancel();
    _sleepCountdown?.cancel();
    currentSong.dispose();
    shuffleEnabled.dispose();
    repeatMode.dispose();
    favorites.dispose();
    sleepRemaining.dispose();
    _player.dispose();
  }
}
