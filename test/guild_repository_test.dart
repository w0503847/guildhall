import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:guildhall/data/guild_repository.dart';
import 'package:guildhall/data/sample_data.dart';
import 'package:guildhall/models/character.dart';
import 'package:guildhall/models/dungeon_post.dart';
import 'package:guildhall/models/race.dart';
import 'package:guildhall/models/role.dart';
import 'package:guildhall/models/wow_class.dart';

// These tests run against a real SQLite database kept in memory, using the
// desktop ("ffi") version of sqflite so they work with `flutter test`.

const _tank = Character(
  id: 'c1', name: 'Brannoc Stonehelm', wowClass: WowClass.warrior,
  race: Race.dwarf, roles: {Role.tank, Role.dps}, level: 24,
);
const _healer = Character(
  id: 'c2', name: 'Liriel Moonwhisper', wowClass: WowClass.priest,
  race: Race.nightElf, roles: {Role.healer}, level: 22, isMain: false,
);

DungeonPost _post() => DungeonPost(
      id: 'p1',
      dungeonId: 'deadmines',
      organizerId: 'c1',
      dateTime: DateTime(2030, 1, 15, 20, 0),
      signUps: const {'c1': Role.tank, 'c2': Role.healer},
      gearWants: const ['Cruel Barb', "Smite's Mighty Hammer"],
      notes: 'Full clear',
    );

void main() {
  setUpAll(sqfliteFfiInit);

  test('a brand-new database is filled with the sample data', () async {
    final seeded = await GuildRepository.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(seeded.close);

    expect(await seeded.loadCharacters(), hasLength(sampleCharacters.length));
    expect(await seeded.loadPosts(), hasLength(buildSamplePosts().length));
  });

  group('with two saved characters', () {
    late GuildRepository repository;

    setUp(() async {
      repository = await GuildRepository.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
        seedSampleData: false,
      );
      await repository.insertCharacter(_tank);
      await repository.insertCharacter(_healer);
    });

    tearDown(() => repository.close());

    test('characters are saved and read back with every field', () async {
      final loaded = await repository.loadCharacters();
      final liriel = loaded.firstWhere((c) => c.id == 'c2');

      expect(loaded, hasLength(2));
      expect(liriel.name, 'Liriel Moonwhisper');
      expect(liriel.wowClass, WowClass.priest);
      expect(liriel.race, Race.nightElf);
      expect(liriel.roles, {Role.healer});
      expect(liriel.level, 22);
      expect(liriel.isMain, isFalse);
    });

    test('updating a character changes the saved row', () async {
      await repository.updateCharacter(_tank.copyWith(level: 30));
      final loaded = await repository.loadCharacters();
      expect(loaded.firstWhere((c) => c.id == 'c1').level, 30);
    });

    test('the database rejects a duplicate character name', () async {
      const copy = Character(
        id: 'c3', name: 'brannoc stonehelm', wowClass: WowClass.mage,
        race: Race.human, roles: {Role.dps}, level: 10,
      );
      // UNIQUE COLLATE NOCASE: different capitals still count as a duplicate.
      expect(() => repository.insertCharacter(copy), throwsA(isA<DatabaseException>()));
    });

    test('a post is saved with its sign-ups, gear and date', () async {
      await repository.insertPost(_post());
      final post = (await repository.loadPosts()).single;

      expect(post.dungeonId, 'deadmines');
      expect(post.dateTime, DateTime(2030, 1, 15, 20, 0));
      expect(post.signUps, {'c1': Role.tank, 'c2': Role.healer});
      expect(post.gearWants, ['Cruel Barb', "Smite's Mighty Hammer"]);
      expect(post.notes, 'Full clear');
      expect(post.status, PostStatus.open);
    });

    test('updating a post replaces its sign-ups and status', () async {
      await repository.insertPost(_post());
      await repository.updatePost(_post().copyWith(
        signUps: const {'c1': Role.tank},
        status: PostStatus.completed,
      ));
      final post = (await repository.loadPosts()).single;

      expect(post.signUps, {'c1': Role.tank});
      expect(post.status, PostStatus.completed);
    });

    test('deleting a character also removes their sign-ups', () async {
      await repository.insertPost(_post());
      await repository.deleteCharacter('c2');
      final post = (await repository.loadPosts()).single;

      expect(post.hasMember('c2'), isFalse);
      expect(post.hasMember('c1'), isTrue);
    });
  });
}
