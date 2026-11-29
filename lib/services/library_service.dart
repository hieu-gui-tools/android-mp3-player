import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/playlist.dart';

class LibraryService {
  /// Quét 1 cấp: mỗi thư mục con trực tiếp của [rootPath] = 1 playlist.
  Future<List<Playlist>> scanRoot(String rootPath) async {
    final root = Directory(rootPath);
    if (!await root.exists()) return [];

    final playlists = <Playlist>[];

    await for (final entity in root.list(followLinks: false)) {
      if (entity is! Directory) continue;

      final tracks = <String>[];
      try {
        await for (final f in entity.list(followLinks: false)) {
          if (f is File && p.extension(f.path).toLowerCase() == '.mp3') {
            tracks.add(f.path);
          }
        }
      } catch (_) {
        continue; // thư mục không đọc được -> bỏ qua
      }

      if (tracks.isEmpty) continue;

      tracks.sort((a, b) => _naturalCompare(p.basename(a), p.basename(b)));
      playlists.add(Playlist(
        name: p.basename(entity.path),
        folderPath: entity.path,
        tracks: tracks,
      ));
    }

    playlists.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return playlists;
  }

  /// So sánh tự nhiên: "2.mp3" đứng trước "10.mp3".
  int _naturalCompare(String a, String b) {
    final re = RegExp(r'(\d+)|(\D+)');
    final pa = re.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
    final pb = re.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
    final n = pa.length < pb.length ? pa.length : pb.length;
    for (var i = 0; i < n; i++) {
      final x = pa[i];
      final y = pb[i];
      final nx = int.tryParse(x);
      final ny = int.tryParse(y);
      final c = (nx != null && ny != null) ? nx.compareTo(ny) : x.compareTo(y);
      if (c != 0) return c;
    }
    return pa.length.compareTo(pb.length);
  }
}
