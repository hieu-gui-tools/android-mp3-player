import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/player_controller.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = StorageService();
  final controller = PlayerController(storage);
  await controller.init();
  runApp(Mp3PlayerApp(controller: controller, storage: storage));
}

class Mp3PlayerApp extends StatelessWidget {
  const Mp3PlayerApp({
    super.key,
    required this.controller,
    required this.storage,
  });

  final PlayerController controller;
  final StorageService storage;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MP3 Playlist Player',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
      ),
      home: HomeScreen(controller: controller, storage: storage),
    );
  }
}
