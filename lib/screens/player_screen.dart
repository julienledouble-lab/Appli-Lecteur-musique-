import 'dart:async';
import 'package:flutter/material.dart' hide RepeatMode;
import '../models/song.dart';
import '../services/audio_service.dart';
import '../services/playlist_service.dart';

class PlayerScreen extends StatefulWidget {
  final AudioService audioService;
  final PlaylistService playlistService;
  final List<Song> allSongs;

  const PlayerScreen({
    super.key,
    required this.audioService,
    required this.playlistService,
    required this.allSongs,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  // Appui long seek
  Timer? _seekTimer;
  int _seekTick = 0;
  String? _seekFeedback;
  Timer? _seekFeedbackTimer;

  @override
  void initState() {
    super.initState();
    widget.audioService.currentSong.addListener(_rebuild);
    widget.audioService.shuffleEnabled.addListener(_rebuild);
    widget.audioService.repeatMode.addListener(_rebuild);
    widget.audioService.favorites.addListener(_rebuild);
    widget.audioService.sleepRemaining.addListener(_rebuild);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _seekTimer?.cancel();
    _seekFeedbackTimer?.cancel();
    widget.audioService.currentSong.removeListener(_rebuild);
    widget.audioService.shuffleEnabled.removeListener(_rebuild);
    widget.audioService.repeatMode.removeListener(_rebuild);
    widget.audioService.favorites.removeListener(_rebuild);
    widget.audioService.sleepRemaining.removeListener(_rebuild);
    super.dispose();
  }

  // --- Seek feedback ---

  void _showFeedback(String text) {
    if (!mounted) return;
    _seekFeedbackTimer?.cancel();
    setState(() => _seekFeedback = text);
    _seekFeedbackTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _seekFeedback = null);
    });
  }

  // --- Appui long seek ---

  void _startSeek(bool forward) {
    _seekTimer?.cancel();
    _seekTick = 0;
    _doSeek(forward);
  }

  void _doSeek(bool forward) {
    final seconds = _seekTick < 4 ? 5 : (_seekTick < 8 ? 10 : 15);
    final offset = Duration(seconds: forward ? seconds : -seconds);
    widget.audioService.seekRelative(offset);
    _showFeedback('${forward ? '+' : '−'}${seconds}s');
    _seekTick++;
    _seekTimer = Timer(const Duration(milliseconds: 400), () => _doSeek(forward));
  }

  void _stopSeek() {
    _seekTimer?.cancel();
  }

  // --- Précédent : retour au début si > 3s, sinon morceau précédent ---

  void _handlePreviousTap() {
    final position = widget.audioService.player.position;
    if (position.inSeconds > 3) {
      widget.audioService.seekTo(Duration.zero);
    } else {
      widget.audioService.playPrevious();
    }
  }

  // --- Add to playlist ---

  void _showAddToPlaylist(Song song) {
    final playlists = widget.playlistService.playlists.value;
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
                    final added = await widget.playlistService.addSong(pl.id, song.uri!);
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

  // --- Sleep timer dialog ---

  void _showSleepTimerDialog() {
    final remaining = widget.audioService.sleepRemaining.value;

    if (remaining != null) {
      final m = remaining.inMinutes;
      final s = remaining.inSeconds % 60;
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E32),
          title: const Text('Minuteur actif'),
          content: Text('Pause dans $m min ${s.toString().padLeft(2, '0')}s'),
          actions: [
            TextButton(
              onPressed: () {
                widget.audioService.cancelSleepTimer();
                Navigator.pop(context);
              },
              child: const Text('Annuler le minuteur', style: TextStyle(color: Colors.red)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fermer'),
            ),
          ],
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E32),
        title: const Text('Minuteur de sommeil'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [15, 30, 45, 60]
              .map(
                (min) => ListTile(
                  title: Text('$min minutes'),
                  onTap: () {
                    widget.audioService.setSleepTimer(Duration(minutes: min));
                    Navigator.pop(context);
                  },
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  // --- Formatage durée ---

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final Song? current = widget.audioService.currentSong.value;
    final int index = widget.audioService.currentIndex;
    final int total = widget.audioService.playlist.length;
    final bool shuffle = widget.audioService.shuffleEnabled.value;
    final RepeatMode repeat = widget.audioService.repeatMode.value;
    final bool fav = current != null && widget.audioService.isFavorite(current);
    final Duration? sleepRem = widget.audioService.sleepRemaining.value;

    if (current == null) {
      return const Scaffold(
        backgroundColor: Color(0xFF0F0F1A),
        body: Center(child: Text('Aucune musique en cours')),
      );
    }

    final bool canPrev = index > 0;
    final bool canNext = shuffle || index < total - 1;

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('En cours', style: TextStyle(fontSize: 14, color: Colors.grey)),
        centerTitle: true,
        actions: [
          if (sleepRem != null)
            TextButton.icon(
              icon: const Icon(Icons.bedtime, size: 16, color: Color(0xFF8B5CF6)),
              label: Text(
                '${sleepRem.inMinutes}:${(sleepRem.inSeconds % 60).toString().padLeft(2, '0')}',
                style: const TextStyle(color: Color(0xFF8B5CF6), fontSize: 12),
              ),
              onPressed: _showSleepTimerDialog,
            )
          else
            IconButton(
              icon: Icon(Icons.bedtime_outlined, color: Colors.grey[600]),
              onPressed: _showSleepTimerDialog,
              tooltip: 'Minuteur',
            ),
          PopupMenuButton<String>(
            color: const Color(0xFF1E1E32),
            onSelected: (action) {
              if (action == 'add_to_playlist') _showAddToPlaylist(current);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'add_to_playlist',
                child: Row(
                  children: [
                    Icon(Icons.playlist_add, size: 20, color: Colors.white),
                    SizedBox(width: 10),
                    Text('Ajouter à une playlist'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: GestureDetector(
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 400) Navigator.pop(context);
        },
        child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Artwork
            Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E32),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.music_note, size: 90, color: Color(0xFF8B5CF6)),
            ),
            const SizedBox(height: 32),

            // Titre + favori
            Row(
              children: [
                Expanded(
                  child: Text(
                    current.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: Icon(
                    fav ? Icons.favorite : Icons.favorite_border,
                    color: fav ? Colors.red[400] : Colors.grey[600],
                  ),
                  onPressed: () => widget.audioService.toggleFavorite(current),
                ),
              ],
            ),
            Text(
              current.artist,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 28),

            // Barre de progression
            StreamBuilder<Duration?>(
              stream: widget.audioService.player.durationStream,
              builder: (_, durSnap) {
                final totalDur = durSnap.data ?? Duration.zero;
                return StreamBuilder<Duration>(
                  stream: widget.audioService.player.positionStream,
                  builder: (_, posSnap) {
                    final pos = posSnap.data ?? Duration.zero;
                    final progress = totalDur.inMilliseconds > 0
                        ? (pos.inMilliseconds / totalDur.inMilliseconds).clamp(0.0, 1.0)
                        : 0.0;
                    return Column(
                      children: [
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                            activeTrackColor: const Color(0xFF8B5CF6),
                            inactiveTrackColor: const Color(0xFF2A2A40),
                            thumbColor: Colors.white,
                            overlayColor: const Color(0x338B5CF6),
                          ),
                          child: Slider(
                            value: progress.toDouble(),
                            onChanged: totalDur.inMilliseconds > 0
                                ? (v) => widget.audioService.seekTo(
                                      Duration(milliseconds: (v * totalDur.inMilliseconds).round()),
                                    )
                                : null,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(_fmt(pos),
                                  style: const TextStyle(color: Colors.grey, fontSize: 12)),
                              Text(
                                totalDur.inMilliseconds > 0 ? _fmt(totalDur) : '--:--',
                                style: const TextStyle(color: Colors.grey, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 16),

            // Feedback seek
            SizedBox(
              height: 20,
              child: _seekFeedback != null
                  ? Text(
                      _seekFeedback!,
                      style: const TextStyle(
                        color: Color(0xFF8B5CF6),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: 8),

            // Contrôles : shuffle | prev | play/pause | next | repeat
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Aléatoire
                IconButton(
                  icon: Icon(
                    Icons.shuffle,
                    color: shuffle ? const Color(0xFF8B5CF6) : Colors.grey[600],
                  ),
                  onPressed: widget.audioService.toggleShuffle,
                ),

                // Précédent (appui long = reculer dans le morceau)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: canPrev ? _handlePreviousTap : null,
                  onLongPressStart: (_) => _startSeek(false),
                  onLongPressEnd: (_) => _stopSeek(),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      Icons.skip_previous,
                      size: 38,
                      color: canPrev ? Colors.white : Colors.grey[700],
                    ),
                  ),
                ),

                // Play / Pause
                StreamBuilder<bool>(
                  stream: widget.audioService.player.playingStream,
                  builder: (_, snap) {
                    final playing = snap.data ?? false;
                    return GestureDetector(
                      onTap: widget.audioService.togglePlayPause,
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: const BoxDecoration(
                          color: Color(0xFF8B5CF6),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          playing ? Icons.pause : Icons.play_arrow,
                          size: 36,
                          color: Colors.white,
                        ),
                      ),
                    );
                  },
                ),

                // Suivant (appui long = avancer dans le morceau)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: canNext ? widget.audioService.playNext : null,
                  onLongPressStart: (_) => _startSeek(true),
                  onLongPressEnd: (_) => _stopSeek(),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      Icons.skip_next,
                      size: 38,
                      color: canNext ? Colors.white : Colors.grey[700],
                    ),
                  ),
                ),

                // Répétition (3 états)
                IconButton(
                  icon: Icon(
                    repeat == RepeatMode.one ? Icons.repeat_one : Icons.repeat,
                    color: repeat == RepeatMode.off
                        ? Colors.grey[600]
                        : const Color(0xFF8B5CF6),
                  ),
                  onPressed: widget.audioService.cycleRepeatMode,
                ),
              ],
            ),
          ],
        ),
        ),
      ),
    );
  }
}
