class Song {
  final int id;
  final String title;
  final String artist;
  final String album;
  final String? uri;
  final int duration; // milliseconds

  const Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    this.uri,
    required this.duration,
  });

  String get durationFormatted {
    final minutes = duration ~/ 60000;
    final seconds = (duration % 60000) ~/ 1000;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}
