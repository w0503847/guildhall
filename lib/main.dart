import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// Conditional import: the web build gets the stub, every other platform
// gets the native version (which can use dart:ffi for desktop SQLite).
import 'data/database_factory_stub.dart'
    if (dart.library.ffi) 'data/database_factory_native.dart';
import 'data/guild_repository.dart';
import 'data/sample_data.dart';
import 'models/dungeon.dart';
import 'providers/dungeon_provider.dart';
import 'providers/post_provider.dart';
import 'providers/roster_provider.dart';
import 'screens/home_shell.dart';

Future<void> main() async {
  // Plugins such as sqflite need the Flutter engine running before use.
  WidgetsFlutterBinding.ensureInitialized();

  GuildRepository? repository;
  try {
    repository = await GuildRepository.open(factory: platformDatabaseFactory());
  } catch (e) {
    // e.g. running on web, which has no SQLite. The app still works with
    // sample data; changes just aren't saved.
    debugPrint('Database unavailable, using in-memory data: $e');
  }

  runApp(GuildhallApp(repository: repository));
}

/// App root: creates the providers and the theme.
class GuildhallApp extends StatelessWidget {
  const GuildhallApp({super.key, this.repository, this.initialDungeons});

  /// Null = keep everything in memory (tests, or if the database failed).
  final GuildRepository? repository;

  /// Tests pass dungeons here to skip loading the JSON asset.
  final List<Dungeon>? initialDungeons;

  @override
  Widget build(BuildContext context) {
    final repo = repository;
    final dungeons = initialDungeons;

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => dungeons != null
              ? DungeonProvider.withDungeons(dungeons)
              : (DungeonProvider()..load()),
        ),
        ChangeNotifierProvider(
          create: (_) => repo != null
              ? (RosterProvider.persistent(repo)..load())
              : RosterProvider(sampleCharacters),
        ),
        ChangeNotifierProvider(
          create: (_) => repo != null
              ? (PostProvider.persistent(repo)..load())
              : PostProvider(buildSamplePosts()),
        ),
      ],
      child: MaterialApp(
        title: 'Guildhall',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFFC79C3E), // guild-banner gold
            brightness: Brightness.dark,
          ),
        ),
        home: const HomeShell(),
      ),
    );
  }
}
