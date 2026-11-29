import 'package:shared_preferences/shared_preferences.dart';

import '../models/playback_state.dart';

class StorageService {
  static const _kRootFolder = 'rootFolder';
  static const _kPlaybackState = 'playbackState';

  Future<String?> loadRootFolder() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kRootFolder);
  }

  Future<void> saveRootFolder(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kRootFolder, path);
  }

  Future<PlaybackState?> loadPlaybackState() async {
    final prefs = await SharedPreferences.getInstance();
    return PlaybackState.tryDecode(prefs.getString(_kPlaybackState));
  }

  Future<void> savePlaybackState(PlaybackState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPlaybackState, state.encode());
  }
}
