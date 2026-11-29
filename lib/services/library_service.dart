import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/playlist.dart';

class LibraryService {
  /// Quét đệ quy mọi cấp: mỗi thư mục có chứa file .mp3 = 1 playlist.
  /// Tên playlist = đường dẫn tương đối so với thư mục gốc
  /// (ví dụ "Pimsleur/Level 1"), nên không bị trùng tên.
  Future<List<Playlist>> scanRoot(String rootPath) async {
    final root = Directory(rootPath);
    if (!await root.exists()) return [];

    final playlists = <Playlist>[];
    await _scanDir(root, rootPath, playlists);

    playlists.sort((a, b) => _naturalCompare(a.name, b.name));
    return playlists;
  }

  Future<void> _scanDir(
    Directory dir,
    String rootPath,
    List<Playlist> out,
  ) async {
    final tracks = <String>[];
    final subDirs = <Directory>[];

    try {
      await for (final e in dir.list(followLinks: false)) {
        if (e is File && p.extension(e.path).toLowerCase() == '.mp3') {
          tracks.add(e.path);
        } else if (e is Directory && !p.basename(e.path).startsWith('.')) {
          subDirs.add(e);
        }
      }
    } catch (_) {
      return; // thư mục không đọc được -> bỏ qua
    }

    if (tracks.isNotEmpty) {
      tracks.sort((a, b) => _naturalCompare(p.basename(a), p.basename(b)));
      final rel = p.relative(dir.path, from: rootPath);
      final name = rel == '.'
          ? p.basename(rootPath)
          : rel.replaceAll(r'\', '/');
      out.add(Playlist(name: name, folderPath: dir.path, tracks: tracks));
    }

    for (final d in subDirs) {
      await _scanDir(d, rootPath, out);
    }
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
