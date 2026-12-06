import 'wow_class.dart';

/// Playable Alliance races in WoW: Forever, with the classes each can be.
///
/// The prototype assumes an Alliance guild. Skyborne join both factions, but
/// their classes differ by faction; these are the Alliance (High Order)
/// options. Source: Blizzard's "Create the Hero You Want to Be in World of
/// Warcraft: Forever" (2026).
enum Race {
  human('Human', {
    WowClass.hunter, WowClass.mage, WowClass.paladin, WowClass.priest,
    WowClass.rogue, WowClass.warlock, WowClass.warrior,
  }),
  dwarf('Dwarf', {
    WowClass.hunter, WowClass.paladin, WowClass.priest, WowClass.rogue,
    WowClass.shaman, WowClass.warrior,
  }),
  nightElf('Night Elf', {
    WowClass.druid, WowClass.hunter, WowClass.priest, WowClass.rogue,
    WowClass.warrior,
  }),
  gnome('Gnome', {
    WowClass.mage, WowClass.priest, WowClass.rogue, WowClass.warlock,
    WowClass.warrior,
  }),
  skyborne('Skyborne', {
    WowClass.druid, WowClass.hunter, WowClass.mage, WowClass.rogue,
    WowClass.warrior,
  });

  const Race(this.label, this.allowedClasses);

  final String label;

  /// Classes this race can choose at character creation.
  final Set<WowClass> allowedClasses;

  bool canBe(WowClass wowClass) => allowedClasses.contains(wowClass);
}
