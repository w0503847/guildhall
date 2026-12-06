# Guildhall: Dungeon Board

A Flutter app for World of Warcraft: Forever guilds to plan 5-player dungeon runs. Members post a run (dungeon, time, party slots, gear wanted), and the app suggests guildmates whose characters are the right level and fill the open roles.

Flutter Innovation Capstone · INFT3075 · Alex Knapp

## Features

Working now:
- Bottom navigation: **Board**, **Roster**, **Dungeons**
- Board → **Post Detail**, with party slots, join/remove, and suggested members ranked by level and open role
- Roster: search, filter by role, swipe to delete (with confirmation), tap to edit
- **Add/Edit Character** form with validation (first and last name, each 2–12 letters, unique; level 1–60; at least one role). Only race and class combinations that exist in WoW: Forever can be picked (Alliance races plus Skyborne)
- Dungeon list loaded from `assets/dungeons.json`, with the number of guild characters in range
- **New/Edit Run** form: dungeon, organizer and their role, date and time pickers, gear wanted, notes. Validates required fields and future dates, and warns when the organizer is out of the dungeon's level range
- Mark a run completed or cancel it from Post Detail
- **Saved on the device** with SQLite (sqflite): the roster, runs and sign-ups survive closing the app. The first launch fills the database with sample data.

- **Tablet layout:** on screens at least 840dp wide (a tablet in landscape, or a wide desktop window), the Board shows the run list and the selected run's details side by side

Still planned: a test log with screenshots on the phone and tablet emulators.

## How to run

1. Install Flutter (stable) and Android Studio with an Android emulator.
2. In the project folder, run:
   ```
   flutter pub get
   flutter run
   ```
3. Run the tests with `flutter test`.

Tested on: Android phone emulator (Pixel 8) and Android tablet emulator (Pixel Tablet). It also runs as a Windows desktop app. Web works, but data isn't saved there because browsers have no SQLite.

## Testing

- **29 automated tests** (unit, widget and SQLite database tests): run `flutter test`. All pass.
- **17 manual test cases** on the phone and tablet emulators, including invalid input, with screenshots: [Guildhall – Test Log (PDF)](Guildhall%20%E2%80%93%20Test%20Log.pdf). All pass on both devices.

## Project structure

```
lib/
  main.dart            app root, providers, theme
  models/              Character, Dungeon, DungeonPost, enums
  logic/               suggest_members.dart (pure Dart, unit tested)
  providers/           Roster, Post and Dungeon state (Provider + ChangeNotifier)
  data/                SQLite database, repository, sample data
  screens/             one file per screen
  widgets/             reusable UI pieces
  utils/               date formatting
assets/dungeons.json   starter dungeon list
test/                  widget tests and suggestion unit tests
```

## Known limitations

- To start over with the sample data, uninstall the app (or clear its storage) to delete the database.
- Single device; there is no multi-user sync.
- Dungeon data (35 dungeons, including the 9 added in WoW: Forever) was compiled from Blizzard's official level ranges for the new dungeons and the Warcraft Tavern dungeon guide (November 2026). Ranges may change with patches and can be edited in `assets/dungeons.json`.

## Credits

- Packages: [provider](https://pub.dev/packages/provider), [intl](https://pub.dev/packages/intl), [sqflite](https://pub.dev/packages/sqflite), [path](https://pub.dev/packages/path), [sqflite_common_ffi](https://pub.dev/packages/sqflite_common_ffi) (tests only)
- Initial project scaffolding and prototype code were drafted with help from Claude (Anthropic's AI assistant) and reviewed and modified by me.
- World of Warcraft is a trademark of Blizzard Entertainment. This is an unofficial student project.
