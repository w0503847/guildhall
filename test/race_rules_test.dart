import 'package:flutter_test/flutter_test.dart';

import 'package:guildhall/data/sample_data.dart';
import 'package:guildhall/models/race.dart';
import 'package:guildhall/models/wow_class.dart';

void main() {
  group('Race class rules (WoW: Forever, Alliance)', () {
    test('a Human cannot be a Shaman', () {
      expect(Race.human.canBe(WowClass.shaman), isFalse);
    });

    test('Dwarves are the only Alliance race that can be Shamans', () {
      final shamanRaces = Race.values.where((r) => r.canBe(WowClass.shaman));
      expect(shamanRaces, [Race.dwarf]);
    });

    test('new Forever combos are allowed: Human Hunter, Gnome Priest', () {
      expect(Race.human.canBe(WowClass.hunter), isTrue);
      expect(Race.gnome.canBe(WowClass.priest), isTrue);
    });

    test('Alliance Skyborne can be Mages but not Shamans', () {
      expect(Race.skyborne.canBe(WowClass.mage), isTrue);
      expect(Race.skyborne.canBe(WowClass.shaman), isFalse);
    });

    test('every sample character is a combo that exists in game', () {
      for (final c in sampleCharacters) {
        expect(c.race.canBe(c.wowClass), isTrue,
            reason: '${c.name}: ${c.race.label} ${c.wowClass.label}');
      }
    });
  });
}
