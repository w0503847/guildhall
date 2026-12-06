import 'package:sqflite/sqflite.dart' show DatabaseFactory;

/// Used on the web, where `dart:ffi` doesn't exist. Returning null means
/// "use sqflite's normal factory"; on the web that fails to open, and the
/// app falls back to in-memory data.
DatabaseFactory? platformDatabaseFactory() => null;
