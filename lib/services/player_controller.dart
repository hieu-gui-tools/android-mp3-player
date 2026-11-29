import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;

import '../models/playback_state.dart';
import '../models/playlist.dart';
import 'storage_service.dart';

class PlayerController extends ChangeNotifier {
  PlayerController(this._storage);

  final StorageService _storage;
  final AudioPlayer _player = AudioPlayer();

  String? _rootPath;
  Playlist? _playlist;
  int _index = 0;
  bool _advancing = false;
  Timer? _saveTimer;
  StreamSubscription<ProcessingState>? _autoNextSub;
  StreamSubscription<PlayerState>? _stateSub;

  // ---- Getters cho UI ----
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<bool> get playingStream => _player.playingStream;
  bool get isPlaying => _player.playing;
  bool get hasPlaylist => _playlist != null;
  String get playlistName => _playlist?.name ?? '';
  int get trackIndex => _index;
  int get trackCount => _playlist?.tracks.length ?? 0;
  String? get currentPath => _playlist?.tracks[_index];
  String get trackName =>
      currentPath == null ? '' : p.basenameWithoutExtension(currentPath!);

  Future<void> init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    session.becomingNoisyEventStream.listen((_) => pause());
    _stateSub = _player.playerStateStream.listen((_) => notifyListeners());
  }

  /// Tự chuyển bài khi hết track.
  void bindAutoNext(String rootPath) {
    _rootPath = rootPath;
    _autoNextSub ??= _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) _onCompleted();
    });
  }

  Future<void> playPlaylist(
    String rootPath,
    Playlist playlist,
    int startIndex, {
    Duration startPosition = Duration.zero,
  }) async {
    bindAutoNext(rootPath);
    _playlist = playlist;
    final idx = startIndex.clamp(0, playlist.tracks.length - 1).toInt();
    await _loadAndPlay(idx, startPosition);

    _saveTimer ??= Timer.periodic(const Duration(seconds: 5), (_) {
      if (_player.playing) saveState();
    });
  }

  Future<void> _loadAndPlay(int index, Duration start) async {
    final pl = _playlist;
    if (pl == null) return;
    _index = index;
    notifyListeners();
    try {
      await _player.setFilePath(pl.tracks[index], initialPosition: start);
      unawaited(_player.play());
    } catch (e) {
      debugPrint('Không phát được ${pl.tracks[index]}: $e');
    }
    notifyListeners();
    await saveState();
  }

  Future<void> _onCompleted() async {
    if (_advancing) return;
    _advancing = true;
    try {
      final pl = _playlist;
      if (pl == null) return;
      if (_index + 1 < pl.tracks.length) {
        await _loadAndPlay(_index + 1, Duration.zero);
      } else {
        await _player.pause();
        await _player.seek(Duration.zero);
        await saveState();
      }
    } finally {
      _advancing = false;
    }
  }

  Future<void> pause() async {
    await _player.pause();
    await saveState(); // lưu thêm khi pause để chính xác
  }

  Future<void> resume() async {
    if (_playlist == null) return;
    unawaited(_player.play());
  }

  Future<void> togglePlayPause() async {
    if (_player.playing) {
      await pause();
    } else {
      await resume();
    }
  }

  Future<void> next() async {
    final pl = _playlist;
    if (pl == null || _index + 1 >= pl.tracks.length) return;
    await _loadAndPlay(_index + 1, Duration.zero);
  }

  Future<void> previous() async {
    if (_playlist == null) return;
    if (_index == 0 || _player.position > const Duration(seconds: 3)) {
      await _player.seek(Duration.zero);
    } else {
      await _loadAndPlay(_index - 1, Duration.zero);
    }
  }

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> saveState() async {
    final pl = _playlist;
    final root = _rootPath;
    if (pl == null || root == null) return;
    await _storage.savePlaybackState(PlaybackState(
      rootPath: root,
      playlistName: pl.name,
      audioPath: pl.tracks[_index],
      positionMs: _player.position.inMilliseconds,
    ));
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _autoNextSub?.cancel();
    _stateSub?.cancel();
    _player.dispose();
    super.dispose();
  }
}
