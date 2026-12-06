import 'dart:io' show Platform;

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Used on native platforms (Android, iOS, Windows, macOS, Linux).
///
/// sqflite handles Android, iOS and macOS itself (returns null = default).
/// Windows and Linux desktop need the "ffi" version of SQLite, the same one
/// the tests use.
DatabaseFactory? platformDatabaseFactory() {
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    return databaseFactoryFfi;
  }
  return null;
}
