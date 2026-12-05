import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../data/guild_repository.dart';
import '../models/character.dart';

/// Holds the guild roster and notifies the UI when it changes.
///
/// Like PostProvider, changes show in the UI immediately and are written to
/// the database in the background when a repository is attached.
class RosterProvider extends ChangeNotifier {
  /// In-memory only: used by tests and as a fallback if the database fails.
  RosterProvider([List<Character>? initial])
      : _characters = [...?initial],
        _repository = null,
        _isLoading = false;

  /// Backed by SQLite. Call [load] once after creating it.
  RosterProvider.persistent(GuildRepository repository)
      : _characters = [],
        _repository = repository,
        _isLoading = true;

  final List<Character> _characters;
  final GuildRepository? _repository;
  bool _isLoading;

  bool get isLoading => _isLoading;

  /// Read-only view so screens can't change the list without notifying.
  UnmodifiableListView<Character> get characters =>
      UnmodifiableListView(_characters);

  /// Reads the roster from the database.
  Future<void> load() async {
    final repository = _repository;
    if (repository == null) return;
    try {
      _characters
        ..clear()
        ..addAll(await repository.loadCharacters());
    } catch (e) {
      debugPrint('Could not load the roster: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Runs a database write without making the UI wait for it.
  void _persist(Future<void> Function(GuildRepository repository) write) {
    final repository = _repository;
    if (repository == null) return;
    unawaited(write(repository).catchError(
      (Object e) => debugPrint('Could not save character: $e'),
    ));
  }

  /// Simple unique id for new characters.
  static String newId() => 'c${DateTime.now().microsecondsSinceEpoch}';

  Character? byId(String id) {
    for (final character in _characters) {
      if (character.id == id) return character;
    }
    return null;
  }

  /// Case-insensitive duplicate check. [exceptId] skips the character being
  /// edited so it doesn't clash with its own name.
  bool isNameTaken(String name, {String? exceptId}) {
    final wanted = name.trim().toLowerCase();
    return _characters.any(
      (c) => c.id != exceptId && c.name.toLowerCase() == wanted,
    );
  }

  void add(Character character) {
    _characters.add(character);
    notifyListeners();
    _persist((repository) => repository.insertCharacter(character));
  }

  void update(Character character) {
    final index = _characters.indexWhere((c) => c.id == character.id);
    if (index == -1) return;
    _characters[index] = character;
    notifyListeners();
    _persist((repository) => repository.updateCharacter(character));
  }

  void remove(String id) {
    _characters.removeWhere((c) => c.id == id);
    notifyListeners();
    _persist((repository) => repository.deleteCharacter(id));
  }
}
