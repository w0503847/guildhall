import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/character.dart';
import '../models/dungeon_post.dart';
import '../models/race.dart';
import '../models/role.dart';
import '../models/wow_class.dart';
import 'guild_database.dart';
import 'sample_data.dart';

/// The only class that talks to SQLite. Providers call these methods; the
/// screens never see SQL. Swapping this class for one that talks to a cloud
/// backend later would not change any screen.
class GuildRepository {
  GuildRepository(this._db);

  final Database _db;

  /// Opens the database. On the very first launch it is filled with the
  /// sample roster and runs so the app isn't empty.
  static Future<GuildRepository> open({
    DatabaseFactory? factory,
    String? path,
    bool seedSampleData = true,
  }) async {
    final (db, created) = await GuildDatabase.open(factory: factory, path: path);
    final repository = GuildRepository(db);
    if (created && seedSampleData) await repository._seed();
    return repository;
  }

  Future<void> close() => _db.close();

  Future<void> _seed() async {
    for (final character in sampleCharacters) {
      await insertCharacter(character);
    }
    for (final post in buildSamplePosts()) {
      await insertPost(post);
    }
  }

  // ---------- characters ----------

  Future<List<Character>> loadCharacters() async {
    final rows = await _db.query('characters', orderBy: 'name');
    return rows.map(_characterFromRow).toList();
  }

  Future<void> insertCharacter(Character character) =>
      _db.insert('characters', _characterToRow(character));

  Future<void> updateCharacter(Character character) => _db.update(
        'characters',
        _characterToRow(character),
        where: 'id = ?',
        whereArgs: [character.id],
      );

  /// Their sign-ups are removed too (ON DELETE CASCADE).
  Future<void> deleteCharacter(String id) =>
      _db.delete('characters', where: 'id = ?', whereArgs: [id]);

  // ---------- posts ----------

  /// Loads every post with its sign-ups attached.
  Future<List<DungeonPost>> loadPosts() async {
    final postRows = await _db.query('posts', orderBy: 'date_time');
    // rowid order = the order people signed up in.
    final signUpRows = await _db.query('sign_ups', orderBy: 'rowid');

    final signUpsByPost = <String, Map<String, Role>>{};
    for (final row in signUpRows) {
      final postSignUps =
          signUpsByPost.putIfAbsent(row['post_id'] as String, () => {});
      postSignUps[row['character_id'] as String] =
          Role.values.byName(row['role'] as String);
    }

    return [
      for (final row in postRows)
        _postFromRow(row, signUpsByPost[row['id']] ?? const {}),
    ];
  }

  /// Inserts the post and its sign-ups together: if either fails, neither
  /// is saved.
  Future<void> insertPost(DungeonPost post) => _db.transaction((txn) async {
        await txn.insert('posts', _postToRow(post));
        await _insertSignUps(txn, post);
      });

  /// Rewrites the post row and replaces its sign-ups in one transaction.
  Future<void> updatePost(DungeonPost post) => _db.transaction((txn) async {
        await txn.update('posts', _postToRow(post),
            where: 'id = ?', whereArgs: [post.id]);
        await txn.delete('sign_ups', where: 'post_id = ?', whereArgs: [post.id]);
        await _insertSignUps(txn, post);
      });

  static Future<void> _insertSignUps(
      DatabaseExecutor db, DungeonPost post) async {
    for (final entry in post.signUps.entries) {
      await db.insert('sign_ups', {
        'post_id': post.id,
        'character_id': entry.key,
        'role': entry.value.name,
      });
    }
  }
}

// ---------- row <-> model conversion ----------
// Enums are stored by name ("warrior", "tank") rather than index, so
// reordering an enum later can't scramble saved data.

Map<String, Object?> _characterToRow(Character c) => {
      'id': c.id,
      'name': c.name,
      'wow_class': c.wowClass.name,
      'race': c.race.name,
      'roles': c.roles.map((role) => role.name).join(','),
      'level': c.level,
      'is_main': c.isMain ? 1 : 0,
    };

Character _characterFromRow(Map<String, Object?> row) => Character(
      id: row['id'] as String,
      name: row['name'] as String,
      wowClass: WowClass.values.byName(row['wow_class'] as String),
      race: Race.values.byName(row['race'] as String),
      roles: {
        for (final name in (row['roles'] as String).split(','))
          if (name.isNotEmpty) Role.values.byName(name),
      },
      level: row['level'] as int,
      isMain: row['is_main'] == 1,
    );

Map<String, Object?> _postToRow(DungeonPost post) => {
      'id': post.id,
      'dungeon_id': post.dungeonId,
      'organizer_id': post.organizerId,
      'date_time': post.dateTime.millisecondsSinceEpoch,
      'gear_wants': jsonEncode(post.gearWants),
      'notes': post.notes,
      'status': post.status.name,
    };

DungeonPost _postFromRow(Map<String, Object?> row, Map<String, Role> signUps) =>
    DungeonPost(
      id: row['id'] as String,
      dungeonId: row['dungeon_id'] as String,
      organizerId: row['organizer_id'] as String,
      dateTime: DateTime.fromMillisecondsSinceEpoch(row['date_time'] as int),
      signUps: signUps,
      gearWants: (jsonDecode(row['gear_wants'] as String) as List<dynamic>)
          .cast<String>(),
      notes: row['notes'] as String,
      status: PostStatus.values.byName(row['status'] as String),
    );
