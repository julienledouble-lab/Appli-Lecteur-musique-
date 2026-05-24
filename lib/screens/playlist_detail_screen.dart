import 'package:flutter/material.dart';
import '../models/playlist.dart';
import '../models/song.dart';
import '../services/playlist_service.dart';
import '../services/audio_service.dart';
import 'player_screen.dart';

class PlaylistDetailScreen extends StatefulWidget {
  final Playlist playlist;
  final PlaylistService playlistService;
  final AudioService audioService;
  final List<Song> allSongs;

  const PlaylistDetailScreen({
    super.key,
    required this.playlist,
    required this.playlistService,
    required this.audioService,
    required this.allSongs,
  });

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  @override
  void initState() {
    super.initState();
    widget.playlistService.playlists.addListener(_rebuild);
    widget.audioService.currentSong.addListener(_rebuild);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.playlistService.playlists.removeListener(_rebuild);
    widget.audioService.currentSong.removeListener(_rebuild);
    super.dispose();
  }

  Playlist get _current => widget.playlistService.playlists.value
      .firstWhere((p) => p.id == widget.playlist.id, orElse: () => widget.playlist);

  List<Song?> _resolvedSongs() {
    final uris = _current.songUris;
    return uris.map((uri) {
      try {
        return widget.allSongs.firstWhere((s) => s.uri == uri);
      } catch (_) {
        return null;
      }
    }).toList();
  }

  Future<void> _playAll() async {
    final songs = _resolvedSongs().whereType<Song>().toList();
    if (songs.isEmpty) return;
    widget.audioService.setQueue(songs);
    try {
      await widget.audioService.playAt(0);
    } catch (_) {}
  }

  void _showRemoveDialog(String uri, String title) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E32),
        title: const Text('Retirer de la playlist'),
        content: Text('Retirer « $title » de cette playlist ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () async {
              await widget.playlistService.removeSong(_current.id, uri);
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Retirer', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _openPlayer() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          audioService: widget.audioService,
          playlistService: widget.playlistService,
          allSongs: widget.allSongs,
        ),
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
              stream: widget.audioService.player.playingStream,
              builder: (_, snap) => IconButton(
                icon: Icon((snap.data ?? false) ? Icons.pause : Icons.play_arrow),
                onPressed: widget.audioService.togglePlayPause,
                color: const Color(0xFF8B5CF6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final playlist = _current;
    final resolved = _resolvedSongs();
    final currentSong = widget.audioService.currentSong.value;
    final available = resolved.whereType<Song>().length;

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(playlist.name, overflow: TextOverflow.ellipsis),
        centerTitle: true,
      ),
      bottomNavigationBar: currentSong != null ? _buildMiniPlayer(currentSong) : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                Text(
                  '$available morceau${available != 1 ? 'x' : ''}',
                  style: TextStyle(color: Colors.grey[400], fontSize: 13),
                ),
                const Spacer(),
                if (available > 0)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8B5CF6),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    ),
                    onPressed: _playAll,
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: const Text('Lire tout'),
                  ),
              ],
            ),
          ),
          Expanded(
            child: resolved.isEmpty
                ? Center(
                    child: Text(
                      'Playlist vide',
                      style: TextStyle(color: Colors.grey[500]),
                    ),
                  )
                : ListView.builder(
                    itemCount: resolved.length,
                    itemBuilder: (_, i) {
                      final uri = playlist.songUris[i];
                      final song = resolved[i];
                      if (song == null) {
                        return ListTile(
                          leading: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E1E32),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.broken_image, color: Colors.grey, size: 20),
                          ),
                          title: Text(
                            uri.split('/').last,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.grey, fontSize: 13),
                          ),
                          subtitle: const Text(
                            'Fichier introuvable',
                            style: TextStyle(color: Colors.red, fontSize: 11),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                            onPressed: () => _showRemoveDialog(uri, uri.split('/').last),
                          ),
                        );
                      }
                      final isPlaying = currentSong?.id == song.id;
                      return ListTile(
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: isPlaying ? const Color(0xFF8B5CF6) : const Color(0xFF1E1E32),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            isPlaying ? Icons.equalizer : Icons.music_note,
                            color: isPlaying ? Colors.white : Colors.grey,
                            size: 22,
                          ),
                        ),
                        title: Text(
                          song.title,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: isPlaying ? FontWeight.bold : FontWeight.normal,
                            color: isPlaying ? const Color(0xFF8B5CF6) : Colors.white,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          song.artist,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.grey[500], fontSize: 12),
                        ),
                        onTap: () async {
                          final songs = resolved.whereType<Song>().toList();
                          final indexInAvailable = songs.indexOf(song);
                          if (indexInAvailable < 0) return;
                          widget.audioService.setQueue(songs);
                          try {
                            await widget.audioService.playAt(indexInAvailable);
                          } catch (_) {}
                        },
                        trailing: IconButton(
                          icon: Icon(Icons.remove_circle_outline, color: Colors.grey[600]),
                          onPressed: () => _showRemoveDialog(uri, song.title),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
