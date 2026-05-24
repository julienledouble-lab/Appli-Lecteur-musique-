import 'package:flutter/material.dart';
import '../models/song.dart';
import '../services/audio_service.dart';
import '../services/playlist_service.dart';
import '../widgets/song_tile.dart';
import 'player_screen.dart';
import 'playlists_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AudioService _audioService = AudioService();
  final PlaylistService _playlistService = PlaylistService();
  List<Song> _songs = [];
  bool _loading = true;
  String? _error;
  bool _showFavoritesOnly = false;

  // Reprise du dernier morceau
  Song? _resumeSong;
  int _resumePositionMs = 0;

  @override
  void initState() {
    super.initState();
    _audioService.favorites.addListener(_rebuild);
    _loadSongs();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  Future<void> _loadSongs() async {
    setState(() {
      _loading = true;
      _error = null;
      _resumeSong = null;
    });
    try {
      final songs = await _audioService.loadSongs();

      if (_audioService.currentSong.value == null && songs.isNotEmpty) {
        final state = await _audioService.getLastState();
        final lastUri = state['songUri'] as String?;
        final lastPositionMs = state['positionMs'] as int? ?? 0;
        if (lastUri != null && lastPositionMs > 10000) {
          final matching = songs.where((s) => s.uri == lastUri);
          if (matching.isNotEmpty) {
            _resumeSong = matching.first;
            _resumePositionMs = lastPositionMs;
          }
        }
      }

      setState(() {
        _songs = songs;
        _loading = false;
        if (songs.isEmpty) {
          _error =
              'Aucun fichier audio trouvé.\n\nVérifiez que des fichiers .mp3, .flac, .m4a, .aac, .wav ou .ogg sont présents dans vos dossiers Music ou Téléchargements.';
        }
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Erreur lors du scan : $e';
      });
    }
  }

  List<Song> get _displayedSongs {
    if (!_showFavoritesOnly) return _songs;
    final favs = _audioService.favorites.value;
    return _songs.where((s) => s.uri != null && favs.contains(s.uri)).toList();
  }

  Future<void> _playSong(int indexInDisplayed) async {
    final song = _displayedSongs[indexInDisplayed];
    final indexInPlaylist = _songs.indexOf(song);
    _audioService.setQueue(_songs);
    try {
      await _audioService.playAt(indexInPlaylist);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Impossible de lire ce fichier : $e'),
          backgroundColor: Colors.red[800],
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _showAddToPlaylist(Song song) {
    final playlists = _playlistService.playlists.value;
    if (playlists.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucune playlist. Créez-en une dans l\'onglet Playlists.')),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E32),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'Ajouter à une playlist',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            ...playlists.map((pl) => ListTile(
                  leading: const Icon(Icons.queue_music, color: Color(0xFF8B5CF6)),
                  title: Text(pl.name),
                  onTap: () async {
                    Navigator.pop(context);
                    if (song.uri == null) return;
                    final added = await _playlistService.addSong(pl.id, song.uri!);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(added
                            ? 'Ajouté à « ${pl.name} »'
                            : 'Déjà présent dans « ${pl.name} »'),
                        duration: const Duration(seconds: 2),
                      ));
                    }
                  },
                )),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _openPlayer() {
    if (_audioService.currentSong.value == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          audioService: _audioService,
          playlistService: _playlistService,
          allSongs: _songs,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _audioService.favorites.removeListener(_rebuild);
    _audioService.dispose();
    _playlistService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: ValueListenableBuilder<Song?>(
        valueListenable: _audioService.currentSong,
        builder: (context, currentSong, _) => Scaffold(
          appBar: AppBar(
            title: const Text(
              'Junius Music',
              style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2),
            ),
            backgroundColor: const Color(0xFF0F0F1A),
            centerTitle: true,
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _loadSongs,
                tooltip: 'Rafraîchir',
              ),
            ],
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Bibliothèque'),
                Tab(text: 'Playlists'),
              ],
              indicatorColor: Color(0xFF8B5CF6),
              labelColor: Color(0xFF8B5CF6),
              unselectedLabelColor: Colors.grey,
            ),
          ),
          body: TabBarView(
            children: [
              _buildLibraryTab(currentSong),
              PlaylistsScreen(
                playlistService: _playlistService,
                audioService: _audioService,
                allSongs: _songs,
              ),
            ],
          ),
          bottomNavigationBar: currentSong != null ? _buildMiniPlayer(currentSong) : null,
        ),
      ),
    );
  }

  Widget _buildLibraryTab(Song? currentSong) {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Chargement des morceaux...'),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.music_off, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 24),
              ElevatedButton(onPressed: _loadSongs, child: const Text('Réessayer')),
            ],
          ),
        ),
      );
    }

    final displayed = _displayedSongs;
    final favs = _audioService.favorites.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_resumeSong != null) _buildResumeBanner(),
        _buildFilterChips(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text(
            '${displayed.length} morceau${displayed.length != 1 ? 's' : ''}',
            style: TextStyle(color: Colors.grey[400], fontSize: 13),
          ),
        ),
        Expanded(
          child: displayed.isEmpty
              ? Center(
                  child: Text(
                    _showFavoritesOnly ? 'Aucun favori pour l\'instant.' : 'Aucun morceau.',
                    style: const TextStyle(color: Colors.grey),
                  ),
                )
              : ListView.builder(
                  itemCount: displayed.length,
                  itemBuilder: (_, index) {
                    final song = displayed[index];
                    return SongTile(
                      song: song,
                      isPlaying: currentSong?.id == song.id,
                      isFavorite: song.uri != null && favs.contains(song.uri),
                      onTap: () => _playSong(index),
                      onToggleFavorite: () => _audioService.toggleFavorite(song),
                      onLongPress: () => _showAddToPlaylist(song),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildFilterChips() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          _chip(label: 'Tous', active: !_showFavoritesOnly, onTap: () => setState(() => _showFavoritesOnly = false)),
          const SizedBox(width: 8),
          _chip(label: '❤️ Favoris', active: _showFavoritesOnly, onTap: () => setState(() => _showFavoritesOnly = true)),
        ],
      ),
    );
  }

  Widget _chip({required String label, required bool active, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF8B5CF6) : const Color(0xFF1E1E32),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : Colors.grey[400],
            fontSize: 13,
            fontWeight: active ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildResumeBanner() {
    final minutes = _resumePositionMs ~/ 60000;
    final seconds = (_resumePositionMs % 60000) ~/ 1000;
    return Container(
      color: const Color(0xFF1E1E32),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.restore, color: Color(0xFF8B5CF6), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _resumeSong!.title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                Text(
                  'depuis $minutes:${seconds.toString().padLeft(2, '0')}',
                  style: TextStyle(color: Colors.grey[400], fontSize: 11),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () async {
              final song = _resumeSong!;
              final position = _resumePositionMs;
              setState(() => _resumeSong = null);
              final index = _songs.indexOf(song);
              if (index >= 0) {
                _audioService.setQueue(_songs);
                await _audioService.playAt(index);
                await _audioService.seekTo(Duration(milliseconds: position));
              }
            },
            child: const Text('Reprendre', style: TextStyle(color: Color(0xFF8B5CF6))),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            color: Colors.grey,
            onPressed: () => setState(() => _resumeSong = null),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniPlayer(Song song) {
    return GestureDetector(
      onTap: _openPlayer,
      child: Container(
        height: 64,
        color: const Color(0xFF1E1E32),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            const Icon(Icons.music_note, color: Color(0xFF8B5CF6)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song.title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  Text(
                    song.artist,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
            StreamBuilder<bool>(
              stream: _audioService.player.playingStream,
              builder: (_, snap) => IconButton(
                icon: Icon((snap.data ?? false) ? Icons.pause : Icons.play_arrow),
                onPressed: _audioService.togglePlayPause,
                color: const Color(0xFF8B5CF6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
