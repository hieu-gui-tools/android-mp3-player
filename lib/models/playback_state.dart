import 'dart:convert';

class PlaybackState {
  final String rootPath;
  final String playlistName;
  final String audioPath;
  final int positionMs;

  const PlaybackState({
    required this.rootPath,
    required this.playlistName,
    required this.audioPath,
    required this.positionMs,
  });

  Map<String, dynamic> toJson() => {
        'rootPath': rootPath,
        'playlistName': playlistName,
        'audioPath': audioPath,
        'positionMs': positionMs,
      };

  factory PlaybackState.fromJson(Map<String, dynamic> json) => PlaybackState(
        rootPath: json['rootPath'] as String? ?? '',
        playlistName: json['playlistName'] as String? ?? '',
        audioPath: json['audioPath'] as String? ?? '',
        positionMs: (json['positionMs'] as num?)?.toInt() ?? 0,
      );

  String encode() => jsonEncode(toJson());

  static PlaybackState? tryDecode(String? source) {
    if (source == null || source.isEmpty) return null;
    try {
      final map = jsonDecode(source) as Map<String, dynamic>;
      final state = PlaybackState.fromJson(map);
      return state.audioPath.isEmpty ? null : state;
    } catch (_) {
      return null;
    }
  }
}
