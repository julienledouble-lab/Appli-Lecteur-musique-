import 'package:flutter/material.dart';
import '../models/playlist.dart';
import '../services/playlist_service.dart';
import '../services/audio_service.dart';
import '../models/song.dart';
import 'playlist_detail_screen.dart';

class PlaylistsScreen extends StatefulWidget {
  final PlaylistService playlistService;
  final AudioService audioService;
  final List<Song> allSongs;

  const PlaylistsScreen({
    super.key,
    required this.playlistService,
    required this.audioService,
    required this.allSongs,
  });

  @override
  State<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends State<PlaylistsScreen> {
  @override
  void initState() {
    super.initState();
    widget.playlistService.playlists.addListener(_rebuild);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.playlistService.playlists.removeListener(_rebuild);
    super.dispose();
  }

  void _showCreateDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E32),
          title: const Text('Nouvelle playlist'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Nom de la playlist'),
            onChanged: (_) => setDlg(() {}),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            TextButton(
              onPressed: widget.playlistService.isNameValid(controller.text)
                  ? () async {
                      await widget.playlistService.create(controller.text);
                      if (ctx.mounted) Navigator.pop(ctx);
                    }
                  : null,
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );
  }

  void _showRenameDialog(Playlist playlist) {
    final controller = TextEditingController(text: playlist.name);
    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E32),
          title: const Text('Renommer'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Nouveau nom'),
            onChanged: (_) => setDlg(() {}),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            TextButton(
              onPressed: widget.playlistService
                      .isNameValid(controller.text, excludeId: playlist.id)
                  ? () async {
                      await widget.playlistService.rename(playlist.id, controller.text);
                      if (ctx.mounted) Navigator.pop(ctx);
                    }
                  : null,
              child: const Text('Renommer'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteDialog(Playlist playlist) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E32),
        title: const Text('Supprimer la playlist'),
        content: Text('Supprimer « ${playlist.name} » ? Les fichiers ne seront pas supprimés.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () async {
              await widget.playlistService.delete(playlist.id);
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Supprimer', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _openPlaylist(Playlist playlist) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlaylistDetailScreen(
          playlist: playlist,
          playlistService: widget.playlistService,
          audioService: widget.audioService,
          allSongs: widget.allSongs,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final playlists = widget.playlistService.playlists.value;

    final content = playlists.isEmpty
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.queue_music, size: 64, color: Colors.grey[700]),
                const SizedBox(height: 16),
                Text(
                  'Aucune playlist',
                  style: TextStyle(color: Colors.grey[500], fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  'Appuyez sur + pour en créer une',
                  style: TextStyle(color: Colors.grey[700], fontSize: 13),
                ),
              ],
            ),
          )
        : ListView.builder(
            itemCount: playlists.length,
            itemBuilder: (_, i) {
              final pl = playlists[i];
              return ListTile(
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E32),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.queue_music, color: Color(0xFF8B5CF6), size: 22),
                ),
                title: Text(
                  pl.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: Text(
                  '${pl.songUris.length} morceau${pl.songUris.length != 1 ? 'x' : ''}',
                  style: TextStyle(color: Colors.grey[500], fontSize: 12),
                ),
                onTap: () => _openPlaylist(pl),
                trailing: PopupMenuButton<String>(
                  color: const Color(0xFF1E1E32),
                  icon: Icon(Icons.more_vert, color: Colors.grey[600]),
                  onSelected: (action) {
                    if (action == 'rename') _showRenameDialog(pl);
                    if (action == 'delete') _showDeleteDialog(pl);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Renommer')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Supprimer', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              );
            },
          );

    return Stack(
      children: [
        content,
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton(
            onPressed: _showCreateDialog,
            backgroundColor: const Color(0xFF8B5CF6),
            child: const Icon(Icons.add),
          ),
        ),
      ],
    );
  }
}
