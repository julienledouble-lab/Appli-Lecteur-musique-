import 'dart:convert';

class Playlist {
  final String id;
  final String name;
  final List<String> songUris;
  final DateTime createdAt;

  const Playlist({
    required this.id,
    required this.name,
    required this.songUris,
    required this.createdAt,
  });

  Playlist copyWith({String? name, List<String>? songUris}) {
    return Playlist(
      id: id,
      name: name ?? this.name,
      songUris: songUris ?? this.songUris,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'songUris': songUris,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Playlist.fromJson(Map<String, dynamic> json) => Playlist(
        id: json['id'] as String,
        name: json['name'] as String,
        songUris: List<String>.from(json['songUris'] as List),
        createdAt: DateTime.parse(json['createdAt'] as String),
      );

  static List<Playlist> listFromJson(String raw) {
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => Playlist.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  static String listToJson(List<Playlist> playlists) =>
      jsonEncode(playlists.map((p) => p.toJson()).toList());
}
