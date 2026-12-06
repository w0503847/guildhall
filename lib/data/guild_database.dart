import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens the app's SQLite database and creates its tables.
///
/// Three tables:
///  * characters: the guild roster
///  * posts: dungeon runs
///  * sign_ups: which character fills which role in which run
///    (the join table between posts and characters)
///
/// Dungeons are not stored here: they are fixed reference data loaded from
/// assets/dungeons.json, so posts only keep the dungeon's id.
class GuildDatabase {
  GuildDatabase._();

  /// Bump this and add an onUpgrade step when the schema changes.
  static const int version = 1;
  static const String fileName = 'guildhall.db';

  /// Opens (or creates) the database. Returns the database and whether it
  /// was created just now, so the caller knows to add the starter data.
  ///
  /// [factory] and [path] let tests use an in-memory database.
  static Future<(Database, bool)> open({
    DatabaseFactory? factory,
    String? path,
  }) async {
    final dbFactory = factory ?? databaseFactory;
    final dbPath =
        path ?? p.join(await dbFactory.getDatabasesPath(), fileName);

    var created = false;
    final db = await dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: version,
        // SQLite ignores foreign keys unless this is switched on per connection.
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await _createTables(db);
          created = true;
        },
      ),
    );
    return (db, created);
  }

  static Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE characters (
        id        TEXT PRIMARY KEY,
        name      TEXT NOT NULL UNIQUE COLLATE NOCASE,
        wow_class TEXT NOT NULL,
        race      TEXT NOT NULL,
        roles     TEXT NOT NULL,               -- e.g. "tank,dps"
        level     INTEGER NOT NULL CHECK (level BETWEEN 1 AND 60),
        is_main   INTEGER NOT NULL DEFAULT 1   -- 1 = main, 0 = alt
      )
    ''');

    // organizer_id has no foreign key on purpose: deleting a character
    // cancels the runs they organized instead of deleting those runs.
    await db.execute('''
      CREATE TABLE posts (
        id           TEXT PRIMARY KEY,
        dungeon_id   TEXT NOT NULL,
        organizer_id TEXT NOT NULL,
        date_time    INTEGER NOT NULL,         -- milliseconds since epoch
        gear_wants   TEXT NOT NULL DEFAULT '[]', -- JSON list of item names
        notes        TEXT NOT NULL DEFAULT '',
        status       TEXT NOT NULL DEFAULT 'open'
      )
    ''');

    // Deleting a post or a character removes their sign-ups automatically.
    await db.execute('''
      CREATE TABLE sign_ups (
        post_id      TEXT NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
        character_id TEXT NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
        role         TEXT NOT NULL,
        PRIMARY KEY (post_id, character_id)
      )
    ''');
  }
}
