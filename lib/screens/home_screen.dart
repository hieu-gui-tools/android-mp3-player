import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';

import '../models/playback_state.dart';
import '../models/playlist.dart';
import '../services/library_service.dart';
import '../services/player_controller.dart';
import '../services/storage_service.dart';

String formatDuration(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.storage,
  });

  final PlayerController controller;
  final StorageService storage;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _library = LibraryService();

  String? _root;
  List<Playlist> _playlists = [];
  PlaybackState? _last;
  bool _loading = true;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      widget.controller.saveState();
    }
  }

  Future<void> _bootstrap() async {
    final root = await widget.storage.loadRootFolder();
    final last = await widget.storage.loadPlaybackState();
    if (!mounted) return;
    setState(() {
      _root = root;
      _last = last;
    });
    if (root != null) {
      await _scan(root);
    } else {
      setState(() => _loading = false);
    }
  }

  Future<bool> _ensurePermission() async {
    if (!Platform.isAndroid) return true;
    final sdk = (await DeviceInfoPlugin().androidInfo).version.sdkInt;
    final perm = sdk >= 33 ? Permission.audio : Permission.storage;
    var status = await perm.status;
    if (!status.isGranted) status = await perm.request();
    if (status.isPermanentlyDenied) await openAppSettings();
    return status.isGranted;
  }

  Future<void> _scan(String root) async {
    setState(() {
      _loading = true;
      _message = null;
    });
    if (!await _ensurePermission()) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _message = 'Chưa được cấp quyền truy cập nhạc. '
            'Hãy cấp quyền trong Cài đặt rồi bấm làm mới.';
      });
      return;
    }
    try {
      final list = await _library.scanRoot(root);
      if (!mounted) return;
      setState(() {
        _playlists = list;
        _loading = false;
        if (list.isEmpty) {
          _message = 'Không tìm thấy thư mục con nào chứa file .mp3.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _message = 'Lỗi khi quét thư mục: $e';
      });
    }
  }

  Future<void> _pickRoot() async {
    final path = await FilePicker.getDirectoryPath();
    if (path == null) return;
    await widget.storage.saveRootFolder(path);
    if (!mounted) return;
    setState(() => _root = path);
    await _scan(path);
  }

  Future<void> _refreshLast() async {
    final last = await widget.storage.loadPlaybackState();
    if (mounted) setState(() => _last = last);
  }

  Future<void> _playPlaylist(Playlist pl) async {
    final root = _root;
    if (root == null) return;
    await widget.controller.playPlaylist(root, pl, 0);
    await _refreshLast();
  }

  Future<void> _resumeLast() async {
    final last = _last;
    if (last == null) return;
    final c = widget.controller;

    if (c.hasPlaylist &&
        c.playlistName == last.playlistName &&
        c.currentPath == last.audioPath) {
      await c.resume();
      return;
    }

    final matches = _playlists.where((pl) => pl.name == last.playlistName);
    if (matches.isEmpty) {
      _snack('Không tìm thấy playlist "${last.playlistName}". '
          'Hãy làm mới danh sách.');
      return;
    }
    final pl = matches.first;
    final idx = pl.tracks.indexOf(last.audioPath);
    await c.playPlaylist(
      _root ?? last.rootPath,
      pl,
      idx < 0 ? 0 : idx,
      startPosition:
          idx < 0 ? Duration.zero : Duration(milliseconds: last.positionMs),
    );
    await _refreshLast();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MP3 Playlist'),
        actions: [
          if (_root != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Làm mới',
              onPressed: () => _scan(_root!),
            ),
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: 'Chọn thư mục gốc',
            onPressed: _pickRoot,
          ),
        ],
      ),
      body: _buildBody(),
      bottomNavigationBar: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, child) => widget.controller.hasPlaylist
            ? _PlayerBar(controller: widget.controller)
            : const SizedBox.shrink(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_root == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.library_music, size: 72),
              const SizedBox(height: 16),
              const Text(
                'Chọn thư mục gốc chứa các thư mục nhạc.\n'
                'Mỗi thư mục con sẽ là một playlist.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _pickRoot,
                icon: const Icon(Icons.folder_open),
                label: const Text('Chọn thư mục'),
              ),
            ],
          ),
        ),
      );
    }

    final last = _last;
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(
            'Thư mục gốc: ${_root!}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (last != null)
          Card(
            margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Phát lại'),
              subtitle: Text(
                '${last.playlistName}\n'
                '${p.basenameWithoutExtension(last.audioPath)} • '
                '${formatDuration(Duration(milliseconds: last.positionMs))}',
              ),
              isThreeLine: true,
              trailing: const Icon(Icons.play_arrow),
              onTap: _resumeLast,
            ),
          ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(_message!),
          ),
        for (final pl in _playlists)
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.queue_music)),
            title: Text(pl.name),
            subtitle: Text('${pl.tracks.length} bài'),
            onTap: () => _playPlaylist(pl),
          ),
      ],
    );
  }
}

class _PlayerBar extends StatelessWidget {
  const _PlayerBar({required this.controller});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      elevation: 3,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                controller.trackName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
              Text(
                '${controller.playlistName} • '
                '${controller.trackIndex + 1}/${controller.trackCount}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
              StreamBuilder<Duration?>(
                stream: controller.durationStream,
                builder: (context, durSnap) {
                  final dur = durSnap.data ?? Duration.zero;
                  return StreamBuilder<Duration>(
                    stream: controller.positionStream,
                    builder: (context, posSnap) {
                      var pos = posSnap.data ?? Duration.zero;
                      if (pos > dur) pos = dur;
                      final max = dur.inMilliseconds > 0
                          ? dur.inMilliseconds.toDouble()
                          : 1.0;
                      return Row(
                        children: [
                          Text(formatDuration(pos)),
                          Expanded(
                            child: Slider(
                              value: pos.inMilliseconds.toDouble(),
                              max: max,
                              onChanged: dur == Duration.zero
                                  ? null
                                  : (v) => controller
                                      .seek(Duration(milliseconds: v.round())),
                            ),
                          ),
                          Text(formatDuration(dur)),
                        ],
                      );
                    },
                  );
                },
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    iconSize: 36,
                    icon: const Icon(Icons.skip_previous),
                    onPressed: controller.previous,
                  ),
                  const SizedBox(width: 8),
                  StreamBuilder<bool>(
                    stream: controller.playingStream,
                    initialData: controller.isPlaying,
                    builder: (context, snap) {
                      final playing = snap.data ?? false;
                      return IconButton.filled(
                        iconSize: 40,
                        icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                        onPressed: controller.togglePlayPause,
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    iconSize: 36,
                    icon: const Icon(Icons.skip_next),
                    onPressed: controller.next,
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
